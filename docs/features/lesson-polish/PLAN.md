# Lesson polish — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A leader renames a lesson from the program page, sees both sort icons at all times, and flicks through a lesson's pages with momentum.

**Architecture:** d2m changes four built pieces (the preview carousel becomes a native snapping scroll view; C-020, C-063 and the program page gain always-visible sort icons and the day-repeat rule). The app then makes the existing title action store its result, adds a pushed `editLessonTitle` page over the shared one-field screen, and wires the program page to it. No server change.

**Tech Stack:** iphone — Swift 5 / SwiftUI (iOS 17), `@Observable` + Actions, XCTest in MakeReadyCaptureTests, d2m (handover lane).

**Spec:** `docs/features/lesson-polish/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(lesson-polish): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | iphone | 1–2 | The d2m pieces exist: the muted and active sort icons, the day-repeat rule, the gliding preview |
| 2 | iphone | 3–5 | A leader renames a lesson from the program page and opens both sorts from their icons |

---

### Task 1: d2m gives the Lessons header and the lesson card their sort icons
App: iphone
Phase: 1
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D4, D5, D7, D9, D13

**Files:**
- Create: `docs/features/lesson-polish/d2m-lesson-card.md` — the Interfaces and Behaviour below, D-rows quoted as rulings
- Modify (by d2m): `iphone/MakeReadyUI/SectionHeader.swift:35-41,122-135` — the muted secondary glyph
- Modify (by d2m): `iphone/MakeReadyUI/LessonCard.swift:42-75,99-182,318` — the sort glyph and the day-repeat rule
- Modify (by d2m): `iphone/MakeReadyUI/Screens/Programs/StudyProgramHomeScreen.swift:84,98-107,373-386,462-476` — passes both
- Modify (by d2m): `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift` — capture cases
- Test: `iphone/MakeReadyCaptureTests/LessonCardContractTests.swift` — new; the surface below

**Interfaces:**
- Produces: `SectionHeader.Accessory.meta` gains `secondaryEnabled` — a flag, last, default true
- Produces: `LessonCard` gains `onSort` — an optional callback taking nothing, default nil — and `sortEnabled` — a flag, default true
- Produces: `LessonCard.hidesTitle(_:header:)` — static; takes the title and the card's `Header`, returns whether the title text is hidden
- Produces: `StudyProgramHomeScreen.State.lessonSortEnabled` — a list of flags, one per lesson, default empty (a missing entry is false); the screen's `onSortLesson` — a callback taking the lesson's index, default no-op. `showsSortLessons` keeps its name and default false, and now means "the header's sort icon is enabled"

**Behaviour:**
- the Lessons header always draws `arrow-up-down`; with `showsSortLessons` false it is 20% white, takes no tap and VoiceOver reads "Sort, dimmed"; with it true it looks and works as today (D4)
- `secondaryEnabled` true, the default, leaves every other `meta` header unchanged (D4)
- with `onSort` set, the card's title row draws `arrow-up-down` at 24 immediately left of the ▾, 20 between the two glyphs, 44-high tap areas that do not overlap, top-aligned with the ▾; it is a sibling of the title button, never inside it (D5)
- enabled it is `color-accent` and calls `onSort`; disabled it is 20% white and inert: the tap does nothing and never falls through to the title's `onOpen` (D5)
- its VoiceOver label is "Sort lesson n activities"; disabled it also reads as dimmed (D5)
- with `onSort` nil the card draws as today (group detail, enrollment home) (D5)
- the program page passes `onSort` for every lesson, its enabled flag from `lessonSortEnabled`, and keeps passing the title block's tap to `onOpenLesson` (D5, D7)
- `hidesTitle` is true for a `.numbered` header when the trimmed title is empty or equals "Day n" for that card's own n, ignoring case; always false for `.linked` (D9)
- when hidden: no title text, the meta stays at the trailing edge, the number draws as "DAY n" even with `showsDayLabel` false, and the title button reads "Day n, {meta}" (D9)
- build-time risk F9: d2m's records do not yet carry lesson-sort's `showsSortLessons`, `onSortLessons`, captions and `compositingGroup`; diff every d2m edit against HEAD and send back any that drops one (F9)
- captures, silent: C-020 with the icon muted; C-063 with the sort icon enabled, muted, and on a card whose title repeats its day, once with `showsDayLabel` false (D4, D5, D9)

**Tests:**
- `testATitleThatRepeatsItsDayIsHidden` (D9)

```swift
func testATitleThatRepeatsItsDayIsHidden() {
    func hides(_ title: String, _ n: Int) -> Bool { LessonCard.hidesTitle(title, header: .numbered(lessonNumber: n)) }
    XCTAssertEqual([hides("Day 3", 3), hides(" day 3 ", 3), hides("", 3), hides("  ", 3)], [true, true, true, true])
    XCTAssertEqual([hides("Day 3", 4), hides("Day 31", 3), hides("Day 3: Grace", 3)], [false, false, false])
}
```

- `testALinkedCardNeverHidesItsTitle` (D9)

```swift
func testALinkedCardNeverHidesItsTitle() {
    XCTAssertFalse(LessonCard.hidesTitle("Day 3", header: .linked(label: "Walk")))
    XCTAssertFalse(LessonCard.hidesTitle("", header: .linked(label: "Walk")))
}
```

- `testDefaultsLeaveOtherHostsUnchanged` (D4, D5)

```swift
func testDefaultsLeaveOtherHostsUnchanged() {
    let card = LessonCard(header: .linked(label: "Walk"), title: "T", metaLabel: "3", progress: nil, slides: [])
    XCTAssertNil(card.onSort)
    XCTAssertTrue(card.sortEnabled)
    guard case let .meta(_, _, _, _, _, enabled) = SectionHeader.Accessory.meta(value: "1", label: "days", glyph: .add)
    else { return XCTFail("expected meta") }
    XCTAssertTrue(enabled)
    XCTAssertTrue(StudyProgramHomeScreen.State.populated.lessonSortEnabled.isEmpty)
}
```

- the muted looks, the inert tap and VoiceOver: d2m's captures and the agent walk (D4, D5)

- [ ] **Step 1: Check that you have the `d2m-channel` MCP tools** — if not, report BLOCKED at once so the build dispatches a general-purpose agent; never hand-edit a handover change instead
- [ ] **Step 2: Write `d2m-lesson-card.md` and commit it on this branch** — d2m reads it from the branch; this commit and d2m's own are the exception to one commit per task
- [ ] **Step 3: `check_project_change`** for `C-020`, `C-063`, then `study-program-home`; edit a `fast` lane by its rules, send a `handover` lane through `request_project_change` on branch `builder/lesson-polish` with the request doc as reference, the two components before the screen
- [ ] **Step 4: `wait_project_change` on each until done, again on `timedOut`** — settle handbacks from SPEC §Decisions, listing each answer in the report; these have no Figma, so a frozen-snapshot stop does not apply
- [ ] **Step 5: Confirm the edits are in this worktree**, diff them against HEAD for F9, check each capture against the Behaviour and send back what differs
- [ ] **Step 6: Write the contract tests, register the file in the Xcode project, and have commit verification pass them and the existing ones** — a failure goes back to d2m
- [ ] **Step 7: Commit what d2m left uncommitted, with the tests** — `feat(lesson-polish): d2m sort icons and the day-repeat title`; `report_project_change` for a `fast` lane

### Task 2: d2m makes the lesson preview glide
App: iphone
Phase: 1
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, request, wait)
Decisions: D2, D3

**Files:**
- Create: `docs/features/lesson-polish/d2m-lesson-preview.md` — the Interfaces and Behaviour below, D-rows quoted as rulings
- Modify (by d2m): `iphone/MakeReadyUI/Screens/Programs/LessonPreviewScreen.swift:104-143,214-250,255-400` — the carousel, its opacity, the vertical drag
- Modify (by d2m): `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift` — the mid-scroll capture
- Modify: `iphone/MakeReadyCaptureTests/LessonPreviewScreenContractTests.swift:22-30` — the one-page-per-drag test goes, the opacity test comes

**Interfaces:**
- Produces: `LessonPreviewScreen.pageOpacity(offset:)` — static; takes a page's distance from the centre in points, returns its opacity
- Unchanged: `LessonPreviewScreen.State`, `onPage`, `onPreviousLesson`, `onNextLesson`, `onClose`, `axis(for:)`, `lessonStep(translation:predicted:hasPrevious:hasNext:)`
- Removed: `LessonPreviewScreen.page(from:translation:predicted:count:)` — the scroll view decides the page

**Behaviour:**
- the pages are a horizontal scroll view with `.scrollTargetLayout()` and `.scrollTargetBehavior(.viewAligned(limitBehavior: .never))`; a hard flick passes several pages and always settles with one centred; side insets are half the spare width (D2)
- 🔴 plain `.viewAligned` limits a flick to one page on iPhone, which is the fault being fixed: `limitBehavior: .never` is required (D2, F4)
- the current page is read with `.scrollPosition(id:anchor: .center)` and reported through `onPage`, only when it changed; the caller owns `pageIndex`, and setting it scrolls there (D2)
- the first and last page use the system bounce (D2)
- a touch that stops a glide and lifts without dragging still ends with a page centred (D2)
- build-time risk F8: `HorizontalRail` halts a glide at touch-down by setting the offset, which can leave the pages off-centre; a raw horizontal `ScrollView` needs a SwiftLint exception with its reason. Either is allowed, the centring rule above holds for both (F8)
- the lesson step stays its own vertical drag, its axis decided after 10 pt, at 80 pt travelled or 160 predicted; a drag that starts sideways belongs to the scroll view (D2)
- build-time risk F2: both directions share one surface; a `DragGesture` needs a `// pan-ok:` reason (F2)
- a lesson step opens the new lesson at its page 0 with no sideways motion, and a glide still running on the old lesson reports no page for the new one (D2)
- page opacity is `1 − 0.6 × min(1, |offset| / page pitch)`, the pitch being 224 (a 220 page and its 4 gap), live from each page's frame as it moves, never a fixed dim that jumps at the snap (D3)
- everything else stays: ✕, the title row, the empty lesson's page, VoiceOver's page scroll, "Previous lesson" and "Next lesson" actions and the escape gesture (D2)
- build-time risk F9: diff the edit against HEAD and send back anything lesson-sort shipped that it drops (F9)
- captures, silent: at rest, and between two pages showing the fade (D3)

