# theme-artwork — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** the ring, cross, quote mark, Horizon's circle and Halo's rings that a cover design, text theme or Bible theme paints become selectable line art, Bible pages take line art, and a theme switch takes an untouched shape away and brings the new theme's.

**Architecture:** five drawings join the server's line-art library and the document accepts `lineArt` on Bible flow pages plus an optional `fromTheme` mark. On the iPhone each of eleven designs and themes names a default drawing from a shared bundled copy of the library; one resolver answers "what does this page draw" for covers, text pages and Bible pages; the painters stop painting the three shapes while the themes keep them in their decoration lists (the lists set the text zone). The switch, the same-theme restore and the reading rule are pure functions over `content.lineArt`, called from the four theme-apply paths.

**Tech Stack:** server — Express, zod, vitest; iphone — Swift/SwiftUI, XCTest, d2m for every file under `iphone/MakeReadyUI/`.

**Spec:** `docs/features/theme-artwork/SPEC.md` · code map: `.builder/theme-artwork/audit-digest.md` (read it before opening code)

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(theme-artwork): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–2 | the library holds 146 drawings; `content.lineArt` validates on Bible flow pages and takes `fromTheme` (contract frozen) |
| 2 | iphone | 3–4 | the mark, the switch rule, the same-theme restore and the reading rule exist as pure, tested code |
| 3 | iphone | 5–6 | d2m has built the glyph, the shared drawings, the eleven defaults, the Bible page's line art on the editor and player, and the label — renders approved |
| 4 | iphone | 7–9 | every page draws its theme's shape; switching follows the rule; a Bible page's line art is added, selected, moved, coloured, swapped and deleted |

---

### Task 1: The five library drawings
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D6, D7

**Files:**
- Create: `docs/features/lesson-themes/line-art-src/quote-glyph.swift` — one-off script: prints the outline of U+201C in `iphone/MakeReadyUI/Resources/Fonts/PlayfairDisplay/PlayfairDisplay-Bold.ttf` as `M`/`L`/`Q`/`C`/`Z` paths, one per contour, y down
- Create: `docs/features/lesson-themes/line-art-src/gen4.mjs` — the five drawings' source, in `gen3.mjs`'s form; writes `batch4.json` beside itself
- Modify: `server/data/line-art.json` — the five appended after `lantern`; the `stroke.fill` note
- Modify: `docs/features/lesson-themes/design-proof.html:488,518,675` — the two counts and the embedded `const LIB`
- Modify: `server/src/services/line-art.ts:94` — the comment's count
- Test: `server/src/services/__tests__/line-art-file.test.ts`, `server/test/line-art-sync.test.ts:54`, `server/fixtures/__tests__/base.db.test.ts:65`

**Interfaces:**
- Produces: the library keys `ring`, `rings`, `horizon`, `quote`, `plaincross` — four of them exactly as below (what `normalise` gives; `plaincross` is written by hand), `quote` from the glyph outline through `normalise`:

```json
{"id":"ring","name":"Ring","kind":"object","w":212,"h":212,"tags":["circle","eternity","wholeness","unity","covenant","simple"],"strokes":[{"d":"M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z"}]}
{"id":"rings","name":"Rings","kind":"object","w":212,"h":212,"tags":["circle","halo","holiness","glory","covenant","simple"],"strokes":[{"d":"M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z"},{"d":"M191.5,106 A85.5,85.5 0 1 0 20.5,106 A85.5,85.5 0 1 0 191.5,106 Z","opacity":0.5}]}
{"id":"horizon","name":"Horizon","kind":"object","w":212,"h":144.2,"tags":["sunrise","hope","new beginnings","light","morning","simple"],"strokes":[{"d":"M172.1,72.1 A66.1,66.1 0 1 0 39.9,72.1 A66.1,66.1 0 1 0 172.1,72.1 Z"},{"d":"M6,88.5 L206,88.5"}]}
{"id":"plaincross","name":"Plain cross","kind":"object","w":212,"h":212,"tags":["the cross","salvation","grace","easter","faith","simple"],"strokes":[{"d":"M106,6 L106,206"},{"d":"M41,69 L171,69"}]}
```

**Behaviour:**
- the five are `object` drawings appended after `lantern` in the order ring, rings, horizon, quote, plaincross; the first 141 entries stay byte-identical (D6)
- every stroke has no `opacity` except `rings`' inner circle at 0.5 (diameters 330 : 282) (D6, D7)
- `horizon` is authored in proof units: circle centre (174, 115) radius 115, line from (0, 143.6) to (348, 143.6) — today's 350-long, 2-unit bar has its top edge at 62 % of the 230 circle; its ends are inset 1 for the round caps (D6, D7)
- `plaincross` sits on a square 212 box so its default on Forest is 47.5 wu wide — the document refuses a drawing narrower than 40 (line-art-editing D28). Its arms are 130 : 200 (28 : 42 less the round ends) and its crossbar's centreline is at 31.5 % of the vertical, where today's 2-unit bar with its top edge at 30 % of a 42 box has its centre (D6, D7, F22)
- `quote` is the outline of U+201C in Playfair Display Bold — the face the themes draw it in today — one stroke per mark, each `fill: true`, named "Quote mark", tags `quote`, `scripture`, `word`, `testimony`, `verse`, `simple` (D6, D7)
- `stroke.fill` reads "none, except strokes marked fill: true (small dots and the quote mark's shapes), which fill in the stroke colour" (D6)
- `design-proof.html`'s `const LIB` holds the file's 146 drawings and both counts read 146 (D6)

**Pattern:**
- `docs/features/lesson-themes/line-art-src/gen3.mjs:1-6` and its last three lines — imports, `add`, `normalise`, the batch write
- `docs/features/lesson-themes/line-art-src/sheet.mjs` — `node sheet.mjs batch4.json <out.html>` draws the contact sheet

**Tests:**
- `the real library file parses: 146 drawings inside the document limits` — the existing test, its count moved from 141 (D6)

```ts
it('the real library file parses: 146 drawings inside the document limits', () => {
  const art = readLibraryFile()
  expect(art).toHaveLength(146)
  expect(Math.max(...art.map((a) => a.strokes.length))).toBeLessThanOrEqual(64)
  expect(art[0]).toMatchObject({ key: 'mountain', name: 'Mountain', kind: 'object', w: 212, h: 116.3 })
  expect(art[140].key).toBe('lantern')
})
```

- `the five theme shapes close the library as D6 draws them` — keys, order, exact paths, opacity, the square cross (D6, D7)

```ts
it('the five theme shapes close the library as D6 draws them', () => {
  const art = readLibraryFile()
  const by = Object.fromEntries(art.map((a) => [a.key, a]))
  expect(art.slice(-5).map((a) => a.key)).toEqual(['ring', 'rings', 'horizon', 'quote', 'plaincross'])
  expect(by.ring).toMatchObject({ name: 'Ring', kind: 'object', w: 212, h: 212 })
  expect(by.ring.strokes).toEqual([{ d: 'M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z' }])
  expect(by.rings.strokes.map((s) => s.opacity)).toEqual([undefined, 0.5])
  expect(by.rings.strokes[1].d).toBe('M191.5,106 A85.5,85.5 0 1 0 20.5,106 A85.5,85.5 0 1 0 191.5,106 Z')
  expect(by.horizon).toMatchObject({ name: 'Horizon', w: 212, h: 144.2 })
  expect(by.horizon.strokes[1]).toEqual({ d: 'M6,88.5 L206,88.5' })
  expect(by.plaincross).toMatchObject({ name: 'Plain cross', w: 212, h: 212 })
  expect(by.plaincross.strokes).toEqual([{ d: 'M106,6 L106,206' }, { d: 'M41,69 L171,69' }])
  expect(by.quote.name).toBe('Quote mark')
  expect(by.quote.strokes).toHaveLength(2)
  expect(by.quote.strokes.every((s) => s.fill === true && s.opacity === undefined)).toBe(true)
  expect(by.cross.strokes).toHaveLength(3)
  for (const key of ['ring', 'rings', 'horizon', 'quote', 'plaincross']) expect(by[key].tags.length).toBeGreaterThanOrEqual(4)
})
```

- `the design proof carries the same 146` — its counts and its copy follow the file (D6)

```ts
it('the design proof carries the same 146', () => {
  const html = readFileSync(resolve(__dirname, '../../../../docs/features/lesson-themes/design-proof.html'), 'utf8')
  expect(html).toContain('Line art (146)')
  expect(html).toContain('All (146)')
  for (const key of ['ring', 'rings', 'horizon', 'quote', 'plaincross']) expect(html).toContain(`"id":"${key}"`)
})
```

- the sync and the fixtures count 146 — `expect(await prisma.lineArt.count()).toBe(146)` in `line-art-sync.test.ts:54` and `expect(await db.prisma.lineArt.count()).toBe(146)` in `base.db.test.ts:65` (D6)

- [ ] **Step 1: Write the listed tests** — replace the 141 test, add the two new ones, move the two database counts
- [ ] **Step 2: Run `cd server && env DATABASE_URL=postgresql://unused DIRECT_URL=postgresql://unused npx vitest run src/services/__tests__/line-art-file.test.ts`, watch them fail** — FAIL, length 141 (the preset URL keeps `test/setup.ts` from opening `server/.env`)
- [ ] **Step 3: Write `quote-glyph.swift` and run it with `swift`** — CoreText: the glyph of U+201C from the font file, `CTFontCreatePathForGlyph`, each contour as a path, y flipped to point down
- [ ] **Step 4: Write `gen4.mjs` to the Behaviour and run `node gen4.mjs`** — `plaincross` is written as the literal above instead of through `normalise`
- [ ] **Step 5: Draw the contact sheet (`node sheet.mjs batch4.json <scratch>/sheet4.html`), render it and look at the five**
- [ ] **Step 6: Append `batch4.json`'s five entries to the end of `art[]` in `server/data/line-art.json`, reword `stroke.fill`, update the design proof's `LIB` and counts and the comment in `line-art.ts`**
- [ ] **Step 7: Run the file test again, watch it pass** — PASS; the two database tests run in the verifier's commit tier
- [ ] **Step 8: Commit** — `feat(theme-artwork): five theme shapes join the line-art library`

