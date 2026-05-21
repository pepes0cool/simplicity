package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

type mockNutritionStore struct {
	db.Store
	execTxFn                        func(ctx context.Context, fn func(q db.Querier) error) error
	createMealPlanTxFn              func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error)
	listPublicMealPlansFn           func(ctx context.Context, arg db.ListPublicMealPlansParams) ([]db.ListPublicMealPlansRow, error)
	listMyMealPlansFn               func(ctx context.Context, arg db.ListMyMealPlansParams) ([]db.ListMyMealPlansRow, error)
	getMealPlanFn                   func(ctx context.Context, id int32) (db.MealPlan, error)
	getAIPlanByIDForUserFn          func(ctx context.Context, arg db.GetAIPlanByIDForUserParams) (db.AiPlan, error)
	getCurrentAIPlanFn              func(ctx context.Context, userID int32) (db.AiPlan, error)
	createNotificationFn            func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error)
	clearCurrentAIMealPlansFn       func(ctx context.Context, userID sql.NullInt32) error
	markAIMealPlanCurrentFn         func(ctx context.Context, arg db.MarkAIMealPlanCurrentParams) (db.MealPlan, error)
	deleteMealPlanFn                func(ctx context.Context, arg db.DeleteMealPlanParams) (db.DeleteMealPlanRow, error)
	listMealPlanItemsWithFoodFn     func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error)
	checkActiveConnectionFn         func(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error)
	applyMealPlanTxFn               func(ctx context.Context, arg db.ApplyMealPlanTxParams) error
	getDailyNutritionDiaryFn        func(ctx context.Context, arg db.GetDailyNutritionDiaryParams) ([]db.UserNutritionLog, error)
	consumePlannedLogFn             func(ctx context.Context, arg db.ConsumePlannedLogParams) (db.UserNutritionLog, error)
	createManualNutritionLogFn      func(ctx context.Context, arg db.CreateManualNutritionLogParams) (db.UserNutritionLog, error)
	getDailyWorkoutCaloriesBurnedFn func(ctx context.Context, arg db.GetDailyWorkoutCaloriesBurnedParams) (float64, error)
	getRandomFoodsFn                func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error)
	getRandomHighProteinFoodsFn     func(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error)
}

func (m *mockNutritionStore) ExecTx(ctx context.Context, fn func(q db.Querier) error) error {
	return m.execTxFn(ctx, fn)
}
func (m *mockNutritionStore) CreateMealPlanTx(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
	return m.createMealPlanTxFn(ctx, arg)
}
func (m *mockNutritionStore) ListPublicMealPlans(ctx context.Context, arg db.ListPublicMealPlansParams) ([]db.ListPublicMealPlansRow, error) {
	return m.listPublicMealPlansFn(ctx, arg)
}
func (m *mockNutritionStore) ListMyMealPlans(ctx context.Context, arg db.ListMyMealPlansParams) ([]db.ListMyMealPlansRow, error) {
	return m.listMyMealPlansFn(ctx, arg)
}
func (m *mockNutritionStore) GetMealPlan(ctx context.Context, id int32) (db.MealPlan, error) {
	return m.getMealPlanFn(ctx, id)
}
func (m *mockNutritionStore) GetAIPlanByIDForUser(ctx context.Context, arg db.GetAIPlanByIDForUserParams) (db.AiPlan, error) {
	return m.getAIPlanByIDForUserFn(ctx, arg)
}
func (m *mockNutritionStore) GetCurrentAIPlan(ctx context.Context, userID int32) (db.AiPlan, error) {
	return m.getCurrentAIPlanFn(ctx, userID)
}
func (m *mockNutritionStore) CreateNotification(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
	return m.createNotificationFn(ctx, arg)
}
func (m *mockNutritionStore) ClearCurrentAIMealPlans(ctx context.Context, userID sql.NullInt32) error {
	return m.clearCurrentAIMealPlansFn(ctx, userID)
}
func (m *mockNutritionStore) MarkAIMealPlanCurrent(ctx context.Context, arg db.MarkAIMealPlanCurrentParams) (db.MealPlan, error) {
	return m.markAIMealPlanCurrentFn(ctx, arg)
}
func (m *mockNutritionStore) DeleteMealPlan(ctx context.Context, arg db.DeleteMealPlanParams) (db.DeleteMealPlanRow, error) {
	return m.deleteMealPlanFn(ctx, arg)
}
func (m *mockNutritionStore) ListMealPlanItemsWithFood(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
	return m.listMealPlanItemsWithFoodFn(ctx, mealPlanID)
}
func (m *mockNutritionStore) CheckActiveConnection(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error) {
	return m.checkActiveConnectionFn(ctx, arg)
}
func (m *mockNutritionStore) ApplyMealPlanTx(ctx context.Context, arg db.ApplyMealPlanTxParams) error {
	return m.applyMealPlanTxFn(ctx, arg)
}
func (m *mockNutritionStore) GetDailyNutritionDiary(ctx context.Context, arg db.GetDailyNutritionDiaryParams) ([]db.UserNutritionLog, error) {
	return m.getDailyNutritionDiaryFn(ctx, arg)
}
func (m *mockNutritionStore) ConsumePlannedLog(ctx context.Context, arg db.ConsumePlannedLogParams) (db.UserNutritionLog, error) {
	return m.consumePlannedLogFn(ctx, arg)
}
func (m *mockNutritionStore) CreateManualNutritionLog(ctx context.Context, arg db.CreateManualNutritionLogParams) (db.UserNutritionLog, error) {
	return m.createManualNutritionLogFn(ctx, arg)
}
func (m *mockNutritionStore) GetDailyWorkoutCaloriesBurned(ctx context.Context, arg db.GetDailyWorkoutCaloriesBurnedParams) (float64, error) {
	return m.getDailyWorkoutCaloriesBurnedFn(ctx, arg)
}
func (m *mockNutritionStore) GetRandomFoods(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
	return m.getRandomFoodsFn(ctx, limit)
}
func (m *mockNutritionStore) GetRandomHighProteinFoods(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error) {
	return m.getRandomHighProteinFoodsFn(ctx, limit)
}

