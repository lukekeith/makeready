# text-edit-in-place — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Text pages in the lesson editor are edited where the text sits, and a theme on an empty text page adds its styled box with the theme's demo line as a placeholder, opened for typing.

**Architecture:** The d2m-built views (activities-editor screen, C-092 CanvasTextObject, C-175 TextTheme) change first through d2m's handover lane — one `request_project_change`, renders approved by the owner. The container (`MakeReady/UI2/Containers/Programs/`) then inserts the theme box on an empty page, keeps a page's only empty box, passes the placeholder and opens the box when the themes sheet closes.

**Tech Stack:** iphone — Swift 5 / SwiftUI, `@Observable` container models, XCTest in `MakeReadyCaptureTests`.

**Spec:** `docs/features/text-edit-in-place/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(text-edit-in-place): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | iphone | 1 | d2m has rebuilt the editor screen, C-092 and C-175: text pages edit in place, the placeholder prop exists, themes carry a demo line — renders approved by the owner |
| 2 | iphone | 2–3 | the container inserts and keeps the theme box, passes the placeholder, opens it on sheet close, and the theme cards show the demo line |

---

### Task 1: d2m — edit in place, placeholder prop, theme demo line
App: iphone
Phase: 1
Recipe: REFERENCE §Contract and the contract freeze — the d2m handover lane (d2m-channel `request_project_change` → `wait_project_change`); never edit `iphone/MakeReadyUI/` by hand
Decisions: D1, D2, D3, D5, D6, D12, D13, D14, D15

**Files:**
- Modify (by d2m): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift` — `canvasObject` `:1764-1857`, width handles `:1635-1638`, `grabAreas`/`grabTarget` `:1946-1971`, `scrollDriver`/`openTextHolds`/`typingOffset` `:2893-2928`, `pagedInsets` `:2860-2870`, draft layout/`editSlotShift`/`openTextLift`/`widthHandles`/`resizeDraft` `:4203-4299`, slot constants `:4737-4758`
- Modify (by d2m): `iphone/MakeReadyUI/CanvasTextObject.swift` — `transformed` `:431-437`, `showsPlaceholder` `:378`, `placeholderRow` `:552-560`
- Modify (by d2m): `iphone/MakeReadyUI/TextTheme.swift` — a `placeholder` field, defaulted in the private init `:131`
- Test (by d2m): `iphone/MakeReadyCaptureTests/ActivitiesEditorScreenContractTests.swift`, `TextThemeCatalogueTests.swift`

**Interfaces:**
- Produces: `CanvasTextObject.placeholder` — optional string; nil draws "Type something…"; drawn in the object's own colour at placeholder opacity.
- Produces: `ActivitiesEditorScreen.State.placeholder` — optional string, page-level, passed to every C-092 in editor mode.
- Produces: `TextTheme.placeholder` — string, "Are you walking with God, or just walking near Him?" for every catalogue entry.
- Produces: `ActivitiesEditorScreen.revealOffset(objectBottom:viewport:containerHeight:keyboardOverlap:unit:topInset:)` — static, returns the content offset in points that shows the object's drawn bottom `typingClearance` above bar + keyboard, or nil when already visible (exposed like `canvasMode` for the contract test).

