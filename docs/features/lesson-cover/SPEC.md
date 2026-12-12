# lesson-cover — spec
> md · no ticket

## Idea

**Why.** A lesson opens straight on its first activity. Leaders want a title page — the lesson's name, a subtitle
and a background — that always opens the lesson and looks the same from lesson to lesson, so a program reads like a
designed series rather than a stack of pages.

**What success looks like.** On Edit lesson a leader switches on **Cover sheet**, taps one of four themes and saves.
The lesson's first page is now a cover: the small Day line, the lesson title and a subtitle over a colour, gradient
or photo. In the editor the leader changes the subtitle, the small line, fonts, colours and background, and can swap
the theme; nothing on a cover can be dragged. Sort activities never shows it and nothing can be placed before it.
Members see it first when they play the lesson. Turning the toggle off removes it.

**In your words.**
- "a toggle with "Cover sheet" as the label on the left with a description that explains turning this on will automatically include a cover sheet at the beginning of the lesson" → D1
- "The cover sheet cannot be sorted and will always be first" → D3
- "a special kind of cover sheet activity that is always at the front" → D2
- "title, subtitle, and background style that could be color, gradient, image (with or without an overlay)" → D4
- "The cover sheet themes are just some layout options that tweak the placement, font size, and font weight" → D5, D6
- "we want cover sheets to be consistent in the way they look" → D6
- "Defaults to the Day, but the leader can edit this, along with the subtitle. They just can't control the styling or placement of it." → D7

**The concept.** A new activity kind, `cover`, whose content stores the theme and the texts — not positions. The
page lays a cover out from its theme, the way a flow Bible page is laid out from its blocks. The title is not stored
on the cover at all: it is the lesson version's title, so it can never disagree with the lesson list.

```mermaid
flowchart LR
  EL[Edit lesson: title + Cover sheet toggle + theme] -- Save --> S[(server)]
  S -- "cover activity, position 1" --> LV[lesson version activities]
  LV --> P[player: page 1] & R[rail / sort cards: first screenshot] & E[editor: cover tools]
```

**How it fits today.** Edit lesson is lesson-polish's one-field page (`LessonTitleEditContainer` over d2m's
`EditTextSingleFieldScreen`)[^1]. Every activity document already carries the background this needs: `color`, a blob
`gradient`, an `image` with a focal point and a `wash` overlay[^2]. Activities belong to a lesson version and carry
`position`; Sort activities reorders them through `PATCH /api/lesson-versions/:id/activities/order`[^3]. A released
build shows an unknown kind as a fallback page, "<title> — Update the app to see this."[^4] C-164 ToggleField is a
built labelled switch row with helper text[^5]. Figma 4938:45185 "Cover themes" holds the four theme thumbnails.

**Approaches considered.** Chosen: a structured cover laid out by its theme (consistency, safe theme switching).
Rejected: a free canvas seeded by the theme — leaders' covers drift apart and a theme switch would overwrite their
placement; a text page with a cover marker — released builds could drag and save it.

[^1]: iphone/MakeReady/UI2/Containers/Programs/LessonTitleEditContainer.swift
[^2]: server/src/services/activity-document.ts:324
[^3]: server/src/routes/lesson-versions.ts:35
[^4]: iphone/MakeReady/State/Models/ActivityDocument.swift:432
[^5]: iphone/MakeReadyUI/ToggleField.swift

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `cover` kind and its validation; at most one cover per lesson version, always first (position 0), kept first by create and reorder; templates and program import refuse it, export omits it; search text, reading time and the hash read it | §server |
| client | ⬜ | The web renders no activity documents (its member player uses the old step model); nothing changes there | — |
| iphone | ✅ | Edit lesson gains the toggle and theme picker (d2m); a cover page view (d2m) drawn in the player, editor, rail and sort cards; editor cover tools; Sort activities leaves the cover out; the new-activity strip and duplicate never place anything before the cover | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone (d2m handover for the
views, then wiring) against the frozen contract → the cross-app walk.

