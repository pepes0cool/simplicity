package api

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"strings"
	"time"

	db "github.com/pepes0cool/simplicity/db/sqlc"
	"github.com/pepes0cool/simplicity/util"
)

const defaultPushWebhookTimeout = 5 * time.Second

type pushDeliveryTokenReader interface {
	ListActiveDevicePushTokensByUser(ctx context.Context, userID int32) ([]db.DevicePushToken, error)
}

type pushDispatchRequest struct {
	Notification db.Notification
	Tokens       []db.DevicePushToken
}

type pushSender interface {
	Send(ctx context.Context, req pushDispatchRequest) error
}

type disabledPushSender struct{}

func (disabledPushSender) Send(context.Context, pushDispatchRequest) error {
	return nil
}

type logPushSender struct{}

func (logPushSender) Send(_ context.Context, req pushDispatchRequest) error {
	log.Printf(
		"push delivery log: notification=%d type=%s user=%d tokens=%d",
		req.Notification.ID,
		req.Notification.Type,
		req.Notification.UserID,
		len(req.Tokens),
	)
	return nil
}

type webhookPushSender struct {
	url       string
	authToken string
	client    *http.Client
}

type webhookPushPayload struct {
	NotificationID int32                     `json:"notification_id"`
	UserID         int32                     `json:"user_id"`
	Type           string                    `json:"type"`
	Title          string                    `json:"title"`
	Body           string                    `json:"body"`
	Priority       string                    `json:"priority"`
	DeepLink       *string                   `json:"deep_link,omitempty"`
	ImageURL       *string                   `json:"image_url,omitempty"`
	EntityType     *string                   `json:"entity_type,omitempty"`
	EntityID       *int32                    `json:"entity_id,omitempty"`
	ActorUserID    *int32                    `json:"actor_user_id,omitempty"`
	CreatedAt      time.Time                 `json:"created_at"`
	Tokens         []webhookPushPayloadToken `json:"tokens"`
}

type webhookPushPayloadToken struct {
	Platform   string  `json:"platform"`
	PushToken  string  `json:"push_token"`
	DeviceID   *string `json:"device_id,omitempty"`
	AppVersion *string `json:"app_version,omitempty"`
}

func (s webhookPushSender) Send(ctx context.Context, req pushDispatchRequest) error {
	payload := webhookPushPayload{
		NotificationID: req.Notification.ID,
		UserID:         req.Notification.UserID,
		Type:           req.Notification.Type,
		Title:          req.Notification.Title,
		Body:           req.Notification.Body,
		Priority:       req.Notification.Priority,
		DeepLink:       notificationNullStringPtr(req.Notification.DeepLink),
		ImageURL:       notificationNullStringPtr(req.Notification.ImageUrl),
		EntityType:     notificationNullStringPtr(req.Notification.EntityType),
		EntityID:       notificationValidInt32Ptr(req.Notification.EntityID.Int32),
		ActorUserID:    notificationValidInt32Ptr(req.Notification.ActorUserID.Int32),
		CreatedAt:      req.Notification.CreatedAt,
		Tokens:         make([]webhookPushPayloadToken, 0, len(req.Tokens)),
	}

	if !req.Notification.EntityID.Valid {
		payload.EntityID = nil
	}
	if !req.Notification.ActorUserID.Valid {
		payload.ActorUserID = nil
	}

	for _, token := range req.Tokens {
		payload.Tokens = append(payload.Tokens, webhookPushPayloadToken{
			Platform:   token.Platform,
			PushToken:  token.PushToken,
			DeviceID:   notificationNullStringPtr(token.DeviceID),
			AppVersion: notificationNullStringPtr(token.AppVersion),
		})
	}

	body, err := json.Marshal(payload)
	if err != nil {
		return err
	}

	httpReq, err := http.NewRequestWithContext(ctx, http.MethodPost, s.url, bytes.NewReader(body))
	if err != nil {
		return err
	}
	httpReq.Header.Set("Content-Type", "application/json")
	if strings.TrimSpace(s.authToken) != "" {
		httpReq.Header.Set("Authorization", "Bearer "+strings.TrimSpace(s.authToken))
	}

	resp, err := s.client.Do(httpReq)
	if err != nil {
		return err
	}
	defer resp.Body.Close()

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return fmt.Errorf("push webhook returned status %d", resp.StatusCode)
	}
	return nil
}

func newPushSender(config util.Config) pushSender {
	switch strings.ToLower(strings.TrimSpace(config.PushDeliveryMode)) {
	case "", "disabled":
		return disabledPushSender{}
	case "log":
		return logPushSender{}
	case "webhook":
		timeout := config.PushWebhookTimeout
		if timeout <= 0 {
			timeout = defaultPushWebhookTimeout
		}
		return webhookPushSender{
			url:       strings.TrimSpace(config.PushWebhookURL),
			authToken: strings.TrimSpace(config.PushWebhookAuthToken),
			client: &http.Client{
				Timeout: timeout,
			},
		}
	default:
		log.Printf("unknown push delivery mode %q; push disabled", config.PushDeliveryMode)
		return disabledPushSender{}
	}
}

func (server *Server) dispatchPushNotificationBestEffort(notification db.Notification) {
	if server.pushSender == nil {
		return
	}

	tokenReader, ok := server.store.(pushDeliveryTokenReader)
	if !ok {
		return
	}

	timeout := server.pushTimeout
	if timeout <= 0 {
		timeout = defaultPushWebhookTimeout
	}

	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()

	tokens, err := tokenReader.ListActiveDevicePushTokensByUser(ctx, notification.UserID)
	if err != nil {
		log.Printf("list active push tokens for user %d failed: %v", notification.UserID, err)
		return
	}
	if len(tokens) == 0 {
		return
	}

	if err := server.pushSender.Send(ctx, pushDispatchRequest{
		Notification: notification,
		Tokens:       tokens,
	}); err != nil {
		log.Printf(
			"push delivery failed for notification %d user %d: %v",
			notification.ID,
			notification.UserID,
			err,
		)
	}
}
