# line-art-editing — d2m request reference: screens

Reference for the d2m handover of the **cover-editor** screen, the **activities-editor** screen (with **C-091 ActivityCanvas**) and the text-page host in **activities-player**. Companion: `docs/features/line-art-editing/d2m-components.md` (LineArtLayer, C-173 CoverPage, C-174 ThemeSheet, LineArtPickerSheet). Full spec: `docs/features/line-art-editing/SPEC.md`.

A page's placed drawings are `LineArtLayer.Item`s (id, name, w, h, strokes, color, tones, center and width in wu, rotation in degrees). The app owns the document; the screens are controlled (R-01): they draw what they are given and report edits through callbacks.

## What is asked

### Both editor screens — activities-editor (text pages) and cover-editor (covers)
Inputs gained (the names asked; the app's wiring adapts to what lands):
- `lineArt` — the page's drawings; `selectedLineArtID` — the selected drawing or nil; `lineArtToolEnabled` — false draws the Line art tool disabled (D24: the page holds 12); `designSwatches` — the first page of the Color palette (D10; empty = no such page).
- `Tool` gains `lineArt` (the bar's "Line art" tool, opens the picker — the app presents it) and `artwork` (a selected drawing's swap tool).
- activities-editor only: `neighbourLineArt` — the drawings of the neighbour pages drawn beside the current one in Preview.
- A value type `LineArtEdit` — `id` plus optional `x`, `y`, `width`, `rotation` (only what the gesture changed).
- Callbacks: `onLineArtSelect(id or nil)`, `onLineArtEdit(LineArtEdit)` — once, when a gesture ends, `onLineArtDelete(id)`, `onLineArtColor(hex)`.

Behaviour, in Edit mode:
- **Select (D5, D26).** A tap on a drawing's box selects it; a tap off it deselects. Text wins wherever a text's box and a drawing's box overlap; among drawings the one drawn last (topmost) wins. A one-finger drag that starts on an unselected drawing selects it and moves it, as text does. One object is selected at a time.
- **The selected look (D5).** A box around the drawing with 4 corner handles and 4 side handles, in the text handles' colour and weight. This is a new look: a selected text shows only two side width capsules today.
- **Move, resize, rotate (D6).** One-finger drag moves. Pinch, a corner handle or a side handle scales uniformly — proportions always kept. Width is clamped 40–880 wu. Two fingers rotate with text's rotation snapping: every 45°, engaging within 4°, releasing at 6°. The drawing's stroke weight does not change with size (LineArtLayer).
- **Snapping (D8).** Moving a drawing snaps with the §18 snap engine — same thresholds and hysteresis — to this closed list, drawing the guide while engaged: the page's vertical centre line (x = 220 wu); the page's horizontal centre line (half the page's drawn height — a new target); the page margins (x = 24 and 416 wu; on a text page the engine's existing top and bottom paddings; on a cover 24 wu from the top and bottom edges); the edges and centres of every text object's box (on a cover: the title block's, subtitle's and date line's frames, which C-173 publishes through `onTextFrames`); the edges and centres of every other drawing's box.
- **Delete (D7).** Text's drag-to-delete target, for drawings too, on both screens.
- **Placement lock (D23).** `placementLocked` (a themed text page) blocks text only. Drawings stay selectable, movable, resizable, rotatable and deletable on every text page.
- **Tools (D4, D12, D24).** The bar gains the Line art tool; it draws disabled while `lineArtToolEnabled` is false. While a drawing is selected the bar shows exactly two tools: Color and Artwork. No Reset among them.
- **Color (D9, D10).** Color opens C-094 TextColorPalette with `designSwatches` as page one (when not empty), then the existing `palettePages`. A tap on a design swatch resolves to that swatch's own hex (today a tap resolves only against the fixed presets) and calls `onLineArtColor`.
- **Layer (D7, D20).** The drawings are drawn with LineArtLayer between C-176 TextThemeDecorations and the texts (text page) and by C-173 (cover). Outside Edit — Preview, neighbour pages — a drawing takes no tap and takes or blocks no swipe.
- **Accessibility (D30).** In Edit a drawing is one element labelled "<name>, line art" with the button trait; activating it selects it. Outside Edit it is hidden.

