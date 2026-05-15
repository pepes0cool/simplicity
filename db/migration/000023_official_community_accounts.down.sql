DROP INDEX IF EXISTS idx_users_official_account;

ALTER TABLE users
    DROP COLUMN IF EXISTS official_badge_style,
    DROP COLUMN IF EXISTS official_label,
    DROP COLUMN IF EXISTS is_official_account;
