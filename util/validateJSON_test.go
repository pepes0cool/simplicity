package util

import (
	"reflect"
	"testing"

	db "github.com/pepes0cool/simplicity/db/sqlc"
)

func TestNormalizeActiveType(t *testing.T) {
	type args struct {
		activeType db.ActiveType
	}
	tests := []struct {
		name    string
		args    args
		want    db.ActiveType
		wantErr bool
	}{
		{
			name: "VeryActive",
			args: args{activeType: "very_active"},
			want: db.ActiveTypeVERYACTIVE,
			wantErr: false,
		},
		{
			name: "ModeratelyActive",
			args: args{activeType: "moderately active"},
			want: db.ActiveTypeMODERATELYACTIVE,
			wantErr: false,
		},
		{
			name: "Invalid",
			args: args{activeType: "lazy"},
			want: "",
			wantErr: true,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := NormalizeActiveType(tt.args.activeType)
			if (err != nil) != tt.wantErr {
				t.Fatalf("NormalizeActiveType() error = %v, wantErr %v", err, tt.wantErr)
			}
			if got != tt.want {
				t.Errorf("NormalizeActiveType() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestNormalizeGoals(t *testing.T) {
	type args struct {
		goals []db.UserGoal
	}
	tests := []struct {
		name    string
		args    args
		want    []db.UserGoal
		wantErr bool
	}{
		{
			name: "Success",
			args: args{goals: []db.UserGoal{"WEIGHT_LOSS", "MUSCLE_GAIN"}},
			want: []db.UserGoal{db.UserGoalWEIGHTLOSS, db.UserGoalMUSCLEGAIN},
			wantErr: false,
		},
		{
			name: "InvalidGoal",
			args: args{goals: []db.UserGoal{"fly"}},
			want: nil,
			wantErr: true,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := NormalizeGoals(tt.args.goals)
			if (err != nil) != tt.wantErr {
				t.Fatalf("NormalizeGoals() error = %v, wantErr %v", err, tt.wantErr)
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("NormalizeGoals() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestIsValidUserRole(t *testing.T) {
	admin := db.UserRoleADMIN
	user := db.UserRoleUSER
	invalid := db.UserRole("GOD")

	type args struct {
		role *db.UserRole
	}
	tests := []struct {
		name string
		args args
		want bool
	}{
		{name: "Admin", args: args{role: &admin}, want: true},
		{name: "User", args: args{role: &user}, want: true},
		{name: "Invalid", args: args{role: &invalid}, want: false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := IsValidUserRole(tt.args.role); got != tt.want {
				t.Errorf("IsValidUserRole() = %v, want %v", got, tt.want)
			}
		})
	}
}