### Task 2: `content.lineArt` on Bible flow pages, `fromTheme`, and the contract freeze
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D8, D11, D17

**Files:**
- Modify: `server/src/services/activity-document.ts:102-117` — `fromTheme` on the entry schema; `:260-266` — `lineArt` inside `bibleFlowContent`'s object
- Test: `server/src/services/__tests__/activity-document.test.ts` — in `describe('bible flow')` (it has the `flow` and `textBlock` helpers) and `describe('content.lineArt')`
- Modify: `docs/features/theme-artwork/MANIFEST.md`, `docs/features/theme-artwork/SPEC.md` — the freeze and the two schema rows' status (step 6)

**Interfaces:**
- Produces: the frozen document contract, verbatim from SPEC §Contract:

```ts
// content.lineArt[] on cover, text (canvas) and bible (flow) documents — at most 12 entries
type LineArtEntry = {
  id: string                 // non-empty, unique in the array; a default written into the array always gets a new one
  artKey: string
  name: string               // 1–80
  kind: 'object' | 'edge'
  w: number; h: number       // > 0
  strokes: { d: string; tone?: 1 | 2 | 3; opacity?: number; dash?: number[]; fill?: true }[]   // 1–64
  color: string              // #RRGGBB
  tones?: string[]           // at most 2, #RRGGBB
  transform: { x: number; y: number; width: number /* 40–880 */; rotation: number }
  fromTheme?: string         // 1–40: the design or theme id this entry is the untouched default of
}
// On a Bible flow page x, y is the box centre in the flow content's own space: 440 wide, origin at its top-left.
```

**Behaviour:**
- `fromTheme` is an optional string of 1–40 characters on every entry, never checked against a catalogue (SC2, D17)
- a Bible flow document's `content.lineArt` is validated with the same array schema text and cover use; the key goes inside `bibleFlowContent`'s `z.object`, which is refined and cannot `.extend` (SC1, D8)
- a Bible document stored as a canvas keeps whatever `lineArt` it sends, unvalidated; the existing test that says so stays as it is (D17)
- the check accepts or rejects only; the document is stored as sent, unknown keys included (D17)
- a refused entry answers code `VALIDATION` with a `content.lineArt…` path (D17)

**Pattern:**
- `server/src/services/activity-document.ts:304` — how the text kind takes `lineArt`; `:297-301` — how a flow page's issues keep their path

**Tests:**
- `a flow page takes a valid lineArt and stores it as sent` — entries, an unknown key, a mark, a drawing far down the page, and `[]` (SC1, D8)

```ts
it('a flow page takes a valid lineArt and stores it as sent', () => {
  const art = [lineArtEntry({ fromTheme: 'tintteal', future: 1 }), lineArtEntry({ id: 'a2', transform: { x: 428.8, y: 2400, width: 353.66, rotation: 0 } })]
  const r: any = parseActivityDocument(flow([textBlock('t1')], [], { lineArt: art }), 'bible')
  expect(r.ok && r.document.content.lineArt).toEqual(art)
  expect(parseActivityDocument(flow([textBlock('t1')], [], { lineArt: [] }), 'bible').ok).toBe(true)
})
```

- `a flow page refuses a bad lineArt` — the cap, a repeated id, a bad stroke, a bad mark (SC1, SC2, D17)

```ts
it('a flow page refuses a bad lineArt', () => {
  const bad: unknown[][] = [
    Array.from({ length: 13 }, (_, i) => lineArtEntry({ id: `a${i}` })), [lineArtEntry(), lineArtEntry()],
    [lineArtEntry({ strokes: [{ d: 'M0,0', tone: 4 }] })], [lineArtEntry({ transform: { x: 0, y: 0, width: 39, rotation: 0 } })],
    [lineArtEntry({ fromTheme: 'x'.repeat(41) })], [lineArtEntry({ fromTheme: '' })], [lineArtEntry({ fromTheme: 7 })],
  ]
  for (const art of bad) {
    const r: any = parseActivityDocument(flow([textBlock('t1')], [], { lineArt: art }), 'bible')
    expect(r.ok).toBe(false); expect(r.code).toBe('VALIDATION'); expect(r.error).toMatch(/^content\.lineArt/)
  }
})
```

- `fromTheme round-trips on text and cover and its length is checked` (SC2, D17)

```ts
it('fromTheme round-trips on text and cover and its length is checked', () => {
  for (const kind of ['text', 'cover']) {
    const art = [entry({ fromTheme: 'deepteal' })]
    const r: any = parseActivityDocument(withArt(kind, art), kind)
    expect(r.ok && r.document.content.lineArt).toEqual(art)
    expect(parseActivityDocument(withArt(kind, [entry({ fromTheme: 'x'.repeat(40) })]), kind).ok).toBe(true)
    expect(parseActivityDocument(withArt(kind, [entry({ fromTheme: 'x'.repeat(41) })]), kind)).toMatchObject({ ok: false, code: 'VALIDATION' })
  }
})
```

- [ ] **Step 1: Write the listed tests** — `lineArtEntry` is a helper in `describe('bible flow')` with the same body as `describe('content.lineArt')`'s `entry`
- [ ] **Step 2: Run `cd server && env DATABASE_URL=postgresql://unused DIRECT_URL=postgresql://unused npx vitest run src/services/__tests__/activity-document.test.ts`, watch them fail** — FAIL: the bad flow pages parse, the 41-character mark parses
- [ ] **Step 3: Add `fromTheme` to `lineArtEntry` and `lineArt` to `bibleFlowContent` in `activity-document.ts`**
- [ ] **Step 4: Run again, watch them pass; `npx --no-install tsc --noEmit` in `server/`** — PASS
- [ ] **Step 5: Commit** — `feat(theme-artwork): line art validates on Bible flow pages and takes fromTheme`; then `docker restart makeready-server`
- [ ] **Step 6: Record the freeze once the phase tier is green** — set SC1 and SC2's Status in `SPEC.md` to `landed — validation only (<the commit's sha>)`, then `node <builder>/scripts/advance.mjs docs/features/theme-artwork --set "contract=frozen <YYYY-MM-DD of this commit>" --head --add docs/features/theme-artwork/SPEC.md --commit "chore({feature}): {feature} — contract frozen at phase 1"`

### Task 3: The mark — `fromTheme` on a placement, written with a default, cleared by an edit
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D5, D11

**Files:**
- Modify: `iphone/MakeReady/State/Models/LineArt.swift:44-106` — the `fromTheme` field, its read and its write
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LineArtDocument.swift:76-86` — the parameterised `materialized`; `:108-113` — `editing` clears the mark
- Test: `iphone/MakeReadyCaptureTests/LineArtThemeMarkTests.swift` (new, registered in `project.pbxproj` as `LineArtDocumentTests.swift` is)

**Interfaces:**
- Consumes: the frozen `LineArtEntry` contract (Task 2) — `fromTheme` is its optional string
- Produces: `LineArtPlacement.fromTheme` — an optional string, the last initialiser parameter, defaulting to nil; `init?(json:)` reads it (anything but a string reads as nil); `written(over:)` sets the key and removes it when nil. `LineArtDocument.materialized(_:default:themeId:)` — takes a document, the theme's default placement or nil, and the theme's id or nil; returns the document with `[default]` written under a new id and `fromTheme` set to the id, when `content.lineArt` is absent and there is a default; otherwise the document unchanged. `LineArtDocument.swapping`, `transforming` and `recoloring` clear `fromTheme` on the entry they edit.

**Behaviour:**
- the mark is written explicitly; nil removes the `fromTheme` key from the stored entry and leaves every other unknown key (D11)
- a swap, a move, a resize, a rotation or a recolour — also one that ends on the value the entry already had — clears the mark on that entry and on no other (D11)
- placing a drawing beside a marked default, or removing another entry, leaves the mark (D11)
- a default written into the array gets a new id — never `design` — unique in the array, and its mark is the theme id passed in (D11)
- a page whose `lineArt` is `[]` or already has entries is not materialised (D5)
- a Bible flow document keeps an unmarked `content.lineArt` entry, unknown keys included, through a theme apply to a theme with no default, a re-tier, and an encode and decode (F3)

**Pattern:**
- `iphone/MakeReadyCaptureTests/LineArtDocumentTests.swift:1-30` — the fixtures and the style
- `iphone/MakeReadyCaptureTests/BibleThemingTests.swift:9` — `bibleDoc(verses:citationFirst:)`, how a flow Bible page is built for a test

**Tests:**
- `testTheMarkRoundTripsAndNilRemovesTheKey` (D11)

```swift
func testTheMarkRoundTripsAndNilRemovesTheKey() {
    var entry = ring; entry.fromTheme = "deepteal"
    XCTAssertEqual(entry.json[path: ["fromTheme"]], .string("deepteal"))
    XCTAssertEqual(LineArtPlacement(json: entry.json)?.fromTheme, "deepteal")
    var base = entry.json; base[path: ["future"]] = .number(1)
    entry.fromTheme = nil
    let written = entry.written(over: base)
    XCTAssertNil(written[path: ["fromTheme"]]); XCTAssertEqual(written[path: ["future"]], .number(1))
    XCTAssertNil(LineArtPlacement(json: written)?.fromTheme)
    var odd = base; odd[path: ["fromTheme"]] = .number(7)
    XCTAssertNil(LineArtPlacement(json: odd)?.fromTheme)
}
```

