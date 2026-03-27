package api

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"net/textproto"
	"path/filepath"
	"strings"
	"time"
)

type InferencePrediction struct {
	Label string  `json:"label"`
	Score float64 `json:"score"`
}

type InferencePredictResponse struct {
	RequestID    string                `json:"request_id"`
	ModelVersion string                `json:"model_version"`
	Predictions  []InferencePrediction `json:"predictions"`
	DishName     *string               `json:"dish_name"`
	CaloriesKcal *float64              `json:"calories_kcal"`
	LatencyMs    int                   `json:"latency_ms"`
}

type InferenceClientError struct {
	StatusCode int
	Body       string
}

func (e *InferenceClientError) Error() string {
	if e == nil {
		return "inference request failed"
	}
	return fmt.Sprintf("inference request failed: status=%d body=%s", e.StatusCode, e.Body)
}

func (e *InferenceClientError) Message() string {
	if e == nil {
		return "inference request failed"
	}

	var payload struct {
		Detail  string `json:"detail"`
		Error   string `json:"error"`
		Message string `json:"message"`
	}
	if err := json.Unmarshal([]byte(e.Body), &payload); err == nil {
		switch {
		case strings.TrimSpace(payload.Detail) != "":
			return strings.TrimSpace(payload.Detail)
		case strings.TrimSpace(payload.Error) != "":
			return strings.TrimSpace(payload.Error)
		case strings.TrimSpace(payload.Message) != "":
			return strings.TrimSpace(payload.Message)
		}
	}
	if strings.TrimSpace(e.Body) != "" {
		return strings.TrimSpace(e.Body)
	}
	return "inference request failed"
}

type InferenceClient struct {
	baseURL    string
	httpClient *http.Client
}

func NewInferenceClient(baseURL string) *InferenceClient {
	return NewInferenceClientWithHTTPClient(baseURL, &http.Client{Timeout: 20 * time.Second})
}

func NewInferenceClientWithHTTPClient(baseURL string, httpClient *http.Client) *InferenceClient {
	baseURL = strings.TrimSpace(baseURL)
	if baseURL == "" {
		return nil
	}
	if !strings.HasPrefix(baseURL, "http://") && !strings.HasPrefix(baseURL, "https://") {
		baseURL = "http://" + baseURL
	}
	if httpClient == nil {
		httpClient = &http.Client{Timeout: 20 * time.Second}
	}
	return &InferenceClient{
		baseURL:    strings.TrimRight(baseURL, "/"),
		httpClient: httpClient,
	}
}

func (c *InferenceClient) Predict(ctx context.Context, filename, contentType string, data []byte) (InferencePredictResponse, error) {
	var out InferencePredictResponse
	if c == nil {
		return out, fmt.Errorf("inference client is not configured")
	}
	if filename == "" {
		filename = "upload" + extensionForContentType(contentType)
	}

	body, boundary, err := buildMultipartFileBody("file", filepath.Base(filename), contentType, data)
	if err != nil {
		return out, err
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.baseURL+"/predict", bytes.NewReader(body))
	if err != nil {
		return out, err
	}
	req.Header.Set("Content-Type", "multipart/form-data; boundary="+boundary)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return out, err
	}
	defer resp.Body.Close()

	if resp.StatusCode >= 300 {
		bodyBytes, _ := io.ReadAll(io.LimitReader(resp.Body, 4096))
		return out, &InferenceClientError{
			StatusCode: resp.StatusCode,
			Body:       strings.TrimSpace(string(bodyBytes)),
		}
	}

	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return out, fmt.Errorf("decode inference response: %w", err)
	}
	return out, nil
}

func buildMultipartFileBody(fieldName, filename, contentType string, data []byte) ([]byte, string, error) {
	var buffer bytes.Buffer
	writer := multipart.NewWriter(&buffer)

	partHeader := make(textproto.MIMEHeader)
	partHeader.Set("Content-Disposition", fmt.Sprintf(`form-data; name="%s"; filename="%s"`, fieldName, escapeQuotes(filename)))
	if contentType != "" {
		partHeader.Set("Content-Type", contentType)
	}

	part, err := writer.CreatePart(partHeader)
	if err != nil {
		return nil, "", err
	}
	if _, err := part.Write(data); err != nil {
		return nil, "", err
	}
	if err := writer.Close(); err != nil {
		return nil, "", err
	}
	return buffer.Bytes(), writer.Boundary(), nil
}

func escapeQuotes(value string) string {
	return strings.NewReplacer("\\", "\\\\", `"`, "\\\"").Replace(value)
}

func extensionForContentType(contentType string) string {
	switch contentType {
	case "image/jpeg":
		return ".jpg"
	case "image/png":
		return ".png"
	default:
		return ""
	}
}
