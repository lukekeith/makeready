# lesson-sort — spec
> md · no ticket

## Idea

**Why.** A leader can now sort a lesson's activities on the iPhone (activity-sort), but cannot change the order of the
lessons themselves. The order of lessons is the program's day order, so a lesson in the wrong place means a wrong Day
for every group scheduled from then on. Leaders need to move any lesson to any day, and to look through lessons before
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
live lesson ids and rewrites their positions 1…n[^route]; `ProgramActions.reorderLessons` sends it and upserts the program[^action].
Nothing in UI 2.0 calls it yet. A lesson's position is its Day. Scheduled lessons already on a group's calendar are rows
with their own dates[^sched], so a reorder shapes later schedules only. The program page's Lessons header (C-020) carries one
accessory today, "N days" + add[^header]. `ActivityThumbnail` renders an activity document to an image (text, Bible, poll,
write, YouTube) and is what the rail's cards show[^thumb].

**Approaches considered.** One design: reuse the activity-sort grid, add one overlay screen, save through the existing
endpoint. Rejected: a second, separate grid screen for lessons (duplicates the drag, auto-scroll and gap logic that were
the hard part of activity-sort).

[^sort]: `iphone/MakeReadyUI/Screens/Programs/ActivitySortScreen.swift`, `iphone/MakeReady/UI2/Containers/Programs/ActivitySortContainer.swift`
[^route]: `server/src/routes/programs.ts:902`, `server/src/services/program-lessons.service.ts:318-331`
[^action]: `iphone/MakeReady/State/Actions/ProgramActions+Lessons.swift:84-100`
[^sched]: `server/prisma/schema.prisma:1176-1190`
[^header]: `iphone/MakeReadyUI/Screens/Programs/StudyProgramHomeScreen.swift:367-375`
[^thumb]: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:188`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Fixtures only: a program with 8 lessons (one with no activities) for the grid, the preview and the drag walk (D14). No route, service or schema change | §server |
| client | ⬜ | Nothing: the web app's lesson reorder is its own surface, and the endpoint used here is unchanged | — |
| iphone | ✅ | `activity-sort` gains captions and a tap (d2m); new `lesson-preview` overlay (d2m); the Lessons-header sort accessory (d2m); new destination, container and model | §iphone |

**Sequencing:** the server fixture first (nothing depends on it at compile time). On iphone, d2m's changes come before the
container, which compiles against their inputs.

**Backward compatibility:** no API or data shape changes. A released build sees nothing new.

**Blast radius:** a saved reorder changes every live lesson's position, so the Day numbers on the program page, in the
editor and in new enrollments' schedules follow it. Schedules already created keep their dates (D11).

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
| D3 | Caption | Under each card, two lines: "Day n" (n = its 1-based place in the working order, renumbering live as cards move) and the lesson title, one line, truncated with an ellipsis. Rejected: picture only (a first activity rarely identifies a lesson) | owner 2026-12-10 |
| D4 | Empty lessons | A lesson with no activities is a card like any other: draggable, captioned, tappable. Rejected: left out of the grid (the server refuses an order missing a lesson) | owner 2026-12-10 |
| D5 | Entry point | The program page's Lessons header (C-020) gets a sort glyph button (`arrow-up-down`, the glyph Sort activities uses) beside the "N days" + add accessory; it shows only when the program has 2 or more lessons, and pushes `lesson-sort`. Rejected: a "Sort lessons" row in each lesson's chevron menu (a program-wide action reached from one lesson) | owner 2026-12-10 (2-lesson rule assumed at spec 2026-12-10) |
| D6 | Sort activities keeps no tap | In `activity-sort`, a tap still does nothing (it passes no tap action). Only `lesson-sort` passes one. | (assumed at spec) 2026-12-10 |
| D7 | Tap → preview overlay | A tap on a card (not a long-press) opens `lesson-preview` over the grid: a dark full-screen overlay (Figma 4933:44894) with a close ✕ at the top centre, one row with the lesson title (left) and "DAY n" in `color-accent` (right), and a horizontal carousel of that lesson's activity pages, the current page centred and its neighbours peeking. Nothing else is drawn. ✕ closes it and returns to the grid unchanged. Rejected: a pushed page (loses the grid behind it) | owner 2026-12-10 |
| D8 | Overlay gestures | A sideways swipe moves one activity page (snapping, rubber-banding at the first and last). A vertical swipe moves to the previous or next lesson in the grid's **working** (unsaved) order, the title and DAY n updating and the carousel starting at that lesson's first activity; at the first or last lesson it rubber-bands. The overlay never changes the order. Rejected: this lesson's activities only (back and forth to compare lessons); one page per lesson (one page is not enough to judge a lesson) | owner 2026-12-10 |
| D9 | Overlay pages | Each page is the activity's `ActivityThumbnail` image rendered at the page's size (text, Bible, poll, write and YouTube rendered; video its poster), at the activity's 9:19.5 page shape. Nothing on a page is tappable. A lesson with no activities shows one empty page with "No activities yet". | (assumed at spec) 2026-12-10 |
| D10 | Save | Save sends the full working order through `ProgramActions.reorderLessons(programId:lessonIds:)` (the existing `POST /api/programs/:id/reorder-lessons`). While it runs, Save shows the C-076 spinner (C-040 `trailingLoading`) and drags and taps are blocked. On success the screen pops to the program page, which reads the upserted program. Rejected: saving each drop (a half-finished sort would be live, and back could not discard) | (assumed at spec) 2026-12-10 |
| D11 | Schedules | A reorder renumbers Days for schedules created later; `ScheduledLesson` rows already created keep their dates. No migration of existing schedules | (assumed at brainstorm) |
| D12 | Save failure | The screen stays with the leader's order; the top error banner shows "Couldn't save the order" with Retry (`surface: true`). A 400 `VALIDATION` (lessons added or deleted elsewhere) shows "This program changed. Reopen Sort lessons to try again." with no Retry | (assumed at spec) 2026-12-10 |
| D13 | Back with unsaved changes | Back with an unchanged order pops at once; with a changed order it opens the C-066 "Discard changes" confirm exactly as `ActivitySortContainer` does. Rejected: discard silently (loses work) | (assumed at spec) 2026-12-10 |
| D14 | Fixture | A program "Lesson Sort Samples" the dev-login leader manages, with 8 lessons: 7 with 1–4 activities of supported kinds (text, Bible, poll, write) and 1 with none, fixed ids clear of other layers | (assumed at spec) 2026-12-10 |
| D15 | Destination | `UI2Destination.lessonSort(programId:)`, full screen, pushed from study-program-home only; the overlay is part of the lesson-sort container, not a destination | (assumed at spec) 2026-12-10 |
| D16 | Screen purity | Both d2m screens are controlled. `activity-sort` gains `itemCaptions: [[String]]` (default empty) and `onTap: (Int) -> Void` (default no-op; a tap fires it only when passed). `lesson-preview` takes `title`, `dayLabel`, `pageImages: [String]`, `pageIndex`, `hasPrevious`, `hasNext`, and emits `onPage(Int)`, `onPreviousLesson`, `onNextLesson`, `onClose`; the container owns which lesson and page are showing | (assumed at spec) 2026-12-10 |
| D17 | Watch lines | `WatchLog.note` on open, per drop, preview open/close and lesson step, and save result | (assumed at spec) 2026-12-10 |
| D18 | Apps | iPhone only, plus one server fixture | (assumed at brainstorm) |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/programs/:id/reorder-lessons` (existing, unchanged) | server | iphone | userSession; the program's manager | `{ lessonOrder: string[] }`, exactly the program's live lesson ids | `{ success: true, program }` | 401 no session · 400 `VALIDATION` set mismatch · 404 not manageable or not found · 500 |

