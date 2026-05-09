package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/sqlc-dev/pqtype"
	"github.com/stretchr/testify/require"
)

type mockWorkoutStore struct {
	db.Store
	createWorkoutTxFn         func(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error)
	getWorkoutDetailFn        func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error)
	listPublicWorkoutsFn      func(ctx context.Context, arg db.ListPublicWorkoutsParams) ([]db.ListPublicWorkoutsRow, error)
	listMyWorkoutsFn          func(ctx context.Context, arg db.ListMyWorkoutsParams) ([]db.ListMyWorkoutsRow, error)
	checkActiveConnectionFn   func(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error)
	startWorkoutSessionTxFn   func(ctx context.Context, arg db.StartSessionParams) (db.StartSessionResult, error)
	getActiveSessionFn        func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error)
	getNextSessionStepFn      func(ctx context.Context, sessionID int32) (db.GetNextSessionStepRow, error)
	logWorkoutSetFn           func(ctx context.Context, arg db.LogWorkoutSetParams) (db.WorkoutExerciseSessionSet, error)
	completeWorkoutSessionFn  func(ctx context.Context, arg db.CompleteWorkoutSessionParams) (db.WorkoutSession, error)
	countWorkoutExercisesFn   func(ctx context.Context, workoutID int32) (int32, error)
	deleteWorkoutExerciseFn   func(ctx context.Context, arg db.DeleteWorkoutExerciseParams) (db.DeleteWorkoutExerciseRow, error)
	updateWorkoutImageFn      func(ctx context.Context, arg db.UpdateWorkoutImageParams) (db.UpdateWorkoutImageRow, error)
	getSessionSummaryFn       func(ctx context.Context, arg db.GetSessionSummaryParams) (db.GetSessionSummaryRow, error)
	getWorkoutHistoryFn       func(ctx context.Context, userID int32) ([]db.GetWorkoutHistoryRow, error)
	getWorkoutHistoryDetailFn func(ctx context.Context, arg db.GetWorkoutHistoryDetailParams) (db.GetWorkoutHistoryDetailRow, error)
}

func (m *mockWorkoutStore) CreateWorkoutTx(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error) {
	return m.createWorkoutTxFn(ctx, arg)
}
func (m *mockWorkoutStore) GetWorkoutDetail(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
	return m.getWorkoutDetailFn(ctx, arg)
}
func (m *mockWorkoutStore) ListPublicWorkouts(ctx context.Context, arg db.ListPublicWorkoutsParams) ([]db.ListPublicWorkoutsRow, error) {
	return m.listPublicWorkoutsFn(ctx, arg)
}
func (m *mockWorkoutStore) ListMyWorkouts(ctx context.Context, arg db.ListMyWorkoutsParams) ([]db.ListMyWorkoutsRow, error) {
	return m.listMyWorkoutsFn(ctx, arg)
}
func (m *mockWorkoutStore) CheckActiveConnection(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error) {
	return m.checkActiveConnectionFn(ctx, arg)
}
func (m *mockWorkoutStore) StartWorkoutSessionTx(ctx context.Context, arg db.StartSessionParams) (db.StartSessionResult, error) {
	return m.startWorkoutSessionTxFn(ctx, arg)
}
func (m *mockWorkoutStore) GetActiveSession(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
	return m.getActiveSessionFn(ctx, userID)
}
func (m *mockWorkoutStore) GetNextSessionStep(ctx context.Context, sessionID int32) (db.GetNextSessionStepRow, error) {
	return m.getNextSessionStepFn(ctx, sessionID)
}
func (m *mockWorkoutStore) LogWorkoutSet(ctx context.Context, arg db.LogWorkoutSetParams) (db.WorkoutExerciseSessionSet, error) {
	return m.logWorkoutSetFn(ctx, arg)
}
func (m *mockWorkoutStore) CompleteWorkoutSession(ctx context.Context, arg db.CompleteWorkoutSessionParams) (db.WorkoutSession, error) {
	return m.completeWorkoutSessionFn(ctx, arg)
}
func (m *mockWorkoutStore) CountWorkoutExercises(ctx context.Context, workoutID int32) (int32, error) {
	return m.countWorkoutExercisesFn(ctx, workoutID)
}
func (m *mockWorkoutStore) DeleteWorkoutExercise(ctx context.Context, arg db.DeleteWorkoutExerciseParams) (db.DeleteWorkoutExerciseRow, error) {
	return m.deleteWorkoutExerciseFn(ctx, arg)
}
func (m *mockWorkoutStore) UpdateWorkoutImage(ctx context.Context, arg db.UpdateWorkoutImageParams) (db.UpdateWorkoutImageRow, error) {
	return m.updateWorkoutImageFn(ctx, arg)
}
func (m *mockWorkoutStore) GetSessionSummary(ctx context.Context, arg db.GetSessionSummaryParams) (db.GetSessionSummaryRow, error) {
	return m.getSessionSummaryFn(ctx, arg)
}
func (m *mockWorkoutStore) GetWorkoutHistory(ctx context.Context, userID int32) ([]db.GetWorkoutHistoryRow, error) {
	return m.getWorkoutHistoryFn(ctx, userID)
}
func (m *mockWorkoutStore) GetWorkoutHistoryDetail(ctx context.Context, arg db.GetWorkoutHistoryDetailParams) (db.GetWorkoutHistoryDetailRow, error) {
	return m.getWorkoutHistoryDetailFn(ctx, arg)
}

