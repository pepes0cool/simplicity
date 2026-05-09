package tests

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

	"github.com/pepes0cool/simplicity/api"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestUserLifecycle(t *testing.T) {
	email := "testuser@example.com"
	password := "password123"

	// 1. Request OTP
	signupReq := api.CreateUserRequest{
		FirstName:   "Test",
		LastName:    "User",
		Email:       email,
		Password:    password,
		Gender:      "male",
		DateOfBirth: time.Now().AddDate(-25, 0, 0),
		HeightCm:    180,
		WeightKg:    75,
		Goals:       []db.UserGoal{db.UserGoalMUSCLEGAIN},
		ActiveType:  db.ActiveTypeMODERATELYACTIVE,
	}

	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(signupReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/signup/otp", bytes.NewReader(body))
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// 2. Get OTP from Redis
	var cacheData struct {
		OTP string `json:"otp"`
	}
	redisKey := fmt.Sprintf("signup_otp:%s", email)
	val, err := testRedis.Get(context.Background(), redisKey).Result()
	require.NoError(t, err)
	err = json.Unmarshal([]byte(val), &cacheData)
	require.NoError(t, err)
	otp := cacheData.OTP

	// 3. Verify OTP
	verifyReq := api.VerifyOTPRequest{
		Email: email,
		OTP:   otp,
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(verifyReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/signup/verify", bytes.NewReader(body))
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	// Verify user in DB
	dbUser, err := testStore.GetUserByMail(context.Background(), email)
	require.NoError(t, err)
	require.Equal(t, signupReq.FirstName, dbUser.FirstName)
	require.Equal(t, signupReq.LastName, dbUser.LastName)

	// 4. Login
	loginReq := api.UserLoginRequest{
		Email:    email,
		Password: password,
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(loginReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/login", bytes.NewReader(body))
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var loginRes api.ResponseAPI
	err = json.Unmarshal(recorder.Body.Bytes(), &loginRes)
	require.NoError(t, err)
	accessToken := loginRes.Data["token"].(string)
	refreshToken := loginRes.Data["refresh_token"].(string)

	// 5. Get User Info
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/user_info", nil)
	req.Header.Set("Authorization", "Bearer "+accessToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var userInfo api.GetUserInfoResponse
	err = json.Unmarshal(recorder.Body.Bytes(), &userInfo)
	require.NoError(t, err)
	require.Equal(t, email, userInfo.Email)
	userID := userInfo.ID

	// 6. Refresh Token
	refreshReq := api.RefreshTokenRequest{
		RefreshToken: refreshToken,
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(refreshReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/refresh", bytes.NewReader(body))
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var refreshRes api.ResponseAPI
	err = json.Unmarshal(recorder.Body.Bytes(), &refreshRes)
	require.NoError(t, err)
	newAccessToken := refreshRes.Data["access_token"].(string)

	// 7. Update User
	updateReq := api.UpdateUserRequest{
		FirstName:   "UpdatedName",
		LastName:    "UpdatedLast",
		Gender:      "other",
		DateOfBirth: time.Now().AddDate(-30, 0, 0),
		HeightCm:    185,
		WeightKg:    80,
		Goals:       []db.UserGoal{db.UserGoalWEIGHTLOSS},
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(updateReq)
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/user/update/%d", userID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+newAccessToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify update in DB
	dbUser, err = testStore.GetUserById(context.Background(), userID)
	require.NoError(t, err)
	require.Equal(t, updateReq.FirstName, dbUser.FirstName)
	require.Equal(t, updateReq.LastName, dbUser.LastName)
	require.Equal(t, updateReq.Gender, dbUser.Gender)

	// 8. Delete User
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/user/%d", userID), nil)
	req.Header.Set("Authorization", "Bearer "+newAccessToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify deletion
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/user_info", nil)
	req.Header.Set("Authorization", "Bearer "+newAccessToken)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusInternalServerError, recorder.Code)

	// Verify deletion in DB
	_, err = testStore.GetUserById(context.Background(), userID)
	require.Error(t, err)
	require.Equal(t, sql.ErrNoRows, err)
}