- `testADefaultIsWrittenMarkedUnderANewIdAndAnEditClearsTheMark` (D5, D11)

```swift
func testADefaultIsWrittenMarkedUnderANewIdAndAnEditClearsTheMark() throws {
    let page = ActivityDocumentFixture.text(objectText: "Hi", themeId: "deepteal")
    let written = LineArtDocument.materialized(page, default: ring, themeId: "deepteal")
    let entry = try XCTUnwrap(written.lineArt?.first)
    XCTAssertEqual(written.lineArt?.count, 1); XCTAssertEqual(entry.fromTheme, "deepteal"); XCTAssertNotEqual(entry.id, "design")
    XCTAssertEqual([entry.artKey, entry.color], ["ring", "#FFCF8B"]); XCTAssertEqual(entry.width, 353.66)
    XCTAssertEqual(LineArtDocument.materialized(written, default: ring, themeId: "deepteal"), written)
    XCTAssertEqual(LineArtDocument.materialized(page, default: nil, themeId: "deepteal"), page)
    var empty = page; empty.lineArt = []
    XCTAssertEqual(LineArtDocument.materialized(empty, default: ring, themeId: "deepteal"), empty)
    let placed = try XCTUnwrap(LineArtDocument.placing(dove, in: written, center: .zero, color: "#FFFFFF"))
    XCTAssertEqual(placed.document.lineArt?.map(\.fromTheme), ["deepteal", nil])
    for edited in [LineArtDocument.transforming(id: entry.id, x: entry.x, y: nil, width: nil, rotation: nil, in: placed.document),
                   LineArtDocument.recoloring(id: entry.id, hex: "#FFCF8B", in: placed.document),
                   LineArtDocument.swapping(id: entry.id, with: dove, in: placed.document)] {
        XCTAssertEqual(edited.lineArt?.map(\.fromTheme), [nil, nil])
        guard case .array(let stored)? = edited.raw[path: ["content", "lineArt"]] else { return XCTFail("no array") }
        XCTAssertNil(stored[0][path: ["fromTheme"]])
    }
    let other = LineArtDocument.transforming(id: placed.id, x: 5, y: nil, width: nil, rotation: nil, in: placed.document)
    XCTAssertEqual(other.lineArt?.first?.fromTheme, "deepteal")
    XCTAssertEqual(LineArtDocument.removing(id: placed.id, from: placed.document).lineArt?.map(\.fromTheme), ["deepteal"])
}
```

- `testABiblePageKeepsItsLineArtThroughEditsThatDoNotTouchIt` (F3)

```swift
func testABiblePageKeepsItsLineArtThroughEditsThatDoNotTouchIt() throws {
    var entry = dovePlaced.json; entry[path: ["future"]] = .object(["glow": .number(1)])
    var raw = bibleDoc(verses: 3, citationFirst: true).raw
    raw[path: ["content", "lineArt"]] = .array([entry])
    var doc = BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: "psalter")), to: ActivityDocument(raw: raw))
    doc = BibleTheming.retier(doc)
    let decoded = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(doc))
    XCTAssertEqual(decoded.raw[path: ["content", "lineArt"]], .array([entry]))
}
```

The fixtures the three tests share: `ring` — `LineArtPlacement(id: "design", artKey: "ring", name: "Ring", kind: "object", w: 212, h: 212, strokes: [LineArtStroke(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z", tone: nil, opacity: 0.6, dash: nil, fill: nil)], color: "#FFCF8B", tones: nil, x: 428.8, y: 235.11, width: 353.66, rotation: 0)`; `dove` — the `LineArtDrawing` of `LineArtDocumentTests`; `dovePlaced` — a placement of it with id `a2`; `bibleDoc` — built as `BibleThemingTests` builds its page.

- [ ] **Step 1: Write the listed tests** (where a real signature differs — `BibleTheming.retier`, the Bible fixture — use it; the assertions stay)
- [ ] **Step 2: Run via the verifier's `iphone-xctest` suite, watch them fail** — FAIL to compile: `fromTheme`, `materialized(_:default:themeId:)`
- [ ] **Step 3: Implement `fromTheme` in `LineArt.swift` and the two changes in `LineArtDocument.swift` to the Behaviour** — the existing `materialized(_:)` stays, calling the new one with the cover's default and `content.theme`
- [ ] **Step 4: Run again, watch them pass; `swiftlint` from `iphone/`** — PASS
- [ ] **Step 5: Commit** — `feat(theme-artwork): a placement carries fromTheme and an edit clears it`

### Task 4: The switch rule, the same-theme restore and the reading rule
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D11, D12, D20

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LineArtDocument.swift` — four pure functions
- Test: `iphone/MakeReadyCaptureTests/LineArtThemeSwitchTests.swift` (new, registered in `project.pbxproj`)

**Interfaces:**
- Consumes: `LineArtPlacement.fromTheme` (Task 3)
- Produces: `LineArtDocument.switchingTheme(_:toThemeId:default:)` — a document, the new theme's id or nil, the new theme's default placement or nil; returns the document with D12 applied to `content.lineArt`. `LineArtDocument.restoringTheme(_:themeId:default:)` — the same parameters for the theme the page already has; returns the document with D20 applied. `LineArtDocument.normalized(_:themeId:default:)` — returns the document with D12's reading rule written into `content.lineArt`. `LineArtDocument.drawn(_:themeId:default:)` — returns the placements the page draws, in order; a default that is not stored keeps the id it was passed with. `LineArtDocument.themeId(of:)` — the id a page stores for its design or theme: a cover's `content.theme` through `CoverContent.theme(forStoredId:)`, any other page's `themeId`; nil when there is none.

**Behaviour:**
- the four functions never read state and never touch any key but `content.lineArt` (D12, D20)
- they are exactly this (D12, D20):

```
switchingTheme(doc, toThemeId, default)
  entries absent                         → doc
  kept = entries with no fromTheme
  kept is empty                          → lineArt removed (absent)
  default exists and kept.count < 12     → kept + [default under a new id, fromTheme = toThemeId]
  otherwise                              → kept

restoringTheme(doc, themeId, default)
  entries absent                         → doc
  some entry has fromTheme == themeId    → doc                        (the untouched shape is there)
  kept = entries with no fromTheme
  kept is empty                          → lineArt removed (absent)
  default exists, kept.count < 12, and no kept entry has default.artKey
                                         → kept + [default under a new id, fromTheme = themeId]
  otherwise                              → kept                        (== doc when nothing was marked)

stale(entry) = entry.fromTheme != nil && entry.fromTheme != themeId

normalized(doc, themeId, default)
  entries absent, or none stale          → doc
  kept = entries that are not stale
  kept is empty                          → lineArt removed (absent)
  default exists, kept.count < 12, and no kept entry has fromTheme == themeId
                                         → kept + [default under a new id, fromTheme = themeId]
  otherwise                              → kept

drawn(doc, themeId, default)
  entries absent                         → [default] or []            (the default keeps the id it came with)
  otherwise the entries normalized() would leave, except that an appended default keeps the id it came with