func newWorkoutTestRouter(t *testing.T, store db.Store, user db.User) (*gin.Engine, string, db.User) {
	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	if redisTestClient != nil {
		err = redisTestClient.FlushDB(context.Background()).Err()
		require.NoError(t, err)
	}

	server := &Server{
		store:      store,
		tokenMaker: maker,
		Cloud: &CloudOps{
			redis: redisTestClient, // Using Testcontainer redis
		},
	}

	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.POST("/api/workout/create", server.createWorkout)
	authGroup.GET("/api/workout", server.listWorkouts)
	authGroup.GET("/api/workout/:id", server.getWorkoutDetail)
	authGroup.POST("/api/workout/:id/image", server.UpdateWorkoutImage)
	authGroup.DELETE("/api/workout/:id/exercises/:exercise_id", server.DeleteWorkoutExercise)
	authGroup.POST("/api/session/start", server.StartWorkoutSession)
	authGroup.GET("/api/session/me", server.GetActiveSession)
	authGroup.POST("/api/workout/logs", server.LogWorkoutSet)
	authGroup.GET("/api/sessions/:id/summary", server.GetSessionSummary)
	authGroup.POST("/api/sessions/:id/finish", server.FinishWorkoutSession)
	authGroup.GET("/api/workout/history", server.GetWorkoutHistory)
	authGroup.GET("/api/workout/history/:id", server.GetWorkoutHistoryDetail)

	payload := token.NewUserPayload(user)
	authToken, err := maker.CreateToken(payload, time.Minute)
	require.NoError(t, err)

	return router, authToken, user
}

func defaultTrainer() db.User {
	return db.User{
		ID:        1,
		Email:     "trainer@example.com",
		FirstName: "John",
		LastName:  "Doe",
		Role:      db.UserRoleTRAINER,
	}
}

