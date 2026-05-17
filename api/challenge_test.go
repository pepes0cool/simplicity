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
	execTxFn                        func(ctx context.Context, fn func(q db.Querier) error) error
	listActiveChallengesFn          func(ctx context.Context, arg db.ListActiveChallengesParams) ([]db.Challenge, error)
	countActiveChallengesFn         func(ctx context.Context, nowTs time.Time) (int64, error)
	countParticipantsFn             func(ctx context.Context, challengeID int32) (int64, error)
	getParticipantFn                func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error)
	getChallengeByIDFn              func(ctx context.Context, id int32) (db.Challenge, error)
	getForumByIdFn                  func(ctx context.Context, id int32) (db.Forum, error)
	createParticipantFn             func(ctx context.Context, arg db.CreateParticipantParams) (db.ChallengeParticipant, error)
	upsertDailyCheckinFn            func(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error)
	countUserCheckinsFn             func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error)
	sumUserCheckinValueFn           func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error)
	listUserCheckinsFn              func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error)
	countLeaderboardEntriesFn       func(ctx context.Context, challengeID int32) (int64, error)
	leaderboardByCheckinsFn         func(ctx context.Context, arg db.LeaderboardByCheckinsParams) ([]db.LeaderboardByCheckinsRow, error)
	createChallengeFn               func(ctx context.Context, arg db.CreateChallengeParams) (db.Challenge, error)
	listSubscriptionFeaturesFn      func(ctx context.Context) ([]db.SubscriptionFeature, error)
	listChallengeRewardsFn          func(ctx context.Context, challengeID int32) ([]db.ChallengeReward, error)
	listChallengeRewardClaimsFn     func(ctx context.Context, arg db.ListChallengeRewardClaimsByChallengeAndUserParams) ([]db.ChallengeRewardClaim, error)
	createChallengeRewardFn         func(ctx context.Context, arg db.CreateChallengeRewardParams) (db.ChallengeReward, error)
	createChallengeRewardClaimFn    func(ctx context.Context, arg db.CreateChallengeRewardClaimParams) (db.ChallengeRewardClaim, error)
	finalizeChallengeRewardClaimFn  func(ctx context.Context, arg db.FinalizeChallengeRewardClaimParams) (db.ChallengeRewardClaim, error)
	createFeatureEntitlementGrantFn func(ctx context.Context, arg db.CreateFeatureEntitlementGrantParams) (db.FeatureEntitlementGrant, error)
	createFeatureCreditGrantFn      func(ctx context.Context, arg db.CreateFeatureCreditGrantParams) (db.FeatureCreditGrant, error)
	getSubscriptionFeatureFn        func(ctx context.Context, machineName string) (db.SubscriptionFeature, error)
	createNotificationFn            func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error)
	createChallengeBossFn           func(ctx context.Context, arg db.CreateChallengeBossParams) error
	createChallengeSoundtrackFn     func(ctx context.Context, arg db.CreateChallengeSoundtrackParams) error
}

