# text-themes — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** On a text page in Edit, a leader taps **Theme**, picks Blank slate or one of 24 themes drawn live with the page's text, and the page is restyled and re-laid out in place, re-sizing as they type.

**Architecture:** The activity document gains an envelope `theme: {id}` (text and Bible kinds only, id checked by form) and text objects gain `themeOverrides`; the server only validates and stores. The iPhone app owns the catalogue (d2m: `TextTheme`, decorations, the Theme tool); the container adds a pure tier engine, apply / Blank slate, cover-designs' ThemeSheet wiring, and the theme id in every page state. Resolved styles are written into the objects at every resolve, so released builds draw them.

**Tech Stack:** server — zod, vitest + supertest, fixtures; iphone — SwiftUI containers, d2m-built `MakeReadyUI`, XCTest.

**Spec:** docs/features/text-themes/SPEC.md (code map: `.builder/text-themes/audit-digest.md`; design values: `docs/features/lesson-themes/design-proof.html` — `textThemes` :942-970, `background()` :1028, `decorations()` :1039, `zoneStyle()` :1055, decoration CSS :344-385; the proof's unit is a 393 × 852 phone, `k = 440/393` converts to canvas units)

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(text-themes): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–2 | envelope `theme` (text/Bible only) and `themeOverrides` stored as sent; the walk's fixtures — **contract frozen** |
| 2 | iphone | 3 | d2m has landed `TextTheme` (24), decorations, the Theme tool, `placementLocked`, theme page state |
| 3 | iphone | 4–5 | the tier engine; the document applies a theme or Blank slate |
| 4 | iphone | 6–8 | the Themes sheet, editing a themed page, themed pages drawn everywhere |

---

### Task 1: Envelope `theme` on text and Bible, a shared `DESIGN_ID`, text object `themeOverrides`
App: server
Phase: 1
Recipe: /api
Decisions: D2, D9, D10, D11

**Build-time risk F8 — check first:** confirm `iphone/MakeReadyUI/ThemeSheet.swift`, `iphone/MakeReady/State/Models/StockPhoto.swift` exist and `server/src/services/activity-document.ts` holds the cover `content.theme` regex (`/^[a-z][a-z0-9-]{1,39}$/`, ~:313). If any is missing, STOP and report BLOCKED: "cover-designs is not merged into this branch" — never merge or check out a branch yourself.
**Build-time risk F10:** the kind guard, `null`/`{}` refusals and `themeOverrides` were never re-audited; these tests settle them before the freeze.

**Files:**
- Modify: `server/src/services/activity-document.ts` — export `DESIGN_ID` (the cover regex as one zod string schema) and use it for cover `content.theme`; envelope gains `theme` beside `background` (~:346); `parseActivityDocument` refuses `theme` on kinds other than `text`/`bible`, beside the cover-actions guard (~:403-405); `textObject` (:50-83) gains optional `themeOverrides`
- Test: `server/src/services/__tests__/activity-document.test.ts` — the unit cases below
- Test: `server/src/services/__tests__/bible-flow.test.ts` — theme survives canvas→flow
- Test: `server/test/content-activities-write.test.ts` — one route case

**Interfaces:**
- Produces: `DESIGN_ID` — exported zod string schema, `^[a-z][a-z0-9-]{1,39}$`. The frozen contract, verbatim:

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| Activity document envelope `theme` | server | iphone, member viewer (member-experience) | existing activity save (`PUT /api/content-activities/:id`, org-level `canManageOrgContent`) | `theme?: {id: string}` on kinds `text` and `bible` only; `id` matches `^[a-z][a-z0-9-]{1,39}$` (one exported `DESIGN_ID`, shared with cover `content.theme`) — the app owns the catalogue (D10); extra keys are stored; clearing removes the key | stored as sent | 400 `theme.id` malformed or missing · 400 `theme: null` · 400 `theme` on any other kind |
| Text object `themeOverrides` | server | iphone, member viewer (member-experience) | existing activity save | `themeOverrides?: ("font"\|"weight"\|"size"\|"color"\|"alignment")[]` on canvas text objects (D11) | stored as sent | 400 `unknown entry` |

**Behaviour:**
- envelope `theme` = `z.object({ id: DESIGN_ID }).passthrough().optional()` — `null`, `{}` and a malformed id fail the envelope parse (§Contract, D10)
- `theme` present on a kind other than `text` or `bible` → `{ ok: false, code: 'VALIDATION', error: 'theme: only text and Bible pages take a theme' }` (§Contract)
- `themeOverrides` = `z.array(z.enum(['font','weight','size','color','alignment'])).optional()`; unknown entry → 400 (D11)

**Tests:**
- `theme takes any well-formed id on text and bible; DESIGN_ID is the cover's rule too` (D10)

```ts
it('theme takes any well-formed id on text and bible', () => {
  for (const kind of ['text', 'bible']) {
    const r: any = parseActivityDocument({ ...EXAMPLES[kind], theme: { id: 'future-theme-2', note: 'x' } }, kind)
    expect(r.ok).toBe(true)
    expect(r.document.theme).toEqual({ id: 'future-theme-2', note: 'x' })
  }
  expect(parseActivityDocument(text(), 'text')).toMatchObject({ ok: true })
  expect(DESIGN_ID.safeParse('middle').success).toBe(true)
})
```

- `a malformed, missing or null theme is refused` (§Contract)

```ts
it('a malformed, missing or null theme is refused', () => {
  for (const theme of [{ id: 'Paper' }, { id: '9lives' }, { id: 'a' }, { id: 'x'.repeat(41) }, {}, null]) {
    expect(parseActivityDocument({ ...text(), theme }, 'text')).toMatchObject({ ok: false, code: 'VALIDATION' })
  }
})
```

- `theme on any other kind is refused` (§Contract) — the cover case uses the file's existing cover example (cover-designs, ~:529)

```ts
it('theme on any other kind is refused', () => {
  for (const kind of ['video', 'youtube', 'write', 'poll']) {
    const r = parseActivityDocument({ ...EXAMPLES[kind], theme: { id: 'paper' } }, kind)
    expect(r).toEqual({ ok: false, code: 'VALIDATION', error: 'theme: only text and Bible pages take a theme' })
  }
  expect(parseActivityDocument({ ...coverExample(), theme: { id: 'paper' } }, 'cover')).toMatchObject({ ok: false })
})
```

- `themeOverrides keeps the five keys and refuses others; weight 600 still fails` (D11, D9)

```ts
it('themeOverrides keeps the five keys and refuses others', () => {
  const ok = text(); ok.content.objects[0].themeOverrides = ['font', 'weight', 'size', 'color', 'alignment']
  const r: any = parseActivityDocument(ok, 'text')
  expect(r.ok && r.document.content.objects[0].themeOverrides).toEqual(['font', 'weight', 'size', 'color', 'alignment'])
  const bad = text(); bad.content.objects[0].themeOverrides = ['rotation']
  expect(parseActivityDocument(bad, 'text')).toMatchObject({ ok: false })
  const w600 = { ...text(), theme: { id: 'citrus' } }; w600.content.objects[0].weight = 600
  expect(parseActivityDocument(w600, 'text')).toMatchObject({ ok: false })
})
```

- `canvas to flow keeps theme` (in `bible-flow.test.ts`)

```ts
it('canvas to flow keeps theme', () => {
  const out: any = canvasBibleToFlow({ ...BIBLE_CANVAS, theme: { id: 'parchment' } })
  expect(out.theme).toEqual({ id: 'parchment' })
})
```

- `PUT stores theme and themeOverrides as sent` (in `content-activities-write.test.ts`, inside `describe('writing a draft')`)

```ts
it('PUT stores theme and themeOverrides as sent', async () => {
  const c = await post(w, w.draftVersionId, { kind: 'text', title: 'T', document: EXAMPLE_TEXT })
  const doc = JSON.parse(JSON.stringify(EXAMPLE_TEXT)); doc.theme = { id: 'paper' }
  doc.content.objects[0].themeOverrides = ['size']
  const p = await put(w, c.body.activity.id, { document: doc })
  expect(p.status).toBe(200)
  expect(p.body.activity.document.theme).toEqual({ id: 'paper' })
  expect(p.body.activity.document.content.objects[0].themeOverrides).toEqual(['size'])
  expect((await put(w, c.body.activity.id, { document: { ...doc, theme: { id: 'Bad' } } })).status).toBe(400)
})
```

- [ ] **Step 1: Check F8** (the three files above); stop BLOCKED if missing
- [ ] **Step 2: Write the listed tests**
- [ ] **Step 3: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts src/services/__tests__/bible-flow.test.ts test/content-activities-write.test.ts`, watch them fail**
- [ ] **Step 4: Implement `DESIGN_ID`, the envelope `theme`, the kind guard and `themeOverrides` in `activity-document.ts`**; `docker restart makeready-server`
- [ ] **Step 5: Run the same command, watch them pass**; `npx --no-install tsc --noEmit -p server`
- [ ] **Step 6: Commit** — `feat(text-themes): activity document takes a theme id and theme overrides`

### Task 2: Fixtures — Text Theme Samples lesson; freeze the contract
App: server
Phase: 1
Recipe: REFERENCE §Walk readiness · server/fixtures/README.md
Decisions: D5, D9, D10, D19

**Files:**
- Modify: `server/fixtures/screens/activities-editor.ts` — a "Text Theme Samples" lesson in the program the Cover Samples lessons live in, its text pages written raw (the `rawCover` pattern, :56)
- Modify: `server/fixtures/ids.ts` — `textThemeLessonId` / `textThemeLessonVersionId`
- Test: `server/fixtures/__tests__/activities-screens.db.test.ts`

**Interfaces:**
- Consumes: `parseActivityDocument` (Task 1)
- Produces: fixture ids `textThemeLessonId`, `textThemeLessonVersionId` — the walk's lesson, pages in this order:
  1. "Short line" — unthemed, one object, text `Are you walking with God, or just walking near Him?` (walk 1–2)
  2. "Rotated" — unthemed, one object `Turn this one straight.`, transform `{x: 260, y: 420, width: 300, scale: 1.2, rotation: 14}` (walk 4)
  3. "Paper" — `theme: {id: 'paper'}`, one object with the same short line, resolved: font `serif`, weight 700, size 35.8, color `#2A2620`, alignment `center`, transform `{x: 220, y: 493.7, width: 377.3, scale: 1, rotation: 0}`, `verticalAnchor: 'center'` (walk 5)
  4. "Unknown theme" — `theme: {id: 'harvest-moon'}`, one object `A theme this build has never heard of.`, sans 700 30 `#FFFFFF` center, background `{color: '#3B2A1A'}` (walk 6)
  5. "Long note" — unthemed, one object holding the proof's `TEXT.long` (`design-proof.html` :923) verbatim (walk 2's end state)
  6. "Ten short lines" — unthemed, one object of ten lines `Line one` … `Line ten` joined with `\n` (walk 7)

