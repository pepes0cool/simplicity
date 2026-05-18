-- name: ListPublicWorkouts :many
SELECT
    id, title, description, difficulty, category, duration_min, calories_burned,
    created_by, created_for, published, image_url, like_count, dislike_count, created_at
FROM workouts
WHERE published = true
  AND (sqlc.narg('difficulty')::difficulty_level IS NULL OR difficulty = sqlc.narg('difficulty')::difficulty_level)
  AND (sqlc.narg('category')::workout_category IS NULL OR category = sqlc.narg('category')::workout_category)
  AND (sqlc.narg('min_calories')::integer IS NULL OR calories_burned >= sqlc.narg('min_calories')::integer)
  AND (sqlc.narg('max_calories')::integer IS NULL OR calories_burned <= sqlc.narg('max_calories')::integer)
ORDER BY
    CASE WHEN sqlc.arg('sort_by')::text = 'likes' THEN like_count END DESC NULLS LAST,
    CASE WHEN sqlc.arg('sort_by')::text = 'dislikes' THEN dislike_count END DESC NULLS LAST,
    created_at DESC
    LIMIT sqlc.arg('limit') OFFSET sqlc.arg('offset');

-- name: ListMyWorkouts :many
SELECT
    id, title, description, difficulty, category, duration_min, calories_burned,
    created_by, created_for, published, image_url, like_count, dislike_count, created_at