func (m *mockChallengeStore) ExecTx(ctx context.Context, fn func(q db.Querier) error) error {
	if m.execTxFn != nil {
		return m.execTxFn(ctx, fn)
	}
	return fn(m)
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
func (m *mockChallengeStore) GetForumById(ctx context.Context, id int32) (db.Forum, error) {
	if m.getForumByIdFn != nil {
		return m.getForumByIdFn(ctx, id)
	}
	return db.Forum{}, sql.ErrNoRows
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
func (m *mockChallengeStore) ListSubscriptionFeatures(ctx context.Context) ([]db.SubscriptionFeature, error) {
	if m.listSubscriptionFeaturesFn != nil {
		return m.listSubscriptionFeaturesFn(ctx)
	}
	return nil, nil
}
func (m *mockChallengeStore) ListChallengeRewardsByChallengeID(ctx context.Context, challengeID int32) ([]db.ChallengeReward, error) {
	if m.listChallengeRewardsFn != nil {
		return m.listChallengeRewardsFn(ctx, challengeID)
	}
	return nil, nil
}
func (m *mockChallengeStore) ListChallengeRewardClaimsByChallengeAndUser(ctx context.Context, arg db.ListChallengeRewardClaimsByChallengeAndUserParams) ([]db.ChallengeRewardClaim, error) {
	if m.listChallengeRewardClaimsFn != nil {
		return m.listChallengeRewardClaimsFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockChallengeStore) CreateChallengeReward(ctx context.Context, arg db.CreateChallengeRewardParams) (db.ChallengeReward, error) {
	if m.createChallengeRewardFn != nil {
		return m.createChallengeRewardFn(ctx, arg)
	}
	return db.ChallengeReward{}, nil
}
func (m *mockChallengeStore) CreateChallengeRewardClaim(ctx context.Context, arg db.CreateChallengeRewardClaimParams) (db.ChallengeRewardClaim, error) {
	if m.createChallengeRewardClaimFn != nil {
		return m.createChallengeRewardClaimFn(ctx, arg)
	}
	return db.ChallengeRewardClaim{}, sql.ErrNoRows
}
func (m *mockChallengeStore) FinalizeChallengeRewardClaim(ctx context.Context, arg db.FinalizeChallengeRewardClaimParams) (db.ChallengeRewardClaim, error) {
	if m.finalizeChallengeRewardClaimFn != nil {
		return m.finalizeChallengeRewardClaimFn(ctx, arg)
	}
	return db.ChallengeRewardClaim{}, nil
}
func (m *mockChallengeStore) CreateFeatureEntitlementGrant(ctx context.Context, arg db.CreateFeatureEntitlementGrantParams) (db.FeatureEntitlementGrant, error) {
	if m.createFeatureEntitlementGrantFn != nil {
		return m.createFeatureEntitlementGrantFn(ctx, arg)
	}
	return db.FeatureEntitlementGrant{}, nil
}
func (m *mockChallengeStore) CreateFeatureCreditGrant(ctx context.Context, arg db.CreateFeatureCreditGrantParams) (db.FeatureCreditGrant, error) {
	if m.createFeatureCreditGrantFn != nil {
		return m.createFeatureCreditGrantFn(ctx, arg)
	}
	return db.FeatureCreditGrant{}, nil
}
func (m *mockChallengeStore) GetSubscriptionFeature(ctx context.Context, machineName string) (db.SubscriptionFeature, error) {
	if m.getSubscriptionFeatureFn != nil {
		return m.getSubscriptionFeatureFn(ctx, machineName)
	}
	return db.SubscriptionFeature{}, sql.ErrNoRows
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
	router.GET("/api/challenges/:id", server.GetChallengeDetail)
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
		ID:                1,
		Title:             "Test Challenge",
		Slug:              "test-challenge",
		StartsAt:          time.Now().UTC().Add(-time.Hour),
		EndsAt:            time.Now().UTC().Add(time.Hour),
		IsActive:          true,
		Visibility:        "PUBLIC",
		Kind:              "WORKOUT_STREAK",
		Cadence:           "DAILY",
		RewardTitle:       sql.NullString{String: "1 AI credit", Valid: true},
		RewardDescription: sql.NullString{String: "Earn one AI plan credit.", Valid: true},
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

func TestServer_GetChallengeDetail(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	now := time.Now().UTC()
	challenge := db.Challenge{
		ID:                8,
		Slug:              "spring-reset",
		Title:             "Spring Reset",
		Description:       sql.NullString{String: "Check in consistently this week.", Valid: true},
		Kind:              "CONSISTENCY",
		Cadence:           "WEEKLY",
		Visibility:        "PUBLIC",
		StartsAt:          now.Add(-24 * time.Hour),
		EndsAt:            now.Add(6 * 24 * time.Hour),
		IsActive:          true,
		RewardTitle:       sql.NullString{String: "Temporary AI unlock", Valid: true},
		RewardDescription: sql.NullString{String: "Unlock AI form check for 2 days.", Valid: true},
		DiscussionForumID: sql.NullInt32{Int32: 22, Valid: true},
	}

	m := &mockChallengeStore{}
	m.getChallengeByIDFn = func(ctx context.Context, id int32) (db.Challenge, error) {
		require.Equal(t, challenge.ID, id)
		return challenge, nil
	}
	m.countParticipantsFn = func(ctx context.Context, challengeID int32) (int64, error) {
		return 42, nil
	}
	m.getParticipantFn = func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
		return db.ChallengeParticipant{Status: "JOINED"}, nil
	}
	m.countUserCheckinsFn = func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
		return 3, nil
	}
	m.sumUserCheckinValueFn = func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
		return 7, nil
	}
	m.listUserCheckinsFn = func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
		return []db.ChallengeCheckin{
			{
				ChallengeID: challenge.ID,
				UserID:      user.ID,
				CheckinDate: now,
				Value:       2,
				CreatedAt:   now,
			},
		}, nil
	}
	m.getForumByIdFn = func(ctx context.Context, id int32) (db.Forum, error) {
		return db.Forum{ID: id, Name: "Weekly Reset Thread"}, nil
	}
	m.leaderboardByCheckinsFn = func(ctx context.Context, arg db.LeaderboardByCheckinsParams) ([]db.LeaderboardByCheckinsRow, error) {
		return []db.LeaderboardByCheckinsRow{
			{
				UserID:          1,
				FirstName:       "Derik",
				LastName:        "Nguyen",
				CheckinDays:     3,
				TotalValue:      7,
				LastCheckinDate: now,
			},
		}, nil
	}

	router, token := newChallengeTestRouter(t, m, &user)
	recorder := httptest.NewRecorder()
	req, _ := http.NewRequest(http.MethodGet, "/api/challenges/8", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	router.ServeHTTP(recorder, req)

	require.Equal(t, http.StatusOK, recorder.Code)
	var resp struct {
		Success bool                    `json:"success"`
		Data    challengeDetailResponse `json:"data"`
	}
	err := json.Unmarshal(recorder.Body.Bytes(), &resp)
	require.NoError(t, err)
	require.True(t, resp.Success)
	require.Equal(t, "WEEKLY", resp.Data.Challenge.Cadence)
	require.NotNil(t, resp.Data.Reward)
	require.NotNil(t, resp.Data.Discussion)
	require.Equal(t, int64(42), resp.Data.Progress.ParticipantCount)
	require.True(t, resp.Data.Progress.Joined)
	require.Len(t, resp.Data.LeaderboardPreview, 1)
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

func TestServer_CheckinChallenge_GrantsChallengeRewards(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	challengeID := int32(1)
	challenge := db.Challenge{
		ID:       challengeID,
		IsActive: true,
		StartsAt: time.Now().UTC().Add(-24 * time.Hour),
		EndsAt:   time.Now().UTC().Add(24 * time.Hour),
	}

	var entitlementGrantCalls int
	var creditGrantCalls int

	store := &mockChallengeStore{
		getChallengeByIDFn: func(ctx context.Context, id int32) (db.Challenge, error) {
			return challenge, nil
		},
		getParticipantFn: func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
			return db.ChallengeParticipant{Status: "JOINED"}, nil
		},
		listSubscriptionFeaturesFn: func(ctx context.Context) ([]db.SubscriptionFeature, error) {
			return []db.SubscriptionFeature{
				{MachineName: "ai_form_check", DisplayName: "AI Form Check"},
				{MachineName: "ai_plan_generation", DisplayName: "AI Plan Generation"},
			}, nil
		},
		upsertDailyCheckinFn: func(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
			return db.ChallengeCheckin{Value: arg.Value, CheckinDate: arg.CheckinDate}, nil
		},
		countUserCheckinsFn: func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
			return 3, nil
		},
		sumUserCheckinValueFn: func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
			return 3, nil
		},
		listChallengeRewardsFn: func(ctx context.Context, challengeID int32) ([]db.ChallengeReward, error) {
			return []db.ChallengeReward{
				{
					ID:                 10,
					ChallengeID:        challengeID,
					Title:              "Form unlock",
					TriggerType:        db.ChallengeRewardTriggerTypeCHECKINDAYS,
					TriggerThreshold:   sql.NullInt32{Int32: 3, Valid: true},
					RewardType:         db.ChallengeRewardTypeFEATUREUNLOCK,
					FeatureMachineName: "ai_form_check",
					DurationDays:       sql.NullInt32{Int32: 2, Valid: true},
				},
				{
					ID:                 11,
					ChallengeID:        challengeID,
					Title:              "Plan credit",
					TriggerType:        db.ChallengeRewardTriggerTypeCHECKINDAYS,
					TriggerThreshold:   sql.NullInt32{Int32: 3, Valid: true},
					RewardType:         db.ChallengeRewardTypeAICREDITS,
					FeatureMachineName: "ai_plan_generation",
					CreditAmount:       sql.NullInt32{Int32: 1, Valid: true},
				},
			}, nil
		},
		listChallengeRewardClaimsFn: func(ctx context.Context, arg db.ListChallengeRewardClaimsByChallengeAndUserParams) ([]db.ChallengeRewardClaim, error) {
			return []db.ChallengeRewardClaim{}, nil
		},
		createChallengeRewardClaimFn: func(ctx context.Context, arg db.CreateChallengeRewardClaimParams) (db.ChallengeRewardClaim, error) {
			return db.ChallengeRewardClaim{
				ID:                arg.ChallengeRewardID,
				ChallengeRewardID: arg.ChallengeRewardID,
				ChallengeID:       arg.ChallengeID,
				UserID:            arg.UserID,
				SourceReference:   arg.SourceReference,
				ClaimedAt:         arg.ClaimedAt,
			}, nil
		},
		createFeatureEntitlementGrantFn: func(ctx context.Context, arg db.CreateFeatureEntitlementGrantParams) (db.FeatureEntitlementGrant, error) {
			entitlementGrantCalls++
			require.Equal(t, db.EntitlementSourceTypeCHALLENGE, arg.SourceType)
			require.Equal(t, "ai_form_check", arg.FeatureMachineName)
			require.True(t, arg.ExpiresAt.Valid)
			return db.FeatureEntitlementGrant{ID: 101, ExpiresAt: arg.ExpiresAt}, nil
		},
		createFeatureCreditGrantFn: func(ctx context.Context, arg db.CreateFeatureCreditGrantParams) (db.FeatureCreditGrant, error) {
			creditGrantCalls++
			require.Equal(t, db.EntitlementSourceTypeCHALLENGE, arg.SourceType)
			require.Equal(t, "ai_plan_generation", arg.FeatureMachineName)
			require.Equal(t, int32(1), arg.TotalCredits)
			require.Equal(t, int32(1), arg.RemainingCredits)
			return db.FeatureCreditGrant{ID: 202}, nil
		},
		finalizeChallengeRewardClaimFn: func(ctx context.Context, arg db.FinalizeChallengeRewardClaimParams) (db.ChallengeRewardClaim, error) {
			return db.ChallengeRewardClaim{
				ID:                        arg.ID,
				FeatureEntitlementGrantID: arg.FeatureEntitlementGrantID,
				FeatureCreditGrantID:      arg.FeatureCreditGrantID,
				Metadata:                  arg.Metadata,
			}, nil
		},
	}

	router, token := newChallengeTestRouter(t, store, &user)
	body, err := json.Marshal(challengeCheckinRequest{Value: int32Ptr(1)})
	require.NoError(t, err)

	recorder := httptest.NewRecorder()
	req, _ := http.NewRequest(http.MethodPost, fmt.Sprintf("/api/challenges/%d/checkin", challengeID), bytes.NewBuffer(body))
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("Content-Type", "application/json")
	router.ServeHTTP(recorder, req)

	require.Equal(t, http.StatusOK, recorder.Code)
	require.Equal(t, 1, entitlementGrantCalls)
	require.Equal(t, 1, creditGrantCalls)

	var resp ResponseAPI
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
	data := resp.Data
	granted, ok := data["granted_rewards"].([]interface{})
	require.True(t, ok)
	require.Len(t, granted, 2)
}