**Tests:**
- `testPagesFadeWithTheirDistanceFromTheCentre` (D3)

```swift
func testPagesFadeWithTheirDistanceFromTheCentre() {
    func opacity(_ offset: CGFloat) -> Double { Double(LessonPreviewScreen.pageOpacity(offset: offset)) }
    XCTAssertEqual(opacity(0), 1, accuracy: 0.001)
    XCTAssertEqual(opacity(112), 0.7, accuracy: 0.001)
    XCTAssertEqual(opacity(-112), 0.7, accuracy: 0.001)
    XCTAssertEqual(opacity(224), 0.4, accuracy: 0.001)
    XCTAssertEqual(opacity(-900), 0.4, accuracy: 0.001)
}
```

- `testADragLocksToItsStartingDirection`, `testAVerticalSwipeStepsALesson` and `testDefaults` stay and pass unchanged (D2)
- momentum, snapping, the stopped glide and the page-0 arrival: the agent walk, then the owner's phone (D2, F2)

- [ ] **Step 1: Check that you have the `d2m-channel` MCP tools** — if not, report BLOCKED at once so the build dispatches a general-purpose agent; never hand-edit a handover change instead
- [ ] **Step 2: Write `d2m-lesson-preview.md` and commit it on this branch** — with d2m's own, the exception to one commit per task
- [ ] **Step 3: `check_project_change` for `lesson-preview`**, then `request_project_change` on branch `builder/lesson-polish` with the request doc as reference (or the `fast` lane's rules)
- [ ] **Step 4: `wait_project_change` until done, again on `timedOut`** — settle handbacks from SPEC §Decisions, listing each answer in the report
- [ ] **Step 5: Confirm the edits are in this worktree**, read the code for `limitBehavior: .never` and the centring rule, check the captures, and send back what differs
- [ ] **Step 6: Replace `testASidewaysSwipeMovesOnePageAndStopsAtTheEnds` with the opacity test and have commit verification pass the file** — a failure goes back to d2m
- [ ] **Step 7: Commit what d2m left uncommitted, with the tests** — `feat(lesson-polish): d2m gliding lesson preview`; `report_project_change` for a `fast` lane

### Task 3: the title action stores the renamed lesson
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D8

**Files:**
- Modify: `iphone/MakeReady/State/Actions/ProgramActions+Lessons.swift:17-53` — `updateLessonTitle`; `forgetLesson` lifted out of `deleteLesson`
- Test: `iphone/MakeReadyCaptureTests/ProgramActionsTests.swift:234` — after the reorder tests

**Interfaces:**
- Produces: `ProgramActions.updateLessonTitle(programId:lessonId:title:)` — same name, arguments and empty return, so `EditDay` keeps compiling
- Produces: `ProgramActions.forgetLesson(programId:lessonId:)` — drops the lesson, its versions and its index entry from `AppState` and persists; returns nothing

**Behaviour:**
- it PATCHes `title` through `requestWithStatus`, so a 404 reaches the caller as `APIHTTPError` and a 401 as `APIError.unauthorized` (D8, F6)
- on success it upserts the returned lesson and merges the returned media, then persists once (D8, F1)
- in the same call it sets the new title on the lesson's cached DRAFT version that has no enrollment; otherwise the next `refreshLessonSummary` puts the old title back. Other versions and the cached activities stay (F11)
- on any failure it changes no store (D8)
- `deleteLesson` calls `forgetLesson` and behaves as before (D8)

**Pattern:**
- `iphone/MakeReady/State/Actions/ProgramActions+Lessons.swift:92` — `reorderLessons`' request and decode; `:57` — `addLesson`'s response shape

**Tests:**
- `testUpdateLessonTitleStoresTheReturnedLesson` (D8)

```swift
func testUpdateLessonTitleStoresTheReturnedLesson() async throws {
    seedTwoLessons()
    let renamed = lessonJSON("l1", day: 1).replacingOccurrences(of: #""title":"Day 1""#, with: #""title":"Grace""#)
    api.stub("PATCH", "/api/programs/p1/lessons/l1", json: #"{"success":true,"lesson":"# + renamed + #","media":{}}"#)
    try await actions.updateLessonTitle(programId: "p1", lessonId: "l1", title: "Grace")
    XCTAssertEqual(api.recordedStatusCalls.last?.body?["title"] as? String, "Grace")
    XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.title), ["Grace", "Day 2"])
}
```

- `testARenameSurvivesTheNextActivitySave` (F11)

```swift
func testARenameSurvivesTheNextActivitySave() async throws {
    seedTwoLessons()
    state.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: nil, number: 1, status: .draft,
                                              title: "Day 1", estimatedSeconds: nil, publishedAt: nil))
    let renamed = lessonJSON("l1", day: 1).replacingOccurrences(of: #""title":"Day 1""#, with: #""title":"Grace""#)
    api.stub("PATCH", "/api/programs/p1/lessons/l1", json: #"{"success":true,"lesson":"# + renamed + #","media":{}}"#)
    try await actions.updateLessonTitle(programId: "p1", lessonId: "l1", title: "Grace")
    state.refreshLessonSummary(versionId: "v1")
    XCTAssertEqual(state.lessons["l1"]?.title, "Grace")
    XCTAssertNotNil(state.activities["a1"])
}
```

- `testUpdateLessonTitleKeepsA404sStatusAndTheStores` (D8)

```swift
func testUpdateLessonTitleKeepsA404sStatusAndTheStores() async {
    seedTwoLessons()
    api.errorFor = { _, _ in APIHTTPError(status: 404, message: nil) }
    var caught: Error?
    do { try await actions.updateLessonTitle(programId: "p1", lessonId: "l1", title: "Grace") } catch { caught = error }
    XCTAssertEqual((caught as? APIHTTPError)?.status, 404)
    XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.title), ["Day 1", "Day 2"])
}
```

- `testForgetLessonDropsItAndItsVersions` (D8)

```swift
func testForgetLessonDropsItAndItsVersions() {
    seedTwoLessons()
    actions.forgetLesson(programId: "p1", lessonId: "l1")
    XCTAssertEqual(state.lessonsFor(programId: "p1").map(\.id), ["l2"])
    XCTAssertNil(state.lessonVersions["v1"])
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Commit verification on `ProgramActionsTests`: watch them fail** — no `forgetLesson`, the title unchanged
- [ ] **Step 3: Implement both actions to the Behaviour**
- [ ] **Step 4: Commit verification passes them and the existing delete tests**
- [ ] **Step 5: Commit** — `feat(lesson-polish): renaming a lesson stores it`

### Task 4: the Edit lesson page
App: iphone
Phase: 2
Recipe: ios-error-surface
Decisions: D7, D8, D10, D12, D14

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/LessonTitleEditModel.swift` — the page's state, Save rule and what a save means
- Create: `iphone/MakeReady/UI2/Containers/Programs/LessonTitleEditContainer.swift` — joins the model, the screen, the navigator and sign-out
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:79` — the destination; `iphone/MakeReady/UI2/Shell/UI2Shell.swift:355` — its page
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — register the new files in the targets their neighbours are in
- Test: `iphone/MakeReadyCaptureTests/LessonTitleEditModelTests.swift` — new; `iphone/MakeReadyCaptureTests/UI2ShellModelTests.swift:449` — the destination

**Interfaces:**
- Consumes: `ProgramActions.updateLessonTitle(programId:lessonId:title:)` and `ProgramActions.forgetLesson(programId:lessonId:)`; `FieldEditRules.single`, `nameCanSave` and `failure(for:)`
- Produces: `UI2Destination.editLessonTitle(programId:lessonId:)` — two strings
- Produces: `LessonTitleEditModel` — main-actor `@Observable`; `init(stored:rename:)` takes the stored title (optional string) and `rename`, a main-actor async throwing closure taking the new title; `state` (an `EditTextSingleFieldScreen.State`), `canSave(_:)` (takes the typed text, returns a flag), `isSaving`, `errorText`
- Produces: `LessonTitleEditModel.save(_:)` — async; takes the typed text, returns an `Outcome`: `saved`, `failed`, `gone`, `signOut`, `cancelled` or `ignored`
- Produces: `LessonTitleEditModel.saveFailedMessage` and `goneMessage` — strings

**Behaviour:**
- page title "Edit lesson", field label "Title", no description, the stored title prefilled exactly, empty when nil, 200 characters at most (D8)
- Save is on only when the trimmed text is not empty and differs from the stored title; the trimmed text is sent (D8)
- while saving, Save is off and the input locked as the shared page draws it, with no spinner; a second save is `ignored` and sends nothing (D8, D14)
- saved: pop if this page is still on top (D8)
- failed: "Couldn't save the title" in the page's inline error slot, the typed text kept, `recordError` with `surface` false; the next save clears the line first (D8)
- 401: sign out, as `ProgramFieldEditContainer` does (D8)
- 404: `forgetLesson`, the banner "This lesson is no longer available" with no retry, then pop if still on top (D8)
- a cancelled save shows nothing (D8)
- Back discards silently (D8)
- `WatchLog` notes "lesson title: save ok" and "lesson title: save failed", the second for failed and gone; no title or id (D10)
- the destination is not full screen, so the TabBar stays (D12)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Programs/ProgramFieldEditContainer.swift:1` — the whole container; `iphone/MakeReady/UI2/Containers/Programs/LessonSortModel.swift:16` — a model over an injected operation

**Tests:**
- `testThePageShowsTheStoredTitle` (D8)

```swift
func testThePageShowsTheStoredTitle() {
    let s = LessonTitleEditModel(stored: "Day 2", rename: { _ in }).state
    XCTAssertEqual([s.title, s.label, s.text, s.description, s.errorMessage], ["Edit lesson", "Title", "Day 2", "", ""])
    XCTAssertEqual(s.maxLength, 200)
    XCTAssertFalse(s.showsAISuggestions)
    XCTAssertEqual(LessonTitleEditModel(stored: nil, rename: { _ in }).state.text, "")
}
```

- `testSaveNeedsANewNonBlankTitle` (D8)

```swift
func testSaveNeedsANewNonBlankTitle() {
    let m = LessonTitleEditModel(stored: "Grace", rename: { _ in })
    XCTAssertEqual(["", "  ", "Grace", " Grace ", "Mercy"].map(m.canSave), [false, false, false, false, true])
}
```

- `testASaveSendsTheTrimmedTitle` (D8)

```swift
func testASaveSendsTheTrimmedTitle() async {
    var sent: [String] = []
    let m = LessonTitleEditModel(stored: "Day 1", rename: { sent.append($0) })
    let blank = await m.save("  "), saved = await m.save(" Grace ")
    XCTAssertEqual([blank, saved], [.ignored, .saved])
    XCTAssertEqual(sent, ["Grace"])
    XCTAssertFalse(m.isSaving)
}
```

- `testASecondSaveWhileSavingIsIgnored` (D8, D14)

```swift
func testASecondSaveWhileSavingIsIgnored() async {
    var model: LessonTitleEditModel!
    var second: LessonTitleEditModel.Outcome?
    var savingShown = false
    model = LessonTitleEditModel(stored: "Day 1", rename: { _ in
        savingShown = model.state.saving
        second = await model.save("Mercy")
    })
    let first = await model.save("Grace")
    XCTAssertEqual([first, second], [.saved, .ignored])
    XCTAssertTrue(savingShown)
}
```

- `testAFailureShowsTheLineAndTheNextSaveClearsIt` (D8)

```swift
func testAFailureShowsTheLineAndTheNextSaveClearsIt() async {
    var error: Error? = APIHTTPError(status: 500, message: nil)
    let m = LessonTitleEditModel(stored: "Day 1", rename: { _ in if let error { throw error } })
    let failed = await m.save("Grace")
    XCTAssertEqual(failed, .failed)
    XCTAssertEqual(m.state.errorMessage, "Couldn't save the title")
    error = nil
    let saved = await m.save("Grace")
    XCTAssertEqual(saved, .saved)
    XCTAssertEqual(m.errorText, "")
}
```

- `testOtherErrorsShowNoLine` (D8)

```swift
func testOtherErrorsShowNoLine() async {
    let cases: [(Error, LessonTitleEditModel.Outcome)] = [
        (APIHTTPError(status: 404, message: nil), .gone), (APIError.unauthorized, .signOut), (CancellationError(), .cancelled)
    ]
    for (error, expected) in cases {
        let m = LessonTitleEditModel(stored: "Day 1", rename: { _ in throw error })
        let outcome = await m.save("Grace")
        XCTAssertEqual(outcome, expected)
        XCTAssertEqual(m.errorText, "")
    }
    XCTAssertEqual(LessonTitleEditModel.goneMessage, "This lesson is no longer available")
}
```

- `testEditLessonTitleKeepsTheTabBar` — in `UI2ShellModelTests` (D12)

```swift
func testEditLessonTitleKeepsTheTabBar() {
    XCTAssertFalse(UI2Destination.editLessonTitle(programId: "p1", lessonId: "l1").isFullScreen)
}
```

- the pop, the banner, the kept text and sign-out: the agent walk (D8)

- [ ] **Step 1: Write the listed tests and register the file**
- [ ] **Step 2: Commit verification on the two test files: watch them fail** — no `LessonTitleEditModel`, no `editLessonTitle`
- [ ] **Step 3: Implement the model, then the container, the destination and its route**
- [ ] **Step 4: Commit verification passes both, and SwiftLint**
- [ ] **Step 5: Commit** — `feat(lesson-polish): Edit lesson page`

### Task 5: the program page opens the rename and the sorts
App: iphone
Phase: 2
Recipe: nav-route
Decisions: D1, D4, D5, D6, D7, D10, D13

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:42,112,134-145,176-192,452-470,514-535` — the callbacks and the ▾ menu
- Modify: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeMapper.swift:58-59` — `lessonSortEnabled`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LessonSortContainer.swift:69-70` — the two caption arguments go
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:75` — the `activitySort` comment says "lesson menu"; it is the lesson's sort icon now
- Test: `iphone/MakeReadyCaptureTests/StudyProgramHomeContainerTests.swift:70-122`, `iphone/MakeReadyCaptureTests/LessonSortContainerTests.swift:21-38`

**Interfaces:**
- Consumes: `UI2Destination.editLessonTitle(programId:lessonId:)`; `StudyProgramHomeScreen.State.lessonSortEnabled` and the screen's `onSortLesson` and `onOpenLesson`, each taking a lesson index
- Produces: `StudyProgramHomeContainer.lessonMenuRows(lessonCount:)` — takes the lesson count, returns the rows; the `activityCount` argument goes
- Produces: `StudyProgramHomeContainer.LessonMenuChoice` — `addActivity`, `editLesson`, `deleteLesson`

**Behaviour:**
- ▾ rows: "Add activity" (`add-large-carbon`) · "Edit lesson" (`edit`) · "Delete lesson" (`trash-2`, destructive, only with 2 or more lessons); no Sort activities row and no `sortActivities` case (D6)
- "Edit lesson" pushes `editLessonTitle` for the held lesson once the menu has hidden, then clears the held id, as Add activity does (D6, D7)
- a tap on a lesson's title block pushes the same page for that lesson (D7)
- a lesson's sort icon pushes `activitySort` for that lesson; it is enabled at 2 or more activities, read from the same lessons in position order as the other lesson arrays (D5)
- the title tap and the sort icon do nothing while the ▾ menu is open or sliding out, or a choice or confirmation is pending: the guard `onOpenLessonMenu` uses (D7)
- `showsSortLessons` keeps its rule, a loaded program with 2 or more lessons; it now decides enabled, not shown (D4)
- the ▾ menu's heading and the preview's title row are unchanged (D13)
- Sort lessons passes no `itemCaptions` and no `slotCaptions`; `itemLabels` stay, so VoiceOver still reads each title and place (D1)
- the chosen ▾ row is noted once as `menu: lesson menu → <row label>`, as the calendar's menu does; no title or id (D10, F12)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:129` — `onAddActivity`'s index to id to push; `iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift:76` — the watch line

**Tests:**
- `testLessonMenuRowsInOrderWithGlyphsAndTones` — rewritten; `testSortNeedsTwoActivitiesAndDeleteTwoLessons` is deleted (D6, F10)

```swift
func testLessonMenuRowsInOrderWithGlyphsAndTones() {
    let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2)
    XCTAssertEqual(rows.map(\.label), ["Add activity", "Edit lesson", "Delete lesson"])
    XCTAssertEqual(rows.map(\.glyph), ["add-large-carbon", "edit", "trash-2"])
    for row in rows { XCTAssertNotNil(GlyphName(rawValue: row.glyph), row.glyph) }
    XCTAssertEqual(rows.map(\.tone), [.standard, .standard, .destructive])
    XCTAssertEqual(StudyProgramHomeContainer.LessonMenuChoice(rawValue: rows[1].label), .editLesson)
}
```

- `testLessonMenuOmitsDeleteForTheOnlyLesson` — its expectation changes (D6)

```swift
func testLessonMenuOmitsDeleteForTheOnlyLesson() {
    XCTAssertEqual(StudyProgramHomeContainer.lessonMenuRows(lessonCount: 1).map(\.label), ["Add activity", "Edit lesson"])
}
```

- `testALessonSortsFromTwoActivities` (D5)

```swift
func testALessonSortsFromTwoActivities() {
    func lesson(_ position: Int, _ activities: Int) -> Lesson {
        let rows = (0..<activities).map { n in
            #"{"id":"a\#(position)-\#(n)","activityKey":"k\#(n)","position":\#(n),"kind":"text","title":"T","document":{"schemaVersion":1,"kind":"text"}}"#
        }
        return Lesson(id: "l\(position)", position: position, title: "T", activities: rows.map {
            try! JSONDecoder.apiDecoder.decode(ActivitySummary.self, from: Data($0.utf8))
        })
    }
    let state = StudyProgramHomeMapper.state(.init(name: "", program: StudyProgram(id: "p1", name: "Walk"),
                                                   lessons: [lesson(3, 2), lesson(1, 0), lesson(2, 1), lesson(4, 3)],
                                                   enrollments: [], failed: false, activeDay: 1), timeZone: .current)
    XCTAssertEqual(state.lessonSortEnabled, [false, false, true, true])
}
```

- `testSortLessonsNeedsTwoLessons` stays and passes unchanged: the header icon is enabled only at 2 or more lessons (D4)
- `testTheGridShowsTheWorkingOrder` — its two caption lines become (D1, F10)

```swift
XCTAssertEqual([s.slotCaptions, s.itemCaptions], [[], []])
XCTAssertEqual(s.itemLabels, ["T-l3", "T-l1", "Day 3"])
```

- the title tap, the icon tap, the inert icon and the rename showing at once: the agent walk, items 1, 2, 5 and 6 of SPEC §Testing (D5, D7)

- [ ] **Step 1: Write and change the listed tests**
- [ ] **Step 2: Commit verification on the two test files: watch them fail** — `lessonMenuRows(lessonCount:)` missing, captions not empty
- [ ] **Step 3: Change the mapper, the container and the Sort lessons state to the Behaviour**
- [ ] **Step 4: Commit verification passes both, and SwiftLint**
- [ ] **Step 5: Commit** — `feat(lesson-polish): rename and sort from the program page`
