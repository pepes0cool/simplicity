package api

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"

	firebase "firebase.google.com/go/v4"
	"firebase.google.com/go/v4/messaging"
	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
	"google.golang.org/api/option"
)

const maxFCMMulticastTokens = 500

type fcmMulticastSender interface {
	SendEachForMulticast(ctx context.Context, message *messaging.MulticastMessage) (*messaging.BatchResponse, error)
}

type fcmBridgeResult struct {
	Attempted         int
	SuccessCount      int
	FailureCount      int
	InvalidTokens     []string
	DeactivatedTokens int
}

type fcmBridge struct {
	projectID        string
	credentialsFile  string
	androidChannelID string

	initOnce sync.Once
	sender   fcmMulticastSender
	initErr  error
}

func newFCMBridge(config util.Config) *fcmBridge {
	credentialsFile := strings.TrimSpace(config.FirebaseCredentialsFile)
	if credentialsFile == "" {
		credentialsFile = strings.TrimSpace(os.Getenv("GOOGLE_APPLICATION_CREDENTIALS"))
	}

	return &fcmBridge{
		projectID:        strings.TrimSpace(config.FirebaseProjectID),
		credentialsFile:  credentialsFile,
		androidChannelID: strings.TrimSpace(config.FCMAndroidChannelID),
	}
}

func (b *fcmBridge) isConfigured() bool {
	return b != nil && (b.credentialsFile != "" || b.projectID != "")
}

func (b *fcmBridge) ensureSender(ctx context.Context) (fcmMulticastSender, error) {
	if b == nil {
		return nil, errors.New("fcm bridge is not initialized")
	}

	b.initOnce.Do(func() {
		opts := make([]option.ClientOption, 0, 1)
		if b.credentialsFile != "" {
			opts = append(opts, option.WithCredentialsFile(b.credentialsFile))
		}

		cfg := &firebase.Config{}
		if b.projectID != "" {
			cfg.ProjectID = b.projectID
		}

		app, err := firebase.NewApp(ctx, cfg, opts...)
		if err != nil {
			b.initErr = err
			return
		}

		client, err := app.Messaging(ctx)
		if err != nil {
			b.initErr = err
			return
		}

		b.sender = client
	})

	if b.initErr != nil {
		return nil, b.initErr
	}
	if b.sender == nil {
		return nil, errors.New("fcm sender is unavailable")
	}
	return b.sender, nil
}

func (b *fcmBridge) Send(ctx context.Context, req webhookPushPayload) (fcmBridgeResult, error) {
	result := fcmBridgeResult{}

	sender, err := b.ensureSender(ctx)
	if err != nil {
		return result, err
	}

	tokens := compactUniquePushTokens(req.Tokens)
	result.Attempted = len(tokens)
	if len(tokens) == 0 {
		return result, nil
	}

	data := buildFCMDataPayload(req)
	androidConfig := &messaging.AndroidConfig{
		Priority:     mapFCMAndroidPriority(req.Priority),
		Notification: &messaging.AndroidNotification{},
	}
	if b.androidChannelID != "" {
		androidConfig.Notification.ChannelID = b.androidChannelID
	}

	for start := 0; start < len(tokens); start += maxFCMMulticastTokens {
		end := start + maxFCMMulticastTokens
		if end > len(tokens) {
			end = len(tokens)
		}

		chunk := tokens[start:end]
		resp, err := sender.SendEachForMulticast(ctx, &messaging.MulticastMessage{
			Tokens: chunk,
			Notification: &messaging.Notification{
				Title: req.Title,
				Body:  req.Body,
			},
			Data:    data,
			Android: androidConfig,
		})
		if err != nil {
			return result, err
		}

		result.SuccessCount += resp.SuccessCount
		result.FailureCount += resp.FailureCount
		result.InvalidTokens = append(
			result.InvalidTokens,
			collectInvalidTokens(chunk, resp.Responses)...,
		)
	}

	result.InvalidTokens = compactStringList(result.InvalidTokens)
	return result, nil
}

