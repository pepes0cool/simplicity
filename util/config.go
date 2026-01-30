package util

import (
	"github.com/spf13/viper"
	"time"
)

type Config struct {
	DBDriver             string        `mapstructure:"DB_DRIVER"`
	DBSource             string        `mapstructure:"DB_SOURCE"`
	ServerAddress        string        `mapstructure:"SERVER_ADDRESS"`
	TokenSymmetricKey    string        `mapstructure:"TOKEN_SYMMETRIC_KEY"`
	AccessTokenDuration  time.Duration `mapstructure:"ACCESS_TOKEN_DURATION"`
	MeiliHost            string        `mapstructure:"MEILI_HOST"`
	MeiliAPIKey          string        `mapstructure:"MEILI_MASTER_KEY"`
	RefreshTokenDuration time.Duration `mapstructure:"REFRESH_TOKEN_DURATION"`
	RedisUrl             string        `mapstructure:"REDIS_URL"`
	SmtpSenderName       string        `mapstructure:"EMAIL_SENDER_NAME"`
	SmtpHost             string        `mapstructure:"SMTP_HOST"`
	SmtpPort             int           `mapstructure:"SMTP_PORT"`
	SmtpUsername         string        `mapstructure:"SMTP_USERNAME"`
	SmtpPassword         string        `mapstructure:"SMTP_PASSWORD"`
	ResendAPIKey         string        `mapstructure:"RESEND_API_KEY"`
	ResendFromEmail      string        `mapstructure:"RESEND_FROM_EMAIL"`
	ResendName           string        `mapstructure:"RESEND_NAME"`
	GoogleClientID       string        `mapstructure:"GOOGLE_CLIENT_ID"`
	GoogleClientSecret   string        `mapstructure:"GOOGLE_CLIENT_SECRET"`
	GoogleRedirectURL    string        `mapstructure:"GOOGLE_REDIRECT_URL"`
	ClientURL            string        `mapstructure:"CLIENT_URL"`
}

// LoadConfig reads configuration from file or environment variables.
func LoadConfig(path string) (config Config, err error) {
	viper.AddConfigPath(path)
	viper.SetConfigName("app")
	viper.SetConfigType("env")
	viper.AutomaticEnv()

	err = viper.ReadInConfig()
	if err != nil {
		return
	}

	err = viper.Unmarshal(&config)
	return
}
