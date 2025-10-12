DROP TRIGGER IF EXISTS trg_update_reaction_counts ON reactions;
DROP TRIGGER IF EXISTS trg_delete_post_images ON forum_posts;
DROP TRIGGER IF EXISTS trg_delete_comment_images ON forum_comments;
DROP FUNCTION IF EXISTS cascade_delete_images();
DROP FUNCTION IF EXISTS update_reaction_counts;
ALTER TABLE "forum_comments" DROP CONSTRAINT IF EXISTS "forum_comments_post_id_fkey";
ALTER TABLE "forum_comments" DROP CONSTRAINT IF EXISTS "forum_comments_user_id_fkey";
DROP INDEX IF EXISTS idx_images_target;
DROP INDEX IF EXISTS idx_reactions_target;
DROP INDEX IF EXISTS idx_reactions_user;
DROP TABLE IF EXISTS "post_comment_images";
DROP TABLE IF EXISTS "reactions";
DROP TABLE IF EXISTS "forum_comments";

ALTER TABLE "forum_posts" DROP CONSTRAINT IF EXISTS "forum_posts_forum_id_fkey";
ALTER TABLE "forum_posts" DROP CONSTRAINT IF EXISTS "forum_posts_user_id_fkey";

DROP TABLE IF EXISTS "forum_posts";

DROP TABLE IF EXISTS "forums";

DROP TABLE IF EXISTS "users";

DROP TYPE IF EXISTS "user_role";

DROP TYPE IF EXISTS "active_type";

DROP TYPE IF EXISTS "user_goal";

DROP TABLE IF EXISTS post_reactions;

DROP TABLE IF EXISTS comment_reactions;
DROP TYPE IF EXISTS "reaction_type";

DROP TYPE IF EXISTS "reaction_target_type";