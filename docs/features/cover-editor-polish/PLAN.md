# cover-editor-polish — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** In the lesson editor the cover swipes in Preview, uses the text page's swatches, has a right-edge size slider for title and subtitle, the Bible-style bar with Reset, and a header Done that returns to Preview.

**Architecture:** The server accepts an optional bounded `size` on the cover's title and subtitle (JSON document, zod only). The three d2m views change through one d2m handover. The iPhone model then reads and writes `size` by JSON path, and the container wires swipe, palette, slider, Done and Reset onto the new view inputs.

**Tech Stack:** server — Express + zod + vitest; iphone — SwiftUI, `@Observable` container model, XCTest (`MakeReadyCaptureTests`), d2m-built `MakeReadyUI`.

**Spec:** docs/features/cover-editor-polish/SPEC.md

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(cover-editor-polish): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–2 | the cover document accepts a bounded `size` (contract frozen); a Cover Samples fixture lesson exists |
| 2 | iphone | 3 | d2m has rebuilt CoverPage, cover-editor and activities-editor for size, the new bar, Reset, swipe and Done; owner approved the screens |
| 3 | iphone | 4 | the cover model decodes, writes and resets `size` and the look; one mapper feeds it to every cover |
| 4 | iphone | 5–7 | the editor wires palette + size slider, header Done + Reset, and the cover swipe |

---

### Task 1: Cover `size` in the server's document validation
App: server
Phase: 1
Recipe: test-driven-development · tiny
Decisions: D4, D5, D13

**Files:**
- Modify: `server/src/services/activity-document.ts:316-317` — the cover `title` and `subtitle` zod objects gain `size`
- Test: `server/src/services/__tests__/activity-document.test.ts` — inside `describe('cover kind')`

**Interfaces:**
- Produces: the frozen contract below — `parseActivityDocument(input, 'cover')` accepts it

```ts
// SPEC §Contract — cover content (additions only)
title:    { font?: FontKey; color?: Hex; size?: number /* int, 24–56 */ }
subtitle: { text: string; font?: FontKey; color?: Hex; size?: number /* int, 12–28 */ }
```

**Behaviour:**
- `title.size` is `z.number().int().min(24).max(56).optional()`; `subtitle.size` is `z.number().int().min(12).max(28).optional()` (D13)
- `.passthrough()` stays on both objects; `eyebrow.size` is not validated and passes through (D4, global constraint: never strip)
- a violation returns `ok: false`, `code: 'VALIDATION'`, error starting `content.title.size` / `content.subtitle.size` (D13)

**Tests:**
- `cover title and subtitle sizes validate at their range ends` (D5)

```ts
it('cover title and subtitle sizes validate at their range ends', () => {
  for (const size of [24, 56]) expect(parseActivityDocument(cover({ title: { size } }), 'cover').ok).toBe(true)
  for (const size of [12, 28]) expect(parseActivityDocument(cover({ subtitle: { text: '', size } }), 'cover').ok).toBe(true)
  expect(parseActivityDocument(cover(), 'cover').ok).toBe(true)
})
```

- `cover sizes outside the range or fractional are refused with the path` (D13)

```ts
it('cover sizes outside the range or fractional are refused with the path', () => {
  for (const size of [23, 57, 40.5]) {
    const r: any = parseActivityDocument(cover({ title: { size } }), 'cover')
    expect(r.ok).toBe(false); expect(r.code).toBe('VALIDATION'); expect(r.error).toMatch(/^content\.title\.size/)
  }
  for (const size of [11, 29]) {
    const r: any = parseActivityDocument(cover({ subtitle: { text: '', size } }), 'cover')
    expect(r.ok).toBe(false); expect(r.error).toMatch(/^content\.subtitle\.size/)
  }
})
```

- `an eyebrow size passes through unvalidated` (D4)

```ts
it('an eyebrow size passes through unvalidated', () => {
  const r: any = parseActivityDocument(cover({ eyebrow: { text: null, size: 99 } }), 'cover')
  expect(r.ok && r.document.content.eyebrow.size).toBe(99)
})
```