**Behaviour:**
- On `isPagedText`, the edited and the highlighting object draw at their stored transform (centre, width, scale, rotation); the edit slot, the 150 ms transform↔slot animation, `openTextLift`, `draftCentreX` and `slotCentreX` no longer apply to text pages (D1, D2, D12)
- C-092 editor mode keeps the transform's scale and rotation instead of identity (D2)
- with a text open or highlighting, a text page takes the bottom scroll inset (bars + keyboard) and the scroll driver reveals the object's drawn bottom (after scale and rotation) `typingClearance` above bar + keyboard; no scroll when visible (D3)
- width handles sit on the drawn frame (width × scale, the object's rotation passed to C-091); resizing works in unscaled units (D13, findings F3)
- other objects keep today's dimming; slider and Selection row unchanged (D13)
- list markers, start number, marks and highlights stay hidden while typing, as today (D15)
- Bible/flow block pages unchanged (D11)

**Tests:**
- `revealOffset is nil when the open text's bottom is visible` — bottom 500 of a 956 viewport, no keyboard (D3)

```swift
func testRevealOffsetNilWhenVisible() {
    XCTAssertNil(ActivitiesEditorScreen.revealOffset(objectBottom: 500, viewport: 956, containerHeight: 120,
                                                     keyboardOverlap: 0, unit: 1, topInset: 0))
}
```

- `revealOffset brings a bottom behind the keyboard above it` — the offset equals the overlap plus clearance (D3)

```swift
func testRevealOffsetLiftsAboveKeyboard() {
    let offset = ActivitiesEditorScreen.revealOffset(objectBottom: 800, viewport: 956, containerHeight: 60,
                                                     keyboardOverlap: 336, unit: 1, topInset: 0)
    XCTAssertEqual(offset!, 800 - (956 - 60 - 336 - ActivitiesEditorScreen.typingClearance), accuracy: 0.5)
}
```

- `every text theme carries the shared demo line` (D6)

```swift
func testEveryThemeHasTheDemoLine() {
    for theme in TextTheme.catalogue {
        XCTAssertEqual(theme.placeholder, "Are you walking with God, or just walking near Him?")
    }
}
```

- [ ] **Step 1: `check_project_change`** for subjects `activities-editor`, `C-092`, `C-175` — confirm the lane is handover; note F8 (C-092's blocked build step, activities-editor's open run stop) in the request
- [ ] **Step 2: `request_project_change`** — one request, intent = this task's Behaviour and Interfaces, references = `docs/features/text-edit-in-place/SPEC.md` (committed on `main`), asking for renders: a themed text page with a rotated, scaled text open in place with the keyboard; an empty themed page with the grey demo line; a long text revealing above the keyboard (F1)
- [ ] **Step 3: `wait_project_change`** — answer questions from the SPEC; on `timedOut` call again
- [ ] **Step 4: Show the owner the renders** and take their approval (approve_project_change on a held item); a correction goes back as `answer_project_change`
- [ ] **Step 5: Confirm the listed tests exist in d2m's commit and the build passes `swiftlint` from `iphone/`**; record `contract: frozen <date>` on the manifest

### Task 2: Theme on an empty text page inserts its box
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D4, D6, D8, D9

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/TextThemeDocument.swift:13-61` — `apply` and `blankSlate` insert one empty object on a page with none
- Test: `iphone/MakeReadyCaptureTests/TextThemeDocumentTests.swift`

**Interfaces:**
- Consumes: `ActivitiesEditorMapper.appendObject(to:centerY:)` — returns the document with one new empty object and its index (F7)
- Produces: `TextThemeDocument.apply` / `blankSlate` — unchanged signatures; a text canvas page with zero text objects comes back with exactly one, styled by the theme (or the plain defaults) with empty `text`

**Behaviour:**
- a theme applied to a text page with zero objects appends one empty object, then resolves it with the theme (one box: every catalogue theme has one) (D4)
- a page that already has objects gets no new one (D4)
- Blank slate on an empty page appends one object on the plain defaults (D9)
- the inserted object's `text` is the empty string — never the demo line (D5, D6)

**Tests:**
- `apply on an empty text page adds one empty box in the theme's style` (D4, D5)

```swift
func testApplyOnEmptyPageAddsTheThemeBox() {
    let empty = textDocument(objectText: "").removingObjects()
    let out = TextThemeDocument.apply(TextTheme.named("paper")!, to: empty, stock: stock, measure: flat)
    XCTAssertEqual(out.textObjects.count, 1)
    XCTAssertEqual(out.textObjects[0].text, "")
    XCTAssertEqual(out.textObjects[0].font, TextTheme.named("paper")!.font)
    XCTAssertEqual(out.textObjects[0].color, TextTheme.named("paper")!.ink)
}
```

- `apply on a page with text adds nothing` (D4)

```swift
func testApplyKeepsObjectCount() {
    let out = TextThemeDocument.apply(TextTheme.named("paper")!, to: textDocument(objectText: "Hi"), stock: stock, measure: flat)
    XCTAssertEqual(out.textObjects.count, 1)
    XCTAssertEqual(out.textObjects[0].text, "Hi")
}
```

- `Blank slate on an empty page adds one plain box` (D9)

```swift
func testBlankSlateOnEmptyPageAddsOnePlainBox() {
    let out = TextThemeDocument.blankSlate(textDocument(objectText: "").removingObjects(), measure: flat)
    XCTAssertEqual(out.textObjects.count, 1)
    XCTAssertEqual(out.textObjects[0].font, TextThemeEngine.blankSlate.font)
    XCTAssertNil(out.themeId)
}
```

- [ ] **Step 1: Write the listed tests** — `removingObjects()` is a test-file helper that empties `content.objects` via `ActivitiesEditorMapper.removeObject(at:from:)`
- [ ] **Step 2: Run `xcodebuild test -project MakeReady.xcodeproj -scheme MakeReady -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:MakeReadyCaptureTests/TextThemeDocumentTests`, watch them fail**
- [ ] **Step 3: Implement the insert in `apply` and `blankSlate`** to the Behaviour
- [ ] **Step 4: Run the same command, watch them pass**
- [ ] **Step 5: Commit** — `feat(text-edit-in-place): a theme on an empty text page adds its box`

### Task 3: Keep the only empty box, pass the placeholder, open on sheet close, demo cards
App: iphone
Phase: 2
Recipe: test-driven-development · ios-error-surface (no new catch expected)
Decisions: D5, D6, D7, D8, D10

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — `commitEdit`/`isAddedObjectEmpty`/`isThemedObjectEmpty` `:1297-1328`, `cancel` `:1229-1243`, `pageWithoutUnfinishedAdditions` `:1585`, the sheet's close `:2548-2556` and its `onDone`, `textThemeCardPage` `:318-330`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift` — screen state gets `placeholder` from `TextTheme.named(themeId)?.placeholder`
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`, `ActivitiesEditorMapperTests.swift`

**Interfaces:**
- Consumes: `TextTheme.placeholder`, `ActivitiesEditorScreen.State.placeholder` (Task 1); `TextThemeDocument.apply` inserting the box (Task 2)
- Produces: `ActivitiesEditorMapper.keepsEmptyObject(_ doc:)` — true when the page is a text canvas whose every text object is empty after trimming

**Behaviour:**
- an empty object is dropped on commit, cancel and in `pageWithoutUnfinishedAdditions` only when `keepsEmptyObject` is false — a page whose text objects are all empty keeps them (D8)
- the screen state's `placeholder` is the page theme's demo line; nil on an unthemed page (D5, D6)
- when the themes sheet closes through its own close (not `exitEdit`), in Edit, with exactly one text object and it is empty, that object opens for typing (`tapObject` path) (D7, F5)
- choosing themes while the sheet is open opens nothing (D7)
- `textThemeCardPage` uses the demo line instead of the medium sample when the page has no words (D10, F6)

**Tests:**
- `commit keeps the page's only empty box` (D8)

```swift
func testCommitKeepsOnlyEmptyBox() async {
    let model = makeModel(document: themedEmptyPage())
    model.tapObject(0)
    let dropped = await model.commitEdit()
    XCTAssertNil(dropped)
    XCTAssertEqual(model.document.textObjects.count, 1)
}
```

- `commit still drops an empty box beside real text` (D8)

```swift
func testCommitDropsEmptyBoxBesideText() async {
    let model = makeModel(document: themedPage(texts: ["Hello", ""]))
    model.tapObject(1)
    let dropped = await model.commitEdit()
    XCTAssertEqual(dropped, 1)
    XCTAssertEqual(model.document.textObjects.map(\.text), ["Hello"])
}
```

- `the screen carries the theme's demo line as placeholder` (D5, D6)

```swift
func testPlaceholderFromTheme() {
    let state = ActivitiesEditorMapper.state(for: themedEmptyPage())
    XCTAssertEqual(state.placeholder, "Are you walking with God, or just walking near Him?")
}
```

- `closing the themes sheet opens the empty theme box` (D7)

```swift
func testSheetCloseOpensEmptyBox() {
    let model = makeModel(document: emptyTextPage(), mode: .edit)
    model.openThemeSheet()
    model.selectTextTheme("paper")
    XCTAssertEqual(model.editingIndex, -1)
    model.themeSheetDone()
    XCTAssertEqual(model.editingIndex, 0)
}
```

- `an empty page's theme cards draw the demo line` (D10)

```swift
func testCardsOnEmptyPageUseDemoLine() {
    let page = ActivitiesEditorContainer.Model.textThemeCardPage(for: emptyTextPage())
    XCTAssertEqual(page.textObjects.first?.text, "Are you walking with God, or just walking near Him?")
}
```

- [ ] **Step 1: Write the listed tests** — match `makeModel`, `themedEmptyPage`, `themedPage`, `emptyTextPage`, `openThemeSheet`, `themeSheetDone` to the existing helpers and sheet entry points in `ActivitiesEditorContainerTests.swift` and the container; add a helper only where none exists
- [ ] **Step 2: Run `xcodebuild test … -only-testing:MakeReadyCaptureTests/ActivitiesEditorContainerTests -only-testing:MakeReadyCaptureTests/ActivitiesEditorMapperTests`, watch them fail**
- [ ] **Step 3: Implement `keepsEmptyObject` and its three call sites, the placeholder mapping, the sheet-close open and the card sample** to the Behaviour
- [ ] **Step 4: Run the same command plus `swiftlint` from `iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(text-edit-in-place): keep the theme box, placeholder, open on sheet close`
