-- name: ListWorkouts :many
SELECT
    id, title, description, difficulty, category, duration_min, calories_burned,
    created_by, created_for, published, image_url, like_count, dislike_count, created_at
FROM workouts
WHERE
    published = sqlc.arg('is_published')::bool
    AND (
        -- 1. It is public
        sqlc.arg('is_published')::bool = true
        -- 2. I am the client it was made for
        OR created_for = sqlc.arg('user_id')
        -- 3. STRICT AUTHOR CHECK: I created it, AND (it's unassigned OR assigned to an active client)
        OR (
            created_by = sqlc.arg('user_id')
            AND (
                created_for IS NULL
                OR EXISTS (
                    SELECT 1 FROM user_connections uc
                    WHERE
                        uc.user_a_id = LEAST(sqlc.arg('user_id')::int, workouts.created_for)
                        AND uc.user_b_id = GREATEST(sqlc.arg('user_id')::int, workouts.created_for)
                        AND uc.status = 'ACTIVE'
                        AND uc.connection_type = 'TRAINER_CLIENT'
                )
            )
        )
        -- 4. It was shared with me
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
             $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11
         ) RETURNING *;

-- name: GetWorkoutTemplateForSession :many
SELECT
    w.title AS workout_title_snapshot,
    w.category AS workout_category_snapshot,
    we.exercise_id,
    e.name AS exercise_name_snapshot,
    we.order_no,
    we.sets,
    we.reps,
    we.min_reps,
    we.max_reps,
    we.rest_seconds,
    we.tempo,
    we.unilateral
FROM workouts w
         JOIN workout_exercises we ON w.id = we.workout_id
         JOIN exercises e ON we.exercise_id = e.id
WHERE w.id = sqlc.arg('workout_id')
  AND (
    w.published = true
        OR w.created_for = sqlc.arg('user_id')
        OR (
        w.created_by = sqlc.arg('user_id')
            AND (
            w.created_for IS NULL
                OR w.created_for = sqlc.arg('user_id')
                OR EXISTS (
                SELECT 1 FROM user_connections uc
                WHERE
                    uc.user_a_id = LEAST(sqlc.arg('user_id')::int, w.created_for)
                  AND uc.user_b_id = GREATEST(sqlc.arg('user_id')::int, w.created_for)
                  AND uc.status = 'ACTIVE'
                  AND uc.connection_type = 'TRAINER_CLIENT'
            )
            )
        )
        OR EXISTS (
        SELECT 1 FROM workout_visibility wv
        WHERE wv.workout_id = w.id AND wv.user_id = sqlc.arg('user_id')
    )
    )
ORDER BY we.order_no;


-- name: LogWorkoutSet :one
    INSERT INTO workout_exercise_session_sets (
    blueprint_id,
    set_number,
    weight_kg,
    reps_completed
) VALUES (
    $1, $2, $3, $4
    ) RETURNING *;

-- name: GetNextSessionStep :one
SELECT
    b.id AS blueprint_id,
    b.exercise_name_snapshot,
    b.order_no,
    b.sets AS target_sets,
    COUNT(s.id)::int AS completed_sets
FROM session_exercises_blueprint b
         LEFT JOIN workout_exercise_session_sets s ON b.id = s.blueprint_id
WHERE b.session_id = sqlc.arg('session_id')
GROUP BY b.id, b.exercise_name_snapshot, b.order_no, b.sets
-- Only return blueprints where they haven't finished all the sets yet
HAVING COUNT(s.id) < b.sets
ORDER BY b.order_no ASC
    LIMIT 1;