package api

import (
	"context"
	"net/http"
	"reflect"
	"testing"
)

func TestNewWorkoutTrackingClient(t *testing.T) {
	type args struct {
		baseURL   string
		publicURL string
	}
	tests := []struct {
		name string
		args args
		want *WorkoutTrackingClient
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := NewWorkoutTrackingClient(tt.args.baseURL, tt.args.publicURL); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("NewWorkoutTrackingClient() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_normalizeWorkoutURL(t *testing.T) {
	type args struct {
		url string
	}
	tests := []struct {
		name string
		args args
		want string
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := normalizeWorkoutURL(tt.args.url); got != tt.want {
				t.Errorf("normalizeWorkoutURL() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestWorkoutTrackingClient_Login(t *testing.T) {
	type args struct {
		ctx      context.Context
		username string
		password string
	}
	tests := []struct {
		name    string
		c       *WorkoutTrackingClient
		args    args
		want    WorkoutLoginResponse
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := tt.c.Login(tt.args.ctx, tt.args.username, tt.args.password)
			if (err != nil) != tt.wantErr {
				t.Fatalf("WorkoutTrackingClient.Login() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("WorkoutTrackingClient.Login() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestWorkoutTrackingClient_GetExerciseConfig(t *testing.T) {
	type args struct {
		ctx   context.Context
		token string
	}
	tests := []struct {
		name    string
		c       *WorkoutTrackingClient
		args    args
		want    WorkoutExerciseConfigResponse
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := tt.c.GetExerciseConfig(tt.args.ctx, tt.args.token)
			if (err != nil) != tt.wantErr {
				t.Fatalf("WorkoutTrackingClient.GetExerciseConfig() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("WorkoutTrackingClient.GetExerciseConfig() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestWorkoutTrackingClient_UpsertWorkoutSession(t *testing.T) {
	type args struct {
		ctx     context.Context
		token   string
		payload WorkoutSessionPayload
	}
	tests := []struct {
		name    string
		c       *WorkoutTrackingClient
		args    args
		want    WorkoutSessionUpsertResponse
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := tt.c.UpsertWorkoutSession(tt.args.ctx, tt.args.token, tt.args.payload)
			if (err != nil) != tt.wantErr {
				t.Fatalf("WorkoutTrackingClient.UpsertWorkoutSession() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("WorkoutTrackingClient.UpsertWorkoutSession() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestWorkoutTrackingClient_SyncWorkoutSessions(t *testing.T) {
	type args struct {
		ctx   context.Context
		token string
		since int
	}
	tests := []struct {
		name    string
		c       *WorkoutTrackingClient
		args    args
		want    WorkoutSessionSyncResponse
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := tt.c.SyncWorkoutSessions(tt.args.ctx, tt.args.token, tt.args.since)
			if (err != nil) != tt.wantErr {
				t.Fatalf("WorkoutTrackingClient.SyncWorkoutSessions() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("WorkoutTrackingClient.SyncWorkoutSessions() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestWorkoutTrackingClient_LiveWebSocketURL(t *testing.T) {
	type args struct {
		exercise string
	}
	tests := []struct {
		name string
		c    *WorkoutTrackingClient
		args args
		want string
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.c.LiveWebSocketURL(tt.args.exercise); got != tt.want {
				t.Errorf("WorkoutTrackingClient.LiveWebSocketURL() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_doJSON(t *testing.T) {
	type args struct {
		client *http.Client
		req    *http.Request
	}
	tests := []struct {
		name    string
		args    args
		want    int
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := doJSON[int](tt.args.client, tt.args.req)
			if (err != nil) != tt.wantErr {
				t.Fatalf("doJSON() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("doJSON() = %v, want %v", got, tt.want)
			}
		})
	}
}
