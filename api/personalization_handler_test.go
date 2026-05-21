package api

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	mockdb "github.com/pepes0cool/simplicity/db/mock"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
	"go.uber.org/mock/gomock"
)

func newPersonalizationTestServer(t *testing.T, store db.Store) *Server {
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.Default()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.GET("/api/personalization/why/latest", server.getLatestPersonalizationLog)
	authGroup.GET("/api/personalization/why/plan/:plan_id", server.getPersonalizationLogByPlanID)
	authGroup.GET("/api/personalization/suggestions", server.listPersonalizationSuggestions)
	authGroup.POST("/api/personalization/suggestions/:id/outcome", server.submitSuggestionOutcome)

	server.router = router
	return server
}

func samplePersonalizationLog(userID, planID int32) db.PersonalizationLog {
	return db.PersonalizationLog{
		ID:           99,
		UserID:       userID,
		PlanID:       sql.NullInt32{Int32: planID, Valid: true},
		TriggerType:  "initial_plan",
		DecisionData: json.RawMessage(`{"input_context":{}}`),
		CreatedAt:    time.Now(),
	}
}

func TestGetLatestPersonalizationLog_Success(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	expected := samplePersonalizationLog(user.ID, 42)
	store.EXPECT().
		GetLatestPersonalizationLog(gomock.Any(), gomock.Eq(user.ID)).
		Times(1).
		Return(expected, nil)

	server := newPersonalizationTestServer(t, store)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodGet, "/api/personalization/why/latest", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusOK, recorder.Code)

	var got db.PersonalizationLog
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &got))
	require.Equal(t, expected.ID, got.ID)
	require.Equal(t, user.ID, got.UserID)
	require.Equal(t, expected.TriggerType, got.TriggerType)
}

func TestGetLatestPersonalizationLog_NotFound(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		GetLatestPersonalizationLog(gomock.Any(), gomock.Eq(user.ID)).
		Times(1).
		Return(db.PersonalizationLog{}, sql.ErrNoRows)

	server := newPersonalizationTestServer(t, store)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodGet, "/api/personalization/why/latest", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusNotFound, recorder.Code)
}

func TestGetPersonalizationLogByPlanID_Success(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	expected := samplePersonalizationLog(user.ID, 42)
	store.EXPECT().
		GetPersonalizationLogByPlanID(gomock.Any(), gomock.Eq(db.GetPersonalizationLogByPlanIDParams{
			UserID: user.ID,
			PlanID: sql.NullInt32{Int32: 42, Valid: true},
		})).
		Times(1).
		Return(expected, nil)

	server := newPersonalizationTestServer(t, store)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodGet, "/api/personalization/why/plan/42", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusOK, recorder.Code)

	var got db.PersonalizationLog
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &got))
	require.Equal(t, expected.ID, got.ID)
	require.Equal(t, user.ID, got.UserID)
	require.True(t, got.PlanID.Valid)
	require.Equal(t, int32(42), got.PlanID.Int32)
}

func TestGetPersonalizationLogByPlanID_NotFound(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	store.EXPECT().
		GetPersonalizationLogByPlanID(gomock.Any(), gomock.Eq(db.GetPersonalizationLogByPlanIDParams{
			UserID: user.ID,
			PlanID: sql.NullInt32{Int32: 42, Valid: true},
		})).
		Times(1).
		Return(db.PersonalizationLog{}, sql.ErrNoRows)

	server := newPersonalizationTestServer(t, store)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodGet, "/api/personalization/why/plan/42", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusNotFound, recorder.Code)
}

func TestGetPersonalizationLogByPlanID_InvalidPlanID(t *testing.T) {
	user, _ := randomUser(t)
	ctrl := gomock.NewController(t)
	defer ctrl.Finish()

	store := mockdb.NewMockStore(ctrl)
	// Store must NOT be called on invalid input.

	server := newPersonalizationTestServer(t, store)
	recorder := httptest.NewRecorder()
	request, err := http.NewRequest(http.MethodGet, "/api/personalization/why/plan/not-a-number", nil)
	require.NoError(t, err)
	addAuthorization(t, request, server.TokenMaker(), authorizationTypeBearer, user.ID, user.Role, time.Minute)

	server.Router().ServeHTTP(recorder, request)
	require.Equal(t, http.StatusBadRequest, recorder.Code)
}
