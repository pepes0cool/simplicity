package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/gin-gonic/gin/binding"
	"github.com/go-playground/validator/v10"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	validator2 "github.com/pepes0cool/simplicity/validator"
	"github.com/stretchr/testify/require"
)

type mockAdminStore struct {
	db.Store
	listUsersFn             func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error)
	countTotalUsersFn       func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error)
	listActiveUsersFn       func(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error)
	countActiveUsersFn      func(ctx context.Context) (int64, error)
	getUserByMailFn         func(ctx context.Context, email string) (db.User, error)
	createUserFn            func(ctx context.Context, arg db.CreateUserParams) (db.User, error)
	countNewUsersLastDaysFn func(ctx context.Context, days string) (int64, error)
	getDAUFn                func(ctx context.Context) (int64, error)
	getMAUFn                func(ctx context.Context) (int64, error)
	getRetentionRateFn      func(ctx context.Context, days string) (sql.NullFloat64, error)
	getChurnRateFn          func(ctx context.Context) (sql.NullFloat64, error)
	getGenderSegFn          func(ctx context.Context) ([]db.GetGenderSegmentationRow, error)
	getAgeSegFn             func(ctx context.Context) ([]db.GetAgeSegmentationRow, error)
	getLocSegFn             func(ctx context.Context) ([]db.GetLocationSegmentationRow, error)
	getGoalSegFn            func(ctx context.Context) ([]db.GetGoalSegmentationRow, error)
	createFoodFn            func(ctx context.Context, arg db.CreateFoodParams) (db.Food, error)
}

