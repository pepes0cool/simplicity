package util

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/spf13/viper"
)

type Config struct {
	DBDriver                  string        `mapstructure:"DB_DRIVER"`
	DBSource                  string        `mapstructure:"DB_SOURCE"`
	DBUser                    string        `mapstructure:"DB_USER"`
	DBPassword                string        `mapstructure:"DB_PASSWORD"`
	DBName                    string        `mapstructure:"DB_NAME"`
	ServerAddress             string        `mapstructure:"SERVER_ADDRESS"`
	TokenSymmetricKey         string        `mapstructure:"TOKEN_SYMMETRIC_KEY"`
	AccessTokenDuration       time.Duration `mapstructure:"ACCESS_TOKEN_DURATION"`
	MeiliHost                 string        `mapstructure:"MEILI_HOST"`
	MeiliAPIKey               string        `mapstructure:"MEILI_MASTER_KEY"`
	InferenceServiceURL       string        `mapstructure:"INFERENCE_SERVICE_URL"`
	WorkoutServiceURL         string        `mapstructure:"WORKOUT_SERVICE_URL"`
	WorkoutPublicURL          string        `mapstructure:"WORKOUT_PUBLIC_URL"`
	RefreshTokenDuration      time.Duration `mapstructure:"REFRESH_TOKEN_DURATION"`
	RedisUrl                  string        `mapstructure:"REDIS_URL"`
	SmtpSenderName            string        `mapstructure:"EMAIL_SENDER_NAME"`
	SmtpHost                  string        `mapstructure:"SMTP_HOST"`
	SmtpPort                  int           `mapstructure:"SMTP_PORT"`
	SmtpUsername              string        `mapstructure:"SMTP_USERNAME"`
	SmtpPassword              string        `mapstructure:"SMTP_PASSWORD"`
	ResendAPIKey              string        `mapstructure:"RESEND_API_KEY"`
	ResendFromEmail           string        `mapstructure:"RESEND_FROM_EMAIL"`
	ResendName                string        `mapstructure:"RESEND_NAME"`
	GoogleClientID            string        `mapstructure:"GOOGLE_CLIENT_ID"`
	GoogleClientSecret        string        `mapstructure:"GOOGLE_CLIENT_SECRET"`
	GoogleRedirectURL         string        `mapstructure:"GOOGLE_REDIRECT_URL"`
	ClientURL                 string        `mapstructure:"CLIENT_URL"`
	R2TokenValue              string        `mapstructure:"R2_TOKEN_VALUE"`
	R2AccessKeyID             string        `mapstructure:"R2_ACCESS_KEY_ID"`
	R2SecretAccessKey         string        `mapstructure:"R2_SECRET_ACCESS_KEY"`
	R2JurisdictionEndpoint    string        `mapstructure:"R2_JURISDICTION_ENDPOINT"`
	R2AppBucket               string        `mapstructure:"R2_APP_BUCKET"`
	R2AccountID               string        `mapstructure:"R2_ACCOUNT_ID"`
	R2PublicDomain            string        `mapstructure:"R2_PUBLIC_DOMAIN"`
	R2API                     string        `mapstructure:"R2_API"`
	EnableStartupSeed         bool          `mapstructure:"ENABLE_STARTUP_SEED"`
	EnablePersonalizationCron bool          `mapstructure:"ENABLE_PERSONALIZATION_CRON"`
	VNPayTmnCode              string        `mapstructure:"VNPAY_TMN_CODE"`
	VNPayHashSecret           string        `mapstructure:"VNPAY_HASH_SECRET"`
	VNPayUrl                  string        `mapstructure:"VNPAY_URL"`
	VNPayReturnUrl            string        `mapstructure:"VNPAY_RETURN_URL"`
	PushDeliveryMode          string        `mapstructure:"PUSH_DELIVERY_MODE"`
	PushWebhookURL            string        `mapstructure:"PUSH_WEBHOOK_URL"`
	PushWebhookAuthToken      string        `mapstructure:"PUSH_WEBHOOK_AUTH_TOKEN"`
	PushWebhookTimeout        time.Duration `mapstructure:"PUSH_WEBHOOK_TIMEOUT"`
	FirebaseProjectID         string        `mapstructure:"FIREBASE_PROJECT_ID"`
	FirebaseCredentialsFile   string        `mapstructure:"FIREBASE_CREDENTIALS_FILE"`
	FCMAndroidChannelID       string        `mapstructure:"FCM_ANDROID_CHANNEL_ID"`
	PayOSClientID             string        `mapstructure:"PAYOS_CLIENT_ID"`
	PayOSAPIKey               string        `mapstructure:"PAYOS_API_KEY"`
	PayOSChecksumKey          string        `mapstructure:"PAYOS_CHECKSUM_KEY"`
	PayOSWebhookURL           string        `mapstructure:"PAYOS_WEBHOOK_URL"`
	PayOSReturnURL            string        `mapstructure:"PAYOS_RETURN_URL"`
	PayOSCancelURL            string        `mapstructure:"PAYOS_CANCEL_URL"`
}

