package api

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/stretchr/testify/require"
)

func TestServer_SearchExercises(t *testing.T) {
	gin.SetMode(gin.TestMode)

	t.Run("Success", func(t *testing.T) {
		mockMeili := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			require.Equal(t, http.MethodPost, r.Method)
			require.Equal(t, "/indexes/exercises/search", r.URL.Path)

			resp := MeiliSearchResponse{
				Hits:               []map[string]interface{}{{"id": "ex-1", "name": "Push Up"}},
				EstimatedTotalHits: 1,
			}
			json.NewEncoder(w).Encode(resp)
		}))
		defer mockMeili.Close()

		client := NewMeiliClient(mockMeili.URL, "test-key")
		server := &Server{meili: client}

		w := httptest.NewRecorder()
		ctx, _ := gin.CreateTestContext(w)
		ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercises/search?q=push&category=strength&page=1&limit=10", nil)

		server.SearchExercises(ctx)

		require.Equal(t, http.StatusOK, w.Code)
		var body ResponseAPI
		err := json.Unmarshal(w.Body.Bytes(), &body)
		require.NoError(t, err)
		require.True(t, body.Success)
		require.Equal(t, float64(1), body.Data["total"])
	})

	t.Run("MeiliNotConfigured", func(t *testing.T) {
		server := &Server{meili: nil}
		w := httptest.NewRecorder()
		ctx, _ := gin.CreateTestContext(w)
		ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercises/search", nil)

		server.SearchExercises(ctx)

		require.Equal(t, http.StatusServiceUnavailable, w.Code)
	})

	t.Run("FallsBackToDatabase", func(t *testing.T) {
		store := &mockAdminStore{
			listExercisesFn: func(ctx context.Context, arg db.ListExercisesParams) ([]db.ListExercisesRow, error) {
				require.Equal(t, "push", arg.Query.String)
				require.True(t, arg.Query.Valid)
				require.Equal(t, "strength", arg.Category.String)
				require.True(t, arg.Category.Valid)
				require.Equal(t, "body only", arg.Equipment.String)
				require.True(t, arg.Equipment.Valid)
				require.Equal(t, "BEGINNER", arg.Level.String)
				require.True(t, arg.Level.Valid)
				require.Equal(t, "chest", arg.Muscle.String)
				require.True(t, arg.Muscle.Valid)
				return []db.ListExercisesRow{{ID: "ex-1", Name: "Push Up"}}, nil
			},
		}
		server := &Server{store: store}
		w := httptest.NewRecorder()
		ctx, _ := gin.CreateTestContext(w)
		ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercises/search?q=push&category=strength&equipment=body%20only&difficulty=beginner&muscle=chest&page=1&limit=10", nil)

		server.SearchExercises(ctx)

		require.Equal(t, http.StatusOK, w.Code)
		var body ResponseAPI
		err := json.Unmarshal(w.Body.Bytes(), &body)
		require.NoError(t, err)
		require.Equal(t, "database", body.Data["source"])
		require.Equal(t, "fallback", body.Data["index_status"])
	})
}

func TestServer_GetExerciseDetail(t *testing.T) {
	gin.SetMode(gin.TestMode)

	t.Run("Success", func(t *testing.T) {
		exerciseID := "ex-123"
		mockMeili := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			require.Equal(t, http.MethodGet, r.Method)
			require.Equal(t, fmt.Sprintf("/indexes/exercises/documents/%s", exerciseID), r.URL.Path)

			resp := map[string]interface{}{"id": exerciseID, "name": "Squat"}
			json.NewEncoder(w).Encode(resp)
		}))
		defer mockMeili.Close()

		client := NewMeiliClient(mockMeili.URL, "test-key")
		server := &Server{meili: client}

		w := httptest.NewRecorder()
		ctx, _ := gin.CreateTestContext(w)
		ctx.Params = gin.Params{{Key: "id", Value: exerciseID}}
		ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercises/"+exerciseID, nil)

		server.GetExerciseDetail(ctx)

		require.Equal(t, http.StatusOK, w.Code)
		var body ResponseAPI
		err := json.Unmarshal(w.Body.Bytes(), &body)
		require.NoError(t, err)
		require.True(t, body.Success)
		exercise := body.Data["exercise"].(map[string]interface{})
		require.Equal(t, exerciseID, exercise["id"])
	})

	t.Run("NotFound", func(t *testing.T) {
		exerciseID := "missing"
		mockMeili := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusNotFound)
			w.Write([]byte(`{"message": "not found"}`))
		}))
		defer mockMeili.Close()

		client := NewMeiliClient(mockMeili.URL, "test-key")
		server := &Server{meili: client}

		w := httptest.NewRecorder()
		ctx, _ := gin.CreateTestContext(w)
		ctx.Params = gin.Params{{Key: "id", Value: exerciseID}}
		ctx.Request, _ = http.NewRequest(http.MethodGet, "/api/exercises/"+exerciseID, nil)

		server.GetExerciseDetail(ctx)

		require.Equal(t, http.StatusNotFound, w.Code)
	})
}

func Test_parsePositiveInt(t *testing.T) {
	tests := []struct {
		name     string
		raw      string
		fallback int
		want     int
	}{
		{"Empty", "", 10, 10},
		{"ValidPositive", "5", 10, 5},
		{"Zero", "0", 10, 10},
		{"Negative", "-5", 10, 10},
		{"InvalidString", "abc", 10, 10},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := parsePositiveInt(tt.raw, tt.fallback); got != tt.want {
				t.Errorf("parsePositiveInt() = %v, want %v", got, tt.want)
			}
		})
	}
}
