package api

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

var (
	errVoucherInactive            = errors.New("voucher is inactive")
	errVoucherNotStarted          = errors.New("voucher is not active yet")
	errVoucherExpired             = errors.New("voucher has expired")
	errVoucherMaxRedemptions      = errors.New("voucher redemption limit has been reached")
	errVoucherPerUserLimitReached = errors.New("voucher redemption limit for this user has been reached")
	errVoucherInvalidConfig       = errors.New("voucher is misconfigured")
	errVoucherCheckoutOnly        = errors.New("voucher can only be used during subscription checkout")
	errVoucherWrongType           = errors.New("voucher type is not valid for this action")
	errVoucherPlanMismatch        = errors.New("voucher does not apply to this plan")
)

type createVoucherRequest struct {
	Code              string     `json:"code" binding:"required"`
	VoucherType       string     `json:"voucher_type" binding:"required,oneof=subscription_trial feature_unlock ai_credits subscription_discount"`
	Active            *bool      `json:"active"`
	StartsAt          *time.Time `json:"starts_at"`
	ExpiresAt         *time.Time `json:"expires_at"`
	MaxRedemptions    *int32     `json:"max_redemptions"`
	PerUserLimit      *int32     `json:"per_user_limit"`
	DurationDays      *int32     `json:"duration_days"`
	DurationHours     *int32     `json:"duration_hours"`
	FeatureKey        *string    `json:"feature_key"`
	PlanID            *int32     `json:"plan_id"`
	CreditAmount      *int32     `json:"credit_amount"`
	DiscountPercent   *int32     `json:"discount_percent"`
	AppliesToAllPlans *bool      `json:"applies_to_all_plans"`
}

type listVouchersRequest struct {
	PageID   int32 `form:"page_id" binding:"required,min=1"`
	PageSize int32 `form:"page_size" binding:"required,min=5,max=100"`
}

type voucherStatusRequestURI struct {
	ID int64 `uri:"id" binding:"required,min=1"`
}

type redeemVoucherRequest struct {
	Code string `json:"code" binding:"required"`
}

type voucherResponse struct {
	ID                int64      `json:"id"`
	Code              string     `json:"code"`
	VoucherType       string     `json:"voucher_type"`
	Active            bool       `json:"active"`
	StartsAt          *time.Time `json:"starts_at,omitempty"`
	ExpiresAt         *time.Time `json:"expires_at,omitempty"`
	MaxRedemptions    *int32     `json:"max_redemptions,omitempty"`
	PerUserLimit      int32      `json:"per_user_limit"`
	DurationDays      *int32     `json:"duration_days,omitempty"`
	DurationHours     *int32     `json:"duration_hours,omitempty"`
	FeatureKey        *string    `json:"feature_key,omitempty"`
	PlanID            *int32     `json:"plan_id,omitempty"`
	CreditAmount      *int32     `json:"credit_amount,omitempty"`
	DiscountPercent   *int32     `json:"discount_percent,omitempty"`
	AppliesToAllPlans bool       `json:"applies_to_all_plans"`
	CreatedByUserID   *int32     `json:"created_by_user_id,omitempty"`
	CreatedAt         time.Time  `json:"created_at"`
	UpdatedAt         time.Time  `json:"updated_at"`
}

type voucherFeatureUnlockResponse struct {
	FeatureKey string     `json:"feature_key"`
	ExpiresAt  *time.Time `json:"expires_at,omitempty"`
}

type voucherCreditGrantResponse struct {
	FeatureKey   string     `json:"feature_key"`
	CreditAmount int32      `json:"credit_amount"`
	ExpiresAt    *time.Time `json:"expires_at,omitempty"`
}

type redeemVoucherResponse struct {
	RedemptionID          int64                          `json:"redemption_id"`
	Voucher               voucherResponse                `json:"voucher"`
	GrantedFeatureUnlocks []voucherFeatureUnlockResponse `json:"granted_feature_unlocks"`
	GrantedCredits        []voucherCreditGrantResponse   `json:"granted_credits"`
}

