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
	_, err = server.store.GetForumById(ctx, req.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "Forum not found"})
			return
		}
	}
	arg := db.UpdateForumParams{
		ID:          req.ID,
		Name:        req.Name,
		Description: sql.NullString{String: req.Description, Valid: true},
	}
	forum, err := server.store.UpdateForum(ctx, arg)
	if err != nil {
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

// DeleteForum Delete forum
// @Summary Delete a forum base on its id
// @Description Admin can Delete forum base on its id
// @Tags Forums
// @Accept json
// @Produce json
// @Param id path int true "Forum id"
// @Success 200 {object}  documentModel.DeleteForumResponse "Forum"
// @Failure 400 {object}  documentModel.ErrorBadRequest      "Bad Request - validation error"
// @Failure 404 {object}  documentModel.ErrorNotFound        "Not Found - forum not found"
// @Failure 500 {object}  documentModel.ErrorServer      "Server error"
// @Router       /api/forum/:id [delete]
func (server *Server) DeleteForum(ctx *gin.Context) {
	param := ctx.Param("id")
	if param == "" {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "id is required"})
		return
	}
	id, err := strconv.ParseInt(param, 10, 64)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "id is not a number"})
		return
	}
	_, err = server.store.GetForumById(ctx, int32(id))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "forum not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get forum"})
		return
	}
	err = server.store.DeleteForum(ctx, int32(id))
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to delete forum"})
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: "forum deleted successfully"})
}

type CreatePostRequest struct {
	UserID  int32    `json:"user_id" binding:"required"`
	Title   string   `json:"title" binding:"required"`
	Content string   `json:"content" binding:"required"`
	Images  []string `json:"images"`
}

// CreatePost creates a new post in a forum
// @Summary      Create a post
// @Description  Create a new post in a specific forum with optional images
// @Tags         Forums
// @Accept       json
// @Produce      json
// @Param        forum_id  path      int  true  "Forum ID"
// @Param        request   body      CreatePostRequest  true  "Post data"
// @Success      200  {object}  documentModel.ForumPostResponse "The result"
// @Failure      400  {object}  documentModel.ErrorBadRequest  "Bad Request"
// @Failure      404  {object}  documentModel.ErrorNotFound  "Forum or user not found"
// @Failure      500  {object}  documentModel.ErrorServer  "Internal server error"
// @Router       /api/forums/{forum_id}/posts [post]
func (server *Server) CreatePost(ctx *gin.Context) {
	forumID, err := strconv.ParseInt(ctx.Param("forum_id"), 10, 32)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid forum id"})
		return
	}
	_, err = server.store.GetForumById(ctx, int32(forumID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "forum not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get forum"})
		return
	}

	var req CreatePostRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}
	_, err = server.store.GetUserById(ctx, req.UserID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "user not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get user"})
		return
	}

	result, err := server.store.CreatePostTx(ctx, db.CreatePostTxParams{
		ForumID: int32(forumID),
		UserID:  req.UserID,
		Title:   req.Title,
		Content: req.Content,
		Images:  req.Images,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: "post created successfully", Data: map[string]interface{}{"post": result.Post, "images": result.Images}})
}

type CreateCommentRequest struct {
	UserID  int32    `json:"user_id" binding:"required"`
	Content string   `json:"content" binding:"required"`
	Images  []string `json:"images"`
}