```

- a new id is never `design` and never one the array already holds (D11)

**Tests:**
- `testASwitchTakesTheUntouchedShapeAndKeepsTheLeadersWork` (D12)

```swift
func testASwitchTakesTheUntouchedShapeAndKeepsTheLeadersWork() {
    let absent = ["content", "lineArt"] as [JSONValue.PathElement]
    XCTAssertNil(LineArtDocument.switchingTheme(page([marked(ring, "a1", by: "deepteal")]), toThemeId: "forest", default: cross).raw[path: absent])
    XCTAssertNil(LineArtDocument.switchingTheme(page(nil), toThemeId: "forest", default: cross).raw[path: absent])
    XCTAssertNil(LineArtDocument.switchingTheme(page([]), toThemeId: "forest", default: cross).raw[path: absent])
    let mixed = LineArtDocument.switchingTheme(page([marked(ring, "a1", by: "deepteal"), own("dove", "a2")]), toThemeId: "forest", default: cross).lineArt!
    XCTAssertEqual(mixed.map(\.artKey), ["dove", "plaincross"]); XCTAssertEqual(mixed.map(\.fromTheme), [nil, "forest"])
    XCTAssertEqual(mixed[0], own("dove", "a2")); XCTAssertFalse(["design", "a2"].contains(mixed[1].id))
    XCTAssertEqual(LineArtDocument.switchingTheme(page([own("ring", "a1")]), toThemeId: "paper", default: nil).lineArt, [own("ring", "a1")])
    XCTAssertEqual(LineArtDocument.switchingTheme(page([own("ring", "a1")]), toThemeId: "forest", default: cross).lineArt?.map(\.artKey), ["ring", "plaincross"])
    let full = (0..<12).map { own("dove", "a\($0)") }
    XCTAssertEqual(LineArtDocument.switchingTheme(page(full), toThemeId: "forest", default: cross).lineArt, full)
}
```

- `testSelectOnTheSameThemeBringsAMissingShapeBackAndNothingElse` (D20)

```swift
func testSelectOnTheSameThemeBringsAMissingShapeBackAndNothingElse() {
    let untouched = page([marked(ring, "a1", by: "deepteal"), own("dove", "a2")])
    XCTAssertEqual(LineArtDocument.restoringTheme(untouched, themeId: "deepteal", default: ring), untouched)
    XCTAssertEqual(LineArtDocument.restoringTheme(page(nil), themeId: "deepteal", default: ring), page(nil))
    XCTAssertNil(LineArtDocument.restoringTheme(page([]), themeId: "deepteal", default: ring).raw[path: ["content", "lineArt"]])
    let back = LineArtDocument.restoringTheme(page([own("dove", "a2")]), themeId: "deepteal", default: ring).lineArt!
    XCTAssertEqual(back.map(\.artKey), ["dove", "ring"]); XCTAssertEqual(back[1].fromTheme, "deepteal"); XCTAssertNotEqual(back[1].id, "design")
    let moved = page([own("ring", "a1"), own("dove", "a2")])
    XCTAssertEqual(LineArtDocument.restoringTheme(moved, themeId: "deepteal", default: ring), moved)
    XCTAssertEqual(LineArtDocument.restoringTheme(page([own("dove", "a2")]), themeId: "paper", default: nil), page([own("dove", "a2")]))
}
```

- `testAMarkNamingAnotherThemeIsNotDrawnAndIsGoneAfterTheNextWrite` (D12)

```swift
func testAMarkNamingAnotherThemeIsNotDrawnAndIsGoneAfterTheNextWrite() {
    let stale = page([marked(ring, "a1", by: "deepteal"), own("dove", "a2")])        // 2.3.1 switched Deep teal → Forest
    let drawn = LineArtDocument.drawn(stale, themeId: "forest", default: cross)
    XCTAssertEqual(drawn.map(\.artKey), ["dove", "plaincross"]); XCTAssertEqual(drawn[1].id, "design")
    XCTAssertEqual(LineArtDocument.drawn(page([marked(ring, "a1", by: "deepteal")]), themeId: "forest", default: cross).map(\.artKey), ["plaincross"])
    XCTAssertTrue(LineArtDocument.drawn(page([marked(ring, "a1", by: "deepteal")]), themeId: nil, default: nil).isEmpty)
    let written = LineArtDocument.normalized(stale, themeId: "forest", default: cross).lineArt!
    XCTAssertEqual(written.map(\.fromTheme), [nil, "forest"]); XCTAssertNotEqual(written[1].id, "design")
    let current = page([marked(ring, "a1", by: "deepteal"), own("dove", "a2")])
    XCTAssertEqual(LineArtDocument.normalized(current, themeId: "deepteal", default: ring), current)
    XCTAssertEqual(LineArtDocument.drawn(current, themeId: "deepteal", default: ring).map(\.id), ["a1", "a2"])
    XCTAssertEqual(LineArtDocument.drawn(page(nil), themeId: "deepteal", default: ring).map(\.id), ["design"])
    XCTAssertTrue(LineArtDocument.drawn(page([]), themeId: "deepteal", default: ring).isEmpty)
}
```

- `testTheIdAPageStoresForItsTheme` (D11)

```swift
func testTheIdAPageStoresForItsTheme() {
    func cover(_ theme: String) -> ActivityDocument { var raw = ActivityDocument.cover().raw; raw[path: ["content", "theme"]] = .string(theme); return ActivityDocument(raw: raw) }
    XCTAssertEqual(LineArtDocument.themeId(of: cover("horizon")), "horizon")
    XCTAssertEqual(LineArtDocument.themeId(of: cover("top")), "numeral")
    XCTAssertEqual(LineArtDocument.themeId(of: ActivityDocumentFixture.text(objectText: "Hi", themeId: "deepteal")), "deepteal")
    XCTAssertNil(LineArtDocument.themeId(of: ActivityDocumentFixture.text(objectText: "Hi")))
}
```

The fixtures: `ring` and `cross` — placements with id `design`, keys `ring` and `plaincross` (Task 3's `ring`; `cross` with strokes `M106,6 L106,206` and `M41,69 L171,69`, x 220, y 139.95, width 47.47); `own(key, id)` — an unmarked placement of that key; `marked(p, id, by:)` — `p` under `id` with `fromTheme`; `page(entries)` — `ActivityDocumentFixture.text(objectText: "Hi", themeId: "deepteal")` with `lineArt` set to `entries`.

- [ ] **Step 1: Write the listed tests** (use the JSON path type the model really has in place of `JSONValue.PathElement`; the assertions stay)
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail** — FAIL to compile: the five names
- [ ] **Step 3: Implement the five functions in `LineArtDocument.swift` to the pseudo-code**
- [ ] **Step 4: Run again, watch them pass; `swiftlint` from `iphone/`** — PASS
- [ ] **Step 5: Commit** — `feat(theme-artwork): the theme switch, the same-theme restore and the reading rule`

### Task 5: d2m handover — the glyph, the shared drawings and the eleven defaults
App: iphone
Phase: 3
Recipe: d2m-channel handover; main context only — never edit `iphone/MakeReadyUI/` by hand
Decisions: D1, D4, D5, D6, D7, D19

**Files:**
- Create: `docs/features/theme-artwork/d2m-components.md` — the request reference
- Modify (by d2m only): the glyph library → `iphone/MakeReadyUI/Glyph.swift` and `Resources/Glyphs.xcassets`; `iphone/MakeReadyUI/CoverPage.swift` (C-173); `iphone/MakeReadyUI/LineArtLibrary.swift` (new — the bundled drawings, moved out of `CoverPage.swift:1406-1456`); `iphone/MakeReadyUI/TextTheme.swift` (C-175); `iphone/MakeReadyUI/TextThemeDecorations.swift` (C-176); `iphone/MakeReadyUI/FlowThemeStyle.swift` (C-177, `FlowThemeLayers`)
- Test: `iphone/MakeReadyCaptureTests/LineArtDesignTests.swift` (extended), `iphone/MakeReadyCaptureTests/ThemeArtworkDefaultsTests.swift` (new)

**Interfaces:**
- Consumes: the five library drawings (Task 1) — their paths, verbatim from `server/data/line-art.json`
- Produces (the names asked of d2m; the wiring tasks use what lands, adjusting only names):
  - `Glyph.blend` — lucide's `blend`; `Glyph.pencil` stays
  - `LineArtLibrary.drawings` — key to bundled drawing (`name`, `w`, `h`, `strokes`) for eleven keys: `mountain`, `waves`, `trail`, `doorway`, `vine`, `star`, `ring`, `rings`, `horizon`, `quote`, `plaincross`. `LineArtLibrary.item(key:centre:width:color:strokeOpacity:)` — a `LineArtLayer.Item` (id = the key, rotation 0) of that drawing in a box centred at `centre` and `width` wide, in wu, in `color`; a non-nil `strokeOpacity` is set on every stroke; nil for an unknown key. `LineArtLibrary.quoteBox(textTop:)` — the centre and width, in wu, of the box that lays the `quote` drawing over the ink of U+201C in the classic Bold face at `wu(200)` when that text's top-left is at (`wu(18)`, `textTop`)
  - `CoverDesign.lineArt` and `lineColor` — non-nil for `horizon`, `halo` and `evergreen` as well
  - `TextTheme.lineArt` — an optional pair of `artKey` and `item`, non-nil for `coral`, `deepteal`, `forest`, `blush`, `wine`
  - `TextThemeDecorations.paints(_:)` and `FlowThemeLayers.paints(_:)` — whether the view draws that decoration; false for ring, cross and quote

**Behaviour:**
- the defaults, in wu on the 440-wide page, colour and stroke opacity (D4, D7):

| Design or theme | Key | Centre x, y | Width | Colour | Stroke opacity |
|---|---|---|---|---|---|
| cover `horizon` | `horizon` | 220.00, 397.47 | 413.00 | `#FFCF8B` | as the library |
| cover `halo` | `rings` | 389.62, 285.50 | 391.63 | `#D9B26F` | as the library |
| cover `evergreen` | `plaincross` | 220.00, 291.09 | 68.83 | `#E8D9A8` | as the library |
| text `coral`, `deepteal` | `ring` | 428.80, 235.11 | 353.66 | the theme's accent | 0.6 |
| text `forest` | `plaincross` | 220.00, 139.95 | 47.47 | the theme's accent | as the library |
| text `blush`, `wine` | `quote` | `quoteBox(textTop: wu(70) + the line-box inset today's painter adds)` | from `quoteBox` | the theme's accent | 0.22 |

- Horizon, Halo and Evergreen stop painting their shape; their text layouts are unchanged; the cover draws the default only when the caller passes it as `lineArt`, as the six line-art designs do (D5)
- `TextThemeDecorations` and `FlowThemeLayers` draw no ring, cross or quote; the decoration stays in each theme's list and the zone code is not touched — Forest's zone still starts at 160 (D5, F8)
- the bundled paths are the library file's, verbatim; a ring's or quote's lighter look is its strokes' opacity (D6, D7)
- each text theme keeps its `TextTheme("<id>"` literal form in `TextTheme.swift` — `server/fixtures/__tests__/themes.test.ts` reads that file as text for the theme ids (F20)
- the Line art tool's glyph is `blend`; the pencil glyph stays in the set (D1)
- build-time risk F13, riding with this task: a text page's quote box depends on the typeface's metrics — `quoteBox` derives it from the same metrics today's painter uses, and the test below checks it against the glyph's own bounds
- build-time risk F17, riding with this task: C-173 and C-176 are build-blocked on changed references, C-176 has a failed build and an open change card waiting on the owner, C-177 has no spec — the request names each; a handback is worked through d2m
- the owner approves each held render before any wiring (D19 covers the unattended case only)

**Tests:**
- `testEveryDesignWithArtworkNamesItsLibraryDrawing` — replaces the six-design test (D4, D7)

