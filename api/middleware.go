package api

import (
	"fmt"
	"github.com/gin-gonic/gin"
	"github.com/go-redis/redis_rate/v10"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
	"net/http"
	"strings"
	"time"
)

const (
	authorizationHeaderKey  = "authorization"
	authorizationTypeBearer = "bearer"
	authorizationPayloadKey = "authorization_payload"
)

func AuthMiddleware(server *Server) gin.HandlerFunc {
	return func(c *gin.Context) {
		tokenMaker := server.tokenMaker
		var accessToken string
		authHeader := c.GetHeader(authorizationHeaderKey)
		if authHeader != "" {
			fields := strings.Fields(authHeader)
			if len(fields) >= 2 && strings.ToLower(fields[0]) == authorizationTypeBearer {
				accessToken = fields[1]
			}
		}
		if accessToken == "" {
			accessToken = c.Query("token")
		}
		if accessToken == "" {
			writeCatalogError(c, http.StatusUnauthorized, "AUTH_ACCESS_TOKEN_MISSING", "You need to sign in to continue.")
			c.AbortWithStatus(http.StatusUnauthorized)
			return
		}
		payload, err := tokenMaker.VerifyToken(accessToken)
		if err != nil {
			writeResolvedError(c, http.StatusUnauthorized, err)
			c.AbortWithStatus(http.StatusUnauthorized)
			return
		}
		c.Set(authorizationPayloadKey, payload)
		c.Next()
	}
}

func RoleMiddleware(roles ...db.UserRole) gin.HandlerFunc {
	return func(c *gin.Context) {
		value, exist := c.Get(authorizationPayloadKey)
		if !exist {
			writeCatalogError(c, http.StatusUnauthorized, "AUTH_ACCESS_TOKEN_MISSING", "You need to sign in to continue.")
			c.AbortWithStatus(http.StatusUnauthorized)
			return
		}
		payload, ok := value.(*token2.Payload)
		if !ok {
			writeCatalogError(c, http.StatusUnauthorized, "AUTH_ACCESS_TOKEN_INVALID", "Your session is invalid. Please sign in again.")
			c.AbortWithStatus(http.StatusUnauthorized)
			return
		}
		for _, role := range roles {
			if payload.User.Role == role {
				c.Next()
				return
			}
		}
		c.AbortWithStatusJSON(http.StatusForbidden, buildCatalogErrorPayload(catalogErrorSpec{
			Code:    "FORBIDDEN",
			Message: "You do not have permission to perform this action.",
		}, requestIDFromContext(c)))
		return
	}
}

func RateLimitMiddleware(server *Server, prefix string, limit int, window time.Duration) gin.HandlerFunc {
	return func(ctx *gin.Context) {
		key := fmt.Sprintf("ratelimit:%s:%s", prefix, ctx.ClientIP())
		res, err := server.Cloud.limiter.Allow(ctx, key, redis_rate.Limit{
			Rate:   limit,
			Burst:  limit,
			Period: window,
		})
		if err != nil {
			writeCatalogError(ctx, http.StatusInternalServerError, "SERVICE_UNAVAILABLE", "This service is temporarily unavailable.", withRetryable(true))
			ctx.AbortWithStatus(http.StatusInternalServerError)
			return
		}
		if res.Allowed == 0 {
			ctx.Header("Retry-After", fmt.Sprintf("%.0f", res.RetryAfter.Seconds()))
			ctx.AbortWithStatusJSON(http.StatusTooManyRequests, buildCatalogErrorPayload(catalogErrorSpec{
				Code:      "RATE_LIMITED",
				Message:   "Too many requests. Please try again later.",
				Retryable: true,
			}, requestIDFromContext(ctx)))
			return
		}
		ctx.Next()
	}
}
