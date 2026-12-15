# fixtures-covers-and-themes — spec
> md · ticket: none

## Idea

**Why.** The dev fixtures still look like the product did before covers, themes and line art: almost no lesson has a cover, text and Bible pages are unstyled, and the example studies repeat the same three pages every day or hold nothing at all. The owner tests on this data every day, so it should look like what a leader makes now.

**What success looks like.** After `npm run fixtures:reset`, opening any study in the app shows lessons with real titles, each opening on a cover; the text and Bible pages inside are themed; and paging through Walking Through John, no two neighbouring lessons look the same.

**In your words.** "in the fixtures, every lesson needs to have a cover and every text and bible activity needs a theme" → D1, D2, D5 · "on studies like "Walking through John", more variety in the example studies." → D9, D10, D11

**The concept.** Every fixture layer already writes its lessons through one function, `writeVersions`. A new step there *dresses* each lesson version before it is stored: it adds a cover where the layer gave none and writes a theme into each text and Bible page that has none. The themes come from a fixtures-only copy of the iPhone's theme values, because a themed page stores the theme's resolved styles, not just its name. Separately, the two base studies and the eleven list-only studies get committed lesson content — titles, passages, and a rotation of lesson shapes — in place of "Day N" and the repeated three pages.

```mermaid
flowchart LR
  L[fixture layers<br/>base + 14 screens] --> W[writeVersions]
  C[study content table<br/>titles · passages · shapes] --> L
  W --> D[dress: + cover, + themes]
  T[fixtures/themes.ts<br/>text + Bible theme values] --> D
  K[lesson-cover-document.ts<br/>cover designs] --> D
  D --> DB[(lesson_versions<br/>content_activities)]
```

**How it fits today.** After a reset there are 284 lesson versions, 3 with a cover; 86 text pages, 3 themed; 11 Bible pages, none themed[^1]. The two base studies give every lesson the same text, video and write page under the title "Day N"[^2]; the eleven other list studies have "Day N" lessons with no pages[^3]. The server already builds cover documents for new lessons and for the cover backfill[^4]. The themes exist only in the iPhone app[^5]; a themed page stores the id plus the resolved fonts, sizes, colours, background and text position, and the app never re-resolves a stored theme when a page opens[^6].