func (server *Server) DeliverFCMWebhook(ctx *gin.Context) {
	if strings.TrimSpace(server.util.config.PushWebhookAuthToken) != "" &&
		!hasExpectedBearerToken(
			ctx.GetHeader("Authorization"),
			server.util.config.PushWebhookAuthToken,
		) {
		ctx.JSON(http.StatusUnauthorized, errorResponse(errors.New("unauthorized")))
		return
	}

	if server.fcmBridge == nil || !server.fcmBridge.isConfigured() {
		ctx.JSON(http.StatusServiceUnavailable, ResponseAPI{
			Success: false,
			Message: "FCM bridge is not configured.",
		})
		return
	}

	var req webhookPushPayload
	if err := ctx.ShouldBindJSON(&req); err != nil {
		ctx.JSON(http.StatusBadRequest, errorResponse(err))
		return
	}

	if len(req.Tokens) == 0 {
		ctx.JSON(http.StatusBadRequest, ResponseAPI{
			Success: false,
			Message: "At least one push token is required.",
		})
		return
	}

	result, err := server.fcmBridge.Send(ctx.Request.Context(), req)
	if err != nil {
		log.Printf(
			"fcm bridge send failed for notification %d user %d: %v",
			req.NotificationID,
			req.UserID,
			err,
		)
		ctx.JSON(http.StatusBadGateway, ResponseAPI{
			Success: false,
			Message: "Unable to deliver push notification to FCM.",
		})
		return
	}

	for _, token := range result.InvalidTokens {
		affected, deactivateErr := server.store.DeactivateDevicePushToken(
			ctx.Request.Context(),
			db.DeactivateDevicePushTokenParams{
				UserID:    req.UserID,
				PushToken: token,
			},
		)
		if deactivateErr != nil {
			log.Printf(
				"deactivate invalid push token failed for user %d token %q: %v",
				req.UserID,
				token,
				deactivateErr,
			)
			continue
		}
		result.DeactivatedTokens += int(affected)
	}

	ctx.JSON(http.StatusOK, ResponseAPI{
		Success: true,
		Message: "FCM delivery processed.",
		Data: map[string]interface{}{
			"attempted":          result.Attempted,
			"success_count":      result.SuccessCount,
			"failure_count":      result.FailureCount,
			"invalid_tokens":     result.InvalidTokens,
			"deactivated_tokens": result.DeactivatedTokens,
			"notification_id":    req.NotificationID,
			"request_id":         uuid.NewString(),
		},
	})
}

func buildFCMDataPayload(req webhookPushPayload) map[string]string {
	data := map[string]string{
		"notification_id": strconv.FormatInt(int64(req.NotificationID), 10),
		"user_id":         strconv.FormatInt(int64(req.UserID), 10),
		"type":            req.Type,
		"priority":        req.Priority,
	}

	if req.DeepLink != nil && strings.TrimSpace(*req.DeepLink) != "" {
		data["deep_link"] = strings.TrimSpace(*req.DeepLink)
	}
	if req.ImageURL != nil && strings.TrimSpace(*req.ImageURL) != "" {
		data["image_url"] = strings.TrimSpace(*req.ImageURL)
	}
	if req.EntityType != nil && strings.TrimSpace(*req.EntityType) != "" {
		data["entity_type"] = strings.TrimSpace(*req.EntityType)
	}
	if req.EntityID != nil {
		data["entity_id"] = strconv.FormatInt(int64(*req.EntityID), 10)
	}
	if req.ActorUserID != nil {
		data["actor_user_id"] = strconv.FormatInt(int64(*req.ActorUserID), 10)
	}

	return data
}

func mapFCMAndroidPriority(priority string) string {
	switch strings.ToLower(strings.TrimSpace(priority)) {
	case notificationPriorityHigh:
		return "high"
	default:
		return "normal"
	}
}

func collectInvalidTokens(tokens []string, responses []*messaging.SendResponse) []string {
	out := make([]string, 0)
	for idx, resp := range responses {
		if idx >= len(tokens) || resp == nil || resp.Success {
			continue
		}
		if messaging.IsRegistrationTokenNotRegistered(resp.Error) ||
			messaging.IsInvalidArgument(resp.Error) {
			out = append(out, tokens[idx])
		}
	}
	return out
}

func compactUniquePushTokens(tokens []webhookPushPayloadToken) []string {
	out := make([]string, 0, len(tokens))
	seen := make(map[string]struct{}, len(tokens))
	for _, token := range tokens {
		value := strings.TrimSpace(token.PushToken)
		if value == "" {
			continue
		}
		if _, ok := seen[value]; ok {
			continue
		}
		seen[value] = struct{}{}
		out = append(out, value)
	}
	return out
}

func compactStringList(values []string) []string {
	out := make([]string, 0, len(values))
	seen := make(map[string]struct{}, len(values))
	for _, value := range values {
		trimmed := strings.TrimSpace(value)
		if trimmed == "" {
			continue
		}
		if _, ok := seen[trimmed]; ok {
			continue
		}
		seen[trimmed] = struct{}{}
		out = append(out, trimmed)
	}
	return out
}

func hasExpectedBearerToken(headerValue string, expectedToken string) bool {
	headerValue = strings.TrimSpace(headerValue)
	expectedToken = strings.TrimSpace(expectedToken)
	if headerValue == "" || expectedToken == "" {
		return false
	}

	const prefix = "Bearer "
	if !strings.HasPrefix(headerValue, prefix) {
		return false
	}

	return strings.TrimSpace(strings.TrimPrefix(headerValue, prefix)) == expectedToken
}