**Behaviour:**
- every page is written raw and validates through `parseActivityDocument(doc, 'text')` (D10)
- the stored Paper page carries the values its theme resolves to, weight already snapped 600 → 700 (D9, D5)
- dates from `ctx.now`; no new orgs, users or groups (fixtures house rule)

**Tests:**
- `the Text Theme Samples lesson carries the walk's six pages` (D9, D10)

```ts
it('the Text Theme Samples lesson carries the walk's six pages', async () => {
  const pages = await prisma.contentActivity.findMany({
    where: { lessonVersionId: ids.activitiesEditor.textThemeLessonVersionId, kind: 'text' }, orderBy: { position: 'asc' },
  })
  expect(pages).toHaveLength(6)
  for (const p of pages) expect(parseActivityDocument(p.document, 'text')).toMatchObject({ ok: true })
  expect((pages[2].document as any).theme).toEqual({ id: 'paper' })
  expect((pages[2].document as any).content.objects[0]).toMatchObject({ font: 'serif', weight: 700 })
  expect((pages[3].document as any).theme).toEqual({ id: 'harvest-moon' })
  expect((pages[4].document as any).content.objects[0].text.length).toBeGreaterThan(350)
  expect((pages[1].document as any).content.objects[0].transform.rotation).toBe(14)
})
```

