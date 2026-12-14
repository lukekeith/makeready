-- Create "line_art" table
CREATE TABLE "line_art" ("id" uuid NOT NULL DEFAULT gen_random_uuid(), "key" character varying NOT NULL, "name" character varying NOT NULL, "kind" character varying NOT NULL, "w" double precision NOT NULL, "h" double precision NOT NULL, "tags" text[] NOT NULL, "strokes" jsonb NOT NULL, "position" integer NOT NULL, "contentHash" character varying NOT NULL, "createdAt" timestamp NOT NULL DEFAULT now(), "updatedAt" timestamp NOT NULL, PRIMARY KEY ("id"), CONSTRAINT "line_art_key_key" UNIQUE ("key"));
-- Set comment to column: "key" on table: "line_art"
COMMENT ON COLUMN "line_art"."key" IS 'The file''s drawing id, e.g. mountain';
-- Set comment to column: "kind" on table: "line_art"
COMMENT ON COLUMN "line_art"."kind" IS 'object | edge';
-- Set comment to column: "strokes" on table: "line_art"
COMMENT ON COLUMN "line_art"."strokes" IS '[{ d, tone?, opacity?, dash?, fill? }]';
-- Set comment to column: "position" on table: "line_art"
COMMENT ON COLUMN "line_art"."position" IS 'The drawing''s order in the file';
-- Set comment to column: "contentHash" on table: "line_art"
COMMENT ON COLUMN "line_art"."contentHash" IS 'sha256 of the stable-stringified {name, kind, w, h, tags, strokes}';
