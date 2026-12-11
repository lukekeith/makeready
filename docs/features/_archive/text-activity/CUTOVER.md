# text-activity production cutover — the owner's runbook

Run by the owner, never by an agent (SPEC D27). The cutover drops the 1.0 content tables and columns; the only undo
is the `pg_dump` restore in step 1. Commands run from `server/`.

What it does: converts every 1.0 program, lesson and activity into the new model (`content-export` then
`content-import`), then applies `server/atlas/cutover/20261107233000_text_activity_cutover.sql`, which deletes
enrollments and member rows (D13), the note links, preview state and client events that name old lesson ids (D42),
drops the 13 replaced tables and the old columns, and makes `Lesson.programId` and `position` NOT NULL.

## Before you start

- Any other feature's `migrate diff` run before the cutover will try to emit these drops, because the YAML no longer
  has the old models. Do not run one. `test/text-activity-cutover.test.ts` fails if a drop reaches
  `server/atlas/migrations/` early (D27, D30).
- The old routes stay writable until the drop, so keep the window between step 6 and step 8 short (D38).
- Between step 5 (deploy) and step 6 (import), every lesson still holds a NULL `programId`, which the deployed Prisma
  client reads as required: program reads (`GET /api/programs/:id`, the iPhone program home, enrollment reads) fail
  until the import runs, so run step 6 straight after step 5.

## Steps, in order

1. **`pg_dump` production and verify it.**
   `pg_dump --format=custom --file=makeready-precutover.dump "$PROD_DATABASE_URL"`. Restore it into a scratch
   database (`createdb makeready_verify && pg_restore --no-owner -d makeready_verify makeready-precutover.dump`) and
   compare row counts of `study_programs`, `lessons`, `lesson_activities`, `activity_read_blocks`, `enrollments`,
   `users` and `media` against production. Do not continue until they match. Keep the dump: it is the undo.
2. **Restore to a scratch database** for the dry run: restore the same dump into `makeready_cutover_dry`.
3. **`content-export` dry run** against that scratch database, writing into a new directory:
   `DATABASE_URL=<scratch url> npx tsx scripts/content-export.ts --out ~/cutover/run1`.
4. **Read the report** at `~/cutover/run1/report.md`: counts by program, old type and new kind, everything converted
   with loss, unresolved media references. Spot-check three converted programs in the iPhone viewer (SPEC
   verification item 9). To rehearse the import, restore the dump into a second scratch database and run `atlas migrate apply` on it first (a plain dump has none of the additive tables), then:
   `DATABASE_URL=<scratch url> npx tsx scripts/content-import.ts --bundle ~/cutover/run1/bundle.json`.
5. **Deploy this branch.** The additive migrations (new tables and nullable columns) run at boot. The old tables
   still exist and the old data is untouched.
6. **`content-export` and `content-import` against production**, immediately before the drop (D38), with the
   production flag. Re-export into the same `--out` directory as the dry run (`~/cutover/run1`), or pass
   `--ledger ~/cutover/run1/import-ledger.json` to the import, so the import's ledger of recorded hashes is found; without it
   every changed activity is reported as a conflict and the import warns `no ledger`. A re-run upserts by
   `activityKey` and updates published version 1 in place; a draft edited in the new model since the last import is
   kept and listed as a conflict.
   ```
   DATABASE_URL=<production url> npx tsx scripts/content-export.ts --out ~/cutover/run1 --confirm-production
   DATABASE_URL=<production url> npx tsx scripts/content-import.ts --bundle ~/cutover/run1/bundle.json --confirm-production
   ```
   Read `~/cutover/run1/import-report.md`. Resolve any conflicts you care about before going on.
7. **Move the cutover file into the migrations folder and re-hash.**
   `git mv server/atlas/cutover/20261107233000_text_activity_cutover.sql server/atlas/migrations/<fresh timestamp>_text_activity_cutover.sql`,
   where the fresh timestamp is later than every migration already in `atlas/migrations/` (atlas rejects a file whose
   version sorts before an applied one: "added out of order"), then
   `cd server/atlas && ../scripts/atlas.sh migrate hash --dir file://migrations` (this updates `atlas.sum`). The same
   commit must update or retire the tests this move turns red: `test/text-activity-cutover.test.ts` (it asserts the
   drop is NOT in `atlas/migrations/`) and the old-model seeds that `INSERT INTO "lessons"` without `programId`
   (`test/helpers/old-model-dump.ts`, `test/text-activity-migration.test.ts`, and the content-export/import tests that
   use them). Commit.
8. **Deploy.** Boot runs `migrate apply`, which applies the cutover in one transaction. The file has no `BEGIN`/`COMMIT`
   of its own: atlas opens the transaction per file, and an in-file `COMMIT` makes `migrate apply` fail with
   `pq: unexpected transaction status idle`. How this is proven: `test/text-activity-cutover.test.ts` (live) seeds an
   old-model database built by `migrate apply` of every committed migration, runs the export and import, then copies
   `atlas/migrations/` plus this file (renamed to a version one second after the newest migration) into a temporary directory, runs `migrate hash` and `migrate apply` exactly as
   steps 7-8 do, and checks the drops and that renamed version's row in `atlas_schema_revisions`. Client member lesson pages and
   `/admin` activity pages fail from here until the member rebuild (D7).
9. **Check**: open a converted program in the iPhone editor and viewer; confirm `GET /api/programs/:id` lists its lessons.

## Undo

Restore the step 1 dump into the production database (stop the server first). There is no down migration; the drop
cannot be reversed any other way.

## Production run, 2026-12-11 (content-cutover)

Steps 1–5 had run in November; steps 6–8 never had. On 2026-12-11, run by Claude with the owner's go at each write:

1. `pg_dump` → `~/cutover/prod-precutover.dump`, restored into `makeready_verify`; row counts matched production
   (21 programs, 319 lessons, 803 lesson_activities, 791 read blocks, 9 enrollments, 16 users, 110 media).
2. Rehearsed on a restored copy (`makeready_cutover_dry`) and checked by the owner on the phone against it.
3. Two script fixes first (86891e6f): VIDEO activities named only by Stream URL resolve to their library video; in a
   program that already had new-model lessons, the imported ones take Day 1 on, never-published lessons with no
   activities are deleted and the rest follow (owner 2026-12-11).
4. Export + import against production: 1010 created, 38 template activities updated, 0 conflicts, 0 skipped; 5 empty
   2.0 drafts deleted (Daily Inspiration 3, test program 2). Bundle, report and ledger in `~/cutover/prod/`.
5. `BIBLE_FLOW_CONVERT_ON_WRITE=true` set on the production API, then `convert-bible-flow --apply`: 217 converted,
   0 left. Originals in `activity_document_backups` (undo: `--restore`).

**Gotcha:** `src/lib/prisma.ts` prefers `DIRECT_URL`, which `server/.env` sets to the dev database. Every script run
against another database must set `DIRECT_URL` as well as `DATABASE_URL`.

**Not done yet — step 7–8, the drop** (owner 2026-12-11: after checking the programs in the app). It deletes the 9
old enrollments (all ended Apr–Jul), 35 old progress rows and 34 note links, and drops the 1.0 tables. Known
losses: 7 video pages whose library video was deleted and 9 that never named one import as empty text pages.
