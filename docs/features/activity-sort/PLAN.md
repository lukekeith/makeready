# Sort activities — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A leader opens Sort activities from a lesson's menu, drags the lesson's activity previews into a new order in a grid, and saves it.

**Architecture:** A server fixture gives the walk a nine-activity lesson. On iPhone, d2m builds a controlled `ActivitySortScreen` that draws the grid and reports each drop; an `@Observable` `ActivitySortModel` owns the working order, the draft load and the save through the existing `ActivityActions`; `ActivitySortContainer` joins them, and the program page's lesson menu pushes it. No route, schema or wire shape changes.

**Tech Stack:** server — TypeScript fixture layer, Prisma, Vitest. iphone — Swift 5 / SwiftUI (iOS 17), `@Observable` + Actions, XCTest in MakeReadyCaptureTests, d2m (handover lane).

**Spec:** `docs/features/activity-sort/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(activity-sort): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1 | The fixture world has "Sort Samples": a lesson with 9 activities and one with 1 |
| 2 | iphone | 2–5 | A leader sorts a lesson's activities from the program page's lesson menu and saves the order |

---

### Task 1: the "Sort Samples" fixture
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D13, D17

**Files:**
- Create: `server/fixtures/screens/activity-sort.ts` — the layer's `full` scenario
- Modify: `server/fixtures/ids.ts:174` — `ACTIVITY_SORT_IDS` after `YOUTUBE_EDITOR_IDS`, and its entry in `FIXTURE_IDS` beside `youtubeEditor`
- Modify: `server/fixtures/README.md:136` — a "What `full` makes non-empty on the activity sort page" section after the activity picker's
- Modify: `server/fixtures/__tests__/home-dashboard.test.ts:106-111` — `'activity-sort'` after `'activity-new'` in the layer list and in the test's name
- Test: `server/fixtures/__tests__/activity-sort.test.ts` — the layer over a fake context

**Interfaces:**
- Consumes: `writeVersions`, `seedSampleMedia` (media and video ids from a base number), the document builders in `activity-documents.ts`, `fixtureId`
- Produces: `ACTIVITY_SORT_IDS` — `programId` (program 217), `lessonIds` (lessons 217001 and 217002, in day order), `draftVersionIds` (lesson versions 217001 and 217002, in day order); `full` — takes the fixture context, returns nothing

**Behaviour:**
- the program is "Sort Samples", 2 days, in the fixture org, created and led by the fixture user, `isPublished` false (D17)
- both lessons hold one DRAFT version each and nothing published (D17)
- day 1 holds nine activities in this order of kinds: text, text, bible, text, video, text, bible, text, text; day 2 holds one text (D17)
- each activity has its own title and its own page: every text page shows a different short line and every Bible page a different verse, so nine previews are told apart by eye (D17)
- activity titles on day 1 are, in order: Welcome, Opening prayer, John 3:16, Big idea, Watch, Think it over, John 1:3, Try this week, Closing prayer (D17)
- content activity ids are 2170001–2170009 and 2170011; activity keys are `fixture-sort-1` … `fixture-sort-9` and `fixture-sort-single`; sample media starts at 2170000 (D17)
- dates come from `ctx.daysAgo`, and nothing runs at import time (global constraint)

**Pattern:**
- `server/fixtures/screens/youtube-editor.ts:13` — a layer with named ids
- `server/fixtures/activity-samples.ts:78` — text, Bible and video documents
- `server/fixtures/__tests__/activity-new.test.ts:6` — the fake context; add `media.create` and `video.create`, and whichever program and lesson calls the layer makes

**Tests:** `run()` runs `full` over the fake context and returns what it wrote: `program`, the lesson `versions` and the activity `rows`
- `uses program 217, clear of the other layers` (D17)

```ts
it('uses program 217, clear of the other layers', () => {
  expect(ACTIVITY_SORT_IDS.programId).toBe(fixtureId('program', 217))
  expect(ACTIVITY_SORT_IDS.lessonIds).toEqual([fixtureId('lesson', 217_001), fixtureId('lesson', 217_002)])
})
```

- `creates one unpublished program led by the fixture user` (D17)

```ts
it('creates one unpublished program led by the fixture user', async () => {
  const { program } = await run()
  expect(program).toMatchObject({
    id: ACTIVITY_SORT_IDS.programId, name: 'Sort Samples', days: 2, isPublished: false,
    creatorId: FIXTURE_USER_ID, leaderId: FIXTURE_USER_ID, organizationId: FIXTURE_ORG_ID,
  })
})
```

- `gives day 1 nine activities and day 2 one, as drafts` (D17)

```ts
it('gives day 1 nine activities and day 2 one, as drafts', async () => {
  const { versions, rows } = await run()
  expect(versions.map((v) => [v.lessonId, v.status])).toEqual(ACTIVITY_SORT_IDS.lessonIds.map((id) => [id, 'DRAFT']))
  const [day1, day2] = ACTIVITY_SORT_IDS.draftVersionIds.map((id) => rows.filter((r) => r.lessonVersionId === id))
  expect(day1.map((r) => r.kind)).toEqual(['text', 'text', 'bible', 'text', 'video', 'text', 'bible', 'text', 'text'])
  expect(day1.map((r) => r.position)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9])
  expect(day2.map((r) => r.kind)).toEqual(['text'])
})
```

- `gives every activity its own id, key, title and page` (D17)

```ts
it('gives every activity its own id, key, title and page', async () => {
  const { rows } = await run()
  const day1 = rows.slice(0, 9)
  for (const field of ['id', 'activityKey'] as const) expect(new Set(rows.map((r) => r[field])).size).toBe(10)
  expect(day1.map((r) => r.title)).toEqual(['Welcome', 'Opening prayer', 'John 3:16', 'Big idea', 'Watch', 'Think it over', 'John 1:3', 'Try this week', 'Closing prayer'])
  expect(new Set(day1.map((r) => JSON.stringify(r.document))).size).toBe(9)
})
```

- [ ] **Step 1: Write the listed tests and extend the layer list in `home-dashboard.test.ts`**
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/activity-sort.test.ts fixtures/__tests__/home-dashboard.test.ts`, watch them fail** — module not found, and the layer list differs
- [ ] **Step 3: Add `ACTIVITY_SORT_IDS`, the layer and the README section**
- [ ] **Step 4: Run the same command and `npx tsc --noEmit -p fixtures/tsconfig.json`, watch them pass**
- [ ] **Step 5: Commit** — `feat(activity-sort): Sort Samples fixture`