**Backward compatibility:** additive for the server. Released iPhone builds (2.2.0 and older) don't know `cover`:
they show the cover as "<lesson title> — Update the app to see this." on page one, the rest of the lesson works, and
they never offer to edit it (D12; `ActivityEntry.isOpenable` already refuses an unknown kind). Their Sort activities
lists the cover as an ordinary row: an order that moves it off the top is refused (400 `COVER_NOT_FIRST`) and the old
build shows its generic reorder error; a new activity they insert before it is created at the end and the follow-up
reorder is refused the same way; duplicating it is refused (409 `COVER_EXISTS`). Nothing is lost in any of these
(D19). The web is unaffected.

**Blast radius:** activity documents are read by `documentText` (share text, AI prompts), `estimateDocumentSeconds`,
`hashLessonContent` (publish, group copies), lesson search SQL, program export/import and its preview counts,
lesson-template activities (`routes/templates.ts` validates kinds with `ACTIVITY_KINDS`), and `copyLessonActivities`.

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
| D1 | Entry | Edit lesson shows, under the title field, a C-164 ToggleField titled "Cover sheet" with the helper text "Adds a cover sheet at the start of this lesson. It always comes first." While the toggle is on, the four themes (D5) show beneath it with the current one outlined. Rejected: a separate Cover page reached from the ▾ menu — a second place to look for one lesson setting. | owner 2026-12-11 |
| D2 | Model | A cover is a content activity of the new kind `cover` (§Contract), stored like every other activity on the lesson version. Rejected: a lesson-level field — players, rails and the editor already walk activities, so a field would need its own path through each. | owner 2026-12-11 |
| D3 | Always first | A lesson version holds at most one `cover` activity, and it is first (stored `position` 0 — positions are 0-based). The server enforces it on create (a cover is inserted at 0 and the rest shift up; every other kind is appended, as today, so it lands after the cover) and on reorder (an order that does not start with the cover is refused). Audit 2026-12-11: the create body is `.strict()` and carries no position, so there is no "position given" to ignore. Sort activities shows only the non-cover activities. Rejected: a client-only rule — group copies and other clients could break it. | owner 2026-12-11 |
| D4 | Background | A cover's background is the ordinary envelope `background`: colour, blob gradient, image with focal point, and wash overlay, edited with the existing Background tool. Rejected: a cover-only background model — it would duplicate the tool. | owner 2026-12-11 |
| D5 | Themes | Four themes, ids and layouts from Figma 4938:45185, left to right: `middle` (left-aligned, vertically centred, small line above the title) · `top` (title and subtitle top-left, small line bottom-left) · `center` (title and subtitle centred, small line bottom-centre) · `bottom` (small line top-left, title and subtitle bottom-left). The theme alone sets each text's position, alignment, size and weight; d2m's cover page contract holds the values. Rejected: per-leader layout — breaks consistency. | owner 2026-12-11 |
| D6 | What the editor changes | On a cover the editor edits: the three texts (title, subtitle, small line), each text's font face and colour, the background (D4), and the theme (D9). It offers no drag, resize, rotate, size, weight, effect, animation or add-object tool on a cover. Rejected: size/weight tweaks; a free canvas — both let covers drift. | owner 2026-12-11 |
| D7 | Small line | `content.eyebrow.text` null means automatic: the page shows "DAY n" from the lesson's position, so it follows re-sorts. A leader can type their own text; it is then stored and shown as typed. Clearing it back to empty stores null (automatic again) (assumed at spec 2026-12-11). Style and placement come from the theme. Rejected: the program name — it repeats on every lesson and says nothing about this one; typed text with no default — leaders would type "Day 3" and it goes stale on re-sort. | owner 2026-12-11 |
| D8 | Title | A cover stores no title. It shows the lesson version's title; editing the title on the cover saves the lesson title (`PATCH /api/programs/:id/lessons/:lessonId`), and renaming on Edit lesson changes the cover. A title that is blank or equals "Day n" (lesson-polish D9) shows the placeholder "Title" in the editor and in leader screenshots, and no title line in the player. The subtitle starts empty with the placeholder "Subtitle", hidden in the player while empty. Rejected: copying the title once — the two drift apart. | owner 2026-12-11 |
| D9 | Changing theme later | The theme can be changed in two places: the picker on Edit lesson while the toggle is on (saved with Save, D11), and a Theme tool in the editor when a cover is open (saved like any editor change). Switching re-lays the cover out; texts, fonts, colours and background are kept. Rejected: one place only — leaders notice a wrong layout in the editor but chose it on Edit lesson, so either alone sends them hunting. | owner 2026-12-11 |
| D10 | Turning it off | Turning the toggle off and saving deletes the cover activity. When its subtitle, small line or background differ from a new cover's defaults (D13), switching the toggle off first asks "Remove the cover sheet? Its subtitle and background will be lost." (Remove / Keep). Deleting the cover page from the editor's page menu asks the same and deletes it at once. Turning the toggle on again creates a fresh cover. Rejected: hiding it — every player, rail and publish path would have to skip hidden pages; deleting without a confirm. | owner 2026-12-11 |
| D11 | Saving Edit lesson | The title, the toggle and the theme are saved together by Save; Back discards all three. Save is enabled when any of them differs from what is stored and the title is valid (lesson-polish D8 rules). The save runs: title PATCH (if changed) → cover create, theme update or delete on the lesson's draft (if changed). A failure stops there, shows the page's inline error, and a second Save re-sends only what still differs (assumed at spec 2026-12-11). Rejected: toggle and theme applying at once — two save rules on one page. | owner 2026-12-11 |
| D12 | Released builds | No compatibility shim: 2.2.0 and older draw a cover as their fallback page using `fallback.title`/`fallback.body`. The server writes `fallback.title` = the lesson title (or "Cover") and `fallback.body` = "Update the app to see this." whenever it stores a cover, and refreshes `fallback.title` on lesson rename (assumed at spec 2026-12-11). Rejected: a text page with a marker (old builds could break the layout); hiding covers by app version (no version detection exists, text-activity D1). | owner 2026-12-11 |
| D13 | A new cover's defaults | Theme: the one tapped (the picker preselects `middle`). Background: solid `#1C1C1E` with no image. Texts: eyebrow automatic, subtitle empty; all three in the default face, colour `#FFFFFF` (assumed at spec 2026-12-11). | (assumed at spec) 2026-12-11 |
| D14 | Group copies and publish | A cover is copied, published and synced exactly like other activities (it is one); it counts in `contentHash`. Lesson templates and program import/export carry no covers in this feature. | (assumed at spec) 2026-12-11 |
| D15 | Derived fields | `documentText` reads a cover's small-line text (when typed) and subtitle; `estimateDocumentSeconds` gives a cover 3 seconds; lesson search indexes its subtitle; program export carries no covers, so its preview does not count them (D17; audit 2026-12-11 — the export at `program-export.ts:111` copies every activity). | (assumed at spec) 2026-12-11 |
| D16 | Apps | server + iphone. The web client renders no documents (no client file calls `lesson-versions` or `content-activities`, audit 2026-12-11). The capture tool was removed 2026-10-30 and is no longer an app in the config. | (assumed at brainstorm) 2026-12-11 |
| D17 | Covers outside a lesson version | With `cover` added to `ACTIVITY_KINDS`, every path that takes a kind would accept one. So: lesson-template activity create/update (`routes/templates.ts` `activityKind`) refuses `cover` with 400 VALIDATION; program import refuses a `cover` activity with 400 VALIDATION naming the row; program export and its preview skip `cover` activities; `copyLessonActivities` (no caller today) skips them. Rejected: carrying covers through templates and import — template order and import order would put a cover anywhere, and D14 keeps these out of scope. | auto (recommended) 2026-12-11 |
| D18 | The cover activity's own title | The `ContentActivity.title` of a cover is the fixed string "Cover sheet" (it satisfies the create body's 1–200 rule and is what rails and logs name); it is never shown on the page, which shows the lesson title (D8). Rejected: copying the lesson title — it would go stale on rename, like the copy D8 rejected. | auto (recommended) 2026-12-11 |
| D19 | Released builds' Sort and insert | No server shim beyond D3: a 2.2.0 reorder or insert that would move the cover is refused and the build shows its existing error; the server never silently re-orders around it. Rejected: silently pinning the cover first on any reorder — it would hide a bug in a new build too, and D3's 400 is what the tests pin. | auto (recommended) 2026-12-11 |
| D20 | Where "DAY n" comes from, and the screenshot key | The automatic small line is "DAY " + the lesson's 1-based `Lesson.position` in its program, the same number lesson-polish D9 uses, on every surface (player, editor, rail, sort cards). The cover's screenshot cache key adds the lesson title and that day number beside the document hash, so a rename or a re-sort re-renders it. Rejected: the document hash alone — an automatic Day line changes with no document change and the cached card would show the old day. | auto (recommended) 2026-12-11 |

