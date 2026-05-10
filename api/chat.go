package api

import (
	"database/sql"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type createDirectConversationRequest struct {
	TargetUserID int32 `json:"target_user_id" binding:"required,min=1"`
}

type directConversationURI struct {
	ID int32 `uri:"id" binding:"required,min=1"`
}

type createDirectMessageRequest struct {
	Content string `json:"content" binding:"required"`
}

type directConversationLastMessageResponse struct {
	ID           int64  `json:"id"`
	SenderUserID int32  `json:"sender_user_id"`
	Content      string `json:"content"`
	CreatedAt    string `json:"created_at"`
}

type directConversationResponse struct {
	ConversationID    int32                                  `json:"conversation_id"`
	ConnectedUserID   int32                                  `json:"connected_user_id"`
	FirstName         string                                 `json:"first_name"`
	LastName          string                                 `json:"last_name"`
	ProfilePictureURL *string                                `json:"profile_picture_url"`
	Role              string                                 `json:"role"`
	CreatedAt         string                                 `json:"created_at"`
	UpdatedAt         string                                 `json:"updated_at"`
	LastMessageAt     *string                                `json:"last_message_at"`
	LastMessage       *directConversationLastMessageResponse `json:"last_message,omitempty"`
	UnreadCount       int64                                  `json:"unread_count"`
	IsLastMessageMine bool                                   `json:"is_last_message_mine"`
	LastReadMessageID *int64                                 `json:"last_read_message_id"`
	LastReadAt        *string                                `json:"last_read_at"`
}

type directMessageResponse struct {
	ID             int64  `json:"id"`
	ConversationID int32  `json:"conversation_id"`
	SenderUserID   int32  `json:"sender_user_id"`
	Content        string `json:"content"`
	CreatedAt      string `json:"created_at"`
	UpdatedAt      string `json:"updated_at"`
}

type directConversationReadResponse struct {
	ConversationID    int32   `json:"conversation_id"`
	LastReadMessageID *int64  `json:"last_read_message_id"`
	LastReadAt        *string `json:"last_read_at"`
	UnreadCount       int64   `json:"unread_count"`
}

func nullTimeStringPtr(value sql.NullTime) *string {
	if !value.Valid {
		return nil
	}
	formatted := formatUTCTimestamp(value.Time)
	return &formatted
}

func int64Ptr(value sql.NullInt64) *int64 {
	if !value.Valid {
		return nil
	}
	v := value.Int64
	return &v
}

func buildLastMessageResponse(
	id int64,
	senderUserID int32,
	content string,
	createdAt time.Time,
) *directConversationLastMessageResponse {
	if id <= 0 {
		return nil
	}

	return &directConversationLastMessageResponse{
		ID:           id,
		SenderUserID: senderUserID,
		Content:      content,
		CreatedAt:    formatUTCTimestamp(createdAt),
	}
}

func mapDirectConversationRow(
	currentUserID int32,
	conversationID int32,
	connectedUserID int32,
	firstName string,
	lastName string,
	profilePictureURL sql.NullString,
	role db.UserRole,
	createdAt time.Time,
	updatedAt time.Time,
	lastMessageAt sql.NullTime,
	lastReadMessageID sql.NullInt64,
	lastReadAt sql.NullTime,
	lastMessageID int64,
	lastMessageSenderUserID int32,
	lastMessageContent string,
	lastMessageCreatedAt time.Time,
	unreadCount int64,
) directConversationResponse {
	return directConversationResponse{
		ConversationID:    conversationID,
		ConnectedUserID:   connectedUserID,
		FirstName:         firstName,
		LastName:          lastName,
		ProfilePictureURL: nullStringPtr(profilePictureURL),
		Role:              string(role),
		CreatedAt:         formatUTCTimestamp(createdAt),
		UpdatedAt:         formatUTCTimestamp(updatedAt),
		LastMessageAt:     nullTimeStringPtr(lastMessageAt),
		LastMessage: buildLastMessageResponse(
			lastMessageID,
			lastMessageSenderUserID,
			lastMessageContent,
			lastMessageCreatedAt,
		),
		UnreadCount:       unreadCount,
		IsLastMessageMine: lastMessageID > 0 && lastMessageSenderUserID == currentUserID,
		LastReadMessageID: int64Ptr(lastReadMessageID),
		LastReadAt:        nullTimeStringPtr(lastReadAt),
	}
}

func mapListDirectConversationResponse(currentUserID int32, row db.ListDirectConversationsForUserRow) directConversationResponse {
	return mapDirectConversationRow(
		currentUserID,
		row.ConversationID,
		row.ConnectedUserID,
		row.FirstName,
		row.LastName,
		row.ProfilePictureUrl,
		row.Role,
		row.CreatedAt,
		row.UpdatedAt,
		row.LastMessageAt,
		row.LastReadMessageID,
		row.LastReadAt,
		row.LastMessageID,
		row.LastMessageSenderUserID,
		row.LastMessageContent,
		row.LastMessageCreatedAt,
		row.UnreadCount,
	)
}

func mapDirectConversationDetailResponse(currentUserID int32, row db.GetDirectConversationByIDForUserRow) directConversationResponse {
	return mapDirectConversationRow(
		currentUserID,
		row.ConversationID,
		row.ConnectedUserID,
		row.FirstName,
		row.LastName,
		row.ProfilePictureUrl,
		row.Role,
		row.CreatedAt,
		row.UpdatedAt,
		row.LastMessageAt,
		row.LastReadMessageID,
		row.LastReadAt,
		row.LastMessageID,
		row.LastMessageSenderUserID,
		row.LastMessageContent,
		row.LastMessageCreatedAt,
		row.UnreadCount,
	)
}

func mapDirectMessageResponse(message db.DirectMessage) directMessageResponse {
	return directMessageResponse{
		ID:             message.ID,
		ConversationID: message.ConversationID,
		SenderUserID:   message.SenderUserID,
		Content:        message.Content,
		CreatedAt:      formatUTCTimestamp(message.CreatedAt),
		UpdatedAt:      formatUTCTimestamp(message.UpdatedAt),
	}
}

func mapListDirectMessageResponse(message db.ListDirectMessagesForConversationForUserRow) directMessageResponse {
	return directMessageResponse{
		ID:             message.ID,
		ConversationID: message.ConversationID,
		SenderUserID:   message.SenderUserID,
		Content:        message.Content,
		CreatedAt:      formatUTCTimestamp(message.CreatedAt),
		UpdatedAt:      formatUTCTimestamp(message.UpdatedAt),
	}
}

func writeConversationNotFound(ctx *gin.Context) {
	writeCatalogError(ctx, http.StatusNotFound, "CHAT_CONVERSATION_NOT_FOUND", "Conversation was not found.")
}

func (server *Server) ListDirectConversations(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	rows, err := server.store.ListDirectConversationsForUser(ctx, payload.User.ID)
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	items := make([]directConversationResponse, 0, len(rows))
	for _, row := range rows {
		items = append(items, mapListDirectConversationResponse(payload.User.ID, row))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"items":         items,
			"conversations": items,
		},
	})
}

