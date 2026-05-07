CREATE INDEX idx_users_role
    ON "users" ("role");

CREATE INDEX idx_user_connections_pair_status_recent
    ON "user_connections" ("user_a_id", "user_b_id", "status", "updated_at" DESC, "created_at" DESC);

CREATE INDEX idx_user_connections_a_status_type
    ON "user_connections" ("user_a_id", "status", "connection_type");

CREATE INDEX idx_user_connections_b_status_type
    ON "user_connections" ("user_b_id", "status", "connection_type");

CREATE INDEX idx_forum_posts_forum_created_id
    ON "forum_posts" ("forum_id", "created_at" DESC, "id" DESC);

CREATE INDEX idx_forum_comments_post_created_id
    ON "forum_comments" ("post_id", "created_at" ASC, "id" ASC);

DROP INDEX IF EXISTS idx_direct_messages_conversation_id;

CREATE INDEX idx_direct_messages_conversation_id
    ON "direct_messages" ("conversation_id", "id" DESC) INCLUDE ("sender_user_id", "created_at");
