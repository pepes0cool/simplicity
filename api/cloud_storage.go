package api

import (
	"fmt"
	"github.com/gin-gonic/gin"
	token2 "github.com/pepes0cool/simplicity/token"
	"net/http"
	"time"
)

func (server *Server) GeneratePresignedURLForUpload(ctx *gin.Context) {
	payload, exist := ctx.Get(authorizationPayloadKey)
	if !exist {
		ctx.JSON(http.StatusUnauthorized, gin.H{"error": "You need to be logged in"})
		return
	}
	userPayload, ok := payload.(*token2.Payload)
	if !ok {
		ctx.JSON(http.StatusUnauthorized, gin.H{"error": "Error getting payload"})
		return
	}
	userId := userPayload.User.ID
	filename := ctx.Query("filename")
	fileType := ctx.Query("file_type")
	allowedTypes := map[string]bool{
		"image/jpeg": true,
		"image/png":  true,
		"image/webp": true,
		"image/avif": true,
	}
	if !allowedTypes[fileType] {
		ctx.JSON(http.StatusBadRequest, gin.H{
			"error": "Invalid file type. Only JPEG, PNG, WebP, and AVIF are allowed.",
		})
		return
	}
	objectKey := fmt.Sprintf("user/%d/avatars/%d_%s", userId, time.Now().Unix(), filename)
	uploadURL, publicURL, err := server.Cloud.S3Storage.GeneratePresignedURL(ctx, objectKey, fileType, 15*time.Minute)
	if err != nil {

		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate upload link"})

		return

	}
	ctx.JSON(http.StatusOK, gin.H{
		"upload_url": uploadURL,
		"public_url": publicURL,
	})
}
