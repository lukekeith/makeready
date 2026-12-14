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
| server | ✅ | Every new lesson starts with a cover (all three creation paths); the one-time lesson covers backfill job (boot runner, run-once marker, change log, restore/dry-run script); two new tables; `activityCount` on the member studies payload counts no cover (D15). | §server |
| client | ✅ | Web leader app: Program home's publish guard ("lessons without an activity") and the Edit-activity "set the title of the entire lesson, which has N activities" count only non-cover activities (D15). Audit 2026-12-13: the ⬜ claim was wrong — `program-home-modal.vue:335` and `leader-enrollment-schedule.store.ts:631` count every activity, so a cover-only lesson would pass the guard. | §client |
| iphone | ✅ | Program home's publish guard (`ProgramHomePage.lessonsWithoutActivities`) and the calendar lesson card's planning state (`CardLesson`: ready colour, "Select activities") count only non-cover activities (D15). Audit 2026-12-13: the ⬜ claim was wrong — with D1 every new lesson carries a cover, so both would treat an empty lesson as having content. Edit lesson's Cover sheet switch, the editor, player and rails need nothing. | §iphone |

**Sequencing:** server first (schema, job, create default, `activityCount`) → client ∥ iphone (D15 counts; no contract shape change, they never import each other).

**Backward compatibility:** No field is renamed, removed or retyped. `activityCount` (member studies payload) drops covers from its count — a narrowing of a number, read only by the web client (`member-studies-island.vue`), not by any iPhone build. Released iPhone builds 2.2.0 and older draw a cover as their fallback page ("Update the app to see this.", lesson-cover D12); the owner accepted that they see it on every lesson once the job runs (D8). Released builds that predate D15 count a cover as an activity, so their publish guard lets a cover-only lesson through until they update (accepted, D15). New titles are plain `title` values every build already shows.

