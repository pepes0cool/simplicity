-- name: HasActiveConnectionBetweenUsers :one
SELECT EXISTS (
    SELECT 1
    FROM user_connections
    WHERE user_a_id = LEAST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
      AND user_b_id = GREATEST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
      AND status = 'ACTIVE'
);

-- name: UpsertDirectConversation :one
INSERT INTO direct_conversations (
    user_a_id,
    user_b_id
) VALUES (
    LEAST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int),
    GREATEST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
)
ON CONFLICT (user_a_id, user_b_id)
DO UPDATE SET updated_at = direct_conversations.updated_at
RETURNING *;

-- name: UpsertDirectConversationParticipant :exec
INSERT INTO direct_conversation_participants (
    conversation_id,
    user_id
) VALUES (
    sqlc.arg('conversation_id'),
    sqlc.arg('user_id')
)
ON CONFLICT (conversation_id, user_id) DO NOTHING;

-- name: GetDirectConversationByIDForUser :one
SELECT
    dc.id AS conversation_id,
    dc.created_at,
    dc.updated_at,
    dc.last_message_at,
    CASE WHEN dc.user_a_id = sqlc.arg('user_id') THEN dc.user_b_id ELSE dc.user_a_id END::int AS connected_user_id,
    u.first_name,
    u.last_name,
    u.profile_picture_url,
    u.role,
    self.last_read_message_id,
    self.last_read_at,
    COALESCE(last_msg.id, 0)::bigint AS last_message_id,
    COALESCE(last_msg.sender_user_id, 0)::int AS last_message_sender_user_id,
    COALESCE(last_msg.content, '')::text AS last_message_content,
    COALESCE(last_msg.created_at, dc.created_at) AS last_message_created_at,
    COALESCE(unread.unread_count, 0)::bigint AS unread_count
FROM direct_conversations dc
JOIN direct_conversation_participants self
    ON self.conversation_id = dc.id
   AND self.user_id = sqlc.arg('user_id')
JOIN users u
    ON u.id = CASE WHEN dc.user_a_id = sqlc.arg('user_id') THEN dc.user_b_id ELSE dc.user_a_id END
LEFT JOIN LATERAL (
    SELECT dm.id, dm.sender_user_id, dm.content, dm.created_at
    FROM direct_messages dm
    WHERE dm.conversation_id = dc.id
    ORDER BY dm.id DESC
    LIMIT 1
) last_msg ON TRUE
LEFT JOIN LATERAL (
    SELECT COUNT(*)::bigint AS unread_count
    FROM direct_messages dm
    WHERE dm.conversation_id = dc.id
      AND dm.sender_user_id <> sqlc.arg('user_id')
      AND (self.last_read_message_id IS NULL OR dm.id > self.last_read_message_id)
) unread ON TRUE
WHERE dc.id = sqlc.arg('conversation_id')
  AND EXISTS (
      SELECT 1
      FROM user_connections uc
      WHERE uc.user_a_id = dc.user_a_id
        AND uc.user_b_id = dc.user_b_id
        AND uc.status = 'ACTIVE'
  )
LIMIT 1;

-- name: ListDirectConversationsForUser :many
SELECT
    dc.id AS conversation_id,
    dc.created_at,
    dc.updated_at,
    dc.last_message_at,
    CASE WHEN dc.user_a_id = sqlc.arg('user_id') THEN dc.user_b_id ELSE dc.user_a_id END::int AS connected_user_id,
    u.first_name,
    u.last_name,
    u.profile_picture_url,
    u.role,
    self.last_read_message_id,
    self.last_read_at,
    COALESCE(last_msg.id, 0)::bigint AS last_message_id,
    COALESCE(last_msg.sender_user_id, 0)::int AS last_message_sender_user_id,
    COALESCE(last_msg.content, '')::text AS last_message_content,
    COALESCE(last_msg.created_at, dc.created_at) AS last_message_created_at,
    COALESCE(unread.unread_count, 0)::bigint AS unread_count
FROM direct_conversations dc
JOIN direct_conversation_participants self
    ON self.conversation_id = dc.id
   AND self.user_id = sqlc.arg('user_id')
JOIN users u
    ON u.id = CASE WHEN dc.user_a_id = sqlc.arg('user_id') THEN dc.user_b_id ELSE dc.user_a_id END
