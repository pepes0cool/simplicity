package api

import (
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	token2 "github.com/pepes0cool/simplicity/token"
)

func (server *Server) GeneratePresignedURLForUpload(ctx *gin.Context) {
	payload, exist := ctx.Get(authorizationPayloadKey)
	if !exist {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_ACCESS_TOKEN_MISSING", "You need to sign in to continue.")
		return
	}
	userPayload, ok := payload.(*token2.Payload)
	if !ok {
		writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_ACCESS_TOKEN_INVALID", "Your session is invalid. Please sign in again.")
		return
	}
	userId := userPayload.User.ID
	filename := ctx.Query("filename")
	fileType := ctx.Query("file_type")
	exerciseId := ctx.Query("exercise_id")
	uploadType := ctx.DefaultQuery("upload_type", "avatar")
	allowedTypes := map[string]bool{
		"image/jpeg": true,
		"image/png":  true,
		"image/webp": true,
		"image/avif": true,
	}
	if !allowedTypes[fileType] {
		writeCatalogError(ctx, http.StatusUnsupportedMediaType, "UPLOAD_FILE_TYPE_UNSUPPORTED", "This file type is not supported.", withField("file_type"))
		return
	}
	var objectKey string
	timestamp := time.Now().Unix()
	switch uploadType {
	case "avatar":
		objectKey = fmt.Sprintf("user/%d/avatars/%d_%s", userId, timestamp, filename)
	case "workout":
		objectKey = fmt.Sprintf("user/%d/workouts/%d_%s", userId, timestamp, filename)
	case "meal_plan":
		objectKey = fmt.Sprintf("user/%d/meal_plans/%d_%s", userId, timestamp, filename)
	case "nutrition_log":
		objectKey = fmt.Sprintf("user/%d/nutrition_logs/%d_%s", userId, timestamp, filename)
	case "community_post":
		objectKey = fmt.Sprintf("user/%d/community/posts/%d_%s", userId, timestamp, filename)
	case "community_comment":
		objectKey = fmt.Sprintf("user/%d/community/comments/%d_%s", userId, timestamp, filename)
	case "professional_license":
		objectKey = fmt.Sprintf("user/%d/professional/%d_%s", userId, timestamp, filename)
	case "exercise":
		if userPayload.User.Role != "ADMIN" {
			writeCatalogError(ctx, http.StatusForbidden, "AUTH_ACCESS_FORBIDDEN", "Only admins can upload exercise images.")
			return
		}
		if exerciseId == "" {
			writeCatalogError(ctx, http.StatusBadRequest, "UPLOAD_EXERCISE_ID_MISSING", "exercise_id is required for exercise uploads.")
			return
		}
		objectKey = fmt.Sprintf("static/exercises/%s/%s", exerciseId, filename)
	case "global_food":
		if userPayload.User.Role != "ADMIN" {
			writeCatalogError(ctx, http.StatusForbidden, "AUTH_ACCESS_FORBIDDEN", "Only admins can upload global food images.")
			return
		}
		objectKey = fmt.Sprintf("static/food/%d_%s", timestamp, filename)
	default:
		writeCatalogError(ctx, http.StatusBadRequest, "UPLOAD_TYPE_INVALID", "Upload type is invalid.", withField("upload_type"))
		return
	}
	uploadURL, publicURL, err := server.Cloud.S3Storage.GeneratePresignedURL(ctx, objectKey, fileType, 15*time.Minute)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "UPLOAD_PRESIGNED_URL_FAILED", "Unable to prepare the upload right now.", withRetryable(true))
		return
	}
	ctx.JSON(http.StatusOK, gin.H{
		"upload_url": uploadURL,
		"public_url": publicURL,
	})
}

// extractObjectKey removes the domain and leading slash from a public URL to get the R2 object key.
func extractObjectKey(rawUrl string) string {
	parsed, err := url.Parse(rawUrl)
	if err != nil {
		return ""
	}
	// Path usually starts with "/", we want the part after it
	return strings.TrimPrefix(parsed.Path, "/")
}
