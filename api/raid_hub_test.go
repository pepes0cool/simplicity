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
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := NewRaidHub(tt.args.store, tt.args.challengeID, tt.args.bossID, tt.args.baseHp); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("NewRaidHub() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestRaidHub_Run(t *testing.T) {
	tests := []struct {
		name string
		h    *RaidHub
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tt.h.Run()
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
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.h.ApplyDamage(tt.args.dmg); got != tt.want {
				t.Errorf("RaidHub.ApplyDamage() = %v, want %v", got, tt.want)
			}
		})
	}
}
