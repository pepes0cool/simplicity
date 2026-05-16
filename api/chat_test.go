package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

func newChatTestRouter(t *testing.T, store db.Store, requestUser *db.User) (*gin.Engine, string) {
	t.Helper()

	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.GET("/api/chat/conversations", server.ListDirectConversations)
	authGroup.GET("/api/chat/conversations/:id/messages", server.GetDirectConversationMessages)
	authGroup.POST("/api/chat/conversations/direct", server.CreateDirectConversation)
	authGroup.POST("/api/chat/conversations/:id/messages", server.CreateDirectMessage)
	authGroup.POST("/api/chat/conversations/:id/read", server.MarkDirectConversationRead)

	var authToken string
	if requestUser != nil {
		payload := token.NewUserPayload(*requestUser)
		authToken, err = maker.CreateToken(payload, time.Minute)
		require.NoError(t, err)
	}

	return router, authToken
}

func mustMarshal(t *testing.T, value interface{}) *bytes.Reader {
	t.Helper()
	body, err := json.Marshal(value)
	require.NoError(t, err)
	return bytes.NewReader(body)
}

func TestServer_CreateDirectConversation_ActiveConnection(t *testing.T) {
	user := db.User{ID: 1}
	target := db.User{ID: 2}

	store := &mockAdminStore{
		getUserByIdFn: func(ctx context.Context, id int32) (db.User, error) {
			require.Equal(t, target.ID, id)
			return target, nil
		},
		hasActiveConnectionBetweenUsersFn: func(ctx context.Context, arg db.HasActiveConnectionBetweenUsersParams) (bool, error) {
			require.Equal(t, user.ID, arg.User1)
			require.Equal(t, target.ID, arg.User2)
			return true, nil
		},
		upsertDirectConversationFn: func(ctx context.Context, arg db.UpsertDirectConversationParams) (db.DirectConversation, error) {
			return db.DirectConversation{
				ID:        77,
				UserAID:   user.ID,
				UserBID:   target.ID,
				CreatedAt: time.Date(2026, 5, 7, 10, 0, 0, 0, time.UTC),
				UpdatedAt: time.Date(2026, 5, 7, 10, 0, 0, 0, time.UTC),
			}, nil
		},
		getDirectConversationByIDForUserFn: func(ctx context.Context, arg db.GetDirectConversationByIDForUserParams) (db.GetDirectConversationByIDForUserRow, error) {
			require.Equal(t, int32(77), arg.ConversationID)
			require.Equal(t, user.ID, arg.UserID)
			return db.GetDirectConversationByIDForUserRow{
				ConversationID:          77,
				ConnectedUserID:         target.ID,
				FirstName:               "Jane",
				LastName:                "Doe",
				ProfilePictureUrl:       sql.NullString{String: "https://cdn.example.com/jane.png", Valid: true},
				Role:                    db.UserRoleTRAINER,
				CreatedAt:               time.Date(2026, 5, 7, 10, 0, 0, 0, time.UTC),
				UpdatedAt:               time.Date(2026, 5, 7, 10, 0, 0, 0, time.UTC),
				LastMessageID:           0,
				LastMessageSenderUserID: 0,
				LastMessageContent:      "",
				LastMessageCreatedAt:    time.Date(2026, 5, 7, 10, 0, 0, 0, time.UTC),
				UnreadCount:             0,
			}, nil
		},
	}

	router, authToken := newChatTestRouter(t, store, &user)

	req, err := http.NewRequest(http.MethodPost, "/api/chat/conversations/direct", mustMarshal(t, gin.H{
		"target_user_id": target.ID,
	}))
	require.NoError(t, err)
	req.Header.Set("Authorization", "Bearer "+authToken)

	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)

	var resp ResponseAPI
	err = json.Unmarshal(w.Body.Bytes(), &resp)
	require.NoError(t, err)
	require.True(t, resp.Success)

	conversation := resp.Data["conversation"].(map[string]interface{})
	require.EqualValues(t, 77, conversation["conversation_id"])
	require.EqualValues(t, target.ID, conversation["connected_user_id"])
	require.Equal(t, "Jane", conversation["first_name"])
	require.Equal(t, "Doe", conversation["last_name"])
	require.Equal(t, "https://cdn.example.com/jane.png", conversation["profile_picture_url"])
	require.Equal(t, "TRAINER", conversation["role"])
}

