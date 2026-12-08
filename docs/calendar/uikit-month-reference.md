# calendar-home — UIKit month body + snapshot-slice curtain (reference)

Owner, 2026-12-07, after testing calendar-home on device: the SwiftUI month body is "still very
choppy" when scrolling, and the curtain "makes a copy and animates it up while the next screen with
the day row is already there — very weird". The legacy calendar "worked very well". This doc points
at that legacy implementation as the reference for rebuilding the month body and the curtain.

## The reference code (legacy 1.0, on disk, not in the app target)

- `iphone/MakeReady/Components/Calendar/SplitMonthCalendarController.swift` — the controller:
  collection view, infinite months, the split (curtain) transition and its reverse.
- `iphone/MakeReady/Components/Calendar/SplitMonthLayout.swift` — the custom
  `UICollectionViewLayout` (month sections, week rows).
- `iphone/MakeReady/Components/Calendar/CalendarDayCell.swift` — the reusable day cell.
- `iphone/MakeReady/Components/Calendar/SplitMonthCalendar.swift` — the `UIViewControllerRepresentable`
  bridge into SwiftUI.

Use them for the **mechanism**, not the look: the legacy cells (56 pt, purple dots, padded margins)
are the wrong design. Cells must draw the C-113 MonthDayCell / C-115 MonthGrid design exactly
(69 pt week rows, 27 pt month label band, column width = width / 7, separators, today circle,
C-112 event indicators) — the contracts stay normative; only the rendering technology changes.

## 1. Month body — a UICollectionView, not a SwiftUI stack

Why: the SwiftUI body lays out all 49 months (~1,700 day cells, each a SwiftUI view with its own
geometry and gestures) at once. Even with events indexed and no per-frame body re-evaluation, it
scrolls choppily on an iPhone 17 Pro Max. The legacy collection view recycles cells and never
materialises more than the visible rows.

How the legacy does it (`SplitMonthCalendarController`):
- `UICollectionViewDiffableDataSource<SplitMonthSection, SplitCalendarDay>`, one section per month,
  one item per day; a custom layout places items in 7 columns with a per-month header band.
- Months load in windows: `loadInitialMonths`, then `checkForInfiniteScroll` from
  `scrollViewDidScroll` calls `appendMonths` / `prependMonths` near either end (prepend preserves
  the content offset), and `trimMonthsIfNeeded` drops far-off months.
- `notifyVisibleMonth` reports the top-most visible month (drives the large title).
- `updateEvents` reconfigures visible cells when events change (no full reload).
- `scrollToMonth` / `scrollToDate` for Today and for positioning after collapse.

For calendar-home: wrap a collection view the same way (UIViewRepresentable or
UIViewControllerRepresentable) as the §2.2 month body, below the SwiftUI title band and C-114
WeekdayHeader. It receives `now`, the per-month `days` (the screen already indexes events by month
— `daysByMonth`) and reports `onSelectDate(date, rowFrame)` and the visible month. The ±24-month
range (D8) can stay as the initial window, extended by 12 near an end as §2.2 already says.

## 2. Curtain — slice a snapshot of the month body; never animate a copy of the week row

How the legacy does it (`performSplitTransition`, `collapse`):
1. Split point = the **bottom** of the tapped row on screen
   (`layoutAttributesForItem(at:).frame.maxY − contentOffset.y`).
2. One image of the collection view's visible bounds (`UIGraphicsImageRenderer` +
   `drawHierarchy(in:afterScreenUpdates: false)`).
3. Crop it into a top slice (0 → split point, which **includes the tapped row**) and a bottom
   slice; place both as image views exactly over the collection view.
4. The day content is inserted underneath (alpha 0); the live collection view is hidden.
5. One spring — `UIView.animate(withDuration: 0.6, usingSpringWithDamping: 0.8,
   initialSpringVelocity: 0.5)`: top slice translates up fully off screen, bottom slice translates
   down by the view height, day content alpha → 1.
6. Collapse is the exact reverse: transforms back to identity and the day content alpha → 0 in
   0.5 s (damping 0.8); on completion unhide the collection view and remove the slices.

There is **no moving copy** of the tapped week: the day view's own WeekStrip is simply revealed as
the slices part. The current SwiftUI build moves a WeekStrip copy on top of the already-visible day
header, which the owner rejected.

For calendar-home: the slices should also carry the title band + WeekdayHeader above the body (the
legacy asked its parent for a full-view snapshot for this — `onRequestFullSnapshot`), so the whole
month mode parts. The spring values replace §2.5 FL-5's curtain spring (response 0.5 / damping
0.85) — the owner prefers the legacy feel; record it as an amendment to 02-design §7.1.

## 3. Keep (already in the screen, owner-approved direction)

- Day mode in SwiftUI: C-116 WeekStrip laid out previous / current / next as one continuous bar
  that tracks the finger and snaps a week on release; C-120 DayTimeline pages laid out at ±width
  the same way (owner: "one continuous bar that is snapping week to week as I drag").
- Events parsed and indexed once per `state` (`eventsByDay`, `daysByMonth`), never per frame.
- No `@State` written per scroll frame (the month offset lives in an untracked box).
