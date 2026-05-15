ALTER TABLE ai_plans
    ADD COLUMN is_recommended boolean NOT NULL DEFAULT false;

UPDATE ai_plans
SET is_recommended = is_current
WHERE is_current = true;

CREATE UNIQUE INDEX uq_ai_plans_recommended_user
    ON ai_plans (user_id)
    WHERE is_recommended = true;

CREATE TYPE meal_plan_source AS ENUM (
    'MANUAL',
    'AI_GENERATED'
);

ALTER TABLE meal_plans
    ADD COLUMN source meal_plan_source NOT NULL DEFAULT 'MANUAL',
    ADD COLUMN is_current boolean NOT NULL DEFAULT false,
    ADD COLUMN is_recommended boolean NOT NULL DEFAULT false;

CREATE UNIQUE INDEX uq_ai_meal_plans_current_user
    ON meal_plans (created_for)
    WHERE source = 'AI_GENERATED' AND created_for IS NOT NULL AND is_current = true;

CREATE UNIQUE INDEX uq_ai_meal_plans_recommended_user
    ON meal_plans (created_for)
    WHERE source = 'AI_GENERATED' AND created_for IS NOT NULL AND is_recommended = true;

ALTER TABLE meal_plan_items
    ADD COLUMN food_name_snapshot varchar,
    ADD COLUMN food_category_snapshot food_category,
    ADD COLUMN food_calories_snapshot double precision NOT NULL DEFAULT 0,
    ADD COLUMN food_protein_snapshot double precision NOT NULL DEFAULT 0,
    ADD COLUMN food_carbs_snapshot double precision NOT NULL DEFAULT 0,
    ADD COLUMN food_fat_snapshot double precision NOT NULL DEFAULT 0,
    ADD COLUMN food_image_url_snapshot varchar;

UPDATE meal_plan_items mpi
SET food_name_snapshot = f.name,
    food_category_snapshot = f.category,
    food_calories_snapshot = COALESCE(f.calories, 0),
    food_protein_snapshot = COALESCE(f.protein_g, 0),
    food_carbs_snapshot = COALESCE(f.carbs_g, 0),
    food_fat_snapshot = COALESCE(f.fat_g, 0),
    food_image_url_snapshot = f.image_url
FROM foods f
WHERE f.id = mpi.food_id;

ALTER TABLE meal_plan_items
    ALTER COLUMN food_id DROP NOT NULL;

ALTER TABLE meal_plan_items
    DROP CONSTRAINT IF EXISTS meal_plan_items_food_id_fkey;

ALTER TABLE meal_plan_items
    ADD CONSTRAINT meal_plan_items_food_id_fkey
        FOREIGN KEY (food_id) REFERENCES foods(id) ON DELETE SET NULL;
