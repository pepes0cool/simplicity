package api

import (
	"database/sql"
	"encoding/json"
	"errors"
	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"net/http"
	"strconv"
	"strings"
)

func blankStringPtr(value string) *string {
	trimmed := strings.TrimSpace(value)
	if trimmed == "" {
		return nil
	}
	return &trimmed
}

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
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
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
	page := int64(1)
	if rawPage := ctx.Query("page"); rawPage != "" {
		parsedPage, err := strconv.ParseInt(rawPage, 10, 64)
		if err != nil || parsedPage <= 0 {
			writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("page"))
			return
		}
		page = parsedPage
	}
	pageSize := int64(20)
	if rawPageSize := ctx.Query("page_size"); rawPageSize != "" {
		parsedPageSize, err := strconv.ParseInt(rawPageSize, 10, 64)
		if err != nil || parsedPageSize <= 0 || parsedPageSize > 100 {
			writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("page_size"))
			return
		}
		pageSize = parsedPageSize
	}
	offset := (page - 1) * pageSize

	forums, err := server.store.ListForum(ctx, db.ListForumParams{Limit: pageSize, Offset: offset})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
		return
	}
	total, err := server.store.CountForums(ctx)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
		return
	}

	data := buildPaginatedData(forums, page, pageSize, total)
	data["forums"] = forums
	data["forum"] = forums
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Data: data})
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
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	_, err = server.store.GetForumById(ctx, req.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "FORUM_NOT_FOUND", "Forum was not found.")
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
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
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
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("id"))
		return
	}
	id, err := strconv.ParseInt(param, 10, 64)
	if err != nil {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("id"))
		return
	}
	_, err = server.store.GetForumById(ctx, int32(id))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "FORUM_NOT_FOUND", "Forum was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
		return
	}
	err = server.store.DeleteForum(ctx, int32(id))
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
		return
	}
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: "forum deleted successfully"})
}

