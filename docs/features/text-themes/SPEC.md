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
`verticalAnchor`[^1]. The edit bar's tools are colour · background · alignment · font · highlight ·
animation · actions[^2]. Production (read 2026-12-12): 269 text pages, all with one object; 161
empty, 59 ≤120 characters, 31 ≤350, 19 longer (max 767). cover-designs builds the ThemeSheet, the
starter photos and the design-id pattern this child reuses.

**Approaches considered.** Chosen: a stored theme id plus resolved styles written into the object,
re-resolved on every text change (PROGRAM P5). Rejected: stamping styles once at apply — adding text
later would leave a long note at display size. Rejected: one fixed size per theme — production text
runs from 20 to 770 characters.

[^1]: server/src/services/activity-document.ts:52-90
[^2]: iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:397

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | the document accepts `theme: {id}` for `text` (and `bible`, used by child 3) | §server |
| client | ⬜ | the web editors don't theme text pages; the member viewer (member-experience) renders from §Contract | — |
| iphone | ✅ | 25 text themes, the Theme button, the tier engine, restyle + re-layout on apply and on edit, controls narrowed on a themed page | §iphone |

**Sequencing:** server phase (schema, contract FREEZES) → iphone (d2m handover: the theme recipes and
decorations in the canvas renderer, the Theme button; container wiring) → walk.

**Backward compatibility:** `theme` is additive and passes through on old builds. A released build
draws the object's stored resolved styles and background, so it shows the themed text and
background without the decorations (PROGRAM P5).

**Blast radius:** rail thumbnails (ActivityThumbnail renders canvas objects): they show resolved
styles; decorations need the theme id (renderVersion bump). Lesson copy/export copy the document whole.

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
| D5 | Applying a theme | Sets `theme.id`; sets the document `background` to the theme's (solid colour; starter photo + wash via cover-designs' stock mechanism; colourised = photo + wash at the theme's opacity; gradients as `background.gradient` blobs approximating the proof's CSS gradient); resets every object's font, weight, colour, size, alignment to the theme's; places each object in the theme's zone (transform: x at the zone's left, width = zone width, scale 1, rotation 0; y from the tier's anchor; multiple objects stacked in order with the theme's gap); `verticalAnchor` follows the tier. Effects and animations are cleared | Luke 2026-12-12 (P3) |
| D6 | Blank slate | Clears `theme`, sets the background to white `#FFFFFF`, objects to sans 400, 18, `#111111`, left, at the default inset. Not a theme id that renders anything | Luke 2026-12-12 |
| D7 | Controls on a themed page | Font (family, size) and Colour stay, starting on the theme's values and stored as object overrides; a size override stops the tier from resizing that object. Alignment, Highlight and Actions stay (they are content, not styling). Moving, rotating, scaling, effects and animation are not offered while a theme is set. Choosing Blank slate brings every tool back | Luke 2026-12-12 (P2; the list assumed at spec) |
| D8 | Decorations | Drawn by the renderer from the theme id under the text (rule, side bar, frame, quote mark, ring, dots, ruled lines + margin, corners, cross, tab, split panel, arch window, card panel), positions in design units on the 393-wide reference, scaled to the device (cover-designs D14) | (assumed at spec) 2026-12-12 |
| D9 | Saved styles | On every save of a themed page the resolved font, weight, size, colour, alignment and transform are written into each object | Luke 2026-12-12 (P5) |
| D10 | An open theme catalogue | The server checks `theme.id` by form only (`^[a-z][a-z0-9-]{1,39}$`); the app's theme catalogue is the list and the sheet shows every theme the build knows. Adding a theme is app-only work. A build that doesn't know an id draws the page from its saved resolved styles and background (D9), without decorations, keeps the id, and selects no card. Rejected: a server list — every new theme would need a server deploy | Luke 2026-12-12 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| Activity document envelope `theme` | server | iphone, member viewer (member-experience) | existing activity save | `theme?: {id: string}` on kinds `text` and `bible`; `id` matches `^[a-z][a-z0-9-]{1,39}$` — the app owns the catalogue (D10) | stored as sent | 400 `theme.id` malformed |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | activity document `theme {id}` on `text` and `bible` (any well-formed id, D10) | additive | D2, D10 | ⬜ |

**Data plan:** additive JSON field, no migration; existing pages stay unthemed.

## server

- `activity-document.ts`: envelope `theme` per §Contract on `text` and `bible` — form-validated only, no id list (D10).

## iphone

- **d2m handover:** the canvas renderer draws a theme (background is the document's; decorations
  and the zone from the id); the edit bar gains the Theme button and narrows its tools per D7; the
  ThemeSheet gets text-page cards (a scaled live page).
- **Container:** the tier engine (pure: characters → tier → resolved styles + transforms), apply
  (D5), Blank slate (D6), re-resolve on text change, write-through on save (D9), rail thumbnail
  renderVersion bump.

## Testing

**server (vitest):** `theme` accepted with any well-formed id on `text` and `bible`; malformed ids 400; absent stays valid.

**iphone (XCTest):** tier thresholds at 120/121 and 350/351; resolved styles per tier for three
themes; apply resets styles and transforms; Blank slate; a size override pins the size; re-resolve
on text change; write-through values.

**The cross-app E2E walk** — iPhone on Local, Fixtures:
1. A text page with one short line → Theme → sheet shows Blank slate + 24 live previews → tap Paper → display size, centred.
2. Type until it passes 350 characters → reading size, top-anchored, no animation glitch.
3. Tap Glass card → photo with the frosted card; Font changes the face; Blank slate restores plain.
4. A page whose text was rotated by hand → apply a theme → straight, in the theme's place.
5. Preview swipes in and out of a themed page with its decorations drawn (house rule 2).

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
