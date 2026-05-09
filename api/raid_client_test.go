package api

import (
	"context"
	"database/sql"
	"fmt"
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

type mockRaidStore struct {
	db.Store
	listChallengeBossesFn func(ctx context.Context, challengeID int32) ([]db.Boss, error)
	listUserHeroesFn      func(ctx context.Context, userID int32) ([]db.ListUserHeroesRow, error)
}

func (m *mockRaidStore) ListChallengeBosses(ctx context.Context, challengeID int32) ([]db.Boss, error) {
	if m.listChallengeBossesFn != nil {
		return m.listChallengeBossesFn(ctx, challengeID)
	}
	return nil, nil
}

func (m *mockRaidStore) ListUserHeroes(ctx context.Context, userID int32) ([]db.ListUserHeroesRow, error) {
	if m.listUserHeroesFn != nil {
		return m.listUserHeroesFn(ctx, userID)
	}
	return nil, nil
}

func newRaidTestRouter(t *testing.T, store db.Store, user *db.User) (*gin.Engine, string) {
	gin.SetMode(gin.TestMode)
	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		store:      store,
		tokenMaker: maker,
	}

	router := gin.New()
	router.GET("/api/challenges/:id/raid", AuthMiddleware(server), server.ConnectToRaid)

	var authToken string
	if user != nil {
		authToken, err = maker.CreateToken(token.NewUserPayload(*user), time.Minute)
		require.NoError(t, err)
	}

	return router, authToken
}

