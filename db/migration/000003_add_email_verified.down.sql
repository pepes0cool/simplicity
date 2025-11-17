-- Drop email_verified column if exists (rollback)
ALTER TABLE users
    DROP COLUMN IF EXISTS email_verified;