// LoadConfig reads configuration from file or environment variables.
func LoadConfig(path string) (config Config, err error) {
	v := viper.New()
	v.SetConfigFile(filepath.Join(path, "app.env"))
	v.SetConfigType("env")
	v.AutomaticEnv()

	// Personalization cron is enabled by default; set ENABLE_PERSONALIZATION_CRON=false to disable.
	v.SetDefault("ENABLE_PERSONALIZATION_CRON", true)

	if err = v.ReadInConfig(); err != nil {
		var configNotFound viper.ConfigFileNotFoundError
		if !errors.As(err, &configNotFound) && !os.IsNotExist(err) {
			return config, err
		}
	}

	keys := []string{
		"DB_DRIVER", "DB_SOURCE", "DB_USER", "DB_PASSWORD", "DB_NAME",
		"DB_HOST", "DB_PORT", "SERVER_ADDRESS", "TOKEN_SYMMETRIC_KEY",
		"ACCESS_TOKEN_DURATION", "REFRESH_TOKEN_DURATION", "MEILI_HOST",
		"MEILI_MASTER_KEY", "INFERENCE_SERVICE_URL", "WORKOUT_SERVICE_URL",
		"WORKOUT_PUBLIC_URL", "REDIS_URL", "EMAIL_SENDER_NAME", "SMTP_HOST",
		"SMTP_PORT", "SMTP_USERNAME", "SMTP_PASSWORD", "RESEND_API_KEY",
		"RESEND_FROM_EMAIL", "RESEND_NAME", "GOOGLE_CLIENT_ID",
		"GOOGLE_CLIENT_SECRET", "GOOGLE_REDIRECT_URL", "CLIENT_URL",
		"R2_TOKEN_VALUE", "R2_ACCESS_KEY_ID", "R2_SECRET_ACCESS_KEY",
		"R2_JURISDICTION_ENDPOINT", "R2_APP_BUCKET", "R2_ACCOUNT_ID",
		"R2_PUBLIC_DOMAIN", "R2_API", "ENABLE_STARTUP_SEED", "ENABLE_PERSONALIZATION_CRON",
		"VNPAY_TMN_CODE", "VNPAY_HASH_SECRET", "VNPAY_URL", "VNPAY_RETURN_URL",
		"PUSH_DELIVERY_MODE", "PUSH_WEBHOOK_URL", "PUSH_WEBHOOK_AUTH_TOKEN",
		"PUSH_WEBHOOK_TIMEOUT", "FIREBASE_PROJECT_ID",
		"FIREBASE_CREDENTIALS_FILE", "FCM_ANDROID_CHANNEL_ID",
		"PAYOS_CLIENT_ID", "PAYOS_API_KEY", "PAYOS_CHECKSUM_KEY", "PAYOS_WEBHOOK_URL", "PAYOS_RETURN_URL", "PAYOS_CANCEL_URL",
	}
	for _, key := range keys {
		_ = v.BindEnv(key)
	}

	config = Config{
		DBDriver:                  v.GetString("DB_DRIVER"),
		DBSource:                  v.GetString("DB_SOURCE"),
		ServerAddress:             v.GetString("SERVER_ADDRESS"),
		TokenSymmetricKey:         v.GetString("TOKEN_SYMMETRIC_KEY"),
		AccessTokenDuration:       v.GetDuration("ACCESS_TOKEN_DURATION"),
		MeiliHost:                 v.GetString("MEILI_HOST"),
		MeiliAPIKey:               v.GetString("MEILI_MASTER_KEY"),
		InferenceServiceURL:       v.GetString("INFERENCE_SERVICE_URL"),
		WorkoutServiceURL:         v.GetString("WORKOUT_SERVICE_URL"),
		WorkoutPublicURL:          v.GetString("WORKOUT_PUBLIC_URL"),
		RefreshTokenDuration:      v.GetDuration("REFRESH_TOKEN_DURATION"),
		RedisUrl:                  v.GetString("REDIS_URL"),
		SmtpSenderName:            v.GetString("EMAIL_SENDER_NAME"),
		SmtpHost:                  v.GetString("SMTP_HOST"),
		SmtpPort:                  v.GetInt("SMTP_PORT"),
		SmtpUsername:              v.GetString("SMTP_USERNAME"),
		SmtpPassword:              v.GetString("SMTP_PASSWORD"),
		ResendAPIKey:              v.GetString("RESEND_API_KEY"),
		ResendFromEmail:           v.GetString("RESEND_FROM_EMAIL"),
		ResendName:                v.GetString("RESEND_NAME"),
		GoogleClientID:            v.GetString("GOOGLE_CLIENT_ID"),
		GoogleClientSecret:        v.GetString("GOOGLE_CLIENT_SECRET"),
		GoogleRedirectURL:         v.GetString("GOOGLE_REDIRECT_URL"),
		ClientURL:                 v.GetString("CLIENT_URL"),
		R2TokenValue:              v.GetString("R2_TOKEN_VALUE"),
		R2AccessKeyID:             v.GetString("R2_ACCESS_KEY_ID"),
		R2SecretAccessKey:         v.GetString("R2_SECRET_ACCESS_KEY"),
		R2JurisdictionEndpoint:    v.GetString("R2_JURISDICTION_ENDPOINT"),
		R2AppBucket:               v.GetString("R2_APP_BUCKET"),
		R2AccountID:               v.GetString("R2_ACCOUNT_ID"),
		R2PublicDomain:            v.GetString("R2_PUBLIC_DOMAIN"),
		R2API:                     v.GetString("R2_API"),
		EnableStartupSeed:         v.GetBool("ENABLE_STARTUP_SEED"),
		EnablePersonalizationCron: v.GetBool("ENABLE_PERSONALIZATION_CRON"),
		VNPayTmnCode:              v.GetString("VNPAY_TMN_CODE"),
		VNPayHashSecret:           v.GetString("VNPAY_HASH_SECRET"),
		VNPayUrl:                  v.GetString("VNPAY_URL"),
		VNPayReturnUrl:            v.GetString("VNPAY_RETURN_URL"),
		PushDeliveryMode:          v.GetString("PUSH_DELIVERY_MODE"),
		PushWebhookURL:            v.GetString("PUSH_WEBHOOK_URL"),
		PushWebhookAuthToken:      v.GetString("PUSH_WEBHOOK_AUTH_TOKEN"),
		PushWebhookTimeout:        v.GetDuration("PUSH_WEBHOOK_TIMEOUT"),
		FirebaseProjectID:         v.GetString("FIREBASE_PROJECT_ID"),
		FirebaseCredentialsFile:   v.GetString("FIREBASE_CREDENTIALS_FILE"),
		FCMAndroidChannelID:       v.GetString("FCM_ANDROID_CHANNEL_ID"),
		PayOSClientID:             v.GetString("PAYOS_CLIENT_ID"),
		PayOSAPIKey:               v.GetString("PAYOS_API_KEY"),
		PayOSChecksumKey:          v.GetString("PAYOS_CHECKSUM_KEY"),
		PayOSWebhookURL:           v.GetString("PAYOS_WEBHOOK_URL"),
		PayOSReturnURL:            v.GetString("PAYOS_RETURN_URL"),
		PayOSCancelURL:            v.GetString("PAYOS_CANCEL_URL"),
	}
	return config, nil
}

