package api

import (
	"context"
	"fmt"
	"testing"

	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

type mockCronStore struct {
	db.Store
	pendingHeroes      []uuid.UUID
	pendingBosses      []uuid.UUID
	pendingSoundtracks []uuid.UUID
	deletedHeroes      bool
	deletedBosses      bool
	deletedSoundtracks bool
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