func (server *Server) createVoucher(ctx *gin.Context) {
	var req createVoucherRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	code := normalizeVoucherCode(req.Code)
	if code == "" {
		ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("code is required")))
		return
	}

	voucherType, err := voucherTypeFromAPI(req.VoucherType)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	if err := validateVoucherTiming(req.StartsAt, req.ExpiresAt); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	if err := validateVoucherDurationFields(req.DurationDays, req.DurationHours, voucherType); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	active := true
	if req.Active != nil {
		active = *req.Active
	}

	perUserLimit := int32(1)
	if req.PerUserLimit != nil {
		if *req.PerUserLimit <= 0 {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("per_user_limit must be greater than 0")))
			return
		}
		perUserLimit = *req.PerUserLimit
	}

	maxRedemptions := nullInt32FromPointer(req.MaxRedemptions)
	if req.MaxRedemptions != nil && *req.MaxRedemptions <= 0 {
		ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("max_redemptions must be greater than 0")))
		return
	}

	arg := db.CreateVoucherCodeParams{
		Code:            code,
		VoucherType:     voucherType,
		Active:          active,
		StartsAt:        nullTimePtr(req.StartsAt),
		ExpiresAt:       nullTimePtr(req.ExpiresAt),
		MaxRedemptions:  maxRedemptions,
		PerUserLimit:    perUserLimit,
		DurationDays:    nullInt32FromPointer(req.DurationDays),
		DurationHours:   nullInt32FromPointer(req.DurationHours),
		CreatedByUserID: sql.NullInt32{Int32: payload.User.ID, Valid: true},
	}
	if req.AppliesToAllPlans != nil {
		arg.AppliesToAllPlans = *req.AppliesToAllPlans
	}

	switch voucherType {
	case db.VoucherTypeSUBSCRIPTIONTRIAL:
		if req.PlanID == nil || *req.PlanID <= 0 {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("plan_id is required for subscription_trial vouchers")))
			return
		}
		plan, err := server.store.GetPlan(ctx, *req.PlanID)
		if err != nil {
			if errors.Is(err, sql.ErrNoRows) {
				ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("plan_id is invalid")))
				return
			}
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		if len(plan.Features) == 0 {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("subscription_trial plan must have at least one feature")))
			return
		}
		arg.PlanID = sql.NullInt32{Int32: *req.PlanID, Valid: true}
	case db.VoucherTypeFEATUREUNLOCK:
		if req.FeatureKey == nil || strings.TrimSpace(*req.FeatureKey) == "" {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("feature_key is required for feature_unlock vouchers")))
			return
		}
		featureKey := strings.TrimSpace(*req.FeatureKey)
		if _, err := server.store.GetSubscriptionFeature(ctx, featureKey); err != nil {
			if errors.Is(err, sql.ErrNoRows) {
				ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("feature_key is invalid")))
				return
			}
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		arg.FeatureKey = sql.NullString{String: featureKey, Valid: true}
	case db.VoucherTypeAICREDITS:
		if req.FeatureKey == nil || strings.TrimSpace(*req.FeatureKey) == "" {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("feature_key is required for ai_credits vouchers")))
			return
		}
		if req.CreditAmount == nil || *req.CreditAmount <= 0 {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("credit_amount is required for ai_credits vouchers")))
			return
		}
		featureKey := strings.TrimSpace(*req.FeatureKey)
		if _, err := server.store.GetSubscriptionFeature(ctx, featureKey); err != nil {
			if errors.Is(err, sql.ErrNoRows) {
				ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("feature_key is invalid")))
				return
			}
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		arg.FeatureKey = sql.NullString{String: featureKey, Valid: true}
		arg.CreditAmount = sql.NullInt32{Int32: *req.CreditAmount, Valid: true}
	case db.VoucherTypeSUBSCRIPTIONDISCOUNT:
		if req.DiscountPercent == nil || *req.DiscountPercent < 1 || *req.DiscountPercent > 100 {
			ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("subscription_discount vouchers require discount_percent between 1 and 100")))
			return
		}
		if !arg.AppliesToAllPlans {
			if req.PlanID == nil || *req.PlanID <= 0 {
				ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("plan_id is required unless applies_to_all_plans is true")))
				return
			}
			if _, err := server.store.GetPlan(ctx, *req.PlanID); err != nil {
				if errors.Is(err, sql.ErrNoRows) {
					ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("plan_id is invalid")))
					return
				}
				ctx.JSON(http.StatusInternalServerError, errorResponse(err))
				return
			}
			arg.PlanID = sql.NullInt32{Int32: *req.PlanID, Valid: true}
		}
		arg.DiscountPercent = sql.NullInt32{Int32: *req.DiscountPercent, Valid: true}
	}

	voucher, err := server.store.CreateVoucherCode(ctx, arg)
	if err != nil {
		if isUniqueViolation(err) {
			ctx.JSON(http.StatusConflict, errorResponse(errors.New("voucher code already exists")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusCreated, voucherToResponse(voucher))
}

func (server *Server) listVouchers(ctx *gin.Context) {
	var req listVouchersRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	vouchers, err := server.store.ListVoucherCodes(ctx, db.ListVoucherCodesParams{
		Limit:  int64(req.PageSize),
		Offset: int64((req.PageID - 1) * req.PageSize),
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	response := make([]voucherResponse, 0, len(vouchers))
	for _, voucher := range vouchers {
		response = append(response, voucherToResponse(voucher))
	}

	ctx.JSON(http.StatusOK, response)
}

func (server *Server) disableVoucher(ctx *gin.Context) {
	server.updateVoucherActive(ctx, false)
}

func (server *Server) enableVoucher(ctx *gin.Context) {
	server.updateVoucherActive(ctx, true)
}

func (server *Server) updateVoucherActive(ctx *gin.Context, active bool) {
	var req voucherStatusRequestURI
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	if _, err := server.store.GetVoucherCode(ctx, req.ID); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("voucher not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	voucher, err := server.store.UpdateVoucherCodeActive(ctx, db.UpdateVoucherCodeActiveParams{
		ID:     req.ID,
		Active: active,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, voucherToResponse(voucher))
}

func (server *Server) redeemVoucher(ctx *gin.Context) {
	var req redeemVoucherRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	code := normalizeVoucherCode(req.Code)
	if code == "" {
		ctx.JSON(http.StatusBadRequest, errorResponse(errors.New("code is required")))
		return
	}

	now := time.Now().UTC()
	var voucher db.VoucherCode
	var redemption db.VoucherRedemption
	var grantedUnlocks []voucherFeatureUnlockResponse
	var grantedCredits []voucherCreditGrantResponse

	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		var txErr error
		voucher, txErr = q.GetVoucherCodeByCodeForUpdate(ctx, code)
		if txErr != nil {
			return txErr
		}

		if txErr = validateVoucherRedemptionState(voucher, now); txErr != nil {
			return txErr
		}

		totalRedemptions, txErr := q.CountVoucherRedemptions(ctx, voucher.ID)
		if txErr != nil {
			return txErr
		}
		if voucher.MaxRedemptions.Valid && totalRedemptions >= int64(voucher.MaxRedemptions.Int32) {
			return errVoucherMaxRedemptions
		}

		userRedemptions, txErr := q.CountVoucherRedemptionsByUser(ctx, db.CountVoucherRedemptionsByUserParams{
			VoucherID: voucher.ID,
			UserID:    payload.User.ID,
		})
		if txErr != nil {
			return txErr
		}
		if userRedemptions >= int64(voucher.PerUserLimit) {
			return errVoucherPerUserLimitReached
		}
		if voucher.VoucherType == db.VoucherTypeSUBSCRIPTIONDISCOUNT {
			return errVoucherCheckoutOnly
		}

		redemption, txErr = q.CreateVoucherRedemption(ctx, db.CreateVoucherRedemptionParams{
			VoucherID:  voucher.ID,
			UserID:     payload.User.ID,
			RedeemedAt: now,
		})
		if txErr != nil {
			return txErr
		}

		grantedUnlocks, grantedCredits, txErr = server.grantVoucherBenefitsTx(ctx, q, payload.User.ID, voucher, redemption, now)
		return txErr
	})
	if err != nil {
		switch {
		case errors.Is(err, sql.ErrNoRows):
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("voucher not found")))
		case errors.Is(err, errVoucherInactive),
			errors.Is(err, errVoucherNotStarted),
			errors.Is(err, errVoucherExpired),
			errors.Is(err, errVoucherMaxRedemptions),
			errors.Is(err, errVoucherPerUserLimitReached),
			errors.Is(err, errVoucherCheckoutOnly):
			ctx.JSON(http.StatusConflict, errorResponse(err))
		case errors.Is(err, errVoucherInvalidConfig):
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		default:
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		}
		return
	}

	ctx.JSON(http.StatusOK, redeemVoucherResponse{
		RedemptionID:          redemption.ID,
		Voucher:               voucherToResponse(voucher),
		GrantedFeatureUnlocks: grantedUnlocks,
		GrantedCredits:        grantedCredits,
	})
}

