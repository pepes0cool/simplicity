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

	mockdb "github.com/pepes0cool/simplicity/db/mock"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
	"go.uber.org/mock/gomock"
)

func testContext() context.Context { return context.Background() }

func sampleSuggestion(id int64, userID int32) db.PersonalizationSuggestion {
	return db.PersonalizationSuggestion{
		ID:             id,
		UserID:         userID,
		SuggestionType: suggestionTypeMacroAdjustment,
		Title:          "Reduce daily calories",
		Body:           "Plateau detected.",
		Payload:        json.RawMessage(`{"action":"reduce_calories"}`),
		Status:         "pending",
		CreatedAt:      time.Now(),
	}
}

func TestListPersonalizationSuggestions_Success(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	expected := []db.PersonalizationSuggestion{sampleSuggestion(1, user.ID)}
	store.EXPECT().
		ListUserSuggestions(gomock.Any(), gomock.Any()).
		Times(1).
		Return(expected, nil)

	server := newPersonalizationTestServer(t, store)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodGet, "/api/personalization/suggestions", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusOK, recorder.Code)
}

func doOutcomeRequest(t *testing.T, server *Server, userID int32, role db.UserRole, path string, body map[string]string) *httptest.ResponseRecorder {
	t.Helper()
	raw, err := json.Marshal(body)
	require.NoError(t, err)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodPost, path, bytes.NewReader(raw))
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, userID, role, time.Minute)
	server.Router().ServeHTTP(recorder, request)
	return recorder
}

func TestSubmitSuggestionOutcome_Success(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	existing := sampleSuggestion(7, user.ID)
	store.EXPECT().
		GetSuggestionByID(gomock.Any(), gomock.Eq(int64(7))).
		Times(1).
		Return(existing, nil)
	stubPersonalizationApplyAccess(store, []db.ListActiveSubscriptionEntitlementsForUserRow{{Features: []string{featureAIPersonalizationApply}}}, nil, nil)

	resolved := existing
	resolved.Status = "accepted"
	store.EXPECT().
		UpdateSuggestionOutcome(gomock.Any(), gomock.Eq(db.UpdateSuggestionOutcomeParams{
			ID:            7,
			UserID:        user.ID,
			Status:        "accepted",
			OutcomeReason: sql.NullString{String: "looks good", Valid: true},
		})).
		Times(1).
		Return(resolved, nil)

	server := newPersonalizationTestServer(t, store)
	recorder := doOutcomeRequest(t, server, user.ID, user.Role, "/api/personalization/suggestions/7/outcome", map[string]string{
		"outcome": "accepted",
		"reason":  "looks good",
	})
	require.Equal(t, http.StatusOK, recorder.Code)
}

func TestSubmitSuggestionOutcome_AcceptedRequiresPremiumAccess(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	existing := sampleSuggestion(7, user.ID)
	store.EXPECT().
		GetSuggestionByID(gomock.Any(), gomock.Eq(int64(7))).
		Times(1).
		Return(existing, nil)
	stubPersonalizationApplyAccess(store, nil, nil, nil)

	server := newPersonalizationTestServer(t, store)
	recorder := doOutcomeRequest(t, server, user.ID, user.Role, "/api/personalization/suggestions/7/outcome", map[string]string{
		"outcome": "accepted",
	})
	require.Equal(t, http.StatusForbidden, recorder.Code)

	var body map[string]any
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &body))
	require.Equal(t, "FEATURE_ACCESS_REQUIRED", body["error_code"])
}

func TestSubmitSuggestionOutcome_DismissedDoesNotRequirePremiumAccess(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	existing := sampleSuggestion(7, user.ID)
	store.EXPECT().
		GetSuggestionByID(gomock.Any(), gomock.Eq(int64(7))).
		Times(1).
		Return(existing, nil)

	resolved := existing
	resolved.Status = "dismissed"
	store.EXPECT().
		UpdateSuggestionOutcome(gomock.Any(), gomock.Eq(db.UpdateSuggestionOutcomeParams{
			ID:            7,
			UserID:        user.ID,
			Status:        "dismissed",
			OutcomeReason: sql.NullString{},
		})).
		Times(1).
		Return(resolved, nil)

	server := newPersonalizationTestServer(t, store)
	recorder := doOutcomeRequest(t, server, user.ID, user.Role, "/api/personalization/suggestions/7/outcome", map[string]string{
		"outcome": "dismissed",
	})
	require.Equal(t, http.StatusOK, recorder.Code)
}

func stubPersonalizationApplyAccess(
	store *mockdb.MockStore,
	activeSubscriptions []db.ListActiveSubscriptionEntitlementsForUserRow,
	featureGrants []db.FeatureEntitlementGrant,
	featureCredits []db.FeatureCreditGrant,
) {
	store.EXPECT().
		ListActiveSubscriptionEntitlementsForUser(gomock.Any(), gomock.Any()).
		Return(activeSubscriptions, nil).
		AnyTimes()
	store.EXPECT().
		ListActiveFeatureEntitlementGrantsForUser(gomock.Any(), gomock.Any()).
		Return(featureGrants, nil).
		AnyTimes()
	store.EXPECT().
		ListActiveFeatureCreditGrantsForUser(gomock.Any(), gomock.Any()).
		Return(featureCredits, nil).
		AnyTimes()
}

func TestSubmitSuggestionOutcome_InvalidOutcome(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	// No store calls expected; validation fails first.

	server := newPersonalizationTestServer(t, store)
	recorder := doOutcomeRequest(t, server, user.ID, user.Role, "/api/personalization/suggestions/7/outcome", map[string]string{
		"outcome": "maybe_later",
	})
	require.Equal(t, http.StatusBadRequest, recorder.Code)
}

