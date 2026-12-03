-- Create "poll_responses" table
CREATE TABLE "poll_responses" ("id" uuid NOT NULL DEFAULT gen_random_uuid(), "memberId" uuid NOT NULL, "scheduledLessonId" uuid NOT NULL, "activityKey" character varying NOT NULL, "optionId" character varying NOT NULL, "createdAt" timestamp NOT NULL DEFAULT now(), PRIMARY KEY ("id"), CONSTRAINT "poll_responses_memberId_scheduledLessonId_activityKey_optionId_" UNIQUE ("memberId", "scheduledLessonId", "activityKey", "optionId"));
-- Create index "idx_poll_responses_activityKey_scheduledLessonId" to table: "poll_responses"
CREATE INDEX "idx_poll_responses_activityKey_scheduledLessonId" ON "poll_responses" ("activityKey", "scheduledLessonId");
-- Modify "poll_responses" table
ALTER TABLE "poll_responses" ADD CONSTRAINT "fk_poll_responses_member" FOREIGN KEY ("memberId") REFERENCES "members" ("id") ON UPDATE NO ACTION ON DELETE CASCADE, ADD CONSTRAINT "fk_poll_responses_scheduledLesson" FOREIGN KEY ("scheduledLessonId") REFERENCES "scheduled_lessons" ("id") ON UPDATE NO ACTION ON DELETE CASCADE;