// CreateComment creates a new Comment in a post
// @Summary      Create a Comment
// @Description  Create a new Comment in a specific post with optional images
// @Tags         Forums
// @Accept       json
// @Produce      json
// @Param        forum_id  path      int  true  "Post ID"
// @Param        request   body      CreateCommentRequest  true  "Post data"
// @Success      200  {object}  documentModel.ForumCommentResponse "The result"
// @Failure      400  {object}  documentModel.ErrorBadRequest  "Bad Request"
// @Failure      404  {object}  documentModel.ErrorNotFound  "Forum or user not found"
// @Failure      500  {object}  documentModel.ErrorServer  "Internal server error"
// @Router       /api/posts/{post_id}/comments [post]
func (server *Server) CreateComment(ctx *gin.Context) {
	postID, err := strconv.ParseInt(ctx.Param("post_id"), 10, 32)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid post id"})
		return
	}
	_, err = server.store.GetPostById(ctx, int32(postID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "post not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get post"})
		return
	}
	var req CreateCommentRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": err.Error()})
		return
	}
	_, err = server.store.GetUserById(ctx, req.UserID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "user not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get user"})
		return
	}

	result, err := server.store.CreateCommentTx(ctx, db.CreateCommentTxParams{
		PostID:  int32(postID),
		UserID:  req.UserID,
		Content: req.Content,
		Images:  req.Images,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: "comment created successfully", Data: map[string]interface{}{"comment": result.Comment, "images": result.Images}})
}

// GetPostByForum Get posts in a forum
// @Summary      Get all posts in forum
// @Description  Get all posts in forum by forum id
// @Tags         Forums
// @Accept       json
// @Produce      json
// @Param        forum_id  path      int  true  "Forum ID"
// @Param        page     query  int  false "Page number (default: 1)"
// @Success      200  {object}  documentModel.ListPostForumResponse "The result"
// @Failure      400  {object}  documentModel.ErrorBadRequest  "Bad Request"
// @Failure      404  {object}  documentModel.ErrorNotFound  "Forum or user not found"
// @Failure      500  {object}  documentModel.ErrorServer  "Internal server error"
// @Router       /api/forum/{forum_id}/posts [get]
func (server *Server) GetPostByForum(ctx *gin.Context) {
	forumID, err := strconv.ParseInt(ctx.Param("forum_id"), 10, 32)
	page, err := strconv.ParseInt(ctx.Query("page"), 10, 64)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid forum id"})
		return
	}
	_, err = server.store.GetForumById(ctx, int32(forumID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "forum not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get forum"})
		return
	}
	offset := (page - 1) * 20

	arg := db.ListPostInForumParams{
		ForumID: int32(forumID),
		Limit:   20,
		Offset:  offset,
	}
	posts, err := server.store.ListPostInForum(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get post"})
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Data: map[string]interface{}{"posts": posts}})
}

// GetCommentByPost Get comments in a post
// @Summary      Get comments in post
// @Description  Get comment in posts
// @Tags         Forums
// @Accept       json
// @Produce      json
// @Param        post_id  path   int  true  "Post ID"
// @Param        page     query  int  false "Page number (default: 1)"
// @Success      200  {object}  documentModel.ListPostForumResponse "The result"
// @Failure      400  {object}  documentModel.ErrorBadRequest  "Bad Request"
// @Failure      404  {object}  documentModel.ErrorNotFound  "Forum or user not found"
// @Failure      500  {object}  documentModel.ErrorServer  "Internal server error"
// @Router       /api/post/{post_id}/comments [get]
func (server *Server) GetCommentByPost(ctx *gin.Context) {
	postId, err := strconv.ParseInt(ctx.Param("post_id"), 10, 32)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "invalid post id"})
		return
	}
	page, err := strconv.ParseInt(ctx.DefaultQuery("page", "1"), 10, 64)
	if err != nil {
		ctx.JSON(http.StatusBadRequest, gin.H{"error": "Cant get page"})
		return
	}

	_, err = server.store.GetPostById(ctx, int32(postId))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			ctx.JSON(http.StatusNotFound, gin.H{"error": "post not found"})
			return
		}
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get post"})
		return
	}

	offset := (page - 1) * 20
	arg := db.ListCommentByPostParams{
		PostID: int32(postId),
		Limit:  20,
		Offset: offset,
	}
	comments, err := server.store.ListCommentByPost(ctx, arg)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get comment"})
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Data: map[string]interface{}{"comments": comments}})
}
