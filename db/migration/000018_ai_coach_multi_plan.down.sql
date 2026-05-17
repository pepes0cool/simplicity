DROP INDEX IF EXISTS uq_ai_meal_plans_recommended_user;
DROP INDEX IF EXISTS uq_ai_meal_plans_current_user;

DELETE FROM meal_plan_items
WHERE food_id IS NULL;

ALTER TABLE meal_plan_items
    DROP CONSTRAINT IF EXISTS meal_plan_items_food_id_fkey;

ALTER TABLE meal_plan_items
    ADD CONSTRAINT meal_plan_items_food_id_fkey
        FOREIGN KEY (food_id) REFERENCES foods(id) ON DELETE CASCADE;

ALTER TABLE meal_plan_items
    ALTER COLUMN food_id SET NOT NULL;

ALTER TABLE meal_plan_items
    DROP COLUMN IF EXISTS food_image_url_snapshot,
    DROP COLUMN IF EXISTS food_fat_snapshot,
    DROP COLUMN IF EXISTS food_carbs_snapshot,
    DROP COLUMN IF EXISTS food_protein_snapshot,
    DROP COLUMN IF EXISTS food_calories_snapshot,
    DROP COLUMN IF EXISTS food_category_snapshot,
    DROP COLUMN IF EXISTS food_name_snapshot;

ALTER TABLE meal_plans
    DROP COLUMN IF EXISTS is_recommended,
    DROP COLUMN IF EXISTS is_current,
    DROP COLUMN IF EXISTS source;

DROP TYPE IF EXISTS meal_plan_source;

DROP INDEX IF EXISTS uq_ai_plans_recommended_user;

ALTER TABLE ai_plans
    DROP COLUMN IF EXISTS is_recommended;
