package tests

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/pepes0cool/simplicity/api"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestWorkoutLifecycle(t *testing.T) {
	// 1. Create Trainer and User
	trainerToken, trainer := createTestUser(t, "trainer_workout@example.com", db.UserRoleTRAINER)
	userToken, user := createTestUser(t, "user_workout@example.com", db.UserRoleUSER)

	// 2. Seed an exercise
	exerciseID := "bench_press"
	_, err := testDB.Exec(`INSERT INTO exercises (id, name, force, level, mechanic, equipment, category) 
		VALUES ($1, $2, 'push', 'BEGINNER', 'compound', 'barbell', 'strength')`,
		exerciseID, "Bench Press")
	require.NoError(t, err)

	// 3. Trainer creates a workout
	type exerciseInput struct {
		ExerciseID  string `json:"exercise_id" binding:"required"`
		OrderNo     int32  `json:"order_no" binding:"required,min=1"`
		Sets        int32  `json:"sets" binding:"required,min=1"`
		Reps        int32  `json:"reps" binding:"required,min=1"`
		MinReps     int32  `json:"min_reps" binding:"required,min=1"`
		MaxReps     int32  `json:"max_reps" binding:"required,min=1"`
		RestSeconds int32  `json:"rest_seconds" binding:"required,min=0"`
		Tempo       string `json:"tempo"`
		Unilateral  bool   `json:"unilateral"`
	}

	type createWorkoutRequest struct {
		Title          string          `json:"title" binding:"required"`
		Description    string          `json:"description" binding:"required"`
		Difficulty     string          `json:"difficulty" binding:"required,oneof=BEGINNER INTERMEDIATE ADVANCED"`
		Category       string          `json:"category" binding:"required,oneof=CARDIO STRENGTH YOGA HIIT PILATES MOBILITY"`
		DurationMin    int32           `json:"duration_min" binding:"required,min=1"`
		CaloriesBurned int32           `json:"calories_burned" binding:"required,min=0"`
		Published      bool            `json:"published"`
		Exercises      []exerciseInput `json:"exercises" binding:"required,min=1,dive"`
	}

	createWorkoutReq := createWorkoutRequest{
		Title:          "Chest Day",
		Description:    "Focus on pectorals",
		Difficulty:     "BEGINNER",
		Category:       "STRENGTH",
		DurationMin:    45,
		CaloriesBurned: 300,
		Published:      true,
		Exercises: []exerciseInput{
			{
				ExerciseID:  exerciseID,
				OrderNo:     1,
				Sets:        3,
				Reps:        10,
				MinReps:     8,
				MaxReps:     12,
				RestSeconds: 60,
			},
		},
	}
	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(createWorkoutReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/workout/create", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+trainerToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var workoutRes struct {
		ID int32 `json:"id"`
	}
	err = json.Unmarshal(recorder.Body.Bytes(), &workoutRes)
	require.NoError(t, err)
	workoutID := workoutRes.ID

	// Verify Workout in DB
	dbWorkout, err := testStore.GetWorkoutDetail(context.Background(), db.GetWorkoutDetailParams{
		WorkoutID: workoutID,
		UserID:    sql.NullInt32{Int32: trainer.ID, Valid: true},
	})
	require.NoError(t, err)
	require.Equal(t, createWorkoutReq.Title, dbWorkout.Title)

	// 4. User starts a session
	startSessionReq := struct {
		WorkoutID int32 `json:"workout_id"`
	}{WorkoutID: workoutID}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(startSessionReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/session/start", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var sessionRes struct {
		Session struct {
			ID int32 `json:"id"`
		} `json:"session"`
	}
	err = json.Unmarshal(recorder.Body.Bytes(), &sessionRes)
	require.NoError(t, err)
	sessionID := sessionRes.Session.ID

	// Verify Session in DB
	dbSession, err := testStore.GetActiveSession(context.Background(), user.ID)
	require.NoError(t, err)
	require.Equal(t, workoutID, dbSession.WorkoutID.Int32)

	// 5. User logs a set
	logSetReq := struct {
		SessionID        int32   `json:"session_id"`
		WeightKg         float64 `json:"weight_kg"`
		RepsCompleted    int32   `json:"reps_completed"`
		TimeTakenSeconds int32   `json:"time_taken_seconds"`
	}{
		SessionID:        sessionID,
		WeightKg:         60,
		RepsCompleted:    10,
		TimeTakenSeconds: 30,
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(logSetReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/workout/logs", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify Log in DB (assuming there's a way to get logs for a session)
	// For simplicity, we check if the request was successful and session exists.
	// We can add more specific DB checks if GetWorkoutLogs exist.

	// 6. User gets active session
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/session/me", nil)
	req.Header.Set("Authorization", "Bearer "+userToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)
}

func TestTrainerClientWorkoutLifecycle(t *testing.T) {
	// 1. Create Trainer and Client
	trainerToken, trainer := createTestUser(t, "trainer_client@example.com", db.UserRoleTRAINER)
	clientToken, client := createTestUser(t, "client_trainer@example.com", db.UserRoleUSER)

	// 2. Establish connection
	_, err := testStore.CreateConnectionRequest(context.Background(), db.CreateConnectionRequestParams{
		RequesterID:    trainer.ID,
		TargetID:       client.ID,
		ConnectionType: db.ConnectionTypeTRAINERCLIENT,
	})
	require.NoError(t, err)

	_, err = testStore.UpdateConnectionStatus(context.Background(), db.UpdateConnectionStatusParams{
		User1:  trainer.ID,
		User2:  client.ID,
		Status: db.ConnectionStatusACTIVE,
	})
	require.NoError(t, err)

	// 3. Trainer creates workout for client
	exerciseID := "squat"
	_, err = testDB.Exec(`INSERT INTO exercises (id, name, force, level, mechanic, equipment, category) 
		VALUES ($1, $2, 'push', 'BEGINNER', 'compound', 'barbell', 'strength')`,
		exerciseID, "Squat")
	require.NoError(t, err)

	createWorkoutReq := api.CreateWorkoutRequest{
		Title:          "Leg Day for Client",
		Description:    "Focus on quads",
		Difficulty:     "BEGINNER",
		Category:       "STRENGTH",
		DurationMin:    60,
		CaloriesBurned: 400,
		CreatedFor:     &client.ID,
		Exercises: []api.ExerciseInput{
			{
				ExerciseID:  exerciseID,
				OrderNo:     1,
				Sets:        3,
				Reps:        12,
				MinReps:     10,
				MaxReps:     15,
				RestSeconds: 90,
			},
		},
	}
	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(createWorkoutReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/workout/create", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+trainerToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var workoutRes api.WorkoutResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &workoutRes)
	require.NoError(t, err)
	workoutID := workoutRes.ID

	// 4. Client lists their workouts (should see the one created for them)
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/workout?page_id=1&page_size=10&is_published=false", nil)
	req.Header.Set("Authorization", "Bearer "+clientToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var listRes []api.WorkoutResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &listRes)
	require.NoError(t, err)
	found := false
	for _, w := range listRes {
		if w.ID == workoutID {
			found = true
			break
		}
	}
	require.True(t, found, "Workout created for client not found in their feed")

	// 5. Trainer updates workout image
	updateImageReq := api.UpdateWorkoutImageRequest{
		ImageURL: "https://example.com/new_image.png",
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(updateImageReq)
	req, _ = http.NewRequest(http.MethodPut, fmt.Sprintf("/api/workout/%d/image", workoutID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+trainerToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// 6. Client tries to update workout image (should fail)
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(updateImageReq)
	req, _ = http.NewRequest(http.MethodPut, fmt.Sprintf("/api/workout/%d/image", workoutID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+clientToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusForbidden, recorder.Code)
}