func (server *Server) grantVoucherBenefitsTx(
	ctx context.Context,
	q db.Querier,
	userID int32,
	voucher db.VoucherCode,
	redemption db.VoucherRedemption,
	now time.Time,
) ([]voucherFeatureUnlockResponse, []voucherCreditGrantResponse, error) {
	expiresAt := voucherGrantExpiry(voucher, now)
	sourceReference := voucherSourceReference(voucher.Code, redemption.ID)
	metadata, err := voucherGrantMetadata(voucher, redemption.ID)
	if err != nil {
		return nil, nil, err
	}
	voucherRedemptionID := sql.NullInt64{Int64: redemption.ID, Valid: true}

	switch voucher.VoucherType {
	case db.VoucherTypeSUBSCRIPTIONTRIAL:
		if !voucher.PlanID.Valid {
			return nil, nil, errVoucherInvalidConfig
		}
		plan, err := q.GetPlan(ctx, voucher.PlanID.Int32)
		if err != nil {
			return nil, nil, err
		}
		if len(plan.Features) == 0 {
			return nil, nil, errVoucherInvalidConfig
		}

		granted := make([]voucherFeatureUnlockResponse, 0, len(plan.Features))
		seen := make(map[string]struct{}, len(plan.Features))
		for _, featureKey := range plan.Features {
			if _, ok := seen[featureKey]; ok {
				continue
			}
			seen[featureKey] = struct{}{}
			if _, err := q.CreateFeatureEntitlementGrant(ctx, db.CreateFeatureEntitlementGrantParams{
				UserID:              userID,
				FeatureMachineName:  featureKey,
				SourceType:          db.EntitlementSourceTypeVOUCHER,
				SourceReference:     sourceReference,
				VoucherRedemptionID: voucherRedemptionID,
				GrantedByUserID:     sql.NullInt32{},
				StartsAt:            now,
				ExpiresAt:           expiresAt,
				Metadata:            metadata,
			}); err != nil {
				return nil, nil, err
			}
			granted = append(granted, voucherFeatureUnlockResponse{
				FeatureKey: featureKey,
				ExpiresAt:  nullTimeValuePtr(expiresAt),
			})
		}
		return granted, nil, nil
	case db.VoucherTypeFEATUREUNLOCK:
		if !voucher.FeatureKey.Valid {
			return nil, nil, errVoucherInvalidConfig
		}
		if _, err := q.CreateFeatureEntitlementGrant(ctx, db.CreateFeatureEntitlementGrantParams{
			UserID:              userID,
			FeatureMachineName:  voucher.FeatureKey.String,
			SourceType:          db.EntitlementSourceTypeVOUCHER,
			SourceReference:     sourceReference,
			VoucherRedemptionID: voucherRedemptionID,
			GrantedByUserID:     sql.NullInt32{},
			StartsAt:            now,
			ExpiresAt:           expiresAt,
			Metadata:            metadata,
		}); err != nil {
			return nil, nil, err
		}
		return []voucherFeatureUnlockResponse{{
			FeatureKey: voucher.FeatureKey.String,
			ExpiresAt:  nullTimeValuePtr(expiresAt),
		}}, nil, nil
	case db.VoucherTypeAICREDITS:
		if !voucher.FeatureKey.Valid || !voucher.CreditAmount.Valid {
			return nil, nil, errVoucherInvalidConfig
		}
		if _, err := q.CreateFeatureCreditGrant(ctx, db.CreateFeatureCreditGrantParams{
			UserID:              userID,
			FeatureMachineName:  voucher.FeatureKey.String,
			SourceType:          db.EntitlementSourceTypeVOUCHER,
			SourceReference:     sourceReference,
			VoucherRedemptionID: voucherRedemptionID,
			GrantedByUserID:     sql.NullInt32{},
			TotalCredits:        voucher.CreditAmount.Int32,
			RemainingCredits:    voucher.CreditAmount.Int32,
			StartsAt:            now,
			ExpiresAt:           expiresAt,
			Metadata:            metadata,
		}); err != nil {
			return nil, nil, err
		}
		return nil, []voucherCreditGrantResponse{{
			FeatureKey:   voucher.FeatureKey.String,
			CreditAmount: voucher.CreditAmount.Int32,
			ExpiresAt:    nullTimeValuePtr(expiresAt),
		}}, nil
	case db.VoucherTypeSUBSCRIPTIONDISCOUNT:
		return nil, nil, errVoucherCheckoutOnly
	default:
		return nil, nil, errVoucherInvalidConfig
	}
}

