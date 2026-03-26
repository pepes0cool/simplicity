-- name: CreateConnectionRequest :one
-- Sharing flags are derived from connection_type:
--   TRAINER_CLIENT    → both users share workouts
--   NUTRITIONIST_CLIENT → both users share nutrition
--   FRIEND            → no sharing by default
INSERT INTO user_connections (
    user_a_id,
    user_b_id,
    initiated_by,
    connection_type,
    user_a_shares_nutrition,
    user_b_shares_nutrition,
    user_a_shares_workouts,
    user_b_shares_workouts,
    user_a_notes,
    user_b_notes
) VALUES (
    LEAST(sqlc.arg('requester_id')::int, sqlc.arg('target_id')::int),
    GREATEST(sqlc.arg('requester_id')::int, sqlc.arg('target_id')::int),
    sqlc.arg('requester_id'),
    sqlc.arg('connection_type')::connection_type,
    -- nutrition: only shared for NUTRITIONIST_CLIENT
    sqlc.arg('connection_type')::connection_type = 'NUTRITIONIST_CLIENT',
    sqlc.arg('connection_type')::connection_type = 'NUTRITIONIST_CLIENT',
    -- workouts: only shared for TRAINER_CLIENT
    sqlc.arg('connection_type')::connection_type = 'TRAINER_CLIENT',
    sqlc.arg('connection_type')::connection_type = 'TRAINER_CLIENT',
    -- notes: only the requester's side gets the note
    CASE WHEN sqlc.arg('requester_id')::int < sqlc.arg('target_id')::int THEN sqlc.narg('notes')::text ELSE NULL END,
    CASE WHEN sqlc.arg('requester_id')::int > sqlc.arg('target_id')::int THEN sqlc.narg('notes')::text ELSE NULL END
) RETURNING *;

-- name: CheckActiveConnection :one
SELECT EXISTS (
    SELECT 1
    FROM user_connections
    WHERE
        user_a_id = LEAST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
      AND user_b_id = GREATEST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
      AND status = 'ACTIVE'
      AND connection_type = sqlc.arg('connection_type')::connection_type
);

-- name: GetConnection :one
SELECT * FROM user_connections
WHERE user_a_id = LEAST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
  AND user_b_id = GREATEST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
LIMIT 1;

-- name: GetUserConnections :many
SELECT c.id, c.user_a_id, c.user_b_id, c.status, c.connection_type, c.created_at,
       u.id AS connected_user_id, u.first_name, u.last_name, u.profile_picture_url
FROM user_connections c
JOIN users u ON
    (c.user_a_id = sqlc.arg('user_id') AND c.user_b_id = u.id) OR
    (c.user_b_id = sqlc.arg('user_id') AND c.user_a_id = u.id)
WHERE (c.user_a_id = sqlc.arg('user_id') OR c.user_b_id = sqlc.arg('user_id'))
  AND c.status = 'ACTIVE';

-- name: GetPendingConnectionRequests :many
SELECT c.id, c.user_a_id, c.user_b_id, c.status, c.initiated_by, c.connection_type, c.created_at,
       CASE WHEN c.initiated_by = c.user_a_id THEN c.user_a_notes ELSE c.user_b_notes END AS requester_note,
       u.id AS requester_id, u.first_name, u.last_name, u.profile_picture_url
FROM user_connections c
JOIN users u ON c.initiated_by = u.id
WHERE (c.user_a_id = sqlc.arg('user_id') OR c.user_b_id = sqlc.arg('user_id'))
  AND c.initiated_by != sqlc.arg('user_id')
  AND c.status = 'PENDING';

-- name: UpdateConnectionStatus :one
UPDATE user_connections
SET status = sqlc.arg('status')::connection_status,
    updated_at = NOW()
WHERE user_a_id = LEAST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
  AND user_b_id = GREATEST(sqlc.arg('user_1')::int, sqlc.arg('user_2')::int)
RETURNING *;
