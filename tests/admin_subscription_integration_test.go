package tests

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/pepes0cool/simplicity/api"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestAdminSubscriptionLifecycle(t *testing.T) {
	// 1. Create Admin
	adminToken, _ := createTestUser(t, "admin_sub@example.com", db.UserRoleADMIN)

	// 2. Create Features
	features := []api.CreateFeatureRequest{
		{
			MachineName: "ai_workout_gen",
			DisplayName: "AI Workout Generator",
			Description: "Allows generating workouts using AI",
		},
		{
			MachineName: "unlimited_meal_plans",
			DisplayName: "Unlimited Meal Plans",
			Description: "Allows creating unlimited meal plans",
		},
	}

	for _, feat := range features {
		recorder := httptest.NewRecorder()
		body, _ := json.Marshal(feat)
		req, _ := http.NewRequest(http.MethodPost, "/api/admin/features", bytes.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+adminToken)
		testServer.Router().ServeHTTP(recorder, req)
		require.Equal(t, http.StatusCreated, recorder.Code)
	}

	// 3. List Features
	recorder := httptest.NewRecorder()
	req, _ := http.NewRequest(http.MethodGet, "/api/admin/features", nil)
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var listFeats []db.SubscriptionFeature
	err := json.Unmarshal(recorder.Body.Bytes(), &listFeats)
	require.NoError(t, err)
	featureNames := make(map[string]struct{}, len(listFeats))
	for _, feature := range listFeats {
		featureNames[feature.MachineName] = struct{}{}
	}
	require.Contains(t, featureNames, "ai_workout_gen")
	require.Contains(t, featureNames, "unlimited_meal_plans")

	// 4. Create Plan
	price := 19.99
	createPlanReq := api.CreatePlanRequest{
		Name:         "Premium Plan",
		Price:        &price,
		BillingCycle: "MONTHLY",
		Features:     []string{"ai_workout_gen", "unlimited_meal_plans"},
	}

	recorder = httptest.NewRecorder()
	body, _ := json.Marshal(createPlanReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/admin/plans", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var planRes db.Plan
	err = json.Unmarshal(recorder.Body.Bytes(), &planRes)
	require.NoError(t, err)
	planID := planRes.ID

	// 5. Update Plan
	newName := "Premium Plus"
	newPrice := 29.99
	updatePlanReq := api.UpdatePlanRequestBody{
		Name:  &newName,
		Price: &newPrice,
	}

	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(updatePlanReq)
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/admin/plans/%d", planID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var updatedPlan db.Plan
	err = json.Unmarshal(recorder.Body.Bytes(), &updatedPlan)
	require.NoError(t, err)
	require.Equal(t, newName, updatedPlan.Name)
	require.Equal(t, newPrice, updatedPlan.Price)

	// 6. Delete Plan
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/admin/plans/%d", planID), nil)
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify deletion in DB
	_, err = testStore.GetPlan(context.Background(), planID)
	require.Error(t, err)
	require.Equal(t, sql.ErrNoRows, err)

	// 7. Delete Feature
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodDelete, "/api/admin/features/ai_workout_gen", nil)
	req.Header.Set("Authorization", "Bearer "+adminToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify feature deletion in DB
	_, err = testStore.GetSubscriptionFeature(context.Background(), "ai_workout_gen")
	require.Error(t, err)
	require.Equal(t, sql.ErrNoRows, err)
}
