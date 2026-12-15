# theme-artwork — spec
> lg · ticket: none

## Idea

**Why.** line-art-editing made drawings selectable, but only the ones a leader places and the ones that come with six cover designs. The shapes a leader actually sees on most themed pages — Deep teal's ring, Horizon's circle, Forest's cross, the big quote mark — are painted by the theme and do nothing when tapped. To the owner they are the same thing: artwork on the page. They should behave the same way, on every kind of page that has a theme.

**What success looks like.** On the phone, in Edit, a leader taps the ring on a Deep teal text page, the circle on a Horizon cover or the cross on a themed Bible page and it selects: colour swatches and a "Change artwork" button appear, a drag moves it, a pinch resizes it, a tap outside lets go. The Line art tool shows two overlapping circles and is on the Bible page's bar as well. Flipping through themes never leaves the last theme's shape behind.

**In your words.** "It should be one of those icons that looks like two circles overlapping." → D1 · "tapping the artwork, which should bring up controls specifically for that icon along with a button to "Change artwork" that opens the modal. That way we can have color swatches to set the color of the artwork. I would also like to be able to drag the artwork around the page and resize by pinch and zooming (while it's in edit mode, tapping outside the artwork would dismiss the artwork edit mode)." → D2 · "This should work for any theme with artwork, not just covers." → D3, D4, D8

**The concept.** line-art-editing already has the mechanism: a cover design can name a library drawing and where it sits; the page shows that default until the leader first edits it, at which point the page keeps its own copy. This feature points that mechanism at every free-standing shape a cover design, a text theme or a Bible theme draws, and stops painting those shapes as decoration. Bible pages gain the line-art layer and tool they lacked. One new mark on a page's copy — "this is still the theme's untouched default" — lets a theme switch take the old shape away and bring the new one.

```mermaid
flowchart LR
  T[cover design / text theme / Bible theme] -- names --> D[default drawing + box + colour]
  D -- page has no lineArt --> P[drawn as artwork]
  P -- first edit --> C[copied into content.lineArt]
  C -- "still untouched (fromTheme)" --> S{theme switch}
  S -- untouched --> R[removed; new theme's default shows]
  S -- edited or placed --> K[kept as is]
```

**How it fits today.** A selected drawing already has its box and handles, drag, pinch, rotate, snapping, tap-off, a Color tool and an Artwork tool that opens the library picker[^1]. Drawings live in `content.lineArt[]` on cover and text documents; absent means "the design's default" on the six line-art covers and "none" everywhere else[^2]. The shapes this feature converts are painted in three places: cover designs Horizon, Halo and Evergreen[^3]; the text themes' ring, cross and quote decorations[^4]; the Bible themes' ring, cross and quote decorations[^5]. Bible pages take no line art[^6]. The glyph set has no overlapping-circles glyph[^7]. The library has 141 drawings and none of these five shapes as plain drawings[^8].

**Approaches considered.** *Built-in shapes become default drawings* (chosen): one mechanism, and everything line-art-editing built — selection, colour, swap, delete, the page's own copy — applies unchanged. *Make the painted decorations tappable in place* — rejected: a second selection mechanism beside line art, and "Change artwork" could not swap a painted shape for a library drawing.

[^1]: `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:3415`, `:5067`.
[^2]: line-art-editing D13, D14 (`docs/features/_archive/line-art-editing/SPEC.md`).
[^3]: `iphone/MakeReadyUI/CoverPage.swift:834`, `:850`, `:868`.
[^4]: `iphone/MakeReadyUI/TextThemeDecorations.swift:167`, `:184`, `:279`.
[^5]: `iphone/MakeReadyUI/FlowThemeStyle.swift:273`.
[^6]: line-art-editing D1; `server/src/services/activity-document.ts:304`.
[^7]: `iphone/MakeReadyUI/Glyph.swift`.
[^8]: `server/data/line-art.json`.

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Five drawings added to the line-art library file; the activity document accepts `content.lineArt` on Bible flow pages and an optional `fromTheme` on an entry. | §server |
| client | ⬜ | Nothing in `client/` reads, draws or re-saves an activity document's `content` (line-art-editing's audit, 2026-12-14); its member player uses the old step model. | — |
| iphone | ✅ | The Line art tool's glyph; the "Change artwork" label; Horizon, Halo and Evergreen covers, five text themes and the Bible themes with a ring, cross or quote mark draw that shape as artwork; Bible pages get the line-art layer, selection and tool; the theme-switch rule. | §iphone |

