package api

import (
	"testing"

	"github.com/gin-gonic/gin"
)

func TestRaidClient_readPump(t *testing.T) {
	tests := []struct {
		name string
		c    *RaidClient
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.c.readPump()
		})
	}
}

func TestRaidClient_writePump(t *testing.T) {
	tests := []struct {
		name string
		c    *RaidClient
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.c.writePump()
		})
	}
}

func TestServer_ConnectToRaid(t *testing.T) {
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
			tt.server.ConnectToRaid(tt.args.ctx)
		})
	}
}
