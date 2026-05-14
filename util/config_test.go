package util

import (
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/stretchr/testify/require"
)

func TestLoadConfig(t *testing.T) {
	// Create a temporary directory for the test
	tmpDir, err := os.MkdirTemp("", "config_test")
	require.NoError(t, err)
	defer os.RemoveAll(tmpDir)

	// Create a dummy app.env file
	content := "DB_DRIVER=postgres\nDB_SOURCE=postgresql://root:secret@localhost:5432/simplicity?sslmode=disable\nSERVER_ADDRESS=0.0.0.0:8080\n"
	err = os.WriteFile(filepath.Join(tmpDir, "app.env"), []byte(content), 0644)
	require.NoError(t, err)

	// Test loading the config
	config, err := LoadConfig(tmpDir)
	require.NoError(t, err)
	require.NotEmpty(t, config)
	require.Equal(t, "postgres", config.DBDriver)
	require.Equal(t, "0.0.0.0:8080", config.ServerAddress)
}

func TestLoadConfigFromEnvironmentWithoutFile(t *testing.T) {
	t.Setenv("DB_DRIVER", "postgres")
	t.Setenv("DB_SOURCE", "postgresql://env-user:env-pass@localhost:5432/envdb?sslmode=disable")
	t.Setenv("SERVER_ADDRESS", "127.0.0.1:8080")

	tmpDir, err := os.MkdirTemp("", "config_env_test")
	require.NoError(t, err)
	defer os.RemoveAll(tmpDir)

	config, err := LoadConfig(tmpDir)
	require.NoError(t, err)
	require.Equal(t, "postgres", config.DBDriver)
	require.Equal(t, "127.0.0.1:8080", config.ServerAddress)
}

func TestValidateForServer_AllowsPushWebhookWhenConfigured(t *testing.T) {
	config := Config{
		DBDriver:             "postgres",
		DBSource:             "postgresql://root:secret@localhost:5432/simplicity?sslmode=disable",
		ServerAddress:        "0.0.0.0:8080",
		RedisUrl:             "redis://localhost:6379/0",
		TokenSymmetricKey:    "12345678901234567890123456789012",
		AccessTokenDuration:  time.Minute,
		RefreshTokenDuration: time.Hour,
		R2AccessKeyID:        "access",
		R2SecretAccessKey:    "secret",
		R2AppBucket:          "bucket",
		R2PublicDomain:       "cdn.example.com",
		R2API:                "https://r2.example.com",
		ResendAPIKey:         "resend-key",
		ResendFromEmail:      "noreply@example.com",
		ResendName:           "Simplicity",
		PushDeliveryMode:     "webhook",
		PushWebhookURL:       "https://push.example.com/deliver",
	}

	err := config.ValidateForServer()
	require.NoError(t, err)
}

func TestLoadConfig_ReadsFirebaseBridgeConfig(t *testing.T) {
	t.Setenv("FIREBASE_PROJECT_ID", "simplicity-dev")
	t.Setenv("FIREBASE_CREDENTIALS_FILE", "/secure/firebase-admin.json")
	t.Setenv("FCM_ANDROID_CHANNEL_ID", "simplicity_notifications")

	tmpDir, err := os.MkdirTemp("", "config_firebase_test")
	require.NoError(t, err)
	defer os.RemoveAll(tmpDir)

	config, err := LoadConfig(tmpDir)
	require.NoError(t, err)
	require.Equal(t, "simplicity-dev", config.FirebaseProjectID)
	require.Equal(t, "/secure/firebase-admin.json", config.FirebaseCredentialsFile)
	require.Equal(t, "simplicity_notifications", config.FCMAndroidChannelID)
}
