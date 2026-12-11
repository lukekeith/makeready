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
| server | ✅ | `cover` kind and its validation; at most one cover per lesson version, always position 1, kept first by create and reorder; search text, reading time and the hash read it | §server |
| client | ⬜ | The web renders no activity documents (its member player uses the old step model); nothing changes there | — |
| iphone | ✅ | Edit lesson gains the toggle and theme picker (d2m); a cover page view (d2m) drawn in the player, editor, rail and sort cards; editor cover tools; Sort activities leaves the cover out | §iphone |
| capture | ⬜ | No fixture screen names a cover; d2m records its own captures for the new views | — |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone (d2m handover for the
views, then wiring) against the frozen contract → the cross-app walk.

**Backward compatibility:** additive for the server. Released iPhone builds (2.2.0 and older) don't know `cover`:
they show the cover as "<lesson title> — Update the app to see this." on page one, the rest of the lesson works, and
they never offer to edit it (D12). The web is unaffected.

**Blast radius:** activity documents are read by `documentText` (share text, AI prompts), `estimateDocumentSeconds`,
`hashLessonContent` (publish, group copies), lesson search SQL, and program export counts.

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
| D3 | Always first | A lesson version holds at most one `cover` activity, and it is at position 1. The server enforces it on create (any position given is ignored for a cover; any other kind created at position 1 lands at 2 when a cover exists) and on reorder (an order that does not start with the cover is refused). Sort activities shows only the non-cover activities. Rejected: a client-only rule — group copies and other clients could break it. | owner 2026-12-11 |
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
| D15 | Derived fields | `documentText` reads a cover's small-line text (when typed) and subtitle; `estimateDocumentSeconds` gives a cover 3 seconds; lesson search indexes its subtitle; program export counts it as a page. | (assumed at spec) 2026-12-11 |
| D16 | Apps | server + iphone. The web client renders no documents; capture has no cover fixture. | (assumed at brainstorm) 2026-12-11 |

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
| `POST /api/lesson-versions/:id/activities` (kind `cover`) | server | iphone | leader session | `{kind:'cover', title, document}`; `position` ignored | 201 `{activity, media}` — the cover at position 1, the rest shifted | 400 VALIDATION · 409 COVER_EXISTS · 409 NOT_DRAFT / LOCKED · 404 |
| `POST /api/lesson-versions/:id/activities` (any other kind) | server | iphone | leader session | unchanged | unchanged, except a position ≤ 1 lands at 2 when a cover exists | unchanged |
| `PUT /api/content-activities/:id` (cover) | server | iphone | leader session | `{title?, document}` | 200 `{activity, media}` | 400 VALIDATION (incl. changing `kind`) · 409 NOT_DRAFT / LOCKED / CONFLICT · 404 |
| `PATCH /api/lesson-versions/:id/activities/order` | server | iphone (Sort activities) | leader session | `{activityIds}` — exact set, cover first | 200 `{activities}` | 400 COVER_NOT_FIRST · existing errors |
| `DELETE /api/content-activities/:id` (cover) | server | iphone | leader session | — | unchanged (positions close up) | unchanged |
| `PATCH /api/programs/:id/lessons/:lessonId` | server | iphone (Edit lesson, cover title) | leader session | `{title}` unchanged | unchanged; the draft's cover `fallback.title` follows (D12) | unchanged |
| document reads (`GET /api/lesson-versions/:id`, `GET /api/lessons/:id/draft`, program, enrollment, schedule reads) | server | iphone (player, editor, rail, sort) | leader / member session | unchanged | a `cover` activity may appear, always position 1 | unchanged |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | `ACTIVITY_KINDS` + `CONTENT_BY_KIND`: add `cover` and its zod schema (§Contract) | activity create/replace (400 VALIDATION) | D2, D5–D7 | |
| SC2 | EDIT | `createActivity` / `reorderActivities`: cover uniqueness and first position | create 409 COVER_EXISTS, reorder 400 COVER_NOT_FIRST | D3 | |
| SC3 | EDIT | `documentText`, `estimateDocumentSeconds`, lesson search text, export counts read cover content | derived fields | D15 | |
| SC4 | EDIT | lesson rename refreshes the draft cover's `fallback.title` | none | D12 | |

No database schema change: `ContentActivity.kind` is validated text (text-activity SC9) and the document is JSON
(established 2026-12-11).

**Data plan:** nothing existing changes. No lesson has a cover until a leader turns one on.

## server

- `activity-document.ts`: `cover` joins `ACTIVITY_KINDS`; `coverContent` zod schema per §Contract (eyebrow text
  null or 1–60 chars, subtitle 0–160, font from `fontKey`, colour `hex`); `actions` must be `[]`. `documentText` and
  `estimateDocumentSeconds` handle `type: 'cover'` (D15).
- `lesson-version.service.ts`: `createActivity` for `cover` refuses a second (`COVER_EXISTS`), inserts at 1 and
  shifts the rest inside the existing transaction; for other kinds, a target position ≤ 1 becomes 2 when the version
  has a cover. `reorderActivities` refuses an order whose first id is not the cover (`COVER_NOT_FIRST`). Both write
  `fallback` per D12.
- Lesson rename (`programs.ts:1375` path) updates the draft cover's `fallback.title` in the same transaction (SC4).
- Search SQL and its GIN index already read `$.content` text paths per kind; add the cover's subtitle/eyebrow path
  (hand migration if the index expression changes — follow the 20261209210000 pattern).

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
  `ActivitySortContainer` hides the cover and sends it first in the order. `+` add-activity inserts after the cover.
  The player draws page 1 as the cover; LessonCard and Sort lessons use its screenshot as the lesson's first.
- Approving this spec approves building the two **(new)** components and the Edit lesson screen change in d2m.

## Testing

- **server** — cover validation (each theme, null/typed eyebrow, limits, non-empty actions refused); create puts it
  at 1 and shifts; second cover → 409; other kind at position 1 lands at 2; reorder without cover first → 400;
  delete closes positions; rename refreshes `fallback.title`; publish and group copy carry the cover and the hash
  changes with it; `documentText`/estimate/search read it.
- **iphone** — Edit lesson model: Save enablement over title/toggle/theme, the confirm rule (D10), the save order and
  partial-failure retry (D11); `ActivityDocument` decodes a cover; thumbnail kind/key; Sort activities excludes the
  cover and sends it first; `+` inserts after it.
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
