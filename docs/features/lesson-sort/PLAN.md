# Sort lessons — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A leader opens Sort lessons from the program page, looks through lessons full screen, drags them into a new order and saves it.

**Architecture:** On iPhone, d2m extends the `ActivitySortScreen` grid and the Lessons header and builds a `LessonPreviewScreen` overlay; an `@Observable` `LessonSortModel` owns the order, the load, the save and what the overlay shows; `LessonSortContainer` joins them. Save uses the existing reorder endpoint: no route, schema or wire shape changes. A server fixture gives the walk its program.

**Tech Stack:** server — TypeScript fixture layer, Prisma, Vitest. iphone — Swift 5 / SwiftUI (iOS 17), `@Observable` + Actions, XCTest in MakeReadyCaptureTests, d2m (handover lane).

**Spec:** `docs/features/lesson-sort/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(lesson-sort): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1 | The fixture world has "Lesson Sort Samples": 8 lessons, one of them empty |
| 2 | iphone | 2–5 | The d2m screens, the order-storing reorder action and the overlay's page images exist |
| 3 | iphone | 6–8 | A leader sorts and previews lessons from the program page and saves the order |

---

### Task 1: the "Lesson Sort Samples" fixture
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D4, D14

**Files:**
- Create: `server/fixtures/screens/lesson-sort.ts` — the layer's `full` scenario
- Modify: `server/fixtures/ids.ts:184` — `LESSON_SORT_IDS` after `ACTIVITY_SORT_IDS`, and `lessonSort` in `FIXTURE_IDS` beside `activitySort`
- Modify: `server/fixtures/README.md:137` — a "What `full` makes non-empty on the lesson sort page" section after the activity sort page's
- Modify: `server/fixtures/__tests__/home-dashboard.test.ts:105-140` — `'lesson-sort'` between `'invites-home'` and `'library-home'` in the layer list, and in the test's name
- Test: `server/fixtures/__tests__/lesson-sort.test.ts` — the layer over a fake context

**Interfaces:**
- Consumes: `writeVersions`, `fixtureId`, and `textObject`, `textDocument`, `textBlock`, `scriptureBlock`, `bibleDocument`, `writeDocument`, `pollDocument` from `activity-documents.ts`
- Produces: `LESSON_SORT_IDS` — `programId` (program 218), `lessonIds` (lessons 218001–218008 in day order), `draftVersionIds` (lesson versions 218001–218008 in day order); `full` — takes the fixture context, returns nothing

**Behaviour:**
- the program is "Lesson Sort Samples", 8 days, in the fixture org, created and led by the fixture user, `isPublished` false (D14)
- each lesson holds one DRAFT version and nothing published (D14)
- version titles in day order: "Start here", "Grace meets us first", "Who is your neighbour?", "Learning to forgive the people who have hurt us the most", "Write it down", "Rest day", "Light in the dark", "Looking back" (D14)
- activity kinds in day order: text+bible · bible+text+poll · poll+text · text+write+bible+poll · write · none · bible+text+write · text+poll (D4, D14)
- every activity has its own title, line, verse or question, so every page is told apart by eye (D14)
- content activity ids run 2180001–2180017 in day and page order; activity keys are `fixture-lesson-sort-1` … `fixture-lesson-sort-17` (D14)
- no media, org, user or group is created; dates come from `ctx.daysAgo` (global constraint)

**Pattern:**
- `server/fixtures/screens/activity-sort.ts:49` — the whole layer; `server/fixtures/__tests__/activity-sort.test.ts:5` — `fakeCtx` and `run`, copied into the new test

**Tests:**
- `creates one unpublished program, 218, led by the fixture user` (D14)

```ts
it('creates one unpublished program, 218, led by the fixture user', async () => {
  const { program } = await run()
  expect(program).toMatchObject({
    id: fixtureId('program', 218), name: 'Lesson Sort Samples', days: 8, isPublished: false,
    creatorId: FIXTURE_USER_ID, leaderId: FIXTURE_USER_ID, organizationId: FIXTURE_ORG_ID,
  })
  expect(LESSON_SORT_IDS.lessonIds).toEqual([1, 2, 3, 4, 5, 6, 7, 8].map((n) => fixtureId('lesson', 218_000 + n)))
})
```

- `gives eight draft lessons, the sixth with no activities` (D4, D14)

```ts
it('gives eight draft lessons, the sixth with no activities', async () => {
  const { versions, rows } = await run()
  expect(versions.map((v) => [v.lessonId, v.status])).toEqual(LESSON_SORT_IDS.lessonIds.map((id) => [id, 'DRAFT']))
  const kinds = LESSON_SORT_IDS.draftVersionIds.map((id) => rows.filter((r) => r.lessonVersionId === id).map((r) => r.kind))
  expect(kinds).toEqual([
    ['text', 'bible'], ['bible', 'text', 'poll'], ['poll', 'text'], ['text', 'write', 'bible', 'poll'],
    ['write'], [], ['bible', 'text', 'write'], ['text', 'poll'],
  ])
})
```

- `tells every lesson and page apart` (D14)

```ts
it('tells every lesson and page apart', async () => {
  const { versions, rows } = await run()
  expect(new Set(versions.map((v) => v.title)).size).toBe(8)
  expect(Math.max(...versions.map((v) => v.title.length))).toBeGreaterThan(40)
  expect(rows.map((r) => r.id)).toEqual(Array.from({ length: 17 }, (_, i) => fixtureId('contentActivity', 2_180_001 + i)))
  for (const field of ['activityKey', 'title', 'document'] as const) {
    expect(new Set(rows.map((r) => JSON.stringify(r[field]))).size).toBe(17)
  }
})
```

- [ ] **Step 1: Write the listed tests and the new layer name in `home-dashboard.test.ts`**
- [ ] **Step 2: Commit verification on the two test files: watch them fail** — no `lesson-sort.js`
- [ ] **Step 3: Add the ids, the layer and the README section**
- [ ] **Step 4: Commit verification passes both, and the fixture typecheck**
- [ ] **Step 5: Commit** — `feat(lesson-sort): Lesson Sort Samples fixture`

### Task 2: d2m extends the sort grid, the Lessons header and the image cache
App: iphone
Phase: 2
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D1, D3, D4, D5, D6, D10, D16, D20, D21

**Files:**
- Create: `docs/features/lesson-sort/d2m-request.md` — the Interfaces and Behaviour below, D-rows quoted as rulings
- Modify (by d2m): `iphone/MakeReadyUI/Screens/Programs/ActivitySortScreen.swift:83,90,110-118,180-210,385-420` — title, captions, tap, row height
- Modify (by d2m): `iphone/MakeReadyUI/SectionHeader.swift:34,101-115` and `iphone/MakeReadyUI/GlyphButton.swift:36` — a second optional glyph button in `meta`; the `arrow-up-down` glyph
- Modify (by d2m): `iphone/MakeReadyUI/Screens/Programs/StudyProgramHomeScreen.swift:94,367-375` — the sort button's inputs
- Modify (by d2m): `iphone/MakeReadyUI/Ui2ImageCache.swift` — `remove(for:)`
- Modify (by d2m): `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift` — capture cases
- Test: `iphone/MakeReadyCaptureTests/ActivitySortScreenContractTests.swift` — the surface below

**Interfaces:**
- Produces: `ActivitySortScreen.State` gains `title` (string, default "Sort activities"), `itemCaptions` (list of strings, one per item, default empty) and `slotCaptions` (list of strings, one per place, default empty)
- Produces: `ActivitySortScreen` gains `onTap` — an optional callback taking the item's index, default nil
- Produces: `ActivitySortScreen.captionHeight` — the height one cell gains with captions, its gap under the picture included
- Produces: `ActivitySortScreen.rowPitch(hasCaptions:)` — takes a flag, returns the distance from one row's top to the next; `ActivitySortScreen.slot(at:count:columns:hasCaptions:)` — today's helper plus that flag, default false
- Produces: `StudyProgramHomeScreen.State.showsSortLessons` (default false) and the screen's `onSortLessons` callback (takes nothing, default no-op)
- Produces: `Ui2ImageCache.remove(for:)` — takes a URL, forgets its image, returns nothing

**Behaviour:**
- every default draws as today: Sort activities and other `meta` headers are pixel-unchanged (D6, D16)
- captions are drawn when `slotCaptions` is not empty: under the picture, 112 wide, leading-aligned, line 1 the place's caption ("Day n"), line 2 the item's caption, each one line with a tail ellipsis; an empty second line keeps its height; d2m picks the type styles and colours from existing tokens (D3)
- line 1 belongs to the place, line 2 to the item: while a card is held, every card, the held one included, shows line 1 of the place it would land in, before the drop (D3, D16)
- with captions the row is taller by `captionHeight`; the gap, drop slot, content height and auto-scroll all use it (D16)
- a tap anywhere on a cell calls `onTap` with its index; a hold is never also a tap, and a vertical swipe still scrolls; with `onTap` nil there is no tap and no button trait (D6, D16)
- `onTap` works while `dragEnabled` is false, and does nothing while `saving` is true (D10, D16)
- VoiceOver: with `onTap` set a cell is a button that calls it on activate; the rest of its VoiceOver stays (D21)
- the Lessons header with `showsSortLessons` draws `arrow-up-down` (VoiceOver "Sort") between "N days" and `add`, 24pt with a 44pt tap area that does not overlap `add`'s; it calls `onSortLessons`, `add` still calls `onAddLesson` (D5, D16)
- captures, silent: captions at rest (8 items, one empty, one long title, one blank) at 440 and 375 wide, and the 7th card held over place 2 (Days renumbered); the Lessons header with the sort button (D3, D4, D5)
- build-time risk F10: Task 7 cannot compile until this and Task 3 land (F10)

**Tests:**
- `testDefaultsAreARestingGrid` — extended (D6, D16)

```swift
XCTAssertEqual(s.title, "Sort activities")
XCTAssertEqual([s.itemCaptions, s.slotCaptions], [[], []])
XCTAssertNil(ActivitySortScreen(state: s).onTap)
XCTAssertFalse(StudyProgramHomeScreen.State.populated.showsSortLessons)
```

- `testCaptionsMakeTheRowsTaller` — the drag's slot maths follows the taller cells (D16)

```swift
func testCaptionsMakeTheRowsTaller() {
    let plain = ActivitySortScreen.rowPitch(hasCaptions: false), tall = ActivitySortScreen.rowPitch(hasCaptions: true)
    XCTAssertGreaterThan(ActivitySortScreen.captionHeight, 0)
    XCTAssertEqual(tall, plain + ActivitySortScreen.captionHeight, accuracy: 0.01)
    func slot(_ y: CGFloat, _ captions: Bool) -> Int {
        ActivitySortScreen.slot(at: CGPoint(x: 10, y: y), count: 8, columns: 3, hasCaptions: captions)
    }
    XCTAssertEqual([slot(tall - 1, true), slot(tall + 1, true)], [0, 3])
    XCTAssertEqual(slot(tall - 1, false), 3)
}
```

- `testTheImageCacheForgetsAnImage` (D20)

```swift
func testTheImageCacheForgetsAnImage() {
    let url = URL(string: "test://\(UUID().uuidString)")!
    Ui2ImageCache.shared.seed(UIImage(), for: url)
    Ui2ImageCache.shared.remove(for: url)
    XCTAssertNil(Ui2ImageCache.shared.image(for: url))
}
```

- the tap, live Day lines, VoiceOver and header button: d2m's captures and the agent walk (D3, D5, D21)

- [ ] **Step 1: Check that you have the `d2m-channel` MCP tools** — if not, report BLOCKED at once so the build dispatches a general-purpose agent; never hand-edit a handover change instead
- [ ] **Step 2: Write `d2m-request.md` and commit it on this branch** — d2m reads it from the branch; this commit and d2m's own are the exception to one commit per task
- [ ] **Step 3: `check_project_change`** for each subject: `activity-sort`, `C-020`, `C-021`, `study-program-home`, and the image cache; edit a `fast` lane by its rules, send a `handover` lane through `request_project_change` on branch `builder/lesson-sort` with the request doc as reference. `C-020` and `C-021` go before `study-program-home`
- [ ] **Step 4: `wait_project_change` on each until done, again on `timedOut`** — settle handbacks from SPEC §Decisions, listing each answer in the report; these have no Figma, so a frozen-snapshot stop does not apply
- [ ] **Step 5: Confirm the edits are in this worktree**, check each capture against the Behaviour and send back what differs
- [ ] **Step 6: Write the contract tests and have commit verification pass them and that file's existing ones** — a failure goes back to d2m
- [ ] **Step 7: Commit what d2m left uncommitted, with the tests** — `feat(lesson-sort): d2m captions, tap and the Lessons sort button`; `report_project_change` for a `fast` lane

### Task 3: d2m builds the lesson preview overlay
App: iphone
Phase: 2
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D7, D8, D9, D16, D21

**Files:**
- Create: `docs/features/lesson-sort/d2m-lesson-preview.md` — the Interfaces and Behaviour below, D-rows quoted as rulings
- Create (by d2m): `iphone/MakeReadyUI/Screens/Programs/LessonPreviewScreen.swift` — the controlled overlay; d2m's own folder choice stands
- Modify (by d2m): `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift`, the Xcode project — capture cases, registration
- Test: `iphone/MakeReadyCaptureTests/LessonPreviewScreenContractTests.swift` — the surface below

**Interfaces:**
- Produces: `LessonPreviewScreen` — takes `state` and the callbacks `onPage` (a page index), `onPreviousLesson`, `onNextLesson`, `onClose` (each takes nothing), all defaulting to no-ops
- Produces: `LessonPreviewScreen.State`, Equatable — `title`, `dayLabel` (strings); `pageImages`, `pageGlyphs`, `pageLabels` (parallel lists of strings: a `Ui2ImageCache` URL, a `GlyphName` raw value, the activity title; `""` = none); `pageIndex` (default 0), `hasPrevious`, `hasNext` (default false)
- Produces: `LessonPreviewScreen.emptyLabel` — the string "No activities yet"
- Produces: `LessonPreviewScreen.Axis` — `horizontal` or `vertical`; `LessonPreviewScreen.axis(for:)` — takes a drag's translation (a size), returns the axis or nil
- Produces: `LessonPreviewScreen.page(from:translation:predicted:count:)` — takes the page, the sideways travel and predicted travel, and the page count; returns the page to settle on
- Produces: `LessonPreviewScreen.lessonStep(translation:predicted:hasPrevious:hasNext:)` — the same for vertical travel and the two flags; returns −1, 0 or 1

**Behaviour:**
- layout from Figma file `nVva9a2WvYmcWQo6zlHupO` node 4933:44894: a dark full-screen overlay, ✕ 24×24 at the top centre, one row with the title (left, one line, truncated) and `dayLabel` in `color-accent` (right), then the carousel; nothing else is drawn (D7)
- pages are C-079 ActivityScreenshot cards 220 wide at 440:956, 4 apart, the current one centred, its neighbours peeking; a page with no image shows its glyph (D9)
- a new image for a page swaps in place; empty page lists draw one empty C-079 page with "No activities yet" centred on it (D9)
- pages and the dark take no taps; only ✕ closes (D7, D9)
- one drag does one thing: its axis is nil until it has travelled 10 pt, then horizontal when the sideways part is the larger, else vertical, and it does not change until the finger lifts (D8)
- sideways: the carousel follows the finger and settles on at most one page away; it moves past 112 pt travelled or 224 predicted; past the first or last page it rubber-bands; `onPage` fires once, only when the page changed (D8, F11)
- vertical: up past 80 pt travelled or 160 predicted is the next lesson, down the previous; without one in that direction it rubber-bands back; on a step the old lesson slides out with the finger, the callback fires once and the new lesson's inputs slide in from the other side; a drag during that slide is ignored (D8, F11)
- a cancelled gesture settles back with no callback (D8)
- VoiceOver: the overlay is modal; ✕ reads "Close"; the current page reads its label (or "No activities yet") and "page n of m"; a three-finger sideways scroll moves a page; "Previous lesson" and "Next lesson" are actions, absent without one; the escape gesture calls `onClose` (D21)
- build-time risk F9: the two-way drag is one gesture on an overlay with no scroll view; a `DragGesture` needs a `// pan-ok:` reason (F9)
- captures, silent: a middle page, a first page, and an empty lesson (D9)