func TestServer_CheckinChallenge_DoesNotGrantDuplicateRewardClaims(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	challengeID := int32(1)
	challenge := db.Challenge{
		ID:       challengeID,
		IsActive: true,
		StartsAt: time.Now().UTC().Add(-24 * time.Hour),
		EndsAt:   time.Now().UTC().Add(24 * time.Hour),
	}

	var entitlementGrantCalls int

	store := &mockChallengeStore{
		getChallengeByIDFn: func(ctx context.Context, id int32) (db.Challenge, error) {
			return challenge, nil
		},
		getParticipantFn: func(ctx context.Context, arg db.GetParticipantParams) (db.ChallengeParticipant, error) {
			return db.ChallengeParticipant{Status: "JOINED"}, nil
		},
		listSubscriptionFeaturesFn: func(ctx context.Context) ([]db.SubscriptionFeature, error) {
			return []db.SubscriptionFeature{
				{MachineName: "ai_form_check", DisplayName: "AI Form Check"},
			}, nil
		},
		upsertDailyCheckinFn: func(ctx context.Context, arg db.UpsertDailyCheckinParams) (db.ChallengeCheckin, error) {
			return db.ChallengeCheckin{Value: arg.Value, CheckinDate: arg.CheckinDate}, nil
		},
		countUserCheckinsFn: func(ctx context.Context, arg db.CountUserCheckinsParams) (int64, error) {
			return 3, nil
		},
		sumUserCheckinValueFn: func(ctx context.Context, arg db.SumUserCheckinValueParams) (int64, error) {
			return 3, nil
		},
		listChallengeRewardsFn: func(ctx context.Context, challengeID int32) ([]db.ChallengeReward, error) {
			return []db.ChallengeReward{
				{
					ID:                 10,
					ChallengeID:        challengeID,
					Title:              "Form unlock",
					TriggerType:        db.ChallengeRewardTriggerTypeCHECKINDAYS,
					TriggerThreshold:   sql.NullInt32{Int32: 3, Valid: true},
					RewardType:         db.ChallengeRewardTypeFEATUREUNLOCK,
					FeatureMachineName: "ai_form_check",
					DurationDays:       sql.NullInt32{Int32: 2, Valid: true},
				},
			}, nil
		},
		listChallengeRewardClaimsFn: func(ctx context.Context, arg db.ListChallengeRewardClaimsByChallengeAndUserParams) ([]db.ChallengeRewardClaim, error) {
			return []db.ChallengeRewardClaim{
				{ChallengeRewardID: 10, ChallengeID: arg.ChallengeID, UserID: arg.UserID},
			}, nil
		},
		createFeatureEntitlementGrantFn: func(ctx context.Context, arg db.CreateFeatureEntitlementGrantParams) (db.FeatureEntitlementGrant, error) {
			entitlementGrantCalls++
			return db.FeatureEntitlementGrant{}, nil
		},
	}

	router, token := newChallengeTestRouter(t, store, &user)
	body, err := json.Marshal(challengeCheckinRequest{Value: int32Ptr(1)})
	require.NoError(t, err)

	recorder := httptest.NewRecorder()
	req, _ := http.NewRequest(http.MethodPost, fmt.Sprintf("/api/challenges/%d/checkin", challengeID), bytes.NewBuffer(body))
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("Content-Type", "application/json")
	router.ServeHTTP(recorder, req)

	require.Equal(t, http.StatusOK, recorder.Code)
	require.Zero(t, entitlementGrantCalls)

	var resp ResponseAPI
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
	data := resp.Data
	granted, ok := data["granted_rewards"].([]interface{})
	require.True(t, ok)
	require.Len(t, granted, 0)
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
				Kind:       "WORKOUT_STREAK",
				Cadence:    "DAILY",
				Visibility: "PUBLIC",
				StartsAt:   time.Now(),
				EndsAt:     time.Now().Add(24 * time.Hour),
			},
			setupMock: func(m *mockChallengeStore) {
				m.createChallengeFn = func(ctx context.Context, arg db.CreateChallengeParams) (db.Challenge, error) {
					require.Equal(t, "DAILY", arg.Cadence)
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
				Kind:       "WORKOUT_STREAK",
				Cadence:    "DAILY",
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
