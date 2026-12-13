-- Create enum type "MediaCollection"
CREATE TYPE "MediaCollection" AS ENUM ('BACKGROUNDS');
-- Modify "media" table
ALTER TABLE "media" ADD COLUMN "collection" "MediaCollection" NULL, ADD COLUMN "collectionKey" character varying NULL, ADD CONSTRAINT "media_collectionKey_key" UNIQUE ("collectionKey");
-- Create index "idx_media_organizationId_collection_collectionKey" to table: "media"
CREATE INDEX "idx_media_organizationId_collection_collectionKey" ON "media" ("organizationId", "collection", "collectionKey");
-- Set comment to column: "collection" on table: "media"
COMMENT ON COLUMN "media"."collection" IS 'theme-backgrounds D1: the named MakeReady collection this row belongs to (null for ordinary media)';
-- Set comment to column: "collectionKey" on table: "media"
COMMENT ON COLUMN "media"."collectionKey" IS 'theme-backgrounds D19: stable import key, unique across every Media row; kept when collection is cleared';
