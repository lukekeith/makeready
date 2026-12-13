# theme-backgrounds — spec
> lg · ticket none · related: lesson-themes program (P6 starter photos), cover-designs D11

## Idea

**Why.** Leaders dressing a lesson page or cover today pick a photo from their phone or from the
media library — and the media library is a growing mix of MakeReady's 200+ cover images and every
photo their organisations have uploaded. The owner is generating a curated set of full-screen
photography made to sit behind lesson text. This feature makes that set a third photo source,
**Backgrounds**, that every group leader in every organisation can open on its own, and gives the
owner one command to keep adding to it.

**What success looks like.** On the iPhone, a leader taps the photo button on any activity that takes a
background image — a text or Bible page, or the lesson cover (D17) — taps the **Backgrounds** tab at the top of the
Choose image page (Photos · Media · Backgrounds), sees only the
curated photos at full quality in the owner's order, and taps one — it is the background. On a group
or program cover the cover menu offers **Backgrounds** beside *Choose from library*, and the pick goes
through the existing framing step. The owner drops new files in a folder, runs one command against
local, staging or production, and they appear for everyone.

**In your words.**
- "the user can tap to add a photo and then select Backgrounds as a source" → D3, D9
- "I need these accessible on any activity that uses an image" → D17
- "fix the image selection screen's menu at the top to be tabs … if we add more sources in the future, then the tabs can slide left/right" → D18
- "the media library will contain a ton of stuff, so I just want it to be easy to find and select what the user wants" → D1, D3
- "I need them accessible to all group leaders to use" → D2
- "I need a way to add more images like this" → D5
- "these are the size and format of the images that we'll use" → D6

**The concept.** Backgrounds are MakeReady-library photos marked with a collection. Everything that
already makes MakeReady's library shared — one system org every signed-in user can read, writes by
super admins only, picks referenced by id and tracked as usages — carries over unchanged.

```mermaid
flowchart LR
  F[owner's folder<br/>NN-slug.jpg] -->|npm run media:backgrounds:import| P[POST /api/makeready/media<br/>collection=backgrounds]
  P --> M[(Media · MakeReady org<br/>collection backgrounds)]
  M -->|GET /api/media/browse?collection=backgrounds| G[iPhone grid · Backgrounds source]
  G -->|lesson page / cover| A[background.image.mediaId]
  G -->|group / program cover| C[framing → cover-image with sourceMediaId]
```

**How it fits today.** The iPhone lesson editor's Background sheet pushes the route
`UI2Destination.chooseActivityBackground`, which opens the Choose image page
(`MediaHomeContainer(mode: .pickActivityBackground)`), whose title is a dropdown over
`ImageChooserSource` — Photos | Media library — remembered per phone[^1]. Text and Bible pages reach
it from the Background sheet (Image option, thumbnail, "more images"); the lesson cover from its own
Background panel. Poll, write, YouTube and video pages have no background-image control on iPhone —
their editors store a colour only[^6]. Group and program covers have their own menu — Edit · Change ·
Choose from library · View, or Photos · Choose from library with no cover — opening the same screen
in `.pick(CoverOwner)`[^2]. A pick stores only `background.image{mediaId, focal}`; MakeReady media is
referenced, not copied, and the save already accepts MakeReady-org media for any org[^3]. MakeReady's
library is written only through `/api/makeready/media` by super admins; its only importer reads d2m's
catalogue and stores every image at most 1200px on its longest side (with 400px and 150px
variants)[^4]. Media has no collection or category field; tags are free text[^5]. The owner's samples
are JPEG 1320×2868 (iPhone full-screen portrait), 0.4–1.2 MB, named `NN-slug.jpg`. **The starting library is the owner's 50 finished images** in `/Users/lukekeith/MakeReady/AI` (owner 2026-12-12), loaded into each environment with the import command.

**Approaches considered.** Chosen: a collection on MakeReady media, filtered by the existing browse
endpoint and shown as a third source in the existing picker. Rejected: a reserved tag (any tag edit
removes it, and it clutters the Tags filter); a separate Background model and store (duplicates
Media's access rules, R2 variants and usage tracking); a Backgrounds chip inside Media library (still
buried in the mixed grid).

