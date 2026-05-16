package db

import (
	"context"
	"database/sql"
	"errors"
	"testing"
	"time"
)

func TestDirectChatRequiresActiveConnection(t *testing.T) {
	q, _ := requireIntegrationDB(t)
	ctx := context.Background()

	userA := createHardeningUser(t, q, "chat_block_a")
	userB := createHardeningUser(t, q, "chat_block_b")

	conversation, err := q.UpsertDirectConversation(ctx, UpsertDirectConversationParams{
		User1: userA.ID,
		User2: userB.ID,
	})
	if err != nil {
		t.Fatalf("upsert direct conversation failed: %v", err)
	}

	if err := q.UpsertDirectConversationParticipant(ctx, UpsertDirectConversationParticipantParams{
		ConversationID: conversation.ID,
		UserID:         userA.ID,
	}); err != nil {
		t.Fatalf("upsert participant A failed: %v", err)
	}
	if err := q.UpsertDirectConversationParticipant(ctx, UpsertDirectConversationParticipantParams{
		ConversationID: conversation.ID,
		UserID:         userB.ID,
	}); err != nil {
		t.Fatalf("upsert participant B failed: %v", err)
	}

	_, err = q.CreateDirectMessage(ctx, CreateDirectMessageParams{
		SenderUserID:   userA.ID,
		Content:        "blocked",
		ConversationID: conversation.ID,
	})
	if !errors.Is(err, sql.ErrNoRows) {
		t.Fatalf("expected sql.ErrNoRows when connection is not active, got: %v", err)
	}
}

