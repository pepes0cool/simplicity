DROP INDEX IF EXISTS idx_user_connections_a;
DROP INDEX IF EXISTS idx_user_connections_b;
DROP TABLE IF EXISTS "user_connections" CASCADE;

DROP TYPE IF EXISTS "connection_type";
DROP TYPE IF EXISTS "connection_status";