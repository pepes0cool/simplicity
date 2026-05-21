package api

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net/http"
	"strings"
	"time"
)

var errMeiliNotFound = errors.New("meili document not found")

type MeiliClient struct {
	host       string
	apiKey     string
	httpClient *http.Client
}

type MeiliSearchResponse struct {
	Hits                []map[string]interface{} `json:"hits"`
	Offset              int                      `json:"offset"`
	Limit               int                      `json:"limit"`
	EstimatedTotalHits  int                      `json:"estimatedTotalHits"`
	ProcessingTimeMilli int                      `json:"processingTimeMs"`
	Query               string                   `json:"query"`
}

func NewMeiliClient(host, apiKey string) *MeiliClient {
	host = strings.TrimSpace(host)
	apiKey = strings.TrimSpace(apiKey)
	if host == "" {
		return nil
	}
	if !strings.HasPrefix(host, "http://") && !strings.HasPrefix(host, "https://") {
		host = "http://" + host
	}
	if apiKey == "" {
		log.Printf("meili: api key is empty, requests will fail with 401 (host=%s)", host)
	} else {
		log.Printf("meili: configured (host=%s, key_len=%d)", host, len(apiKey))
	}
	return &MeiliClient{
		host:   strings.TrimRight(host, "/"),
		apiKey: apiKey,
		httpClient: &http.Client{
			Timeout: 10 * time.Second,
		},
	}
}

func (c *MeiliClient) SearchExercises(ctx context.Context, query, category string, limit, offset int) (MeiliSearchResponse, error) {
	var resp MeiliSearchResponse
	if c == nil {
		return resp, fmt.Errorf("meili client is not configured")
	}
	body := map[string]interface{}{
		"q":      query,
		"limit":  limit,
		"offset": offset,
	}
	if category != "" {
		body["filter"] = fmt.Sprintf("category = \"%s\"", category)
	}
	err := c.do(ctx, http.MethodPost, "/indexes/exercises/search", body, &resp)
	return resp, err
}

func (c *MeiliClient) SearchFoods(ctx context.Context, query, category string, limit, offset int) (MeiliSearchResponse, error) {
	var resp MeiliSearchResponse
	if c == nil {
		return resp, fmt.Errorf("meili client is not configured")
	}
	body := map[string]interface{}{
		"q":      query,
		"limit":  limit,
		"offset": offset,
	}
	if category != "" {
		body["filter"] = fmt.Sprintf("category = \"%s\"", strings.ToUpper(strings.TrimSpace(category)))
	}
	err := c.do(ctx, http.MethodPost, "/indexes/foods/search", body, &resp)
	return resp, err
}

func (c *MeiliClient) GetExerciseDocument(ctx context.Context, id string) (map[string]interface{}, error) {
	if c == nil {
		return nil, fmt.Errorf("meili client is not configured")
	}
	var resp map[string]interface{}
	path := fmt.Sprintf("/indexes/exercises/documents/%s", id)
	err := c.do(ctx, http.MethodGet, path, nil, &resp)
	return resp, err
}

func (c *MeiliClient) do(ctx context.Context, method, path string, body interface{}, out interface{}) error {
	var bodyReader io.Reader
	if body != nil {
		payload, err := json.Marshal(body)
		if err != nil {
			return err
		}
		bodyReader = bytes.NewReader(payload)
	}
	req, err := http.NewRequestWithContext(ctx, method, c.host+path, bodyReader)
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	if c.apiKey != "" {
		req.Header.Set("X-Meili-API-Key", c.apiKey)
		req.Header.Set("Authorization", "Bearer "+c.apiKey)
	}
	resp, err := c.httpClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode >= 300 {
		bodyBytes, _ := io.ReadAll(resp.Body)
		if resp.StatusCode == http.StatusNotFound {
			return errMeiliNotFound
		}
		return fmt.Errorf("meili request failed: status=%d body=%s", resp.StatusCode, strings.TrimSpace(string(bodyBytes)))
	}
	if out == nil {
		return nil
	}
	if err := json.NewDecoder(resp.Body).Decode(out); err != nil {
		return err
	}
	return nil
}

func (c *MeiliClient) AddDocument(ctx context.Context, indexName string, document interface{}) error {
	if c == nil {
		return fmt.Errorf("meili client is not configured")
	}
	path := fmt.Sprintf("/indexes/%s/documents", indexName)
	return c.do(ctx, http.MethodPost, path, []interface{}{document}, nil)
}

func (c *MeiliClient) DeleteDocument(ctx context.Context, indexName string, documentId string) error {
	if c == nil {
		return fmt.Errorf("meili client is not configured")
	}
	path := fmt.Sprintf("/indexes/%s/documents/%s", indexName, documentId)
	return c.do(ctx, http.MethodDelete, path, nil, nil)
}
