package api

import (
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"net/http"
	"strconv"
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
	baseUrl := server.config.ServerAddress + "/static/exercise/"
	pageStr := ctx.Query("page")
	page, err := strconv.ParseInt(pageStr, 10, 64)
	if err != nil || page <= 0 {
		page = 1
	}

	offset := (page - 1) * 20

	arg := db.ListExercisesParams{
		Limit:  20,
		Offset: offset,
	}

	exercises, err := server.store.ListExercises(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{
			"error":   "failed to list exercises",
			"details": err.Error(),
		})
		return
	}
	for i := range exercises {
		exercises[i].ImageUrl = baseUrl + exercises[i].ImageUrl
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
