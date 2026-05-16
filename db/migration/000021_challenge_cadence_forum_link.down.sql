DROP INDEX IF EXISTS idx_challenges_discussion_forum;
DROP INDEX IF EXISTS idx_challenges_cadence_starts_at;

ALTER TABLE "challenges"
DROP CONSTRAINT IF EXISTS chk_challenges_cadence,
DROP COLUMN IF EXISTS "discussion_forum_id",
DROP COLUMN IF EXISTS "reward_description",
DROP COLUMN IF EXISTS "reward_title",
DROP COLUMN IF EXISTS "cadence";