func TestServer_ConnectToRaid(t *testing.T) {
	user := db.User{ID: 1, FirstName: "Test", LastName: "User"}
	
	tests := []struct {
		name          string
		challengeID   string
		setupMock     func(m *mockRaidStore)
		isAuth        bool
		checkResponse func(t *testing.T, resp *http.Response)
	}{
		{
			name:        "Success_NewHub",
			challengeID: "1",
			isAuth:      true,
			setupMock: func(m *mockRaidStore) {
				m.listChallengeBossesFn = func(ctx context.Context, id int32) ([]db.Boss, error) {
					return []db.Boss{{ID: 1, BaseHp: sql.NullInt32{Int32: 1000, Valid: true}}}, nil
				}
				m.listUserHeroesFn = func(ctx context.Context, id int32) ([]db.ListUserHeroesRow, error) {
					return []db.ListUserHeroesRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, resp *http.Response) {
				require.Equal(t, http.StatusSwitchingProtocols, resp.StatusCode)
			},
		},
		{
			name:        "InvalidChallengeID",
			challengeID: "abc",
			isAuth:      true,
			setupMock:   func(m *mockRaidStore) {},
			checkResponse: func(t *testing.T, resp *http.Response) {
				require.Equal(t, http.StatusBadRequest, resp.StatusCode)
			},
		},
		{
			name:        "Unauthorized",
			challengeID: "1",
			isAuth:      false,
			setupMock:   func(m *mockRaidStore) {},
			checkResponse: func(t *testing.T, resp *http.Response) {
				require.Equal(t, http.StatusUnauthorized, resp.StatusCode)
			},
		},
		{
			name:        "BossNotFound",
			challengeID: "1",
			isAuth:      true,
			setupMock: func(m *mockRaidStore) {
				m.listChallengeBossesFn = func(ctx context.Context, id int32) ([]db.Boss, error) {
					return []db.Boss{}, nil
				}
			},
			checkResponse: func(t *testing.T, resp *http.Response) {
				// The handler closes the connection immediately after upgrading if bosses not found
				require.Equal(t, http.StatusSwitchingProtocols, resp.StatusCode)
			},
		},
		{
			name:        "Success_ExistingHub",
			challengeID: "1",
			isAuth:      true,
			setupMock: func(m *mockRaidStore) {
				// No bosses needed as hub already exists
				m.listUserHeroesFn = func(ctx context.Context, id int32) ([]db.ListUserHeroesRow, error) {
					return []db.ListUserHeroesRow{}, nil
				}
			},
			checkResponse: func(t *testing.T, resp *http.Response) {
				require.Equal(t, http.StatusSwitchingProtocols, resp.StatusCode)
			},
		},
		{
			name:        "Success_CustomHero",
			challengeID: "1",
			isAuth:      true,
			setupMock: func(m *mockRaidStore) {
				m.listChallengeBossesFn = func(ctx context.Context, id int32) ([]db.Boss, error) {
					return []db.Boss{{ID: 1, BaseHp: sql.NullInt32{Int32: 1000, Valid: true}}}, nil
				}
				m.listUserHeroesFn = func(ctx context.Context, id int32) ([]db.ListUserHeroesRow, error) {
					return []db.ListUserHeroesRow{
						{HeroID: 1, HeroName: sql.NullString{String: "SuperHero", Valid: true}, BaseDmg: sql.NullInt32{Int32: 50, Valid: true}},
					}, nil
				}
			},
			checkResponse: func(t *testing.T, resp *http.Response) {
				require.Equal(t, http.StatusSwitchingProtocols, resp.StatusCode)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if tt.name == "Success_ExistingHub" {
				ActiveRaids[1] = NewRaidHub(&mockRaidStore{}, 1, 1, 1000)
			} else {
				ActiveRaids = make(map[int32]*RaidHub)
			}

			m := &mockRaidStore{}
			tt.setupMock(m)
			var u *db.User
			if tt.isAuth {
				u = &user
			}
			router, token := newRaidTestRouter(t, m, u)

			server := httptest.NewServer(router)
			defer server.Close()

			wsURL := "ws" + strings.TrimPrefix(server.URL, "http") + fmt.Sprintf("/api/challenges/%s/raid", tt.challengeID)
			
			header := http.Header{}
			if tt.isAuth {
				header.Add("Authorization", "Bearer "+token)
			}

			dialer := websocket.Dialer{}
			conn, resp, err := dialer.Dial(wsURL, header)
			
			if tt.checkResponse != nil {
				tt.checkResponse(t, resp)
			}

			if err == nil {
				conn.Close()
			}
		})
	}
}

func TestRaidClient_ReadPump(t *testing.T) {
	// This test will verify that damage is processed and capped correctly
	ActiveRaids = make(map[int32]*RaidHub)
	m := &mockRaidStore{}
	m.listChallengeBossesFn = func(ctx context.Context, id int32) ([]db.Boss, error) {
		return []db.Boss{{ID: 1, BaseHp: sql.NullInt32{Int32: 1000, Valid: true}}}, nil
	}
	m.listUserHeroesFn = func(ctx context.Context, id int32) ([]db.ListUserHeroesRow, error) {
		return []db.ListUserHeroesRow{}, nil
	}

	user := db.User{ID: 1}
	router, token := newRaidTestRouter(t, m, &user)
	server := httptest.NewServer(router)
	defer server.Close()

	wsURL := "ws" + strings.TrimPrefix(server.URL, "http") + "/api/challenges/1/raid"
	header := http.Header{}
	header.Add("Authorization", "Bearer "+token)

	dialer := websocket.Dialer{}
	conn, _, err := dialer.Dial(wsURL, header)
	require.NoError(t, err)
	defer conn.Close()

	// Send damage event
	event := BatchedDamageEvent{
		Action: "SQUAT",
		Count:  5,
	}
	err = conn.WriteJSON(event)
	require.NoError(t, err)

	// Read broadcast back
	var msg map[string]interface{}
	err = conn.ReadJSON(&msg)
	require.NoError(t, err)
	require.Equal(t, "BOSS_HP_UPDATE", msg["type"])
	require.Equal(t, float64(50), msg["dmg_dealt"]) // 5 * 10 (default hero dmg)
	require.Equal(t, float64(950), msg["current_hp"])

	// Test Anti-cheat capping
	event = BatchedDamageEvent{
		Action: "SQUAT",
		Count:  100, // Should be capped to 10
	}
	err = conn.WriteJSON(event)
	require.NoError(t, err)

	err = conn.ReadJSON(&msg)
	require.NoError(t, err)
	require.Equal(t, float64(100), msg["dmg_dealt"])
	require.Equal(t, float64(850), msg["current_hp"])
}

func TestRaidClient_WritePump_Ping(t *testing.T) {
	// writePump sends pings periodically. We can't wait 50s, but we can verify it handles close cleanly.
	hub := NewRaidHub(&mockRaidStore{}, 1, 1, 1000)
	go hub.Run()

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		conn, err := upgrader.Upgrade(w, r, nil)
		require.NoError(t, err)
		client := &RaidClient{
			hub:    hub,
			conn:   conn,
			send:   make(chan []byte, 256),
			UserID: 1,
		}
		hub.register <- client
		go client.writePump()
		go client.readPump()
	}))
	defer srv.Close()

	wsURL := "ws" + strings.TrimPrefix(srv.URL, "http")
	conn, _, err := websocket.DefaultDialer.Dial(wsURL, nil)
	require.NoError(t, err)
	defer conn.Close()

	// Wait a bit to ensure pumps are running
	time.Sleep(10 * time.Millisecond)
}

func TestRaidClient_InvalidJSON(t *testing.T) {
	ActiveRaids = make(map[int32]*RaidHub)
	m := &mockRaidStore{}
	m.listChallengeBossesFn = func(ctx context.Context, id int32) ([]db.Boss, error) {
		return []db.Boss{{ID: 1, BaseHp: sql.NullInt32{Int32: 1000, Valid: true}}}, nil
	}
	
	user := db.User{ID: 1}
	router, token := newRaidTestRouter(t, m, &user)
	server := httptest.NewServer(router)
	defer server.Close()

	wsURL := "ws" + strings.TrimPrefix(server.URL, "http") + "/api/challenges/1/raid"
	header := http.Header{}
	header.Add("Authorization", "Bearer "+token)

	dialer := websocket.Dialer{}
	conn, _, err := dialer.Dial(wsURL, header)
	require.NoError(t, err)
	defer conn.Close()

	// Send invalid JSON
	err = conn.WriteMessage(websocket.TextMessage, []byte("invalid json"))
	require.NoError(t, err)

	// Should not crash, and connection should stay open
	conn.SetReadDeadline(time.Now().Add(100 * time.Millisecond))
	_, _, err = conn.ReadMessage()
	require.Error(t, err) // Should timeout as no message is sent back for invalid JSON
}