func TestDirectChatReadAndUnreadFlow(t *testing.T) {
	q, _ := requireIntegrationDB(t)
	ctx := context.Background()

	userA := createHardeningUser(t, q, "chat_flow_a")
	userB := createHardeningUser(t, q, "chat_flow_b")

	_, err := q.CreateConnectionRequest(ctx, CreateConnectionRequestParams{
		RequesterID:    userA.ID,
		TargetID:       userB.ID,
		ConnectionType: ConnectionTypeFRIEND,
		Notes:          sql.NullString{},
	})
	if err != nil {
		t.Fatalf("create connection request failed: %v", err)
	}

	_, err = q.UpdateConnectionStatus(ctx, UpdateConnectionStatusParams{
		Status: ConnectionStatusACTIVE,
		User1:  userA.ID,
		User2:  userB.ID,
	})
	if err != nil {
		t.Fatalf("activate connection failed: %v", err)
	}

	conversation, err := q.UpsertDirectConversation(ctx, UpsertDirectConversationParams{
		User1: userA.ID,
		User2: userB.ID,
	})
	if err != nil {
		t.Fatalf("upsert direct conversation failed: %v", err)
	}

	for _, userID := range []int32{userA.ID, userB.ID} {
		if err := q.UpsertDirectConversationParticipant(ctx, UpsertDirectConversationParticipantParams{
			ConversationID: conversation.ID,
			UserID:         userID,
		}); err != nil {
			t.Fatalf("upsert participant %d failed: %v", userID, err)
		}
	}

	message1, err := q.CreateDirectMessage(ctx, CreateDirectMessageParams{
		SenderUserID:   userA.ID,
		Content:        "hello",
		ConversationID: conversation.ID,
	})
	if err != nil {
		t.Fatalf("create direct message 1 failed: %v", err)
	}
	if err := q.TouchDirectConversationAfterMessage(ctx, TouchDirectConversationAfterMessageParams{
		ConversationID: conversation.ID,
		LastMessageAt:  sql.NullTime{Time: message1.CreatedAt, Valid: true},
	}); err != nil {
		t.Fatalf("touch conversation after message 1 failed: %v", err)
	}

	message2, err := q.CreateDirectMessage(ctx, CreateDirectMessageParams{
		SenderUserID:   userA.ID,
		Content:        "second",
		ConversationID: conversation.ID,
	})
	if err != nil {
		t.Fatalf("create direct message 2 failed: %v", err)
	}
	if err := q.TouchDirectConversationAfterMessage(ctx, TouchDirectConversationAfterMessageParams{
		ConversationID: conversation.ID,
		LastMessageAt:  sql.NullTime{Time: message2.CreatedAt, Valid: true},
	}); err != nil {
		t.Fatalf("touch conversation after message 2 failed: %v", err)
	}

	detailBeforeRead, err := q.GetDirectConversationByIDForUser(ctx, GetDirectConversationByIDForUserParams{
		UserID:         userB.ID,
		ConversationID: conversation.ID,
	})
	if err != nil {
		t.Fatalf("get conversation before read failed: %v", err)
	}
	if detailBeforeRead.UnreadCount != 2 {
		t.Fatalf("expected unread count 2 before read, got %d", detailBeforeRead.UnreadCount)
	}

	total, err := q.CountDirectMessagesForConversationForUser(ctx, CountDirectMessagesForConversationForUserParams{
		UserID:         userB.ID,
		ConversationID: conversation.ID,
	})
	if err != nil {
		t.Fatalf("count direct messages failed: %v", err)
	}
	if total != 2 {
		t.Fatalf("expected total messages 2, got %d", total)
	}

	messages, err := q.ListDirectMessagesForConversationForUser(ctx, ListDirectMessagesForConversationForUserParams{
		UserID:         userB.ID,
		ConversationID: conversation.ID,
		OffsetCount:    0,
		LimitCount:     20,
	})
	if err != nil {
		t.Fatalf("list direct messages failed: %v", err)
	}
	if len(messages) != 2 {
		t.Fatalf("expected 2 messages, got %d", len(messages))
	}
	if messages[0].ID != message1.ID || messages[1].ID != message2.ID {
		t.Fatalf("expected messages in ascending order, got ids %d and %d", messages[0].ID, messages[1].ID)
	}

	readState, err := q.MarkDirectConversationRead(ctx, MarkDirectConversationReadParams{
		UserID:         userB.ID,
		ConversationID: conversation.ID,
	})
	if err != nil {
		t.Fatalf("mark direct conversation read failed: %v", err)
	}
	if !readState.LastReadMessageID.Valid || readState.LastReadMessageID.Int64 != message2.ID {
		t.Fatalf("expected last read message %d, got %+v", message2.ID, readState.LastReadMessageID)
	}
	if !readState.LastReadAt.Valid {
		t.Fatalf("expected last_read_at to be set")
	}

	detailAfterRead, err := q.GetDirectConversationByIDForUser(ctx, GetDirectConversationByIDForUserParams{
		UserID:         userB.ID,
		ConversationID: conversation.ID,
	})
	if err != nil {
		t.Fatalf("get conversation after read failed: %v", err)
	}
	if detailAfterRead.UnreadCount != 0 {
		t.Fatalf("expected unread count 0 after read, got %d", detailAfterRead.UnreadCount)
	}
	if detailAfterRead.LastMessageID != message2.ID {
		t.Fatalf("expected last message %d, got %d", message2.ID, detailAfterRead.LastMessageID)
	}
	if detailAfterRead.LastMessageCreatedAt.Before(time.Now().Add(-24 * time.Hour)) {
		t.Fatalf("expected recent last message timestamp, got %s", detailAfterRead.LastMessageCreatedAt)
	}
}

