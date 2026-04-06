package api

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"net/textproto"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

type routeTestFoodLookupStore struct {
	exactFoods      []db.Food
	fallbackByQuery map[string][]db.Food
	exactCalls      int
	searchCalls     int
}

func (f *routeTestFoodLookupStore) FindFoodsByExactNames(ctx context.Context, names []string) ([]db.Food, error) {
	f.exactCalls++
	return f.exactFoods, nil
}

func (f *routeTestFoodLookupStore) SearchFoodsByNormalizedName(ctx context.Context, query string, limit int32) ([]db.Food, error) {
	f.searchCalls++
	if f.fallbackByQuery == nil {
		return []db.Food{}, nil
	}
	return f.fallbackByQuery[query], nil
}

func TestAnalyzeNutritionPhotoSuccess(t *testing.T) {
	inference := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		require.Equal(t, http.MethodPost, r.Method)
		require.Equal(t, "/predict", r.URL.Path)
		w.Header().Set("Content-Type", "application/json")
		require.NoError(t, json.NewEncoder(w).Encode(InferencePredictResponse{
			RequestID:    "req_123",
			ModelVersion: "v1",
			DishName:     stringPtr("Pho"),
			CaloriesKcal: float64Ptr(450),
			Predictions: []InferencePrediction{
				{Label: "Pho", Score: 0.95},
				{Label: "Fried Chicken", Score: 0.12},
			},
			LatencyMs: 42,
		}))
	}))
	defer inference.Close()

	store := &routeTestFoodLookupStore{
		exactFoods: []db.Food{
			{
				ID:                 1,
				Name:               "Pho",
				ImageUrl:           sql.NullString{String: "https://img.example/pho.jpg", Valid: true},
				Category:           db.NullFoodCategory{FoodCategory: db.FoodCategoryRESTAURANT, Valid: true},
				CookingMethod:      sql.NullString{String: "Boiled", Valid: true},
				Ingredients:        []string{"noodles", "beef"},
				PortionDescription: []string{"1 bowl"},
				Calories:           sql.NullFloat64{Float64: 400, Valid: true},
				ProteinG:           sql.NullFloat64{Float64: 25, Valid: true},
				CarbsG:             sql.NullFloat64{Float64: 60, Valid: true},
				FatG:               sql.NullFloat64{Float64: 15, Valid: true},
			},
		},
	}

	router, authToken := newAnalyzePhotoTestRouter(t, inference, store)
	req := newMultipartAnalyzePhotoRequest(t, authToken, "meal.png", "image/png", []byte("png-bytes"))
	recorder := httptest.NewRecorder()

	router.ServeHTTP(recorder, req)

	require.Equal(t, http.StatusOK, recorder.Code)

	var resp AnalyzePhotoResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
	require.Equal(t, "req_123", resp.Analysis.RequestID)
	require.Equal(t, "v1", resp.Analysis.ModelVersion)
	require.NotNil(t, resp.Analysis.DishName)
	require.Equal(t, "Pho", *resp.Analysis.DishName)
	require.NotNil(t, resp.Analysis.CaloriesKcal)
	require.Equal(t, 450.0, *resp.Analysis.CaloriesKcal)
	require.Len(t, resp.Analysis.Predictions, 2)

	require.Len(t, resp.FoodCandidates, 1)
	candidate := resp.FoodCandidates[0]
	require.Equal(t, int32(1), candidate.FoodID)
	require.Equal(t, "Pho", candidate.Name)
	require.Equal(t, "exact_name", candidate.MatchType)
	require.Equal(t, "Pho", candidate.MatchedLabel)
	require.NotNil(t, candidate.AIScore)
	require.Equal(t, 0.95, *candidate.AIScore)
	require.Equal(t, 1.25, candidate.SuggestedPortionMultiplier)
	require.NotNil(t, candidate.SuggestedLoggedCalories)
	require.Equal(t, 500.0, *candidate.SuggestedLoggedCalories)
	require.Equal(t, "ai_calories_ratio", candidate.PortionReason)
	require.Equal(t, 1, store.exactCalls)
}

func TestAnalyzeNutritionPhotoMissingFile(t *testing.T) {
	inference := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		t.Fatal("inference server should not be called when file is missing")
	}))
	defer inference.Close()

	store := &routeTestFoodLookupStore{}
	router, authToken := newAnalyzePhotoTestRouter(t, inference, store)

	var body bytes.Buffer
	writer := multipart.NewWriter(&body)
	require.NoError(t, writer.Close())

	req := httptest.NewRequest(http.MethodPost, "/api/nutrition/analyze_photo", &body)
	req.Header.Set("Authorization", "Bearer "+authToken)
	req.Header.Set("Content-Type", writer.FormDataContentType())
	recorder := httptest.NewRecorder()

	router.ServeHTTP(recorder, req)

	require.Equal(t, http.StatusBadRequest, recorder.Code)
	require.JSONEq(t, `{"error":"file is required"}`, recorder.Body.String())
	require.Equal(t, 0, store.exactCalls)
	require.Equal(t, 0, store.searchCalls)
}