func validateVoucherRedemptionState(voucher db.VoucherCode, now time.Time) error {
	if !voucher.Active {
		return errVoucherInactive
	}
	if voucher.StartsAt.Valid && voucher.StartsAt.Time.After(now) {
		return errVoucherNotStarted
	}
	if voucher.ExpiresAt.Valid && !voucher.ExpiresAt.Time.After(now) {
		return errVoucherExpired
	}
	return nil
}

func validateVoucherTiming(startsAt, expiresAt *time.Time) error {
	if startsAt != nil && expiresAt != nil && !expiresAt.After(*startsAt) {
		return errors.New("expires_at must be after starts_at")
	}
	return nil
}

func validateVoucherDurationFields(durationDays, durationHours *int32, voucherType db.VoucherType) error {
	if durationDays != nil && *durationDays <= 0 {
		return errors.New("duration_days must be greater than 0")
	}
	if durationHours != nil && *durationHours <= 0 {
		return errors.New("duration_hours must be greater than 0")
	}
	if durationDays != nil && durationHours != nil {
		return errors.New("only one of duration_days or duration_hours may be set")
	}

	if voucherType == db.VoucherTypeSUBSCRIPTIONTRIAL || voucherType == db.VoucherTypeFEATUREUNLOCK {
		if durationDays == nil && durationHours == nil {
			return errors.New("duration_days or duration_hours is required for time-based vouchers")
		}
	}

	return nil
}

