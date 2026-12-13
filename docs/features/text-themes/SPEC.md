# text-themes — spec
> lg · no ticket · child 2 of `lesson-themes` (docs/features/lesson-themes/PROGRAM.md) · after `cover-designs`

## Idea

**Why.** A leader writing a text page today picks its font, size, colour, alignment and background one
tool at a time. Most text pages end up white type on a flat colour. The owner wants text pages to get
the same treatment as covers: pick a finished theme, and the text already on the page takes it on.

**What success looks like.** On a text page in Edit, the leader taps the **Theme** button in the
bottom-left controls. The same tall sheet as the cover's Design picker opens, showing Blank slate and
24 themes, each drawn live with this page's own text. They tap one, and the page is restyled and
re-laid out in place: display size for a short line, a mid size for a paragraph, reading size from
the top for a long note. As they keep typing, the size steps down (or up) on its own. Font and Colour
still adjust the text, starting from the theme's own.

**In your words.**
- "add themes to the text activity and bible verse activity. Add the same theme control icon button to the bottom left controls when editing them" → D1, D3
- "the user may have already added some text … so we need at least several dozen themes designed for these that account for the amount of text" → D1, D4
- "make the theme selector a larger modal … The first theme card should be 'Blank slate' with no styles" → D3, D6
- "base it on the themes you've designed" (2026-12-12) → D1

**The concept.** A text page's document gains a theme id. The theme is a recipe the renderer owns:
background, decorations, font, weight, sizes per tier, colours and alignment per tier, and its
layout zone. The tier comes from the amount of text, and is re-chosen whenever the text changes. The
resolved styles are also written into the text object on save, so anything that only reads the
object (a released build, the rail thumbnail) still shows the right font, size and colour.

**How it fits today.** A text page is a `canvas` document: `objects[]` (one in practice), each with
font, weight, size, colour, alignment and a free `transform` (x, y, width, scale, rotation), plus
`verticalAnchor`[^1]; transform x/y are the block's **centre** in 440 × 956 canvas units. A text page in
Edit shows a page bar (Background · Actions, then ✓); a selected object shows colour · alignment · font
(font carries weight and size); Highlight is Bible-only and Animation/Effects is already hidden on text
pages[^2]. Production (read 2026-12-12): 269 text pages, all with one object; 161
empty, 59 ≤120 characters, 31 ≤350, 19 longer (max 767). cover-designs builds the ThemeSheet, the
starter photos and the design-id pattern this child reuses.

**Approaches considered.** Chosen: a stored theme id plus resolved styles written into the object,
re-resolved on every text change (PROGRAM P5). Rejected: stamping styles once at apply — adding text
later would leave a long note at display size. Rejected: one fixed size per theme — production text
runs from 20 to 770 characters.

[^1]: server/src/services/activity-document.ts:52-90 (text object); envelope :335-378 (HEAD), :342-385 (cover-designs)
[^2]: iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:397, :2832-2857; iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:39-41

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | the document accepts `theme: {id}` for `text` (and `bible`, used by child 3), refuses it on other kinds, and accepts per-object `themeOverrides` (D11) | §server |
| client | ⬜ | nothing in `client/` reads or writes v2 activity documents, and `client/` leaves the repo (member-experience P1); the member viewer (member-experience, not built, `packages/web`) codes against §Contract and draws resolved styles + background only (D21) | — |
| iphone | ✅ | 25 text themes, the Theme button, the tier engine, restyle + re-layout on apply and on edit, controls narrowed on a themed page | §iphone |

**Sequencing:** server phase (schema, contract FREEZES) → iphone (d2m handover: the theme recipes and
decorations in the canvas renderer, the Theme button; container wiring) → walk.

**Backward compatibility:** `theme` and `themeOverrides` are additive and pass through on old builds:
the app keeps the whole document JSON and patches fields in place (`ActivityDocument.swift:437-465`,
`ActivitiesEditorMapper.swift:215-232`, already so in 2.0.4), and the server envelope is `.passthrough()`.
A released build never sends `theme`, so the new validation can't fail its saves. It draws the object's
stored resolved styles and background — the themed text and background without decorations, italic,
case or line height (D13), and Window as the full photo (D16). An old build can move or rotate a themed
object while `theme` stays set; a new build re-resolves only on text change, apply or Blank slate (D12),
so that placement holds until then (PROGRAM P5).

