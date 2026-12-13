# bible-themes — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** On a Bible page in Edit, the leader taps Theme and picks Blank slate or one of 24 Bible themes; the passage and its reference restyle by the theme and by how many verses the page holds (short · medium · long · scrolling passage).

**Architecture:** iPhone only (SPEC §Apps). A pure catalogue + tier engine resolves a theme and verse count into stored block styles (D9) plus a render-only `FlowThemeStyle` the d2m renderer draws. d2m lands the renderer, Theme button and cards first; then the engine; then the wiring.

**Tech Stack:** iphone — SwiftUI `@Observable` containers (`iphone/MakeReady/UI2/Containers/`), d2m-built `iphone/MakeReadyUI`, `ActivityDocument` raw JSON, XCTest (`MakeReadyCaptureTests`).

**Spec:** docs/features/bible-themes/SPEC.md (design values: `docs/features/lesson-themes/design-proof.html` :351-362 CSS, :940-1007 recipes, :1018-1085 drawing)

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(bible-themes): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | iphone | 1 | cover-designs' ThemeSheet and text-themes' engine are confirmed on the branch (F2); d2m has landed the flow renderer's Bible theme drawing, the Bible bar's Theme button and narrowed tools, and Bible ThemeSheet cards |
| 2 | iphone | 2–3 | the 25-theme Bible catalogue, verse-count tiers and the apply / Blank slate / re-tier writers exist as pure, tested container code |
| 3 | iphone | 4–5 | the editor applies themes and re-tiers on passage changes; the editor, player and rail thumbnails draw themed Bible pages |

---

### Task 1: Precondition (F2) + d2m handover — renderer Bible themes, Theme button, Bible cards
App: iphone
Phase: 1
Recipe: d2m-channel (`check_project_change` → `request_project_change` → `wait_project_change`); main context only — implementers have no MCP
Decisions: D1, D2, D3, D4, D5, D7, D10, D11, D12

Build-time risk F2, copied: cover-designs' ThemeSheet and text-themes' engine/`theme` accessor are not merged yet. **Step 1 confirms they exist; missing → stop and report, never re-implement.** Under `--agent-walk` the agent walk stands in for the owner's screen approval.

**Files:**
- Create: `docs/features/bible-themes/d2m-request.md` — the three subjects below with their decisions, committed before the request
- Modify (by d2m only): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`, `iphone/MakeReadyUI/Screens/Activities/ActivitiesPlayerScreen.swift`, `iphone/MakeReadyUI/CanvasTextObject.swift` (flow block drawing), the ThemeSheet file cover-designs landed, `iphone/MakeReadyCaptureTests/ViewRegistry.swift`, `iphone/MakeReady.xcodeproj/project.pbxproj`

**Interfaces:**
- Consumes: cover-designs' `ThemeSheet`; text-themes' `theme` accessor and theme-background writer (text-themes D5) — **record all three landed names in the ledger**
- Produces (names asked of d2m; later tasks adjust only to the names d2m lands, recorded in the ledger):
  - `FlowThemeStyle` (MakeReadyUI, `Equatable`) — `verseStyle` (`.superscript` `.lines` `.margin` `.pill` `.none` `.plain`), `citePlacement` (`.top` `.bottom` `.badge` `.band`), hex `ink` `accent` `badgeInk`, `citeFont`, Bools `citeSmallCaps` `italic` `quoteMarks` `dropCap` `panelTop` `scrolls`, `decorations: [String]` (proof keys), optional hex `panel` `split` `band`
  - `ActivitiesEditorScreen.State.flowTheme: FlowThemeStyle?` and `ActivitiesPlayerScreen.State.flowTheme: FlowThemeStyle?` — nil draws today's page exactly
  - `ActivitiesEditorScreen.State.bibleThemed: Bool` — hides the verse-numbers, line-height, padding and vertical-alignment tools; `ActivitiesEditorScreen.Tool.theme`, first in a Bible page's bottom-left bar; tapping it fires `onTheme()`
  - `FlowThemeCard` — a scaled live Bible page view (blocks + `FlowThemeStyle` + background) used as the ThemeSheet card

**Behaviour (what the request asks d2m to draw):**
- verse styles and reference placements exactly as the proof's CSS (:351-362) and `versesHTML`/`citeHTML`; `plain` draws today's `inline`; `band` only for the first citation, later pairs as `top` (D2, D4, D9)
- short tier: curly quotes drawn, never stored (D11); italic from the style, never stored marks (D12); drop cap on `dropCap` (D1)
- decorations, panel, split, band from the proof's `decorations()`/`background()`; none when `flowTheme` is nil (D5, D7)
- `scrolls` → scroll only on overflow; otherwise never (D3, house rule 4)

**Tests:**
- d2m's own capture and contract tests per view; then here: the Bible bar's tools in both states (D10)

```swift
func testBibleBarNarrowsWhenThemed() {
    var state = ActivitiesEditorScreen.State.biblePageFixture()
    XCTAssertEqual(state.bibleTools.first, .theme)
    XCTAssertTrue(state.bibleTools.contains(.verseNumbers))
    state.bibleThemed = true
    for hidden in [ActivitiesEditorScreen.Tool.verseNumbers, .lineHeight, .padding, .verticalAlignment] {
        XCTAssertFalse(state.bibleTools.contains(hidden))
    }
    XCTAssertTrue(state.bibleTools.contains(.theme))
}
```

- [ ] **Step 1: F2 precondition** — grep for the three consumed names; any missing → stop and report, write nothing
- [ ] **Step 2: Write and commit `d2m-request.md`**, then `check_project_change` per subject and one `request_project_change` — subjects: flow renderer (editor + player), Bible edit bar, ThemeSheet Bible card; references: `d2m-request.md`, `SPEC.md`, the design proof on the branch
- [ ] **Step 3: `wait_project_change` until released**; record the landed names in the ledger
- [ ] **Step 4: Add `testBibleBarNarrowsWhenThemed` (renamed to what landed) to `MakeReadyCaptureTests`; run it through the verifier's commit tier (`iphone-xctest`), watch it pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `test(bible-themes): the Bible bar narrows on a themed page`

### Task 2: Bible theme catalogue + verse-count tiers
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D1, D2, D3, D4, D6, D8, D11

Build-time risk F6, copied: theme `pad` values must fall in the document's `padding` bound 16–64 — this task clamps and tests it.

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Bible/BibleThemeCatalog.swift` — `BibleTheme` and the 25 recipes, in the proof's order
- Create: `iphone/MakeReady/UI2/Containers/Bible/BibleTier.swift` — tier, verse count, resolved values
- Test: `iphone/MakeReadyCaptureTests/BibleThemeTests.swift`

