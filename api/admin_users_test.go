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
	countTotalUsersFn       func(ctx context.Context) (int64, error)
	listActiveUsersFn       func(ctx context.Context, arg db.ListActiveUsersParams) ([]db.User, error)
	countActiveUsersFn      func(ctx context.Context) (int64, error)
	getUserByMailFn         func(ctx context.Context, email string) (db.User, error)
	createUserFn            func(ctx context.Context, arg db.CreateUserParams) (db.User, error)
	countNewUsersLastDaysFn func(ctx context.Context, days string) (int64, error)
}

func (m *mockAdminStore) ListUsers(ctx context.Context, arg db.ListUsersParams) ([]db.User, error) {
	if m.listUsersFn != nil {
		return m.listUsersFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockAdminStore) CountTotalUsers(ctx context.Context) (int64, error) {
	if m.countTotalUsersFn != nil {
		return m.countTotalUsersFn(ctx)
	}
	return 0, nil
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
		ID:    int32(util.RandomInt(101, 200)),
		Role:  db.UserRoleUSER,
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
				m.countTotalUsersFn = func(ctx context.Context) (int64, error) {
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
		DateOfBirth: "1995-10-15",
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
				m.countTotalUsersFn = func(ctx context.Context) (int64, error) { return 100, nil }
				m.countActiveUsersFn = func(ctx context.Context) (int64, error) { return 50, nil }
				m.countNewUsersLastDaysFn = func(ctx context.Context, days string) (int64, error) {
					if days == "7" {
						return 10, nil
					}
					return 30, nil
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