**Tests:**
- `testADragLocksToItsStartingDirection` (D8)

```swift
func testADragLocksToItsStartingDirection() {
    func axis(_ w: CGFloat, _ h: CGFloat) -> LessonPreviewScreen.Axis? { LessonPreviewScreen.axis(for: CGSize(width: w, height: h)) }
    XCTAssertNil(axis(4, -5))
    XCTAssertEqual([axis(-20, 8), axis(20, 8)], [.horizontal, .horizontal])
    XCTAssertEqual([axis(8, -20), axis(8, 20)], [.vertical, .vertical])
}
```

- `testASidewaysSwipeMovesOnePageAndStopsAtTheEnds` (D8)

```swift
func testASidewaysSwipeMovesOnePageAndStopsAtTheEnds() {
    func page(_ from: Int, _ t: CGFloat, _ p: CGFloat) -> Int {
        LessonPreviewScreen.page(from: from, translation: t, predicted: p, count: 3)
    }
    XCTAssertEqual([page(1, -120, -130), page(1, 120, 130), page(1, -60, -70)], [2, 0, 1])
    XCTAssertEqual([page(0, -60, -900), page(0, 300, 900), page(2, -300, -900)], [1, 0, 2])
    XCTAssertEqual(LessonPreviewScreen.page(from: 0, translation: -300, predicted: -900, count: 0), 0)
}
```