**Sequencing:** contract settled → server phase (library file, validation) verifies and the contract freezes → iphone phase builds against it → the walk on the phone.

**Backward compatibility:** every change to the document is additive. A released build (2.3.1 and older) ignores `content.lineArt` and keeps it when it saves, and it goes on painting each theme's shape where it always was — also when the leader moved, recoloured, swapped or deleted it in a newer build. That is the limit line-art covers already have. A document no newer build has edited has no `lineArt`, and a newer build draws its theme's default shape in the same place, so nothing moves on update.

**Blast radius:** activity documents of kind `cover`, `text` and `bible` (validation, `contentHash`, size); the editor, Preview, the player, the rails and thumbnails (they draw all three kinds); the theme and design cards; the lesson-covers backfill and the fixtures (both write themed pages with no `lineArt`, which D5 makes the default shape).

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

Everything line-art-editing ruled still holds except where a row below says it supersedes one.

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D1 | The Line art tool's icon | The Line art tool on the cover bar, the text page bar and the Bible page bar (D8) draws a two-overlapping-circles glyph — lucide `blend`, added to the glyph set as `blend`. The pencil is no longer used for it. Rejected: the pencil — it reads as "edit". | Luke 2026-12-14 (glyph name assumed at spec) |
| D2 | A selected drawing's controls | A tap on a drawing selects it; it never opens the picker directly. The selected drawing's two tools stay Color and the swap tool; the swap tool's label and accessibility label become "Change artwork" (today "Artwork"), on every bar that shows it. Move, pinch, rotate, snapping and tap-off are line-art-editing's D5, D6, D8 unchanged. Rejected: a tap on a cover's drawing opening the picker at once — the owner replaced it in the same message with select-then-button. | Luke 2026-12-14 |
| D3 | Where it applies | Covers, text pages and Bible flow pages. Supersedes line-art-editing D1 for Bible pages (D8). | Luke 2026-12-14 |
| D4 | Which built-in shapes become artwork | A closed list. Covers: Horizon's circle with its horizon line, Halo's double ring, Evergreen's cross. Text themes: the `ring` decoration (Coral, Deep teal), `cross` (Forest), `quote` (Blush, Wine). Bible themes: the `ring`, `cross` and `quote` decorations. Everything else a design or theme paints stays fixed and untappable: frames, corner marks, rules, side bars, tabs, panels, splits, bands, dots, ruled lines, pills, numerals and photo windows (Window's arch, Arch, Porthole, Polaroid). Rejected: dots and numerals too — a numeral is text; every ornament — a dragged frame no longer wraps the text. | Luke 2026-12-14 |
| D5 | How a built-in shape is drawn and stored | Each design or theme in D4 names a default drawing: a bundled copy of a library drawing (D6), its box (centre, width, rotation 0) and its colour, chosen so the page looks as it does today (D7). While the page's `content.lineArt` is absent the default is drawn as artwork; the design or theme no longer paints the shape. The first edit of that drawing — move, resize, rotate, recolour, swap, delete — or the first drawing placed beside it writes `content.lineArt`; `[]` means none. This extends line-art-editing D13 and D14 from six cover designs to D4's list, and supersedes D14's last sentence: on a text or Bible page whose theme has a default drawing, absent means that default. Rejected: a separate "selectable decoration" kind — two mechanisms for one behaviour. | recon 2026-12-14 (assumed at brainstorm) |
| D6 | The five library drawings | `server/data/line-art.json` gains five `object` drawings, in the file's format and stroke rule: `ring` (one circle), `rings` (two concentric circles, the inner at opacity 0.5), `horizon` (a circle with a line through it at 62 % of its height, the line 120 design units wider than the circle), `quote` (one opening double quotation mark, as filled shapes), `plain-cross` (a vertical and a crossbar at 30 % of the height, 28 : 42). Tags are added so each is found by search. The existing `cross` is left as it is. Rejected: bundling the shapes in the app only — after "Change artwork" a leader could never pick the ring again. | (assumed at spec) 2026-12-14 |
| D7 | What "looks as it does today" means | For each D4 shape the default's box and colour put the drawing where the shape is painted today, at the same size and colour, and the bundled copy's strokes carry the opacity the theme paints at (ring 0.6, quote 0.22, the others 1). Two differences are accepted: every line is the library's 2-proof-unit stroke, so Halo's inner ring (1 unit today) draws at 2; and the quote mark is the library drawing, not the typeface's glyph. A text theme's ring keeps running off the page's right edge, clipped by the page. | (assumed at spec) 2026-12-14 |
| D8 | Bible pages | A `bible` document with flow content carries `content.lineArt` with the same entry shape, 12-entry cap and rules as text pages. Drawings are positioned in the page's own 440-wide space measured from the page's top-left corner and scroll with the passage. They draw above the theme's background, split, band, decorations and panel, and under every block. The Bible page's bar gets the Line art tool (disabled at 12) and a selected drawing's Color and "Change artwork" tools. A legacy canvas Bible page takes no line art. Rejected: built-in shapes only on Bible pages — a deleted shape could only return by re-picking the theme. | Luke 2026-12-14 |
| D9 | Touches on a Bible page | A Bible page scrolls, so: a tap on a drawing's box selects it, unless a block is under the finger (blocks win, as text wins on a canvas); a drag moves a drawing only when that drawing is already selected; a drag that starts on an unselected drawing scrolls the page. Pinch and rotate act on the selected drawing. A tap anywhere else deselects. Covers and text pages keep line-art-editing D26 (a drag on an unselected drawing selects and moves it). Rejected: D26 on Bible pages — a 300-unit ring would swallow most scroll gestures. | (assumed at spec) 2026-12-14 |
| D10 | A drawing below the end of a Bible page | Drawings are clipped to the page. One that lies wholly below the page's bottom after the passage shrinks is kept in the document, not drawn, and returns when the page grows. While dragging, a drawing's centre is held inside the page. | (assumed at spec) 2026-12-14 |
| D11 | Marking an untouched default | When a default drawing is written into `content.lineArt` only because something else forced the array to exist (another drawing was placed, or another drawing was edited), its entry carries `fromTheme: "<design or theme id>"`. Any edit to that entry — move, resize, rotate, recolour, swap — removes `fromTheme`. An entry the leader placed never has it. | (assumed at spec) 2026-12-14 |
| D12 | Switching design or theme | On picking another cover design, text theme or Bible theme, Blank slate included: every entry with `fromTheme` is removed; every other entry is kept exactly as it is. If no entry remains, `content.lineArt` is removed (absent), so the new theme's default shows (D5). If entries remain and the new theme has a default drawing, that default is appended with `fromTheme` — unless the page already holds 12. Picking the theme the page already has does the same, which restores a deleted shape. Supersedes line-art-editing D15, including for the six line-art covers. Rejected: always keep — the first theme's shape follows the page through every switch; always replace — a shape the leader moved or recoloured is lost. | Luke 2026-12-14 |
| D13 | The first colour page | A built-in shape's Color tool opens on the design's own colours first, as line-art-editing D10 rules for every drawing; the shape's own colour is among them. | (assumed at spec) 2026-12-14 |
| D14 | Cards | The cover design cards, text theme cards and Bible theme cards show each design or theme with its default drawing and without the page's placed drawings (line-art-editing D29, extended to Bible theme cards). | (assumed at spec) 2026-12-14 |
| D15 | Outside Edit | In Preview, the player, the editor's neighbour pages and every thumbnail, drawings on all three page kinds are drawn by the same code as in Edit, never take a tap, and never take or block the Preview swipe or a Bible page's scroll. | (assumed at spec) 2026-12-14 |
| D16 | The cover's Reset and a page's Cancel | Reset on a cover still removes `content.lineArt`, so Horizon, Halo and Evergreen show their default shape again. Cancel in Edit restores the page as it was when Edit began, line art included. Both are existing behaviour that now reaches the new shapes. | (assumed at spec) 2026-12-14 |
| D17 | What the server checks | `content.lineArt` is validated on `cover`, `text` (canvas) and `bible` (flow) documents with line-art-editing D28's entry rules. `fromTheme`, when present, is a string of 1–40 characters; the server never checks it against a catalogue. Other kinds and a canvas Bible page keep whatever they send unvalidated, as today. | (assumed at spec) 2026-12-14 |
| D18 | Thumbnails | `ActivityThumbnail.renderVersion` goes up by one: Halo covers and quote-mark themes change by a few pixels where no document does. | (assumed at spec) 2026-12-14 |
| D19 | d2m renders under the fleet | As line-art-editing D31: when agents build this unattended, the building agent approves the d2m handover's held renders so wiring can go on, and the owner sees every changed view at the walk. | (assumed at spec) 2026-12-14 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `content.lineArt[]` on `cover`, `text` (canvas) and `bible` (flow) documents (D8, D11, D17) | server (validates, stores) | iphone (editor, Preview, player, thumbnails) | — | entry as line-art-editing's — `{ id, artKey, name, kind, w, h, strokes, color, tones?, transform: { x, y, width, rotation } }` — plus optional `fromTheme: string` (1–40). On a Bible flow page `x, y` is the box centre from the page's top-left, in wu (page 440 wide) | stored exactly as sent | 400 VALIDATION (shape, the 12-entry and stroke limits, `fromTheme` length), 413 TOO_LARGE |
| `GET /api/line-art` | server | iphone (Artwork picker) | leader session or API key | unchanged | unchanged shape; the list now includes `ring`, `rings`, `horizon`, `quote`, `plain-cross` (D6) | 401, 500 |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | activity document `content.lineArt` — now also validated on `bible` flow content | document | Bible pages carry line art (D8) | planned — validation only, no migration |
| SC2 | ADD | activity document `content.lineArt[].fromTheme` (optional string) | document | marks an untouched default (D11) | planned — validation only, no migration |

