package api

import (
	"database/sql"
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"net/http"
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

func (server *Server) ListForums(ctx *gin.Context) {}
