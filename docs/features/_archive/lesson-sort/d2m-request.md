# lesson-sort: d2m request (Task 2)

Source: docs/features/lesson-sort/SPEC.md. Every added input defaults to today's look. There is no Figma for this; the spec is the requirement. Rulings quoted below are the owner's (D-rows).

## Subjects
1. `C-020` (SectionHeader) and `C-021` (GlyphButton) first, then `study-program-home`, then `activity-sort`.
2. `Ui2ImageCache` (`iphone/MakeReadyUI/Ui2ImageCache.swift`).

## C-021 GlyphButton
- Gains the `arrow-up-down` glyph (the one Sort activities uses). (D5, D16)

## C-020 SectionHeader
- The `meta` accessory gains an optional second glyph button with its own callback, placed between "N days" and `add`. 24pt glyph, 44pt tap area, not overlapping `add`'s. VoiceOver label "Sort". Default none: all other headers are pixel-unchanged. (D5, D16)

## study-program-home
- `State.showsSortLessons` (Bool, default false) and `onSortLessons: () -> Void` (default no-op).
- With `showsSortLessons`, the Lessons header draws the `arrow-up-down` button; it calls `onSortLessons`; `add` still calls `onAddLesson`. (D5, D16)

## activity-sort
- `State.title` (String, default "Sort activities"); `State.itemCaptions: [String]` (the title line, one per item, default []); `State.slotCaptions: [String]` (the "Day n" line, one per place, default []). (D1, D3, D16)
- `onTap: ((Int) -> Void)?` (default nil): a tap anywhere on a cell calls it with the item's index. A hold is never also a tap; a vertical swipe still scrolls. With nil there is no tap and no button trait. Works while `dragEnabled` is false; does nothing while `saving` is true. (D6, D10, D16)
- Captions are drawn when `slotCaptions` is not empty: under the picture, 112 wide, leading-aligned; line 1 the place's caption ("Day n"), line 2 the item's caption; each one line, tail ellipsis; an empty second line keeps its height. Type styles and colours from existing tokens. (D3)
- Line 1 belongs to the place, line 2 to the item: while a card is held, every card, the held one included, shows line 1 of the place it would land in, before the drop. (D3, D16)
- Static API: `ActivitySortScreen.captionHeight` (CGFloat, one cell's added height, the gap under the picture included); `ActivitySortScreen.rowPitch(hasCaptions: Bool) -> CGFloat` (row top to next row top; with captions = without + captionHeight); `ActivitySortScreen.slot(at:count:columns:hasCaptions:)` (today's helper plus `hasCaptions`, default false).
- With captions the row is taller by `captionHeight`; the gap, drop slot, content height and auto-scroll all use it. (D16)
- VoiceOver: with `onTap` set a cell is a button calling it on activate; its other VoiceOver (position, Move earlier/later) stays. (D21)
- With no captions and nil `onTap`, Sort activities is pixel-unchanged. (D6)

## Ui2ImageCache
- `remove(for url: URL)`: forgets that URL's image; returns nothing. (D20)

## Captures (silent, no audio)
- activity-sort with captions at rest: 8 items, one with an empty title, one with a long title, one blank; at 440 and 375 wide.
- activity-sort mid-drag: the 7th card held over place 2, Days renumbered.
- study-program-home: the Lessons header with the sort button.
- Add the cases to `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift`.