### Task 2: d2m builds the Sort activities screen and the header's save spinner
App: iphone
Phase: 2
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D4, D5, D6, D7, D8, D9, D11, D15, D18, D21

**Files:**
- Create: `docs/features/activity-sort/d2m-request.md` — the screen's requirements: the Interfaces and Behaviour below, with the D-rows quoted as rulings
- Create (by d2m): `iphone/MakeReadyUI/Screens/Programs/ActivitySortScreen.swift` — the controlled screen; d2m's own folder choice stands
- Modify (by d2m): `iphone/MakeReadyUI/PageHeader.swift:161-173` — `backAndLink` honours `trailingLoading`
- Modify (by d2m): `iphone/MakeReadyCaptureTests/ViewRegistry.swift`, `iphone/MakeReadyCaptureTests/CaptureFixture.swift`, the Xcode project — capture cases and registration
- Test: `iphone/MakeReadyCaptureTests/ActivitySortScreenContractTests.swift` — the surface below

**Interfaces:**
- Produces: `ActivitySortScreen` — takes `state` and the callbacks `onMove`, `onBack`, `onSave`, each defaulting to a no-op
- Produces: `ActivitySortScreen.State`, Equatable — `itemIDs`, `itemImages`, `itemGlyphs`, `itemLabels`, four parallel lists of strings in display order (an image is a `Ui2ImageCache` URL, a glyph a `GlyphName` raw value, `""` = none), and the flags `saving` (default false), `saveEnabled` (default false), `dragEnabled` (default true)
- Produces: `onMove` — takes two integers, the item's index before the drop and its index in the list after it
- Produces: `ActivitySortScreen.columns(width:)` — takes the screen width, returns the previews per row
- Produces: `ActivitySortScreen.slot(at:count:columns:)` — takes a point measured from the grid's top-left corner in scrolled content, the item count and the column count; returns the index under it
- Produces: `ActivitySortScreen.autoScrollSpeed(fingerY:height:)` — takes the finger's distance from the top of the visible grid and that grid's height, returns points per second, negative upwards

