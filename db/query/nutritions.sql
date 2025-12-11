-- name: CreateMealPlan :one
INSERT INTO meal_plans (
    title, description, creator_id, is_public, total_calories, diet_tags
) VALUES (
             $1, $2, $3, $4, $5, $6
         ) RETURNING *;

-- name: CreateMealPlanItem :one
INSERT INTO meal_plan_items (
    meal_plan_id, food_id, day_number, meal_time, quantity_multiplier, order_no
) VALUES (
             $1, $2, $3, $4, $5, $6
         ) RETURNING *;

-- name: GetMealPlan :one
SELECT * FROM meal_plans
WHERE id = $1 LIMIT 1;


-- name: ListMealPlans :many
SELECT * FROM meal_plans
WHERE creator_id = $1 OR is_public = true
ORDER BY created_at DESC
    LIMIT $2 OFFSET $3;

-- name: GetMealPlanItems :many
SELECT
    mi.id as item_id,
    mi.day_number,
    mi.meal_time,
    mi.quantity_multiplier,
    mi.order_no,
    f.id as food_id,
    f.name as food_name,
    f.calories,
    f.protein_g,
    f.carbs_g,
    f.fat_g,
    f.image_url
FROM meal_plan_items mi
         JOIN foods f ON mi.food_id = f.id
WHERE mi.meal_plan_id = $1
ORDER BY mi.day_number, mi.meal_time, mi.order_no;

-- name: ListDietTags :many
SELECT unnest(enum_range(NULL::diet_type))::text AS tag;

-- name: GetMealPlansByDiet :many
SELECT * FROM meal_plans
WHERE $1::diet_type = ANY(diet_tags)
AND (is_public = true OR creator_id = $2)
ORDER BY created_at DESC
    LIMIT $3 OFFSET $4;