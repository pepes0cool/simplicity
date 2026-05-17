DROP INDEX IF EXISTS idx_meal_plans_source_ai_plan_id;

ALTER TABLE meal_plans
    DROP CONSTRAINT IF EXISTS chk_meal_plans_source_ai_plan_day_number;

ALTER TABLE meal_plans
    DROP COLUMN IF EXISTS source_ai_plan_day_number,
    DROP COLUMN IF EXISTS source_ai_plan_id;
