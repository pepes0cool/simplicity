DROP TABLE IF EXISTS "daily_nutrition_summaries" CASCADE;
DROP TABLE IF EXISTS "workout_exercise_session_sets" CASCADE;
DROP TABLE IF EXISTS "session_exercises_blueprint" CASCADE;
DROP TABLE IF EXISTS "workout_sessions" CASCADE;

ALTER TABLE "workouts"
DROP COLUMN IF EXISTS "created_for",
DROP COLUMN IF EXISTS "like_count",
DROP COLUMN IF EXISTS "dislike_count";

DROP TRIGGER IF EXISTS trg_update_reaction_counts ON reactions;

CREATE OR REPLACE FUNCTION update_reaction_counts()
RETURNS TRIGGER AS $$
BEGIN
    IF (TG_OP = 'INSERT') THEN
        IF NEW.target_type = 'POST' THEN
            IF NEW.reaction = 'LIKE' THEN
                UPDATE forum_posts SET like_count = like_count + 1 WHERE id = NEW.target_id;
            ELSIF NEW.reaction = 'DISLIKE' THEN
                UPDATE forum_posts SET dislike_count = dislike_count + 1 WHERE id = NEW.target_id;
            END IF;
        ELSIF NEW.target_type = 'COMMENT' THEN
            IF NEW.reaction = 'LIKE' THEN
                UPDATE forum_comments SET like_count = like_count + 1 WHERE id = NEW.target_id;
            ELSIF NEW.reaction = 'DISLIKE' THEN
                UPDATE forum_comments SET dislike_count = dislike_count + 1 WHERE id = NEW.target_id;
            END IF;
        END IF;
    END IF;

    IF (TG_OP = 'DELETE') THEN
        IF OLD.target_type = 'POST' THEN
            IF OLD.reaction = 'LIKE' THEN
                UPDATE forum_posts SET like_count = GREATEST(like_count - 1, 0) WHERE id = OLD.target_id;
            ELSIF OLD.reaction = 'DISLIKE' THEN
                UPDATE forum_posts SET dislike_count = GREATEST(dislike_count - 1, 0) WHERE id = OLD.target_id;
            END IF;
        ELSIF OLD.target_type = 'COMMENT' THEN
            IF OLD.reaction = 'LIKE' THEN
                UPDATE forum_comments SET like_count = GREATEST(like_count - 1, 0) WHERE id = OLD.target_id;
            ELSIF OLD.reaction = 'DISLIKE' THEN
                UPDATE forum_comments SET dislike_count = GREATEST(dislike_count - 1, 0) WHERE id = OLD.target_id;
            END IF;
        END IF;
    END IF;

RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_reaction_counts
AFTER INSERT OR DELETE ON reactions
FOR EACH ROW
EXECUTE FUNCTION update_reaction_counts();

DELETE FROM reactions WHERE target_type = 'WORKOUT';

ALTER TYPE reaction_target_type RENAME TO reaction_target_type_old;

CREATE TYPE reaction_target_type AS ENUM ('POST', 'COMMENT');

ALTER TABLE reactions
ALTER COLUMN target_type TYPE reaction_target_type
USING target_type::text::reaction_target_type;

DROP TYPE reaction_target_type_old;