package api

import (
	"errors"
	"fmt"
	"github.com/gin-gonic/gin"
	"github.com/go-redis/redis_rate/v10"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	token2 "github.com/pepes0cool/simplicity/token"
	"github.com/redis/go-redis/v9"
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
			c.JSON(http.StatusUnauthorized, gin.H{"error": "No access token provided"})
			c.AbortWithStatus(http.StatusUnauthorized)
			return
		}
		payload, err := tokenMaker.VerifyToken(accessToken)
		if err != nil {
			c.JSON(http.StatusUnauthorized, gin.H{"error verify token": err.Error()})
			c.AbortWithStatus(http.StatusUnauthorized)
			return
		}
		accessKey := fmt.Sprintf("blacklist:access:%s", payload.ID)
		val, err := server.redis.Get(c, accessKey).Result()
		if err != nil && !errors.Is(err, redis.Nil) {
			c.JSON(http.StatusInternalServerError, gin.H{"error get access key on redis": err.Error()})
			c.AbortWithStatus(http.StatusInternalServerError)
			return
		}
		if val != "" {
			c.JSON(http.StatusUnauthorized, gin.H{"error": "Token is invalidated"})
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
			c.JSON(http.StatusUnauthorized, gin.H{"error": "No access token provided"})
			c.AbortWithStatus(http.StatusUnauthorized)
			return
		}
		payload, ok := value.(*token2.Payload)
		if !ok {
			c.JSON(http.StatusUnauthorized, gin.H{"error": "Can't get payload"})
			c.AbortWithStatus(http.StatusUnauthorized)
			return
		}
		for _, role := range roles {
			if payload.User.Role == role {
				c.Next()
				return
			}
		}
		c.AbortWithStatusJSON(http.StatusForbidden, gin.H{"error": "access denied"})
		return
	}
}

func RateLimitMiddleware(server *Server, limit int, window time.Duration) gin.HandlerFunc {
	return func(ctx *gin.Context) {
		key := fmt.Sprintf("ratelimit:%s", ctx.ClientIP())
		res, err := server.limiter.Allow(ctx, key, redis_rate.Limit{
			Rate:   limit,
			Burst:  limit,
			Period: window,
		})
		if err != nil {
			ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Error rate limiting"})
			ctx.AbortWithStatus(http.StatusInternalServerError)
		}
		if res.Allowed == 0 {
			ctx.Header("Retry-After", fmt.Sprintf("%.0f", res.RetryAfter.Seconds()))
			ctx.AbortWithStatusJSON(http.StatusTooManyRequests, gin.H{
				"error": "Too many requests. Please try again later.",
				"time":  fmt.Sprintf("%.0f seconds", res.RetryAfter.Seconds()),
			})
			return
		}
		ctx.Next()
	}
}
