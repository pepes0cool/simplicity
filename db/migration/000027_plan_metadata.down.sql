DROP INDEX IF EXISTS idx_plans_active_display_order;

ALTER TABLE plans
    DROP COLUMN IF EXISTS is_active,
    DROP COLUMN IF EXISTS highlight_badge,
    DROP COLUMN IF EXISTS display_order,
    DROP COLUMN IF EXISTS currency,
    DROP COLUMN IF EXISTS description;
