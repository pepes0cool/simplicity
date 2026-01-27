package api

import (
	"fmt"
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
	"net/http"
	"os"
	"path/filepath"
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
	baseUrl := server.util.config.ServerAddress + "/static/exercise/"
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

func (server *Server) GetExerciseInfo(ctx *gin.Context) {
	id := ctx.Param("id")
	if id == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "id is required"})
		return
	}

	exercise, err := server.store.GetExerciseInfo(ctx, id)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data:    gin.H{"exercise": exercise},
	})
}

func (server *Server) GetExerciseGif(ctx *gin.Context) {
	id := ctx.Param("id")

	images, err := server.store.GetExerciseImagesById(ctx, id)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if len(images) == 0 {
		ctx.JSON(http.StatusNotFound, gin.H{"error": "no images found"})
		return
	}
	root, err := os.Getwd()
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get working directory"})
		return
	}

	var filePaths []string
	for _, img := range images {
		filePaths = append(filePaths, filepath.Join(root, "static/exercises", img.ImageUrl))
	}
	fmt.Println(filePaths)
	gif, err := util.CreateExerciseGIF(filePaths)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to create GIF"})
		return
	}
	fmt.Println(gif)
	ctx.Data(http.StatusOK, "image/gif", gif)
}