## Contract

**`cover` content** (envelope unchanged: `schemaVersion: 1`, `kind: "cover"`, `background`, `actions: []`,
`chrome`, `fallback`):

```ts
content: {
  type: "cover",
  theme: "middle" | "top" | "center" | "bottom",
  eyebrow:  { text: string | null, font?: FontKey, color?: Hex },  // null = automatic "DAY n" (D7); ≤ 60 chars
  title:    { font?: FontKey, color?: Hex },                      // no text: it is the lesson title (D8)
  subtitle: { text: string, font?: FontKey, color?: Hex },        // "" allowed; ≤ 160 chars
}
```

Unknown keys pass through, as in every kind. `actions` on a cover must be empty.

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/lesson-versions/:id/activities` (kind `cover`) | server | iphone | leader session | `{kind:'cover', title:'Cover sheet', document}` (body stays `.strict()`) | 201 `{activity, media}` — the cover at position 0, the rest shifted up | 400 VALIDATION · 409 COVER_EXISTS · 409 NOT_DRAFT / LOCKED · 404 |
| `POST /api/lesson-versions/:id/activities` (any other kind) | server | iphone | leader session | unchanged | unchanged — appended last, so always after a cover | 409 COVER_EXISTS for a second `cover` (duplicate) |
| `PUT /api/content-activities/:id` (cover) | server | iphone | leader session | `{title?, document}` | 200 `{activity, media}` | 400 VALIDATION (incl. changing `kind`) · 409 NOT_DRAFT / LOCKED / CONFLICT · 404 |
| `PATCH /api/lesson-versions/:id/activities/order` | server | iphone (Sort activities, new-activity insert, slide-menu duplicate) | leader session | `{activityIds}` — exact set, cover first | 200 `{activities}` | 400 COVER_NOT_FIRST · existing errors |
| `DELETE /api/content-activities/:id` (cover) | server | iphone | leader session | — | unchanged (positions close up) | unchanged |
| `PATCH /api/programs/:id/lessons/:lessonId` | server | iphone (Edit lesson, cover title) | leader session | `{title}` unchanged | unchanged; the draft's cover `fallback.title` follows (D12) | unchanged |
| document reads (`GET /api/lesson-versions/:id`, `GET /api/lessons/:id/draft`, program, enrollment, schedule reads) | server | iphone (player, editor, rail, sort) | leader / member session | unchanged | a `cover` activity may appear, always position 0 | unchanged |
| lesson-template activity create/update, program import | server | iphone (templates), web admin (import) | leader session | unchanged | unchanged | 400 VALIDATION for kind `cover` (D17) |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | `ACTIVITY_KINDS` + `CONTENT_BY_KIND`: add `cover` and its zod schema (§Contract) | activity create/replace (400 VALIDATION) | D2, D5–D7 | ✅ landed (no migration) |
| SC2 | EDIT | `createActivity` / `reorderActivities`: cover uniqueness and first position | create 409 COVER_EXISTS, reorder 400 COVER_NOT_FIRST | D3 | ✅ landed (no migration) |
| SC3 | EDIT | `documentText`, `estimateDocumentSeconds`, lesson search text, export counts read cover content | derived fields | D15 | ✅ landed (no migration) |
| SC4 | EDIT | lesson rename refreshes the draft cover's `fallback.title` | none | D12 | ✅ landed (no migration) |
| SC5 | EDIT | templates and program import refuse `cover`; export, its preview and `copyLessonActivities` skip it | 400 VALIDATION | D17 | ✅ landed (no migration) |
| SC6 | EDIT | `content_activities_search_idx` expression and `LESSON_SEARCH_TEXT_SQL` add `$.content.subtitle.text` and `$.content.eyebrow.text` | none (hand migration, 20261209210000 pattern) | D15 | ✅ 20261211120000_lesson_cover_search_index |

No database schema change: `ContentActivity.kind` is validated text (text-activity SC9) and the document is JSON
(established 2026-12-11).

**Data plan:** nothing existing changes. No lesson has a cover until a leader turns one on.

## server

- `activity-document.ts`: `cover` joins `ACTIVITY_KINDS`; `coverContent` zod schema per §Contract (eyebrow text
  null or 1–60 chars, subtitle 0–160, font from `fontKey`, colour `hex`); `actions` must be `[]`. `documentText` and
  `estimateDocumentSeconds` handle `type: 'cover'` (D15).
- `lesson-version.service.ts`: `createActivity` for `cover` refuses a second (`COVER_EXISTS`), inserts at 0 and
  shifts the rest inside `withDraftLock` (it holds `FOR UPDATE` on the version row, so two concurrent cover creates
  serialize and the second gets 409); other kinds append as today. `reorderActivities` refuses an order whose first
  id is not the cover (`COVER_NOT_FIRST`). Create and replace write `fallback` per D12 (server-owned: whatever the
  client sends in `fallback` on a cover is overwritten).
- Lesson rename (`updateLesson`, `program-lessons.service.ts:289`, behind `PATCH /api/programs/:id/lessons/:lessonId`)
  updates the draft cover's `fallback.title` inside the same `withDraftLock` (SC4); a null title writes "Cover".
- `routes/templates.ts`, `program-export.ts` (import, export, preview), `lesson-copy.ts`: D17 (SC5).
- Search: `master-search-text.ts` `LESSON_SEARCH_TEXT_SQL` and `content_activities_search_idx` read
  `$.content.objects[*].text`, `$.content.blocks[*].text` and `$.content.prompt.text` — none reach a cover. Add
  `$.content.subtitle.text` and `$.content.eyebrow.text` to both, in one hand migration that drops and recreates the
  index exactly as 20261209210000 does (SC6).

## iphone

- **d2m (handover, via `request_project_change`)** — three requests, each with this SPEC as a reference:
  1. **Edit lesson** — a new screen `edit-lesson` (or a variant of `EditTextSingleFieldScreen`, d2m's call): the
     title field, C-164 ToggleField "Cover sheet" (D1), and below it, while on, the theme picker.
  2. **(new) C-??? CoverThemePicker** — four 60×95 theme thumbnails per Figma 4938:45185, selected one outlined white.
  3. **(new) C-??? CoverPage** — the cover drawn from §Contract content + the lesson title and Day, per theme (D5),
     with placeholder states (D8); used by the player, the editor (cover mode: no drag, Text/Font/Colour/Background/
     Theme tools, D6) and screenshots. The editor's tool strip for a cover is part of this request.
- **Model / mapper** — `ActivityDocument` decodes `cover` content; `ActivityThumbnail.kind` gains `.cover` (bumps
  `renderVersion`); `ActivityEntry.isOpenable` includes `cover`.
- **Containers** — `LessonTitleEditContainer` becomes the Edit lesson container: draft state for title + toggle +
  theme, the D10 confirm, the D11 save order. The editor opens a cover in cover mode; deleting it asks per D10.
  `ActivitySortContainer` hides the cover and sends it first in the order. The new-activity strip
  (`ActivityNewContainer`, create then reorder) never offers a slot before the cover, and its reorder keeps the cover
  first. `ActivitySlideMenu` offers no Duplicate on a cover and its move/duplicate reorders keep the cover first.
  `ActivityThumbnail` gains `.cover` and its key adds the lesson title and day (D20).
  The player draws page 1 as the cover; LessonCard and Sort lessons use its screenshot as the lesson's first.
- Approving this spec approves building the two **(new)** components and the Edit lesson screen change in d2m.

## Testing

- **server** — cover validation (each theme, null/typed eyebrow, limits, non-empty actions refused); create puts it
  at 0 and shifts; second cover → 409; another kind appends after it; reorder without cover first → 400;
  template create/update and program import with a cover → 400; export and preview skip it;
  delete closes positions; rename refreshes `fallback.title`; publish and group copy carry the cover and the hash
  changes with it; `documentText`/estimate/search read it.
- **iphone** — Edit lesson model: Save enablement over title/toggle/theme, the confirm rule (D10), the save order and
  partial-failure retry (D11); `ActivityDocument` decodes a cover; thumbnail kind/key; Sort activities excludes the
  cover and sends it first; the new-activity strip and duplicate never place anything before it; the cover's
  thumbnail key changes with the lesson title and day.
- **Cross-app walk** — Edit lesson → Cover sheet on → pick `bottom` → Save → program page shows the cover as the
  lesson's first card → open the editor: change subtitle, background image + overlay, switch to `center` → back:
  the card updates → Sort activities: the cover is absent and stays first after saving a new order → rename the lesson:
  the cover's title follows → play the lesson: the cover is page 1 → Edit lesson → toggle off → confirm → Save: the
  cover is gone.

## Out of scope

- Covers on lesson templates, program import/export of covers, and on the web.
- Covers for a whole program (a program-level title page).
- More than four themes, or leader-made themes.
- An automatic cover for every lesson in a program (bulk on/off).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | stale-spec: positions are 0-based (`assignPositions` writes 0..n-1, `lesson-version.service.ts:274`); the spec said "position 1" | corrected in place to position 0 (D3, §Contract) |
| F2 | contract: the create body is `.strict()` with no `position` (`routes/lesson-versions.ts:10`) and create always appends (`lesson-version.service.ts:290`), so "a position ≤ 1 lands at 2" could never happen; the iPhone inserts by create + reorder (`ActivityNewContainer.swift:164`, `ActivitySlideMenu.swift:56`) | contract rows corrected; the reorder rule is the guard; §iphone names the strip and slide menu (D3, D19) |
| F3 | contract: `routes/templates.ts:127` validates template kinds with `ACTIVITY_KINDS`, and program import (`program-export.ts:50`) does too — adding `cover` would let a cover into a template (placed by `orderNumber`, any count) and into an import at any position | D17, SC5 |
| F4 | stale-spec: program export copies every activity (`program-export.ts:111`) and its preview counts every activity (`:149`), contradicting D14 "export carries no covers" and D15 "export counts it as a page" | D15 corrected; D17 makes export and preview skip covers |
| F5 | `copyLessonActivities` (`lesson-copy.ts:18`) appends a source lesson's activities to a target — a cover would land last, or be a second cover; it has no caller today | D17: it skips covers |
| F6 | stale-spec: the search index does not "already read" a cover path — it reads objects/blocks/prompt only (`master-search-text.ts:16`, migration 20261209210000) | SC6 hand migration |
| F7 | released 2.2.0's Sort activities, new-activity insert and duplicate can each try to move or copy the cover; the server's D3 refusals are the only guard | §Apps Backward compatibility now states each, D19 |
| F8 | the screenshot cache key is the document hash (`ActivityThumbnail.swift:72`); an automatic "DAY n" and the lesson title are not in the document, so a cached cover card would go stale on re-sort or rename | D20 |
| F9 | stale-spec: §Apps carried a `capture` row; the config's apps are server, client, iphone (capture removed 2026-10-30) | row removed, D16 corrected |
| F10 | client ⬜ re-derived: no file under `client/resources`, `client/app` or `client/routes` calls the activity endpoints | holds |
| F11 | build-time risk: the player is fed a `LessonVersionPayload`; whether it carries the lesson's program position for D20's "DAY n" on member (enrollment) reads is unchecked | settled by the iphone task that wires the cover into the player (ActivityViewerMapper) — read the lesson position from AppState's lesson, else add it to the payload via `/builder:revise` |
| F12 | build-time risk: the three d2m handovers (Edit lesson, CoverThemePicker, CoverPage) are unbuilt — their states have never been rendered | settled by the iphone d2m-request task; the walk checks every theme |

## Plan

The plan, task by task: `docs/features/lesson-cover/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · the `cover` kind and what reads it
- Phase 1 · Task 2 · a cover is unique, first and owns its fallback
- Phase 1 · Task 3 · rename follows the cover; templates, import and export keep covers out
- Phase 1 · Task 4 · search reads a cover, and the contract freezes
- Phase 2 · Task 5 · d2m builds Edit lesson with the Cover sheet toggle and the theme picker
- Phase 2 · Task 6 · d2m builds the CoverPage and its editor tool strip
- Phase 3 · Task 7 · the app decodes a cover, and its thumbnail key follows title and day
- Phase 3 · Task 8 · Edit lesson saves the title, the toggle and the theme together
- Phase 3 · Task 9 · Sort, insert and duplicate keep the cover first
- Phase 4 · Task 10 · the cover in the player, rail and sort cards
- Phase 4 · Task 11 · the editor's cover mode

