package api

import (
	"reflect"
	"testing"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
)

func TestServer_CheckEmailAvailability(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.CheckEmailAvailability(tt.args.ctx)
		})
	}
}

func TestServer_RequestOTP(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.RequestOTP(tt.args.ctx)
		})
	}
}

func TestServer_VerifyOTP(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.VerifyOTP(tt.args.ctx)
		})
	}
}

func TestNewUserResponse(t *testing.T) {
	type args struct {
		user db.User
	}
	tests := []struct {
		name string
		args args
		want UserResponse
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := NewUserResponse(tt.args.user); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("NewUserResponse() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_LoginUser(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.LoginUser(tt.args.ctx)
		})
	}
}

func TestServer_ViewUserInformation(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.ViewUserInformation(tt.args.ctx)
		})
	}
}

func TestServer_UpdateUser(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.UpdateUser(tt.args.ctx)
		})
	}
}

func TestServer_DeleteUser(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.DeleteUser(tt.args.ctx)
		})
	}
}

func TestServer_RefreshToken(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.RefreshToken(tt.args.ctx)
		})
	}
}

func TestServer_Logout(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name   string
		server *Server
		args   args
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.Logout(tt.args.ctx)
		})
	}
}

func TestServer_VerifyPermission(t *testing.T) {
	type args struct {
		ctx         *gin.Context
		VerifyRoles []db.UserRole
	}
	tests := []struct {
		name   string
		server *Server
		args   args
		want   *token2.Payload
		want1  int
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, got1 := tt.server.VerifyPermission(tt.args.ctx, tt.args.VerifyRoles...)
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("Server.VerifyPermission() got = %v, want %v", got, tt.want)
			}
			if got1 != tt.want1 {
				t.Errorf("Server.VerifyPermission() got1 = %v, want %v", got1, tt.want1)
			}
		})
	}
}

func TestServer_GetPayload(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name    string
		server  *Server
		args    args
		want    *token2.Payload
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := tt.server.GetPayload(tt.args.ctx)
			if (err != nil) != tt.wantErr {
				t.Fatalf("Server.GetPayload() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("Server.GetPayload() = %v, want %v", got, tt.want)
			}
		})
	}
}
