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

type mockProStore struct {
	db.Querier
	lastApp           db.ProfessionalApplication
	lastAppErr        error
	createApp         db.ProfessionalApplication
	createAppErr      error
	listApps          []db.ProfessionalApplication
	listAppsErr       error
	getAppByID        db.ProfessionalApplication
	getAppByIDErr     error
	reviewApp         db.ProfessionalApplication
	reviewAppErr      error
	updateUserRole    db.User
	updateUserRoleErr error
	createProfile     db.ProfessionalProfile
	createProfileErr  error
	txErr             error
}

func (m *mockProStore) ExecTx(ctx context.Context, fn func(q db.Querier) error) error {
	if m.txErr != nil {
		return m.txErr
	}
	return fn(m)
}
func (m *mockProStore) RedeemStoreItemTx(ctx context.Context, arg db.RedeemStoreItemTxParams) (db.RedeemStoreItemTxResult, error) {
	return db.RedeemStoreItemTxResult{}, nil
}

func (m *mockProStore) CreatePostTx(ctx context.Context, arg db.CreatePostTxParams) (db.CreatePostTxResult, error) {
	return db.CreatePostTxResult{}, nil
}
func (m *mockProStore) CreateCommentTx(ctx context.Context, arg db.CreateCommentTxParams) (db.CreateCommentTxResult, error) {
	return db.CreateCommentTxResult{}, nil
}
func (m *mockProStore) CreateMealPlanTx(ctx context.Context, arg db.CreateMealPlanTxParams) (db.CreateMealPlanTxResult, error) {
	return db.CreateMealPlanTxResult{}, nil
}
func (m *mockProStore) ApplyMealPlanTx(ctx context.Context, arg db.ApplyMealPlanTxParams) error {
	return nil
}
func (m *mockProStore) CreateWorkoutTx(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error) {
	return db.Workout{}, nil
}
func (m *mockProStore) StartWorkoutSessionTx(ctx context.Context, arg db.StartSessionParams) (db.StartSessionResult, error) {
	return db.StartSessionResult{}, nil
}
func (m *mockProStore) CreateExerciseTx(ctx context.Context, arg db.CreateExerciseTxParams) (db.CreateExerciseTxResult, error) {
	return db.CreateExerciseTxResult{}, nil
}
func (m *mockProStore) FindFoodsByExactNames(ctx context.Context, names []string) ([]db.Food, error) {
	return nil, nil
}
func (m *mockProStore) SearchFoodsByNormalizedName(ctx context.Context, query string, limit int32) ([]db.Food, error) {
	return nil, nil
}

func (m *mockProStore) GetProApplicationByUserID(ctx context.Context, userID int32) (db.ProfessionalApplication, error) {
	return m.lastApp, m.lastAppErr
}

func (m *mockProStore) CreateProApplication(ctx context.Context, arg db.CreateProApplicationParams) (db.ProfessionalApplication, error) {
	return m.createApp, m.createAppErr
}

func (m *mockProStore) ListApplicationsByStatus(ctx context.Context, status db.NullApplicationStatus) ([]db.ProfessionalApplication, error) {
	return m.listApps, m.listAppsErr
}

func (m *mockProStore) GetApplicationByID(ctx context.Context, id int32) (db.ProfessionalApplication, error) {
	return m.getAppByID, m.getAppByIDErr
}

func (m *mockProStore) ReviewApplication(ctx context.Context, arg db.ReviewApplicationParams) (db.ProfessionalApplication, error) {
	return m.reviewApp, m.reviewAppErr
}

func (m *mockProStore) UpdateUserRole(ctx context.Context, arg db.UpdateUserRoleParams) (db.User, error) {
	return m.updateUserRole, m.updateUserRoleErr
}

func (m *mockProStore) CreateProfessionalProfile(ctx context.Context, arg db.CreateProfessionalProfileParams) (db.ProfessionalProfile, error) {
	return m.createProfile, m.createProfileErr
}

