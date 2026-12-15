# fixtures-covers-and-themes — spec
> md · ticket: none

## Idea

**Why.** The dev fixtures still look like the product did before covers, themes and line art: almost no lesson has a cover, text and Bible pages are unstyled, and the example studies repeat the same three pages every day or hold nothing at all. The owner tests on this data every day, so it should look like what a leader makes now.

**What success looks like.** After `npm run fixtures:reset`, opening any study in the app shows lessons with real titles, each opening on a cover; the text and Bible pages inside are themed; and paging through Walking Through John, no two neighbouring lessons look the same.

**In your words.** "in the fixtures, every lesson needs to have a cover and every text and bible activity needs a theme" → D1, D2, D5 · "on studies like "Walking through John", more variety in the example studies." → D9, D10, D11

**The concept.** Every fixture layer already writes its lessons through one function, `writeVersions`. A new step there *dresses* each lesson version before it is stored: it adds a cover where the layer gave none and writes a theme into each text and Bible page that has none. The themes come from a fixtures-only copy of the iPhone's theme values, because a themed page stores the theme's resolved styles, not just its name. Separately, the two base studies and the eleven list-only studies get committed lesson content — titles, passages, and a rotation of lesson shapes — in place of "Day N" and the repeated three pages.

```mermaid
flowchart LR
  L[fixture layers<br/>base + 15 screens] --> W[writeVersions]
  C[study content table<br/>titles · passages · shapes] --> L
  W --> D[dress: + cover, + themes]
  T[fixtures/themes.ts<br/>text + Bible theme values] --> D
  K[lesson-cover-document.ts<br/>cover designs] --> D
  D --> DB[(lesson_versions<br/>content_activities)]
```

**How it fits today.** After a reset there are 284 lesson versions, 3 with a cover; 86 text pages, 3 themed; 11 Bible pages, none themed[^1]. The two base studies give every lesson the same text, video and write page under the title "Day N"[^2]; the eleven other list studies have "Day N" lessons with no pages[^3]. The server already builds cover documents for new lessons and for the cover backfill[^4]. The themes exist only in the iPhone app[^5]; a themed page stores the id plus the resolved fonts, sizes, colours, background and text position, and the app never re-resolves a stored theme when a page opens[^6].

**Approaches considered.** *Dress in `writeVersions`* (chosen): one place, every layer and every future layer covered, and the content hash is computed over what is actually stored. *Edit each of the 16 layers* — rejected: sixteen places to keep in step, and the next layer written forgets. *Run the cover backfill and a theme pass after the reset* — rejected: the backfill calls Claude for titles, and a reset must stay offline and repeatable.

[^1]: counted on the dev database after `fixtures:reset`, 2026-12-14.
[^2]: `server/fixtures/base.ts:270`.
[^3]: `server/fixtures/screens/home-dashboard.ts:67`, `server/fixtures/screens/groups-enroll-program.ts:27`.
[^4]: `server/src/services/lesson-cover-document.ts:26`.
[^5]: `iphone/MakeReadyUI/TextTheme.swift:201`, `iphone/MakeReady/UI2/Containers/Bible/BibleThemeCatalog.swift:56`.
[^6]: `iphone/MakeReady/UI2/Containers/Programs/TextThemeEngine.swift:86`.

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | The fixtures only: the dressing step in `writeVersions`, a fixtures-only theme table, committed study content, fixture tests, the fixtures README. Nothing under `server/src/` changes behaviour. | §Server |
| client | ⬜ | The web app reads the same API; fixtures change what the dev data holds, not any shape it reads. | — |
| iphone | ⬜ | No app code changes. The fixture theme table is a copy of values the app already ships; the app reads the dressed pages as it reads any themed page. | — |

**Sequencing:** server only — one phase.

**Backward compatibility:** none needed. Fixtures run against local, test and staging-fixture data only (the fixtures guard refuses production); a released iPhone build sees ordinary covers and themed pages, shapes it has drawn since those features shipped.

