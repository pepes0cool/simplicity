DROP INDEX IF EXISTS idx_user_connections_a;
DROP INDEX IF EXISTS idx_user_connections_b;
DROP TABLE IF EXISTS "user_connections" CASCADE;

DROP TYPE IF EXISTS "connection_type";
DROP TYPE IF EXISTS "connection_status";

ALTER TABLE "meal_plans" DROP COLUMN IF EXISTS "created_for";
ALTER TABLE "meal_plans" DROP COLUMN IF EXISTS "image_url";
DROP INDEX IF EXISTS idx_meal_plans_created_for;
DROP INDEX IF EXISTS "idx_nutrition_logs_user_date_status";
ALTER TABLE "user_nutrition_logs"
DROP COLUMN "status",
DROP COLUMN "meal_plan_id";
DROP TYPE "log_status";