[^1]: iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:1454-1456; UI2Shell.swift:362; ImageChooserSource.swift:5-29; MediaHomeContainer.swift:17-51
[^6]: iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:787-789 (`showsActivity` hides the tool row for poll, write, youtube, video states); ActivityEntry.swift:15; PollEditorContainer.swift:79,153; WriteEditorContainer.swift:76,135; YoutubeEditorContainer.swift:63,191; ActivityDocument.swift:477-531 (their builders write `background:{color}`); cover panel ActivitiesEditorContainer.swift:2878-3000
[^2]: iphone/MakeReady/UI2/Containers/Groups/GroupDetailContainer.swift:131-155; StudyProgramHomeContainer.swift:350
[^3]: server/src/services/activity-document.ts:335-357; server/src/services/content-media.service.ts:28-34,86-95
[^4]: server/src/routes/makeready-media.ts; server/src/services/makeready-media.ts:37-46; server/scripts/media-makeready-import.ts
[^5]: server/schema/schema.yaml:1020-1170 (Media), 1175-1262 (MediaTag, TagCategory); enums in server/schema/enums.yaml

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `Media.collection` + `Media.collectionKey`; browse filters by collection; the super-admin create keeps Backgrounds full size and enriches them with AI alt text and tags; the folder import command; fixtures | §server |
| client | ⬜ | Out of scope (D10): the web picker (`media-library-picker-modal.vue:249,278,382`) calls only `/admin/api/organizations/{org}/media/library` — the user's own org, no MakeReady library — so it has no place to add a source yet. The web client calls neither `/media/browse` nor `/media/sources`, and it has no player for activity documents: `ThemedBackground.vue:19-22` draws the legacy theme's `background.image` URL string and nothing in `client/` reads `background.image.mediaId` (audit 2026-12-13). Nothing on the web reads Backgrounds | — |
| iphone | ✅ | The Choose image page's header becomes sliding tabs — Photos · Media · Backgrounds (a new d2m `PageHeader` style); a collection presentation of the Media screen (d2m, screen `media-home`); Backgrounds as the third source on text and Bible pages and the lesson cover; a Backgrounds row in the group and program cover menus opening the Media screen on Backgrounds only | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone builds
against the frozen contract → the cross-app walk.

**Backward compatibility:** every change is additive. A released iPhone build ignores the new
`collection` field, never sends `collection=`, and keeps showing Backgrounds as ordinary MakeReady
photos under Media library (they are MakeReady-org media). A released build's stored
`imageChooser.source` is `photos` or `library`; a new build storing `backgrounds` and then being
downgraded falls back to Photos (`ImageChooserSource.stored` already defaults unknown values).

