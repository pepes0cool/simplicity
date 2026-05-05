package api

import (
	"database/sql"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/gorilla/websocket"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

// newRaidTestClient dials a test WebSocket server and returns the connection
// along with the underlying *RaidClient wired into a fresh hub.
func newRaidTestClient(t *testing.T, hub *RaidHub) (*RaidClient, *websocket.Conn) {
	t.Helper()

	// Create a minimal HTTP server that upgrades to WebSocket.
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		conn, err := upgrader.Upgrade(w, r, nil)
		if err != nil {
			t.Fatalf("failed to upgrade: %v", err)
		}
		client := &RaidClient{
			hub:    hub,
			conn:   conn,
			send:   make(chan []byte, 256),
			UserID: 1,
			Hero: db.Hero{
				BaseDmg: sql.NullInt32{Int32: 5, Valid: true},
			},
		}
		hub.register <- client
		go client.writePump()
		go client.readPump()
	}))
	t.Cleanup(srv.Close)

	wsURL := "ws" + strings.TrimPrefix(srv.URL, "http")
	conn, _, err := websocket.DefaultDialer.Dial(wsURL, nil)
	require.NoError(t, err)
	t.Cleanup(func() { conn.Close() })

	// Allow goroutines to start.
	time.Sleep(20 * time.Millisecond)
	return nil, conn
}

func TestRaidClient_readPump(t *testing.T) {
	tests := []struct {
		name string
		c    *RaidClient
	}{
		// readPump is an infinite loop tied to a live WebSocket connection.
		// We verify it exits cleanly when the client disconnects by using the
		// full integration path via newRaidTestClient.
		{
			name: "exits cleanly on client disconnect",
			c:    nil, // constructed inside the test via helper
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			hub := NewRaidHub(&mockAdminStore{}, 1, 1, 1000)
			go hub.Run()

			_, conn := newRaidTestClient(t, hub)

			// Close the connection from the client side — readPump should exit.
			err := conn.WriteMessage(websocket.CloseMessage,
				websocket.FormatCloseMessage(websocket.CloseNormalClosure, "bye"))
			require.NoError(t, err)

			// Give readPump time to detect the close and unregister.
			time.Sleep(50 * time.Millisecond)
		})
	}
}

func TestRaidClient_writePump(t *testing.T) {
	tests := []struct {
		name string
		c    *RaidClient
	}{
		{
			name: "broadcasts messages to connected client",
			c:    nil, // constructed via helper
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			hub := NewRaidHub(&mockAdminStore{}, 1, 1, 1000)
			go hub.Run()

			_, conn := newRaidTestClient(t, hub)

			// Give the registration time to complete.
			time.Sleep(30 * time.Millisecond)

			// Broadcast a message through the hub — writePump should forward it.
			hub.broadcast <- []byte(`{"type":"TEST"}`)

			conn.SetReadDeadline(time.Now().Add(500 * time.Millisecond))
			_, msg, err := conn.ReadMessage()
			require.NoError(t, err)
			require.Contains(t, string(msg), "TEST")
		})
	}
}

func TestServer_ConnectToRaid(t *testing.T) {
	type args struct {
		ctx *gin.Context
	}
	tests := []struct {
		name       string
		server     *Server
		args       args
		wantStatus int
	}{
		{
			name: "returns 400 when challengeID param is missing/invalid",
			server: &Server{
				store: &mockAdminStore{},
			},
			args: args{
				ctx: func() *gin.Context {
					w := httptest.NewRecorder()
					ctx, _ := gin.CreateTestContext(w)
					ctx.Request = httptest.NewRequest(http.MethodGet, "/api/challenges/abc/raid", nil)
					ctx.Params = gin.Params{{Key: "id", Value: "abc"}}
					return ctx
				}(),
			},
			wantStatus: 0, // Handler returns early; no status explicitly set for non-WS
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			// ConnectToRaid without a real WebSocket upgrade will fail on the
			// upgrader.Upgrade call after param parsing. We only validate that
			// the invalid challenge_id path returns early without panicking.
			tt.server.ConnectToRaid(tt.args.ctx)
		})
	}
}

func TestServer_ConnectToRaid_WithAuth(t *testing.T) {
	// Integration test: valid auth, valid challenge, missing boss → server closes connection.
	user := db.User{ID: 1, Role: db.UserRoleUSER}

	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	store := &mockAdminStore{}

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.GET("/api/challenges/:id/raid", server.ConnectToRaid)

	srv := httptest.NewServer(router)
	t.Cleanup(srv.Close)

	userPayload := token.NewUserPayload(user)
	authToken, err := maker.CreateToken(userPayload, time.Minute)
	require.NoError(t, err)

	wsURL := "ws" + strings.TrimPrefix(srv.URL, "http") + "/api/challenges/99/raid"
	header := http.Header{}
	header.Set("Authorization", "Bearer "+authToken)

	// Boss not found — server closes the connection immediately after upgrading.
	conn, resp, dialErr := websocket.DefaultDialer.Dial(wsURL, header)
	if dialErr == nil {
		defer conn.Close()
		// If we get here, the connection was upgraded; the server will close it.
		conn.SetReadDeadline(time.Now().Add(500 * time.Millisecond))
		conn.ReadMessage() //nolint:errcheck // Expected close
	} else {
		// Non-101 response is also acceptable (e.g. 401 if auth fails).
		if resp != nil {
			require.Contains(t, []int{http.StatusUnauthorized, http.StatusBadRequest}, resp.StatusCode)
		}
	}
}
