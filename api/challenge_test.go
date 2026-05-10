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
	"github.com/lib/pq"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

type mockChallengeStore struct {
	db.Store
	listActiveChallengesFn      func(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error)
	countActiveChallengesFn     func(ctx context.Context, nowTs time.Time) (int64, error)
	countParticipantsFn         func(ctx context.Context, challengeID int32) (int64, error)
	getParticipantFn            func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error)
	getChallengeByIDFn          func(ctx context.Context, id int32) (db.Challenge, error)
	createParticipantFn         func(ctx context.Context, arg db.CreateParticipantParams) (db.ChallengeParticipant, error)
	upsertDailyCheckinFn        func(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error)
	countUserCheckinsFn         func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error)
	sumUserCheckinValueFn       func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error)
	listUserCheckinsFn          func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error)
	countLeaderboardEntriesFn   func(ctx context.Context, challengeID int32) (int64, error)
	leaderboardByCheckinsFn     func(ctx context.Context, arg db.LeaderboardByCheckinsParams) ([]db.LeaderboardByCheckinsRow, error)
	createChallengeFn           func(ctx context.Context, arg db.CreateChallengeParams) (db.Challenge, error)
	createNotificationFn        func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error)
	createChallengeBossFn       func(ctx context.Context, arg db.CreateChallengeBossParams) error
	createChallengeSoundtrackFn func(ctx context.Context, arg db.CreateChallengeSoundtrackParams) error
}

func (m *mockChallengeStore) ListActiveChallenges(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error) {
	return m.listActiveChallengesFn(ctx, arg)
}
func (m *mockChallengeStore) CountActiveChallenges(ctx context.Context, nowTs time.Time) (int64, error) {
	return m.countActiveChallengesFn(ctx, nowTs)
}
func (m *mockChallengeStore) CountParticipants(ctx context.Context, challengeID int32) (int64, error) {
	return m.countParticipantsFn(ctx, challengeID)
}
func (m *mockChallengeStore) GetParticipant(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
	return m.getParticipantFn(ctx, arg)
}
func (m *mockChallengeStore) GetChallengeByID(ctx context.Context, id int32) (db.Challenge, error) {
	return m.getChallengeByIDFn(ctx, id)
}
func (m *mockChallengeStore) CreateParticipant(ctx context.Context, arg db.CreateParticipantParams) (db.ChallengeParticipant, error) {
	return m.createParticipantFn(ctx, arg)
}
func (m *mockChallengeStore) UpsertDailyCheckin(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
	return m.upsertDailyCheckinFn(ctx, arg)
}
func (m *mockChallengeStore) CountUserCheckins(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
	return m.countUserCheckinsFn(ctx, arg)
}
func (m *mockChallengeStore) SumUserCheckinValue(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
	return m.sumUserCheckinValueFn(ctx, arg)
}
func (m *mockChallengeStore) ListUserCheckins(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
	return m.listUserCheckinsFn(ctx, arg)
}
func (m *mockChallengeStore) CountLeaderboardEntries(ctx context.Context, challengeID int32) (int64, error) {
	return m.countLeaderboardEntriesFn(ctx, challengeID)
}
func (m *mockChallengeStore) LeaderboardByCheckins(ctx context.Context, arg db.LeaderboardByCheckinsParams) ([]db.LeaderboardByCheckinsRow, error) {
	return m.leaderboardByCheckinsFn(ctx, arg)
}
func (m *mockChallengeStore) CreateChallenge(ctx context.Context, arg db.CreateChallengeParams) (db.Challenge, error) {
	return m.createChallengeFn(ctx, arg)
}
func (m *mockChallengeStore) CreateNotification(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
	if m.createNotificationFn != nil {
		return m.createNotificationFn(ctx, arg)
	}
	return db.Notification{}, nil
}
func (m *mockChallengeStore) CreateChallengeBoss(ctx context.Context, arg db.CreateChallengeBossParams) error {
	if m.createChallengeBossFn != nil {
		return m.createChallengeBossFn(ctx, arg)
	}
	return nil
}
func (m *mockChallengeStore) CreateChallengeSoundtrack(ctx context.Context, arg db.CreateChallengeSoundtrackParams) error {
	if m.createChallengeSoundtrackFn != nil {
		return m.createChallengeSoundtrackFn(ctx, arg)
	}
	return nil
}

