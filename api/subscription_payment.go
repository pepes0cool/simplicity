package api

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"math"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	payos "github.com/payOSHQ/payos-lib-golang"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	payment2 "github.com/pepes0cool/simplicity/payment"
	"github.com/pepes0cool/simplicity/token"
)

var (
	errAlreadySubscribed = errors.New("you already have an active subscription for this plan")
)

const CURRENT_PAYMENT_PROVIDER = "VNPAY"
const (
	checkoutSessionTTL  = 30 * time.Minute
	checkoutCurrency    = "VND"
	planCatalogCurrency = "USD"
)

type exchangeRateResponse struct {
	Rates map[string]float64 `json:"rates"`
}

func (server *Server) getUsdToVndRate(ctx context.Context) float64 {
	const fallbackRate = 25400.0
	const cacheKey = "currency:usd_to_vnd"

	if server.Cloud == nil {
		return fallbackRate
	}

	// Try to get from Redis
	if server.Cloud.redis != nil {
		cachedRate, err := server.Cloud.redis.Get(ctx, cacheKey).Float64()
		if err == nil && cachedRate > 0 {
			return cachedRate
		}
	}

	// Fetch from external API
	client := &http.Client{Timeout: 5 * time.Second}
	resp, err := client.Get("https://open.er-api.com/v6/latest/USD")
	if err != nil {
		return fallbackRate
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return fallbackRate
	}

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return fallbackRate
	}

	var result exchangeRateResponse
	if err := json.Unmarshal(body, &result); err != nil {
		return fallbackRate
	}

	rate, ok := result.Rates["VND"]
	if !ok || rate <= 0 {
		return fallbackRate
	}

	// Save to Redis (cache for 12 hours)
	if server.Cloud.redis != nil {
		server.Cloud.redis.Set(ctx, cacheKey, rate, 12*time.Hour)
	}

	return rate
}

type createCheckoutRequest struct {
	PlanID          int32  `json:"plan_id" binding:"required,min=1"`
	PaymentProvider string `json:"payment_provider" binding:"required,oneof=VNPAY PAYOS"`
	VoucherCode     string `json:"voucher_code"`
}

type checkoutSessionResponse struct {
	PaymentID       int32                   `json:"payment_id"`
	SubscriptionID  int32                   `json:"subscription_id"`
	PaymentProvider string                  `json:"payment_provider"`
	PaymentURL      string                  `json:"payment_url"`
	Amount          float64                 `json:"amount"`
	Currency        string                  `json:"currency"`
	Status          string                  `json:"status"`
	Pricing         checkoutPricingResponse `json:"pricing"`
	ExpiresAt       *time.Time              `json:"expires_at,omitempty"`
	Reused          bool                    `json:"reused"`
}

type checkoutPricingResponse struct {
	CatalogAmount   float64 `json:"catalog_amount"`
	DiscountAmount  float64 `json:"discount_amount"`
	DiscountPercent int32   `json:"discount_percent"`
	FinalAmount     float64 `json:"final_amount"`
	CatalogCurrency string  `json:"catalog_currency"`
	BillingCurrency string  `json:"billing_currency"`
	VoucherApplied  bool    `json:"voucher_applied"`
	VoucherCode     *string `json:"voucher_code,omitempty"`
}

type checkoutPricingDetails struct {
	CatalogAmount   float64
	DiscountAmount  float64
	DiscountPercent int32
	FinalAmount     float64
	CatalogCurrency string
	VoucherCode     string
	VoucherApplied  bool
}

type planPaymentStatusResponse struct {
	PaymentID       *int32     `json:"payment_id,omitempty"`
	PaymentProvider *string    `json:"payment_provider,omitempty"`
	Amount          *float64   `json:"amount,omitempty"`
	Currency        string     `json:"currency,omitempty"`
	Status          *string    `json:"status,omitempty"`
	ExpiresAt       *time.Time `json:"expires_at,omitempty"`
}

type subscriptionStatusQuery struct {
	PlanID int32 `form:"plan_id" binding:"required,min=1"`
}

type subscriptionStatusResponse struct {
	PlanID                int32                     `json:"plan_id"`
	PlanName              string                    `json:"plan_name"`
	BillingCycle          string                    `json:"billing_cycle"`
	SubscriptionID        *int32                    `json:"subscription_id,omitempty"`
	SubscriptionStatus    string                    `json:"subscription_status"`
	Payment               planPaymentStatusResponse `json:"payment"`
	EndDate               *time.Time                `json:"end_date,omitempty"`
	AutoRenew             bool                      `json:"auto_renew"`
	Status                string                    `json:"status"`
	CurrentState          string                    `json:"current_state"`
	HasActiveSubscription bool                      `json:"has_active_subscription"`
	HasPendingCheckout    bool                      `json:"has_pending_checkout"`
	HasPendingRenewal     bool                      `json:"has_pending_renewal"`
	CanRenew              bool                      `json:"can_renew"`
	RenewalRecommended    bool                      `json:"renewal_recommended"`
}

type cancelSubscriptionRequestURI struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

type renewSubscriptionRequestURI struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

type renewSubscriptionRequest struct {
	PaymentProvider string `json:"payment_provider" binding:"required,oneof=VNPAY PAYOS"`
	VoucherCode     string `json:"voucher_code"`
}

type cancelSubscriptionResponse struct {
	SubscriptionID      int32      `json:"subscription_id"`
	Status              string     `json:"status"`
	AutoRenew           bool       `json:"auto_renew"`
	EndDate             *time.Time `json:"end_date,omitempty"`
	CanceledImmediately bool       `json:"canceled_immediately"`
	Message             string     `json:"message"`
}

