# lesson-sort: d2m request (Task 3), lesson-preview

Source: docs/features/lesson-sort/SPEC.md. Figma file `nVva9a2WvYmcWQo6zlHupO`, node `4933:44894`. Rulings below are the owner's D-rows, quoted.

## Screen
`new:lesson-preview`, "Lesson Preview", derived from `activity-sort`. A controlled screen: the container owns which lesson and page show.

## Interfaces
- `LessonPreviewScreen(state:onPage:onPreviousLesson:onNextLesson:onClose:)`: `onPage` takes a page index; the other three take nothing; all default to no-ops.
- `LessonPreviewScreen.State`, Equatable: `title`, `dayLabel` (String); `pageImages`, `pageGlyphs`, `pageLabels` (parallel `[String]`: a `Ui2ImageCache` URL, a `GlyphName` raw value, the activity title; `""` = none); `pageIndex` (default 0), `hasPrevious`, `hasNext` (default false). (D16)
- `LessonPreviewScreen.emptyLabel` = "No activities yet".
- `LessonPreviewScreen.Axis` (`horizontal`, `vertical`); `LessonPreviewScreen.axis(for translation: CGSize) -> Axis?`.
- `LessonPreviewScreen.page(from:translation:predicted:count:) -> Int` and `LessonPreviewScreen.lessonStep(translation:predicted:hasPrevious:hasNext:) -> Int` (-1, 0 or 1).

## Behaviour
- D7: "a dark full-screen overlay (Figma 4933:44894) with a close X at the top centre, one row with the lesson title (left) and DAY n in `color-accent` (right), and a horizontal carousel of that lesson's activity pages, the current page centred and its neighbours peeking. Nothing else is drawn." X is 24x24; the title is one line, truncated.
- D9: "pages are C-079 ActivityScreenshot cards, 220 wide at C-079's own 440:956 shape (about 480 tall), 4 apart. ... an activity with no picture shows its kind's glyph. Nothing on a page is tappable. A lesson with no activities shows one empty page with 'No activities yet'." A new image for a page swaps in place. Pages and the dark take no taps; only X closes.
- D8: "A sideways swipe moves one activity page (snapping, rubber-banding at the first and last). A vertical swipe moves to the previous (swipe down) or next (swipe up) lesson ... at the first or last lesson it rubber-bands. One drag does one or the other, by its starting direction."
  - axis is nil until the drag has travelled 10 pt, then horizontal when the sideways part is larger, else vertical; it holds until the finger lifts.
  - sideways: the carousel follows the finger and settles at most one page away; it moves past 112 pt travelled or 224 predicted; past the first or last page it rubber-bands; `onPage` fires once, only when the page changed.
  - vertical: up past 80 pt travelled or 160 predicted is the next lesson, down the previous; without one in that direction it rubber-bands back; on a step the old lesson slides out with the finger, the callback fires once, the new lesson's inputs slide in from the other side; a drag during that slide is ignored.
  - a cancelled gesture settles back with no callback.
- D21: the overlay is modal to VoiceOver; X reads "Close"; the current page reads its label (or "No activities yet") and "page n of m"; a three-finger sideways scroll moves a page; "Previous lesson" and "Next lesson" are actions, absent without one; the escape gesture calls `onClose`.
- Build-time risk F9: the two-way drag is one gesture on an overlay with no scroll view; the `DragGesture` carries a `// pan-ok:` reason.

## Captures (silent, no audio)
A middle page, a first page, and an empty lesson.
