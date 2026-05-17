package api

import (
	"bytes"
	"context"
	"crypto/tls"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	"github.com/stretchr/testify/require"
	"golang.org/x/oauth2"
	"golang.org/x/oauth2/google"
)

func TestServer_googleConfig(t *testing.T) {
	config := util.Config{
		GoogleClientID:     "client-id",
		GoogleClientSecret: "client-secret",
		GoogleRedirectURL:  "https://example.com/callback",
	}
	server := &Server{
		util: &Util{
			config: config,
		},
	}

	want := &oauth2.Config{
		ClientID:     config.GoogleClientID,
		ClientSecret: config.GoogleClientSecret,
		Endpoint:     google.Endpoint,
		RedirectURL:  config.GoogleRedirectURL,
		Scopes: []string{
			"openid",
			"email",
			"profile",
		},
	}

	t.Run("Valid Config", func(t *testing.T) {
		if got := server.googleConfig(); !reflect.DeepEqual(got, want) {
			t.Errorf("Server.googleConfig() = %v, want %v", got, want)
		}
	})
}

func Test_validateClientBaseURL(t *testing.T) {
	type args struct {
		raw string
	}
	tests := []struct {
		name    string
		args    args
		want    string
		wantErr bool
	}{
		{
			name:    "Valid URL",
			args:    args{raw: "https://example.com/some/path?query=1"},
			want:    "https://example.com",
			wantErr: false,
		},
		{
			name:    "Valid URL with Port",
			args:    args{raw: "http://localhost:3000"},
			want:    "http://localhost:3000",
			wantErr: false,
		},
		{
			name:    "Missing Scheme",
			args:    args{raw: "example.com"},
			want:    "",
			wantErr: true,
		},
		{
			name:    "Empty URL",
			args:    args{raw: ""},
			want:    "",
			wantErr: true,
		},
		{
			name:    "Invalid URL",
			args:    args{raw: "::invalid"},
			want:    "",
			wantErr: true,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := validateClientBaseURL(tt.args.raw)
			if (err != nil) != tt.wantErr {
				t.Fatalf("validateClientBaseURL() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if got != tt.want {
				t.Errorf("validateClientBaseURL() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_resolveClientBaseURL(t *testing.T) {
	config := util.Config{
		ClientURL: "https://default.com",
	}
	server := &Server{
		util: &Util{
			config: config,
		},
	}

	tests := []struct {
		name    string
		query   string
		want    string
		wantErr bool
	}{
		{
			name:    "From Query",
			query:   "https://client.com",
			want:    "",
			wantErr: true,
		},
		{
			name:    "From Default Config",
			query:   "",
			want:    "https://default.com",
			wantErr: false,
		},
		{
			name:    "Invalid Query URL",
			query:   "invalid",
			want:    "",
			wantErr: true,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			c, _ := gin.CreateTestContext(httptest.NewRecorder())
			if tt.query != "" {
				c.Request = httptest.NewRequest(http.MethodGet, "/?client_url="+tt.query, nil)
			} else {
				c.Request = httptest.NewRequest(http.MethodGet, "/", nil)
			}

			got, err := server.resolveClientBaseURL(c)
			if (err != nil) != tt.wantErr {
				t.Fatalf("Server.resolveClientBaseURL() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if got != tt.want {
				t.Errorf("Server.resolveClientBaseURL() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_clientRedirectURL(t *testing.T) {
	type args struct {
		base   string
		path   string
		params map[string]string
	}
	tests := []struct {
		name string
		args args
		want string
	}{
		{
			name: "Basic redirect with params",
			args: args{
				base: "https://example.com",
				path: "/auth/sso",
				params: map[string]string{
					"token": "abc",
					"error": "",
				},
			},
			want: "https://example.com/auth/sso#token=abc",
		},
		{
			name: "Redirect with multiple params",
			args: args{
				base: "http://localhost:3000",
				path: "/callback",
				params: map[string]string{
					"status": "success",
					"user":   "test",
				},
			},
			want: "http://localhost:3000/callback#status=success&user=test",
		},
	}
	server := &Server{}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := server.clientRedirectURL(tt.args.base, tt.args.path, tt.args.params); got != tt.want {
				t.Errorf("Server.clientRedirectURL() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_isSecureRequest(t *testing.T) {
	type args struct {
		c *gin.Context
	}
	tests := []struct {
		name  string
		setup func() *gin.Context
		want  bool
	}{
		{
			name: "TLS present",
			setup: func() *gin.Context {
				c, _ := gin.CreateTestContext(httptest.NewRecorder())
				c.Request = httptest.NewRequest(http.MethodGet, "/", nil)
				c.Request.TLS = &tls.ConnectionState{}
				return c
			},
			want: true,
		},
		{
			name: "X-Forwarded-Proto https",
			setup: func() *gin.Context {
				c, _ := gin.CreateTestContext(httptest.NewRecorder())
				c.Request = httptest.NewRequest(http.MethodGet, "/", nil)
				c.Request.Header.Set("X-Forwarded-Proto", "https")
				return c
			},
			want: true,
		},
		{
			name: "Insecure request",
			setup: func() *gin.Context {
				c, _ := gin.CreateTestContext(httptest.NewRecorder())
				c.Request = httptest.NewRequest(http.MethodGet, "/", nil)
				return c
			},
			want: false,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := isSecureRequest(tt.setup()); got != tt.want {
				t.Errorf("isSecureRequest() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_GoogleLogin(t *testing.T) {
	config := util.Config{
		GoogleClientID:     "client-id",
		GoogleClientSecret: "client-secret",
		GoogleRedirectURL:  "https://example.com/callback",
		ClientURL:          "https://app.com",
	}
	server := &Server{
		util: &Util{
			config: config,
		},
	}

	t.Run("Redirects to Google", func(t *testing.T) {
		recorder := httptest.NewRecorder()
		c, _ := gin.CreateTestContext(recorder)
		c.Request = httptest.NewRequest(http.MethodGet, "/auth/google/login", nil)

		server.GoogleLogin(c)

		require.Equal(t, http.StatusTemporaryRedirect, recorder.Code)
		location := recorder.Header().Get("Location")
		require.Contains(t, location, "accounts.google.com/o/oauth2/auth")
		require.Contains(t, location, "client_id=client-id")

		// Check cookies
		cookies := recorder.Result().Cookies()
		var stateCookie, urlCookie *http.Cookie
		for _, cookie := range cookies {
			if cookie.Name == "google_oauth_state" {
				stateCookie = cookie
			}
			if cookie.Name == "google_oauth_client_url" {
				urlCookie = cookie
			}
		}
		require.NotNil(t, stateCookie)
		require.NotNil(t, urlCookie)
		require.Equal(t, "https%3A%2F%2Fapp.com", urlCookie.Value)
	})
}

func TestServer_GoogleCallback(t *testing.T) {
	config := util.Config{
		ClientURL: "https://app.com",
	}

	tests := []struct {
		name          string
		queryState    string
		cookieState   string
		clientURL     string
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:        "Invalid State",
			queryState:  "wrong",
			cookieState: "state123",
			clientURL:   "https://app.com",
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusTemporaryRedirect, recorder.Code)
				location := recorder.Header().Get("Location")
				require.Contains(t, location, "error=invalid_oauth_state")
			},
		},
		{
			name:        "Missing State Cookie",
			queryState:  "state123",
			cookieState: "",
			clientURL:   "https://app.com",
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusTemporaryRedirect, recorder.Code)
				location := recorder.Header().Get("Location")
				require.Contains(t, location, "error=invalid_oauth_state")
			},
		},
		{
			name:        "Valid State But Missing Client URL Cookie Fallback",
			queryState:  "state123",
			cookieState: "state123",
			clientURL:   "",
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				// It will proceed to Exchange which will fail in this mock environment
				require.Equal(t, http.StatusTemporaryRedirect, recorder.Code)
				location := recorder.Header().Get("Location")
				require.Contains(t, location, "error=google_exchange_failed")
				require.Contains(t, location, "https://app.com") // Fallback to config.ClientURL
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			server := &Server{
				util: &Util{config: config},
			}
			recorder := httptest.NewRecorder()
			c, _ := gin.CreateTestContext(recorder)

			url := fmt.Sprintf("/auth/google/callback?state=%s&code=123", tt.queryState)
			c.Request = httptest.NewRequest(http.MethodGet, url, nil)
			if tt.cookieState != "" {
				c.Request.AddCookie(&http.Cookie{Name: "google_oauth_state", Value: tt.cookieState})
			}
			if tt.clientURL != "" {
				c.Request.AddCookie(&http.Cookie{Name: "google_oauth_client_url", Value: tt.clientURL})
			}

			server.GoogleCallback(c)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_CreateUserGoogle(t *testing.T) {
	secret := util.RandomString(32)
	config := util.Config{
		TokenSymmetricKey:    secret,
		AccessTokenDuration:  time.Minute,
		RefreshTokenDuration: time.Hour,
	}

	email := util.RandomEmail()
	signupToken, err := token.CreateGoogleSignupToken(secret, email, "google-id", "First", "Last", time.Minute)
	require.NoError(t, err)

	user := db.User{
		ID:        42,
		Email:     email,
		FirstName: "First",
		LastName:  "Last",
	}

	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"signup_token":  signupToken,
				"first_name":    "First",
				"last_name":     "Last",
				"gender":        "male",
				"date_of_birth": time.Now().AddDate(-20, 0, 0).Format(time.RFC3339),
				"height_cm":     180,
				"weight_kg":     75,
				"goals":         []db.UserGoal{db.UserGoalWEIGHTLOSS},
				"active_type":   db.ActiveTypeLIGHTLYACTIVE,
			},
			buildStubs: func(store *mockAdminStore) {
				store.createUserFn = func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
					require.Equal(t, email, arg.Email)
					return user, nil
				}
				store.createNotificationFn = func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
					require.Equal(t, user.ID, arg.UserID)
					require.Equal(t, notificationTypeWelcome, arg.Type)
					require.Equal(t, "Welcome to Simplicity", arg.Title)
					require.Contains(t, arg.Body, "Congratulations, First.")
					require.Equal(t, notificationPriorityNormal, arg.Priority)
					require.True(t, arg.DeepLink.Valid)
					require.Equal(t, "/profile", arg.DeepLink.String)
					return db.Notification{ID: 11, UserID: arg.UserID, Type: arg.Type, Title: arg.Title, Body: arg.Body}, nil
				}
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusCreated, recorder.Code)
				var body ResponseAPI
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &body))
				data := body.Data
				accessToken, ok := data["token"].(string)
				require.True(t, ok)
				require.NotEmpty(t, accessToken)
				refreshToken, ok := data["refresh_token"].(string)
				require.True(t, ok)
				require.NotEmpty(t, refreshToken)

				storedRefreshToken, err := redisTestClient.Get(context.Background(), fmt.Sprintf("current_refresh:%d", user.ID)).Result()
				require.NoError(t, err)
				require.Equal(t, refreshToken, storedRefreshToken)
			},
		},
		{
			name: "Invalid Token",
			body: gin.H{
				"signup_token":  "invalid-token",
				"first_name":    "First",
				"last_name":     "Last",
				"gender":        "male",
				"date_of_birth": time.Now().AddDate(-20, 0, 0).Format(time.RFC3339),
				"height_cm":     180,
				"weight_kg":     75,
				"goals":         []db.UserGoal{db.UserGoalWEIGHTLOSS},
				"active_type":   db.ActiveTypeLIGHTLYACTIVE,
			},
			buildStubs: func(store *mockAdminStore) {
				// No store calls expected
			},
			checkResponse: func(recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)

			maker, err := token.NewPasetoMaker(secret)
			require.NoError(t, err)

			server := &Server{
				store:      store,
				tokenMaker: maker,
				util: &Util{
					config: config,
				},
				Cloud: &CloudOps{
					redis: redisTestClient,
				},
			}

			recorder := httptest.NewRecorder()
			data, err := json.Marshal(tt.body)
			require.NoError(t, err)

			c, _ := gin.CreateTestContext(recorder)
			c.Request = httptest.NewRequest(http.MethodPost, "/auth/google/signup", bytes.NewReader(data))
			c.Request.Header.Set("Content-Type", "application/json")

			server.CreateUserGoogle(c)
			tt.checkResponse(recorder)
		})
	}
}

func TestServer_RequestGoogleSignupOTP(t *testing.T) {
	secret := util.RandomString(32)
	email := util.RandomEmail()
	signupToken, err := token.CreateGoogleSignupToken(secret, email, "google-id", "Nguyễn", "Ánh", time.Minute)
	require.NoError(t, err)

	store := &mockAdminStore{
		getUserByMailFn: func(ctx context.Context, mail string) (db.User, error) {
			require.Equal(t, email, mail)
			return db.User{}, sql.ErrNoRows
		},
	}

	server := &Server{
		store: store,
		util: &Util{
			config: util.Config{TokenSymmetricKey: secret},
			mailer: &mockMailer{},
		},
		Cloud: &CloudOps{
			redis: redisTestClient,
		},
	}

	body, err := json.Marshal(gin.H{
		"signup_token":  signupToken,
		"first_name":    "Nguyễn",
		"last_name":     "Ánh",
		"gender":        "female",
		"date_of_birth": time.Now().AddDate(-20, 0, 0).Format(time.RFC3339),
		"height_cm":     165,
		"weight_kg":     52,
		"goals":         []db.UserGoal{db.UserGoalWEIGHTLOSS},
		"active_type":   db.ActiveTypeLIGHTLYACTIVE,
	})
	require.NoError(t, err)

	recorder := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(recorder)
	c.Request = httptest.NewRequest(http.MethodPost, "/auth/google/signup/otp", bytes.NewReader(body))
	c.Request.Header.Set("Content-Type", "application/json")

	server.RequestGoogleSignupOTP(c)
	require.Equal(t, http.StatusOK, recorder.Code)

	cached, err := redisTestClient.Get(context.Background(), googleSignupOTPKey(email)).Result()
	require.NoError(t, err)
	require.NotEmpty(t, cached)
}

func TestServer_VerifyGoogleSignupOTP(t *testing.T) {
	secret := util.RandomString(32)
	config := util.Config{
		TokenSymmetricKey:    secret,
		AccessTokenDuration:  time.Minute,
		RefreshTokenDuration: time.Hour,
	}
	email := util.RandomEmail()
	signupToken, err := token.CreateGoogleSignupToken(secret, email, "google-id", "Nguyễn", "Ánh", time.Minute)
	require.NoError(t, err)
	otp := "123456"
	cached := GoogleRegistrationCache{
		OTP: otp,
		UserData: CreateUserGoogleRequest{
			SignupToken: signupToken,
			FirstName:   "Nguyễn",
			LastName:    "Ánh",
			Gender:      "female",
			DateOfBirth: time.Now().AddDate(-20, 0, 0),
			HeightCm:    165,
			WeightKg:    52,
			Goals:       []db.UserGoal{db.UserGoalWEIGHTLOSS},
			ActiveType:  db.ActiveTypeLIGHTLYACTIVE,
		},
	}
	raw, err := json.Marshal(cached)
	require.NoError(t, err)
	err = redisTestClient.Set(context.Background(), googleSignupOTPKey(email), raw, time.Minute).Err()
	require.NoError(t, err)

	user := db.User{
		ID:        88,
		Email:     email,
		FirstName: "Nguyễn",
		LastName:  "Ánh",
	}

	store := &mockAdminStore{
		createUserFn: func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
			require.Equal(t, email, arg.Email)
			require.Equal(t, "Nguyễn", arg.FirstName)
			require.Equal(t, "Ánh", arg.LastName)
			return user, nil
		},
		createNotificationFn: func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			return db.Notification{ID: 1, UserID: arg.UserID, Type: arg.Type}, nil
		},
	}
	maker, err := token.NewPasetoMaker(secret)
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
		util: &Util{
			config: config,
		},
		Cloud: &CloudOps{
			redis: redisTestClient,
		},
	}

	body, err := json.Marshal(gin.H{
		"signup_token": signupToken,
		"otp":          otp,
	})
	require.NoError(t, err)

	recorder := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(recorder)
	c.Request = httptest.NewRequest(http.MethodPost, "/auth/google/signup/verify", bytes.NewReader(body))
	c.Request.Header.Set("Content-Type", "application/json")

	server.VerifyGoogleSignupOTP(c)
	require.Equal(t, http.StatusCreated, recorder.Code)

	var response ResponseAPI
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &response))
	data := response.Data
	accessToken, ok := data["token"].(string)
	require.True(t, ok)
	require.NotEmpty(t, accessToken)
	refreshToken, ok := data["refresh_token"].(string)
	require.True(t, ok)
	require.NotEmpty(t, refreshToken)

	_, err = redisTestClient.Get(context.Background(), googleSignupOTPKey(email)).Result()
	require.Error(t, err)
}
