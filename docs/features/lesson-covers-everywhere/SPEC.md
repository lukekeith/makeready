# lesson-covers-everywhere — spec
> md · no ticket

## Idea

**Why.** Lesson covers (lesson-cover, cover-designs) give every lesson a designed first page with its title, but almost no lesson has one: locally 5 of 289 lesson versions carry a cover, and 275 are titled only "Day N", which the cover treats as no title at all. Leaders would have to open every lesson, switch the cover on, name it and choose a design by hand. The owner wants every lesson — existing and new — to open with a fitting cover and a real title, done once, automatically, when the next release reaches production.

**What success looks like.** After the next `/release`, every lesson in every program and every group copy opens with a cover; lessons that were "Day N" carry a short, specific title that fits their content; each cover uses a design and a Backgrounds picture that suit the lesson, varied across a program. Lessons created afterwards start with a cover. Nothing is lost: every change can be put back.

**In your words.** "let's set cover to true by default for every new lesson and make sure it's turned on for all existing content" → D1, D2. "gives every lesson an appropriate title if it doesn't already have one" → D4, D5. "then pick an appropriate cover for that lesson" → D6. "a one-time migration that needs to run on production once we run the /release" → D7, D8.

**The concept.** Two server changes. (1) Lesson creation inserts a cover activity in its new draft. (2) A one-time **lesson covers backfill** job, run once on the production server's first boot after release: per program, it asks Claude for a title (where the lesson has none) and a cover design + Backgrounds picture for each lesson missing a cover, then writes covers and titles into every version of those lessons in one transaction per program, recording every change so a restore command can undo it.

```mermaid
flowchart LR
  boot[API boot, production] --> marker{data_jobs: lesson-covers-backfill done?}
  marker -- yes --> skip[nothing]
  marker -- no --> lock[advisory lock] --> perProgram[per program]
  perProgram --> ai[Claude: titles + design + picture per lesson]
  ai --> tx[tx: lock program, insert covers, retitle, recompute contentHash, log changes]
  tx --> perProgram
  perProgram --> done[marker done + summary to log]
```

**How it fits today.** A cover is a `content_activities` row of document kind `cover`, at most one per lesson version and always first (lesson-cover D2, D3); its title is the version's `title` (D8), and a blank or "Day n" title shows a placeholder in the editor and no title line in the player¹. New covers default to design `middle` on `#1C1C1E` with no picture (D13). Design ids are an open catalogue checked by form only (cover-designs D21)². A precedent one-time script rewrote every cover with dry-run / `--apply` / `--restore`, one transaction per program under the program row lock, raw SQL that keeps `updatedAt`, `contentHash` recomputed, originals kept in `activity_document_backups`³. The server already calls Claude (`services/claude.ts`) for media tagging and publish summaries⁴. Backgrounds are `media` rows with `collection = BACKGROUNDS`, a `collectionKey` and tags (theme-backgrounds).

**Approaches considered.** *Chosen:* a self-running one-time job on boot, AI titles and picks, a change log with restore. *Rejected:* a plain SQL migration — it cannot write titles or choose designs; a hand-run script — a step that can be forgotten; rule-based titles (first reference / first line) — flat and truncated; drafts-only — members would never see covers until each lesson is republished; reviewing every title on production before it applies — two steps, not "once at release".

¹ docs/features/_archive/lesson-cover/SPEC.md D8 · ² `server/src/services/activity-document.ts:50`, `:318` · ³ `server/src/scripts/migrate-cover-designs.ts:1-21` · ⁴ `server/src/services/claude.ts:16-19`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Lesson create inserts a cover; the one-time lesson covers backfill job (boot runner, run-once marker, change log, restore/dry-run script); two new tables. | §server |
| client | ⬜ | Nothing: the web client renders no lesson documents (lesson-cover D16) and creates no lessons through a path that skips the server. | — |
| iphone | ⬜ | Nothing: Edit lesson's Cover sheet switch already shows on when a cover exists, and the editor, player and rails already draw covers and titles from the server's data. | — |

**Sequencing:** server only — the schema change and job in one phase, the create default with it.

**Backward compatibility:** No field changes. Released iPhone builds 2.2.0 and older draw a cover as their fallback page ("Update the app to see this.", lesson-cover D12); the owner accepted that they see it on every lesson once the job runs (D8). New titles are plain `title` values every build already shows.

**Blast radius:** Everything that reads lesson versions — the player, rails, program home, search (titles and cover subtitles are indexed), publish summaries and group sync (`contentHash`). The job recomputes `contentHash` with the content so group copies are not prompted to sync for it.

## Decisions

