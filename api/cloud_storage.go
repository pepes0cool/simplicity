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

	// Standard image types for most uploads
	isStandardImage := map[string]bool{
		"image/jpeg": true,
		"image/jpg":  true,
		"image/png":  true,
		"image/webp": true,
		"image/avif": true,
	}

	// Validate file type based on upload type
	switch uploadType {
	case "boss_sprite", "hero_sprite":
		if fileType != "image/gif" {
			writeCatalogError(ctx, http.StatusUnsupportedMediaType, "UPLOAD_FILE_TYPE_UNSUPPORTED", "Animations must be in GIF format.", withField("file_type"))
			return
		}
	case "soundtrack":
		// Audio validation is handled in the next switch block
		break
	default:
		if !isStandardImage[fileType] {
			writeCatalogError(ctx, http.StatusUnsupportedMediaType, "UPLOAD_FILE_TYPE_UNSUPPORTED", "This file type is not supported for standard uploads.", withField("file_type"))
			return
		}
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
	case "boss_sprite":
		if userPayload.User.Role != "ADMIN" {
			writeCatalogError(ctx, http.StatusForbidden, "AUTH_ACCESS_FORBIDDEN", "Only admins can upload boss sprites.")
			return
		}
		bossUuid := ctx.Query("boss_uuid")
		animationType := ctx.Query("animation_type")
		if bossUuid == "" || animationType == "" {
			writeCatalogError(ctx, http.StatusBadRequest, "UPLOAD_BOSS_PARAMS_MISSING", "boss_uuid and animation_type are required for boss uploads.")
			return
		}
		// Valid animation types for the directory structure
		validAnimations := map[string]bool{"idle": true, "attack": true, "hurt": true, "death": true}
		if !validAnimations[animationType] {
			writeCatalogError(ctx, http.StatusBadRequest, "UPLOAD_BOSS_ANIMATION_INVALID", "Invalid animation type. Must be idle, attack, hurt, or death.")
			return
		}

		objectKey = fmt.Sprintf("static/bosses/%s/%s/%d_%s", bossUuid, animationType, timestamp, filename)
	case "hero_sprite":
		if userPayload.User.Role != "ADMIN" {
			writeCatalogError(ctx, http.StatusForbidden, "AUTH_ACCESS_FORBIDDEN", "Only admins can upload hero sprites.")
			return
		}
		heroUuid := ctx.Query("hero_uuid")
		animationType := ctx.Query("animation_type")
		if heroUuid == "" || animationType == "" {
			writeCatalogError(ctx, http.StatusBadRequest, "UPLOAD_HERO_PARAMS_MISSING", "hero_uuid and animation_type are required for hero uploads.")
			return
		}
		// Valid animation types for the directory structure
		validAnimations := map[string]bool{"idle": true, "attack": true, "hurt": true, "death": true}
		if !validAnimations[animationType] {
			writeCatalogError(ctx, http.StatusBadRequest, "UPLOAD_HERO_ANIMATION_INVALID", "Invalid animation type. Must be idle, attack, hurt, or death.")
			return
		}

		objectKey = fmt.Sprintf("static/heroes/%s/%s/%d_%s", heroUuid, animationType, timestamp, filename)

	case "soundtrack":
		if userPayload.User.Role != "ADMIN" {
			writeCatalogError(ctx, http.StatusForbidden, "AUTH_ACCESS_FORBIDDEN", "Only admins can upload soundtracks.")
			return
		}
		soundtrackUuid := ctx.Query("soundtrack_uuid")
		if soundtrackUuid == "" {
			writeCatalogError(ctx, http.StatusBadRequest, "UPLOAD_SOUNDTRACK_UUID_MISSING", "soundtrack_uuid is required for soundtrack uploads.")
			return
		}
		// Allowed audio types
		allowedAudio := map[string]bool{
			"audio/mpeg": true, // mp3
			"audio/wav":  true,
			"audio/ogg":  true,
		}
		if !allowedAudio[fileType] {
			writeCatalogError(ctx, http.StatusUnsupportedMediaType, "UPLOAD_AUDIO_TYPE_UNSUPPORTED", "This audio type is not supported. Use MP3, WAV, or OGG.")
			return
		}
		objectKey = fmt.Sprintf("static/soundtracks/%s/%d_%s", soundtrackUuid, timestamp, filename)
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
