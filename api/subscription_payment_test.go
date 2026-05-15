package api

import (
	"bytes"
	"context"
	"database/sql"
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
	"github.com/pepes0cool/simplicity/token"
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

	server.router = router
	return server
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