func newNutritionTestRouter(t *testing.T, store db.Store, role db.UserRole) (*gin.Engine, string, db.User) {
	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	user := db.User{
		ID:    1,
		Role:  role,
		Email: "tester@example.com",
	}

	server := &Server{
		store:      store,
		tokenMaker: maker,
		Cloud: &CloudOps{
			redis: redisTestClient,
		},
	}

	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.POST("/api/nutrition/meal_plan", server.CreateMealPlan)
	authGroup.GET("/api/nutrition/meal_plan", server.ListMealPlans)
	authGroup.GET("/api/nutrition/meal_plan/:id", server.GetMealPlanDetail)
	authGroup.POST("/api/nutrition/meal_plan/:id/current", server.SetCurrentMealPlan)
	authGroup.DELETE("/api/nutrition/meal_plan/:id", server.DeleteMealPlan)
	authGroup.PUT("/api/nutrition/meal_plan/:id/apply", server.ApplyMealPlan)
	authGroup.GET("/api/nutrition/diary", server.GetDailyDiary)
	authGroup.PUT("/api/nutrition/consume/:id", server.ConsumePlannedLog)
	authGroup.POST("/api/nutrition/log_food", server.CreateManualNutritionLog)

	payload := token.NewUserPayload(user)
	authToken, err := maker.CreateToken(payload, time.Minute)
	require.NoError(t, err)

	return router, authToken, user
}

