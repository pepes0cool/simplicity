-- name: ListUsers :many
SELECT * FROM users
ORDER BY created_at DESC
LIMIT sqlc.arg('limit_count')::int OFFSET sqlc.arg('offset_count')::int;

-- name: CountTotalUsers :one
SELECT COUNT(*) FROM users;

-- name: ListActiveUsers :many
SELECT DISTINCT u.* 
FROM users u
LEFT JOIN workout_sessions ws ON ws.user_id = u.id AND ws.start_time >= NOW() - INTERVAL '30 days'
WHERE u.updated_at >= NOW() - INTERVAL '30 days' OR ws.id IS NOT NULL
ORDER BY u.created_at DESC
LIMIT sqlc.arg('limit_count')::int OFFSET sqlc.arg('offset_count')::int;

-- name: CountActiveUsers :one
SELECT COUNT(DISTINCT u.id)
FROM users u
LEFT JOIN workout_sessions ws ON ws.user_id = u.id AND ws.start_time >= NOW() - INTERVAL '30 days'
WHERE u.updated_at >= NOW() - INTERVAL '30 days' OR ws.id IS NOT NULL;

-- name: CountNewUsersLastDays :one
SELECT COUNT(*) FROM users
WHERE created_at >= NOW() - CAST(sqlc.arg('days')::text || ' days' AS INTERVAL);
