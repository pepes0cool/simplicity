package api

import (
	"reflect"
	"testing"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	_ "github.com/pepes0cool/simplicity/docs"
	"github.com/pepes0cool/simplicity/token"
	"github.com/pepes0cool/simplicity/util"
)

func TestNewServer(t *testing.T) {
	type args struct {
		config util.Config
		store  db.Store
	}
	tests := []struct {
		name    string
		args    args
		want    *Server
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := NewServer(tt.args.config, tt.args.store)
			if (err != nil) != tt.wantErr {
				t.Fatalf("NewServer() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("NewServer() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_SetUpRouter(t *testing.T) {
	tests := []struct {
		name   string
		server *Server
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.SetUpRouter()
		})
	}
}

func TestServer_Start(t *testing.T) {
	type args struct {
		address string
	}
	tests := []struct {
		name    string
		server  *Server
		args    args
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if err := tt.server.Start(tt.args.address); (err != nil) != tt.wantErr {
				t.Errorf("Server.Start() error = %v, wantErr %v", err, tt.wantErr)
			}
		})
	}
}

func TestServer_Router(t *testing.T) {
	tests := []struct {
		name   string
		server *Server
		want   *gin.Engine
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.server.Router(); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("Server.Router() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_TokenMaker(t *testing.T) {
	tests := []struct {
		name   string
		server *Server
		want   token.Maker
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.server.TokenMaker(); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("Server.TokenMaker() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestServer_emailWorker(t *testing.T) {
	tests := []struct {
		name   string
		server *Server
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.server.emailWorker()
		})
	}
}