**Interfaces:**
- Consumes: `FlowContent` (`blocks`, `passages`, `passageIndex(ofBlock:)`), `FlowBlock.VerseNumbers`; `FlowThemeStyle` (Task 1) for its two enums
- Produces:
  - `BibleTheme` — the proof recipe's fields in Swift (`background` as `.solid`/`.photo(stock, wash)`/`.tint(stock, rgb)`/`.gradient(css)`; `sizes`, `align` per short/medium/long; `verse: FlowThemeStyle.VerseStyle`; `cite: FlowThemeStyle.CitePlacement`; `citeSmallCaps` = proof `citeCase` ≠ none; `pad: Double?`), defaults as the proof's `T()`/`B()`
  - `BibleThemeCatalog.all: [BibleTheme]` — Blank slate first, then the 24; `BibleThemeCatalog.theme(id:) -> BibleTheme?` — nil for an unknown id (D7)
  - `BibleTier` — `.short`, `.medium`, `.long`, `.passage`; `BibleTier.of(verseCount:) -> BibleTier`
  - `BibleTier.verseCount(in: FlowContent) -> Int` (D8)
  - `BibleTier.Resolved` — `scriptureSize`, `citationSize`, `lineHeight`, `alignment`, `verticalAlignment`, `padding`, `storedVerseNumbers: FlowBlock.VerseNumbers`; `BibleTier.resolve(_ theme: BibleTheme, tier: BibleTier) -> BibleTier.Resolved`
  - `BibleTier.style(_ theme: BibleTheme, tier: BibleTier) -> FlowThemeStyle`

