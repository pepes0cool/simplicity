package api

import (
	"testing"

	"github.com/gin-gonic/gin"
)

func TestServer_AdminInitializeStoreItem(t *testing.T) {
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
			tt.server.AdminInitializeStoreItem(tt.args.ctx)
		})
	}
}

func TestServer_AdminCreateStoreItem(t *testing.T) {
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
			tt.server.AdminCreateStoreItem(tt.args.ctx)
		})
	}
}

func TestServer_AdminUpdateStoreItem(t *testing.T) {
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
			tt.server.AdminUpdateStoreItem(tt.args.ctx)
		})
	}
}

func TestServer_AdminDeleteStoreItem(t *testing.T) {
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
			tt.server.AdminDeleteStoreItem(tt.args.ctx)
		})
	}
}

func TestServer_AdminInitStoreItemUpload(t *testing.T) {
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
			tt.server.AdminInitStoreItemUpload(tt.args.ctx)
		})
	}
}

func TestServer_ListStoreItems(t *testing.T) {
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
			tt.server.ListStoreItems(tt.args.ctx)
		})
	}
}

func TestServer_RedeemStoreItem(t *testing.T) {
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
			tt.server.RedeemStoreItem(tt.args.ctx)
		})
	}
}