- [ ] **Step 1: Write the listed tests** in the `cover kind` describe
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts`, watch them fail**
- [ ] **Step 3: Add the two `size` fields to the cover zod objects**
- [ ] **Step 4: Run the same command, watch them pass**; `docker restart makeready-server`
- [ ] **Step 5: Commit** — `feat(cover-editor-polish): cover title and subtitle accept a bounded size`

### Task 2: Cover Samples fixture lesson, and the contract freeze
App: server
Phase: 1
Recipe: REFERENCE §Walk readiness · server/fixtures/README.md
Decisions: D16

**Files:**
- Modify: `server/fixtures/screens/activities-editor.ts` — the `full` scenario adds a second lesson "Cover Samples" in the same program; export its id beside `ids.activitiesEditor`
- Test: the fixture's existing test file for this layer (or `server/fixtures/__tests__/activities-editor.test.ts` when none exists) — asserts the new lesson

**Interfaces:**
- Consumes: Task 1's contract (the cover document shape with `title.size`)
- Produces: `ids.activitiesEditorCover` — the Cover Samples lesson id

**Behaviour:**
- the existing sample lesson and its activities are unchanged (D16)
- the Cover Samples draft version holds, in order: a cover (`theme: 'middle'`, `eyebrow.text: null`, `subtitle: { text: 'John 10:1-18' }`, `title: { font: 'serif', color: '#F6CB61', size: 52 }`, background image from the fixture media with `wash: { color: '#000000', opacity: 0.4 }`), then one text page from `sampleActivities` (D16)
- the cover document passes `parseActivityDocument(doc, 'cover')` (D13)

**Tests:**
- `the Cover Samples lesson starts with a valid styled cover then a text page` (D16)

```ts
it('the Cover Samples lesson starts with a valid styled cover then a text page', async () => {
  const acts = await activitiesOfLesson(ids.activitiesEditorCover) // ordered by position
  expect(acts.map((a) => a.kind)).toEqual(['cover', 'text'])
  expect(parseActivityDocument(acts[0].document, 'cover').ok).toBe(true)
  expect(acts[0].document.content.title.size).toBe(52)
})
```

- [ ] **Step 1: Write the test** using the layer test file's existing helpers (name the real helper in place of `activitiesOfLesson`)
- [ ] **Step 2: Run the fixture test, watch it fail**
- [ ] **Step 3: Add the lesson to the `full` scenario**
- [ ] **Step 4: Run it, watch it pass**; `npx --no-install tsc --noEmit -p fixtures`
- [ ] **Step 5: Commit** — `feat(cover-editor-polish): Cover Samples fixture lesson`; then record the freeze: `advance.mjs docs/features/cover-editor-polish --set "contract=frozen <YYYY-MM-DD>" --head --commit "chore(cover-editor-polish): contract frozen"`

### Task 3: d2m handover — CoverPage, cover-editor, activities-editor
App: iphone
Phase: 2
Recipe: d2m-channel (`check_project_change` → `request_project_change` → `wait_project_change`); main context only — implementers have no MCP
Decisions: D1, D2, D3, D5, D6, D7, D10, D14, D15

**Files:**
- Create: `docs/features/cover-editor-polish/d2m-request.md` — the request reference, committed before the request
- Modify (by d2m only): `iphone/MakeReadyUI/CoverPage.swift`, `iphone/MakeReadyUI/Screens/Activities/CoverEditorScreen.swift`, `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`

**Interfaces:**
- Produces (names asked of d2m; the wiring tasks use what d2m lands, adjusting only names):
  - `CoverPage.TextStyle.size: CGFloat?` — nil draws `Geometry.titleSize` / `subtitleSize`; ignored for the eyebrow
  - `CoverEditorScreen.Tool` gains `reset`; `State.sizeValue: CGFloat?` (0…1, nil hides the C-093 slider); callbacks `onSizeChange(CGFloat)`, `onSizeEnded()`, `onReset()`
  - `ActivitiesEditorScreen.State.coverPreview: Bool` (the hosted cover page swipes as §47), `State.coverEditing: Bool` (header Done enabled), a container-provided view for a neighbour that is a cover, and `ActivitiesEditorScreen.palettePages` readable (not private)

**Behaviour:**
- the request text carries D1, D2, D3, D5, D6, D7, D10 operationalized from SPEC, plus F2 and F3 as notes (D15)
- the build-time risks ride with it: F2 (swipe hosted in the poll slot is a d2m design change) and F3 (C-093 white-only on a light ground — keep parity unless unreadable) (D15)
- 🔒 the owner approves the rendered screens before Task 4 starts (D15; owner rule: approve screens first)

**Tests:**
- d2m's own capture and contract tests for the three views; then here: `CoverToolStripFixture.toolIds()` is `["background","theme","reset","done"]` idle and `["font","colour","done"]` editing (D6, D10)

```swift
func testCoverBarToolIds() {
    XCTAssertEqual(CoverToolStripFixture.toolIds(editing: false), ["background", "theme", "reset", "done"])
    XCTAssertEqual(CoverToolStripFixture.toolIds(editing: true), ["font", "colour", "done"])
}
```

- [ ] **Step 1: Write `d2m-request.md` and commit it** — `docs(cover-editor-polish): d2m request`
- [ ] **Step 2: `check_project_change` per view, then one `request_project_change`** (subjects: cover-page C-173, cover-editor, activities-editor; references: the request doc and SPEC.md on `main`)
- [ ] **Step 3: `wait_project_change`** — answer questions from SPEC; retry failures
- [ ] **Step 4: Show the owner the rendered screens; wait for approval**
- [ ] **Step 5: Confirm the landed commits build their previews (d2m's capture)** — no separate commit here

### Task 4: Cover size and Reset in the iPhone model and mapper
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D4, D5, D11, D14

**Files:**
- Modify: `iphone/MakeReady/State/Models/CoverContent.swift` — `Style.size: Int?`; `Text` decodes `size`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/CoverEditModel.swift` — `setSize(_:slot:)`, `resetLook()`, `sizeRange(of:)`
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:182` — `style(_:)` passes `size`
- Test: `iphone/MakeReadyCaptureTests/CoverEditModelTests.swift`

**Interfaces:**
- Consumes: `CoverPage.TextStyle.size` (Task 3)
- Produces: `CoverEditModel.setSize(_ points: Int, slot: CoverPage.Slot)`; `CoverEditModel.resetLook()`; `CoverEditModel.sizeRange(of: CoverPage.Slot) -> ClosedRange<Int>?` (title 24...56, subtitle 12...28, eyebrow nil); `CoverEditModel.defaultSize(of:) -> Int` (40 / 18 / 13)

**Behaviour:**
- `setSize` clamps into the slot's range and writes `content.<slot>.size`; the eyebrow is ignored (D5, D14)
- `resetLook` sets `background` to exactly `{"color":"#1C1C1E"}` and removes `font`, `color`, `size` from `eyebrow`, `title`, `subtitle`; theme, texts and unknown keys stay (D11)
- `CoverContent` decodes `title.size` and `subtitle.size`; the eyebrow's is always nil (D14)
- `ActivityViewerMapper.coverState` passes `size` as `CGFloat` into `CoverPage.TextStyle` (D14)

**Tests:**
- `testSetSizeClampsAndWritesByPath` (D5, D14)

```swift
func testSetSizeClampsAndWritesByPath() {
    let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "G")
    m.setSize(80, slot: .title); XCTAssertEqual(m.document.raw[path: ["content", "title", "size"]], .number(56))
    m.setSize(5, slot: .subtitle); XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "size"]], .number(12))
    m.setSize(20, slot: .eyebrow); XCTAssertNil(m.document.raw[path: ["content", "eyebrow", "size"]])
}
```

- `testResetLookKeepsWordsAndTheme` (D11)

```swift
func testResetLookKeepsWordsAndTheme() {
    let m = CoverEditModel(document: .cover(theme: .bottom), lessonTitle: "G")
    m.setSubtitle("Grace"); m.setEyebrow("WEEK ONE"); m.setFont("serif", slot: .title)
    m.setColor("#FF0000", slot: .subtitle); m.setSize(50, slot: .title)
    var raw = m.document.raw; raw[path: ["background"]] = .object(["color": .string("#FFFFFF"), "wash": .object([:])])
    raw[path: ["content", "subtitle", "glow"]] = .bool(true); m.replaceDocument(ActivityDocument(raw: raw))
    m.resetLook()
    XCTAssertEqual(m.document.raw[path: ["background"]], .object(["color": .string("#1C1C1E")]))
    XCTAssertNil(m.document.raw[path: ["content", "title", "font"]])
    XCTAssertNil(m.document.raw[path: ["content", "title", "size"]])
    XCTAssertNil(m.document.raw[path: ["content", "subtitle", "color"]])
    XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "text"]], .string("Grace"))
    XCTAssertEqual(m.document.raw[path: ["content", "subtitle", "glow"]], .bool(true))
    XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "text"]], .string("WEEK ONE"))
    XCTAssertEqual(m.document.raw[path: ["content", "theme"]], .string("bottom"))
}
```

- `testCoverContentDecodesSize` (D14) — a cover with `title.size 48` decodes `titleStyle.size == 48`, `subtitleStyle.size == nil`; `ActivityViewerMapper.coverState(...)` gives `titleStyle.size == 48`

```swift
func testCoverContentDecodesSize() {
    let m = CoverEditModel(document: .cover(theme: .middle), lessonTitle: "G"); m.setSize(48, slot: .title)
    guard case .cover(let c) = m.document.renderable else { return XCTFail("not a cover") }
    XCTAssertEqual(c.titleStyle.size, 48); XCTAssertNil(c.subtitleStyle.size)
    let page = ActivityViewerMapper.coverState(c, lessonTitle: "G", day: 1, mode: .player, background: .init(color: .black))
    XCTAssertEqual(page.titleStyle.size, 48)
}
```

- [ ] **Step 1: Write the tests**
- [ ] **Step 2: Run them through the verifier's commit tier (`iphone-xctest`), watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**
- [ ] **Step 5: Commit** — `feat(cover-editor-polish): cover size and reset in the model`

### Task 5: Palette and the right-edge size slider in the cover editor
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D3, D5

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:2675-2728` — `swatchRow` and the text Colour panel use `ActivitiesEditorScreen.palettePages`; delete `CoverSwatches`
- Modify: `…Container.swift` `coverState` (:2439) — `sizeValue` for the typed title/subtitle; `coverPage` (:257) passes `onSizeChange`/`onSizeEnded`
- Modify: `…Container.swift` Model cover section (:2019-2175) — `coverSizeDraft: Int?`, `changeCoverSize(_ value: CGFloat)`, `endCoverSize() async`
- Test: `iphone/MakeReadyCaptureTests/CoverEditModelTests.swift` (palette test replaced), `ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `ActivitiesEditorScreen.palettePages`, `CoverEditorScreen.State.sizeValue`, `onSizeChange`, `onSizeEnded` (Task 3); `CoverEditModel.setSize`, `sizeRange(of:)`, `defaultSize(of:)` (Task 4)
- Produces: `Model.changeCoverSize(_ value: CGFloat)` (display only), `Model.endCoverSize() async` (writes + saves)

**Behaviour:**
- text, background and wash swatch rows show `palettePages` (6 pages); the outlined swatch matches the stored hex case-insensitively (D3)
- `sizeValue` is `(size − min) / (max − min)` for the typed title or subtitle (stored size, else the default); nil for the eyebrow and with nothing typed (D5)
- `changeCoverSize` maps 0…1 to whole points in the range and shows it on the page without writing; `endCoverSize` calls `setSize` and saves once (D5)

**Tests:**
- `testCoverRowsUseTheTextPagePalette` (D3)

```swift
func testCoverRowsUseTheTextPagePalette() {
    XCTAssertEqual(ActivitiesEditorScreen.palettePages.count, 6)
}
```

- `testCoverSizeSliderShowsOnlyForTitleAndSubtitleAndSavesOnEnd` (D5)

```swift
func testCoverSizeSliderShowsOnlyForTitleAndSubtitleAndSavesOnEnd() async {
    let model = await makeCoverModel()            // the file's existing cover fixture helper
    model.enterCoverEdit(); await model.tapCoverText(.eyebrow)
    XCTAssertNil(ActivitiesEditorContainer.coverState(model, app: .shared)?.sizeValue)
    await model.tapCoverText(.title)
    XCTAssertEqual(ActivitiesEditorContainer.coverState(model, app: .shared)?.sizeValue ?? -1, 0.5, accuracy: 0.001) // 40 in 24–56
    model.changeCoverSize(1)
    XCTAssertNil(model.document.raw[path: ["content", "title", "size"]])   // display only
    await model.endCoverSize()
    XCTAssertEqual(model.document.raw[path: ["content", "title", "size"]], .number(56))
    XCTAssertEqual(saveCount(model), 1)          // the file's existing save spy
}
```

- [ ] **Step 1: Write the tests** (replace `testEachCoverSwatchMapsBackToItsOwnHex`)
- [ ] **Step 2: Run them (`iphone-xctest`), watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint lint` delta clean
- [ ] **Step 5: Commit** — `feat(cover-editor-polish): cover swatches and the size slider`