**Blast radius:** rail thumbnails (`ActivityThumbnail` draws canvas pages container-side): decorations
and line height from the theme id, `renderVersion` 9 → 10 after cover-designs. The native player and the
editor's Preview neighbours draw decorations (D20). Lesson copy, program export/import (re-parses),
enrollment lessons, versions, templates and Bible canvas→flow all keep the document whole (envelope keys
survive); study-sync change detection counts a theme change as a change, which is correct.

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
| D1 | The themes | Exactly the 25 in `docs/features/lesson-themes/design-proof.html` §Text themes (`textThemes` there), every value as drawn — ids `blank`, `paper`, `midnight`, `sage`, `citrus`, `coral`, `notebook`, `chalkboard`, `blush`, `slate`, `gallery`, `sunday`, `indexcard`, `summit`, `nightwatch`, `stillwater`, `glass`, `meadow`, `window`, `violethour`, `deepteal`, `wine`, `forest`, `dawn`, `aurora`. Rejected: fewer — the owner asked for several dozen across text and Bible | Luke 2026-12-12 |
| D2 | Stored shape | `document.theme = {id}` at the envelope (beside `background`), kind `text`; absent = unthemed (today's behaviour). Rejected: inside `content` — the Bible page (child 3) needs the same key on a different content type | (assumed at spec) 2026-12-12 |
| D3 | The Theme button and sheet | A **Theme** button opens cover-designs' ThemeSheet (header "Themes"), first in the bottom-left controls of a text page in Edit. Cards: Blank slate first, then the 24 in the proof's order, each a live render of this page's text with that theme; tap applies at once, Done closes | Luke 2026-12-12 |
| D4 | Tiers | The tier is chosen from the page's total characters (all objects, line breaks counted as one): ≤120 → **short**, ≤350 → **medium**, else **long**. Each theme's `sizes[tier]`, `align[tier]` and line height apply; short and medium are vertically centred in the theme's zone, long is anchored to the zone's top. Long text that overflows the zone scrolls the page (house rule 4). Re-chosen on every text change, with no animation of the size step | Luke 2026-12-12 (thresholds assumed at spec from production's spread) |
| D5 | Applying a theme | Sets `theme.id`; sets the document `background` to the theme's (solid colour; starter photo + wash via cover-designs' stock mechanism; colourised = photo + wash at the theme's opacity; gradients as `background.gradient` blobs approximating the proof's CSS gradient); resets every object's font, weight, colour, size, alignment to the theme's; places each object in the theme's zone (transform: x = zone left + width/2, width = zone width, scale 1, rotation 0, in 440-wide units = proof × 440/393; short and medium: y = zone centre; long: y = zone top + measured height/2 using `ActivityViewerMapper.measuringFont`; panel themes Slate, Index card and Glass inset the zone 22 proof units; several objects stack in order with a 12-proof-unit gap for every theme); `verticalAnchor` follows the tier. Effects and animations are cleared | Luke 2026-12-12 (P3); units and stacking corrected by audit 2026-12-12 |
| D6 | Blank slate | Clears `theme`, sets the background to white `#FFFFFF`, objects to sans 400, 18, `#111111`, left, at the default inset. Not a theme id that renders anything | Luke 2026-12-12 |
| D7 | Controls on a themed page | Font (family, weight, size) and Colour stay, starting on the theme's values; each edit is recorded in the object's `themeOverrides` (D11) and the tier never changes an overridden value. Alignment stays and is recorded the same way. Background and Actions stay (Background keeps the theme id; decorations still draw). A text page has no Highlight tool. Moving, rotating, scaling, effects and animation are not offered while a theme is set. Choosing Blank slate brings every tool back | Luke 2026-12-12 (P2; the list assumed at spec; corrected to the real tool set by audit 2026-12-12) |
| D8 | Decorations | Drawn by the renderer from the theme id under the text (rule, side bar, frame, quote mark, ring, dots, ruled lines + margin, corners, cross, tab, split panel, arch window, card panel), positions are proof values × 440/393 in the 440 × 956 canvas units (cover-designs D14), which the canvas scales to the device; full-page decorations (ruled lines, dots, frame, corners, side bar) are drawn in the first 956-unit band and scroll with the page | (assumed at spec) 2026-12-12; units corrected by audit 2026-12-12 |
| D9 | Saved styles | On every save of a themed page the resolved font, weight, size, colour, alignment and transform are written into each object; weight is snapped to the server's {400, 500, 700} (600 and 800 → 700), so every save validates (`activity-document.ts:36`). Italic, case and line height are not written (D13) | Luke 2026-12-12 (P5) |
| D10 | An open theme catalogue | The server checks `theme.id` by form only (`^[a-z][a-z0-9-]{1,39}$`); the app's theme catalogue is the list and the sheet shows every theme the build knows. Adding a theme needs no server deploy: the iPhone app carries the catalogue (and the member viewer will, D21). A build that doesn't know an id draws the page from its saved resolved styles and background (D9), without decorations, keeps the id, and selects no card. Rejected: a server list — every new theme would need a server deploy | Luke 2026-12-12 |
| D11 | Telling a leader's edit from a theme value | Each text object may carry `themeOverrides`: a list drawn from `font`, `weight`, `size`, `color`, `alignment`. A Font, Colour or Alignment edit on a themed page adds its key; tier re-resolve and save write-through skip listed keys. Applying a theme or Blank slate deletes the list. Server: optional array of those five strings, unknown strings 400. Rejected: "absent = theme value" as covers do — text objects require every style field, and D9 writes the resolved values into the same fields | auto (recommended) 2026-12-12 |
| D12 | When a page re-resolves | A themed page re-resolves (tier, sizes, placement) only on a text change, a theme apply, or Blank slate — never on open and never on an unrelated save. Rejected: re-resolve on open — it would silently move what an old build placed and rewrite pages nobody edited | auto (recommended) 2026-12-12 |
| D13 | Italic, case and line height | The proof's italic (Sage, Stillwater, Wine), caps (Sunday), lowercase (Citrus, short tier) and line height (1.18 short, 1.35 otherwise) are drawn from the theme id by new builds; they are never stored as marks or rewritten into `text`. New builds pass `lineHeight` for themed text pages in editor, player and thumbnail. Rejected: storing them as marks — they would stay after Blank slate and fight the leader's own marks | auto (recommended) 2026-12-12 |
| D14 | Starter photos and washes | Proof slot m1 → stock `ridge`, m2 → `river`, m3 → `lake`, m5 → `milkyway` (cover-designs' stock set). Photo themes use a black wash at the proof's value (Meadow: no wash); colourised themes use the theme's rgb as hex at opacity 0.80. A photo theme sets its starter only when the page has no image or its image is a stock photo; a leader's own image is kept (cover-designs `placeStarter`). A starter not yet loaded follows cover-designs D4: applied at once, the photo lands later, a failed load shows Retry. Solid and gradient themes apply offline | auto (recommended) 2026-12-12 |
| D15 | Gradients | Aurora: 2 blobs over #0B1026; Dawn: 3 blobs stacked down the page — within the server's limits (x 0–1, y 0–4, r 0–1, ≤8 blobs). Exact values are set in the plan and compared on the walk (F1) | auto (recommended) 2026-12-12 |
| D16 | Window and Meadow | Window: `background.image` = the `lake` starter, `background.color` = #EFE7DA, the arch mask drawn from the id; Meadow's split panel likewise drawn from the id over the stored photo. Old builds show the full photo (accepted). Rejected: an image held only in the recipe — no document media ref, and the member viewer couldn't resolve it | auto (recommended) 2026-12-12 |
| D17 | Tiers that overflow | Count = the sum over objects of the text trimmed of leading/trailing whitespace and newlines (Swift `Character` count, so `\r\n` is one). If the chosen tier's measured height exceeds the zone, step down one tier, repeating until it fits or reaches long. Empty text is the short tier: the page draws background and decorations only. Long text grows the page as `ActivityCanvas.placement` already does (rule 4 only forbids scroll on a short or empty page) | auto (recommended) 2026-12-12 |
| D18 | The Theme button and sheet behaviour | Theme sits first in the page bar, before Background, only when `kind == "text"` and the page is canvas (not flow). The sheet reuses cover-designs' `themeSheetPresentation` and `ThemeSheet` unchanged with a container `TextThemeCard`; card states are built on open and on text change (cover-designs F11 pattern). Each tap edits the working copy; Done, a tap on the dim or a grabber dismiss saves once with one PUT. An unthemed page or an unknown id rings no card (Blank slate is an action). Empty page text → cards draw the proof's medium sample text, never stored | auto (recommended) 2026-12-12 |
| D19 | Editing on a themed page | Moving, rotating, scaling and drag-to-delete are off (a d2m screen prop `placementLocked`); an object is removed by emptying its text and tapping Done. Tapping empty canvas adds an object stacked in the zone, not at the tap point. Cancel restores the whole document from the edit's start; apply and Blank slate have no undo (re-pick to change). On an unknown id the same narrowing holds, nothing re-resolves, and tapping a card replaces the id | auto (recommended) 2026-12-12 |
| D20 | Where decorations draw | The editor canvas, the editor's Preview and its drawn neighbours, the native player and the rail thumbnail draw decorations from the theme id; page state in editor, player and neighbours carries the theme id and the page's `verticalAnchor` (the editor stops hardcoding `.center`). This is a native-player change past member-experience P3, made because the player is where themed pages are seen today; flow `text` pages store `theme` but don't draw it | auto (recommended) 2026-12-12 |
| D21 | The member viewer | Until it carries its own copy of the catalogue, the member viewer draws a themed page from its stored resolved styles and background, like a released build; it reads covers' `content.theme` and text/Bible envelope `theme` from §Contract. Bringing decorations to the web is member-experience's work. Rejected: a server-hosted JSON catalogue now — contradicts D10 and the viewer isn't built | auto (recommended) 2026-12-12 |
| D22 | Blank slate in units | Size 18 proof units (20.2 in 440 units), x 220, width 392, y 478, `verticalAnchor` center; background becomes `{color: "#FFFFFF"}` with image, wash and gradient removed; `themeOverrides` deleted | auto (recommended) 2026-12-12 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| Activity document envelope `theme` | server | iphone, member viewer (member-experience) | existing activity save (`PUT /api/content-activities/:id`, org-level `canManageOrgContent`) | `theme?: {id: string}` on kinds `text` and `bible` only; `id` matches `^[a-z][a-z0-9-]{1,39}$` (one exported `DESIGN_ID`, shared with cover `content.theme`) — the app owns the catalogue (D10); extra keys are stored; clearing removes the key | stored as sent | 400 `theme.id` malformed or missing · 400 `theme: null` · 400 `theme` on any other kind |
| Text object `themeOverrides` | server | iphone, member viewer (member-experience) | existing activity save | `themeOverrides?: ("font"\|"weight"\|"size"\|"color"\|"alignment")[]` on canvas text objects (D11) | stored as sent | 400 unknown entry |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | activity document `theme {id}` on `text` and `bible` (any well-formed id, D10); refused on other kinds | additive | D2, D10 | ✅ no migration (JSON, 6aa24021) |
| SC2 | ADD | text object `themeOverrides` (optional list of five keys) | additive | D11 | ✅ no migration (JSON, 6aa24021) |

**Data plan:** additive JSON fields, no Prisma/YAML change and no migration; existing pages stay unthemed. Independent of cover-designs' migration script. Nothing in `src/` writes an envelope `theme` today and the 1.0 import dropped every theme (`server/scripts/content-convert.ts:461-464`).

## server

- `activity-document.ts`: envelope `theme` per §Contract — `z.object({id: DESIGN_ID}).passthrough().optional()` beside `background`; `parseActivityDocument` refuses it on kinds other than `text`/`bible` (copy the cover-actions guard); `DESIGN_ID` exported once and reused by cover `content.theme`; text object `themeOverrides` (D11). Form-validated only, no id list (D10).
- `server/fixtures/screens/activities-editor.ts`: a "Text Theme Samples" lesson (the `rawCover` pattern) — one short line, one rotated object, one page with a stored known id, one with an unknown well-formed id, one long (>350) note.

## iphone

- **d2m handover** (one `request_project_change`, the cover-designs precedent): a `TextTheme` recipe
  catalogue in MakeReadyUI (the `CoverDesign` pattern) and a decoration layer; the `.theme` tool and
  `placementLocked` (D18, D19); theme id, line height and `verticalAnchor` in the page state of editor,
  Preview neighbours and player (D13, D20). `ThemeSheet` is already generic over its card and needs no
  change.
- **Container:** the tier engine (pure: characters → tier → resolved styles + transforms, D4, D17),
  apply (D5, D14–D16), Blank slate (D6, D22), `themeOverrides` (D11), re-resolve only per D12,
  write-through on save (D9), the `TextThemeCard` and sheet gate (D18), Cancel/tapEmpty (D19), rail
  thumbnail decorations + `renderVersion` 10. Scoped to `kind == "text"`; Bible pages unaffected.

## Testing

**server (vitest):** `theme` accepted with any well-formed id on `text` and `bible`; malformed ids, `{}` and `null` 400; extra keys kept; `theme` on video/poll/write/youtube/cover 400; absent stays valid; `themeOverrides` valid/invalid entries; theme survives a Bible canvas→flow write; a theme-weight (700) object validates; one route test through `PUT /api/content-activities/:id` (`server/test/content-activities-write.test.ts`) stored as sent.

**iphone (XCTest):** tier thresholds at 120/121 and 350/351; resolved styles per tier for three
themes; overflow step-down (D17); apply resets styles and transforms (centre, 440 units); Blank slate
values (D22); a size override pins the size and survives save; no re-resolve on open (D12);
write-through values with weight snapped; every catalogue weight ∈ {400, 500, 700}; a Bible page is
unaffected; an unknown id draws resolved styles and rings no card.

**The cross-app E2E walk** — iPhone on Local, Fixtures:
1. A text page with one short line → Theme → sheet shows Blank slate + 24 live previews → tap Paper → display size, centred.
2. Type until it passes 350 characters → reading size, top-anchored, no animation glitch.
3. Tap Glass card → photo with the frosted card; Font changes the face; Blank slate restores plain.
4. A page whose text was rotated by hand → apply a theme → straight, in the theme's place.
5. Preview swipes in and out of a themed page with its decorations drawn (house rule 2).
6. A page with an unknown well-formed theme id (fixture) → drawn from its saved styles, no card ringed, tools narrowed.
7. A 10-line page of short lines → steps down until it fits the zone (D17).

**Human verification:** the owner walks 1–5 and compares themes against the proof.

## Out of scope

- Bible pages (child 3), covers (child 1).
- Themes on video, poll, write, YouTube pages.
- Leader-made themes.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | CSS gradients in the proof (Dawn, Aurora) don't map 1:1 to the app's blob gradient | approximate with blobs; the walk compares |
| F2 | A size step while typing could make the text jump under the cursor | step only when the tier changes; the walk checks typing across a threshold |
| F3 | contract: the proof's weights 600 and 800 would 400 every save (server enum 400/500/700, `activity-document.ts:36`; renderer has 3 weights, `CanvasTextObject.swift:1084-1090`) | resolved — D9 snaps to {400, 500, 700}; test asserts the catalogue |
| F4 | contract: D7 overrides had no storage — D9 writes resolved values into the same required fields | resolved — D11 `themeOverrides`, SC2 |
| F5 | contract: D5/D8 placed by left edge on a 393 reference; transforms are centres in 440 × 956 units (`CanvasTextObject.swift:129-131`, `ActivityCanvas.swift:14`, fixtures x 220/width 392) | resolved — D5, D8, D22 corrected |
| F6 | contract: envelope `theme` was stored on any kind with any value (`.passthrough()`, test at `__tests__/activity-document.test.ts:88`) | resolved — kind guard, `null`/`{}` 400 (§Contract) |
| F7 | contract: PROGRAM P8 (member viewer renders by id) vs D10 (app owns the catalogue); member-experience is not built | resolved — D21 |
| F8 | This builds on cover-designs (ThemeSheet, stock photos, `CoverDesign` pattern, envelope edits in `activity-document.ts`), which is on `builder/cover-designs`, not this branch | build-time risk — the build starts from cover-designs merged in (fleet group g-cover-designs); Phase 1 Task 1 confirms `ThemeSheet.swift` and `StockPhoto.swift` exist before any task |
| F9 | The editor hardcodes `.center` placement (`ActivitiesEditorScreen.swift:2717, 4115`) while the player honours `top` | resolved — D20 (anchor in page state) |
| F10 | Pass 1 changed contracts (SC2, the kind guard, weight snap); the cap leaves pass 2 unrun | build-time risk — the server phase's tests (§Testing server) settle them before the freeze; the d2m handover task restates D11–D20 in its request |
| F11 | `check_project_change` not run at audit — no d2m-channel tool in an audit sweep | build-time risk — the d2m handover task runs it first, in the main context (cover-designs precedent) |

## Plan

The plan, task by task: `docs/features/text-themes/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · Envelope `theme` on text and Bible, a shared `DESIGN_ID`, text object `themeOverrides`
- Phase 1 · Task 2 · Fixtures — Text Theme Samples lesson; freeze the contract
- Phase 2 · Task 3 · d2m handover — TextTheme catalogue, decorations, the Theme tool, page state
- Phase 3 · Task 4 · The tier engine — characters → tier → resolved styles and placement
- Phase 3 · Task 5 · The document's theme — accessors, apply a theme, Blank slate, re-resolve
- Phase 4 · Task 6 · The Themes sheet on a text page — gate, cards, apply, one save
- Phase 4 · Task 7 · Editing a themed page — overrides, re-resolve on text change, narrowed placement, Cancel
- Phase 4 · Task 8 · Themed pages draw everywhere — editor, Preview neighbours, player, rail thumbnail