**Behaviour:**
- the 25 ids and every value as `bibleThemes`/`blankBible` draw them; photos m1–m5 → stock `ridge` `river` `lake` `lake-wide` `milkyway` (D1)
- tiers: 1 → short, 2–5 → medium, 6–8 → long, ≥9 → passage (D3)
- verse count: Σ paired passage `verseEnd − verseStart + 1`; unpaired block = 1 (D8)
- scripture size `sizes[tier]`; passage = `max(sizes[long] − 1, 14)`; alignment `align[tier]`, passage uses long's (D3)
- line height 1.18 on short, the theme's otherwise; vertical alignment `center` for short and medium, `top` for long and passage; Blank slate `top` (D3, D5)
- padding `pad ?? 28` clamped to 16…64; Blank slate 32 (D5, F6)
- citation size 13 (Blank slate 14, `citeSmallCaps` false) (D4)
- stored `verseNumbers`: short tier → `hidden`; else `super`→`inline`, `margin`→`gutter`, `none`→`hidden`, `lines`/`pill`/`plain`→`inline` (D6, D11, D2)
- style: `quoteMarks` true only on short and not Blank slate; `scrolls` true only on passage; short tier draws `verseStyle .none` unless `plain` (proof `versesHTML`) (D3, D11)
- `badgeInk` as the proof's `citeHTML` (D4)

**Tests:**
- `testCatalogueHasTheTwentyFiveIdsInOrder` (D1)

```swift
func testCatalogueHasTheTwentyFiveIdsInOrder() {
    XCTAssertEqual(BibleThemeCatalog.all.map(\.id), ["blank","parchment","psalter","redletter","chapel","lamp","stone","indigo","monostudy","highlighter","blueprint","editorial","ember","sky","scroll","nightpsalm","stillwaters","hillside","summitpanel","tintviolet","tintteal","tintwine","tintforest","morning","minimal"])
    XCTAssertNil(BibleThemeCatalog.theme(id: "unknown-theme"))
    let p = BibleThemeCatalog.theme(id: "psalter")!
    XCTAssertEqual(p.sizes, [32, 21, 17]); XCTAssertEqual(p.verse, .margin); XCTAssertEqual(p.cite, .top); XCTAssertEqual(p.accent, "#8A6D3B")
}
```

- `testTierBoundaries` (D3)

```swift
func testTierBoundaries() {
    XCTAssertEqual([1, 2, 5, 6, 8, 9, 40].map(BibleTier.of(verseCount:)), [.short, .medium, .medium, .long, .long, .passage, .passage])
}
```

- `testPassageTierIsLongMinusOneFloor14` (D3)

```swift
func testPassageTierIsLongMinusOneFloor14() {
    XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "psalter")!, tier: .passage).scriptureSize, 16)
    XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "monostudy")!, tier: .passage).scriptureSize, 14)
    XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "hillside")!, tier: .passage).scriptureSize, 14)
    let r = BibleTier.resolve(BibleThemeCatalog.theme(id: "psalter")!, tier: .passage)
    XCTAssertEqual(r.verticalAlignment, "top"); XCTAssertTrue(BibleTier.style(BibleThemeCatalog.theme(id: "psalter")!, tier: .passage).scrolls)
    XCTAssertFalse(BibleTier.style(BibleThemeCatalog.theme(id: "psalter")!, tier: .long).scrolls)
}
```

- `testVerseCountSumsEveryPassage` — two 4-verse passages count 8 (long); an unpaired scripture block counts 1 (D8)

```swift
func testVerseCountSumsEveryPassage() {
    let flow = FlowContent(fixture: .twoPassages(verses: [(1, 4), (5, 8)]))
    XCTAssertEqual(BibleTier.verseCount(in: flow), 8)
    XCTAssertEqual(BibleTier.of(verseCount: BibleTier.verseCount(in: flow)), .long)
    XCTAssertEqual(BibleTier.verseCount(in: FlowContent(fixture: .unpairedScripture)), 1)
}
```

- `testStoredVerseNumbersMapping` (D6, D11)

```swift
func testStoredVerseNumbersMapping() {
    func stored(_ id: String, _ tier: BibleTier) -> FlowBlock.VerseNumbers { BibleTier.resolve(BibleThemeCatalog.theme(id: id)!, tier: tier).storedVerseNumbers }
    XCTAssertEqual(stored("redletter", .medium), .inline)   // super
    XCTAssertEqual(stored("psalter", .medium), .gutter)     // margin
    XCTAssertEqual(stored("minimal", .medium), .hidden)     // none
    XCTAssertEqual(stored("parchment", .medium), .inline)   // lines
    XCTAssertEqual(stored("highlighter", .medium), .inline) // pill
    XCTAssertEqual(stored("psalter", .short), .hidden)
}
```

- `testShortTierQuotesAndResolvedValues` (D3, D4, D5, D11, F6)

