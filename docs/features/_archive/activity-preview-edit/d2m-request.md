# activities-editor: Preview and Edit modes, page control bar, Bible block stack

Reference for the rulings: `docs/features/activity-preview-edit/SPEC.md` §Decisions (D-numbers below). Lengths are wu on the 440 wu page. This is one screen change plus whatever new components you mint for it (the page control bar, the block edit bar). **Branch: `builder/activity-preview-edit`** — the edits are needed on that branch.

Every new input below has the default given, so today's container compiles unchanged and, with `pageMode == ""`, the screen draws and behaves exactly as today for every activity kind.

## New `State` inputs
- `pageMode: String = ""` — `""` today's behaviour · `"preview"` · `"edit"`
- `blocks: [State.Block] = []` — a Bible page's stack, in page order. `State.Block: Equatable` has
  `id: String`, `kind: String` (`text` · `scripture` · `spacer`), `text: String`, `font: String`, `weight: Int` (400 · 500 · 700), `size: CGFloat`, `lineHeight: CGFloat?`, `color: String` (`#RRGGBB`), `alignment: String` (`left` · `center` · `right`), `startNumber: Int`, `verseNumbers: String` (`gutter` · `hidden` · `inline`), `marks` and `highlights` (the C-092 element types), `frame: CGRect` (wu, page coordinates). Give every field but `id`, `kind` and `frame` a default.
- `selectedBlockID: String = ""`, `typingBlockID: String = ""` — `""` = none
- `pagePadding: CGFloat = 32`, `pageVerticalAlignment: String = "top"` (`top` · `center` · `bottom`) — the values the control bar shows
- `canAddVerse: Bool = true`, `canAddBlock: Bool = true`
- `textContentExtent: ClosedRange<CGFloat>? = nil` — a text page's object extent in wu, WITHOUT inline action rows

Existing inputs reused: `pageHeight` (a Bible page's full height, already including insets and action rows), `editorMode`, `highlightingObjectID` (may now name a block's id), `isBible`, `canSave`.

## New callbacks (all default to a no-op)
- `onEnterEdit: (CGPoint) -> Void` — the tapped page point, wu
- `onExitEdit: () -> Void` — ✓ on the control bar
- `onSelectBlock: (String) -> Void` — an id, `""` to deselect
- `onTypeBlock: (String) -> Void`
- `onInsertBlock: (Int) -> Void` — a gap index, 0 = before the first block, `blocks.count` = after the last
- `onPageCommand: (PageCommand) -> Void`
- `onBlockCommand: (String, BlockCommand) -> Void` — block id, command

```swift
enum PageCommand: Equatable { case addVerse, addText, addSpacer, padding(CGFloat), verticalAlignment(String) }
enum BlockCommand: Equatable {
    case text(String), face(String), weight(Int), size(CGFloat), lineHeight(CGFloat), color(String)
    case alignment(String), verseNumbers(String), spacerHeight(CGFloat)
    case moveUp, moveDown, delete, highlight, changePassage, highlightRange(start: Int, end: Int)
}
```
Nested in `ActivitiesEditorScreen`. The screen only reports; the container owns the document and hands a new `State` back. Sliders update the page live and report once, on lift.

## Preview (`pageMode == "preview"`) — D1, D23, D27
- The page exactly as the member player draws it: background, text, label, effect, marks, highlights, verse numbers, inline action rows or the pinned pill; animations at rest. No handles, no tool row, no selection, no spacer bands. Links and actions do not respond.
- The chips strip (C-081) shows. The header shows Back · title · Done as Idle does today.
- The page scrolls vertically whenever it is taller than the viewport. A tap anywhere calls `onEnterEdit` and selects nothing; a scroll is not a tap.

## Preview ↔ Edit transition — D2, D13
- One combined in-place transition: the chips strip slides down off the bottom while the page control bar slides up into its place, and the page gains the strip's height. ✓ plays it in reverse. No modal, no push. Honour Reduce Motion.

## Edit, nothing selected: the page control bar
- Text page, left to right: Background · Actions · ✓ Done (D3). Bible page: Add verse · Add text · Add spacer · Padding · Background · Actions · Vertical alignment · ✓ Done (D25). ✓ stays fixed at the right; the rest scrolls sideways when it does not fit.
- Background and Actions open today's rails. Padding opens a 16–64 slider (default 32). Vertical alignment offers top · center · bottom.
- Add verse is disabled when `!canAddVerse`; Add text and Add spacer when `!canAddBlock` (D20).

