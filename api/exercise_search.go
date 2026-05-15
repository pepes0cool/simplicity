package api

import (
	"database/sql"
	"errors"
	"log"
	"net/http"
	"strconv"
	"strings"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

func (server *Server) SearchExercises(ctx *gin.Context) {
	query := strings.TrimSpace(ctx.Query("q"))
	category := strings.ToLower(strings.TrimSpace(ctx.Query("category")))
	equipment := strings.ToLower(strings.TrimSpace(ctx.Query("equipment")))
	level := strings.ToUpper(strings.TrimSpace(ctx.Query("difficulty")))
	muscle := normalizeMuscleFilter(ctx.Query("muscle"))
	page := parsePositiveInt(ctx.Query("page"), 1)
	limit := parsePositiveInt(ctx.Query("limit"), 20)
	if limit > 50 {
		limit = 50
	}
	offset := (page - 1) * limit

	if server.meili != nil && strings.TrimSpace(server.meili.apiKey) != "" {
		result, err := server.meili.SearchExercises(ctx, query, category, limit, offset)
		if err == nil {
			hits := filterExerciseSearchHits(result.Hits, equipment, level, muscle)
			ctx.JSON(http.StatusOK, ResponseAPI{
				Success: true,
				Data: map[string]interface{}{
					"page":         page,
					"page_size":    limit,
					"total":        len(hits),
					"source":       "meili",
					"index_status": "ready",
					"exercises":    hits,
				},
			})
			return
		}
		log.Printf("SearchExercises meili fallback: query=%q category=%q equipment=%q level=%q muscle=%q err=%v", query, category, equipment, level, muscle, err)
	}

	exercises, err := server.searchExercisesWithDB(ctx, query, category, equipment, level, muscle, limit, offset)
	if err != nil {
		if server.meili == nil || strings.TrimSpace(server.meili.apiKey) == "" {
			ctx.JSON(http.StatusServiceUnavailable, gin.H{
				"error":        "exercise search index is not configured and database fallback is unavailable",
				"index_status": "unavailable",
			})
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "EXERCISE_SEARCH_FAILED", "Unable to search exercises right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"page":         page,
			"page_size":    limit,
			"total":        len(exercises),
			"source":       "database",
			"index_status": "fallback",
			"exercises":    exercises,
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

func (server *Server) searchExercisesWithDB(ctx *gin.Context, query, category, equipment, level, muscle string, limit, offset int) ([]db.ListExercisesRow, error) {
	if server.store == nil {
		return nil, errors.New("database store is not configured")
	}
	return server.store.ListExercises(ctx, db.ListExercisesParams{
		Query:     nullableSearchFilter(query),
		Category:  nullableSearchFilter(category),
		Equipment: nullableSearchFilter(equipment),
		Level:     nullableSearchFilter(level),
		Muscle:    nullableSearchFilter(muscle),
		Limit:     int64(limit),
		Offset:    int64(offset),
	})
}

func nullableSearchFilter(value string) sql.NullString {
	value = strings.TrimSpace(value)
	return sql.NullString{String: value, Valid: value != ""}
}

func normalizeMuscleFilter(value string) string {
	value = strings.ToLower(strings.TrimSpace(value))
	value = strings.ReplaceAll(value, "_", " ")
	return value
}

func filterExerciseSearchHits(hits []map[string]interface{}, equipment, level, muscle string) []map[string]interface{} {
	if equipment == "" && level == "" && muscle == "" {
		return hits
	}
	filtered := make([]map[string]interface{}, 0, len(hits))
	for _, hit := range hits {
		if equipment != "" && !strings.EqualFold(meiliString(hit["equipment"]), equipment) {
			continue
		}
		if level != "" && !strings.EqualFold(meiliString(hit["level"]), level) {
			continue
		}
		if muscle != "" && !exerciseHitHasMuscle(hit, muscle) {
			continue
		}
		filtered = append(filtered, hit)
	}
	return filtered
}

func exerciseHitHasMuscle(hit map[string]interface{}, muscle string) bool {
	for _, key := range []string{"primaryMuscles", "primary_muscles", "secondaryMuscles", "secondary_muscles", "muscles"} {
		for _, candidate := range meiliStringList(hit[key]) {
			if strings.EqualFold(normalizeMuscleFilter(candidate), muscle) {
				return true
			}
		}
	}
	return false
}