**Behaviour:**
- the header is C-040 `backAndLink`: back chevron, title "Sort activities", trailing "Save"; Save is muted and takes no taps unless `saveEnabled` (D6)
- with `trailingLoading` true, `backAndLink` draws the C-076 spinner in place of its label and takes no taps, as `textButtons` does; the default stays false, so every existing header draws as today; `saving` drives it here (D9, D18)
- the grid is C-079 previews 112 wide, 4 apart both ways, inside 16 page margins and leading-aligned; per row `floor((width − 32 + 4) / 116)`, at least 1; it scrolls vertically under the pinned header (D4, D5)
- a system-length long-press lifts a preview: slight scale up, shadow, one light haptic; it then follows the finger, the others slide to open a gap at the slot under the finger, and letting go drops it there (D7)
- a plain vertical swipe that starts on a preview scrolls the grid and never lifts one; a tap does nothing (D7, build-time risk F7)
- `onMove` fires once, on the drop, and not at all when the preview lands where it started or the gesture is cancelled (D15)
- the slot is the cell that holds the point, with the column clamped to the row and the index to the first and last item: cells are 116 wide and 112 × 956 / 440 + 4 tall (D5, D7)
- within 64 pt of the visible grid's top or bottom edge the grid scrolls that way while an item is held: 0 pt/s at 64 pt rising in a straight line to 600 pt/s at the edge, stopping at the content's ends; the held preview stays under the finger and the gap follows (D8; the 600 is a plan ruling, build-time risk F7)
- `dragEnabled` false: nothing lifts, scrolling still works, nothing is dimmed; turning it off mid-drag puts the held preview back with no `onMove` (D9, D15)
- identity is `itemIDs`, so a new image for the same id swaps in place (D15)
- VoiceOver: each preview reads its label and "position n of m"; "Move earlier" and "Move later" call `onMove` with the neighbouring index, the first item has no "Move earlier", the last no "Move later", and neither exists while `dragEnabled` is false (D21)
- the screen draws no confirm, banner, menu or TabBar; the container owns them (D11, D15)
- captures, silent: rest with 9 items at 440, 390 and 375 wide, drag off, one item lifted mid-drag, saving, and C-040 `backAndLink` loading (D5, D18)

**Tests:**
- `testColumnsFitTheWidth` — as many as fit (D5)

```swift
func testColumnsFitTheWidth() {
    XCTAssertEqual([440, 390, 375, 100].map { ActivitySortScreen.columns(width: $0) }, [3, 3, 2, 1])
}
```

- `testSlotIsTheCellUnderTheFinger` — rows wrap, and points outside clamp (D7)

```swift
func testSlotIsTheCellUnderTheFinger() {
    func slot(_ x: CGFloat, _ y: CGFloat) -> Int { ActivitySortScreen.slot(at: CGPoint(x: x, y: y), count: 8, columns: 3) }
    XCTAssertEqual([slot(10, 10), slot(130, 10), slot(10, 260), slot(250, 260)], [0, 1, 3, 5])
    XCTAssertEqual([slot(-40, -40), slot(900, 10), slot(300, 600), slot(10, 5000)], [0, 2, 7, 7])
}
```

- `testAutoScrollRampsToTheEdge` — nothing in the middle, full speed at the edge (D8)

```swift
func testAutoScrollRampsToTheEdge() {
    func speed(_ y: CGFloat) -> CGFloat { ActivitySortScreen.autoScrollSpeed(fingerY: y, height: 800) }
    XCTAssertEqual([speed(400), speed(64), speed(736)], [0, 0, 0])
    XCTAssertEqual([speed(32), speed(0), speed(-20)], [-300, -600, -600])
    XCTAssertEqual([speed(768), speed(800), speed(900)], [300, 600, 600])
}
```

- `testDefaultsAreARestingGrid` — the flags' defaults (D15)

```swift
func testDefaultsAreARestingGrid() {
    let s = ActivitySortScreen.State(itemIDs: ["a"], itemImages: [""], itemGlyphs: [""], itemLabels: ["A"])
    XCTAssertEqual([s.saving, s.saveEnabled, s.dragEnabled], [false, false, true])
}
```

- the drag, the haptic, VoiceOver and the spinner are proved by d2m's captures and the agent walk (D7, D18, D21)