func (server *Server) createCheckoutSession(ctx *gin.Context) {
	var req createCheckoutRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	authPayload := ctx.MustGet(authorizationPayloadKey).(*token.Payload)
	voucherCode := normalizeVoucherCode(req.VoucherCode)

	// Check if user already has an active subscription for this plan
	_, err := server.store.GetActiveSubscriptionByUserAndPlan(ctx, db.GetActiveSubscriptionByUserAndPlanParams{
		UserID: authPayload.User.ID,
		PlanID: req.PlanID,
	})
	if err == nil {
		fmt.Printf("You already have an active subscription for this plan")
		ctx.JSON(http.StatusConflict, errorResponse(errAlreadySubscribed))
		return
	}
	if err != sql.ErrNoRows {
		log.Printf("[Checkout Error] GetActiveSubscriptionByUserAndPlan failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	now := time.Now().UTC()
	userSubscriptions, err := server.store.ListUserSubscriptions(ctx, authPayload.User.ID)
	if err != nil {
		log.Printf("[Checkout Error] ListUserSubscriptions failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	for _, subscription := range userSubscriptions {
		if subscription.PlanID == req.PlanID {
			continue
		}
		if subscriptionIsCurrentlyActive(subscription.Status, subscription.EndDate, now) {
			ctx.JSON(http.StatusConflict, errorResponse(errors.New("you already have an active subscription")))
			return
		}
	}

	plan, err := server.store.GetPlan(ctx, req.PlanID)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(err))
			return
		}
		log.Printf("[Checkout Error] GetPlan failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	pendingCheckout, pendingErr := server.store.GetLatestPendingCheckoutByUserAndPlan(ctx, db.GetLatestPendingCheckoutByUserAndPlanParams{
		UserID: authPayload.User.ID,
		PlanID: req.PlanID,
	})
	if pendingErr == nil {
		if voucherCode == "" && isPendingCheckoutReusable(pendingCheckout, req.PaymentProvider, now) {
			checkoutURL, err := server.buildCheckoutURL(ctx, authPayload, plan, pendingCheckout.PaymentID, pendingCheckout.Amount, pendingCheckout.PaymentMethod, ctx.ClientIP())
			if err != nil {
				log.Printf("[Checkout Error] Reusing pending checkout failed: %v", err)
				ctx.JSON(http.StatusInternalServerError, errorResponse(err))
				return
			}
			ctx.JSON(http.StatusOK, checkoutSessionResponse{
				PaymentID:       pendingCheckout.PaymentID,
				SubscriptionID:  pendingCheckout.SubscriptionID,
				PaymentProvider: pendingCheckout.PaymentMethod,
				PaymentURL:      checkoutURL,
				Amount:          pendingCheckout.Amount,
				Currency:        checkoutCurrency,
				Status:          "PENDING",
				Pricing:         checkoutPricingResponseFromPendingRow(pendingCheckout, ""),
				ExpiresAt:       checkoutExpiresAt(pendingCheckout.PaymentCreatedAt),
				Reused:          true,
			})
			return
		}

		if err := server.cancelPendingCheckoutByIDs(ctx, pendingCheckout.SubscriptionID, pendingCheckout.PaymentID); err != nil {
			log.Printf("[Checkout Error] cancelPendingCheckoutByIDs failed: %v", err)
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
	} else if !errors.Is(pendingErr, sql.ErrNoRows) {
		log.Printf("[Checkout Error] GetLatestPendingCheckoutByUserAndPlan failed: %v", pendingErr)
		ctx.JSON(http.StatusInternalServerError, errorResponse(pendingErr))
		return
	}

	// Create pending subscription and payment within a transaction
	var payment db.Payment
	var subscription db.Subscription
	usdToVndRate := server.getUsdToVndRate(ctx)
	catalogVndAmount := calculateCatalogCheckoutAmount(plan, usdToVndRate)
	pricing := defaultCheckoutPricing(catalogVndAmount, plan.Currency)

	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		var txErr error
		if voucherCode != "" {
			voucher, txErr := q.GetVoucherCodeByCodeForUpdate(ctx, voucherCode)
			if txErr != nil {
				return txErr
			}
			if txErr = validateSubscriptionDiscountVoucher(voucher, plan.ID, authPayload.User.ID, now); txErr != nil {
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
				UserID:    authPayload.User.ID,
			})
			if txErr != nil {
				return txErr
			}
			if userRedemptions >= int64(voucher.PerUserLimit) {
				return errVoucherPerUserLimitReached
			}

			pricing = calculateDiscountedCheckoutPricing(catalogVndAmount, plan.Currency, voucher, voucherCode)

			subscription, txErr = q.CreateSubscription(ctx, db.CreateSubscriptionParams{
				UserID:    authPayload.User.ID,
				PlanID:    plan.ID,
				Status:    db.SubscriptionStatusPENDING,
				AutoRenew: pricing.FinalAmount > 0 && plan.BillingCycle != "LIFETIME",
			})
			if txErr != nil {
				return txErr
			}

			paymentMethod := req.PaymentProvider
			paymentStatus := db.PaymentStatusPENDING
			if pricing.FinalAmount == 0 {
				paymentMethod = "VOUCHER"
				paymentStatus = db.PaymentStatusCOMPLETED
			}

			payment, txErr = q.CreatePayment(ctx, db.CreatePaymentParams{
				SubscriptionID: subscription.ID,
				Amount:         pricing.FinalAmount,
				PaymentMethod:  paymentMethod,
				Status:         paymentStatus,
			})
			if txErr != nil {
				return txErr
			}

			payment, txErr = q.UpdatePaymentCheckoutPricing(ctx, db.UpdatePaymentCheckoutPricingParams{
				ID:              payment.ID,
				VoucherID:       sql.NullInt64{Int64: voucher.ID, Valid: true},
				CatalogAmount:   pricing.CatalogAmount,
				DiscountAmount:  pricing.DiscountAmount,
				DiscountPercent: pricing.DiscountPercent,
			})
			if txErr != nil {
				return txErr
			}

			if pricing.FinalAmount == 0 {
				if _, txErr = q.CreateVoucherRedemption(ctx, db.CreateVoucherRedemptionParams{
					VoucherID:  voucher.ID,
					UserID:     authPayload.User.ID,
					RedeemedAt: now,
				}); txErr != nil {
					return txErr
				}

				return activateSubscriptionTx(ctx, q, subscription, plan, payment, false, now)
			}

			if _, txErr = q.CreateVoucherCheckoutReservation(ctx, db.CreateVoucherCheckoutReservationParams{
				VoucherID:  voucher.ID,
				UserID:     authPayload.User.ID,
				RedeemedAt: now,
				Status:     "PENDING",
				PaymentID:  sql.NullInt32{Int32: payment.ID, Valid: true},
			}); txErr != nil {
				return txErr
			}

			return nil
		}

		subscription, txErr = q.CreateSubscription(ctx, db.CreateSubscriptionParams{
			UserID:    authPayload.User.ID,
			PlanID:    plan.ID,
			Status:    db.SubscriptionStatusPENDING,
			AutoRenew: plan.BillingCycle != "LIFETIME",
		})
		if txErr != nil {
			return txErr
		}

		payment, txErr = q.CreatePayment(ctx, db.CreatePaymentParams{
			SubscriptionID: subscription.ID,
			Amount:         catalogVndAmount,
			PaymentMethod:  req.PaymentProvider,
			Status:         db.PaymentStatusPENDING,
		})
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
			errors.Is(err, errVoucherCheckoutOnly),
			errors.Is(err, errVoucherWrongType),
			errors.Is(err, errVoucherPlanMismatch):
			ctx.JSON(http.StatusConflict, errorResponse(err))
		default:
			log.Printf("[Checkout Error] Create checkout transaction failed: %v", err)
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		}
		return
	}

	if voucherCode != "" {
		if pricing.FinalAmount == 0 {
			server.notifySubscriptionActivated(ctx, authPayload.User.ID, plan, subscription.ID)
			ctx.JSON(http.StatusOK, checkoutSessionResponse{
				PaymentID:       payment.ID,
				SubscriptionID:  subscription.ID,
				PaymentProvider: payment.PaymentMethod,
				PaymentURL:      "",
				Amount:          payment.Amount,
				Currency:        checkoutCurrency,
				Status:          "COMPLETED",
				Pricing:         pricing.toResponse(),
				Reused:          false,
			})
			return
		}
	}

	checkoutURL, err := server.buildCheckoutURL(ctx, authPayload, plan, payment.ID, payment.Amount, req.PaymentProvider, ctx.ClientIP())
	if err != nil {
		log.Printf("[Checkout Error] buildCheckoutURL failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, checkoutSessionResponse{
		PaymentID:       payment.ID,
		SubscriptionID:  subscription.ID,
		PaymentProvider: req.PaymentProvider,
		PaymentURL:      checkoutURL,
		Amount:          payment.Amount,
		Currency:        checkoutCurrency,
		Status:          "PENDING",
		Pricing:         pricing.toResponse(),
		ExpiresAt:       checkoutExpiresAt(payment.CreatedAt),
		Reused:          false,
	})
}