type CreatePostRequest struct {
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
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("forum_id"))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	_, err = server.store.GetForumById(ctx, int32(forumID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "FORUM_NOT_FOUND", "Forum was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "POST_CREATE_FAILED", "Unable to create the post right now.", withRetryable(true))
		return
	}

	var req CreatePostRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	req.Title = strings.TrimSpace(req.Title)
	req.Content = strings.TrimSpace(req.Content)
	req.Images = sanitizeImageURLs(req.Images)
	if req.Title == "" {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("title"))
		return
	}
	if req.Content == "" {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("content"))
		return
	}
	_, err = server.store.GetUserById(ctx, payload.User.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_USER_NOT_FOUND", "Account was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "POST_CREATE_FAILED", "Unable to create the post right now.", withRetryable(true))
		return
	}

	duplicatePost, duplicateErr := server.store.GetRecentDuplicatePost(ctx, db.GetRecentDuplicatePostParams{
		ForumID:       int32(forumID),
		UserID:        payload.User.ID,
		Title:         req.Title,
		Content:       req.Content,
		WithinSeconds: 15,
	})
	if duplicateErr == nil {
		duplicateImages, listErr := server.store.ListImagesByTarget(ctx, db.ListImagesByTargetParams{
			TargetType: "POST",
			TargetID:   duplicatePost.ID,
		})
		if listErr != nil {
			writeCatalogError(ctx, http.StatusInternalServerError, "POST_CREATE_FAILED", "Unable to create the post right now.", withRetryable(true))
			return
		}
		ctx.JSON(http.StatusOK, ResponseAPI{
			Success: true,
			Message: "post created successfully",
			Data:    map[string]interface{}{"post": duplicatePost, "images": duplicateImages},
		})
		return
	}
	if !errors.Is(duplicateErr, sql.ErrNoRows) {
		writeCatalogError(ctx, http.StatusInternalServerError, "POST_CREATE_FAILED", "Unable to create the post right now.", withRetryable(true))
		return
	}

	result, err := server.store.CreatePostTx(ctx, db.CreatePostTxParams{
		ForumID: int32(forumID),
		UserID:  payload.User.ID,
		Title:   req.Title,
		Content: req.Content,
		Images:  req.Images,
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "POST_CREATE_FAILED", "Unable to create the post right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Message: "post created successfully", Data: map[string]interface{}{"post": result.Post, "images": result.Images}})
}

type CreateCommentRequest struct {
	Content string   `json:"content" binding:"required"`
	Images  []string `json:"images"`
}

type upsertReactionRequest struct {
	Reaction string `json:"reaction" binding:"required,oneof=LIKE DISLIKE"`
}

type communityPostListItem struct {
	ID                 int32    `json:"id"`
	ForumID            int32    `json:"forum_id"`
	UserID             int32    `json:"user_id"`
	Title              string   `json:"title"`
	Content            string   `json:"content"`
	LikeCount          int32    `json:"like_count"`
	DislikeCount       int32    `json:"dislike_count"`
	CommentCount       int32    `json:"comment_count"`
	CreatedAt          string   `json:"created_at,omitempty"`
	UpdatedAt          string   `json:"updated_at,omitempty"`
	AuthorName         string   `json:"author_name,omitempty"`
	IsOfficialAccount  bool     `json:"is_official_account"`
	OfficialLabel      *string  `json:"official_label,omitempty"`
	OfficialBadgeStyle *string  `json:"official_badge_style,omitempty"`
	UserReaction       *string  `json:"user_reaction"`
	Images             []string `json:"images"`
}

type communityCommentListItem struct {
	ID                 int32    `json:"id"`
	PostID             int32    `json:"post_id"`
	UserID             int32    `json:"user_id"`
	Content            string   `json:"content"`
	LikeCount          int32    `json:"like_count"`
	DislikeCount       int32    `json:"dislike_count"`
	CreatedAt          string   `json:"created_at,omitempty"`
	UpdatedAt          string   `json:"updated_at,omitempty"`
	AuthorName         string   `json:"author_name,omitempty"`
	IsOfficialAccount  bool     `json:"is_official_account"`
	OfficialLabel      *string  `json:"official_label,omitempty"`
	OfficialBadgeStyle *string  `json:"official_badge_style,omitempty"`
	UserReaction       *string  `json:"user_reaction"`
	Images             []string `json:"images"`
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
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("post_id"))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	post, err := server.store.GetPostById(ctx, int32(postID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "POST_NOT_FOUND", "Post was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "COMMENT_CREATE_FAILED", "Unable to create the comment right now.", withRetryable(true))
		return
	}
	var req CreateCommentRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	req.Content = strings.TrimSpace(req.Content)
	req.Images = sanitizeImageURLs(req.Images)
	if req.Content == "" {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("content"))
		return
	}
	_, err = server.store.GetUserById(ctx, payload.User.ID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusUnauthorized, "AUTH_USER_NOT_FOUND", "Account was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "COMMENT_CREATE_FAILED", "Unable to create the comment right now.", withRetryable(true))
		return
	}

	duplicateComment, duplicateErr := server.store.GetRecentDuplicateComment(ctx, db.GetRecentDuplicateCommentParams{
		PostID:        int32(postID),
		UserID:        payload.User.ID,
		Content:       req.Content,
		WithinSeconds: 15,
	})
	if duplicateErr == nil {
		duplicateImages, listErr := server.store.ListImagesByTarget(ctx, db.ListImagesByTargetParams{
			TargetType: "COMMENT",
			TargetID:   duplicateComment.ID,
		})
		if listErr != nil {
			writeCatalogError(ctx, http.StatusInternalServerError, "COMMENT_CREATE_FAILED", "Unable to create the comment right now.", withRetryable(true))
			return
		}
		ctx.JSON(http.StatusOK, ResponseAPI{
			Success: true,
			Message: "comment created successfully",
			Data:    map[string]interface{}{"comment": duplicateComment, "images": duplicateImages},
		})
		return
	}
	if !errors.Is(duplicateErr, sql.ErrNoRows) {
		writeCatalogError(ctx, http.StatusInternalServerError, "COMMENT_CREATE_FAILED", "Unable to create the comment right now.", withRetryable(true))
		return
	}

	result, err := server.store.CreateCommentTx(ctx, db.CreateCommentTxParams{
		PostID:  int32(postID),
		UserID:  payload.User.ID,
		Content: req.Content,
		Images:  req.Images,
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "COMMENT_CREATE_FAILED", "Unable to create the comment right now.", withRetryable(true))
		return
	}

	server.notifyPostCommentReceived(ctx, payload.User.ToDBUser(), post, result.Comment)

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
	if err != nil {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("forum_id"))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	page := int64(1)
	if rawPage := ctx.Query("page"); rawPage != "" {
		parsedPage, parseErr := strconv.ParseInt(rawPage, 10, 64)
		if parseErr != nil || parsedPage <= 0 {
			writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("page"))
			return
		}
		page = parsedPage
	}
	pageSize := int64(20)
	if rawPageSize := ctx.Query("page_size"); rawPageSize != "" {
		parsedPageSize, parseErr := strconv.ParseInt(rawPageSize, 10, 64)
		if parseErr != nil || parsedPageSize <= 0 || parsedPageSize > 100 {
			writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("page_size"))
			return
		}
		pageSize = parsedPageSize
	}
	_, err = server.store.GetForumById(ctx, int32(forumID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "FORUM_NOT_FOUND", "Forum was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
		return
	}
	offset := (page - 1) * pageSize

	arg := db.ListPostInForumParams{
		ForumID: int32(forumID),
		UserID:  payload.User.ID,
		Limit:   pageSize,
		Offset:  offset,
	}
	posts, err := server.store.ListPostInForum(ctx, arg)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
		return
	}
	total, err := server.store.CountPostsInForum(ctx, int32(forumID))
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "FORUM_LIST_FAILED", "Unable to load forums right now.", withRetryable(true))
		return
	}

	postItems := make([]communityPostListItem, 0, len(posts))
	for _, post := range posts {
		postItems = append(postItems, communityPostListItem{
			ID:                 post.ID,
			ForumID:            post.ForumID,
			UserID:             post.UserID,
			Title:              post.Title,
			Content:            strings.TrimSpace(post.Content.String),
			LikeCount:          post.LikeCount,
			DislikeCount:       post.DislikeCount,
			CommentCount:       post.CommentCount,
			CreatedAt:          formatNullTime(post.CreatedAt),
			UpdatedAt:          formatNullTime(post.UpdatedAt),
			AuthorName:         strings.TrimSpace(post.AuthorName),
			IsOfficialAccount:  post.IsOfficialAccount,
			OfficialLabel:      blankStringPtr(post.OfficialLabel),
			OfficialBadgeStyle: blankStringPtr(post.OfficialBadgeStyle),
			UserReaction:       normalizeUserReaction(post.UserReaction.String),
			Images:             parseImageURLs(post.Images),
		})
	}

	data := buildPaginatedData(postItems, page, pageSize, total)
	data["posts"] = postItems
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Data: data})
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
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("post_id"))
		return
	}
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}
	page, err := strconv.ParseInt(ctx.DefaultQuery("page", "1"), 10, 64)
	if err != nil || page <= 0 {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("page"))
		return
	}
	pageSize := int64(20)
	if rawPageSize := ctx.Query("page_size"); rawPageSize != "" {
		parsedPageSize, parseErr := strconv.ParseInt(rawPageSize, 10, 64)
		if parseErr != nil || parsedPageSize <= 0 || parsedPageSize > 100 {
			writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("page_size"))
			return
		}
		pageSize = parsedPageSize
	}

	_, err = server.store.GetPostById(ctx, int32(postId))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "POST_NOT_FOUND", "Post was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "COMMENT_CREATE_FAILED", "Unable to create the comment right now.", withRetryable(true))
		return
	}

	offset := (page - 1) * pageSize
	arg := db.ListCommentByPostParams{
		PostID: int32(postId),
		UserID: payload.User.ID,
		Limit:  pageSize,
		Offset: offset,
	}
	comments, err := server.store.ListCommentByPost(ctx, arg)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "COMMENT_CREATE_FAILED", "Unable to create the comment right now.", withRetryable(true))
		return
	}
	total, err := server.store.CountCommentsByPost(ctx, int32(postId))
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "COMMENT_CREATE_FAILED", "Unable to create the comment right now.", withRetryable(true))
		return
	}

	commentItems := make([]communityCommentListItem, 0, len(comments))
	for _, comment := range comments {
		commentItems = append(commentItems, communityCommentListItem{
			ID:                 comment.ID,
			PostID:             comment.PostID,
			UserID:             comment.UserID,
			Content:            strings.TrimSpace(comment.Content),
			LikeCount:          comment.LikeCount,
			DislikeCount:       comment.DislikeCount,
			CreatedAt:          formatNullTime(comment.CreatedAt),
			UpdatedAt:          formatNullTime(comment.UpdatedAt),
			AuthorName:         strings.TrimSpace(comment.AuthorName),
			IsOfficialAccount:  comment.IsOfficialAccount,
			OfficialLabel:      blankStringPtr(comment.OfficialLabel),
			OfficialBadgeStyle: blankStringPtr(comment.OfficialBadgeStyle),
			UserReaction:       normalizeUserReaction(comment.UserReaction.String),
			Images:             parseImageURLs(comment.Images),
		})
	}

	data := buildPaginatedData(commentItems, page, pageSize, total)
	data["comments"] = commentItems
	ctx.JSON(http.StatusOK, ResponseAPI{Success: true, Data: data})
}

