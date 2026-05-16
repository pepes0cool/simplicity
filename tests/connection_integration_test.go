package tests

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestConnectionLifecycle(t *testing.T) {
	// 1. Create two users
	user1Token, user1 := createTestUser(t, "user1@example.com", db.UserRoleUSER)
	user2Token, user2 := createTestUser(t, "user2@example.com", db.UserRoleUSER)

	// 2. User 1 initiates connection request to User 2
	initReq := struct {
		TargetID       int32  `json:"target_id"`
		ConnectionType string `json:"connection_type"`
		Notes          string `json:"notes"`
	}{
		TargetID:       user2.ID,
		ConnectionType: "FRIEND",
		Notes:          "Hey friend!",
	}

	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(initReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/connections/request", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+user1Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	// Verify in DB
	conn, err := testStore.GetConnection(context.Background(), db.GetConnectionParams{
		User1: user1.ID,
		User2: user2.ID,
	})
	require.NoError(t, err)
	require.Equal(t, db.ConnectionStatusPENDING, conn.Status)
	require.Equal(t, user1.ID, conn.InitiatedBy)

	// 3. User 2 lists pending requests
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/connections/requests", nil)
	req.Header.Set("Authorization", "Bearer "+user2Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var listRes struct {
		Data struct {
			Items []interface{} `json:"items"`
		} `json:"data"`
	}
	err = json.Unmarshal(recorder.Body.Bytes(), &listRes)
	require.NoError(t, err)
	require.NotEmpty(t, listRes.Data.Items)

	// 4. User 2 accepts connection
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodPut, fmt.Sprintf("/api/connections/%d/accept", user1.ID), nil)
	req.Header.Set("Authorization", "Bearer "+user2Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify in DB
	conn, err = testStore.GetConnection(context.Background(), db.GetConnectionParams{
		User1: user1.ID,
		User2: user2.ID,
	})
	require.NoError(t, err)
	require.Equal(t, db.ConnectionStatusACTIVE, conn.Status)

	// 5. User 1 disconnects
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/connections/%d", user2.ID), nil)
	req.Header.Set("Authorization", "Bearer "+user1Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify in DB - it should be gone or status changed? 
	// DisconnectConnection in api/connection.go calls DeleteActiveConnection.
	_, err = testStore.GetConnection(context.Background(), db.GetConnectionParams{
		User1: user1.ID,
		User2: user2.ID,
	})
	require.Error(t, err)
}

func TestConnectionRejection(t *testing.T) {
	// 1. Create two users
	user1Token, user1 := createTestUser(t, "user_rej1@example.com", db.UserRoleUSER)
	user2Token, user2 := createTestUser(t, "user_rej2@example.com", db.UserRoleUSER)

	// 2. User 1 initiates connection request
	initReq := struct {
		TargetID       int32  `json:"target_id"`
		ConnectionType string `json:"connection_type"`
	}{
		TargetID:       user2.ID,
		ConnectionType: "FRIEND",
	}

	body, _ := json.Marshal(initReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/connections/request", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+user1Token)
	recorder := httptest.NewRecorder()
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	// 3. User 2 rejects connection (deletes it)
	req, _ = http.NewRequest(http.MethodPut, fmt.Sprintf("/api/connections/%d/reject", user1.ID), nil)
	req.Header.Set("Authorization", "Bearer "+user2Token)
	recorder = httptest.NewRecorder()
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var resp struct {
		Message string `json:"message"`
	}
	err := json.Unmarshal(recorder.Body.Bytes(), &resp)
	require.NoError(t, err)
	require.Equal(t, "Connection request rejected", resp.Message)

	// 4. Verify in DB - it should be deleted
	_, err = testStore.GetConnection(context.Background(), db.GetConnectionParams{
		User1: user1.ID,
		User2: user2.ID,
	})
	require.Error(t, err)
}

func TestCancelConnectionRequest(t *testing.T) {
	// 1. Create two users
	user1Token, user1 := createTestUser(t, "user_cancel1@example.com", db.UserRoleUSER)
	user2Token, user2 := createTestUser(t, "user_cancel2@example.com", db.UserRoleUSER)

	// 2. User 1 initiates connection request
	initReq := struct {
		TargetID       int32  `json:"target_id"`
		ConnectionType string `json:"connection_type"`
	}{
		TargetID:       user2.ID,
		ConnectionType: "FRIEND",
	}

	body, _ := json.Marshal(initReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/connections/request", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+user1Token)
	recorder := httptest.NewRecorder()
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	// 3. User 1 cancels the request
	req, _ = http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/connections/%d/request", user2.ID), nil)
	req.Header.Set("Authorization", "Bearer "+user1Token)
	recorder = httptest.NewRecorder()
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// 4. Verify in DB - it should be deleted
	_, err := testStore.GetConnection(context.Background(), db.GetConnectionParams{
		User1: user1.ID,
		User2: user2.ID,
	})
	require.Error(t, err)

	// 5. User 2 tries to cancel User 1's request (should fail)
	// First, recreate the request
	body, _ = json.Marshal(initReq)
	req, _ = http.NewRequest(http.MethodPost, "/api/connections/request", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+user1Token)
	recorder = httptest.NewRecorder()
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	req, _ = http.NewRequest(http.MethodDelete, fmt.Sprintf("/api/connections/%d/request", user1.ID), nil)
	req.Header.Set("Authorization", "Bearer "+user2Token)
	recorder = httptest.NewRecorder()
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusForbidden, recorder.Code)
}
