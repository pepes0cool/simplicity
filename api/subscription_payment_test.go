package api

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha512"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strconv"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	mockdb "github.com/pepes0cool/simplicity/db/mock"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/payment"
	"github.com/pepes0cool/simplicity/payment/vnpay"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	"github.com/stretchr/testify/require"
	goMock "go.uber.org/mock/gomock"
)

type mockCheckoutGateway struct {
	createPaymentURLFn func(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error)
}

func (m *mockCheckoutGateway) CreatePaymentURL(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error) {
	return m.createPaymentURLFn(ctx, req)
}

func newSubscriptionPaymentTestServer(t *testing.T, store db.Store, gateway payment.Gateway) *Server {
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
		paymentService: &PaymentService{
			Gateways: map[string]payment.Gateway{
				"VNPAY": gateway,
				"PAYOS": gateway,
			},
		},
	}

	router := gin.Default()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.GET("/api/subscriptions/plans", server.listUserSubscriptions)
	authGroup.GET("/api/subscriptions/status", server.getSubscriptionStatus)
	authGroup.POST("/api/subscriptions/checkout", server.createCheckoutSession)
	authGroup.POST("/api/subscriptions/:id/cancel", server.cancelSubscription)
	authGroup.POST("/api/subscriptions/:id/renew", server.renewSubscription)

	server.router = router
	return server
}

func newUnusedCheckoutGateway() payment.Gateway {
	return &mockCheckoutGateway{
		createPaymentURLFn: func(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error) {
			return &payment.CheckoutResult{PaymentURL: "unused"}, nil
		},
	}
}

