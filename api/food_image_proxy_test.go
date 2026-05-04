package api

import (
	"bytes"
	"io"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/stretchr/testify/require"
)

type mockTransport struct {
	roundTrip func(req *http.Request) (*http.Response, error)
}

func (m *mockTransport) RoundTrip(req *http.Request) (*http.Response, error) {
	return m.roundTrip(req)
}

func TestServer_ProxyFoodImage(t *testing.T) {
	server := &Server{}
	
	t.Run("Calls proxyRemoteImage with food path", func(t *testing.T) {
		recorder := httptest.NewRecorder()
		c, _ := gin.CreateTestContext(recorder)
		c.Request = httptest.NewRequest(http.MethodGet, "/?source=https://simplicityfitness.site/static/food/apple.jpg", nil)
		
		// Mock transport to avoid real HTTP call
		oldTransport := remoteImageProxyClient.Transport
		defer func() { remoteImageProxyClient.Transport = oldTransport }()
		
		remoteImageProxyClient.Transport = &mockTransport{
			roundTrip: func(req *http.Request) (*http.Response, error) {
				require.Equal(t, "https://simplicityfitness.site/static/food/apple.jpg", req.URL.String())
				return &http.Response{
					StatusCode: http.StatusOK,
					Body:       io.NopCloser(bytes.NewReader([]byte("image-data"))),
					Header:     make(http.Header),
				}, nil
			},
		}

		server.ProxyFoodImage(c)
		require.Equal(t, http.StatusOK, recorder.Code)
		require.Equal(t, "image-data", recorder.Body.String())
	})
}

func TestServer_ProxyExerciseImage(t *testing.T) {
	server := &Server{}
	
	t.Run("Calls proxyRemoteImage with exercise path", func(t *testing.T) {
		recorder := httptest.NewRecorder()
		c, _ := gin.CreateTestContext(recorder)
		c.Request = httptest.NewRequest(http.MethodGet, "/?source=https://simplicityfitness.site/static/exercises/pushup.gif", nil)
		
		// Mock transport
		oldTransport := remoteImageProxyClient.Transport
		defer func() { remoteImageProxyClient.Transport = oldTransport }()
		
		remoteImageProxyClient.Transport = &mockTransport{
			roundTrip: func(req *http.Request) (*http.Response, error) {
				return &http.Response{
					StatusCode: http.StatusOK,
					Body:       io.NopCloser(bytes.NewReader([]byte("gif-data"))),
					Header:     make(http.Header),
				}, nil
			},
		}

		server.ProxyExerciseImage(c)
		require.Equal(t, http.StatusOK, recorder.Code)
		require.Equal(t, "gif-data", recorder.Body.String())
	})
}

func TestServer_proxyRemoteImage(t *testing.T) {
	server := &Server{}

	tests := []struct {
		name          string
		query         string
		allowedPaths  []string
		mockResp      *http.Response
		wantStatus    int
		wantBody      string
	}{
		{
			name:         "Success",
			query:        "https://simplicityfitness.site/static/food/apple.jpg",
			allowedPaths: []string{"/static/food/"},
			mockResp: &http.Response{
				StatusCode: http.StatusOK,
				Body:       io.NopCloser(bytes.NewReader([]byte("data"))),
				Header:     http.Header{"Content-Type": []string{"image/png"}},
			},
			wantStatus: http.StatusOK,
			wantBody:   "data",
		},
		{
			name:         "Missing Source",
			query:        "",
			allowedPaths: []string{"/static/food/"},
			wantStatus:   http.StatusBadRequest,
		},
		{
			name:         "Invalid Host",
			query:        "https://malicious.com/static/food/apple.jpg",
			allowedPaths: []string{"/static/food/"},
			wantStatus:   http.StatusForbidden,
		},
		{
			name:         "Disallowed Path",
			query:        "https://simplicityfitness.site/secret/data.jpg",
			allowedPaths: []string{"/static/food/"},
			wantStatus:   http.StatusForbidden,
		},
		{
			name:         "Upstream Error",
			query:        "https://simplicityfitness.site/static/food/missing.jpg",
			allowedPaths: []string{"/static/food/"},
			mockResp: &http.Response{
				StatusCode: http.StatusNotFound,
				Body:       io.NopCloser(bytes.NewReader([]byte("not found"))),
				Header:     make(http.Header),
			},
			wantStatus: http.StatusBadGateway,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			recorder := httptest.NewRecorder()
			c, _ := gin.CreateTestContext(recorder)
			c.Request = httptest.NewRequest(http.MethodGet, "/?source="+tt.query, nil)

			if tt.mockResp != nil {
				oldTransport := remoteImageProxyClient.Transport
				defer func() { remoteImageProxyClient.Transport = oldTransport }()
				remoteImageProxyClient.Transport = &mockTransport{
					roundTrip: func(req *http.Request) (*http.Response, error) {
						return tt.mockResp, nil
					},
				}
			}

			server.proxyRemoteImage(c, tt.allowedPaths)
			require.Equal(t, tt.wantStatus, recorder.Code)
			if tt.wantBody != "" {
				require.Equal(t, tt.wantBody, recorder.Body.String())
			}
		})
	}
}