**Data plan:** no table changes and no migration. The five drawings reach `line_art` through the existing sync (`npm run data:line-art`, and every server boot). No stored document is rewritten: a themed page with no `lineArt` shows its theme's default shape where the shape is painted today (D5, D7).

## server

- `server/data/line-art.json`: the five drawings of D6, generated with the library's drawing source (`docs/features/lesson-themes/line-art-src/`) and checked on its contact sheet; the docs copy and the design proof's count stay in step with the file.
- `services/activity-document.ts`: `lineArt` on Bible flow content (SC1), with the entry schema gaining optional `fromTheme` (SC2, D17). Accept or reject only — no defaults, transforms or clamps.
- No route, table or script changes; the boot sync and `GET /api/line-art` pick the new drawings up as they are.

## iphone

d2m-built views (everything under `iphone/MakeReadyUI/`) change through `request_project_change` (handover), with reference docs committed in this folder, each render approved before wiring (under the fleet: D19):
- **Glyph set** — `blend` added (D1); the Line art tool draws it on all three bars.
- **activities-editor screen** — the swap tool's label "Change artwork" (D2). Bible flow pages: the line-art layer between the theme layers and the blocks (D8), the selected state (box, 8 handles), the recognisers of D9, the drag-to-delete target, snapping to the page's centre lines, its margins and the blocks' frames with drawn guides, the Line art tool on the Bible bar (disabled at 12), and the selected drawing's Color and "Change artwork" tools.
- **C-173 CoverPage** — Horizon, Halo and Evergreen stop painting their shape; their `CoverDesign` names a default drawing, its box, its bundled copy and its colour, as the six line-art designs do (D5, D7). Their text layouts are unchanged.
- **C-176 TextThemeDecorations** and **TextTheme** — the `ring`, `cross` and `quote` decorations are no longer painted; each theme that has one names its default drawing instead (D5, D7). Every other decoration is unchanged.
- **FlowThemeLayers / FlowThemeStyle** — the `ring`, `cross` and `quote` decorations are no longer painted; the style names the default drawing instead (D5, D7).
- **Line-art layer** — unchanged as a component; gains its Bible hosts: the editor (Edit, Preview, neighbours), `ActivitiesPlayerScreen`, `ActivityThumbnail`, and the Bible theme card (D14, D15).
- **cover-editor screen** — the "Change artwork" label; nothing else (covers already select drawings).