func (m *mockAdminStore) ListUsers(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
	if m.listUsersFn != nil {
		return m.listUsersFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) CountTotalUsers(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
	if m.countTotalUsersFn != nil {
		return m.countTotalUsersFn(ctx, arg)
	}
	return 0, nil
}
func (m *mockAdminStore) GetDAU(ctx context.Context) (int64, error) {
	if m.getDAUFn != nil {
		return m.getDAUFn(ctx)
	}
	return 0, nil
}
func (m *mockAdminStore) GetMAU(ctx context.Context) (int64, error) {
	if m.getMAUFn != nil {
		return m.getMAUFn(ctx)
	}
	return 0, nil
}
func (m *mockAdminStore) GetRetentionRate(ctx context.Context, days string) (sql.NullFloat64, error) {
	if m.getRetentionRateFn != nil {
		return m.getRetentionRateFn(ctx, days)
	}
	return sql.NullFloat64{}, nil
}
func (m *mockAdminStore) GetChurnRate(ctx context.Context) (sql.NullFloat64, error) {
	if m.getChurnRateFn != nil {
		return m.getChurnRateFn(ctx)
	}
	return sql.NullFloat64{}, nil
}
func (m *mockAdminStore) GetGenderSegmentation(ctx context.Context) ([]db.GetGenderSegmentationRow, error) {
	if m.getGenderSegFn != nil {
		return m.getGenderSegFn(ctx)
	}
	return nil, nil
}
func (m *mockAdminStore) GetAgeSegmentation(ctx context.Context) ([]db.GetAgeSegmentationRow, error) {
	if m.getAgeSegFn != nil {
		return m.getAgeSegFn(ctx)
	}
	return nil, nil
}
func (m *mockAdminStore) GetLocationSegmentation(ctx context.Context) ([]db.GetLocationSegmentationRow, error) {
	if m.getLocSegFn != nil {
		return m.getLocSegFn(ctx)
	}
	return nil, nil
}
func (m *mockAdminStore) GetGoalSegmentation(ctx context.Context) ([]db.GetGoalSegmentationRow, error) {
	if m.getGoalSegFn != nil {
		return m.getGoalSegFn(ctx)
	}
	return nil, nil
}
func (m *mockAdminStore) CreateFood(ctx context.Context, arg db.CreateFoodParams) (db.Food, error) {
	if m.createFoodFn != nil {
		return m.createFoodFn(ctx, arg)
	}
	return db.Food{}, nil
}
func (m *mockAdminStore) ListActiveUsers(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error) {
	if m.listActiveUsersFn != nil {
		return m.listActiveUsersFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) CountActiveUsers(ctx context.Context) (int64, error) {
	if m.countActiveUsersFn != nil {
		return m.countActiveUsersFn(ctx)
	}
	return 0, nil
}
func (m *mockAdminStore) GetUserByMail(ctx context.Context, email string) (db.User, error) {
	if m.getUserByMailFn != nil {
		return m.getUserByMailFn(ctx, email)
	}
	return db.User{}, sql.ErrNoRows
}
func (m *mockAdminStore) CreateUser(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
	if m.createUserFn != nil {
		return m.createUserFn(ctx, arg)
	}
	return db.User{}, nil
}
func (m *mockAdminStore) CountNewUsersLastDays(ctx context.Context, days string) (int64, error) {
	if m.countNewUsersLastDaysFn != nil {
		return m.countNewUsersLastDaysFn(ctx, days)
	}
	return 0, nil
}

func newAdminTestRouter(t *testing.T, store db.Store, requestUser *db.User) (*gin.Engine, string) {
	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	validate, ok := binding.Validator.Engine().(*validator.Validate)
	if ok {
		err := validate.RegisterValidation("email_validation", validator2.ValidateEmail)
		require.NoError(t, err)
	}

	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	adminGroup := authGroup.Group("/", RoleMiddleware(db.UserRoleADMIN))
	adminGroup.GET("/api/admin/users", server.AdminListUsers)
	adminGroup.GET("/api/admin/users/active", server.AdminListActiveUsers)
	adminGroup.POST("/api/admin/users", server.AdminCreateUser)
	adminGroup.POST("/api/admin/food", server.AdminCreateFood)
	adminGroup.GET("/api/admin/report/pdf", server.AdminExportReportPDF)
	adminGroup.GET("/api/admin/statistics", server.AdminGetStatistics)

	server.router = router

	var authToken string
	if requestUser != nil {
		payload := token.NewUserPayload(*requestUser)
		authToken, err = maker.CreateToken(payload, time.Minute)
		require.NoError(t, err)
	}

	return router, authToken
}

func TestAdminListUsersAPI(t *testing.T) {
	adminUser := db.User{
		ID:        int32(util.RandomInt(1, 100)),
		Email:     util.RandomEmail(),
		FirstName: util.RandomString(5),
		LastName:  util.RandomString(5),
		Role:      db.UserRoleADMIN,
	}

	normalUser := db.User{
		ID:   int32(util.RandomInt(101, 200)),
		Role: db.UserRoleUSER,
	}

	users := []db.User{
		adminUser,
		{ID: int32(util.RandomInt(201, 300)), Email: util.RandomEmail(), Role: db.UserRoleUSER},
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?page_id=1&page_size=5",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listUsersFn = func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
					require.Equal(t, int32(5), arg.LimitCount)
					require.Equal(t, int32(0), arg.OffsetCount)
					return users, nil
				}
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
					return 2, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:        "Unauthorized User",
			query:       "?page_id=1&page_size=5",
			requestUser: &normalUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name:        "Filter by Role",
			query:       "?page_id=1&page_size=5&role=ADMIN",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listUsersFn = func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
					require.Equal(t, db.NullUserRole{UserRole: db.UserRoleADMIN, Valid: true}, arg.Role)
					return []db.User{adminUser}, nil
				}
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
					require.Equal(t, db.NullUserRole{UserRole: db.UserRoleADMIN, Valid: true}, arg.Role)
					return 1, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:        "Filter by Weight",
			query:       "?page_id=1&page_size=5&min_weight=70&max_weight=80",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listUsersFn = func(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
					require.Equal(t, sql.NullFloat64{Float64: 70.0, Valid: true}, arg.MinWeight)
					require.Equal(t, sql.NullFloat64{Float64: 80.0, Valid: true}, arg.MaxWeight)
					return users, nil
				}
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) {
					return 2, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/users%s", tc.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminListActiveUsersAPI(t *testing.T) {
	adminUser := db.User{
		ID:        int32(util.RandomInt(1, 100)),
		Email:     util.RandomEmail(),
		FirstName: util.RandomString(5),
		LastName:  util.RandomString(5),
		Role:      db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?page_id=1&page_size=5",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listActiveUsersFn = func(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error) {
					return []db.User{adminUser}, nil
				}
				m.countActiveUsersFn = func(ctx context.Context) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/users/active%s", tc.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminCreateUserAPI(t *testing.T) {
	adminUser := db.User{
		ID:        int32(util.RandomInt(1, 100)),
		Email:     util.RandomEmail(),
		FirstName: util.RandomString(5),
		LastName:  util.RandomString(5),
		Role:      db.UserRoleADMIN,
	}

	newUserReq := AdminCreateUserRequest{
		FirstName:   util.RandomString(5),
		LastName:    util.RandomString(5),
		Email:       util.RandomEmail(),
		Password:    util.RandomString(8),
		Gender:      util.RandomString(4),
		DateOfBirth: time.Date(1995, 10, 15, 0, 0, 0, 0, time.UTC),
		HeightCm:    180.5,
		WeightKg:    70.0,
		Role:        db.UserRoleUSER,
		Goals:       []db.UserGoal{db.UserGoalWEIGHTLOSS},
		ActiveType:  db.ActiveTypeVERYACTIVE,
	}

	testCases := []struct {
		name          string
		body          gin.H
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"first_name":    newUserReq.FirstName,
				"last_name":     newUserReq.LastName,
				"email":         newUserReq.Email,
				"password":      newUserReq.Password,
				"gender":        newUserReq.Gender,
				"date_of_birth": newUserReq.DateOfBirth,
				"height_cm":     newUserReq.HeightCm,
				"weight_kg":     newUserReq.WeightKg,
				"role":          newUserReq.Role,
				"goals":         newUserReq.Goals,
				"active_type":   newUserReq.ActiveType,
				"latitude":      40.7128,
				"longitude":     -74.0060,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getUserByMailFn = func(ctx context.Context, email string) (db.User, error) {
					return db.User{}, sql.ErrNoRows
				}
				m.createUserFn = func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
					require.Equal(t, "SRID=4326;POINT(-74.006000 40.712800)", arg.Location)
					return db.User{
						ID:        int32(util.RandomInt(2, 100)),
						FirstName: arg.FirstName,
						Email:     arg.Email,
						Role:      arg.Role,
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
		{
			name: "Conflict Email",
			body: gin.H{
				"first_name":    newUserReq.FirstName,
				"last_name":     newUserReq.LastName,
				"email":         newUserReq.Email,
				"password":      newUserReq.Password,
				"gender":        newUserReq.Gender,
				"date_of_birth": newUserReq.DateOfBirth,
				"height_cm":     newUserReq.HeightCm,
				"weight_kg":     newUserReq.WeightKg,
				"role":          newUserReq.Role,
				"goals":         newUserReq.Goals,
				"active_type":   newUserReq.ActiveType,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getUserByMailFn = func(ctx context.Context, email string) (db.User, error) {
					return db.User{ID: 2}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusConflict, recorder.Code)
			},
		},
		{
			name: "Location Optional (Nil)",
			body: gin.H{
				"first_name":    newUserReq.FirstName,
				"last_name":     newUserReq.LastName,
				"email":         "newuser@example.com",
				"password":      newUserReq.Password,
				"gender":        newUserReq.Gender,
				"date_of_birth": newUserReq.DateOfBirth,
				"height_cm":     newUserReq.HeightCm,
				"weight_kg":     newUserReq.WeightKg,
				"role":          newUserReq.Role,
				"goals":         newUserReq.Goals,
				"active_type":   newUserReq.ActiveType,
				"latitude":      nil,
				"longitude":     nil,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getUserByMailFn = func(ctx context.Context, email string) (db.User, error) {
					return db.User{}, sql.ErrNoRows
				}
				m.createUserFn = func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
					require.Nil(t, arg.Location)
					return db.User{
						ID:        int32(util.RandomInt(2, 100)),
						FirstName: arg.FirstName,
						Email:     arg.Email,
						Role:      arg.Role,
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := "/api/admin/users"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminGetStatisticsAPI(t *testing.T) {
	adminUser := db.User{
		ID:        int32(util.RandomInt(1, 100)),
		Email:     util.RandomEmail(),
		FirstName: util.RandomString(5),
		LastName:  util.RandomString(5),
		Role:      db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) { return 100, nil }
				m.countActiveUsersFn = func(ctx context.Context) (int64, error) { return 50, nil }
				m.getDAUFn = func(ctx context.Context) (int64, error) { return 20, nil }
				m.getMAUFn = func(ctx context.Context) (int64, error) { return 80, nil }
				m.getRetentionRateFn = func(ctx context.Context, days string) (sql.NullFloat64, error) {
					return sql.NullFloat64{Float64: 15.5, Valid: true}, nil
				}
				m.getChurnRateFn = func(ctx context.Context) (sql.NullFloat64, error) {
					return sql.NullFloat64{Float64: 5.2, Valid: true}, nil
				}
				m.getGenderSegFn = func(ctx context.Context) ([]db.GetGenderSegmentationRow, error) {
					return []db.GetGenderSegmentationRow{{Gender: "male", Count: 60}, {Gender: "female", Count: 40}}, nil
				}
				m.getAgeSegFn = func(ctx context.Context) ([]db.GetAgeSegmentationRow, error) {
					return []db.GetAgeSegmentationRow{{AgeRange: "25-34", Count: 100}}, nil
				}
				m.getLocSegFn = func(ctx context.Context) ([]db.GetLocationSegmentationRow, error) {
					return []db.GetLocationSegmentationRow{{Region: "Vietnam", Count: 90}}, nil
				}
				m.getGoalSegFn = func(ctx context.Context) ([]db.GetGoalSegmentationRow, error) {
					return []db.GetGoalSegmentationRow{{Goal: db.UserGoalWEIGHTLOSS, Count: 50}}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.NewDecoder(recorder.Body).Decode(&resp)
				require.NoError(t, err)
				require.True(t, resp.Success)

				data := resp.Data
				summary := data["summary"].(map[string]interface{})
				require.Equal(t, float64(100), summary["total_users"])
				require.Equal(t, float64(20), summary["dau"])

				segments := data["segments"].(map[string]interface{})
				require.NotNil(t, segments["gender"])
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, tc.requestUser)
			recorder := httptest.NewRecorder()

			url := "/api/admin/statistics"
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminCreateFoodAPI(t *testing.T) {
	adminUser := db.User{
		ID:    int32(util.RandomInt(1, 100)),
		Role:  db.UserRoleADMIN,
		Email: util.RandomEmail(),
	}

	foodReq := AdminCreateFoodRequest{
		Name:               "Test Food",
		Category:           db.FoodCategoryPACKAGED,
		Ingredients:        []string{"Ingredient 1", "Ingredient 2"},
		PortionDescription: []string{"100g"},
		Calories:           200,
		ProteinG:           10,
		CarbsG:             20,
		FatG:               5,
		IsPublic:           true,
	}

	testCases := []struct {
		name          string
		body          AdminCreateFoodRequest
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: foodReq,
			setupMock: func(m *mockAdminStore) {
				m.createFoodFn = func(ctx context.Context, arg db.CreateFoodParams) (db.Food, error) {
					require.Equal(t, foodReq.Name, arg.Name)
					require.Equal(t, foodReq.Calories, arg.Calories.Float64)
					return db.Food{
						ID:   1,
						Name: arg.Name,
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, &adminUser)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := "/api/admin/food"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminExportReportPDFAPI(t *testing.T) {
	adminUser := db.User{
		ID:    int32(util.RandomInt(1, 100)),
		Role:  db.UserRoleADMIN,
		Email: util.RandomEmail(),
	}

	testCases := []struct {
		name          string
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			setupMock: func(m *mockAdminStore) {
				m.countTotalUsersFn = func(ctx context.Context, arg db.CountTotalUsersParams) (int64, error) { return 100, nil }
				m.countActiveUsersFn = func(ctx context.Context) (int64, error) { return 50, nil }
				m.getDAUFn = func(ctx context.Context) (int64, error) { return 20, nil }
				m.getMAUFn = func(ctx context.Context) (int64, error) { return 80, nil }
				m.getRetentionRateFn = func(ctx context.Context, days string) (sql.NullFloat64, error) {
					return sql.NullFloat64{Float64: 15.5, Valid: true}, nil
				}
				m.getChurnRateFn = func(ctx context.Context) (sql.NullFloat64, error) {
					return sql.NullFloat64{Float64: 5.2, Valid: true}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				require.Equal(t, "application/pdf", recorder.Header().Get("Content-Type"))
			},
		},
	}

	for i := range testCases {
		tc := testCases[i]

		t.Run(tc.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tc.setupMock(store)

			router, authToken := newAdminTestRouter(t, store, &adminUser)
			recorder := httptest.NewRecorder()

			url := "/api/admin/report/pdf"
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}