- [ ] **Step 1: Check that the `d2m-channel` MCP tools are available** — this task cannot be done without them; if your agent has none, report BLOCKED at once so the build dispatches it to a general-purpose agent. Never hand-edit `iphone/MakeReadyUI/` instead
- [ ] **Step 2: Write `d2m-request.md` and commit it on this branch** — d2m reads references from the branch; this commit, and any d2m makes, are the exception to one commit per task
- [ ] **Step 3: `check_project_change`** — subject `C-040`, kind `new-state`, summary "backAndLink shows the saving spinner"; then `request_project_change` for it on branch `builder/activity-sort`
- [ ] **Step 4: `request_project_change`** — subject `new:activity-sort`, screen name "Activity Sort", `from` `study-program-home`, requirements `docs/features/activity-sort/d2m-request.md`, branch `builder/activity-sort`
- [ ] **Step 5: `wait_project_change` on both until done, again on `timedOut`** — settle every handback from SPEC §Decisions; there is no Figma, so a frozen-snapshot stop does not apply to this screen. List each answer you gave in the report
- [ ] **Step 6: Confirm the edits are in this worktree** — `git log -5 --stat`, `git status`; look at each capture against the Behaviour and send back what differs
- [ ] **Step 7: Write the contract tests, register the file in the Xcode project, and have commit verification pass them** — a failure goes back to d2m
- [ ] **Step 8: Commit what d2m left uncommitted, with the tests** — `feat(activity-sort): d2m Sort activities screen and header save spinner`; `report_project_change` if the lane asks for it

