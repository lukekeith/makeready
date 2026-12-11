# lesson-polish: d2m request (Task 2)

Source: docs/features/lesson-polish/SPEC.md. No Figma; the spec is the requirement. Rulings quoted are the owner's (D-rows). `LessonPreviewScreen.State`, `onPage`, `onPreviousLesson`, `onNextLesson`, `onClose`, `axis(for:)` and `lessonStep(translation:predicted:hasPrevious:hasNext:)` are unchanged.

## Subject
`lesson-preview` (`iphone/MakeReadyUI/Screens/Programs/LessonPreviewScreen.swift`).

## D2 Sideways motion (ruling)
The page carousel is a horizontal `ScrollView` of the pages with `.scrollTargetBehavior(.viewAligned(limitBehavior: .never))` and `.scrollTargetLayout()` (the default `.viewAligned` limits a flick to one page on iPhone), so a release keeps the system's momentum and deceleration, a hard flick passes several pages, and it always settles with one page centred (side insets of half the spare width). The current page is read back with `.scrollPosition(id:anchor: .center)` and reported through `onPage(Int)`, only when it changed; the container still owns `pageIndex` (setting it scrolls). The vertical lesson step stays a separate vertical drag with lesson-sort's thresholds (80 pt travelled or 160 predicted), its axis decided after 10 pt; a horizontal start belongs to the scroll view. At the first and last page the system bounce applies. A touch that stops a glide and lifts without dragging still ends with a page centred. A lesson step starts the new lesson at its page 0 with no sideways motion, and a glide still running on the old lesson reports no page for the new one.
- Remove `LessonPreviewScreen.page(from:translation:predicted:count:)`; the scroll view decides the page.
- Build-time risk F8: `HorizontalRail` halts a glide at touch-down by setting the offset, which can leave pages off-centre; a raw horizontal `ScrollView` needs a SwiftLint exception with its reason. Either is allowed; the centring rule holds for both.
- Build-time risk F2: both directions share one surface; a `DragGesture` needs a `// pan-ok:` reason.
- Build-time risk F9: keep everything lesson-sort shipped: the close button, the title row, the empty lesson's page, VoiceOver's page scroll, the "Previous lesson" and "Next lesson" actions, the escape gesture.

## D3 Page opacity (ruling)
Each page's opacity is `1 - 0.6 * min(1, abs(offset from centre) / page pitch)`: 100% centred, 40% one page away and beyond, computed live from its frame (`.scrollTransition` or a geometry read), so it brightens continuously as it slides in. The pitch is 224 (a 220 page and its 4 gap). Never a fixed dim on non-current pages.
- Add `static func pageOpacity(offset: CGFloat) -> CGFloat` (offset in points from the centre; sign ignored).

## Captures (silent, no audio)
At rest, and between two pages showing the fade. Add the cases to `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift`.
