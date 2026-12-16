# theme-artwork — d2m request reference: a Bible page's line art on the editor and the player, the glyph and the label

Reference for the d2m handover of the **activities-editor**, **activities-player** and **cover-editor** screens. Full spec: `docs/features/theme-artwork/SPEC.md` (same branch). The server contract is frozen (2026-12-14): a Bible flow document carries `content.lineArt[]` with the same entry shape as text pages, `x, y` the box centre in the flow content's own space (440 wide, origin at its top-left, the space of the blocks' frames), in wu.

The idea in one line: Bible pages gain the line-art layer, selection and tool that text pages already have, the Line art tool draws a two-overlapping-circles glyph on every bar, and the swap tool reads "Change artwork". The components request (`d2m-components.md`) already made each theme's ring, cross and quote mark a default drawing; this request is what lets a leader touch them on a Bible page.

## What is asked

### Glyph library (with the activities-editor request)
- Add **`blend`** — lucide's `blend` (two overlapping circles) — so `GlyphName.blend` exists. **`pencil` stays**: the memo and video Rename actions and `VideoEditorLayerToolbar` use it (D1).
- The Line art tool's glyph becomes `.blend` on **both** editors: `ActivitiesEditorScreen` (today `case .lineArt: return .pencil`, the text bar and the Bible bar) and `CoverEditorScreen` (today `case .lineArt: return .pencil`, the cover bar).

### The swap tool's label (both editors)
- `toolLabel(.artwork)` reads **"Change artwork"** (today "Artwork") in `ActivitiesEditorScreen` and `CoverEditorScreen`, and its accessibility label with it (D2). Expose `toolLabel(_:)` on both screens as a static so a test can pin it. Nothing else about the two tools changes: a selected drawing still has exactly Color and Change artwork.

### activities-editor — a Bible page's line art (D8, D9, D10, D21)
The block page already receives `State.lineArt`, `neighbourLineArt`, `selectedLineArtID`, `lineArtToolEnabled`, `designSwatches` and the callbacks `onLineArtSelect`, `onLineArtEdit`, `onLineArtDelete`, `onLineArtColor` for text pages. On a **Bible (block) page** they behave as on a text page, with `LineArtEdit`'s `x`, `y` in **content space**:

- **The layer.** The line-art layer (C-179) sits **inside the page's content**, after `FlowThemeLayers` and before the block stack, clipped to the page's height — in Edit, Preview, the neighbour pages (`neighbourLineArt`) and the swipe. The canvas's own `lineArt` input stays empty for a block page: passed there it would draw under the theme's split, band and panel (F9).
- **The selected look** is the box with 8 handles text pages have (D8). How it looks over a block is new design (F12): settle it here.
- **A tap in Edit** (D21): within 16 wu of any stroke of a drawing, or inside one of its filled shapes — measured on the drawing as drawn, its box, width and rotation applied — selects that drawing, topmost first, **also over a block**. Otherwise a tap on a block does what it does today. Otherwise a tap inside a drawing's box selects it. Otherwise it is empty.
- **An empty tap** with a drawing selected only deselects — `onLineArtSelect(nil)` — and **adds no block** (today an empty tap adds one). While a block is being typed or highlighted, the first tap only ends that (D9).
- **A drag** moves a drawing only when it is the **selected** one, and then it and its handles win over a block. A drag that starts on an **unselected** drawing scrolls the page (D9).
- **While a drawing is selected** one finger off it scrolls the page; two fingers pinch and rotate the drawing without scrolling (D9).
- **A drawing's gesture** puts the page in its manipulating mode, so the drag-to-delete target shows and the page auto-scrolls at its edges, as moving text does (D9).
- **Snapping** with drawn guides (D9): the page's vertical centre line x = 220, the side margins (the page's padding in from each edge: `padding` and `440 − padding`), and the edges and centres of every block's frame and every other drawing's box. **No horizontal page-centre line** (the page scrolls). Add the snap engine's page case `LineArtPage.bible(height:padding:)` beside `.text` and `.cover`.
- **While dragging**, a drawing's centre stays inside 0…440 and 0…the page's height. A drawing **never changes the page's height or its scrolling**: the page's height is its blocks', at least 956 (D10).
- **The Bible bar** (`State.bibleTools`): the Line art tool right after Background — `[.theme?] .background, .lineArt, .add, …` — drawn disabled while `lineArtToolEnabled` is false (12 drawings). While `selectedLineArtID` is set the bar shows the selected drawing's tools (`lineArtSelectedTools`: Color, Change artwork) **in place of** the Bible tools. How they fit the Bible bar is new design (F12): settle it here.
- **Outside Edit** (D15): a drawing takes no tap and never takes or blocks the Preview swipe or the page's scroll.