func TestCreateCheckoutSessionReusesPendingCheckout(t *testing.T) {
	user, _ := randomUser(t)
	plan := randomPlan()
	now := time.Now().UTC()
	pending := db.GetLatestPendingCheckoutByUserAndPlanRow{
		SubscriptionID:     44,
		UserID:             user.ID,
		PlanID:             plan.ID,
		SubscriptionStatus: db.SubscriptionStatusPENDING,
		AutoRenew:          true,
		PaymentID:          55,
		Amount:             249000,
		PaymentMethod:      "VNPAY",
		PaymentStatus:      db.PaymentStatusPENDING,
		PaymentCreatedAt:   sql.NullTime{Time: now.Add(-5 * time.Minute), Valid: true},
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		GetActiveSubscriptionByUserAndPlan(goMock.Any(), db.GetActiveSubscriptionByUserAndPlanParams{
			UserID: user.ID,
			PlanID: plan.ID,
		}).
		Times(1).
		Return(db.Subscription{}, sql.ErrNoRows)
	store.EXPECT().
		ListUserSubscriptions(goMock.Any(), user.ID).
		Times(1).
		Return(nil, nil)
	store.EXPECT().
		GetPlan(goMock.Any(), plan.ID).
		Times(1).
		Return(plan, nil)
	store.EXPECT().
		GetLatestPendingCheckoutByUserAndPlan(goMock.Any(), db.GetLatestPendingCheckoutByUserAndPlanParams{
			UserID: user.ID,
			PlanID: plan.ID,
		}).
		Times(1).
		Return(pending, nil)

	gateway := &mockCheckoutGateway{
		createPaymentURLFn: func(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error) {
			require.Equal(t, pending.PaymentID, req.PaymentID)
			require.Equal(t, pending.Amount, req.Amount)
			return &payment.CheckoutResult{PaymentURL: "https://pay.example/reuse"}, nil
		},
	}

	server := newSubscriptionPaymentTestServer(t, store, gateway)
	body, err := json.Marshal(gin.H{"plan_id": plan.ID, "payment_provider": "VNPAY"})
	require.NoError(t, err)
	req, err := http.NewRequest(http.MethodPost, "/api/subscriptions/checkout", bytes.NewReader(body))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response checkoutSessionResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.True(t, response.Reused)
	require.Equal(t, pending.PaymentID, response.PaymentID)
	require.Equal(t, pending.SubscriptionID, response.SubscriptionID)
	require.Equal(t, "VNPAY", response.PaymentProvider)
	require.Equal(t, "https://pay.example/reuse", response.PaymentURL)
	require.Equal(t, checkoutCurrency, response.Currency)
	require.Equal(t, "PENDING", response.Status)
	require.NotNil(t, response.ExpiresAt)
}

func TestCreateCheckoutSessionRejectsCheckoutWhenAnotherPlanIsActive(t *testing.T) {
	user, _ := randomUser(t)
	requestedPlan := randomPlan()
	activePlan := randomPlan()
	activePlan.ID = requestedPlan.ID + 100
	now := time.Now().UTC()
	activeSubscription := db.ListUserSubscriptionsRow{
		ID:        77,
		UserID:    user.ID,
		PlanID:    activePlan.ID,
		Status:    db.SubscriptionStatusACTIVE,
		EndDate:   sql.NullTime{Time: now.Add(24 * time.Hour), Valid: true},
		AutoRenew: false,
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		GetActiveSubscriptionByUserAndPlan(goMock.Any(), db.GetActiveSubscriptionByUserAndPlanParams{
			UserID: user.ID,
			PlanID: requestedPlan.ID,
		}).
		Times(1).
		Return(db.Subscription{}, sql.ErrNoRows)
	store.EXPECT().
		ListUserSubscriptions(goMock.Any(), user.ID).
		Times(1).
		Return([]db.ListUserSubscriptionsRow{activeSubscription}, nil)

	server := newSubscriptionPaymentTestServer(t, store, newUnusedCheckoutGateway())
	body, err := json.Marshal(gin.H{"plan_id": requestedPlan.ID, "payment_provider": "VNPAY"})
	require.NoError(t, err)
	req, err := http.NewRequest(http.MethodPost, "/api/subscriptions/checkout", bytes.NewReader(body))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusConflict, recorder.Code)
}

func TestCreateCheckoutSessionWithFreeVoucherCompletesImmediately(t *testing.T) {
	user, _ := randomUser(t)
	plan := randomPlan()
	now := time.Now().UTC()
	voucher := db.VoucherCode{
		ID:                61,
		Code:              "ADMIN100",
		VoucherType:       db.VoucherTypeSUBSCRIPTIONDISCOUNT,
		Active:            true,
		PerUserLimit:      100,
		DiscountPercent:   sql.NullInt32{Int32: 100, Valid: true},
		AppliesToAllPlans: true,
		CreatedAt:         now,
		UpdatedAt:         now,
	}
	subscription := db.Subscription{
		ID:        91,
		UserID:    user.ID,
		PlanID:    plan.ID,
		Status:    db.SubscriptionStatusPENDING,
		AutoRenew: false,
	}
	paymentRow := db.Payment{
		ID:             92,
		SubscriptionID: subscription.ID,
		Amount:         0,
		PaymentMethod:  "VOUCHER",
		Status:         db.PaymentStatusCOMPLETED,
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		GetActiveSubscriptionByUserAndPlan(goMock.Any(), db.GetActiveSubscriptionByUserAndPlanParams{
			UserID: user.ID,
			PlanID: plan.ID,
		}).
		Times(1).
		Return(db.Subscription{}, sql.ErrNoRows)
	store.EXPECT().
		ListUserSubscriptions(goMock.Any(), user.ID).
		Times(1).
		Return(nil, nil)
	store.EXPECT().
		GetPlan(goMock.Any(), plan.ID).
		Times(1).
		Return(plan, nil)
	store.EXPECT().
		GetLatestPendingCheckoutByUserAndPlan(goMock.Any(), db.GetLatestPendingCheckoutByUserAndPlanParams{
			UserID: user.ID,
			PlanID: plan.ID,
		}).
		Times(1).
		Return(db.GetLatestPendingCheckoutByUserAndPlanRow{}, sql.ErrNoRows)
	store.EXPECT().ExecTx(goMock.Any(), goMock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().GetVoucherCodeByCodeForUpdate(goMock.Any(), "ADMIN100").Return(voucher, nil)
	store.EXPECT().CountVoucherRedemptions(goMock.Any(), voucher.ID).Return(int64(0), nil)
	store.EXPECT().CountVoucherRedemptionsByUser(goMock.Any(), db.CountVoucherRedemptionsByUserParams{
		VoucherID: voucher.ID,
		UserID:    user.ID,
	}).Return(int64(0), nil)
	store.EXPECT().CreateSubscription(goMock.Any(), db.CreateSubscriptionParams{
		UserID:    user.ID,
		PlanID:    plan.ID,
		Status:    db.SubscriptionStatusPENDING,
		AutoRenew: false,
	}).Return(subscription, nil)
	store.EXPECT().CreatePayment(goMock.Any(), db.CreatePaymentParams{
		SubscriptionID: subscription.ID,
		Amount:         0,
		PaymentMethod:  "VOUCHER",
		Status:         db.PaymentStatusCOMPLETED,
	}).Return(paymentRow, nil)
	store.EXPECT().UpdatePaymentCheckoutPricing(goMock.Any(), db.UpdatePaymentCheckoutPricingParams{
		ID:              paymentRow.ID,
		VoucherID:       sql.NullInt64{Int64: voucher.ID, Valid: true},
		CatalogAmount:   253746,
		DiscountAmount:  253746,
		DiscountPercent: 100,
	}).Return(db.Payment{
		ID:              paymentRow.ID,
		SubscriptionID:  subscription.ID,
		Amount:          0,
		PaymentMethod:   "VOUCHER",
		Status:          db.PaymentStatusCOMPLETED,
		VoucherID:       sql.NullInt64{Int64: voucher.ID, Valid: true},
		CatalogAmount:   253746,
		DiscountAmount:  253746,
		DiscountPercent: 100,
	}, nil)
	store.EXPECT().CreateVoucherRedemption(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateVoucherRedemptionParams) (db.VoucherRedemption, error) {
			require.Equal(t, voucher.ID, arg.VoucherID)
			require.Equal(t, user.ID, arg.UserID)
			return db.VoucherRedemption{ID: 71, VoucherID: voucher.ID, UserID: user.ID, RedeemedAt: now, CreatedAt: now}, nil
		},
	)
	store.EXPECT().UpdateSubscription(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.UpdateSubscriptionParams) (db.Subscription, error) {
			require.Equal(t, subscription.ID, arg.ID)
			require.True(t, arg.EndDate.Valid)
			require.True(t, arg.Status.Valid)
			require.Equal(t, db.SubscriptionStatusACTIVE, arg.Status.SubscriptionStatus)
			require.True(t, arg.AutoRenew.Valid)
			require.False(t, arg.AutoRenew.Bool)
			return db.Subscription{
				ID:        subscription.ID,
				UserID:    user.ID,
				PlanID:    plan.ID,
				Status:    db.SubscriptionStatusACTIVE,
				EndDate:   arg.EndDate,
				AutoRenew: false,
			}, nil
		},
	)
	store.EXPECT().CreateInvoice(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateInvoiceParams) (db.Invoice, error) {
			require.Equal(t, paymentRow.ID, arg.PaymentID)
			require.Equal(t, float64(0), arg.TotalAmount)
			require.Equal(t, db.InvoiceStatusPAID, arg.Status)
			return db.Invoice{ID: 1}, nil
		},
	)
	store.EXPECT().CreateNotification(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			require.Equal(t, notificationTypeSubscriptionActivated, arg.Type)
			return db.Notification{ID: 1, UserID: arg.UserID, Type: arg.Type}, nil
		},
	)

	server := newSubscriptionPaymentTestServer(t, store, newUnusedCheckoutGateway())
	body, err := json.Marshal(gin.H{
		"plan_id":          plan.ID,
		"payment_provider": "VNPAY",
		"voucher_code":     "admin100",
	})
	require.NoError(t, err)
	req, err := http.NewRequest(http.MethodPost, "/api/subscriptions/checkout", bytes.NewReader(body))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response checkoutSessionResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Equal(t, paymentRow.ID, response.PaymentID)
	require.Equal(t, subscription.ID, response.SubscriptionID)
	require.Equal(t, "VOUCHER", response.PaymentProvider)
	require.Equal(t, "", response.PaymentURL)
	require.Equal(t, float64(0), response.Amount)
	require.Equal(t, checkoutCurrency, response.Currency)
	require.Equal(t, "COMPLETED", response.Status)
	require.False(t, response.Reused)
}