**Approaches considered.** *Dress in `writeVersions`* (chosen): one place, every layer and every future layer covered, and the content hash is computed over what is actually stored. *Edit each of the 15 layers* — rejected: fifteen places to keep in step, and the next layer written forgets. *Run the cover backfill and a theme pass after the reset* — rejected: the backfill calls Claude for titles, and a reset must stay offline and repeatable.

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
| D1 | Where covers and themes are applied | In `writeVersions` (`server/fixtures/lesson-content.ts`), by one dressing step that runs before anything is derived from the activity list: positions, the content hash, media references and estimated seconds are all computed from the dressed list. Every layer and scenario is covered without changing. Rejected: editing each layer — fifteen places to keep in step. | recon 2026-12-14 (assumed at brainstorm) |
| D2 | Which lessons get a cover | Every lesson version `writeVersions` writes ends with exactly one `cover` activity at position 1, published or draft, base or customized, with or without other pages. A version whose layer already supplies a cover keeps that cover untouched. The only exception is D8's bare study. Rejected: covers only on lessons that have pages — an empty lesson made in the app also starts with a cover. | Luke 2026-12-14 |
| D3 | A fixture cover's identity | Its `activityKey` is derived from the lesson id, so every version of one lesson (published, draft, an enrollment's customized copy) carries the same cover key; its row id is derived from the version id. Both are deterministic and collide with no existing fixture id. Rejected: a key per version — a customized copy's cover would read as a different activity from its base. | (assumed at spec) 2026-12-14 |
| D4 | What a fixture cover holds | Built by `coverDocumentForDesign` (the function the cover backfill uses), so a fixture cover is the document the product writes. Title = the version's title. Design = an entry of `COVER_DESIGNS` chosen by D7's rotation on the lesson id. A design that needs a photo takes one of the six fixture Backgrounds, chosen by the same rotation; when no fixture picture exists at write time (images off under vitest, no R2 in the agent walk environment) the rotation runs over the designs that need no photo. Subtitle = the lesson's passage reference where D10 gives one, otherwise empty. Rejected: `newCoverDocument` for all — every cover would be the same plain design. | (assumed at spec) 2026-12-14 |
| D5 | Which pages get a theme | Every `text` page with canvas content and every `bible` page with flow content that reaches `writeVersions` with no `theme` key gets one. A page that already has a `theme` key (a known id or not) is left exactly as written. A `bible` page with canvas content (the one legacy page in `bible-reader`) is left unthemed: Bible themes apply to flow pages only. D8 lists the pages that opt out. | Luke 2026-12-14 |
| D6 | Where the theme values come from | A new `server/fixtures/themes.ts`, imported by fixtures only (never by `server/src/`), holds a copy of the 24 text themes and the 24 Bible themes (Blank slate excluded from both): id, font key, stored weight (600 and 800 stored as 700), ink, sizes per tier in 440-wide units, alignment per tier, zone, panel inset, background recipe; for Bible also padding, vertical alignment, citation font, size, colour and placement per tier. The dressing writes the same fields the app's `TextThemeDocument` / `BibleTheming.apply` write. A fixture test reads the two Swift catalogue files as text and fails when the set of theme ids differs from the table's; it is skipped when the `iphone/` folder is absent. Rejected: writing only `theme.id` — the app draws a themed page from its stored values and would show default styling under a theme name. | (assumed at spec) 2026-12-14 |
| D7 | How a theme or design is chosen | Deterministically: a stable hash of the page's `activityKey` (themes) or the lesson id (cover designs and their pictures) indexes the eligible list. No randomness and no dependence on call order, so a reset always produces the same data and adding a layer reshuffles nothing. A theme whose background needs a photo is eligible only when a fixture picture exists at write time; its picture is a fixture Background chosen by the same hash. | (assumed at spec) 2026-12-14 |
| D8 | What stays bare on purpose | A closed list, each an explicit opt-out flag on the seed with its reason beside it: (a) the text-themes walk pages 1, 2, 5 and 6 in `screens/activities-editor.ts` stay unthemed, and page 4 keeps its unknown theme id; (b) "Romans in 12 Days" (`screens/groups-enroll-program.ts`) keeps "Day N" titles, no covers and no pages, so `npm run data:lesson-covers` has lessons to act on locally. Nothing else opts out; the lesson-sort "Rest day" lesson and every sample layer's lessons get covers. A fixture test asserts the opt-outs are exactly this list. Rejected: no exceptions — the theme tests and the backfill trial would lose their subjects. | Luke 2026-12-14 |
| D9 | Which studies get varied content | All thirteen: the two base studies (Foundations of Faith, 21; Walking Through John, 30) and the eleven list studies except D8's Romans in 12 Days — ten get content, Romans stays bare. Rejected: the two base studies only — the Programs list would still open onto empty lessons. | Luke 2026-12-14 |
| D10 | What the varied content is | A committed table in the fixtures (no AI or network call at reset): per study, a title and, where the study follows a book, a passage reference for each lesson. Walking Through John's lesson *n* is on John chapter *n* for n ≤ 21 and on a named passage from John for 22–30. Titles are 2–6 words and never "Day N". Each lesson takes one of six shapes in rotation by lesson position, so neighbours differ: (1) text → Bible passage → write; (2) text → video → write; (3) Bible passage → poll → text; (4) text → YouTube → write; (5) Bible passage → text → poll → write; (6) text → write. Wording (instructions, prompts, poll questions and options) varies by lesson from the table. Only kinds with a builder in `fixtures/activity-documents.ts` are used. Rejected: generating content with Claude at reset — slow, unrepeatable, offline-hostile. | Luke 2026-12-14 (shapes and wording assumed at spec) |
| D11 | The base studies' existing pages | Each base lesson keeps its three existing activities' keys and kinds — `activityId(p, day, 1)` text, `videoActivityKey(p, day)` video at 20 minutes, `activityId(p, day, 3)` write — so every progress and analytics fixture row that names them still matches. Their titles and wording change; their order among the lesson's pages may change with the shape; pages a shape adds take new keys (`activityId(p, day, 4…)`). Every base lesson therefore keeps a video; shapes 1, 3, 5 and 6 add their pages around it. Rejected: replacing the three pages — the watched-video analytics fixtures key on them. | (assumed at spec) 2026-12-14 |
| D12 | Layout of a themed text page | Tier by character count as the app does (≤ 120 short, ≤ 350 medium, else long). A one-object page at short or medium tier is placed exactly: centre x = zone mid x, centre y = zone mid y, width = zone width − 2 × panel inset, anchor `center`. A long page (anchor `top`) and the four two-object pages need text heights; those are estimated (lines = ceil(characters × size × 0.5 ÷ width) per paragraph, height = lines × size × the tier's line height, 12-proof-unit gap between objects). Rejected: measuring with real font metrics on the server — a font pipeline for a position that may be a few points off on dev data. | (assumed at spec) 2026-12-14 |
| D13 | Fixture progress stays true | What the fixtures say about a member's progress must still be true of the dressed lessons: a lesson a fixture marks complete has a progress row for every page that counts toward completion, and no dashboard number a fixture test asserts changes for a reason other than the new pages. Where a count legitimately changes (a list that shows a lesson's page count), the test is updated to the new number. | (assumed at spec) 2026-12-14 |
| D14 | Every stored page is valid | Every document the dressing writes or changes passes `parseActivityDocument` for its kind; a fixture test runs it over every row after a `full` reset. | (assumed at spec) 2026-12-14 |