```swift
func testShortTierQuotesAndResolvedValues() {
    let lamp = BibleThemeCatalog.theme(id: "lamp")!
    XCTAssertTrue(BibleTier.style(lamp, tier: .short).quoteMarks)
    XCTAssertEqual(BibleTier.style(lamp, tier: .short).verseStyle, .none)
    XCTAssertFalse(BibleTier.style(lamp, tier: .medium).quoteMarks)
    XCTAssertFalse(BibleTier.style(BibleThemeCatalog.theme(id: "blank")!, tier: .short).quoteMarks)
    let r = BibleTier.resolve(lamp, tier: .short)
    XCTAssertEqual(r.scriptureSize, 30); XCTAssertEqual(r.lineHeight, 1.18); XCTAssertEqual(r.verticalAlignment, "center"); XCTAssertEqual(r.citationSize, 13)
    XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "monostudy")!, tier: .long).padding, 44)
    XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "blank")!, tier: .medium).padding, 32)
    XCTAssertEqual(BibleTier.resolve(BibleThemeCatalog.theme(id: "blank")!, tier: .medium).citationSize, 14)
    XCTAssertEqual(BibleTier.style(BibleThemeCatalog.theme(id: "sky")!, tier: .medium).badgeInk, "#DCECF7")
    XCTAssertEqual(BibleTier.style(BibleThemeCatalog.theme(id: "highlighter")!, tier: .medium).badgeInk, "#16181D")
}
```

- [ ] **Step 1: Write the listed tests**; the two `FlowContent` fixtures are raw JSON in the test file
- [ ] **Step 2: Run them through the verifier's commit tier (`iphone-xctest`), watch them fail**
- [ ] **Step 3: Write the catalogue from the proof and the tier functions to the Behaviour**; register the files in `project.pbxproj`
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(bible-themes): Bible theme catalogue and verse-count tiers`

### Task 3: Apply, Blank slate and re-tier writers
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D5, D6, D7, D9, D10, D11, D12

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Bible/BibleTheming.swift` — writes a theme into a Bible document
- Test: `iphone/MakeReadyCaptureTests/BibleThemingTests.swift`

**Interfaces:**
- Consumes: `BibleThemeCatalog`, `BibleTier` (Task 2); text-themes' `theme` accessor and theme-background writer (names in the ledger, Task 1); `BibleFlowEditing`'s raw-block patterns (`iphone/MakeReady/UI2/Containers/Bible/BibleFlowEditing.swift:299-341`)
- Produces: `BibleTheming.apply(_ theme: BibleTheme, to document: ActivityDocument) -> ActivityDocument`; `BibleTheming.retier(_ document: ActivityDocument, from previous: ActivityDocument) -> ActivityDocument`; `BibleTheming.theme(of document: ActivityDocument) -> BibleTheme?` — nil when unthemed or the id is unknown (D7)

**Behaviour:**
- apply sets `theme.id` (Blank slate removes `theme`), writes the background through text-themes' writer, `padding` and `verticalAlignment` from the resolved tier (D5)
- every text and scripture block's font, weight, size, colour, alignment and line height reset to the theme's; citation blocks get `citeFont`, weight 700, the citation size and the accent (Blank slate: ink) — a `badge` citation stores `ink` so a released build stays readable; spacers untouched (D5, D9, D4)
- scripture blocks store `storedVerseNumbers` (D6, D11); text is never given quotation marks or `italic` marks (D11, D12)
- citation order: `bottom` and Blank slate move each citation directly after its scripture block; `top`, `badge`, `band` directly before; a page with no citation adds none (D9)
- retier recomputes the tier from the new verse count and rewrites sizes, line height, alignment, vertical alignment and stored verse numbers — except a block whose stored size differs from what the previous tier resolved for its role keeps its size (a leader override, D10); unthemed or unknown id → document unchanged (D7)
- re-applying a theme is idempotent (D9, D11)

**Tests:**
- `testApplyWritesSavedStylesAndCitationOrder` (D5, D9)

```swift
func testApplyWritesSavedStylesAndCitationOrder() {
    let doc = BibleTheming.apply(BibleThemeCatalog.theme(id: "redletter")!, to: bibleDoc(verses: 3, citationFirst: true))
    let flow = doc.flowContent!
    XCTAssertEqual(flow.blocks.map(\.kind.rawValue), ["scripture", "text"])   // cite bottom
    XCTAssertEqual(flow.blocks[0].size, 20); XCTAssertEqual(flow.blocks[0].color, "#1B1A17"); XCTAssertEqual(flow.blocks[0].font, "serif")
    XCTAssertEqual(flow.blocks[1].color, "#B91C1C"); XCTAssertEqual(flow.blocks[1].size, 13)
    XCTAssertEqual(themeId(doc), "redletter")
    let top = BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: doc).flowContent!
    XCTAssertEqual(top.blocks.map(\.kind.rawValue), ["text", "scripture"])
}
```