func TestSubmitSuggestionOutcome_NotOwner(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	// Suggestion belongs to a different user.
	existing := sampleSuggestion(7, user.ID+1)
	store.EXPECT().
		GetSuggestionByID(gomock.Any(), gomock.Eq(int64(7))).
		Times(1).
		Return(existing, nil)
	// UpdateSuggestionOutcome must NOT be called.

	server := newPersonalizationTestServer(t, store)
	recorder := doOutcomeRequest(t, server, user.ID, user.Role, "/api/personalization/suggestions/7/outcome", map[string]string{
		"outcome": "accepted",
	})
	require.Equal(t, http.StatusNotFound, recorder.Code)
}

func TestEvaluateUserPersonalization_NoPlanSkips(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		GetCurrentAIPlan(gomock.Any(), gomock.Eq(user.ID)).
		Times(1).
		Return(db.AiPlan{}, sql.ErrNoRows)

	server := &Server{store: store}
	res, err := server.evaluateUserPersonalization(testContext(), user.ID)
	require.NoError(t, err)
	require.Equal(t, "no_current_plan", res.Reason)
	require.Equal(t, 0, res.Generated)
}

func TestEvaluateUserPersonalization_DedupSkips(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetCurrentAIPlan(gomock.Any(), gomock.Eq(user.ID)).Times(1).Return(db.AiPlan{
		ID:                  10,
		DailyTargetCalories: 2000,
		SessionsPerWeek:     4,
		PrimaryGoal:         db.NullUserGoal{UserGoal: db.UserGoalWEIGHTLOSS, Valid: true},
	}, nil)

	now := time.Now()
	store.EXPECT().ListUserBodyMetricsBetween(gomock.Any(), gomock.Any()).Times(1).Return([]db.UserBodyMetric{
		bodyMetric(80.0, now.Add(-13*24*time.Hour)),
		bodyMetric(80.0, now.Add(-12*24*time.Hour)),
		bodyMetric(80.0, now.Add(-2*24*time.Hour)),
		bodyMetric(80.0, now.Add(-1*24*time.Hour)),
	}, nil)
	store.EXPECT().SumLoggedNutritionByDay(gomock.Any(), gomock.Any()).Times(1).Return([]db.SumLoggedNutritionByDayRow{
		nutritionDay(2000), nutritionDay(2000), nutritionDay(2000), nutritionDay(2000),
	}, nil)
	store.EXPECT().CountCompletedWorkoutSessionsSince(gomock.Any(), gomock.Any()).Times(1).Return(int32(4), nil)

	// One macro_adjustment expected (stall + high adherence), but a pending one already exists -> dedup.
	store.EXPECT().
		CountPendingSuggestionsByType(gomock.Any(), gomock.Eq(db.CountPendingSuggestionsByTypeParams{
			UserID:         user.ID,
			SuggestionType: suggestionTypeMacroAdjustment,
		})).
		Times(1).
		Return(int32(1), nil)
	// CreateSuggestion must NOT be called.
	store.EXPECT().CreatePersonalizationLog(gomock.Any(), gomock.Any()).Times(1).Return(db.PersonalizationLog{}, nil)

	server := &Server{store: store}
	res, err := server.evaluateUserPersonalization(testContext(), user.ID)
	require.NoError(t, err)
	require.Equal(t, 0, res.Generated)
	require.Equal(t, 1, res.SkippedDuplicate)
}

func TestEvaluateUserPersonalization_GeneratesSuggestion(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().GetCurrentAIPlan(gomock.Any(), gomock.Eq(user.ID)).Times(1).Return(db.AiPlan{
		ID:                  10,
		DailyTargetCalories: 2000,
		SessionsPerWeek:     4,
		PrimaryGoal:         db.NullUserGoal{UserGoal: db.UserGoalWEIGHTLOSS, Valid: true},
	}, nil)

	now := time.Now()
	store.EXPECT().ListUserBodyMetricsBetween(gomock.Any(), gomock.Any()).Times(1).Return([]db.UserBodyMetric{
		bodyMetric(80.0, now.Add(-13*24*time.Hour)),
		bodyMetric(80.0, now.Add(-12*24*time.Hour)),
		bodyMetric(80.0, now.Add(-2*24*time.Hour)),
		bodyMetric(80.0, now.Add(-1*24*time.Hour)),
	}, nil)
	store.EXPECT().SumLoggedNutritionByDay(gomock.Any(), gomock.Any()).Times(1).Return([]db.SumLoggedNutritionByDayRow{
		nutritionDay(2000), nutritionDay(2000), nutritionDay(2000), nutritionDay(2000),
	}, nil)
	store.EXPECT().CountCompletedWorkoutSessionsSince(gomock.Any(), gomock.Any()).Times(1).Return(int32(4), nil)

	store.EXPECT().
		CountPendingSuggestionsByType(gomock.Any(), gomock.Eq(db.CountPendingSuggestionsByTypeParams{
			UserID:         user.ID,
			SuggestionType: suggestionTypeMacroAdjustment,
		})).
		Times(1).
		Return(int32(0), nil)
	store.EXPECT().CreateSuggestion(gomock.Any(), gomock.Any()).Times(1).Return(db.PersonalizationSuggestion{}, nil)
	store.EXPECT().CreatePersonalizationLog(gomock.Any(), gomock.Any()).Times(1).Return(db.PersonalizationLog{}, nil)

	server := &Server{store: store}
	res, err := server.evaluateUserPersonalization(testContext(), user.ID)
	require.NoError(t, err)
	require.Equal(t, 1, res.Generated)
	require.Equal(t, 0, res.SkippedDuplicate)
}
