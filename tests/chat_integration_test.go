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

func TestChatLifecycle(t *testing.T) {
	// 1. Create two users and establish an active connection
	user1Token, user1 := createTestUser(t, "chat1@example.com", db.UserRoleUSER)
	user2Token, user2 := createTestUser(t, "chat2@example.com", db.UserRoleUSER)

	// Establishment of active connection
	_, err := testStore.CreateConnectionRequest(context.Background(), db.CreateConnectionRequestParams{
		RequesterID:    user1.ID,
		TargetID:       user2.ID,
		ConnectionType: db.ConnectionTypeFRIEND,
	})
	require.NoError(t, err)

	_, err = testStore.UpdateConnectionStatus(context.Background(), db.UpdateConnectionStatusParams{
		Status: db.ConnectionStatusACTIVE,
		User1:  user1.ID,
		User2:  user2.ID,
	})
	require.NoError(t, err)

	// 2. User 1 creates a conversation with User 2
	convReq := struct {
		TargetUserID int32 `json:"target_user_id"`
	}{TargetUserID: user2.ID}

	recorder := httptest.NewRecorder()
	body, _ := json.Marshal(convReq)
	req, _ := http.NewRequest(http.MethodPost, "/api/chat/conversations/direct", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+user1Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var convRes struct {
		Data struct {
			Conversation struct {
				ConversationID int32 `json:"conversation_id"`
			} `json:"conversation"`
		} `json:"data"`
	}
	err = json.Unmarshal(recorder.Body.Bytes(), &convRes)
	require.NoError(t, err)
	conversationID := convRes.Data.Conversation.ConversationID

	// 3. User 1 sends a message to User 2
	msgReq := struct {
		Content string `json:"content"`
	}{Content: "Hello from User 1!"}

	recorder = httptest.NewRecorder()
	body, _ = json.Marshal(msgReq)
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/chat/conversations/%d/messages", conversationID), bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+user1Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusCreated, recorder.Code)

	// Verify in DB
	messages, err := testStore.ListDirectMessagesForConversationForUser(context.Background(), db.ListDirectMessagesForConversationForUserParams{
		ConversationID: conversationID,
		UserID:         user1.ID,
		LimitCount:     10,
		OffsetCount:    0,
	})
	require.NoError(t, err)
	require.Len(t, messages, 1)
	require.Equal(t, msgReq.Content, messages[0].Content)

	// 4. User 2 lists conversations and sees the message
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/chat/conversations", nil)
	req.Header.Set("Authorization", "Bearer "+user2Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	var listRes struct {
		Data struct {
			Items []struct {
				ConversationID int32  `json:"conversation_id"`
				UnreadCount    int64  `json:"unread_count"`
				LastMessage    struct {
					Content string `json:"content"`
				} `json:"last_message"`
			} `json:"items"`
		} `json:"data"`
	}
	err = json.Unmarshal(recorder.Body.Bytes(), &listRes)
	require.NoError(t, err)
	require.NotEmpty(t, listRes.Data.Items)
	require.Equal(t, int64(1), listRes.Data.Items[0].UnreadCount)
	require.Equal(t, msgReq.Content, listRes.Data.Items[0].LastMessage.Content)

	// 5. User 2 marks conversation as read
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodPost, fmt.Sprintf("/api/chat/conversations/%d/read", conversationID), nil)
	req.Header.Set("Authorization", "Bearer "+user2Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	// Verify unread count is 0
	recorder = httptest.NewRecorder()
	req, _ = http.NewRequest(http.MethodGet, "/api/chat/conversations", nil)
	req.Header.Set("Authorization", "Bearer "+user2Token)
	testServer.Router().ServeHTTP(recorder, req)
	require.Equal(t, http.StatusOK, recorder.Code)

	err = json.Unmarshal(recorder.Body.Bytes(), &listRes)
	require.NoError(t, err)
	require.Equal(t, int64(0), listRes.Data.Items[0].UnreadCount)
}