func (server *Server) CreateDirectConversation(ctx *gin.Context) {
	var req createDirectConversationRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	if payload.User.ID == req.TargetUserID {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "You cannot start a chat with yourself.", withField("target_user_id"))
		return
	}

	if _, err := server.store.GetUserById(ctx, req.TargetUserID); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "RESOURCE_NOT_FOUND", "User was not found.")
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	isActive, err := server.store.HasActiveConnectionBetweenUsers(ctx, db.HasActiveConnectionBetweenUsersParams{
		User1: payload.User.ID,
		User2: req.TargetUserID,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}
	if !isActive {
		writeCatalogError(ctx, http.StatusForbidden, "CHAT_TARGET_NOT_CONNECTED", "You can only chat with active connections.")
		return
	}

	var conversation db.DirectConversation
	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		var txErr error
		conversation, txErr = q.UpsertDirectConversation(ctx, db.UpsertDirectConversationParams{
			User1: payload.User.ID,
			User2: req.TargetUserID,
		})
		if txErr != nil {
			return txErr
		}
		if txErr = q.UpsertDirectConversationParticipant(ctx, db.UpsertDirectConversationParticipantParams{
			ConversationID: conversation.ID,
			UserID:         payload.User.ID,
		}); txErr != nil {
			return txErr
		}
		return q.UpsertDirectConversationParticipant(ctx, db.UpsertDirectConversationParticipantParams{
			ConversationID: conversation.ID,
			UserID:         req.TargetUserID,
		})
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	detail, err := server.store.GetDirectConversationByIDForUser(ctx, db.GetDirectConversationByIDForUserParams{
		ConversationID: conversation.ID,
		UserID:         payload.User.ID,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"conversation": mapDirectConversationDetailResponse(payload.User.ID, detail),
		},
	})
}