func TestAnalyzeNutritionPhotoInvalidContentType(t *testing.T) {
	inference := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusUnsupportedMediaType)
		_, _ = w.Write([]byte(`{"detail":"Unsupported content type"}`))
	}))
	defer inference.Close()

	store := &routeTestFoodLookupStore{}
	router, authToken := newAnalyzePhotoTestRouter(t, inference, store)
	req := newMultipartAnalyzePhotoRequest(t, authToken, "meal.txt", "text/plain", []byte("not-an-image"))
	recorder := httptest.NewRecorder()

	router.ServeHTTP(recorder, req)

	require.Equal(t, http.StatusUnsupportedMediaType, recorder.Code)
	require.JSONEq(t, `{"error":"Unsupported content type"}`, recorder.Body.String())
	require.Equal(t, 0, store.exactCalls)
	require.Equal(t, 0, store.searchCalls)
}

func TestAnalyzeNutritionPhotoNoMappedCandidates(t *testing.T) {
	inference := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		require.NoError(t, json.NewEncoder(w).Encode(InferencePredictResponse{
			RequestID:    "req_nomatch",
			ModelVersion: "v1",
			DishName:     stringPtr("Mystery Dish"),
			Predictions: []InferencePrediction{
				{Label: "Mystery Dish", Score: 0.88},
			},
			LatencyMs: 17,
		}))
	}))
	defer inference.Close()

	store := &routeTestFoodLookupStore{}
	router, authToken := newAnalyzePhotoTestRouter(t, inference, store)
	req := newMultipartAnalyzePhotoRequest(t, authToken, "meal.png", "image/png", []byte("png-bytes"))
	recorder := httptest.NewRecorder()

	router.ServeHTTP(recorder, req)

	require.Equal(t, http.StatusOK, recorder.Code)

	var resp AnalyzePhotoResponse
	require.NoError(t, json.Unmarshal(recorder.Body.Bytes(), &resp))
	require.Equal(t, "req_nomatch", resp.Analysis.RequestID)
	require.Empty(t, resp.FoodCandidates)
	require.Equal(t, 1, store.exactCalls)
}

func newAnalyzePhotoTestRouter(t *testing.T, inferenceServer *httptest.Server, store FoodLookupStore) (*gin.Engine, string) {
	t.Helper()

	gin.SetMode(gin.TestMode)

	maker, err := token.NewPasetoMaker("12345678901234567890123456789012")
	require.NoError(t, err)

	server := &Server{
		tokenMaker: maker,
		inference:  NewInferenceClientWithHTTPClient(inferenceServer.URL, inferenceServer.Client()),
		foodLookup: NewFoodLookupService(store),
	}

	router := gin.New()
	authGroup := router.Group("/", AuthMiddleware(server))
	authGroup.POST("/api/nutrition/analyze_photo", server.AnalyzeNutritionPhoto)

	user := db.User{
		ID:        99,
		Email:     "tester@example.com",
		FirstName: "Test",
		LastName:  "User",
		Role:      db.UserRoleUSER,
	}
	authToken, err := maker.CreateToken(token.NewUserPayload(user), time.Minute)
	require.NoError(t, err)

	return router, authToken
}

func newMultipartAnalyzePhotoRequest(t *testing.T, authToken, filename, contentType string, data []byte) *http.Request {
	t.Helper()

	var body bytes.Buffer
	writer := multipart.NewWriter(&body)
	headers := make(textproto.MIMEHeader)
	headers.Set("Content-Disposition", `form-data; name="file"; filename="`+filename+`"`)
	if contentType != "" {
		headers.Set("Content-Type", contentType)
	}
	part, err := writer.CreatePart(headers)
	require.NoError(t, err)
	_, err = part.Write(data)
	require.NoError(t, err)
	require.NoError(t, writer.Close())

	req := httptest.NewRequest(http.MethodPost, "/api/nutrition/analyze_photo", &body)
	req.Header.Set("Authorization", "Bearer "+authToken)
	req.Header.Set("Content-Type", writer.FormDataContentType())
	return req
}

func stringPtr(value string) *string {
	return &value
}

func float64Ptr(value float64) *float64 {
	return &value
}
