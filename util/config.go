package util

import (
	"time"

	"github.com/spf13/viper"
)

type Config struct {
	DBDriver               string        `mapstructure:"DB_DRIVER"`
	DBSource               string        `mapstructure:"DB_SOURCE"`
	DBUser                 string        `mapstructure:"DB_USER"`
	DBPassword             string        `mapstructure:"DB_PASSWORD"`
	DBName                 string        `mapstructure:"DB_NAME"`
	ServerAddress          string        `mapstructure:"SERVER_ADDRESS"`
	TokenSymmetricKey      string        `mapstructure:"TOKEN_SYMMETRIC_KEY"`
	AccessTokenDuration    time.Duration `mapstructure:"ACCESS_TOKEN_DURATION"`
	MeiliHost              string        `mapstructure:"MEILI_HOST"`
	MeiliAPIKey            string        `mapstructure:"MEILI_MASTER_KEY"`
	InferenceServiceURL    string        `mapstructure:"INFERENCE_SERVICE_URL"`
	WorkoutServiceURL      string        `mapstructure:"WORKOUT_SERVICE_URL"`
	WorkoutPublicURL       string        `mapstructure:"WORKOUT_PUBLIC_URL"`
	RefreshTokenDuration   time.Duration `mapstructure:"REFRESH_TOKEN_DURATION"`
	RedisUrl               string        `mapstructure:"REDIS_URL"`
	SmtpSenderName         string        `mapstructure:"EMAIL_SENDER_NAME"`
	SmtpHost               string        `mapstructure:"SMTP_HOST"`
	SmtpPort               int           `mapstructure:"SMTP_PORT"`
	SmtpUsername           string        `mapstructure:"SMTP_USERNAME"`
	SmtpPassword           string        `mapstructure:"SMTP_PASSWORD"`
	ResendAPIKey           string        `mapstructure:"RESEND_API_KEY"`
	ResendFromEmail        string        `mapstructure:"RESEND_FROM_EMAIL"`
	ResendName             string        `mapstructure:"RESEND_NAME"`
	GoogleClientID         string        `mapstructure:"GOOGLE_CLIENT_ID"`
	GoogleClientSecret     string        `mapstructure:"GOOGLE_CLIENT_SECRET"`
	GoogleRedirectURL      string        `mapstructure:"GOOGLE_REDIRECT_URL"`
	ClientURL              string        `mapstructure:"CLIENT_URL"`
	R2TokenValue           string        `mapstructure:"R2_TOKEN_VALUE"`
	R2AccessKeyID          string        `mapstructure:"R2_ACCESS_KEY_ID"`
	R2SecretAccessKey      string        `mapstructure:"R2_SECRET_ACCESS_KEY"`
	R2JurisdictionEndpoint string        `mapstructure:"R2_JURISDICTION_ENDPOINT"`
	R2AppBucket            string        `mapstructure:"R2_APP_BUCKET"`
	R2AccountID            string        `mapstructure:"R2_ACCOUNT_ID"`
	R2PublicDomain         string        `mapstructure:"R2_PUBLIC_DOMAIN"`
	R2API                  string        `mapstructure:"R2_API"`
}

// LoadConfig reads configuration from file or environment variables.
func LoadConfig(path string) (config Config, err error) {
	viper.AddConfigPath(path)
	viper.SetConfigName("app")
	viper.SetConfigType("env")
	viper.AutomaticEnv()

	err = viper.ReadInConfig()
	if err != nil {
		if _, ok := err.(viper.ConfigFileNotFoundError); !ok {
			return
		}
	}

	err = viper.Unmarshal(&config)
	return
}