- [ ] **Step 1: Write the test**
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/activities-screens.db.test.ts`, watch it fail**
- [ ] **Step 3: Add the ids and the lesson's six pages**
- [ ] **Step 4: Run it, watch it pass**; `npx --no-install tsc --noEmit -p fixtures`
- [ ] **Step 5: Commit** — `feat(text-themes): fixtures carry the Text Theme Samples lesson`; then record the freeze: `node "$BUILDER_DIR"/scripts/advance.mjs docs/features/text-themes --set "contract=frozen <YYYY-MM-DD>" --head --commit "chore(text-themes): contract frozen"`

### Task 3: d2m handover — TextTheme catalogue, decorations, the Theme tool, page state
App: iphone
Phase: 2
Recipe: d2m-channel (`check_project_change` → `request_project_change` → `wait_project_change`); main context only — implementers have no MCP
Decisions: D1, D3, D4, D5, D7, D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19, D20

Under `--agent-walk` the agent walk stands in for the owner's screen approval; d2m still captures. **Build-time risk F11:** `check_project_change` was not run at audit — run it first per subject, in the main context. **F10:** the request restates D11–D20 as written now.

**Files:**
- Create: `docs/features/text-themes/d2m-request.md` — the request reference (below), committed before the request
- Modify (by d2m only), under `iphone/MakeReadyUI/`: new `TextTheme.swift`, new `TextThemeDecorations.swift`, `ActivityCanvas.swift`, `CanvasTextObject.swift`, `Screens/Activities/ActivitiesEditorScreen.swift`, `Screens/Activities/ActivitiesPlayerScreen.swift`; plus `ViewRegistry.swift` and the pbxproj. `ThemeSheet.swift` unchanged (D18)
- Test: `iphone/MakeReadyCaptureTests/TextThemeCatalogueTests.swift`

**Interfaces:**
- Produces (asked of d2m; later tasks adjust only names to what lands — record them in the ledger):
  - `TextTheme` — struct, `id: String`, `name: String`; `static let catalogue: [TextTheme]` — the 24 non-blank themes in the proof's order; `static func named(_ id: String) -> TextTheme?` (nil for unknown ids and for `blank`) (D1, D10)
  - `TextTheme.Tier` — `short` · `medium` · `long`, `String` raw values
  - per theme: `font`, `weight` (Int ∈ {400, 500, 700}), `italic`, `ink`, `accent` (hex); per tier `size(_:)` (440 units), `alignment(_:)`, `lineHeight(_:)` (1.18 short, 1.35 else), `textCase(_:)` (`.none` · `.upper` · `.lower`); `zone: CGRect` (440 × 956 units); `panelInset` (0 or 22 × k); `background`; `decorations`
  - `TextTheme.Background` — `.solid(color)` · `.photo(stockId, washOpacity: Double?)` · `.tint(stockId, washColor)` · `.gradient(base, blobs: [(x, y, r, color)])` · `.window(color, stockId)` (D14–D16)
  - `TextThemeDecorations(theme: TextTheme, tier: TextTheme.Tier)` — view drawn under the text objects in the first 956-unit band (D8)
  - `ActivityCanvas` gains `textTheme: (id: String, tier: TextTheme.Tier)?` — a known id draws `TextThemeDecorations` under the objects plus the theme's italic and the tier's case; an unknown id nothing extra (D10, D13)
  - `ActivitiesEditorScreen.Tool.theme`; `ActivitiesEditorScreen.State` and its neighbour pages gain `themeId: String?`, `themeTier: TextTheme.Tier?`, `verticalAnchor` (replacing the hardcoded `.center`, ~:2715, ~:4115); the State gains `placementLocked: Bool` (D18–D20, F9)
  - `ActivitiesPlayerScreen` page state gains `themeId: String?`, `themeTier: TextTheme.Tier?` (D20)

**Behaviour:**
- every catalogue value is the proof's `textThemes` (:942-970) as drawn, with sizes and positions × `k = 440/393`; weights snapped 600 and 800 → 700 (D1, D9)
- zone per theme, proof units then × k: top 118, bottom inset 112, left `pad` or 28, right 28; `split` → top 387.84; `archPhoto` → top 384; deco `rule` or `tab` → top ≥ 140; `cross` → top ≥ 160; `frame` or `corners` → top ≥ 126, bottom inset 126, left ≥ 40, right 40. In 440 units: x = left × k, width = (393 − left − right) × k, top = top × k, bottom = 956 − bottom inset × k. Slate, Index card and Glass inset text a further 22 × k on every side inside their panel (D5)
- case and line height: Sunday caps and Citrus lowercase on the short tier only; Sage, Stillwater, Wine italic on every tier; never stored (D13)
- backgrounds (D14–D16): stock m1 → `ridge`, m2 → `river`, m3 → `lake`, m5 → `milkyway`. Summit `photo(ridge, 0.45)`, Night watch `photo(milkyway, 0.50)`, Stillwater `photo(lake, 0.55)`, Glass `photo(river, 0.10)`, Meadow `photo(ridge, nil)`, Window `window("#EFE7DA", lake)`; Violet hour `tint(ridge, "#34228C")`, Deep teal `tint(lake, "#0A4654")`, Wine `tint(milkyway, "#5C162C")`, Forest `tint(river, "#16402C")` — tint washes at opacity 0.80
- gradients, blob x in page widths, y in page widths (0–4), r in page widths (D15, F1):

```
aurora: base #0B1026, blobs [ {x 0.20, y 0.43, r 0.86, #2DD4BF}, {x 0.85, y 1.52, r 0.87, #7C3AED} ]
dawn:   base #FDA4AF, blobs [ {x 0.35, y 0.15, r 1.00, #FFD6A5}, {x 0.55, y 1.19, r 0.90, #FDA4AF}, {x 0.65, y 2.17, r 1.00, #C084FC} ]
```

- decorations (D8): every shape, colour, opacity and position exactly as the proof CSS (:363-385), `background()` (:1028) and `decorations()` (:1039) draw it, × k — including the Slate/Index card/Glass panels, Meadow's split panel and Window's arch clipping the stored image. Full-page ones (ruled, dots, frame, corners, side) sit in the first 956-unit band and scroll with the page
- `.theme` is first in the page bar (Theme · Background · Actions, then ✓), shown only when the host passes it — the container gates it to canvas `text` pages; tapping it reports through the bar's existing tool callback, as cover's `.design` does (D18)
- `placementLocked` turns off move, rotate, scale and drag-to-delete on the canvas; tapping empty canvas still reports `tapEmpty` (D19)
- the editor's paged placement and the neighbours honour `verticalAnchor`; the player already does (D20, F9)

**Tests:**
- `the catalogue is the proof's 24 in order, every weight the server accepts` (D1, D9)