- `testAVerticalSwipeStepsALesson` — up is next, down is previous, none past the ends (D8)

```swift
func testAVerticalSwipeStepsALesson() {
    func step(_ t: CGFloat, _ p: CGFloat, _ prev: Bool = true, _ next: Bool = true) -> Int {
        LessonPreviewScreen.lessonStep(translation: t, predicted: p, hasPrevious: prev, hasNext: next)
    }
    XCTAssertEqual([step(-90, -90), step(90, 90), step(-40, -200), step(-40, -60)], [1, -1, 1, 0])
    XCTAssertEqual([step(-200, -400, true, false), step(200, 400, false, true)], [0, 0])
}
```

- `testDefaults` (D9, D16)

```swift
func testDefaults() {
    let s = LessonPreviewScreen.State(title: "T", dayLabel: "DAY 1", pageImages: [], pageGlyphs: [], pageLabels: [])
    XCTAssertEqual(s.pageIndex, 0)
    XCTAssertEqual([s.hasPrevious, s.hasNext], [false, false])
    XCTAssertEqual(LessonPreviewScreen.emptyLabel, "No activities yet")
}
```

- gesture feel, the slide and VoiceOver: the agent walk and the owner's phone (D8, D21, F9)

- [ ] **Step 1: Check that you have the `d2m-channel` MCP tools** — if not, report BLOCKED at once so the build dispatches a general-purpose agent; never hand-write the screen instead
- [ ] **Step 2: Write `d2m-lesson-preview.md` and commit it on this branch** — with d2m's own, the exception to one commit per task
- [ ] **Step 3: `request_project_change`** — subject `new:lesson-preview`, screen name "Lesson Preview", the Figma file and node above as its frame, `from` `activity-sort`, requirements `docs/features/lesson-sort/d2m-lesson-preview.md`, branch `builder/lesson-sort`
- [ ] **Step 4: `wait_project_change` until done, again on `timedOut`** — settle handbacks from SPEC §Decisions, listing each answer in the report
- [ ] **Step 5: Confirm the edits are in this worktree**, check each capture against the Figma frame and the Behaviour, and send back what differs
- [ ] **Step 6: Write the contract tests, register the file in the Xcode project, and have commit verification pass them** — a failure goes back to d2m
- [ ] **Step 7: Commit what d2m left uncommitted, with the tests** — `feat(lesson-sort): d2m lesson preview overlay`