### Task 6: Header Done in cover Edit, and Reset with its confirm
App: iphone
Phase: 4
Recipe: present-overlay
Decisions: D7, D8, D9, D10, D11, D12

**Files:**
- Modify: `…Container.swift:940-967` `done()` — cover Edit branch; `screenState` (:526-530) maps `coverEditing`
- Modify: `…Container.swift` — `isResetCoverOpen`, `openResetCover()`, `confirmResetCover() async`; the confirm beside the Remove-cover one (:77-86); `coverPage` passes `onReset`
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `ActivitiesEditorScreen.State.coverEditing`, `CoverEditorScreen` `onReset` (Task 3); `CoverEditModel.resetLook()` (Task 4)
- Produces: `Model.isResetCoverOpen`, `Model.openResetCover()`, `Model.confirmResetCover() async`

**Behaviour:**
- `coverEditing` is true only when `canvasContent == .cover`, `coverPageMode == .edit` and `coverEditingSlot == nil` (D7)
- `done()` in that state runs `coverDone()`: panel closed, cover saved, Preview, navigator not popped (D7); in cover Preview it still leaves (D8); while typing it ends the text edit (D9)
- `openResetCover` closes any cover panel and opens the confirm (D10); confirm copy exactly:

```swift
static let resetCoverTitle = "Reset the cover?"
static let resetCoverBody = "The background and every text's font, colour and size go back to the defaults. Your words and the theme stay."
static let resetCoverConfirm = "Reset"
static let resetCoverKeep = "Cancel"
```