func TestCreateCheckoutSessionWithDiscountVoucherCreatesPendingCheckout(t *testing.T) {
	user, _ := randomUser(t)
	plan := randomPlan()
	now := time.Now().UTC()
	voucher := db.VoucherCode{
		ID:                62,
		Code:              "SAVE25",
		VoucherType:       db.VoucherTypeSUBSCRIPTIONDISCOUNT,
		Active:            true,
		PerUserLimit:      100,
		DiscountPercent:   sql.NullInt32{Int32: 25, Valid: true},
		AppliesToAllPlans: true,
		CreatedAt:         now,
		UpdatedAt:         now,
	}
	subscription := db.Subscription{
		ID:        93,
		UserID:    user.ID,
		PlanID:    plan.ID,
		Status:    db.SubscriptionStatusPENDING,
		AutoRenew: true,
	}
	paymentRow := db.Payment{
		ID:              94,
		SubscriptionID:  subscription.ID,
		Amount:          190310,
		PaymentMethod:   "PAYOS",
		Status:          db.PaymentStatusPENDING,
		VoucherID:       sql.NullInt64{Int64: voucher.ID, Valid: true},
		CatalogAmount:   253746,
		DiscountAmount:  63436,
		DiscountPercent: 25,
		CreatedAt:       sql.NullTime{Time: now, Valid: true},
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		GetActiveSubscriptionByUserAndPlan(goMock.Any(), db.GetActiveSubscriptionByUserAndPlanParams{
			UserID: user.ID,
			PlanID: plan.ID,
		}).
		Times(1).
		Return(db.Subscription{}, sql.ErrNoRows)
	store.EXPECT().
		ListUserSubscriptions(goMock.Any(), user.ID).
		Times(1).
		Return(nil, nil)
	store.EXPECT().
		GetPlan(goMock.Any(), plan.ID).
		Times(1).
		Return(plan, nil)
	store.EXPECT().
		GetLatestPendingCheckoutByUserAndPlan(goMock.Any(), db.GetLatestPendingCheckoutByUserAndPlanParams{
			UserID: user.ID,
			PlanID: plan.ID,
		}).
		Times(1).
		Return(db.GetLatestPendingCheckoutByUserAndPlanRow{}, sql.ErrNoRows)
	store.EXPECT().ExecTx(goMock.Any(), goMock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().GetVoucherCodeByCodeForUpdate(goMock.Any(), "SAVE25").Return(voucher, nil)
	store.EXPECT().CountVoucherRedemptions(goMock.Any(), voucher.ID).Return(int64(0), nil)
	store.EXPECT().CountVoucherRedemptionsByUser(goMock.Any(), db.CountVoucherRedemptionsByUserParams{
		VoucherID: voucher.ID,
		UserID:    user.ID,
	}).Return(int64(0), nil)
	store.EXPECT().CreateSubscription(goMock.Any(), db.CreateSubscriptionParams{
		UserID:    user.ID,
		PlanID:    plan.ID,
		Status:    db.SubscriptionStatusPENDING,
		AutoRenew: true,
	}).Return(subscription, nil)
	store.EXPECT().CreatePayment(goMock.Any(), db.CreatePaymentParams{
		SubscriptionID: subscription.ID,
		Amount:         190310,
		PaymentMethod:  "PAYOS",
		Status:         db.PaymentStatusPENDING,
	}).Return(paymentRow, nil)
	store.EXPECT().UpdatePaymentCheckoutPricing(goMock.Any(), db.UpdatePaymentCheckoutPricingParams{
		ID:              paymentRow.ID,
		VoucherID:       sql.NullInt64{Int64: voucher.ID, Valid: true},
		CatalogAmount:   253746,
		DiscountAmount:  63436,
		DiscountPercent: 25,
	}).Return(paymentRow, nil)
	store.EXPECT().CreateVoucherCheckoutReservation(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateVoucherCheckoutReservationParams) (db.VoucherRedemption, error) {
			require.Equal(t, voucher.ID, arg.VoucherID)
			require.Equal(t, user.ID, arg.UserID)
			require.Equal(t, "PENDING", arg.Status)
			require.Equal(t, sql.NullInt32{Int32: paymentRow.ID, Valid: true}, arg.PaymentID)
			return db.VoucherRedemption{
				ID:         72,
				VoucherID:  voucher.ID,
				UserID:     user.ID,
				RedeemedAt: arg.RedeemedAt,
				CreatedAt:  now,
				Status:     "PENDING",
				PaymentID:  sql.NullInt32{Int32: paymentRow.ID, Valid: true},
			}, nil
		},
	)

	gateway := &mockCheckoutGateway{
		createPaymentURLFn: func(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error) {
			require.Equal(t, paymentRow.ID, req.PaymentID)
			require.Equal(t, paymentRow.Amount, req.Amount)
			return &payment.CheckoutResult{PaymentURL: "https://pay.example/discount"}, nil
		},
	}

	server := newSubscriptionPaymentTestServer(t, store, gateway)
	body, err := json.Marshal(gin.H{
		"plan_id":          plan.ID,
		"payment_provider": "PAYOS",
		"voucher_code":     "save25",
	})
	require.NoError(t, err)
	req, err := http.NewRequest(http.MethodPost, "/api/subscriptions/checkout", bytes.NewReader(body))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response checkoutSessionResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Equal(t, paymentRow.ID, response.PaymentID)
	require.Equal(t, subscription.ID, response.SubscriptionID)
	require.Equal(t, "PAYOS", response.PaymentProvider)
	require.Equal(t, "https://pay.example/discount", response.PaymentURL)
	require.Equal(t, paymentRow.Amount, response.Amount)
	require.Equal(t, checkoutCurrency, response.Currency)
	require.Equal(t, "PENDING", response.Status)
	require.NotNil(t, response.ExpiresAt)
	require.False(t, response.Reused)
	require.Equal(t, 253746.0, response.Pricing.CatalogAmount)
	require.Equal(t, 63436.0, response.Pricing.DiscountAmount)
	require.Equal(t, int32(25), response.Pricing.DiscountPercent)
	require.Equal(t, 190310.0, response.Pricing.FinalAmount)
	require.True(t, response.Pricing.VoucherApplied)
	require.NotNil(t, response.Pricing.VoucherCode)
	require.Equal(t, "SAVE25", *response.Pricing.VoucherCode)
}

func TestGetSubscriptionStatusAPI(t *testing.T) {
	user, _ := randomUser(t)
	plan := randomPlan()
	now := time.Now().UTC()
	latest := db.GetLatestSubscriptionPaymentByUserAndPlanRow{
		SubscriptionID:     71,
		UserID:             user.ID,
		PlanID:             plan.ID,
		SubscriptionStatus: db.SubscriptionStatusACTIVE,
		EndDate:            sql.NullTime{Time: now.AddDate(0, 1, 0), Valid: true},
		AutoRenew:          true,
		PaymentID:          sql.NullInt32{Int32: 81, Valid: true},
		Amount:             sql.NullFloat64{Float64: 249000, Valid: true},
		PaymentMethod:      sql.NullString{String: "PAYOS", Valid: true},
		PaymentStatus:      db.NullPaymentStatus{PaymentStatus: db.PaymentStatusCOMPLETED, Valid: true},
		PaymentCreatedAt:   sql.NullTime{Time: now.Add(-time.Hour), Valid: true},
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetPlan(goMock.Any(), plan.ID).Times(1).Return(plan, nil)
	store.EXPECT().
		GetLatestSubscriptionPaymentByUserAndPlan(goMock.Any(), db.GetLatestSubscriptionPaymentByUserAndPlanParams{
			UserID: user.ID,
			PlanID: plan.ID,
		}).
		Times(1).
		Return(latest, nil)

	gateway := &mockCheckoutGateway{
		createPaymentURLFn: func(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error) {
			return &payment.CheckoutResult{PaymentURL: "unused"}, nil
		},
	}

	server := newSubscriptionPaymentTestServer(t, store, gateway)
	req, err := http.NewRequest(http.MethodGet, "/api/subscriptions/status?plan_id="+strconv.Itoa(int(plan.ID)), nil)
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response subscriptionStatusResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Equal(t, plan.ID, response.PlanID)
	require.Equal(t, "ACTIVE", response.Status)
	require.Equal(t, "ACTIVE", response.SubscriptionStatus)
	require.True(t, response.HasActiveSubscription)
	require.False(t, response.HasPendingCheckout)
	require.NotNil(t, response.Payment.PaymentID)
	require.Equal(t, int32(81), *response.Payment.PaymentID)
	require.NotNil(t, response.Payment.PaymentProvider)
	require.Equal(t, "PAYOS", *response.Payment.PaymentProvider)
}

func TestBuildSubscriptionStatusResponseTreatsEndedActiveSubscriptionAsExpired(t *testing.T) {
	plan := randomPlan()
	now := time.Now().UTC()
	latest := db.GetLatestSubscriptionPaymentByUserAndPlanRow{
		SubscriptionID:     71,
		PlanID:             plan.ID,
		SubscriptionStatus: db.SubscriptionStatusACTIVE,
		EndDate:            sql.NullTime{Time: now.Add(-time.Minute), Valid: true},
		AutoRenew:          true,
		PaymentID:          sql.NullInt32{Int32: 81, Valid: true},
		PaymentStatus:      db.NullPaymentStatus{PaymentStatus: db.PaymentStatusCOMPLETED, Valid: true},
	}

	response := buildSubscriptionStatusResponse(plan, latest)
	require.False(t, response.HasActiveSubscription)
	require.False(t, response.HasPendingCheckout)
	require.Equal(t, "EXPIRED", response.Status)
	require.Equal(t, "ACTIVE", response.SubscriptionStatus)
}

func TestBuildSubscriptionStatusResponseMarksPendingRenewal(t *testing.T) {
	plan := randomPlan()
	now := time.Now().UTC()
	latest := db.GetLatestSubscriptionPaymentByUserAndPlanRow{
		SubscriptionID:     71,
		PlanID:             plan.ID,
		SubscriptionStatus: db.SubscriptionStatusACTIVE,
		EndDate:            sql.NullTime{Time: now.Add(48 * time.Hour), Valid: true},
		AutoRenew:          true,
		PaymentID:          sql.NullInt32{Int32: 81, Valid: true},
		PaymentMethod:      sql.NullString{String: "VNPAY", Valid: true},
		PaymentStatus:      db.NullPaymentStatus{PaymentStatus: db.PaymentStatusPENDING, Valid: true},
		PaymentCreatedAt:   sql.NullTime{Time: now.Add(-5 * time.Minute), Valid: true},
	}

	response := buildSubscriptionStatusResponse(plan, latest)
	require.True(t, response.HasActiveSubscription)
	require.True(t, response.HasPendingRenewal)
	require.False(t, response.HasPendingCheckout)
	require.True(t, response.CanRenew)
	require.Equal(t, "RENEWAL_PENDING", response.CurrentState)
}

func TestCancelPendingSubscriptionAPI(t *testing.T) {
	user, _ := randomUser(t)
	subscription := db.Subscription{
		ID:        44,
		UserID:    user.ID,
		PlanID:    3,
		Status:    db.SubscriptionStatusPENDING,
		AutoRenew: true,
	}
	paymentRow := db.Payment{
		ID:             77,
		SubscriptionID: subscription.ID,
		Status:         db.PaymentStatusPENDING,
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetSubscription(goMock.Any(), subscription.ID).Return(subscription, nil)
	store.EXPECT().ExecTx(goMock.Any(), goMock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().ListPaymentsBySubscription(goMock.Any(), subscription.ID).Return([]db.Payment{paymentRow}, nil)
	store.EXPECT().UpdatePayment(goMock.Any(), db.UpdatePaymentParams{
		ID: paymentRow.ID,
		Status: db.NullPaymentStatus{
			PaymentStatus: db.PaymentStatusFAILED,
			Valid:         true,
		},
	}).Return(paymentRow, nil)
	store.EXPECT().UpdateSubscription(goMock.Any(), db.UpdateSubscriptionParams{
		ID: subscription.ID,
		Status: db.NullSubscriptionStatus{
			SubscriptionStatus: db.SubscriptionStatusCANCELED,
			Valid:              true,
		},
		AutoRenew: sql.NullBool{Bool: false, Valid: true},
	}).Return(db.Subscription{
		ID:        subscription.ID,
		UserID:    user.ID,
		PlanID:    subscription.PlanID,
		Status:    db.SubscriptionStatusCANCELED,
		AutoRenew: false,
	}, nil)

	server := newSubscriptionPaymentTestServer(t, store, newUnusedCheckoutGateway())
	req, err := http.NewRequest(http.MethodPost, "/api/subscriptions/44/cancel", bytes.NewReader([]byte("{}")))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response cancelSubscriptionResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Equal(t, subscription.ID, response.SubscriptionID)
	require.Equal(t, "CANCELED", response.Status)
	require.False(t, response.AutoRenew)
	require.True(t, response.CanceledImmediately)
}

func TestCancelActiveSubscriptionTurnsOffAutoRenew(t *testing.T) {
	user, _ := randomUser(t)
	endDate := time.Now().UTC().AddDate(0, 1, 0)
	subscription := db.Subscription{
		ID:        55,
		UserID:    user.ID,
		PlanID:    3,
		Status:    db.SubscriptionStatusACTIVE,
		EndDate:   sql.NullTime{Time: endDate, Valid: true},
		AutoRenew: true,
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetSubscription(goMock.Any(), subscription.ID).Return(subscription, nil)
	store.EXPECT().GetPlan(goMock.Any(), subscription.PlanID).Return(db.Plan{
		ID:           subscription.PlanID,
		Name:         "Monthly Plus",
		BillingCycle: "MONTHLY",
	}, nil)
	store.EXPECT().UpdateSubscription(goMock.Any(), db.UpdateSubscriptionParams{
		ID:        subscription.ID,
		AutoRenew: sql.NullBool{Bool: false, Valid: true},
	}).Return(db.Subscription{
		ID:        subscription.ID,
		UserID:    user.ID,
		PlanID:    subscription.PlanID,
		Status:    db.SubscriptionStatusACTIVE,
		EndDate:   sql.NullTime{Time: endDate, Valid: true},
		AutoRenew: false,
	}, nil)
	store.EXPECT().CreateNotification(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			require.Equal(t, notificationTypeSubscriptionAutoRenewOff, arg.Type)
			return db.Notification{ID: 1, UserID: arg.UserID, Type: arg.Type}, nil
		},
	)

	server := newSubscriptionPaymentTestServer(t, store, newUnusedCheckoutGateway())
	req, err := http.NewRequest(http.MethodPost, "/api/subscriptions/55/cancel", bytes.NewReader([]byte("{}")))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response cancelSubscriptionResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Equal(t, "ACTIVE", response.Status)
	require.False(t, response.AutoRenew)
	require.False(t, response.CanceledImmediately)
	require.NotNil(t, response.EndDate)
}

func TestRenewSubscriptionReusesPendingPayment(t *testing.T) {
	user, _ := randomUser(t)
	plan := randomPlan()
	endDate := time.Now().UTC().AddDate(0, 0, 5)
	subscription := db.Subscription{
		ID:        55,
		UserID:    user.ID,
		PlanID:    plan.ID,
		Status:    db.SubscriptionStatusACTIVE,
		EndDate:   sql.NullTime{Time: endDate, Valid: true},
		AutoRenew: true,
	}
	pendingPayment := db.Payment{
		ID:             88,
		SubscriptionID: subscription.ID,
		Amount:         299000,
		PaymentMethod:  "VNPAY",
		Status:         db.PaymentStatusPENDING,
		CreatedAt:      sql.NullTime{Time: time.Now().UTC().Add(-5 * time.Minute), Valid: true},
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetSubscription(goMock.Any(), subscription.ID).Return(subscription, nil)
	store.EXPECT().GetPlan(goMock.Any(), subscription.PlanID).Return(plan, nil)
	store.EXPECT().ListPaymentsBySubscription(goMock.Any(), subscription.ID).Return([]db.Payment{pendingPayment}, nil)

	gateway := &mockCheckoutGateway{
		createPaymentURLFn: func(ctx context.Context, req payment.CheckoutRequest) (*payment.CheckoutResult, error) {
			require.Equal(t, pendingPayment.ID, req.PaymentID)
			require.Equal(t, pendingPayment.Amount, req.Amount)
			return &payment.CheckoutResult{PaymentURL: "https://pay.example/renew"}, nil
		},
	}

	server := newSubscriptionPaymentTestServer(t, store, gateway)
	body, err := json.Marshal(gin.H{"payment_provider": "VNPAY"})
	require.NoError(t, err)
	req, err := http.NewRequest(http.MethodPost, "/api/subscriptions/55/renew", bytes.NewReader(body))
	require.NoError(t, err)
	addAuthorization(t, req, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response checkoutSessionResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.True(t, response.Reused)
	require.Equal(t, pendingPayment.ID, response.PaymentID)
	require.Equal(t, subscription.ID, response.SubscriptionID)
	require.Equal(t, "PENDING", response.Status)
}

func TestProcessPaymentCompletionFailedRenewalKeepsSubscriptionActive(t *testing.T) {
	paymentRow := db.Payment{
		ID:             81,
		SubscriptionID: 19,
		Amount:         499000,
		Status:         db.PaymentStatusPENDING,
	}
	endDate := time.Now().UTC().AddDate(0, 0, 3)
	subscription := db.Subscription{
		ID:        19,
		UserID:    7,
		PlanID:    3,
		Status:    db.SubscriptionStatusACTIVE,
		EndDate:   sql.NullTime{Time: endDate, Valid: true},
		AutoRenew: true,
	}
	plan := db.Plan{
		ID:           3,
		Name:         "Monthly Plus",
		BillingCycle: "MONTHLY",
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(goMock.Any(), goMock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().UpdatePayment(goMock.Any(), db.UpdatePaymentParams{
		ID: paymentRow.ID,
		Status: db.NullPaymentStatus{
			PaymentStatus: db.PaymentStatusFAILED,
			Valid:         true,
		},
		GatewayTransactionID: sql.NullString{String: "txn-1", Valid: true},
	}).Return(paymentRow, nil)
	store.EXPECT().GetSubscription(goMock.Any(), paymentRow.SubscriptionID).Return(subscription, nil)
	store.EXPECT().GetPlan(goMock.Any(), subscription.PlanID).Return(plan, nil)
	store.EXPECT().UpdateSubscription(goMock.Any(), goMock.Any()).Times(0)

	server := &Server{store: store}
	err := server.processPaymentCompletion(context.Background(), paymentRow, false, "txn-1")
	require.NoError(t, err)
}

func TestProcessPaymentCompletionSuccessLifetimeTurnsOffAutoRenew(t *testing.T) {
	paymentRow := db.Payment{
		ID:             81,
		SubscriptionID: 19,
		Amount:         499000,
		Status:         db.PaymentStatusPENDING,
	}
	subscription := db.Subscription{
		ID:     19,
		UserID: 7,
		PlanID: 3,
		Status: db.SubscriptionStatusPENDING,
	}
	plan := db.Plan{
		ID:           3,
		Name:         "Lifetime Plus",
		BillingCycle: "LIFETIME",
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(goMock.Any(), goMock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().UpdatePayment(goMock.Any(), db.UpdatePaymentParams{
		ID: paymentRow.ID,
		Status: db.NullPaymentStatus{
			PaymentStatus: db.PaymentStatusCOMPLETED,
			Valid:         true,
		},
		GatewayTransactionID: sql.NullString{String: "txn-1", Valid: true},
	}).Return(paymentRow, nil)
	store.EXPECT().GetSubscription(goMock.Any(), paymentRow.SubscriptionID).Return(subscription, nil)
	store.EXPECT().GetPlan(goMock.Any(), subscription.PlanID).Return(plan, nil)
	store.EXPECT().UpdateSubscription(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.UpdateSubscriptionParams) (db.Subscription, error) {
			require.Equal(t, subscription.ID, arg.ID)
			require.True(t, arg.AutoRenew.Valid)
			require.False(t, arg.AutoRenew.Bool)
			require.True(t, arg.EndDate.Valid)
			require.True(t, arg.EndDate.Time.After(time.Now().UTC().AddDate(50, 0, 0)))
			return db.Subscription{
				ID:        subscription.ID,
				UserID:    subscription.UserID,
				PlanID:    subscription.PlanID,
				Status:    db.SubscriptionStatusACTIVE,
				EndDate:   arg.EndDate,
				AutoRenew: false,
			}, nil
		},
	)
	store.EXPECT().CreateInvoice(goMock.Any(), goMock.Any()).Return(db.Invoice{ID: 1}, nil)
	store.EXPECT().CreateNotification(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			require.Equal(t, notificationTypeSubscriptionActivated, arg.Type)
			return db.Notification{ID: 1, UserID: arg.UserID, Type: arg.Type}, nil
		},
	)

	server := &Server{store: store}
	err := server.processPaymentCompletion(context.Background(), paymentRow, true, "txn-1")
	require.NoError(t, err)
}

func TestProcessPaymentCompletionSuccessCompletesVoucherReservation(t *testing.T) {
	now := time.Now().UTC()
	paymentRow := db.Payment{
		ID:              82,
		SubscriptionID:  20,
		Amount:          190310,
		Status:          db.PaymentStatusPENDING,
		VoucherID:       sql.NullInt64{Int64: 62, Valid: true},
		CatalogAmount:   253746,
		DiscountAmount:  63436,
		DiscountPercent: 25,
	}
	subscription := db.Subscription{
		ID:        20,
		UserID:    8,
		PlanID:    4,
		Status:    db.SubscriptionStatusPENDING,
		AutoRenew: true,
	}
	plan := db.Plan{
		ID:           4,
		Name:         "Monthly Plus",
		BillingCycle: "MONTHLY",
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().ExecTx(goMock.Any(), goMock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().UpdatePayment(goMock.Any(), db.UpdatePaymentParams{
		ID: paymentRow.ID,
		Status: db.NullPaymentStatus{
			PaymentStatus: db.PaymentStatusCOMPLETED,
			Valid:         true,
		},
		GatewayTransactionID: sql.NullString{String: "txn-25", Valid: true},
	}).Return(paymentRow, nil)
	store.EXPECT().
		GetSubscription(goMock.Any(), paymentRow.SubscriptionID).
		Return(subscription, nil)
	store.EXPECT().
		GetPlan(goMock.Any(), subscription.PlanID).
		Return(plan, nil)
	store.EXPECT().
		CompleteVoucherRedemptionsByPaymentID(goMock.Any(), sql.NullInt32{Int32: paymentRow.ID, Valid: true}).
		Return([]db.VoucherRedemption{{
			ID:         73,
			VoucherID:  62,
			UserID:     subscription.UserID,
			RedeemedAt: now,
			CreatedAt:  now,
			Status:     "COMPLETED",
			PaymentID:  sql.NullInt32{Int32: paymentRow.ID, Valid: true},
		}}, nil)
	store.EXPECT().UpdateSubscription(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.UpdateSubscriptionParams) (db.Subscription, error) {
			require.Equal(t, subscription.ID, arg.ID)
			require.True(t, arg.Status.Valid)
			require.Equal(t, db.SubscriptionStatusACTIVE, arg.Status.SubscriptionStatus)
			require.True(t, arg.AutoRenew.Valid)
			require.True(t, arg.AutoRenew.Bool)
			require.True(t, arg.EndDate.Valid)
			return db.Subscription{
				ID:        subscription.ID,
				UserID:    subscription.UserID,
				PlanID:    subscription.PlanID,
				Status:    db.SubscriptionStatusACTIVE,
				EndDate:   arg.EndDate,
				AutoRenew: true,
			}, nil
		},
	)
	store.EXPECT().CreateInvoice(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateInvoiceParams) (db.Invoice, error) {
			require.Equal(t, paymentRow.ID, arg.PaymentID)
			require.Equal(t, paymentRow.Amount, arg.TotalAmount)
			require.Equal(t, db.InvoiceStatusPAID, arg.Status)
			return db.Invoice{ID: 2}, nil
		},
	)
	store.EXPECT().CreateNotification(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			require.Equal(t, notificationTypeSubscriptionActivated, arg.Type)
			return db.Notification{ID: 2, UserID: arg.UserID, Type: arg.Type}, nil
		},
	)

	server := &Server{store: store}
	err := server.processPaymentCompletion(context.Background(), paymentRow, true, "txn-25")
	require.NoError(t, err)
}

func TestHandleVNPayIPNInvalidSignature(t *testing.T) {
	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)

	server := &Server{
		store: store,
		paymentService: &PaymentService{
			VNPay: vnpay.NewVNPayGateway(util.Config{
				VNPayHashSecret: "SECRET",
			}),
		},
	}
	router := gin.Default()
	router.GET("/api/subscriptions/vnpay/ipn", server.handleVNPayIPN)
	server.router = router

	req, err := http.NewRequest(http.MethodGet, "/api/subscriptions/vnpay/ipn?vnp_TxnRef=123&vnp_ResponseCode=00&vnp_TransactionStatus=00&vnp_Amount=10050&vnp_SecureHash=bad", nil)
	require.NoError(t, err)
	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)
	require.Contains(t, recorder.Body.String(), "\"RspCode\":\"97\"")
}

func TestHandleVNPayIPNSuccess(t *testing.T) {
	config := util.Config{VNPayHashSecret: "SECRET"}
	user, _ := randomUser(t)
	subscription := db.Subscription{ID: 12, UserID: user.ID, PlanID: 9, Status: db.SubscriptionStatusPENDING}
	plan := db.Plan{ID: 9, Name: "Monthly Plus", BillingCycle: "MONTHLY"}
	paymentRow := db.Payment{
		ID:             123,
		SubscriptionID: subscription.ID,
		Amount:         100.5,
		Status:         db.PaymentStatusPENDING,
	}

	ctrl := goMock.NewController(t)
	defer ctrl.Finish()
	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetPayment(goMock.Any(), int32(123)).Return(paymentRow, nil)
	store.EXPECT().ExecTx(goMock.Any(), goMock.Any()).DoAndReturn(func(ctx context.Context, fn func(db.Querier) error) error {
		return fn(store)
	})
	store.EXPECT().UpdatePayment(goMock.Any(), db.UpdatePaymentParams{
		ID: paymentRow.ID,
		Status: db.NullPaymentStatus{
			PaymentStatus: db.PaymentStatusCOMPLETED,
			Valid:         true,
		},
		GatewayTransactionID: sql.NullString{String: "9999", Valid: true},
	}).Return(paymentRow, nil)
	store.EXPECT().GetSubscription(goMock.Any(), paymentRow.SubscriptionID).Return(subscription, nil)
	store.EXPECT().GetPlan(goMock.Any(), subscription.PlanID).Return(plan, nil)
	store.EXPECT().UpdateSubscription(goMock.Any(), goMock.Any()).Return(db.Subscription{
		ID:        subscription.ID,
		UserID:    user.ID,
		PlanID:    subscription.PlanID,
		Status:    db.SubscriptionStatusACTIVE,
		EndDate:   sql.NullTime{Time: time.Now().UTC().AddDate(0, 1, 0), Valid: true},
		AutoRenew: true,
	}, nil)
	store.EXPECT().CreateInvoice(goMock.Any(), goMock.Any()).Return(db.Invoice{ID: 1}, nil)
	store.EXPECT().CreateNotification(goMock.Any(), goMock.Any()).DoAndReturn(
		func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			require.Equal(t, notificationTypeSubscriptionActivated, arg.Type)
			return db.Notification{ID: 1, UserID: arg.UserID, Type: arg.Type}, nil
		},
	)

	server := &Server{
		store: store,
		paymentService: &PaymentService{
			VNPay: vnpay.NewVNPayGateway(config),
		},
	}
	router := gin.Default()
	router.GET("/api/subscriptions/vnpay/ipn", server.handleVNPayIPN)
	server.router = router

	values := map[string]string{
		"vnp_Amount":            "10050",
		"vnp_ResponseCode":      "00",
		"vnp_TransactionNo":     "9999",
		"vnp_TransactionStatus": "00",
		"vnp_TxnRef":            "123",
	}
	values["vnp_SecureHash"] = signVNPayParams(values, config.VNPayHashSecret)

	req, err := http.NewRequest(
		http.MethodGet,
		"/api/subscriptions/vnpay/ipn?"+
			"vnp_Amount="+values["vnp_Amount"]+
			"&vnp_ResponseCode="+values["vnp_ResponseCode"]+
			"&vnp_TransactionNo="+values["vnp_TransactionNo"]+
			"&vnp_TransactionStatus="+values["vnp_TransactionStatus"]+
			"&vnp_TxnRef="+values["vnp_TxnRef"]+
			"&vnp_SecureHash="+values["vnp_SecureHash"],
		nil,
	)
	require.NoError(t, err)
	recorder := httptest.NewRecorder()
	server.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)
	require.Contains(t, recorder.Body.String(), "\"RspCode\":\"00\"")
}

func signVNPayParams(values map[string]string, secret string) string {
	raw := "vnp_Amount=" + values["vnp_Amount"] +
		"&vnp_ResponseCode=" + values["vnp_ResponseCode"] +
		"&vnp_TransactionNo=" + values["vnp_TransactionNo"] +
		"&vnp_TransactionStatus=" + values["vnp_TransactionStatus"] +
		"&vnp_TxnRef=" + values["vnp_TxnRef"]
	h := hmac.New(sha512.New, []byte(secret))
	h.Write([]byte(raw))
	return hex.EncodeToString(h.Sum(nil))
}

func TestBuildSubscriptionStatusResponseMarksActiveRenewalDue(t *testing.T) {
	plan := randomPlan()
	now := time.Now().UTC()
	latest := db.GetLatestSubscriptionPaymentByUserAndPlanRow{
		SubscriptionID:     72,
		PlanID:             plan.ID,
		SubscriptionStatus: db.SubscriptionStatusACTIVE,
		EndDate:            sql.NullTime{Time: now.Add(24 * time.Hour), Valid: true},
		AutoRenew:          true,
	}

	response := buildSubscriptionStatusResponse(plan, latest)
	require.True(t, response.HasActiveSubscription)
	require.False(t, response.HasPendingRenewal)
	require.True(t, response.CanRenew)
	require.True(t, response.RenewalRecommended)
	require.Equal(t, "ACTIVE_RENEWAL_DUE", response.CurrentState)
}

func TestBuildSubscriptionStatusResponseMarksExpiredRenewable(t *testing.T) {
	plan := randomPlan()
	now := time.Now().UTC()
	latest := db.GetLatestSubscriptionPaymentByUserAndPlanRow{
		SubscriptionID:     73,
		PlanID:             plan.ID,
		SubscriptionStatus: db.SubscriptionStatusEXPIRED,
		EndDate:            sql.NullTime{Time: now.Add(-24 * time.Hour), Valid: true},
		AutoRenew:          true,
	}

	response := buildSubscriptionStatusResponse(plan, latest)
	require.False(t, response.HasActiveSubscription)
	require.False(t, response.HasPendingRenewal)
	require.True(t, response.CanRenew)
	require.Equal(t, "EXPIRED_RENEWABLE", response.CurrentState)
}
