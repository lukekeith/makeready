# line-art-editing — d2m request reference: components

Reference for the d2m handover of **C-173 CoverPage**, **C-174 ThemeSheet** and the two components this request mints: **LineArtLayer** and **LineArtPickerSheet**. Full spec: `docs/features/line-art-editing/SPEC.md` (same branch). The server contract is frozen; the drawing shape below is that contract's.

## What is asked

### LineArtLayer (new) — the one drawing view
- Draws `items` in array order (later on top) in a 440-wu-wide space, top-anchored.
- `LineArtLayer.Item`: `id: String`, `name: String`, `w: Double`, `h: Double` (the drawing's own viewBox), `strokes: [Stroke]`, `color: String` (`#RRGGBB`, tone 1), `tones: [String]` (0–2 hex, optional colours for tone 2 and 3), `center: CGPoint` and `width: CGFloat` (wu; height = `width × h / w`), `rotation: Double` (degrees).
- `Stroke`: `d: String` (SVG path data in the drawing's `w × h` space), `tone: Int?` (1, 2 or 3; absent = 1), `opacity: Double?` (0–1; absent = 1), `dash: [Double]?`, `fill: Bool?` (`true` = filled in the stroke's colour, else stroked).
- Stroke width: 2 proof units = `2 × 440/393` wu **at every size** — the strokes scale into the box, the line weight does not (D6).
- Tone rule (D9): a tone-2 or tone-3 stroke with no colour in `tones` draws in `color` at its own opacity.
- Outside Edit it is hidden from accessibility, takes no tap and blocks no swipe (D20, D30). The Edit-mode selected look and gestures belong to the screens' request, not to this component.
- Used by C-173 on covers and, in the screens' request, by the text-page hosts between C-176's decorations and the texts. Never in `TextThemeCard` (D29).

### C-173 CoverPage
- `CoverPage.State` gains `lineArt: [LineArtLayer.Item]`, default empty. The page draws exactly `State.lineArt` with LineArtLayer — under every text, above the background and decorations, array order, measured from the page's top-left corner, 440 wu wide, top-anchored (D7, D22) — **in place of** the private `LineArt.of(theme)` strokes.
- The text-block placement the private `LineArt` also carries today (top / bottom / left, left-aligned or centred) stays with the design.
- `CoverDesign` gains:
  - `lineArt` — nil except for the six line-art designs; for those, `artKey: String` and `item: LineArtLayer.Item`: a **bundled copy** of the library drawing (from `server/data/line-art.json`, the entry whose `id` is the key) in its default box — the box that lands where that design's strokes are drawn today — `rotation` 0, `color` = the design's line colour (D13, D14). Mapping: summit → `mountain`, stillwaters → `waves`, pathway → `trail`, doorway → `doorway`, vine → `vine`, northstar → `star`.
  - `lineColor: String?` — the design's line colour as `#RRGGBB`, readable (D10).
- `CoverPage` gains `onTextFrames` — in `editor` mode it publishes the frames of the title block, the subtitle and the date line, in wu, for snapping (D8).
- Design cards draw the design alone; a line-art design's card shows its default drawing (D29).
- F1: the library's v10 drawings may differ slightly from today's `LineArt.of` strokes; the library's are the newer design and win.

### C-174 ThemeSheet
- The grabber-and-Done header becomes a page-header row: **Cancel** (leading) · title (centred) · **Select** (trailing). Titles passed by the caller: "Cover themes", "Text activity themes", "Bible activity themes", "Line art".
- Inputs: `markedID` (the card showing the selected ring, optional), `selectEnabled: Bool`, `onMark(id)`, `onSelect()`, `onCancel()`. **The Done header and `onDone` are removed.**
- A tap on a card only marks it (`onMark`); nothing else. Select calls `onSelect`. Cancel, a drag down past the threshold, a tap on the dim and escape all call `onCancel`. Select draws disabled while `selectEnabled` is false (D21).

### LineArtPickerSheet (new, built from C-174 ThemeSheet)
- D21's header with the title "Line art"; below it a search field and one sideways-scrolling `HorizontalRail` of tag chips (one active at a time; tapping the active one clears it); then a 3-column grid of drawings, each drawn with LineArtLayer's drawing code in the page's line colour on the page's ground (D11).
- `State`: `phase` (`loading` · `ready` · `noMatch` · `failed`), `search: String`, `tags: [String]`, `activeTag: String?`, `items` (id, name, the drawing, colour, ground), `markedID: String?`.
- Callbacks: `onSearch(String)`, `onTag(String?)`, `onMark(id)`, `onSelect()`, `onCancel()`, `onRetry()`.
- States: `loading` — the grid's placeholder cells; `noMatch` — "No line art matches"; `failed` — a message with Retry, Select disabled; `ready` with nothing marked — Select disabled.

## Renders asked for (one per state)
- LineArtLayer: one `object` drawing; one `edge` drawing at 440 wu; a rotated drawing; a drawing with tone-2/3 strokes and no `tones` (Rainbow); two overlapping drawings (array order).
- C-173: each of the six line-art designs with its default drawing; a non-line-art design with one placed drawing; a line-art design with `lineArt` empty (none drawn); `editor` mode.
- C-174: header with Select enabled and a marked card; Select disabled with nothing marked; each of the three theme titles.
- LineArtPickerSheet: `loading`, `ready` (nothing marked), `ready` (one marked, a tag active, search text), `noMatch`, `failed`.

## Known stops this request must work through (F9)
- **C-174 ThemeSheet** has an open build stop.
- **C-173 CoverPage** is a draft with no frozen snapshot — it is reference/spec-built; no Figma snapshot exists for it or for the two new components.
- **C-176 TextThemeDecorations**' build failed on 2026-12-13.
A handback is worked through d2m; held renders are approved by the building agent (D31); the owner sees every changed view at the walk on the phone.

## The decisions that bind this request (SPEC §Decisions, verbatim rows)

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D6 | Resize and rotate | Pinch, a corner handle or a side handle scales the drawing uniformly (proportions kept); two fingers rotate it with text's rotation snapping (every 45°, engaging within 4° and releasing at 6° — the editor's existing rule). Width is clamped 40–880 wu. The stroke stays 2 proof units (2 × 440/393 wu) at every size (`line-art.json` `stroke.width`). Rejected: side handles stretching one axis — objects distort; no rotation — inconsistent with text. | Luke 2026-12-14 |
| D7 | Layer and count | Line art always draws under every text and above the background and theme decorations; entries draw in array order (later on top). Up to 12 drawings per page. Delete is text's drag-to-delete target. No layer controls. Rejected: free layering with text — needs layer controls and can cover words. | Luke 2026-12-14 |
| D9 | Color | Color opens C-094 TextColorPalette; a swatch or the well sets the drawing's `color` (tone 1). The library carries no tone colours (audit 2026-12-14: `line-art.json` marks Rainbow's strokes tone 2 and 3 but holds no colour for them), so a placed drawing is written without `tones`, and a tone-2 or tone-3 stroke with no colour of its own draws in `color` at its own opacity — the design proof's rule. `tones` stays in the document contract as optional (at most 2), unused by this build. Rejected: inventing band colours for Rainbow — no source for them; a tones column in the library — nothing to fill it. | (assumed at brainstorm) 2026-12-14; tones corrected auto (recommended) 2026-12-14 |
| D11 | The Artwork picker | Add (D12) and Artwork open one sheet built like C-174 ThemeSheet: a search field and a row of tag chips at the top (one sideways-scrolling `HorizontalRail`; the library's distinct tags, most-used first, then A–Z; one chip active at a time, tapping it again clears it), then a 3-column grid of every library drawing drawn in the page's line colour on the page's ground, under D21's header. Search matches name and tags (case-insensitive substring); a tag chip filters to drawings carrying it; both combine. Picking from Artwork swaps the drawing in place, keeping centre, width and rotation (height follows the new drawing's ratio) and colour; picking from Add places a new one (D12). States: loading (the grid's placeholder cells) while the library is fetched; "No line art matches" when search and tag leave nothing; on a failed load with nothing in memory, a message with Retry (Select stays disabled). The sheet is shown through the editor's existing theme-sheet presentation slot (`ThemeSheetPresentation`), like the three theme sheets — not a typed Route; that precedent is kept on purpose. Rejected: reusing the Backgrounds photo grid — photos and line drawings read differently; Backgrounds' single Tags chip that opens a menu — one more tap per filter. | Luke 2026-12-14 |
| D13 | Line-art cover designs | Each of the six line-art designs names a library drawing and its default box (centre, width, rotation 0, colour = the design's line colour) — the design proof v10 mapping: summit → `mountain`, stillwaters → `waves`, pathway → `trail`, doorway → `doorway`, vine → `vine`, northstar → `star`. `LineArt.of(theme)` is replaced by drawing that entry. | Luke 2026-12-14 |
| D14 | Absent vs empty | A cover whose design is a line-art design and whose `content.lineArt` is absent draws the design's default drawing (D13) from a copy bundled with the design — what released builds draw. The first edit of any kind to that drawing writes it into `content.lineArt`. `lineArt: []` means no line art (deleted). On a text page, absent and `[]` both mean none. | (assumed at spec) 2026-12-14 |
| D20 | Activities consistent outside Edit | Line art is drawn identically in Preview, the player, the editor's neighbour pages and every thumbnail, from the same drawing code; outside Edit it never takes a tap and never takes or blocks the Preview swipe. | (assumed at spec) 2026-12-14 |
| D21 | Picker sheet header and selection | Every picker sheet built on C-174 ThemeSheet — the cover design sheet, the text theme sheet, the Bible theme sheet and the line-art picker (D11) — replaces its grabber-and-Done header with a page-header row: Cancel (leading) · title (centred) · Select (trailing). Titles: "Cover themes", "Text activity themes", "Bible activity themes", "Line art". Tapping a card only marks it (the selected ring); nothing on the page changes. Select applies the marked card and closes; Cancel, a drag down past the threshold and a tap on the dim close without changing anything. Select is disabled while nothing is marked (the line-art Add flow); in Artwork and the theme sheets the current one starts marked, so Select with it unchanged just closes; a text page with no theme (or one the app does not know) starts with nothing marked, so Select starts disabled. The text sheet's Blank slate card is marked like any other and applied on Select. The text theme sheet's open-the-empty-box-for-typing (text-edit-in-place) happens after Select only. Rejected: tap previews live with Cancel reverting — the sheet covers most of the page, so the preview is hidden. | Luke 2026-12-14 |
| D22 | Where a drawing's box is measured from | `transform.x, y` is the box centre in wu. On a text page it is in the same 440 × 956 space text objects use, placed as the page places them. On a cover it is measured from the page's top-left corner (440 wu wide, top-anchored) — the space the cover's line art is drawn in today, so the six designs' default drawings land where they do now. A cover's texts are anchored to the top or bottom edge, so on a shorter phone a drawing keeps its distance from the top while a bottom-anchored title moves up; accepted, as today's cover art already behaves this way. Rejected: anchoring a cover drawing to the title block — the title's height changes with its text. | auto (recommended) 2026-12-14 |
| D29 | Design and theme cards | The cards in the cover design sheet and the text theme sheet keep showing the design or theme on its own, without the page's placed drawings; a line-art design's card shows its default drawing. | auto (recommended) 2026-12-14 |
| D30 | What a drawing says to VoiceOver | Outside Edit a drawing is hidden from accessibility, as cover line art is today. In Edit it is one element labelled with the drawing's name and "line art", with the button trait; activating it selects it. No VoiceOver actions for moving or scaling in this build (text has none either). | auto (recommended) 2026-12-14 |
| D31 | d2m renders under the fleet | When agents build this feature unattended, the d2m handover's held renders are approved by the building agent through d2m (`approve_project_change`) so the wiring can go on; the owner sees every changed view at the walk on the phone. Run step by step, the owner approves each render before wiring, as §iphone says. | auto (recommended) 2026-12-14 |

## Findings riding with this request (SPEC §Findings & risks, verbatim rows)

| # | Finding | Resolution |
|---|---|---|
| F1 | The six line-art designs' current drawings (`LineArt.of`) and the library's v10 drawings may differ slightly; D13/D14 switch covers to the library's. | accepted — the owner's library is the newer design; the walk checks the six covers |
| F9 | d2m has open stops on views this feature changes: C-174 ThemeSheet (build stop), the activities-editor screen (spec stop), C-176 TextThemeDecorations (build failed 2026-12-13); C-173 is a draft with no frozen snapshot. | build-time risk — settled by the d2m handover task, which names these in its request; a handback is worked through d2m, per D31 |