func TestCreateMealPlan(t *testing.T) {
	testCases := []struct {
		name          string
		role          db.UserRole
		body          gin.H
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "SuccessNutritionist",
			role: db.UserRoleNUTRITIONIST,
			body: gin.H{
				"title":     "Healthy Eating",
				"is_public": true,
				"diet_tags": []string{"VEGAN"},
				"items": []gin.H{
					{"food_id": 1, "day_number": 1, "meal_time": "BREAKFAST", "quantity_multiplier": 1.0, "order_no": 1},
				},
			},
			setupMock: func(m *mockNutritionStore) {
				m.createMealPlanTxFn = func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
					return db.CreateMealPlanTxResult{
						MealPlan: db.MealPlan{ID: 1, Title: arg.Title, CreatorID: 1, DietTags: arg.DietTags},
						Items: []db.MealPlanItem{
							{ID: 1, MealPlanID: 1, FoodID: arg.Items[0].FoodID, MealTime: arg.Items[0].MealTime},
						},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "ForbiddenPublicNormalUser",
			role: db.UserRoleUSER,
			body: gin.H{
				"title":     "Private Plan",
				"is_public": true,
				"diet_tags": []string{"NONE"},
				"items":     []gin.H{},
			},
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tc.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, tc.role)
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tc.body)
			req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/meal_plan", bytes.NewReader(data))
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestCreateMealPlan_AIPlanLinkUsesIdempotentUpsert(t *testing.T) {
	var captured db.CreateMealPlanTxParams
	store := &mockNutritionStore{
		getAIPlanByIDForUserFn: func(ctx context.Context, arg db.GetAIPlanByIDForUserParams) (db.AiPlan, error) {
			require.Equal(t, int32(77), arg.ID)
			require.Equal(t, int32(1), arg.UserID)
			return db.AiPlan{ID: arg.ID, UserID: arg.UserID}, nil
		},
		createMealPlanTxFn: func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
			captured = arg
			return db.CreateMealPlanTxResult{
				MealPlan: db.MealPlan{
					ID:                    42,
					Title:                 arg.Title,
					CreatorID:             arg.CreatorID,
					CreatedFor:            arg.CreatedFor,
					Source:                arg.Source,
					SourceAiPlanID:        arg.SourceAiPlanID,
					SourceAiPlanDayNumber: arg.SourceAiPlanDayNumber,
				},
				Items: []db.MealPlanItem{
					{ID: 5, MealPlanID: 42, FoodID: arg.Items[0].FoodID, DayNumber: arg.Items[0].DayNumber, MealTime: arg.Items[0].MealTime},
				},
			}, nil
		},
	}

	router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
	body := gin.H{
		"title":                     "7-Day Endurance Plan • Day 2",
		"description":               "Linked from AI plan",
		"diet_tags":                 []string{"NONE"},
		"source_ai_plan_id":         77,
		"source_ai_plan_day_number": 2,
		"items": []gin.H{
			{"food_id": 1, "day_number": 2, "meal_time": "BREAKFAST", "quantity_multiplier": 1.0, "order_no": 1},
		},
	}
	data, err := json.Marshal(body)
	require.NoError(t, err)

	recorder := httptest.NewRecorder()
	req, err := http.NewRequest(http.MethodPost, "/api/nutrition/meal_plan", bytes.NewReader(data))
	require.NoError(t, err)
	req.Header.Set("Authorization", "Bearer "+authToken)
	router.ServeHTTP(recorder, req)

	require.Equal(t, http.StatusOK, recorder.Code)
	require.Equal(t, db.MealPlanSourceAIGENERATED, captured.Source)
	require.Equal(t, int32(1), captured.CreatedFor.Int32)
	require.True(t, captured.SourceAiPlanID.Valid)
	require.Equal(t, int32(77), captured.SourceAiPlanID.Int32)
	require.True(t, captured.SourceAiPlanDayNumber.Valid)
	require.Equal(t, int32(2), captured.SourceAiPlanDayNumber.Int32)
	require.Equal(t, int32(2), captured.Items[0].DayNumber.Int32)
}

func TestListMealPlans(t *testing.T) {
	testCases := []struct {
		name          string
		query         string
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:  "ListPublicOK",
			query: "?page_size=10&page_number=1&is_public=true",
			setupMock: func(m *mockNutritionStore) {
				m.listPublicMealPlansFn = func(ctx context.Context, arg db.ListPublicMealPlansParams) ([]db.ListPublicMealPlansRow, error) {
					return []db.ListPublicMealPlansRow{
						{ID: 1, Title: "Public Plan", IsPublic: sql.NullBool{Bool: true, Valid: true}},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp []MealPlanResponse
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
				require.Len(t, resp, 1)
				require.Equal(t, "Public Plan", resp[0].Title)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tc.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, "/api/nutrition/meal_plan"+tc.query, nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestGetMealPlanDetail(t *testing.T) {
	testCases := []struct {
		name          string
		id            int32
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "PublicOK",
			id:   1,
			setupMock: func(m *mockNutritionStore) {
				m.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
					return db.MealPlan{
						ID:                    1,
						IsPublic:              sql.NullBool{Bool: true, Valid: true},
						SourceAiPlanID:        sql.NullInt32{Int32: 12, Valid: true},
						SourceAiPlanDayNumber: sql.NullInt32{Int32: 3, Valid: true},
					}, nil
				}
				m.listMealPlanItemsWithFoodFn = func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
					return []db.ListMealPlanItemsWithFoodRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp MealPlanDetailResponse
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
				require.NotNil(t, resp.SourceAIPlanID)
				require.Equal(t, int32(12), *resp.SourceAIPlanID)
				require.NotNil(t, resp.SourceAIPlanDayNumber)
				require.Equal(t, int32(3), *resp.SourceAIPlanDayNumber)
			},
		},
		{
			name: "PrivateNoPermission",
			id:   2,
			setupMock: func(m *mockNutritionStore) {
				m.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
					return db.MealPlan{ID: 2, CreatorID: 99, IsPublic: sql.NullBool{Bool: false, Valid: true}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "DeletedFoodFallsBackToSnapshots",
			id:   3,
			setupMock: func(m *mockNutritionStore) {
				m.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
					return db.MealPlan{
						ID:        3,
						CreatorID: 1,
						IsPublic:  sql.NullBool{Bool: false, Valid: true},
						Source:    db.MealPlanSourceAIGENERATED,
						IsCurrent: true,
					}, nil
				}
				m.listMealPlanItemsWithFoodFn = func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
					return []db.ListMealPlanItemsWithFoodRow{
						{
							ID:                 11,
							MealPlanID:         mealPlanID,
							FoodID:             sql.NullInt32{},
							DayNumber:          sql.NullInt32{Int32: 1, Valid: true},
							MealTime:           db.MealTimeBREAKFAST,
							QuantityMultiplier: sql.NullFloat64{Float64: 1, Valid: true},
							OrderNo:            1,
							FoodName:           "Removed oats bowl",
							FoodCalories:       410,
							FoodProtein:        24,
							FoodCarbs:          48,
							FoodFat:            12,
							FoodImageUrl:       sql.NullString{String: "https://example.com/oats.png", Valid: true},
							Category:           db.NullFoodCategory{FoodCategory: db.FoodCategoryPACKAGED, Valid: true},
						},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp MealPlanDetailResponse
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
				require.Len(t, resp.Items, 1)
				require.Equal(t, "AI_GENERATED", resp.Source)
				require.True(t, resp.IsCurrent)
				require.Nil(t, resp.Items[0].FoodID)
				require.True(t, resp.Items[0].IsSourceMissing)
				require.Equal(t, "Removed oats bowl", resp.Items[0].FoodName)
				require.Equal(t, 410.0, resp.Items[0].FoodCalories)
				require.NotNil(t, resp.Items[0].FoodCategory)
				require.Equal(t, "PACKAGED", *resp.Items[0].FoodCategory)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tc.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, fmt.Sprintf("/api/nutrition/meal_plan/%d", tc.id), nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestGetDailyDiary(t *testing.T) {
	store := &mockNutritionStore{}
	store.getDailyNutritionDiaryFn = func(ctx context.Context, arg db.GetDailyNutritionDiaryParams) ([]db.UserNutritionLog, error) {
		require.Equal(t, int32(1), arg.UserID)
		return []db.UserNutritionLog{
			{
				ID:             1,
				MealTime:       db.MealTimeBREAKFAST,
				NameSnapshot:   "Oatmeal",
				CaloriesLogged: 250,
				Status:         db.LogStatusLOGGED,
			},
			{
				ID:             2,
				MealTime:       db.MealTimeLUNCH,
				NameSnapshot:   "Planned rice bowl",
				CaloriesLogged: 600,
				Status:         db.LogStatusPLANNED,
			},
		}, nil
	}
	store.getDailyWorkoutCaloriesBurnedFn = func(ctx context.Context, arg db.GetDailyWorkoutCaloriesBurnedParams) (float64, error) {
		require.Equal(t, int32(1), arg.UserID)
		require.True(t, arg.StartTime.Valid)
		require.True(t, arg.EndTime.Valid)
		return 120, nil
	}

	router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
	recorder := httptest.NewRecorder()

	req, _ := http.NewRequest(http.MethodGet, "/api/nutrition/diary?date=2023-10-27", nil)
	req.Header.Set("Authorization", "Bearer "+authToken)

	router.ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var resp DailyDiaryResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
	require.Equal(t, 250.0, resp.Summary.CaloriesConsumed)
	require.Equal(t, 600.0, resp.Summary.CaloriesPlanned)
	require.Equal(t, 120.0, resp.Summary.CaloriesBurned)
	require.Equal(t, 130.0, resp.Summary.NetCalories)
	require.Equal(t, 470.0, resp.Summary.CaloriesRemaining)
	require.Len(t, resp.Meals, 2)
	require.Equal(t, "BREAKFAST", resp.Meals[0].MealTime)
}

func TestDeleteMealPlanCreatesAINotification(t *testing.T) {
	store := &mockNutritionStore{}
	store.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
		return db.MealPlan{
			ID:             id,
			Title:          "AI Cut Week",
			CreatorID:      1,
			CreatedFor:     sql.NullInt32{Int32: 8, Valid: true},
			SourceAiPlanID: sql.NullInt32{Int32: 21, Valid: true},
		}, nil
	}
	store.getCurrentAIPlanFn = func(ctx context.Context, userID int32) (db.AiPlan, error) {
		require.Equal(t, int32(8), userID)
		return db.AiPlan{ID: 21, UserID: userID, IsCurrent: true}, nil
	}
	store.deleteMealPlanFn = func(ctx context.Context, arg db.DeleteMealPlanParams) (db.DeleteMealPlanRow, error) {
		return db.DeleteMealPlanRow{ID: arg.ID, CreatorID: arg.CreatorID}, nil
	}
	store.createNotificationFn = func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
		require.Equal(t, int32(8), arg.UserID)
		require.Equal(t, notificationTypeAIPlanMealPlanRemoved, arg.Type)
		require.Equal(t, "Meal plan removed from AI Coach plan", arg.Title)
		require.Contains(t, arg.Body, "AI Cut Week")
		require.True(t, arg.ActorUserID.Valid)
		require.Equal(t, int32(1), arg.ActorUserID.Int32)
		require.True(t, arg.EntityID.Valid)
		require.Equal(t, int32(21), arg.EntityID.Int32)
		return db.Notification{ID: 91, UserID: arg.UserID, Type: arg.Type, Title: arg.Title, Body: arg.Body}, nil
	}

	router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
	recorder := httptest.NewRecorder()

	req, _ := http.NewRequest(http.MethodDelete, "/api/nutrition/meal_plan/7", nil)
	req.Header.Set("Authorization", "Bearer "+authToken)

	router.ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)
	require.Contains(t, recorder.Body.String(), "\"meal_plan_id\":7")
}

func TestSetCurrentMealPlan(t *testing.T) {
	store := &mockNutritionStore{}
	userID := int32(1)

	store.execTxFn = func(ctx context.Context, fn func(q db.Querier) error) error {
		return fn(store)
	}
	store.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
		return db.MealPlan{
			ID:         id,
			CreatedFor: sql.NullInt32{Int32: userID, Valid: true},
			Source:     db.MealPlanSourceAIGENERATED,
		}, nil
	}
	store.clearCurrentAIMealPlansFn = func(ctx context.Context, userIDArg sql.NullInt32) error {
		require.True(t, userIDArg.Valid)
		require.Equal(t, userID, userIDArg.Int32)
		return nil
	}
	store.markAIMealPlanCurrentFn = func(ctx context.Context, arg db.MarkAIMealPlanCurrentParams) (db.MealPlan, error) {
		require.True(t, arg.UserID.Valid)
		require.Equal(t, userID, arg.UserID.Int32)
		return db.MealPlan{
			ID:            arg.ID,
			Title:         "AI Cut Week",
			CreatedFor:    sql.NullInt32{Int32: userID, Valid: true},
			Source:        db.MealPlanSourceAIGENERATED,
			IsCurrent:     true,
			IsRecommended: true,
		}, nil
	}

	router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
	recorder := httptest.NewRecorder()

	req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/meal_plan/7/current", bytes.NewReader([]byte("{}")))
	req.Header.Set("Authorization", "Bearer "+authToken)
	req.Header.Set("Content-Type", "application/json")

	router.ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)
	require.Contains(t, recorder.Body.String(), "\"is_current\":true")
	require.Contains(t, recorder.Body.String(), "\"source\":\"AI_GENERATED\"")
}

func TestApplyMealPlan(t *testing.T) {
	testCases := []struct {
		name          string
		id            int32
		body          gin.H
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			id:   1,
			body: gin.H{"start_date": "2023-10-27"},
			setupMock: func(m *mockNutritionStore) {
				m.applyMealPlanTxFn = func(ctx context.Context, arg db.ApplyMealPlanTxParams) error {
					return nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:      "InvalidDate",
			id:        1,
			body:      gin.H{"start_date": "invalid-date"},
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tc.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tc.body)
			req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/nutrition/meal_plan/%d/apply", tc.id), bytes.NewReader(data))
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestConsumePlannedLog(t *testing.T) {
	testCases := []struct {
		name          string
		id            int32
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			id:   1,
			setupMock: func(m *mockNutritionStore) {
				m.consumePlannedLogFn = func(ctx context.Context, arg db.ConsumePlannedLogParams) (db.UserNutritionLog, error) {
					return db.UserNutritionLog{ID: arg.ID, Status: db.LogStatusLOGGED}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "NotFound",
			id:   999,
			setupMock: func(m *mockNutritionStore) {
				m.consumePlannedLogFn = func(ctx context.Context, arg db.ConsumePlannedLogParams) (db.UserNutritionLog, error) {
					return db.UserNutritionLog{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tc.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/nutrition/consume/%d", tc.id), nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestCreateManualNutritionLog(t *testing.T) {
	testCases := []struct {
		name          string
		body          gin.H
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			body: gin.H{
				"food_id":          1,
				"log_date":         "2023-10-27",
				"meal_time":        "LUNCH",
				"portion_consumed": 1.0,
			},
			setupMock: func(m *mockNutritionStore) {
				m.createManualNutritionLogFn = func(ctx context.Context, arg db.CreateManualNutritionLogParams) (db.UserNutritionLog, error) {
					return db.UserNutritionLog{ID: 1, FoodID: sql.NullInt32{Int32: 1, Valid: true}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "InvalidMealTime",
			body: gin.H{
				"food_id":          1,
				"log_date":         "2023-10-27",
				"meal_time":        "INVALID",
				"portion_consumed": 1.0,
			},
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tc.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tc.body)
			req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/log_food", bytes.NewReader(data))
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func Test_collectAnalyzePhotoLabels(t *testing.T) {
	type args struct {
		analysis InferencePredictResponse
	}
	tests := []struct {
		name  string
		args  args
		want  []string
		want1 map[string]float64
	}{
		{
			// DishName is added with a nil score pointer, so it never appears in scoreByLabel.
			// Only predictions with a real Score end up in the map.
			name: "Normal Analysis",
			args: args{
				analysis: InferencePredictResponse{
					DishName: pointerToString("Burger"),
					Predictions: []InferencePrediction{
						{Label: "Fast Food", Score: 0.9},
					},
				},
			},
			want:  []string{"Burger", "Fast Food"},
			want1: map[string]float64{"fast food": 0.9},
		},
		{
			// When a Prediction label matches DishName (case-insensitive), the label is
			// deduplicated in the returned slice but its score IS stored in scoreByLabel.
			name: "DishName Deduplication With Score",
			args: args{
				analysis: InferencePredictResponse{
					DishName: pointerToString("Pho"),
					Predictions: []InferencePrediction{
						{Label: "Pho", Score: 0.95},
						{Label: "Noodle", Score: 0.6},
					},
				},
			},
			want:  []string{"Pho", "Noodle"},
			want1: map[string]float64{"pho": 0.95, "noodle": 0.6},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, got1 := collectAnalyzePhotoLabels(tt.args.analysis)
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("collectAnalyzePhotoLabels() got = %v, want %v", got, tt.want)
			}
			if !reflect.DeepEqual(got1, tt.want1) {
				t.Errorf("collectAnalyzePhotoLabels() got1 = %v, want %v", got1, tt.want1)
			}
		})
	}
}

func Test_buildSuggestedPortion(t *testing.T) {
	type args struct {
		aiCalories *float64
		food       db.Food
	}
	tests := []struct {
		name  string
		args  args
		want  float64
		want1 *float64
		want2 string
	}{
		{
			name: "Match With AI Calories",
			args: args{
				aiCalories: pointerToFloat64(500),
				food: db.Food{
					Calories: sql.NullFloat64{Float64: 200, Valid: true},
				},
			},
			want:  2.5,
			want1: pointerToFloat64(500),
			want2: "ai_calories_ratio",
		},
		{
			name: "No AI Calories",
			args: args{
				aiCalories: nil,
				food: db.Food{
					Calories: sql.NullFloat64{Float64: 300, Valid: true},
				},
			},
			want:  1.0,
			want1: pointerToFloat64(300),
			want2: "default_1x",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, got1, got2 := buildSuggestedPortion(tt.args.aiCalories, tt.args.food)
			if got != tt.want {
				t.Errorf("buildSuggestedPortion() got = %v, want %v", got, tt.want)
			}
			if !reflect.DeepEqual(got1, tt.want1) {
				t.Errorf("buildSuggestedPortion() got1 = %v, want %v", got1, tt.want1)
			}
			if got2 != tt.want2 {
				t.Errorf("buildSuggestedPortion() got2 = %v, want %v", got2, tt.want2)
			}
		})
	}
}

func Test_roundToQuarter(t *testing.T) {
	type args struct {
		value float64
	}
	tests := []struct {
		name string
		args args
		want float64
	}{
		{
			name: "Round Up",
			args: args{value: 1.15},
			want: 1.25,
		},
		{
			name: "Round Down",
			args: args{value: 1.1},
			want: 1.0,
		},
		{
			name: "Zero",
			args: args{value: -1},
			want: 0,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := roundToQuarter(tt.args.value); got != tt.want {
				t.Errorf("roundToQuarter() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_CreateMealPlan(t *testing.T) {
	tests := []struct {
		name          string
		role          db.UserRole
		body          gin.H
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:      "BadRequest_MissingBody",
			role:      db.UserRoleUSER,
			body:      gin.H{},
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "Forbidden_NonNutritionistPublic",
			role: db.UserRoleUSER,
			body: gin.H{
				"title":     "My Plan",
				"is_public": true,
				"diet_tags": []string{"NONE"},
				"items":     []gin.H{},
			},
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tt.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, tt.role)
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tt.body)
			req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/meal_plan", bytes.NewReader(data))
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ListMealPlans(t *testing.T) {
	tests := []struct {
		name          string
		query         string
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:      "BadRequest_MissingQuery",
			query:     "",
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name:  "MyPlansOK",
			query: "?page_size=10&page_number=1",
			setupMock: func(m *mockNutritionStore) {
				m.listMyMealPlansFn = func(ctx context.Context, arg db.ListMyMealPlansParams) ([]db.ListMyMealPlansRow, error) {
					return []db.ListMyMealPlansRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tt.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, "/api/nutrition/meal_plan"+tt.query, nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetMealPlanDetail(t *testing.T) {
	tests := []struct {
		name          string
		id            int32
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "NotFound",
			id:   42,
			setupMock: func(m *mockNutritionStore) {
				m.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
					return db.MealPlan{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "OwnedPrivatePlan",
			id:   7,
			setupMock: func(m *mockNutritionStore) {
				m.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
					// user ID in newNutritionTestRouter is 1; CreatorID matches
					return db.MealPlan{ID: 7, CreatorID: 1, IsPublic: sql.NullBool{Bool: false, Valid: true}}, nil
				}
				m.listMealPlanItemsWithFoodFn = func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
					return []db.ListMealPlanItemsWithFoodRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tt.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, fmt.Sprintf("/api/nutrition/meal_plan/%d", tt.id), nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ApplyMealPlan(t *testing.T) {
	tests := []struct {
		name          string
		id            int32
		body          gin.H
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:      "BadRequest_BadDate",
			id:        1,
			body:      gin.H{"start_date": "not-a-date"},
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "InternalError",
			id:   1,
			body: gin.H{"start_date": "2024-01-01"},
			setupMock: func(m *mockNutritionStore) {
				m.applyMealPlanTxFn = func(ctx context.Context, arg db.ApplyMealPlanTxParams) error {
					return errors.New("tx failed")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tt.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tt.body)
			req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/nutrition/meal_plan/%d/apply", tt.id), bytes.NewReader(data))
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetDailyDiary(t *testing.T) {
	tests := []struct {
		name          string
		query         string
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:      "BadRequest_MissingDate",
			query:     "",
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name:  "InternalError",
			query: "?date=2024-01-01",
			setupMock: func(m *mockNutritionStore) {
				m.getDailyNutritionDiaryFn = func(ctx context.Context, arg db.GetDailyNutritionDiaryParams) ([]db.UserNutritionLog, error) {
					return nil, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tt.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, "/api/nutrition/diary"+tt.query, nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ConsumePlannedLog(t *testing.T) {
	tests := []struct {
		name          string
		id            int32
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "InternalError",
			id:   1,
			setupMock: func(m *mockNutritionStore) {
				m.consumePlannedLogFn = func(ctx context.Context, arg db.ConsumePlannedLogParams) (db.UserNutritionLog, error) {
					return db.UserNutritionLog{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "NotFound",
			id:   99,
			setupMock: func(m *mockNutritionStore) {
				m.consumePlannedLogFn = func(ctx context.Context, arg db.ConsumePlannedLogParams) (db.UserNutritionLog, error) {
					return db.UserNutritionLog{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tt.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/nutrition/consume/%d", tt.id), nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_CreateManualNutritionLog(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:      "BadRequest_InvalidBody",
			body:      gin.H{},
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "FoodNotFound",
			body: gin.H{
				"food_id":          999,
				"log_date":         "2024-01-01",
				"meal_time":        "LUNCH",
				"portion_consumed": 1.0,
			},
			setupMock: func(m *mockNutritionStore) {
				m.createManualNutritionLogFn = func(ctx context.Context, arg db.CreateManualNutritionLogParams) (db.UserNutritionLog, error) {
					return db.UserNutritionLog{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			tt.setupMock(store)

			router, authToken, _ := newNutritionTestRouter(t, store, db.UserRoleUSER)
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tt.body)
			req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/log_food", bytes.NewReader(data))
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GenerateMealPlan(t *testing.T) {
	// GenerateMealPlan calls store.ListFoods etc, which are not in mockNutritionStore.
	// We verify the route exists and auth is enforced.
	tests := []struct {
		name          string
		withAuth      bool
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:     "Unauthorized",
			withAuth: false,
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusUnauthorized, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}

			gin.SetMode(gin.TestMode)
			maker, _ := token.NewPasetoMaker("12345678901234567890123456789012")
			server := &Server{store: store, tokenMaker: maker, Cloud: &CloudOps{redis: redisTestClient}}
			router := gin.New()
			authGroup := router.Group("/", AuthMiddleware(server))
			authGroup.POST("/api/nutrition/generate", server.GenerateMealPlan)

			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/generate", nil)
			// no auth header → 401

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServerGenerateMealPlan_UsesLargerPoolAndAvoidsRepeatedFoods(t *testing.T) {
	profile := db.User{
		ID:          1,
		Role:        db.UserRoleUSER,
		Email:       "variety@example.com",
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-30, 0, 0),
		HeightCm:    178,
		WeightKg:    82,
		ActiveType:  db.ActiveTypeMODERATELYACTIVE,
		Goals:       []db.UserGoal{db.UserGoalHEALTHMANAGEMENT},
	}

	randomFoods := make([]db.GetRandomFoodsRow, 32)
	highProteinFoods := make([]db.GetRandomHighProteinFoodsRow, 32)
	for i := 0; i < 32; i++ {
		randomFoods[i] = db.GetRandomFoodsRow{ID: int32(i + 1), Name: fmt.Sprintf("Random %d", i+1), Calories: sql.NullFloat64{Float64: 100, Valid: true}}
		highProteinFoods[i] = db.GetRandomHighProteinFoodsRow{ID: int32(i + 101), Name: fmt.Sprintf("Protein %d", i+1), Calories: sql.NullFloat64{Float64: 120, Valid: true}, ProteinG: sql.NullFloat64{Float64: 24, Valid: true}}
	}

	var captured db.CreateMealPlanTxParams
	store := &mockNutritionStore{
		getRandomFoodsFn: func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
			require.Equal(t, int64(32), limit)
			return randomFoods, nil
		},
		getRandomHighProteinFoodsFn: func(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error) {
			require.Equal(t, int64(32), limit)
			return highProteinFoods, nil
		},
		createMealPlanTxFn: func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
			captured = arg
			return db.CreateMealPlanTxResult{
				MealPlan: db.MealPlan{ID: 10, Title: arg.Title, CreatorID: arg.CreatorID, CreatedFor: arg.CreatedFor},
				Items:    []db.MealPlanItem{},
			}, nil
		},
	}

	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)
	server := &Server{store: store, tokenMaker: maker, Cloud: &CloudOps{redis: redisTestClient}}
	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.POST("/api/nutrition/generate", server.GenerateMealPlan)
	tokenString, err := maker.CreateToken(token.NewUserPayload(profile), time.Minute)
	require.NoError(t, err)

	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodPost, "/api/nutrition/generate", nil)
	require.NoError(t, err)
	request.Header.Set("authorization", authorizationTypeBearer+" "+tokenString)
	router.ServeHTTP(recorder, request)

	require.Equal(t, http.StatusOK, recorder.Code)
	require.Len(t, captured.Items, 28)
	usedFoods := map[int32]bool{}
	for _, item := range captured.Items {
		require.True(t, item.FoodID.Valid)
		require.False(t, usedFoods[item.FoodID.Int32], "food %d repeated within generated plan", item.FoodID.Int32)
		usedFoods[item.FoodID.Int32] = true
	}
}

func TestServerGenerateMealPlan_UsesCentralizedNutritionTargets(t *testing.T) {
	profile := db.User{
		ID:          7,
		Role:        db.UserRoleUSER,
		Email:       "tester@example.com",
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-30, 0, 0),
		HeightCm:    180,
		WeightKg:    80,
		ActiveType:  db.ActiveTypeMODERATELYACTIVE,
		Goals:       []db.UserGoal{db.UserGoalMUSCLEGAIN},
	}
	expectedTargets := CalculateNutritionTargets(profile, db.UserGoalMUSCLEGAIN)
	breakfastFood := db.GetRandomFoodsRow{ID: 1, Name: "Breakfast", Calories: sql.NullFloat64{Float64: 100, Valid: true}}
	snackFood := db.GetRandomFoodsRow{ID: 2, Name: "Snack", Calories: sql.NullFloat64{Float64: 100, Valid: true}}
	lunchFood := db.GetRandomHighProteinFoodsRow{ID: 3, Name: "Lunch", Calories: sql.NullFloat64{Float64: 100, Valid: true}}
	dinnerFood := db.GetRandomHighProteinFoodsRow{ID: 4, Name: "Dinner", Calories: sql.NullFloat64{Float64: 100, Valid: true}}

	var captured db.CreateMealPlanTxParams
	store := &mockNutritionStore{
		getRandomFoodsFn: func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
			require.Equal(t, int64(32), limit)
			return []db.GetRandomFoodsRow{breakfastFood, snackFood}, nil
		},
		getRandomHighProteinFoodsFn: func(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error) {
			require.Equal(t, int64(32), limit)
			return []db.GetRandomHighProteinFoodsRow{lunchFood, dinnerFood}, nil
		},
		createMealPlanTxFn: func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
			captured = arg
			return db.CreateMealPlanTxResult{
				MealPlan: db.MealPlan{ID: 10, Title: arg.Title, CreatorID: arg.CreatorID, CreatedFor: arg.CreatedFor},
				Items:    []db.MealPlanItem{},
			}, nil
		},
	}

	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)
	server := &Server{store: store, tokenMaker: maker, Cloud: &CloudOps{redis: redisTestClient}}
	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.POST("/api/nutrition/generate", server.GenerateMealPlan)

	tokenPayload := token.NewUserPayload(profile)
	tokenString, err := maker.CreateToken(tokenPayload, time.Minute)
	require.NoError(t, err)

	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodPost, "/api/nutrition/generate", nil)
	require.NoError(t, err)
	request.Header.Set("authorization", authorizationTypeBearer+" "+tokenString)
	router.ServeHTTP(recorder, request)

	require.Equal(t, http.StatusOK, recorder.Code)
	require.Len(t, captured.Items, 28)

	var firstBreakfast db.CreateMealPlanItemParams
	for _, item := range captured.Items {
		if item.DayNumber.Int32 == 1 && item.MealTime == db.MealTimeBREAKFAST {
			firstBreakfast = item
			break
		}
	}
	require.True(t, firstBreakfast.QuantityMultiplier.Valid)
	expectedBreakfastMultiplier := float64(expectedTargets.Calories) * 0.25 / breakfastFood.Calories.Float64
	require.InDelta(t, expectedBreakfastMultiplier, firstBreakfast.QuantityMultiplier.Float64, 0.0001)
}

func TestServer_AnalyzeNutritionPhoto(t *testing.T) {
	// Full coverage is in nutrition_analyze_route_test.go.
	// Here we verify that the handler returns 503 when inference is not configured.
	tests := []struct {
		name          string
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "ServiceUnavailable_NoInferenceClient",
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusServiceUnavailable, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			// Build a custom server without inference/foodLookup set.
			gin.SetMode(gin.TestMode)
			maker, _ := token.NewPasetoMaker("12345678901234567890123456789012")
			server := &Server{store: store, tokenMaker: maker, Cloud: &CloudOps{redis: redisTestClient}}
			r := gin.New()
			ag := r.Group("/", AuthMiddleware(server))
			ag.POST("/api/nutrition/analyze_photo", server.AnalyzeNutritionPhoto)

			user := db.User{ID: 1, Role: db.UserRoleUSER}
			authToken, _ := maker.CreateToken(token.NewUserPayload(user), time.Minute)

			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodPost, "/api/nutrition/analyze_photo", nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			r.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_handleAnalyzePhotoInferenceError(t *testing.T) {
	// handleAnalyzePhotoInferenceError is a private method that writes a gin.Context response.
	// We verify both branches: InferenceClientError and generic error.
	tests := []struct {
		name           string
		err            error
		wantStatusCode int
	}{
		{
			name:           "InferenceClientError_BadRequest",
			err:            &InferenceClientError{StatusCode: http.StatusBadRequest, Body: `{"detail":"bad file"}`},
			wantStatusCode: http.StatusBadRequest,
		},
		{
			name:           "GenericError",
			err:            errors.New("network timeout"),
			wantStatusCode: http.StatusBadGateway,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockNutritionStore{}
			gin.SetMode(gin.TestMode)
			maker, _ := token.NewPasetoMaker("12345678901234567890123456789012")
			server := &Server{store: store, tokenMaker: maker}

			recorder := httptest.NewRecorder()
			c, _ := gin.CreateTestContext(recorder)

			server.handleAnalyzePhotoInferenceError(c, tt.err)
			require.Equal(t, tt.wantStatusCode, recorder.Code)
		})
	}
}
