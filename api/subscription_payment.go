package api

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"io"
	"math"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
)

const CURRENT_PAYMENT_PROVIDER = "VNPAY"

type exchangeRateResponse struct {
	Rates map[string]float64 `json:"rates"`
}

func (server *Server) getUsdToVndRate(ctx context.Context) float64 {
	const fallbackRate = 25400.0
	const cacheKey = "currency:usd_to_vnd"

	// Try to get from Redis
	if server.Cloud != nil && server.Cloud.redis != nil {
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
	if server.Cloud != nil && server.Cloud.redis != nil {
		server.Cloud.redis.Set(ctx, cacheKey, rate, 12*time.Hour)
	}

	return rate
}

type createCheckoutRequest struct {
	PlanID int32 `json:"plan_id" binding:"required,min=1"`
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

	plan, err := server.store.GetPlan(ctx, req.PlanID)
	if err != nil {
		if err == sql.ErrNoRows {
			ctx.JSON(http.StatusNotFound, errorResponse(err))
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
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
			PaymentMethod:  CURRENT_PAYMENT_PROVIDER,
			Status:         db.PaymentStatusPENDING,
		})
		return txErr
	})

	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ipAddr := ctx.ClientIP()
	orderInfo := "Payment for Plan: " + plan.Name
	checkoutResult, err := server.PaymentGateway.CreatePaymentURL(ctx, payment.ID, vndAmount, orderInfo, ipAddr)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, gin.H{
		"payment_url": checkoutResult.PaymentURL,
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

	ipnResult, err := server.PaymentGateway.ProcessIPN(queryParams)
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

	var newPaymentStatus db.PaymentStatus
	if ipnResult.IsSuccess {
		newPaymentStatus = db.PaymentStatusCOMPLETED
	} else {
		newPaymentStatus = db.PaymentStatusFAILED
	}

	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		_, txErr := q.UpdatePayment(ctx, db.UpdatePaymentParams{
			ID: payment.ID,
			Status: db.NullPaymentStatus{
				PaymentStatus: newPaymentStatus,
				Valid:         true,
			},
			GatewayTransactionID: sql.NullString{
				String: ipnResult.GatewayTransactionID,
				Valid:  true,
			},
		})
		if txErr != nil {
			return txErr
		}

		if ipnResult.IsSuccess {
			// Update subscription status to ACTIVE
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

			// Create invoice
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
			// Update subscription status to CANCELED for failed/canceled payments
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

type userPlanResponse struct {
	ID           int32      `json:"id"`
	Name         string     `json:"name"`
	Price        float64    `json:"price"`
	BillingCycle string     `json:"billing_cycle"`
	Features     []string   `json:"features"`
	Status       string     `json:"status"` // "ACTIVE" or "INACTIVE"
	EndDate      *time.Time `json:"end_date,omitempty"`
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
		if sub, ok := activeSubs[plan.ID]; ok {
			status = "ACTIVE"
			if sub.EndDate.Valid {
				endDate = &sub.EndDate.Time
			}
		}

		response[i] = userPlanResponse{
			ID:           plan.ID,
			Name:         plan.Name,
			Price:        plan.Price,
			BillingCycle: plan.BillingCycle,
			Features:     plan.Features,
			Status:       status,
			EndDate:      endDate,
		}
	}

	ctx.JSON(http.StatusOK, response)
}
