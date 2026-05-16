# Direct Chat V1 API Contract

This document defines the backend contract for 1-to-1 private chat between users who currently have at least one `ACTIVE` connection.

## Rules

- Auth required on every route.
- Direct chat is only available when the user pair currently has an `ACTIVE` row in `user_connections`.
- Pending, rejected, blocked, and non-connected pairs cannot create conversations.
- Existing conversations become inaccessible for history, send, and read actions when the pair is no longer actively connected.
- Conversations are unique per user pair.

## Routes

### `GET /api/connections`

Stable active-connection payload inside `data.items` and `data.connections`:

```json
{
  "connection_id": 10,
  "connected_user_id": 22,
  "first_name": "Jane",
  "last_name": "Doe",
  "profile_picture_url": "https://cdn.example.com/p.jpg",
  "role": "TRAINER",
  "connection_type": "FRIEND",
  "connected_at": "2026-05-07T10:00:00Z"
}
```

### `DELETE /api/connections/:user_id/request`

Cancels a pending outgoing connection request sent by the caller.

- Only the original sender can cancel.
- Only `PENDING` requests can be cancelled.
- The row is deleted so either user can send a future request.
- Missing pair returns `404`; receiver-side cancellation returns `403`; non-pending rows return `400`.

### `GET /api/chat/conversations`

Returns the caller's direct conversations in `data.items` and `data.conversations`.

```json
{
  "conversation_id": 77,
  "connected_user_id": 22,
  "first_name": "Jane",
  "last_name": "Doe",
  "profile_picture_url": "https://cdn.example.com/p.jpg",
  "role": "TRAINER",
  "created_at": "2026-05-07T10:00:00Z",
  "updated_at": "2026-05-07T10:05:00Z",
  "last_message_at": "2026-05-07T10:05:00Z",
  "unread_count": 2,
  "last_read_message_id": 105,
  "last_read_at": "2026-05-07T10:03:00Z",
  "last_message": {
    "id": 107,
    "sender_user_id": 22,
    "content": "See you there.",
    "created_at": "2026-05-07T10:05:00Z"
  }
}
```

### `POST /api/chat/conversations/direct`

Body:

```json
{
  "target_user_id": 22
}
```

Behavior:

- Returns the existing direct conversation when one already exists.
- Creates a new direct conversation when the pair is actively connected and no conversation exists yet.

Response is under `data.conversation` using the same shape as `GET /api/chat/conversations`.

### `GET /api/chat/conversations/:id/messages?page=1&page_size=20`

Returns paginated message history under `data`.

- `page=1` means the latest page.
- Messages inside `data.items` are ordered oldest to newest within that page.

```json
{
  "items": [
    {
      "id": 104,
      "conversation_id": 77,
      "sender_user_id": 22,
      "content": "Hi",
      "created_at": "2026-05-07T10:04:00Z",
      "updated_at": "2026-05-07T10:04:00Z"
    }
  ],
  "messages": [],
  "page": 1,
  "page_size": 20,
  "total": 35,
  "total_pages": 2,
  "has_next": true,
  "conversation": {}
}
```

`data.conversation` uses the same shape as the conversation list payload.

### `POST /api/chat/conversations/:id/messages`

Body:

```json
{
  "content": "Hello"
}
```

Response:

```json
{
  "message": {
    "id": 108,
    "conversation_id": 77,
    "sender_user_id": 1,
    "content": "Hello",
    "created_at": "2026-05-07T10:06:00Z",
    "updated_at": "2026-05-07T10:06:00Z"
  }
}
```

### `POST /api/chat/conversations/:id/read`

Marks the conversation read through the latest visible message.

Response:

```json
{
  "read_state": {
    "conversation_id": 77,
    "last_read_message_id": 108,
    "last_read_at": "2026-05-07T10:06:00Z",
    "unread_count": 0
  }
}
```

## Error Contract

- `403 CHAT_TARGET_NOT_CONNECTED`: user pair is not currently actively connected.
- `404 CHAT_CONVERSATION_NOT_FOUND`: conversation does not exist for the caller, caller is not a participant, or the pair is no longer actively connected.
- `400 BAD_REQUEST` with `field=content`: empty message content.
