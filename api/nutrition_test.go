package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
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

func TestServer_CreateMealPlan(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.CreateMealPlan(tt.args.ctx)
		})
	}
}

func TestServer_ListMealPlans(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.ListMealPlans(tt.args.ctx)
		})
	}
}

func TestServer_GetMealPlanDetail(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.GetMealPlanDetail(tt.args.ctx)
		})
	}
}

func TestServer_ApplyMealPlan(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.ApplyMealPlan(tt.args.ctx)
		})
	}
}

func TestServer_GetDailyDiary(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.GetDailyDiary(tt.args.ctx)
		})
	}
}

func TestServer_ConsumePlannedLog(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.ConsumePlannedLog(tt.args.ctx)
		})
	}
}

func TestServer_AnalyzeNutritionPhoto(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.AnalyzeNutritionPhoto(tt.args.ctx)
		})
	}
}

func TestServer_handleAnalyzePhotoInferenceError(t *testing.T) {
	type args struct {
		ctx *gin.Context
		err error
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.handleAnalyzePhotoInferenceError(tt.args.ctx, tt.args.err)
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
		// TODO: Add test cases.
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
		// TODO: Add test cases.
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
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := roundToQuarter(tt.args.value); got != tt.want {
				t.Errorf("roundToQuarter() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_CreateManualNutritionLog(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.CreateManualNutritionLog(tt.args.ctx)
		})
	}
}

func TestServer_GenerateMealPlan(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.GenerateMealPlan(tt.args.ctx)
		})
	}
}