func (server *Server) GetDirectConversationMessages(ctx *gin.Context) {
	var uri directConversationURI
	if err := ctx.ShouldBindUri(&uri); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	page, pageSize, ok := parsePageAndSize(ctx, 1, 20, 100)
	if !ok {
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	conversation, err := server.store.GetDirectConversationByIDForUser(ctx, db.GetDirectConversationByIDForUserParams{
		ConversationID: uri.ID,
		UserID:         payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeConversationNotFound(ctx)
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	total, err := server.store.CountDirectMessagesForConversationForUser(ctx, db.CountDirectMessagesForConversationForUserParams{
		ConversationID: uri.ID,
		UserID:         payload.User.ID,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	rows, err := server.store.ListDirectMessagesForConversationForUser(ctx, db.ListDirectMessagesForConversationForUserParams{
		ConversationID: uri.ID,
		UserID:         payload.User.ID,
		LimitCount:     pageSize,
		OffsetCount:    (page - 1) * pageSize,
	})
	if err != nil {
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	items := make([]directMessageResponse, 0, len(rows))
	for _, row := range rows {
		items = append(items, mapListDirectMessageResponse(row))
	}

	data := buildPaginatedData(items, page, pageSize, total)
	data["messages"] = items
	data["conversation"] = mapDirectConversationDetailResponse(payload.User.ID, conversation)

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data:    data,
	})
}

func (server *Server) CreateDirectMessage(ctx *gin.Context) {
	var uri directConversationURI
	if err := ctx.ShouldBindUri(&uri); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	var req createDirectMessageRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	content := strings.TrimSpace(req.Content)
	if content == "" {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("content"))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	var message db.DirectMessage
	err = server.store.ExecTx(ctx, func(q db.Querier) error {
		var txErr error
		message, txErr = q.CreateDirectMessage(ctx, db.CreateDirectMessageParams{
			ConversationID: uri.ID,
			SenderUserID:   payload.User.ID,
			Content:        content,
		})
		if txErr != nil {
			return txErr
		}
		return q.TouchDirectConversationAfterMessage(ctx, db.TouchDirectConversationAfterMessageParams{
			ConversationID: uri.ID,
			LastMessageAt:  sql.NullTime{Time: message.CreatedAt, Valid: true},
		})
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeConversationNotFound(ctx)
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	conversation, detailErr := server.store.GetDirectConversationByIDForUser(ctx, db.GetDirectConversationByIDForUserParams{
		ConversationID: uri.ID,
		UserID:         payload.User.ID,
	})
	if detailErr == nil {
		server.notifyDirectMessageReceived(
			ctx,
			payload.User.ToDBUser(),
			conversation.ConnectedUserID,
			conversation.ConversationID,
			message.Content,
		)
	}

	ctx.JSON(http.StatusCreated, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"message": mapDirectMessageResponse(message),
		},
	})
}

func (server *Server) MarkDirectConversationRead(ctx *gin.Context) {
	var uri directConversationURI
	if err := ctx.ShouldBindUri(&uri); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	payload, err := server.GetPayload(ctx)
	if err != nil {
		ctx.JSON(http.StatusUnauthorized, errorResponse(err))
		return
	}

	read, err := server.store.MarkDirectConversationRead(ctx, db.MarkDirectConversationReadParams{
		ConversationID: uri.ID,
		UserID:         payload.User.ID,
	})
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeConversationNotFound(ctx)
			return
		}
		ctx.JSON(http.StatusInternalServerError, errorResponse(err))
		return
	}

	readState := directConversationReadResponse{
		ConversationID:    read.ConversationID,
		LastReadMessageID: int64Ptr(read.LastReadMessageID),
		LastReadAt:        nullTimeStringPtr(read.LastReadAt),
		UnreadCount:       0,
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"read_state": readState,
		},
	})
}
