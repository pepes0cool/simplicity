package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	mockdb "github.com/pepes0cool/simplicity/db/mock"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
	"go.uber.org/mock/gomock"
)

func newVoucherTestServer(t *testing.T, store db.Store) *Server {
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.Default()
	authGroup := router.Group("/", AuthMiddleware(server))
	adminGroup := authGroup.Group("/", RoleMiddleware(db.UserRoleADMIN))

	adminGroup.POST("/api/admin/vouchers", server.createVoucher)
	adminGroup.GET("/api/admin/vouchers", server.listVouchers)
	adminGroup.POST("/api/admin/vouchers/:id/disable", server.disableVoucher)
	adminGroup.POST("/api/admin/vouchers/:id/enable", server.enableVoucher)
	authGroup.POST("/api/vouchers/redeem", server.redeemVoucher)

	server.router = router
	return server
}

func TestCreateVoucherAPI(t *testing.T) {
	admin, _ := randomUser(t)
	admin.Role = db.UserRoleADMIN
	plan := randomPlan()
	plan.ID = 9
	plan.Features = []string{"ai_form_check", "ai_plan_generation"}
	now := time.Now().UTC()

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)

	store.EXPECT().
		GetPlan(gomock.Any(), gomock.Eq(plan.ID)).
		Times(1).
		Return(plan, nil)
	store.EXPECT().
		CreateVoucherCode(gomock.Any(), gomock.Any()).
		Times(1).
		DoAndReturn(func(ctx context.Context, arg db.CreateVoucherCodeParams) (db.VoucherCode, error) {
			require.Equal(t, "PLUS7", arg.Code)
			require.Equal(t, db.VoucherTypeSUBSCRIPTIONTRIAL, arg.VoucherType)
			require.True(t, arg.Active)
			require.Equal(t, int32(1), arg.PerUserLimit)
			require.True(t, arg.PlanID.Valid)
			require.Equal(t, plan.ID, arg.PlanID.Int32)
			require.True(t, arg.DurationDays.Valid)
			require.Equal(t, int32(7), arg.DurationDays.Int32)
			require.True(t, arg.CreatedByUserID.Valid)
			require.Equal(t, admin.ID, arg.CreatedByUserID.Int32)

			return db.VoucherCode{
				ID:              11,
				Code:            arg.Code,
				VoucherType:     arg.VoucherType,
				Active:          arg.Active,
				PerUserLimit:    arg.PerUserLimit,
				DurationDays:    arg.DurationDays,
				PlanID:          arg.PlanID,
				CreatedByUserID: arg.CreatedByUserID,
				CreatedAt:       now,
				UpdatedAt:       now,
			}, nil
		})

	server := newVoucherTestServer(t, store)
	body, err := json.Marshal(gin.H{
		"code":          " plus7 ",
		"voucher_type":  "subscription_trial",
		"plan_id":       plan.ID,
		"duration_days": 7,
	})
	require.NoError(t, err)

	req, err := http.NewRequest(http.MethodPost, "/api/admin/vouchers", bytes.NewReader(body))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, admin.ID, admin.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var response voucherResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &response)
	require.NoError(t, err)
	require.Equal(t, "PLUS7", response.Code)
	require.Equal(t, "subscription_trial", response.VoucherType)
	require.NotNil(t, response.PlanID)
	require.Equal(t, plan.ID, *response.PlanID)
}

