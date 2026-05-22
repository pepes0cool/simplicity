package api

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
)

type WorkoutTrackingClient struct {
	baseURL    string
	publicURL  string
	httpClient *http.Client
}

// NewWorkoutTrackingClient creates a client for the workout-tracking service.
//
// baseURL is what the Go backend uses for its own HTTP calls (login,
// sessions). publicURL, if non-empty, is what gets returned to mobile
// clients for the direct WebSocket connection. When publicURL is empty it
// falls back to baseURL. Split these when the backend and the device sit
// on different networks — e.g. Go on the host reaches the service via
// `localhost`, while the Android emulator or a physical device needs the
// host's LAN IP.
func NewWorkoutTrackingClient(baseURL, publicURL string) *WorkoutTrackingClient {
	baseURL = normalizeWorkoutURL(baseURL)
	if baseURL == "" {
		return nil
	}
	publicURL = normalizeWorkoutURL(publicURL)
	if publicURL == "" {
		publicURL = baseURL
	}
	return &WorkoutTrackingClient{
		baseURL:    baseURL,
		publicURL:  publicURL,
		httpClient: &http.Client{Timeout: 15 * time.Second},
	}
}

func normalizeWorkoutURL(url string) string {
	url = strings.TrimSpace(url)
	if url == "" {
		return ""
	}
	if !strings.HasPrefix(url, "http://") && !strings.HasPrefix(url, "https://") {
		url = "http://" + url
	}
	return strings.TrimRight(url, "/")
}

// --- Request / Response types ---

type WorkoutLoginRequest struct {
	Username string `json:"username"`
	Password string `json:"password"`
}

type WorkoutLoginResponse struct {
	AccessToken string `json:"access_token"`
	TokenType   string `json:"token_type"`
	UserID      string `json:"user_id"`
	Username    string `json:"username"`
}

type WorkoutExerciseConfigItem struct {
	Exercise   string                   `json:"exercise"`
	Thresholds map[string]interface{}   `json:"thresholds"`
	FormRules  []map[string]interface{} `json:"form_rules"`
}

type WorkoutExerciseConfigResponse struct {
	Version   string                      `json:"version"`
	UpdatedAt string                      `json:"updated_at"`
	Items     []WorkoutExerciseConfigItem `json:"items"`
}

type WorkoutSessionSummary struct {
	TotalReps  int     `json:"total_reps"`
	DurationMs int     `json:"duration_ms"`
	AvgFps     float64 `json:"avg_fps"`
}

type WorkoutSessionPayload struct {
	ClientSessionID string                   `json:"client_session_id"`
	Exercise        string                   `json:"exercise"`
	StartedAt       string                   `json:"started_at"`
	EndedAt         string                   `json:"ended_at"`
	ConfigVersion   string                   `json:"config_version"`
	Summary         WorkoutSessionSummary    `json:"summary"`
	Timeline        []map[string]interface{} `json:"timeline,omitempty"`
	KPIs            map[string]interface{}   `json:"kpis,omitempty"`
}

type WorkoutSessionUpsertResponse struct {
	Status    string `json:"status"`
	Cursor    int    `json:"cursor"`
	SessionID string `json:"session_id"`
}

type WorkoutSessionSyncItem struct {
	Cursor    int                   `json:"cursor"`
	UpdatedAt string                `json:"updated_at"`
	Payload   WorkoutSessionPayload `json:"payload"`
}

type WorkoutSessionSyncResponse struct {
	NextCursor int                      `json:"next_cursor"`
	Items      []WorkoutSessionSyncItem `json:"items"`
}

// --- Client methods ---

func (c *WorkoutTrackingClient) Login(ctx context.Context, username, password string) (WorkoutLoginResponse, error) {
	var out WorkoutLoginResponse
	if c == nil {
		return out, fmt.Errorf("workout tracking client is not configured")
	}
	body, _ := json.Marshal(WorkoutLoginRequest{Username: username, Password: password})
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.baseURL+"/auth/login", bytes.NewReader(body))
	if err != nil {
		return out, err
	}
	req.Header.Set("Content-Type", "application/json")
	return doJSON[WorkoutLoginResponse](c.httpClient, req)
}

func (c *WorkoutTrackingClient) GetExerciseConfig(ctx context.Context, token string) (WorkoutExerciseConfigResponse, error) {
	var out WorkoutExerciseConfigResponse
	if c == nil {
		return out, fmt.Errorf("workout tracking client is not configured")
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, c.baseURL+"/v1/exercise-config", nil)
	if err != nil {
		return out, err
	}
	req.Header.Set("Authorization", "Bearer "+token)
	return doJSON[WorkoutExerciseConfigResponse](c.httpClient, req)
}

func (c *WorkoutTrackingClient) UpsertWorkoutSession(ctx context.Context, token string, payload WorkoutSessionPayload) (WorkoutSessionUpsertResponse, error) {
	var out WorkoutSessionUpsertResponse
	if c == nil {
		return out, fmt.Errorf("workout tracking client is not configured")
	}
	body, _ := json.Marshal(payload)
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.baseURL+"/v1/workout-sessions", bytes.NewReader(body))
	if err != nil {
		return out, err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+token)
	return doJSON[WorkoutSessionUpsertResponse](c.httpClient, req)
}

func (c *WorkoutTrackingClient) SyncWorkoutSessions(ctx context.Context, token string, since int) (WorkoutSessionSyncResponse, error) {
	var out WorkoutSessionSyncResponse
	if c == nil {
		return out, fmt.Errorf("workout tracking client is not configured")
	}
	url := fmt.Sprintf("%s/v1/workout-sessions/sync?since=%d", c.baseURL, since)
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return out, err
	}
	req.Header.Set("Authorization", "Bearer "+token)
	return doJSON[WorkoutSessionSyncResponse](c.httpClient, req)
}

func (c *WorkoutTrackingClient) LiveWebSocketURL(exercise string) string {
	if c == nil {
		return ""
	}
	wsBase := strings.Replace(c.publicURL, "http://", "ws://", 1)
	wsBase = strings.Replace(wsBase, "https://", "wss://", 1)

	// Safe URL construction with query encoding
	return fmt.Sprintf("%s/v1/live/ws?exercise=%s&overlay=true", wsBase, url.QueryEscape(exercise))
}

func doJSON[T any](client *http.Client, req *http.Request) (T, error) {
	var out T
	resp, err := client.Do(req)
	if err != nil {
		return out, err
	}
	defer resp.Body.Close()
	if resp.StatusCode >= 300 {
		bodyBytes, _ := io.ReadAll(io.LimitReader(resp.Body, 4096))
		return out, fmt.Errorf("workout service error: status=%d body=%s", resp.StatusCode, strings.TrimSpace(string(bodyBytes)))
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return out, fmt.Errorf("decode workout response: %w", err)
	}
	return out, nil
}
