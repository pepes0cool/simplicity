-- name: ListWorkouts :many
SELECT
    id, title, description, difficulty, category, duration_min, calories_burned,
    created_by, created_for, published, image_url, like_count, dislike_count, created_at
FROM workouts
WHERE
    published = sqlc.arg('is_published')::bool
    AND (
        sqlc.arg('is_published')::bool = true
        OR created_by = sqlc.arg('user_id')
        OR created_for = sqlc.arg('user_id')
        OR EXISTS (
            SELECT 1 FROM workout_visibility wv
            WHERE wv.workout_id = workouts.id AND wv.user_id = sqlc.arg('user_id')
        )
    )
    AND (sqlc.narg('difficulty')::difficulty_level IS NULL OR difficulty = sqlc.narg('difficulty')::difficulty_level)
    AND (sqlc.narg('category')::workout_category IS NULL OR category = sqlc.narg('category')::workout_category)
    AND (sqlc.narg('min_calories')::integer IS NULL OR calories_burned >= sqlc.narg('min_calories')::integer)
    AND (sqlc.narg('max_calories')::integer IS NULL OR calories_burned <= sqlc.narg('max_calories')::integer)
    AND (sqlc.narg('target_user')::integer IS NULL OR created_for = sqlc.narg('target_user')::integer)
ORDER BY
    CASE WHEN sqlc.arg('sort_by')::text = 'likes' THEN like_count END DESC NULLS LAST,
    CASE WHEN sqlc.arg('sort_by')::text = 'dislikes' THEN dislike_count END DESC NULLS LAST,
    created_at DESC
LIMIT sqlc.arg('limit') OFFSET sqlc.arg('offset');


-- name: CreateWorkoutSession :one
INSERT INTO workout_sessions (
    user_id,
    workout_id,
    workout_title_snapshot,
    workout_category_snapshot,
    start_time
) VALUES (
             $1, $2, $3, $4, NOW()
         ) RETURNING *;

-- name: CreateSessionExerciseBlueprint :one
INSERT INTO session_exercises_blueprint (
    session_id,
    exercise_id,
    exercise_name_snapshot,
    order_no,
    sets,
    reps,
    min_reps,
    max_reps,
    rest_seconds,
    tempo,
    unilateral
) VALUES (
             $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, COALESCE($11, false)
         ) RETURNING *;