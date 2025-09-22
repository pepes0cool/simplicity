package api

import (
	"github.com/gin-gonic/gin"
	"net/http"
	"strings"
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
		c.Set(authorizationPayloadKey, payload)
		c.Next()
	}
}
