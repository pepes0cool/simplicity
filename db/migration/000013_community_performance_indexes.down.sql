DROP INDEX IF EXISTS idx_direct_messages_conversation_id;
CREATE INDEX idx_direct_messages_conversation_id
    ON "direct_messages" ("conversation_id", "id" DESC);
DROP INDEX IF EXISTS idx_forum_comments_post_created_id;
DROP INDEX IF EXISTS idx_forum_posts_forum_created_id;
DROP INDEX IF EXISTS idx_user_connections_b_status_type;
DROP INDEX IF EXISTS idx_user_connections_a_status_type;
DROP INDEX IF EXISTS idx_user_connections_pair_status_recent;
DROP INDEX IF EXISTS idx_users_role;