func TestCreateWorkout(t *testing.T) {
	testCases := []struct {
		name          string
		user          db.User
		body          gin.H
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			user: defaultTrainer(),
			body: gin.H{
				"title":           "Strength PUSH",
				"description":     "Push day workout",
				"difficulty":      "INTERMEDIATE",
				"category":        "STRENGTH",
				"duration_min":    45,
				"calories_burned": 300,
				"published":       true,
				"exercises": []gin.H{
					{
						"exercise_id":  "bench_press",
						"order_no":     1,
						"sets":         3,
						"reps":         10,
						"min_reps":     8,
						"max_reps":     12,
						"rest_seconds": 90,
					},
				},
			},
			setupMock: func(m *mockWorkoutStore) {
				m.createWorkoutTxFn = func(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error) {
					return db.Workout{
						ID:             1,
						Title:          arg.Title,
						Description:    arg.Description,
						Difficulty:     db.DifficultyLevel(arg.Difficulty),
						Category:       db.WorkoutCategory(arg.Category),
						DurationMin:    arg.DurationMin,
						CaloriesBurned: arg.CaloriesBurned,
						CreatedBy:      arg.CreatedBy,
						Published:      arg.Published,
						ImageUrl:       arg.ImageUrl,
						CreatedAt:      sql.NullTime{Time: time.Now(), Valid: true},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
		{
			name: "InvalidDifficulty",
			user: defaultTrainer(),
			body: gin.H{
				"title":           "Bad Difficulty",
				"description":     "desc",
				"difficulty":      "GODLIKE",
				"category":        "STRENGTH",
				"duration_min":    30,
				"calories_burned": 200,
				"exercises": []gin.H{
					{"exercise_id": "e1", "order_no": 1, "sets": 1, "reps": 1, "min_reps": 1, "max_reps": 1, "rest_seconds": 60},
				},
			},
			setupMock: func(m *mockWorkoutStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "MinRepsGreaterMaxReps",
			user: defaultTrainer(),
			body: gin.H{
				"title":           "Bad Reps",
				"description":     "desc",
				"difficulty":      "BEGINNER",
				"category":        "STRENGTH",
				"duration_min":    30,
				"calories_burned": 200,
				"exercises": []gin.H{
					{"exercise_id": "e1", "order_no": 1, "sets": 3, "reps": 10, "min_reps": 15, "max_reps": 10, "rest_seconds": 60},
				},
			},
			setupMock: func(m *mockWorkoutStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "CreatedForNotTrainer",
			user: db.User{ID: 1, Role: db.UserRoleUSER},
			body: gin.H{
				"title":           "Title",
				"description":     "Desc",
				"difficulty":      "BEGINNER",
				"category":        "STRENGTH",
				"duration_min":    30,
				"calories_burned": 200,
				"created_for":     2,
				"exercises": []gin.H{
					{"exercise_id": "e1", "order_no": 1, "sets": 1, "reps": 1, "min_reps": 1, "max_reps": 1, "rest_seconds": 60},
				},
			},
			setupMock: func(m *mockWorkoutStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "CreatedForSelf",
			user: defaultTrainer(),
			body: gin.H{
				"title":           "Title",
				"description":     "Desc",
				"difficulty":      "BEGINNER",
				"category":        "STRENGTH",
				"duration_min":    30,
				"calories_burned": 200,
				"created_for":     1,
				"exercises": []gin.H{
					{"exercise_id": "e1", "order_no": 1, "sets": 1, "reps": 1, "min_reps": 1, "max_reps": 1, "rest_seconds": 60},
				},
			},
			setupMock: func(m *mockWorkoutStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "NoConnection",
			user: defaultTrainer(),
			body: gin.H{
				"title":           "Title",
				"description":     "Desc",
				"difficulty":      "BEGINNER",
				"category":        "STRENGTH",
				"duration_min":    30,
				"calories_burned": 200,
				"created_for":     2,
				"exercises": []gin.H{
					{"exercise_id": "e1", "order_no": 1, "sets": 1, "reps": 1, "min_reps": 1, "max_reps": 1, "rest_seconds": 60},
				},
			},
			setupMock: func(m *mockWorkoutStore) {
				m.checkActiveConnectionFn = func(ctx context.Context, arg db.CheckActiveConnectionParams) (bool, error) {
					return false, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "OnlyTrainersCanPublish",
			user: db.User{ID: 1, Role: db.UserRoleUSER},
			body: gin.H{
				"title":           "Title",
				"description":     "Desc",
				"difficulty":      "BEGINNER",
				"category":        "STRENGTH",
				"duration_min":    30,
				"calories_burned": 200,
				"published":       true,
				"exercises": []gin.H{
					{"exercise_id": "e1", "order_no": 1, "sets": 1, "reps": 1, "min_reps": 1, "max_reps": 1, "rest_seconds": 60},
				},
			},
			setupMock: func(m *mockWorkoutStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "InternalErrorOnCreate",
			user: defaultTrainer(),
			body: gin.H{
				"title":           "Title",
				"description":     "Desc",
				"difficulty":      "BEGINNER",
				"category":        "STRENGTH",
				"duration_min":    30,
				"calories_burned": 200,
				"exercises": []gin.H{
					{"exercise_id": "e1", "order_no": 1, "sets": 1, "reps": 1, "min_reps": 1, "max_reps": 1, "rest_seconds": 60},
				},
			},
			setupMock: func(m *mockWorkoutStore) {
				m.createWorkoutTxFn = func(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error) {
					return db.Workout{}, sql.ErrConnDone
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, tc.user)
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tc.body)
			req, _ := http.NewRequest(http.MethodPost, "/api/workout/create", bytes.NewReader(data))
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestListWorkouts(t *testing.T) {
	testCases := []struct {
		name          string
		query         string
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:  "ListPublic",
			query: "?page_id=1&page_size=10&is_published=true",
			setupMock: func(m *mockWorkoutStore) {
				m.listPublicWorkoutsFn = func(ctx context.Context, arg db.ListPublicWorkoutsParams) ([]db.ListPublicWorkoutsRow, error) {
					return []db.ListPublicWorkoutsRow{
						{ID: 1, Title: "Public Workout", Published: true},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp []WorkoutResponse
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
				require.Len(t, resp, 1)
				require.Equal(t, "Public Workout", resp[0].Title)
			},
		},
		{
			name:  "ListPrivate",
			query: "?page_id=1&page_size=10&is_published=false",
			setupMock: func(m *mockWorkoutStore) {
				m.listMyWorkoutsFn = func(ctx context.Context, arg db.ListMyWorkoutsParams) ([]db.ListMyWorkoutsRow, error) {
					return []db.ListMyWorkoutsRow{
						{ID: 2, Title: "My Workout", Published: false},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp []WorkoutResponse
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
				require.Len(t, resp, 1)
				require.Equal(t, "My Workout", resp[0].Title)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, "/api/workout"+tc.query, nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestGetWorkoutDetail(t *testing.T) {
	testCases := []struct {
		name          string
		id            int32
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			id:   1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{
						ID:        1,
						Title:     "Detail View",
						CreatedAt: sql.NullTime{Time: time.Now(), Valid: true},
						Exercises: pqtype.NullRawMessage{RawMessage: []byte(`[]`), Valid: true},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp WorkoutDetailResponse
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
				require.Equal(t, "Detail View", resp.Title)
			},
		},
		{
			name: "NotFound",
			id:   999,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, fmt.Sprintf("/api/workout/%d", tc.id), nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestWorkoutSessionLifecycle(t *testing.T) {
	t.Run("StartNewSession", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.getActiveSessionFn = func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
			return db.GetActiveSessionRow{}, sql.ErrNoRows
		}
		store.startWorkoutSessionTxFn = func(ctx context.Context, arg db.StartSessionParams) (db.StartSessionResult, error) {
			return db.StartSessionResult{
				Session: db.WorkoutSession{ID: 123},
			}, nil
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		body, _ := json.Marshal(gin.H{"workout_id": 1})
		req, _ := http.NewRequest(http.MethodPost, "/api/session/start", bytes.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusCreated, recorder.Code)
	})

	t.Run("StartSessionWorkoutNotFound", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.getActiveSessionFn = func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
			return db.GetActiveSessionRow{}, sql.ErrNoRows
		}
		store.startWorkoutSessionTxFn = func(ctx context.Context, arg db.StartSessionParams) (db.StartSessionResult, error) {
			return db.StartSessionResult{}, sql.ErrNoRows
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		body, _ := json.Marshal(gin.H{"workout_id": 999})
		req, _ := http.NewRequest(http.MethodPost, "/api/session/start", bytes.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusNotFound, recorder.Code)
	})

	t.Run("AlreadyActiveSession", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.getActiveSessionFn = func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
			return db.GetActiveSessionRow{SessionID: 123}, nil
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		body, _ := json.Marshal(gin.H{"workout_id": 1})
		req, _ := http.NewRequest(http.MethodPost, "/api/session/start", bytes.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusConflict, recorder.Code)
	})

	t.Run("GetActiveSession_Found", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.getActiveSessionFn = func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
			return db.GetActiveSessionRow{SessionID: 100, WorkoutID: sql.NullInt32{Int32: 1, Valid: true}}, nil
		}
		store.getNextSessionStepFn = func(ctx context.Context, sessionID int32) (db.GetNextSessionStepRow, error) {
			return db.GetNextSessionStepRow{BlueprintID: 50}, nil
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		req, _ := http.NewRequest(http.MethodGet, "/api/session/me", nil)
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusOK, recorder.Code)
		require.Contains(t, recorder.Body.String(), `"has_active_session":true`)
	})

	t.Run("GetActiveSession_NoRows", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.getActiveSessionFn = func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
			return db.GetActiveSessionRow{}, sql.ErrNoRows
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		req, _ := http.NewRequest(http.MethodGet, "/api/session/me", nil)
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusOK, recorder.Code)
		require.Contains(t, recorder.Body.String(), `"has_active_session":false`)
	})

	t.Run("GetActiveSession_FinishedAutomatically", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.getActiveSessionFn = func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
			return db.GetActiveSessionRow{SessionID: 100}, nil
		}
		store.getNextSessionStepFn = func(ctx context.Context, sessionID int32) (db.GetNextSessionStepRow, error) {
			return db.GetNextSessionStepRow{}, sql.ErrNoRows
		}
		store.completeWorkoutSessionFn = func(ctx context.Context, arg db.CompleteWorkoutSessionParams) (db.WorkoutSession, error) {
			return db.WorkoutSession{ID: 100}, nil
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		req, _ := http.NewRequest(http.MethodGet, "/api/session/me", nil)
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusOK, recorder.Code)
		require.Contains(t, recorder.Body.String(), `"is_finished":true`)
	})

	t.Run("LogSet_Finished", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.getNextSessionStepFn = func(ctx context.Context, sessionID int32) (db.GetNextSessionStepRow, error) {
			return db.GetNextSessionStepRow{}, sql.ErrNoRows
		}
		store.completeWorkoutSessionFn = func(ctx context.Context, arg db.CompleteWorkoutSessionParams) (db.WorkoutSession, error) {
			return db.WorkoutSession{ID: 100}, nil
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		body, _ := json.Marshal(gin.H{"session_id": 100, "reps_completed": 10, "time_taken_seconds": 30})
		req, _ := http.NewRequest(http.MethodPost, "/api/workout/logs", bytes.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusOK, recorder.Code)
		require.Contains(t, recorder.Body.String(), `"is_finished":true`)
	})

	t.Run("GetSessionSummary_StillInProgress", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.getSessionSummaryFn = func(ctx context.Context, arg db.GetSessionSummaryParams) (db.GetSessionSummaryRow, error) {
			return db.GetSessionSummaryRow{
				SessionID: 1,
				EndTime:   sql.NullTime{Valid: false}, // Still in progress
			}, nil
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		req, _ := http.NewRequest(http.MethodGet, "/api/sessions/1/summary", nil)
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusBadRequest, recorder.Code)
		require.Contains(t, recorder.Body.String(), "still in progress")
	})

	t.Run("FinishSession_NotFound", func(t *testing.T) {
		store := &mockWorkoutStore{}
		store.completeWorkoutSessionFn = func(ctx context.Context, arg db.CompleteWorkoutSessionParams) (db.WorkoutSession, error) {
			return db.WorkoutSession{}, sql.ErrNoRows
		}

		router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
		recorder := httptest.NewRecorder()

		req, _ := http.NewRequest(http.MethodPost, "/api/sessions/1/finish", nil)
		req.Header.Set("Authorization", "Bearer "+authToken)

		router.ServeHTTP(recorder, req)
		require.Equal(t, http.StatusBadRequest, recorder.Code)
	})
}

func TestServer_createWorkout(t *testing.T) {
	store := &mockWorkoutStore{}
	store.createWorkoutTxFn = func(ctx context.Context, arg db.CreateWorkoutRequest) (db.Workout, error) {
		return db.Workout{ID: 1}, nil
	}
	router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())

	body := gin.H{
		"title": "Test", "description": "Desc", "difficulty": "BEGINNER", "category": "STRENGTH",
		"duration_min": 30, "calories_burned": 100, "exercises": []gin.H{
			{"exercise_id": "e1", "order_no": 1, "sets": 1, "reps": 1, "min_reps": 1, "max_reps": 1, "rest_seconds": 60},
		},
	}
	data, _ := json.Marshal(body)
	req, _ := http.NewRequest(http.MethodPost, "/api/workout/create", bytes.NewReader(data))
	req.Header.Set("Authorization", "Bearer "+authToken)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusCreated, w.Code, w.Body.String())
}

func TestServer_UpdateWorkoutImage(t *testing.T) {
	testCases := []struct {
		name          string
		id            int32
		body          gin.H
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			id:   1,
			body: gin.H{"image_url": "http://example.com/image.jpg"},
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{ID: 1, CreatedBy: 1}, nil
				}
				m.updateWorkoutImageFn = func(ctx context.Context, arg db.UpdateWorkoutImageParams) (db.UpdateWorkoutImageRow, error) {
					return db.UpdateWorkoutImageRow{ID: 1, ImageUrl: arg.ImageUrl}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "NotFound",
			id:   1,
			body: gin.H{"image_url": "http://example.com/image.jpg"},
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "Forbidden",
			id:   1,
			body: gin.H{"image_url": "http://example.com/image.jpg"},
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{ID: 1, CreatedBy: 2}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name:      "InvalidURL",
			id:        1,
			body:      gin.H{"image_url": "invalid-url"},
			setupMock: func(m *mockWorkoutStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
			recorder := httptest.NewRecorder()

			data, _ := json.Marshal(tc.body)
			req, _ := http.NewRequest(http.MethodPost, fmt.Sprintf("/api/workout/%d/image", tc.id), bytes.NewReader(data))
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestServer_DeleteWorkoutExercise(t *testing.T) {
	testCases := []struct {
		name          string
		workoutID     int32
		exerciseID    int32
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:       "Success",
			workoutID:  1,
			exerciseID: 1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{ID: 1, CreatedBy: 1}, nil
				}
				m.countWorkoutExercisesFn = func(ctx context.Context, workoutID int32) (int32, error) {
					return 2, nil
				}
				m.deleteWorkoutExerciseFn = func(ctx context.Context, arg db.DeleteWorkoutExerciseParams) (db.DeleteWorkoutExerciseRow, error) {
					return db.DeleteWorkoutExerciseRow{ID: 1, WorkoutID: 1}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:       "OnlyOneExerciseLeft",
			workoutID:  1,
			exerciseID: 1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{ID: 1, CreatedBy: 1}, nil
				}
				m.countWorkoutExercisesFn = func(ctx context.Context, workoutID int32) (int32, error) {
					return 1, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name:       "Forbidden",
			workoutID:  1,
			exerciseID: 1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{ID: 1, CreatedBy: 2}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/workout/%d/exercises/%d", tc.workoutID, tc.exerciseID), nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestServer_listWorkouts(t *testing.T) {
	testCases := []struct {
		name          string
		user          db.User
		query         string
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:  "PublicFeed",
			user:  defaultTrainer(),
			query: "?page_id=1&page_size=10&is_published=true",
			setupMock: func(m *mockWorkoutStore) {
				m.listPublicWorkoutsFn = func(ctx context.Context, arg db.ListPublicWorkoutsParams) ([]db.ListPublicWorkoutsRow, error) {
					return []db.ListPublicWorkoutsRow{{ID: 1, Title: "Public"}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:  "PrivateFeedSelf",
			user:  defaultTrainer(),
			query: "?page_id=1&page_size=10&is_published=false",
			setupMock: func(m *mockWorkoutStore) {
				m.listMyWorkoutsFn = func(ctx context.Context, arg db.ListMyWorkoutsParams) ([]db.ListMyWorkoutsRow, error) {
					return []db.ListMyWorkoutsRow{{ID: 1, Title: "My Workout"}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:  "TrainerViewingClientWorkouts",
			user:  defaultTrainer(),
			query: "?page_id=1&page_size=10&is_published=false&created_for=2",
			setupMock: func(m *mockWorkoutStore) {
				m.listMyWorkoutsFn = func(ctx context.Context, arg db.ListMyWorkoutsParams) ([]db.ListMyWorkoutsRow, error) {
					return []db.ListMyWorkoutsRow{{ID: 1, Title: "Client Workout"}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:      "MemberViewingClientWorkoutsForbidden",
			user:      db.User{ID: 1, Role: db.UserRoleUSER},
			query:     "?page_id=1&page_size=10&is_published=false&created_for=2",
			setupMock: func(m *mockWorkoutStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, tc.user)
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, "/api/workout"+tc.query, nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestServer_getWorkoutDetail(t *testing.T) {
	testCases := []struct {
		name          string
		id            int32
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			id:   1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{
						ID:        1,
						Title:     "Test",
						CreatedAt: sql.NullTime{Time: time.Now(), Valid: true},
						Exercises: pqtype.NullRawMessage{RawMessage: []byte(`[{"exercise_id": "e1", "name": "Ex 1"}]`), Valid: true},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "InvalidExercisesJSON",
			id:   1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{
						ID:        1,
						Title:     "Test",
						CreatedAt: sql.NullTime{Time: time.Now(), Valid: true},
						Exercises: pqtype.NullRawMessage{RawMessage: []byte(`invalid-json`), Valid: true},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "InternalError",
			id:   1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutDetailFn = func(ctx context.Context, arg db.GetWorkoutDetailParams) (db.GetWorkoutDetailRow, error) {
					return db.GetWorkoutDetailRow{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, fmt.Sprintf("/api/workout/%d", tc.id), nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestServer_StartWorkoutSession(t *testing.T) {
	store := &mockWorkoutStore{}
	store.getActiveSessionFn = func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
		return db.GetActiveSessionRow{}, sql.ErrNoRows
	}
	store.startWorkoutSessionTxFn = func(ctx context.Context, arg db.StartSessionParams) (db.StartSessionResult, error) {
		return db.StartSessionResult{Session: db.WorkoutSession{ID: 1}}, nil
	}
	router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())

	body := gin.H{"workout_id": 1}
	data, _ := json.Marshal(body)
	req, _ := http.NewRequest(http.MethodPost, "/api/session/start", bytes.NewReader(data))
	req.Header.Set("Authorization", "Bearer "+authToken)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusCreated, w.Code)
}

func TestServer_GetActiveSession(t *testing.T) {
	store := &mockWorkoutStore{}
	store.getActiveSessionFn = func(ctx context.Context, userID int32) (db.GetActiveSessionRow, error) {
		return db.GetActiveSessionRow{SessionID: 1, WorkoutID: sql.NullInt32{Int32: 1, Valid: true}}, nil
	}
	store.getNextSessionStepFn = func(ctx context.Context, sessionID int32) (db.GetNextSessionStepRow, error) {
		return db.GetNextSessionStepRow{BlueprintID: 1}, nil
	}
	router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())

	req, _ := http.NewRequest(http.MethodGet, "/api/session/me", nil)
	req.Header.Set("Authorization", "Bearer "+authToken)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
}

func Test_sessionStepPayload(t *testing.T) {
	nextStep := db.GetNextSessionStepRow{
		BlueprintID:          1,
		ExerciseNameSnapshot: "Push up",
		MinReps:              10,
		MaxReps:              15,
		RestSeconds:          60,
		OrderNo:              1,
		TargetSets:           3,
		CompletedSets:        1,
	}
	got := sessionStepPayload(nextStep)
	require.Equal(t, nextStep.BlueprintID, got["blueprint_id"])
	require.Equal(t, nextStep.ExerciseNameSnapshot, got["exercise_name"])
}

func TestServer_LogWorkoutSet(t *testing.T) {
	store := &mockWorkoutStore{}
	store.getNextSessionStepFn = func(ctx context.Context, sessionID int32) (db.GetNextSessionStepRow, error) {
		return db.GetNextSessionStepRow{BlueprintID: 1}, nil
	}
	store.logWorkoutSetFn = func(ctx context.Context, arg db.LogWorkoutSetParams) (db.WorkoutExerciseSessionSet, error) {
		return db.WorkoutExerciseSessionSet{ID: 1}, nil
	}
	router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())

	body := gin.H{"session_id": 1, "reps_completed": 10, "time_taken_seconds": 30}
	data, _ := json.Marshal(body)
	req, _ := http.NewRequest(http.MethodPost, "/api/workout/logs", bytes.NewReader(data))
	req.Header.Set("Authorization", "Bearer "+authToken)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_GetSessionSummary(t *testing.T) {
	store := &mockWorkoutStore{}
	store.getSessionSummaryFn = func(ctx context.Context, arg db.GetSessionSummaryParams) (db.GetSessionSummaryRow, error) {
		return db.GetSessionSummaryRow{
			SessionID: 1,
			EndTime:   sql.NullTime{Time: time.Now(), Valid: true},
		}, nil
	}
	router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())

	req, _ := http.NewRequest(http.MethodGet, "/api/sessions/1/summary", nil)
	req.Header.Set("Authorization", "Bearer "+authToken)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_FinishWorkoutSession(t *testing.T) {
	store := &mockWorkoutStore{}
	store.completeWorkoutSessionFn = func(ctx context.Context, arg db.CompleteWorkoutSessionParams) (db.WorkoutSession, error) {
		return db.WorkoutSession{ID: 1}, nil
	}
	router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())

	req, _ := http.NewRequest(http.MethodPost, "/api/sessions/1/finish", nil)
	req.Header.Set("Authorization", "Bearer "+authToken)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_GetWorkoutHistory(t *testing.T) {
	testCases := []struct {
		name          string
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutHistoryFn = func(ctx context.Context, userID int32) ([]db.GetWorkoutHistoryRow, error) {
					return []db.GetWorkoutHistoryRow{{ID: 1, Title: "Past"}}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "NotFound",
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutHistoryFn = func(ctx context.Context, userID int32) ([]db.GetWorkoutHistoryRow, error) {
					return nil, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, "/api/workout/history", nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetWorkoutHistoryDetail(t *testing.T) {
	testCases := []struct {
		name          string
		id            int32
		setupMock     func(m *mockWorkoutStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			id:   1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutHistoryDetailFn = func(ctx context.Context, arg db.GetWorkoutHistoryDetailParams) (db.GetWorkoutHistoryDetailRow, error) {
					return db.GetWorkoutHistoryDetailRow{
						ID:                   1,
						WorkoutTitleSnapshot: "Past",
						Exercises:            []byte(`[{"exercise_name_snapshot": "Pushup", "sets": [{"set_number": 1, "weight_kg": 0, "reps_completed": 10}]}]`),
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "NotFound",
			id:   999,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutHistoryDetailFn = func(ctx context.Context, arg db.GetWorkoutHistoryDetailParams) (db.GetWorkoutHistoryDetailRow, error) {
					return db.GetWorkoutHistoryDetailRow{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "InvalidJSON",
			id:   1,
			setupMock: func(m *mockWorkoutStore) {
				m.getWorkoutHistoryDetailFn = func(ctx context.Context, arg db.GetWorkoutHistoryDetailParams) (db.GetWorkoutHistoryDetailRow, error) {
					return db.GetWorkoutHistoryDetailRow{
						ID:                   1,
						WorkoutTitleSnapshot: "Past",
						Exercises:            []byte(`invalid-json`),
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tc := range testCases {
		t.Run(tc.name, func(t *testing.T) {
			store := &mockWorkoutStore{}
			tc.setupMock(store)

			router, authToken, _ := newWorkoutTestRouter(t, store, defaultTrainer())
			recorder := httptest.NewRecorder()

			req, _ := http.NewRequest(http.MethodGet, fmt.Sprintf("/api/workout/history/%d", tc.id), nil)
			req.Header.Set("Authorization", "Bearer "+authToken)

			router.ServeHTTP(recorder, req)
			tc.checkResponse(t, recorder)
		})
	}
}