### Task 4: the reorder action stores the new order
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D10, D12

**Files:**
- Modify: `iphone/MakeReady/State/Actions/ProgramActions+Lessons.swift:82-101` — `reorderLessons`
- Test: `iphone/MakeReadyCaptureTests/ProgramActionsTests.swift:190` — after the lesson-page tests

**Interfaces:**
- Produces: `ProgramActions.reorderLessons(programId:lessonIds:)` — unchanged name and arguments; still returns the program, now discardable

**Behaviour:**
- it posts the same body (`lessonOrder`, the ids in order) through `requestWithStatus`, so a 400 or 404 reaches the caller as `APIHTTPError` with its status and a 401 as `APIError.unauthorized` (D12, F2)
- on success it upserts the returned program and each lesson in it, in the same call, then persists once, so `lessonsFor(programId:)` gives the new order (D10, F1)
- on any failure it changes no store (D12)

**Pattern:**
- `iphone/MakeReady/State/Actions/ProgramActions.swift:308` — `loadProgram`'s request, decode and upsert

**Tests:**
- `testReorderLessonsStoresTheNewPositions` (D10)

```swift
func testReorderLessonsStoresTheNewPositions() async throws {
    seedTwoLessons()
    api.stub("POST", "/api/programs/p1/reorder-lessons",
             json: #"{"success":true,"program":"# + programJSON(#","lessons":["# + lessonJSON("l2", day: 1) + "," + lessonJSON("l1", day: 2) + "]") + "}")
    _ = try await actions.reorderLessons(programId: "p1", lessonIds: ["l2", "l1"])
    XCTAssertEqual(api.recordedStatusCalls.last?.body?["lessonOrder"] as? [String], ["l2", "l1"])
    XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.id), ["l2", "l1"])
    XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.position), [1, 2])
    XCTAssertNotNil(state.programs["p1"])
}
```

- `testReorderLessonsKeepsA400sStatusAndTheStores` (D12)

```swift
func testReorderLessonsKeepsA400sStatusAndTheStores() async {
    seedTwoLessons()
    api.errorFor = { _, _ in APIHTTPError(status: 400, message: nil) }
    var caught: Error?
    do { _ = try await actions.reorderLessons(programId: "p1", lessonIds: ["l2", "l1"]) } catch { caught = error }
    XCTAssertEqual((caught as? APIHTTPError)?.status, 400)
    XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.id), ["l1", "l2"])
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Commit verification on `ProgramActionsTests`: watch them fail** — the order stays l1, l2 and no status call is recorded
- [ ] **Step 3: Change `reorderLessons` to the Behaviour**
- [ ] **Step 4: Commit verification passes the suite**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `fix(lesson-sort): reordering lessons stores their new positions`

### Task 5: full-size page images, kept only for nearby lessons
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D9, D20

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:15-215` — the width to draw at
- Create: `iphone/MakeReady/UI2/Containers/Programs/LessonPageImages.swift` — which 220 pt renders stay cached
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj`
- Test: `iphone/MakeReadyCaptureTests/ActivityThumbnailTests.swift`
- Test: `iphone/MakeReadyCaptureTests/LessonPageImagesTests.swift`

**Interfaces:**
- Consumes: Task 2's `Ui2ImageCache.remove(for:)`
- Produces: `ActivityThumbnail.railWidth` (112) and `ActivityThumbnail.pageWidth` (220)
- Produces: `ActivityThumbnail.key(for:width:)`, `ActivityThumbnail.seed(_:media:width:fetch:cache:)` and every `render…` function, each with a `width` defaulting to `railWidth`
- Produces: `LessonPageImages` — a main-actor class; `show(_:media:seed:onLanded:)` takes activities in the order to draw them, the media map, an injectable async draw of one activity returning whether it landed (default `ActivityThumbnail.seed` at `pageWidth`) and a callback run after each landed page; `clear()` takes nothing

**Behaviour:**
- at 112 the key, the size and the pixels are exactly today's; at any other width the key gains a `w` query item, so a 220 render never replaces a rail image (D20)
- the 220 render is the same page, 220 × 956/440, at three pixels per point (D9)
- only the pages of the last `show` stay cached, nothing after `clear()`, and a page that finishes drawing after the window moved or closed goes at once; rail images are never removed (D20)

```text
wanted: Set<URL> = []; held: Set<URL> = []
show(pages): wanted = the pages' 220 keys, "" dropped
             for url in held − wanted: cache.remove(url); held.remove(url)
             for page in pages:
               stop if Task.isCancelled
               skip if its url is nil (a video), or no longer in wanted
               landed = await seed(page)
               if the cache has url: in wanted → held.insert(url), and if landed, onLanded()
                                     not in wanted → cache.remove(url)
