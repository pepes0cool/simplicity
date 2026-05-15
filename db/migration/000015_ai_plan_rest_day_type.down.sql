UPDATE "ai_plan_days"
SET "day_type" = 'RECOVERY'
WHERE "day_type" = 'REST';

-- PostgreSQL enum values cannot be removed safely in-place here.
