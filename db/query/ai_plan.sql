-- name: ListAIPlanCandidateWorkouts :many
SELECT
    w.id,
    w.title,
    w.description,
    w.difficulty,
    w.category,
    w.duration_min,
    w.calories_burned,
    w.image_url,
    w.created_by,
    w.created_for,
    w.published
FROM workouts w
WHERE
    w.published = true
    OR w.created_for = sqlc.arg('user_id')
    OR (
        w.created_by = sqlc.arg('user_id')
        AND (
            w.created_for IS NULL
            OR w.created_for = sqlc.arg('user_id')
            OR EXISTS (
                SELECT 1
                FROM user_connections uc
                WHERE uc.user_a_id = LEAST(sqlc.arg('user_id')::int, w.created_for)
                  AND uc.user_b_id = GREATEST(sqlc.arg('user_id')::int, w.created_for)
                  AND uc.status = 'ACTIVE'
                  AND uc.connection_type = 'TRAINER_CLIENT'
            )
        )
    )
    OR EXISTS (
        SELECT 1
        FROM workout_visibility wv
        WHERE wv.workout_id = w.id
          AND wv.user_id = sqlc.arg('user_id')
    )
ORDER BY w.created_at DESC, w.id DESC;

-- name: GetAIPlanWorkoutsByIDs :many
SELECT
    w.id,
    w.title,
    w.description,
    w.difficulty,
    w.category,
    w.duration_min,
    w.calories_burned,
    w.image_url,
    w.created_by,
    w.created_for,
    w.published
FROM workouts w
WHERE w.id = ANY(sqlc.arg('ids')::int[])
  AND (
    w.published = true
    OR w.created_for = sqlc.arg('user_id')
    OR (
        w.created_by = sqlc.arg('user_id')
        AND (
            w.created_for IS NULL
            OR w.created_for = sqlc.arg('user_id')
            OR EXISTS (
                SELECT 1
                FROM user_connections uc
                WHERE uc.user_a_id = LEAST(sqlc.arg('user_id')::int, w.created_for)
                  AND uc.user_b_id = GREATEST(sqlc.arg('user_id')::int, w.created_for)
                  AND uc.status = 'ACTIVE'
                  AND uc.connection_type = 'TRAINER_CLIENT'
            )
        )
    )
    OR EXISTS (
        SELECT 1
        FROM workout_visibility wv
        WHERE wv.workout_id = w.id
          AND wv.user_id = sqlc.arg('user_id')
    )
  )
ORDER BY w.id ASC;

-- name: DeactivateCurrentAIPlans :exec
UPDATE ai_plans
SET is_current = false,
    status = CASE
        WHEN status = 'ACTIVE' THEN 'SUPERSEDED'::ai_plan_status
        ELSE status
    END,
    updated_at = NOW()
WHERE user_id = sqlc.arg('user_id')
  AND is_current = true;

-- name: ArchiveCurrentAIPlans :exec
UPDATE ai_plans
SET is_current = false,
    status = 'ARCHIVED'::ai_plan_status,
    archived_at = NOW(),
    archive_expires_at = NOW() + INTERVAL '30 days',
    updated_at = NOW()
WHERE user_id = sqlc.arg('user_id')
  AND is_current = true;

-- name: LinkArchivedAIPlansToReplacement :exec
UPDATE ai_plans
SET replaced_by_plan_id = sqlc.arg('replacement_plan_id'),
    updated_at = NOW()
WHERE user_id = sqlc.arg('user_id')
  AND status = 'ARCHIVED'::ai_plan_status
  AND replaced_by_plan_id IS NULL
  AND archived_at IS NOT NULL;

-- name: DeleteExpiredArchivedAIPlans :execrows
DELETE FROM ai_plans
WHERE status = 'ARCHIVED'::ai_plan_status
  AND archive_expires_at IS NOT NULL
  AND archive_expires_at < NOW();

-- name: ClearRecommendedAIPlans :exec
UPDATE ai_plans
SET is_recommended = false,
    updated_at = NOW()
WHERE user_id = sqlc.arg('user_id')
  AND is_recommended = true;

-- name: CreateAIPlan :one
INSERT INTO ai_plans (
    user_id,
    title,
    summary,
    status,
    source,
    is_current,
    is_recommended,
    adjusted_from_plan_id,
    adjustment_type,
    primary_goal,
    sessions_per_week,
    daily_target_calories,
    daily_target_protein_g,
    daily_target_carbs_g,
    daily_target_fat_g,
    start_date,
    end_date
) VALUES (
    sqlc.arg('user_id'),
    sqlc.arg('title'),
    sqlc.arg('summary'),
    sqlc.arg('status'),
    sqlc.arg('source'),
    sqlc.arg('is_current'),
    sqlc.arg('is_recommended'),
    sqlc.narg('adjusted_from_plan_id'),
    sqlc.narg('adjustment_type'),
    sqlc.narg('primary_goal'),
    sqlc.arg('sessions_per_week'),
    sqlc.arg('daily_target_calories'),
    sqlc.arg('daily_target_protein_g'),
    sqlc.arg('daily_target_carbs_g'),
    sqlc.arg('daily_target_fat_g'),
    sqlc.arg('start_date'),
    sqlc.arg('end_date')
) RETURNING *;