```swift
func testEveryDesignWithArtworkNamesItsLibraryDrawing() {
    let expected: [CoverTheme: String] = [.summit: "mountain", .stillwaters: "waves", .pathway: "trail", .doorway: "doorway", .vine: "vine",
                                          .northstar: "star", .horizon: "horizon", .halo: "rings", .evergreen: "plaincross"]
    for theme in CoverTheme.catalogue {
        let art = CoverDesign.of(theme).lineArt
        XCTAssertEqual(art?.artKey, expected[theme], theme.rawValue)
        guard let item = art?.item else { continue }
        XCTAssertFalse(item.strokes.isEmpty); XCTAssertEqual(item.rotation, 0); XCTAssertTrue((40...880).contains(Double(item.width)))
        XCTAssertEqual(item.color, CoverDesign.of(theme).lineColor)
    }
    XCTAssertEqual([CoverTheme.horizon, .halo, .evergreen].map { CoverDesign.of($0).lineColor }, ["#FFCF8B", "#D9B26F", "#E8D9A8"])
    assertBox(CoverDesign.of(.horizon).lineArt?.item, x: 220.00, y: 397.47, width: 413.00)
    assertBox(CoverDesign.of(.halo).lineArt?.item, x: 389.62, y: 285.50, width: 391.63)
    assertBox(CoverDesign.of(.evergreen).lineArt?.item, x: 220.00, y: 291.09, width: 68.83)
}
```

- `testTheFiveTextThemesNameTheirDefaultAndKeepTheirDecoration` (D4, D5, D7)

```swift
func testTheFiveTextThemesNameTheirDefaultAndKeepTheirDecoration() throws {
    let expected = ["coral": "ring", "deepteal": "ring", "forest": "plaincross", "blush": "quote", "wine": "quote"]
    for theme in TextTheme.catalogue {
        XCTAssertEqual(theme.lineArt?.artKey, expected[theme.id], theme.id)
        guard let item = theme.lineArt?.item else { continue }
        XCTAssertEqual(item.color.uppercased(), theme.accent.uppercased()); XCTAssertEqual(item.rotation, 0)
        XCTAssertTrue((40...880).contains(Double(item.width)), theme.id)
    }
    let ring = try XCTUnwrap(TextTheme.named("deepteal")?.lineArt?.item)
    assertBox(ring, x: 428.80, y: 235.11, width: 353.66); XCTAssertEqual(ring.strokes.map(\.opacity), [0.6])
    let cross = try XCTUnwrap(TextTheme.named("forest")?.lineArt?.item)
    assertBox(cross, x: 220.00, y: 139.95, width: 47.47); XCTAssertTrue(cross.strokes.allSatisfy { $0.opacity == nil })
    let quote = try XCTUnwrap(TextTheme.named("blush")?.lineArt?.item)
    XCTAssertTrue(quote.strokes.allSatisfy { $0.fill == true && $0.opacity == 0.22 })
    XCTAssertTrue(TextTheme.named("forest")!.decorations.contains { if case .cross = $0 { return true }; return false })
    XCTAssertTrue(TextTheme.named("deepteal")!.decorations.contains { if case .ring = $0 { return true }; return false })
    XCTAssertFalse(TextThemeDecorations.paints(.ring)); XCTAssertFalse(TextThemeDecorations.paints(.cross)); XCTAssertFalse(TextThemeDecorations.paints(.quote))
    XCTAssertTrue(TextThemeDecorations.paints(.rule))
    for name in ["ring", "cross", "quote"] { XCTAssertFalse(FlowThemeLayers.paints(name), name) }
    XCTAssertTrue(FlowThemeLayers.paints("rule"))
}
```

- `testTheQuoteBoxCoversTheGlyphsInk` — the box's drawn bounds are the glyph's ink at the text's place, within 1 wu (D7, F13)

```swift
func testTheQuoteBoxCoversTheGlyphsInk() throws {
    let font = CanvasTextObject.Font.classic.uiFont(weight: .bold, size: TextTheme.wu(200)) as CTFont
    var character: UniChar = 0x201C; var glyph = CGGlyph()
    XCTAssertTrue(CTFontGetGlyphsForCharacters(font, &character, &glyph, 1))
    let ink = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)      // baseline origin, y up
    let drawing = try XCTUnwrap(LineArtLibrary.drawings["quote"])
    let box = LineArtLibrary.quoteBox(textTop: 100)
    let scale = Double(box.width) / drawing.w                                         // wu per library unit
    XCTAssertEqual(Double(max(ink.width, ink.height)), 200 * scale, accuracy: 1)      // the ink's longer side is the path's 200
    XCTAssertEqual(Double(box.centre.x) - drawing.w * scale / 2 + 6 * scale, Double(TextTheme.wu(18) + ink.minX), accuracy: 1)
    XCTAssertEqual(LineArtLibrary.quoteBox(textTop: 130).centre.y - box.centre.y, 30, accuracy: 0.01)
    XCTAssertEqual(LineArtLibrary.quoteBox(textTop: 130).width, box.width)
}
```

- `testTheBundledDrawingsAreTheLibraryFiles` — eleven bundled drawings equal the file's (D6, F18)

```swift
func testTheBundledDrawingsAreTheLibraryFiles() throws {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../server/data/line-art.json")
    let file = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: url))
    guard case .array(let art)? = file[path: ["art"]] else { return XCTFail("no art") }
    XCTAssertEqual(Set(LineArtLibrary.drawings.keys), ["mountain", "waves", "trail", "doorway", "vine", "star", "ring", "rings", "horizon", "quote", "plaincross"])
    for (key, drawing) in LineArtLibrary.drawings {
        let entry = try XCTUnwrap(art.first { $0[path: ["id"]] == .string(key) }, key)
        guard case .array(let strokes)? = entry[path: ["strokes"]] else { return XCTFail(key) }
        XCTAssertEqual(drawing.strokes.map { JSONValue.string($0.d) }, strokes.map { $0[path: ["d"]] ?? .null }, key)
        XCTAssertEqual(entry[path: ["w"]], .number(drawing.w), key); XCTAssertEqual(entry[path: ["h"]], .number(drawing.h), key)
        XCTAssertEqual(entry[path: ["name"]], .string(drawing.name), key)
    }
}
```

`assertBox(_:x:y:width:)` is a helper in the test file: the item is non-nil and its `center.x`, `center.y` and `width` equal the values within 0.05.

- [ ] **Step 1: Write and commit `d2m-components.md`** — this task's Interfaces, Behaviour and defaults table, the SPEC text of its Decisions, F8, F13, F17, the five library entries from `server/data/line-art.json`, and a render named per changed state (each of the three covers, the five text themes and the three Bible themes with its default drawing passed, and without)
- [ ] **Step 2: `check_project_change`** for the glyph library, C-173, C-175, C-176 and C-177 (kinds `composition`, `input-added-with-default`, `registry`)
- [ ] **Step 3: `request_project_change`, each followed by `wait_project_change` until done** — one request per subject the check names, `references`: the doc and `SPEC.md` on the branch checked out here
- [ ] **Step 4: Settle every handback from the SPEC** — answer questions, show each held render to the owner and approve it on their word, retry once with the fix; on `timedOut` wait again
- [ ] **Step 5: Write the listed tests against what landed (adjust names only), register the new file, run via `iphone-xctest`, watch them pass; `BibleThemeTests` and `TextThemeCatalogueTests` stay green**
- [ ] **Step 6: Commit** — `test(theme-artwork): eleven designs and themes name their default drawing`

### Task 6: d2m handover — a Bible page's line art on the editor and the player, and the label
App: iphone
Phase: 3
Recipe: d2m-channel handover; main context only — never edit `iphone/MakeReadyUI/` by hand
Decisions: D1, D2, D8, D9, D10, D15, D19, D21

