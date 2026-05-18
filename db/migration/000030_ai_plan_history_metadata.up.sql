ALTER TABLE ai_plans
    ADD COLUMN archived_at timestamp,
    ADD COLUMN archive_expires_at timestamp,
    ADD COLUMN replaced_by_plan_id integer REFERENCES ai_plans(id) ON DELETE SET NULL;

CREATE INDEX idx_ai_plans_archive_expiry
    ON ai_plans (archive_expires_at)
    WHERE archive_expires_at IS NOT NULL;
