-- Create "data_jobs" table
CREATE TABLE "data_jobs" ("name" character varying NOT NULL, "startedAt" timestamp NOT NULL DEFAULT now(), "finishedAt" timestamp NULL, "summary" jsonb NULL, PRIMARY KEY ("name"));
-- Create "lesson_cover_backfill_changes" table
CREATE TABLE "lesson_cover_backfill_changes" ("id" uuid NOT NULL DEFAULT gen_random_uuid(), "lessonVersionId" character varying NOT NULL, "kind" character varying NOT NULL, "activityId" character varying NULL, "previousTitle" character varying NULL, "newTitle" character varying NULL, "createdAt" timestamp NOT NULL DEFAULT now(), PRIMARY KEY ("id"));
-- Create index "idx_lesson_cover_backfill_changes_lessonVersionId" to table: "lesson_cover_backfill_changes"
CREATE INDEX "idx_lesson_cover_backfill_changes_lessonVersionId" ON "lesson_cover_backfill_changes" ("lessonVersionId");
-- Set comment to column: "kind" on table: "lesson_cover_backfill_changes"
COMMENT ON COLUMN "lesson_cover_backfill_changes"."kind" IS 'cover or title';
