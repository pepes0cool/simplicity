-- name: CreateUserBodyMetric :one
INSERT INTO user_body_metrics (
    user_id,
    height_cm,
    weight_kg,
    source,
    recorded_at
) VALUES (
    $1, $2, $3, $4, COALESCE(sqlc.narg('recorded_at'), NOW())
)
RETURNING *;

-- name: GetLatestUserBodyMetric :one
SELECT *
FROM user_body_metrics
WHERE user_id = $1
ORDER BY recorded_at DESC, id DESC
LIMIT 1;

-- name: ListUserBodyMetricsBetween :many
SELECT *
FROM user_body_metrics
WHERE user_id = sqlc.arg('user_id')
  AND recorded_at >= sqlc.arg('start_time')
  AND recorded_at < sqlc.arg('end_time')
ORDER BY recorded_at ASC, id ASC;

-- name: CountUserBodyMetrics :one
SELECT COUNT(*)
FROM user_body_metrics
WHERE user_id = $1;
