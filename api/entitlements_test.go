package api

import (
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

func newEntitlementsTestServer(t *testing.T, store db.Store) *Server {
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.Default()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.GET("/api/me/entitlements", server.getMyEntitlements)

	server.router = router
	return server
}

func entitlementCatalog() []db.SubscriptionFeature {
	return []db.SubscriptionFeature{
		{MachineName: "ai_form_check", DisplayName: "AI Form Check", Description: "Form analysis"},
		{MachineName: "ai_form_check_history", DisplayName: "AI Form Check History", Description: "Form history"},
		{MachineName: "ai_plan_generation", DisplayName: "AI Plan Generation", Description: "Plan generation"},
		{MachineName: "ai_meal_generation", DisplayName: "AI Meal Generation", Description: "Meal generation"},
		{MachineName: "premium_ai_priority", DisplayName: "Premium AI Priority", Description: "Priority queue"},
	}
}

func TestBuildEffectiveEntitlements_FreeTierWithChallengeGrantAndCredits(t *testing.T) {
	expiresAt := time.Date(2026, 5, 20, 10, 0, 0, 0, time.UTC)

	response := buildEffectiveEntitlements(entitlementResolutionInput{
		Role:    db.UserRoleUSER,
		Catalog: entitlementCatalog(),
		FeatureGrants: []db.FeatureEntitlementGrant{
			{
				FeatureMachineName: "ai_form_check",
				SourceType:         db.EntitlementSourceTypeCHALLENGE,
				ExpiresAt:          sql.NullTime{Time: expiresAt, Valid: true},
			},
		},
		FeatureCredits: []db.FeatureCreditGrant{
			{
				FeatureMachineName: "ai_plan_generation",
				SourceType:         db.EntitlementSourceTypeVOUCHER,
				RemainingCredits:   2,
			},
		},
	})

	require.Equal(t, consumerTierFree, response.ConsumerTier)
	require.Equal(t, subscriptionNone, response.Subscription.Status)
	require.False(t, response.Subscription.HasActiveSubscription)

	formCheck := response.Features["ai_form_check"]
	require.True(t, formCheck.Enabled)
	require.Equal(t, []string{string(db.EntitlementSourceTypeCHALLENGE)}, formCheck.SourceTypes)
	require.NotNil(t, formCheck.TemporaryUnlockExpiresAt)
	require.Equal(t, expiresAt, *formCheck.TemporaryUnlockExpiresAt)

	planGeneration := response.Features["ai_plan_generation"]
	require.True(t, planGeneration.Enabled)
	require.Equal(t, int32(2), planGeneration.RemainingCredits)
	require.Equal(t, []string{string(db.EntitlementSourceTypeVOUCHER)}, planGeneration.SourceTypes)

	priority := response.Features["premium_ai_priority"]
	require.False(t, priority.Enabled)
	require.Zero(t, priority.RemainingCredits)
}

func TestBuildEffectiveEntitlements_SubscriptionAndCreditsCombine(t *testing.T) {
	expiresSoon := time.Date(2026, 5, 18, 8, 0, 0, 0, time.UTC)
	expiresLater := time.Date(2026, 5, 22, 8, 0, 0, 0, time.UTC)

	response := buildEffectiveEntitlements(entitlementResolutionInput{
		Role:    db.UserRoleTRAINER,
		Catalog: entitlementCatalog(),
		ActiveSubscriptions: []db.ListActiveSubscriptionEntitlementsForUserRow{
			{
				SubscriptionID: 91,
				PlanID:         7,
				PlanName:       "Plus Monthly",
				Features: []string{
					"ai_form_check",
					"ai_meal_generation",
					"premium_ai_priority",
				},
				AutoRenew: true,
				EndDate:   sql.NullTime{Time: expiresLater, Valid: true},
			},
		},
		FeatureGrants: []db.FeatureEntitlementGrant{
			{
				FeatureMachineName: "ai_form_check",
				SourceType:         db.EntitlementSourceTypeADMIN,
				ExpiresAt:          sql.NullTime{Time: expiresSoon, Valid: true},
			},
		},
		FeatureCredits: []db.FeatureCreditGrant{
			{
				FeatureMachineName: "ai_meal_generation",
				SourceType:         db.EntitlementSourceTypeCHALLENGE,
				RemainingCredits:   1,
			},
		},
	})

	require.Equal(t, consumerTierPlus, response.ConsumerTier)
	require.Equal(t, db.UserRoleTRAINER, response.Role)
	require.True(t, response.Subscription.HasActiveSubscription)
	require.Equal(t, subscriptionActive, response.Subscription.Status)
	require.NotNil(t, response.Subscription.PlanName)
	require.Equal(t, "Plus Monthly", *response.Subscription.PlanName)
	require.NotNil(t, response.Subscription.SubscriptionID)
	require.Equal(t, int32(91), *response.Subscription.SubscriptionID)

	formCheck := response.Features["ai_form_check"]
	require.True(t, formCheck.Enabled)
	require.Equal(t, []string{
		string(db.EntitlementSourceTypeSUBSCRIPTION),
		string(db.EntitlementSourceTypeADMIN),
	}, formCheck.SourceTypes)
	require.NotNil(t, formCheck.TemporaryUnlockExpiresAt)
	require.Equal(t, expiresSoon, *formCheck.TemporaryUnlockExpiresAt)

	mealGeneration := response.Features["ai_meal_generation"]
	require.True(t, mealGeneration.Enabled)
	require.Equal(t, int32(1), mealGeneration.RemainingCredits)
	require.Equal(t, []string{
		string(db.EntitlementSourceTypeSUBSCRIPTION),
		string(db.EntitlementSourceTypeCHALLENGE),
	}, mealGeneration.SourceTypes)
}

func TestGetMyEntitlementsAPI(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	catalog := entitlementCatalog()
	subscriptionEndsAt := time.Date(2026, 6, 1, 12, 0, 0, 0, time.UTC)
	grantExpiresAt := time.Date(2026, 5, 17, 12, 0, 0, 0, time.UTC)

	store.EXPECT().
		ListSubscriptionFeatures(gomock.Any()).
		Times(1).
		Return(catalog, nil)
	store.EXPECT().
		ListActiveSubscriptionEntitlementsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.ListActiveSubscriptionEntitlementsForUserRow{
			{
				SubscriptionID: 5,
				PlanID:         2,
				PlanName:       "Plus Monthly",
				Features: []string{
					"ai_form_check",
					"ai_plan_generation",
				},
				AutoRenew: true,
				EndDate:   sql.NullTime{Time: subscriptionEndsAt, Valid: true},
			},
		}, nil)
	store.EXPECT().
		ListActiveFeatureEntitlementGrantsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.FeatureEntitlementGrant{
			{
				FeatureMachineName: "ai_form_check_history",
				SourceType:         db.EntitlementSourceTypeCHALLENGE,
				ExpiresAt:          sql.NullTime{Time: grantExpiresAt, Valid: true},
			},
		}, nil)
	store.EXPECT().
		ListActiveFeatureCreditGrantsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.FeatureCreditGrant{
			{
				FeatureMachineName: "ai_plan_generation",
				SourceType:         db.EntitlementSourceTypeVOUCHER,
				RemainingCredits:   3,
			},
		}, nil)

	server := newEntitlementsTestServer(t, store)
	recorder := httptest.NewRecorder()

	request, err := http.NewRequest(http.MethodGet, "/api/me/entitlements", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response meEntitlementsResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &response)
	require.NoError(t, err)

	require.Equal(t, consumerTierPlus, response.ConsumerTier)
	require.Equal(t, subscriptionActive, response.Subscription.Status)
	require.NotNil(t, response.Subscription.PlanName)
	require.Equal(t, "Plus Monthly", *response.Subscription.PlanName)

	formCheck := response.Features["ai_form_check"]
	require.True(t, formCheck.Enabled)
	require.Equal(t, []string{string(db.EntitlementSourceTypeSUBSCRIPTION)}, formCheck.SourceTypes)

	formHistory := response.Features["ai_form_check_history"]
	require.True(t, formHistory.Enabled)
	require.NotNil(t, formHistory.TemporaryUnlockExpiresAt)
	require.Equal(t, grantExpiresAt, *formHistory.TemporaryUnlockExpiresAt)

	planGeneration := response.Features["ai_plan_generation"]
	require.True(t, planGeneration.Enabled)
	require.Equal(t, int32(3), planGeneration.RemainingCredits)
	require.Equal(t, []string{
		string(db.EntitlementSourceTypeSUBSCRIPTION),
		string(db.EntitlementSourceTypeVOUCHER),
	}, planGeneration.SourceTypes)
}

