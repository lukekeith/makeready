# activity-sort — requirements for d2m

A new controlled screen `activity-sort` ("Activity Sort"), derived from `study-program-home`, plus one
change to C-040 `backAndLink`. No Figma exists; this document is the design. Rulings (D-rows) are the
owner's and bind the build.

## C-040 PageHeader, style `backAndLink` (D18)

With `trailingLoading` true, `backAndLink` draws the C-076 spinner in place of its trailing label and
takes no taps, as `textButtons` does. Default stays false, so every existing header draws as today.
Code site: `iphone/MakeReadyUI/PageHeader.swift` `backAndLink`. Capture: C-040 `backAndLink` loading.

## Screen inputs (D15)

- `ActivitySortScreen(state:onMove:onBack:onSave:)`; each callback defaults to a no-op.
- `ActivitySortScreen.State`, Equatable: `itemIDs`, `itemImages`, `itemGlyphs`, `itemLabels` — four parallel
  `[String]` in display order (an image is a `Ui2ImageCache` URL, a glyph a `GlyphName` raw value, `""` = none);
  flags `saving` (default false), `saveEnabled` (default false), `dragEnabled` (default true).
  Memberwise init with the flags defaulted.
- `onMove(from, to)`: two Ints, the item's index before the drop and its index in the list after it.
- Static helpers (pure, tested):
  - `columns(width:) -> Int`: `max(1, floor((width - 32 + 4) / 116))`. 440, 390, 375, 100 give 3, 3, 2, 1.
  - `slot(at: CGPoint, count: Int, columns: Int) -> Int`: point measured from the grid's top-left in scrolled
    content; the cell holding it, cells 116 wide and `112 * 956 / 440 + 4` tall, column clamped to the row, index
    clamped to first and last item.
  - `autoScrollSpeed(fingerY:height:) -> CGFloat`: finger's distance from the top of the visible grid and the grid's
    height; points per second, negative upwards; 0 at 64 pt from an edge, rising linearly to 600 at the edge, 600
    beyond it; 0 in the middle.

## Behaviour

- Header is C-040 `backAndLink`: back chevron, title "Sort activities" (D6), trailing "Save". Save is muted and
  takes no taps unless `saveEnabled`. `saving` drives `trailingLoading` (D9, D18).
- Grid (D4, D5): C-079 ActivityScreenshot previews 112 wide, 4 apart both ways, inside 16 page margins,
  leading-aligned; `columns(width:)` per row; scrolls vertically under the pinned header.
- Drag (D7): a system-length long-press lifts a preview — slight scale up, shadow, one light haptic. It follows
  the finger; the others slide to open a gap at the slot under the finger; letting go drops it there.
- A plain vertical swipe that starts on a preview scrolls the grid and never lifts one. A tap does nothing.
  (Build-time risk F7: the long-press drag must not steal the scroll.)
- `onMove` fires once, on the drop; not at all when the preview lands where it started or the gesture is cancelled.
- Auto-scroll (D8): within 64 pt of the visible grid's top or bottom edge, while an item is held, the grid scrolls
  that way at `autoScrollSpeed`, stopping at the content's ends; the held preview stays under the finger and the
  gap follows. The 600 pt/s figure is a plan ruling.
- `dragEnabled` false: nothing lifts, scrolling still works, nothing is dimmed; turning it off mid-drag puts the
  held preview back with no `onMove` (D9, D15).
- Identity is `itemIDs`, so a new image for the same id swaps in place (D15).
- VoiceOver (D21): each preview reads its label and "position n of m"; "Move earlier" and "Move later" call
  `onMove` with the neighbouring index; the first item has no "Move earlier", the last no "Move later", and
  neither exists while `dragEnabled` is false. Nothing visible is added.
- The screen draws no confirm, banner, menu or TabBar; the container owns them (D11, D15).

## Captures (silent; no audio)

Rest with 9 items at 440, 390 and 375 wide; drag off; one item lifted mid-drag; saving; C-040 `backAndLink`
loading. Fixture items: nine distinct labels, a mix of images, glyphs and empty.

## Rulings quoted

D4 grid of C-079 previews (not C-061). D5 112 wide, 4 apart, 16 margins, `floor((width-32+4)/116)`.
D6 header and Save muting. D7 long-press lift, haptic, gap, drop; taps do nothing. D8 edge auto-scroll.
D9 Save progress and blocked drags. D11 container owns discard. D15 screen purity. D18 header spinner.
D21 VoiceOver actions.
