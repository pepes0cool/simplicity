-- name: CreateNotification :one
INSERT INTO notifications (
    user_id,
    type,
    title,
    body,
    priority,
    actor_user_id,
    entity_type,
    entity_id,
    deep_link,
    image_url
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, $9, $10
) RETURNING *;

-- name: GetNotificationByID :one
SELECT * FROM notifications
WHERE id = $1;

-- name: GetNotificationDetailByID :one
SELECT
    n.id,
    n.user_id,
    n.type,
    n.title,
    n.body,
    n.priority,
    n.actor_user_id,
    n.entity_type,
    n.entity_id,
    n.deep_link,
    n.image_url,
    n.is_read,
    n.read_at,
    n.created_at,
    a.first_name AS actor_first_name,
    a.last_name AS actor_last_name
FROM notifications AS n
LEFT JOIN users AS a ON a.id = n.actor_user_id
WHERE n.id = $1;

-- name: ListNotifications :many
SELECT
    n.id,
    n.user_id,
    n.type,
    n.title,
    n.body,
    n.priority,
    n.actor_user_id,
    n.entity_type,
    n.entity_id,
    n.deep_link,
    n.image_url,
    n.is_read,
    n.read_at,
    n.created_at,
    a.first_name AS actor_first_name,
    a.last_name AS actor_last_name
FROM notifications AS n
LEFT JOIN users AS a ON a.id = n.actor_user_id
WHERE n.user_id = sqlc.arg(user_id)
  AND (NOT sqlc.arg(unread_only)::bool OR n.is_read = false)
ORDER BY n.created_at DESC
LIMIT sqlc.arg(limit_count)
OFFSET sqlc.arg(offset_count);

-- name: CountNotifications :one
SELECT COUNT(*)
FROM notifications
WHERE user_id = sqlc.arg(user_id)
  AND (NOT sqlc.arg(unread_only)::bool OR is_read = false);

-- name: CountUnreadNotifications :one
SELECT COUNT(*)
FROM notifications
WHERE user_id = $1
  AND is_read = false;

-- name: MarkNotificationRead :one
UPDATE notifications
SET is_read = true,
    read_at = COALESCE(read_at, NOW())
WHERE id = $1
  AND user_id = $2
RETURNING *;

-- name: MarkNotificationsRead :execrows
UPDATE notifications
SET is_read = true,
    read_at = COALESCE(read_at, NOW())
WHERE user_id = $1
  AND id = ANY(sqlc.arg(notification_ids)::int[])
  AND is_read = false;

-- name: MarkAllNotificationsRead :execrows
UPDATE notifications
SET is_read = true,
    read_at = COALESCE(read_at, NOW())
WHERE user_id = $1
  AND is_read = false;

-- name: RegisterDevicePushToken :one
INSERT INTO device_push_tokens (
    user_id,
    platform,
    push_token,
    device_id,
    app_version,
    is_active,
    last_seen_at,
    updated_at
) VALUES (
    $1, $2, $3, $4, $5, true, NOW(), NOW()
)
ON CONFLICT (push_token) DO UPDATE SET
    user_id = EXCLUDED.user_id,
    platform = EXCLUDED.platform,
    device_id = EXCLUDED.device_id,
    app_version = EXCLUDED.app_version,
    is_active = true,
    last_seen_at = NOW(),
    updated_at = NOW()
RETURNING *;

-- name: DeactivateDevicePushToken :execrows
UPDATE device_push_tokens
SET is_active = false,
    updated_at = NOW()
WHERE user_id = $1
  AND push_token = $2
  AND is_active = true;