```swift
func testCatalogueIsTheProofsTwentyFour() {
    XCTAssertEqual(TextTheme.catalogue.map(\.id), ["paper", "midnight", "sage", "citrus", "coral", "notebook", "chalkboard",
        "blush", "slate", "gallery", "sunday", "indexcard", "summit", "nightwatch", "stillwater", "glass", "meadow",
        "window", "violethour", "deepteal", "wine", "forest", "dawn", "aurora"])
    XCTAssertTrue(TextTheme.catalogue.allSatisfy { [400, 500, 700].contains($0.weight) })
    XCTAssertNil(TextTheme.named("blank")); XCTAssertNil(TextTheme.named("harvest-moon"))
}
```

- `Paper's values are the proof's × 440/393` (D1, D5)

```swift
func testPaperValues() {
    let p = TextTheme.named("paper")!
    XCTAssertEqual(p.font, "serif"); XCTAssertEqual(p.weight, 700); XCTAssertEqual(p.ink, "#2A2620")
    XCTAssertEqual(p.size(.short), 32 * 440 / 393, accuracy: 0.01)
    XCTAssertEqual(p.size(.long), 17 * 440 / 393, accuracy: 0.01)
    XCTAssertEqual(p.alignment(.short), "center"); XCTAssertEqual(p.alignment(.medium), "left")
    XCTAssertEqual(p.zone.minY, 140 * 440 / 393, accuracy: 0.01)
    XCTAssertEqual(p.lineHeight(.short), 1.18); XCTAssertEqual(p.lineHeight(.long), 1.35)
}
```

- `case applies to the short tier only` (D13)

```swift
func testCaseShortTierOnly() {
    XCTAssertEqual(TextTheme.named("sunday")!.textCase(.short), .upper)
    XCTAssertEqual(TextTheme.named("sunday")!.textCase(.medium), .none)
    XCTAssertEqual(TextTheme.named("citrus")!.textCase(.short), .lower)
    XCTAssertTrue(TextTheme.named("wine")!.italic)
}
```

- [ ] **Step 1: Write `d2m-request.md` and commit it** — `docs(text-themes): d2m request`; it carries the Interfaces and Behaviour above with D11–D20 written out
- [ ] **Step 2: `check_project_change` per subject, then one `request_project_change`** — subjects: `new:text-theme` (catalogue + decorations), activity-canvas, activities-editor (Theme tool, `placementLocked`, page state), activities-player (page state); references: `d2m-request.md`, `SPEC.md`, `docs/features/lesson-themes/design-proof.html` on the branch
- [ ] **Step 3: `wait_project_change`** — answer questions from SPEC §Decisions; retry failures; call again on `timedOut`
- [ ] **Step 4: Add the three tests against what landed; run them through the verifier's commit tier (`iphone-xctest`), watch them pass**; `npm run ios:build-check`
- [ ] **Step 5: Commit** — `test(text-themes): text theme catalogue`

### Task 4: The tier engine — characters → tier → resolved styles and placement
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D4, D5, D9, D11, D13, D17, D22

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/TextThemeEngine.swift` — pure functions, no UI state
- Test: `iphone/MakeReadyCaptureTests/TextThemeEngineTests.swift`

**Interfaces:**
- Consumes: `TextTheme`, `TextTheme.Tier`, `.zone`, `.size(_:)`, `.alignment(_:)`, `.lineHeight(_:)`, `.panelInset` (Task 3); `ActivityViewerMapper.measuringFont(key:weight:size:)`
- Produces:
  - `TextThemeEngine.characterCount(_ texts: [String]) -> Int` — D17's count
  - `TextThemeEngine.tier(forCount:) -> TextTheme.Tier` — D4's thresholds
  - `TextThemeEngine.Resolved` — `font`, `weight`, `size`, `color`, `alignment` (also as `Resolved.Style`) and `transform` (`x`, `y`, `width`, `scale`, `rotation`)
  - `TextThemeEngine.resolve(theme:texts:overrides:current:measure:)` → `tier`, `verticalAnchor`, `objects: [Resolved]`; per object `overrides` (`Set<String>`) and `current` (`Resolved.Style?`, the stored values); `measure(text, font, weight, size, lineHeight, width) -> CGFloat` in 440 units, defaulting to UIKit over `measuringFont`
  - `TextThemeEngine.snapWeight(_ w: Int) -> Int`
  - `TextThemeEngine.blankSlate` — the D22 values

**Behaviour:**
- count = Σ over objects of the text trimmed of leading/trailing whitespace and newlines, Swift `Character` count (`\r\n` is one) (D17)
- ≤ 120 → short, ≤ 350 → medium, else long; empty → short (D4, D17)
- step-down: when the stacked measured height of all objects at the tier exceeds `zone.height − 2 × panelInset`, move to the next tier; repeat until it fits or reaches long (D17)
- per object: size, alignment from the tier; font, weight, colour (ink) from the theme; any key in that object's overrides keeps `current`'s value (D11)
- placement: x = zone.midX, width = zone.width − 2 × panelInset, scale 1, rotation 0; objects stack in order with a gap of 12 × k; short and medium centre the stack in the zone (`verticalAnchor` center); long starts the stack at zone.minY + panelInset (`verticalAnchor` top); each y is its block's centre (D4, D5)
- `snapWeight`: 600 and 800 → 700; 400, 500, 700 unchanged; anything else → nearest of {400, 500, 700} (D9)
- `blankSlate`: font `sans`, weight 400, size 20.2, colour `#111111`, alignment `left`, x 220, width 392, y 478, anchor `center`, background `#FFFFFF` (D22)
- line height is returned for drawing only, never part of `Resolved`'s stored fields (D13)