// ReactPost sets or updates current user reaction on a post.
// @Summary React to a post
// @Description Add or update the current user's reaction on a forum post
// @Tags Forums
// @Accept json
// @Produce json
// @Param post_id path int true "Post ID"
// @Param request body upsertReactionRequest true "Reaction payload"
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} documentModel.ErrorBadRequest
// @Failure 404 {object} documentModel.ErrorNotFound
// @Failure 500 {object} documentModel.ErrorServer
// @Router /api/post/{post_id}/reaction [put]
func (server *Server) ReactPost(ctx *gin.Context) {
	postID, err := strconv.ParseInt(ctx.Param("post_id"), 10, 32)
	if err != nil {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("post_id"))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var req upsertReactionRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	post, err := server.store.GetPostById(ctx, int32(postID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "POST_NOT_FOUND", "Post was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	_, err = server.store.UpsertPostReaction(ctx, db.UpsertPostReactionParams{
		UserID:   payload.User.ID,
		TargetID: int32(postID),
		Reaction: db.ReactionType(req.Reaction),
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	server.notifyPostReactionReceived(ctx, payload.User.ToDBUser(), post, db.ReactionType(req.Reaction))

	summary, err := server.store.GetPostReactionSummary(ctx, db.GetPostReactionSummaryParams{
		ID:     int32(postID),
		UserID: payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "POST_NOT_FOUND", "Post was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Reaction updated successfully.",
		Data: buildReactionData(
			summary.TargetType,
			summary.TargetID,
			summary.UserReaction.String,
			summary.LikeCount,
			summary.DislikeCount,
		),
	})
}

// UnreactPost removes current user reaction from a post.
// @Summary Remove reaction from a post
// @Description Remove the current user's reaction on a forum post
// @Tags Forums
// @Accept json
// @Produce json
// @Param post_id path int true "Post ID"
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} documentModel.ErrorBadRequest
// @Failure 404 {object} documentModel.ErrorNotFound
// @Failure 500 {object} documentModel.ErrorServer
// @Router /api/post/{post_id}/reaction [delete]
func (server *Server) UnreactPost(ctx *gin.Context) {
	postID, err := strconv.ParseInt(ctx.Param("post_id"), 10, 32)
	if err != nil {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("post_id"))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	_, err = server.store.GetPostById(ctx, int32(postID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "POST_NOT_FOUND", "Post was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	err = server.store.DeletePostReaction(ctx, db.DeletePostReactionParams{
		UserID:   payload.User.ID,
		TargetID: int32(postID),
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	summary, err := server.store.GetPostReactionSummary(ctx, db.GetPostReactionSummaryParams{
		ID:     int32(postID),
		UserID: payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "POST_NOT_FOUND", "Post was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Reaction removed successfully.",
		Data: buildReactionData(
			summary.TargetType,
			summary.TargetID,
			summary.UserReaction.String,
			summary.LikeCount,
			summary.DislikeCount,
		),
	})
}

// ReactComment sets or updates current user reaction on a comment.
// @Summary React to a comment
// @Description Add or update the current user's reaction on a forum comment
// @Tags Forums
// @Accept json
// @Produce json
// @Param comment_id path int true "Comment ID"
// @Param request body upsertReactionRequest true "Reaction payload"
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} documentModel.ErrorBadRequest
// @Failure 404 {object} documentModel.ErrorNotFound
// @Failure 500 {object} documentModel.ErrorServer
// @Router /api/comment/{comment_id}/reaction [put]
func (server *Server) ReactComment(ctx *gin.Context) {
	commentID, err := strconv.ParseInt(ctx.Param("comment_id"), 10, 32)
	if err != nil {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("comment_id"))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var req upsertReactionRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	comment, err := server.store.GetCommentById(ctx, int32(commentID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "COMMENT_NOT_FOUND", "Comment was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	_, err = server.store.UpsertCommentReaction(ctx, db.UpsertCommentReactionParams{
		UserID:   payload.User.ID,
		TargetID: int32(commentID),
		Reaction: db.ReactionType(req.Reaction),
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	server.notifyCommentReactionReceived(ctx, payload.User.ToDBUser(), comment, db.ReactionType(req.Reaction))

	summary, err := server.store.GetCommentReactionSummary(ctx, db.GetCommentReactionSummaryParams{
		ID:     int32(commentID),
		UserID: payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "COMMENT_NOT_FOUND", "Comment was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Reaction updated successfully.",
		Data: buildReactionData(
			summary.TargetType,
			summary.TargetID,
			summary.UserReaction.String,
			summary.LikeCount,
			summary.DislikeCount,
		),
	})
}

// UnreactComment removes current user reaction from a comment.
// @Summary Remove reaction from a comment
// @Description Remove the current user's reaction on a forum comment
// @Tags Forums
// @Accept json
// @Produce json
// @Param comment_id path int true "Comment ID"
// @Success 200 {object} ResponseAPI
// @Failure 400 {object} documentModel.ErrorBadRequest
// @Failure 404 {object} documentModel.ErrorNotFound
// @Failure 500 {object} documentModel.ErrorServer
// @Router /api/comment/{comment_id}/reaction [delete]
func (server *Server) UnreactComment(ctx *gin.Context) {
	commentID, err := strconv.ParseInt(ctx.Param("comment_id"), 10, 32)
	if err != nil {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("comment_id"))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	_, err = server.store.GetCommentById(ctx, int32(commentID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "COMMENT_NOT_FOUND", "Comment was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	err = server.store.DeleteCommentReaction(ctx, db.DeleteCommentReactionParams{
		UserID:   payload.User.ID,
		TargetID: int32(commentID),
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	summary, err := server.store.GetCommentReactionSummary(ctx, db.GetCommentReactionSummaryParams{
		ID:     int32(commentID),
		UserID: payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "COMMENT_NOT_FOUND", "Comment was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Reaction removed successfully.",
		Data: buildReactionData(
			summary.TargetType,
			summary.TargetID,
			summary.UserReaction.String,
			summary.LikeCount,
			summary.DislikeCount,
		),
	})
}

func buildReactionData(targetType string, targetID int32, userReaction string, likeCount, dislikeCount int32) map[string]interface{} {
	reaction := normalizeUserReaction(userReaction)
	var userReactionValue interface{}
	if reaction != nil {
		userReactionValue = *reaction
	}

	return map[string]interface{}{
		"target_type":   targetType,
		"target_id":     targetID,
		"user_reaction": userReactionValue,
		"like_count":    likeCount,
		"dislike_count": dislikeCount,
	}
}

func normalizeUserReaction(raw string) *string {
	normalized := strings.ToUpper(strings.TrimSpace(raw))
	switch normalized {
	case "LIKE", "DISLIKE":
		return &normalized
	default:
		return nil
	}
}

func parseImageURLs(raw json.RawMessage) []string {
	if len(raw) == 0 {
		return []string{}
	}

	var stringItems []string
	if err := json.Unmarshal(raw, &stringItems); err == nil {
		images := make([]string, 0, len(stringItems))
		for _, item := range stringItems {
			if candidate := strings.TrimSpace(item); candidate != "" {
				images = append(images, candidate)
			}
		}
		return images
	}

	var objectItems []map[string]interface{}
	if err := json.Unmarshal(raw, &objectItems); err != nil {
		return []string{}
	}

	images := make([]string, 0, len(objectItems))
	for _, item := range objectItems {
		for _, key := range []string{"image_url", "url"} {
			value, ok := item[key]
			if !ok || value == nil {
				continue
			}
			text, ok := value.(string)
			if !ok {
				continue
			}
			candidate := strings.TrimSpace(text)
			if candidate != "" {
				images = append(images, candidate)
			}
			break
		}
	}
	return images
}

func sanitizeImageURLs(input []string) []string {
	if len(input) == 0 {
		return []string{}
	}
	seen := make(map[string]struct{}, len(input))
	output := make([]string, 0, len(input))
	for _, raw := range input {
		candidate := strings.TrimSpace(raw)
		if candidate == "" {
			continue
		}
		if _, exists := seen[candidate]; exists {
			continue
		}
		seen[candidate] = struct{}{}
		output = append(output, candidate)
	}
	return output
}
