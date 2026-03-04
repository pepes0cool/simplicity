-- name: ListWorkouts :many
SELECT
    id, title, description, difficulty, category, duration_min, calories_burned, created_by, published, image_url, like_count, dislike_count, created_at
FROM workouts
WHERE
    published = sqlc.arg('is_published')::bool
    AND (
        sqlc.arg('is_published')::bool = true
        OR created_by = sqlc.arg('user_id')
    )
    AND (sqlc.narg('difficulty')::difficulty_level IS NULL OR difficulty = sqlc.narg('difficulty')::difficulty_level)
    AND (sqlc.narg('category')::workout_category IS NULL OR category = sqlc.narg('category')::workout_category)
    AND (sqlc.narg('min_calories')::integer IS NULL OR calories_burned >= sqlc.narg('min_calories')::integer)
    AND (sqlc.narg('max_calories')::integer IS NULL OR calories_burned <= sqlc.narg('max_calories')::integer)
ORDER BY
    CASE WHEN sqlc.arg('sort_by')::text = 'likes' THEN like_count END DESC NULLS LAST,
    CASE WHEN sqlc.arg('sort_by')::text = 'dislikes' THEN dislike_count END DESC NULLS LAST,
    created_at DESC
LIMIT sqlc.arg('limit') OFFSET sqlc.arg('offset');