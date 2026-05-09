package tests

import (
	"context"
	"database/sql"
	"log"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	_ "github.com/lib/pq"
	"github.com/pepes0cool/simplicity/api"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
	"github.com/redis/go-redis/v9"
	"github.com/testcontainers/testcontainers-go"
	"github.com/testcontainers/testcontainers-go/modules/postgres"
	testcontainers_redis "github.com/testcontainers/testcontainers-go/modules/redis"
	"github.com/testcontainers/testcontainers-go/wait"
)

var (
	testDB     *sql.DB
	testStore  db.Store
	testServer *api.Server
	testRedis  *redis.Client
	testConfig util.Config
)

func TestMain(m *testing.M) {
	ctx := context.Background()

	// 1. Setup Postgres with PostGIS
	pgContainer, err := postgres.Run(ctx,
		"postgis/postgis:17-3.5",
		postgres.WithDatabase("simplicity"),
		postgres.WithUsername("root"),
		postgres.WithPassword("secret"),
		testcontainers.WithWaitStrategy(
			wait.ForLog("database system is ready to accept connections").
				WithOccurrence(2).
				WithStartupTimeout(60*time.Second)),
	)
	if err != nil {
		log.Fatalf("failed to start postgres container: %s", err)
	}

	pgConnStr, err := pgContainer.ConnectionString(ctx, "sslmode=disable")
	if err != nil {
		log.Fatalf("failed to get postgres connection string: %s", err)
	}

	testDB, err = sql.Open("postgres", pgConnStr)
	if err != nil {
		log.Fatalf("failed to connect to postgres: %s", err)
	}

	// 2. Setup Redis
	redisContainer, err := testcontainers_redis.Run(ctx, "redis:7-alpine")
	if err != nil {
		log.Fatalf("failed to start redis container: %s", err)
	}

	redisUri, err := redisContainer.ConnectionString(ctx)
	if err != nil {
		log.Fatalf("failed to get redis connection string: %s", err)
	}

	// 3. Run Migrations
	runMigrations(testDB)

	// 4. Setup Test Config
	testConfig = util.Config{
		SmtpHost:             "mock",
		DBDriver:             "postgres",
		DBSource:             pgConnStr,
		RedisUrl:             redisUri,
		TokenSymmetricKey:    "12345678901234567890123456789012", // 32 chars
		AccessTokenDuration:  time.Minute * 15,
		RefreshTokenDuration: time.Hour * 24,
		ServerAddress:        "localhost:8080",
		// Mock cloud ops if needed, but for integrated tests we can use the real one if we have access
		// For now, let's just make sure the required ones are there
		R2AccessKeyID:     "test",
		R2SecretAccessKey: "test",
		R2AppBucket:       "test",
		R2PublicDomain:    "test",
		R2API:             "test",
		ResendAPIKey:      "",
		ResendFromEmail:   "",
		ResendName:        "",
	}

	testStore = db.NewStore(testDB)

	// 5. Create Server
	// Note: We might need to mock some services like Mailer if we don't want to actually send emails
	// api.NewServer internally creates a mailer, so we might want to override it.
	gin.SetMode(gin.TestMode)
	testServer, err = api.NewServer(testConfig, testStore)
	if err != nil {
		log.Fatalf("failed to create test server: %s", err)
	}

	// Override Redis in server if needed (NewServer already does it from config)
	opt, _ := redis.ParseURL(redisUri)
	testRedis = redis.NewClient(opt)

	// Run tests
	code := m.Run()

	// Cleanup
	_ = pgContainer.Terminate(ctx)
	_ = redisContainer.Terminate(ctx)

	os.Exit(code)
}

func runMigrations(dbConn *sql.DB) {
	migrationPath := filepath.Join("..", "db", "migration")
	files, err := os.ReadDir(migrationPath)
	if err != nil {
		log.Fatalf("failed to read migration directory: %s", err)
	}

	var upFiles []string
	for _, f := range files {
		if !f.IsDir() && strings.HasSuffix(f.Name(), ".up.sql") {
			upFiles = append(upFiles, f.Name())
		}
	}
	sort.Strings(upFiles)

	for _, fName := range upFiles {
		fullPath := filepath.Join(migrationPath, fName)
		content, err := os.ReadFile(fullPath)
		if err != nil {
			log.Fatalf("failed to read migration file %s: %s", fName, err)
		}

		_, err = dbConn.Exec(string(content))
		if err != nil {
			log.Fatalf("failed to execute migration %s: %s", fName, err)
		}
	}
	log.Println("Migrations applied successfully")
}
