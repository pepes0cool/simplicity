package api

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
	"unicode"

	"github.com/pepes0cool/simplicity/util"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
	"github.com/redis/go-redis/v9"
	"golang.org/x/oauth2"
	"golang.org/x/oauth2/google"
)

const googleOAuthClientURLCookie = "google_oauth_client_url"

func (server *Server) googleConfig() *oauth2.Config {
	return &oauth2.Config{
		ClientID:     server.util.config.GoogleClientID,
		ClientSecret: server.util.config.GoogleClientSecret,
		Endpoint:     google.Endpoint,
		RedirectURL:  server.util.config.GoogleRedirectURL,
		Scopes: []string{
			"openid",
			"email",
			"profile",
		},
	}
}

func validateClientBaseURL(raw string) (string, error) {
	if raw == "" {
		return "", errors.New("client url is required")
	}
	u, err := url.Parse(raw)
	if err != nil {
		return "", err
	}
	if u.Scheme == "" {
		return "", errors.New("client url must include a scheme")
	}
	if u.Host == "" {
		return "", errors.New("client url must include a host")
	}
	u.Path = ""
	u.RawPath = ""
	u.RawQuery = ""
	u.Fragment = ""
	return u.String(), nil
}

func (server *Server) resolveClientBaseURL(c *gin.Context) (string, error) {
	configuredBase := strings.TrimSpace(server.util.config.ClientURL)
	if configuredBase != "" {
		normalizedConfigured, err := validateClientBaseURL(configuredBase)
		if err != nil {
			return "", err
		}
		configuredBase = normalizedConfigured
	}

	if requested := c.Query("client_url"); requested != "" {
		normalizedRequested, err := validateClientBaseURL(requested)
		if err != nil {
			return "", err
		}
		if configuredBase != "" && normalizedRequested != configuredBase {
			return "", fmt.Errorf("client url does not match configured client url")
		}
		return normalizedRequested, nil
	}

	if configuredBase == "" {
		return "", errors.New("client url is not configured")
	}
	return configuredBase, nil
}

func (server *Server) clientRedirectURL(base, path string, params map[string]string) string {
	u, _ := url.Parse(base)
	u.Path = path
	frag := url.Values{}
	for k, v := range params {
		if v != "" {
			frag.Set(k, v)
		}
	}
	u.Fragment = frag.Encode()
	return u.String()
}

func (server *Server) createAndStoreAuthSession(ctx context.Context, user db.User) (string, string, error) {
	accessToken, err := server.tokenMaker.CreateToken(token2.NewUserPayload(user), server.util.config.AccessTokenDuration)
	if err != nil {
		return "", "", err
	}

	refreshToken, _, err := server.tokenMaker.CreateRefreshToken(server.util.config.RefreshTokenDuration, user.ID)
	if err != nil {
		return "", "", err
	}

	if err := server.storeCurrentRefreshToken(ctx, user.ID, refreshToken); err != nil {
		return "", "", err
	}

	return accessToken, refreshToken, nil
}

func isSecureRequest(c *gin.Context) bool {
	if c.Request.TLS != nil {
		return true
	}
	return c.GetHeader("X-Forwarded-Proto") == "https"
}

// GoogleLogin GET /auth/google/login
func (server *Server) GoogleLogin(c *gin.Context) {
	clientBaseURL, err := server.resolveClientBaseURL(c)
	if err != nil {
		writeCatalogError(c, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("client_url"))
		return
	}

	state := util.RandomString(32)
	secureCookie := isSecureRequest(c)
	c.SetCookie("google_oauth_state", state, 600, "/", "", secureCookie, true)
	c.SetCookie(googleOAuthClientURLCookie, clientBaseURL, 600, "/", "", secureCookie, true)
	url := server.googleConfig().AuthCodeURL(state, oauth2.AccessTypeOffline)
	c.Redirect(http.StatusTemporaryRedirect, url)
}

type GoogleUser struct {
	ID            string `json:"id"`
	Email         string `json:"email"`
	VerifiedEmail bool   `json:"verified_email"`
	Name          string `json:"name"`
	GivenName     string `json:"given_name"`
	FamilyName    string `json:"family_name"`
	Picture       string `json:"picture"`
}

