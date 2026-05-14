package api

import (
	"context"
	"database/sql"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	db "github.com/pepes0cool/simplicity/db/sqlc"
)

type CreateNotificationParams struct {
	UserID      int32
	Type        string
	Title       string
	Body        string
	Priority    string
	ActorUserID *int32
	EntityType  *string
	EntityID    *int32
	DeepLink    *string
	ImageURL    *string
}

type notificationActor struct {
	ID   int32  `json:"id"`
	Name string `json:"name"`
}

type notificationEntity struct {
	Type string `json:"type"`
	ID   int32  `json:"id"`
}

type notificationItemResponse struct {
	ID        int32               `json:"id"`
	Type      string              `json:"type"`
	Title     string              `json:"title"`
	Body      string              `json:"body"`
	Priority  string              `json:"priority"`
	IsRead    bool                `json:"is_read"`
	CreatedAt time.Time           `json:"created_at"`
	ReadAt    *time.Time          `json:"read_at,omitempty"`
	Actor     *notificationActor  `json:"actor,omitempty"`
	Entity    *notificationEntity `json:"entity,omitempty"`
	DeepLink  *string             `json:"deep_link,omitempty"`
	ImageURL  *string             `json:"image_url,omitempty"`
}

type registerPushTokenRequest struct {
	Platform   string `json:"platform" binding:"required"`
	PushToken  string `json:"push_token" binding:"required"`
	DeviceID   string `json:"device_id"`
	AppVersion string `json:"app_version"`
}

type deletePushTokenRequest struct {
	PushToken string `json:"push_token" binding:"required"`
}

type listNotificationsRequest struct {
	Page       int64 `form:"page" binding:"omitempty,min=1"`
	PageSize   int64 `form:"page_size" binding:"omitempty,min=1,max=100"`
	UnreadOnly bool  `form:"unread_only"`
}

type markNotificationsReadRequest struct {
	NotificationIDs []int32 `json:"notification_ids" binding:"required"`
}

func (server *Server) CreateNotification(ctx context.Context, params CreateNotificationParams) (db.Notification, error) {
	notification, err := server.store.CreateNotification(ctx, db.CreateNotificationParams{
		UserID:      params.UserID,
		Type:        params.Type,
		Title:       params.Title,
		Body:        params.Body,
		Priority:    params.Priority,
		ActorUserID: nullableInt32(params.ActorUserID),
		EntityType:  nullableString(params.EntityType),
		EntityID:    nullableInt32(params.EntityID),
		DeepLink:    nullableString(params.DeepLink),
		ImageUrl:    nullableString(params.ImageURL),
	})
	if err != nil {
		return db.Notification{}, err
	}

	server.dispatchPushNotificationBestEffort(notification)
	return notification, nil
}

func (server *Server) RegisterPushToken(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var req registerPushTokenRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	if !isSupportedPushPlatform(req.Platform) {
		writeCatalogError(ctx, http.StatusBadRequest, "NOTIFICATION_DEVICE_TOKEN_INVALID", "Push token is invalid.", withField("platform"))
		return
	}
	if strings.TrimSpace(req.PushToken) == "" {
		writeCatalogError(ctx, http.StatusBadRequest, "NOTIFICATION_DEVICE_TOKEN_INVALID", "Push token is invalid.", withField("push_token"))
		return
	}

	_, err = server.store.RegisterDevicePushToken(ctx, db.RegisterDevicePushTokenParams{
		UserID:     payload.User.ID,
		Platform:   strings.ToLower(strings.TrimSpace(req.Platform)),
		PushToken:  strings.TrimSpace(req.PushToken),
		DeviceID:   nullableStringFromValue(req.DeviceID),
		AppVersion: nullableStringFromValue(req.AppVersion),
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_DEVICE_TOKEN_REGISTER_FAILED", "Unable to register this device for notifications right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Push token registered.",
	})
}