- `testBlankSlateRestoresDefaultsAndClearsTheme` (D5)

```swift
func testBlankSlateRestoresDefaultsAndClearsTheme() {
    let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "chapel")!, to: bibleDoc(verses: 1, citationFirst: true))
    let blank = BibleTheming.apply(BibleThemeCatalog.theme(id: "blank")!, to: themed)
    let flow = blank.flowContent!
    XCTAssertNil(themeId(blank))
    XCTAssertEqual(flow.blocks.map(\.kind.rawValue), ["scripture", "text"])
    XCTAssertEqual(flow.blocks[0].font, "serif"); XCTAssertEqual(flow.blocks[0].size, 18); XCTAssertEqual(flow.blocks[0].color, "#111111")
    XCTAssertEqual(flow.blocks[1].font, "sans"); XCTAssertEqual(flow.blocks[1].size, 14); XCTAssertEqual(flow.blocks[1].weight, 700)
    XCTAssertEqual(flow.padding, 32); XCTAssertEqual(flow.verticalAlignment.rawValue, "top")
}
```

- `testShortTierStoresNoQuotesNoItalicsHiddenNumbers` (D11, D12, D6)

```swift
func testShortTierStoresNoQuotesNoItalicsHiddenNumbers() {
    let source = bibleDoc(verses: 1, citationFirst: true)
    let doc = BibleTheming.apply(BibleThemeCatalog.theme(id: "chapel")!, to: source)
    let s = doc.flowContent!.blocks.first { $0.kind == .scripture }!
    XCTAssertEqual(s.text, source.flowContent!.blocks.first { $0.kind == .scripture }!.text)
    XCTAssertEqual(s.verseNumbers, .hidden); XCTAssertTrue(s.marks.isEmpty)
    XCTAssertEqual(BibleTheming.apply(BibleThemeCatalog.theme(id: "chapel")!, to: doc), doc)
}
```

- `testRetierFollowsPassageButKeepsSizeOverride` (D3, D10)

```swift
func testRetierFollowsPassageButKeepsSizeOverride() {
    let one = BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: bibleDoc(verses: 1, citationFirst: true))
    let three = BibleTheming.retier(withPassage(one, verses: 3), from: one)
    XCTAssertEqual(scripture(three).size, 21); XCTAssertEqual(scripture(three).verseNumbers, .gutter)
    let overridden = withScriptureSize(three, 24)
    let fourteen = BibleTheming.retier(withPassage(overridden, verses: 14), from: overridden)
    XCTAssertEqual(scripture(fourteen).size, 24)
    XCTAssertEqual(fourteen.flowContent!.verticalAlignment.rawValue, "top")
}
```

- `testUnknownIdIsLeftAlone` (D7)

```swift
func testUnknownIdIsLeftAlone() {
    let doc = withThemeId(bibleDoc(verses: 2, citationFirst: true), "future-theme")
    XCTAssertNil(BibleTheming.theme(of: doc))
    let moved = withPassage(doc, verses: 9)
    XCTAssertEqual(BibleTheming.retier(moved, from: doc), moved)
}
```