### Task 3: the sort model — order, draft load, save
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D6, D9, D10, D11, D12, D16, D19, D20

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/ActivitySortModel.swift` — the working order and what a load, a save and a back mean
- Modify: `iphone/MakeReady/State/Actions/ActivityActions.swift:54-61` — `loadDraft` keeps the HTTP status
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — both new files
- Test: `iphone/MakeReadyCaptureTests/ActivitySortModelTests.swift`
- Test: `iphone/MakeReadyCaptureTests/ActivityActionsTests.swift:170` — the 404 case

**Interfaces:**
- Consumes: `ActivitySlideMenu.Ops.live` (`draftActivities`, `reorder`), `ActivitiesEditorMapper.slideSummaries`, `GroupActions.isCancellation`, `AuthStatusPolicy.shouldSignOut`, `ActivityActionsError`, `APIHTTPError`
- Produces: `ActivitySortModel`, an `@Observable` main-actor class — made from `lessonId`, `rows` (the lesson row's `ActivitySummary` list) and `ops` (default live)
  - `rows` — the working order; `openingRows` — the rows it was made with, unchanged
  - `isLoaded`, `isSaving`, `hasChanges`, `saveEnabled`, `dragEnabled`, `blocksBack` — booleans
  - `move(from:to:)` — two indexes, as the screen reports them; returns whether the order moved (discardable)
  - `load()` — async, returns `LoadOutcome`: `loaded`, `cancelled`, `signOut`, `gone`, `failed`, `ignored`
  - `save()` — async, returns `SaveOutcome`: `saved`, `cancelled`, `signOut`, `changedElsewhere`, `failed`, `ignored`
  - `backAction` — `pop`, `confirmDiscard` or `ignore`
  - `close()` — the leader left; later loads and saves do nothing
  - `lastError` — the error behind a `gone`, `failed` or `changedElsewhere` outcome
- Produces: `ActivitySortModel.Ops` — `draftActivities` (a lesson id to its draft's activities) and `reorder` (a version id and the ordered ids), both async and throwing; `live` hands both to `ActivitySlideMenu.Ops.live`
- Produces: `ActivitySortModel.moveNote(from:to:)` — the watch line for a drop

**Behaviour:**
- before the draft lands: rows sorted by position, no dragging, Save off (D19)
- a loaded draft's order becomes the starting and the working order, and dragging turns on (D12, D19)
- `hasChanges` compares `activityKey` order with the starting order, so moving back turns Save off (D6, D20)
- a move is refused while loading or saving, out of range, or onto itself (D9, D19)
- Save sends every draft activity id, in the new order, for the draft's version id (D9, D12, D20)
- Save does nothing without changes, while one runs, or after `close()`; a failure keeps the order (D9, D10)
- save failures: cancelled is silent; 401 signs out; `ActivityActionsError.notDraft`, `.gone`, `.locked` and statuses 400 and 404 are `changedElsewhere`; everything else, 409 `CONFLICT` and network included, is `failed` (D10)
- load failures: cancelled is silent, 401 signs out, 404 is `gone`, everything else is `failed` and can be loaded again (D19)
- back: nothing while saving, confirm with changes, else pop; `blocksBack` is true in the first two (D11)
- `close()` makes a banner's Retry harmless after Discard: it returns `ignored` and sends nothing (D11)
- `moveNote` is `sort: moved 8 → 2` with positions counted from 1, no ids or titles (D16)
- `loadDraft` reads through `requestWithStatus`, so a 404 arrives as `APIHTTPError` with its status; what it stores and its 401 are as before (D19, F9)

**Pattern:**
- `iphone/MakeReady/State/Actions/ProgramActions.swift:316` — a GET that keeps its status
- `iphone/MakeReadyCaptureTests/ActivitySlideMenuTests.swift:9` — building a draft's `ContentActivity`; `iphone/.claude/CLAUDE.md` §Adding New Files

**Tests:** helpers: `activity(id, key, position)` as in the Pattern, `summary` the same as an `ActivitySummary`; `makeModel(draft:load:reorder:)` gives a model on keys `ka kb kc` whose rows carry published ids `pa pb pc` and whose draft carries `a b c` on version `draft`, with each op replaceable
- `testTheGridIsStillUntilTheDraftLands` (D19)

```swift
func testTheGridIsStillUntilTheDraftLands() async {
    let m = makeModel()
    XCTAssertEqual(m.rows.map(\.activityKey), ["ka", "kb", "kc"])
    XCTAssertEqual([m.dragEnabled, m.saveEnabled, m.move(from: 0, to: 1)], [false, false, false])
    let outcome = await m.load()
    XCTAssertEqual(outcome, .loaded)
    XCTAssertEqual(m.rows.map(\.id), ["a", "b", "c"])
    XCTAssertEqual([m.dragEnabled, m.saveEnabled], [true, false])
}
```

- `testAMoveEnablesSaveAndMovingBackDisablesIt` (D6)

```swift
func testAMoveEnablesSaveAndMovingBackDisablesIt() async {
    let m = makeModel(); _ = await m.load()
    XCTAssertTrue(m.move(from: 2, to: 0))
    XCTAssertEqual(m.rows.map(\.activityKey), ["kc", "ka", "kb"])
    XCTAssertTrue(m.saveEnabled)
    XCTAssertTrue(m.move(from: 0, to: 2))
    XCTAssertEqual(m.rows.map(\.activityKey), ["ka", "kb", "kc"])
    XCTAssertFalse(m.saveEnabled)
    XCTAssertEqual([m.move(from: 1, to: 1), m.move(from: 0, to: 3), m.move(from: -1, to: 0)], [false, false, false])
}
```

- `testSaveSendsTheWholeDraftInTheNewOrder` (D9, D12, D20)

```swift
func testSaveSendsTheWholeDraftInTheNewOrder() async {
    var sent: [(String, [String])] = []
    let m = makeModel(reorder: { sent.append(($0, $1)) }); _ = await m.load()
    let untouched = await m.save()
    XCTAssertEqual(untouched, .ignored)
    m.move(from: 0, to: 2)
    let outcome = await m.save()
    XCTAssertEqual(outcome, .saved)
    XCTAssertEqual(sent.map(\.0), ["draft"])
    XCTAssertEqual(sent.first?.1, ["b", "c", "a"])
}
```

- `testNothingMovesOrLeavesWhileSaving` — checked from inside the reorder (D9, D11)

```swift
func testNothingMovesOrLeavesWhileSaving() async {
    var m: ActivitySortModel!
    m = makeModel(reorder: { _, _ in
        XCTAssertEqual([m.isSaving, m.dragEnabled, m.saveEnabled, m.move(from: 0, to: 1)], [true, false, false, false])
        XCTAssertEqual(m.backAction, .ignore)
        XCTAssertTrue(m.blocksBack)
    })
    _ = await m.load(); m.move(from: 0, to: 1)
    _ = await m.save()
    XCTAssertFalse(m.isSaving)
}
```

- `testSaveFailuresKeepTheOrder` (D10)

```swift
func testSaveFailuresKeepTheOrder() async {
    let conflict = APIHTTPError(status: 409, message: nil, details: ["code": "CONFLICT"])
    let cases: [(Error, ActivitySortModel.SaveOutcome)] = [
        (APIHTTPError(status: 400, message: nil), .changedElsewhere), (APIHTTPError(status: 404, message: nil), .changedElsewhere),
        (ActivityActionsError.notDraft, .changedElsewhere), (conflict, .failed), (APIHTTPError(status: 500, message: nil), .failed),
        (APIError.networkError(URLError(.timedOut)), .failed), (APIError.unauthorized, .signOut),
        (APIError.networkError(URLError(.cancelled)), .cancelled),
    ]
    for (error, expected) in cases {
        let m = makeModel(reorder: { _, _ in throw error }); _ = await m.load()
        m.move(from: 2, to: 0)
        let outcome = await m.save()
        XCTAssertEqual(outcome, expected, "\(error)")
        XCTAssertEqual(m.rows.map(\.activityKey), ["kc", "ka", "kb"])
        XCTAssertTrue(m.saveEnabled)
    }
}
```

- `testLoadFailures` (D19)

```swift
func testLoadFailures() async {
    let cases: [(Error, ActivitySortModel.LoadOutcome)] = [
        (APIHTTPError(status: 404, message: nil), .gone), (APIHTTPError(status: 500, message: nil), .failed),
        (APIError.unauthorized, .signOut), (CancellationError(), .cancelled),
    ]
    for (error, expected) in cases {
        let m = makeModel(load: { _ in throw error })
        let outcome = await m.load()
        XCTAssertEqual(outcome, expected, "\(error)")
        XCTAssertFalse(m.dragEnabled)
        XCTAssertEqual(m.rows.map(\.activityKey), ["ka", "kb", "kc"])
    }
}
```

- `testBackAsksOnlyWithChanges` and `testARetryAfterLeavingSendsNothing` (D11)

```swift
func testBackAsksOnlyWithChanges() async {
    let m = makeModel(); _ = await m.load()
    XCTAssertEqual(m.backAction, .pop)
    XCTAssertFalse(m.blocksBack)
    m.move(from: 0, to: 1)
    XCTAssertEqual(m.backAction, .confirmDiscard)
    XCTAssertTrue(m.blocksBack)
}