func TestDisconnectRemovesActiveConnectionAndChatAccess(t *testing.T) {
	q, dbConn := requireIntegrationDB(t)
	ctx := context.Background()

	userA := createHardeningUser(t, q, "disconnect_a")
	userB := createHardeningUser(t, q, "disconnect_b")

	setUserLocation(t, dbConn, userA.ID, 106.8417, 10.9521)
	setUserLocation(t, dbConn, userB.ID, 106.8420, 10.9522)

	_, err := q.CreateConnectionRequest(ctx, CreateConnectionRequestParams{
		RequesterID:    userA.ID,
		TargetID:       userB.ID,
		ConnectionType: ConnectionTypeFRIEND,
		Notes:          sql.NullString{},
	})
	if err != nil {
		t.Fatalf("create connection request failed: %v", err)
	}
	_, err = q.UpdateConnectionStatus(ctx, UpdateConnectionStatusParams{
		Status: ConnectionStatusACTIVE,
		User1:  userA.ID,
		User2:  userB.ID,
	})
	if err != nil {
		t.Fatalf("activate connection failed: %v", err)
	}

	activeConnections, err := q.GetUserConnections(ctx, GetUserConnectionsParams{
		UserID:         userA.ID,
		ConnectionType: NullConnectionType{},
	})
	if err != nil {
		t.Fatalf("list active connections before disconnect failed: %v", err)
	}
	if len(activeConnections) != 1 || activeConnections[0].ConnectedUserID != userB.ID {
		t.Fatalf("expected userB to be active before disconnect, got %+v", activeConnections)
	}

	nearbyBefore, err := q.FindNearbyUsers(ctx, FindNearbyUsersParams{
		Longitude:     106.8417,
		Latitude:      10.9521,
		ExcludeUserID: userA.ID,
		RadiusMeters:  5000,
		Role:          NullUserRole{},
		OffsetCount:   0,
		LimitCount:    200,
	})
	if err != nil {
		t.Fatalf("find nearby before disconnect failed: %v", err)
	}
	if status := nearbyStatusForUser(nearbyBefore, userB.ID); status != "ACTIVE" {
		t.Fatalf("expected nearby ACTIVE before disconnect, got %q", status)
	}

	conversation, err := q.UpsertDirectConversation(ctx, UpsertDirectConversationParams{
		User1: userA.ID,
		User2: userB.ID,
	})
	if err != nil {
		t.Fatalf("upsert direct conversation failed: %v", err)
	}
	for _, userID := range []int32{userA.ID, userB.ID} {
		if err := q.UpsertDirectConversationParticipant(ctx, UpsertDirectConversationParticipantParams{
			ConversationID: conversation.ID,
			UserID:         userID,
		}); err != nil {
			t.Fatalf("upsert participant %d failed: %v", userID, err)
		}
	}
	if _, err := q.CreateDirectMessage(ctx, CreateDirectMessageParams{
		SenderUserID:   userA.ID,
		Content:        "before disconnect",
		ConversationID: conversation.ID,
	}); err != nil {
		t.Fatalf("expected message before disconnect to be allowed, got: %v", err)
	}

	_, err = q.DeleteActiveConnection(ctx, DeleteActiveConnectionParams{
		User1: userB.ID,
		User2: userA.ID,
	})
	if err != nil {
		t.Fatalf("delete active connection failed: %v", err)
	}

	activeConnections, err = q.GetUserConnections(ctx, GetUserConnectionsParams{
		UserID:         userA.ID,
		ConnectionType: NullConnectionType{},
	})
	if err != nil {
		t.Fatalf("list active connections after disconnect failed: %v", err)
	}
	if len(activeConnections) != 0 {
		t.Fatalf("expected no active connections after disconnect, got %+v", activeConnections)
	}

	nearbyAfter, err := q.FindNearbyUsers(ctx, FindNearbyUsersParams{
		Longitude:     106.8417,
		Latitude:      10.9521,
		ExcludeUserID: userA.ID,
		RadiusMeters:  5000,
		Role:          NullUserRole{},
		OffsetCount:   0,
		LimitCount:    200,
	})
	if err != nil {
		t.Fatalf("find nearby after disconnect failed: %v", err)
	}
	if status := nearbyStatusForUser(nearbyAfter, userB.ID); status != "NONE" {
		t.Fatalf("expected nearby NONE after disconnect, got %q", status)
	}

	_, err = q.CreateDirectMessage(ctx, CreateDirectMessageParams{
		SenderUserID:   userA.ID,
		Content:        "after disconnect",
		ConversationID: conversation.ID,
	})
	if !errors.Is(err, sql.ErrNoRows) {
		t.Fatalf("expected sql.ErrNoRows after disconnect, got: %v", err)
	}
}

func nearbyStatusForUser(rows []FindNearbyUsersRow, userID int32) string {
	for _, row := range rows {
		if row.ID == userID {
			return row.ConnectionStatus
		}
	}
	return ""
}