- [ ] **Step 1: Write the listed tests**; the helpers are private raw-JSON builders in the test file
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement `BibleTheming` to the Behaviour**; register the files in `project.pbxproj`
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(bible-themes): apply, Blank slate and re-tier write Bible themes`

### Task 4: The editor applies Bible themes and re-tiers on passage changes
App: iphone
Phase: 3
Recipe: /present-overlay
Decisions: D3, D5, D7, D8, D9, D10

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:1304, 1778, 1816` — `onTheme` opens the ThemeSheet; select applies; add/replace/remove passage re-tiers
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:102-121` — `flowTheme` and `bibleThemed` on the editor state
- Test: `iphone/MakeReadyCaptureTests/BibleEditorTests.swift`

**Interfaces:**
- Consumes: `BibleTheming` (Task 3); `BibleTier`, `BibleThemeCatalog` (Task 2); `ThemeSheet`, `FlowThemeCard`, `flowTheme`, `bibleThemed`, `onTheme` (Task 1)
- Produces: `ActivitiesEditorMapper.flowTheme(for: ActivityDocument) -> FlowThemeStyle?`; `ActivitiesEditorMapper.bibleThemeCards(for: ActivityDocument) -> [(id: String, title: String, document: ActivityDocument)]` — each card's document is `BibleTheming.apply` on this page

**Behaviour:**
- Theme opens the ThemeSheet by its existing Route; cards Blank slate then the 24, each this page drawn themed; selected = the page's id, none if unknown (D5, D7)
- a tap applies at once through the existing save path; Done closes (D5)
- adding, changing or removing a passage on a themed page runs `retier` against the previous document (D3, D8)
- `bibleThemed` is true while the page has any `theme` id, known or not; Blank slate brings every tool back (D10)
- `flowTheme` is the resolved style for a known id and the current tier; nil unthemed or unknown (D7)

**Tests:**
- `testMapperThemesAndNarrowsAThemedPage` (D7, D10)

```swift
func testMapperThemesAndNarrowsAThemedPage() {
    let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "highlighter")!, to: bibleDocument(verses: 3))
    XCTAssertEqual(ActivitiesEditorMapper.flowTheme(for: themed)?.verseStyle, .pill)
    XCTAssertEqual(ActivitiesEditorMapper.flowTheme(for: themed)?.citePlacement, .badge)
    XCTAssertNil(ActivitiesEditorMapper.flowTheme(for: withThemeId(bibleDocument(verses: 3), "future-theme")))
    XCTAssertTrue(editorState(for: withThemeId(bibleDocument(verses: 3), "future-theme")).bibleThemed)
    XCTAssertFalse(editorState(for: bibleDocument(verses: 3)).bibleThemed)
}
```

- `testThemeCardsAreBlankThenTheTwentyFour` (D5)

```swift
func testThemeCardsAreBlankThenTheTwentyFour() {
    let cards = ActivitiesEditorMapper.bibleThemeCards(for: bibleDocument(verses: 1))
    XCTAssertEqual(cards.count, 25); XCTAssertEqual(cards.first?.id, "blank"); XCTAssertEqual(cards.last?.id, "minimal")
}
```

- `testChangingThePassageRetiers` — through the container's passage-change handler (D3, D8)

```swift
func testChangingThePassageRetiers() {
    let container = editorContainer(document: BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: bibleDocument(verses: 1)))
    container.replaceFirstPassage(verses: 14)
    XCTAssertEqual(scripture(container.document).size, 16)
    XCTAssertEqual(ActivitiesEditorMapper.flowTheme(for: container.document)?.scrolls, true)
}
```

- [ ] **Step 1: Write the listed tests**, reusing `BibleEditorTests`' existing fixtures
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Wire the mapper and container to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`; `/transition-review` on the diff
- [ ] **Step 5: Commit** — `feat(bible-themes): the Bible editor applies themes and re-tiers`

### Task 5: The player and rail thumbnails draw themed Bible pages
App: iphone
Phase: 3
Recipe: test-driven-development · tiny
Decisions: D3, D7

Build-time risk F7, copied: rail thumbnails draw Bible pages from saved styles; decorations need the theme id — this task bumps ActivityThumbnail's renderVersion.

**Files:**
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:543` — the player state's `flowTheme` from `ActivitiesEditorMapper.flowTheme(for:)`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:34` — `renderVersion` 9 → 10
- Test: `iphone/MakeReadyCaptureTests/ActivityThumbnailTests.swift`, `iphone/MakeReadyCaptureTests/BibleEditorTests.swift`

**Interfaces:**
- Consumes: `ActivitiesEditorMapper.flowTheme(for:)` (Task 4); `ActivitiesPlayerScreen.State.flowTheme` (Task 1)

**Behaviour:**
- the player and Preview's swiped-in neighbours draw the page's theme; unknown ids draw saved styles only (D7, house rule 2)
- thumbnails re-render once with themes (F7)

**Tests:**
- `testThumbnailRenderVersionBumped` (F7)

```swift
func testThumbnailRenderVersionBumped() { XCTAssertEqual(ActivityThumbnail.renderVersion, 10) }
```

- `testPlayerDrawsTheTheme` (D3, D7)

```swift
func testPlayerDrawsTheTheme() {
    let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: bibleDocument(verses: 1))
    XCTAssertEqual(playerState(for: themed).flowTheme?.quoteMarks, true)
    XCTAssertNil(playerState(for: withThemeId(bibleDocument(verses: 1), "future-theme")).flowTheme)
}
```

- [ ] **Step 1: Write the two tests**; update any existing renderVersion assertion to 10
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Set the player's `flowTheme` and bump `renderVersion`**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(bible-themes): player and thumbnails draw Bible themes`
