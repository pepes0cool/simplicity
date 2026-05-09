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

func TestNutritionLifecycle(t *testing.T) {
	// 1. Create Nutritionist and User
	nutritionistToken, _ := createTestUser(t, "nutri@example.com", db.UserRoleNUTRITIONIST)
	userToken, user := createTestUser(t, "user_nutri@example.com", db.UserRoleUSER)

	// 2. Seed some food
	var foodID int32
	err := testDB.QueryRow(`INSERT INTO foods (name, calories, protein_g, carbs_g, fat_g, category) 
		VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
		"Chicken Breast", 165, 31, 0, 3.6, "HOMEMADE").Scan(&foodID)
	require.NoError(t, err)

	// 3. Nutritionist creates a meal plan
	createMealPlanReq := api.CreateMealPlanRequest{
		Title:       "High Protein Plan",
		Description: ptr("A plan focused on muscle gain"),
		IsPublic:    true,
		DietTags:    []db.DietType{db.DietTypeNONE},
		Items: []api.CreateMealPlanItemRequest{
			{
				FoodID:             foodID,
				DayNumber:          1,
				MealTime:           db.MealTimeLUNCH,
				QuantityMultiplier: 1.5,
				OrderNo:            1,
			},
		},
	}
	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(createMealPlanReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/meal_plan", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+nutritionistToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var planRes api.MealPlanResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &planRes)
	require.NoError(t, err)
	planID := planRes.ID

	// Verify Meal Plan in DB
	dbPlan, err := testStore.GetMealPlan(context.Background(), planID)
	require.NoError(t, err)
	require.Equal(t, createMealPlanReq.Title, dbPlan.Title)

	// 4. User applies the meal plan
	applyReq := struct {
		StartDate string `json:"start_date"`
	}{StartDate: time.Now().Format("2006-01-02")}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(applyReq)
	req, _ = http.NewRequest(http.MethodPut, fmt.Sprintf("/api/nutrition/meal_plan/%d/apply", planID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// 5. User views daily diary
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, fmt.Sprintf("/api/nutrition/diary?date=%s", applyReq.StartDate), nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var diaryRes api.DailyDiaryResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &diaryRes)
	require.NoError(t, err)
	require.NotEmpty(t, diaryRes.Meals)

	// 6. User logs a planned meal
	plannedItemID := diaryRes.Meals[0].Items[0].ID
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodPut, fmt.Sprintf("/api/nutrition/consume/%d", plannedItemID), nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify consumption in DB
	now := time.Now()
	dateOnly := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, time.UTC)
	diary, err := testStore.GetDailyNutritionDiary(context.Background(), db.GetDailyNutritionDiaryParams{
		UserID:  user.ID,
		LogDate: dateOnly,
	})
	require.NoError(t, err)
	found := false
	for _, log := range diary {
		if log.ID == plannedItemID {
			require.Equal(t, "LOGGED", string(log.Status))
			found = true
			break
		}
	}
	require.True(t, found, "Planned item not found in diary")
}

func TestNutritionSearchAndLookup(t *testing.T) {
	userToken, _ := createTestUser(t, "user_search@example.com", db.UserRoleUSER)

	// 1. Seed some food
	_, err := testDB.Exec(`INSERT INTO foods (name, calories, protein_g, carbs_g, fat_g, category) 
		VALUES ($1, $2, $3, $4, $5, $6)`,
		"Greek Yogurt", 100, 10, 4, 3, "HOMEMADE")
	require.NoError(t, err)

	// 2. Search for food
	recorder := httptest.NewRecorder()
	req, _ := http.NewRequest(http.MethodGet, "/api/foods/search?q=Greek", nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var searchRes struct {
		Data struct {
			Foods []api.FoodSearchItemResponse `json:"foods"`
		} `json:"data"`
	}
	err = json.Unmarshal(recorder.Body.Bytes(), &searchRes)
	require.NoError(t, err)
	require.NotEmpty(t, searchRes.Data.Foods)
	require.Equal(t, "Greek Yogurt", searchRes.Data.Foods[0].Name)
}

func TestNutritionistMealPlanManagement(t *testing.T) {
	nutriToken, _ := createTestUser(t, "nutri_mgr@example.com", db.UserRoleNUTRITIONIST)
	_, _ = createTestUser(t, "nutri_other@example.com", db.UserRoleNUTRITIONIST)

	// 1. Seed food
	var foodID int32
	err := testDB.QueryRow(`INSERT INTO foods (name, calories, protein_g, carbs_g, fat_g, category) 
		VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
		"Quinoa", 120, 4, 21, 2, "HOMEMADE").Scan(&foodID)
	require.NoError(t, err)

	// 2. Nutri creates a plan
	createReq := api.CreateMealPlanRequest{
		Title:    "Quinoa Plan",
		DietTags: []db.DietType{db.DietTypeNONE},
		Items: []api.CreateMealPlanItemRequest{
			{FoodID: foodID, DayNumber: 1, MealTime: db.MealTimeBREAKFAST, QuantityMultiplier: 1, OrderNo: 1},
		},
	}
	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(createReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/meal_plan", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+nutriToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var planRes api.MealPlanResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &planRes)
	require.NoError(t, err)
	planID := planRes.ID

	// 3. Verify plan existence in DB
	_, err = testStore.GetMealPlan(context.Background(), planID)
	require.NoError(t, err)
}

func ptr[T any](v T) *T {
	return &v
}
