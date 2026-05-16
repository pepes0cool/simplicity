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

func TestUserLocationAndNearby(t *testing.T) {
	// 1. Create two users
	user1Token, user1 := createTestUser(t, "nearby1@example.com", db.UserRoleUSER)
	user2Token, user2 := createTestUser(t, "nearby2@example.com", db.UserRoleUSER)

	// 2. Update User 1 location (NYC)
	lat1, lon1 := 40.7128, -74.0060
	updateReq1 := api.UpdateUserRequest{
		FirstName: "User1",
		LastName:  "Nearby",
		Latitude:  &lat1,
		Longitude: &lon1,
		Goals:     []db.UserGoal{db.UserGoalGENERALFITNESS},
	}
	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(updateReq1)
	req, _ := http.NewRequest(http.MethodPost, fmt.Sprintf("/api/user/update/%d", user1.ID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+user1Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// 3. Update User 2 location (Close to NYC - Jersey City)
	lat2, lon2 := 40.7178, -74.0431
	updateReq2 := api.UpdateUserRequest{
		FirstName: "User2",
		LastName:  "Nearby",
		Latitude:  &lat2,
		Longitude: &lon2,
		Goals:     []db.UserGoal{db.UserGoalGENERALFITNESS},
	}
	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(updateReq2)
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/user/update/%d", user2.ID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+user2Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// 4. User 1 searches for nearby users within 10km
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/nearby?radius_meters=10000", nil)
	req.Header.Set("Authorization", "Bearer "+user1Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var nearbyRes struct {
		Data struct {
			Users []api.NearbyUserResponse `json:"users"`
		} `json:"data"`
	}
	err := json.Unmarshal(recorder.Body.Bytes(), &nearbyRes)
	require.NoError(t, err)
	require.NotEmpty(t, nearbyRes.Data.Users)
	
	found := false
	for _, u := range nearbyRes.Data.Users {
		if u.ID == user2.ID {
			found = true
			break
		}
	}
	require.True(t, found, "User 2 not found in nearby users of User 1")
}
