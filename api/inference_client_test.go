package api

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"reflect"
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

func TestInferenceClientError_Error(t *testing.T) {
	tests := []struct {
		name string
		e    *InferenceClientError
		want string
	}{
		{
			name: "Basic",
			e:    &InferenceClientError{StatusCode: 400, Body: "Bad Request"},
			want: "inference request failed: status=400 body=Bad Request",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.e.Error(); got != tt.want {
				t.Errorf("InferenceClientError.Error() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestInferenceClientError_Message(t *testing.T) {
	tests := []struct {
		name string
		e    *InferenceClientError
		want string
	}{
		{
			name: "Basic",
			e:    &InferenceClientError{Body: "Hello"},
			want: "Hello",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.e.Message(); got != tt.want {
				t.Errorf("InferenceClientError.Message() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestNewInferenceClient(t *testing.T) {
	tests := []struct {
		name    string
		baseURL string
		want    string
	}{
		{
			name:    "Normal",
			baseURL: "http://localhost:8000",
			want:    "http://localhost:8000",
		},
		{
			name:    "TrailingSlash",
			baseURL: "http://localhost:8000/",
			want:    "http://localhost:8000",
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := NewInferenceClient(tt.baseURL)
			require.Equal(t, tt.want, got.baseURL)
		})
	}
}

func TestNewInferenceClientWithHTTPClient(t *testing.T) {
	type args struct {
		baseURL    string
		httpClient *http.Client
	}
	tests := []struct {
		name string
		args args
		want *InferenceClient
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := NewInferenceClientWithHTTPClient(tt.args.baseURL, tt.args.httpClient); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("NewInferenceClientWithHTTPClient() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestInferenceClient_Predict_Error(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusInternalServerError)
		w.Write([]byte("Internal Server Error"))
	}))
	defer server.Close()

	client := NewInferenceClient(server.URL)
	_, err := client.Predict(context.Background(), "test.png", "image/png", []byte("data"))
	require.Error(t, err)
}

func Test_buildMultipartFileBody(t *testing.T) {
	type args struct {
		fieldName   string
		filename    string
		contentType string
		data        []byte
	}
	tests := []struct {
		name    string
		args    args
		want    []byte
		want1   string
		wantErr bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, got1, err := buildMultipartFileBody(tt.args.fieldName, tt.args.filename, tt.args.contentType, tt.args.data)
			if (err != nil) != tt.wantErr {
				t.Fatalf("buildMultipartFileBody() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("buildMultipartFileBody() got = %v, want %v", got, tt.want)
			}
			if got1 != tt.want1 {
				t.Errorf("buildMultipartFileBody() got1 = %v, want %v", got1, tt.want1)
			}
		})
	}
}

func Test_escapeQuotes(t *testing.T) {
	tests := []struct {
		name string
		val  string
		want string
	}{
		{name: "Simple", val: `foo`, want: `foo`},
		{name: "Quote", val: `foo"bar`, want: `foo\"bar`},
		{name: "Backslash", val: `foo\bar`, want: `foo\\bar`},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := escapeQuotes(tt.val); got != tt.want {
				t.Errorf("escapeQuotes() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_extensionForContentType(t *testing.T) {
	tests := []struct {
		name string
		ct   string
		want string
	}{
		{name: "PNG", ct: "image/png", want: ".png"},
		{name: "JPEG", ct: "image/jpeg", want: ".jpg"},
		{name: "GIF", ct: "image/gif", want: ""},
		{name: "Unknown", ct: "text/plain", want: ""},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := extensionForContentType(tt.ct); got != tt.want {
				t.Errorf("extensionForContentType() = %v, want %v", got, tt.want)
			}
		})
	}
}
