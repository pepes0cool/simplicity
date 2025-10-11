package api

import (
	"database/sql"
	"errors"
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"net/http"
	"strconv"
)

type CreateForumRequest struct {
	Name        string `json:"name" binding:"required" example:"Basketball"`
	Description string `json:"description,omitempty" example:"This is a basketball forum"`
}

// CreateForum Create Forum
// @Summary      Create forum by admin
// @Description  Admin can make a new forum
// @Tags         Forums
// @Accept       json
// @Produce      json
// @Param        user  body      CreateForumRequest   true  "Forum details"
// @Success 	 200   {object}  documentModel.ResponseForum
// @Failure      400   {object}  documentModel.ErrorBadRequest      "Bad Request - validation error"
// @Failure      500   {object}  documentModel.ErrorServer        "Server error"
// @Router       /api/forum/create [post]
func (server *Server) CreateForum(ctx *gin.Context) {
	var req CreateForumRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	forum, err := server.store.CreateForum(ctx, db.CreateForumParams{Name: req.Name, Description: sql.NullString{req.Description, true}})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	ctx.JSON(http.StatusCreated, ResponseAPI{Success: true, Message: "Forum created successfully", Data: map[string]interface{}{"forum": forum}})
}

// ListForums Get List Forum
// @Summary      Get a paginated list of forums from the database 'api/forums?page=1
// @Description  Allows users to fetch a paginated list of forums. Pagination is controlled using the `page` query parameter.
// @Tags         Forums
// @Accept       json
// @Produce      json
// @Param        page      query     int     true   "Page number to fetch forums"  example(1)
// @Success      200       {object}  documentModel.ResponseListForum "List Forum"
// @Failure      500       {object}  documentModel.ErrorServer      "Server error"
// @Router       /api/forums [get]
func (server *Server) ListForums(ctx *gin.Context) {
	page, err := strconv.ParseInt(ctx.Query("page"), 10, 64)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Cant parse query (page)"})
		return
	}
	limit := int64(20)
	offset := (page - 1) * limit

	forum, err := server.store.ListForum(ctx, db.ListForumParams{Limit: limit, Offset: offset})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Error get list forum"})
	}
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Data: map[string]interface{}{"forum": forum}})
}

type UpdateForumRequest struct {
	ID          int32  `json:"id" binding:"required" example:"1"`
	Name        string `json:"name" binding:"required" example:"Basketball"`
	Description string `json:"description,omitempty" example:"changes goes here"`
}

// UpdateForum Update forum
// @Summary Update a forum base on its id
// @Description Admin can update forum base on its id
// @Tags Forums
// @Accept json
// @Produce json
// @Param forum body UpdateForumRequest true "Forum details"
// @Success 200 {object}  documentModel.UpdateForumResponse "Forum"
// @Failure 500 {object}  documentModel.ErrorServer      "Server error"
// @Router       /api/forum/update [put]
func (server *Server) UpdateForum(ctx *gin.Context) {
	var req UpdateForumRequest
	err := ctx.ShouldBindJSON(&req)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	arg := db.UpdateForumParams{
		ID:          req.ID,
		Name:        req.Name,
		Description: sql.NullString{String: req.Description, Valid: true},
	}
	forum, err := server.store.UpdateForum(ctx, arg)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "Forum not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to update forum"})
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Forum updated successfully",
		Data: map[string]interface{}{
			"forum": forum,
		},
	})
}

func (server *Server) DeleteForum(ctx *gin.Context) {

}
