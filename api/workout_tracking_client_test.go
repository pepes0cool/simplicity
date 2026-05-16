package api

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/stretchr/testify/require"
)

func TestNewWorkoutTrackingClient(t *testing.T) {
	type args struct {
		baseURL   string
		publicURL string
	}
	tests := []struct {
		name       string
		args       args
		wantBase   string
		wantPublic string
	}{
		{
			name:       "Basic",
			args:       args{baseURL: "http://localhost:8080", publicURL: "http://public:8080"},
			wantBase:   "http://localhost:8080",
			wantPublic: "http://public:8080",
		},
		{
			name:       "MissingScheme",
			args:       args{baseURL: "localhost:8080", publicURL: ""},
			wantBase:   "http://localhost:8080",
			wantPublic: "http://localhost:8080",
		},
		{
			name:       "EmptyBase",
			args:       args{baseURL: "", publicURL: "something"},
			wantBase:   "",
			wantPublic: "",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := NewWorkoutTrackingClient(tt.args.baseURL, tt.args.publicURL)
			if tt.wantBase == "" {
				require.Nil(t, got)
				return
			}
			require.NotNil(t, got)
			require.Equal(t, tt.wantBase, got.baseURL)
			require.Equal(t, tt.wantPublic, got.publicURL)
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
		{name: "TrailingSlash", args: args{url: "http://localhost/"}, want: "http://localhost"},
		{name: "NoScheme", args: args{url: "localhost"}, want: "http://localhost"},
		{name: "Https", args: args{url: "https://api.com"}, want: "https://api.com"},
		{name: "Empty", args: args{url: "  "}, want: ""},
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
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/auth/login" {
			w.WriteHeader(http.StatusOK)
			json.NewEncoder(w).Encode(WorkoutLoginResponse{
				AccessToken: "secret",
				UserID:      "123",
			})
			return
		}
		w.WriteHeader(http.StatusNotFound)
	}))
	defer ts.Close()

	client := NewWorkoutTrackingClient(ts.URL, "")
	got, err := client.Login(context.Background(), "user", "pass")
	require.NoError(t, err)
	require.Equal(t, "secret", got.AccessToken)
}

func TestWorkoutTrackingClient_GetExerciseConfig(t *testing.T) {
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		require.Equal(t, "Bearer token123", r.Header.Get("Authorization"))
		w.WriteHeader(http.StatusOK)
		json.NewEncoder(w).Encode(WorkoutExerciseConfigResponse{
			Version: "1.0",
			Items:   []WorkoutExerciseConfigItem{{Exercise: "pushup"}},
		})
	}))
	defer ts.Close()

	client := NewWorkoutTrackingClient(ts.URL, "")
	got, err := client.GetExerciseConfig(context.Background(), "token123")
	require.NoError(t, err)
	require.Equal(t, "1.0", got.Version)
}

func TestWorkoutTrackingClient_UpsertWorkoutSession(t *testing.T) {
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		json.NewEncoder(w).Encode(WorkoutSessionUpsertResponse{Status: "ok", SessionID: "sess_1"})
	}))
	defer ts.Close()

	client := NewWorkoutTrackingClient(ts.URL, "")
	got, err := client.UpsertWorkoutSession(context.Background(), "token", WorkoutSessionPayload{ClientSessionID: "c1"})
	require.NoError(t, err)
	require.Equal(t, "sess_1", got.SessionID)
}

func TestWorkoutTrackingClient_SyncWorkoutSessions(t *testing.T) {
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		require.Equal(t, "5", r.URL.Query().Get("since"))
		w.WriteHeader(http.StatusOK)
		json.NewEncoder(w).Encode(WorkoutSessionSyncResponse{NextCursor: 10})
	}))
	defer ts.Close()

	client := NewWorkoutTrackingClient(ts.URL, "")
	got, err := client.SyncWorkoutSessions(context.Background(), "token", 5)
	require.NoError(t, err)
	require.Equal(t, 10, got.NextCursor)
}

func TestWorkoutTrackingClient_LiveWebSocketURL(t *testing.T) {
	client := NewWorkoutTrackingClient("http://localhost", "https://public.com")
	got := client.LiveWebSocketURL("squat")
	require.Equal(t, "wss://public.com/v1/live/ws?exercise=squat&overlay=true", got)
}

func Test_doJSON(t *testing.T) {
	t.Run("Success", func(t *testing.T) {
		ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{"val": 123}`))
		}))
		defer ts.Close()

		req, _ := http.NewRequest(http.MethodGet, ts.URL, nil)
		type res struct {
			Val int `json:"val"`
		}
		got, err := doJSON[res](http.DefaultClient, req)
		require.NoError(t, err)
		require.Equal(t, 123, got.Val)
	})

	t.Run("ErrorStatus", func(t *testing.T) {
		ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusBadRequest)
			w.Write([]byte(`bad request content`))
		}))
		defer ts.Close()

		req, _ := http.NewRequest(http.MethodGet, ts.URL, nil)
		_, err := doJSON[map[string]interface{}](http.DefaultClient, req)
		require.Error(t, err)
		require.Contains(t, err.Error(), "bad request content")
	})
}
