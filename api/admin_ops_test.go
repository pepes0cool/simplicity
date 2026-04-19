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
	"github.com/google/uuid"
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
	deleteFoodFn            func(ctx context.Context, id int32) error
	createExerciseTxFn      func(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error)
	deleteExerciseFn        func(ctx context.Context, id string) error
	getFoodFn               func(ctx context.Context, id int32) (db.Food, error)
	getExerciseImagesByIdFn func(ctx context.Context, id string) ([]db.GetExerciseImagesByIdRow, error)
	initializeBossFn        func(ctx context.Context, uuid uuid.UUID) (db.Boss, error)
	finalizeBossFn          func(ctx context.Context, arg db.FinalizeBossParams) (db.Boss, error)
	deleteBossFn            func(ctx context.Context, id int32) error
	getBossFn               func(ctx context.Context, id int32) (db.Boss, error)
	listBossesFn            func(ctx context.Context, arg db.ListBossesParams) ([]db.Boss, error)
	initializeSoundtrackFn  func(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error)
	finalizeSoundtrackFn    func(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error)
	getSoundtrackFn         func(ctx context.Context, id int32) (db.Soundtrack, error)
	listSoundtracksFn       func(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error)
	deleteSoundtrackFn      func(ctx context.Context, id int32) error
}

type mockCloudStorage struct{}

func (m *mockCloudStorage) GeneratePresignedURL(ctx context.Context, key string, contentType string, expires time.Duration) (string, string, error) {
	return "http://upload.url", "http://public.url", nil
}

