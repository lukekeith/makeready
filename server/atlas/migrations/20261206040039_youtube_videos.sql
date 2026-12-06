-- Create "youtube_videos" table
CREATE TABLE "youtube_videos" ("videoId" character varying NOT NULL, "title" text NOT NULL DEFAULT '', "channelTitle" text NOT NULL DEFAULT '', "durationSeconds" integer NULL, "embeddable" boolean NOT NULL DEFAULT false, "privacyStatus" character varying NOT NULL DEFAULT '', "unavailableReason" character varying NULL, "coverKey" character varying NULL, "data" jsonb NOT NULL, "fetchedAt" timestamp NOT NULL, "createdAt" timestamp NOT NULL DEFAULT now(), "updatedAt" timestamp NOT NULL, PRIMARY KEY ("videoId"));
-- Set comment to column: "videoId" on table: "youtube_videos"
COMMENT ON COLUMN "youtube_videos"."videoId" IS 'YouTube video ID (^[A-Za-z0-9_-]{11}$)';
-- Set comment to column: "unavailableReason" on table: "youtube_videos"
COMMENT ON COLUMN "youtube_videos"."unavailableReason" IS 'not_found | private | not_embeddable | age_restricted; null = accepted (D2)';
-- Set comment to column: "coverKey" on table: "youtube_videos"
COMMENT ON COLUMN "youtube_videos"."coverKey" IS 'R2 key youtube-covers/<videoId>-<epoch ms>.jpg (D6)';
-- Set comment to column: "data" on table: "youtube_videos"
COMMENT ON COLUMN "youtube_videos"."data" IS 'The Data API videos.list item verbatim; {} for not_found';
