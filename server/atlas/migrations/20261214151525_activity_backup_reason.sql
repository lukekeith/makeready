-- Modify "activity_document_backups" table
ALTER TABLE "activity_document_backups" DROP CONSTRAINT "activity_document_backups_sourceTable_sourceId_key", ADD CONSTRAINT "activity_document_backups_sourceTable_sourceId_reason_key" UNIQUE ("sourceTable", "sourceId", "reason");