**Pure entry points** (so the app's tests can pin the rules):
- `LineArtEditing.strokeHit(_ point: CGPoint, item: LineArtLayer.Item, tolerance: CGFloat) -> Bool` — the point (content space, wu) is within `tolerance` of any stroke of `item` as drawn, or inside one of its filled shapes.
- `ActivitiesEditorScreen.bibleTap(at: CGPoint, lineArt: [LineArtLayer.Item], blockFrames: [CGRect]) -> BibleTap` — `lineArt` in drawing order, frames in content space; returns `.drawing(id)`, `.block(index)` or `.empty` by D21.
- `LineArtPage.bible(height: CGFloat, padding: CGFloat)` — the snap engine's Bible case; `ActivitiesEditorScreen.lineArtSnap` (or `LineArtEditing.lineArtSnap`) takes it.
- `ActivitiesEditorScreen.toolLabel(_:)` and `CoverEditorScreen.toolLabel(_:)` — static.
- `ActivitiesEditorScreen.State.biblePageFixture()` — a Bible block page state for tests (any shape d2m prefers; the test reads only `bibleTools`).

### activities-player — a Bible page's line art (D8, D15)
- The page state's `lineArt` is drawn on a flow (Bible) page: the same C-179 layer, inside the page's content, after `FlowThemeLayers` and before the blocks, clipped to the page. It takes no tap and never blocks the swipe or the scroll.

### cover-editor
- Only the two items above: the Line art tool's glyph `.blend` and the swap tool's label "Change artwork". Covers already select drawings.

## How the app will test it (the names asked)

```swift
func testATapOnADrawingsLineWinsOverABlockAndTheBlockWinsElsewhere() {
    let ring = LineArtLayer.Item(id: "r", name: "Ring", w: 212, h: 212,
                                 strokes: [.init(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z")],
                                 color: "#FFFFFF", tones: [], center: CGPoint(x: 220, y: 300), width: 212, rotation: 0)   // radius 100 about (220, 300)
    XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 320, y: 300), item: ring, tolerance: 16))
    XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 334, y: 300), item: ring, tolerance: 16))
    XCTAssertFalse(LineArtEditing.strokeHit(CGPoint(x: 340, y: 300), item: ring, tolerance: 16))
    XCTAssertFalse(LineArtEditing.strokeHit(CGPoint(x: 220, y: 300), item: ring, tolerance: 16))
    let block = CGRect(x: 32, y: 200, width: 376, height: 300)
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 320, y: 300), lineArt: [ring], blockFrames: [block]), .drawing("r"))
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 300), lineArt: [ring], blockFrames: [block]), .block(0))
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 300), lineArt: [ring], blockFrames: []), .drawing("r"))
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 150), lineArt: [ring], blockFrames: [block]), .empty)
    var dot = ring; dot.id = "d"; dot.strokes = [.init(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z", fill: true)]
    XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 220, y: 300), item: dot, tolerance: 16))
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 320, y: 300), lineArt: [ring, dot], blockFrames: [block]), .drawing("d"))
}

func testTheBibleBarTheLabelAndTheSnapTargets() {
    let state = ActivitiesEditorScreen.State.biblePageFixture()
    XCTAssertEqual(Array(state.bibleTools.prefix(3)), [.theme, .background, .lineArt])
    XCTAssertEqual(ActivitiesEditorScreen.toolLabel(.artwork), "Change artwork")
    XCTAssertEqual(CoverEditorScreen.toolLabel(.artwork), "Change artwork")
    let page = LineArtPage.bible(height: 2000, padding: 32)
    let snapped = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 222, y: 998), size: CGSize(width: 100, height: 100), rotation: 0, others: [], page: page)
    XCTAssertEqual(snapped.position.x, 220)
    XCTAssertEqual(snapped.position.y, 998)
    let atMargin = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 83, y: 400), size: CGSize(width: 100, height: 100), rotation: 0, others: [], page: page)
    XCTAssertEqual(atMargin.position.x, 82)      // the box's left edge on the 32 margin
}
```

## Renders asked for (one per state)
- **activities-editor**, a Teal tint Bible page in Edit: its ring unselected; selected; selected where it crosses a verse block; being moved, with the delete target and a guide showing; the Bible bar with the Line art tool enabled, and disabled at 12; the bar with a selected drawing's Color and Change artwork tools.
- **activities-editor** Preview of the same page with its ring (and a neighbour page with a drawing).
- **activities-player** the same Bible page with its ring.
- **The Line art tool** with `blend` on the text bar, the Bible bar and the cover bar; the swap tool reading "Change artwork".

## Known stops this request must work through (F17)
- **activities-editor**: a spec stop and two open change cards (`grabTarget` text tap, cmxmqxcwl00ahv08lbzw602qy; and the earlier escalations). Keep what the code has.
- **activities-player**: one open change card (`pageContentBottoms`, cmxh559tg000iv07ogfyd7iih). Keep what the code has.
- A handback is worked through d2m. The owner approves each held render before any wiring.

## The findings that bind this request (SPEC §Findings & risks, verbatim rows)

| # | Finding | Resolution |
|---|---|---|
| F9 | The canvas draws its line-art input under the content slot, and a Bible page's theme layers are inside that slot (`ActivityCanvas.swift:486-501`, `ActivitiesEditorScreen.swift:1789`, `ActivitiesPlayerScreen.swift:495`) — line art passed the text-page way would sit under a Bible theme's split, band and panel. | fixed in place — D8, §iphone: the layer goes inside the content, in the editor, the player and the Bible theme card |
| F12 | A Bible page has none of the gesture plumbing text pages have: its canvas mode is always idle (no delete target, no auto-scroll), a pinch also scrolls, selecting a drawing does not end block typing, the bar shows the Bible tools before a selected drawing's, and snapping has no Bible page case. | fixed in place — D9, §iphone. build-time risk — how the selected drawing's tools fit the Bible bar and the selected look over a block are new design, settled by the activities-editor d2m handover task |
| F17 | d2m has open stops on views this feature changes: C-173 (build blocked, references changed), C-176 (build blocked, a failed build, and an open change card waiting on the owner), C-174 (build stop), the activities-editor screen (spec stop, two open change cards), the activities-player screen (one open change card). C-177 FlowThemeStyle is a registry row with no spec, though its code exists. | build-time risk — settled by the d2m handover tasks, which name these in their requests; a handback is worked through d2m |

## The decisions that bind this request (SPEC §Decisions, verbatim rows)

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D1 | The Line art tool's icon | The Line art tool on the cover bar, the text page bar and the Bible page bar (D8) draws a two-overlapping-circles glyph — lucide `blend`, added to the glyph set as `blend`. The pencil is no longer used for it; the `pencil` glyph itself stays in the set (the video editor's layer bar uses it). Rejected: the pencil — it reads as "edit". | Luke 2026-12-14 (glyph name assumed at spec) |
| D2 | A selected drawing's controls | A tap on a drawing selects it; it never opens the picker directly. The selected drawing's two tools stay Color and the swap tool; the swap tool's label and accessibility label become "Change artwork" (today "Artwork"), on every bar that shows it. Move, pinch, rotate, snapping and tap-off are line-art-editing's D5, D6, D8 unchanged. Rejected: a tap on a cover's drawing opening the picker at once — the owner replaced it in the same message with select-then-button. | Luke 2026-12-14 |
| D8 | Bible pages | A `bible` document the app reads as flow carries `content.lineArt` with the same entry shape, 12-entry cap and rules as text pages. (The app reads a legacy canvas Bible page as flow and saves it as flow; a Bible page it cannot read shows the fallback page and takes none.) Drawings are positioned in the flow content's own space — the 440-wide space the blocks' frames and the theme's layers are laid out in, origin at its top-left — and scroll with the passage. They draw above the theme's background, split, band, decorations and panel and under every block, clipped to the page: the layer sits inside the page's content, between the theme's layers and the blocks, in every host. A drawing is pinned to the page, not to a verse — it stays where it is when verses above it grow, shrink or re-flow. The Bible page's bar gets the Line art tool right after Background (disabled at 12), and while a drawing is selected the bar shows that drawing's Color and "Change artwork" tools in place of the page's tools. Rejected: built-in shapes only on Bible pages — a deleted shape could only return by re-picking the theme. | Luke 2026-12-14; the content space, the layer's place and the bar order set at audit 2026-12-14 |
| D9 | Touches on a Bible page | A Bible page scrolls and its blocks cover most of it, so: a tap on a drawing selects it, and where a drawing and a block are both under the finger D21 says which one the tap takes. A drag moves a drawing only when that drawing is already selected — then it wins also where a block lies over it, as its handles do; a drag that starts on an unselected drawing scrolls the page. While a drawing is selected, one finger off the drawing scrolls the page and two fingers pinch and rotate the drawing without scrolling. A tap off the selected drawing only deselects it; it never adds a block (an empty tap adds one today). One thing is selected at a time: selecting a drawing ends a block's typing (the keyboard goes down), highlighting and any open bar panel; selecting a block deselects the drawing; while a block is being typed or highlighted, the first tap only ends that. Moving a drawing shows the drag-to-delete target and auto-scrolls at the page's edges, as moving text does, and snaps with drawn guides to the page's vertical centre line (x = 220), its side margins (the page's padding in from each edge), and the edges and centres of every block's frame and every other drawing's box; a scrolling page has no horizontal centre line. Covers and text pages keep line-art-editing D26 (a drag on an unselected drawing selects and moves it). Rejected: D26 on Bible pages — a 300-unit ring would swallow most scroll gestures. | (assumed at spec) 2026-12-14; tap-off, selection, scrolling and snap targets set at audit 2026-12-14 |
| D10 | A drawing below the end of a Bible page | Drawings are clipped to the page, and a drawing never makes the page taller or scrollable: the page's height is its blocks', at least 956, as the player computes it, in every host. A drawing that lies wholly below the page's bottom after the passage shrinks is kept in the document and still counts toward the 12, is not drawn, and returns when the page grows. While dragging, a drawing's centre is held inside the page. | (assumed at spec) 2026-12-14; page height set at audit 2026-12-14 |
| D15 | Outside Edit | In Preview, the player, the editor's neighbour pages and every thumbnail, drawings on all three page kinds are drawn by the same code as in Edit, never take a tap, and never take or block the Preview swipe or a Bible page's scroll. | (assumed at spec) 2026-12-14 |
| D19 | d2m renders under the fleet | As line-art-editing D31: when agents build this unattended, the building agent approves the d2m handover's held renders so wiring can go on, and the owner sees every changed view at the walk. | (assumed at spec) 2026-12-14 |
| D21 | A tap where a drawing lies under a Bible block | On a Bible page in Edit a drawing's own lines win: a tap within 16 wu of any stroke of a drawing, or inside one of its filled shapes — measured on the drawing as drawn, its box, width and rotation applied — selects that drawing, also where a block is under the finger; among drawings the topmost such one wins. Any other tap on a block does what it does today. Where no block is under the finger, a tap inside a drawing's box selects it, as on a text page; a tap on neither is D9's tap-off. Covers and text pages keep line-art-editing D26 (text wins over a drawing's box). Rejected: blocks always winning — blocks span the page's width 16 units apart, so a drawing over the passage could be tapped only in those gaps and the side margins, and one placed by the Line art tool lands centred over the verses and might never be picked up again; a block winning only on its lines of text — a ring crossing dense verses still has almost nothing to tap; press-and-hold — the editor already uses it. | Luke 2026-12-14 |