<!-- The one place rulings live. Record the DECISION — and, in one line, why, and why the rejected option lost. A stated preference
     is the INPUT to a row, not the row. Write each Ruling as something later code can be checked
     against without re-interpretation:
       · positive and specific — "store the full number, mask at render", not "don't truncate"
       · scope named — which apps, screens or endpoints it binds
       · "etc." / "and so on" expanded into the list, or the test for membership stated
       · the rejected alternative named, with the reason it lost (check-obligations warns on a bare one)
       · the enforcement hook, where one exists (lint rule, script, test)
     🔴 NEVER quote the user's prompt as the ruling. Operationalize it: a closed list, a measured
     value, an enumerated set of deviations. A ruling a stranger could implement two ways is not
     written yet.
     Who/date carries the provenance, so the Ruling itself needs no quote marks.
     The owner's own words go in §Idea "In your words", linked to this row — never in the Ruling.
     OPEN rows block the build go-ahead. Never delete a ruling; supersede it in place with a date. -->

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D1 | Covers on new lessons | `POST /api/programs/:id/lessons` creates the new draft version with one cover activity at position 0: design `middle`, background `#1C1C1E` with no image, eyebrow automatic, subtitle empty (lesson-cover D13), `fallback` from `coverFallback`. Every client gets it, released builds included. No AI at creation. Rejected: the iPhone switch defaulting on — misses released apps and other paths; AI at creation — a new lesson has no content to title from. | Luke 2026-12-13 |
| D2 | Which versions get a cover | The job gives a cover to every lesson version that has none: program drafts, published versions and group-owned (enrollment) versions, changed in place. A version that already has a cover is left exactly as it is. Rejected: drafts and published only — group copies would lag; drafts only — members would never see it. | Luke 2026-12-13 |
| D3 | Content fingerprint | Every version the job writes gets `contentHash` recomputed with `hashLessonContent` in the same transaction, so a group copy changed alongside its program is not prompted to sync for it. Raw SQL writes keep `updatedAt`. Rejected: leaving hashes stale — every group would see a spurious update. | Luke 2026-12-13 |
| D4 | Which lessons get a new title | A version needs a title when its `title`, trimmed, is empty or matches `^Day \d+$` case-insensitively (lesson-cover D8's "Day n"). Any other title is never changed. Rejected: retitling every lesson — would overwrite leaders' own names. | Luke 2026-12-13 |
| D5 | How titles are written | Claude (the server's `claudeClient`, model `sonnet`) receives one program at a time: per lesson its position, current title, the first 800 characters of its text and Bible page text, and its video titles; it returns a title of 2–6 words, at most 60 characters, no quotes, no "Day", no numbering, distinct within the program. One title per lesson, written to every version of that lesson that needs one (D4). Rejected: a rule (first reference / first line) — flat and truncated. | Luke 2026-12-13 |
| D6 | How a cover is chosen | In the same call Claude picks, per lesson getting a cover, one design id from the catalogue (D12) and, for a design that needs a photo, one Backgrounds picture by `collectionKey` from the list it is given (key, title, tags); no two adjacent lessons in a program share a design and no picture repeats within a program. The cover gets that design and `background.image` = the picture's media id (focal 0.5, 0.5) with the design's own colour and wash; one choice per lesson, used on every version of it that gets a cover. A lesson that already has a real title still gets a chosen design. Rejected: design only — most designs need a photo; one design everywhere — not "appropriate". | Luke 2026-12-13 |
| D7 | How it runs | On boot with `NODE_ENV=production`, after the server listens, the job starts in the background unless `data_jobs` has a finished `lesson-covers-backfill` row. A Postgres advisory lock keeps it to one instance. It runs program by program, logs a line per program and a summary, and writes the finished row with its counts. Locally it never runs on boot; `npm run data:lesson-covers` runs it (dry run by default, `--apply`, `--restore`). Rejected: a hand-run production command — can be forgotten. | Luke 2026-12-13 |
| D8 | Timing against the iPhone release | It runs at the first production boot after `/release` promotes the server, before the new iPhone build reaches everyone; builds 2.2.0 and older show the fallback page for covers until updated. Rejected: holding it behind a switch until the iPhone build is live — an extra manual step. | Luke 2026-12-13 |
| D9 | Review and undo | Before any release the owner runs the job locally (`npm run data:lesson-covers` dry run prints every proposed title and cover; `--apply` writes them for a look on the phone). Every change the job makes is logged in `lesson_cover_backfill_changes` before it is made: an inserted cover's activity id, and a retitled version's previous title. `--restore` (all, or `--program <id>` / `--lesson <id>`) deletes each inserted cover whose document is unchanged since and puts back each title still equal to the one the job wrote; anything a leader has changed since is left and reported. Rejected: approving titles on production first — two steps; no backup — irreversible. | Luke 2026-12-13 |
| D10 | AI failure | A program whose Claude call fails or returns invalid JSON is retried once; if it fails again its lessons still get covers with design `middle` and no picture, titles are left as they are, and the program is listed as `degraded` in the summary. A missing `ANTHROPIC_API_KEY` makes every program degraded. The job still finishes and marks itself done; `--apply --program <id>` re-runs a degraded program by hand. | (assumed at spec) 2026-12-13 |
| D11 | Concurrency | One transaction per program: `SELECT … FOR UPDATE` on the `study_programs` row (the lock publish takes), then its versions, as the cover-designs script does. The Claude call happens before the transaction, never inside it. Group copies are written in their own program's transaction keyed by the lesson they copy. | (assumed at spec) 2026-12-13 |
| D12 | The design catalogue | The job carries the cover design list as a constant mirroring the iPhone's `CoverTheme.catalogue` (ids and whether each needs a photo: full photo, photo-with-a-shape and colourised families need one; solid and line-art do not). An id the iPhone doesn't know is never written; a test pins the list against the ids in `activity-document.test.ts`. | (assumed at spec) 2026-12-13 |
| D13 | Already-covered lessons | A lesson version that already has a cover keeps it unchanged — design, picture and texts — even when its title is retitled. | (assumed at brainstorm) 2026-12-13 |
| D14 | Backup storage | Two new tables: `data_jobs` (name primary key, startedAt, finishedAt, summary jsonb) and `lesson_cover_backfill_changes` (id, lessonVersionId, kind `cover` or `title`, activityId nullable, previousTitle nullable, newTitle nullable, createdAt). `activity_document_backups` is not reused: it keeps originals of rewritten documents, and this job inserts rather than rewrites. | (assumed at spec) 2026-12-13 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/programs/:id/lessons` — unchanged shape; the created draft's activities now start with a cover (D1) | server | iphone (Add lesson), client (none today) | session, `canManageOrgContent` | unchanged | unchanged; `activities[0].document.kind = "cover"` | unchanged |
| Lesson version data read by every consumer — covers and titles written by the job (D2–D6) | server | iphone (editor, player, rails, program home) | unchanged | — | unchanged shapes | — |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | `DataJob` (`data_jobs`: name PK, startedAt, finishedAt nullable, summary jsonb nullable) | none | run-once marker for boot jobs (D7) | planned |
| SC2 | ADD | `LessonCoverBackfillChange` (`lesson_cover_backfill_changes`: id uuid, lessonVersionId, kind, activityId, previousTitle, newTitle, createdAt) | none | change log for restore (D9, D14) | planned |

**Data plan:** both tables are new and empty; no existing row changes at migration time. The job's data writes happen at runtime (D7), each logged first (D9). Both migrations are independent and additive; dropping them undoes them.

## server

- `services/lesson-covers-backfill.ts` (new): `planProgram` (gathers lessons, versions, text, videos), `askClaude` (D5, D6, D10 — strict JSON output validated with zod), `applyProgram` (D2, D3, D11, D13 — inserts covers at position 0 shifting the rest, retitles, recomputes `contentHash`, logs every change first), `restore` (D9), `runOnce` (D7 marker + advisory lock).
- `scripts/lesson-covers-backfill.ts` (new): CLI — dry run prints per program each lesson's old → new title and chosen design/picture; `--apply`; `--restore [--program|--lesson]`; `npm run data:lesson-covers`.
- `index.ts`: after `listen`, `if (NODE_ENV === 'production') void runOnce()` — never awaited, never blocks boot; errors recorded and logged.
- `services/program-lessons.service.ts` / `lesson-version.service.ts`: lesson create inserts the default cover (D1).
- Schema YAML + `npm run schema:diff` for SC1, SC2.

## Testing

- **server unit/integration (vitest, test DB):** create-lesson returns a draft whose first activity is a default cover (D1); `applyProgram` gives a cover to draft, published and group versions lacking one, leaves a covered version untouched, retitles only blank/"Day N" titles, writes the same title and design to every version of a lesson, recomputes `contentHash`, logs each change (D2–D6, D13); Claude stubbed — invalid output retried once then degraded (D10); `runOnce` does nothing when the marker is finished and takes the lock (D7); `restore` removes untouched inserted covers and restores titles, skipping and reporting leader-changed ones (D9); the design constant matches the catalogue ids (D12).
- **Owner trial (local, before release):** `npm run data:lesson-covers` → read the proposed titles and covers; `-- --apply` → open lessons on the phone: every lesson has a cover, Day-N lessons have real titles, designs vary; `-- --restore` → back as before.
- **Production check after `/release`:** `railway logs` shows the job's per-program lines and the summary with no `degraded` programs; open a few lessons.

## Out of scope

- Re-running the job for lessons created after it runs (they get a default cover via D1, titled by their leader).
- AI titles or covers for lesson templates and program import/export (lesson-cover D14, D17 — they carry no covers).
- Changing how a leader turns a cover off (lesson-cover D10 unchanged).
- The picture-preview-before-picking feature (queued next) and the open iPhone polish bugs.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Production content is unseen: the local trial shows quality on test data only; title quality on real lessons is checked after release. | accepted — D9 restore covers a bad run |
| F2 | Claude cost and time scale with programs; one call per program keeps it to roughly one call per program on production. | build-time risk — the job task measures it on local data and logs duration |
