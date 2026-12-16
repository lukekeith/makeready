-- write-activity SC1: write_responses. The id, memberId and scheduledLessonId columns take "members"."id"'s real type
-- instead of a literal uuid (text on the Prisma-era dev/prod schema, uuid on a migrations-only database; a literal
-- uuid fails 42804 on dev when the foreign keys are added).
-- Create "write_responses" table
DO $$
DECLARE id_type text;
BEGIN
  SELECT format_type(atttypid, atttypmod) INTO id_type
    FROM pg_attribute WHERE attrelid = '"members"'::regclass AND attname = 'id';
  EXECUTE format($f$CREATE TABLE "write_responses" ("id" %1$s NOT NULL DEFAULT gen_random_uuid()::%1$s, "memberId" %1$s NOT NULL, "scheduledLessonId" %1$s NOT NULL, "activityKey" character varying NOT NULL, "body" text NOT NULL, "createdAt" timestamp NOT NULL DEFAULT now(), "updatedAt" timestamp NOT NULL, PRIMARY KEY ("id"), CONSTRAINT "write_responses_memberId_scheduledLessonId_activityKey_key" UNIQUE ("memberId", "scheduledLessonId", "activityKey"))$f$, id_type);
END $$;
-- Create index "idx_write_responses_activityKey_scheduledLessonId" to table: "write_responses"
CREATE INDEX "idx_write_responses_activityKey_scheduledLessonId" ON "write_responses" ("activityKey", "scheduledLessonId");
-- Modify "write_responses" table
ALTER TABLE "write_responses" ADD CONSTRAINT "fk_write_responses_member" FOREIGN KEY ("memberId") REFERENCES "members" ("id") ON UPDATE NO ACTION ON DELETE CASCADE, ADD CONSTRAINT "fk_write_responses_scheduledLesson" FOREIGN KEY ("scheduledLessonId") REFERENCES "scheduled_lessons" ("id") ON UPDATE NO ACTION ON DELETE CASCADE;
