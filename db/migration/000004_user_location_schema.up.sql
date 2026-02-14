CREATE EXTENSION IF NOT EXISTS postgis;

ALTER TABLE "users" DROP COLUMN "location";
ALTER TABLE "users" ADD COLUMN "profile_picture_url" varchar;

ALTER TABLE "users" ADD COLUMN "location" geography(POINT, 4326);

CREATE INDEX idx_users_location ON "users" USING GIST ("location");