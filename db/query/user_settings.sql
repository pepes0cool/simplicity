-- name: GetUserSettings :one
SELECT * FROM user_settings
WHERE user_id = $1
LIMIT 1;

-- name: CreateDefaultUserSettings :one
INSERT INTO user_settings (user_id)
VALUES ($1)
ON CONFLICT (user_id) DO UPDATE
SET updated_at = user_settings.updated_at
RETURNING *;

-- name: UpsertUserSettings :one
INSERT INTO user_settings (
    user_id,
    language,
    theme,
    unit_system,
    push_notifications_enabled,
    nearby_discoverable,
    public_profile,
    show_workout_stats,
    show_nutrition_stats,
    workout_sessions_per_week,
    preferred_workout_duration_minutes
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11
)
ON CONFLICT (user_id) DO UPDATE SET
    language = EXCLUDED.language,
    theme = EXCLUDED.theme,
    unit_system = EXCLUDED.unit_system,
    push_notifications_enabled = EXCLUDED.push_notifications_enabled,
    nearby_discoverable = EXCLUDED.nearby_discoverable,
    public_profile = EXCLUDED.public_profile,
    show_workout_stats = EXCLUDED.show_workout_stats,
    show_nutrition_stats = EXCLUDED.show_nutrition_stats,
    workout_sessions_per_week = EXCLUDED.workout_sessions_per_week,
    preferred_workout_duration_minutes = EXCLUDED.preferred_workout_duration_minutes,
    updated_at = NOW()
RETURNING *;

-- name: UpdateWorkoutSettings :one
UPDATE user_settings
SET
    workout_sessions_per_week = $2,
    preferred_workout_duration_minutes = $3,
    updated_at = NOW()
WHERE user_id = $1
RETURNING *;

-- name: UpdatePrivacySettings :one
UPDATE user_settings
SET
    nearby_discoverable = $2,
    public_profile = $3,
    show_workout_stats = $4,
    show_nutrition_stats = $5,
    updated_at = NOW()
WHERE user_id = $1
RETURNING *;