## One bottom bar at a time — D32
- A selected block or text object swaps the control bar for its edit bar (Bible) or tool row (text); deselecting brings the control bar back. The header's Cancel · Done shows only while typing (`typingBlockID != ""`, or a text object edit) or highlighting; they call today's `onCancel` / `onDone`.

## Text pages — D3, D28, D29
- The text tool row in `pageMode` `"preview"`/`"edit"` is Colour · Align · Font: no Background, no Actions. Highlight and Animation stay switched off by their flags.
- Page height and offset come from `ActivityCanvas.placement` with `textContentExtent` plus the inline action rows, in Preview and Edit. When `textContentExtent` is nil, today's measured extent.
- In Edit a page taller than the viewport scrolls from a one-finger drag that starts on EMPTY page; a drag that starts on an object moves it; two-finger gestures never scroll; the page height is frozen while an object is moved. This replaces "text pages never scroll" in Edit and Preview.
- Objects keep today's drag, pinch, rotate, resize and delete target in Edit.

## Bible pages: the block stack in Edit
- Each block draws at its `frame`, with the same text drawing the player uses for page-laid-out objects (C-092). No drag, pinch, rotate or resize handle on any block, in any mode (D5).
- Spacers: a faint dashed band in Edit, nothing in Preview (D9).
- A tap on a block selects it (`onSelectBlock`) and marks it with a visible selection outline. A second tap on a selected TEXT block calls `onTypeBlock` and it is typed in place with the keyboard; each change reports `.text`. A scripture block's words are never editable (D8).
- A tap on the page that hits no block: with a block selected or typing, it deselects (`onSelectBlock("")`); with none, it calls `onInsertBlock` with the gap nearest the tap — between the blocks above and below it, before the first or after the last — and nothing when `!canAddBlock` (D11, D20). An empty page reports gap 0.
- Block edit bar, scrolling sideways (about 11 controls; every one must be reachable):
  - text: Font (face + weight) · Size · Colour · Align · Move up · Move down · Delete
  - scripture: the same plus Line height · Verse numbers (`gutter` · `hidden` · `inline`) · Highlight · Change passage
  - spacer: a height slider 8–240 (default 48) · Move up · Move down · Delete (D9)
  - The first block has no Move up, the last no Move down (D12).
  - Reuse today's Bible panels and sliders (face, weight, size, line height, align, colour). Align per block is horizontal only.
- Highlight: `onBlockCommand(id, .highlight)` starts it; the container sets `editorMode = "highlighting"` and `highlightingObjectID` to the block's id; a selected range reports `.highlightRange(start:end:)` in UTF-16 offsets, `end` exclusive. Ending it calls today's `onEndHighlighting`.
- Bible pages scroll in every Edit state, and the block being typed scrolls to stay above the keyboard and its bar (D32).

## Accessibility — D36
- Preview has an `Edit page` action. Each block reads its kind and text. Move up, Move down, Delete and every bar control are labelled. Sliders speak their value (the spacer's height).

## What this supersedes
activities-editor §3, §10.2, §11, §20.3, §22–24, §30.2, §33, and C-091 D49 (scroll locked outside idle) — for `pageMode` `"preview"` and `"edit"`. The old page-laid-out Bible inputs (`isBible`, `bible*`, `objectPageLaidOut`, `objectLocks`, `onBibleStyleChange`, `lockedObjectMenuRows`) and their drawing stay for now; a second request retires them.

## Settled so this request isn't held up
- Container callbacks for add and delete (OQ-activities-editor-040): settled as today's code has them — `onTapEmpty` adds, `onDeleteObject(index)` deletes, `onEditObject` carries field changes only.
- The YouTube page's header (change `cmxbitnlh000qv09vaaln9bq3`, commit 6e801ba1, already on main): the C-040 header draws over the YouTube page; record §39.3 that way. `YoutubeScreensContractTests.swift` belongs to the app.
- InlineActionRow and PinnedActionPill already draw on this screen as they do today; do not mint or wait for them here.

## Captures
Register fixtures and capture (silent, no audio): text page Preview (tall); text page Edit with the control bar; Bible Preview (two passages, a citation each, a note, a spacer); Bible Edit with nothing selected; a scripture block selected; a text block selected; a spacer selected with its slider; Padding open; a short Bible page with `pageVerticalAlignment` center.
