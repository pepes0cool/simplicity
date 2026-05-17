package tests

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/pepes0cool/simplicity/api"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

// Local struct definitions to match the unexported api response/request types
type entitlementFeatureResponse struct {
	DisplayName              string     `json:"display_name"`
	Description              string     `json:"description"`
	Enabled                  bool       `json:"enabled"`
	SourceTypes              []string   `json:"source_types,omitempty"`
	TemporaryUnlockExpiresAt *time.Time `json:"temporary_unlock_expires_at,omitempty"`
	RemainingCredits         int32      `json:"remaining_credits"`
}

type entitlementSubscriptionResponse struct {
	HasActiveSubscription bool       `json:"has_active_subscription"`
	Tier                  string     `json:"tier"`
	Status                string     `json:"status"`
	SubscriptionID        *int32     `json:"subscription_id,omitempty"`
	PlanID                *int32     `json:"plan_id,omitempty"`
	PlanName              *string    `json:"plan_name,omitempty"`
	EndsAt                *time.Time `json:"ends_at,omitempty"`
	AutoRenew             bool       `json:"auto_renew"`
}

type meEntitlementsResponse struct {
	ConsumerTier string                                `json:"consumer_tier"`
	Role         db.UserRole                           `json:"role"`
	Subscription entitlementSubscriptionResponse       `json:"subscription"`
	Features     map[string]entitlementFeatureResponse `json:"features"`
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

type redeemVoucherRequest struct {
	Code string `json:"code" binding:"required"`
}

type planPaymentStatusResponse struct {
	PaymentID       *int32     `json:"payment_id,omitempty"`
	PaymentProvider *string    `json:"payment_provider,omitempty"`
	Amount          *float64   `json:"amount,omitempty"`
	Currency        string     `json:"currency,omitempty"`
	Status          *string    `json:"status,omitempty"`
	ExpiresAt       *time.Time `json:"expires_at,omitempty"`
}

type userPlanResponse struct {
	ID                       int32                      `json:"id"`
	Name                     string                     `json:"name"`
	Price                    float64                    `json:"price"`
	BillingCycle             string                     `json:"billing_cycle"`
	Features                 []string                   `json:"features"`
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

func TestVoucherAndEntitlementsLifecycle(t *testing.T) {
	// 1. Create User and Admin
	userToken, _ := createTestUser(t, "user_vouchers@example.com", db.UserRoleUSER)
	adminToken, _ := createTestUser(t, "admin_vouchers@example.com", db.UserRoleADMIN)

	// 2. Admin creates a feature
	featureReq := api.CreateFeatureRequest{
		MachineName: "ai_workout_gen_v",
		DisplayName: "AI Workout Generator V",
		Description: "Allows generating workouts using AI for vouchers test",
	}
	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(featureReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/admin/features", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	// 2.5 Admin creates a subscription plan (required so Listing Plans is not empty in Step 7)
	price := 19.99
	createPlanReq := api.CreatePlanRequest{
		Name:         "Voucher Test Plan",
		Price:        &price,
		BillingCycle: "MONTHLY",
		Features:     []string{"ai_workout_gen_v"},
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(createPlanReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/admin/plans", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	// 3. User lists subscriptions and checks getMyEntitlements (initially free/inactive)
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/me/entitlements", nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var entitlementsRes meEntitlementsResponse
	err := json.Unmarshal(recorder.Body.Bytes(), &entitlementsRes)
	require.NoError(t, err)
	require.Equal(t, "FREE", entitlementsRes.ConsumerTier)

	// Check specific feature is disabled/no credits
	featureState, ok := entitlementsRes.Features["ai_workout_gen_v"]
	if ok {
		require.False(t, featureState.Enabled)
		require.Equal(t, int32(0), featureState.RemainingCredits)
	}

	// 4. Admin creates an AI credits voucher
	active := true
	durationDays := int32(7)
	featureKey := "ai_workout_gen_v"
	creditAmount := int32(10)

	createVoucherReq := struct {
		Code         string  `json:"code"`
		VoucherType  string  `json:"voucher_type"`
		Active       *bool   `json:"active"`
		PerUserLimit int32   `json:"per_user_limit"`
		DurationDays *int32  `json:"duration_days"`
		FeatureKey   *string `json:"feature_key"`
		CreditAmount *int32  `json:"credit_amount"`
	}{
		Code:         "TESTAI10",
		VoucherType:  "ai_credits",
		Active:       &active,
		PerUserLimit: 1,
		DurationDays: &durationDays,
		FeatureKey:   &featureKey,
		CreditAmount: &creditAmount,
	}

	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(createVoucherReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/admin/vouchers", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var voucherRes voucherResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &voucherRes)
	require.NoError(t, err)
	voucherID := voucherRes.ID
	require.Equal(t, "TESTAI10", voucherRes.Code)
	require.Equal(t, "ai_credits", voucherRes.VoucherType)

	// 5. Regular user redeems the voucher
	redeemReq := redeemVoucherRequest{
		Code: "TESTAI10",
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(redeemReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/vouchers/redeem", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var redeemRes redeemVoucherResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &redeemRes)
	require.NoError(t, err)
	require.Equal(t, int32(10), redeemRes.GrantedCredits[0].CreditAmount)
	require.Equal(t, "ai_workout_gen_v", redeemRes.GrantedCredits[0].FeatureKey)

	// 6. User gets entitlements again to verify feature credits are granted
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/me/entitlements", nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	err = json.Unmarshal(recorder.Body.Bytes(), &entitlementsRes)
	require.NoError(t, err)
	featureState = entitlementsRes.Features["ai_workout_gen_v"]
	require.True(t, featureState.Enabled)
	require.Equal(t, int32(10), featureState.RemainingCredits)

	// 7. Regular user lists subscriptions
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/subscriptions/plans", nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var userPlans []userPlanResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &userPlans)
	require.NoError(t, err)
	require.NotEmpty(t, userPlans)

	// Get specific plan status
	targetPlanID := userPlans[0].ID
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, fmt.Sprintf("/api/subscriptions/status?plan_id=%d", targetPlanID), nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var subStatus subscriptionStatusResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &subStatus)
	require.NoError(t, err)
	require.Equal(t, targetPlanID, subStatus.PlanID)

	// 8. Admin disables the voucher
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/admin/vouchers/%d/disable", voucherID), nil)
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var disabledVoucher voucherResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &disabledVoucher)
	require.NoError(t, err)
	require.False(t, disabledVoucher.Active)

	// Verify database state directly
	dbVoucher, err := testStore.GetVoucherCode(context.Background(), voucherID)
	require.NoError(t, err)
	require.False(t, dbVoucher.Active)
}
