package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

type stubPushSender struct {
	sendFn func(ctx context.Context, req pushDispatchRequest) error
}

func (s stubPushSender) Send(ctx context.Context, req pushDispatchRequest) error {
	if s.sendFn != nil {
		return s.sendFn(ctx, req)
	}
	return nil
}

func TestServer_CreateNotification(t *testing.T) {
	tests := []struct {
		name          string
		params        CreateNotificationParams
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, notification db.Notification, err error)
	}{
		{
			name: "OK",
			params: CreateNotificationParams{
				UserID: 1,
				Type:   "WELCOME",
				Title:  "Welcome",
				Body:   "Hello World",
			},
			buildStubs: func(store *mockAdminStore) {
				store.createNotificationFn = func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
					return db.Notification{ID: 1, UserID: arg.UserID, Title: arg.Title}, nil
				}
			},
			checkResponse: func(t *testing.T, notification db.Notification, err error) {
				require.NoError(t, err)
				require.Equal(t, int32(1), notification.ID)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)
			server := &Server{store: store}

			got, err := server.CreateNotification(context.Background(), tt.params)
			tt.checkResponse(t, got, err)
		})
	}
}

func TestServer_CreateNotificationDispatchesPushBestEffort(t *testing.T) {
	store := &mockAdminStore{
		createNotificationFn: func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			return db.Notification{
				ID:        77,
				UserID:    arg.UserID,
				Type:      arg.Type,
				Title:     arg.Title,
				Body:      arg.Body,
				Priority:  arg.Priority,
				DeepLink:  arg.DeepLink,
				ImageUrl:  arg.ImageUrl,
				CreatedAt: time.Date(2026, 5, 10, 9, 0, 0, 0, time.UTC),
			}, nil
		},
		listActiveDevicePushTokensByUserFn: func(ctx context.Context, userID int32) ([]db.DevicePushToken, error) {
			require.Equal(t, int32(9), userID)
			return []db.DevicePushToken{
				{ID: 1, UserID: userID, Platform: "ios", PushToken: "token-a"},
			}, nil
		},
	}

	var got pushDispatchRequest
	server := &Server{
		store: store,
		pushSender: stubPushSender{
			sendFn: func(ctx context.Context, req pushDispatchRequest) error {
				got = req
				return nil
			},
		},
	}

	created, err := server.CreateNotification(context.Background(), CreateNotificationParams{
		UserID:   9,
		Type:     "DIRECT_MESSAGE_RECEIVED",
		Title:    "New message",
		Body:     "Alex sent you a message",
		Priority: "high",
	})
	require.NoError(t, err)
	require.Equal(t, int32(77), created.ID)
	require.Equal(t, int32(77), got.Notification.ID)
	require.Len(t, got.Tokens, 1)
	require.Equal(t, "token-a", got.Tokens[0].PushToken)
}

func TestServer_CreateNotificationIgnoresPushFailures(t *testing.T) {
	store := &mockAdminStore{
		createNotificationFn: func(ctx context.Context, arg db.CreateNotificationParams) (db.Notification, error) {
			return db.Notification{ID: 91, UserID: arg.UserID, Type: arg.Type, Title: arg.Title, Body: arg.Body}, nil
		},
		listActiveDevicePushTokensByUserFn: func(ctx context.Context, userID int32) ([]db.DevicePushToken, error) {
			return []db.DevicePushToken{{ID: 1, UserID: userID, Platform: "android", PushToken: "token-b"}}, nil
		},
	}

	server := &Server{
		store: store,
		pushSender: stubPushSender{
			sendFn: func(ctx context.Context, req pushDispatchRequest) error {
				return errors.New("provider offline")
			},
		},
	}

	created, err := server.CreateNotification(context.Background(), CreateNotificationParams{
		UserID: 1,
		Type:   "POST_COMMENT_RECEIVED",
		Title:  "New comment",
		Body:   "Jamie commented on your post",
	})
	require.NoError(t, err)
	require.Equal(t, int32(91), created.ID)
}

