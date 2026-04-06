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

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

type mockProStore struct {
	db.Querier
	lastApp          db.ProfessionalApplication
	lastAppErr       error
	createApp        db.ProfessionalApplication
	createAppErr     error
	txErr            error
}

func (m *mockProStore) ExecTx(ctx context.Context, fn func(q *db.Queries) error) error {
	if m.txErr != nil {
		return m.txErr
	}
	return fn(db.New(nil)) 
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
	return []db.ProfessionalApplication{}, nil
}

func (m *mockProStore) GetApplicationByID(ctx context.Context, id int32) (db.ProfessionalApplication, error) {
	return db.ProfessionalApplication{}, nil
}

func (m *mockProStore) ReviewApplication(ctx context.Context, arg db.ReviewApplicationParams) (db.ProfessionalApplication, error) {
	return db.ProfessionalApplication{}, nil
}

func (m *mockProStore) UpdateUserRole(ctx context.Context, arg db.UpdateUserRoleParams) (db.User, error) {
	return db.User{}, nil
}

func (m *mockProStore) CreateProfessionalProfile(ctx context.Context, arg db.CreateProfessionalProfileParams) (db.ProfessionalProfile, error) {
	return db.ProfessionalProfile{}, nil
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
				"requested_role":      "TRAINER",
				"license_number":     "LIC123",
				"issuing_authority":   "Governing Body",
				"license_document_url": "https://example.com/doc.pdf",
				"specialty":          "Weightlifting",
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
				"requested_role":      "TRAINER",
				"license_number":     "LIC123",
				"issuing_authority":   "Governing Body",
				"license_document_url": "https://example.com/doc.pdf",
				"specialty":          "Weightlifting",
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
				"requested_role":      "NUTRITIONIST",
				"license_number":     "LIC123",
				"issuing_authority":   "Governing Body",
				"license_document_url": "https://example.com/doc.pdf",
				"specialty":          "Dietetics",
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

func newTestServer(t *testing.T, store db.Store) *Server {
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.Default()
	// Helper to get payload since we're bypassing middleware in some tests or using it
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.POST("/api/pro/apply", server.ApplyForProfessionalRole)
	authGroup.GET("/api/pro/my-application", server.GetMyApplicationStatus)

	staffGroup := authGroup.Group("/", RoleMiddleware(db.UserRoleSTAFF, db.UserRoleADMIN))
	staffGroup.GET("/api/pro/applications", server.ListProfessionalApplications)
	staffGroup.POST("/api/pro/applications/:id/review", server.ReviewProfessionalApplication)

	server.router = router
	return server
}