- `confirmResetCover` applies `resetLook()` to the buffer and saves; Cancel (`cancelPresentation`) changes nothing (D11, D12)

**Tests:**
- `testHeaderDoneInCoverEditReturnsToPreviewWithoutLeaving` (D7, D8)

```swift
func testHeaderDoneInCoverEditReturnsToPreviewWithoutLeaving() async {
    let (model, nav) = await makeCoverModelWithNavigator()
    model.enterCoverEdit()
    XCTAssertTrue(ActivitiesEditorContainer.screenState(model, app: .shared).coverEditing)
    await model.done()
    XCTAssertEqual(model.coverPageMode, .preview); XCTAssertEqual(nav.pops, 0)
    await model.done()
    XCTAssertEqual(nav.pops, 1)
}
```

- `testResetAsksThenResetsTheLookOnly` (D11, D12)

```swift
func testResetAsksThenResetsTheLookOnly() async {
    let model = await makeStyledCoverModel()   // title font + size, image background
    model.enterCoverEdit(); model.openResetCover()
    XCTAssertTrue(model.isResetCoverOpen)
    model.cancelPresentation(); XCTAssertNotNil(model.document.raw[path: ["content", "title", "size"]])
    model.openResetCover(); await model.confirmResetCover()
    XCTAssertNil(model.document.raw[path: ["content", "title", "size"]])
    XCTAssertEqual(model.document.raw[path: ["background"]], .object(["color": .string("#1C1C1E")]))
    XCTAssertFalse(model.isResetCoverOpen)
}
```