**Tests:**
- `tier thresholds sit at 120/121 and 350/351` (D4)

```swift
func testTierThresholds() {
    XCTAssertEqual(TextThemeEngine.tier(forCount: 0), .short)
    XCTAssertEqual(TextThemeEngine.tier(forCount: 120), .short)
    XCTAssertEqual(TextThemeEngine.tier(forCount: 121), .medium)
    XCTAssertEqual(TextThemeEngine.tier(forCount: 350), .medium)
    XCTAssertEqual(TextThemeEngine.tier(forCount: 351), .long)
}
```

- `the count trims each object and counts CRLF once` (D17)

```swift
func testCharacterCount() {
    XCTAssertEqual(TextThemeEngine.characterCount(["  ab \n", "c\r\nd"]), 5)
}
```

- `resolved styles per tier for Paper, Midnight and Glass; two objects stack 12 × k apart` (D4, D5)

```swift
func testResolvedPerTier() {
    let k: CGFloat = 440 / 393
    let flat: (String, String, Int, CGFloat, CGFloat, CGFloat) -> CGFloat = { _, _, _, _, _, _ in 40 }
    let paper = TextThemeEngine.resolve(theme: TextTheme.named("paper")!, texts: ["Short"], overrides: [[]], current: [nil], measure: flat)
    XCTAssertEqual(paper.tier, .short); XCTAssertEqual(paper.verticalAnchor, "center")
    XCTAssertEqual(paper.objects[0].size, 32 * k, accuracy: 0.01); XCTAssertEqual(paper.objects[0].alignment, "center")
    XCTAssertEqual(paper.objects[0].weight, 700); XCTAssertEqual(paper.objects[0].transform.x, 220, accuracy: 0.01)
    let long = String(repeating: "a", count: 400)
    let midnight = TextThemeEngine.resolve(theme: TextTheme.named("midnight")!, texts: [long], overrides: [[]], current: [nil], measure: flat)
    XCTAssertEqual(midnight.tier, .long); XCTAssertEqual(midnight.verticalAnchor, "top")
    XCTAssertEqual(midnight.objects[0].transform.y, TextTheme.named("midnight")!.zone.minY + 20, accuracy: 0.01)
    let glass = TextThemeEngine.resolve(theme: TextTheme.named("glass")!, texts: ["Short"], overrides: [[]], current: [nil], measure: flat)
    XCTAssertEqual(glass.objects[0].transform.width, TextTheme.named("glass")!.zone.width - 44 * k, accuracy: 0.01)
    let two = TextThemeEngine.resolve(theme: TextTheme.named("paper")!, texts: ["One", "Two"], overrides: [[], []], current: [nil, nil], measure: flat)
    XCTAssertEqual(two.objects[1].transform.y - two.objects[0].transform.y, 40 + 12 * k, accuracy: 0.01)
}
```

- `overflow steps down one tier at a time` (D17)

```swift
func testOverflowStepsDown() {
    let paper = TextTheme.named("paper")!
    let tall: (String, String, Int, CGFloat, CGFloat, CGFloat) -> CGFloat = { _, _, _, size, _, _ in size > 30 ? 2000 : 40 }
    let r = TextThemeEngine.resolve(theme: paper, texts: ["Line one\nLine two"], overrides: [[]], current: [nil], measure: tall)
    XCTAssertEqual(r.tier, .medium)
}
```

- `a size override pins the size across tiers` (D11)

```swift
func testSizeOverridePins() {
    let cur = TextThemeEngine.Resolved.Style(font: "serif", weight: 700, size: 50, color: "#2A2620", alignment: "center")
    let r = TextThemeEngine.resolve(theme: TextTheme.named("paper")!, texts: [String(repeating: "a", count: 400)],
                                    overrides: [["size"]], current: [cur], measure: { _, _, _, _, _, _ in 40 })
    XCTAssertEqual(r.objects[0].size, 50); XCTAssertEqual(r.objects[0].alignment, "left")
}
```

- `weight snaps to the server's three` (D9)

```swift
func testSnapWeight() {
    XCTAssertEqual([400, 500, 600, 700, 800].map(TextThemeEngine.snapWeight), [400, 500, 700, 700, 700])
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them through the verifier's commit tier (`iphone-xctest`, `-only-testing:MakeReadyCaptureTests/TextThemeEngineTests`), watch them fail**
- [ ] **Step 3: Implement `TextThemeEngine` to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(text-themes): tier engine resolves styles and placement`

### Task 5: The document's theme — accessors, apply a theme, Blank slate, re-resolve
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D2, D5, D6, D9, D11, D12, D13, D14, D15, D16, D22

