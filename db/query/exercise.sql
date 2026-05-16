-- name: ListExercises :many
SELECT
    e.id,
    e.name,
    e.force,
    e.level,
    e.mechanic,
    e.equipment,
    e.category,
    e.created_at,
    e.updated_at,
    ei.image_url
FROM exercises e
         LEFT JOIN LATERAL (
    SELECT image_url
    FROM exercise_images
    WHERE exercise_id = e.id
    ORDER BY position_no ASC
        LIMIT 1
) ei ON true
WHERE (
    sqlc.narg('query')::text IS NULL
    OR e.name ILIKE '%' || sqlc.narg('query')::text || '%'
    OR e.category::text ILIKE '%' || sqlc.narg('query')::text || '%'
    OR e.equipment::text ILIKE '%' || sqlc.narg('query')::text || '%'
    OR EXISTS (
        SELECT 1
        FROM exercise_muscles em
        WHERE em.exercise_id = e.id
          AND em.muscle_name::text ILIKE '%' || sqlc.narg('query')::text || '%'
    )
)
  AND (sqlc.narg('category')::text IS NULL OR e.category::text = lower(sqlc.narg('category')::text))
  AND (sqlc.narg('equipment')::text IS NULL OR e.equipment::text = lower(sqlc.narg('equipment')::text))
  AND (sqlc.narg('level')::text IS NULL OR e.level::text = upper(sqlc.narg('level')::text))
  AND (
    sqlc.narg('muscle')::text IS NULL
    OR EXISTS (
        SELECT 1
        FROM exercise_muscles em
        WHERE em.exercise_id = e.id
          AND em.muscle_name::text = lower(sqlc.narg('muscle')::text)
    )
)
ORDER BY e.name
    LIMIT sqlc.arg('limit') OFFSET sqlc.arg('offset');


-- name: GetExerciseInfo :one
SELECT
    e.id,
    e.name,
    e.force,
    e.level,
    e.mechanic,
    e.equipment,
    e.category,
    e.created_at,
    e.updated_at,
    COALESCE(i.instructions, '[]'::json) AS instructions,
    COALESCE(m.muscles, '[]'::json) AS muscles
FROM exercises e
         LEFT JOIN (
    SELECT
        exercise_id,
        json_agg(
                json_build_object(
                        'step_no', step_no,
                        'text', text
                ) ORDER BY step_no ASC
        ) AS instructions
    FROM exercise_instructions
    GROUP BY exercise_id
) i ON i.exercise_id = e.id
         LEFT JOIN (
    SELECT
        exercise_id,
        json_agg(
                json_build_object(
                        'role', role,
                        'muscle_name', muscle_name
                )
        ) AS muscles
    FROM exercise_muscles
    GROUP BY exercise_id
) m ON m.exercise_id = e.id
WHERE e.id = sqlc.arg('exercise_id');

-- name: GetExerciseImagesById :many
SELECT image_url, position_no
FROM exercise_images
WHERE exercise_id = $1
ORDER BY position_no;

-- name: CreateWorkout :one
INSERT INTO workouts (
    title, description, difficulty, category, duration_min, calories_burned, created_by, published, image_url, created_for
)
VALUES (
           $1, $2, $3, $4, $5, $6, $7, COALESCE($8, false), $9, $10
       )
    RETURNING id, title, description, difficulty, category, duration_min, calories_burned, created_by, published, created_at, image_url, created_for;


-- name: AddWorkoutExercise :exec
INSERT INTO workout_exercises (
    workout_id,
    exercise_id,
    order_no,
    sets,
    reps,
    min_reps,
    max_reps,
    rest_seconds,
    tempo,
    unilateral
)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, COALESCE($10, false));

-- name: CreateExercise :one
INSERT INTO exercises (
    id, name, force, level, mechanic, equipment, category
) VALUES (
    $1, $2, $3, $4, $5, $6, $7
) RETURNING *;

-- name: AddExerciseMuscle :one
INSERT INTO exercise_muscles (
    exercise_id, role, muscle_name
) VALUES (
    $1, $2, $3
) RETURNING *;

-- name: AddExerciseInstruction :one
INSERT INTO exercise_instructions (
    exercise_id, step_no, text
) VALUES (
    $1, $2, $3
) RETURNING *;

-- name: AddExerciseImage :one
INSERT INTO exercise_images (
    exercise_id, image_url, position_no
) VALUES (
    $1, $2, $3
) RETURNING *;

-- name: DeleteExercise :exec
DELETE FROM exercises
WHERE id = $1;
