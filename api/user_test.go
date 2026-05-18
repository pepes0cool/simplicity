package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/lib/pq"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
	"github.com/stretchr/testify/require"
)

func TestServer_CheckEmailAvailability(t *testing.T) {
	store := &mockAdminStore{
		getUserByMailFn: func(ctx context.Context, email string) (db.User, error) {
			if email == "available@test.com" {
				return db.User{}, sql.ErrNoRows
			}
			return db.User{Email: email}, nil
		},
	}

	router, _ := newAdminTestRouter(t, store, nil)

	// Case: Available
	reqBody := CheckEmailRequest{Email: "available@test.com"}
	body, _ := json.Marshal(reqBody)
	req, _ := http.NewRequest(http.MethodPost, "/api/checkemail", bytes.NewReader(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code)

	// Case: Already registered
	reqBody = CheckEmailRequest{Email: "taken@test.com"}
	body, _ = json.Marshal(reqBody)
	req, _ = http.NewRequest(http.MethodPost, "/api/checkemail", bytes.NewReader(body))
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusConflict, w.Code)
}

func TestServer_RequestOTP(t *testing.T) {
	store := &mockAdminStore{
		getUserByMailFn: func(ctx context.Context, email string) (db.User, error) {
			return db.User{}, sql.ErrNoRows
		},
	}

	router, _ := newAdminTestRouter(t, store, nil)

	reqBody := CreateUserRequest{
		FirstName:   "John",
		LastName:    "Doe",
		Email:       "john@doe.com",
		Password:    "password123",
		Gender:      "male",
		ActiveType:  db.ActiveTypeVERYACTIVE,
		Goals:       []db.UserGoal{db.UserGoalMUSCLEGAIN},
		DateOfBirth: time.Now().AddDate(-20, 0, 0),
		HeightCm:    180,
		WeightKg:    75,
	}
	body, _ := json.Marshal(reqBody)
	req, _ := http.NewRequest(http.MethodPost, "/api/signup/otp", bytes.NewReader(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusOK, w.Code, w.Body.String())
}

func TestServer_VerifyOTP(t *testing.T) {
	email := "verify@test.com"
	otp := "123456"

	// Pre-populate redis
	cacheData := RegistrationCache{
		OTP: otp,
		UserData: CreateUserRequest{
			FirstName: "Verify",
			LastName:  "User",
			Email:     email,
			Password:  "hashedpassword",
		},
	}
	jsonData, _ := json.Marshal(cacheData)
	redisTestClient.Set(context.Background(), fmt.Sprintf("signup_otp:%s", email), jsonData, time.Minute)

	store := &mockAdminStore{
		createUserFn: func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
			return db.User{ID: 1, FirstName: "Verify", LastName: "User", Email: email}, nil
		},
		countUserBodyMetricsFn: func(ctx context.Context, userID int32) (int64, error) {
			require.Equal(t, int32(1), userID)
			return 0, nil
		},
		createUserBodyMetricFn: func(ctx context.Context, arg db.CreateUserBodyMetricParams) (db.UserBodyMetric, error) {
			require.Equal(t, int32(1), arg.UserID)
			require.Equal(t, "signup", arg.Source)
			return db.UserBodyMetric{UserID: arg.UserID, HeightCm: arg.HeightCm, WeightKg: arg.WeightKg, Source: arg.Source}, nil
		},
		createNotificationFn: func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			require.Equal(t, int32(1), arg.UserID)
			require.Equal(t, notificationTypeWelcome, arg.Type)
			require.Equal(t, "Welcome to Simplicity", arg.Title)
			require.Contains(t, arg.Body, "Congratulations, Verify.")
			require.Equal(t, notificationPriorityNormal, arg.Priority)
			require.True(t, arg.EntityType.Valid)
			require.Equal(t, "user", arg.EntityType.String)
			require.True(t, arg.EntityID.Valid)
			require.Equal(t, int32(1), arg.EntityID.Int32)
			require.True(t, arg.DeepLink.Valid)
			require.Equal(t, "/profile", arg.DeepLink.String)
			return db.Notification{ID: 10, UserID: arg.UserID, Type: arg.Type, Title: arg.Title, Body: arg.Body}, nil
		},
	}

	router, _ := newAdminTestRouter(t, store, nil)

	reqBody := VerifyOTPRequest{
		Email: email,
		OTP:   otp,
	}
	body, _ := json.Marshal(reqBody)
	req, _ := http.NewRequest(http.MethodPost, "/api/signup/verify", bytes.NewReader(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusCreated, w.Code)
}