**Files:**
- Create: `docs/features/theme-artwork/d2m-screens.md` — the request reference
- Modify (by d2m only): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`, `iphone/MakeReadyUI/Screens/Activities/ActivitiesPlayerScreen.swift`, `iphone/MakeReadyUI/Screens/Activities/CoverEditorScreen.swift`, `iphone/MakeReadyUI/LineArtEditing.swift`, `iphone/MakeReadyUI/ActivityCanvas.swift` (C-091, only if the manipulating mode needs it)
- Test: `iphone/MakeReadyCaptureTests/LineArtScreenTests.swift` (extended), `iphone/MakeReadyCaptureTests/BibleThemeBarTests.swift`

**Interfaces:**
- Consumes: `Glyph.blend`, `LineArtLayer` (Task 5)
- Produces (the names asked of d2m; the wiring tasks use what lands, adjusting only names):
  - on a block page `ActivitiesEditorScreen.State.lineArt`, `neighbourLineArt`, `selectedLineArtID`, `lineArtToolEnabled`, `designSwatches` and the callbacks `onLineArtSelect`, `onLineArtEdit`, `onLineArtDelete`, `onLineArtColor` behave as they do on a text page, with `LineArtEdit`'s `x`, `y` in content space; `ActivitiesPlayerScreen`'s page state `lineArt` is drawn on a flow page
  - `State.bibleTools` — `.lineArt` right after `.background`; the page bar shows `lineArtSelectedTools` in place of the Bible tools while `selectedLineArtID` is set
  - pure entry points: `LineArtEditing.strokeHit(_:item:tolerance:)` — a point and a tolerance in wu and a `LineArtLayer.Item`; true when the point is within the tolerance of any stroke of the item as drawn, or inside one of its filled shapes. `ActivitiesEditorScreen.bibleTap(at:lineArt:blockFrames:)` — a point in content space, the page's items in drawing order and the blocks' frames; returns `.drawing(id)`, `.block(index)` or `.empty`. `LineArtPage.bible(height:padding:)` — the snap engine's page case. `ActivitiesEditorScreen.toolLabel(_:)` and `CoverEditorScreen.toolLabel(_:)` — the swap tool reads "Change artwork"

**Behaviour:**
- the line-art layer sits inside the page's content, after `FlowThemeLayers` and before the block stack, clipped to the page's height, in Edit, Preview, the neighbour pages and the player; the canvas's own `lineArt` input stays empty for a block page (D8, F9)
- outside Edit a drawing takes no tap and never takes or blocks the Preview swipe or the page's scroll (D15)
- a tap in Edit: within 16 wu of a drawing's stroke or inside its filled shape → that drawing, topmost first, also over a block; otherwise on a block → the block, as today; otherwise inside a drawing's box → that drawing; otherwise empty (D21)
- an empty tap with a drawing selected only deselects — `onLineArtSelect(nil)` and no block is added; while a block is typed or highlighted the first tap only ends that (D9)
- a drag moves a drawing only when it is the selected one, and then it and its handles win over a block; a drag on an unselected drawing scrolls (D9)
- while a drawing is selected one finger off it scrolls the page and two fingers pinch and rotate it without scrolling (D9)
- a drawing's gesture puts the page in its manipulating mode: the drag-to-delete target shows and the page auto-scrolls at its edges (D9)
- snapping on a Bible page, with drawn guides: x = 220, the side margins (padding and 440 − padding), the edges and centres of every block's frame and every other drawing's box; no horizontal page-centre line (D9)
- while dragging, a drawing's centre stays inside 0…440 and 0…the page's height; a drawing never changes the page's height or its scrolling (D10)
- the selected look is the box with 8 handles text pages have (D8)
- the Bible bar: Line art after Background, drawn disabled while `lineArtToolEnabled` is false; the Line art tool draws `blend` on the text, cover and Bible bars; the swap tool's label and accessibility label are "Change artwork" on both editors (D1, D2, D8)
- build-time risk F12, riding with this task: how the selected drawing's tools fit the Bible bar and how a selected drawing looks over a block are new design, settled in this handover
- build-time risk F17, riding with this task: the activities-editor screen has an open spec stop and two open change cards, the player one — the request names them
- the owner approves each held render before any wiring

**Tests:**
- `testATapOnADrawingsLineWinsOverABlockAndTheBlockWinsElsewhere` (D21)

```swift
func testATapOnADrawingsLineWinsOverABlockAndTheBlockWinsElsewhere() {
    let ring = LineArtLayer.Item(id: "r", name: "Ring", w: 212, h: 212,
                                 strokes: [.init(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z")],
                                 color: "#FFFFFF", tones: [], center: CGPoint(x: 220, y: 300), width: 212, rotation: 0)   // radius 100 about (220, 300)
    XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 320, y: 300), item: ring, tolerance: 16))
    XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 334, y: 300), item: ring, tolerance: 16))
    XCTAssertFalse(LineArtEditing.strokeHit(CGPoint(x: 340, y: 300), item: ring, tolerance: 16))
    XCTAssertFalse(LineArtEditing.strokeHit(CGPoint(x: 220, y: 300), item: ring, tolerance: 16))
    let block = CGRect(x: 32, y: 200, width: 376, height: 300)
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 320, y: 300), lineArt: [ring], blockFrames: [block]), .drawing("r"))
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 300), lineArt: [ring], blockFrames: [block]), .block(0))
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 300), lineArt: [ring], blockFrames: []), .drawing("r"))
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 220, y: 150), lineArt: [ring], blockFrames: [block]), .empty)
    var dot = ring; dot.id = "d"; dot.strokes = [.init(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z", fill: true)]
    XCTAssertTrue(LineArtEditing.strokeHit(CGPoint(x: 220, y: 300), item: dot, tolerance: 16))
    XCTAssertEqual(ActivitiesEditorScreen.bibleTap(at: CGPoint(x: 320, y: 300), lineArt: [ring, dot], blockFrames: [block]), .drawing("d"))
}
```

- `testTheBibleBarTheLabelAndTheSnapTargets` (D2, D8, D9)

```swift
func testTheBibleBarTheLabelAndTheSnapTargets() {
    let state = ActivitiesEditorScreen.State.biblePageFixture()
    XCTAssertEqual(Array(state.bibleTools.prefix(3)), [.theme, .background, .lineArt])
    XCTAssertEqual(ActivitiesEditorScreen.toolLabel(.artwork), "Change artwork")
    XCTAssertEqual(CoverEditorScreen.toolLabel(.artwork), "Change artwork")
    let page = LineArtPage.bible(height: 2000, padding: 32)
    let snapped = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 222, y: 998), size: CGSize(width: 100, height: 100), rotation: 0, others: [], page: page)
    XCTAssertEqual(snapped.position.x, 220)
    XCTAssertEqual(snapped.position.y, 998)
    let atMargin = ActivitiesEditorScreen.lineArtSnap(CGPoint(x: 83, y: 400), size: CGSize(width: 100, height: 100), rotation: 0, others: [], page: page)
    XCTAssertEqual(atMargin.position.x, 82)      // the box's left edge on the 32 margin
}
```

- [ ] **Step 1: Write and commit `d2m-screens.md`** — this task's Interfaces and Behaviour, the SPEC text of its Decisions, F9, F12, F17, and a render named per new state: a Bible page in Edit with a drawing unselected, selected, selected over a block, being moved with the delete target and a guide, the Bible bar with the tool enabled and disabled, the selected drawing's two tools on the bar, Preview and the player with a drawing
- [ ] **Step 2: `check_project_change`** for `activities-editor`, `activities-player` and `cover-editor` (kinds `composition`, `new-state`, `wiring`)
- [ ] **Step 3: `request_project_change`, each followed by `wait_project_change` until done** — `references`: the doc and `SPEC.md` on the branch checked out here
- [ ] **Step 4: Settle every handback from the SPEC** — answer questions, show each held render to the owner and approve it on their word, retry once with the fix; on `timedOut` wait again
- [ ] **Step 5: Write the listed tests against what landed (adjust names only; `BibleThemeBarTests`'s order assertion follows), run via `iphone-xctest`, watch them pass**
- [ ] **Step 6: Commit** — `test(theme-artwork): a Bible page's line art on the editor and the player`

