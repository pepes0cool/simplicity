package api

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/stretchr/testify/require"
)

func TestNewMeiliClient(t *testing.T) {
	tests := []struct {
		name   string
		host   string
		apiKey string
		want   string
	}{
		{
			name:   "Normal",
			host:   "http://localhost:7700",
			apiKey: "key",
			want:   "http://localhost:7700",
		},
		{
			name:   "TrailingSlash",
			host:   "http://localhost:7700/",
			apiKey: "key",
			want:   "http://localhost:7700",
		},
		{
			name:   "NoProtocol",
			host:   "localhost:7700",
			apiKey: "key",
			want:   "http://localhost:7700",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := NewMeiliClient(tt.host, tt.apiKey)
			if tt.host == "" {
				require.Nil(t, got)
			} else {
				require.Equal(t, tt.want, got.host)
				require.Equal(t, tt.apiKey, got.apiKey)
			}
		})
	}
}

func TestMeiliClient_SearchExercises(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		require.Equal(t, "/indexes/exercises/search", r.URL.Path)
		require.Equal(t, http.MethodPost, r.Method)

		resp := MeiliSearchResponse{
			Hits: []map[string]interface{}{{"id": 1, "name": "Squat"}},
		}
		json.NewEncoder(w).Encode(resp)
	}))
	defer server.Close()

	client := NewMeiliClient(server.URL, "key")
	resp, err := client.SearchExercises(context.Background(), "squat", "LEGS", 10, 0)
	require.NoError(t, err)
	require.Len(t, resp.Hits, 1)
	require.Equal(t, float64(1), resp.Hits[0]["id"])
}

func TestMeiliClient_SearchFoods(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		require.Equal(t, "/indexes/foods/search", r.URL.Path)
		require.Equal(t, http.MethodPost, r.Method)

		resp := MeiliSearchResponse{
			Hits: []map[string]interface{}{{"id": 1, "name": "Apple"}},
		}
		json.NewEncoder(w).Encode(resp)
	}))
	defer server.Close()

	client := NewMeiliClient(server.URL, "key")
	resp, err := client.SearchFoods(context.Background(), "apple", "FRUIT", 10, 0)
	require.NoError(t, err)
	require.Len(t, resp.Hits, 1)
}

func TestMeiliClient_GetExerciseDocument(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		require.Equal(t, "/indexes/exercises/documents/1", r.URL.Path)
		require.Equal(t, http.MethodGet, r.Method)

		resp := map[string]interface{}{"id": "1", "name": "Squat"}
		json.NewEncoder(w).Encode(resp)
	}))
	defer server.Close()

	client := NewMeiliClient(server.URL, "key")
	doc, err := client.GetExerciseDocument(context.Background(), "1")
	require.NoError(t, err)
	require.Equal(t, "1", doc["id"])
}

func TestMeiliClient_do_Error(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte("bad request"))
	}))
	defer server.Close()

	client := NewMeiliClient(server.URL, "key")
	err := client.do(context.Background(), http.MethodGet, "/test", nil, nil)
	require.Error(t, err)
}