func voucherTypeFromAPI(value string) (db.VoucherType, error) {
	switch value {
	case "subscription_trial":
		return db.VoucherTypeSUBSCRIPTIONTRIAL, nil
	case "feature_unlock":
		return db.VoucherTypeFEATUREUNLOCK, nil
	case "ai_credits":
		return db.VoucherTypeAICREDITS, nil
	case "subscription_discount":
		return db.VoucherTypeSUBSCRIPTIONDISCOUNT, nil
	default:
		return "", errors.New("voucher_type is invalid")
	}
}

func voucherTypeToAPI(value db.VoucherType) string {
	switch value {
	case db.VoucherTypeSUBSCRIPTIONTRIAL:
		return "subscription_trial"
	case db.VoucherTypeFEATUREUNLOCK:
		return "feature_unlock"
	case db.VoucherTypeAICREDITS:
		return "ai_credits"
	case db.VoucherTypeSUBSCRIPTIONDISCOUNT:
		return "subscription_discount"
	default:
		return strings.ToLower(string(value))
	}
}

func normalizeVoucherCode(code string) string {
	return strings.ToUpper(strings.TrimSpace(code))
}

func voucherToResponse(voucher db.VoucherCode) voucherResponse {
	return voucherResponse{
		ID:                voucher.ID,
		Code:              voucher.Code,
		VoucherType:       voucherTypeToAPI(voucher.VoucherType),
		Active:            voucher.Active,
		StartsAt:          nullTimeValuePtr(voucher.StartsAt),
		ExpiresAt:         nullTimeValuePtr(voucher.ExpiresAt),
		MaxRedemptions:    nullInt32ValuePtr(voucher.MaxRedemptions),
		PerUserLimit:      voucher.PerUserLimit,
		DurationDays:      nullInt32ValuePtr(voucher.DurationDays),
		DurationHours:     nullInt32ValuePtr(voucher.DurationHours),
		FeatureKey:        nullStringPtr(voucher.FeatureKey),
		PlanID:            nullInt32ValuePtr(voucher.PlanID),
		CreditAmount:      nullInt32ValuePtr(voucher.CreditAmount),
		DiscountPercent:   nullInt32ValuePtr(voucher.DiscountPercent),
		AppliesToAllPlans: voucher.AppliesToAllPlans,
		CreatedByUserID:   nullInt32ValuePtr(voucher.CreatedByUserID),
		CreatedAt:         voucher.CreatedAt,
		UpdatedAt:         voucher.UpdatedAt,
	}
}