App code (`iphone/MakeReady/`):
- `ActivityDocument.lineArt` reads and path-writes `content.lineArt` on Bible flow documents too; `LineArtPlacement` gains `fromTheme`.
- Default drawings: the tables that give each D4 design or theme its default (Bible themes in `BibleThemeCatalog`), and the one resolver "what line art does this page draw" used by the mappers of all three kinds (D5).
- `ActivitiesEditorContainer`, `ActivitiesEditorMapper`, `CoverEditModel`, `TextThemeDocument`, `BibleTheming`: materialising a default with `fromTheme` (D11), clearing it on edit, the switch rule in every apply path and Blank slate (D12), Bible page selection, transform writes, add, swap, delete and colour (D8–D10), the first colour page (D13).
- `ActivityViewerMapper` fills the Bible page state's line art; `ActivityThumbnail.renderVersion` + 1 (D18).

House rule (every activity behaves the same outside Edit): D15 states it for line art on all three kinds; nothing here changes Preview swipe, full-screen placement, scrolling of a short page, the chips rail, header Done or what a tap opens.

## Testing

**server (vitest)** — a Bible flow document with valid `lineArt` is accepted and stored as sent; one with 13 entries, a bad stroke or a 41-character `fromTheme` is rejected with VALIDATION; a canvas Bible document's `lineArt` is not validated; `fromTheme` round-trips on cover and text documents; the library file parses and contains the five drawings with unique keys; the sync adds them.

