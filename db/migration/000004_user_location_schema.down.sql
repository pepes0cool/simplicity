DROP INDEX IF EXISTS idx_users_location;
ALTER TABLE "users" DROP COLUMN "location";
ALTER TABLE "users" ADD COLUMN "location" varchar;