func testARetryAfterLeavingSendsNothing() async {
    let m = makeModel(reorder: { _, _ in XCTFail("sent after leaving") }); _ = await m.load()
    m.move(from: 0, to: 1)
    m.close()
    let outcome = await m.save()
    XCTAssertEqual(outcome, .ignored)
}
```

- `testMoveNoteCountsFromOne` (D16)

```swift
func testMoveNoteCountsFromOne() {
    XCTAssertEqual(ActivitySortModel.moveNote(from: 7, to: 1), "sort: moved 8 → 2")
}
```

- `testLoadDraftKeepsTheStatus`, in `ActivityActionsTests` — the read goes through the status-keeping call (D19, F9)

```swift
func testLoadDraftKeepsTheStatus() async {
    api.errorFor = { _, _ in APIHTTPError(status: 404, message: "Not found") }
    do {
        try await actions.loadDraft(lessonId: "l1")
        XCTFail("expected a throw")
    } catch { XCTAssertEqual((error as? APIHTTPError)?.status, 404) }
    XCTAssertEqual(api.statusEndpoints, ["/api/lessons/l1/draft"])
}
```

- [ ] **Step 1: Write the listed tests and register both files in the Xcode project**
- [ ] **Step 2: Commit verification on `ActivitySortModelTests` and `ActivityActionsTests`: watch them fail** — no `ActivitySortModel`
- [ ] **Step 3: Switch `loadDraft`, then implement the model to the Behaviour**; run `ruby iphone/scripts/capture-targets.rb`
- [ ] **Step 4: Commit verification passes the two suites and the editor, poll, write and new-activity suites that load a draft**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-sort): sort model over the lesson's draft`

### Task 4: the Sort activities page
App: iphone
Phase: 2
Recipe: ios-error-surface
Decisions: D4, D6, D9, D10, D11, D14, D15, D16, D19, D20

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/ActivitySortContainer.swift` — joins the model, the screen, the stores and the shell
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:74` — the destination after `activityNew`; `:130` — its `isFullScreen` case
- Modify: `iphone/MakeReady/UI2/Shell/UI2Shell.swift:353` — its page
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — both new files
- Test: `iphone/MakeReadyCaptureTests/ActivitySortContainerTests.swift`
- Test: `iphone/MakeReadyCaptureTests/UI2ShellModelTests.swift:439`

**Interfaces:**
- Consumes: Task 2's `ActivitySortScreen` and its `State`; Task 3's `ActivitySortModel`, its outcomes, `backAction`, `blocksBack`, `close`, `moveNote`, `lastError`; `StudyProgramHomeMapper.slideImage`, `ActivityEntry.slideGlyph`, `ActivityThumbnail.seed`, `UI2ImageLoader.seed`, `EditGroupCoverContainer.discardLabel`, `UI2Navigator.popIfTop`, `UI2BackSwipeGuard`
- Produces: `UI2Destination.activitySort(programId:lessonId:)` — two strings
- Produces: `ActivitySortContainer` — made from `programId` and `lessonId`
- Produces: `ActivitySortContainer.screenState(_:media:isCached:)` — takes the model, the media map and a test for "this image URL is in the cache"; returns the screen's `State`
- Produces: `saveBanner(for:)` — takes a `SaveOutcome`, returns the banner's message and whether it offers Retry, or nil for no banner; `loadBanner(for:)` the same for a `LoadOutcome`