**Files:**
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift` — `themeId` (envelope `theme.id`, setter writes `{id}` or removes the key); `TextObject.themeOverrides` read/written through `raw`, unknown keys kept (:437-465)
- Create: `iphone/MakeReady/UI2/Containers/Programs/TextThemeDocument.swift` — pure document edits for a text page
- Test: `iphone/MakeReadyCaptureTests/TextThemeDocumentTests.swift`; `iphone/MakeReadyCaptureTests/ActivityDocumentTests.swift` (accessors)

**Interfaces:**
- Consumes: `TextThemeEngine.resolve`, `.blankSlate`, `.snapWeight` (Task 4); `TextTheme.Background` (Task 3); `StockPhoto` and `AppState.stockPhotos` (cover-designs)
- Produces:
  - `ActivityDocument.themeId: String?`; `TextObject.themeOverrides: Set<String>`
  - `TextThemeDocument.apply(_ theme: TextTheme, to: ActivityDocument, stock: [StockPhoto], measure:) -> ActivityDocument`
  - `TextThemeDocument.blankSlate(_ doc: ActivityDocument) -> ActivityDocument`
  - `TextThemeDocument.reresolve(_ doc: ActivityDocument, measure:) -> ActivityDocument` — returns `doc` untouched when `themeId` is nil or `TextTheme.named` is nil
  - `TextThemeDocument.isStockImage(_ doc: ActivityDocument, stock: [StockPhoto]) -> Bool`

**Behaviour:**
- apply: sets `theme.id`; deletes every object's `themeOverrides`; writes each object's font, weight (snapped), colour, size, alignment and transform from `resolve`; sets `content.verticalAnchor`; removes `effect` and `animation` (D5, D11)
- apply's background: solid → `{color}`; photo → the stock image (only when the page has no image or `isStockImage`), wash `#000000` at the theme's opacity (none for Meadow), color `#000000` (Meadow `#13261A`); tint → stock image + wash `{color: <hex>, opacity: 0.80}`; gradient → `{color: base, gradient: {style: 'blobs', base, blobs}}`, image and wash removed; window → `#EFE7DA` + `lake` (D14–D16)
- Blank slate: removes `theme`; background becomes `{color: "#FFFFFF"}` (image, wash, gradient removed); every object takes `blankSlate`'s values, stacked with the D5 gap when there are several; `themeOverrides` deleted (D6, D22)
- reresolve: runs `resolve` with each object's overrides and current values and writes the result; unknown or absent id → unchanged (D12, D10)
- line height, italic and case are never written into objects or marks (D13)

**Tests:**
- `apply resets styles and transforms to Paper's, centred in 440 units` (D5)

```swift
func testApplyPaper() {
    var doc = ActivityDocumentFixture.text(objectText: "Short", rotation: 14, scale: 1.4, x: 300)
    doc = TextThemeDocument.apply(TextTheme.named("paper")!, to: doc, stock: [], measure: { _, _, _, _, _, _ in 40 })
    let o = doc.textObjects[0]
    XCTAssertEqual(doc.themeId, "paper"); XCTAssertEqual(o.font, "serif"); XCTAssertEqual(o.weight, 700)
    XCTAssertEqual(o.transform.x, 220, accuracy: 0.01); XCTAssertEqual(o.transform.rotation, 0); XCTAssertEqual(o.transform.scale, 1)
    XCTAssertEqual(doc.background.color, "#F4EFE3"); XCTAssertNil(o.effect)
}
```

- `apply a photo theme keeps a leader's own image` (D14)

```swift
func testPhotoThemeKeepsOwnImage() {
    let doc = ActivityDocumentFixture.text(objectText: "Hi", imageMediaId: "leader-photo")
    let out = TextThemeDocument.apply(TextTheme.named("summit")!, to: doc, stock: StockPhotoFixture.all, measure: { _, _, _, _, _, _ in 40 })
    XCTAssertEqual(out.background.image?.mediaId, "leader-photo"); XCTAssertEqual(out.background.wash?.opacity, 0.45)
}
```

- `Aurora writes its blob gradient` (D15)

```swift
func testAuroraGradient() {
    let out = TextThemeDocument.apply(TextTheme.named("aurora")!, to: ActivityDocumentFixture.text(objectText: "Hi"), stock: [], measure: { _, _, _, _, _, _ in 40 })
    XCTAssertEqual(out.background.gradient?.base, "#0B1026"); XCTAssertEqual(out.background.gradient?.blobs.count, 2)
    XCTAssertNil(out.background.image)
}
```

- `Blank slate values` (D22)

```swift
func testBlankSlate() {
    var doc = TextThemeDocument.apply(TextTheme.named("coral")!, to: ActivityDocumentFixture.text(objectText: "Hi"), stock: [], measure: { _, _, _, _, _, _ in 40 })
    doc.textObjects[0].themeOverrides = ["size"]
    doc = TextThemeDocument.blankSlate(doc)
    let o = doc.textObjects[0]
    XCTAssertNil(doc.themeId); XCTAssertNil(doc.raw["theme"])
    XCTAssertEqual(o.font, "sans"); XCTAssertEqual(o.weight, 400); XCTAssertEqual(o.size, 20.2, accuracy: 0.01)
    XCTAssertEqual(o.color, "#111111"); XCTAssertEqual(o.alignment, "left")
    XCTAssertEqual(o.transform.x, 220); XCTAssertEqual(o.transform.width, 392); XCTAssertEqual(o.transform.y, 478)
    XCTAssertEqual(doc.background.color, "#FFFFFF"); XCTAssertNil(doc.background.gradient); XCTAssertTrue(o.themeOverrides.isEmpty)
}
```

- `reresolve leaves an unknown id untouched` (D10, D12)

```swift
func testUnknownIdUntouched() {
    var doc = ActivityDocumentFixture.text(objectText: String(repeating: "a", count: 400)); doc.themeId = "harvest-moon"
    XCTAssertEqual(TextThemeDocument.reresolve(doc, measure: { _, _, _, _, _, _ in 40 }), doc)
}
```

- `themeId and themeOverrides round-trip, unknown keys kept` (D2, D11)

```swift
func testThemeAccessorsRoundTrip() throws {
    var doc = ActivityDocumentFixture.text(objectText: "Hi"); doc.themeId = "paper"; doc.textObjects[0].themeOverrides = ["color"]
    let back = try ActivityDocument(raw: JSONSerialization.jsonObject(with: doc.encode()) as! [String: Any])
    XCTAssertEqual(back.themeId, "paper"); XCTAssertEqual(back.textObjects[0].themeOverrides, ["color"])
    doc.themeId = nil; XCTAssertNil(doc.raw["theme"])
}
```

- `a Bible page is unaffected by reresolve` (§Out of scope)

```swift
func testBiblePageUnaffected() {
    let bible = ActivityDocumentFixture.bibleCanvas()
    XCTAssertEqual(TextThemeDocument.reresolve(bible, measure: { _, _, _, _, _, _ in 40 }), bible)
}
```

