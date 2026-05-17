ALTER TABLE users
    ADD COLUMN is_official_account boolean NOT NULL DEFAULT false,
    ADD COLUMN official_label varchar,
    ADD COLUMN official_badge_style varchar;

CREATE INDEX idx_users_official_account
    ON users(is_official_account)
    WHERE is_official_account = true;
