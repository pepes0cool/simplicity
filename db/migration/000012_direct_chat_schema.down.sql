DROP INDEX IF EXISTS idx_direct_conversation_participants_user_id;
DROP TABLE IF EXISTS "direct_conversation_participants";

DROP INDEX IF EXISTS idx_direct_messages_sender_user_id;
DROP INDEX IF EXISTS idx_direct_messages_conversation_id;
DROP TABLE IF EXISTS "direct_messages";

DROP INDEX IF EXISTS idx_direct_conversations_last_message_at;
DROP INDEX IF EXISTS idx_direct_conversations_user_b;
DROP INDEX IF EXISTS idx_direct_conversations_user_a;
DROP TABLE IF EXISTS "direct_conversations";