**Blast radius:** `/api/media/browse` and `/api/media/sources` (Media tab, both pickers),
`listLibrary`, the MakeReady import and fixture reset (`media:makeready:import`, fixtures images),
`content-media.service` usage sync (reads `background.image.mediaId` — unchanged), the library and
item endpoints (`mapRow` spreads every Media column, so they carry `collection`/`collectionKey` too —
additive), iPhone's persisted `mediaLibrary` cache (`PersistedState.swift:364` decodes with
`decodeIfPresent` — the new optional fields are safe).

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
| D1 | What marks a Background | *Amended 2026-12-13 (audit): the enum lives in `server/schema/enums.yaml` as `MediaCollection { BACKGROUNDS }` (house casing, `enums.yaml:7-18`); the wire value is lowercase `"backgrounds"`, mapped in the service in both directions.* A new nullable `Media.collection` (enum `MediaCollection`, one value today: `backgrounds`). It can be set only on MakeReady-org media, only through `/api/makeready/media` (super admin); every generic media write leaves it null. Why: a field a tag edit can't remove, room for later collections. Rejected: a reserved tag `background` (removable by any tag edit, shows in the Tags filter); a separate Background model (duplicates Media's access rules, R2 variants and usage tracking) | Luke 2026-12-12 |
| D2 | Who sees and uses Backgrounds | Every signed-in user, in every org, exactly as MakeReady's library today (media-library D1/D16); picks are referenced by media id, never copied into the org. Why: the access rules and the save-time check already exist. Rejected: a per-org copy (curation forks per org) | Luke 2026-12-12 |
| D3 | The Choose image page | *Superseded in part 2026-12-12 by D18 (tabs replace the dropdown; "Media library" reads "Media").* `ImageChooserSource` gains `backgrounds`, title **Backgrounds**, third in the dropdown after Photos and Media library. In it the grid shows only active MakeReady media with `collection = backgrounds`, with the search field and the Tags filter; the Source, Leader and Time chips are hidden. The choice is remembered like the other two. Why: the owner's "select Backgrounds as a source". Rejected: a separate Backgrounds screen (a second grid to build); a chip inside Media library (still in the mixed grid) | Luke 2026-12-12 |
| D4 | Order | Ascending by `collectionKey` (the file name stem, e.g. `01-alpenglow`), so the owner's numbering is the order. Why: the owner controls order by naming files. Rejected: date added (re-imports reshuffle); title A–Z (loses the curated order) | Luke 2026-12-12 |
| D5 | Adding Backgrounds | `cd server && npm run media:backgrounds:import -- --dir <folder> --api <server url>` with `MAKEREADY_API_KEY` (a super admin's key). It reads every `.jpg`, `.jpeg`, `.png` and `.webp` directly in `<folder>` (not subfolders), in file-name order; `collectionKey` = the lower-cased stem; title = the stem without a leading `NN-` number, hyphens to spaces, each word capitalised (`01-alpenglow` → "Alpenglow"); it POSTs each to `/api/makeready/media` with `collection: backgrounds`; a 409 (key already imported) is a skip; 429 retries as the d2m import does; it ends by printing added · skipped · failed counts. Why: drop files in a folder, one command per environment. Rejected: an upload screen (no admin UI, media-library D2); reusing the d2m import (needs d2m running, no folder) | Luke 2026-12-12 |
| D6 | Image size | A Background's stored original is resized only to fit inside 1320×2868 (never enlarged), JPEG quality 85; its 400px and 150px variants are made as for other MakeReady media and the grid uses the 400px one. Every other MakeReady import keeps today's 1200px cap. Why: they fill the phone screen. Rejected: the 1200px cap (cuts ~60% of the height) | Luke 2026-12-12 |
| D7 | Alt text and tags | *Amended 2026-12-13 by D21 (audit): fixtures never call the AI; on Local the AI cannot fetch the image.* When the create request carries no `altText` and no `tags`, a Background is enriched with AI alt text and tags exactly as library captures are (`enrichMediaWithAI`), after the row is created. Why: search and the Tags filter work with no typing. Rejected: typed tags per image (slow; the owner adds dozens at a time) | Luke 2026-12-12 |
| D8 | Removing or renaming | *Amended 2026-12-13 by D19 (audit): the import never brings a hidden Background back (its key still exists → skip); the MakeReady PATCH gains `isActive` to unhide one.* Removing a file from the folder changes nothing. The existing super-admin `DELETE /api/makeready/media/:id` hides one (`isActive false`); pages already using it keep their `mediaId` and keep rendering it (media-library D18). `PATCH` edits title, alt text, tags and `collection` (null removes it from Backgrounds). The import never deletes. Why: a mistaken run can't break lessons. Rejected: the import deleting what's missing from the folder (a run from the wrong or a half-copied folder would hide images lessons use) | Luke 2026-12-12 |
| D9 | Group and program covers | The group detail and program home cover menus gain a **Backgrounds** row (glyph `image`) right after *Choose from library* — with a cover: Edit image · Change image · Choose from library · Backgrounds · View image; with no cover: Photos · Choose from library · Backgrounds. It opens the Media screen in its cover-pick mode showing only Backgrounds (as D3); the pick goes through the existing framing step and saves with `sourceMediaId` as a library pick does today (media-library D10). Why: owner wants Backgrounds wherever a leader chooses a photo. Rejected: lesson pages only (recommended — tall photos are cropped to the cover's band; the owner chose covers too) | Luke 2026-12-12 |
| D10 | Apps | server + iphone. The web client is out of scope. Why: iPhone is the primary app; the web picker has no MakeReady library to extend yet. Rejected: web too (a third app, and its picker needs the MakeReady library first) | Luke 2026-12-12 |
| D11 | Starter photos for cover designs | Backgrounds are meant to become the cover designs' starter photos (a design names a Background by `collectionKey`, replacing cover-designs D11's separate `stock/` set). That change is a `/builder:revise` of cover-designs, not built here; this feature only guarantees `collectionKey` is unique and stable. Why: one library to curate; the owner's own images satisfy PROGRAM P6. Rejected: a second stock store (two places to curate) | Luke 2026-12-12 |
| D12 | Released iPhone builds | No transition needed: they see Backgrounds as MakeReady photos under Media library and ignore `collection`. Why: every change is additive. Rejected: hiding Backgrounds from Media library (no reason to; they are useful there too) | Luke 2026-12-12 |
| D17 | Which activities | *Superseded in part 2026-12-13 by D22 (audit): only text, Bible and cover take a background image on iPhone.* Backgrounds is offered wherever an activity takes an image: the Background sheet's Image option, its thumbnail and its "more images" command in the lesson editor, for all seven activity kinds — text, bible, video, youtube, write, poll, cover — which all push the one Choose image page (`.chooseActivityBackground`). A video's poster and a presenter's avatar are not chosen from a photo source on iPhone (they come from the video), so they are untouched. Enforced by an XCTest over every kind. Why: the owner wants Backgrounds on any activity that uses an image. Rejected: per-kind pickers (seven copies of one screen) | Luke 2026-12-12 |
| D18 | The Choose image page's header | The title dropdown is replaced by a row of text tabs beside the back glyph: **Photos · Media · Backgrounds** (Media library is shortened to "Media"), the selected one in the active treatment of C-069 NavTabButton collapsed (expansion 0), the others in its inactive one. The row scrolls horizontally when the tabs don't fit, and the selected tab is scrolled into view, so later sources slide left/right. Tapping a tab switches the grid at once; the last tab is remembered per phone as the dropdown choice was. It is a new `PageHeader` style built by d2m (`request_project_change`, subject PageHeader), approved by the owner before the iPhone phase wires it — **renders approved by the owner 2026-12-13** (previews `tabs`, `tabs-overflow`; d2m change cmxm2d8kb0005v0t5qwdhaugn). Group and program cover menus keep their rows (D9). Why: the owner asked for tabs that slide as sources grow. Rejected: keeping the dropdown (hides the sources behind a tap); a segmented control (fixed width, can't slide when more sources come) | Luke 2026-12-12 |
| D13 | Browse with a collection | *Amended 2026-12-13 by D20 (audit): the collection cursor has its own kind; `type` is ignored with `collection`.* `GET /api/media/browse?collection=backgrounds` returns only active MakeReady-org photos with that collection, ignores `sources`, keeps `tags` and `q`, orders by `collectionKey` ascending, and pages with an opaque cursor over `collectionKey`. Any other `collection` value is a 400. Why: one endpoint the picker already calls. Rejected: a new `/api/backgrounds` endpoint (a second list shape for the same items) | (assumed at spec) 2026-12-12 |
| D14 | Uniqueness | *Superseded 2026-12-13 by D19 (audit): a composite unique lets a key re-import after `collection` is set to null.* `collectionKey` is unique per collection among MakeReady media (`@@unique([collection, collectionKey])`); a create with a key already present answers 409. A create with `collection` needs `collectionKey`, and a `collectionKey` without `collection` is a 400. Why: makes the import idempotent. Rejected: matching on title (titles can repeat) | (assumed at spec) 2026-12-12 |
| D15 | Fixtures | *Amended 2026-12-13 by D21 (audit): the six fixture images carry committed alt text and tags, and an idempotent create/skip/repair step imports them.* Six owner Backgrounds are committed to `server/fixtures/images/backgrounds/` (resized per D6) and every fixture reset imports them through the service with `collection: backgrounds`, so `media-home`'s `full` scenario has a non-empty Backgrounds source. Why: walks and d2m captures need real data. Rejected: generated placeholder images (house rule: samples are real, supported data) | (assumed at spec) 2026-12-12 |
| D16 | The browse item shape | Every browse item gains `collection` (string or null) and `collectionKey` (string or null). Why: the iPhone tells a Background apart without a second request. Rejected: a separate flag `isBackground` (not extensible) | (assumed at spec) 2026-12-12 |
| D19 | Background key uniqueness and hiding | `Media.collectionKey String?` is **unique on its own** (`unique: true` in the YAML); only `POST /api/makeready/media` sets it. A create whose `collectionKey` already exists on any Media row — whatever its `collection` or `isActive` — answers 409, so the import skips it. `PATCH collection: null` keeps the key (the image leaves Backgrounds and a re-import still skips it); `PATCH collection: "backgrounds"` on a row with no `collectionKey` is a 400. `PATCH /api/makeready/media/:id` gains `isActive: boolean` so a super admin can unhide a Background; the import never changes `isActive`. Why: the composite `@@unique([collection, collectionKey])` treats `(NULL,'x')` and `('backgrounds','x')` as different, so a removed image would come back on the next run. Rejected: the composite unique (D14 — removal undone by re-import) | auto (recommended) 2026-12-13 |
| D20 | The collection cursor | With `collection`, `nextCursor` is base64url of `k\|<collectionKey>`; a cursor that doesn't decode to that kind — or a `createdAt\|id` cursor sent with `collection`, or a `k\|` cursor sent without it — is a 400 (today a bad cursor silently restarts at page 1, which would loop a pager forever). `type` is ignored with `collection` (Backgrounds are photos). Why: a pager that drops `collection=` must fail loudly. Rejected: reusing the `createdAt\|id` cursor (wrong order) | auto (recommended) 2026-12-13 |
| D21 | AI enrichment and fixtures | `createMakeReadyMedia` enriches a Background exactly as D7 says (URL-based `enrichMediaWithAI`, fire-and-forget). The six fixture Backgrounds are listed in `server/fixtures/images/backgrounds/index.ts` with committed `title`, `altText` and `tags`, so a fixture reset never calls the AI. A new `importBackgrounds(items)` in `services/makeready-media.ts` creates, skips (key exists) or repairs (R2 object missing) each, using the Background writer (D6) — the pattern of `importFromCatalog`. With no R2 config the reset skips them, as it does every image (`fixtures/README.md` gains the line). On Local the AI cannot reach the `R2_PUBLIC_URL` image, so imported Backgrounds there get no AI alt text or tags; staging and production do. Why: walks and captures need deterministic, offline fixtures. Rejected: sending the image bytes to the AI (changes the shared `analyzeImage`; only Local benefits) | auto (recommended) 2026-12-13 |
| D22 | Which activities take a Background | Backgrounds is offered wherever iPhone takes a background image today: **text and Bible pages** (the Background sheet's Image option, its thumbnail and its "more images" command) and **the lesson cover** (its Background panel — `selectImageOption`, `pickImage`, `tapImageThumbnail`). All push `.chooseActivityBackground`, so no per-kind work. Poll, write, YouTube and video pages have no background-image control on iPhone (colour only, saved as `background:{color}`), so they are out of scope. Enforced by an XCTest over all seven kinds against a pure `ActivitiesEditorContainer.offersBackgroundImage(canvasContent:) -> Bool` (true for text, bible, cover; false for poll, write, youtube, video). Why: the owner asked for every activity that uses an image, and these three are the ones that do. Rejected: adding image backgrounds to poll, write, YouTube and video here (new editor saves, d2m screens, player rendering and the "behaves the same outside Edit" rules — a feature of its own) | auto (recommended) 2026-12-13 |
| D23 | The Backgrounds grid on iPhone | In Backgrounds the Media screen shows a **collection presentation**: grid anchored at the top, no month pills, no date label, tiles in server (key) order, the Source, Leaders and Time chips hidden, search and Tags kept, empty copy "No backgrounds yet", the existing failed state ("Couldn't load photos · Retry"). These are `MakeReadyUI` changes d2m makes: one `request_project_change` on screen `media-home` (C-034/C-035/C-129) beside the D18 `PageHeader` request, approved by the owner before the container wires them — **renders approved by the owner 2026-12-13** (previews `collection`, `collection-empty`; d2m change cmxm2m2r80012v0t5uq9y0z0r). Search and Tags filter on the phone (as Media does today); the Tags options come from the Backgrounds store. Why: a date-anchored grid opens a curated, numbered set at its last image under meaningless months. Rejected: reusing the date grid as is | auto (recommended) 2026-12-13 |
| D24 | Cover picks and the Backgrounds store | A cover pick (`.pick(CoverOwner)`) shows **no tabs**: its header title is "Backgrounds" when opened from the Backgrounds row and "Choose image" otherwise. The route becomes `.chooseCoverFromLibrary(owner:, source: CoverLibrarySource = .all)` (`.all`, `.backgrounds`), every match updated (`UI2Shell.swift:351`, `isFullScreen`, `GroupDetailContainer`, the `replaceTop` match at `MediaHomeContainer.swift:532`). AppState gains a `backgrounds` EntityStore plus an ordered id list, written only by `MediaActions.loadBackgrounds()` (pages `limit=200` by `nextCursor`, refreshed each time Backgrounds opens, generation and org guards as `loadAllMedia`, load error console-only); it is never upserted into `mediaLibrary` and never persisted to disk; both pick paths resolve an id from `mediaLibrary` or `backgrounds`; sign-out clears it. Why: `loadAllMedia`'s page-1 `replaceAll` would drop Backgrounds mixed into `mediaLibrary`. Rejected: tabs in cover pick (the menu row already chose the source) | auto (recommended) 2026-12-13 |
| D25 | Stored dimensions | `createMakeReadyMedia` records `width`/`height` of the **stored original** (after rotate and resize), for every MakeReady create. Why: Backgrounds resize on the server, so measuring the request image stores the wrong size, and it feeds `MediaMap.width/height`. Rejected: measuring the input (correct only when the client already resized) | auto (recommended) 2026-12-13 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/media/browse` (EDIT) | server | iphone | session | existing `sources, type, tags, q, cursor, limit` + optional `collection=backgrounds` (D13) | existing `{ success, data[], limit, hasMore, nextCursor }`; each item gains `collection: string \| null`, `collectionKey: string \| null` (D16) | 400 unknown `collection`; 400 bad `limit`; 400 a cursor of the wrong kind for the request (D20); 403 unknown source (without `collection`, unchanged) |
| `POST /api/makeready/media` (EDIT) | server | the import command (`media:backgrounds:import`), the d2m import | session or API key, super admin | existing body + optional `collection: "backgrounds"`, `collectionKey: string` (1–120, `[a-z0-9-]`) (D14) | `201 { success, data: Media & { tags } }`; a Background's `url` is the full-size original (D6) | 400 key without collection or collection without key; 403 not super admin; 409 d2m slug already imported, or `collectionKey` already on any Media row (D19) |
| `PATCH /api/makeready/media/:id` (EDIT) | server | the import command (none yet calls it; future admin UI) | super admin | existing fields + optional `collection: "backgrounds" \| null`, `isActive: boolean` (D19) | unchanged | 400 `collection: "backgrounds"` on a row with no `collectionKey`; 403; 404 not MakeReady media |
| `npm run media:backgrounds:import` (ADD) | server | the owner (CLI) | `MAKEREADY_API_KEY` super-admin key | `-- --dir <folder> --api <url>` | prints one line per file (added · skipped · failed, a file over 7 MB failing as too large) and the totals; exit 1 when any failed | missing `--dir`/`--api`/key → usage message, exit 2 |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | `MediaCollection` enum (`BACKGROUNDS`, in `schema/enums.yaml`) | `collection` = `"backgrounds"` | D1 | planned |
| SC2 | ADD | `Media.collection MediaCollection?` | `collection` on browse items | D1, D16 | planned |
| SC3 | ADD | `Media.collectionKey String? @unique` + index `(organizationId, collection, collectionKey)` | `collectionKey` | D4, D19 | planned |
| SC4 | EDIT | `GET /api/media/browse` | `collection` query param | D13 | planned |
| SC5 | EDIT | `POST /api/makeready/media` | `collection`, `collectionKey` body fields | D5, D14 | planned |
| SC6 | EDIT | `PATCH /api/makeready/media/:id` | `collection` body field | D8 | planned |

**Data plan:** additive only — both columns nullable, every existing row stays null and nothing is
backfilled. The migration is generated by `npm run schema:diff` from `server/schema/schema.yaml`, never
hand-written; undone by dropping the two columns, the index, the unique constraint and the enum.
Production and staging get Backgrounds only when the owner runs the import against them (D5).

## server

- **Schema**: SC1 in `server/schema/enums.yaml`, SC2–SC3 in `server/schema/schema.yaml` (Media, `:1020-1170`); migration via `npm run schema:diff`.
- **`services/makeready-media.ts`**: `createMakeReadyMedia` takes `collection` and `collectionKey`;
  refuses a duplicate key with `MakeReadyMediaError(409)`; for a Background, `writeVariants` makes the
  original with `fit: 'inside'` 1320×2868 instead of 1200×1200 (D6), names the R2 object
  `makeready/<collectionKey>-<ts>`; records `width`/`height` of the stored original (D25); refuses a
  `collectionKey` present on any row (D19); when neither `altText` nor `tags` were given it calls
  `enrichMediaWithAI(media.id, url, …)` (D7) without awaiting it. `writeVariants` takes the size
  limit as an argument. `updateMakeReadyMedia` accepts `collection` and `isActive` (D8, D19).
  `importBackgrounds(items)` creates · skips · repairs as `importFromCatalog` does (D21).
- **`routes/makeready-media.ts`**: zod `createSchema` gains `collection: z.enum(['backgrounds']).optional()`
  and `collectionKey: z.string().min(1).max(120).regex(/^[a-z0-9-]+$/).optional()` with the pairing
  rule of D14 as a `superRefine`; `patchSchema` gains `collection: z.enum(['backgrounds']).nullable().optional()`
  and `isActive: z.boolean().optional()`.
  Neither schema strips a field it accepts.
- **`services/media-library.ts`**: `listBrowse` takes `collection`; when set it skips the source
  check, queries `organizationId = MAKEREADY_ORG_ID, collection, isActive, type photo`, applies
  `tags` and `q` as today, ignores `type`, orders by `collectionKey` asc and returns a `k\|` cursor
  over it (D13, D20); items carry `collection` (mapped to `"backgrounds"`) and `collectionKey` through
  `mapRow`, which spreads every column (D16). `routes/media.ts` `/media/browse` passes
  `collection` through and returns 400 for any other value.
- **Generic writes**: every media write route that already refuses the MakeReady org keeps doing so;
  no generic route accepts `collection`.
- **Import command** `server/scripts/media-backgrounds-import.ts` + `package.json`
  `"media:backgrounds:import"`: D5 exactly. The d2m import's private `post()` and `arg()`
  (`scripts/media-makeready-import.ts:16-44`, whose module runs `main()` on import) move to
  `scripts/lib/makeready-api.ts`, used by both scripts. Reads files with `fs`, sends `imageData`
  base64, fails a file over 7 MB (the JSON body limit is 10 MB) and never resizes on the client (the
  server does, D6). The rate limiter sends `retryAfter` in the body, so the retry falls back to
  1s × attempt — fine for dozens of files at 120/min.
- **Fixtures** (D15, D21): `server/fixtures/images/backgrounds/` (six images + `index.ts` with title,
  alt text and tags) and the reset's MakeReady step (`fixtures/images.ts:324-337`) calls
  `importBackgrounds`; `server/fixtures/screens/media-home.ts` `full` scenario relies on them; the
  README notes they need R2 like every fixture image.

## iphone

- **`ImageChooserSource`**: add `case backgrounds` after `library`; titles become Photos · Media ·
  Backgrounds (D18); `allCases` drives the tabs, so a later source is one new case.
- **The header (D18)**: `MediaHomeContainer` replaces `PageHeader(style: .titleMenu, …)` with the new
  d2m tabs style, passing `ImageChooserSource.allCases`, the selected source and a select callback.
  🔴 That style is a `MakeReadyUI` change d2m makes: `request_project_change` (subject `PageHeader`,
  the D18 ruling as the intent), then `wait_project_change`; the owner approves its render before the
  container wires it. `titleMenu` stays for any other caller.
- **Which activities (D22)**: no per-kind wiring — text, Bible and cover already push
  `.chooseActivityBackground`; a pure `offersBackgroundImage(canvasContent:)` carries the rule and the
  test below pins it for all seven kinds.
- **The Media screen's collection presentation (D23)**: a second d2m `request_project_change` on
  screen `media-home` (top-anchored grid, no pills or date label, Source/Leaders/Time chips hidden,
  "No backgrounds yet"); owner-approved before the container wires it.
- **`MediaActions`**: `browseBackgrounds()` calls `GET /api/media/browse?collection=backgrounds&limit=200`
  and pages with `nextCursor` until `hasMore` is false; results land in AppState's own `backgrounds`
  EntityStore + ordered ids (D24) — the same `MediaLibraryItem` model (`MediaModels.swift:40`) with
  `var collection: String? = nil`, `var collectionKey: String? = nil` — refreshed each time the
  Backgrounds source opens, never persisted, cleared on sign-out. No `APIClient` call from a Page or
  Component.
- **`MediaHomeContainer`**: a `librarySource` state (`.all` | `.backgrounds`). On the Choose image
  page it follows the selected tab; in `.pick(CoverOwner)` it comes from the route's `source` (D24),
  with no tabs. With `.backgrounds`: the D23 collection presentation over the Backgrounds store in
  server order (`MediaHomeMapper` gains a path that keeps it), search and Tags filtering on the phone,
  tiles use the 400px `-md.jpeg` derived from `url` (`MediaHomeMapper.tileURLs`; `thumbnailUrl` is
  the 150px); a tap delivers the same pick as a library tap (`ActivityBackgroundPick` / the cover
  framing flow with `sourceMediaId`), resolving the id from `backgrounds` as well as `mediaLibrary`.
- **Cover menus** (`GroupDetailContainer`, `StudyProgramHomeContainer`): `CoverChoice` gains
  `backgrounds = "Backgrounds"`; `coverActions` and `noCoverActions` per D9 (the program screen
  reuses the group's, `StudyProgramHomeContainer.swift:58-59,337-340`); the new row opens
  `.chooseCoverFromLibrary(owner:, source: .backgrounds)` (D24).
- 🔴 Every `iphone/MakeReadyUI/` change here — the `PageHeader` tabs (C-040, with C-069 NavTabButton
  `hasAdd: false`) and the `media-home` collection presentation — is d2m's: `check_project_change`,
  then `request_project_change` and `wait_project_change`. No `MakeReadyUI` file is edited by hand.
- House rules: overlays through the typed Route system; no `.sheet`/`.fullScreenCover`; errors via
  `/ios-error-surface`.

## Testing

**server (vitest):** create with `collection`/`collectionKey` (201, full-size original ≤1320×2868 for a
3000px-tall input with `width`/`height` of the stored original, 400px/150px variants, 409 on a repeat
key including an inactive row and a row whose `collection` was nulled, 400 on the pairing rule, 403
for a non-super-admin); AI enrichment called only when no alt text and no tags; PATCH `collection:
null`, `isActive: true`, 400 setting `collection` on a keyless row; `importBackgrounds` create · skip ·
repair; a 400 for a wrong-kind cursor;
browse with `collection=backgrounds` (only MakeReady Backgrounds, ordered by key, inactive excluded,
`tags` and `q` applied, `sources` ignored, cursor paging, 400 for `collection=other`); browse without
`collection` unchanged and items carry `collection`/`collectionKey`; the import command's title and
key derivation and its skip-on-409 (unit test over a temp folder with the HTTP client stubbed);
`schema:validate`.

**iphone (XCTest):** `ImageChooserSource.allCases` titles = Photos · Media · Backgrounds and
`stored` falls back to Photos for an unknown value; the Backgrounds mode hides Source/Leader/Time and
keeps search + Tags; the mapper keeps server order; `coverActions` / `noCoverActions` rows per D9 (group
and program); a Backgrounds tap produces the same pick as a library tap; `offersBackgroundImage`
over all seven kinds — true for text, bible, cover, false for poll, write, youtube, video (D22); the
header passes every source as a tab with the stored one selected, and selecting a tab stores it
(D18); a cover pick from the Backgrounds row has no tabs and the title Backgrounds (D24);
`MediaHomeContainerTests.swift:220`'s `["Photos","Media library"]` becomes the three tabs.

**The cross-app walk:**
1. Owner: `cd server && MAKEREADY_API_KEY=… npm run media:backgrounds:import -- --dir "/Users/lukekeith/MakeReady/AI" --api http://localhost:3010` → all 50 added; run it again → all 50 skipped.
2. iPhone (Local, Fixtures identity): open a lesson → any page → Background → image → tabs across the top read Photos · Media · Backgrounds → tap Backgrounds → only the imported photos, in file-name order, sharp at full screen → tap Alpenglow → the page background is Alpenglow; leave and reopen → still set.
3. Repeat on a Bible page and the lesson cover → each offers the Backgrounds tab and shows the pick. A poll, write, YouTube or video page offers no background image (D22). Leave the Choose image page on Backgrounds, reopen it from another page → it opens on Backgrounds.
4. Search a word from a Background's title or tags, and pick a tag, in Backgrounds → the grid narrows. (On Local, images imported by step 1 have no AI tags — D21; the fixture Backgrounds carry committed tags.)
5. Group detail → tap the cover → menu shows Edit image · Change image · Choose from library · Backgrounds · View image → Backgrounds → pick → framing → save → the group cover shows the framed band. Program home: same.
6. Media tab (Media library) → the Backgrounds still appear under the MakeReady source.

**Human verification:** step 2's full-screen sharpness on a real phone, the tabs' look against the d2m render, and step 5's framing of a tall photo into a cover band.

## Out of scope

- The web client's pickers (D10) — a later feature once the web picker reaches MakeReady's library.
- An admin screen to upload, reorder or delete Backgrounds (the import and the existing super-admin PATCH/DELETE cover it).
- Using Backgrounds as cover designs' starter photos — a `/builder:revise` of cover-designs (D11).
- Collections other than `backgrounds`.
- Image backgrounds on poll, write, YouTube and video pages (D22) — none of them takes a background image on iPhone today.
- Re-running AI enrichment on an existing Background (tags and alt text are editable through the PATCH).
- Leaders or orgs adding their own Backgrounds.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F2 | The tabs header is a new `PageHeader` style d2m must build and the owner must approve before the iPhone phase can wire it (D18) | build-time risk — the plan's first iPhone task is the d2m request and its approval; nothing else in the iPhone phase waits on it except the header swap |
| F1 | The legacy read-block `BackgroundSourceMenu` / `MediaLibraryPicker` (iPhone and web) store a raw `imageUrl` and show only the org's photos | Left as is. Audit 2026-12-13 confirmed: on iPhone they are used only by `BlockStyleEditor` (legacy `EditReadActivityPage:586`, `EditExegesisActivityPage:306`) and `VideoActivityManager`; nothing under `UI2/` or `MakeReadyUI/` uses them. On the web `background-source-menu.vue` serves only the legacy `edit-exegesis`/`edit-read` panes |
| F3 | stale-spec: §Apps said the web player renders `background.image.mediaId`; the web client has no activity-document player (`ThemedBackground.vue:19-22` draws a URL string) | Fixed in place: client ⬜ row reworded, walk step 7 removed. The ⬜ claim holds |
| F4 | design-affecting: D17 named seven kinds; only text, Bible and cover take a background image on iPhone (`ActivitiesEditorScreen.swift:787-789`, colour-only editors for poll/write/youtube, video read-only) | D22; image backgrounds for the other four are out of scope |
| F5 | data-integrity: the composite unique of D14 let a removed Background (`collection: null`) be re-imported as a second row | D19 — `collectionKey` unique on its own |
| F6 | data-integrity: `createMakeReadyMedia` stores the request image's dimensions (`makeready-media.ts:54`), wrong once the server resizes | D25 |
| F7 | contract: a bad cursor silently restarts browse at page 1 (`media-library.ts:388`), so a pager dropping `collection=` loops | D20 — 400 on a wrong-kind cursor |
| F8 | design-affecting: the Media grid is date-anchored at the bottom with month pills and always-on chips, all d2m-owned (`MediaBrowser.swift:249,284,457`, `MediaHomeScreen.swift:362-392,445`) | D23 — a second d2m request on `media-home` |
| F9 | design-affecting: the cover route carries no source and the cover-pick header was unspecified | D24 |
| F10 | Pre-existing, not this feature: the generic `PATCH /api/media/:mediaId` (`routes/media.ts:938-962`) has no `refuseMakeReady`, so a super admin can edit MakeReady media through it; it picks fields explicitly, so it cannot set `collection` | Left as is (media-library's gap); recorded so nobody relies on it to unhide — D19's MakeReady PATCH is the way |
| F11 | The Backgrounds row and *Choose from library* both use glyph `image` (`Glyph.swift:124`) | Kept per D9; the d2m request may propose a distinct glyph — a nit, not a gate |
| F12 | d2m reports C-040 PageHeader's build blocked: "4 references changed after the contract"; the D18 request will re-spec C-040 first. C-069 has no contract file of its own (it lives in `C-019-top-nav.md` §2b) | build-time risk — the iPhone phase's first task (the d2m requests) expects a C-040 re-spec before the build; nothing else in the phase waits except the header and grid swaps |

## Plan

The plan, task by task: `docs/features/theme-backgrounds/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · Schema + the Background writer (create, patch)
- Phase 1 · Task 2 · Browse by collection with its own cursor
- Phase 2 · Task 3 · Fixture Backgrounds and `importBackgrounds`
- Phase 2 · Task 4 · `npm run media:backgrounds:import` — and the contract freeze
- Phase 3 · Task 5 · d2m — the tabs header and the Backgrounds presentation of `media-home`
- Phase 3 · Task 6 · AppState's Backgrounds store and `loadBackgrounds`
- Phase 3 · Task 7 · The pure rules — three sources, the collection order, which kinds take an image
- Phase 4 · Task 8 · The Choose image page — tabs, the Backgrounds grid, the pick
- Phase 4 · Task 9 · Backgrounds in the group and program cover menus

## Fixes

- [x] iphone: E3 — tapping a Background tile picks the tile it draws — expected tapping the middle of Midnight Rift on a Bible page's Backgrounds grid sets Midnight Rift, saw Copper Dunes (the tile below) set: each tile's hit area is the portrait image's 86×188 frame, not its 86×86 drawn square, so the next row's tile covers the lower half; likely `iphone/MakeReadyUI/MediaBrowser.swift` `tileFace` lacks `.contentShape(Rectangle())` on the cropped square — a d2m-built view, so `check_project_change` first (agent walk round 1) — fixed: `.contentShape(Rectangle())` on the tile face and its cropped image (MediaBrowser.swift); ios:build-check green; re-walk pending