func sanitizeGoogleEmail(email string) string {
	return strings.ToLower(strings.TrimSpace(email))
}

func sanitizeGoogleName(name string) string {
	name = strings.TrimSpace(name)
	if name == "" {
		return ""
	}

	var builder strings.Builder
	builder.Grow(len(name))
	lastWasSpace := false
	for _, r := range name {
		if r == unicode.ReplacementChar || unicode.IsControl(r) {
			if !lastWasSpace {
				builder.WriteRune(' ')
				lastWasSpace = true
			}
			continue
		}
		if unicode.IsSpace(r) {
			if !lastWasSpace {
				builder.WriteRune(' ')
				lastWasSpace = true
			}
			continue
		}
		builder.WriteRune(r)
		lastWasSpace = false
	}
	return strings.TrimSpace(builder.String())
}

// GoogleCallback GET /auth/google/callback
func (server *Server) GoogleCallback(c *gin.Context) {
	state := c.Query("state")
	code := c.Query("code")
	cookieState, err := c.Cookie("google_oauth_state")
	clientBaseURL, clientErr := c.Cookie(googleOAuthClientURLCookie)
	if clientErr != nil || clientBaseURL == "" {
		clientBaseURL = server.util.config.ClientURL
	}
	if normalized, normalizeErr := validateClientBaseURL(clientBaseURL); normalizeErr == nil {
		clientBaseURL = normalized
	}
	if err != nil || cookieState != state {
		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"error": "invalid_oauth_state",
		}))
		return
	}
	googleConfig := server.googleConfig()

	// Exchange code for token
	token, err := googleConfig.Exchange(context.Background(), code)
	if err != nil {
		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"error": "google_exchange_failed",
		}))
		return
	}
	client := &http.Client{Timeout: 5 * time.Second}
	resp, err := client.Get(
		"https://www.googleapis.com/oauth2/v2/userinfo?access_token=" + token.AccessToken,
	)
	if err != nil {
		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"error": "google_userinfo_failed",
		}))
		return
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"error": "google_response_read_failed",
		}))
		return
	}

	var googleUser GoogleUser
	err = json.Unmarshal(body, &googleUser)
	if err != nil {
		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"error": "invalid_google_response",
		}))
		return
	}
	if !googleUser.VerifiedEmail {
		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"error": "google_email_not_verified",
		}))
		return
	}

	googleUser.Email = sanitizeGoogleEmail(googleUser.Email)
	googleUser.GivenName = sanitizeGoogleName(googleUser.GivenName)
	googleUser.FamilyName = sanitizeGoogleName(googleUser.FamilyName)

	user, err := server.store.GetUserByMail(c, googleUser.Email)

	if err == sql.ErrNoRows {
		signupToken, err := token2.CreateGoogleSignupToken(
			server.util.config.TokenSymmetricKey,
			googleUser.Email,
			googleUser.ID,
			googleUser.GivenName,
			googleUser.FamilyName,
			10*time.Minute,
		)
		if err != nil {
			c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
				"error": "cannot_create_signup_token",
			}))
			return
		}

		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"signup_token": signupToken,
			"email":        googleUser.Email,
			"first_name":   googleUser.GivenName,
			"last_name":    googleUser.FamilyName,
		}))
		return
	} else if err != nil {
		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"error": "user_lookup_failed",
		}))
		return
	}

	accessToken, refreshToken, err := server.createAndStoreAuthSession(c, user)
	if err != nil {
		c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
			"error": "cannot_create_session",
		}))
		return
	}

	c.Redirect(http.StatusTemporaryRedirect, server.clientRedirectURL(clientBaseURL, "/auth/sso", map[string]string{
		"token":         accessToken,
		"refresh_token": refreshToken,
	}))
}