-- name: CreateAIPlanDay :one
INSERT INTO ai_plan_days (
    plan_id,
    day_number,
    day_date,
    day_type,
    focus,
    notes,
    target_calories,
    target_protein_g,
    target_carbs_g,
    target_fat_g
) VALUES (
    sqlc.arg('plan_id'),
    sqlc.arg('day_number'),
    sqlc.arg('day_date'),
    sqlc.arg('day_type'),
    sqlc.arg('focus'),
    sqlc.arg('notes'),
    sqlc.arg('target_calories'),
    sqlc.arg('target_protein_g'),
    sqlc.arg('target_carbs_g'),
    sqlc.arg('target_fat_g')
) RETURNING *;

-- name: CreateAIPlanDayWorkout :one
INSERT INTO ai_plan_day_workouts (
    day_id,
    workout_id,
    order_no,
    workout_title_snapshot,
    workout_category_snapshot,
    difficulty_snapshot,
    duration_min_snapshot,
    calories_burned_snapshot
) VALUES (
    sqlc.arg('day_id'),
    sqlc.narg('workout_id'),
    sqlc.arg('order_no'),
    sqlc.arg('workout_title_snapshot'),
    sqlc.narg('workout_category_snapshot'),
    sqlc.narg('difficulty_snapshot'),
    sqlc.arg('duration_min_snapshot'),
    sqlc.arg('calories_burned_snapshot')
) RETURNING *;

-- name: CreateAIPlanDayMeal :one
INSERT INTO ai_plan_day_meals (
    day_id,
    meal_time,
    order_no,
    food_id,
    food_name_snapshot,
    target_calories,
    target_protein_g,
    target_carbs_g,
    target_fat_g
) VALUES (
    sqlc.arg('day_id'),
    sqlc.arg('meal_time'),
    sqlc.arg('order_no'),
    sqlc.narg('food_id'),
    sqlc.narg('food_name_snapshot'),
    sqlc.arg('target_calories'),
    sqlc.arg('target_protein_g'),
    sqlc.arg('target_carbs_g'),
    sqlc.arg('target_fat_g')
) RETURNING *;

-- name: GetCurrentAIPlan :one
SELECT *
FROM ai_plans
WHERE user_id = sqlc.arg('user_id')
  AND is_current = true
ORDER BY created_at DESC
LIMIT 1;

-- name: ListAIPlansForUser :many
SELECT *
FROM ai_plans
WHERE user_id = sqlc.arg('user_id')
ORDER BY is_current DESC, is_recommended DESC, created_at DESC, id DESC;

-- name: MarkAIPlanCurrent :one
UPDATE ai_plans
SET is_current = true,
    status = 'ACTIVE'::ai_plan_status,
    archived_at = NULL,
    archive_expires_at = NULL,
    replaced_by_plan_id = NULL,
    updated_at = NOW()
WHERE id = sqlc.arg('id')
  AND user_id = sqlc.arg('user_id')
RETURNING *;

-- name: MarkAIPlanRecommended :one
UPDATE ai_plans
SET is_recommended = true,
    updated_at = NOW()
WHERE id = sqlc.arg('id')
  AND user_id = sqlc.arg('user_id')
RETURNING *;

-- name: GetAIPlanByIDForUser :one
SELECT *
FROM ai_plans
WHERE id = sqlc.arg('id')
  AND user_id = sqlc.arg('user_id')
LIMIT 1;

-- name: ListAIPlanDaysForPlan :many
SELECT *
FROM ai_plan_days
WHERE plan_id = sqlc.arg('plan_id')
ORDER BY day_number ASC, id ASC;

-- name: ListAIPlanDayWorkoutsForPlan :many
SELECT
    w.id,
    w.day_id,
    d.plan_id,
    w.workout_id,
    w.order_no,
    w.workout_title_snapshot,
    w.workout_category_snapshot,
    w.difficulty_snapshot,
    w.duration_min_snapshot,
    w.calories_burned_snapshot
FROM ai_plan_day_workouts w
JOIN ai_plan_days d ON d.id = w.day_id
WHERE d.plan_id = sqlc.arg('plan_id')
ORDER BY d.day_number ASC, w.order_no ASC, w.id ASC;

-- name: ListCurrentAIPlansReferencingWorkout :many
SELECT DISTINCT
    p.id AS plan_id,
    p.user_id,
    p.title
FROM ai_plan_day_workouts w
JOIN ai_plan_days d ON d.id = w.day_id
JOIN ai_plans p ON p.id = d.plan_id
WHERE w.workout_id = $1
  AND p.is_current = true
ORDER BY p.user_id ASC, p.id ASC;

-- name: ListAIPlanDayMealsForPlan :many
SELECT
    m.id,
    m.day_id,
    d.plan_id,
    m.meal_time,
    m.order_no,
    m.food_id,
    m.food_name_snapshot,
    m.target_calories,
    m.target_protein_g,
    m.target_carbs_g,
    m.target_fat_g
FROM ai_plan_day_meals m
JOIN ai_plan_days d ON d.id = m.day_id
WHERE d.plan_id = sqlc.arg('plan_id')
ORDER BY d.day_number ASC, m.meal_time ASC, m.order_no ASC, m.id ASC;