## Contract

No contract change. No endpoint, request or response shape is added or edited; the fixtures write documents in shapes `parseActivityDocument` already accepts.

## Schema & API changes

No schema change (established 2026-12-14).

## Server

Everything is under `server/fixtures/`.

- **`lesson-content.ts`** — `writeVersions` dresses each `VersionSeed` first (D1): adds the cover (D2–D4), themes the pages (D5–D7, D12), then derives positions, hash and media references from the result. `VersionSeed` and `ActivitySeed` gain the opt-out flags D8 names.
- **`themes.ts`** (new) — the theme table (D6) and the two pure functions that write a text theme and a Bible theme into a document.
- **Study content** (new module) — the titles, passages, shapes and wording of D10 for the twelve studies that get content.
- **`base.ts`** — the two base studies build their lessons from the study content (D9–D11). Fixture pictures must exist before lessons that use them are written: either `seedImages` moves ahead of the lessons, or the photo choices are resolved from ids that are stable before the upload. The plan picks one; D4 and D7's no-picture fallback holds either way.
- **`screens/home-dashboard.ts`, `screens/groups-enroll-program.ts`** — the ten list studies get lessons with content; Romans in 12 Days gets the bare flag (D8b).
- **`screens/activities-editor.ts`** — the five walk pages get the unthemed flag (D8a).
- **`README.md`** — a short section: every lesson gets a cover and every text and Bible page a theme automatically; how to opt a page or study out and that the opt-out list is tested; where the theme table lives and that it must follow the app's catalogue.

House rules that bind: layers read base entities and never create orgs, users or groups; dates come from `ctx.now`; nothing in `server/src/` imports from `fixtures/`.

## Testing

**server (vitest, fixture suites)**
- Pure tests of the dressing: a version with no cover gains one at position 1; a version with a cover is unchanged; a customized copy's cover shares its base's key (D3); a text page gains theme id, background, object styles and the D12 placement for a known theme (Paper: size 35.8, centre y 493.7, width 377.3 — the values the existing themed fixture page already stores); a Bible flow page gains its theme's block styles; a page with a `theme` key is byte-identical after dressing; the same input always gives the same output (D7).
- With pictures unavailable, no dressed document references a media id (D4, D7).
- After a `full` reset on the test database: every lesson version has exactly one cover except Romans in 12 Days' (D2, D8); every text canvas page and Bible flow page has a `theme` key except the five walk pages (D5, D8); the opt-outs are exactly D8's list; every document parses (D14); no lesson outside Romans in 12 Days is titled "Day N" in the thirteen studies (D10); the base video keys still exist at 20 minutes (D11).
- The theme-id drift test (D6).
- Every existing fixture `.db.test.ts` passes, updated only where a position or count legitimately moved (D13).

**The one walk** — the owner, on the phone against Local after `npm run fixtures:reset`:
1. Programs → every study card opens; Walking Through John shows 30 lessons with real titles.
2. Open three neighbouring lessons: each starts on a cover, the covers differ, the pages inside differ in kind and order.
3. A text page and a Bible page are themed and read correctly (no default white-on-teal page).
4. Romans in 12 Days still shows "Day N" lessons with no cover; `npm run data:lesson-covers` lists it in its dry run.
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