func TestServer_ListDirectConversations_ResponseShapeIncludesIdentity(t *testing.T) {
	user := db.User{ID: 1}
	base := time.Date(2026, 5, 7, 10, 0, 0, 0, time.UTC)

	store := &mockAdminStore{
		listDirectConversationsForUserFn: func(ctx context.Context, userID int32) ([]db.ListDirectConversationsForUserRow, error) {
			require.Equal(t, user.ID, userID)
			return []db.ListDirectConversationsForUserRow{
				{
					ConversationID:          77,
					ConnectedUserID:         2,
					FirstName:               "Jane",
					LastName:                "Doe",
					ProfilePictureUrl:       sql.NullString{String: "https://cdn.example.com/jane.png", Valid: true},
					Role:                    db.UserRoleNUTRITIONIST,
					CreatedAt:               base,
					UpdatedAt:               base.Add(time.Minute),
					LastMessageAt:           sql.NullTime{Time: base.Add(time.Minute), Valid: true},
					LastMessageID:           107,
					LastMessageSenderUserID: 2,
					LastMessageContent:      "See you there.",
					LastMessageCreatedAt:    base.Add(time.Minute),
					UnreadCount:             2,
				},
			}, nil
		},
	}

	router, authToken := newChatTestRouter(t, store, &user)

	req, err := http.NewRequest(http.MethodGet, "/api/chat/conversations", nil)
	require.NoError(t, err)
	req.Header.Set("Authorization", "Bearer "+authToken)

	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)

	var resp ResponseAPI
	err = json.Unmarshal(w.Body.Bytes(), &resp)
	require.NoError(t, err)

	items := resp.Data["items"].([]interface{})
	require.Len(t, items, 1)

	conversation := items[0].(map[string]interface{})
	require.EqualValues(t, 77, conversation["conversation_id"])
	require.EqualValues(t, 2, conversation["connected_user_id"])
	require.Equal(t, "Jane", conversation["first_name"])
	require.Equal(t, "Doe", conversation["last_name"])
	require.Equal(t, "https://cdn.example.com/jane.png", conversation["profile_picture_url"])
	require.Equal(t, "NUTRITIONIST", conversation["role"])
	require.EqualValues(t, 2, conversation["unread_count"])
	require.NotNil(t, conversation["last_message"])
}

func TestServer_CreateDirectConversation_RejectsNonConnectedAndPending(t *testing.T) {
	user := db.User{ID: 1}
	target := db.User{ID: 2}

	store := &mockAdminStore{
		getUserByIdFn: func(ctx context.Context, id int32) (db.User, error) {
			return target, nil
		},
		hasActiveConnectionBetweenUsersFn: func(ctx context.Context, arg db.HasActiveConnectionBetweenUsersParams) (bool, error) {
			return false, nil
		},
	}

	router, authToken := newChatTestRouter(t, store, &user)

	for _, name := range []string{"non_connected", "pending"} {
		t.Run(name, func(t *testing.T) {
			req, err := http.NewRequest(http.MethodPost, "/api/chat/conversations/direct", mustMarshal(t, gin.H{
				"target_user_id": target.ID,
			}))
			require.NoError(t, err)
			req.Header.Set("Authorization", "Bearer "+authToken)

			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)

			require.Equal(t, http.StatusForbidden, w.Code)
		})
	}
}

func TestServer_CreateDirectMessage_RejectsUnauthorizedConversation(t *testing.T) {
	user := db.User{ID: 1}

	store := &mockAdminStore{
		createDirectMessageFn: func(ctx context.Context, arg db.CreateDirectMessageParams) (db.DirectMessage, error) {
			return db.DirectMessage{}, sql.ErrNoRows
		},
	}

	router, authToken := newChatTestRouter(t, store, &user)

	for _, name := range []string{"non_connected", "pending", "non_participant"} {
		t.Run(name, func(t *testing.T) {
			req, err := http.NewRequest(http.MethodPost, "/api/chat/conversations/99/messages", mustMarshal(t, gin.H{
				"content": "hello",
			}))
			require.NoError(t, err)
			req.Header.Set("Authorization", "Bearer "+authToken)

			w := httptest.NewRecorder()
			router.ServeHTTP(w, req)

			require.Equal(t, http.StatusNotFound, w.Code)
		})
	}
}

func TestServer_GetDirectConversationMessages_OnlyParticipantCanList(t *testing.T) {
	user := db.User{ID: 1}

	store := &mockAdminStore{
		getDirectConversationByIDForUserFn: func(ctx context.Context, arg db.GetDirectConversationByIDForUserParams) (db.GetDirectConversationByIDForUserRow, error) {
			return db.GetDirectConversationByIDForUserRow{}, sql.ErrNoRows
		},
	}

	router, authToken := newChatTestRouter(t, store, &user)

	req, err := http.NewRequest(http.MethodGet, "/api/chat/conversations/88/messages?page=1&page_size=20", nil)
	require.NoError(t, err)
	req.Header.Set("Authorization", "Bearer "+authToken)

	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusNotFound, w.Code)
}

func TestServer_MarkDirectConversationRead_OnlyParticipantCanRead(t *testing.T) {
	user := db.User{ID: 1}

	store := &mockAdminStore{
		markDirectConversationReadFn: func(ctx context.Context, arg db.MarkDirectConversationReadParams) (db.DirectConversationParticipant, error) {
			return db.DirectConversationParticipant{}, sql.ErrNoRows
		},
	}

	router, authToken := newChatTestRouter(t, store, &user)

	req, err := http.NewRequest(http.MethodPost, "/api/chat/conversations/88/read", nil)
	require.NoError(t, err)
	req.Header.Set("Authorization", "Bearer "+authToken)

	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusNotFound, w.Code)
}