clear():     wanted = []; remove every held url from the cache; held = []
```

**Tests:**
- `testTheOverlaysRenderHasItsOwnKeyAndSize` (D9, D20)

```swift
func testTheOverlaysRenderHasItsOwnKeyAndSize() async throws {
    let activity = summary("wide-\(UUID().uuidString)")
    let rail = ActivityThumbnail.key(for: activity), page = ActivityThumbnail.key(for: activity, width: ActivityThumbnail.pageWidth)
    XCTAssertEqual(rail, ActivityThumbnail.key(for: activity, width: 112))
    XCTAssertFalse(rail.contains("w="))
    XCTAssertNotEqual(rail, page)
    _ = await ActivityThumbnail.seed([activity], media: [:], width: ActivityThumbnail.pageWidth)
    XCTAssertNil(Ui2ImageCache.shared.image(for: try XCTUnwrap(URL(string: rail))))
    let image = try XCTUnwrap(Ui2ImageCache.shared.image(for: try XCTUnwrap(URL(string: page))))
    XCTAssertEqual(image.size.width, 220, accuracy: 0.5)
    XCTAssertEqual(image.size.height, 220 * 956 / 440, accuracy: 0.5)
}
```

- `LessonPageImagesTests` — its `summary(_:)` helper is `ActivityThumbnailTests`' text activity with a unique id; `cached` reads the shared cache at an activity's 220 key

```swift
func testOnlyTheShownPagesStay() async {
    let a = summary("a"), b = summary("b"), c = summary("c"), images = LessonPageImages()
    var landed = 0
    _ = await ActivityThumbnail.seed([a], media: [:])
    await images.show([a, b], media: [:], onLanded: { landed += 1 })
    XCTAssertEqual([cached(a), cached(b), cached(c)], [true, true, false])
    XCTAssertEqual(landed, 2)
    await images.show([b, c], media: [:], onLanded: { landed += 1 })
    XCTAssertEqual([cached(a), cached(b), cached(c)], [false, true, true])
    XCTAssertEqual(landed, 3)
    images.clear()
    XCTAssertEqual([cached(a), cached(b), cached(c)], [false, false, false])
    XCTAssertNotNil(Ui2ImageCache.shared.image(for: URL(string: ActivityThumbnail.key(for: a))!))
}

func testAPageDrawnAfterClosingIsDropped() async {
    let a = summary("late"), images = LessonPageImages()
    await images.show([a], media: [:], seed: { activity in
        let landed = await ActivityThumbnail.seed([activity], media: [:], width: ActivityThumbnail.pageWidth)
        images.clear()
        return landed
    }, onLanded: { XCTFail("landed after closing") })
    XCTAssertFalse(cached(a))
}
```

- [ ] **Step 1: Write the listed tests and register both new files in the Xcode project**
- [ ] **Step 2: Commit verification on both suites: watch them fail** — no `pageWidth`, no `LessonPageImages`
- [ ] **Step 3: Thread `width` through `ActivityThumbnail`, then write `LessonPageImages` to the pseudo-code**; `ruby iphone/scripts/capture-targets.rb`
- [ ] **Step 4: Commit verification passes both, and `ActivitySortContainerTests` and `StudyProgramHomeMapperTests` still pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(lesson-sort): overlay-size page images, kept for nearby lessons`

### Task 6: the lesson sort model — order, load, save, overlay
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D1, D4, D7, D8, D9, D10, D12, D13, D17, D19, D20

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/LessonSortModel.swift` — the order, and what a load, a save, a back and the overlay's steps mean
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj`
- Test: `iphone/MakeReadyCaptureTests/LessonSortModelTests.swift`

