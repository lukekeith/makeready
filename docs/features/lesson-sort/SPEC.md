# lesson-sort — spec
> md · no ticket

## Idea

**Why.** A leader can now sort a lesson's activities on the iPhone (activity-sort), but cannot change the order of the
lessons themselves. The order of lessons is the program's day order, so a lesson in the wrong place means a wrong Day
for every group scheduled from the next publish on. Leaders need to move any lesson to any day, and to look through lessons before
deciding where each belongs.

**What success looks like.** On the program page, the Lessons header has a sort icon. The leader sees every lesson as a
card (its first activity, with "Day n" and its title), taps one to look through it full screen, swipes up or down to look
at the lessons around it, closes the preview, drags cards into a new order, taps **Save**, and is back on the program
page with the lessons and their Day numbers in the new order.

**In your words.**
- "it will be the same UI as sorting activities, but each card will be the screenshot of the first activity in that lesson" → D1, D2
- "tap the card that opens a modal (with a dark overlay)" → D7
- "the only elements on this overlay are the title of the lesson where I can swipe and preview the lessons before deciding to rearrange the lessons." → D7, D8

**The concept.** A new pushed page, `lesson-sort`, that reuses the `activity-sort` grid screen (d2m) with a caption under
each card and a tap action, wired by a new container. A tap opens a new d2m overlay, `lesson-preview` (Figma
4933:44894), over the grid. The working order lives on the screen until Save sends it through the lesson reorder the
server and the app already have.

```mermaid
flowchart LR
  A[Program page<br/>Lessons header sort icon] --> B[lesson-sort<br/>grid of first-activity cards]
  B -->|long-press + drag| B
  B -->|tap a card| P[lesson-preview overlay<br/>sideways: activities · up/down: lessons]
  P -->|✕| B
  B -->|Save| C[ProgramActions.reorderLessons<br/>POST …/reorder-lessons]
  C -->|store updated| A
  B -->|back, changes| D[Discard changes?]
```

**How it fits today.** `activity-sort` (merged bd4a85be) is a d2m screen of C-079 ActivityScreenshot cards in a wrapping
grid with a long-press drag, edge auto-scroll and Save[^sort]; `ActivitySortContainer`/`ActivitySortModel` own its working
order and save. The lesson reorder exists end to end: `POST /api/programs/:id/reorder-lessons` takes exactly the program's
live lesson ids and rewrites their positions 1…n[^route]; `ProgramActions.reorderLessons` sends it and upserts the program,
but not the lessons, whose stored positions are what the program page sorts by (F1)[^action]. Nothing in UI 2.0 calls it yet.
A lesson's position is its Day. Groups are scheduled from the program's last published version, and scheduled lessons are
rows with their own dates[^sched], so saving an order moves no date; publishing it can (D11). The program page's Lessons header (C-020) carries one
accessory today, "N days" + add[^header]. `ActivityThumbnail` renders an activity document to an image (text, Bible, poll,
write, YouTube) and is what the rail's cards show[^thumb].

**Approaches considered.** One design: reuse the activity-sort grid, add one overlay screen, save through the existing
endpoint. Rejected: a second, separate grid screen for lessons (duplicates the drag, auto-scroll and gap logic that were
the hard part of activity-sort).