### Task 7: Every page draws its theme's shape — the Bible defaults, one resolver, the cards, the colours, the thumbnails
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D5, D7, D8, D10, D12, D13, D14, D15, D18

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleThemeCatalog.swift:22-62` — each theme's default drawing
- Modify: `iphone/MakeReady/UI2/Viewer/LineArtMapper.swift:17-54` — the one resolver
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:83-95` — a Bible page's items
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:89` — `state.lineArt` on a block page
- Modify: `iphone/MakeReady/UI2/Containers/Programs/TextThemeCard.swift:29-36,71`, `iphone/MakeReady/UI2/Containers/Programs/FlowThemeCard.swift:50-55,99` — the cards
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LineArtPalette.swift` — a Bible page's colours
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:39` — `renderVersion`
- Test: `iphone/MakeReadyCaptureTests/ThemeArtworkDrawTests.swift` (new), `iphone/MakeReadyCaptureTests/LineArtMapperTests.swift:22-39`, `iphone/MakeReadyCaptureTests/LineArtPaletteTests.swift`

**Interfaces:**
- Consumes: `LineArtLibrary.item(key:centre:width:color:strokeOpacity:)`, `LineArtLibrary.quoteBox(textTop:)`, `TextTheme.lineArt`, `CoverDesign.lineArt` (Task 5); `LineArtDocument.drawn(_:themeId:default:)`, `LineArtDocument.themeId(of:)` (Task 4)
- Produces: `BibleTheme.lineArt` — an optional pair of `artKey` and `item`. `LineArtMapper.defaultPlacement(for:)` — a document; returns its design's or theme's default as a placement with id `design`, or nil when the page has none, its id is unknown, or it is not a cover, a text canvas page or a Bible flow page. `LineArtMapper.placements(for:)` — a document; the placements it draws, by `LineArtDocument.drawn` with the document's own theme id and default. `LineArtMapper.items(for:)` — the same as layer items, for all three kinds. `LineArtPalette.biblePage(themeId:)` — the swatch page, or nil when unthemed or unknown. `ActivityThumbnail.renderVersion` — 12.

**Behaviour:**
- each Bible theme keeps its `id: "<id>",` line in `BibleThemeCatalog.swift` — `server/fixtures/__tests__/themes.test.ts` reads that file as text for the theme ids (F20)
- Bible defaults, in content space: `tintteal` → `ring`, centre (428.80, 235.11), width 353.66, stroke opacity 0.6; `tintforest` → `plaincross`, centre (220.00, 139.95), width 47.47; `lamp` → `quote` at `LineArtLibrary.quoteBox(textTop: wu(70))`, stroke opacity 0.22; each in the theme's accent; every other Bible theme has none (D4, D7)
- absent draws the default, `[]` draws none, entries draw as stored, an entry marked with another theme's id is not drawn (D5, D12)
- a Bible flow page draws its drawings; one whose box lies wholly at or below the page's height — the block stack's height, at least 956 — is left out of what is drawn and stays in the document (D8, D10)
- the viewer mapper and the editor mapper pass a Bible page's items; a drawing never enters the page's height (D10, D15)
- the text and Bible theme cards draw from a copy of the page with `content.lineArt` removed, so each card shows its theme's default and none of the page's drawings; `FlowThemeCard` draws the layer between its theme layers and its blocks (D14)
- a Bible page's first colour page: the theme's ink, accent, panel, split and band colours, then its background's colours, through `LineArtPalette.page`; `defaultColor(for:)` uses it on a Bible page (D13)
- `renderVersion` is 12 (D18)

**Pattern:**
- `iphone/MakeReadyUI/CoverPage.swift:126-138` — how a design names a bundled drawing in its box
- `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:386-397` — how the cover card clears `lineArt` before drawing its design

**Tests:**
- `testEveryThemeWithArtworkDrawsItsDefaultWhenAbsentAndNoneWhenEmpty` (D4, D5)

```swift
func testEveryThemeWithArtworkDrawsItsDefaultWhenAbsentAndNoneWhenEmpty() {
    for (id, key) in ["coral": "ring", "deepteal": "ring", "forest": "plaincross", "blush": "quote", "wine": "quote"] {
        let page = ActivityDocumentFixture.text(objectText: "Hi", themeId: id)
        XCTAssertEqual(LineArtMapper.placements(for: page).map(\.artKey), [key], id)
        XCTAssertEqual(LineArtMapper.placements(for: page).first?.id, "design", id)
        var none = page; none.lineArt = []
        XCTAssertTrue(LineArtMapper.items(for: none).isEmpty, id)
    }
    XCTAssertTrue(LineArtMapper.items(for: ActivityDocumentFixture.text(objectText: "Hi", themeId: "paper")).isEmpty)
    XCTAssertTrue(LineArtMapper.items(for: ActivityDocumentFixture.text(objectText: "Hi")).isEmpty)
    for (id, key) in ["tintteal": "ring", "tintforest": "plaincross", "lamp": "quote"] {
        XCTAssertEqual(LineArtMapper.placements(for: bible(themeId: id)).map(\.artKey), [key], id)
    }
    XCTAssertTrue(LineArtMapper.items(for: bible(themeId: "tintwine")).isEmpty)
    for (theme, key) in [("horizon", "horizon"), ("halo", "rings"), ("evergreen", "plaincross"), ("summit", "mountain")] {
        XCTAssertEqual(LineArtMapper.placements(for: cover(theme)).map(\.artKey), [key], theme)
    }
}
```

- `testTheBibleDefaultsSitWhereTheShapesArePaintedToday` (D7)

```swift
func testTheBibleDefaultsSitWhereTheShapesArePaintedToday() throws {
    let teal = try XCTUnwrap(BibleThemeCatalog.theme(id: "tintteal"))
    let ring = try XCTUnwrap(teal.lineArt?.item)
    XCTAssertEqual(ring.center.x, 428.80, accuracy: 0.05); XCTAssertEqual(ring.center.y, 235.11, accuracy: 0.05)
    XCTAssertEqual(ring.width, 353.66, accuracy: 0.05); XCTAssertEqual(ring.strokes.map(\.opacity), [0.6])
    XCTAssertEqual(ring.color.uppercased(), teal.accent.uppercased())
    let cross = try XCTUnwrap(BibleThemeCatalog.theme(id: "tintforest")?.lineArt?.item)
    XCTAssertEqual(cross.center.x, 220.00, accuracy: 0.05); XCTAssertEqual(cross.center.y, 139.95, accuracy: 0.05); XCTAssertEqual(cross.width, 47.47, accuracy: 0.05)
    let quote = try XCTUnwrap(BibleThemeCatalog.theme(id: "lamp")?.lineArt?.item)
    XCTAssertTrue(quote.strokes.allSatisfy { $0.fill == true && $0.opacity == 0.22 })
    let textQuote = try XCTUnwrap(TextTheme.named("blush")?.lineArt?.item)
    XCTAssertEqual(quote.center.x, textQuote.center.x, accuracy: 0.05); XCTAssertEqual(quote.width, textQuote.width, accuracy: 0.05)
    XCTAssertLessThan(quote.center.y, textQuote.center.y)          // a text page's quote sits lower by today's line-box inset
    XCTAssertEqual(BibleThemeCatalog.catalogue.filter { $0.lineArt != nil }.map(\.id).sorted(), ["lamp", "tintforest", "tintteal"])
}
```

- `testABiblePageDrawsItsDrawingsAndLeavesOutOneBelowItsEnd` (D8, D10, D12)

```swift
func testABiblePageDrawsItsDrawingsAndLeavesOutOneBelowItsEnd() throws {
    var page = bible(themeId: "psalter")
    let height = try XCTUnwrap(BibleScripture.stack(of: page)).height
    page.lineArt = [own("dove", "a1", x: 220, y: 300, width: 200), own("dove", "a2", x: 220, y: max(height, 956) + 400, width: 200)]
    XCTAssertEqual(LineArtMapper.items(for: page).map(\.id), ["a1"])
    XCTAssertEqual(page.lineArt?.count, 2)
    XCTAssertEqual(BibleScripture.stack(of: page)?.height, height)
    var stale = bible(themeId: "tintforest")
    stale.lineArt = [marked(own("ring", "a1", x: 428.8, y: 235.11, width: 353.66), by: "tintteal"), own("dove", "a2", x: 220, y: 300, width: 200)]
    XCTAssertEqual(LineArtMapper.placements(for: stale).map(\.artKey), ["dove", "plaincross"])
}
```

- `testABiblePagesFirstColoursAndTheThumbnailVersion` (D13, D18)

```swift
func testABiblePagesFirstColoursAndTheThumbnailVersion() throws {
    let teal = try XCTUnwrap(BibleThemeCatalog.theme(id: "tintteal"))
    let page = try XCTUnwrap(LineArtPalette.biblePage(themeId: "tintteal"))
    XCTAssertEqual(Array(page.prefix(2)), [teal.ink.uppercased(), teal.accent.uppercased()])
    XCTAssertLessThanOrEqual(page.count, 9); XCTAssertEqual(Set(page).count, page.count)
    XCTAssertNil(LineArtPalette.biblePage(themeId: nil)); XCTAssertNil(LineArtPalette.biblePage(themeId: "nope"))
    XCTAssertEqual(LineArtPalette.defaultColor(for: bible(themeId: "tintteal")), page.first)
    XCTAssertEqual(ActivityThumbnail.renderVersion, 12)
}
```

`bible(themeId:)` — a flow Bible page built as `BibleThemingTests` builds one, then `BibleTheming.apply` with that theme; `cover(_:)` — as in `LineArtMapperTests`; `own` and `marked` — as in Task 4's tests, with a box.

- [ ] **Step 1: Write the listed tests; change `LineArtMapperTests`'s Bible assertion (a Bible page the app reads as flow now draws its entry) and its `renderVersion` to 12**
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail** — FAIL to compile: `BibleTheme.lineArt`, `placements(for:)`, `biblePage`
- [ ] **Step 3: Implement the Bible defaults, the resolver, the two mappers, the two cards, the palette and the version to the Behaviour**
- [ ] **Step 4: Run again, watch them pass; `swiftlint` from `iphone/`** — PASS
- [ ] **Step 5: Commit** — `feat(theme-artwork): every page draws its theme's shape as line art`

