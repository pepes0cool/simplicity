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

func (server *Server) runStartupSeedIfEnabled(config util.Config) error {
	if !config.EnableStartupSeed {
		return nil
	}

	sqlStore, ok := server.store.(*db.SQLStore)
	if !ok {
		log.Printf("startup SQL seed skipped: store does not expose raw SQL execution")
		return nil
	}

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
		log.Printf("startup SQL seed skipped: %s is empty", seedPath)
		return nil
	}

	log.Printf("Running startup SQL seed from %s", seedPath)
	if err := sqlStore.ExecRaw(context.Background(), script); err != nil {
		return fmt.Errorf("execute startup SQL seed %s: %w", seedPath, err)
	}
	log.Printf("Startup SQL seed completed from %s", seedPath)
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