func newChallengeTestRouter(t *testing.T, store db.Store, user *db.User) (*gin.Engine, string) {
	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.Default()

	authMiddleware := func(c *gin.Context) {
		if user != nil {
			userPayload := token.NewUserPayload(*user)
			payload := &token.Payload{
				User: userPayload,
			}
			c.Set(authorizationPayloadKey, payload)
		}
		c.Next()
	}

	router.Use(authMiddleware)
	router.GET("/api/challenges", server.ListChallenges)
	router.POST("/api/challenges/:id/join", server.JoinChallenge)
	router.POST("/api/challenges/:id/checkin", server.CheckinChallenge)
	router.GET("/api/challenges/:id/progress", server.GetChallengeProgress)
	router.GET("/api/challenges/:id/leaderboard", server.GetChallengeLeaderboard)
	router.POST("/api/admin/challenges", server.AdminCreateChallenge)

	var accessToken string
	if user != nil {
		accessToken, err = maker.CreateToken(token.NewUserPayload(*user), time.Hour)
		require.NoError(t, err)
	}

	return router, accessToken
}

func TestServer_ListChallenges(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	challenge := db.Challenge{
		ID:         1,
		Title:      "Test Challenge",
		Slug:       "test-challenge",
		StartsAt:   time.Now().UTC().Add(-time.Hour),
		EndsAt:     time.Now().UTC().Add(time.Hour),
		IsActive:   true,
		Visibility: "PUBLIC",
		Kind:       "DAILY",
	}

	tests := []struct {
		name          string
		setupMock     func(m *mockChallengeStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			setupMock: func(m *mockChallengeStore) {
				m.listActiveChallengesFn = func(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error) {
					return []db.Challenge{challenge}, nil
				}
				m.countActiveChallengesFn = func(ctx context.Context, nowTs time.Time) (int64, error) {
					return 1, nil
				}
				m.countParticipantsFn = func(ctx context.Context, challengeID int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.True(t, resp.Success)
			},
		},
		{
			name: "ListActiveChallengesError",
			setupMock: func(m *mockChallengeStore) {
				m.listActiveChallengesFn = func(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error) {
					return nil, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "CountActiveChallengesError",
			setupMock: func(m *mockChallengeStore) {
				m.listActiveChallengesFn = func(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error) {
					return []db.Challenge{challenge}, nil
				}
				m.countActiveChallengesFn = func(ctx context.Context, nowTs time.Time) (int64, error) {
					return 0, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "CountParticipantsError",
			setupMock: func(m *mockChallengeStore) {
				m.listActiveChallengesFn = func(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error) {
					return []db.Challenge{challenge}, nil
				}
				m.countActiveChallengesFn = func(ctx context.Context, nowTs time.Time) (int64, error) {
					return 1, nil
				}
				m.countParticipantsFn = func(ctx context.Context, challengeID int32) (int64, error) {
					return 0, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "GetParticipantError",
			setupMock: func(m *mockChallengeStore) {
				m.listActiveChallengesFn = func(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error) {
					return []db.Challenge{challenge}, nil
				}
				m.countActiveChallengesFn = func(ctx context.Context, nowTs time.Time) (int64, error) {
					return 1, nil
				}
				m.countParticipantsFn = func(ctx context.Context, challengeID int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			m := &mockChallengeStore{}
			tt.setupMock(m)
			router, token := newChallengeTestRouter(t, m, &user)

			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodGet, "/api/challenges", nil)
			req.Header.Set("Authorization", "Bearer "+token)
			router.ServeHTTP(recorder, req)

			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_JoinChallenge(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	challengeID := int32(1)

	tests := []struct {
		name          string
		setupMock     func(m *mockChallengeStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, sql.ErrNoRows
				}
				m.createParticipantFn = func(ctx context.Context, arg db.CreateParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{ChallengeID: challengeID, UserID: user.ID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "ChallengeNotFound",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "ChallengeInactive",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: false}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "ChallengeNotStarted",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(time.Hour), EndsAt: time.Now().UTC().Add(2 * time.Hour)}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "ChallengeEnded",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-2 * time.Hour), EndsAt: time.Now().UTC().Add(-time.Hour)}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "GetParticipantError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "CreateParticipantError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, sql.ErrNoRows
				}
				m.createParticipantFn = func(ctx context.Context, arg db.CreateParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "AlreadyJoined_GetParticipant",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.True(t, resp.Success)
				require.Equal(t, "Already joined.", resp.Message)
				data := resp.Data
				require.Equal(t, float64(10), data["participant_count"])
				require.Equal(t, true, data["joined"])
			},
		},
		{
			name: "AlreadyJoined_UniqueViolation",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, sql.ErrNoRows
				}
				m.createParticipantFn = func(ctx context.Context, arg db.CreateParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, &pq.Error{Code: "23505"}
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.True(t, resp.Success)
				require.Equal(t, "Already joined.", resp.Message)
				data := resp.Data
				require.Equal(t, float64(10), data["participant_count"])
				require.Equal(t, true, data["joined"])
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			m := &mockChallengeStore{}
			tt.setupMock(m)
			router, token := newChallengeTestRouter(t, m, &user)

			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodPost, fmt.Sprintf("/api/challenges/%d/join", challengeID), nil)
			req.Header.Set("Authorization", "Bearer "+token)
			router.ServeHTTP(recorder, req)

			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_CheckinChallenge(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	challengeID := int32(1)

	tests := []struct {
		name          string
		body          interface{}
		setupMock     func(m *mockChallengeStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			body: challengeCheckinRequest{Value: int32Ptr(10)},
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.upsertDailyCheckinFn = func(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
					return db.ChallengeCheckin{Value: arg.Value, CheckinDate: arg.CheckinDate}, nil
				}
				m.countUserCheckinsFn = func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
					return 5, nil
				}
				m.sumUserCheckinValueFn = func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
					return 100, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:      "InvalidJSON",
			body:      "invalid-json",
			setupMock: func(m *mockChallengeStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name:      "NegativeValue",
			body:      challengeCheckinRequest{Value: int32Ptr(-1)},
			setupMock: func(m *mockChallengeStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "ChallengeNotFound",
			body: challengeCheckinRequest{Value: int32Ptr(10)},
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "ChallengeInactive",
			body: challengeCheckinRequest{Value: int32Ptr(10)},
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: false}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "JoinRequired",
			body: challengeCheckinRequest{Value: int32Ptr(10)},
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
		{
			name: "GetParticipantError",
			body: challengeCheckinRequest{Value: int32Ptr(10)},
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "UpsertError",
			body: challengeCheckinRequest{Value: int32Ptr(10)},
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.upsertDailyCheckinFn = func(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
					return db.ChallengeCheckin{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "StreakCountError",
			body: challengeCheckinRequest{Value: int32Ptr(10)},
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.upsertDailyCheckinFn = func(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
					return db.ChallengeCheckin{}, nil
				}
				m.countUserCheckinsFn = func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
					return 0, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "TotalValueSumError",
			body: challengeCheckinRequest{Value: int32Ptr(10)},
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID, IsActive: true, StartsAt: time.Now().UTC().Add(-time.Hour), EndsAt: time.Now().UTC().Add(time.Hour)}, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.upsertDailyCheckinFn = func(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
					return db.ChallengeCheckin{}, nil
				}
				m.countUserCheckinsFn = func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
					return 5, nil
				}
				m.sumUserCheckinValueFn = func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
					return 0, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			m := &mockChallengeStore{}
			tt.setupMock(m)
			router, token := newChallengeTestRouter(t, m, &user)

			body, _ := json.Marshal(tt.body)
			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodPost, fmt.Sprintf("/api/challenges/%d/checkin", challengeID), bytes.NewBuffer(body))
			req.Header.Set("Authorization", "Bearer "+token)
			req.Header.Set("Content-Type", "application/json")
			router.ServeHTTP(recorder, req)

			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetChallengeProgress(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	challengeID := int32(1)

	tests := []struct {
		name          string
		setupMock     func(m *mockChallengeStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.countUserCheckinsFn = func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
					return 5, nil
				}
				m.sumUserCheckinValueFn = func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
					return 100, nil
				}
				m.listUserCheckinsFn = func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
					return []db.ChallengeCheckin{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "ChallengeNotFound",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "CountParticipantsError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 0, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "GetParticipantError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "CountUserCheckinsError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.countUserCheckinsFn = func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
					return 0, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "SumUserCheckinValueError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.countUserCheckinsFn = func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
					return 5, nil
				}
				m.sumUserCheckinValueFn = func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
					return 0, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "ListUserCheckinsError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "JOINED"}, nil
				}
				m.countUserCheckinsFn = func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
					return 5, nil
				}
				m.sumUserCheckinValueFn = func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
					return 100, nil
				}
				m.listUserCheckinsFn = func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
					return nil, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "NotJoined_ErrNoRows",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.True(t, resp.Success)
				data := resp.Data
				require.Equal(t, false, data["joined"])
				require.Equal(t, float64(10), data["participant_count"])
			},
		},
		{
			name: "NotJoined_OtherStatus",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countParticipantsFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
				m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
					return db.ChallengeParticipant{Status: "LEFT"}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.True(t, resp.Success)
				data := resp.Data
				require.Equal(t, false, data["joined"])
				require.Equal(t, float64(10), data["participant_count"])
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			m := &mockChallengeStore{}
			tt.setupMock(m)
			router, token := newChallengeTestRouter(t, m, &user)

			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodGet, fmt.Sprintf("/api/challenges/%d/progress", challengeID), nil)
			req.Header.Set("Authorization", "Bearer "+token)
			router.ServeHTTP(recorder, req)

			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetChallengeLeaderboard(t *testing.T) {
	challengeID := int32(1)

	tests := []struct {
		name          string
		setupMock     func(m *mockChallengeStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countLeaderboardEntriesFn = func(ctx context.Context, id int32) (int64, error) {
					return 1, nil
				}
				m.leaderboardByCheckinsFn = func(ctx context.Context, arg db.LeaderboardByCheckinsParams) ([]db.LeaderboardByCheckinsRow, error) {
					return []db.LeaderboardByCheckinsRow{
						{UserID: 1, FirstName: "User", LastName: "One", CheckinDays: 10, TotalValue: 100},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "ChallengeNotFound",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{}, sql.ErrNoRows
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusNotFound, recorder.Code)
			},
		},
		{
			name: "CountLeaderboardEntriesError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countLeaderboardEntriesFn = func(ctx context.Context, id int32) (int64, error) {
					return 0, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
		{
			name: "LeaderboardByCheckinsError",
			setupMock: func(m *mockChallengeStore) {
				m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
					return db.Challenge{ID: challengeID}, nil
				}
				m.countLeaderboardEntriesFn = func(ctx context.Context, id int32) (int64, error) {
					return 10, nil
				}
				m.leaderboardByCheckinsFn = func(ctx context.Context, arg db.LeaderboardByCheckinsParams) ([]db.LeaderboardByCheckinsRow, error) {
					return nil, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			m := &mockChallengeStore{}
			tt.setupMock(m)
			router, _ := newChallengeTestRouter(t, m, nil)

			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodGet, fmt.Sprintf("/api/challenges/%d/leaderboard", challengeID), nil)
			router.ServeHTTP(recorder, req)

			tt.checkResponse(t, recorder)
		})
	}
}

func Test_parseChallengeIDParam(t *testing.T) {
	tests := []struct {
		name    string
		paramID string
		want    int32
		want1   bool
	}{
		{"Valid", "123", 123, true},
		{"InvalidString", "abc", 0, false},
		{"Empty", "", 0, false},
		{"Negative", "-1", 0, false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			recorder := httptest.NewRecorder()
			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = httptest.NewRequest(http.MethodGet, "/", nil)
			ctx.Params = []gin.Param{{Key: "id", Value: tt.paramID}}
			got, got1 := parseChallengeIDParam(ctx)
			if got != tt.want {
				t.Errorf("parseChallengeIDParam() got = %v, want %v", got, tt.want)
			}
			if got1 != tt.want1 {
				t.Errorf("parseChallengeIDParam() got1 = %v, want %v", got1, tt.want1)
			}
		})
	}
}

func Test_parsePageAndSize(t *testing.T) {
	tests := []struct {
		name     string
		query    string
		wantPage int64
		wantSize int64
		wantOK   bool
	}{
		{"Defaults", "", 1, 20, true},
		{"Valid", "?page=2&page_size=50", 2, 50, true},
		{"InvalidPage", "?page=0", 0, 0, false},
		{"InvalidSize", "?page_size=101", 0, 0, false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			req, _ := http.NewRequest(http.MethodGet, "/"+tt.query, nil)
			ctx, _ := gin.CreateTestContext(httptest.NewRecorder())
			ctx.Request = req
			got, got1, got2 := parsePageAndSize(ctx, 1, 20, 100)
			if got != tt.wantPage {
				t.Errorf("parsePageAndSize() got = %v, want %v", got, tt.wantPage)
			}
			if got1 != tt.wantSize {
				t.Errorf("parsePageAndSize() got1 = %v, want %v", got1, tt.wantSize)
			}
			if got2 != tt.wantOK {
				t.Errorf("parsePageAndSize() got2 = %v, want %v", got2, tt.wantOK)
			}
		})
	}
}

func Test_utcDateTime(t *testing.T) {
	now := time.Now()
	got := utcDateTime(now)
	if got.Location() != time.UTC {
		t.Errorf("expected UTC location, got %v", got.Location())
	}
}

func TestServer_AdminCreateChallenge(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleADMIN}
	tests := []struct {
		name          string
		body          AdminCreateChallengeRequest
		setupMock     func(m *mockChallengeStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "Success",
			body: AdminCreateChallengeRequest{
				Slug:       "new-challenge",
				Title:      "New Challenge",
				Kind:       "DAILY",
				Visibility: "PUBLIC",
				StartsAt:   time.Now(),
				EndsAt:     time.Now().Add(24 * time.Hour),
			},
			setupMock: func(m *mockChallengeStore) {
				m.createChallengeFn = func(ctx context.Context, arg db.CreateChallengeParams) (db.Challenge, error) {
					return db.Challenge{ID: 1, Slug: arg.Slug}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
			},
		},
		{
			name:      "InvalidJSON",
			body:      AdminCreateChallengeRequest{}, // Missing required fields
			setupMock: func(m *mockChallengeStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "CreateChallengeError",
			body: AdminCreateChallengeRequest{
				Slug:       "new-challenge",
				Title:      "New Challenge",
				Kind:       "DAILY",
				Visibility: "PUBLIC",
				StartsAt:   time.Now(),
				EndsAt:     time.Now().Add(24 * time.Hour),
			},
			setupMock: func(m *mockChallengeStore) {
				m.createChallengeFn = func(ctx context.Context, arg db.CreateChallengeParams) (db.Challenge, error) {
					return db.Challenge{}, errors.New("db error")
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			m := &mockChallengeStore{}
			tt.setupMock(m)
			router, token := newChallengeTestRouter(t, m, &user)

			body, _ := json.Marshal(tt.body)
			recorder := httptest.NewRecorder()
			req, _ := http.NewRequest(http.MethodPost, "/api/admin/challenges", bytes.NewBuffer(body))
			req.Header.Set("Authorization", "Bearer "+token)
			router.ServeHTTP(recorder, req)

			tt.checkResponse(t, recorder)
		})
	}
}

func int32Ptr(v int32) *int32 { return &v }