- [ ] **Step 1: Write the tests**
- [ ] **Step 2: Run them (`iphone-xctest`), watch them fail**
- [ ] **Step 3: Implement to the Behaviour**, the confirm as `.actionMenuPresentation` + `ActionMenuOverlay` like Remove cover
- [ ] **Step 4: Run them, watch them pass**
- [ ] **Step 5: Commit** — `feat(cover-editor-polish): header Done finishes cover Edit; Reset with a confirm`

### Task 7: The cover swipes in Preview and slides back in
App: iphone
Phase: 4
Recipe: transition-review
Decisions: D1, D2

**Files:**
- Modify: `…Container.swift:597-624` — `applyNeighbourPages` runs for the cover in Preview; a neighbour that is a cover is built for the screen's cover-neighbour view
- Modify: `…Container.swift:526-530` — `coverPreview` mapped; `editorScreen` passes the cover-neighbour view
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorMapperTests.swift`

**Interfaces:**
- Consumes: `ActivitiesEditorScreen.State.coverPreview` and the cover-neighbour view input (Task 3); `ActivityViewerMapper.coverState` (Task 4)
- Produces: `ActivitiesEditorContainer.coverNeighbourState(_ activity: ContentActivity, app: AppState) -> CoverPage.State?`

**Behaviour:**
- `coverPreview` is true only while the cover is in Preview; in Edit it is false, so nothing swipes (D1)
- on the cover in Preview, `nextPage` is activity 2's Preview page; a committed swipe goes through `selectSlide`, which saves the cover (D1)
- on activity 2 in Preview whose previous activity is the cover, the incoming page is `coverNeighbourState` drawn in `player` mode from the stored activity (D2)

**Tests:**
- `testCoverPreviewFlagFollowsTheCoverMode` (D1)

```swift
func testCoverPreviewFlagFollowsTheCoverMode() async {
    let model = await makeCoverModel()
    XCTAssertTrue(ActivitiesEditorContainer.screenState(model, app: .shared).coverPreview)
    model.enterCoverEdit()
    XCTAssertFalse(ActivitiesEditorContainer.screenState(model, app: .shared).coverPreview)
}
```

- `testTheCoverIsDrawnAsTheIncomingNeighbour` (D2)

```swift
func testTheCoverIsDrawnAsTheIncomingNeighbour() {
    let cover = ContentActivity.fixture(kind: "cover", document: .cover(theme: .top), position: 0)
    let state = ActivitiesEditorContainer.coverNeighbourState(cover, app: .shared)
    XCTAssertEqual(state?.theme, .top); XCTAssertEqual(state?.mode, .player)
}
```

- [ ] **Step 1: Write the tests** (use the files' existing activity/model fixture helpers in place of the placeholders named here)
- [ ] **Step 2: Run them (`iphone-xctest`), watch them fail**
- [ ] **Step 3: Implement to the Behaviour**; run `/transition-review` on the diff
- [ ] **Step 4: Run them, watch them pass**
- [ ] **Step 5: Commit** — `feat(cover-editor-polish): the cover swipes in Preview and slides back in`