FROM workouts
WHERE
    (
        -- 1. I am the client it was made for
        created_for = sqlc.arg('user_id')
            -- 2. I created it (unassigned OR assigned to an active client)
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
            -- 3. It was explicitly shared with me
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
    total_calories_burned,
    start_time
) VALUES (
             $1, $2, $3, $4, $5, NOW()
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
    w.calories_burned as calories,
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


-- name: CountWorkoutExercises :one
SELECT COUNT(*)::int
FROM workout_exercises
WHERE workout_id = sqlc.arg('workout_id');

-- name: DeleteWorkoutExercise :one
WITH deleted AS (
    DELETE FROM workout_exercises we
    USING workouts w
    WHERE we.id = sqlc.arg('workout_exercise_id')
      AND we.workout_id = sqlc.arg('workout_id')
      AND w.id = we.workout_id
      AND w.created_by = sqlc.arg('user_id')
    RETURNING we.id, we.workout_id
),
renumbered AS (
    UPDATE workout_exercises we
    SET order_no = ranked.new_order_no
    FROM (
        SELECT id, ROW_NUMBER() OVER (ORDER BY order_no, id)::int AS new_order_no
        FROM workout_exercises
        WHERE workout_id = (SELECT workout_id FROM deleted)
    ) ranked
    WHERE we.id = ranked.id
    RETURNING we.id
)
SELECT id, workout_id
FROM deleted;

-- name: DeleteWorkout :one
DELETE FROM workouts
WHERE id = sqlc.arg('id')
  AND created_by = sqlc.arg('user_id')
RETURNING id, created_by;

-- name: LogWorkoutSet :one
INSERT INTO workout_exercise_session_sets (
    blueprint_id,
    set_number,
    weight_kg,
    reps_completed,
    time_taken_seconds
) VALUES (
             sqlc.arg('blueprint_id'),
             COALESCE((SELECT MAX(set_number) FROM workout_exercise_session_sets WHERE blueprint_id = sqlc.arg('blueprint_id')), 0) + 1,
             sqlc.arg('weight_kg'),
             sqlc.arg('reps_completed'),
             sqlc.arg('time_taken_seconds')
         ) RETURNING *;
-- name: GetNextSessionStep :one
SELECT
    b.id AS blueprint_id,
    b.exercise_name_snapshot,
    b.order_no,
    b.sets AS target_sets,
    b.min_reps,
    b.max_reps,
    b.rest_seconds,
    b.tempo,
    COUNT(s.id)::int AS completed_sets
FROM session_exercises_blueprint b
         LEFT JOIN workout_exercise_session_sets s ON b.id = s.blueprint_id
WHERE b.session_id = sqlc.arg('session_id')
GROUP BY b.id, b.exercise_name_snapshot, b.order_no, b.sets
-- Only return blueprints where they haven't finished all the sets yet
HAVING COUNT(s.id) < b.sets
ORDER BY b.order_no ASC
    LIMIT 1;

-- name: GetActiveSession :one
SELECT
    id AS session_id,
    workout_id,
    workout_title_snapshot,
    start_time
FROM workout_sessions
WHERE user_id = sqlc.arg('user_id')
  AND end_time IS NULL
ORDER BY start_time DESC
    LIMIT 1;

-- name: CompleteWorkoutSession :one
WITH session_stats AS (
    SELECT
        ws.id,
        u.weight_kg,
        ws.workout_category_snapshot,
        EXTRACT(EPOCH FROM (NOW() - ws.start_time)) / 60.0 AS actual_minutes,

        -- 1. Get exact lifting time
        (
            SELECT COALESCE(SUM(time_taken_seconds), 0) / 60.0
            FROM workout_exercise_session_sets wess
                     JOIN session_exercises_blueprint b ON wess.blueprint_id = b.id
            WHERE b.session_id = ws.id
        ) AS exact_active_minutes,

        -- 2. Get the exact prescribed rest for the sets they actually did
        (
            SELECT COALESCE(SUM(b.rest_seconds), 0) / 60.0
            FROM workout_exercise_session_sets wess
                     JOIN session_exercises_blueprint b ON wess.blueprint_id = b.id
            WHERE b.session_id = ws.id
        ) AS prescribed_rest_minutes,

        -- 3. Count sets for transition buffers
        (
            SELECT COUNT(wess.id)
            FROM workout_exercise_session_sets wess
                     JOIN session_exercises_blueprint b ON wess.blueprint_id = b.id
            WHERE b.session_id = ws.id
        ) AS total_completed_sets

    FROM workout_sessions ws
             JOIN users u ON ws.user_id = u.id
    WHERE ws.id = sqlc.arg('session_id') AND ws.user_id = sqlc.arg('user_id')
),
     calculated_metrics AS (
         SELECT
             id,
             weight_kg,
             LEAST(
                     actual_minutes,
                     exact_active_minutes + prescribed_rest_minutes + (total_completed_sets * 1.0)
             ) AS effective_minutes,

             CASE workout_category_snapshot
                 WHEN 'HIIT' THEN 8.0
                 WHEN 'CARDIO' THEN 7.0
                 WHEN 'STRENGTH' THEN 5.0
                 WHEN 'YOGA' THEN 3.0
                 WHEN 'PILATES' THEN 3.0
                 WHEN 'MOBILITY' THEN 2.5
                 ELSE 4.0
                 END AS met_value
         FROM session_stats
     )
UPDATE workout_sessions ws
SET
    end_time = NOW(),
    total_calories_burned = (
        SELECT (met_value * 3.5 * weight_kg / 200.0) * effective_minutes
        FROM calculated_metrics
    )
WHERE ws.id = sqlc.arg('session_id')
  AND ws.user_id = sqlc.arg('user_id')
  AND ws.end_time IS NULL
    RETURNING *;

-- name: GetSessionSummary :one
SELECT
    ws.id AS session_id,
    ws.workout_title_snapshot,
    ws.start_time,
    ws.end_time,
    ws.total_calories_burned,
    FLOOR(EXTRACT(EPOCH FROM (ws.end_time - ws.start_time)) / 60)::int AS duration_minutes,
    (CAST(EXTRACT(EPOCH FROM (ws.end_time - ws.start_time)) AS int) % 60)::int AS duration_seconds,
    COALESCE(SUM(wess.weight_kg * wess.reps_completed), 0)::float AS total_volume_kg,
    COUNT(wess.id)::int AS total_sets_completed
FROM workout_sessions ws
         LEFT JOIN session_exercises_blueprint seb ON ws.id = seb.session_id
         LEFT JOIN workout_exercise_session_sets wess ON seb.id = wess.blueprint_id
WHERE ws.id = sqlc.arg('session_id') AND ws.user_id = sqlc.arg('user_id')
GROUP BY ws.id;

-- name: GetDailyWorkoutCaloriesBurned :one
SELECT COALESCE(SUM(total_calories_burned), 0)::float
FROM workout_sessions
WHERE user_id = sqlc.arg('user_id')
  AND start_time >= sqlc.arg('start_time')
  AND start_time < sqlc.arg('end_time');

-- name: GetWorkoutHistory :many
SELECT
    ws.id,
    ws.workout_id,
    ws.workout_title_snapshot AS title,
    ws.workout_category_snapshot AS category,
    ws.start_time,
    ws.end_time,
    ws.total_calories_burned,
    ws.notes,
    COUNT(seb.id) AS exercise_count
FROM workout_sessions ws
         LEFT JOIN session_exercises_blueprint seb ON ws.id = seb.session_id
WHERE ws.user_id = $1 AND ws.end_time IS NOT NULL
GROUP BY ws.id
ORDER BY ws.start_time DESC;

-- name: GetWorkoutHistoryDetail :one
SELECT
    ws.id,
    ws.workout_title_snapshot,
    ws.start_time,
    ws.end_time,
    (
        SELECT json_agg(ex_data)
        FROM (
                 SELECT
                     seb.exercise_name_snapshot,
                     (
                         SELECT json_agg(set_data)
                         FROM (
                                  SELECT set_number, weight_kg, reps_completed
                                  FROM workout_exercise_session_sets
                                  WHERE blueprint_id = seb.id
                                  ORDER BY set_number ASC
                              ) set_data
                     ) as sets
                 FROM session_exercises_blueprint seb
                 WHERE seb.session_id = ws.id
                 ORDER BY seb.order_no ASC
             ) ex_data
    ) as exercises
FROM workout_sessions ws
WHERE ws.id = sqlc.arg('workout_id') AND ws.user_id = $2;


-- name: GetWorkoutDetail :one
SELECT
    w.id, w.title, w.description, w.difficulty, w.category, w.duration_min, w.calories_burned,
    w.created_by, w.created_for, w.published, w.image_url, w.like_count, w.dislike_count, w.created_at,
    (
        SELECT COUNT(DISTINCT d.plan_id)::int
        FROM ai_plan_day_workouts apw
        JOIN ai_plan_days d ON d.id = apw.day_id
        JOIN ai_plans p ON p.id = d.plan_id
        WHERE apw.workout_id = w.id
          AND p.status <> 'ARCHIVED'
    ) AS ai_plan_link_count,
    (
        SELECT COALESCE(json_agg(
                                json_build_object(
                                        'workout_exercise_id', we.id,
                                        'exercise_id', e.id,
                                        'name', e.name,
                                        'equipment', e.equipment,
                                        'order_no', we.order_no,
                                        'sets', we.sets,
                                        'reps', we.reps,
                                        'min_reps', we.min_reps,
                                        'max_reps', we.max_reps,
                                        'rest_seconds', we.rest_seconds,
                                        'tempo', we.tempo,
                                        'unilateral', we.unilateral,
                                        'first_image_url', (
                                            SELECT image_url
                                            FROM exercise_images ei
                                            WHERE ei.exercise_id = e.id
                                            ORDER BY ei.position_no ASC
                                            LIMIT 1
                                    )
                                ) ORDER BY we.order_no ASC
                        ), '[]'::json)
        FROM workout_exercises we
                 JOIN exercises e ON e.id = we.exercise_id
        WHERE we.workout_id = w.id
    ) AS exercises
FROM workouts w
WHERE w.id = sqlc.arg('workout_id')
  AND (
    -- 1. It is public
    w.published = true
        -- 2. I am the client it was made for
        OR w.created_for = sqlc.arg('user_id')
        -- 3. STRICT AUTHOR CHECK: I created it, AND (it's unassigned OR assigned to an active client)
        OR (
        w.created_by = sqlc.arg('user_id')
            AND (
            w.created_for IS NULL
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
        -- 4. It was shared with me
        OR EXISTS (
        SELECT 1 FROM workout_visibility wv
        WHERE wv.workout_id = w.id AND wv.user_id = sqlc.arg('user_id')
    )
    );

-- name: UpdateWorkoutImage :one
UPDATE workouts
SET image_url = sqlc.arg('image_url'),
    updated_at = NOW()
WHERE id = sqlc.arg('id')
RETURNING id, image_url;
