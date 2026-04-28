package api

import (
	"log"
	"sync"
	"sync/atomic"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

// RaidHub manages the real-time state of a World Boss
type RaidHub struct {
	BossID      int32
	ChallengeID int32
	CurrentHP   atomic.Int64
	MaxHP       int64

	clients    map[*RaidClient]bool
	register   chan *RaidClient
	unregister chan *RaidClient
	broadcast  chan []byte
	mu         sync.RWMutex

	store db.Store
}

func NewRaidHub(store db.Store, challengeID, bossID int32, baseHp int64) *RaidHub {
	h := &RaidHub{
		BossID:      bossID,
		ChallengeID: challengeID,
		MaxHP:       baseHp,
		register:    make(chan *RaidClient),
		unregister:  make(chan *RaidClient),
		broadcast:   make(chan []byte),
		clients:     make(map[*RaidClient]bool),
		store:       store,
	}
	h.CurrentHP.Store(baseHp) // In a real app, load this from DB if resuming
	return h
}

func (h *RaidHub) Run() {
	ticker := time.NewTicker(15 * time.Second)
	defer ticker.Stop()

	for {
		select {
		case client := <-h.register:
			h.mu.Lock()
			h.clients[client] = true
			h.mu.Unlock()
		case client := <-h.unregister:
			h.mu.Lock()
			if _, ok := h.clients[client]; ok {
				delete(h.clients, client)
				close(client.send)
			}
			h.mu.Unlock()
		case message := <-h.broadcast:
			h.mu.RLock()
			for client := range h.clients {
				select {
				case client.send <- message:
				default:
					close(client.send)
					delete(h.clients, client)
				}
			}
			h.mu.RUnlock()
		case <-ticker.C:
			// Flush current HP to DB periodically
			// Currently we don't have a specific column for current boss HP inside challenge_bosses
			// In a real app, we'd update challenge_bosses.current_hp here.
			log.Printf("Flushing Boss HP to DB: %d / %d", h.CurrentHP.Load(), h.MaxHP)
		}
	}
}

// ApplyDamage calculates total damage and updates the boss HP
func (h *RaidHub) ApplyDamage(dmg int64) int64 {
	newHP := h.CurrentHP.Add(-dmg)
	if newHP < 0 {
		h.CurrentHP.Store(0)
		return 0
	}
	return newHP
}