**iphone (XCTest)** — for every design and theme in D4: with no `lineArt` the page state carries its default drawing at the box D7 gives; with `lineArt: []` it carries none. Editing a default writes it without `fromTheme`; placing a second drawing writes the default with `fromTheme` (D11); editing that entry clears it. The switch rule's cases (D12): untouched only → absent; untouched + placed → placed kept, new default appended with `fromTheme`; edited default → kept; at 12 → no append; re-picking the same theme after a delete restores the shape. A Bible page's drawing writes its transform in page space and survives a passage change (D10). The swap tool's label is "Change artwork"; the Line art tool is present on the Bible bar and disabled at 12. No text theme, Bible theme or cover in D4 paints its old decoration (the decoration list each view draws no longer contains it).

**The one walk** — the owner, on the phone against Local:
1. A text page on Deep teal: tap the ring → it selects; drag, pinch, change its colour, "Change artwork" to another drawing, tap outside. Cancel restores it.
2. Switch that page to Forest without touching the ring: the ring goes, the cross appears. Move the cross, switch to Paper: the cross stays where it was put.
3. A cover on Horizon, Halo, then Evergreen: each shape selects and edits the same way; Reset brings it back.
4. A Bible page on a theme with a ring: select it, move it; scrolling the page by dragging over the unselected ring still scrolls. Add a drawing with the Line art tool; delete one by dragging to the delete target.
5. The Line art tool shows two overlapping circles on all three bars.
6. Preview and the player show every edited page as it was left; lesson thumbnails match.
7. Wine or Blush: the quote mark still looks right in its place.

## Out of scope

- Making frames, rules, panels, dots, numerals or photo windows movable (D4).
- New tools on a selected drawing (opacity, layering, flip) — still two: Color and Change artwork.
- Line art on poll, write, video or YouTube pages, or on legacy canvas Bible pages.
- The web client and the member player.
- Growing the library beyond the five drawings D6 names (the owner's 500-drawing library continues separately).
- Rewriting stored documents; a released build's view of edited shapes (see Backward compatibility).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
