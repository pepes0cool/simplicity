package api

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

// ListExercise Get all exercises
// @Summary      Get all exercises
// @Description  Returns a paginated list of exercises
// @Tags         Exercises
// @Accept       json
// @Produce      json
// @Param        page     query  int  false  "Page number (default: 1)"
// @Success      200  {object}  documentModel.ListExerciseResponse "List of exercises"
// @Failure      500  {object}  documentModel.ErrorServer "Internal server error"
// @Router       /api/exercise [get]
func (server *Server) ListExercise(ctx *gin.Context) {
	baseUrl := "/static/exercise/"
	pageStr := ctx.Query("page")
	page, err := strconv.ParseInt(pageStr, 10, 64)
	if err != nil || page <= 0 {
		page = 1
	}

	offset := (page - 1) * 20

	arg := db.ListExercisesParams{
		Query:     nullableSearchFilter(ctx.Query("q")),
		Category:  nullableSearchFilter(ctx.Query("category")),
		Equipment: nullableSearchFilter(ctx.Query("equipment")),
		Level:     nullableSearchFilter(ctx.Query("difficulty")),
		Muscle:    nullableSearchFilter(normalizeMuscleFilter(ctx.Query("muscle"))),
		Limit:     20,
		Offset:    offset,
	}

	exercises, err := server.store.ListExercises(ctx, arg)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "EXERCISE_SEARCH_FAILED", "Unable to search exercises right now.", withRetryable(true))
		return
	}
	for i := range exercises {
		if !strings.HasPrefix(exercises[i].ImageUrl, "http") && !strings.HasPrefix(exercises[i].ImageUrl, "/") {
			exercises[i].ImageUrl = baseUrl + exercises[i].ImageUrl
		}
	}
	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"page":      page,
			"page_size": 20,
			"exercises": exercises,
		},
	})
}

type instructionItem struct {
	StepNo int32  `json:"step_no"`
	Text   string `json:"text"`
}

type muscleItem struct {
	Role       string `json:"role"`
	MuscleName string `json:"muscle_name"`
}

type exerciseInfoResponse struct {
	ID           string            `json:"id"`
	Name         string            `json:"name"`
	Force        string            `json:"force,omitempty"`
	Level        string            `json:"level,omitempty"`
	Mechanic     string            `json:"mechanic,omitempty"`
	Equipment    string            `json:"equipment,omitempty"`
	Category     string            `json:"category,omitempty"`
	CreatedAt    time.Time         `json:"created_at"`
	UpdatedAt    time.Time         `json:"updated_at"`
	Instructions []instructionItem `json:"instructions"`
	Muscles      []muscleItem      `json:"muscles"`
}

func (server *Server) GetExerciseInfo(ctx *gin.Context) {
	id := ctx.Param("id")
	if id == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "id is required"})
		return
	}

	exercise, err := server.store.GetExerciseInfo(ctx, id)
	if err != nil {
		if err == sql.ErrNoRows {
			writeCatalogError(ctx, http.StatusNotFound, "EXERCISE_NOT_FOUND", "Exercise was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "EXERCISE_SEARCH_FAILED", "Unable to search exercises right now.", withRetryable(true))
		return
	}

	var instructions []instructionItem
	if exercise.Instructions != nil {
		if err := json.Unmarshal(exercise.Instructions, &instructions); err != nil {
			ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to parse instructions"})
			return
		}
	}

	var muscles []muscleItem
	if exercise.Muscles != nil {
		if err := json.Unmarshal(exercise.Muscles, &muscles); err != nil {
			ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to parse muscles"})
			return
		}
	}

	if instructions == nil {
		instructions = []instructionItem{}
	}
	if muscles == nil {
		muscles = []muscleItem{}
	}

	rsp := exerciseInfoResponse{
		ID:           exercise.ID,
		Name:         exercise.Name,
		Force:        string(exercise.Force.ExerciseForce),
		Level:        string(exercise.Level.ExperienceLevel),
		Mechanic:     string(exercise.Mechanic.ExerciseMechanic),
		Equipment:    string(exercise.Equipment.ExerciseEquipment),
		Category:     string(exercise.Category.ExerciseCategoryDetail),
		CreatedAt:    exercise.CreatedAt.Time,
		UpdatedAt:    exercise.UpdatedAt.Time,
		Instructions: instructions,
		Muscles:      muscles,
	}

	if !exercise.Force.Valid {
		rsp.Force = ""
	}
	if !exercise.Level.Valid {
		rsp.Level = ""
	}
	if !exercise.Mechanic.Valid {
		rsp.Mechanic = ""
	}
	if !exercise.Equipment.Valid {
		rsp.Equipment = ""
	}
	if !exercise.Category.Valid {
		rsp.Category = ""
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data:    gin.H{"exercise": rsp},
	})
}
func (server *Server) GetExerciseGif(ctx *gin.Context) {
	id := ctx.Param("id")

	images, err := server.store.GetExerciseImagesById(ctx, id)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "EXERCISE_SEARCH_FAILED", "Unable to search exercises right now.", withRetryable(true))
		return
	}

	if len(images) == 0 {
		writeCatalogError(ctx, http.StatusNotFound, "EXERCISE_IMAGES_NOT_FOUND", "Exercise images were not found.")
		return
	}
	ctx.JSON(http.StatusOK, images)
}