func voucherGrantExpiry(voucher db.VoucherCode, now time.Time) sql.NullTime {
	if voucher.DurationHours.Valid {
		return sql.NullTime{
			Time:  now.Add(time.Duration(voucher.DurationHours.Int32) * time.Hour),
			Valid: true,
		}
	}
	if voucher.DurationDays.Valid {
		return sql.NullTime{
			Time:  now.AddDate(0, 0, int(voucher.DurationDays.Int32)),
			Valid: true,
		}
	}
	return sql.NullTime{}
}

func voucherSourceReference(code string, redemptionID int64) string {
	return "voucher:" + code + ":redemption:" + strconv.FormatInt(redemptionID, 10)
}

func voucherGrantMetadata(voucher db.VoucherCode, redemptionID int64) (json.RawMessage, error) {
	payload := map[string]interface{}{
		"voucher_id":    voucher.ID,
		"voucher_code":  voucher.Code,
		"voucher_type":  voucherTypeToAPI(voucher.VoucherType),
		"redemption_id": redemptionID,
	}
	if voucher.PlanID.Valid {
		payload["plan_id"] = voucher.PlanID.Int32
	}
	if voucher.FeatureKey.Valid {
		payload["feature_key"] = voucher.FeatureKey.String
	}
	if voucher.CreditAmount.Valid {
		payload["credit_amount"] = voucher.CreditAmount.Int32
	}
	if voucher.DiscountPercent.Valid {
		payload["discount_percent"] = voucher.DiscountPercent.Int32
	}
	payload["applies_to_all_plans"] = voucher.AppliesToAllPlans
	raw, err := json.Marshal(payload)
	if err != nil {
		return nil, err
	}
	return raw, nil
}

func nullTimePtr(value *time.Time) sql.NullTime {
	if value == nil {
		return sql.NullTime{}
	}
	return sql.NullTime{Time: value.UTC(), Valid: true}
}

func nullInt32FromPointer(value *int32) sql.NullInt32 {
	if value == nil {
		return sql.NullInt32{}
	}
	return sql.NullInt32{Int32: *value, Valid: true}
}

func nullInt32ValuePtr(value sql.NullInt32) *int32 {
	if !value.Valid {
		return nil
	}
	v := value.Int32
	return &v
}

func nullTimeValuePtr(value sql.NullTime) *time.Time {
	if !value.Valid {
		return nil
	}
	v := value.Time
	return &v
}
