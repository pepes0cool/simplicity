# Community V2 API Contract

This document captures the Community V2 foundation changes introduced in this sprint.

## 1) Paginated list contract

The following endpoints now return pagination metadata inside `data`:

- `GET /api/forums`
- `GET /api/forum/:forum_id/posts`
- `GET /api/post/:post_id/comments`
- `GET /api/nearby`

`data` shape:

```json
{
  "items": [],
  "page": 1,
  "page_size": 20,
  "total": 0,
  "total_pages": 0,
  "has_next": false
}
```

Compatibility keys are still included for existing consumers (`forums/forum`, `posts`, `comments`, `users`) but clients should prefer `items`.

## 2) Nearby relationship fields

Each nearby user now includes:

- root-level identity fields: `id`, `first_name`, `last_name`, `profile_picture_url`, `role`
- `connection_status`: `NONE | PENDING_OUTGOING | PENDING_INCOMING | ACTIVE`
- `connection_type`: `FRIEND | TRAINER_CLIENT | NUTRITIONIST_CLIENT | null`

Relationship derivation uses the current user pair from `user_connections`:

- `ACTIVE` when active connection exists.
- `PENDING_OUTGOING` when pending and `initiated_by = current_user_id`.
- `PENDING_INCOMING` when pending and `initiated_by != current_user_id`.
- `NONE` when no active/pending connection exists.

## 3) Connections endpoints standardized to ResponseAPI

These endpoints now return the standard envelope:

- `GET /api/connections`
- `GET /api/connections/requests`
- `POST /api/connections/request`
- `PUT /api/connections/:user_id/accept`
- `PUT /api/connections/:user_id/reject`
- `DELETE /api/connections/:user_id/request`

`DELETE /api/connections/:user_id/request` cancels only a `PENDING` request initiated by the current user. Receivers must continue using reject; non-initiators receive `403`, non-pending rows receive `400`, and missing rows receive `404`.

Connection and request list items include root-level identity fields for mobile rendering:

- Active connections: `connected_user_id`, `first_name`, `last_name`, `profile_picture_url`, `role`, `connection_type`, `connected_at`
- Incoming requests: `requester_id`, `first_name`, `last_name`, `profile_picture_url`, `role`, `connection_type`, `note`, `requested_at`

Examples:

```json
{
  "success": true,
  "message": "Connection request sent successfully",
  "data": {
    "connection": {}
  }
}
```

```json
{
  "success": true,
  "data": {
    "items": [],
    "connections": []
  }
}
```

```json
{
  "success": true,
  "data": {
    "items": [],
    "requests": []
  }
}
```

## 4) Error contract

No new error codes were introduced in this sprint.
Existing nearby error codes remain unchanged:

- `NEARBY_LOCATION_REQUIRED`
- `NEARBY_SEARCH_FAILED`
- `NEARBY_INVALID_ROLE`
