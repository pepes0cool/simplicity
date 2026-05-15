package api

import (
	"context"
	"database/sql"
	"fmt"
	"testing"
	"time"

	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

type mockCronStore struct {
	db.Store
	pendingHeroes       []uuid.UUID
	pendingBosses       []uuid.UUID
	pendingSoundtracks  []uuid.UUID
	deletedHeroes       bool
	deletedBosses       bool
	deletedSoundtracks  bool
	listNotificationsFn func(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error)
	listUserCheckinsFn  func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error)
}

func (m *mockCronStore) ListPendingHeroes(ctx context.Context) ([]uuid.UUID, error) {
	return m.pendingHeroes, nil
}
func (m *mockCronStore) DeletePendingHeroes(ctx context.Context) error {
	m.deletedHeroes = true
	return nil
}
func (m *mockCronStore) ListPendingBosses(ctx context.Context) ([]uuid.UUID, error) {
	return m.pendingBosses, nil
}
func (m *mockCronStore) DeletePendingBosses(ctx context.Context) error {
	m.deletedBosses = true
	return nil
}
func (m *mockCronStore) ListPendingSoundtracks(ctx context.Context) ([]uuid.UUID, error) {
	return m.pendingSoundtracks, nil
}
func (m *mockCronStore) DeletePendingSoundtracks(ctx context.Context) error {
	m.deletedSoundtracks = true
	return nil
}
func (m *mockCronStore) ListNotifications(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error) {
	if m.listNotificationsFn != nil {
		return m.listNotificationsFn(ctx, arg)
	}
	return nil, nil
}
func (m *mockCronStore) ListUserCheckins(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
	if m.listUserCheckinsFn != nil {
		return m.listUserCheckinsFn(ctx, arg)
	}
	return nil, nil
}

type mockCronCloud struct {
	mockCloudStorage
	deletedPrefixes []string
}

func (m *mockCronCloud) DeleteByPrefix(ctx context.Context, prefix string) error {
	m.deletedPrefixes = append(m.deletedPrefixes, prefix)
	return nil
}

func TestServer_startCronJobs(t *testing.T) {
	server := &Server{}
	// This just starts a goroutine, hard to test without blocking or fake ticker.
	// We just ensure it doesn't panic.
	require.NotPanics(t, func() {
		server.startCronJobs()
	})
}

func TestServer_cleanPendingUploads(t *testing.T) {
	heroUuid := uuid.New()
	bossUuid := uuid.New()
	soundtrackUuid := uuid.New()

	store := &mockCronStore{
		pendingHeroes:      []uuid.UUID{heroUuid},
		pendingBosses:      []uuid.UUID{bossUuid},
		pendingSoundtracks: []uuid.UUID{soundtrackUuid},
	}
	cloud := &mockCronCloud{}
	server := &Server{
		store: store,
		Cloud: &CloudOps{
			S3Storage: cloud,
		},
	}

	server.cleanPendingUploads()

	require.True(t, store.deletedHeroes)
	require.True(t, store.deletedBosses)
	require.True(t, store.deletedSoundtracks)

	expectedPrefixes := []string{
		fmt.Sprintf("static/bosses/%s/", bossUuid.String()),
		fmt.Sprintf("static/soundtracks/%s/", soundtrackUuid.String()),
		fmt.Sprintf("static/heroes/%s/", heroUuid.String()),
	}

	require.ElementsMatch(t, expectedPrefixes, cloud.deletedPrefixes)
}

func TestServer_hasRecentChallengeNotification(t *testing.T) {
	now := time.Date(2026, 5, 10, 20, 0, 0, 0, time.UTC)
	store := &mockCronStore{
		listNotificationsFn: func(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error) {
			require.Equal(t, int32(7), arg.UserID)
			return []db.ListNotificationsRow{
				{
					Type:       notificationTypeChallengeMissedToday,
					EntityType: sql.NullString{String: "challenge", Valid: true},
					EntityID:   sql.NullInt32{Int32: 55, Valid: true},
					CreatedAt:  now.Add(-2 * time.Hour),
				},
			}, nil
		},
	}

	server := &Server{store: store}
	found := server.hasRecentChallengeNotification(
		context.Background(),
		7,
		notificationTypeChallengeMissedToday,
		55,
		now.Add(-12*time.Hour),
	)
	require.True(t, found)
}

func TestServer_userHasChallengeCheckinOnDate(t *testing.T) {
	checkinDate := time.Date(2026, 5, 10, 0, 0, 0, 0, time.UTC)
	store := &mockCronStore{
		listUserCheckinsFn: func(ctx context.Context, arg db.ListUserCheckinsParams) ([]db.ChallengeCheckin, error) {
			require.Equal(t, int32(12), arg.ChallengeID)
			require.Equal(t, int32(9), arg.UserID)
			return []db.ChallengeCheckin{
				{ChallengeID: 12, UserID: 9, CheckinDate: checkinDate},
			}, nil
		},
	}

	server := &Server{store: store}
	hasCheckin := server.userHasChallengeCheckinOnDate(
		context.Background(),
		12,
		9,
		checkinDate,
	)
	require.True(t, hasCheckin)
}