func (server *Server) renewSubscription(ctx *gin.Context) {
	var uriReq renewSubscriptionRequestURI
	if err := ctx.ShouldBindUri(&uriReq); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var req renewSubscriptionRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	subscription, err := server.store.GetSubscription(ctx, uriReq.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("subscription not found")))
			return
		}
		log.Printf("[Checkout Error] GetSubscription failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if subscription.UserID != payload.User.ID {
		ctx.JSON(http.StatusForbidden, errorResponse(errors.New("subscription does not belong to the authenticated user")))
		return
	}

	plan, err := server.store.GetPlan(ctx, subscription.PlanID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("plan not found")))
			return
		}
		log.Printf("[Checkout Error] GetPlan failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	now := time.Now().UTC()
	if !subscriptionCanRenew(plan, subscription.Status, subscription.EndDate, now) {
		ctx.JSON(http.StatusConflict, errorResponse(errors.New("this subscription cannot be renewed")))
		return
	}

	voucherCode := normalizeVoucherCode(req.VoucherCode)
	payments, err := server.store.ListPaymentsBySubscription(ctx, subscription.ID)
	if err != nil {
		log.Printf("[Checkout Error] ListPaymentsBySubscription failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	if voucherCode == "" {
		if reusable := findReusablePendingRenewalPayment(payments, req.PaymentProvider, now); reusable != nil {
			checkoutURL, urlErr := server.buildCheckoutURL(ctx, payload, plan, reusable.ID, reusable.Amount, reusable.PaymentMethod, ctx.ClientIP())
			if urlErr != nil {
				log.Printf("[Checkout Error] Reusing pending renewal checkout failed: %v", urlErr)
				ctx.JSON(http.StatusInternalServerError, errorResponse(urlErr))
				return
			}
			ctx.JSON(http.StatusOK, checkoutSessionResponse{
				PaymentID:       reusable.ID,
				SubscriptionID:  subscription.ID,
				PaymentProvider: reusable.PaymentMethod,
				PaymentURL:      checkoutURL,
				Amount:          reusable.Amount,
				Currency:        checkoutCurrency,
				Status:          "PENDING",
				Pricing:         checkoutPricingResponseFromPayment(*reusable, ""),
				ExpiresAt:       checkoutExpiresAt(reusable.CreatedAt),
				Reused:          true,
			})
			return
		}
	}

	for _, payment := range payments {
		if payment.Status != db.PaymentStatusPENDING {
			continue
		}
		if payment.VoucherID.Valid || payment.DiscountPercent > 0 || payment.DiscountAmount > 0 {
			if _, err := server.store.CancelVoucherRedemptionsByPaymentID(ctx, sql.NullInt32{Int32: payment.ID, Valid: true}); err != nil {
				log.Printf("[Checkout Error] CancelVoucherRedemptionsByPaymentID failed: %v", err)
				ctx.JSON(http.StatusInternalServerError, errorResponse(err))
				return
			}
		}
		if _, err := server.store.UpdatePayment(ctx, db.UpdatePaymentParams{
			ID: payment.ID,
			Status: db.NullPaymentStatus{
				PaymentStatus: db.PaymentStatusFAILED,
				Valid:         true,
			},
		}); err != nil {
			log.Printf("[Checkout Error] UpdatePayment status to FAILED failed: %v", err)
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
	}

	usdToVndRate := server.getUsdToVndRate(ctx)
	catalogVndAmount := calculateCatalogCheckoutAmount(plan, usdToVndRate)
	autoRenew := plan.BillingCycle != "LIFETIME" && subscription.AutoRenew
	var paymentRow db.Payment
	pricing := defaultCheckoutPricing(catalogVndAmount, plan.Currency)

	if voucherCode != "" {
		err = server.store.ExecTx(ctx, func(q db.Querier) error {
			voucher, txErr := q.GetVoucherCodeByCodeForUpdate(ctx, voucherCode)
			if txErr != nil {
				return txErr
			}
			if txErr = validateSubscriptionDiscountVoucher(voucher, plan.ID, payload.User.ID, now); txErr != nil {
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

			pricing = calculateDiscountedCheckoutPricing(catalogVndAmount, plan.Currency, voucher, voucherCode)
			paymentMethod := req.PaymentProvider
			paymentStatus := db.PaymentStatusPENDING
			if pricing.FinalAmount == 0 {
				paymentMethod = "VOUCHER"
				paymentStatus = db.PaymentStatusCOMPLETED
			}

			paymentRow, txErr = q.CreatePayment(ctx, db.CreatePaymentParams{
				SubscriptionID: subscription.ID,
				Amount:         pricing.FinalAmount,
				PaymentMethod:  paymentMethod,
				Status:         paymentStatus,
			})
			if txErr != nil {
				return txErr
			}

			paymentRow, txErr = q.UpdatePaymentCheckoutPricing(ctx, db.UpdatePaymentCheckoutPricingParams{
				ID:              paymentRow.ID,
				VoucherID:       sql.NullInt64{Int64: voucher.ID, Valid: true},
				CatalogAmount:   pricing.CatalogAmount,
				DiscountAmount:  pricing.DiscountAmount,
				DiscountPercent: pricing.DiscountPercent,
			})
			if txErr != nil {
				return txErr
			}

			if pricing.FinalAmount == 0 {
				if _, txErr = q.CreateVoucherRedemption(ctx, db.CreateVoucherRedemptionParams{
					VoucherID:  voucher.ID,
					UserID:     payload.User.ID,
					RedeemedAt: now,
				}); txErr != nil {
					return txErr
				}

				return activateSubscriptionTx(ctx, q, subscription, plan, paymentRow, autoRenew, now)
			}

			if _, txErr = q.CreateVoucherCheckoutReservation(ctx, db.CreateVoucherCheckoutReservationParams{
				VoucherID:  voucher.ID,
				UserID:     payload.User.ID,
				RedeemedAt: now,
				Status:     "PENDING",
				PaymentID:  sql.NullInt32{Int32: paymentRow.ID, Valid: true},
			}); txErr != nil {
				return txErr
			}

			return nil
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
				errors.Is(err, errVoucherCheckoutOnly),
				errors.Is(err, errVoucherWrongType),
				errors.Is(err, errVoucherPlanMismatch):
				ctx.JSON(http.StatusConflict, errorResponse(err))
			default:
				log.Printf("[Checkout Error] ExecTx for voucher failed: %v", err)
				ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			}
			return
		}

		if pricing.FinalAmount == 0 {
			server.notifySubscriptionRenewed(ctx, payload.User.ID, plan, subscription.ID)
			ctx.JSON(http.StatusOK, checkoutSessionResponse{
				PaymentID:       paymentRow.ID,
				SubscriptionID:  subscription.ID,
				PaymentProvider: paymentRow.PaymentMethod,
				PaymentURL:      "",
				Amount:          paymentRow.Amount,
				Currency:        checkoutCurrency,
				Status:          "COMPLETED",
				Pricing:         pricing.toResponse(),
				Reused:          false,
			})
			return
		}
	}

	paymentRow, err = server.store.CreatePayment(ctx, db.CreatePaymentParams{
		SubscriptionID: subscription.ID,
		Amount:         catalogVndAmount,
		PaymentMethod:  req.PaymentProvider,
		Status:         db.PaymentStatusPENDING,
	})
	if err != nil {
		log.Printf("[Checkout Error] CreatePayment failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	checkoutURL, err := server.buildCheckoutURL(ctx, payload, plan, paymentRow.ID, paymentRow.Amount, req.PaymentProvider, ctx.ClientIP())
	if err != nil {
		log.Printf("[Checkout Error] buildCheckoutURL failed: %v", err)
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, checkoutSessionResponse{
		PaymentID:       paymentRow.ID,
		SubscriptionID:  subscription.ID,
		PaymentProvider: req.PaymentProvider,
		PaymentURL:      checkoutURL,
		Amount:          paymentRow.Amount,
		Currency:        checkoutCurrency,
		Status:          "PENDING",
		Pricing:         pricing.toResponse(),
		ExpiresAt:       checkoutExpiresAt(paymentRow.CreatedAt),
		Reused:          false,
	})
}

func (server *Server) handleVNPayIPN(ctx *gin.Context) {
	// Parse query parameters into map
	queryParams := make(map[string]string)
	for k, v := range ctx.Request.URL.Query() {
		if len(v) > 0 {
			queryParams[k] = v[0]
		}
	}

	ipnResult, err := server.paymentService.VNPay.ProcessIPN(queryParams)
	if err != nil {
		ctx.JSON(http.StatusOK, gin.H{
			"RspCode": "99",
			"Message": "Unknown error",
		})
		return
	}

	if ipnResult.ResponseCode == "97" {
		ctx.JSON(http.StatusOK, gin.H{
			"RspCode": "97",
			"Message": "Invalid signature",
		})
		return
	}

	payment, err := server.store.GetPayment(ctx, ipnResult.PaymentID)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusOK, gin.H{
				"RspCode": "01",
				"Message": "Order not found",
			})
			return
		}
		ctx.JSON(http.StatusOK, gin.H{
			"RspCode": "99",
			"Message": "Database error",
		})
		return
	}

	if payment.Status != db.PaymentStatusPENDING {
		ctx.JSON(http.StatusOK, gin.H{
			"RspCode": "02",
			"Message": "Order already confirmed",
		})
		return
	}

	// Validate amount
	vnpAmountStr := queryParams["vnp_Amount"]
	// The amount from VNPAY is multiplied by 100
	vnpAmount, _ := strconv.ParseFloat(vnpAmountStr, 64)
	if vnpAmount/100 != payment.Amount {
		ctx.JSON(http.StatusOK, gin.H{
			"RspCode": "04",
			"Message": "Invalid amount",
		})
		return
	}

	err = server.processPaymentCompletion(ctx, payment, ipnResult.IsSuccess, ipnResult.GatewayTransactionID)

	if err != nil {
		ctx.JSON(http.StatusOK, gin.H{
			"RspCode": "99",
			"Message": "Unknown error",
		})
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"RspCode": "00",
		"Message": "Confirm Success",
	})
}

func (server *Server) processPaymentCompletion(ctx context.Context, payment db.Payment, isSuccess bool, gatewayTransactionID string) error {
	var newPaymentStatus db.PaymentStatus
	if isSuccess {
		newPaymentStatus = db.PaymentStatusCOMPLETED
	} else {
		newPaymentStatus = db.PaymentStatusFAILED
	}

	var subscription db.Subscription
	var plan db.Plan
	renewalFlow := false

	err := server.store.ExecTx(ctx, func(q db.Querier) error {
		_, txErr := q.UpdatePayment(ctx, db.UpdatePaymentParams{
			ID: payment.ID,
			Status: db.NullPaymentStatus{
				PaymentStatus: newPaymentStatus,
				Valid:         true,
			},
			GatewayTransactionID: sql.NullString{
				String: gatewayTransactionID,
				Valid:  true,
			},
		})
		if txErr != nil {
			return txErr
		}

		subscription, txErr = q.GetSubscription(ctx, payment.SubscriptionID)
		if txErr != nil {
			return txErr
		}
		plan, txErr = q.GetPlan(ctx, subscription.PlanID)
		if txErr != nil {
			return txErr
		}
		renewalFlow = subscription.Status == db.SubscriptionStatusACTIVE || subscription.Status == db.SubscriptionStatusEXPIRED

		if isSuccess {
			if payment.VoucherID.Valid || payment.DiscountPercent > 0 || payment.DiscountAmount > 0 {
				if _, txErr = q.CompleteVoucherRedemptionsByPaymentID(ctx, sql.NullInt32{Int32: payment.ID, Valid: true}); txErr != nil {
					return txErr
				}
			}
			now := time.Now().UTC()
			autoRenew := plan.BillingCycle != "LIFETIME" && subscription.AutoRenew
			if subscription.Status == db.SubscriptionStatusPENDING {
				autoRenew = plan.BillingCycle != "LIFETIME"
			}
			if txErr = activateSubscriptionTx(ctx, q, subscription, plan, payment, autoRenew, now); txErr != nil {
				return txErr
			}
		} else {
			if payment.VoucherID.Valid || payment.DiscountPercent > 0 || payment.DiscountAmount > 0 {
				if _, txErr = q.CancelVoucherRedemptionsByPaymentID(ctx, sql.NullInt32{Int32: payment.ID, Valid: true}); txErr != nil {
					return txErr
				}
			}
		}
		if !isSuccess && subscription.Status == db.SubscriptionStatusPENDING {
			_, txErr := q.UpdateSubscription(ctx, db.UpdateSubscriptionParams{
				ID: payment.SubscriptionID,
				Status: db.NullSubscriptionStatus{
					SubscriptionStatus: db.SubscriptionStatusCANCELED,
					Valid:              true,
				},
			})
			if txErr != nil {
				return txErr
			}
		}
		return nil
	})
	if err != nil {
		return err
	}

	if isSuccess {
		if renewalFlow {
			server.notifySubscriptionRenewed(ctx, subscription.UserID, plan, subscription.ID)
		} else {
			server.notifySubscriptionActivated(ctx, subscription.UserID, plan, subscription.ID)
		}
	}
	return nil
}

func (server *Server) handlePayOSWebhook(ctx *gin.Context) {
	var webhookData payos.WebhookType
	if err := ctx.ShouldBindJSON(&webhookData); err != nil {
		ctx.JSON(http.StatusOK, gin.H{"success": false, "message": "Invalid webhook payload format"})
		return
	}

	data, err := server.paymentService.PayOS.VerifyWebhook(webhookData)
	if err != nil {
		ctx.JSON(http.StatusOK, gin.H{"success": false, "message": "Invalid signature"})
		return
	}

	paymentID := int32(data.OrderCode)
	payment, err := server.store.GetPayment(ctx, paymentID)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusOK, gin.H{"success": false, "message": "Order not found"})
			return
		}
		ctx.JSON(http.StatusOK, gin.H{"success": false, "message": "Database error"})
		return
	}

	if payment.Status != db.PaymentStatusPENDING {
		ctx.JSON(http.StatusOK, gin.H{"success": false, "message": "Order already confirmed"})
		return
	}

	if float64(data.Amount) != payment.Amount {
		ctx.JSON(http.StatusOK, gin.H{"success": false, "message": "Invalid amount"})
		return
	}

	isSuccess := data.Code == "00"
	err = server.processPaymentCompletion(ctx, payment, isSuccess, data.Reference)
	if err != nil {
		ctx.JSON(http.StatusOK, gin.H{"success": false, "message": "Unknown error"})
		return
	}

	ctx.JSON(http.StatusOK, gin.H{"success": true, "message": "Success"})
}