type CreateUserGoogleRequest struct {
	SignupToken string        `json:"signup_token" binding:"required"`
	FirstName   string        `json:"first_name" binding:"required"`
	LastName    string        `json:"last_name" binding:"required"`
	Gender      string        `json:"gender" binding:"required"`
	DateOfBirth time.Time     `json:"date_of_birth" binding:"required"`
	HeightCm    float64       `json:"height_cm" binding:"required"`
	WeightKg    float64       `json:"weight_kg" binding:"required"`
	Goals       []db.UserGoal `json:"goals" binding:"required"`
	ActiveType  db.ActiveType `json:"active_type" binding:"required"`
	Location    string        `json:"location"`
}

type GoogleSignupOTPVerifyRequest struct {
	SignupToken string `json:"signup_token" binding:"required"`
	OTP         string `json:"otp" binding:"required,len=6"`
}

type GoogleRegistrationCache struct {
	OTP      string                  `json:"otp"`
	UserData CreateUserGoogleRequest `json:"user_data"`
}

func googleSignupOTPKey(email string) string {
	return "google_signup_otp:" + strings.ToLower(strings.TrimSpace(email))
}

func (server *Server) RequestGoogleSignupOTP(c *gin.Context) {
	var req CreateUserGoogleRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	claims, err := token2.VerifyGoogleSignupToken(
		server.util.config.TokenSymmetricKey,
		req.SignupToken,
	)
	if err != nil {
		writeCatalogError(c, http.StatusBadRequest, "GOOGLE_SIGNUP_TOKEN_INVALID", "Google sign-up session is invalid. Please start again.")
		return
	}

	_, err = server.store.GetUserByMail(c, claims.Email)
	if err == nil {
		writeCatalogError(c, http.StatusConflict, "SIGNUP_EMAIL_ALREADY_REGISTERED", "This email is already registered.", withField("email"))
		return
	}
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		writeCatalogError(c, http.StatusInternalServerError, "SIGNUP_OTP_SEND_FAILED", "Unable to send the verification code right now.", withRetryable(true))
		return
	}

	activeType, err := util.NormalizeActiveType(req.ActiveType)
	if err != nil {
		c.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	goals, err := util.NormalizeGoals(req.Goals)
	if err != nil {
		c.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	req.ActiveType = activeType
	req.Goals = goals

	otp := util.RandomOTP()
	cacheData := GoogleRegistrationCache{
		OTP:      otp,
		UserData: req,
	}
	jsonData, err := json.Marshal(cacheData)
	if err != nil {
		c.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	redisKey := googleSignupOTPKey(claims.Email)
	if err := server.Cloud.redis.Set(c, redisKey, jsonData, 10*time.Minute).Err(); err != nil {
		writeCatalogError(c, http.StatusInternalServerError, "SIGNUP_OTP_SEND_FAILED", "Unable to send the verification code right now.", withRetryable(true))
		return
	}

	if err := server.sendSignupOTPEmail(req.FirstName, claims.Email, otp); err != nil {
		server.Cloud.redis.Del(c, redisKey)
		writeCatalogError(c, http.StatusInternalServerError, "SIGNUP_OTP_SEND_FAILED", "Unable to send the verification code right now.", withRetryable(true))
		return
	}

	c.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "OTP sent to your email. Please verify to complete registration.",
	})
}