[^sort]: `iphone/MakeReadyUI/Screens/Programs/ActivitySortScreen.swift`, `iphone/MakeReady/UI2/Containers/Programs/ActivitySortContainer.swift`
[^route]: `server/src/routes/programs.ts:902`, `server/src/services/program-lessons.service.ts:318-331`
[^action]: `iphone/MakeReady/State/Actions/ProgramActions+Lessons.swift:84-100`
[^sched]: `server/prisma/schema.prisma:1176-1190`, `server/src/routes/enrollments.ts:240-249`, `server/src/services/enrollment-sync.ts:139-188`
[^header]: `iphone/MakeReadyUI/Screens/Programs/StudyProgramHomeScreen.swift:367-375`
[^thumb]: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:188`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Fixtures only: a program with 8 lessons (one with no activities) for the grid, the preview and the drag walk (D14). No route, service or schema change | §server |
| client | ⬜ | Nothing: the web app's own lesson reorder (`programs.domain.ts:294`, `leader-program.store.ts:967`) posts to the same endpoint, which is unchanged | — |
| iphone | ✅ | `activity-sort` gains a title, captions and a tap (d2m); new `lesson-preview` overlay (d2m); the Lessons-header sort accessory (d2m); the lesson reorder action stores the new positions; new destination, container and model | §iphone |

**Sequencing:** the server fixture first (nothing depends on it at compile time). On iphone, d2m's changes come before the
container, which compiles against their inputs.

**Backward compatibility:** no API or data shape changes. A released build sees nothing new.

**Blast radius:** a saved reorder changes every live lesson's position. The Day numbers on the program page and in the
editor follow at once, and so do the "Day n" labels of lessons already scheduled, which read the live position (F3). Dates
do not move on Save. Publishing carries the new order to new enrollments, and the existing sync rules then apply to current ones (D11).

## Decisions

<!-- The one place rulings live. Record the DECISION — and, in one line, why, and why the rejected option lost. A stated preference
     is the INPUT to a row, not the row. Write each Ruling as something later code can be checked
     against without re-interpretation:
       · positive and specific — "store the full number, mask at render", not "don't truncate"
       · scope named — which apps, screens or endpoints it binds
       · "etc." / "and so on" expanded into the list, or the test for membership stated
       · the rejected alternative named, with the reason it lost (check-obligations warns on a bare one)
       · the enforcement hook, where one exists (lint rule, script, test)
     🔴 NEVER quote the user's prompt as the ruling. Operationalize it: a closed list, a measured
     value, an enumerated set of deviations. A ruling a stranger could implement two ways is not
     written yet.
     Who/date carries the provenance, so the Ruling itself needs no quote marks.
     The owner's own words go in §Idea "In your words", linked to this row — never in the Ruling.
     OPEN rows block the build go-ahead. Never delete a ruling; supersede it in place with a date. -->

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D1 | The grid | `lesson-sort` is the `activity-sort` screen: wrapping grid at the rail's card size, as many per row as fit, long-press (system duration) lift with haptic, gap opening, edge auto-scroll, C-040 header with back and **Save**, title "Sort lessons". Save is muted until the order differs from the opening order. Rejected: a separate lesson grid screen (duplicates the drag logic) | owner 2026-12-10 (title assumed at spec 2026-12-10) |
| D2 | Card image | Each card shows the lesson's first activity (lowest position) exactly as the program page rail draws it (`ActivityThumbnail` image, poster or still). A lesson with no activities shows C-079's `empty` look. Rejected: a lesson cover or title card (the owner asked for the first activity) | owner 2026-12-10 |
| D3 | Caption | Under each card, two lines: "Day n" (n = the place the card shows in, from 1, renumbering live while a card is dragged, before the drop) and the lesson title, one line, truncated with an ellipsis. A lesson with no title leaves the second line blank at the same height, as the program page does. Rejected: picture only (a first activity rarely identifies a lesson) | owner 2026-12-10 (untitled rule auto (recommended) 2026-12-10) |
| D4 | Empty lessons | A lesson with no activities is a card like any other: draggable, captioned, tappable. Rejected: left out of the grid (the server refuses an order missing a lesson) | owner 2026-12-10 |
| D5 | Entry point | The program page's Lessons header (C-020) gets a sort glyph button (`arrow-up-down`, the glyph Sort activities uses) beside the "N days" + add accessory; it shows only when the program has 2 or more lessons, and pushes `lesson-sort`. Rejected: a "Sort lessons" row in each lesson's chevron menu (a program-wide action reached from one lesson) | owner 2026-12-10 (2-lesson rule assumed at spec 2026-12-10) |
| D6 | Sort activities keeps no tap | In `activity-sort`, a tap still does nothing (it passes no tap action). Only `lesson-sort` passes one. | (assumed at spec) 2026-12-10 |
| D7 | Tap → preview overlay | A tap on a card (not a long-press) opens `lesson-preview` over the grid: a dark full-screen overlay (Figma 4933:44894) with a close ✕ at the top centre, one row with the lesson title (left) and "DAY n" in `color-accent` (right), and a horizontal carousel of that lesson's activity pages, the current page centred and its neighbours peeking. Nothing else is drawn. ✕ closes it and returns to the grid unchanged. Rejected: a pushed page (loses the grid behind it) | owner 2026-12-10 |
| D8 | Overlay gestures | A sideways swipe moves one activity page (snapping, rubber-banding at the first and last). A vertical swipe moves to the previous (swipe down) or next (swipe up) lesson in the grid's **working** (unsaved) order, the title and DAY n updating and the carousel starting at that lesson's first activity; at the first or last lesson it rubber-bands. One drag does one or the other, by its starting direction. The overlay never changes the order. Rejected: this lesson's activities only (back and forth to compare lessons); one page per lesson (one page is not enough to judge a lesson) | owner 2026-12-10 (directions and axis lock auto (recommended) 2026-12-10) |
| D9 | Overlay pages | Figma 4933:44894: pages are C-079 ActivityScreenshot cards, 220 wide at C-079's own 440:956 shape (about 480 tall), 4 apart. Each page is the activity's `ActivityThumbnail` render drawn for 220 pt (text, Bible, poll, write and YouTube; a video shows its poster); until it is ready the rail's 112 pt image stands in, and an activity with no picture shows its kind's glyph. Nothing on a page is tappable. A lesson with no activities shows one empty page with "No activities yet". Rejected: stretching the rail image (336 px wide, soft at 660 px) | (assumed at spec) 2026-12-10; sizes, stand-in and glyph auto (recommended) 2026-12-10 |
| D10 | Save | Save sends the full working order through `ProgramActions.reorderLessons(programId:lessonIds:)` (the existing `POST /api/programs/:id/reorder-lessons`), which also stores the returned lessons' new positions in `AppState.lessons` in the same call. While it runs, Save shows the C-076 spinner (C-040 `trailingLoading`) and drags, taps, Back and the edge swipe do nothing. On success the screen pops, only if it is still the top page (`popIfTop`), to the program page, which shows the new order at once without a reload. Rejected: saving each drop (a half-finished sort would be live, and back could not discard) | (assumed at spec) 2026-12-10; store refresh auto (recommended) 2026-12-10 |
| D11 | Schedules | This feature changes no date and adds no schedule logic. Save moves no `ScheduledLesson`. New enrollments take the new order once the program is published, because enrolling reads the published version's positions. Publishing then runs the existing sync: an enrollment on automatic sync has its not-yet-sent future lessons laid out again over its dates in the new order; one on manual sync changes only when the leader applies it. Rejected: blocking a sort on a program with enrollments (the web already allows it, and nothing goes out before publish) | (assumed at brainstorm); corrected against the code auto (recommended) 2026-12-10 |
| D12 | Save failure | The screen stays with the leader's order. A 400 or 404 (lessons added or deleted elsewhere, or the program gone) shows "This program changed. Reopen Sort lessons to try again." with no Retry; any other failure shows "Couldn't save the order" with Retry. Both use the top error banner (`surface: true`). A 401 signs out; a cancelled request is silent. Rejected: one wording for all (a set mismatch can never succeed on retry) | (assumed at spec) 2026-12-10; 404, 401 and cancelled auto (recommended) 2026-12-10 |
| D13 | Back with unsaved changes | Back with an unchanged order pops at once; with a changed order it opens the C-066 "Discard changes" confirm exactly as `ActivitySortContainer` does. The edge swipe follows the same rule. While the preview overlay is open the edge swipe does nothing: it neither pops the page nor opens the confirm. Rejected: discard silently (loses work) | (assumed at spec) 2026-12-10; overlay rule auto (recommended) 2026-12-10 |
| D14 | Fixture | Layer `server/fixtures/screens/lesson-sort.ts`: program 218 "Lesson Sort Samples", unpublished, led by the dev-login fixture leader, with 8 draft lessons: 7 with 1–4 activities of supported kinds (text, Bible, poll, write), every first activity visibly different, and the 6th with none. Titles are distinct and one is long enough to truncate. Ids: lessons and versions 218001–218008, content activities from 2180001. Rejected: extending "Sort Samples" (its counts are pinned by its own test) | (assumed at spec) 2026-12-10; placed auto (recommended) 2026-12-10 |
| D15 | Destination | `UI2Destination.lessonSort(programId:)`, full screen, pushed from study-program-home only; the overlay is part of the lesson-sort container, not a destination | (assumed at spec) 2026-12-10 |
| D16 | Screen purity | Both d2m screens are controlled; every added input defaults to today's look, so Sort activities is unchanged. `activity-sort` gains `State.title` (default "Sort activities"), `State.itemCaptions: [String]` (the title line, per item, default empty), `State.slotCaptions: [String]` (the "Day n" line, per place, default empty) and `onTap: ((Int) -> Void)?` (default nil: no tap, no button trait). With captions the cells are taller by the caption and the drag's slot maths uses that height. study-program-home gains `State.showsSortLessons` (default false) and `onSortLessons`; C-020's `meta` accessory gains an optional second glyph button with its own callback, and C-021 gains the `arrow-up-down` glyph. `lesson-preview` takes `title`, `dayLabel`, `pageImages`, `pageGlyphs`, `pageLabels` (parallel `[String]`, "" = none), `pageIndex`, `hasPrevious`, `hasNext`, and emits `onPage(Int)`, `onPreviousLesson`, `onNextLesson`, `onClose`; the container owns which lesson and page are showing. Rejected: one `itemCaptions: [[String]]` (the Day line would move with the card and could not renumber mid-drag) | (assumed at spec) 2026-12-10; inputs completed auto (recommended) 2026-12-10 |
| D17 | Watch lines | The shell already logs the push, so the container logs `WatchLog.note("lesson sort: …")` per drop (from and to places), preview open, close and lesson step, and save result, with no ids or titles. Rejected: a second line on open (duplicates the shell's) | (assumed at spec) 2026-12-10; corrected auto (recommended) 2026-12-10 |
| D18 | Apps | iPhone only, plus one server fixture | (assumed at brainstorm) |
| D19 | Opening and loading | The grid shows at once from the lessons in the store, taps working, drags off and Save muted, while `ProgramActions.loadProgram` reads every lesson page. When it lands, its order becomes the starting and the working order and drags turn on. A failed load: 401 signs out; cancelled is silent; 404 shows "This program is no longer available" and pops; anything else shows "Couldn't load the lessons" with Retry and the grid stays still. Rejected: dragging before the load (a lesson missing from the store makes the server refuse the whole order) | auto (recommended) 2026-12-10 |
| D20 | Page image memory | `Ui2ImageCache` never evicts, so 220 pt pages are kept only for the showing lesson and the ones directly before and after it; pages outside that, and all of them when the overlay closes, are removed through a new `Ui2ImageCache.remove(for:)`. The 220 pt render has its own cache key, so it never replaces a rail image. Rejected: keeping every page (about 4 MB each, over 100 MB for a month-long program) | auto (recommended) 2026-12-10 |
| D21 | VoiceOver | A card reads its title ("Day n" when untitled) and "position n of m", opens the preview on activate, and keeps "Move earlier" and "Move later". In the overlay only its own elements are reachable: ✕ reads "Close", a page reads its activity title and "page n of m", "Previous lesson" and "Next lesson" are actions (absent at the ends), and the escape gesture closes it. Nothing visible is added. Rejected: gestures only (VoiceOver users could not change lesson) | auto (recommended) 2026-12-10 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/programs/:id/reorder-lessons` (existing, unchanged) | server | iphone | userSession; the program's manager | `{ lessonOrder: string[] }`, exactly the program's live lesson ids | `{ success: true, program }` | 401 no session · 400 `VALIDATION` set mismatch · 404 not manageable or not found · 500 |
| `GET /api/programs/:id?lessonPage&lessonLimit` (existing, unchanged) | server | iphone | userSession; the program's manager | — | `{ success, program: { …, lessons[] }, media, pagination }` | 401 · 404 gone or not manageable · 500 |