- [ ] **Step 1: Write the listed tests** (with `ActivityDocumentFixture` / `StockPhotoFixture` test helpers)
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement the accessors and `TextThemeDocument` to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(text-themes): apply a theme or Blank slate to a text page`

### Task 6: The Themes sheet on a text page — gate, cards, apply, one save
App: iphone
Phase: 4
Recipe: /present-overlay
Decisions: D3, D6, D10, D14, D18, D19

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — the sheet gate (:2413-2425, `.cover` only) also takes canvas `text` pages; `themeSheet()` (:252) titled "Themes" with `TextThemeCard`s; cards rebuilt on text change; `placeStarter` reused
- Create: `iphone/MakeReady/UI2/Containers/Programs/TextThemeCard.swift` — the page as that theme draws it, scaled to the grid
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift` — `.theme` in the page bar only for a canvas `text` page (tool visibility :39-41)
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`, `ActivitiesEditorMapperTests.swift`

**Interfaces:**
- Consumes: `ThemeSheet`, `themeSheetPresentation`, `openThemeSheet`, `closeThemeSheet`, `placeStarter` (cover-designs); `TextTheme.catalogue` (Task 3); `TextThemeDocument.apply`, `.blankSlate` (Task 5)
- Produces: `Model.selectTextTheme(_ id: String) async`, `Model.selectBlankSlate() async`, `Model.textThemeSelectedId: String?`, `ActivitiesEditorContainer.textThemeSheetItems()`; `TextThemeCard(state:)`

**Behaviour:**
- Theme shows first in the page bar only when `kind == "text"` and content is canvas; never on flow or other kinds (D18)
- the sheet: header "Themes", Blank slate card first, then the 24 in catalogue order, each a live render of this page's text with that theme; card states built on open and rebuilt when the text changes (D3, D18)
- page text empty → every card draws the proof's `TEXT.medium` (`design-proof.html` :922) verbatim, never stored (D18)
- ringed card = the page's `themeId` when `TextTheme.named` knows it; unthemed or unknown → none; Blank slate is never ringed (D18, D10)
- a tap applies to the working copy at once; Done, a tap on the dim or the grabber closes and saves once with one PUT; no undo — re-pick to change (D3, D18, D19)
- a photo theme's starter that hasn't loaded lands when stock photos load; a failed load shows cover-designs' Retry (D14)

**Tests:**
- `Theme shows on a canvas text page only` (D18)

```swift
func testThemeToolOnTextCanvasOnly() {
    XCTAssertEqual(ActivitiesEditorMapper.pageBarTools(kind: "text", isFlow: false).first, .theme)
    XCTAssertFalse(ActivitiesEditorMapper.pageBarTools(kind: "text", isFlow: true).contains(.theme))
    XCTAssertFalse(ActivitiesEditorMapper.pageBarTools(kind: "bible", isFlow: false).contains(.theme))
}
```

- `two taps then Done save once with the last theme` (D18)

```swift
func testTwoTapsOneSave() async {
    let (model, api) = ActivitiesEditorContainerFixture.textPage(text: "Short")
    await model.openThemeSheetForTest()
    await model.selectTextTheme("paper"); await model.selectTextTheme("midnight")
    await model.closeThemeSheet()
    XCTAssertEqual(api.putCount, 1); XCTAssertEqual(api.lastPutDocument?.themeId, "midnight")
}
```

- `the sheet is Blank slate then the 24; an unknown id rings no card, a known one rings itself` (D3, D10, D18)

```swift
func testRinging() {
    XCTAssertNil(ActivitiesEditorContainerFixture.textPage(text: "x", themeId: "harvest-moon").0.textThemeSelectedId)
    XCTAssertEqual(ActivitiesEditorContainerFixture.textPage(text: "x", themeId: "paper").0.textThemeSelectedId, "paper")
    let ids = ActivitiesEditorContainer.textThemeSheetItems().map(\.id)
    XCTAssertEqual(ids.first, "blank"); XCTAssertEqual(ids.count, 25); XCTAssertEqual(ids[1], "paper")
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement the gate, cards, `selectTextTheme`, `selectBlankSlate` and the mapper's tool list**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`; `/transition-review` over the diff
- [ ] **Step 5: Commit** — `feat(text-themes): the Themes sheet on a text page`

### Task 7: Editing a themed page — overrides, re-resolve on text change, narrowed placement, Cancel
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D7, D9, D10, D11, D12, D17, D19

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift` — `apply(ObjectEdit)` (:215-232), `appendObject` (:237-257), state's `placementLocked`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — `edit(_:)` (:1148), `tapEmpty` (:1115), `cancel` (:1155)
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorMapperTests.swift`, `ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `TextThemeDocument.reresolve`, `ActivityDocument.themeId`, `TextObject.themeOverrides` (Task 5); `ActivitiesEditorScreen.State.placementLocked` (Task 3)
- Produces: `ActivitiesEditorMapper.overrideKeys(for: ActivitiesEditorScreen.ObjectEdit) -> Set<String>`

**Behaviour:**
- on a themed page, each of `font`, `weight`, `size`, `color`, `alignment` an edit carries adds its own key to that object's `themeOverrides` (D7, D11)
- re-resolve runs on an edit carrying `text`, and after a tapEmpty add — never on open, never on a save with no text change (D12)
- the resolved values live in the object fields, so every save carries them with weight snapped; an unrelated save sends the document as stored (D9, D12)
- `placementLocked` = the page has a `themeId` (known or unknown); a transform edit on a themed page is ignored (D19)
- tapEmpty on a themed page appends an object and re-resolves, so it lands stacked in the zone, not at the tap point; on an unknown id it appends at today's default, overrides are still recorded and nothing re-resolves (D19, D10)
- an object emptied of text and closed with Done is removed (the existing empty-object path) (D19)
- Cancel restores the whole document from the edit's start, including `theme` and every object (D19)

**Tests:**
- `a size edit pins the size and survives the next text change and save` (D11, D9)

```swift
func testSizeOverrideSurvives() async {
    let (model, api) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
    model.edit(.init(index: 0, size: 50))
    model.edit(.init(index: 0, text: String(repeating: "a", count: 400)))
    await model.commitEdit()
    let o = api.lastPutDocument!.textObjects[0]
    XCTAssertEqual(o.size, 50); XCTAssertEqual(o.themeOverrides, ["size"]); XCTAssertEqual(o.alignment, "left")
    XCTAssertTrue([400, 500, 700].contains(o.weight))
}
```

- `opening a themed page placed by an old build moves nothing` (D12)

```swift
func testNoReresolveOnOpen() {
    let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper", x: 300, rotation: 10)
    XCTAssertEqual(model.document.textObjects[0].transform.x, 300); XCTAssertEqual(model.document.textObjects[0].transform.rotation, 10)
}
```

- `crossing 350 characters re-resolves to the long tier` (D4, D12)

```swift
func testTypingCrossesTier() {
    let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
    model.edit(.init(index: 0, text: String(repeating: "a", count: 351)))
    XCTAssertEqual(model.document.raw[path: "content.verticalAnchor"] as? String, "top")
}
```

- `a themed page locks placement and ignores a transform edit` (D19)

```swift
func testPlacementLocked() {
    let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
    XCTAssertTrue(model.screenState.placementLocked)
    let x = model.document.textObjects[0].transform.x
    model.edit(.init(index: 0, transform: .init(x: 10, y: 10, scale: 2, rotation: 30)))
    XCTAssertEqual(model.document.textObjects[0].transform.x, x)
}
```

- `tapEmpty on a themed page stacks the new object in the zone` (D19)

```swift
func testTapEmptyStacks() {
    let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
    model.tapEmpty(at: CGPoint(x: 30, y: 900))
    XCTAssertEqual(model.document.textObjects.count, 2); XCTAssertEqual(model.document.textObjects[1].transform.x, 220, accuracy: 0.01)
}
```

- `Cancel restores theme and objects from the edit's start` (D19)

```swift
func testCancelRestores() async {
    let (model, _) = ActivitiesEditorContainerFixture.textPage(text: "Short", themeId: "paper")
    let before = model.document
    model.edit(.init(index: 0, text: "Changed")); model.edit(.init(index: 0, color: "#FF0000"))
    await model.cancel()
    XCTAssertEqual(model.document, before)
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement overrides, re-resolve on text change, the lock, tapEmpty and Cancel to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(text-themes): editing a themed page keeps the theme's placement`

### Task 8: Themed pages draw everywhere — editor, Preview neighbours, player, rail thumbnail
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D8, D10, D13, D20

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift` — page state (:20-70) and neighbour pages carry `themeId`, `themeTier`, `verticalAnchor`; themed text objects get the tier's line height
- Modify: `iphone/MakeReady/UI2/Containers/Programs/TextThemeEngine.swift` — adds `drawTier`
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift` — the player page state carries `themeId`, `themeTier`; `appendObject` (:452-474) passes the theme's line height on a themed text page (ignored today)
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift` — canvas page (:330-372) drawn with `textTheme`; `renderVersion` +1 (10 from 9); theme id in the cache key (:70-90)
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorMapperTests.swift`, `ActivityViewerMapperTests.swift`, `ActivityThumbnailTests.swift`

**Interfaces:**
- Consumes: `ActivitiesEditorScreen.State.themeId/themeTier/verticalAnchor`, player `themeId/themeTier`, `ActivityCanvas.textTheme` (Task 3); `TextThemeEngine.characterCount`, `.tier(forCount:)` (Task 4); `ActivityDocument.themeId` (Task 5)
- Produces: `TextThemeEngine.drawTier(_ doc: ActivityDocument) -> TextTheme.Tier?` — nil for unthemed or unknown ids

**Behaviour:**
- editor canvas, Preview and neighbours, player and rail thumbnail pass `themeId` + the drawn tier (stored `verticalAnchor` `top` → long, else the count) — never moving or rewriting the page (D12, D20)
- line height on a themed text page = the theme's for the tier; unthemed pages unchanged (D13)
- the editor uses the page's `verticalAnchor`, no longer `.center` (D20, F9)
- an unknown id passes through: stored styles and background drawn, no decorations (D10)
- flow `text` pages store `theme` but draw nothing from it (D20)

**Tests:**
- `the editor page state carries theme id, tier and the stored anchor; an unknown id has no tier` (D20, D10)

```swift
func testEditorPageStateCarriesTheme() {
    let doc = ActivityDocumentFixture.text(objectText: String(repeating: "a", count: 400), themeId: "paper", verticalAnchor: "top")
    let s = ActivitiesEditorMapper.pageState(doc)
    XCTAssertEqual(s.themeId, "paper"); XCTAssertEqual(s.themeTier, .long); XCTAssertEqual(s.verticalAnchor, .top)
    XCTAssertNil(TextThemeEngine.drawTier(ActivityDocumentFixture.text(objectText: "x", themeId: "harvest-moon")))
}
```

- `the player passes the tier's line height on a themed page only` (D13)

```swift
func testPlayerLineHeight() {
    let themed = ActivityViewerMapper.page(ActivityDocumentFixture.text(objectText: "Short", themeId: "paper"))
    XCTAssertEqual(themed.objects[0].lineHeight, 1.18); XCTAssertEqual(themed.themeId, "paper")
    let plain = ActivityViewerMapper.page(ActivityDocumentFixture.text(objectText: "Short"))
    XCTAssertNil(plain.themeId)
}
```

- `the thumbnail key changes with the theme and the render version moved` (D20)

```swift
func testThumbnailKey() {
    let a = ActivityThumbnail.cacheKey(ActivityDocumentFixture.text(objectText: "x", themeId: "paper"))
    let b = ActivityThumbnail.cacheKey(ActivityDocumentFixture.text(objectText: "x", themeId: "midnight"))
    XCTAssertNotEqual(a, b); XCTAssertGreaterThanOrEqual(ActivityThumbnail.renderVersion, 10)
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement the page state, line height, thumbnail drawing and key to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`; `npm run ios:build-check`
- [ ] **Step 5: Commit** — `feat(text-themes): themed pages draw in editor, player and thumbnails`
