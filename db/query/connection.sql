-- name: CreateConnectionRequest :one
INSERT INTO user_connections (
    user_a_id,
    user_b_id,
    initiated_by,
    connection_type
) VALUES (
             LEAST(sqlc.arg('requester_id')::int, sqlc.arg('target_id')::int),
             GREATEST(sqlc.arg('requester_id')::int, sqlc.arg('target_id')::int),
             sqlc.arg('requester_id'),
             sqlc.arg('connection_type')::connection_type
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