## Schema & API changes

No schema change (established 2026-12-10).

## server

- A fixture layer `server/fixtures/screens/lesson-sort.ts` with the D14 program, fixed ids in `server/fixtures/ids.ts`, documented in `server/fixtures/README.md`, and added to the layer list `server/fixtures/__tests__/home-dashboard.test.ts` asserts. Supported activity kinds only (owner rule: samples show supported features only).

## iphone

- **d2m (handover):** `activity-sort` gains its title, captions and tap (D3, D6, D16, D21); `new:lesson-preview` from Figma 4933:44894 (D7, D8, D9, D16, D21); C-020 and C-021 gain the second header glyph and study-program-home passes it through (D5, D16); `Ui2ImageCache.remove(for:)` (D20). Nothing under `MakeReadyUI/` is hand-edited. Requirements from this SPEC committed as the reference.
- **`ProgramActions.reorderLessons`:** sends through `requestWithStatus`, so a 400 or 404 can be told apart (F2), and upserts the returned program and its lessons (F1).
- **`ActivityThumbnail`:** takes the width to draw at (112 default, 220 for the overlay), part of the cache key (D9, D20).
- **`UI2Destination.lessonSort(programId:)`:** routed in `UI2Shell.page(for:)`, listed in `isFullScreen` (D15).
- **`LessonSortContainer` + `LessonSortModel` (new), `UI2/Containers/Programs`:** maps the program's lessons from `AppState` to cards (first activity's rail image, captions), holds the working order, `saveEnabled`, the load (D19), the save (D10, D12), the discard confirm and the edge-swipe veto (D13), the overlay's lesson and page (D8), the overlay page images and their eviction (D9, D20), and D17. The load and reorder calls are injectable, as in `ActivitySortModel.Ops`. The overlay is presented through the shell's `.ui2OverlayHost()` (`hostedOverlay`), never `.sheet` or `.fullScreenCover`.
- **`StudyProgramHomeContainer`:** passes `showsSortLessons` when the loaded program has 2 or more lessons, and wires `onSortLessons` to push the destination.