### Task 8: Switching, the same-theme Select and the mark in the editor's writes
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D11, D12, D16, D20

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LineArtDocument.swift:76-86` — `prepared`, and `materialized(_:)` on the resolver
- Modify: `iphone/MakeReady/UI2/Containers/Programs/CoverEditModel.swift:76-107` — `applyDesign`, `editLineArt`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/TextThemeDocument.swift:12-60` — `apply`, `blankSlate`
- Modify: `iphone/MakeReady/UI2/Containers/Bible/BibleTheming.swift:21-35` — `apply`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:2768-2830` — the implicit entry on every kind; `:2944-2970` — `confirmThemeSheet`; `:3140-3152` — the selection on a switch
- Test: `iphone/MakeReadyCaptureTests/CoverEditModelTests.swift:181-201`, `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift:1000-1008`, `iphone/MakeReadyCaptureTests/LineArtThemeSwitchTests.swift`

**Interfaces:**
- Consumes: `LineArtDocument.switchingTheme`, `restoringTheme`, `normalized`, `materialized(_:default:themeId:)`, `themeId(of:)` (Tasks 3–4); `LineArtMapper.defaultPlacement(for:)` (Task 7)
- Produces: `LineArtDocument.prepared(_:)` — a document; returns it ready for a line-art write: `normalized`, then `materialized`, with the document's own theme id and default. `LineArtDocument.materialized(_:)` keeps its name and returns `prepared`'s result.

**Behaviour:**
- each of the four apply paths — `CoverEditModel.applyDesign`, `TextThemeDocument.apply`, `TextThemeDocument.blankSlate`, `BibleTheming.apply` (its Blank slate included) — ends by running `switchingTheme` on the page's entries as they were before the apply, to the new theme's id and default (D12)
- `applyDesign` no longer writes the old design's implicit drawing out first, and no longer special-cases `[]` (D12, superseding line-art-editing D15)
- `confirmThemeSheet` with the marked id equal to the current one runs `restoringTheme` with the page's own theme id and default, saves only when the document changed, and touches no other key (D20)
- a real switch clears `selectedLineArtID` (D12)
- every line-art write in the cover model and the container starts from `prepared`: the theme's implicit default is written marked under a new id, and an edit of it clears the mark (D11)
- the container finds the implicit `design` entry on a themed text page and a themed Bible page as it does on a cover (D5)
- Reset on a cover still removes `content.lineArt`; Cancel restores the document as it was (D16)

**Tests:**
- `testChangingDesignTakesTheUntouchedShapeAndKeepsAnEditedOne` — replaces `testChangingDesignKeepsEveryDrawingAndResetRemovesThem`; `testALineArtDesignAddsItsDrawingOnlyToAPageWithNone` stays as it is (D12, D16)

```swift
func testChangingDesignTakesTheUntouchedShapeAndKeepsAnEditedOne() {
    let m = model(designed(.summit))
    m.applyDesign(.horizon, starterMediaId: nil)
    XCTAssertNil(m.document.raw[path: ["content", "lineArt"]])
    XCTAssertEqual(LineArtMapper.placements(for: m.document).map(\.artKey), ["horizon"])
    m.editLineArt { LineArtDocument.recoloring(id: $0.lineArt![0].id, hex: "#FF0000", in: $0) }
    XCTAssertEqual(m.document.lineArt?.map(\.fromTheme), [nil])
    m.applyDesign(.evergreen, starterMediaId: nil)
    XCTAssertEqual(m.document.lineArt?.map(\.artKey), ["horizon", "plaincross"])
    XCTAssertEqual(m.document.lineArt?.map(\.fromTheme), [nil, "evergreen"])
    m.applyDesign(.band, starterMediaId: nil)
    XCTAssertEqual(m.document.lineArt?.map(\.artKey), ["horizon"])
    m.resetToDesign()
    XCTAssertNil(m.document.raw[path: ["content", "lineArt"]])
}
```

- `testATextThemeAndABibleThemeSwitchFollowTheRule` (D11, D12)

```swift
func testATextThemeAndABibleThemeSwitchFollowTheRule() throws {
    var page = TextThemeDocument.apply(try XCTUnwrap(TextTheme.named("deepteal")), to: ActivityDocumentFixture.text(objectText: "Hi"), stock: [])
    XCTAssertNil(page.raw[path: ["content", "lineArt"]])
    page = try XCTUnwrap(LineArtDocument.placing(dove, in: LineArtDocument.prepared(page), center: .zero, color: "#FFFFFF")).document
    XCTAssertEqual(page.lineArt?.map(\.fromTheme), ["deepteal", nil])
    page = TextThemeDocument.apply(try XCTUnwrap(TextTheme.named("forest")), to: page, stock: [])
    XCTAssertEqual(page.lineArt?.map(\.artKey), ["dove", "plaincross"]); XCTAssertEqual(page.lineArt?.last?.fromTheme, "forest")
    page = TextThemeDocument.blankSlate(page)
    XCTAssertEqual(page.lineArt?.map(\.artKey), ["dove"])
    var bible = BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: "tintteal")), to: bibleDoc(verses: 3, citationFirst: true))
    XCTAssertEqual(LineArtMapper.placements(for: bible).map(\.artKey), ["ring"])
    bible = BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: "tintforest")), to: bible)
    XCTAssertNil(bible.raw[path: ["content", "lineArt"]]); XCTAssertEqual(LineArtMapper.placements(for: bible).map(\.artKey), ["plaincross"])
    bible = LineArtDocument.transforming(id: LineArtDocument.prepared(bible).lineArt![0].id, x: 100, y: nil, width: nil, rotation: nil, in: LineArtDocument.prepared(bible))
    bible = BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: "tintteal")), to: bible)
    XCTAssertEqual(bible.lineArt?.map(\.artKey), ["plaincross", "ring"]); XCTAssertEqual(bible.lineArt?.first?.x, 100)
}
```

- `testSelectOnTheSameThemeRestoresADeletedShapeAndTouchesNothingElse` — replaces the unchanged-Select half of `testCancelAndAnUnchangedSelectLeaveThePageAsItWas`; its Cancel half stays (D20)

```swift
func testSelectOnTheSameThemeRestoresADeletedShapeAndTouchesNothingElse() async {
    let (model, app) = stockedApp(["river": "m-river"])
    model.enterCoverEdit()
    await model.selectCoverTool(.design, app: app); model.markTheme("horizon"); await model.confirmThemeSheet(app: app)
    let untouched = model.document
    await model.selectCoverTool(.design, app: app); await model.confirmThemeSheet(app: app)
    XCTAssertEqual(model.document, untouched); XCTAssertFalse(model.themeSheetOpen)          // nothing to restore, nothing saved
    model.deleteLineArt(ActivitiesEditorContainer.Model.implicitLineArtID)
    XCTAssertEqual(model.document.lineArt, [])
    var expected = model.document.raw; expected[path: ["content", "lineArt"]] = nil
    await model.selectCoverTool(.design, app: app); await model.confirmThemeSheet(app: app)
    XCTAssertEqual(model.document.raw, expected)                                             // only content.lineArt changed
    XCTAssertEqual(LineArtMapper.placements(for: model.document).map(\.artKey), ["horizon"])
}
```

- [ ] **Step 1: Write the listed tests** (where a real name differs — the container's delete call, its model type — use it; the assertions stay)
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail** — FAIL: the old rule keeps the mountain, an unchanged Select applies nothing
- [ ] **Step 3: Implement `prepared`, the four apply paths, `confirmThemeSheet` and the container's implicit entry to the Behaviour**
- [ ] **Step 4: Run again, watch them pass; `swiftlint` from `iphone/`** — PASS
- [ ] **Step 5: Commit** — `feat(theme-artwork): a theme switch takes the untouched shape; Select on the same theme restores it`

### Task 9: A Bible page's line art in the editor — add, select, move, colour, swap, delete
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D8, D9, D10, D13, D21

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:2768-2930` — line art on a flow document; the selection
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:89-117,140-144` — the Bible bar and the state a block page needs
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`, `iphone/MakeReadyCaptureTests/BibleThemeBarTests.swift`

**Interfaces:**
- Consumes: the block page's `State.lineArt`, `selectedLineArtID`, `lineArtToolEnabled`, `designSwatches`, the four line-art callbacks and `State.bibleTools` (Task 6); `LineArtDocument.prepared` (Task 8); `LineArtMapper.items(for:)`, `LineArtPalette.biblePage(themeId:)` (Task 7)
- Produces: nothing a later task consumes

**Behaviour:**
- a flow Bible document in Edit takes line art: the picker, add, select, the transform writes, recolour, swap and delete run through the same model functions text pages use (D8)
- the mapper's Bible bar is `[.background, .lineArt, .add, .padding, .actions, .verticalAlignment]`, the screen adding Theme in front (D8)
- a drawing added from the picker lands centred on the visible part of the page, in content space — x 220, y the middle of what is on screen, held inside the page — and is selected (D8, line-art-editing D12)
- `lineArtToolEnabled` is false while the page holds 12 (D8)
- a transform write keeps the centre inside 0…440 and 0…the page's height (D10)
- selecting a drawing ends block typing and highlighting and closes an open bar panel; selecting a block, or starting to type, deselects the drawing (D9)
- the Color tool's first page is `LineArtPalette.biblePage` for the page's theme (D13)
- no line-art write changes `state.pageHeight` (D10)

**Tests:**
- `testABiblePageTakesADrawingMovesItRecoloursItAndDeletesIt` (D8, D10, D13)

```swift
func testABiblePageTakesADrawingMovesItRecoloursItAndDeletesIt() async throws {
    let model = bibleEditModel(themeId: "tintteal")                  // a themed flow page, in Edit
    XCTAssertEqual(model.state.lineArt.map(\.id), ["design"])
    XCTAssertEqual(Array(model.state.bibleTools.prefix(3)), [.theme, .background, .lineArt])
    XCTAssertTrue(model.state.lineArtToolEnabled)
    let height = model.state.pageHeight
    model.selectLineArt("design")
    model.editLineArt(.init(id: "design", x: 100, y: 99_999, width: nil, rotation: nil))
    let ring = try XCTUnwrap(model.document.lineArt?.first)
    XCTAssertNil(ring.fromTheme); XCTAssertEqual(ring.x, 100); XCTAssertEqual(ring.y, Double(height))    // held inside the page
    XCTAssertEqual(model.state.selectedLineArtID, ring.id)
    XCTAssertEqual(model.state.designSwatches, LineArtPalette.biblePage(themeId: "tintteal"))
    model.colorLineArt("#112233")
    XCTAssertEqual(model.document.lineArt?.first?.color, "#112233")
    XCTAssertEqual(model.state.pageHeight, height)
    model.deleteLineArt(ring.id)
    XCTAssertEqual(model.document.lineArt, []); XCTAssertTrue(model.state.lineArt.isEmpty)
}
```

- `testOneThingIsSelectedAtATimeOnABiblePageAndTheToolStopsAtTwelve` (D8, D9)

```swift
func testOneThingIsSelectedAtATimeOnABiblePageAndTheToolStopsAtTwelve() async throws {
    let model = bibleEditModel(themeId: "tintteal")
    let block = try XCTUnwrap(model.state.blocks.first?.id)
    model.selectBlock(block)
    model.selectLineArt("design")
    XCTAssertEqual(model.state.selectedBlockID, ""); XCTAssertEqual(model.state.typingBlockID, "")
    XCTAssertEqual(model.state.selectedLineArtID, "design")
    model.selectBlock(block)
    XCTAssertNil(model.state.selectedLineArtID)
    var doc = model.document
    doc.lineArt = (0..<12).map { own("dove", "a\($0)", x: 220, y: 300, width: 200) }
    let full = bibleEditModel(document: doc)
    XCTAssertFalse(full.state.lineArtToolEnabled)
}
```

`bibleEditModel` — the container's model on a flow Bible page in Edit, built as `ActivitiesEditorContainerTests` builds its text-page model; `own` — as in Task 7's tests.

- [ ] **Step 1: Write the listed tests** (where a real name differs — the model's select, edit, colour and delete calls, `selectedLineArtID`'s empty value — use it; the assertions stay)
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail** — FAIL: a Bible page's state carries no line art and its bar no tool
- [ ] **Step 3: Implement the container and mapper changes to the Behaviour**
- [ ] **Step 4: Run again, watch them pass; `swiftlint` from `iphone/`** — PASS
- [ ] **Step 5: Commit** — `feat(theme-artwork): a Bible page's line art is added, selected, moved, coloured, swapped and deleted`