func (server *Server) VerifyGoogleSignupOTP(c *gin.Context) {
	var req GoogleSignupOTPVerifyRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	claims, err := token2.VerifyGoogleSignupToken(
		server.util.config.TokenSymmetricKey,
		req.SignupToken,
	)
	if err != nil {
		writeCatalogError(c, http.StatusBadRequest, "GOOGLE_SIGNUP_TOKEN_INVALID", "Google sign-up session is invalid. Please start again.")
		return
	}

	redisKey := googleSignupOTPKey(claims.Email)
	val, err := server.Cloud.redis.Get(c, redisKey).Result()
	if errors.Is(err, redis.Nil) {
		writeCatalogError(c, http.StatusUnauthorized, "OTP_EXPIRED", "Verification code has expired.", withField("otp"))
		return
	} else if err != nil {
		c.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	var cachedData GoogleRegistrationCache
	if err := json.Unmarshal([]byte(val), &cachedData); err != nil {
		writeCatalogError(c, http.StatusInternalServerError, "SIGNUP_ACCOUNT_CREATION_FAILED", "Unable to create your account right now.", withRetryable(true))
		return
	}
	if cachedData.OTP != req.OTP {
		writeCatalogError(c, http.StatusUnauthorized, "OTP_INVALID", "Verification code is invalid.", withField("otp"))
		return
	}
	if cachedData.UserData.SignupToken != req.SignupToken {
		writeCatalogError(c, http.StatusBadRequest, "GOOGLE_SIGNUP_TOKEN_INVALID", "Google sign-up session is invalid. Please start again.")
		return
	}

	userData := cachedData.UserData
	user, err := server.store.CreateUser(c, db.CreateUserParams{
		Email:       claims.Email,
		FirstName:   userData.FirstName,
		LastName:    userData.LastName,
		Gender:      userData.Gender,
		DateOfBirth: userData.DateOfBirth,
		HeightCm:    userData.HeightCm,
		WeightKg:    userData.WeightKg,
		Role:        db.UserRoleUSER,
		Goals:       userData.Goals,
		ActiveType:  userData.ActiveType,
	})
	if err != nil {
		if isUniqueViolation(err) {
			server.Cloud.redis.Del(c, redisKey)
			writeCatalogError(c, http.StatusConflict, "SIGNUP_EMAIL_ALREADY_REGISTERED", "This email is already registered.", withField("email"))
			return
		}
		writeCatalogError(c, http.StatusInternalServerError, "GOOGLE_SIGNUP_FAILED", "Unable to complete Google sign-up right now.", withRetryable(true))
		return
	}

	server.Cloud.redis.Del(c, redisKey)
	server.notifyWelcomeUser(c, user)
	accessToken, refreshToken, err := server.createAndStoreAuthSession(c, user)
	if err != nil {
		writeCatalogError(c, http.StatusInternalServerError, "GOOGLE_SIGNUP_FAILED", "Unable to complete Google sign-up right now.", withRetryable(true))
		return
	}

	c.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "User created with Google successfully",
		Data: map[string]interface{}{
			"user":          NewUserResponse(user),
			"token":         accessToken,
			"refresh_token": refreshToken,
		},
	})
}

func (server *Server) CreateUserGoogle(c *gin.Context) {
	var req CreateUserGoogleRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	claims, err := token2.VerifyGoogleSignupToken(
		server.util.config.TokenSymmetricKey,
		req.SignupToken,
	)
	if err != nil {
		writeCatalogError(c, http.StatusBadRequest, "GOOGLE_SIGNUP_TOKEN_INVALID", "Google sign-up session is invalid. Please start again.")
		return
	}
	email := claims.Email
	//googleID := claims.GoogleID
	activeType, err := util.NormalizeActiveType(req.ActiveType)
	if err != nil {
		c.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	goals, err := util.NormalizeGoals(req.Goals)
	if err != nil {
		c.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	user, err := server.store.CreateUser(c, db.CreateUserParams{
		Email:       email,
		FirstName:   req.FirstName,
		LastName:    req.LastName,
		Gender:      req.Gender,
		DateOfBirth: req.DateOfBirth,
		HeightCm:    req.HeightCm,
		WeightKg:    req.WeightKg,
		Role:        db.UserRoleUSER,
		Goals:       goals,
		ActiveType:  activeType,
	})
	if err != nil {
		if isUniqueViolation(err) {
			writeCatalogError(c, http.StatusConflict, "SIGNUP_EMAIL_ALREADY_REGISTERED", "This email is already registered.", withField("email"))
			return
		}
		writeCatalogError(c, http.StatusInternalServerError, "GOOGLE_SIGNUP_FAILED", "Unable to complete Google sign-up right now.", withRetryable(true))
		return
	}
	server.notifyWelcomeUser(c, user)
	accessToken, refreshToken, err := server.createAndStoreAuthSession(c, user)
	if err != nil {
		writeCatalogError(c, http.StatusInternalServerError, "GOOGLE_SIGNUP_FAILED", "Unable to complete Google sign-up right now.", withRetryable(true))
		return
	}

	c.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Message: "User created with Google successfully",
		Data: map[string]interface{}{
			"user":          NewUserResponse(user),
			"token":         accessToken,
			"refresh_token": refreshToken,
		},
	})
}