func TestCreateSubscriptionDiscountVoucherAPI(t *testing.T) {
	admin, _ := randomUser(t)
	admin.Role = db.UserRoleADMIN
	now := time.Now().UTC()

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		CreateVoucherCode(gomock.Any(), gomock.Any()).
		Times(1).
		DoAndReturn(func(ctx context.Context, arg db.CreateVoucherCodeParams) (db.VoucherCode, error) {
			require.Equal(t, "ADMIN100", arg.Code)
			require.Equal(t, db.VoucherTypeSUBSCRIPTIONDISCOUNT, arg.VoucherType)
			require.True(t, arg.DiscountPercent.Valid)
			require.Equal(t, int32(100), arg.DiscountPercent.Int32)
			require.True(t, arg.AppliesToAllPlans)
			require.False(t, arg.PlanID.Valid)

			return db.VoucherCode{
				ID:                19,
				Code:              arg.Code,
				VoucherType:       arg.VoucherType,
				Active:            arg.Active,
				PerUserLimit:      arg.PerUserLimit,
				DiscountPercent:   arg.DiscountPercent,
				AppliesToAllPlans: arg.AppliesToAllPlans,
				CreatedByUserID:   arg.CreatedByUserID,
				CreatedAt:         now,
				UpdatedAt:         now,
			}, nil
		})

	server := newVoucherTestServer(t, store)
	body, err := json.Marshal(gin.H{
		"code":                 "admin100",
		"voucher_type":         "subscription_discount",
		"discount_percent":     100,
		"applies_to_all_plans": true,
		"per_user_limit":       100,
	})
	require.NoError(t, err)

	req, err := http.NewRequest(http.MethodPost, "/api/admin/vouchers", bytes.NewReader(body))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, admin.ID, admin.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var response voucherResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Equal(t, "subscription_discount", response.VoucherType)
	require.True(t, response.AppliesToAllPlans)
	require.NotNil(t, response.DiscountPercent)
	require.Equal(t, int32(100), *response.DiscountPercent)
}

func TestListVouchersAPI(t *testing.T) {
	admin, _ := randomUser(t)
	admin.Role = db.UserRoleADMIN

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		ListVoucherCodes(gomock.Any(), gomock.Eq(db.ListVoucherCodesParams{Limit: 5, Offset: 0})).
		Times(1).
		Return([]db.VoucherCode{
			{ID: 2, Code: "PLAN3", VoucherType: db.VoucherTypeAICREDITS, Active: true, PerUserLimit: 1, FeatureKey: sql.NullString{String: "ai_plan_generation", Valid: true}, CreditAmount: sql.NullInt32{Int32: 3, Valid: true}, CreatedAt: time.Now().UTC(), UpdatedAt: time.Now().UTC()},
		}, nil)

	server := newVoucherTestServer(t, store)
	req, err := http.NewRequest(http.MethodGet, "/api/admin/vouchers?page_id=1&page_size=5", nil)
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, admin.ID, admin.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response []voucherResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &response)
	require.NoError(t, err)
	require.Len(t, response, 1)
	require.Equal(t, "ai_credits", response[0].VoucherType)
	require.Equal(t, "PLAN3", response[0].Code)
}

func TestDisableVoucherAPI(t *testing.T) {
	admin, _ := randomUser(t)
	admin.Role = db.UserRoleADMIN
	voucher := db.VoucherCode{
		ID:           4,
		Code:         "OFF",
		VoucherType:  db.VoucherTypeFEATUREUNLOCK,
		Active:       true,
		PerUserLimit: 1,
		CreatedAt:    time.Now().UTC(),
		UpdatedAt:    time.Now().UTC(),
	}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetVoucherCode(gomock.Any(), voucher.ID).Times(1).Return(voucher, nil)
	store.EXPECT().
		UpdateVoucherCodeActive(gomock.Any(), db.UpdateVoucherCodeActiveParams{ID: voucher.ID, Active: false}).
		Times(1).
		Return(db.VoucherCode{
			ID:           voucher.ID,
			Code:         voucher.Code,
			VoucherType:  voucher.VoucherType,
			Active:       false,
			PerUserLimit: voucher.PerUserLimit,
			CreatedAt:    voucher.CreatedAt,
			UpdatedAt:    time.Now().UTC(),
		}, nil)

	server := newVoucherTestServer(t, store)
	req, err := http.NewRequest(http.MethodPost, "/api/admin/vouchers/4/disable", nil)
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, admin.ID, admin.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response voucherResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &response)
	require.NoError(t, err)
	require.False(t, response.Active)
}

func TestEnableVoucherAPI(t *testing.T) {
	admin, _ := randomUser(t)
	admin.Role = db.UserRoleADMIN
	voucher := db.VoucherCode{
		ID:           5,
		Code:         "BACKON",
		VoucherType:  db.VoucherTypeFEATUREUNLOCK,
		Active:       false,
		PerUserLimit: 1,
		CreatedAt:    time.Now().UTC(),
		UpdatedAt:    time.Now().UTC(),
	}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetVoucherCode(gomock.Any(), voucher.ID).Times(1).Return(voucher, nil)
	store.EXPECT().
		UpdateVoucherCodeActive(gomock.Any(), db.UpdateVoucherCodeActiveParams{ID: voucher.ID, Active: true}).
		Times(1).
		Return(db.VoucherCode{
			ID:           voucher.ID,
			Code:         voucher.Code,
			VoucherType:  voucher.VoucherType,
			Active:       true,
			PerUserLimit: voucher.PerUserLimit,
			CreatedAt:    voucher.CreatedAt,
			UpdatedAt:    time.Now().UTC(),
		}, nil)

	server := newVoucherTestServer(t, store)
	req, err := http.NewRequest(http.MethodPost, "/api/admin/vouchers/5/enable", nil)
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, admin.ID, admin.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response voucherResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &response)
	require.NoError(t, err)
	require.True(t, response.Active)
}

