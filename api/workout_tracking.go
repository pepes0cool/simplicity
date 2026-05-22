package api

import (
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
)

var supportedWorkoutExercises = map[string]struct{}{
	"squat":      {},
	"pushup":     {},
	"bicep_curl": {},
	"pullup":     {},
}

// GetWorkoutExerciseConfig proxies GET /v1/exercise-config from the Workout-tracking service.
// The client supplies their workout service token via X-Workout-Token header.
//
// @Summary      Get exercise configuration
// @Tags         workout-tracking
// @Produce      json
// @Security     BearerAuth
// @Param        X-Workout-Token  header  string  true  "Workout service bearer token"
// @Success      200  {object}  WorkoutExerciseConfigResponse
// @Failure      400  {object}  map[string]string
// @Failure      502  {object}  map[string]string
// @Router       /api/workout-tracking/exercise-config [get]
func (server *Server) GetWorkoutExerciseConfig(ctx *gin.Context) {
	if server.workoutClient == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "workout tracking service is not configured"})
		return
	}
	token := ctx.GetHeader("X-Workout-Token")
	if token == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "X-Workout-Token header is required"})
		return
	}
	result, err := server.workoutClient.GetExerciseConfig(ctx.Request.Context(), token)
	if err != nil {
		ctx.JSON(http.StatusBadGateway, gin.H{"error": err.Error()})
		return
	}
	ctx.JSON(http.StatusOK, result)
}

// WorkoutServiceLogin logs into the Workout-tracking service and returns an access token.
// The mobile app uses this token in subsequent workout-tracking calls.
//
// @Summary      Login to workout tracking service
// @Tags         workout-tracking
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        body  body  WorkoutLoginRequest  true  "Credentials"
// @Success      200   {object}  WorkoutLoginResponse
// @Failure      400   {object}  map[string]string
// @Failure      502   {object}  map[string]string
// @Router       /api/workout-tracking/login [post]
func (server *Server) WorkoutServiceLogin(ctx *gin.Context) {
	if server.workoutClient == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "workout tracking service is not configured"})
		return
	}
	var req WorkoutLoginRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}
	result, err := server.workoutClient.Login(ctx.Request.Context(), req.Username, req.Password)
	if err != nil {
		ctx.JSON(http.StatusBadGateway, gin.H{"error": err.Error()})
		return
	}
	ctx.JSON(http.StatusOK, result)
}

// UpsertWorkoutSession proxies POST /v1/workout-sessions to the Workout-tracking service.
//
// @Summary      Save or update a workout session
// @Tags         workout-tracking
// @Accept       json
// @Produce      json
// @Security     BearerAuth
// @Param        X-Workout-Token  header  string               true  "Workout service bearer token"
// @Param        body             body    WorkoutSessionPayload true  "Session data"
// @Success      200  {object}  WorkoutSessionUpsertResponse
// @Failure      400  {object}  map[string]string
// @Failure      502  {object}  map[string]string
// @Router       /api/workout-tracking/sessions [post]
func (server *Server) UpsertWorkoutSession(ctx *gin.Context) {
	if server.workoutClient == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "workout tracking service is not configured"})
		return
	}
	token := ctx.GetHeader("X-Workout-Token")
	if token == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "X-Workout-Token header is required"})
		return
	}
	var payload WorkoutSessionPayload
	if err := ctx.ShouldBindJSON(&payload); err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}
	result, err := server.workoutClient.UpsertWorkoutSession(ctx.Request.Context(), token, payload)
	if err != nil {
		ctx.JSON(http.StatusBadGateway, gin.H{"error": err.Error()})
		return
	}
	ctx.JSON(http.StatusOK, result)
}

// SyncWorkoutSessions proxies GET /v1/workout-sessions/sync to the Workout-tracking service.
//
// @Summary      Sync workout sessions since a cursor
// @Tags         workout-tracking
// @Produce      json
// @Security     BearerAuth
// @Param        X-Workout-Token  header  string  true   "Workout service bearer token"
// @Param        since            query   int     false  "Cursor to sync from (default 0)"
// @Success      200  {object}  WorkoutSessionSyncResponse
// @Failure      400  {object}  map[string]string
// @Failure      502  {object}  map[string]string
// @Router       /api/workout-tracking/sessions/sync [get]
func (server *Server) SyncWorkoutSessions(ctx *gin.Context) {
	if server.workoutClient == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "workout tracking service is not configured"})
		return
	}
	token := ctx.GetHeader("X-Workout-Token")
	if token == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "X-Workout-Token header is required"})
		return
	}
	since := 0
	if s := ctx.Query("since"); s != "" {
		v, err := strconv.Atoi(s)
		if err != nil || v < 0 {
			ctx.JSON(http.StatusBadRequest, gin.H{"error": "since must be a non-negative integer"})
			return
		}
		since = v
	}
	result, err := server.workoutClient.SyncWorkoutSessions(ctx.Request.Context(), token, since)
	if err != nil {
		ctx.JSON(http.StatusBadGateway, gin.H{"error": err.Error()})
		return
	}
	ctx.JSON(http.StatusOK, result)
}

// GetWorkoutLiveWSURL returns the WebSocket URL for live workout tracking.
// The mobile app connects directly to this URL for real-time pose analysis.
//
// @Summary      Get live workout WebSocket URL
// @Tags         workout-tracking
// @Produce      json
// @Security     BearerAuth
// @Param        exercise  query  string  true  "Exercise type: squat, pushup, bicep_curl, pullup"
// @Success      200  {object}  map[string]string
// @Failure      503  {object}  map[string]string
// @Router       /api/workout-tracking/live-url [get]
func (server *Server) GetWorkoutLiveWSURL(ctx *gin.Context) {
	if server.workoutClient == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "workout tracking service is not configured"})
		return
	}
	exercise := ctx.DefaultQuery("exercise", "pushup")
	if _, ok := supportedWorkoutExercises[exercise]; !ok {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "unsupported exercise for live workout tracking"})
		return
	}
	wsURL := server.workoutClient.LiveWebSocketURL(exercise)
	ctx.JSON(http.StatusOK, gin.H{"ws_url": wsURL})
}
