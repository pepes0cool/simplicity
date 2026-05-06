DROP INDEX IF EXISTS idx_ai_plan_day_meals_day;
DROP TABLE IF EXISTS "ai_plan_day_meals";

DROP INDEX IF EXISTS idx_ai_plan_day_workouts_day;
DROP TABLE IF EXISTS "ai_plan_day_workouts";

DROP INDEX IF EXISTS idx_ai_plan_days_plan;
DROP TABLE IF EXISTS "ai_plan_days";

DROP INDEX IF EXISTS idx_ai_plans_user_created;
DROP INDEX IF EXISTS uq_ai_plans_current_user;
DROP TABLE IF EXISTS "ai_plans";

DROP TYPE IF EXISTS "ai_plan_day_type";
DROP TYPE IF EXISTS "ai_plan_adjustment_type";
DROP TYPE IF EXISTS "ai_plan_source";
DROP TYPE IF EXISTS "ai_plan_status";