## Schema & API changes

No schema change (established 2026-12-10).

## server

- A fixture layer `server/fixtures/screens/lesson-sort.ts` with the D14 program, fixed ids in `server/fixtures/ids.ts`, documented in `server/fixtures/README.md`. Supported activity kinds only (owner rule: samples show supported features only).

## iphone

- **d2m (handover):** `activity-sort` gains `itemCaptions` and `onTap` (D3, D6, D16); `new:lesson-preview` from Figma 4933:44894 (D7, D8, D9, D16); study-program-home's Lessons header gains the sort accessory and an `onSortLessons` callback (D5). Requirements from this SPEC committed as the reference.
- **`UI2Destination.lessonSort(programId:)`:** routed in `UI2Shell.page(for:)`, listed in `isFullScreen` (D15).
- **`LessonSortContainer` + `LessonSortModel` (new), `UI2/Containers/Programs`:** maps the program's lessons from `AppState` to cards (first activity's rail image, captions), holds the working order, `saveEnabled`, the save (D10, D12), the discard confirm (D13), the overlay's lesson and page (D8), the overlay page images (D9), and D17.
- **`StudyProgramHomeContainer`:** wires `onSortLessons` to push the destination.

## Testing

**server:** the fixture's own test in the existing fixtures test form: ids clear of other layers, 8 lessons, one with no activities.

**iphone (`iphone-xctest`):**
- `LessonSortModelTests`: a move changes the order, renumbers captions and enables Save; moving back disables it (D1, D3); Save sends exactly the full id list in the new order (D10); a failure keeps the order, a 400 uses the D12 wording without Retry; back with and without changes (D13); the overlay steps lessons in the working order and stops at the ends (D8); an empty lesson gives one empty page (D9).
- `StudyProgramHomeContainerTests`: the sort accessory shows at 2+ lessons and not at 1 (D5).
- d2m captures: `activity-sort` with captions; `lesson-preview` at a middle page, at a first page, and for an empty lesson; the Lessons header with the accessory.

**Cross-app E2E:** none, one app.

**Human walk (the owner's phone):**
1. Open "Lesson Sort Samples": the Lessons header shows the sort icon; a one-lesson program does not.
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