func (server *Server) cancelSubscription(ctx *gin.Context) {
	var req cancelSubscriptionRequestURI
	if err := ctx.ShouldBindUri(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	subscription, err := server.store.GetSubscription(ctx, req.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("subscription not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if subscription.UserID != payload.User.ID {
		ctx.JSON(http.StatusForbidden, errorResponse(errors.New("subscription does not belong to the authenticated user")))
		return
	}

	now := time.Now().UTC()
	var updated db.Subscription
	var message string
	var canceledImmediately bool
	notifyAutoRenewDisabled := false
	var subscriptionPlan db.Plan

	switch {
	case subscription.Status == db.SubscriptionStatusPENDING:
		err = server.store.ExecTx(ctx, func(q db.Querier) error {
			payments, txErr := q.ListPaymentsBySubscription(ctx, subscription.ID)
			if txErr != nil {
				return txErr
			}
			for _, payment := range payments {
				if payment.Status != db.PaymentStatusPENDING {
					continue
				}
				if payment.VoucherID.Valid || payment.DiscountPercent > 0 || payment.DiscountAmount > 0 {
					if _, txErr = q.CancelVoucherRedemptionsByPaymentID(ctx, sql.NullInt32{Int32: payment.ID, Valid: true}); txErr != nil {
						return txErr
					}
				}
				if _, txErr = q.UpdatePayment(ctx, db.UpdatePaymentParams{
					ID: payment.ID,
					Status: db.NullPaymentStatus{
						PaymentStatus: db.PaymentStatusFAILED,
						Valid:         true,
					},
				}); txErr != nil {
					return txErr
				}
			}
			updated, txErr = q.UpdateSubscription(ctx, db.UpdateSubscriptionParams{
				ID: subscription.ID,
				Status: db.NullSubscriptionStatus{
					SubscriptionStatus: db.SubscriptionStatusCANCELED,
					Valid:              true,
				},
				AutoRenew: sql.NullBool{Bool: false, Valid: true},
			})
			return txErr
		})
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		message = "Pending checkout canceled."
		canceledImmediately = true
	case subscription.Status == db.SubscriptionStatusACTIVE && subscription.EndDate.Valid && !subscription.EndDate.Time.After(now):
		updated, err = server.store.UpdateSubscription(ctx, db.UpdateSubscriptionParams{
			ID: subscription.ID,
			Status: db.NullSubscriptionStatus{
				SubscriptionStatus: db.SubscriptionStatusEXPIRED,
				Valid:              true,
			},
			AutoRenew: sql.NullBool{Bool: false, Valid: true},
		})
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		message = "Subscription was already expired."
	case subscription.Status == db.SubscriptionStatusACTIVE:
		if !subscription.AutoRenew {
			updated = subscription
			message = "Auto-renew is already turned off."
			break
		}
		subscriptionPlan, err = server.store.GetPlan(ctx, subscription.PlanID)
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		updated, err = server.store.UpdateSubscription(ctx, db.UpdateSubscriptionParams{
			ID:        subscription.ID,
			AutoRenew: sql.NullBool{Bool: false, Valid: true},
		})
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
		message = "Auto-renew turned off. Your access stays active until the end date."
		notifyAutoRenewDisabled = true
	case subscription.Status == db.SubscriptionStatusCANCELED:
		updated = subscription
		message = "Subscription is already canceled."
	case subscription.Status == db.SubscriptionStatusEXPIRED:
		updated = subscription
		message = "Subscription is already expired."
	default:
		updated = subscription
		message = "Subscription state unchanged."
	}

	response := cancelSubscriptionResponse{
		SubscriptionID:      updated.ID,
		Status:              string(updated.Status),
		AutoRenew:           updated.AutoRenew,
		CanceledImmediately: canceledImmediately,
		Message:             message,
	}
	if updated.EndDate.Valid {
		response.EndDate = &updated.EndDate.Time
	}

	if notifyAutoRenewDisabled {
		server.notifySubscriptionAutoRenewDisabled(ctx, payload.User.ID, subscriptionPlan, updated.ID)
	}

	ctx.JSON(http.StatusOK, response)
}

type userPlanResponse struct {
	ID                       int32                      `json:"id"`
	Name                     string                     `json:"name"`
	Price                    float64                    `json:"price"`
	BillingCycle             string                     `json:"billing_cycle"`
	Features                 []string                   `json:"features"`
	Description              string                     `json:"description"`
	DisplayOrder             int32                      `json:"display_order"`
	HighlightBadge           string                     `json:"highlight_badge"`
	IsActive                 bool                       `json:"is_active"`
	Status                   string                     `json:"status"` // "ACTIVE" or "INACTIVE"
	CurrentState             string                     `json:"current_state"`
	EndDate                  *time.Time                 `json:"end_date,omitempty"`
	Currency                 string                     `json:"currency,omitempty"`
	SubscriptionID           *int32                     `json:"subscription_id,omitempty"`
	LatestSubscriptionStatus *string                    `json:"latest_subscription_status,omitempty"`
	AutoRenew                bool                       `json:"auto_renew"`
	HasPendingRenewal        bool                       `json:"has_pending_renewal"`
	CanRenew                 bool                       `json:"can_renew"`
	RenewalRecommended       bool                       `json:"renewal_recommended"`
	Payment                  *planPaymentStatusResponse `json:"payment,omitempty"`
}

func (server *Server) listUserSubscriptions(ctx *gin.Context) {
	authPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	plans, err := server.store.ListActivePlans(ctx, db.ListActivePlansParams{
		Limit:  100,
		Offset: 0,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	userSubs, err := server.store.ListUserSubscriptions(ctx, authPayload.User.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	now := time.Now().UTC()
	activeSubs := make(map[int32]db.ListUserSubscriptionsRow)
	for _, sub := range userSubs {
		if subscriptionIsCurrentlyActive(sub.Status, sub.EndDate, now) {
			activeSubs[sub.PlanID] = sub
		}
	}

	response := make([]userPlanResponse, len(plans))
	for i, plan := range plans {
		status := "INACTIVE"
		currentState := "INACTIVE"
		var endDate *time.Time
		var subscriptionID *int32
		var latestSubscriptionStatus *string
		autoRenew := false
		hasPendingRenewal := false
		canRenew := false
		renewalRecommended := false
		var payment *planPaymentStatusResponse
		if sub, ok := activeSubs[plan.ID]; ok {
			status = "ACTIVE"
			subscriptionID = pointerToInt32(sub.ID)
			autoRenew = sub.AutoRenew
			if sub.EndDate.Valid {
				endDate = &sub.EndDate.Time
			}
		}

		latest, latestErr := server.store.GetLatestSubscriptionPaymentByUserAndPlan(ctx, db.GetLatestSubscriptionPaymentByUserAndPlanParams{
			UserID: authPayload.User.ID,
			PlanID: plan.ID,
		})
		if latestErr == nil {
			statusResponse := buildSubscriptionStatusResponse(plan, latest)
			subscriptionID = pointerToInt32(latest.SubscriptionID)
			currentStatus := string(latest.SubscriptionStatus)
			latestSubscriptionStatus = &currentStatus
			payment = buildPaymentStatusFromLatestRow(latest)
			status = statusResponse.Status
			currentState = statusResponse.CurrentState
			autoRenew = statusResponse.AutoRenew
			hasPendingRenewal = statusResponse.HasPendingRenewal
			canRenew = statusResponse.CanRenew
			renewalRecommended = statusResponse.RenewalRecommended
			endDate = statusResponse.EndDate
		} else if !errors.Is(latestErr, sql.ErrNoRows) {
			ctx.JSON(http.StatusInternalServerError, errorResponse(latestErr))
			return
		}

		response[i] = userPlanResponse{
			ID:                       plan.ID,
			Name:                     plan.Name,
			Price:                    plan.Price,
			BillingCycle:             plan.BillingCycle,
			Features:                 plan.Features,
			Description:              plan.Description,
			DisplayOrder:             plan.DisplayOrder,
			HighlightBadge:           plan.HighlightBadge,
			IsActive:                 plan.IsActive,
			Status:                   status,
			CurrentState:             currentState,
			EndDate:                  endDate,
			Currency:                 plan.Currency,
			SubscriptionID:           subscriptionID,
			LatestSubscriptionStatus: latestSubscriptionStatus,
			AutoRenew:                autoRenew,
			HasPendingRenewal:        hasPendingRenewal,
			CanRenew:                 canRenew,
			RenewalRecommended:       renewalRecommended,
			Payment:                  payment,
		}
	}

	ctx.JSON(http.StatusOK, response)
}

func (server *Server) getSubscriptionStatus(ctx *gin.Context) {
	var req subscriptionStatusQuery
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	plan, err := server.store.GetPlan(ctx, req.PlanID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, errorResponse(errors.New("plan not found")))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	latest, err := server.store.GetLatestSubscriptionPaymentByUserAndPlan(ctx, db.GetLatestSubscriptionPaymentByUserAndPlanParams{
		UserID: payload.User.ID,
		PlanID: req.PlanID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusOK, subscriptionStatusResponse{
				PlanID:                plan.ID,
				PlanName:              plan.Name,
				BillingCycle:          plan.BillingCycle,
				SubscriptionStatus:    "INACTIVE",
				Payment:               planPaymentStatusResponse{Currency: checkoutCurrency},
				Status:                "INACTIVE",
				CurrentState:          "INACTIVE",
				HasActiveSubscription: false,
				HasPendingCheckout:    false,
				HasPendingRenewal:     false,
				CanRenew:              false,
				RenewalRecommended:    false,
			})
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, buildSubscriptionStatusResponse(plan, latest))
}

func (server *Server) buildCheckoutURL(ctx context.Context, authPayload *token.Payload, plan db.Plan, paymentID int32, amount float64, paymentProvider string, ipAddr string) (string, error) {
	orderInfo := "Payment for Plan: " + plan.Name
	gateway, ok := server.paymentService.Gateways[paymentProvider]
	if !ok {
		log.Printf("[Checkout Error] Unsupported payment provider requested: %s", paymentProvider)
		return "", fmt.Errorf("unsupported payment provider: %s", paymentProvider)
	}

	checkoutReq := payment2.CheckoutRequest{
		PaymentID:  paymentID,
		Amount:     amount,
		OrderInfo:  orderInfo,
		IPAddr:     ipAddr,
		BuyerName:  authPayload.User.FirstName + " " + authPayload.User.LastName,
		BuyerEmail: authPayload.User.Email,
	}
	checkoutResult, err := gateway.CreatePaymentURL(ctx, checkoutReq)
	if err != nil {
		log.Printf("[Checkout Error] Failed to create payment URL for provider %s: %v", paymentProvider, err)
		return "", err
	}
	return checkoutResult.PaymentURL, nil
}

func activateSubscriptionTx(ctx context.Context, q db.Querier, subscription db.Subscription, plan db.Plan, payment db.Payment, autoRenew bool, now time.Time) error {
	billingAnchor := now
	if subscription.EndDate.Valid && subscription.EndDate.Time.After(now) {
		billingAnchor = subscription.EndDate.Time
	}

	endDate := calculateSubscriptionEndDate(plan.BillingCycle, billingAnchor)
	if _, err := q.UpdateSubscription(ctx, db.UpdateSubscriptionParams{
		ID: subscription.ID,
		Status: db.NullSubscriptionStatus{
			SubscriptionStatus: db.SubscriptionStatusACTIVE,
			Valid:              true,
		},
		AutoRenew: sql.NullBool{
			Bool:  autoRenew,
			Valid: true,
		},
		EndDate: sql.NullTime{
			Time:  endDate,
			Valid: true,
		},
	}); err != nil {
		return err
	}

	_, err := q.CreateInvoice(ctx, db.CreateInvoiceParams{
		PaymentID:   payment.ID,
		IssueDate:   sql.NullTime{Time: now, Valid: true},
		TotalAmount: payment.Amount,
		Status:      db.InvoiceStatusPAID,
	})
	return err
}

func findReusablePendingRenewalPayment(payments []db.Payment, requestedProvider string, now time.Time) *db.Payment {
	for _, payment := range payments {
		if payment.Status != db.PaymentStatusPENDING || payment.PaymentMethod != requestedProvider {
			continue
		}
		expiresAt := checkoutExpiresAt(payment.CreatedAt)
		if expiresAt != nil && now.Before(*expiresAt) {
			candidate := payment
			return &candidate
		}
	}
	return nil
}

func validateSubscriptionDiscountVoucher(voucher db.VoucherCode, planID, userID int32, now time.Time) error {
	if err := validateVoucherRedemptionState(voucher, now); err != nil {
		return err
	}
	if voucher.VoucherType != db.VoucherTypeSUBSCRIPTIONDISCOUNT {
		return errVoucherWrongType
	}
	if !voucher.DiscountPercent.Valid || voucher.DiscountPercent.Int32 < 1 || voucher.DiscountPercent.Int32 > 100 {
		return errVoucherInvalidConfig
	}
	if !voucher.AppliesToAllPlans {
		if !voucher.PlanID.Valid || voucher.PlanID.Int32 != planID {
			return errVoucherPlanMismatch
		}
	}
	if voucher.PerUserLimit <= 0 || userID <= 0 {
		return errVoucherInvalidConfig
	}
	return nil
}

func (server *Server) cancelPendingCheckoutByIDs(ctx context.Context, subscriptionID, paymentID int32) error {
	return server.store.ExecTx(ctx, func(q db.Querier) error {
		if _, err := q.CancelVoucherRedemptionsByPaymentID(ctx, sql.NullInt32{Int32: paymentID, Valid: true}); err != nil {
			return err
		}
		if _, err := q.UpdatePayment(ctx, db.UpdatePaymentParams{
			ID: paymentID,
			Status: db.NullPaymentStatus{
				PaymentStatus: db.PaymentStatusFAILED,
				Valid:         true,
			},
		}); err != nil {
			return err
		}

		_, err := q.UpdateSubscription(ctx, db.UpdateSubscriptionParams{
			ID: subscriptionID,
			Status: db.NullSubscriptionStatus{
				SubscriptionStatus: db.SubscriptionStatusCANCELED,
				Valid:              true,
			},
		})
		return err
	})
}

func calculateCatalogCheckoutAmount(plan db.Plan, usdToVndRate float64) float64 {
	if plan.Currency == checkoutCurrency {
		return math.Ceil(plan.Price)
	}
	return math.Ceil(plan.Price * usdToVndRate)
}

func defaultCheckoutPricing(catalogAmount float64, catalogCurrency string) checkoutPricingDetails {
	if catalogCurrency == "" {
		catalogCurrency = planCatalogCurrency
	}
	return checkoutPricingDetails{
		CatalogAmount:   catalogAmount,
		FinalAmount:     catalogAmount,
		CatalogCurrency: catalogCurrency,
	}
}

func calculateDiscountedCheckoutPricing(catalogAmount float64, catalogCurrency string, voucher db.VoucherCode, voucherCode string) checkoutPricingDetails {
	details := defaultCheckoutPricing(catalogAmount, catalogCurrency)
	if !voucher.DiscountPercent.Valid || voucher.DiscountPercent.Int32 <= 0 {
		return details
	}

	details.DiscountPercent = voucher.DiscountPercent.Int32
	details.FinalAmount = math.Round(catalogAmount * float64(100-details.DiscountPercent) / 100)
	if details.FinalAmount < 0 {
		details.FinalAmount = 0
	}
	details.DiscountAmount = catalogAmount - details.FinalAmount
	details.VoucherApplied = true
	details.VoucherCode = voucherCode
	return details
}

func (details checkoutPricingDetails) toResponse() checkoutPricingResponse {
	response := checkoutPricingResponse{
		CatalogAmount:   details.CatalogAmount,
		DiscountAmount:  details.DiscountAmount,
		DiscountPercent: details.DiscountPercent,
		FinalAmount:     details.FinalAmount,
		CatalogCurrency: details.CatalogCurrency,
		BillingCurrency: checkoutCurrency,
		VoucherApplied:  details.VoucherApplied,
	}
	if details.VoucherCode != "" {
		response.VoucherCode = &details.VoucherCode
	}
	return response
}

func checkoutPricingResponseFromPendingRow(pending db.GetLatestPendingCheckoutByUserAndPlanRow, voucherCode string) checkoutPricingResponse {
	details := checkoutPricingDetails{
		CatalogAmount:   pending.CatalogAmount,
		DiscountAmount:  pending.DiscountAmount,
		DiscountPercent: pending.DiscountPercent,
		FinalAmount:     pending.Amount,
		CatalogCurrency: planCatalogCurrency,
		VoucherCode:     voucherCode,
		VoucherApplied:  pending.VoucherID.Valid || pending.DiscountPercent > 0 || pending.DiscountAmount > 0,
	}
	if details.CatalogAmount <= 0 {
		details.CatalogAmount = pending.Amount
	}
	return details.toResponse()
}

func checkoutPricingResponseFromPayment(payment db.Payment, voucherCode string) checkoutPricingResponse {
	details := checkoutPricingDetails{
		CatalogAmount:   payment.CatalogAmount,
		DiscountAmount:  payment.DiscountAmount,
		DiscountPercent: payment.DiscountPercent,
		FinalAmount:     payment.Amount,
		CatalogCurrency: planCatalogCurrency,
		VoucherCode:     voucherCode,
		VoucherApplied:  payment.VoucherID.Valid || payment.DiscountPercent > 0 || payment.DiscountAmount > 0,
	}
	if details.CatalogAmount <= 0 {
		details.CatalogAmount = payment.Amount
	}
	return details.toResponse()
}

func isPendingCheckoutReusable(pending db.GetLatestPendingCheckoutByUserAndPlanRow, requestedProvider string, now time.Time) bool {
	if pending.PaymentMethod != requestedProvider {
		return false
	}
	expiresAt := checkoutExpiresAt(pending.PaymentCreatedAt)
	if expiresAt == nil {
		return false
	}
	return now.Before(*expiresAt)
}

func checkoutExpiresAt(createdAt sql.NullTime) *time.Time {
	if !createdAt.Valid {
		return nil
	}
	expiresAt := createdAt.Time.Add(checkoutSessionTTL)
	return &expiresAt
}

func buildPaymentStatusFromLatestRow(latest db.GetLatestSubscriptionPaymentByUserAndPlanRow) *planPaymentStatusResponse {
	if !latest.PaymentID.Valid {
		return nil
	}

	response := &planPaymentStatusResponse{
		Currency:  checkoutCurrency,
		ExpiresAt: checkoutExpiresAt(latest.PaymentCreatedAt),
	}
	if latest.PaymentID.Valid {
		paymentID := latest.PaymentID.Int32
		response.PaymentID = &paymentID
	}
	if latest.PaymentMethod.Valid {
		provider := latest.PaymentMethod.String
		response.PaymentProvider = &provider
	}
	if latest.Amount.Valid {
		amount := latest.Amount.Float64
		response.Amount = &amount
	}
	if latest.PaymentStatus.Valid {
		status := string(latest.PaymentStatus.PaymentStatus)
		response.Status = &status
	}
	return response
}

func buildSubscriptionStatusResponse(plan db.Plan, latest db.GetLatestSubscriptionPaymentByUserAndPlanRow) subscriptionStatusResponse {
	now := time.Now().UTC()
	isCurrentlyActive := subscriptionIsCurrentlyActive(latest.SubscriptionStatus, latest.EndDate, now)
	hasPendingPayment := latest.PaymentStatus.Valid && latest.PaymentStatus.PaymentStatus == db.PaymentStatusPENDING
	pendingPaymentOpen := hasPendingPayment && paymentWindowIsStillOpen(latest.PaymentCreatedAt, now)
	hasPendingRenewal := (latest.SubscriptionStatus == db.SubscriptionStatusACTIVE || latest.SubscriptionStatus == db.SubscriptionStatusEXPIRED) && pendingPaymentOpen
	response := subscriptionStatusResponse{
		PlanID:                plan.ID,
		PlanName:              plan.Name,
		BillingCycle:          plan.BillingCycle,
		SubscriptionID:        pointerToInt32(latest.SubscriptionID),
		SubscriptionStatus:    string(latest.SubscriptionStatus),
		Payment:               planPaymentStatusResponse{Currency: checkoutCurrency},
		AutoRenew:             latest.AutoRenew,
		Status:                string(latest.SubscriptionStatus),
		CurrentState:          "INACTIVE",
		HasActiveSubscription: isCurrentlyActive,
		HasPendingCheckout:    latest.SubscriptionStatus == db.SubscriptionStatusPENDING && pendingPaymentOpen,
		HasPendingRenewal:     hasPendingRenewal,
	}

	if latest.EndDate.Valid {
		response.EndDate = &latest.EndDate.Time
	}
	if payment := buildPaymentStatusFromLatestRow(latest); payment != nil {
		response.Payment = *payment
	}
	if response.HasPendingCheckout {
		response.Status = "PENDING"
	}
	if response.HasActiveSubscription {
		response.Status = "ACTIVE"
	} else if latest.SubscriptionStatus == db.SubscriptionStatusACTIVE && latest.EndDate.Valid && !latest.EndDate.Time.After(now) {
		response.Status = "EXPIRED"
	}
	response.CanRenew = subscriptionCanRenew(plan, latest.SubscriptionStatus, latest.EndDate, now)
	response.RenewalRecommended = subscriptionRenewalRecommended(plan, latest.SubscriptionStatus, latest.EndDate, now)
	response.CurrentState = deriveSubscriptionCurrentState(response)

	return response
}

func subscriptionIsCurrentlyActive(status db.SubscriptionStatus, endDate sql.NullTime, now time.Time) bool {
	if status != db.SubscriptionStatusACTIVE {
		return false
	}
	if !endDate.Valid {
		return true
	}
	return endDate.Time.After(now)
}

func subscriptionCanRenew(plan db.Plan, status db.SubscriptionStatus, endDate sql.NullTime, now time.Time) bool {
	if plan.BillingCycle == "LIFETIME" {
		return false
	}
	if status == db.SubscriptionStatusACTIVE {
		return true
	}
	if status == db.SubscriptionStatusEXPIRED {
		return true
	}
	return false
}

func subscriptionRenewalRecommended(plan db.Plan, status db.SubscriptionStatus, endDate sql.NullTime, now time.Time) bool {
	if !subscriptionCanRenew(plan, status, endDate, now) {
		return false
	}
	if !endDate.Valid {
		return false
	}
	if !endDate.Time.After(now) {
		return true
	}
	return !endDate.Time.After(now.Add(7 * 24 * time.Hour))
}

func paymentWindowIsStillOpen(createdAt sql.NullTime, now time.Time) bool {
	expiresAt := checkoutExpiresAt(createdAt)
	if expiresAt == nil {
		return false
	}
	return now.Before(*expiresAt)
}

func deriveSubscriptionCurrentState(response subscriptionStatusResponse) string {
	switch {
	case response.HasPendingCheckout:
		return "PENDING_CHECKOUT"
	case response.HasPendingRenewal:
		return "RENEWAL_PENDING"
	case response.HasActiveSubscription:
		if response.RenewalRecommended {
			return "ACTIVE_RENEWAL_DUE"
		}
		return "ACTIVE"
	case response.Status == "EXPIRED" && response.CanRenew:
		return "EXPIRED_RENEWABLE"
	case response.Status == "CANCELED":
		return "CANCELED"
	default:
		return "INACTIVE"
	}
}

func calculateSubscriptionEndDate(billingCycle string, now time.Time) time.Time {
	switch billingCycle {
	case "YEARLY":
		return now.AddDate(1, 0, 0)
	case "LIFETIME":
		return now.AddDate(100, 0, 0)
	default:
		return now.AddDate(0, 1, 0)
	}
}
