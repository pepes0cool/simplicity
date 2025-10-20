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