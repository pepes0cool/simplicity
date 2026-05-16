-- name: CreateMealPlan :one
INSERT INTO meal_plans (
    title, description, creator_id, created_for, is_public, diet_tags, image_url,
    source_ai_plan_id, source_ai_plan_day_number, source, is_current, is_recommended
) VALUES (
             $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12
         ) RETURNING *;

-- name: CreateMealPlanItem :one
INSERT INTO meal_plan_items (
    meal_plan_id, food_id, day_number, meal_time, quantity_multiplier, order_no,
    food_name_snapshot, food_category_snapshot, food_calories_snapshot, food_protein_snapshot,
    food_carbs_snapshot, food_fat_snapshot, food_image_url_snapshot
) VALUES (
             $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13
         ) RETURNING *;

-- name: UpdateMealPlanTotalCalories :one
UPDATE meal_plans
SET total_calories = (
    SELECT COALESCE(SUM(COALESCE(f.calories, mpi.food_calories_snapshot) * COALESCE(mpi.quantity_multiplier, 1.0)), 0)::int
    FROM meal_plan_items mpi
             LEFT JOIN foods f ON f.id = mpi.food_id
    WHERE mpi.meal_plan_id = meal_plans.id
)
WHERE id = $1
    RETURNING *;

-- name: ListPublicMealPlans :many
SELECT
    id, title, description, creator_id, created_for, is_public, total_calories, diet_tags, created_at, updated_at, image_url,
    source_ai_plan_id, source_ai_plan_day_number, source, is_current, is_recommended
FROM meal_plans
WHERE is_public = true
  AND (sqlc.narg('min_calories')::integer IS NULL OR total_calories >= sqlc.narg('min_calories')::integer)
  AND (sqlc.narg('max_calories')::integer IS NULL OR total_calories <= sqlc.narg('max_calories')::integer)
ORDER BY created_at DESC
    LIMIT sqlc.arg('limit') OFFSET sqlc.arg('offset');


-- name: ListMyMealPlans :many
SELECT
    id, title, description, creator_id, created_for, is_public, total_calories, diet_tags, created_at, updated_at, image_url,
    source_ai_plan_id, source_ai_plan_day_number, source, is_current, is_recommended
