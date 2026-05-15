package api

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"io"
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

const CURRENT_PAYMENT_PROVIDER = "VNPAY"
const (
	checkoutSessionTTL = 30 * time.Minute
	checkoutCurrency   = "VND"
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
}

type checkoutSessionResponse struct {
	PaymentID       int32      `json:"payment_id"`
	SubscriptionID  int32      `json:"subscription_id"`
	PaymentProvider string     `json:"payment_provider"`
	PaymentURL      string     `json:"payment_url"`
	Amount          float64    `json:"amount"`
	Currency        string     `json:"currency"`
	Status          string     `json:"status"`
	ExpiresAt       *time.Time `json:"expires_at,omitempty"`
	Reused          bool       `json:"reused"`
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
	HasActiveSubscription bool                      `json:"has_active_subscription"`
	HasPendingCheckout    bool                      `json:"has_pending_checkout"`
}

func (server *Server) createCheckoutSession(ctx *gin.Context) {
	var req createCheckoutRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	authPayload := ctx.MustGet(authorizationPayloadKey).(*token.Payload)

	// Check if user already has an active subscription for this plan
	_, err := server.store.GetActiveSubscriptionByUserAndPlan(ctx, db.GetActiveSubscriptionByUserAndPlanParams{
		UserID: authPayload.User.ID,
		PlanID: req.PlanID,
	})
	if err == nil {
		ctx.JSON(http.StatusConflict, errorResponse(fmt.Errorf("you already have an active subscription for this plan")))
		return
	}
	if err != sql.ErrNoRows {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	now := time.Now().UTC()
	plan, err := server.store.GetPlan(ctx, req.PlanID)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(err))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	pendingCheckout, pendingErr := server.store.GetLatestPendingCheckoutByUserAndPlan(ctx, db.GetLatestPendingCheckoutByUserAndPlanParams{
		UserID: authPayload.User.ID,
		PlanID: req.PlanID,
	})
	if pendingErr == nil {
		if isPendingCheckoutReusable(pendingCheckout, req.PaymentProvider, now) {
			checkoutURL, err := server.buildCheckoutURL(ctx, authPayload, plan, pendingCheckout.PaymentID, pendingCheckout.Amount, pendingCheckout.PaymentMethod, ctx.ClientIP())
			if err != nil {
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
				ExpiresAt:       checkoutExpiresAt(pendingCheckout.PaymentCreatedAt),
				Reused:          true,
			})
			return
		}

		if err := server.cancelPendingCheckout(ctx, pendingCheckout); err != nil {
			ctx.JSON(http.StatusInternalServerError, errorResponse(err))
			return
		}
	} else if !errors.Is(pendingErr, sql.ErrNoRows) {
		ctx.JSON(http.StatusInternalServerError, errorResponse(pendingErr))
		return
	}

	// Create pending subscription and payment within a transaction
	var payment db.Payment
	var subscription db.Subscription
	usdToVndRate := server.getUsdToVndRate(ctx)
	vndAmount := math.Ceil(plan.Price * usdToVndRate)

	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		var txErr error
		subscription, txErr = q.CreateSubscription(ctx, db.CreateSubscriptionParams{
			UserID:    authPayload.User.ID,
			PlanID:    plan.ID,
			Status:    db.SubscriptionStatusPENDING,
			AutoRenew: true,
		})
		if txErr != nil {
			return txErr
		}

		payment, txErr = q.CreatePayment(ctx, db.CreatePaymentParams{
			SubscriptionID: subscription.ID,
			Amount:         vndAmount,
			PaymentMethod:  req.PaymentProvider,
			Status:         db.PaymentStatusPENDING,
		})
		return txErr
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	checkoutURL, err := server.buildCheckoutURL(ctx, authPayload, plan, payment.ID, vndAmount, req.PaymentProvider, ctx.ClientIP())
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, checkoutSessionResponse{
		PaymentID:       payment.ID,
		SubscriptionID:  subscription.ID,
		PaymentProvider: req.PaymentProvider,
		PaymentURL:      checkoutURL,
		Amount:          vndAmount,
		Currency:        checkoutCurrency,
		Status:          "PENDING",
		ExpiresAt:       checkoutExpiresAt(payment.CreatedAt),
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

	return server.store.ExecTx(ctx, func(q db.Querier) error {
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

		if isSuccess {
			sub, txErr := q.GetSubscription(ctx, payment.SubscriptionID)
			if txErr != nil {
				return txErr
			}

			plan, txErr := q.GetPlan(ctx, sub.PlanID)
			if txErr != nil {
				return txErr
			}
			var endDate time.Time
			switch plan.BillingCycle {
			case "YEARLY":
				endDate = time.Now().AddDate(1, 0, 0)
			case "LIFETIME":
				endDate = time.Now().AddDate(100, 0, 0)
			default:
				endDate = time.Now().AddDate(0, 1, 0)
			}

			_, txErr = q.UpdateSubscription(ctx, db.UpdateSubscriptionParams{
				ID: sub.ID,
				Status: db.NullSubscriptionStatus{
					SubscriptionStatus: db.SubscriptionStatusACTIVE,
					Valid:              true,
				},
				EndDate: sql.NullTime{
					Time:  endDate,
					Valid: true,
				},
			})
			if txErr != nil {
				return txErr
			}

			_, txErr = q.CreateInvoice(ctx, db.CreateInvoiceParams{
				PaymentID:   payment.ID,
				IssueDate:   sql.NullTime{Time: time.Now(), Valid: true},
				TotalAmount: payment.Amount,
				Status:      db.InvoiceStatusPAID,
			})
			if txErr != nil {
				return txErr
			}
		} else {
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

type userPlanResponse struct {
	ID                       int32                      `json:"id"`
	Name                     string                     `json:"name"`
	Price                    float64                    `json:"price"`
	BillingCycle             string                     `json:"billing_cycle"`
	Features                 []string                   `json:"features"`
	Status                   string                     `json:"status"` // "ACTIVE" or "INACTIVE"
	EndDate                  *time.Time                 `json:"end_date,omitempty"`
	Currency                 string                     `json:"currency,omitempty"`
	SubscriptionID           *int32                     `json:"subscription_id,omitempty"`
	LatestSubscriptionStatus *string                    `json:"latest_subscription_status,omitempty"`
	Payment                  *planPaymentStatusResponse `json:"payment,omitempty"`
}

func (server *Server) listUserSubscriptions(ctx *gin.Context) {
	authPayload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	plans, err := server.store.ListPlans(ctx, db.ListPlansParams{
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

	activeSubs := make(map[int32]db.ListUserSubscriptionsRow)
	for _, sub := range userSubs {
		if sub.Status == db.SubscriptionStatusACTIVE {
			activeSubs[sub.PlanID] = sub
		}
	}

	response := make([]userPlanResponse, len(plans))
	for i, plan := range plans {
		status := "INACTIVE"
		var endDate *time.Time
		var subscriptionID *int32
		var latestSubscriptionStatus *string
		var payment *planPaymentStatusResponse
		if sub, ok := activeSubs[plan.ID]; ok {
			status = "ACTIVE"
			subscriptionID = pointerToInt32(sub.ID)
			if sub.EndDate.Valid {
				endDate = &sub.EndDate.Time
			}
		}

		latest, latestErr := server.store.GetLatestSubscriptionPaymentByUserAndPlan(ctx, db.GetLatestSubscriptionPaymentByUserAndPlanParams{
			UserID: authPayload.User.ID,
			PlanID: plan.ID,
		})
		if latestErr == nil {
			subscriptionID = pointerToInt32(latest.SubscriptionID)
			currentStatus := string(latest.SubscriptionStatus)
			latestSubscriptionStatus = &currentStatus
			payment = buildPaymentStatusFromLatestRow(latest)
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
			Status:                   status,
			EndDate:                  endDate,
			Currency:                 checkoutCurrency,
			SubscriptionID:           subscriptionID,
			LatestSubscriptionStatus: latestSubscriptionStatus,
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
				HasActiveSubscription: false,
				HasPendingCheckout:    false,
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
		return "", err
	}
	return checkoutResult.PaymentURL, nil
}

func (server *Server) cancelPendingCheckout(ctx context.Context, pending db.GetLatestPendingCheckoutByUserAndPlanRow) error {
	return server.store.ExecTx(ctx, func(q db.Querier) error {
		if _, err := q.UpdatePayment(ctx, db.UpdatePaymentParams{
			ID: pending.PaymentID,
			Status: db.NullPaymentStatus{
				PaymentStatus: db.PaymentStatusFAILED,
				Valid:         true,
			},
		}); err != nil {
			return err
		}

		_, err := q.UpdateSubscription(ctx, db.UpdateSubscriptionParams{
			ID: pending.SubscriptionID,
			Status: db.NullSubscriptionStatus{
				SubscriptionStatus: db.SubscriptionStatusCANCELED,
				Valid:              true,
			},
		})
		return err
	})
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
	response := subscriptionStatusResponse{
		PlanID:                plan.ID,
		PlanName:              plan.Name,
		BillingCycle:          plan.BillingCycle,
		SubscriptionID:        pointerToInt32(latest.SubscriptionID),
		SubscriptionStatus:    string(latest.SubscriptionStatus),
		Payment:               planPaymentStatusResponse{Currency: checkoutCurrency},
		AutoRenew:             latest.AutoRenew,
		Status:                string(latest.SubscriptionStatus),
		HasActiveSubscription: latest.SubscriptionStatus == db.SubscriptionStatusACTIVE,
		HasPendingCheckout:    latest.SubscriptionStatus == db.SubscriptionStatusPENDING && latest.PaymentStatus.Valid && latest.PaymentStatus.PaymentStatus == db.PaymentStatusPENDING,
	}

	if latest.EndDate.Valid {
		response.EndDate = &latest.EndDate.Time
	}
	if payment := buildPaymentStatusFromLatestRow(latest); payment != nil {
		response.Payment = *payment
	}
	if response.HasPendingCheckout {
		if response.Payment.ExpiresAt != nil && time.Now().UTC().After(*response.Payment.ExpiresAt) {
			response.HasPendingCheckout = false
			response.Status = "EXPIRED"
		} else {
			response.Status = "PENDING"
		}
	}
	if response.HasActiveSubscription {
		response.Status = "ACTIVE"
	}

	return response
}