func (config Config) ValidateForServer() error {
	missing := make([]string, 0)
	require := func(value, key string) {
		if strings.TrimSpace(value) == "" {
			missing = append(missing, key)
		}
	}

	require(config.DBDriver, "DB_DRIVER")
	require(config.DBSource, "DB_SOURCE")
	require(config.ServerAddress, "SERVER_ADDRESS")
	require(config.RedisUrl, "REDIS_URL")
	require(config.TokenSymmetricKey, "TOKEN_SYMMETRIC_KEY")
	require(config.R2AccessKeyID, "R2_ACCESS_KEY_ID")
	require(config.R2SecretAccessKey, "R2_SECRET_ACCESS_KEY")
	require(config.R2AppBucket, "R2_APP_BUCKET")
	require(config.R2PublicDomain, "R2_PUBLIC_DOMAIN")
	require(config.R2API, "R2_API")

	if len(missing) > 0 {
		return fmt.Errorf("missing required config: %s", strings.Join(missing, ", "))
	}
	if len(config.TokenSymmetricKey) < 32 {
		return fmt.Errorf("TOKEN_SYMMETRIC_KEY must be at least 32 characters")
	}
	if config.AccessTokenDuration <= 0 {
		return fmt.Errorf("ACCESS_TOKEN_DURATION must be greater than 0")
	}
	if config.RefreshTokenDuration <= 0 {
		return fmt.Errorf("REFRESH_TOKEN_DURATION must be greater than 0")
	}

	hasResend := strings.TrimSpace(config.ResendAPIKey) != "" ||
		strings.TrimSpace(config.ResendFromEmail) != "" ||
		strings.TrimSpace(config.ResendName) != ""
	hasSMTP := strings.TrimSpace(config.SmtpHost) != "" ||
		config.SmtpPort != 0 ||
		strings.TrimSpace(config.SmtpUsername) != "" ||
		strings.TrimSpace(config.SmtpPassword) != "" ||
		strings.TrimSpace(config.SmtpSenderName) != ""
	if !hasResend && !hasSMTP && config.SmtpHost != "mock" {
		return fmt.Errorf("email sender is not configured; set RESEND_* or SMTP_* variables")
	}
	if hasResend {
		missingResend := make([]string, 0)
		requireResend := func(value, key string) {
			if strings.TrimSpace(value) == "" {
				missingResend = append(missingResend, key)
			}
		}
		requireResend(config.ResendAPIKey, "RESEND_API_KEY")
		requireResend(config.ResendFromEmail, "RESEND_FROM_EMAIL")
		requireResend(config.ResendName, "RESEND_NAME")
		if len(missingResend) > 0 {
			return fmt.Errorf("incomplete Resend config: %s", strings.Join(missingResend, ", "))
		}
	}
	if hasSMTP && config.SmtpHost != "mock" {
		missingSMTP := make([]string, 0)
		requireSMTP := func(ok bool, key string) {
			if !ok {
				missingSMTP = append(missingSMTP, key)
			}
		}
		requireSMTP(strings.TrimSpace(config.SmtpHost) != "", "SMTP_HOST")
		requireSMTP(config.SmtpPort > 0, "SMTP_PORT")
		requireSMTP(strings.TrimSpace(config.SmtpUsername) != "", "SMTP_USERNAME")
		requireSMTP(strings.TrimSpace(config.SmtpPassword) != "", "SMTP_PASSWORD")
		requireSMTP(strings.TrimSpace(config.SmtpSenderName) != "", "EMAIL_SENDER_NAME")
		if len(missingSMTP) > 0 {
			return fmt.Errorf("incomplete SMTP config: %s", strings.Join(missingSMTP, ", "))
		}
	}

	hasGoogle := strings.TrimSpace(config.GoogleClientID) != "" ||
		strings.TrimSpace(config.GoogleClientSecret) != "" ||
		strings.TrimSpace(config.GoogleRedirectURL) != "" ||
		strings.TrimSpace(config.ClientURL) != ""
	if hasGoogle {
		missingGoogle := make([]string, 0)
		requireGoogle := func(value, key string) {
			if strings.TrimSpace(value) == "" {
				missingGoogle = append(missingGoogle, key)
			}
		}
		requireGoogle(config.GoogleClientID, "GOOGLE_CLIENT_ID")
		requireGoogle(config.GoogleClientSecret, "GOOGLE_CLIENT_SECRET")
		requireGoogle(config.GoogleRedirectURL, "GOOGLE_REDIRECT_URL")
		requireGoogle(config.ClientURL, "CLIENT_URL")
		if len(missingGoogle) > 0 {
			return fmt.Errorf("incomplete Google OAuth config: %s", strings.Join(missingGoogle, ", "))
		}
	}

	pushMode := strings.ToLower(strings.TrimSpace(config.PushDeliveryMode))
	switch pushMode {
	case "", "disabled", "log":
	case "webhook":
		if strings.TrimSpace(config.PushWebhookURL) == "" {
			return fmt.Errorf("PUSH_WEBHOOK_URL is required when PUSH_DELIVERY_MODE=webhook")
		}
	default:
		return fmt.Errorf("unsupported PUSH_DELIVERY_MODE: %s", config.PushDeliveryMode)
	}

	return nil
}