FROM meal_plans
WHERE
    (
        -- 1. It was assigned directly to me
        created_for = sqlc.arg('user_id')
            -- 2. I created it (and it's either for myself, unassigned, or assigned to an active client)
            OR (
            creator_id = sqlc.arg('user_id')
                AND (
                created_for IS NULL
                    OR EXISTS (
                    SELECT 1 FROM user_connections uc
                    WHERE
                        uc.user_a_id = LEAST(sqlc.arg('user_id')::int, meal_plans.created_for)
                      AND uc.user_b_id = GREATEST(sqlc.arg('user_id')::int, meal_plans.created_for)
                      AND uc.status = 'ACTIVE'
                      AND uc.connection_type = 'NUTRITIONIST_CLIENT'
                )
                )
            )
        )
  AND (sqlc.narg('min_calories')::integer IS NULL OR total_calories >= sqlc.narg('min_calories')::integer)
  AND (sqlc.narg('max_calories')::integer IS NULL OR total_calories <= sqlc.narg('max_calories')::integer)
ORDER BY is_current DESC, is_recommended DESC, created_at DESC
    LIMIT sqlc.arg('limit') OFFSET sqlc.arg('offset');

-- name: GetMealPlan :one
SELECT
    id, title, description, creator_id, is_public, total_calories, diet_tags,
    created_at, updated_at, created_for, image_url, source_ai_plan_id, source_ai_plan_day_number,
    source, is_current, is_recommended
FROM meal_plans
WHERE id = $1 LIMIT 1;

-- name: ListAIMealPlansForUser :many
SELECT
    id, title, description, creator_id, created_for, is_public, total_calories, diet_tags, created_at, updated_at, image_url,
    source_ai_plan_id, source_ai_plan_day_number, source, is_current, is_recommended
FROM meal_plans
WHERE created_for = sqlc.arg('user_id')
  AND source = 'AI_GENERATED'
ORDER BY is_current DESC, is_recommended DESC, created_at DESC, id DESC;

-- name: GetCurrentAIMealPlan :one
SELECT
    id, title, description, creator_id, created_for, is_public, total_calories, diet_tags, created_at, updated_at, image_url,
    source_ai_plan_id, source_ai_plan_day_number, source, is_current, is_recommended
FROM meal_plans
WHERE created_for = sqlc.arg('user_id')
  AND source = 'AI_GENERATED'
  AND is_current = true
ORDER BY created_at DESC, id DESC
LIMIT 1;

-- name: ClearCurrentAIMealPlans :exec
UPDATE meal_plans
SET is_current = false,
    updated_at = NOW()
WHERE created_for = sqlc.arg('user_id')
  AND source = 'AI_GENERATED'
  AND is_current = true;

-- name: ClearRecommendedAIMealPlans :exec
UPDATE meal_plans
SET is_recommended = false,
    updated_at = NOW()
WHERE created_for = sqlc.arg('user_id')
  AND source = 'AI_GENERATED'
  AND is_recommended = true;

-- name: MarkAIMealPlanCurrent :one
UPDATE meal_plans
SET is_current = true,
    updated_at = NOW()
WHERE id = sqlc.arg('id')
  AND created_for = sqlc.arg('user_id')
  AND source = 'AI_GENERATED'
RETURNING *;

-- name: MarkAIMealPlanRecommended :one
UPDATE meal_plans
SET is_recommended = true,
    updated_at = NOW()
WHERE id = sqlc.arg('id')
  AND created_for = sqlc.arg('user_id')
  AND source = 'AI_GENERATED'
RETURNING *;

-- name: DeleteMealPlan :one
DELETE FROM meal_plans
WHERE id = sqlc.arg('id')
  AND creator_id = sqlc.arg('creator_id')
RETURNING id, creator_id;

-- name: ListMealPlanItemsWithFood :many
SELECT
    mpi.id, mpi.meal_plan_id, mpi.food_id, mpi.day_number, mpi.meal_time, mpi.quantity_multiplier, mpi.order_no,
    COALESCE(f.name, mpi.food_name_snapshot) AS food_name,
    COALESCE(f.calories, mpi.food_calories_snapshot) AS food_calories,
    COALESCE(f.protein_g, mpi.food_protein_snapshot) AS food_protein,
    COALESCE(f.carbs_g, mpi.food_carbs_snapshot) AS food_carbs,
    COALESCE(f.fat_g, mpi.food_fat_snapshot) AS food_fat,
    COALESCE(f.image_url, mpi.food_image_url_snapshot) AS food_image_url,
    f.portion_description, f.cooking_method, COALESCE(f.category, mpi.food_category_snapshot) AS category, f.ingredients
FROM meal_plan_items mpi
         LEFT JOIN foods f ON f.id = mpi.food_id
WHERE mpi.meal_plan_id = $1
ORDER BY mpi.day_number ASC, mpi.meal_time ASC, mpi.order_no ASC;

-- name: DeletePlannedMealPlanLogsInRange :exec
DELETE FROM user_nutrition_logs
WHERE user_id = $1
  AND log_date >= sqlc.arg('start_date')
  AND log_date <= sqlc.arg('end_date')
  AND status = 'PLANNED';

-- name: DeleteFuturePlannedLogs :exec
DELETE FROM user_nutrition_logs
WHERE user_id = $1
  AND log_date >= sqlc.arg('current_date')
  AND status = 'PLANNED';

-- name: CreateNutritionLog :one
INSERT INTO user_nutrition_logs (
    user_id, food_id, meal_plan_id, log_date, meal_time, name_snapshot,
    calories_logged, protein_logged, carbs_logged, fat_logged, portion_consumed, image_url, status
) VALUES (
             $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13
         ) RETURNING *;

-- name: GetDailyNutritionDiary :many
SELECT * FROM user_nutrition_logs
WHERE user_id = $1 AND log_date = $2
ORDER BY meal_time ASC, status DESC, id ASC;

-- name: ConsumePlannedLog :one
UPDATE user_nutrition_logs
SET status = 'LOGGED'
WHERE id = $1 AND user_id = $2 AND status = 'PLANNED'
RETURNING *;


-- name: CreateManualNutritionLog :one
INSERT INTO user_nutrition_logs (
    user_id,
    food_id,
    meal_plan_id,
    log_date,
    meal_time,
    name_snapshot,
    calories_logged,
    protein_logged,
    carbs_logged,
    fat_logged,
    portion_consumed,
    image_url,
    status
)
SELECT
    sqlc.arg('user_id'),
    f.id,
    NULL, -- No meal plan attached
    sqlc.arg('log_date'),
    sqlc.arg('meal_time')::meal_time,
    f.name,
    f.calories * sqlc.arg('portion_consumed')::float,
    f.protein_g * sqlc.arg('portion_consumed')::float,
    f.carbs_g * sqlc.arg('portion_consumed')::float,
    f.fat_g * sqlc.arg('portion_consumed')::float,
    sqlc.arg('portion_consumed'),
    f.image_url,
    'LOGGED'
FROM foods f
WHERE f.id = sqlc.arg('food_id')
    RETURNING *;

-- name: GetRandomFoods :many
SELECT id, name, calories, protein_g, carbs_g, fat_g, category, image_url
FROM foods
WHERE is_public = true
ORDER BY RANDOM() LIMIT $1;

-- name: CreateFood :one
INSERT INTO foods (
    name, image_url, category, ingredients, cooking_method, 
    portion_description, calories, protein_g, carbs_g, fat_g, 
    food_prob, created_by, is_public
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13
) RETURNING *;

-- name: GetRandomHighProteinFoods :many
SELECT id, name, calories, protein_g, carbs_g, fat_g, category, image_url
FROM foods
WHERE is_public = true AND protein_g > 20
ORDER BY RANDOM() LIMIT $1;

-- name: DeleteFood :exec
DELETE FROM foods
WHERE id = $1;

-- name: GetFood :one
SELECT * FROM foods
WHERE id = $1 LIMIT 1;
