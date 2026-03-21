package api

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/stretchr/testify/require"
)

func TestInferenceClientPredict(t *testing.T) {
	t.Parallel()

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		require.Equal(t, http.MethodPost, r.Method)
		require.Equal(t, "/predict", r.URL.Path)

		reader, err := r.MultipartReader()
		require.NoError(t, err)

		part, err := reader.NextPart()
		require.NoError(t, err)
		require.Equal(t, "file", part.FormName())
		require.Equal(t, "meal.png", part.FileName())
		require.Equal(t, "image/png", part.Header.Get("Content-Type"))

		payload, err := io.ReadAll(part)
		require.NoError(t, err)
		require.Equal(t, []byte("png-bytes"), payload)

		_, err = reader.NextPart()
		require.Equal(t, io.EOF, err)

		resp := InferencePredictResponse{
			RequestID:    "req_123",
			ModelVersion: "v1",
			Predictions: []InferencePrediction{
				{Label: "pho bo", Score: 0.91},
			},
			LatencyMs: 87,
		}
		w.Header().Set("Content-Type", "application/json")
		require.NoError(t, json.NewEncoder(w).Encode(resp))
	}))
	defer server.Close()

	client := NewInferenceClientWithHTTPClient(server.URL, server.Client())
	resp, err := client.Predict(context.Background(), "meal.png", "image/png", []byte("png-bytes"))
	require.NoError(t, err)
	require.Equal(t, "req_123", resp.RequestID)
	require.Equal(t, "v1", resp.ModelVersion)
	require.Len(t, resp.Predictions, 1)
	require.Equal(t, "pho bo", resp.Predictions[0].Label)
	require.Equal(t, 87, resp.LatencyMs)
}

func TestNewInferenceClientNormalizesURL(t *testing.T) {
	t.Parallel()

	client := NewInferenceClient("localhost:8000/")
	require.NotNil(t, client)
	require.Equal(t, "http://localhost:8000", client.baseURL)
}

func TestBuildMultipartFileBody(t *testing.T) {
	t.Parallel()

	body, boundary, err := buildMultipartFileBody("file", "sample.jpg", "image/jpeg", []byte("abc"))
	require.NoError(t, err)
	require.NotEmpty(t, boundary)

	reader := multipart.NewReader(bytes.NewReader(body), boundary)
	part, err := reader.NextPart()
	require.NoError(t, err)
	require.Equal(t, "file", part.FormName())
	require.Equal(t, "sample.jpg", part.FileName())
	require.Equal(t, "image/jpeg", part.Header.Get("Content-Type"))
}
