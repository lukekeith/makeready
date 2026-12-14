# starters-from-backgrounds — spec
> md · no ticket

## Idea

**Why.** Cover designs, text themes and Bible themes start a page from one of five "starter photos" (ridge, river, lake, lake-wide, milkyway — cover-designs D11). Those five are placeholders: every committed file is a flat grey-blue rectangle ("PLACEHOLDER - swap for the Unsplash photo"), on production as well as locally, and locally their rows even point at a made-up host so nothing loads. Meanwhile the owner imported 104 real Backgrounds pictures into both environments. The starter photos should go, and everything that started from one should start from a real Backgrounds picture instead. Local must also stay an identical copy of production's Backgrounds so testing on Local shows what production shows.

**What success looks like.** Choosing a photo design or theme shows a real photo everywhere — the matching Backgrounds picture. No page anywhere shows the grey placeholder. The five starter rows and their files no longer exist. Every Backgrounds key production has also exists on Local after every local data reset that can reach production (D5, D13).

**In your words.** "we need to eliminate all the local starter photos then and only use the ones we imported" → D1, D2, D3, D4. "if I'm pointed at local, local should have an identical copy of all the background images in production" → D5.

**The concept.** The server keeps answering the app's request for "stock" photos by their old ids, but each id now resolves to a Backgrounds picture by key — so every iPhone build, released ones included, gets real photos with no app change. A one-time step repoints every page that uses a starter photo to its Background and deletes the starter rows. A sync command makes local's Backgrounds match production's, and runs on every local fixtures reset.

**How it fits today.** `GET /api/media/stock` returns `{ id, mediaId, url, thumbnailUrl, width, height }` for each starter in a fixed order, read by `MediaActions.loadStockPhotos` into `AppState.stockPhotos`¹. Cover designs name a starter by id (`CoverDesign.starterStockId`), text themes by `.photo(stockID:)` / `.tint` / `.window`, Bible themes likewise; a design applied to a page with no image places that starter's `mediaId` as `background.image`². Starter rows are `media` rows in the MakeReady library with `exifData.stockId`, created by `npm run media:stock:import`³. Backgrounds are `media` rows with `collection = BACKGROUNDS` and a stable `collectionKey`; production and local hold the same 104 keys (checked 2026-12-13); media ids differ per environment.

**Approaches considered.** *Chosen:* resolve the stock ids to Backgrounds on the server — no app change, released builds covered. *Rejected:* changing the iPhone to name Backgrounds keys directly — needs an app release, and released builds would keep asking for the deleted starters; replacing the placeholder files with five more photos — the owner wants only the imported pictures.

¹ `server/src/routes/media.ts:337`, `iphone/MakeReady/State/Actions/MediaActions.swift` · ² `iphone/MakeReadyUI/CoverPage.swift:101`, `iphone/MakeReadyUI/TextTheme.swift:37-43`, `iphone/MakeReady/UI2/Containers/Programs/TextThemeDocument.swift:140-175` · ³ `server/src/services/stock-photos.ts`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Stock ids resolve to Backgrounds; one-time repoint + delete of the starter rows; Backgrounds sync from production into local, run on fixtures reset; the stock import, its files and fixtures removed. | §server |
| client | ⬜ | Nothing: no file under `client/` names `media/stock`, a stock id or a starter; its one background renderer (`ThemedBackground.vue`) draws a URL string from the old theme model, never a document `mediaId` (audited 2026-12-14). | — |
| iphone | ⬜ | Nothing: it keeps calling `/api/media/stock` with the same shape; the ids it names (ridge…milkyway) now return Backgrounds pictures. `StockPhoto` requires only `id`, `mediaId`, `url`; an omitted id degrades to no image; no starter image is bundled or cached on disk (audited 2026-12-14). | — |

**Sequencing:** server only, one phase.

