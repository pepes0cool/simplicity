package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"reflect"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/gin-gonic/gin/binding"
	"github.com/go-playground/validator/v10"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	validator2 "github.com/pepes0cool/simplicity/validator"
	"github.com/stretchr/testify/require"
)

func Test_mapConnectionResponse(t *testing.T) {
	now := time.Now()
	type args struct {
		c db.UserConnection
	}
	tests := []struct {
		name string
		args args
		want connectionResponse
	}{
		{
			name: "Success",
			args: args{
				c: db.UserConnection{
					ID:             1,
					Status:         db.ConnectionStatusACTIVE,
					ConnectionType: db.ConnectionTypeFRIEND,
					InitiatedBy:    100,
					CreatedAt:      sql.NullTime{Time: now, Valid: true},
					UpdatedAt:      sql.NullTime{Time: now, Valid: true},
				},
			},
			want: connectionResponse{
				ID:             1,
				Status:         "ACTIVE",
				ConnectionType: "FRIEND",
				InitiatedBy:    100,
				CreatedAt:      now.Format(time.RFC3339),
				UpdatedAt:      now.Format(time.RFC3339),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := mapConnectionResponse(tt.args.c); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("mapConnectionResponse() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_mapConnectedUserResponse(t *testing.T) {
	now := time.Now()
	type args struct {
		row db.GetUserConnectionsRow
	}
	tests := []struct {
		name string
		args args
		want connectedUserResponse
	}{
		{
			name: "Success",
			args: args{
				row: db.GetUserConnectionsRow{
					ID:                1,
					ConnectionType:    db.ConnectionTypeFRIEND,
					ConnectedUserID:   200,
					FirstName:         "John",
					LastName:          "Doe",
					ProfilePictureUrl: sql.NullString{String: "http://pic.url", Valid: true},
					CreatedAt:         sql.NullTime{Time: now, Valid: true},
				},
			},
			want: connectedUserResponse{
				ConnectionID:      1,
				ConnectionType:    "FRIEND",
				ConnectedUserID:   200,
				FirstName:         "John",
				LastName:          "Doe",
				ProfilePictureUrl: func() *string { s := "http://pic.url"; return &s }(),
				ConnectedAt:       now.Format(time.RFC3339),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := mapConnectedUserResponse(tt.args.row); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("mapConnectedUserResponse() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_mapPendingRequestResponse(t *testing.T) {
	now := time.Now()
	type args struct {
		row db.GetPendingConnectionRequestsRow
	}
	tests := []struct {
		name string
		args args
		want pendingRequestResponse
	}{
		{
			name: "Success",
			args: args{
				row: db.GetPendingConnectionRequestsRow{
					ID:                1,
					ConnectionType:    db.ConnectionTypeFRIEND,
					RequesterID:       100,
					FirstName:         "Jane",
					LastName:          "Doe",
					ProfilePictureUrl: sql.NullString{String: "http://pic.url", Valid: true},
					RequesterNote:     sql.NullString{String: "Hello", Valid: true},
					CreatedAt:         sql.NullTime{Time: now, Valid: true},
				},
			},
			want: pendingRequestResponse{
				ConnectionID:      1,
				ConnectionType:    "FRIEND",
				RequesterID:       100,
				FirstName:         "Jane",
				LastName:          "Doe",
				ProfilePictureUrl: func() *string { s := "http://pic.url"; return &s }(),
				Note:              func() *string { s := "Hello"; return &s }(),
				RequestedAt:       now.Format(time.RFC3339),
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := mapPendingRequestResponse(tt.args.row); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("mapPendingRequestResponse() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_formatNullTime(t *testing.T) {
	now := time.Now()
	type args struct {
		t sql.NullTime
	}
	tests := []struct {
		name string
		args args
		want string
	}{
		{
			name: "Valid",
			args: args{t: sql.NullTime{Time: now, Valid: true}},
			want: now.Format(time.RFC3339),
		},
		{
			name: "Invalid",
			args: args{t: sql.NullTime{Valid: false}},
			want: "",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := formatNullTime(tt.args.t); got != tt.want {
				t.Errorf("formatNullTime() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_nullStringPtr(t *testing.T) {
	type args struct {
		ns sql.NullString
	}
	tests := []struct {
		name string
		args args
		want *string
	}{
		{
			name: "Valid",
			args: args{ns: sql.NullString{String: "test", Valid: true}},
			want: func() *string { s := "test"; return &s }(),
		},
		{
			name: "Invalid",
			args: args{ns: sql.NullString{Valid: false}},
			want: nil,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := nullStringPtr(tt.args.ns); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("nullStringPtr() = %v, want %v", got, tt.want)
			}
		})
	}
}

func newConnectionTestRouter(t *testing.T, store db.Store, requestUser *db.User) (*gin.Engine, string, token.Maker) {
	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	validate, ok := binding.Validator.Engine().(*validator.Validate)
	if ok {
		_ = validate.RegisterValidation("email_validation", validator2.ValidateEmail)
	}

	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.GET("/api/connections", server.GetConnections)
	authGroup.GET("/api/connections/requests", server.GetPendingRequests)
	authGroup.POST("/api/connections/request", server.InitiateConnection)
	authGroup.PUT("/api/connections/:user_id/accept", server.AcceptConnection)
	authGroup.PUT("/api/connections/:user_id/reject", server.RejectConnection)

	var authToken string
	if requestUser != nil {
		payload := token.NewUserPayload(*requestUser)
		authToken, err = maker.CreateToken(payload, time.Minute)
		require.NoError(t, err)
	}

	return router, authToken, maker
}

func TestServer_GetConnections(t *testing.T) {
	user := db.User{ID: 1}
	connections := []db.GetUserConnectionsRow{
		{
			ID:              10,
			ConnectionType:  db.ConnectionTypeFRIEND,
			ConnectedUserID: 2,
			FirstName:       "Friend",
			LastName:        "One",
		},
	}

	store := &mockAdminStore{
		getUserConnectionsFn: func(ctx context.Context, userID int32) ([]db.GetUserConnectionsRow, error) {
			require.Equal(t, user.ID, userID)
			return connections, nil
		},
	}

	router, token, _ := newConnectionTestRouter(t, store, &user)

	req, _ := http.NewRequest(http.MethodGet, "/api/connections", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_GetPendingRequests(t *testing.T) {
	user := db.User{ID: 1}
	requests := []db.GetPendingConnectionRequestsRow{
		{
			ID:             10,
			ConnectionType: db.ConnectionTypeFRIEND,
			RequesterID:    2,
			FirstName:      "Requester",
			LastName:       "One",
		},
	}

	store := &mockAdminStore{
		getPendingConnectionRequestsFn: func(ctx context.Context, userID int32) ([]db.GetPendingConnectionRequestsRow, error) {
			require.Equal(t, user.ID, userID)
			return requests, nil
		},
	}

	router, token, _ := newConnectionTestRouter(t, store, &user)

	req, _ := http.NewRequest(http.MethodGet, "/api/connections/requests", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_InitiateConnection(t *testing.T) {
	user := db.User{ID: 1, Role: db.UserRoleUSER}
	targetUser := db.User{ID: 2, Role: db.UserRoleUSER}

	store := &mockAdminStore{
		getUserByIdFn: func(ctx context.Context, id int32) (db.User, error) {
			if id == targetUser.ID {
				return targetUser, nil
			}
			return db.User{}, sql.ErrNoRows
		},
		getConnectionFn: func(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error) {
			return db.UserConnection{}, sql.ErrNoRows
		},
		createConnectionRequestFn: func(ctx context.Context, arg db.CreateConnectionRequestParams) (db.UserConnection, error) {
			return db.UserConnection{
				ID:             100,
				Status:         db.ConnectionStatusPENDING,
				ConnectionType: arg.ConnectionType,
				InitiatedBy:    arg.RequesterID,
			}, nil
		},
	}

	router, token, _ := newConnectionTestRouter(t, store, &user)

	reqBody := initiateConnectionReq{
		TargetID:       targetUser.ID,
		ConnectionType: "FRIEND",
		Notes:          "Hey",
	}
	body, _ := json.Marshal(reqBody)

	req, _ := http.NewRequest(http.MethodPost, "/api/connections/request", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusCreated, w.Code)
}

func TestServer_AcceptConnection(t *testing.T) {
	user := db.User{ID: 1}
	targetID := int32(2)

	store := &mockAdminStore{
		getConnectionFn: func(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error) {
			return db.UserConnection{
				ID:          10,
				Status:      db.ConnectionStatusPENDING,
				InitiatedBy: targetID,
			}, nil
		},
		updateConnectionStatusFn: func(ctx context.Context, arg db.UpdateConnectionStatusParams) (db.UserConnection, error) {
			require.Equal(t, db.ConnectionStatusACTIVE, arg.Status)
			return db.UserConnection{ID: 10, Status: db.ConnectionStatusACTIVE}, nil
		},
	}

	router, token, _ := newConnectionTestRouter(t, store, &user)

	req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/connections/%d/accept", targetID), nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_RejectConnection(t *testing.T) {
	user := db.User{ID: 1}
	targetID := int32(2)

	store := &mockAdminStore{
		getConnectionFn: func(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error) {
			return db.UserConnection{
				ID:          10,
				Status:      db.ConnectionStatusPENDING,
				InitiatedBy: targetID,
			}, nil
		},
		updateConnectionStatusFn: func(ctx context.Context, arg db.UpdateConnectionStatusParams) (db.UserConnection, error) {
			require.Equal(t, db.ConnectionStatusREJECTED, arg.Status)
			return db.UserConnection{ID: 10, Status: db.ConnectionStatusREJECTED}, nil
		},
	}

	router, token, _ := newConnectionTestRouter(t, store, &user)

	req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/connections/%d/reject", targetID), nil)
	req.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	router.ServeHTTP(w, req)

	require.Equal(t, http.StatusOK, w.Code)
}

func TestServer_updateConnectionStatus(t *testing.T) {
	// Already tested via Accept/Reject but for completeness:
	user := db.User{ID: 1}
	targetID := int32(2)

	store := &mockAdminStore{
		getConnectionFn: func(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error) {
			return db.UserConnection{
				ID:          10,
				Status:      db.ConnectionStatusPENDING,
				InitiatedBy: targetID,
			}, nil
		},
		updateConnectionStatusFn: func(ctx context.Context, arg db.UpdateConnectionStatusParams) (db.UserConnection, error) {
			return db.UserConnection{ID: 10, Status: arg.Status}, nil
		},
	}

	server := &Server{store: store}
	
	t.Run("Valid", func(t *testing.T) {
		router, token, _ := newConnectionTestRouter(t, store, &user)
		req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/connections/%d/accept", targetID), nil)
		req.Header.Set("Authorization", "Bearer "+token)
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)
		require.Equal(t, http.StatusOK, w.Code)
	})

	t.Run("NotPending", func(t *testing.T) {
		store.getConnectionFn = func(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error) {
			return db.UserConnection{Status: db.ConnectionStatusACTIVE}, nil
		}
		router, token, _ := newConnectionTestRouter(t, store, &user)
		req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/connections/%d/accept", targetID), nil)
		req.Header.Set("Authorization", "Bearer "+token)
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)
		require.Equal(t, http.StatusBadRequest, w.Code)
	})

	t.Run("OwnInitialization", func(t *testing.T) {
		store.getConnectionFn = func(ctx context.Context, arg db.GetConnectionParams) (db.UserConnection, error) {
			return db.UserConnection{Status: db.ConnectionStatusPENDING, InitiatedBy: user.ID}, nil
		}
		router, token, _ := newConnectionTestRouter(t, store, &user)
		req, _ := http.NewRequest(http.MethodPut, fmt.Sprintf("/api/connections/%d/accept", targetID), nil)
		req.Header.Set("Authorization", "Bearer "+token)
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)
		require.Equal(t, http.StatusForbidden, w.Code)
	})

	_ = server // Avoid unused warning if needed, but we use it via router
}