**Interfaces:**
- Consumes: `ProgramActions.loadProgram(id:)`; Task 4's `ProgramActions.reorderLessons(programId:lessonIds:)`; `AppState.lessonsFor(programId:)`
- Produces: `LessonSortModel` — made from a program id, lessons and `LessonSortModel.Ops` (default `live`)
- Produces: `LessonSortModel.Ops` — `load` takes the program id, returns the program's lessons in order; `reorder` takes the program id and the lesson ids
- Produces: `lessons`, `isLoaded`, `isSaving`, `lastError`, `hasChanges`, `dragEnabled`, `saveEnabled`; `move(from:to:)` returns whether it moved; `load()` returns `LoadOutcome` (`loaded`, `cancelled`, `signOut`, `gone`, `failed`, `ignored`); `save()` returns `SaveOutcome` (`saved`, `cancelled`, `signOut`, `changedElsewhere`, `failed`, `ignored`); `close()`
- Produces: `backAction` and `swipeAction`, each `pop`, `confirmDiscard` or `ignore`
- Produces: `openPreview(at:)` (a place; returns whether it opened), `closePreview()`, `showPage(_:)`, `stepLesson(by:)` (−1 or 1; returns whether it stepped), `previewIndex` (the showing lesson's place, nil when closed), `previewPage`, `previewWindow` (lessons: showing, next, previous; empty when closed)
- Produces: `LessonSortModel.pages(of:)` — takes a lesson, returns its activities in `position` order; `LessonSortModel.moveNote(from:to:)` and `LessonSortModel.stepNote(from:to:)` — take two places from 0, return a watch line

**Behaviour:**
- it opens with the given lessons sorted by `position`; until the load lands drags are off and Save muted, but the preview opens (D19)
- the loaded order becomes the starting and the working order; `live.load` runs `loadProgram`, then reads `lessonsFor` (D19)
- `hasChanges` compares lesson ids with the starting order, so moving back mutes Save (D1)
- a lesson with no activities is like any other (D4)
- save sends every lesson id in the working order; while it runs, moves, opening the preview, Back and the swipe do nothing (D10)
- a failed save keeps the order: 400 and 404 → `changedElsewhere`, 401 → `signOut`, cancelled → `cancelled`, anything else → `failed` (D12)
- a failed load: 404 → `gone`, which also closes the preview; 401, cancelled and the rest as for save (D19)
- `backAction`: `ignore` while saving, `confirmDiscard` with changes, else `pop`; `swipeAction` is `ignore` while the preview is open, else `backAction` (D13)
- after `close()` load and save return `ignored` (D13)
- the preview follows a lesson id; opening and stepping start at page 0; a step past either end does nothing, and the order never changes (D8)
- `showPage` clamps to the lesson's pages, 0 for an empty lesson (D9)
- a load landing under an open preview keeps the same lesson showing, its page clamped; if the lesson is gone the preview closes (D8, D19)
- watch lines count places from 1 and carry no id or title: "lesson sort: moved 7 → 2", "lesson sort: preview 3 → 4" (D17)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Programs/ActivitySortModel.swift:14` — the whole file, with its error sorting at `:118`

**Tests:** helpers: `lesson(_ id:, position:, activities: Int)` decodes a `Lesson` from JSON with that many text activities whose stored order is reversed; `makeModel(load:reorder:)` gives l1 (2 activities), l2 (none), l3 (3), with `ids(m)` its lesson ids
- `testTheGridIsStillUntilTheLoadLands` (D19)

```swift
func testTheGridIsStillUntilTheLoadLands() async {
    let m = makeModel(load: { _ in [self.lesson("l3", position: 1, activities: 3), self.lesson("l1", position: 2, activities: 2)] })
    XCTAssertEqual([m.dragEnabled, m.saveEnabled, m.move(from: 0, to: 1), m.openPreview(at: 0)], [false, false, false, true])
    let outcome = await m.load()
    XCTAssertEqual(outcome, .loaded)
    XCTAssertEqual(ids(m), ["l3", "l1"])
    XCTAssertEqual([m.dragEnabled, m.saveEnabled, m.hasChanges], [true, false, false])
    XCTAssertEqual(m.previewIndex, 1)   // still l1
}
```

- `testAMoveEnablesSaveAndMovingBackDisablesIt` (D1, D4)

```swift
func testAMoveEnablesSaveAndMovingBackDisablesIt() async {
    let m = makeModel(); _ = await m.load()
    XCTAssertTrue(m.move(from: 1, to: 0))
    XCTAssertEqual(ids(m), ["l2", "l1", "l3"])
    XCTAssertTrue(m.saveEnabled)
    XCTAssertTrue(m.move(from: 0, to: 1))
    XCTAssertFalse(m.saveEnabled)
    XCTAssertEqual([m.move(from: 1, to: 1), m.move(from: 0, to: 3)], [false, false])
}
```

- `testSaveSendsEveryLessonInTheNewOrder` (D10)

```swift
func testSaveSendsEveryLessonInTheNewOrder() async {
    var sent: [(String, [String])] = []
    var m: LessonSortModel!
    m = makeModel(reorder: { program, ids in
        sent.append((program, ids))
        XCTAssertEqual([m.isSaving, m.dragEnabled, m.move(from: 0, to: 1), m.openPreview(at: 0)], [true, false, false, false])
        XCTAssertEqual([m.backAction, m.swipeAction], [.ignore, .ignore])
    })
    _ = await m.load()
    let untouched = await m.save()
    XCTAssertEqual(untouched, .ignored)
    m.move(from: 2, to: 0)
    let outcome = await m.save()
    XCTAssertEqual(outcome, .saved)
    XCTAssertEqual(sent.map(\.0), ["p1"])
    XCTAssertEqual(sent.first?.1, ["l3", "l1", "l2"])
}
```

- `testFailuresAreSortedAndKeepTheOrder` (D12, D19)

```swift
func testFailuresAreSortedAndKeepTheOrder() async {
    let cases: [(Error, LessonSortModel.SaveOutcome, LessonSortModel.LoadOutcome)] = [
        (APIHTTPError(status: 400, message: nil), .changedElsewhere, .failed), (APIHTTPError(status: 404, message: nil), .changedElsewhere, .gone),
        (APIHTTPError(status: 500, message: nil), .failed, .failed), (APIError.unauthorized, .signOut, .signOut),
        (APIError.networkError(URLError(.cancelled)), .cancelled, .cancelled),
    ]
    for (error, saved, loaded) in cases {
        let m = makeModel(reorder: { _, _ in throw error }); _ = await m.load(); m.move(from: 2, to: 0)
        let saveOutcome = await m.save()
        XCTAssertEqual(saveOutcome, saved, "\(error)")
        XCTAssertEqual(ids(m), ["l3", "l1", "l2"])
        XCTAssertTrue(m.saveEnabled)
        let n = makeModel(load: { _ in throw error }); n.openPreview(at: 0)
        let loadOutcome = await n.load()
        XCTAssertEqual(loadOutcome, loaded, "\(error)")
        XCTAssertFalse(n.dragEnabled)
        XCTAssertEqual(n.previewIndex == nil, loaded == .gone)
    }
}
```

- `testBackAsksWithChangesAndTheSwipeRestsUnderThePreview` (D13)

```swift
func testBackAsksWithChangesAndTheSwipeRestsUnderThePreview() async {
    let m = makeModel(reorder: { _, _ in XCTFail("sent after leaving") }); _ = await m.load()
    XCTAssertEqual([m.backAction, m.swipeAction], [.pop, .pop])
    m.openPreview(at: 0)
    XCTAssertEqual(m.swipeAction, .ignore)
    m.closePreview(); m.move(from: 0, to: 1)
    XCTAssertEqual([m.backAction, m.swipeAction], [.confirmDiscard, .confirmDiscard])
    m.openPreview(at: 0)
    XCTAssertEqual(m.swipeAction, .ignore)
    m.close()
    let outcome = await m.save()
    XCTAssertEqual(outcome, .ignored)
}
```

- `testThePreviewStepsTheWorkingOrderAndStopsAtTheEnds` (D8, D9, D20)

```swift
func testThePreviewStepsTheWorkingOrderAndStopsAtTheEnds() async {
    let m = makeModel(); _ = await m.load()
    m.move(from: 2, to: 0)                                  // l3, l1, l2
    XCTAssertEqual(m.previewWindow.map(\.id), [])
    m.openPreview(at: 0)
    XCTAssertFalse(m.stepLesson(by: -1))
    m.showPage(2); XCTAssertEqual(m.previewPage, 2)
    m.showPage(9); XCTAssertEqual(m.previewPage, 2)
    XCTAssertTrue(m.stepLesson(by: 1))
    XCTAssertEqual([m.previewIndex, m.previewPage], [1, 0])
    XCTAssertEqual(m.previewWindow.map(\.id), ["l1", "l2", "l3"])   // showing, next, previous
    XCTAssertTrue(m.stepLesson(by: 1))
    m.showPage(1); XCTAssertEqual(m.previewPage, 0)         // l2 is empty
    XCTAssertFalse(m.stepLesson(by: 1))
    XCTAssertEqual(ids(m), ["l3", "l1", "l2"])
    m.closePreview(); XCTAssertNil(m.previewIndex)
}
```

- `testPagesFollowPositionAndNotesCountFromOne` (D2's first activity comes from this order; D17)

```swift
func testPagesFollowPositionAndNotesCountFromOne() {
    XCTAssertEqual(LessonSortModel.pages(of: lesson("l1", position: 1, activities: 3)).map(\.position), [1, 2, 3])
    XCTAssertEqual(LessonSortModel.moveNote(from: 6, to: 1), "lesson sort: moved 7 → 2")
    XCTAssertEqual(LessonSortModel.stepNote(from: 2, to: 3), "lesson sort: preview 3 → 4")
}
```

- [ ] **Step 1: Write the listed tests; register both files in the Xcode project**
- [ ] **Step 2: Commit verification on `LessonSortModelTests`: watch it fail** — no `LessonSortModel`
- [ ] **Step 3: Implement the model to the Behaviour**; `ruby iphone/scripts/capture-targets.rb`
- [ ] **Step 4: Commit verification passes it**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(lesson-sort): lesson sort model`

### Task 7: the Sort lessons page and its overlay
App: iphone
Phase: 3
Recipe: ios-error-surface
Decisions: D1, D2, D3, D4, D7, D8, D9, D10, D12, D13, D15, D17, D19, D20, D21

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/LessonSortContainer.swift` — joins model, screens, stores and shell
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:77,135` — the destination after `activitySort`, and its `isFullScreen` case
- Modify: `iphone/MakeReady/UI2/Shell/UI2Shell.swift:354` — its page
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj`
- Test: `iphone/MakeReadyCaptureTests/LessonSortContainerTests.swift`
- Test: `iphone/MakeReadyCaptureTests/UI2ShellModelTests.swift:445`

**Interfaces:**
- Consumes: Task 2's `ActivitySortScreen.State` and `onTap`; Task 3's `LessonPreviewScreen`; Task 5's `LessonPageImages`, `ActivityThumbnail.key(for:width:)` and `ActivityThumbnail.pageWidth`; all of Task 6's `LessonSortModel`
- Produces: `UI2Destination.lessonSort(programId:)`
- Produces: `LessonSortContainer.screenState(_:media:isCached:)` — takes the model, the media map and a check of a key, returns the grid's state; `LessonSortContainer.previewState(_:media:isCached:)` — the same inputs, returns the overlay's state or nil when closed
- Produces: `LessonSortContainer.saveBanner(for:)` and `LessonSortContainer.loadBanner(for:)` — take an outcome, return a `Banner` (`message`, `retries`) or nil

**Behaviour:**
- the title is "Sort lessons"; the item ids are lesson ids; each card's picture and glyph are its first page's by `StudyProgramHomeMapper.slideImage` and `ActivityEntry.slideGlyph`, `""` for an empty lesson or an image not cached yet (D1, D2, D4)
- line 1 is "Day n" by place, line 2 the lesson title, `""` when it has none; the VoiceOver label is the title, or "Day n" without one (D3, D21)
- a tap opens the overlay at that place; ✕ closes it; the grid underneath is unchanged (D7)
- the overlay shows the title, "DAY n" by working place, and one entry per page: the 220 pt render when cached, else the rail image when cached, else `""`; plus the glyph and the activity title; an empty lesson passes empty lists (D8, D9)
- the overlay is handed up with `hostedOverlay` when `ui2HostsOverlays` is true, else drawn in an `.overlay`; it crossfades by the host's default; never `.sheet` or `.fullScreenCover` (D7)
- while open, `LessonPageImages.show` gets the pages of `previewWindow`, again whenever the window changes, and its posters (http images) are loaded with `UI2ImageLoader.seed`; closing the overlay or leaving the page calls `clear()` (D9, D20)
- the grid's images are seeded as Sort activities does, from each lesson's first page (D2)
- load runs on appear; `failed` → "Couldn't load the lessons" with Retry; `gone` → "This program is no longer available" (`StudyProgramHomeContainer.goneMessage`), no Retry, then `popIfTop` after `pushSettle` (D19)
- save `failed` → "Couldn't save the order" with Retry; `changedElsewhere` → "This program changed. Reopen Sort lessons to try again." with no Retry; every banner is `recordError` with `surface: true`; `signOut` signs out; `cancelled` and `ignored` are silent (D12)
- `saved` pops with `popIfTop`, no reload (D10)
- Back follows `backAction`; the shell's edge swipe is vetoed unless `swipeAction` is `pop`, and a vetoed one opens the C-066 "Discard changes" confirm only for `confirmDiscard` (D13)
- `.lessonSort` is full screen and reached only by pushing (D15)
- watch lines: each drop and lesson step by the model's notes, "lesson sort: preview open", "lesson sort: preview closed", "lesson sort: saved", "lesson sort: save failed" (D17)
- build-time risk F9: in the running app check that a tap, a long-press drag and the grid's scroll each do only their own thing, and that the overlay's sideways and vertical swipes never mix; a fault in the screens goes back to d2m (F9)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Programs/ActivitySortContainer.swift:7` — the whole file
- `iphone/MakeReady/UI2/Containers/Groups/CoverViewerOverlay.swift:15` — the hosted presentation modifier

**Tests:** the helpers are Task 6's `lesson` and `makeModel`, copied; l2 is untitled here
- `testTheGridShowsTheWorkingOrder` (D1, D2, D3, D4, D21)

```swift
func testTheGridShowsTheWorkingOrder() async {
    let m = makeModel(); _ = await m.load()
    m.move(from: 2, to: 0)                                  // l3, l1, l2 (empty, untitled)
    let s = LessonSortContainer.screenState(m, media: [:], isCached: { _ in true })
    XCTAssertEqual(s.title, "Sort lessons")
    XCTAssertEqual(s.itemIDs, ["l3", "l1", "l2"])
    XCTAssertEqual(s.slotCaptions, ["Day 1", "Day 2", "Day 3"])
    XCTAssertEqual(s.itemCaptions, ["T-l3", "T-l1", ""])
    XCTAssertEqual(s.itemLabels, ["T-l3", "T-l1", "Day 3"])
    let first = m.lessons.map { LessonSortModel.pages(of: $0).first }
    XCTAssertEqual(s.itemImages, first.map { $0.map { StudyProgramHomeMapper.slideImage($0, media: [:]) } ?? "" })
    XCTAssertEqual(s.itemGlyphs, first.map { $0.map { ActivityEntry.slideGlyph(for: $0.kind) } ?? "" })
    XCTAssertEqual([s.saving, s.saveEnabled, s.dragEnabled], [false, true, true])
    XCTAssertEqual(LessonSortContainer.screenState(m, media: [:], isCached: { _ in false }).itemImages, ["", "", ""])
}
```

- `testTheOverlayShowsTheLessonAndItsBestImages` (D7, D8, D9)

```swift
func testTheOverlayShowsTheLessonAndItsBestImages() async throws {
    let m = makeModel(); _ = await m.load()
    let preview = { (m: LessonSortModel, cached: @escaping (String) -> Bool) in LessonSortContainer.previewState(m, media: [:], isCached: cached) }
    XCTAssertNil(preview(m, { _ in true }))
    m.openPreview(at: 0); m.showPage(1)
    let pages = LessonSortModel.pages(of: m.lessons[0])
    let rail = pages.map { ActivityThumbnail.key(for: $0) }
    let wide = pages.map { ActivityThumbnail.key(for: $0, width: ActivityThumbnail.pageWidth) }
    let s = try XCTUnwrap(preview(m, { _ in true }))
    XCTAssertEqual([s.title, s.dayLabel], ["T-l1", "DAY 1"])
    XCTAssertEqual([s.pageImages, s.pageLabels], [wide, pages.map(\.title)])
    XCTAssertEqual(s.pageGlyphs, pages.map { ActivityEntry.slideGlyph(for: $0.kind) })
    XCTAssertEqual(s.pageIndex, 1)
    XCTAssertEqual([s.hasPrevious, s.hasNext], [false, true])
    XCTAssertEqual(preview(m, { rail.contains($0) })?.pageImages, rail)
    XCTAssertEqual(preview(m, { _ in false })?.pageImages, ["", ""])
    m.stepLesson(by: 1)
    let empty = try XCTUnwrap(preview(m, { _ in true }))
    XCTAssertEqual([empty.title, empty.dayLabel], ["", "DAY 2"])
    XCTAssertEqual([empty.pageImages, empty.pageGlyphs, empty.pageLabels], [[], [], []])
    XCTAssertEqual([empty.hasPrevious, empty.hasNext], [true, true])
}
```

- `testBannersAndTheirRetry` (D12, D19)

```swift
func testBannersAndTheirRetry() {
    typealias Page = LessonSortContainer
    XCTAssertEqual(Page.saveBanner(for: .failed), .init(message: "Couldn't save the order", retries: true))
    XCTAssertEqual(Page.saveBanner(for: .changedElsewhere), .init(message: "This program changed. Reopen Sort lessons to try again.", retries: false))
    XCTAssertEqual(Page.loadBanner(for: .failed), .init(message: "Couldn't load the lessons", retries: true))
    XCTAssertEqual(Page.loadBanner(for: .gone), .init(message: "This program is no longer available", retries: false))
    for quiet in [LessonSortModel.SaveOutcome.saved, .cancelled, .signOut, .ignored] { XCTAssertNil(Page.saveBanner(for: quiet)) }
    for quiet in [LessonSortModel.LoadOutcome.loaded, .cancelled, .signOut, .ignored] { XCTAssertNil(Page.loadBanner(for: quiet)) }
}
```

- `testLessonSortIsFullScreen` — in `UI2ShellModelTests` (D15)

```swift
func testLessonSortIsFullScreen() { XCTAssertTrue(UI2Destination.lessonSort(programId: "p1").isFullScreen) }
```

- presentation, the confirm, the pop and the gestures: the agent walk (D7, D10, D13, F9)

- [ ] **Step 1: Write the listed tests; register both files in the Xcode project**
- [ ] **Step 2: Commit verification on `LessonSortContainerTests` and `UI2ShellModelTests`: watch them fail** — no `lessonSort`
- [ ] **Step 3: Add the destination and its page, then the container to the Behaviour**; `ruby iphone/scripts/capture-targets.rb`
- [ ] **Step 4: Commit verification passes both**; `/transition-review` on the diff; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(lesson-sort): Sort lessons page and lesson preview`

### Task 8: the sort button on the program page
App: iphone
Phase: 3
Recipe: test-driven-development · tiny
Decisions: D5, D15

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeMapper.swift:34` — `showsSortLessons`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:113` — `onSortLessons`
- Test: `iphone/MakeReadyCaptureTests/StudyProgramHomeContainerTests.swift:60`

**Interfaces:**
- Consumes: Task 2's `StudyProgramHomeScreen.State.showsSortLessons` and `onSortLessons`; Task 7's `UI2Destination.lessonSort(programId:)`

**Behaviour:**
- the button shows when the program is in the store and it has 2 or more lessons, and is absent below that (D5)
- a tap pushes `.lessonSort` for this program, proved by the agent walk (D5, D15)

**Tests:**
- `testSortLessonsNeedsTwoLessons` — `StudyProgram` and `Lesson` decoded from JSON, as `ProgramActionsTests` builds them (D5)

```swift
func testSortLessonsNeedsTwoLessons() {
    func shows(_ program: StudyProgram?, _ lessons: [Lesson]) -> Bool {
        StudyProgramHomeMapper.state(.init(name: "", program: program, lessons: lessons, enrollments: [], failed: false, activeDay: 1),
                                     timeZone: .current).showsSortLessons
    }
    let two = [lesson("l1", position: 1), lesson("l2", position: 2)]
    XCTAssertEqual([shows(program, two), shows(program, [two[0]]), shows(program, []), shows(nil, two)], [true, false, false, false])
}
```

- [ ] **Step 1: Write the listed test**
- [ ] **Step 2: Commit verification on `StudyProgramHomeContainerTests`: watch it fail** — the first case is false
- [ ] **Step 3: Set the flag in the mapper and wire the push in the container**
- [ ] **Step 4: Commit verification passes it and `StudyProgramHomeMapperTests`**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(lesson-sort): sort button on the program page`
