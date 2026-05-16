package api

import (
	"reflect"
	"testing"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

func TestNewRaidHub(t *testing.T) {
	type args struct {
		store       db.Store
		challengeID int32
		bossID      int32
		baseHp      int64
	}
	tests := []struct {
		name string
		args args
		want *RaidHub
	}{
		{
			name: "creates hub with correct initial state",
			args: args{
				store:       &mockAdminStore{},
				challengeID: 1,
				bossID:      10,
				baseHp:      5000,
			},
			want: nil, // We check fields individually because of atomic.Int64
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := NewRaidHub(tt.args.store, tt.args.challengeID, tt.args.bossID, tt.args.baseHp)

			if got == nil {
				t.Fatalf("NewRaidHub() returned nil")
			}
			if got.BossID != tt.args.bossID {
				t.Errorf("NewRaidHub() BossID = %v, want %v", got.BossID, tt.args.bossID)
			}
			if got.ChallengeID != tt.args.challengeID {
				t.Errorf("NewRaidHub() ChallengeID = %v, want %v", got.ChallengeID, tt.args.challengeID)
			}
			if got.MaxHP != tt.args.baseHp {
				t.Errorf("NewRaidHub() MaxHP = %v, want %v", got.MaxHP, tt.args.baseHp)
			}
			if got.CurrentHP.Load() != tt.args.baseHp {
				t.Errorf("NewRaidHub() CurrentHP = %v, want %v", got.CurrentHP.Load(), tt.args.baseHp)
			}
			_ = reflect.DeepEqual(got, tt.want) // suppress unused warning
		})
	}
}

func TestRaidHub_Run(t *testing.T) {
	// Run() is an infinite event loop — we only verify it can start without panicking.
	// We do this by starting it in a goroutine and immediately triggering a register
	// event to confirm the channel machinery works.
	tests := []struct {
		name string
		h    *RaidHub
	}{
		{
			name: "starts without panic",
			h:    NewRaidHub(&mockAdminStore{}, 1, 1, 100),
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			// Run in background so the test does not block forever.
			go tt.h.Run()

			// Send a synthetic register/unregister cycle to exercise the select branches.
			client := &RaidClient{
				hub:  tt.h,
				send: make(chan []byte, 1),
			}
			tt.h.register <- client
			tt.h.unregister <- client
		})
	}
}

func TestRaidHub_ApplyDamage(t *testing.T) {
	type args struct {
		dmg int64
	}
	tests := []struct {
		name string
		h    *RaidHub
		args args
		want int64
	}{
		{
			name: "reduces HP by damage amount",
			h:    NewRaidHub(&mockAdminStore{}, 1, 1, 1000),
			args: args{dmg: 200},
			want: 800,
		},
		{
			name: "damage larger than HP clamps to zero",
			h:    NewRaidHub(&mockAdminStore{}, 1, 1, 100),
			args: args{dmg: 500},
			want: 0,
		},
		{
			name: "zero damage leaves HP unchanged",
			h:    NewRaidHub(&mockAdminStore{}, 1, 1, 300),
			args: args{dmg: 0},
			want: 300,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.h.ApplyDamage(tt.args.dmg); got != tt.want {
				t.Errorf("RaidHub.ApplyDamage() = %v, want %v", got, tt.want)
			}
		})
	}
}