**Behaviour:**
- `.activitySort` is full screen, with no deep link or notification target (D14)
- the model starts from the lesson row the rail reads, in `init`, so the grid is there when the push animates in (D19)
- previews are in working order: id = `activityKey`, label = title, glyph and image as the rail picks them (D4, D15, D20)
- an image is used only once cached; when the draft's copy of a page is not drawn yet, the preview keeps the opening row's image for the same `activityKey` if that one is cached, so nothing blinks when the draft lands (D4, D20)
- missing images are seeded as the program page does it, and the page redraws when one lands (D4)
- `onMove` goes to the model; a drop that moved logs `moveNote`; a save logs `sort: saved` or `sort: save failed`; opening logs nothing (D16)
- saved → `popIfTop` this destination, so the rail shows the store's new order; a page already left pops nothing (D9)
- banners, exact copy (D10, D19):

```text
save failed             Couldn't save the order                                        Retry: saves again
changed elsewhere       This lesson changed. Reopen Sort activities to try again.     no Retry
load failed             Couldn't load the activities                                   Retry: loads again
load: the lesson gone   Couldn't load the activities                                   no Retry; popIfTop once the push has settled
```

- a 401 signs out as `EditGroupCoverContainer` does; cancelled and ignored outcomes show nothing (D10, D19)
- back follows `backAction`; the confirm is the C-066 one with "Discard changes" as its main button and Done keeping the page; Discard closes the model and pops (D11)
- the back-swipe guard blocks while `blocksBack`, and a blocked swipe opens the confirm only when `backAction` is `confirmDiscard` (D11)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Groups/EditGroupCoverContainer.swift:161-175, 187-194, 219-230, 276-283` — the confirm, the cancel routing, the swipe guard, sign-out
- `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:234-246, 279-287` — image seeding, the settle before a pop

**Tests:** the model and helpers as Task 3's tests make them, in this file; `rows` are text pages
- `testScreenStateFollowsTheWorkingOrder` (D4, D6, D20)

```swift
func testScreenStateFollowsTheWorkingOrder() async {
    let m = makeModel(); _ = await m.load()
    m.move(from: 2, to: 0)
    let s = ActivitySortContainer.screenState(m, media: [:], isCached: { _ in true })
    XCTAssertEqual(s.itemIDs, ["kc", "ka", "kb"])
    XCTAssertEqual(s.itemLabels, ["T-c", "T-a", "T-b"])
    XCTAssertEqual(s.itemImages, m.rows.map { StudyProgramHomeMapper.slideImage($0, media: [:]) })
    XCTAssertEqual(s.itemGlyphs, m.rows.map { ActivityEntry.slideGlyph(for: $0.kind) })
    XCTAssertEqual([s.saving, s.saveEnabled, s.dragEnabled], [false, true, true])
}
```

- `testAPreviewKeepsItsImageUntilTheDraftsIsDrawn` (D20)

```swift
func testAPreviewKeepsItsImageUntilTheDraftsIsDrawn() async {
    let m = makeModel()
    let opening = m.rows.map { StudyProgramHomeMapper.slideImage($0, media: [:]) }
    _ = await m.load()
    let drafts = m.rows.map { StudyProgramHomeMapper.slideImage($0, media: [:]) }
    XCTAssertNotEqual(opening, drafts)
    XCTAssertEqual(ActivitySortContainer.screenState(m, media: [:], isCached: { opening.contains($0) }).itemImages, opening)
    XCTAssertEqual(ActivitySortContainer.screenState(m, media: [:], isCached: { _ in true }).itemImages, drafts)
    XCTAssertEqual(ActivitySortContainer.screenState(m, media: [:], isCached: { _ in false }).itemImages, ["", "", ""])
}
```

- `testBannersAndTheirRetry` (D10, D19)

```swift
func testBannersAndTheirRetry() {
    let failed = ActivitySortContainer.saveBanner(for: .failed)
    XCTAssertEqual(failed?.message, "Couldn't save the order")
    XCTAssertEqual(failed?.retries, true)
    let changed = ActivitySortContainer.saveBanner(for: .changedElsewhere)
    XCTAssertEqual(changed?.message, "This lesson changed. Reopen Sort activities to try again.")
    XCTAssertEqual(changed?.retries, false)
    for quiet in [ActivitySortModel.SaveOutcome.saved, .cancelled, .signOut, .ignored] {
        XCTAssertNil(ActivitySortContainer.saveBanner(for: quiet))
    }
    XCTAssertEqual(ActivitySortContainer.loadBanner(for: .failed)?.message, "Couldn't load the activities")
    XCTAssertEqual(ActivitySortContainer.loadBanner(for: .failed)?.retries, true)
    XCTAssertEqual(ActivitySortContainer.loadBanner(for: .gone)?.message, "Couldn't load the activities")
    XCTAssertEqual(ActivitySortContainer.loadBanner(for: .gone)?.retries, false)
    XCTAssertNil(ActivitySortContainer.loadBanner(for: .cancelled))
}
```

- `testActivitySortIsFullScreen`, in `UI2ShellModelTests` (D14)

```swift
func testActivitySortIsFullScreen() {
    XCTAssertTrue(UI2Destination.activitySort(programId: "p1", lessonId: "l1").isFullScreen)
}
```

- the confirm, the swipe, the pops and the drag over a scrolling grid are the agent walk's (D8, D9, D11, build-time risk F7)

- [ ] **Step 1: Write the listed tests and register both files in the Xcode project**
- [ ] **Step 2: Commit verification on `ActivitySortContainerTests` and `UI2ShellModelTests`: watch them fail** — no `activitySort`
- [ ] **Step 3: Add the destination and its page, then the container to the Behaviour**; run `ruby iphone/scripts/capture-targets.rb`
- [ ] **Step 4: Commit verification passes both**; `/transition-review` on the diff; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-sort): Sort activities page`

