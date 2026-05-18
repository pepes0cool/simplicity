DROP INDEX IF EXISTS idx_ai_plans_archive_expiry;

ALTER TABLE ai_plans
    DROP COLUMN IF EXISTS replaced_by_plan_id,
    DROP COLUMN IF EXISTS archive_expires_at,
    DROP COLUMN IF EXISTS archived_at;
