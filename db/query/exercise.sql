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
ORDER BY e.name
    LIMIT $1 OFFSET $2;


-- name: GetExerciseInfo :one
SELECT
    id, name, force, level, mechanic, equipment, category, created_at, updated_at
FROM exercises
WHERE id = $1;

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