**Backward compatibility:** `/api/media/stock`'s shape and ids are unchanged; only `mediaId`, `url`, `thumbnailUrl`, `width`, `height` now describe a Backgrounds row. Every released build keeps working and shows real photos. Two behaviours a released build shows, both accepted (F8, F9): a session that loaded the stock list before the deploy keeps the old starter ids in memory until relaunch, and a save placing one after the starters are deleted is refused with the existing 400 and error banner; and because the app recognises a starter by comparing `mediaId`s, a text or Bible page whose picture a leader picked by hand from one of the five mapped Backgrounds is now treated as a starter and swapped when a photo theme is applied (covers keep their own image).

**Blast radius:** pages whose `background.image.mediaId` is a starter row (repointed, D3); group copies and published versions carrying them (same repoint, `contentHash` recomputed); media usages (re-derived for every touched activity, D9) and the library (starter rows gone); `activity_document_backups` and the two earlier scripts that write to it (SC1).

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
| D1 | The mapping | ridge → `10-blue-ridge`, river → `38-braided-river`, lake → `11-moonwater`, lake-wide → `31-highland-loch`, milkyway → `41-star-trails`, kept as one server constant. Rejected: picking per environment — keys are the stable name in both. | Luke 2026-12-13 |
| D2 | `/api/media/stock` | Same path, auth and response shape, same five ids in the same order; each entry's `mediaId`, `url`, `thumbnailUrl`, `width`, `height` come from the active Backgrounds row whose `collectionKey` is the mapped key. A key with no row is omitted (as a missing starter is today). Rejected: a new endpoint naming keys — released builds call this one. | (assumed at brainstorm) 2026-12-13 |
| D3 | Pages using a starter | A one-time step rewrites `background.image.mediaId` from each starter row's id to its mapped Background's id (focal and the rest of the background kept) in every `content_activities` and `lesson_template_activities` document, every version (draft, published, group copies), recomputing `contentHash` on each lesson version it touches, one transaction per program under the program row lock, originals kept in `activity_document_backups` (reason `starters-from-backgrounds`) with `--restore`. Rejected: leaving them — they would keep a grey placeholder or break once the rows go. | Luke 2026-12-13 |
| D4 | Deleting the starters | After D3, the five starter `media` rows (`exifData.stockId` set) are deleted with their stored files; `npm run media:stock:import`, `server/src/scripts/media-stock-import.ts`, the import half of `stock-photos.ts` and `server/fixtures/images/stock/` are removed from the code. A starter row still named by any document after D3 is not deleted and is reported. | Luke 2026-12-13 |
| D5 | Local mirrors production | `npm run media:backgrounds:sync` reads production's Backgrounds list (`GET https://api.makeready.org/api/media/browse?collection=backgrounds` with `MAKEREADY_API_KEY`) and, for every key local lacks, downloads the original and creates it locally with the same key, title and tags through the existing Backgrounds import path; a local Background whose key production lacks is reported, never deleted. `fixtures:reset` runs it at its end; with no network or no key it warns and the reset still succeeds. Rejected: copying the database rows — ids and storage differ per environment. | Luke 2026-12-13 |
| D6 | When it runs on production | D3 + D4 run once on the first production boot after `/release`, recorded in the existing `data_jobs` table (lesson-covers-everywhere SC1, on main) as `starters-from-backgrounds`, done as D11 defines; locally `npm run data:starters` (dry run by default, `--apply`, `--restore`). D2 takes effect with the deploy. | (assumed at spec) 2026-12-13 |
| D7 | Order against lesson-covers-everywhere | Both jobs are independent: the covers job picks Backgrounds by key and never names a starter. If both are pending on one boot, this one runs first so no new cover is built on a starter: in `server/src/index.ts`'s listen callback the production branch awaits this job's run-once function and only then starts the covers job (today each boot job is a fire-and-forget import, so without the chain they would run side by side). Rejected: dropping the order — it costs one `await`. | (assumed at spec) 2026-12-13 · how: auto (recommended) 2026-12-14 |
| D8 | Which Backgrounds row a stock id resolves to (refines D2) | The media row with `organizationId = MAKEREADY_ORG_ID`, `collection = 'BACKGROUNDS'`, `isActive = true` and `collectionKey` = the D1 key — the same filter the covers job uses. `width`/`height` are passed as stored. Rejected: matching on `collectionKey` alone — a row can keep its key after leaving the collection or being deactivated. | auto (recommended) 2026-12-14 |
| D9 | What the repoint rewrites (refines D3) | Every slot `documentMediaRefs` reads — `background.image.mediaId`, `content.posterMediaId`, `content.presenter.avatarMediaId` — when it holds a starter row's id, in `content_activities` (per program, under the `study_programs … FOR UPDATE` lock, version rows in id order) and `lesson_template_activities` (rows locked `FOR UPDATE`, as `convert-bible-flow` does). After each write it calls `syncActivityMediaUsage(tx, activityKey)` and recomputes `contentHash` with `hashLessonContent`. A starter whose mapped Background (D8) is absent is not repointed: its documents are left and listed. Rejected: `background.image` only — a starter is an ordinary library picture a leader can have put in a poster or avatar slot, and D4 would then never be able to delete it. | auto (recommended) 2026-12-14 |
| D10 | Backups and restore (refines D3, D4) | The backup is keyed `(sourceTable, sourceId, reason)` (SC1), so this job's backup never overwrites a `cover-designs` or `bible-flow` one. `--restore` puts back only documents that are untouched since the repoint (the existing check) and whose backed-up starter row still exists; every other backup is reported as not restorable and kept. So restore is a local, before-delete tool: `data:starters -- --apply --keep-starters` runs D3 without D4, plain `--apply` and the boot job run both. Rejected: soft-deleting the starters so restore always works — the owner wants the rows and files gone; overwriting the earlier backup — it destroys another migration's undo. | auto (recommended) 2026-12-14 |
| D11 | Deleting a starter, and when the job is done (refines D4, D6) | A starter is deleted when no `content_activities` or `lesson_template_activities` document names it in any D9 slot (a document scan, never `media_usages`; cover usages do not block — covers are rendered copies). Deleting removes the stored objects the row's url resolves to (the `.jpeg`, `-md.jpeg`, `-thumb.jpeg` and their three `.webp` siblings, through `deleteFromR2`; skipped when the url yields no storage key, as with local's made-up host) and then the row (tags and usages cascade). The boot job writes `finishedAt` only when no starter row remains; otherwise it leaves the `data_jobs` row unfinished with the leftover starters and the documents naming them in `summary`, and the next boot runs again. Every run writes its per-document list to `summary`, which is how production's rewrite is seen (F1). Rejected: marked done on any completed run — staging was never checked for the five keys, and a starter placed by a stale session mid-run (F8) would stay forever. | auto (recommended) 2026-12-14 |
| D12 | The sync's write path and safety (refines D5) | `media:backgrounds:sync` writes in-process through `importBackgrounds` (`services/makeready-media.ts`), one item per missing key: `{ key, title, altText, tags, file }` with production's values and the bytes downloaded from the row's `url`. It never starts AI enrichment: a production row with neither alt text nor tags is created with enrichment skipped. It refuses to write unless `checkGuard` passes for a local target and `assertFixtureBucket` passes, and it skips with a warning when R2 is unconfigured, when `MAKEREADY_API_KEY` is unset, when the fetch fails, and under `FIXTURES_TARGET=staging`. Rejected: the `media:backgrounds:import` script path — it posts over HTTP and needs a running local server and a local key, which a reset has neither of. | auto (recommended) 2026-12-14 |
| D13 | What "mirrors" means (refines D5) | Add-only by key: production's title, tag and alt-text edits to a key local already has are not copied, and local pixels are a re-encode of production's stored JPEG. Besides local keys production lacks, the sync reports local rows that hold a production key but are inactive or outside the Backgrounds collection. Rejected: updating present keys — it overwrites local test edits on every reset and was not asked for. | auto (recommended) 2026-12-14 |
| D14 | Where the reset calls the sync (refines D5) | `fixtures/runner.ts` `main()` calls a `syncBackgrounds` dependency on `MainDeps` after a successful `reset` (every scenario; not `seed`, not `new-group`), catches any failure, warns, and still exits 0. Tests pass a stub, and the sync is skipped under `VITEST` as `seedImages` is — no test reaches the network. Rejected: calling it inside `runFixtures` — the DB test suites call that directly. | auto (recommended) 2026-12-14 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/media/stock` (unchanged shape; values from Backgrounds, D2) | server | iphone (`MediaActions.loadStockPhotos`) | session or API key (`requireAuth`) | — | `{ success, stock: [{ id, mediaId, url, thumbnailUrl, width, height }] }` — `thumbnailUrl`, `width`, `height` nullable, as today | 401, 403 (inactive user), 500 |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | `ActivityDocumentBackup` unique `[sourceTable, sourceId]` → `[sourceTable, sourceId, reason]` | none (not on any API) | one backup per document per migration, so this job cannot overwrite an earlier migration's original (D10) | landed 2026-12-14 · `20261214151525_activity_backup_reason` |

`data_jobs` already exists (lesson-covers-everywhere SC1). No API shape changes.

**Data plan:** SC1 loosens a unique key — every existing row still satisfies it, no backfill; edited in `server/schema/schema.yaml`, migration generated by `npm run schema:diff`, and the two existing writers (`migrate-cover-designs.ts`, `convert-bible-flow.ts`) and `convert-bible-flow.test.ts` move to the new compound key in the same task. D3 rewrites document image ids, originals backed up and restorable while the starters exist (D10); D4 deletes the starter media rows only after no document names them (D11). Ordering: SC1's migration before the job's first run — both ship in one deploy and migrations apply before boot.

## server

- `services/stock-photos.ts`: `listStock` resolves ids through the D1 map to Backgrounds rows (D8); the importer, `STOCK_DIR` and the hash removed (D4); a finder for starter rows by `exifData.stockId` stays for the job. `routes/media.ts`: the route's OpenAPI text.
- `services/starters-from-backgrounds.ts` (new) + `scripts/starters-from-backgrounds.ts` + `npm run data:starters`: dry run / `--apply` / `--apply --keep-starters` / `--restore` for D3 + D4 (D9–D11), including the starter deleter (no existing function removes a media row's stored files). `jobs/starters-from-backgrounds.ts` (new): the run-once boot job with its own advisory lock key, copied from `jobs/lesson-covers-backfill.ts`; chained before the covers job in `index.ts` (D6, D7).
- `schema/schema.yaml` + generated migration: SC1; `migrate-cover-designs.ts` and `convert-bible-flow.ts` use the new compound key.
- `scripts/media-backgrounds-sync.ts` (new), `npm run media:backgrounds:sync`, called from `fixtures/runner.ts` `main()` after a reset (D5, D12–D14).
- Remove `media:stock:import`, `src/scripts/media-stock-import.ts`, `fixtures/images/stock/`, the `importStockPhotos` import and call in `fixtures/images.ts` (it recreates the starters on every reset), and the `stockId` / `stockHash` inputs in `services/makeready-media.ts`; `test/media-stock.test.ts` is rewritten for D2.

## Testing

- **server (vitest):** `/api/media/stock` returns the five ids in order with the mapped Backgrounds' ids and urls, omitting a missing key (D2); the repoint rewrites every version and template document naming a starter, recomputes `contentHash`, backs up, and `--restore` puts it back (D3); starter rows are deleted only when unreferenced (D4); the sync creates missing keys, skips present ones, reports extras, and a failed fetch leaves the reset green (D5); the runner skips when `data_jobs` marks it done (D6). Added by the audit: poster and avatar slots are repointed and `media_usages` follow (D9); a `cover-designs` backup on the same document survives this job's backup (SC1, D10); `--restore` refuses a document whose starter is gone (D10); with a mapped key absent nothing of that starter is repointed, the row is kept and the job stays unfinished, then finishes on a later run (D11); the deleter removes the six stored objects and tolerates a url with no storage key (D11); the sync passes production's alt text and tags, starts no enrichment, refuses a non-local target and reports inactive or out-of-collection keys (D12, D13); a throwing sync leaves `main()` at exit 0 (D14). Tests create the mapped-key Backgrounds themselves by upsert on `collectionKey` (it is unique across all media on the shared test database); the committed fixture Backgrounds are `01-alpenglow`…`06-copper-dunes`, none of them mapped.
- **Owner trial (local):** `npm run data:starters` (dry run) then `-- --apply`; on the phone, photo designs and themes start from real photos; the 4 local pages that used a starter now show their Background. The agent walk env cannot show this: its reset has no R2 settings and no production key, so it holds no mapped Backgrounds and `/api/media/stock` is empty there, as it is today (F7) — the owner trial on Local is the acceptance check.

## Out of scope

- Changing which Backgrounds the themes' cards draw beyond the five mapped starters.
- Any iPhone change; any web change.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Production documents naming starter rows are unseen, and no dry run happens there: the boot job applies. | accepted — the job writes its per-document list to `data_jobs.summary` (D11); backups kept (D10) |
| F2 | `data_jobs` exists on main (`server/atlas/migrations/20261214044710_lesson_cover_backfill_tables.sql`, `schema.yaml` `DataJob`). | closed — nothing to add |
| F3 | schema: `activity_document_backups` allows one backup per document (`schema.yaml` `unique: [sourceTable, sourceId]`), and both existing writers upsert over it (`migrate-cover-designs.ts:97`, `convert-bible-flow.ts:127`); starter pages are mostly covers that already hold a `cover-designs` backup. | SC1 + D10 |
| F4 | No function deletes a media row with its stored files: `deleteMedia` (`services/content.ts:173`) leaves R2 alone, `deleteMakeReadyMedia` only deactivates. Only `media_tags` and `media_usages` reference `media`, both cascading. | D11 — the job carries its own deleter |
| F5 | There is no boot job runner that orders jobs; each is an independent import in `index.ts:646`. | D7 — chained by an `await` |
| F6 | The fixture reset re-imports the starters on every run (`fixtures/images.ts:31, 349`), and `test/media-stock.test.ts` imports the importer. | §server removal list |
| F7 | A freshly reset database, the test database and the agent walk env hold none of the five mapped keys, so the stock list is empty there. Unchanged from today (the stock import sits behind the same R2 skip). | accepted — tests seed their own; no fixture row added, because a fixture row would hold the key and the add-only sync would never replace it with production's picture |
| F8 | A released app keeps the stock list in memory for the session (`ActivitiesEditorContainer.swift:2861`, loaded once when empty): a session older than the deploy can place a starter id after the repoint. Saved before the delete, the starter is kept and the job retries next boot (D11); saved after, the save is refused with the existing 400 (`content-media.service.ts:51`) and a relaunch fixes it. | accepted — rare and recoverable, stated in §Apps |
| F9 | The iPhone tells a starter from a chosen picture by id (`TextThemeDocument.swift:85`), so the five mapped Backgrounds now count as starters on text and Bible pages. | accepted — stated in §Apps; no released-build fix possible |
| F10 | The five mapped keys are in no committed file; production and local were checked 2026-12-13, staging was not, and staging's image also runs the boot job. | covered by D11 — a missing key leaves the starter and the job unfinished rather than breaking pages |
| F11 | The first production run cannot be undone by `--restore` once the starters are deleted, and production has no CLI access. | accepted — the repoint is an id swap to the owner's mapped picture; backups stay in the table for a hand repair |

## Plan

The plan, task by task: `docs/features/starters-from-backgrounds/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · One document backup per migration (SC1)
- Phase 1 · Task 2 · Stock ids resolve to Backgrounds; the starter import is removed
- Phase 1 · Task 3 · Repoint every document that names a starter, with restore
- Phase 1 · Task 4 · Delete unreferenced starters; the run and `npm run data:starters`
- Phase 1 · Task 5 · The run-once boot job, before the covers job
- Phase 1 · Task 6 · `media:backgrounds:sync`, run by every fixtures reset
