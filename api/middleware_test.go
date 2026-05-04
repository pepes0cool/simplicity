package api

import (
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/go-redis/redis_rate/v10"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/token"
	"github.com/stretchr/testify/require"
)

type mockTokenMaker struct {
	verifyTokenFn func(token string) (*token.Payload, error)
}

func (m *mockTokenMaker) CreateToken(user token.UserPayload, duration time.Duration) (string, error) {
	return "", nil
}

func (m *mockTokenMaker) VerifyToken(token string) (*token.Payload, error) {
	if m.verifyTokenFn != nil {
		return m.verifyTokenFn(token)
	}
	return nil, nil
}

func (m *mockTokenMaker) CreateRefreshToken(duration time.Duration, userID int32) (string, *token.RefreshPayload, error) {
	return "", nil, nil
}

func (m *mockTokenMaker) VerifyRefreshToken(token string) (*token.RefreshPayload, error) {
	return nil, nil
}

func TestAuthMiddleware(t *testing.T) {
	tests := []struct {
		name          string
		setupAuth     func(request *http.Request, tokenMaker *mockTokenMaker)
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name: "OK",
			setupAuth: func(request *http.Request, tokenMaker *mockTokenMaker) {
				tokenMaker.verifyTokenFn = func(tkn string) (*token.Payload, error) {
					return &token.Payload{User: token.NewUserPayload(db.User{ID: 1})}, nil
				}
				request.Header.Set("Authorization", "Bearer valid-token")
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name: "NoAuthorization",
			setupAuth: func(request *http.Request, tokenMaker *mockTokenMaker) {
			},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusUnauthorized, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			tokenMaker := &mockTokenMaker{}
			server := &Server{tokenMaker: tokenMaker}

			recorder := httptest.NewRecorder()
			_, engine := gin.CreateTestContext(recorder)

			request, _ := http.NewRequest(http.MethodGet, "/test", nil)
			tt.setupAuth(request, tokenMaker)

			engine.GET("/test", AuthMiddleware(server), func(c *gin.Context) {
				c.Status(http.StatusOK)
			})

			engine.ServeHTTP(recorder, request)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestRoleMiddleware(t *testing.T) {
	tests := []struct {
		name          string
		userRole      db.UserRole
		requiredRoles []db.UserRole
		checkResponse func(t *testing.T, recorder *httptest.ResponseRecorder)
	}{
		{
			name:          "OK",
			userRole:      db.UserRoleADMIN,
			requiredRoles: []db.UserRole{db.UserRoleADMIN},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusOK, recorder.Code)
			},
		},
		{
			name:          "Forbidden",
			userRole:      db.UserRoleUSER,
			requiredRoles: []db.UserRole{db.UserRoleADMIN},
			checkResponse: func(t *testing.T, recorder *httptest.ResponseRecorder) {
				require.Equal(t, http.StatusForbidden, recorder.Code)
			},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			recorder := httptest.NewRecorder()
			_, engine := gin.CreateTestContext(recorder)

			engine.GET("/test", func(c *gin.Context) {
				c.Set("authorization_payload", &token.Payload{User: token.NewUserPayload(db.User{Role: tt.userRole})})
				c.Next()
			}, RoleMiddleware(tt.requiredRoles...), func(c *gin.Context) {
				c.Status(http.StatusOK)
			})

			request, _ := http.NewRequest(http.MethodGet, "/test", nil)
			engine.ServeHTTP(recorder, request)
			tt.checkResponse(t, recorder)
		})
	}
}

func TestRateLimitMiddleware(t *testing.T) {
	if redisTestClient == nil {
		t.Skip("Redis test client not available")
	}

	server := &Server{
		Cloud: &CloudOps{
			redis:   redisTestClient,
			limiter: redis_rate.NewLimiter(redisTestClient),
		},
	}

	prefix := fmt.Sprintf("test-rl-%d", time.Now().UnixNano())
	handler := RateLimitMiddleware(server, prefix, 1, time.Minute)

	recorder1 := httptest.NewRecorder()
	ctx1, _ := gin.CreateTestContext(recorder1)
	ctx1.Request, _ = http.NewRequest(http.MethodGet, "/", nil)
	ctx1.Request.RemoteAddr = "1.2.3.4:1234"

	handler(ctx1)
	require.Equal(t, http.StatusOK, recorder1.Code)

	recorder2 := httptest.NewRecorder()
	ctx2, _ := gin.CreateTestContext(recorder2)
	ctx2.Request, _ = http.NewRequest(http.MethodGet, "/", nil)
	ctx2.Request.RemoteAddr = "1.2.3.4:1234"

	handler(ctx2)
	require.Equal(t, http.StatusTooManyRequests, recorder2.Code)
}
