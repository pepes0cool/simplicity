package api

import (
	"context"
	"fmt"
	"log"
	"os"
	"strings"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
)

var startupSeedCandidates = []string{
	"/app/db/seed/dev_seed.sql",
	"db/seed/dev_seed.sql",
}

type rawSQLExecutor interface {
	ExecRaw(ctx context.Context, script string) error
}

func (server *Server) runStartupSeedIfEnabled(config util.Config) error {
	if !config.EnableStartupSeed {
		return nil
	}

	sqlStore, ok := server.store.(*db.SQLStore)
	if !ok {
		log.Printf("startup SQL seed skipped: store does not expose raw SQL execution")
		return nil
	}

	return RunCommunitySeed(context.Background(), sqlStore)
}

// RunCommunitySeed executes the idempotent community/challenge SQL seed script.
// It is intended for explicit one-off runs and for guarded startup seeding.
func RunCommunitySeed(ctx context.Context, executor rawSQLExecutor) error {
	seedPath, err := resolveStartupSeedPath()
	if err != nil {
		return err
	}

	scriptBytes, err := os.ReadFile(seedPath)
	if err != nil {
		return fmt.Errorf("read startup SQL seed %s: %w", seedPath, err)
	}

	script := strings.TrimSpace(strings.TrimPrefix(string(scriptBytes), "\ufeff"))
	if script == "" {
		log.Printf("community SQL seed skipped: %s is empty", seedPath)
		return nil
	}

	log.Printf("Running community SQL seed from %s", seedPath)
	if err := executor.ExecRaw(ctx, script); err != nil {
		return fmt.Errorf("execute community SQL seed %s: %w", seedPath, err)
	}
	log.Printf("Community SQL seed completed from %s", seedPath)
	return nil
}

func resolveStartupSeedPath() (string, error) {
	for _, candidate := range startupSeedCandidates {
		if _, err := os.Stat(candidate); err == nil {
			return candidate, nil
		}
	}
	return "", fmt.Errorf("startup SQL seed file not found in any known path")
}
