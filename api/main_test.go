package api

import (
	"context"
	"log"
	"os"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	testcontainers_redis "github.com/testcontainers/testcontainers-go/modules/redis"
)

var redisTestClient *redis.Client

func TestMain(m *testing.M) {
	gin.SetMode(gin.TestMode)
	ctx := context.Background()

	redisContainer, err := testcontainers_redis.Run(ctx,
		"redis:7-alpine",
	)
	if err != nil {
		log.Fatalf("failed to start redis container: %s", err)
	}

	// Clean up the container
	defer func() {
		if err := redisContainer.Terminate(ctx); err != nil {
			log.Fatalf("failed to terminate redis container: %s", err)
		}
	}()

	uri, err := redisContainer.ConnectionString(ctx)
	if err != nil {
		log.Fatalf("failed to get redis connection string: %s", err)
	}

	opt, err := redis.ParseURL(uri)
	if err != nil {
		log.Fatalf("failed to parse redis url: %s", err)
	}

	redisTestClient = redis.NewClient(opt)

	// Verify connection
	if err := redisTestClient.Ping(ctx).Err(); err != nil {
		log.Fatalf("failed to ping redis container: %s", err)
	}

	os.Exit(m.Run())
}
