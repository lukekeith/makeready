-- activity-preview-edit SC5: the lesson text index also reads flow Bible blocks. Hand-managed (atlas.hcl skips drop_index).
-- The expression equals LESSON_SEARCH_TEXT_SQL in server/src/services/master-search-text.ts.
DROP INDEX IF EXISTS "content_activities_search_idx";
CREATE INDEX IF NOT EXISTS "content_activities_search_idx" ON "content_activities" USING gin (to_tsvector('english', jsonb_path_query_array("document", '$.content.objects[*].text') || jsonb_path_query_array("document", '$.content.blocks[*].text') || jsonb_path_query_array("document", '$.content.prompt.text')));