func (m *mockCloudStorage) DeleteFile(ctx context.Context, key string) error {
	return nil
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
func (m *mockAdminStore) DeleteFood(ctx context.Context, id int32) error {
	if m.deleteFoodFn != nil {
		return m.deleteFoodFn(ctx, id)
	}
	return nil
}
func (m *mockAdminStore) CreateExerciseTx(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error) {
	if m.createExerciseTxFn != nil {
		return m.createExerciseTxFn(ctx, arg)
	}
	return db.CreateExerciseTxResult{}, nil
}
func (m *mockAdminStore) DeleteExercise(ctx context.Context, id string) error {
	if m.deleteExerciseFn != nil {
		return m.deleteExerciseFn(ctx, id)
	}
	return nil
}
func (m *mockAdminStore) GetFood(ctx context.Context, id int32) (db.Food, error) {
	if m.getFoodFn != nil {
		return m.getFoodFn(ctx, id)
	}
	return db.Food{}, nil
}
func (m *mockAdminStore) GetExerciseImagesById(ctx context.Context, id string) ([]db.GetExerciseImagesByIdRow, error) {
	if m.getExerciseImagesByIdFn != nil {
		return m.getExerciseImagesByIdFn(ctx, id)
	}
	return nil, nil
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
func (m *mockAdminStore) InitializeBoss(ctx context.Context, uuid uuid.UUID) (db.Boss, error) {
	if m.initializeBossFn != nil {
		return m.initializeBossFn(ctx, uuid)
	}
	return db.Boss{}, nil
}
func (m *mockAdminStore) FinalizeBoss(ctx context.Context, arg db.FinalizeBossParams) (db.Boss, error) {
	if m.finalizeBossFn != nil {
		return m.finalizeBossFn(ctx, arg)
	}
	return db.Boss{}, nil
}
func (m *mockAdminStore) DeleteBoss(ctx context.Context, id int32) error {
	if m.deleteBossFn != nil {
		return m.deleteBossFn(ctx, id)
	}
	return nil
}
func (m *mockAdminStore) GetBoss(ctx context.Context, id int32) (db.Boss, error) {
	if m.getBossFn != nil {
		return m.getBossFn(ctx, id)
	}
	return db.Boss{}, nil
}
func (m *mockAdminStore) ListBosses(ctx context.Context, arg db.ListBossesParams) ([]db.Boss, error) {
	if m.listBossesFn != nil {
		return m.listBossesFn(ctx, arg)
	}
	return nil, nil
}

func (m *mockAdminStore) InitializeSoundtrack(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error) {
	if m.initializeSoundtrackFn != nil {
		return m.initializeSoundtrackFn(ctx, uuid)
	}
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) FinalizeSoundtrack(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error) {
	if m.finalizeSoundtrackFn != nil {
		return m.finalizeSoundtrackFn(ctx, arg)
	}
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) GetSoundtrack(ctx context.Context, id int32) (db.Soundtrack, error) {
	if m.getSoundtrackFn != nil {
		return m.getSoundtrackFn(ctx, id)
	}
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) ListSoundtracks(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error) {
	if m.listSoundtracksFn != nil {
		return m.listSoundtracksFn(ctx, arg)
	}
	return nil, nil
}

func (m *mockAdminStore) DeleteSoundtrack(ctx context.Context, id int32) error {
	if m.deleteSoundtrackFn != nil {
		return m.deleteSoundtrackFn(ctx, id)
	}
	return nil
}

func (m *mockAdminStore) GetSoundtrackByUuid(ctx context.Context, uuid uuid.UUID) (db.Soundtrack, error) {
	return db.Soundtrack{}, nil
}

func (m *mockAdminStore) UpdateSoundtrack(ctx context.Context, arg db.UpdateSoundtrackParams) (db.Soundtrack, error) {
	return db.Soundtrack{}, nil
}

func newAdminTestRouter(t *testing.T, store db.Store, requestUser *db.User) (*gin.Engine, string) {
	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
		Cloud: &CloudOps{
			S3Storage: &mockCloudStorage{},
		},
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
	adminGroup.DELETE("/api/admin/food/:id", server.AdminDeleteFood)
	adminGroup.POST("/api/admin/exercises", server.AdminCreateExercise)
	adminGroup.DELETE("/api/admin/exercises/:id", server.AdminDeleteExercise)
	adminGroup.GET("/api/admin/report/pdf", server.AdminExportReportPDF)
	adminGroup.GET("/api/admin/statistics", server.AdminGetStatistics)
	adminGroup.POST("/api/admin/bosses/setup", server.AdminInitBossUpload)
	adminGroup.POST("/api/admin/bosses", server.AdminFinalizeBoss)
	adminGroup.GET("/api/admin/bosses", server.AdminListBosses)
	adminGroup.DELETE("/api/admin/bosses/:id", server.AdminDeleteBoss)
	adminGroup.POST("/api/admin/soundtracks/setup", server.AdminInitSoundtrackUpload)
	adminGroup.POST("/api/admin/soundtracks", server.AdminFinalizeSoundtrack)
	adminGroup.GET("/api/admin/soundtracks", server.AdminListSoundtracks)
	adminGroup.DELETE("/api/admin/soundtracks/:id", server.AdminDeleteSoundtrack)
	authGroup.GET("/api/get_upload_url", server.GeneratePresignedURLForUpload)

	server.router = router

	var authToken string
	if requestUser != nil {
		payload := token.NewUserPayload(*requestUser)
		authToken, err = maker.CreateToken(payload, time.Minute)
		require.NoError(t, err)
	}

	return router, authToken
}

func ptr[T any](v T) *T {
	return &v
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

func TestAdminDeleteFoodAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		foodID        string
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:   "OK",
			foodID: "1",
			setupMock: func(m *mockAdminStore) {
				m.getFoodFn = func(ctx context.Context, id int32) (db.Food, error) {
					return db.Food{
						ID:       1,
						ImageUrl: sql.NullString{String: "http://public.url/food.jpg", Valid: true},
					}, nil
				}
				m.deleteFoodFn = func(ctx context.Context, id int32) error {
					require.Equal(t, int32(1), id)
					return nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:   "Invalid ID",
			foodID: "abc",
			setupMock: func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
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

			url := fmt.Sprintf("/api/admin/food/%s", tc.foodID)
			request, err := http.NewRequest(http.MethodDelete, url, nil)
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminCreateExerciseAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	exerciseReq := AdminCreateExerciseRequest{
		ID:   "test-exercise",
		Name: "Test Exercise",
		Muscles: []AdminCreateExerciseMuscle{
			{Role: "primary", MuscleName: "chest"},
		},
		Instructions: []AdminCreateExerciseInstruction{
			{StepNo: 1, Text: "Do it"},
		},
		Images: []AdminCreateExerciseImage{
			{ImageUrl: "http://example.com/img.png"},
		},
	}

	testCases := []struct {
		name          string
		body          interface{}
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: exerciseReq,
			setupMock: func(m *mockAdminStore) {
				m.createExerciseTxFn = func(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error) {
					require.Equal(t, exerciseReq.ID, arg.ID)
					require.Equal(t, exerciseReq.Name, arg.Name)
					require.Len(t, arg.Muscles, 1)
					return db.CreateExerciseTxResult{
						Exercise: db.Exercise{ID: arg.ID, Name: arg.Name},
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

			url := "/api/admin/exercises"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminDeleteExerciseAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		exerciseID    string
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:       "OK",
			exerciseID: "test-slug",
			setupMock: func(m *mockAdminStore) {
				m.getExerciseImagesByIdFn = func(ctx context.Context, id string) ([]db.GetExerciseImagesByIdRow, error) {
					return []db.GetExerciseImagesByIdRow{
						{ImageUrl: "http://public.url/ex1.jpg"},
						{ImageUrl: "http://public.url/ex2.jpg"},
					}, nil
				}
				m.deleteExerciseFn = func(ctx context.Context, id string) error {
					require.Equal(t, "test-slug", id)
					return nil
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

			router, authToken := newAdminTestRouter(t, store, &adminUser)
			recorder := httptest.NewRecorder()

			url := fmt.Sprintf("/api/admin/exercises/%s", tc.exerciseID)
			request, err := http.NewRequest(http.MethodDelete, url, nil)
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminUploadURLAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}
	normalUser := db.User{
		ID:   int32(util.RandomInt(101, 200)),
		Role: db.UserRoleUSER,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(rec *httptest.ResponseRecorder)
	}{
		{
			name:        "Exercise Upload OK (Admin)",
			query:       "?filename=test.png&file_type=image/png&upload_type=exercise&exercise_id=test-exercise",
			requestUser: &adminUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:        "Exercise Upload Forbidden (User)",
			query:       "?filename=test.png&file_type=image/png&upload_type=exercise",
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

			url := fmt.Sprintf("/api/get_upload_url%s", tc.query)
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			request.Header.Set("Authorization", "Bearer "+authToken)
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminInitBossUploadAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.initializeBossFn = func(ctx context.Context, u uuid.UUID) (db.Boss, error) {
					return db.Boss{Uuid: u}, nil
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

			request, err := http.NewRequest(http.MethodPost, "/api/admin/bosses/setup", nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminFinalizeBossAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	bossUuid := uuid.New().String()
	bossReq := AdminFinalizeBossRequest{
		Uuid:        bossUuid,
		Name:        "Test Boss",
		Description: ptr("Test Description"),
		IdleUrl:     "http://public.url/idle.gif",
		AttackUrl:   "http://public.url/attack.gif",
		HurtUrl:     "http://public.url/hurt.gif",
		DeathUrl:    "http://public.url/death.gif",
		BaseHp:      5000,
		BaseDmg:     100,
		AttackSpeed: 2,
	}

	testCases := []struct {
		name          string
		body          gin.H
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"uuid":         bossReq.Uuid,
				"name":         bossReq.Name,
				"description":  bossReq.Description,
				"idle_url":     bossReq.IdleUrl,
				"attack_url":   bossReq.AttackUrl,
				"hurt_url":     bossReq.HurtUrl,
				"death_url":    bossReq.DeathUrl,
				"base_hp":      bossReq.BaseHp,
				"base_dmg":     bossReq.BaseDmg,
				"attack_speed": bossReq.AttackSpeed,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.finalizeBossFn = func(ctx context.Context, arg db.FinalizeBossParams) (db.Boss, error) {
					require.Equal(t, bossReq.Uuid, arg.Uuid.String())
					require.Equal(t, bossReq.Name, arg.Name.String)
					require.Equal(t, bossReq.BaseHp, arg.BaseHp.Int32)
					require.Equal(t, bossReq.BaseDmg, arg.BaseDmg.Int32)
					require.Equal(t, int32(bossReq.AttackSpeed), arg.AttackSpeed.Int32)
					return db.Boss{
						ID:   1,
						Name: sql.NullString{String: arg.Name.String, Valid: true},
					}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "Invalid Params",
			body: gin.H{
				"name": "", // Required
			},
			requestUser: &adminUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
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

			request, err := http.NewRequest(http.MethodPost, "/api/admin/bosses", bytes.NewReader(data))
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminListBossesAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?page_id=1&page_size=5",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listBossesFn = func(ctx context.Context, arg db.ListBossesParams) ([]db.Boss, error) {
					require.Equal(t, int64(5), arg.Limit)
					return []db.Boss{{ID: 1, Name: sql.NullString{String: "Boss 1", Valid: true}}}, nil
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

			url := fmt.Sprintf("/api/admin/bosses%s", tc.query)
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

func TestAdminDeleteBossAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		bossID        string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			bossID:      "1",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getBossFn = func(ctx context.Context, id int32) (db.Boss, error) {
					return db.Boss{ID: 1, IdleUrl: sql.NullString{String: "http://public.url/idle.gif", Valid: true}}, nil
				}
				m.deleteBossFn = func(ctx context.Context, id int32) error {
					require.Equal(t, int32(1), id)
					return nil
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

			url := fmt.Sprintf("/api/admin/bosses/%s", tc.bossID)
			request, err := http.NewRequest(http.MethodDelete, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminInitSoundtrackUploadAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?file_type=audio/mpeg",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.initializeSoundtrackFn = func(ctx context.Context, u uuid.UUID) (db.Soundtrack, error) {
					return db.Soundtrack{Uuid: u}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:        "Invalid File Type",
			query:       "?file_type=video/mp4",
			requestUser: &adminUser,
			setupMock:   func(m *mockAdminStore) {},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusUnsupportedMediaType, recorder.Code)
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

			url := fmt.Sprintf("/api/admin/soundtracks/setup%s", tc.query)
			request, err := http.NewRequest(http.MethodPost, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminFinalizeSoundtrackAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	stUuid := uuid.New().String()
	stReq := AdminFinalizeSoundtrackRequest{
		Uuid:     stUuid,
		Name:     "Epic Bass",
		Url:      "http://public.url/epic.mp3",
		Format:   "audio/mpeg",
		Duration: 180,
	}

	testCases := []struct {
		name          string
		body          gin.H
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"uuid":     stReq.Uuid,
				"name":     stReq.Name,
				"url":      stReq.Url,
				"format":   stReq.Format,
				"duration": stReq.Duration,
			},
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.finalizeSoundtrackFn = func(ctx context.Context, arg db.FinalizeSoundtrackParams) (db.Soundtrack, error) {
					require.Equal(t, stReq.Uuid, arg.Uuid.String())
					require.Equal(t, stReq.Name, arg.Name.String)
					require.Equal(t, stReq.Format, arg.Format.String)
					require.Equal(t, stReq.Duration, arg.Duration.Int32)
					return db.Soundtrack{ID: 1, Name: sql.NullString{String: arg.Name.String, Valid: true}}, nil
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

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			request, err := http.NewRequest(http.MethodPost, "/api/admin/soundtracks", bytes.NewReader(data))
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}

func TestAdminListSoundtracksAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		query         string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			query:       "?page_id=1&page_size=5",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.listSoundtracksFn = func(ctx context.Context, arg db.ListSoundtracksParams) ([]db.Soundtrack, error) {
					return []db.Soundtrack{{ID: 1, Name: sql.NullString{String: "Track 1", Valid: true}}}, nil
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

			url := fmt.Sprintf("/api/admin/soundtracks%s", tc.query)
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

func TestAdminDeleteSoundtrackAPI(t *testing.T) {
	adminUser := db.User{
		ID:   int32(util.RandomInt(1, 100)),
		Role: db.UserRoleADMIN,
	}

	testCases := []struct {
		name          string
		trackID       string
		requestUser   *db.User
		setupMock     func(m *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "OK",
			trackID:     "1",
			requestUser: &adminUser,
			setupMock: func(m *mockAdminStore) {
				m.getSoundtrackFn = func(ctx context.Context, id int32) (db.Soundtrack, error) {
					return db.Soundtrack{ID: 1, Url: sql.NullString{String: "http://public.url/epic.mp3", Valid: true}}, nil
				}
				m.deleteSoundtrackFn = func(ctx context.Context, id int32) error {
					return nil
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

			url := fmt.Sprintf("/api/admin/soundtracks/%s", tc.trackID)
			request, err := http.NewRequest(http.MethodDelete, url, nil)
			require.NoError(t, err)

			if authToken != "" {
				request.Header.Set("Authorization", "Bearer "+authToken)
			}
			router.ServeHTTP(recorder, request)
			tc.checkResponse(recorder)
		})
	}
}
