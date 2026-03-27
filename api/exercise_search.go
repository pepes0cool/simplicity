package api

import (
	"errors"
	"net/http"
	"strconv"
	"strings"

	"github.com/gin-gonic/gin"
)

func (server *Server) SearchExercises(ctx *gin.Context) {
	if server.meili == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "meilisearch is not configured"})
		return
	}
	if server.meili.apiKey == "" {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "meilisearch api key is empty"})
		return
	}
	query := strings.TrimSpace(ctx.Query("q"))
	category := strings.ToLower(strings.TrimSpace(ctx.Query("category")))
	page := parsePositiveInt(ctx.Query("page"), 1)
	limit := parsePositiveInt(ctx.Query("limit"), 20)
	if limit > 50 {
		limit = 50
	}
	offset := (page - 1) * limit

	result, err := server.meili.SearchExercises(ctx, query, category, limit, offset)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "EXERCISE_SEARCH_FAILED", "Unable to search exercises right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"page":      page,
			"page_size": limit,
			"total":     result.EstimatedTotalHits,
			"exercises": result.Hits,
		},
	})
}

func (server *Server) GetExerciseDetail(ctx *gin.Context) {
	if server.meili == nil {
		ctx.JSON(http.StatusServiceUnavailable, gin.H{"error": "meilisearch is not configured"})
		return
	}
	id := strings.TrimSpace(ctx.Param("id"))
	if id == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "id is required"})
		return
	}
	doc, err := server.meili.GetExerciseDocument(ctx, id)
	if err != nil {
		if errors.Is(err, errMeiliNotFound) {
			writeCatalogError(ctx, http.StatusNotFound, "EXERCISE_NOT_FOUND", "Exercise was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "EXERCISE_SEARCH_FAILED", "Unable to search exercises right now.", withRetryable(true))
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"exercise": doc,
		},
	})
}

func parsePositiveInt(raw string, fallback int) int {
	if raw == "" {
		return fallback
	}
	value, err := strconv.Atoi(raw)
	if err != nil || value <= 0 {
		return fallback
	}
	return value
}
