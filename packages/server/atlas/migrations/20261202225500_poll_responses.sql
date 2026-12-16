-- poll-activity SC1: poll_responses. The id, memberId and scheduledLessonId columns take "members"."id"'s real type
-- instead of a literal uuid (text on the Prisma-era dev/prod schema, uuid on a migrations-only database; a literal
-- uuid fails 42804 on dev when the foreign keys are added).
-- Create "poll_responses" table
DO $$
DECLARE id_type text;
BEGIN
  SELECT format_type(atttypid, atttypmod) INTO id_type
    FROM pg_attribute WHERE attrelid = '"members"'::regclass AND attname = 'id';
  EXECUTE format($f$CREATE TABLE "poll_responses" ("id" %1$s NOT NULL DEFAULT gen_random_uuid()::%1$s, "memberId" %1$s NOT NULL, "scheduledLessonId" %1$s NOT NULL, "activityKey" character varying NOT NULL, "optionId" character varying NOT NULL, "createdAt" timestamp NOT NULL DEFAULT now(), PRIMARY KEY ("id"), CONSTRAINT "poll_responses_memberId_scheduledLessonId_activityKey_optionId_" UNIQUE ("memberId", "scheduledLessonId", "activityKey", "optionId"))$f$, id_type);
END $$;
-- Create index "idx_poll_responses_activityKey_scheduledLessonId" to table: "poll_responses"
CREATE INDEX "idx_poll_responses_activityKey_scheduledLessonId" ON "poll_responses" ("activityKey", "scheduledLessonId");
-- Modify "poll_responses" table
ALTER TABLE "poll_responses" ADD CONSTRAINT "fk_poll_responses_member" FOREIGN KEY ("memberId") REFERENCES "members" ("id") ON UPDATE NO ACTION ON DELETE CASCADE, ADD CONSTRAINT "fk_poll_responses_scheduledLesson" FOREIGN KEY ("scheduledLessonId") REFERENCES "scheduled_lessons" ("id") ON UPDATE NO ACTION ON DELETE CASCADE;