func TestGetMyEntitlementsAPI_ActiveSubscriptionGrantsPlusFeatures(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		ListSubscriptionFeatures(gomock.Any()).
		Times(1).
		Return(entitlementCatalog(), nil)
	store.EXPECT().
		ListActiveSubscriptionEntitlementsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.ListActiveSubscriptionEntitlementsForUserRow{
			{
				SubscriptionID: 8,
				PlanID:         3,
				PlanName:       "Plus Monthly",
				Features: []string{
					"ai_form_check",
					"ai_plan_generation",
					"premium_ai_priority",
				},
				AutoRenew: true,
			},
		}, nil)
	store.EXPECT().
		ListActiveFeatureEntitlementGrantsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.FeatureEntitlementGrant{}, nil)
	store.EXPECT().
		ListActiveFeatureCreditGrantsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.FeatureCreditGrant{}, nil)

	server := newEntitlementsTestServer(t, store)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodGet, "/api/me/entitlements", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response meEntitlementsResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Equal(t, consumerTierPlus, response.ConsumerTier)
	require.True(t, response.Features["ai_form_check"].Enabled)
	require.True(t, response.Features["ai_plan_generation"].Enabled)
	require.True(t, response.Features["premium_ai_priority"].Enabled)
}

func TestGetMyEntitlementsAPI_NoSubscriptionReturnsFreeTier(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		ListSubscriptionFeatures(gomock.Any()).
		Times(1).
		Return(entitlementCatalog(), nil)
	store.EXPECT().
		ListActiveSubscriptionEntitlementsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.ListActiveSubscriptionEntitlementsForUserRow{}, nil)
	store.EXPECT().
		ListActiveFeatureEntitlementGrantsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.FeatureEntitlementGrant{}, nil)
	store.EXPECT().
		ListActiveFeatureCreditGrantsForUser(gomock.Any(), gomock.Any()).
		Times(1).
		Return([]db.FeatureCreditGrant{}, nil)

	server := newEntitlementsTestServer(t, store)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodGet, "/api/me/entitlements", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusOK, recorder.Code)

	var response meEntitlementsResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	require.Equal(t, consumerTierFree, response.ConsumerTier)
	require.Equal(t, subscriptionNone, response.Subscription.Status)
	require.False(t, response.Subscription.HasActiveSubscription)
	require.Nil(t, response.Subscription.PlanName)
	require.False(t, response.Features["ai_form_check"].Enabled)
	require.Zero(t, response.Features["ai_form_check"].RemainingCredits)
}
