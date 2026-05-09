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
	createMealPlanTxFn          func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error)
	listPublicMealPlansFn       func(ctx context.Context, arg db.ListPublicMealPlansParams) ([]db.ListPublicMealPlansRow, error)
	listMyMealPlansFn           func(ctx context.Context, arg db.ListMyMealPlansParams) ([]db.ListMyMealPlansRow, error)
	getMealPlanFn               func(ctx context.Context, id int32) (db.MealPlan, error)
	listMealPlanItemsWithFoodFn func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error)
	checkActiveConnectionFn     func(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error)
	applyMealPlanTxFn           func(ctx context.Context, arg db.ApplyMealPlanTxParams) error
	getDailyNutritionDiaryFn    func(ctx context.Context, arg db.GetDailyNutritionDiaryParams) ([]db.UserNutritionLog, error)
	consumePlannedLogFn         func(ctx context.Context, arg db.ConsumePlannedLogParams) (db.UserNutritionLog, error)
	createManualNutritionLogFn  func(ctx context.Context, arg db.CreateManualNutritionLogParams) (db.UserNutritionLog, error)
	getRandomFoodsFn            func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error)
	getRandomHighProteinFoodsFn func(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error)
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
					return db.MealPlan{ID: 1, IsPublic: sql.NullBool{Bool: true, Valid: true}}, nil
				}
				m.listMealPlanItemsWithFoodFn = func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
					return []db.ListMealPlanItemsWithFoodRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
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
		return []db.UserNutritionLog{
			{
				ID:             1,
				MealTime:       db.MealTimeBREAKFAST,
				NameSnapshot:   "Oatmeal",
				CaloriesLogged: 250,
				Status:         db.LogStatusLOGGED,
			},
		}, nil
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
	require.Len(t, resp.Meals, 1)
	require.Equal(t, "BREAKFAST", resp.Meals[0].MealTime)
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
		{
			name: "Success_NutritionistForClient",
			role: db.UserRoleNUTRITIONIST,
			body: gin.H{
				"title":       "Client Plan",
				"created_for": 2,
				"diet_tags":   []string{"KETO"},
				"items": []gin.H{
					{"food_id": 1, "day_number": 1, "meal_time": "LUNCH", "quantity_multiplier": 1.5, "order_no": 1},
				},
			},
			setupMock: func(m *mockNutritionStore) {
				m.checkActiveConnectionFn = func(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error) {
					return true, nil
				}
				m.createMealPlanTxFn = func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
					return db.CreateMealPlanTxResult{
						MealPlan: db.MealPlan{ID: 2, Title: arg.Title, CreatorID: 1, CreatedFor: sql.NullInt32{Int32: 2, Valid: true}},
						Items: []db.MealPlanItem{
							{ID: 2, MealPlanID: 2, FoodID: arg.Items[0].FoodID, MealTime: arg.Items[0].MealTime},
						},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "Forbidden_NutritionistNoConnection",
			role: db.UserRoleNUTRITIONIST,
			body: gin.H{
				"title":       "Client Plan",
				"created_for": 3,
				"diet_tags":   []string{"NONE"},
				"items":       []gin.H{},
			},
			setupMock: func(m *mockNutritionStore) {
				m.checkActiveConnectionFn = func(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error) {
					return false, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "Forbidden_UserCreateForAnother",
			role: db.UserRoleUSER,
			body: gin.H{
				"title":       "Plan for Friend",
				"created_for": 2,
				"diet_tags":   []string{"NONE"},
				"items":       []gin.H{},
			},
			setupMock: func(m *mockNutritionStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "InternalServerError_TxFailed",
			role: db.UserRoleUSER,
			body: gin.H{
				"title":     "My Plan",
				"is_public": false,
				"diet_tags": []string{"NONE"},
				"items": []gin.H{
					{"food_id": 1, "day_number": 1, "meal_time": "SNACK", "quantity_multiplier": 1.0, "order_no": 1},
				},
			},
			setupMock: func(m *mockNutritionStore) {
				m.createMealPlanTxFn = func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
					return db.CreateMealPlanTxResult{}, errors.New("db error")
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
		role          db.UserRole
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "NotFound",
			id:   42,
			role: db.UserRoleUSER,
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
			role: db.UserRoleUSER,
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
		{
			name: "CreatedForMe",
			id:   8,
			role: db.UserRoleUSER,
			setupMock: func(m *mockNutritionStore) {
				m.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
					// user ID in newNutritionTestRouter is 1
					return db.MealPlan{ID: 8, CreatorID: 2, CreatedFor: sql.NullInt32{Int32: 1, Valid: true}, IsPublic: sql.NullBool{Bool: false, Valid: true}}, nil
				}
				m.listMealPlanItemsWithFoodFn = func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
					return []db.ListMealPlanItemsWithFoodRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "NutritionistWithConnection",
			id:   9,
			role: db.UserRoleNUTRITIONIST,
			setupMock: func(m *mockNutritionStore) {
				m.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
					return db.MealPlan{ID: 9, CreatorID: 2, CreatedFor: sql.NullInt32{Int32: 2, Valid: true}, IsPublic: sql.NullBool{Bool: false, Valid: true}}, nil
				}
				m.checkActiveConnectionFn = func(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error) {
					return true, nil
				}
				m.listMealPlanItemsWithFoodFn = func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
					return []db.ListMealPlanItemsWithFoodRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "InternalError_ListItemsFailed",
			id:   10,
			role: db.UserRoleUSER,
			setupMock: func(m *mockNutritionStore) {
				m.getMealPlanFn = func(ctx context.Context, id int32) (db.MealPlan, error) {
					return db.MealPlan{ID: 10, CreatorID: 1, IsPublic: sql.NullBool{Bool: false, Valid: true}}, nil
				}
				m.listMealPlanItemsWithFoodFn = func(ctx context.Context, mealPlanID int32) ([]db.ListMealPlanItemsWithFoodRow, error) {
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

			router, authToken, _ := newNutritionTestRouter(t, store, tt.role)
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
	tests := []struct {
		name          string
		user          db.User
		setupMock     func(m *mockNutritionStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success_WeightLoss",
			user: db.User{
				ID:          1,
				Gender:      "MALE",
				WeightKg:    80,
				HeightCm:    180,
				DateOfBirth: time.Now().AddDate(-25, 0, 0),
				ActiveType:  db.ActiveTypeMODERATELYACTIVE,
				Goals:       []db.UserGoal{db.UserGoalWEIGHTLOSS},
			},
			setupMock: func(m *mockNutritionStore) {
				m.getRandomFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
					return []db.GetRandomFoodsRow{
						{ID: 1, Name: "F1", Calories: sql.NullFloat64{Float64: 100, Valid: true}},
						{ID: 2, Name: "F2", Calories: sql.NullFloat64{Float64: 150, Valid: true}},
					}, nil
				}
				m.getRandomHighProteinFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error) {
					return []db.GetRandomHighProteinFoodsRow{
						{ID: 3, Name: "F3", Calories: sql.NullFloat64{Float64: 200, Valid: true}},
						{ID: 4, Name: "F4", Calories: sql.NullFloat64{Float64: 250, Valid: true}},
					}, nil
				}
				m.createMealPlanTxFn = func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
					return db.CreateMealPlanTxResult{
						MealPlan: db.MealPlan{ID: 1, Title: arg.Title},
						Items:    []db.MealPlanItem{{ID: 1}},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "Success_MuscleGain_Female",
			user: db.User{
				ID:          1,
				Gender:      "FEMALE",
				WeightKg:    60,
				HeightCm:    165,
				DateOfBirth: time.Now().AddDate(-30, 0, 0),
				ActiveType:  db.ActiveTypeLIGHTLYACTIVE,
				Goals:       []db.UserGoal{db.UserGoalMUSCLEGAIN},
			},
			setupMock: func(m *mockNutritionStore) {
				m.getRandomFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
					return []db.GetRandomFoodsRow{{ID: 1, Calories: sql.NullFloat64{Float64: 100, Valid: true}}}, nil
				}
				m.getRandomHighProteinFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error) {
					return []db.GetRandomHighProteinFoodsRow{{ID: 2, Calories: sql.NullFloat64{Float64: 200, Valid: true}}}, nil
				}
				m.createMealPlanTxFn = func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
					return db.CreateMealPlanTxResult{MealPlan: db.MealPlan{ID: 2}, Items: []db.MealPlanItem{}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "NoFoodInDB",
			user: db.User{ID: 1, DateOfBirth: time.Now().AddDate(-20, 0, 0)},
			setupMock: func(m *mockNutritionStore) {
				m.getRandomFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
					return []db.GetRandomFoodsRow{}, nil
				}
				m.getRandomHighProteinFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error) {
					return []db.GetRandomHighProteinFoodsRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "DatabaseError_GetRandomFoods",
			user: db.User{ID: 1, DateOfBirth: time.Now().AddDate(-20, 0, 0)},
			setupMock: func(m *mockNutritionStore) {
				m.getRandomFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
					return nil, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "DatabaseError_CreateTx",
			user: db.User{ID: 1, DateOfBirth: time.Now().AddDate(-20, 0, 0)},
			setupMock: func(m *mockNutritionStore) {
				m.getRandomFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomFoodsRow, error) {
					return []db.GetRandomFoodsRow{{ID: 1, Calories: sql.NullFloat64{Float64: 100, Valid: true}}}, nil
				}
				m.getRandomHighProteinFoodsFn = func(ctx context.Context, limit int64) ([]db.GetRandomHighProteinFoodsRow, error) {
					return []db.GetRandomHighProteinFoodsRow{{ID: 2, Calories: sql.NullFloat64{Float64: 200, Valid: true}}}, nil
				}
				m.createMealPlanTxFn = func(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
					return db.CreateMealPlanTxResult{}, errors.New("tx failed")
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

			gin.SetMode(gin.TestMode)
			maker, _ := token.NewPasetoMaker("12345678901234567890123456789012")
			server := &Server{store: store, tokenMaker: maker, Cloud: &CloudOps{redis: redisTestClient}}
			router := gin.New()
			authGroup := router.Group("/", AuthMiddleware(server))
			authGroup.POST("/api/meal_plans/generate", server.GenerateMealPlan)

			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodPost, "/api/meal_plans/generate", nil)
			authToken, _ := maker.CreateToken(token.NewUserPayload(tt.user), time.Minute)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tt.checkResponse(t, recorder)
		})
	}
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