func TestApplyForProfessionalRole(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}

	testCases := []struct {
		name          string
		body          gin.H
		setupMock     func(m *mockProStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"requested_role":       "TRAINER",
				"license_number":       "LIC123",
				"issuing_authority":    "Governing Body",
				"license_document_url": "https://example.com/doc.pdf",
				"specialty":            "Weightlifting",
			},
			setupMock: func(m *mockProStore) {
				m.lastAppErr = sql.ErrNoRows
				m.createApp = db.ProfessionalApplication{ID: 1, Status: db.ApplicationStatusPENDING}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
		{
			name: "PendingExists",
			body: gin.H{
				"requested_role":       "TRAINER",
				"license_number":       "LIC123",
				"issuing_authority":    "Governing Body",
				"license_document_url": "https://example.com/doc.pdf",
				"specialty":            "Weightlifting",
			},
			setupMock: func(m *mockProStore) {
				m.lastApp = db.ProfessionalApplication{Status: db.ApplicationStatusPENDING}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusConflict, recorder.Code)
			},
		},
		{
			name: "CooldownActive",
			body: gin.H{
				"requested_role":       "NUTRITIONIST",
				"license_number":       "LIC123",
				"issuing_authority":    "Governing Body",
				"license_document_url": "https://example.com/doc.pdf",
				"specialty":            "Dietetics",
			},
			setupMock: func(m *mockProStore) {
				m.lastApp = db.ProfessionalApplication{
					Status:    db.ApplicationStatusREJECTED,
					CreatedAt: time.Now().Add(-24 * time.Hour),
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockProStore{}
			tc.setupMock(store)

			server := newTestServer(t, store)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := "/api/pro/apply"
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			payload := token.NewUserPayload(user)
			authToken, err := server.tokenMaker.CreateToken(payload, time.Minute)
			require.NoError(t, err)
			request.Header.Set("Authorization", "Bearer "+authToken)

			server.router.ServeHTTP(recorder, request)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestGetMyApplicationStatus(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}

	testCases := []struct {
		name          string
		setupMock     func(m *mockProStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			setupMock: func(m *mockProStore) {
				m.lastApp = db.ProfessionalApplication{
					ID:            1,
					UserID:        1,
					RequestedRole: db.UserRoleTRAINER,
					Status:        db.ApplicationStatusPENDING,
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.True(t, resp.Success)
				require.NotNil(t, resp.Data["application"])
			},
		},
		{
			name: "NoApplication",
			setupMock: func(m *mockProStore) {
				m.lastAppErr = sql.ErrNoRows
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Equal(t, "No application found.", resp.Message)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockProStore{}
			tc.setupMock(store)

			server := newTestServer(t, store)
			recorder := httptest.NewRecorder()

			url := "/api/pro/my-application"
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			payload := token.NewUserPayload(user)
			authToken, err := server.tokenMaker.CreateToken(payload, time.Minute)
			require.NoError(t, err)
			request.Header.Set("Authorization", "Bearer "+authToken)

			server.router.ServeHTTP(recorder, request)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestListProfessionalApplications(t *testing.T) {
	staff := db.User{ID: 2, Role: db.UserRoleSTAFF}

	testCases := []struct {
		name          string
		query         string
		setupMock     func(m *mockProStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:  "ListAll",
			query: "",
			setupMock: func(m *mockProStore) {
				m.listApps = []db.ProfessionalApplication{
					{ID: 1, Status: db.ApplicationStatusPENDING},
					{ID: 2, Status: db.ApplicationStatusAPPROVED},
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				apps := resp.Data["applications"].([]interface{})
				require.Equal(t, 2, len(apps))
			},
		},
		{
			name:  "FilterByPENDING",
			query: "?status=PENDING",
			setupMock: func(m *mockProStore) {
				m.listApps = []db.ProfessionalApplication{
					{ID: 1, Status: db.ApplicationStatusPENDING},
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				apps := resp.Data["applications"].([]interface{})
				require.Equal(t, 1, len(apps))
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockProStore{}
			tc.setupMock(store)

			server := newTestServer(t, store)
			recorder := httptest.NewRecorder()

			url := "/api/pro/applications" + tc.query
			request, err := http.NewRequest(http.MethodGet, url, nil)
			require.NoError(t, err)

			payload := token.NewUserPayload(staff)
			authToken, err := server.tokenMaker.CreateToken(payload, time.Minute)
			require.NoError(t, err)
			request.Header.Set("Authorization", "Bearer "+authToken)

			server.router.ServeHTTP(recorder, request)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestReviewProfessionalApplication(t *testing.T) {
	staff := db.User{ID: 2, Role: db.UserRoleSTAFF}

	testCases := []struct {
		name          string
		appID         int32
		body          gin.H
		setupMock     func(m *mockProStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:  "ApproveOK",
			appID: 1,
			body: gin.H{
				"status":     "APPROVED",
				"staff_note": "Looks good",
			},
			setupMock: func(m *mockProStore) {
				m.getAppByID = db.ProfessionalApplication{
					ID:            1,
					UserID:        100,
					Status:        db.ApplicationStatusPENDING,
					RequestedRole: db.UserRoleTRAINER,
					Specialty:     "Fitness",
				}
				m.reviewApp = db.ProfessionalApplication{ID: 1, Status: db.ApplicationStatusAPPROVED}
				m.updateUserRole = db.User{ID: 100, Role: db.UserRoleTRAINER}
				m.createProfile = db.ProfessionalProfile{UserID: 100}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:  "RejectOK",
			appID: 2,
			body: gin.H{
				"status":     "REJECTED",
				"staff_note": "Invalid license",
			},
			setupMock: func(m *mockProStore) {
				m.getAppByID = db.ProfessionalApplication{
					ID:     2,
					Status: db.ApplicationStatusPENDING,
				}
				m.reviewApp = db.ProfessionalApplication{ID: 2, Status: db.ApplicationStatusREJECTED}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:  "NotFound",
			appID: 999,
			body: gin.H{
				"status": "APPROVED",
			},
			setupMock: func(m *mockProStore) {
				m.getAppByIDErr = sql.ErrNoRows
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockProStore{}
			tc.setupMock(store)

			server := newTestServer(t, store)
			recorder := httptest.NewRecorder()

			data, err := json.Marshal(tc.body)
			require.NoError(t, err)

			url := fmt.Sprintf("/api/pro/applications/%d/review", tc.appID)
			request, err := http.NewRequest(http.MethodPost, url, bytes.NewReader(data))
			require.NoError(t, err)

			payload := token.NewUserPayload(staff)
			authToken, err := server.tokenMaker.CreateToken(payload, time.Minute)
			require.NoError(t, err)
			request.Header.Set("Authorization", "Bearer "+authToken)

			server.router.ServeHTTP(recorder, request)
			tc.checkResponse(t, recorder)
		})
	}
}

func newTestServer(t *testing.T, store db.Store) *Server {
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.Default()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.POST("/api/pro/apply", server.ApplyForProfessionalRole)
	authGroup.GET("/api/pro/my-application", server.GetMyApplicationStatus)

	staffGroup := authGroup.Group("/", RoleMiddleware(db.UserRoleSTAFF, db.UserRoleADMIN))
	staffGroup.GET("/api/pro/applications", server.ListProfessionalApplications)
	staffGroup.POST("/api/pro/applications/:id/review", server.ReviewProfessionalApplication)

	server.router = router
	return server
}

func Test_toProApplicationResponse(t *testing.T) {
	type args struct {
		app db.ProfessionalApplication
	}
	tests := []struct {
		name string
		args args
		want ProfessionalApplicationResponse
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := toProApplicationResponse(tt.args.app); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("toProApplicationResponse() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_ApplyForProfessionalRole(t *testing.T) {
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
			tt.server.ApplyForProfessionalRole(tt.args.ctx)
		})
	}
}

func TestServer_ListProfessionalApplications(t *testing.T) {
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
			tt.server.ListProfessionalApplications(tt.args.ctx)
		})
	}
}

func TestServer_ReviewProfessionalApplication(t *testing.T) {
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
			tt.server.ReviewProfessionalApplication(tt.args.ctx)
		})
	}
}

func TestServer_GetMyApplicationStatus(t *testing.T) {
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
			tt.server.GetMyApplicationStatus(tt.args.ctx)
		})
	}
}