func (server *Server) DeletePushToken(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var req deletePushTokenRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	if strings.TrimSpace(req.PushToken) == "" {
		writeCatalogError(ctx, http.StatusBadRequest, "NOTIFICATION_DEVICE_TOKEN_INVALID", "Push token is invalid.", withField("push_token"))
		return
	}

	if _, err := server.store.DeactivateDevicePushToken(ctx, db.DeactivateDevicePushTokenParams{
		UserID:    payload.User.ID,
		PushToken: strings.TrimSpace(req.PushToken),
	}); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Something went wrong on our side. Please try again later.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Push token deactivated.",
	})
}

func (server *Server) ListNotifications(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var req listNotificationsRequest
	if err := ctx.ShouldBindQuery(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	if req.Page == 0 {
		req.Page = 1
	}
	if req.PageSize == 0 {
		req.PageSize = 20
	}

	items, err := server.store.ListNotifications(ctx, db.ListNotificationsParams{
		UserID:      payload.User.ID,
		UnreadOnly:  req.UnreadOnly,
		LimitCount:  req.PageSize,
		OffsetCount: (req.Page - 1) * req.PageSize,
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_LIST_FAILED", "Unable to load notifications right now.", withRetryable(true))
		return
	}

	total, err := server.store.CountNotifications(ctx, db.CountNotificationsParams{
		UserID:     payload.User.ID,
		UnreadOnly: req.UnreadOnly,
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_LIST_FAILED", "Unable to load notifications right now.", withRetryable(true))
		return
	}

	unreadCount, err := server.store.CountUnreadNotifications(ctx, payload.User.ID)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_LIST_FAILED", "Unable to load notifications right now.", withRetryable(true))
		return
	}

	respItems := make([]notificationItemResponse, 0, len(items))
	for _, item := range items {
		respItems = append(respItems, notificationItemResponseFromListRow(item))
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"items":        respItems,
			"page":         req.Page,
			"page_size":    req.PageSize,
			"total":        total,
			"unread_count": unreadCount,
		},
	})
}

func (server *Server) GetUnreadNotificationCount(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	unreadCount, err := server.store.CountUnreadNotifications(ctx, payload.User.ID)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_LIST_FAILED", "Unable to load notifications right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Data: map[string]interface{}{
			"unread_count": unreadCount,
		},
	})
}

func (server *Server) MarkNotificationRead(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	notificationID, err := strconv.ParseInt(ctx.Param("id"), 10, 32)
	if err != nil {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("id"))
		return
	}

	detail, err := server.store.GetNotificationDetailByID(ctx, int32(notificationID))
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			writeCatalogError(ctx, http.StatusNotFound, "NOTIFICATION_NOT_FOUND", "Notification was not found.")
			return
		}
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_MARK_READ_FAILED", "Unable to update notification status right now.", withRetryable(true))
		return
	}
	if detail.UserID != payload.User.ID {
		writeCatalogError(ctx, http.StatusForbidden, "NOTIFICATION_ACCESS_FORBIDDEN", "You do not have permission to access this notification.")
		return
	}

	if _, err := server.store.MarkNotificationRead(ctx, db.MarkNotificationReadParams{
		ID:     int32(notificationID),
		UserID: payload.User.ID,
	}); err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_MARK_READ_FAILED", "Unable to update notification status right now.", withRetryable(true))
		return
	}

	updatedDetail, err := server.store.GetNotificationDetailByID(ctx, int32(notificationID))
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_MARK_READ_FAILED", "Unable to update notification status right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Notification marked as read.",
		Data: map[string]interface{}{
			"notification": notificationItemResponseFromDetailRow(updatedDetail),
		},
	})
}

func (server *Server) MarkNotificationsRead(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	var req markNotificationsReadRequest
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}
	if len(req.NotificationIDs) == 0 {
		writeCatalogError(ctx, http.StatusBadRequest, "BAD_REQUEST", "The request is invalid.", withField("notification_ids"))
		return
	}

	updatedCount, err := server.store.MarkNotificationsRead(ctx, db.MarkNotificationsReadParams{
		UserID:          payload.User.ID,
		NotificationIds: req.NotificationIDs,
	})
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_MARK_READ_FAILED", "Unable to update notification status right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "Notifications marked as read.",
		Data: map[string]interface{}{
			"updated_count": updatedCount,
		},
	})
}