func TestServer_MarkDirectConversationRead_UpdatesUnreadState(t *testing.T) {
	user := db.User{ID: 1}
	updatedAt := time.Date(2026, 5, 7, 11, 30, 0, 0, time.UTC)

	store := &mockAdminStore{
		markDirectConversationReadFn: func(ctx context.Context, arg db.MarkDirectConversationReadParams) (db.DirectConversationParticipant, error) {
			require.Equal(t, int32(55), arg.ConversationID)
			require.Equal(t, user.ID, arg.UserID)
			return db.DirectConversationParticipant{
				ConversationID:    arg.ConversationID,
				UserID:            user.ID,
				LastReadMessageID: sql.NullInt64{Int64: 200, Valid: true},
				LastReadAt:        sql.NullTime{Time: updatedAt, Valid: true},
				UpdatedAt:         updatedAt,
				CreatedAt:         updatedAt,
			}, nil
		},
	}

	router, authToken := newChatTestRouter(t, store, &user)

	req, err := http.NewRequest(http.MethodPost, "/api/chat/conversations/55/read", nil)
	require.NoError(t, err)
	req.Header.Set("Authorization", "Bearer "+authToken)

	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)

	var resp ResponseAPI
	err = json.Unmarshal(w.Body.Bytes(), &resp)
	require.NoError(t, err)

	readState := resp.Data["read_state"].(map[string]interface{})
	require.EqualValues(t, 55, readState["conversation_id"])
	require.EqualValues(t, 0, readState["unread_count"])
	require.EqualValues(t, 200, readState["last_read_message_id"])
}

func TestServer_GetDirectConversationMessages_Pagination(t *testing.T) {
	user := db.User{ID: 1}
	base := time.Date(2026, 5, 7, 12, 0, 0, 0, time.UTC)

	store := &mockAdminStore{
		getDirectConversationByIDForUserFn: func(ctx context.Context, arg db.GetDirectConversationByIDForUserParams) (db.GetDirectConversationByIDForUserRow, error) {
			return db.GetDirectConversationByIDForUserRow{
				ConversationID:          11,
				ConnectedUserID:         2,
				FirstName:               "Jane",
				LastName:                "Doe",
				ProfilePictureUrl:       sql.NullString{String: "https://cdn.example.com/jane.png", Valid: true},
				Role:                    db.UserRoleUSER,
				CreatedAt:               base.Add(-time.Hour),
				UpdatedAt:               base,
				LastMessageID:           105,
				LastMessageSenderUserID: 1,
				LastMessageContent:      "latest",
				LastMessageCreatedAt:    base,
				UnreadCount:             1,
			}, nil
		},
		countDirectMessagesForConversationForUserFn: func(ctx context.Context, arg db.CountDirectMessagesForConversationForUserParams) (int64, error) {
			require.Equal(t, int32(11), arg.ConversationID)
			require.Equal(t, user.ID, arg.UserID)
			return 5, nil
		},
		listDirectMessagesForConversationForUserFn: func(ctx context.Context, arg db.ListDirectMessagesForConversationForUserParams) ([]db.ListDirectMessagesForConversationForUserRow, error) {
			require.EqualValues(t, 2, arg.LimitCount)
			require.EqualValues(t, 0, arg.OffsetCount)
			return []db.ListDirectMessagesForConversationForUserRow{
				{
					ID:             104,
					ConversationID: 11,
					SenderUserID:   2,
					Content:        "older latest page",
					CreatedAt:      base.Add(-time.Minute),
					UpdatedAt:      base.Add(-time.Minute),
				},
				{
					ID:             105,
					ConversationID: 11,
					SenderUserID:   1,
					Content:        "latest",
					CreatedAt:      base,
					UpdatedAt:      base,
				},
			}, nil
		},
	}

	router, authToken := newChatTestRouter(t, store, &user)

	req, err := http.NewRequest(http.MethodGet, "/api/chat/conversations/11/messages?page=1&page_size=2", nil)
	require.NoError(t, err)
	req.Header.Set("Authorization", "Bearer "+authToken)

	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)

	var resp ResponseAPI
	err = json.Unmarshal(w.Body.Bytes(), &resp)
	require.NoError(t, err)

	require.EqualValues(t, 1, resp.Data["page"])
	require.EqualValues(t, 2, resp.Data["page_size"])
	require.EqualValues(t, 5, resp.Data["total"])
	require.EqualValues(t, 3, resp.Data["total_pages"])
	require.Equal(t, true, resp.Data["has_next"])

	items := resp.Data["items"].([]interface{})
	require.Len(t, items, 2)

	first := items[0].(map[string]interface{})
	second := items[1].(map[string]interface{})
	require.EqualValues(t, 104, first["id"])
	require.EqualValues(t, 105, second["id"])

	conversation := resp.Data["conversation"].(map[string]interface{})
	require.EqualValues(t, 2, conversation["connected_user_id"])
	require.Equal(t, "Jane", conversation["first_name"])
	require.Equal(t, "Doe", conversation["last_name"])
	require.Equal(t, "https://cdn.example.com/jane.png", conversation["profile_picture_url"])
	require.Equal(t, "USER", conversation["role"])
}