**Blast radius:** everything that reads fixture lessons — the fixture `.db.test.ts` suites, the agent walk environment (seeded by a fixtures reset), and the owner's phone on Local.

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
| D1 | Where covers and themes are applied | In `writeVersions` (`server/fixtures/lesson-content.ts`), by one dressing step that runs before anything is derived from the activity list: positions and the content hash are computed from the dressed list, and media usages (built afterwards from the stored rows by `seedActivityUsages`) see it too. A version's `estimatedSeconds` stays what its seed says and is never recomputed; a cover the dressing adds carries `estimatedSeconds: 3`, as the product's does. The dressing is pure: it reads the seed and the run context and makes no database call (D15). Every layer and scenario is covered without changing. Rejected: editing each layer — sixteen places to keep in step. | recon 2026-12-14 (assumed at brainstorm) |
| D2 | Which lessons get a cover | Every lesson version `writeVersions` writes ends up with exactly one `cover` activity, first in the list (position 1 in `writeVersions`' 1..n numbering), published or draft, base or customized, with or without other pages. A version whose layer already supplies a cover keeps that cover untouched. The only exception is D8's bare study. Rejected: covers only on lessons that have pages — an empty lesson made in the app also starts with a cover. | Luke 2026-12-14 |
| D3 | A fixture cover's identity | Its `activityKey` is derived from the lesson id, so every version of one lesson (published, draft, an enrollment's customized copy) carries the same cover key; its row id is derived from the version id. Pinned: key = `fixture-cover-<n>` where n is the lesson's fixture number; row id = `fixtureId('contentActivity', 2^47 + v)` where v is the version's fixture number (existing activity numbers stay far below 2^47). Because the key, the design, the picture and every theme are functions of the lesson id or the page's `activityKey` and never of the version id, a fixture draft and its published copy store the same content and hash the same. Both are deterministic and collide with no existing fixture id. Rejected: a key per version — a customized copy's cover would read as a different activity from its base. | (assumed at spec) 2026-12-14 |
| D4 | What a fixture cover holds | Built by `coverDocumentForDesign` (the function the cover backfill uses), so a fixture cover is the document the product writes. Title = the version's title. Design = an entry of `COVER_DESIGNS` chosen by D7's rotation on the lesson id. A design that needs a photo takes one of the six fixture Backgrounds, chosen by the same rotation; when no fixture picture exists at write time (images off under vitest, and in the agent walk environment, whose reset passes no R2 settings to the fixtures) the rotation runs over the designs that need no photo. Subtitle = the lesson's passage reference where D10 gives one, otherwise empty; `coverDocumentForDesign` takes no subtitle, so it is set on the returned document's `content.subtitle.text` (160 characters at most). Rejected: `newCoverDocument` for all — every cover would be the same plain design. | (assumed at spec) 2026-12-14 |
| D5 | Which pages get a theme | Every `text` page with canvas content and every `bible` page with flow content that reaches `writeVersions` with no `theme` key gets one. A page that already has a `theme` key (a known id or not) is left exactly as written. A `bible` page with canvas content (the one legacy page in `bible-reader`) is left unthemed: Bible themes apply to flow pages only. A page with no `theme` key whose background is an image keeps that image: it takes the theme's id, text styles and placement, and its `background` is left as written (D17). D8 lists the pages that opt out. | Luke 2026-12-14 |
| D6 | Where the theme values come from | A new `server/fixtures/themes.ts`, imported by fixtures only (never by `server/src/`), holds a copy of the 24 text themes and the 24 Bible themes (Blank slate excluded from both): id, font key, stored weight (600 and 800 stored as 700), ink, sizes per tier in 440-wide units, alignment per tier, zone, panel inset, background recipe; for Bible also padding, vertical alignment, citation font, size, colour and placement per tier. The dressing writes the same fields the app's `TextThemeDocument` / `BibleTheming.apply` write. A fixture test reads the two Swift catalogue files as text and fails when the set of theme ids differs from the table's; it is skipped when the `iphone/` folder is absent. Rejected: writing only `theme.id` — the app draws a themed page from its stored values and would show default styling under a theme name. | (assumed at spec) 2026-12-14 |
| D7 | How a theme or design is chosen | Deterministically: a stable hash of the page's `activityKey` (themes) or the lesson id (cover designs and their pictures) indexes the eligible list. No randomness and no dependence on call order, so a reset always produces the same data and adding a layer reshuffles nothing. A theme whose background needs a photo is eligible only when a fixture picture exists at write time; its picture is a fixture Background chosen by the same hash. | (assumed at spec) 2026-12-14 |
| D8 | What stays bare on purpose | A closed list, each an explicit opt-out flag on the seed with its reason beside it: (a) the text-themes walk pages 1, 2, 5 and 6 in `screens/activities-editor.ts` stay unthemed, and page 4 keeps its unknown theme id; (b) "Romans in 12 Days" (`screens/groups-enroll-program.ts`) keeps "Day N" titles, no covers and no pages, so `npm run data:lesson-covers` has lessons to act on locally; (c) `fixture-bible-1` in `screens/bible-reader.ts` stays unthemed — it is the fixture for the defaults a new Bible page gets, and `bible-screens.db.test.ts` pins them (added by the audit, auto (recommended) 2026-12-14). Nothing else opts out; the lesson-sort "Rest day" lesson and every sample layer's lessons get covers. A fixture test asserts the opt-outs are exactly this list. Rejected: no exceptions — the theme tests and the backfill trial would lose their subjects. | Luke 2026-12-14 |
| D9 | Which studies get varied content | All thirteen: the two base studies (Foundations of Faith, 21; Walking Through John, 30) and the eleven list studies except D8's Romans in 12 Days — ten get content, Romans stays bare. Rejected: the two base studies only — the Programs list would still open onto empty lessons. | Luke 2026-12-14 |
| D10 | What the varied content is | A committed table in the fixtures (no AI or network call at reset): per study, a title and, where the study follows a book, a passage reference for each lesson. Walking Through John's lesson *n* is on John chapter *n* for n ≤ 21 and on a named passage from John for 22–30. Titles are 2–6 words and never "Day N". Each lesson takes one of six shapes in rotation by lesson position, so neighbours differ: (1) text → Bible passage → write; (2) text → video → write; (3) Bible passage → poll → text; (4) text → YouTube → write; (5) Bible passage → text → poll → write; (6) text → write. Wording (instructions, prompts, poll questions and options) varies by lesson from the table. Only kinds with a builder in `fixtures/activity-documents.ts` are used. A Bible page's verse text is committed in the table in the KJV (`ENGKJV`, as the existing fixtures do), an excerpt of 1–5 consecutive verses from the lesson's passage with `startNumber` equal to `verseStart`; the cover subtitle may still name the whole chapter. No title contains the word "Grace", which the search-home layer reserves for its own results. A customized copy of a base lesson (`screens/groups-detail.ts`, `screens/enrollment-home.ts`) takes its base lesson's title from the table in place of "Day N". Rejected: generating content with Claude at reset — slow, unrepeatable, offline-hostile. | Luke 2026-12-14 (shapes and wording assumed at spec) |
| D11 | The base studies' existing pages | Each base lesson keeps its three existing activities' keys and kinds — `activityId(p, day, 1)` text, `videoActivityKey(p, day)` video at 20 minutes, `activityId(p, day, 3)` write — so every progress and analytics fixture row that names them still matches. Their titles and wording change; their order among the lesson's pages may change with the shape; pages a shape adds take new keys (`activityId(p, day, 4…)`). A base lesson's pages are the shape's pages plus whichever of the three kept pages the shape lacks, and never a second `video`: the kept text is the shape's first text page, the kept write is the shape's write page, the kept video is shape 2's video page; where the shape has no place for a kept page, the kept video goes directly after the lesson's first page and the kept write goes last. So every base lesson has exactly one text-keyed, one video and one write page from the old set — a shape-4 base lesson holds both a YouTube page and the kept video. The ten list studies use the shapes as written. Rejected: replacing the three pages — the watched-video analytics fixtures key on them. | (assumed at spec) 2026-12-14 |
| D12 | Layout of a themed text page | Tier by character count as the app does (≤ 120 short, ≤ 350 medium, else long). A one-object page at short or medium tier is placed exactly: centre x = zone mid x, centre y = zone mid y, width = zone width − 2 × panel inset, anchor `center`. A long page (anchor `top`) and the four two-object pages need text heights; those are estimated (lines = ceil(characters × size × 0.5 ÷ width) per paragraph, height = lines × size × the tier's line height, 12-proof-unit gap between objects). Rejected: measuring with real font metrics on the server — a font pipeline for a position that may be a few points off on dev data. | (assumed at spec) 2026-12-14 |
| D13 | Fixture progress stays true | No progress, completion or analytics fixture row is added, removed or changed. Lesson completion in the product comes from the lesson's own completion time or its completed activities, never from the page count, and covers are excluded from activity counts — so existing completion and percentage numbers hold as they are; pages a shape adds simply read as not done. A fixture test changes only where it pins something the dressing legitimately moves: an activity count, a kind list, a position, an id list, a thumbnail or background check. Rejected: adding progress rows for the new pages — it would move the analytics numbers the dashboard tests assert. | (assumed at spec) 2026-12-14 |
| D14 | Every stored page is valid | Every document the dressing writes or changes passes `parseActivityDocument` for its kind; a fixture test runs it over every row after a `full` reset. | (assumed at spec) 2026-12-14 |
| D15 | Where fixture pictures come from at dressing time | The six fixture Backgrounds are imported before any lesson is written (in `seedBase`, ahead of the programs), looked up once per run by their collection keys, and carried on the run context; the dressing reads that list and never queries the database. The list is empty whenever the images switch is off (`FIXTURE_IMAGES` off, vitest, or no R2 settings), so a fresh database and a reused one produce the same lessons. Rejected: a lookup inside `writeVersions` — the pure fixture tests run on fake clients with no media model, and a fresh database would get different covers from a reused one. | auto (recommended) 2026-12-14 |
| D16 | What a themed Bible page stores | A port of the app's `BibleTheming.apply`, all of it: the tier is by verse count (1 short, 2–5 medium, 6–8 long, 9 or more passage); per tier it writes block font, weight, size, colour, alignment, `lineHeight` and `verseNumbers`, the page padding and vertical alignment; citation blocks are moved before or after their scripture block per the theme's placement and get weight 700, size 13 and the theme's ink or accent colour; a gradient background is stored in the converted form the app stores, and tints as hex. D12's character tiers and placement are for text pages only. Rejected: block styles only — the app draws from stored values, so a half-written theme shows as a broken one. | auto (recommended) 2026-12-14 |
| D17 | A text or Bible page that already has an image background | It keeps its image (D5). Binds the sample prayer page (`activity-samples.ts`) and the customized text pages in `screens/groups-detail.ts` and `screens/enrollment-home.ts`, plus any later page seeded with an image. The stored form is the one the app leaves when a leader changes the background of a themed page. Rejected: letting the theme replace the image — those pages exist to show a photo page, and their media usages and thumbnails would vanish. | auto (recommended) 2026-12-14 |

## Contract

No contract change. No endpoint, request or response shape is added or edited; the fixtures write documents in shapes `parseActivityDocument` already accepts.

## Schema & API changes

No schema change (established 2026-12-14).

## Server

Everything is under `server/fixtures/`.

- **`lesson-content.ts`** — `writeVersions` dresses each `VersionSeed` first (D1): adds the cover (D2–D4), themes the pages (D5–D7, D12), then derives positions, hash and media references from the result. `VersionSeed` and `ActivitySeed` gain the opt-out flags D8 names.
- **`themes.ts`** (new) — the theme table (D6) and the two pure functions that write a text theme and a Bible theme into a document.
- **Study content** (new module) — the titles, passages, shapes and wording of D10 for the twelve studies that get content, with the committed Bible verse text.
- **`base.ts`** — the two base studies build their lessons from the study content (D9–D11). The Background import moves ahead of the lessons and its result rides on the run context (D15); the fixture Backgrounds have no id that is stable before they are imported.
- **`screens/home-dashboard.ts`, `screens/groups-enroll-program.ts`** — the ten list studies get lessons with content; Romans in 12 Days gets the bare flag (D8b).
- **`screens/activities-editor.ts`** — the four unthemed walk pages (1, 2, 5, 6) get the unthemed flag (D8a); page 4 needs none, its `theme` key already exempts it.
- **`screens/bible-reader.ts`** — `fixture-bible-1` gets the unthemed flag (D8c).
- **`screens/groups-detail.ts`, `screens/enrollment-home.ts`** — customized copies take the base lesson's title (D10).
- **`README.md`** — a short section: every lesson gets a cover and every text and Bible page a theme automatically; how to opt a page or study out and that the opt-out list is tested; where the theme table lives and that it must follow the app's catalogue.

House rules that bind: layers read base entities and never create orgs, users or groups; dates come from `ctx.now`; nothing in `server/src/` imports from `fixtures/`.

## Testing

**server (vitest, fixture suites)**
- Pure tests of the dressing: a version with no cover gains one at position 1; a version with a cover is unchanged; a customized copy's cover shares its base's key (D3); a text page gains theme id, background, object styles and the D12 placement for a known theme (Paper: size 35.8, centre y 493.7, width 377.3 — the values the existing themed fixture page already stores); a Bible flow page gains its theme's block styles, line height, verse-number setting and citation order for a known theme at each of two tiers (D16); a page with an image background keeps it (D17); a draft and its published copy hash the same (D3); a page with a `theme` key is byte-identical after dressing; the same input always gives the same output (D7).
- With pictures unavailable, no dressed document references a media id (D4, D7).
- After a `full` reset on the test database: every lesson version has exactly one cover except Romans in 12 Days' (D2, D8); every text canvas page and Bible flow page has a `theme` key except the four unthemed walk pages and `fixture-bible-1` (D5, D8); the opt-outs are exactly D8's list; every document parses (D14); no lesson version of the thirteen studies, customized copies included, is titled "Day N" outside Romans in 12 Days (D10); the base video keys still exist at 20 minutes (D11).
- The theme-id drift test (D6).
- Every existing fixture `.db.test.ts` passes, updated only where D13 allows. Known to move: `base.db.test.ts` (activity total), `activity-sort.test.ts`, `lesson-sort.test.ts` and `activity-new.test.ts` (kinds, positions, id lists, per-lesson counts — their fake clients stay as they are, D15), `groups-browse.db.test.ts` (thumbnails), `enrollments-home.db.test.ts`, `activities-screens.db.test.ts`, `bible-screens.db.test.ts`.

**The one walk** — the owner, on the phone against Local after `npm run fixtures:reset`:
1. Programs → every study card opens; Walking Through John shows 30 lessons with real titles.
2. Open three neighbouring lessons: each starts on a cover, the covers differ, the pages inside differ in kind and order.
3. A text page and a Bible page are themed and read correctly (no default white-on-teal page).
4. Romans in 12 Days still shows "Day N" lessons with no cover; `npm run data:lesson-covers` lists it in its dry run (the dry run also lists the other layers' lessons still titled "Day N"; it is the default mode and writes nothing).
5. Home and a group's progress numbers look sane (no study at 0 % that was mid-way before).

## Out of scope

- Any change to the app, the API or production data — this is dev and test data only.
- New themes or cover designs; the table copies what ships.
- Line art placed on fixture pages beyond what a cover design brings by itself.
- Theming poll, write, video or YouTube pages (they take no theme).
- Capture fixtures under `capture/` and the iPhone's own JSON fixtures.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Sixteen layers write lessons, not fifteen (base + 15 screen files); all go through `writeVersions`, directly or via `publishProgramVersion` / `customizeLessons` (`server/fixtures/lesson-content.ts:41,71`). No other fixture code writes lesson versions or activities. | Spec corrected. The single choke point D1 relies on is confirmed. |
| F2 | `writeVersions` derives only positions and the hash; seconds come from the seed and media usages are built later from the stored rows (`lesson-content.ts:50-64,146`). `activity-new.test.ts:45` pins version seconds. | D1 corrected; cover seconds pinned at 3 (`program-lessons.service.ts:25`). |
| F3 | The product stores its cover at position 0; fixtures number 1..n and the three existing fixture covers sit at 1. | D2 reworded; fixtures keep their own numbering. |
| F4 | The fixture Backgrounds have random ids, are imported at the end of `seedBase` after the lessons (`base.ts:364`, `images.ts:341`), and survive a wipe — a fresh and a reused database would have dressed differently. | D15. |
| F5 | The app's Bible theming is tiered by verse count and does more than restyle blocks (`iphone/MakeReady/UI2/Containers/Bible/BibleTier.swift:14-31`, `BibleTheming.swift:22-200`). | D16. build-time risk: the port's fidelity — settled by the themes task's pure tests, which pin one solid and one gradient Bible theme against values read from the Swift source. |
| F6 | Both theme writers in the app replace the page background, which would drop the image from three seeded photo pages (`activity-samples.ts:96`, `groups-detail.ts:177`, `enrollment-home.ts:71`). | D17. build-time risk: the exact stored form of a themed page with a changed background (`TextThemeDocument.swift`, `themeOverrides`) — settled by the dressing task, which reads it before writing. |
| F7 | D8(a) is four flagged pages, not five: pages 1, 2, 5, 6 are unthemed, 3 is Paper, 4 carries `harvest-moon` (`screens/activities-editor.ts:130-142`). | §Server and §Testing corrected. |
| F8 | `fixture-bible-1` is the deliberate "new Bible page defaults" subject (`screens/bible-reader.ts:31-50`, `bible-screens.db.test.ts:26-27`). | D8(c). |
| F9 | Customized copies of base lessons are titled "Day N" (`groups-detail.ts:170`, `enrollment-home.ts:66`). | D10: they take the base title. |
| F10 | `bibleDocument` takes caller-supplied verse text; nothing looks a passage up (`activity-documents.ts:142-148`). | D10: committed KJV excerpts. |
| F11 | D10's shapes and D11's kept pages disagreed (shapes 3, 5, 6 have no video; 3 has no write). `home-dashboard.ts:369-372` maps a lesson to its video key, so a lesson must hold exactly one `video`. | D11 states the merge rule. |
| F12 | Lesson completion never depends on page count and covers are excluded from activity counts (`enrollment-analytics.service.ts:87-98`, `study-enrollment-view.ts:34-50,131`). | D13 rewritten: no progress rows change. |
| F13 | Publishing deletes a draft whose hash equals the published version's (`program-publish.service.ts:178-182`). | D3: nothing the dressing writes depends on the version id. |
| F14 | A photo theme in the app stores a stock-photo id; the fixtures substitute a fixture Background (D7). | Accepted deviation: dev data only, same stored shape. |
| F15 | Nothing enforces "`server/src/` never imports `fixtures/`" but a comment (`fixture-access.ts:5`). | No change here; `themes.ts` is imported by fixtures only, and the typecheck of `src` alone would catch the reverse import. |
| F16 | The "284 / 3 / 86 / 11" counts in §Idea were not re-counted (no database in the audit). The three covers are the activities-editor cover lessons. | build-time risk: the reset test task asserts the after-state, which does not depend on these. |
| F17 | Client and iPhone "not affected" re-derived: no test or seed in either reads a live fixture database or depends on "Day N" or coverless lessons; `parseActivityDocument` passes unknown keys through and already accepts `theme` on text and Bible pages and covers (`activity-document.ts:443-464`). The fixtures guard allows development or test on a local host, or the named staging endpoint (`server/fixtures/guard.ts`). | Both ⬜ rows stand. |

## Plan

The plan, task by task: `docs/features/fixtures-covers-and-themes/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · The fixture theme table and the two theme writers
- Phase 1 · Task 2 · Fixture Backgrounds on the run context, ahead of the lessons
- Phase 1 · Task 3 · Dress every version in `writeVersions`, with the closed opt-out list
- Phase 2 · Task 4 · The study content module, with the two base studies' lessons
- Phase 2 · Task 5 · The base studies and their customized copies use the content
- Phase 2 · Task 6 · The ten list studies get their lessons