func (server *Server) MarkAllNotificationsRead(ctx *gin.Context) {
	payload, err := server.GetPayload(ctx)
	if err != nil {
		writeResolvedError(ctx, http.StatusUnauthorized, err)
		return
	}

	updatedCount, err := server.store.MarkAllNotificationsRead(ctx, payload.User.ID)
	if err != nil {
		writeCatalogError(ctx, http.StatusInternalServerError, "NOTIFICATION_MARK_READ_FAILED", "Unable to update notification status right now.", withRetryable(true))
		return
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "All notifications marked as read.",
		Data: map[string]interface{}{
			"updated_count": updatedCount,
		},
	})
}

func notificationItemResponseFromListRow(row db.ListNotificationsRow) notificationItemResponse {
	return notificationItemResponse{
		ID:        row.ID,
		Type:      row.Type,
		Title:     row.Title,
		Body:      row.Body,
		Priority:  row.Priority,
		IsRead:    row.IsRead,
		CreatedAt: row.CreatedAt,
		ReadAt:    nullableTime(row.ReadAt),
		Actor:     notificationActorFromValues(row.ActorUserID, row.ActorFirstName, row.ActorLastName),
		Entity:    notificationEntityFromValues(row.EntityType, row.EntityID),
		DeepLink:  nullableStringValue(row.DeepLink),
		ImageURL:  nullableStringValue(row.ImageUrl),
	}
}

func notificationItemResponseFromDetailRow(row db.GetNotificationDetailByIDRow) notificationItemResponse {
	return notificationItemResponse{
		ID:        row.ID,
		Type:      row.Type,
		Title:     row.Title,
		Body:      row.Body,
		Priority:  row.Priority,
		IsRead:    row.IsRead,
		CreatedAt: row.CreatedAt,
		ReadAt:    nullableTime(row.ReadAt),
		Actor:     notificationActorFromValues(row.ActorUserID, row.ActorFirstName, row.ActorLastName),
		Entity:    notificationEntityFromValues(row.EntityType, row.EntityID),
		DeepLink:  nullableStringValue(row.DeepLink),
		ImageURL:  nullableStringValue(row.ImageUrl),
	}
}

func notificationActorFromValues(actorUserID sql.NullInt32, firstName sql.NullString, lastName sql.NullString) *notificationActor {
	if !actorUserID.Valid {
		return nil
	}

	name := strings.TrimSpace(strings.TrimSpace(firstName.String) + " " + strings.TrimSpace(lastName.String))
	return &notificationActor{
		ID:   actorUserID.Int32,
		Name: name,
	}
}

func notificationEntityFromValues(entityType sql.NullString, entityID sql.NullInt32) *notificationEntity {
	if !entityType.Valid || !entityID.Valid {
		return nil
	}

	return &notificationEntity{
		Type: entityType.String,
		ID:   entityID.Int32,
	}
}

func nullableString(value *string) sql.NullString {
	if value == nil || strings.TrimSpace(*value) == "" {
		return sql.NullString{}
	}
	return sql.NullString{
		String: strings.TrimSpace(*value),
		Valid:  true,
	}
}

func nullableStringFromValue(value string) sql.NullString {
	return nullableString(&value)
}

func nullableInt32(value *int32) sql.NullInt32 {
	if value == nil {
		return sql.NullInt32{}
	}
	return sql.NullInt32{
		Int32: *value,
		Valid: true,
	}
}

func nullableStringValue(value sql.NullString) *string {
	if !value.Valid {
		return nil
	}
	out := value.String
	return &out
}

func nullableTime(value sql.NullTime) *time.Time {
	if !value.Valid {
		return nil
	}
	out := value.Time
	return &out
}

func isSupportedPushPlatform(platform string) bool {
	switch strings.ToLower(strings.TrimSpace(platform)) {
	case "ios", "android":
		return true
	default:
		return false
	}
}