func TestServer_RegisterPushToken(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"platform":   "ios",
				"push_token": "token123",
			},
			buildStubs: func(store *mockAdminStore) {
				store.registerDevicePushTokenFn = func(ctx context.Context, arg db.RegisterDevicePushTokenParams) (db.DevicePushToken, error) {
					return db.DevicePushToken{}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)
			server := &Server{store: store}

			recorder := httptest.NewRecorder()
			data, _ := json.Marshal(tt.body)
			request, _ := http.NewRequest(http.MethodPost, "/api/notifications/devices", bytes.NewReader(data))

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.RegisterPushToken(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_ListNotifications(t *testing.T) {
	tests := []struct {
		name          string
		query         string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:  "OK",
			query: "page=1&page_size=10",
			buildStubs: func(store *mockAdminStore) {
				store.listNotificationsFn = func(ctx context.Context, arg db.ListNotificationsParams) ([]db.ListNotificationsRow, error) {
					return []db.ListNotificationsRow{{
						ID:       1,
						Type:     notificationTypeAIPlanUpdated,
						Title:    "AI Coach plan updated",
						Body:     "Your AI Coach plan was updated successfully. Review the latest schedule.",
						Priority: notificationPriorityNormal,
					}}, nil
				}
				store.countNotificationsFn = func(ctx context.Context, arg db.CountNotificationsParams) (int64, error) {
					return 1, nil
				}
				store.countUnreadNotificationsFn = func(ctx context.Context, userID int32) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
				items, ok := resp.Data["items"].([]interface{})
				require.True(t, ok)
				require.Len(t, items, 1)
				item, ok := items[0].(map[string]interface{})
				require.True(t, ok)
				require.Equal(t, notificationTypeAIPlanUpdated, item["type"])
				require.Equal(t, "AI Coach plan updated", item["title"])
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)
			server := &Server{store: store}

			recorder := httptest.NewRecorder()
			url := fmt.Sprintf("/api/notifications?%s", tt.query)
			request, _ := http.NewRequest(http.MethodGet, url, nil)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.ListNotifications(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_MarkNotificationRead(t *testing.T) {
	tests := []struct {
		name          string
		id            string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			id:   "1",
			buildStubs: func(store *mockAdminStore) {
				store.getNotificationDetailByIDFn = func(ctx context.Context, id int32) (db.GetNotificationDetailByIDRow, error) {
					return db.GetNotificationDetailByIDRow{ID: 1, UserID: 1}, nil
				}
				store.markNotificationReadFn = func(ctx context.Context, arg db.MarkNotificationReadParams) (db.Notification, error) {
					return db.Notification{ID: 1}, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)
			server := &Server{store: store}

			recorder := httptest.NewRecorder()
			url := fmt.Sprintf("/api/notifications/%s/read", tt.id)
			request, _ := http.NewRequest(http.MethodPost, url, nil)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Params = []gin.Param{{Key: "id", Value: tt.id}}
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.MarkNotificationRead(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_DeletePushToken(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"push_token": "token123",
			},
			buildStubs: func(store *mockAdminStore) {
				store.deactivateDevicePushTokenFn = func(ctx context.Context, arg db.DeactivateDevicePushTokenParams) (int64, error) {
					return 1, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "InvalidToken",
			body: gin.H{
				"push_token": " ",
			},
			buildStubs: func(store *mockAdminStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "InternalError",
			body: gin.H{
				"push_token": "token123",
			},
			buildStubs: func(store *mockAdminStore) {
				store.deactivateDevicePushTokenFn = func(ctx context.Context, arg db.DeactivateDevicePushTokenParams) (int64, error) {
					return 0, sql.ErrConnDone
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)
			server := &Server{store: store}

			recorder := httptest.NewRecorder()
			data, _ := json.Marshal(tt.body)
			request, _ := http.NewRequest(http.MethodDelete, "/api/notifications/devices", bytes.NewReader(data))

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.DeletePushToken(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_GetUnreadNotificationCount(t *testing.T) {
	tests := []struct {
		name          string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			buildStubs: func(store *mockAdminStore) {
				store.countUnreadNotificationsFn = func(ctx context.Context, userID int32) (int64, error) {
					return 5, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
				var resp ResponseAPI
				err := json.Unmarshal(recorder.Body.Bytes(), &resp)
				require.NoError(t, err)
				require.Equal(t, float64(5), resp.Data["unread_count"])
			},
		},
		{
			name: "InternalError",
			buildStubs: func(store *mockAdminStore) {
				store.countUnreadNotificationsFn = func(ctx context.Context, userID int32) (int64, error) {
					return 0, sql.ErrConnDone
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)
			server := &Server{store: store}

			recorder := httptest.NewRecorder()
			request, _ := http.NewRequest(http.MethodGet, "/api/notifications/unread_count", nil)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.GetUnreadNotificationCount(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_MarkNotificationsRead(t *testing.T) {
	tests := []struct {
		name          string
		body          gin.H
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			body: gin.H{
				"notification_ids": []int32{1, 2, 3},
			},
			buildStubs: func(store *mockAdminStore) {
				store.markNotificationsReadFn = func(ctx context.Context, arg db.MarkNotificationsReadParams) (int64, error) {
					return 3, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "EmptyIDs",
			body: gin.H{
				"notification_ids": []int32{},
			},
			buildStubs: func(store *mockAdminStore) {},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusBadRequest, recorder.Code)
			},
		},
		{
			name: "InternalError",
			body: gin.H{
				"notification_ids": []int32{1},
			},
			buildStubs: func(store *mockAdminStore) {
				store.markNotificationsReadFn = func(ctx context.Context, arg db.MarkNotificationsReadParams) (int64, error) {
					return 0, sql.ErrConnDone
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)
			server := &Server{store: store}

			recorder := httptest.NewRecorder()
			data, _ := json.Marshal(tt.body)
			request, _ := http.NewRequest(http.MethodPost, "/api/notifications/read", bytes.NewReader(data))

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.MarkNotificationsRead(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestServer_MarkAllNotificationsRead(t *testing.T) {
	tests := []struct {
		name          string
		buildStubs    func(store *mockAdminStore)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			buildStubs: func(store *mockAdminStore) {
				store.markAllNotificationsReadFn = func(ctx context.Context, userID int32) (int64, error) {
					return 10, nil
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "InternalError",
			buildStubs: func(store *mockAdminStore) {
				store.markAllNotificationsReadFn = func(ctx context.Context, userID int32) (int64, error) {
					return 0, sql.ErrConnDone
				}
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusInternalServerError, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			store := &mockAdminStore{}
			tt.buildStubs(store)
			server := &Server{store: store}

			recorder := httptest.NewRecorder()
			request, _ := http.NewRequest(http.MethodPost, "/api/notifications/read_all", nil)

			ctx, _ := gin.CreateTestContext(recorder)
			ctx.Request = request
			ctx.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{ID: 1})})

			server.MarkAllNotificationsRead(ctx)
			tt.checkResponse(t, recorder)
		})
	}
}

func Test_nullableString(t *testing.T) {
	tests := []struct {
		name  string
		value *string
		want  sql.NullString
	}{
		{name: "Valid", value: func() *string { s := "foo"; return &s }(), want: sql.NullString{String: "foo", Valid: true}},
		{name: "Nil", value: nil, want: sql.NullString{}},
		{name: "Empty", value: func() *string { s := ""; return &s }(), want: sql.NullString{}},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := nullableString(tt.value); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("nullableString() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_isSupportedPushPlatform(t *testing.T) {
	tests := []struct {
		name     string
		platform string
		want     bool
	}{
		{name: "iOS", platform: "ios", want: true},
		{name: "Android", platform: "android", want: true},
		{name: "Web", platform: "web", want: false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := isSupportedPushPlatform(tt.platform); got != tt.want {
				t.Errorf("isSupportedPushPlatform() = %v, want %v", got, tt.want)
			}
		})
	}
}