LEFT JOIN LATERAL (
    SELECT dm.id, dm.sender_user_id, dm.content, dm.created_at
    FROM direct_messages dm
    WHERE dm.conversation_id = dc.id
    ORDER BY dm.id DESC
    LIMIT 1
) last_msg ON TRUE
LEFT JOIN LATERAL (
    SELECT COUNT(*)::bigint AS unread_count
    FROM direct_messages dm
    WHERE dm.conversation_id = dc.id
      AND dm.sender_user_id <> sqlc.arg('user_id')
      AND (self.last_read_message_id IS NULL OR dm.id > self.last_read_message_id)
) unread ON TRUE
WHERE EXISTS (
    SELECT 1
    FROM user_connections uc
    WHERE uc.user_a_id = dc.user_a_id
      AND uc.user_b_id = dc.user_b_id
      AND uc.status = 'ACTIVE'
)
ORDER BY COALESCE(dc.last_message_at, dc.created_at) DESC, dc.id DESC;

-- name: CountDirectMessagesForConversationForUser :one
SELECT COUNT(*)::bigint
FROM direct_messages dm
JOIN direct_conversations dc
    ON dc.id = dm.conversation_id
JOIN direct_conversation_participants p
    ON p.conversation_id = dc.id
   AND p.user_id = sqlc.arg('user_id')
WHERE dm.conversation_id = sqlc.arg('conversation_id')
  AND EXISTS (
      SELECT 1
      FROM user_connections uc
      WHERE uc.user_a_id = dc.user_a_id
        AND uc.user_b_id = dc.user_b_id
        AND uc.status = 'ACTIVE'
  );

-- name: ListDirectMessagesForConversationForUser :many
WITH authorized AS (
    SELECT dc.id
    FROM direct_conversations dc
    JOIN direct_conversation_participants p
        ON p.conversation_id = dc.id
       AND p.user_id = sqlc.arg('user_id')
    WHERE dc.id = sqlc.arg('conversation_id')
      AND EXISTS (
          SELECT 1
          FROM user_connections uc
          WHERE uc.user_a_id = dc.user_a_id
            AND uc.user_b_id = dc.user_b_id
            AND uc.status = 'ACTIVE'
      )
),
paged AS (
    SELECT dm.id, dm.conversation_id, dm.sender_user_id, dm.content, dm.created_at, dm.updated_at
    FROM direct_messages dm
    JOIN authorized a
        ON a.id = dm.conversation_id
    ORDER BY dm.id DESC
    LIMIT sqlc.arg('limit_count')
    OFFSET sqlc.arg('offset_count')
)
SELECT *
FROM paged
ORDER BY id ASC;

-- name: CreateDirectMessage :one
WITH authorized AS (
    SELECT dc.id
    FROM direct_conversations dc
    JOIN direct_conversation_participants p
        ON p.conversation_id = dc.id
       AND p.user_id = sqlc.arg('sender_user_id')
    WHERE dc.id = sqlc.arg('conversation_id')
      AND EXISTS (
          SELECT 1
          FROM user_connections uc
          WHERE uc.user_a_id = dc.user_a_id
            AND uc.user_b_id = dc.user_b_id
            AND uc.status = 'ACTIVE'
      )
)
INSERT INTO direct_messages (
    conversation_id,
    sender_user_id,
    content
)
SELECT
    id,
    sqlc.arg('sender_user_id'),
    btrim(sqlc.arg('content'))
FROM authorized
RETURNING *;

-- name: TouchDirectConversationAfterMessage :exec
UPDATE direct_conversations
SET last_message_at = sqlc.arg('last_message_at'),
    updated_at = NOW()
WHERE id = sqlc.arg('conversation_id');

-- name: MarkDirectConversationRead :one
WITH authorized AS (
    SELECT p.conversation_id
    FROM direct_conversation_participants p
    JOIN direct_conversations dc
        ON dc.id = p.conversation_id
    WHERE p.conversation_id = sqlc.arg('conversation_id')
      AND p.user_id = sqlc.arg('user_id')
      AND EXISTS (
          SELECT 1
          FROM user_connections uc
          WHERE uc.user_a_id = dc.user_a_id
            AND uc.user_b_id = dc.user_b_id
            AND uc.status = 'ACTIVE'
      )
),
latest AS (
    SELECT dm.id AS last_message_id, dm.created_at AS last_message_at
    FROM direct_messages dm
    JOIN authorized a
        ON a.conversation_id = dm.conversation_id
    ORDER BY dm.id DESC
    LIMIT 1
)
UPDATE direct_conversation_participants p
SET last_read_message_id = (SELECT last_message_id FROM latest),
    last_read_at = COALESCE((SELECT last_message_at FROM latest), NOW()),
    updated_at = NOW()
WHERE p.conversation_id = (SELECT conversation_id FROM authorized)
  AND p.user_id = sqlc.arg('user_id')
RETURNING *;