## Testing

**server:** the fixture's own test in the existing fixtures test form: ids clear of other layers, 8 lessons, one with no activities.

**iphone (`iphone-xctest`):**
- `LessonSortModelTests`: a move changes the order, renumbers captions and enables Save; moving back disables it (D1, D3); Save sends exactly the full id list in the new order (D10); a failure keeps the order, a 400 and a 404 use the D12 wording without Retry; drags are off until the load lands and its order becomes the starting order (D19); the edge swipe does nothing while the overlay is open (D13); back with and without changes (D13); the overlay steps lessons in the working order and stops at the ends (D8); an empty lesson gives one empty page (D9).
- `ProgramActionsTests`: a reorder stores the returned lesson positions, so `lessonsFor(programId:)` gives the new order, and a 400 keeps its status (D10, D12).
- `ActivityThumbnailTests`: the 112 and 220 keys differ (D20). `UI2ShellModelTests`: `.lessonSort` is full screen (D15).
- `ActivitySortScreenContractTests`: the new inputs' defaults, and the slot maths with captions (D16).
- `StudyProgramHomeContainerTests`: the sort accessory shows at 2+ lessons and not at 1 (D5).
- d2m captures: `activity-sort` with captions at rest and mid-drag (Days renumbered); `lesson-preview` at a middle page, at a first page, and for an empty lesson; the Lessons header with the accessory.

