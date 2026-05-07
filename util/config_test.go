package util

import (
	"os"
	"path/filepath"
	"testing"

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
