ALTER TABLE "forum_comments" DROP CONSTRAINT IF EXISTS "forum_comments_post_id_fkey";
ALTER TABLE "forum_comments" DROP CONSTRAINT IF EXISTS "forum_comments_user_id_fkey";

DROP TABLE IF EXISTS "forum_comments";

ALTER TABLE "forum_posts" DROP CONSTRAINT IF EXISTS "forum_posts_forum_id_fkey";
ALTER TABLE "forum_posts" DROP CONSTRAINT IF EXISTS "forum_posts_user_id_fkey";

DROP TABLE IF EXISTS "forum_posts";

DROP TABLE IF EXISTS "forums";

DROP TABLE IF EXISTS "users";

DROP TYPE IF EXISTS "user_role";

DROP TYPE IF EXISTS "active_type";
DROP TYPE IF EXISTS "user_goal";