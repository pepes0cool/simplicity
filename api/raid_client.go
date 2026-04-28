package api

import (
	"database/sql"
	"encoding/json"
	"log"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/gorilla/websocket"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

var upgrader = websocket.Upgrader{
	ReadBufferSize:  1024,
	WriteBufferSize: 1024,
	CheckOrigin: func(r *http.Request) bool {
		return true // Allow any origin for now
	},
}

type RaidClient struct {
	hub  *RaidHub
	conn *websocket.Conn
	send chan []byte

	UserID int32
	Hero   db.Hero
}

// BatchedDamageEvent comes from Flutter every 3 seconds
type BatchedDamageEvent struct {
	Action string `json:"action"`
	Count  int32  `json:"count"` // Number of valid forms completed in the batch
}

func (c *RaidClient) readPump() {
	defer func() {
		c.hub.unregister <- c
		c.conn.Close()
	}()

	for {
		_, message, err := c.conn.ReadMessage()
		if err != nil {
			if websocket.IsUnexpectedCloseError(err, websocket.CloseGoingAway, websocket.CloseAbnormalClosure) {
				log.Printf("error: %v", err)
			}
			break
		}

		var event BatchedDamageEvent
		if err := json.Unmarshal(message, &event); err != nil {
			continue
		}

		// Basic Anti-cheat / Validation
		if event.Count > 10 {
			event.Count = 10 // Cap realistic squats in 3s
		}

		// Calculate actual damage
		totalDamage := int64(c.Hero.BaseDmg.Int32) * int64(event.Count)

		// Apply damage to hub
		newHP := c.hub.ApplyDamage(totalDamage)

		// Broadcast new state
		resp := map[string]interface{}{
			"type":       "BOSS_HP_UPDATE",
			"boss_id":    c.hub.BossID,
			"current_hp": newHP,
			"max_hp":     c.hub.MaxHP,
			"user_id":    c.UserID,
			"dmg_dealt":  totalDamage,
		}
		bytes, _ := json.Marshal(resp)
		c.hub.broadcast <- bytes
	}
}

func (c *RaidClient) writePump() {
	ticker := time.NewTicker(50 * time.Second) // Ping
	defer func() {
		ticker.Stop()
		c.conn.Close()
	}()
	for {
		select {
		case message, ok := <-c.send:
			if !ok {
				c.conn.WriteMessage(websocket.CloseMessage, []byte{})
				return
			}
			w, err := c.conn.NextWriter(websocket.TextMessage)
			if err != nil {
				return
			}
			w.Write(message)

			if err := w.Close(); err != nil {
				return
			}
		case <-ticker.C:
			c.conn.SetWriteDeadline(time.Now().Add(10 * time.Second))
			if err := c.conn.WriteMessage(websocket.PingMessage, nil); err != nil {
				return
			}
		}
	}
}

// Active Raid Hubs
var ActiveRaids = make(map[int32]*RaidHub)

func (server *Server) ConnectToRaid(ctx *gin.Context) {
	challengeID, ok := parseChallengeIDParam(ctx)
	if !ok {
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	conn, err := upgrader.Upgrade(ctx.Writer, ctx.Request, nil)
	if err != nil {
		log.Printf("Failed to upgrade to websocket: %v", err)
		return
	}

	hub, exists := ActiveRaids[challengeID]
	if !exists {
		// Try to load challenge bosses
		bosses, err := server.store.ListChallengeBosses(ctx, challengeID)
		if err != nil || len(bosses) == 0 {
			conn.Close()
			return
		}
		hub = NewRaidHub(server.store, challengeID, bosses[0].ID, int64(bosses[0].BaseHp.Int32))
		ActiveRaids[challengeID] = hub
		go hub.Run()
	}

	// Load user's hero
	userHeroes, err := server.store.ListUserHeroes(ctx, payload.User.ID)
	var activeHero db.Hero
	if err == nil && len(userHeroes) > 0 {
		activeHero = db.Hero{
			ID:      userHeroes[0].HeroID,
			Name:    userHeroes[0].HeroName,
			BaseHp:  userHeroes[0].BaseHp,
			BaseDmg: userHeroes[0].BaseDmg,
		}
	} else {
		// Default weak hero stats
		activeHero = db.Hero{
			Name:    sql.NullString{String: "Rookie", Valid: true},
			BaseHp:  sql.NullInt32{Int32: 100, Valid: true},
			BaseDmg: sql.NullInt32{Int32: 10, Valid: true},
		}
	}

	client := &RaidClient{
		hub:    hub,
		conn:   conn,
		send:   make(chan []byte, 256),
		UserID: payload.User.ID,
		Hero:   activeHero,
	}

	client.hub.register <- client

	go client.writePump()
	go client.readPump()
}
