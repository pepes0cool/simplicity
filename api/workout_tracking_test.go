package api

import (
	"bytes"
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

func newWorkoutTrackingTestRouter(t *testing.T, workoutURL string) (*gin.Engine, string, *Server) {
	gin.SetMode(gin.TestMode)
	maker, _ := token.NewPasetoMaker("12345678901234567890123456789012")
	
	client := NewWorkoutTrackingClient(workoutURL, "")
	server := &Server{
		tokenMaker: maker,
		workoutClient: client,
	}
	
	router := gin.New()
	auth := router.Group("/api", AuthMiddleware(server))
	auth.GET("/workout-tracking/exercise-config", server.GetWorkoutExerciseConfig)
	auth.POST("/workout-tracking/login", server.WorkoutServiceLogin)
	auth.POST("/workout-tracking/sessions", server.UpsertWorkoutSession)
	auth.GET("/workout-tracking/sessions/sync", server.SyncWorkoutSessions)
	auth.GET("/workout-tracking/live-url", server.GetWorkoutLiveWSURL)

	user := db.User{ID: 1, Role: db.UserRoleUSER}
	payload := token.NewUserPayload(user)
	token, _ := maker.CreateToken(payload, time.Hour)
	
	return router, token, server
}

func TestServer_GetWorkoutExerciseConfig(t *testing.T) {
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		require.Equal(t, "Bearer ext-token", r.Header.Get("Authorization"))
		w.WriteHeader(http.StatusOK)
		json.NewEncoder(w).Encode(WorkoutExerciseConfigResponse{Version: "v1"})
	}))
	defer ts.Close()

	router, authToken, _ := newWorkoutTrackingTestRouter(t, ts.URL)
	
	req, _ := http.NewRequest(http.MethodGet, "/api/workout-tracking/exercise-config", nil)
	req.Header.Set("Authorization", "Bearer "+authToken)
	req.Header.Set("X-Workout-Token", "ext-token")
	
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_WorkoutServiceLogin(t *testing.T) {
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		json.NewEncoder(w).Encode(WorkoutLoginResponse{AccessToken: "ext-token"})
	}))
	defer ts.Close()

	router, authToken, _ := newWorkoutTrackingTestRouter(t, ts.URL)
	
	body := gin.H{"username": "u", "password": "p"}
	data, _ := json.Marshal(body)
	req, _ := http.NewRequest(http.MethodPost, "/api/workout-tracking/login", bytes.NewReader(data))
	req.Header.Set("Authorization", "Bearer "+authToken)
	
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_UpsertWorkoutSession(t *testing.T) {
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		json.NewEncoder(w).Encode(WorkoutSessionUpsertResponse{Status: "ok"})
	}))
	defer ts.Close()

	router, authToken, _ := newWorkoutTrackingTestRouter(t, ts.URL)
	
	body := WorkoutSessionPayload{ClientSessionID: "c1"}
	data, _ := json.Marshal(body)
	req, _ := http.NewRequest(http.MethodPost, "/api/workout-tracking/sessions", bytes.NewReader(data))
	req.Header.Set("Authorization", "Bearer "+authToken)
	req.Header.Set("X-Workout-Token", "ext-token")
	
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_SyncWorkoutSessions(t *testing.T) {
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		json.NewEncoder(w).Encode(WorkoutSessionSyncResponse{NextCursor: 1})
	}))
	defer ts.Close()

	router, authToken, _ := newWorkoutTrackingTestRouter(t, ts.URL)
	
	req, _ := http.NewRequest(http.MethodGet, "/api/workout-tracking/sessions/sync?since=0", nil)
	req.Header.Set("Authorization", "Bearer "+authToken)
	req.Header.Set("X-Workout-Token", "ext-token")
	
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_GetWorkoutLiveWSURL(t *testing.T) {
	router, authToken, _ := newWorkoutTrackingTestRouter(t, "http://external.com")
	
	req, _ := http.NewRequest(http.MethodGet, "/api/workout-tracking/live-url?exercise=squat", nil)
	req.Header.Set("Authorization", "Bearer "+authToken)
	
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
	require.Contains(t, w.Body.String(), "ws://external.com")
}
