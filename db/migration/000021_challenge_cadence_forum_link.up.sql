ALTER TABLE "challenges"
ADD COLUMN "cadence" varchar NOT NULL DEFAULT 'WEEKLY',
ADD COLUMN "reward_title" varchar,
ADD COLUMN "reward_description" text,
ADD COLUMN "discussion_forum_id" integer REFERENCES "forums"("id") ON DELETE SET NULL,
ADD CONSTRAINT chk_challenges_cadence CHECK ("cadence" IN ('DAILY', 'WEEKLY', 'MONTHLY'));

CREATE INDEX idx_challenges_cadence_starts_at
    ON "challenges" ("cadence", "starts_at");

CREATE INDEX idx_challenges_discussion_forum
    ON "challenges" ("discussion_forum_id");