## Fixes

- [x] iphone: Edit lesson → toggle Cover sheet off on an edited cover (walk items 2, E6; D10) — expected the "Remove the cover sheet?" confirm readable and its Remove / Keep tappable, then Save removes the cover; saw the title field focused on open with a keyboard that neither Return nor an empty-area tap dismisses, and the confirm drawn under it (confirm y=732–894, keyboard y=655–898) so a tap on Remove types into the title (agent walk round 1)
- [x] iphone: cover editor Text tool (walk item 7; D4, D6) — expected the panel's text field and slot chips visible while typing and the tool strip reachable afterwards; saw the panel (chips y≈634, field y≈698) and the tool strip (y≈749) under the keyboard (y=655–898), which survives Return, a canvas tap and a swipe down — only Back / Done leave, and taps on the hidden strip type into the field (agent walk round 1)
- [x] iphone: cover editor Background wash colours (walk item 7; D9) — expected tapping a swatch to set that colour (Black → `#000000`); saw the swatch one to the right selected and saved (Black → Blue `#509CEF`, White → Black) although drawn positions match the tap frames (agent walk round 1)
- [x] iphone: player page 1 on a cover with a background image (walk item 3; D9) — expected the cover's photo drawn under its wash as in the editor and the rail; saw only the flat wash colour, still missing after 20 s and paging away and back, though the version payload carries the media — the viewer container likely never loads the cover's ground image into the cache the cover page reads (agent walk round 1)
- [ ] iphone: cover editor Text tool (walk item 7; D4, D6) — expected the Text panel's slot chips and text field visible and tappable while typing; saw the panel now lifted clear of the keyboard (panel y=483–603, field y=564, keyboard y=655) but the editor's slide strip (C-081 ActivityNavBar, y=491–611) rises with the keyboard and is drawn over it, so only the panel's top edge shows and the field is not hittable — for both Subtitle and Small line; Return dismisses the keyboard and the panel is then usable (agent walk round 2)
