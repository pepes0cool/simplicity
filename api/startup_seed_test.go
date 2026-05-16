package api

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"testing"
)

type stubRawSQLExecutor struct {
	script string
	err    error
}

func (s *stubRawSQLExecutor) ExecRaw(_ context.Context, script string) error {
	s.script = script
	return s.err
}

func TestRunCommunitySeedExecutesSQLScript(t *testing.T) {
	t.Helper()

	dir := t.TempDir()
	seedPath := filepath.Join(dir, "dev_seed.sql")
	if err := os.WriteFile(seedPath, []byte("SELECT 1;"), 0o600); err != nil {
		t.Fatalf("write seed file: %v", err)
	}

	original := startupSeedCandidates
	startupSeedCandidates = []string{seedPath}
	t.Cleanup(func() {
		startupSeedCandidates = original
	})

	executor := &stubRawSQLExecutor{}
	if err := RunCommunitySeed(context.Background(), executor); err != nil {
		t.Fatalf("RunCommunitySeed returned error: %v", err)
	}

	if executor.script != "SELECT 1;" {
		t.Fatalf("unexpected script executed: %q", executor.script)
	}
}

func TestRunCommunitySeedPropagatesExecutorError(t *testing.T) {
	t.Helper()

	dir := t.TempDir()
	seedPath := filepath.Join(dir, "dev_seed.sql")
	if err := os.WriteFile(seedPath, []byte("SELECT 1;"), 0o600); err != nil {
		t.Fatalf("write seed file: %v", err)
	}

	original := startupSeedCandidates
	startupSeedCandidates = []string{seedPath}
	t.Cleanup(func() {
		startupSeedCandidates = original
	})

	wantErr := errors.New("boom")
	executor := &stubRawSQLExecutor{err: wantErr}
	err := RunCommunitySeed(context.Background(), executor)
	if err == nil {
		t.Fatal("expected error, got nil")
	}
	if !errors.Is(err, wantErr) {
		t.Fatalf("expected wrapped executor error, got %v", err)
	}
}
