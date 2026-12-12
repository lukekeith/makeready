# cover-editor-polish — d2m request

Owner, 2026-12-11 (lesson editor, cover-preview-mode follow-on). Spec: `docs/features/cover-editor-polish/SPEC.md`. These are the owner's words:

> "the cover activity should be able to swipe to the next activity if not in edit mode, just like a normal activity, the cover is an activity after all, it's just one that's always the first one"
> "the colors for the text should be the exact same options as we have for editing text on a text activity"
> "We should still allow text sizing for title and subtitle" — and, at review: "The size control should be on the right side like it is on the text activity" (the 1pt rail with a handle, C-093).
> "the icon controls for the cover editor in edit mode should be just like the Bible activity editor where the control icon buttons are on bottom left and the checkmark button is bottom right"
> "The pageheader should have an active "Done" button when editing the cover that simply exits edit mode for the cover"
> "add an icon button to the controls for resetting the cover to defaults"

The owner approves the rendered screens before the app wires anything.

## C-173 CoverPage — a stored size per text

- `TextStyle` gains `size: CGFloat?`, default nil. nil draws today's geometry size (title 40, subtitle 18). A value draws that point size for the title or the subtitle. It is ignored for the eyebrow, which stays 13.
- Stacking holds at every size in every theme and mode: title and subtitle stay one `titleBlock`, the subtitle sits below the title whatever the title's line count, and the title keeps its 4-line limit (cover-preview-mode C5).
- Ranges the app sends: title 24–56, subtitle 12–28. The component draws what it is given; it doesn't clamp.
- Add a preview: title 56 + subtitle 28 in `middle` and `bottom`.

## cover-editor — the Bible-style bar, Reset, and the C-093 size rail

**Bar layout.** Replace the centred floating strip with the Bible page control bar's layout (activities-editor §41.5, `ActivitiesEditorScreen.pageControlBar`):
- a leading tool container hugging its tools, against the left page margin;
- the ✓ alone in its own container, against the right page margin.

Both sit `space-page-margin` above the bottom safe area, and keep today's `stripLift` while a text is typed (they ride the keyboard's top). The container materials and `toolbarTone` behave as today's strip does.

**Tools, left to right:**

| State | Leading container | Right |
|---|---|---|
| nothing typed (`editingSlot == nil`) | Background · Theme · **Reset** | ✓ |
| any text typed | Font · Colour | ✓ |

- **Reset** is a new `Tool.reset`: C-102 IconButton, library glyph `rotate-ccw`, accessibility label "Reset", fires a new `onReset` (no-op default). It is never drawn `selected`.
- `CoverToolStripFixture.toolIds`: idle `["background","theme","reset","done"]`, editing `["font","colour","done"]`.

**Size rail (C-093 TextSizeSlider).**
- A new `State.sizeValue: CGFloat?`, default nil. Non-nil (0…1, 1 = top = largest) draws C-093 exactly as activities-editor places it for a text object (`ActivitiesEditorScreen.sizeLine`):
  - trailing edge, `sliderInset` from the right;
  - vertically centred in the free height between the top of the screen's content (the host's header sits above this screen) and the top of the bar (raised by `stripLift`);
  - length `min(263.5, free − 32)`.
- nil hides it. The app passes non-nil only while the title or subtitle is typed.
- New callbacks: `onSizeChange: (CGFloat) -> Void` (every movement, display only) and `onSizeEnded: () -> Void` (once, on lift). No-op defaults.
- The slider never moves with the page lift (`pageLift`); it is chrome, like the bar.
- C-093 draws in `color-white-100` only. On a light ground keep parity with the text page (it is white there too). If the render shows it unreadable, raise that as a C-093 question, not a cover-only fork.
- Add previews: `typing-title` (slider at 0.5), `typing-eyebrow` (no slider), `idle` (Reset shown), `light-ground`.

## activities-editor — the cover swipes, slides back in, and has a live Done

The cover is hosted in the poll slot (`canvasContent == "poll"`, `pollPage`), so today none of §47 applies to it.

1. **`State.coverPreview: Bool = false`.** When true, the hosted page in the poll slot (the container's cover Preview) follows a sideways swipe exactly as §47 moves the canvas page:
   - the same `swipeCommits` distance and velocity rule;
   - `rubberBand` past the ends (the cover is first, so a right swipe rubber-bands);
   - the chips' active chip following (`shownActiveID`);
   - `onSelectSlide` once the page has arrived;
   - the refused-swipe return.

   The next page slides in beside it as §47.6 draws neighbours (`state.nextPage`). When false, the poll slot behaves as today. Taps on the hosted page still reach it, and a vertical drag never starts a swipe (`.horizontalPan`).
2. **A neighbour that is the cover.** Today a neighbour kind the container hosts draws the blank `color-background-alt` ground (`swipedInPage`). Add a container-provided view for the cover neighbour, a ViewBuilder input like `pollPage`, e.g. `coverNeighbour: () -> some View`, used when the incoming side's neighbour is the cover. A new `State.previousIsCover: Bool` (or an equivalent the screen prefers) says when. The container draws C-173 `player` mode there.
3. **`State.coverEditing: Bool = false`.** When true, the header is the Idle `backAndLink` header with its trailing Done **enabled** (`trailingEnabled`) regardless of `canSave`; Done fires the existing `onDone`. `coverTextEditing` still wins (Cancel · C-159 check) while a text is typed.
4. **`palettePages`.** Make `ActivitiesEditorScreen.palettePages` readable by the app (internal `static`, not `private`), unchanged, so the cover's colour rows show exactly the text page's six pages.

## activities-editor — the cover is drawn full screen in Preview and Edit (owner walk, 2026-12-12)

> "why is the position of the elements in the layout changing between the preview of the cover activity and the edit mode of the cover activity?" → owner chose: the cover full screen in both modes.

The cover is hosted in the poll slot, which runs from the header to the top of the chips rail. In Preview the rail shows, so the page is short. In cover Edit (§51 / fix fed5c47d) the rail slides away and the slot grows to the screen's bottom. C-173 places every text from the page's own edges: bottom texts end 85 above the page bottom, and centred blocks centre in the page height. So the texts move between the two modes, and neither mode matches the member player, which draws the cover full screen.

**Ask.** Draw the cover the way §2 draws the text page's canvas: **the whole screen, page y 0 = screen y 0, in both Preview and Edit**. The header and the chips rail draw opaque over it in Preview. In Edit the rail is gone (§51) and the cover's own bar (cover-editor) sits over it. Every C-173 text then sits at the same screen position in Preview, in Edit and in the player, and nothing moves when the rail leaves or returns.

- **Hosting.** A dedicated full-screen slot for the cover (e.g. a `coverPage` ViewBuilder input drawn in the canvas layer, `.ignoresSafeArea(.container)`), instead of the poll slot between the header and the rail. Taps on it still reach it. In Edit, the header still takes its own taps (it is above in z-order). `coverTextEditing`, `coverEditing` and `coverPreview` keep their meanings.
- **Swipe (§51.1).** The full-screen cover page follows the swipe as the canvas does (§47.1). The neighbour that slides in is drawn full screen as §47.6 draws a canvas neighbour.
- **Cover neighbour (§51.2).** `coverNeighbour` is drawn full screen too (drop the header/rail padding), so the cover coming in matches the cover at rest.
- **Rail transition (§51, fed5c47d).** Unchanged: the rail slides down for all of cover Edit and back up in Preview. It no longer resizes the page.
- **Captures.** Cover Preview and cover Edit at 440×956 show "DAY 1" and the title at the same screen y. Re-capture cover-swipe-mid and cover-swipe-edge.