**Cross-app E2E:** none, one app.

**Human walk (the owner's phone):**
1. Open "Lesson Sort Samples": the Lessons header shows the sort icon; "YouTube Samples" (one lesson) does not.
2. Sort lessons shows 8 cards, each the lesson's first activity with "Day n" and its title; the empty lesson has the empty look. Save is muted.
3. Tap a card: the dark overlay shows its title and DAY n; swipe sideways through its activities; swipe up/down to the lessons around it; ✕ returns to the grid.
4. Long-press the 7th card, drag it to second: the Days renumber as it moves, Save enables. Open the preview: up/down follows the new order.
5. Drag it back: Save mutes. Move it again, Save: back on the program page with the new order and Days.
6. Move one, tap back: "Discard changes" appears; Discard leaves the order unchanged.

## Out of scope

- Moving an activity from one lesson to another.
- Editing a lesson or activity from the grid or the overlay.
- Re-dating schedules already created when the order changes.
- The web client.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | contract: `ProgramActions.reorderLessons` upserts only the program (`iphone/MakeReady/State/Actions/ProgramActions+Lessons.swift:96`), while the program page sorts by each stored lesson's `position` (`AppState.swift:723`), so after Save the page would still show the old order. The response already carries the lessons | D10, §iphone |
| F2 | contract: the same action posts through `APIClient.post`, which turns a 400 into a plain `APIError.serverError` (`APIClient.swift:181-201`), so D12's 400 rule could never fire | §iphone: `requestWithStatus` |
| F3 | D11 said schedules follow the order directly. Enrolling reads the published version (`enrollments.ts:240`), a position-only change counts as a publish (`program-publish.service.ts:29`), and sync lays out automatic enrollments again (`enrollment-sync.ts:139-188`). Saving also relabels "Day n" on lessons already scheduled, which read the live position (`study-enrollment-view.ts:76`, `enrollment-lessons.ts:72`, `og-meta.ts:131`). This is how the web's reorder behaves today | corrected in place: D11, §Apps blast radius; no server change |
| F4 | `ActivitySortScreen` has a fixed "Sort activities" title and a fixed row height, and its Day line would have travelled with the dragged card | D16 |
| F5 | C-020's accessory holds one glyph button, and C-021 has no sort glyph (`SectionHeader.swift:34`, `GlyphButton.swift:36`) | D16, §iphone (d2m) |
| F6 | The spec named no loading or load-failure behaviour; a partly loaded store would send an incomplete set | D19 |
| F7 | `Ui2ImageCache` is a dictionary that never evicts (`iphone/MakeReadyUI/Ui2ImageCache.swift`), and the rail render is 336 px wide, too soft for a 220 pt page | D9, D20 |
| F8 | With an unchanged order, a sideways swipe from the screen edge in the overlay would pop the page underneath it | D13 |
| F9 | build-time risk: one overlay takes sideways and vertical swipes, and a card takes a tap, a long-press drag and the grid's scroll. Captures cannot show any of it. A drag gesture there needs the repo's `HorizontalRail`/`horizontalPan` or a `// pan-ok:` reason (SwiftLint) | settled by the container wiring task's checks in the agent walk, then the owner's phone |
| F10 | build-time risk: the two screens, C-020, C-021 and the cache change come from d2m; the container cannot compile until they land | settled by the d2m task, which comes before the container task |
| F11 | found at plan: D8 fixed the overlay's gestures but not their distances, which the screen needs and tests pin | plan ruling: the axis is decided after 10 pt of travel; a page turns past 112 pt (half a page and its gap) or 224 predicted; a lesson steps past 80 pt or 160 predicted, the distances the app's action menu already dismisses at. The owner's phone is the final judge |

## Plan

The plan, task by task: `docs/features/lesson-sort/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · the "Lesson Sort Samples" fixture
- Phase 2 · Task 2 · d2m extends the sort grid, the Lessons header and the image cache
- Phase 2 · Task 3 · d2m builds the lesson preview overlay
- Phase 2 · Task 4 · the reorder action stores the new order
- Phase 2 · Task 5 · full-size page images, kept only for nearby lessons
- Phase 3 · Task 6 · the lesson sort model — order, load, save, overlay
- Phase 3 · Task 7 · the Sort lessons page and its overlay
- Phase 3 · Task 8 · the sort button on the program page