func TestRedeemVoucherSubscriptionTrialSuccess(t *testing.T) {
	user, _ := randomUser(t)
	plan := randomPlan()
	plan.ID = 12
	plan.Features = []string{"ai_form_check", "ai_plan_generation"}
	now := time.Now().UTC()
	voucher := db.VoucherCode{
		ID:           10,
		Code:         "PLUS2D",
		VoucherType:  db.VoucherTypeSUBSCRIPTIONTRIAL,
		Active:       true,
		PerUserLimit: 1,
		DurationDays: sql.NullInt32{Int32: 2, Valid: true},
		PlanID:       sql.NullInt32{Int32: plan.ID, Valid: true},
		CreatedAt:    now,
		UpdatedAt:    now,
	}
	redemption := db.VoucherRedemption{ID: 21, VoucherID: voucher.ID, UserID: user.ID, RedeemedAt: now, CreatedAt: now}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		ExecTx(gomock.Any(), gomock.Any()).
		Times(1).
		DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error { return fn(store) })
	store.EXPECT().GetVoucherCodeByCodeForUpdate(gomock.Any(), "PLUS2D").Times(1).Return(voucher, nil)
	store.EXPECT().CountVoucherRedemptions(gomock.Any(), voucher.ID).Times(1).Return(int64(0), nil)
	store.EXPECT().CountVoucherRedemptionsByUser(gomock.Any(), db.CountVoucherRedemptionsByUserParams{
		VoucherID: voucher.ID,
		UserID:    user.ID,
	}).Times(1).Return(int64(0), nil)
	store.EXPECT().CreateVoucherRedemption(gomock.Any(), gomock.Any()).Times(1).Return(redemption, nil)
	store.EXPECT().GetPlan(gomock.Any(), plan.ID).Times(1).Return(plan, nil)
	store.EXPECT().CreateFeatureEntitlementGrant(gomock.Any(), gomock.Any()).Times(2).DoAndReturn(
		func(ctx context.Context, arg db.CreateFeatureEntitlementGrantParams) (db.FeatureEntitlementGrant, error) {
			require.Equal(t, user.ID, arg.UserID)
			require.True(t, arg.VoucherRedemptionID.Valid)
			require.Equal(t, redemption.ID, arg.VoucherRedemptionID.Int64)
			require.Equal(t, db.EntitlementSourceTypeVOUCHER, arg.SourceType)
			require.True(t, arg.ExpiresAt.Valid)
			return db.FeatureEntitlementGrant{
				FeatureMachineName:  arg.FeatureMachineName,
				SourceType:          arg.SourceType,
				SourceReference:     arg.SourceReference,
				VoucherRedemptionID: arg.VoucherRedemptionID,
			}, nil
		},
	)

	server := newVoucherTestServer(t, store)
	body, err := json.Marshal(gin.H{"code": "plus2d"})
	require.NoError(t, err)
	req, err := http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response redeemVoucherResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &response)
	require.NoError(t, err)
	require.Equal(t, redemption.ID, response.RedemptionID)
	require.Equal(t, "subscription_trial", response.Voucher.VoucherType)
	require.Len(t, response.GrantedFeatureUnlocks, 2)
	require.Len(t, response.GrantedCredits, 0)
}