### Task 5: Sort activities in the lesson menu
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D1, D2, D3, D14

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:42, :139, :450-463, :510-523` — the choice, the rows, the push
- Test: `iphone/MakeReadyCaptureTests/StudyProgramHomeContainerTests.swift:73-105`

**Interfaces:**
- Consumes: Task 4's `UI2Destination.activitySort(programId:lessonId:)`
- Produces: `LessonMenuChoice.sortActivities`, labelled "Sort activities"
- Produces: `StudyProgramHomeContainer.lessonMenuRows(lessonCount:activityCount:)` — takes both counts, returns the menu rows; it replaces the one-argument form

**Behaviour:**
- rows in order: Add activity (`add-large-carbon`), Sort activities (`arrow-up-down`), Delete lesson (`trash-2`, destructive) (D1)
- Sort activities is listed only with 2 or more activities, and is absent, not dimmed, below that (D3)
- Delete lesson is listed only with 2 or more lessons, as today (D2)
- the activity count is the tapped lesson's `activities` in the store, read when the menu opens (D3)
- choosing it pushes `.activitySort` for the held lesson once the menu has hidden, then clears the held id, as Add activity does (D1, D14)

**Tests:** the two existing tests that call the one-argument form move to the new one
- `testLessonMenuRowsInOrderWithGlyphsAndTones` — rewritten (D1)

```swift
func testLessonMenuRowsInOrderWithGlyphsAndTones() {
    let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2, activityCount: 3)
    XCTAssertEqual(rows.map(\.label), ["Add activity", "Sort activities", "Delete lesson"])
    XCTAssertEqual(rows.map(\.glyph), ["add-large-carbon", "arrow-up-down", "trash-2"])
    for row in rows { XCTAssertNotNil(GlyphName(rawValue: row.glyph), row.glyph) }
    XCTAssertEqual(rows.map(\.tone), [.standard, .standard, .destructive])
    XCTAssertEqual(StudyProgramHomeContainer.LessonMenuChoice(rawValue: rows[1].label), .sortActivities)
}
```

- `testSortNeedsTwoActivitiesAndDeleteTwoLessons` (D2, D3)

```swift
func testSortNeedsTwoActivitiesAndDeleteTwoLessons() {
    func labels(_ lessons: Int, _ activities: Int) -> [String] {
        StudyProgramHomeContainer.lessonMenuRows(lessonCount: lessons, activityCount: activities).map(\.label)
    }
    XCTAssertEqual(labels(2, 0), ["Add activity", "Delete lesson"])
    XCTAssertEqual(labels(2, 1), ["Add activity", "Delete lesson"])
    XCTAssertEqual(labels(1, 2), ["Add activity", "Sort activities"])
    XCTAssertEqual(labels(1, 1), ["Add activity"])
}
```

- [ ] **Step 1: Write the listed tests and move the old calls**
- [ ] **Step 2: Commit verification on `StudyProgramHomeContainerTests`: watch it fail** — extra argument `activityCount`
- [ ] **Step 3: Add the choice, the rows and the push**
- [ ] **Step 4: Commit verification passes**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(activity-sort): Sort activities in the lesson menu`
