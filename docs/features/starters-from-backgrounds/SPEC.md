# starters-from-backgrounds — spec
> md · no ticket

## Idea

**Why.** Cover designs, text themes and Bible themes start a page from one of five "starter photos" (ridge, river, lake, lake-wide, milkyway — cover-designs D11). Those five are placeholders: every committed file is a flat grey-blue rectangle ("PLACEHOLDER - swap for the Unsplash photo"), on production as well as locally, and locally their rows even point at a made-up host so nothing loads. Meanwhile the owner imported 104 real Backgrounds pictures into both environments. The starter photos should go, and everything that started from one should start from a real Backgrounds picture instead. Local must also stay an identical copy of production's Backgrounds so testing on Local shows what production shows.

**What success looks like.** Choosing a photo design or theme shows a real photo everywhere — the matching Backgrounds picture. No page anywhere shows the grey placeholder. The five starter rows and their files no longer exist. Local's Backgrounds always match production's, by key, after every local data reset.

**In your words.** "we need to eliminate all the local starter photos then and only use the ones we imported" → D1, D2, D3, D4. "if I'm pointed at local, local should have an identical copy of all the background images in production" → D5.

**The concept.** The server keeps answering the app's request for "stock" photos by their old ids, but each id now resolves to a Backgrounds picture by key — so every iPhone build, released ones included, gets real photos with no app change. A one-time step repoints every page that uses a starter photo to its Background and deletes the starter rows. A sync command makes local's Backgrounds match production's, and runs on every local fixtures reset.

**How it fits today.** `GET /api/media/stock` returns `{ id, mediaId, url, thumbnailUrl, width, height }` for each starter in a fixed order, read by `MediaActions.loadStockPhotos` into `AppState.stockPhotos`¹. Cover designs name a starter by id (`CoverDesign.starterStockId`), text themes by `.photo(stockID:)` / `.tint` / `.window`, Bible themes likewise; a design applied to a page with no image places that starter's `mediaId` as `background.image`². Starter rows are `media` rows in the MakeReady library with `exifData.stockId`, created by `npm run media:stock:import`³. Backgrounds are `media` rows with `collection = BACKGROUNDS` and a stable `collectionKey`; production and local hold the same 104 keys (checked 2026-12-13); media ids differ per environment.

**Approaches considered.** *Chosen:* resolve the stock ids to Backgrounds on the server — no app change, released builds covered. *Rejected:* changing the iPhone to name Backgrounds keys directly — needs an app release, and released builds would keep asking for the deleted starters; replacing the placeholder files with five more photos — the owner wants only the imported pictures.

¹ `server/src/routes/media.ts:337`, `iphone/MakeReady/State/Actions/MediaActions.swift` · ² `iphone/MakeReadyUI/CoverPage.swift:101`, `iphone/MakeReadyUI/TextTheme.swift:37-43`, `iphone/MakeReady/UI2/Containers/Programs/TextThemeDocument.swift:158` · ³ `server/src/services/stock-photos.ts`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Stock ids resolve to Backgrounds; one-time repoint + delete of the starter rows; Backgrounds sync from production into local, run on fixtures reset; the stock import, its files and fixtures removed. | §server |
| client | ⬜ | Nothing: the web client neither reads `/api/media/stock` nor draws lesson pages. | — |
| iphone | ⬜ | Nothing: it keeps calling `/api/media/stock` with the same shape; the ids it names (ridge…milkyway) now return Backgrounds pictures. | — |

**Sequencing:** server only, one phase.

**Backward compatibility:** `/api/media/stock`'s shape and ids are unchanged; only `mediaId`, `url`, `thumbnailUrl`, `width`, `height` now describe a Backgrounds row. Every released build keeps working and shows real photos.

**Blast radius:** pages whose `background.image.mediaId` is a starter row (repointed, D3); group copies and published versions carrying them (same repoint, `contentHash` recomputed); media usages and the library (starter rows gone).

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
| D6 | When it runs on production | D3 + D4 run once on the first production boot after `/release`, recorded in the `data_jobs` table (created by lesson-covers-everywhere SC1; if that feature has not landed, this one adds it) as `starters-from-backgrounds`; locally `npm run data:starters` (dry run by default, `--apply`, `--restore`). D2 takes effect with the deploy. | (assumed at spec) 2026-12-13 |
| D7 | Order against lesson-covers-everywhere | Both jobs are independent: the covers job picks Backgrounds by key and never names a starter. If both are pending on one boot, this one runs first so no new cover is built on a starter. | (assumed at spec) 2026-12-13 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/media/stock` (unchanged shape; values from Backgrounds, D2) | server | iphone (`MediaActions.loadStockPhotos`) | session | — | `{ success, stock: [{ id, mediaId, url, thumbnailUrl, width, height }] }` | 401, 500 |

## Schema & API changes

No schema change (established 2026-12-13) — `data_jobs` comes from lesson-covers-everywhere (D6).

**Data plan:** D3 rewrites document image ids, originals backed up and restorable; D4 deletes five media rows only after no document names them.

## server

- `services/stock-photos.ts`: `listStock` resolves ids through the D1 map to Backgrounds rows; the importer removed (D4).
- `services/starters-from-backgrounds.ts` (new) + `scripts/starters-from-backgrounds.ts`: dry run / `--apply` / `--restore` for D3 + D4; boot runner hook (D6, D7).
- `scripts/media-backgrounds-sync.ts` (new), `npm run media:backgrounds:sync`, called at the end of `fixtures:reset` (D5).
- Remove `media:stock:import`, `scripts/media-stock-import.ts`, `fixtures/images/stock/`, and fixture layers that create starter rows.

## Testing

- **server (vitest):** `/api/media/stock` returns the five ids in order with the mapped Backgrounds' ids and urls, omitting a missing key (D2); the repoint rewrites every version and template document naming a starter, recomputes `contentHash`, backs up, and `--restore` puts it back (D3); starter rows are deleted only when unreferenced (D4); the sync creates missing keys, skips present ones, reports extras, and a failed fetch leaves the reset green (D5); the runner skips when `data_jobs` marks it done (D6).
- **Owner trial (local):** `npm run data:starters` (dry run) then `-- --apply`; on the phone, photo designs and themes start from real photos; the 4 local pages that used a starter now show their Background.

## Out of scope

- Changing which Backgrounds the themes' cards draw beyond the five mapped starters.
- Any iPhone change; any web change.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Production documents naming starter rows are unseen; D3's dry run lists them. | accepted — backup + `--restore` |
| F2 | `data_jobs` is created by lesson-covers-everywhere, which agents are building now. | build-time risk — the job task checks for the table and adds it if absent (D6) |