### cover-editor — everything above is new here (F8)
The cover has only taps today: no drag, pinch or rotate, no delete target, no guides, no exposed text frames. It gains the canvas recognisers for drawings, the selected look, the delete target, the guides, the Line art tool and the selected drawing's Color and Artwork tools. A cover's texts stay unmovable. The existing Reset tool stays on the idle bar (what it does to line art is the app's).

### C-091 ActivityCanvas
Whatever the canvas needs to host the drawing layer between decorations and texts and the drawings' selected look, handles, delete target and guides.

### activities-player — the text-page host
The player's text page state gains `lineArt` and draws it with LineArtLayer between C-176's decorations and the texts, exactly as the editor's Preview draws it. Nothing is tappable. (Covers in the player draw through C-173.)

### Pure entry points (the app's tests call these)
- `ActivitiesEditorScreen.snapRotation(_ degrees: Double, engaged: Bool) -> Double` — 43, not engaged → 45; 40, not engaged → 40; 50, engaged → 45; 52, engaged → 52.
- `ActivitiesEditorScreen.lineArtWidth(from width: CGFloat, scale: CGFloat) -> CGFloat` — clamped 40–880: (200, 10) → 880; (200, 0.01) → 40; (200, 1.5) → 300.
- `ActivitiesEditorScreen.lineArtSnap(_ position: CGPoint, size: CGSize, rotation: Double, others: [CGRect], page: LineArtPage) -> (position: CGPoint, guides: [...])`, `LineArtPage` = `.text(height:)` or `.cover(height:)`. With a 200 × 100 box: (218, 476) on `.text(height: 956)` → (220, 478); x 158 with another box at x 60…180 → x 160 (left edges meet at 60); (300, 72) on `.cover(height: 900)` → y 74 (top edge on the 24 wu margin), guides not empty.
- `ActivitiesEditorScreen.lineArtSelectedTools` and `CoverEditorScreen.lineArtSelectedTools` — the two tools, Color then Artwork, in each screen's own Tool type.

## Renders asked for (one per state)
- activities-editor: an unthemed text page with one drawing, idle; the drawing selected (box, 8 handles, Color + Artwork on the bar); mid-drag with a centre guide engaged; the Line art tool disabled (12 drawings); a themed (placement-locked) page with a drawing selected; Color open with the design page first; Preview with a neighbour page carrying a drawing.
- cover-editor: a Summit cover idle (default drawing); the drawing selected; mid-drag with a guide to the title block; the delete target shown; Color open; a non-line-art design with a placed drawing.
- activities-player: a text page with two drawings under its text.

## Known stops this request must work through
- **F9:** the activities-editor screen has an open spec stop; C-174 ThemeSheet has an open build stop; C-176 TextThemeDecorations' build failed 2026-12-13; C-173 is a draft with no frozen snapshot.
- **F8:** the cover editor's gestures, selected state, delete target, guides and text frames are new design with no Figma frame — reference/spec-built.
A handback is worked through d2m; held renders are approved by the building agent (D31); the owner sees every changed view at the walk on the phone.

## The decisions that bind this request (SPEC §Decisions, verbatim rows)

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D4 | Edit mode's controls | A selected drawing shows exactly two tools on the editor's bar: Color and Artwork. No Reset. Rejected: a third Reset tool — the owner asked for two; Cancel (which reverts the page to the start of Edit — the editor has no undo) or re-picking the drawing covers it. | Luke 2026-12-14 |
| D5 | Select and move | In Edit, a tap on a drawing's box selects it (a box with 4 corner and 4 side handles — a new selected look, since text shows only two side width capsules today; d2m designs it with the text handles' colour and weight); a one-finger drag moves it; a tap off it deselects. A tap on text over a drawing selects the text (text is above, D7). Rejected: long-press to select — slower than text's tap. | Luke 2026-12-14 |
| D6 | Resize and rotate | Pinch, a corner handle or a side handle scales the drawing uniformly (proportions kept); two fingers rotate it with text's rotation snapping (every 45°, engaging within 4° and releasing at 6° — the editor's existing rule). Width is clamped 40–880 wu. The stroke stays 2 proof units (2 × 440/393 wu) at every size (`line-art.json` `stroke.width`). Rejected: side handles stretching one axis — objects distort; no rotation — inconsistent with text. | Luke 2026-12-14 |
| D7 | Layer and count | Line art always draws under every text and above the background and theme decorations; entries draw in array order (later on top). Up to 12 drawings per page. Delete is text's drag-to-delete target. No layer controls. Rejected: free layering with text — needs layer controls and can cover words. | Luke 2026-12-14 |
| D8 | Snapping | Moving a drawing snaps with the editor's §18 snap engine (same thresholds and hysteresis) to: the page's vertical centre line (x = 220 wu) and its horizontal centre line (half the page's drawn height — a new target the engine gains for line art); the page margins (x = 24 and 416 wu; on a text page the engine's existing top and bottom paddings; on a cover, 24 wu from the top and bottom edges); the edges and centres of every text object's box (covers: the title block's, subtitle's and date line's frames); and the edges and centres of every other drawing's box — drawing the guide while engaged. Rejected: snapping to the page only — the owner asked for alignment with other objects. | Luke 2026-12-14 |
| D9 | Color | Color opens C-094 TextColorPalette; a swatch or the well sets the drawing's `color` (tone 1). The library carries no tone colours (audit 2026-12-14: `line-art.json` marks Rainbow's strokes tone 2 and 3 but holds no colour for them), so a placed drawing is written without `tones`, and a tone-2 or tone-3 stroke with no colour of its own draws in `color` at its own opacity — the design proof's rule. `tones` stays in the document contract as optional (at most 2), unused by this build. Rejected: inventing band colours for Rainbow — no source for them; a tones column in the library — nothing to fill it. | (assumed at brainstorm) 2026-12-14; tones corrected auto (recommended) 2026-12-14 |
| D10 | The first swatch page | The first page is the design's own colours: on a cover, its line colour (line-art designs), title, subtitle and date-line colours, its solid/base colour and wash colour; on a text page, the theme's text colours, decoration colours and background colours — de-duplicated, in that order, up to 9, then padded with `#FFFFFF` and `#000000` if under 9. An unthemed text page has no such page. The editor's existing default pages (`palettePages`) follow. Rejected: hand-picked presets per design — 40+ designs to curate by hand. | (assumed at spec) 2026-12-14 |
| D12 | Adding line art | The text page control bar and the cover editor bar gain a Line art tool that opens the picker; the chosen drawing is placed centred on the visible page, selected — an `object` drawing 200 wu wide, an `edge` drawing 440 wu wide — in the first swatch page's first colour (D10), else `#FFFFFF`. Rejected: line art only through themes — pages without art could never add any. | Luke 2026-12-14 |
| D20 | Activities consistent outside Edit | Line art is drawn identically in Preview, the player, the editor's neighbour pages and every thumbnail, from the same drawing code; outside Edit it never takes a tap and never takes or blocks the Preview swipe. | (assumed at spec) 2026-12-14 |
| D23 | Line art on a themed text page | A text theme locks where its texts sit; it does not lock line art. On every text page, themed or not, a drawing can be added, selected, moved, resized, rotated, recoloured, swapped and deleted. Rejected: locking line art with the theme — the leader could not place art on most text pages. | auto (recommended) 2026-12-14 |
| D24 | The 13th drawing | While a page holds 12 drawings the Line art tool is shown disabled. Artwork (swap) still works. Rejected: an error after picking — the leader finds out too late. | auto (recommended) 2026-12-14 |
| D26 | Which thing a touch takes | Text wins over a drawing wherever their boxes overlap (D7); among drawings the one drawn last (topmost) wins. A one-finger drag that starts on an unselected drawing selects it and moves it, as text does. One object is selected at a time. | auto (recommended) 2026-12-14 |
| D30 | What a drawing says to VoiceOver | Outside Edit a drawing is hidden from accessibility, as cover line art is today. In Edit it is one element labelled with the drawing's name and "line art", with the button trait; activating it selects it. No VoiceOver actions for moving or scaling in this build (text has none either). | auto (recommended) 2026-12-14 |
| D31 | d2m renders under the fleet | When agents build this feature unattended, the d2m handover's held renders are approved by the building agent through d2m (`approve_project_change`) so the wiring can go on; the owner sees every changed view at the walk on the phone. Run step by step, the owner approves each render before wiring, as §iphone says. | auto (recommended) 2026-12-14 |

## Findings riding with this request (SPEC §Findings & risks, verbatim rows)

| # | Finding | Resolution |
|---|---|---|
| F8 | The cover editor has no gestures, delete target, guides or exposed text frames today; D5–D8 on covers are new d2m design, not an extension. | fixed in place — §iphone; build-time risk — settled by the cover-editor d2m handover task |
| F9 | d2m has open stops on views this feature changes: C-174 ThemeSheet (build stop), the activities-editor screen (spec stop), C-176 TextThemeDecorations (build failed 2026-12-13); C-173 is a draft with no frozen snapshot. | build-time risk — settled by the d2m handover task, which names these in its request; a handback is worked through d2m, per D31 |