func TestNewUserResponse(t *testing.T) {
	user := db.User{
		FirstName: "John",
		LastName:  "Doe",
		Email:     "john@doe.com",
		Gender:    "male",
		Role:      db.UserRoleUSER,
	}
	got := NewUserResponse(user)
	require.Equal(t, user.FirstName, got.FirstName)
	require.Equal(t, user.LastName, got.LastName)
	require.Equal(t, user.Email, got.Email)
}

func TestServer_LoginUser(t *testing.T) {
	email := "login@test.com"
	password := "password123"
	hashedPassword, _ := util.HashPassword(password)

	store := &mockAdminStore{
		getUserByMailFn: func(ctx context.Context, e string) (db.User, error) {
			return db.User{ID: 1, Email: email, PasswordHash: hashedPassword}, nil
		},
	}

	router, _ := newAdminTestRouter(t, store, nil)

	reqBody := UserLoginRequest{
		Email:    email,
		Password: password,
	}
	body, _ := json.Marshal(reqBody)
	req, _ := http.NewRequest(http.MethodPost, "/api/login", bytes.NewReader(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_ViewUserInformation(t *testing.T) {
	tokenUser := db.User{ID: 1, Role: db.UserRoleUSER, FirstName: "Token", LastName: "Payload"}
	dbUser := db.User{ID: 1, Role: db.UserRoleUSER, FirstName: "Database", LastName: "User", Email: "db@example.com"}
	store := &mockAdminStore{
		getUserByIdFn: func(ctx context.Context, id int32) (db.User, error) {
			return dbUser, nil
		},
		getUserLocationFn: func(ctx context.Context, userID int32) (db.GetUserLocationRow, error) {
			return db.GetUserLocationRow{}, nil
		},
	}

	router, token := newAdminTestRouter(t, store, &tokenUser)
	req, _ := http.NewRequest(http.MethodGet, "/api/user_info", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)

	var response GetUserInfoResponse
	require.NoError(t, json.Unmarshal(w.Body.Bytes(), &response))
	require.Equal(t, dbUser.FirstName, response.FirstName)
	require.Equal(t, dbUser.LastName, response.LastName)
	require.Equal(t, dbUser.Email, response.Email)
}

func TestServer_RequestOTPEmailFailure(t *testing.T) {
	store := &mockAdminStore{
		getUserByMailFn: func(ctx context.Context, email string) (db.User, error) {
			return db.User{}, sql.ErrNoRows
		},
	}

	server := &Server{
		store: store,
		Cloud: &CloudOps{
			redis: redisTestClient,
		},
		util: &Util{
			mailer: &util.MockEmailSender{
				SendEmailFn: func(subject string, content string, to []string, cc []string, bcc []string, attachFiles []string) error {
					return fmt.Errorf("mail transport failed")
				},
			},
		},
	}

	recorder := httptest.NewRecorder()
	ctx, _ := gin.CreateTestContext(recorder)
	body, _ := json.Marshal(CreateUserRequest{
		FirstName:   "John",
		LastName:    "Doe",
		Email:       "john@doe.com",
		Password:    "password123",
		Gender:      "male",
		ActiveType:  db.ActiveTypeVERYACTIVE,
		Goals:       []db.UserGoal{db.UserGoalMUSCLEGAIN},
		DateOfBirth: time.Now().AddDate(-20, 0, 0),
		HeightCm:    180,
		WeightKg:    75,
	})
	ctx.Request = httptest.NewRequest(http.MethodPost, "/api/signup/otp", bytes.NewReader(body))
	ctx.Request.Header.Set("Content-Type", "application/json")

	server.RequestOTP(ctx)
	require.Equal(t, http.StatusInternalServerError, recorder.Code)
}

func TestServer_VerifyOTPUniqueViolation(t *testing.T) {
	email := "duplicate@test.com"
	otp := "123456"

	cacheData := RegistrationCache{
		OTP: otp,
		UserData: CreateUserRequest{
			FirstName: "Duplicate",
			LastName:  "User",
			Email:     email,
			Password:  "hashedpassword",
		},
	}
	jsonData, _ := json.Marshal(cacheData)
	redisTestClient.Set(context.Background(), fmt.Sprintf("signup_otp:%s", email), jsonData, time.Minute)

	store := &mockAdminStore{
		createUserFn: func(ctx context.Context, arg db.CreateUserParams) (db.User, error) {
			return db.User{}, &pq.Error{Code: "23505"}
		},
	}

	router, _ := newAdminTestRouter(t, store, nil)
	body, _ := json.Marshal(VerifyOTPRequest{Email: email, OTP: otp})
	req, _ := http.NewRequest(http.MethodPost, "/api/signup/verify", bytes.NewReader(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusConflict, w.Code)
}

func TestServer_UpdateUser(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	store := &mockAdminStore{
		updateUserFn: func(ctx context.Context, arg db.UpdateUserParams) (db.UpdateUserRow, error) {
			return db.UpdateUserRow{ID: arg.ID}, nil
		},
	}

	router, token := newAdminTestRouter(t, store, &user)

	reqBody := UpdateUserRequest{
		FirstName: "Updated",
	}
	body, _ := json.Marshal(reqBody)
	req, _ := http.NewRequest(http.MethodPost, fmt.Sprintf("/api/user/update/%d", user.ID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_DeleteUser(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	store := &mockAdminStore{
		deleteUserFn: func(ctx context.Context, id int32) error {
			return nil
		},
	}

	router, token := newAdminTestRouter(t, store, &user)
	req, _ := http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/user/%d", user.ID), nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_RefreshToken(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	maker, _ := token.NewPasetoMaker("12345678901234567890123456789012")
	refreshToken, _, _ := maker.CreateRefreshToken(time.Hour, user.ID)

	// Pre-populate redis
	redisTestClient.Set(context.Background(), fmt.Sprintf("current_refresh:%d", user.ID), refreshToken, time.Hour)

	store := &mockAdminStore{
		getUserByIdFn: func(ctx context.Context, id int32) (db.User, error) {
			return user, nil
		},
	}

	router, _ := newAdminTestRouter(t, store, nil)

	reqBody := RefreshTokenRequest{
		RefreshToken: refreshToken,
	}
	body, _ := json.Marshal(reqBody)
	req, _ := http.NewRequest(http.MethodPost, "/api/refresh", bytes.NewReader(body))
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_Logout(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	store := &mockAdminStore{}

	router, token := newAdminTestRouter(t, store, &user)

	reqBody := LogoutRequest{
		RefreshToken: "some_token",
	}
	body, _ := json.Marshal(reqBody)
	req, _ := http.NewRequest(http.MethodPost, "/api/logout", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_VerifyPermission(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	admin := db.User{ID: 2, Role: db.UserRoleADMIN}

	tests := []struct {
		name       string
		requestID  string
		user       *db.User
		verifyRole []db.UserRole
		wantCode   int
	}{
		{
			name:      "OwnProfileSuccess",
			requestID: "1",
			user:      &user,
			wantCode:  http.StatusOK,
		},
		{
			name:      "OtherProfileFail",
			requestID: "2",
			user:      &user,
			wantCode:  http.StatusForbidden,
		},
		{
			name:      "AdminOtherProfileSuccess",
			requestID: "1",
			user:      &admin,
			wantCode:  http.StatusOK,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{
				deleteUserFn: func(ctx context.Context, id int32) error {
					return nil
				},
			}
			router, token := newAdminTestRouter(t, store, tt.user)

			req, _ := http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/user/%s", tt.requestID), nil)
			req.Header.Set("Authorization", "Bearer "+token)
			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)

			require.Equal(t, tt.wantCode, w.Code)
		})
	}
}

func TestServer_GetPayload(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	store := &mockAdminStore{}

	router, token := newAdminTestRouter(t, store, &user)

	// Route that uses GetPayload (ViewUserInformation)
	req, _ := http.NewRequest(http.MethodGet, "/api/user_info", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)

	// Unauthorized
	req, _ = http.NewRequest(http.MethodGet, "/api/user_info", nil)
	w = httptest.NewRecorder()
	router.ServeHTTP(w, req)
	require.Equal(t, http.StatusUnauthorized, w.Code)
}