func TestRedeemVoucherFeatureUnlockSuccess(t *testing.T) {
	user, _ := randomUser(t)
	now := time.Now().UTC()
	voucher := db.VoucherCode{
		ID:            14,
		Code:          "FORM48",
		VoucherType:   db.VoucherTypeFEATUREUNLOCK,
		Active:        true,
		PerUserLimit:  1,
		DurationHours: sql.NullInt32{Int32: 48, Valid: true},
		FeatureKey:    sql.NullString{String: "ai_form_check", Valid: true},
		CreatedAt:     now,
		UpdatedAt:     now,
	}
	redemption := db.VoucherRedemption{ID: 24, VoucherID: voucher.ID, UserID: user.ID, RedeemedAt: now, CreatedAt: now}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).Times(1).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error { return fn(store) })
	store.EXPECT().GetVoucherCodeByCodeForUpdate(gomock.Any(), "FORM48").Times(1).Return(voucher, nil)
	store.EXPECT().CountVoucherRedemptions(gomock.Any(), voucher.ID).Times(1).Return(int64(0), nil)
	store.EXPECT().CountVoucherRedemptionsByUser(gomock.Any(), gomock.Any()).Times(1).Return(int64(0), nil)
	store.EXPECT().CreateVoucherRedemption(gomock.Any(), gomock.Any()).Times(1).Return(redemption, nil)
	store.EXPECT().CreateFeatureEntitlementGrant(gomock.Any(), gomock.Any()).Times(1).Return(db.FeatureEntitlementGrant{}, nil)

	server := newVoucherTestServer(t, store)
	body, _ := json.Marshal(gin.H{"code": "FORM48"})
	req, _ := http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response redeemVoucherResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Len(t, response.GrantedFeatureUnlocks, 1)
	require.Equal(t, "ai_form_check", response.GrantedFeatureUnlocks[0].FeatureKey)
	require.NotNil(t, response.GrantedFeatureUnlocks[0].ExpiresAt)
}

func TestRedeemVoucherCreditsSuccess(t *testing.T) {
	user, _ := randomUser(t)
	now := time.Now().UTC()
	voucher := db.VoucherCode{
		ID:           16,
		Code:         "PLAN3",
		VoucherType:  db.VoucherTypeAICREDITS,
		Active:       true,
		PerUserLimit: 1,
		FeatureKey:   sql.NullString{String: "ai_plan_generation", Valid: true},
		CreditAmount: sql.NullInt32{Int32: 3, Valid: true},
		CreatedAt:    now,
		UpdatedAt:    now,
	}
	redemption := db.VoucherRedemption{ID: 26, VoucherID: voucher.ID, UserID: user.ID, RedeemedAt: now, CreatedAt: now}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).Times(1).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error { return fn(store) })
	store.EXPECT().GetVoucherCodeByCodeForUpdate(gomock.Any(), "PLAN3").Times(1).Return(voucher, nil)
	store.EXPECT().CountVoucherRedemptions(gomock.Any(), voucher.ID).Times(1).Return(int64(0), nil)
	store.EXPECT().CountVoucherRedemptionsByUser(gomock.Any(), gomock.Any()).Times(1).Return(int64(0), nil)
	store.EXPECT().CreateVoucherRedemption(gomock.Any(), gomock.Any()).Times(1).Return(redemption, nil)
	store.EXPECT().CreateFeatureCreditGrant(gomock.Any(), gomock.Any()).Times(1).DoAndReturn(
		func(ctx context.Context, arg db.CreateFeatureCreditGrantParams) (db.FeatureCreditGrant, error) {
			require.Equal(t, int32(3), arg.TotalCredits)
			require.Equal(t, int32(3), arg.RemainingCredits)
			require.True(t, arg.VoucherRedemptionID.Valid)
			require.Equal(t, redemption.ID, arg.VoucherRedemptionID.Int64)
			return db.FeatureCreditGrant{}, nil
		},
	)

	server := newVoucherTestServer(t, store)
	body, _ := json.Marshal(gin.H{"code": "plan3"})
	req, _ := http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response redeemVoucherResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Len(t, response.GrantedCredits, 1)
	require.Equal(t, "ai_plan_generation", response.GrantedCredits[0].FeatureKey)
	require.Equal(t, int32(3), response.GrantedCredits[0].CreditAmount)
}

func TestRedeemVoucherExpired(t *testing.T) {
	user, _ := randomUser(t)
	voucher := db.VoucherCode{
		ID:           30,
		Code:         "OLD",
		VoucherType:  db.VoucherTypeFEATUREUNLOCK,
		Active:       true,
		PerUserLimit: 1,
		ExpiresAt:    sql.NullTime{Time: time.Now().UTC().Add(-time.Hour), Valid: true},
	}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).Times(1).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error { return fn(store) })
	store.EXPECT().GetVoucherCodeByCodeForUpdate(gomock.Any(), "OLD").Times(1).Return(voucher, nil)

	server := newVoucherTestServer(t, store)
	body, _ := json.Marshal(gin.H{"code": "old"})
	req, _ := http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusConflict, recorder.Code)
}

