-- Add missing email_verified column to users if not present
ALTER TABLE users
    ADD COLUMN IF NOT EXISTS email_verified boolean DEFAULT false;