**Blast radius:** Everything that reads lesson versions — the player, rails, program home, search (titles and cover subtitles are read live by `lesson-search.ts`, no index to refresh), publish (a draft whose hash equals the latest published version's is dropped, `program-publish.service.ts:180`), group sync diffs (compare activities by `activityKey`, `enrollment-sync-changes.ts:74`), media usage (`media_usage` rows per `activityKey`), per-activity completion analytics (a cover's count reads 0, as it does today for covered lessons — iPhone looks counts up by key, `EnrollmentSchedulePage.swift:618`). The job keeps one `activityKey` per lesson across all its versions (D3) so publish and sync see no spurious change.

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
| D1 | Covers on new lessons | Every lesson the server creates through `createLessonsFromTemplate` (`program-lessons.service.ts:202`) — `POST /api/programs/:id/lessons`, a program created from a template (`createProgramFromTemplate`) and a program's days raised (`resizeProgramLessons`) — gets one cover activity at position 0 of its new draft, the template's starters following from position 1. The document is exactly the iPhone's new cover (`ActivityDocument.cover()`, `ActivityDocument.swift:551`): `schemaVersion` 1, kind `cover`, background `{color: "#1C1C1E"}`, no actions, chrome `topAction: none`, content theme `middle`, eyebrow `{visible: true, format: "day"}`, title `{}`, subtitle `{text: "", visible: true}`; activity title `Cover sheet`; `estimatedSeconds` 3 (counted in the version's total); `fallback` = `coverFallback(<the version's final title>)` — in `createLesson`, after `body.title` is applied. Program import (`program-export.ts:287`) creates lessons with no cover (§Out of scope). No AI at creation. Every client gets it, released builds included. Rejected: the iPhone switch defaulting on — misses released apps and other paths; only `POST …/lessons` — template-created and resized programs would still start bare; AI at creation — a new lesson has no content to title from. | Luke 2026-12-13 · scope widened to all three create paths: audit auto (recommended) 2026-12-13 |
| D2 | Which versions get a cover | The job gives a cover to every lesson version that has none: program drafts, published versions and group-owned (enrollment) versions, changed in place. A version that already has a cover is left exactly as it is. Rejected: drafts and published only — group copies would lag; drafts only — members would never see it. | Luke 2026-12-13 |
| D3 | Content fingerprint | Every version the job writes gets `contentHash` recomputed with `hashLessonContent` and `estimatedSeconds` recomputed as the sum of its activities' seconds (the cover adds 3), in the same transaction. The covers the job inserts for one lesson share ONE new `activityKey` across all of that lesson's versions (draft, published, group-owned) and an identical document apart from `fallback` (which follows each version's title), so an untouched draft still hashes equal to its latest published version and publish drops it (`program-publish.service.ts:180`), and group sync diffs (by `activityKey`) show no added activity. After inserting a cover that names a picture, `syncActivityMediaUsage(tx, key)` runs for its key; restore runs it again after deleting. Raw SQL writes keep `updatedAt`. Rejected: leaving hashes stale — every untouched draft would publish as a new version; a key per version — sync would report an added activity. | Luke 2026-12-13 · key, seconds and media usage: audit auto (recommended) 2026-12-13 |
| D4 | Which lessons get a new title | A version needs a title when its `title`, trimmed, is empty or matches `^Day \d+$` case-insensitively (lesson-cover D8's "Day n"). Any other title is never changed. Rejected: retitling every lesson — would overwrite leaders' own names. | Luke 2026-12-13 |
| D5 | How titles are written | Claude (the server's `claudeClient`, model `sonnet`) receives one program at a time: per lesson its position, current title, the first 800 characters of its text and Bible page text, and its video titles; it returns a title of 2–6 words, at most 60 characters, no quotes, no "Day", no numbering, distinct within the program. One title per lesson, written to every version of that lesson that needs one (D4). Rejected: a rule (first reference / first line) — flat and truncated. | Luke 2026-12-13 |
| D6 | How a cover is chosen | In the same call Claude picks, per lesson getting a cover, one design id from the catalogue (D12) and, for a design that needs a photo, one Backgrounds picture by `collectionKey` from the list it is given (key, title, tags); no two adjacent lessons in a program share a design and no picture repeats within a program. The cover document is D1's new cover with the design applied exactly as the iPhone's `CoverEditModel.applyDesign` (`CoverEditModel.swift:76`) does: `content.theme` = the id; a design with a solid colour (solid and line-art families) sets `background.color` to it and has no image, gradient or wash; any other design keeps `#1C1C1E`, sets `background.image = {mediaId, focal: {x: 0.5, y: 0.5}}` to the chosen picture, and sets `background.wash` to the design's wash where it has one (colourised family), none otherwise. One choice per lesson, used on every version of it that gets a cover. Pictures come from the MakeReady org's Backgrounds (`media.collection = BACKGROUNDS`, `organizationId = MAKEREADY_ORG_ID`), which every org may use (`content-media.service.ts:30`). A lesson that already has a real title still gets a chosen design. Rejected: design only — most designs need a photo; one design everywhere — not "appropriate". | Luke 2026-12-13 |
| D7 | How it runs | On boot with `NODE_ENV=production`, after the server listens, the job starts in the background unless `data_jobs` has a finished `lesson-covers-backfill` row — started from `index.ts`'s `listen` callback beside the other jobs, as `src/jobs/lesson-covers-backfill.ts`, holding `pg_try_advisory_lock` on its own key the way `jobs/memo-maintenance.ts:101` does, so one instance runs it and another skips. `server/Dockerfile:78` sets `NODE_ENV=production` for every deployed image, so **staging runs it first**, when `main` is pushed and staging pulls it — the dress rehearsal on staging data before `/release` promotes the same image (audit 2026-12-13). It runs program by program, logs a line per program and a summary, and writes the finished row with its counts. Locally it never runs on boot; `npm run data:lesson-covers` runs it (dry run by default, `--apply`, `--restore`). Rejected: a hand-run production command — can be forgotten. | Luke 2026-12-13 |
| D8 | Timing against the iPhone release | It runs at the first production boot after `/release` promotes the server, before the new iPhone build reaches everyone; builds 2.2.0 and older show the fallback page for covers until updated. Rejected: holding it behind a switch until the iPhone build is live — an extra manual step. | Luke 2026-12-13 |
| D9 | Review and undo | Before any release the owner runs the job locally (`npm run data:lesson-covers` dry run prints every proposed title and cover; `--apply` writes them for a look on the phone). Every change the job makes is logged in `lesson_cover_backfill_changes` before it is made: an inserted cover's activity id, and a retitled version's previous title. `--restore` (all, or `--program <id>` / `--lesson <id>`) deletes each inserted cover whose document is unchanged since and puts back each title still equal to the one the job wrote; anything a leader has changed since is left and reported. Rejected: approving titles on production first — two steps; no backup — irreversible. | Luke 2026-12-13 |
| D10 | AI failure | A program whose Claude call fails or returns invalid JSON is retried once; if it fails again its lessons still get covers with design `middle` and no picture, titles are left as they are, and the program is listed as `degraded` in the summary. A missing `ANTHROPIC_API_KEY` makes every program degraded. The job still finishes and marks itself done; `--apply --program <id>` re-runs a degraded program by hand. | (assumed at spec) 2026-12-13 |
| D11 | Concurrency | One transaction per program: `SELECT … FOR UPDATE` on the `study_programs` row (the lock publish and lesson create take), then `FOR UPDATE` on every `lesson_versions` row it will write (the lock every draft and group-copy write takes, `lesson-version.service.ts:207`), then the versions re-read under those locks, as the cover-designs script does. Under the lock each version is re-checked: one that gained a cover since planning is skipped, a title no longer blank/"Day N" is not changed. The Claude call happens before the transaction, never inside it. Group copies (versions with an `enrollmentId`) carry their lesson's `lessonId`, so they are written in that lesson's program's transaction. | (assumed at spec) 2026-12-13 |
| D12 | The design catalogue | The job carries the cover design list as a constant mirroring the iPhone's `CoverTheme.catalogue` (`MakeReadyUI/CoverPage.swift:54`, 24 ids) and, per id, what `CoverDesign.of` gives `applyDesign`: family, `solidColor` (or none) and `wash` colour + opacity (or none). An id outside that list is never written; a server test pins the 24 ids in catalogue order and each one's solid colour and wash as literals copied from `CoverPage.swift`. | (assumed at spec) 2026-12-13 |
| D13 | Already-covered lessons | A lesson version that already has a cover keeps its design, picture and texts unchanged even when its title is retitled; only the cover's server-owned `fallback` follows the new title (`coverFallback`), as a title edit does (`program-lessons.service.ts:297`). | (assumed at brainstorm) 2026-12-13 |
| D14 | Backup storage | Two new tables: `data_jobs` (name primary key, startedAt, finishedAt, summary jsonb) and `lesson_cover_backfill_changes` (id, lessonVersionId, kind `cover` or `title`, activityId nullable, previousTitle nullable, newTitle nullable, createdAt). `activity_document_backups` is not reused: it keeps originals of rewritten documents, and this job inserts rather than rewrites. | (assumed at spec) 2026-12-13 |
| D15 | A cover is not content | Wherever an app decides whether a lesson has content or how many activities it has, an activity of kind `cover` is not counted: server `activityCount` in the member studies payload (`study-enrollment-view.ts:131`); iPhone `ProgramHomePage.lessonsWithoutActivities` (publish guard), `CardLesson`'s planning state (ready colour, "Select activities", the activity list it summarises) and `StudyProgramHomeMapper`'s `lessonSortEnabled` (two or more non-cover activities, since the sort list already leaves the cover out, `ActivitySortModel.swift:99`); web `program-home-modal.vue` `lessonsWithoutActivities` (publish guard) and `leader-enrollment-schedule.store.ts` `lessonActivityCount`. Nothing else changes: players, rails, editors and per-activity analytics still list the cover. Released iPhone builds count it until updated (accepted). Rejected: the server refusing to publish a cover-only lesson — released builds would meet an error they cannot explain; leaving the counts — every new lesson (D1) would pass the publish guard empty. | auto (recommended) 2026-12-13 |
| D16 | Lessons with no content | The job gives a cover to a version with no other activity too (every lesson gets one, D2); D15 keeps such a lesson counted as empty, and its title is left as it is when Claude has no text to title from (it receives no lesson text, so it returns no title for it). | auto (recommended) 2026-12-13 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/programs/:id/lessons` — unchanged shape; the created draft's activities now start with a cover (D1) | server | iphone (Add lesson), client (none today) | session, `canManageOrgContent` | unchanged | unchanged; `activities[0].document.kind = "cover"` | unchanged |
| Lesson version data read by every consumer — covers and titles written by the job (D2–D6) | server | iphone (editor, player, rails, program home), client (leader app program home, schedule) | unchanged | — | unchanged shapes | — |
| `POST /api/programs` from a template, `PATCH /api/programs/:id` raising `days` — unchanged shape; each created lesson's draft starts with a cover (D1) | server | iphone (create program, edit days), client (leader app) | session, unchanged | unchanged | unchanged | unchanged |
| Member studies payload `lessons[].activityCount` — counts no `cover` activity (D15) | server | client (`member-studies-island.vue` vacuous-complete rule) | unchanged | — | `activityCount: number`, same type, covers excluded | — |
| "A lesson has content" rule — a lesson whose only activity is a cover counts as having none (D15); consumer-side, no wire change | server (rule owner) | iphone (`ProgramHomePage`, `CardLesson`), client (`program-home-modal.vue`, `leader-enrollment-schedule.store.ts`) | — | — | `activities[].kind == "cover"` already on the wire | — |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | `DataJob` (`data_jobs`: name PK, startedAt, finishedAt nullable, summary jsonb nullable) | none | run-once marker for boot jobs (D7) | landed `20261214044710_lesson_cover_backfill_tables` |
| SC2 | ADD | `LessonCoverBackfillChange` (`lesson_cover_backfill_changes`: id uuid, lessonVersionId, kind, activityId, previousTitle, newTitle, createdAt) | none | change log for restore (D9, D14) | landed `20261214044710_lesson_cover_backfill_tables` |

**Data plan:** both tables are new and empty; no existing row changes at migration time. The job's data writes happen at runtime (D7), each logged first (D9). Both migrations are independent and additive; dropping them undoes them.

## server

- `services/lesson-covers-backfill.ts` (new): `planProgram` (gathers lessons, versions, text, videos), `askClaude` (D5, D6, D10 — strict JSON output validated with zod), `applyProgram` (D2, D3, D11, D13 — inserts covers at position 0 shifting the rest, retitles, recomputes `contentHash`, logs every change first), `restore` (D9), `runOnce` (D7 marker + advisory lock).
- `scripts/lesson-covers-backfill.ts` (new): CLI — dry run prints per program each lesson's old → new title and chosen design/picture; `--apply`; `--restore [--program|--lesson]`; `npm run data:lesson-covers`.
- `jobs/lesson-covers-backfill.ts` + `index.ts`: in the `listen` callback beside the other jobs, `if (NODE_ENV === 'production')` import and start it — never awaited, never blocks boot; errors recorded and logged (D7).
- `services/program-lessons.service.ts`: `createLessonsFromTemplate` inserts the default cover at position 0 for every lesson it creates; `createLesson` sets its `fallback` from the final title (D1).
- `services/study-enrollment-view.ts`: `activityCount` excludes `cover` (D15).
- `services/lesson-covers-backfill.ts` reads lesson text with `documentText` (`activity-document.ts`) and the design constant (D12); inserts shift positions with the offset trick `assignPositions` uses (`lesson-version.service.ts:281`), since `(lessonVersionId, position)` is unique.
- Schema YAML + `npm run schema:diff` for SC1, SC2.

## client

- `islands/leader-app/components/program-home-modal.vue`: `lessonsWithoutActivities` counts only non-`cover` activities (D15).
- `islands/leader-app/stores/leader-enrollment-schedule.store.ts`: `lessonActivityCount` counts only non-`cover` activities (D15).

## iphone

- `Pages/Manage/Program/ProgramHomePage.swift`: `lessonsWithoutActivities` counts only activities whose `kind` is not `cover` (D15).
- `Components/Card/CardLesson.swift`: the planning state's ready check, "Select activities" and its activity list use non-`cover` activities (D15).
- `UI2/Containers/Programs/StudyProgramHomeMapper.swift:61`: `lessonSortEnabled` needs two or more non-`cover` activities (D15).
- No new screen, overlay, route or activity kind; the "every activity behaves the same outside Edit" rules are untouched.

## Testing

- **server unit/integration (vitest, test DB):** create-lesson, create-from-template and raise-days each give every new lesson a draft whose first activity is D1's cover, `fallback` matching the title (D1); `activityCount` excludes a cover (D15); one inserted cover shares its `activityKey` across a lesson's versions and an untouched draft still publishes as no change (D3); `applyProgram` gives a cover to draft, published and group versions lacking one, leaves a covered version untouched, retitles only blank/"Day N" titles, writes the same title and design to every version of a lesson, recomputes `contentHash`, logs each change (D2–D6, D13); Claude stubbed — invalid output retried once then degraded (D10); `runOnce` does nothing when the marker is finished and takes the lock (D7); `restore` removes untouched inserted covers and restores titles, skipping and reporting leader-changed ones (D9); the design constant matches the catalogue ids (D12).
- **client (vitest):** program home's publish guard counts a cover-only lesson as without an activity (D15).
- **iphone (XCTest):** `lessonsWithoutActivities` and `CardLesson`'s ready check treat a cover-only lesson as empty (D15).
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
| F3 | contract: new lessons are created by three paths sharing `createLessonsFromTemplate` (`program-lessons.service.ts:202`; callers `:279`, `:384`, `:398`); D1 named only `POST …/lessons`, so template-created and resized programs would start bare | D1 widened to all three; §Contract row added |
| F4 | contract: §Apps marked client and iphone ⬜, but both decide "lesson has content" by `activities` being non-empty — iPhone `ProgramHomePage.swift:83` (publish guard), `CardLesson.swift:60`; web `program-home-modal.vue:335` (publish guard), `leader-enrollment-schedule.store.ts:631`; server `study-enrollment-view.ts:131` `activityCount` drives the web vacuous-complete rule (`member-studies-island.vue:56`). With D1 every new lesson would pass both publish guards empty | D15; client and iphone ✅ with closed change lists; §Contract rows added |
| F5 | contract: `hashLessonContent` hashes `activityKey` (`activity-document.ts:502`) and sync diffs by `activityKey` (`enrollment-sync-changes.ts:74`); a cover key per version would make every untouched draft republish and every group see an added activity | D3: one key per lesson across its versions |
| F6 | stale-spec: D11's program lock alone does not exclude a leader's draft or group-copy write, which locks only the `lesson_versions` row (`lesson-version.service.ts:207`) and, for a group, `scheduled_lessons` (`enrollment-lessons.ts:89`); the Claude call runs before the transaction, so state can move between planning and writing | D11: version rows locked and re-checked under the lock |
| F7 | stale-spec: `NODE_ENV=production` is baked into `server/Dockerfile:78`, so staging (auto-pulls `main`) runs the job before `/release` reaches production — D7/D8 said production only | D7 records staging as the first run; F1's unseen-content risk now has a staging look before production |
| F8 | stale-spec: D6's "design's own colour and wash" needs the iPhone's per-design recipe; `applyDesign` (`CoverEditModel.swift:76`) writes `background.color` for solid designs, `image` + optional `wash` otherwise | D6 and D12 corrected to that recipe |
| F9 | inserted covers that name a picture must refresh `media_usage` (`syncActivityMediaUsage`, `content-media.service.ts:88`), or the media library shows Backgrounds pictures as unused; also each version's stored `estimatedSeconds` | D3 |
| F10 | the precedent job pattern is `src/jobs/` with `pg_try_advisory_lock` (`jobs/memo-maintenance.ts:101`), started in `index.ts`'s `listen` callback (`index.ts:628`) | D7, §server |
| F11 | no member progress writer exists on the server today (`activityProgress` is only read), so a cover never records completion; lesson completion is "any activity completed" (`study-enrollment-view.ts:34`), so covers do not un-complete finished lessons; per-activity analytics list a cover with 0, as for today's covered lessons | no change |
| F12 | the exact cover-document shape (`ActivityDocument.cover()`) and the 24 designs' solid colours and washes live only in Swift; a server copy can drift | build-time risk — Phase 1's job task copies them as literals from `CoverPage.swift` / `ActivityDocument.swift` and its test pins them (D12) |

## Plan

The plan, task by task: `docs/features/lesson-covers-everywhere/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · Cover document module and the design catalogue
- Phase 1 · Task 2 · Every new lesson starts with a cover
- Phase 1 · Task 3 · Member studies `activityCount` skips the cover
- Phase 1 · Task 4 · `data_jobs` and `lesson_cover_backfill_changes` tables
- Phase 2 · Task 5 · Plan a program and ask Claude for titles and covers
- Phase 2 · Task 6 · Apply a program's covers and titles under locks
- Phase 2 · Task 7 · Restore what the backfill wrote
- Phase 2 · Task 8 · Run once on boot, the CLI, and the contract freeze
- Phase 3 · Task 9 · iPhone counts no cover as lesson content
- Phase 4 · Task 10 · Web leader app counts no cover as lesson content