func TestRedeemVoucherInactive(t *testing.T) {
	user, _ := randomUser(t)
	voucher := db.VoucherCode{
		ID:           31,
		Code:         "OFF",
		VoucherType:  db.VoucherTypeFEATUREUNLOCK,
		Active:       false,
		PerUserLimit: 1,
	}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).Times(1).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error { return fn(store) })
	store.EXPECT().GetVoucherCodeByCodeForUpdate(gomock.Any(), "OFF").Times(1).Return(voucher, nil)

	server := newVoucherTestServer(t, store)
	body, _ := json.Marshal(gin.H{"code": "OFF"})
	req, _ := http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusConflict, recorder.Code)
}

func TestRedeemVoucherMaxRedemptionsReached(t *testing.T) {
	user, _ := randomUser(t)
	voucher := db.VoucherCode{
		ID:             32,
		Code:           "LIMIT",
		VoucherType:    db.VoucherTypeFEATUREUNLOCK,
		Active:         true,
		PerUserLimit:   1,
		MaxRedemptions: sql.NullInt32{Int32: 1, Valid: true},
	}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).Times(1).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error { return fn(store) })
	store.EXPECT().GetVoucherCodeByCodeForUpdate(gomock.Any(), "LIMIT").Times(1).Return(voucher, nil)
	store.EXPECT().CountVoucherRedemptions(gomock.Any(), voucher.ID).Times(1).Return(int64(1), nil)

	server := newVoucherTestServer(t, store)
	body, _ := json.Marshal(gin.H{"code": "LIMIT"})
	req, _ := http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusConflict, recorder.Code)
}

func TestRedeemVoucherPerUserLimitReached(t *testing.T) {
	user, _ := randomUser(t)
	voucher := db.VoucherCode{
		ID:           33,
		Code:         "ONCE",
		VoucherType:  db.VoucherTypeFEATUREUNLOCK,
		Active:       true,
		PerUserLimit: 1,
	}

	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).Times(1).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error { return fn(store) })
	store.EXPECT().GetVoucherCodeByCodeForUpdate(gomock.Any(), "ONCE").Times(1).Return(voucher, nil)
	store.EXPECT().CountVoucherRedemptions(gomock.Any(), voucher.ID).Times(1).Return(int64(0), nil)
	store.EXPECT().CountVoucherRedemptionsByUser(gomock.Any(), db.CountVoucherRedemptionsByUserParams{
		VoucherID: voucher.ID,
		UserID:    user.ID,
	}).Times(1).Return(int64(1), nil)

	server := newVoucherTestServer(t, store)
	body, _ := json.Marshal(gin.H{"code": "ONCE"})
	req, _ := http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusConflict, recorder.Code)
}

func TestRedeemSubscriptionDiscountVoucherReturnsConflict(t *testing.T) {
	user, _ := randomUser(t)
	now := time.Now().UTC()
	voucher := db.VoucherCode{
		ID:                41,
		Code:              "ADMIN100",
		VoucherType:       db.VoucherTypeSUBSCRIPTIONDISCOUNT,
		Active:            true,
		PerUserLimit:      100,
		DiscountPercent:   sql.NullInt32{Int32: 100, Valid: true},
		AppliesToAllPlans: true,
		CreatedAt:         now,
		UpdatedAt:         now,
	}
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(gomock.Any(), gomock.Any()).Times(1).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().GetVoucherCodeByCodeForUpdate(gomock.Any(), "ADMIN100").Times(1).Return(voucher, nil)
	store.EXPECT().CountVoucherRedemptions(gomock.Any(), voucher.ID).Times(1).Return(int64(0), nil)
	store.EXPECT().CountVoucherRedemptionsByUser(gomock.Any(), db.CountVoucherRedemptionsByUserParams{
		VoucherID: voucher.ID,
		UserID:    user.ID,
	}).Times(1).Return(int64(0), nil)

	server := newVoucherTestServer(t, store)
	body, _ := json.Marshal(gin.H{"code": "ADMIN100"})
	req, _ := http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusConflict, recorder.Code)
}
