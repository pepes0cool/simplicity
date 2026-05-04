package api

import (
	"context"
	"testing"
	"time"

	"github.com/pepes0cool/simplicity/util"
)

func TestServer_getCurrentRefreshKey(t *testing.T) {
	type args struct {
		userID int32
	}
	tests := []struct {
		name   string
		server *Server
		args   args
		want   string
	}{
		{
			name:   "Success",
			server: &Server{},
			args:   args{userID: 1},
			want:   "current_refresh:1",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.server.getCurrentRefreshKey(tt.args.userID); got != tt.want {
				t.Errorf("Server.getCurrentRefreshKey() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_storeCurrentRefreshToken(t *testing.T) {
	server := &Server{
		Cloud: &CloudOps{
			redis: redisTestClient,
		},
		util: &Util{
			config: util.Config{
				RefreshTokenDuration: time.Minute,
			},
		},
	}

	type args struct {
		ctx          context.Context
		userID       int32
		refreshToken string
	}
	tests := []struct {
		name    string
		server  *Server
		args    args
		wantErr bool
	}{
		{
			name:   "Success",
			server: server,
			args: args{
				ctx:          context.Background(),
				userID:       1,
				refreshToken: "token-123",
			},
			wantErr: false,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if err := tt.server.storeCurrentRefreshToken(tt.args.ctx, tt.args.userID, tt.args.refreshToken); (err != nil) != tt.wantErr {
				t.Errorf("Server.storeCurrentRefreshToken() error = %v, wantErr %v", err, tt.wantErr)
			}
		})
	}
}

func TestServer_getStoredRefreshToken(t *testing.T) {
	server := &Server{
		Cloud: &CloudOps{
			redis: redisTestClient,
		},
	}

	ctx := context.Background()
	userID := int32(2)
	token := "token-456"
	key := server.getCurrentRefreshKey(userID)
	redisTestClient.Set(ctx, key, token, time.Minute)

	type args struct {
		ctx    context.Context
		userID int32
	}
	tests := []struct {
		name    string
		server  *Server
		args    args
		want    string
		wantErr bool
	}{
		{
			name:   "Success",
			server: server,
			args: args{
				ctx:    ctx,
				userID: userID,
			},
			want:    token,
			wantErr: false,
		},
		{
			name:   "NotFound",
			server: server,
			args: args{
				ctx:    ctx,
				userID: 999,
			},
			want:    "",
			wantErr: true,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := tt.server.getStoredRefreshToken(tt.args.ctx, tt.args.userID)
			if (err != nil) != tt.wantErr {
				t.Fatalf("Server.getStoredRefreshToken() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if got != tt.want {
				t.Errorf("Server.getStoredRefreshToken() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_deleteCurrentRefreshToken(t *testing.T) {
	server := &Server{
		Cloud: &CloudOps{
			redis: redisTestClient,
		},
	}

	ctx := context.Background()
	userID := int32(3)
	token := "token-789"
	key := server.getCurrentRefreshKey(userID)
	redisTestClient.Set(ctx, key, token, time.Minute)

	type args struct {
		ctx    context.Context
		userID int32
	}
	tests := []struct {
		name    string
		server  *Server
		args    args
		wantErr bool
	}{
		{
			name:   "Success",
			server: server,
			args: args{
				ctx:    ctx,
				userID: userID,
			},
			wantErr: false,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if err := tt.server.deleteCurrentRefreshToken(tt.args.ctx, tt.args.userID); (err != nil) != tt.wantErr {
				t.Errorf("Server.deleteCurrentRefreshToken() error = %v, wantErr %v", err, tt.wantErr)
			}

			// Verify it's actually deleted
			_, err := redisTestClient.Get(ctx, server.getCurrentRefreshKey(tt.args.userID)).Result()
			if err == nil {
				t.Errorf("expected token to be deleted, but it still exists")
			}
		})
	}
}
