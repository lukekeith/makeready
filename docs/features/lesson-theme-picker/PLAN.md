# lesson-theme-picker — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** a leader picks one of 100 lesson themes when adding a lesson; the lesson's cover and every text, Bible, poll, write and YouTube page added to it arrive in that theme, on the phone and in the web viewer.

**Architecture:** a committed generator turns the committed proof into catalogue entries (`lessonThemes`, lesson-only text and Bible entries, ten line-art covers). The server stores `Lesson.theme` and builds the themed cover; the phone themes each new page at its create seam through the existing apply functions; poll and write pages carry a resolved `style`; the web viewer looks ids up and draws `style`.

**Tech Stack:** server — Express, Prisma, zod, vitest, `packages/document`; iphone — SwiftUI, XCTest, d2m for `packages/iphone/MakeReadyUI/`; web — React, vitest.

**Spec:** `docs/features/lesson-theme-picker/SPEC.md` · code map: `.builder/lesson-theme-picker/audit-digest.md` (read it before opening code)

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `packages/server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `packages/server/src` edit, or your test hits the old code.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `packages/iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(lesson-theme-picker): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–5 | the page format takes `style` and `lessonTheme`; nine stock ids resolve; the catalogue serves 100 lesson themes, 200 lesson-only entries and ten line-art covers, all generated |
| 2 | server | 6–8 | `Lesson.theme` is stored, returned, exported and imported; Add lesson builds the themed cover; fixtures show it — the contract freezes |
| 3 | iphone | 9–11 | d2m has built the catalogue decoding, the new covers, the styled poll/write/YouTube pages, the lesson card label and the Lesson theme sheet screen |
| 4 | iphone | 12–15 | a themed lesson's new pages arrive styled and stay styled through saves; each page Theme sheet opens on the lesson's own card |
| 5 | iphone | 16–17 | **+** on program home opens the Lesson theme sheet; Select creates the lesson in the marked theme; the card shows its label |
| 6 | web | 18–19 | the web viewer draws lesson-only text/Bible themes, styled poll and write pages, the ten new covers and a readable YouTube title |

---

### Task 1: The page format takes `style` and `lessonTheme`
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D19, D24

**Files:**
- Modify: `packages/document/src/schema.ts:394-470`
- Test: `packages/server/src/services/__tests__/activity-document.test.ts`

**Interfaces:**
- Produces: the frozen document shape below, validated by `parseActivityDocument` (input, kind → `{ ok, document }` or `{ ok: false, code, error }`)

```ts
// envelope additions — SPEC §Contract "Activity document"
lessonTheme: DESIGN_ID.optional(),
style: z.object({ ink: hex, accent: hex, font: fontKey }).passthrough().optional(), // poll and write only
```

**Behaviour:**
- `lessonTheme` is accepted on every kind when it matches `DESIGN_ID`, and is stored and returned unchanged (D19)
- `style` on a `poll` or `write` document is accepted when `ink` and `accent` are six-digit hex and `font` is one of the five font keys (D24)
- `style` on any other kind → `VALIDATION`, error `style: only poll and write pages take a style`, checked beside the `theme` guard at `schema.ts:461` (D24)

**Tests:**
- `style is for poll and write only; lessonTheme is for any kind, by form` (D19, D24)

```ts
const env = (kind: string, content: unknown, extra: Record<string, unknown> = {}) => ({
  schemaVersion: 1, kind, background: { color: '#2D5A50' }, content, chrome: { topAction: 'none' }, fallback: { title: 'x', body: 'y' }, ...extra,
})
const poll = { type: 'poll', prompt: { text: 'Q' }, options: [] }
const canvas = { type: 'canvas', verticalAnchor: 'center', objects: [] }
const style = { ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' }

it('style is for poll and write only; lessonTheme is for any kind, by form', () => {
  const ok = parseActivityDocument(env('poll', poll, { style, lessonTheme: 'evergreen' }), 'poll')
  expect(ok.ok && [(ok.document as any).style, (ok.document as any).lessonTheme]).toEqual([style, 'evergreen'])
  expect(parseActivityDocument(env('write', { type: 'write', prompt: { text: 'Q' } }, { style }), 'write').ok).toBe(true)
  expect(parseActivityDocument(env('text', canvas, { style }), 'text')).toEqual({ ok: false, code: 'VALIDATION', error: 'style: only poll and write pages take a style' })
  for (const bad of [{ ...style, ink: '#FFF' }, { ...style, font: 'comic' }, { ink: '#000000' }]) {
    expect(parseActivityDocument(env('poll', poll, { style: bad }), 'poll')).toMatchObject({ ok: false, code: 'VALIDATION' })
  }
  expect(parseActivityDocument(env('text', canvas, { lessonTheme: 'not-in-any-catalogue' }), 'text').ok).toBe(true)
  expect(parseActivityDocument(env('poll', poll, { lessonTheme: 'Bad Id' }), 'poll').ok).toBe(false)
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `npx vitest run src/services/__tests__/activity-document.test.ts` from `packages/server`, watch them fail**
- [ ] **Step 3: Implement to the Interfaces and Behaviour above**
- [ ] **Step 4: Run again and `npx tsc --noEmit`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the page format takes style and lessonTheme`

### Task 2: Four more starter photos
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D11, D35

**Files:**
- Modify: `packages/server/src/services/stock-photos.ts:11-17`
- Modify: `packages/server/test/media-stock.test.ts:19`
- Test: `packages/server/test/media-stock.test.ts`

**Interfaces:**
- Produces: `STOCK_IDS` — nine ids, in order `ridge`, `river`, `lake`, `lake-wide`, `milkyway`, `meadow`, `beam`, `redrock`, `falls`; `findStockBackground` (id → the Backgrounds media row or null) unchanged.

**Behaviour:**
- the four new ids are the proof's m6 (meadow), m7 (night coast), m8 (red rock), m9 (waterfall), each mapped to an existing Backgrounds `collectionKey` (D11, D35)
- **build-time risk (F4):** m6–m9 are images embedded in the proof with no stock id. Match each by its image, read-only, against the MakeReady Backgrounds on a synced Local database and record its `collectionKey` with a comment naming the proof photo; where none is the same picture, pick the closest and say so in your report

**Tests:**
- `the nine ids come from their Backgrounds, in order` — replaces the five-id test (D11, D35)

```ts
it('the nine ids come from their Backgrounds, in order', async () => {
  expect(STOCK_IDS).toEqual(['ridge', 'river', 'lake', 'lake-wide', 'milkyway', 'meadow', 'beam', 'redrock', 'falls'])
  const res = await request(app).get('/api/media/stock').set('Authorization', bearer(w.leader.token))
  expect(res.body.stock.map((s: any) => s.id)).toEqual(STOCK_IDS)
})
```

- [ ] **Step 1: Write the listed tests** — replacing the five-id test; the "unusable row" test's expected list gains the four ids
- [ ] **Step 2: Run `npx vitest run test/media-stock.test.ts` from `packages/server`, watch them fail**
- [ ] **Step 3: Match the four photos (F4) and add the four entries to `STOCK_BACKGROUND_KEYS`**
- [ ] **Step 4: Run again and `npx tsc --noEmit`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): four more starter photos`

### Task 3: The catalogue schema takes lesson themes, `block` and `lineArtMore`
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D17, D32, D33

**Files:**
- Modify: `packages/server/src/services/design-catalogue.service.ts:132-161`
- Test: `packages/server/test/design-catalogue.test.ts`

**Interfaces:**
- Produces: `designCatalogueSchema` with the frozen shape below; the type `CatalogueLessonTheme` (one `lessonThemes` entry); `getLessonTheme` — takes an id or null, returns the served `lessonThemes` entry, or null (also when the catalogue is invalid)

```ts
// SPEC §Contract "GET /api/design-catalogue" — additions
const hex6 = z.string().regex(/^#[0-9A-Fa-f]{6}$/)
const lessonThemeSchema = z.object({
  id: z.string().regex(/^[a-z][a-z0-9-]{1,36}$/),
  name: z.string().min(1),
  group: z.enum(['Church year', 'Topics', 'Scripture', 'People', 'Moods & places']),
  look: z.enum(['light', 'dark', 'photo', 'bright']),
  for: z.string().min(1),
  tags: z.object({ topic: z.array(z.string()), season: z.array(z.string()), use: z.array(z.string()) }),
  palette: z.object({ base: hex6, ink: hex6, accent: hex6, font: z.enum(['display', 'sans', 'serif', 'mono', 'classic']) }),
  cover: z.object({ design: z.string().min(1), stockId: z.string().min(1).nullable(), tone: hex6.nullable() }),
  text: z.string().min(1), bible: z.string().min(1),
  poll: z.object({ ground: hex6 }), write: z.object({ ground: hex6 }), youtube: z.object({ ground: hex6 }),
})
// coverDesignSchema gains:
block: z.object({ top: z.number(), align: z.enum(['left', 'center']), right: z.number().optional() }).optional(),
lineArtMore: z.array(drawingSchema).max(4).optional(),
// designCatalogueSchema gains (default [] so a file without them still serves, and the body always carries them):
lessonThemes: z.array(lessonThemeSchema).default([]).superRefine(uniqueIds),
lessonTextThemes: z.array(textThemeSchema).default([]).superRefine(uniqueIds),
lessonBibleThemes: z.array(bibleThemeSchema).default([]).superRefine(uniqueIds),
```

**Behaviour:**
- `block`, `lineArtMore` and the three lists are served, no longer stripped (D17)
- `block.top` and `block.right` are in the proof's cover units — the 393-wide page, as web `lineArtBlock`; a doc comment on `block` says so (D32, F7 — Task 4 proves it)

**Tests:**
- `the lesson lists, block and lineArtMore are served, not stripped` (D17, D32, D33)

```ts
it('the lesson lists, block and lineArtMore are served, not stripped', async () => {
  const raw = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
  const find = (id: string) => raw.coverDesigns.find((d: any) => d.id === id)
  const cover = { ...find('northstar'), id: 'test-cover', block: { top: 590, align: 'center' }, lineArtMore: [find('vine').lineArt] }
  const theme = {
    id: 'test-theme', name: 'Evergreen', group: 'Church year', look: 'dark', for: 'Advent',
    tags: { topic: ['hope'], season: ['advent'], use: [] }, palette: { base: '#1F3B2F', ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' },
    cover: { design: 'evergreen', stockId: 'river', tone: null }, text: 'lt-test-theme', bible: 'lt-test-theme',
    poll: { ground: '#2D5A50' }, write: { ground: '#1A2E25' }, youtube: { ground: '#1F3B2F' },
  }
  const { lessonThemes, lessonTextThemes, lessonBibleThemes, ...old } = raw
  __setCatalogueSourceForTest(JSON.stringify({ ...old, coverDesigns: [...raw.coverDesigns, cover], lessonThemes: [theme] }))
  try {
    const body = (await request(app).get('/api/design-catalogue')).body
    expect([body.lessonThemes, body.lessonTextThemes, body.lessonBibleThemes]).toEqual([[theme], [], []])
    expect([body.coverDesigns.at(-1).block, body.coverDesigns.at(-1).lineArtMore.length]).toEqual([{ top: 590, align: 'center' }, 1])
    expect([getLessonTheme('test-theme')?.name, getLessonTheme('nope'), getLessonTheme(null)]).toEqual(['Evergreen', null, null])
  } finally { __setCatalogueSourceForTest(null) }
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `npx vitest run test/design-catalogue.test.ts` from `packages/server`, watch them fail**
- [ ] **Step 3: Implement to the Interfaces and Behaviour above**
- [ ] **Step 4: Run again and `npx tsc --noEmit`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the catalogue schema takes lesson themes, block and lineArtMore`

### Task 4: The generator and the ten line-art covers
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D17, D21, D32, D33, D35, D39, D50

**Files:**
- Create: `packages/server/scripts/lesson-themes/lesson-themes-proof.html`, `lesson-theme-tags.json` — byte copies of the two files in `docs/features/lesson-theme-picker/` (`cp`, never retyped); `packages/server/scripts/lesson-themes/generate.mjs`
- Modify: `packages/server/data/design-catalogue.json` (by the generator only); `packages/server/fixtures/dressing.ts:25-33`; `packages/server/test/design-catalogue.test.ts:16` (24 → 34); `packages/server/test/lesson-cover-document.test.ts:19-33` (ten rows); `packages/server/package.json` (`catalogue:generate`)
- Test: `packages/server/test/lesson-themes-generator.test.ts`

**Interfaces:**
- Consumes: the catalogue schema (Task 3); `STOCK_IDS`, in the proof's m1…m9 order (Task 2)
- Produces: in `generate.mjs` — `readInputs` (→ `{ proof, tags, lineArt, catalogue }` from disk), `buildCatalogue` (those inputs → the whole catalogue object; pure), `proofCover` (the proof HTML and a cover id → that cover's entry). As a script it writes `data/design-catalogue.json` in the file's existing formatting; `--check` exits 1 when the file would change
- Produces: ten cover ids after the 24 — `lighthouse`, `cairn`, `shepherd`, `livingwater`, `covenant`, `dove`, `lamp`, `harvest`, `cup`, `anchor`; `FIXTURE_COVER_IDS` exported from `fixtures/dressing.ts`

**Behaviour:**
- `buildCatalogue` keeps every committed entry it does not generate; run on its own output it changes nothing (D17, D39)
- a new cover comes from the proof's `families` list (`lesson-themes-proof.html:1035-1073`): family `lineArt`; `solid: true` → `solidColor` from the hex in its `sets:` line; else `wash` from its colour and percentage and `starterStockId` from its `bg` (`m7` → the seventh stock id) (D21, D35)
- slots come from its `TX` arguments; sizes and drawing boxes convert × 440/393, `x`,`y` the box centre; fields the proof does not state follow the committed line-art cover with the same `align` (D21)
- the drawing is found through `COVER_ART` (`:928`), never by the cover id; a missing key throws (F3)
- `block` = `TX`'s `top`, `align` and `right`, in the proof's numbers; a second `ART` item goes to `lineArtMore` (D32, D33)
- **build-time risk (F7):** the first test fixes the unit — the proof must reproduce the committed `northstar` and `summit` boxes and the `top` web `lineArtBlock` holds for them. If it does not, STOP and report before generating
- `fixtures/dressing.ts` hashes over `FIXTURE_COVER_IDS`, the 24 original ids (D50)

**Tests:**
- `the proof reproduces committed covers, which fixes every unit` (F7, D32)

```ts
const inputs = readInputs()
const committed = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
const built = buildCatalogue(inputs)
const cover = (id: string) => built.coverDesigns.find((d: any) => d.id === id)

it('the proof reproduces committed covers, which fixes every unit', () => {
  for (const [id, top] of [['northstar', 440], ['summit', 470]] as const) {
    const made = proofCover(inputs.proof, id)
    const want = committed.coverDesigns.find((d: any) => d.id === id)
    for (const key of ['x', 'y', 'width'] as const) expect(made.lineArt[key]).toBeCloseTo(want.lineArt[key], 1)
    expect(made.block).toEqual({ top, align: 'center' })
  }
})
```

- `ten covers follow the 24; regenerating gives the committed file` (D17, D21, D32, D33, D39, D50, F3)

```ts
it('ten covers follow the 24; regenerating gives the committed file', async () => {
  expect(built.coverDesigns.slice(24).map((d: any) => [d.id, d.family, d.lineArt.artKey, d.block])).toEqual([
    ['lighthouse', 'lineArt', 'lighthouse', { top: 590, align: 'center' }], ['cairn', 'lineArt', 'cairn', { top: 566, align: 'center' }],
    ['shepherd', 'lineArt', 'crook', { top: 400, align: 'left', right: 120 }], ['livingwater', 'lineArt', 'spring', { top: 520, align: 'center' }],
    ['covenant', 'lineArt', 'rainbow', { top: 520, align: 'center' }], ['dove', 'lineArt', 'dove', { top: 480, align: 'center' }],
    ['lamp', 'lineArt', 'oillamp', { top: 500, align: 'center' }], ['harvest', 'lineArt', 'wheat', { top: 130, align: 'left' }],
    ['cup', 'lineArt', 'chalice', { top: 550, align: 'center' }], ['anchor', 'lineArt', 'anchor', { top: 580, align: 'center' }],
  ])
  expect(cover('shepherd').lineArtMore.map((d: any) => d.artKey)).toEqual(['hills'])
  expect([cover('dove').solidColor, cover('dove').starterStockId, cover('lighthouse').starterStockId, cover('lighthouse').wash.opacity]).toEqual(['#E6EDF3', null, 'beam', 0.84])
  expect(built).toEqual(committed)
  const kept = buildCatalogue({ ...inputs, catalogue: { ...committed, coverDesigns: [...committed.coverDesigns, { ...committed.coverDesigns[0], id: 'retired' }] } })
  expect(kept.coverDesigns.some((d: any) => d.id === 'retired')).toBe(true)
  expect((await import('../fixtures/dressing.js')).FIXTURE_COVER_IDS).toEqual(committed.coverDesigns.slice(0, 24).map((d: any) => d.id))
})
```

- [ ] **Step 1: Write the listed tests** — after `cp`-ing the two input files; import `readInputs`, `buildCatalogue`, `proofCover` from `../scripts/lesson-themes/generate.mjs`
- [ ] **Step 2: Run `npx vitest run test/lesson-themes-generator.test.ts` from `packages/server`, watch them fail**
- [ ] **Step 3: Write `generate.mjs` (covers only), settling F7 with the first test before going on; run it; export `FIXTURE_COVER_IDS` and hash over it; add `catalogue:generate`; update the two pinned tests (34 covers; ten rows `[id, 'lineArt', solidColor, wash]`)**
- [ ] **Step 4: Run again, with the two pinned test files, `fixtures/__tests__/dressing.test.ts`, `npx tsc --noEmit` and `npx tsc --noEmit -p fixtures`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the catalogue generator and ten line-art covers`

### Task 5: The hundred lesson themes and their text and Bible entries
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D8, D17, D18, D26, D31, D34, D35, D39

**Files:**
- Modify: `packages/server/scripts/lesson-themes/generate.mjs`
- Modify: `packages/server/data/design-catalogue.json`
- Test: `packages/server/test/lesson-themes-generator.test.ts`

**Interfaces:**
- Consumes: `readInputs`, `buildCatalogue` and the test file's `inputs`, `built`, `committed` (Task 4); `STOCK_IDS` (Task 2); the `lessonThemes` entry shape (Task 3)
- Produces: `grounds` exported from `generate.mjs` — takes a palette (`base`, `ink`, `look`), returns `{ cover, text, bible, poll, write }`; the lists `lessonThemes`, `lessonTextThemes`, `lessonBibleThemes`, 100 entries each in the proof's `ROWS` order; theme `<id>` names text entry `lt-<id>` and Bible entry `lt-<id>`

**Behaviour:**
- one entry per `ROWS` row (`lesson-themes-proof.html:1453`), in order; `tags` from the tags file's `themes["lesson/<id>"]`; `cover.stockId` = the row's photo (m1…m9 → `STOCK_IDS` in order) or null; `poll`/`write` grounds from `grounds`; `youtube.ground` = `palette.base` (D8, D26, D35)
- `grounds` and `shade` are the proof's functions (`:1381-1397`) ported line for line with its colour helpers (`:1365-1379`) (D8)
- text and Bible entries follow D34 (a)–(d): a library theme starts from the **committed** entry and only its solid colour or its photo's `stockId` changes; an `s:<key>` spec is generated through **one committed table in the generator**; ids are `lt-<id>`, names the theme's (D34)
- **build-time risk (F8):** that table is given by rule, not row by row: take each row's zone, panelInset, lineHeight and padding from the committed library theme with the same decoration (Bible: the same `verse` and `cite`), name the source per row, and list the sixteen rows in your report
- a decoration or verse style outside D18's lists throws; a committed id is never dropped (D18, D39)

**Tests:**
- `a hundred themes in the proof's order, Evergreen exactly, grounds the proof's` (D8, D26, D35)

```ts
const theme = (id: string) => built.lessonThemes.find((t: any) => t.id === id)

it("a hundred themes in the proof's order, Evergreen exactly, grounds the proof's", () => {
  expect([built.lessonThemes.length, built.lessonThemes[0].id, built.lessonThemes[1].id, built.lessonThemes.at(-1).id]).toEqual([100, 'morning-prayer', 'evergreen', 'garden'])
  expect(theme('evergreen')).toEqual({
    id: 'evergreen', name: 'Evergreen', group: 'Church year', look: 'dark', for: 'Advent, steady faith, Psalm 1',
    tags: { topic: ['faithfulness', 'hope', 'growth'], season: ['advent', 'winter'], use: ['bible study', 'small group'] },
    palette: { base: '#1F3B2F', ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' },
    cover: { design: 'evergreen', stockId: 'river', tone: null }, text: 'lt-evergreen', bible: 'lt-evergreen',
    poll: { ground: '#2D5A50' }, write: { ground: '#1A2E25' }, youtube: { ground: '#1F3B2F' },
  })
  expect(grounds({ base: '#1F3B2F', ink: '#F3EAD6', look: 'dark' })).toEqual({ cover: '#1F3B2F', text: '#284C3C', bible: '#1F432C', poll: '#2D5A50', write: '#1A2E25' })
})
```

- `every reference resolves and entries draw only what the renderers have` (D17, D18, D31, D34 d, F3)

```ts
it('every reference resolves and entries draw only what the renderers have', async () => {
  const { STOCK_IDS } = await import('../src/services/stock-photos.js')
  const TEXT = ['rule', 'side', 'frame', 'quote', 'ring', 'dots', 'ruled', 'corners', 'cross', 'tab', 'arch', 'panel', 'split']
  const BIBLE = ['cross', 'dots', 'frame', 'numeral', 'quote', 'ring', 'rule', 'ruled', 'side']
  const by = (list: any[]) => new Map(list.map((e) => [e.id, e]))
  const [covers, texts, bibles, art] = [by(built.coverDesigns), by(built.lessonTextThemes), by(built.lessonBibleThemes), by(inputs.lineArt.art)]
  const photo = (e: any) => ['photo', 'tint', 'window'].includes(e.background.kind)
  expect([texts.size, bibles.size]).toEqual([100, 100])
  for (const t of built.lessonThemes) {
    const [text, bible] = [texts.get(`lt-${t.id}`), bibles.get(`lt-${t.id}`)]
    expect([t.text, t.bible, !!text, !!bible, covers.has(t.cover.design)], t.id).toEqual([`lt-${t.id}`, `lt-${t.id}`, true, true, true])
    if (t.cover.stockId) expect(STOCK_IDS, t.id).toContain(t.cover.stockId)
    if (covers.get(t.cover.design).solidColor === null) expect(t.cover.stockId, `${t.id}: a photo cover needs a photo`).not.toBeNull()
    expect(photo(text) && photo(bible), `${t.id}: one photo page at most`).toBe(false)
    expect(text.decorations.every((d: any) => TEXT.includes(d.kind)) && bible.decorations.every((d: string) => BIBLE.includes(d)), t.id).toBe(true)
    expect(['lines', 'margin', 'superscript', 'pill', 'plain', 'none'], t.id).toContain(bible.verse)
  }
})
```

- `library themes are recoloured, generated ones follow the table` (D34 a–c)

```ts
it('library themes are recoloured, generated ones follow the table', () => {
  const text = (id: string) => built.lessonTextThemes.find((t: any) => t.id === `lt-${id}`)
  const bible = (id: string) => built.lessonBibleThemes.find((t: any) => t.id === `lt-${id}`)
  const forest = committed.textThemes.find((t: any) => t.id === 'forest')      // Evergreen's text: a tint, so only its photo is set
  expect(text('evergreen')).toEqual({ ...forest, id: 'lt-evergreen', name: 'Evergreen', background: { ...forest.background, stockId: 'river' } })
  const chapel = committed.bibleThemes.find((t: any) => t.id === 'chapel')     // its Bible: solid, on the Bible ground
  expect(bible('evergreen')).toEqual({ ...chapel, id: 'lt-evergreen', name: 'Evergreen', background: { kind: 'solid', color: '#1F432C' } })
  expect([text('high-places').lineArt.artKey, text('high-places').lineArt.color]).toEqual(['ring', '#356592'])   // s:ring, in the accent
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `npx vitest run test/lesson-themes-generator.test.ts` from `packages/server`, watch them fail**
- [ ] **Step 3: Port the proof's functions into `generate.mjs`, extend `buildCatalogue`, run `node scripts/lesson-themes/generate.mjs`**
- [ ] **Step 4: Run again, with `test/design-catalogue.test.ts`, `fixtures/__tests__/themes.test.ts` and `npx tsc --noEmit`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): a hundred lesson themes in the catalogue`

### Task 6: `Lesson.theme` — the column, the payloads, export and import
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D14, D37, D40

**Files:**
- Modify: `packages/server/schema/schema.yaml:2419-2460`
- Create: the migration under `packages/server/atlas/migrations/`, by `npm run schema:diff` only; `prisma/schema.prisma` regenerated
- Modify: `packages/server/src/services/program-lessons.service.ts:44-107`
- Modify: `packages/server/src/services/lesson-version.service.ts:20-28,119-195`
- Test: `packages/server/test/lesson-theme.test.ts`
- Modify: `packages/server/src/services/program-export.ts:23-55,89-118,214-309`
- Test: `packages/server/test/program-export-v2.test.ts`

**Interfaces:**
- Produces: `Lesson.theme` (Prisma, `String?`); `LessonPayload.theme` — string or null, on every program read and the Add lesson response; `LessonVersionPayload.lessonTheme` — top-level string or null, the owning lesson's `theme`, on `GET /api/lessons/:id/draft` and `GET /api/lesson-versions/:id`. The scheduled-lesson shape (`enrollment-lessons.ts`) is not changed.

```sql
-- the migration schema:diff must produce — one statement; anything else in the diff is a STOP
ALTER TABLE "Lesson" ADD COLUMN "theme" character varying NULL;
```
- Consumes: `getLessonTheme` (Task 3)
- Produces: each manifest lesson gains `theme?: string | null`; the import response's `warnings` names each lesson whose theme was dropped

**Behaviour:**
- `theme` is a nullable string with no default and no backfill; existing lessons read `null` (SC1, D14)
- `lessonPayloads` writes `theme: l.theme ?? null` from the row (SC3)
- `payloadFor` returns `lessonTheme` from the version's lesson row — one read by `lessonId` where the caller has not loaded it (SC8, D40)
- search indexes on `Lesson` are hand-managed: if `schema:diff` emits anything besides the `ADD COLUMN`, discard it and report (digest note)
- export writes `theme` on every lesson — the row's value or `null` (D37)
- the manifest schema takes `theme: z.string().nullable().optional()` — any string, so a file from a newer server is never refused (D37)
- import stores a `theme` that `getLessonTheme` knows; any other non-null value is stored as `null` and one warning is added: `Lesson <position>: unknown theme "<value>" was removed` (D37)

**Tests:**
- `a lesson's theme is on the program read and on both version reads` — in a `describe` with a `ContentWorld` `w` (D14, D40)

```ts
it("a lesson's theme is on the program read and on both version reads", async () => {
  const get = (path: string) => request(app).get(path).set('Authorization', bearer(w.leader.token))
  const lesson = (await get(`/api/programs/${w.programId}`)).body.program.lessons[0]
  expect([lesson.theme, (await get(`/api/lessons/${lesson.id}/draft`)).body.lessonTheme]).toEqual([null, null])
  await prisma.lesson.update({ where: { id: lesson.id }, data: { theme: 'evergreen' } })
  expect((await get(`/api/programs/${w.programId}`)).body.program.lessons[0].theme).toBe('evergreen')
  const draft = (await get(`/api/lessons/${lesson.id}/draft`)).body
  expect([draft.lessonTheme, (await get(`/api/lesson-versions/${draft.version.id}`)).body.lessonTheme]).toEqual(['evergreen', 'evergreen'])
})
```

- `a lesson's theme round-trips; an unknown one is dropped with a warning` (D37)

```ts
it("a lesson's theme round-trips; an unknown one is dropped with a warning", async () => {
  const lesson = await prisma.lesson.findFirstOrThrow({ where: { programId: w.programId }, orderBy: { position: 'asc' } })
  await prisma.lesson.update({ where: { id: lesson.id }, data: { theme: 'evergreen' } })
  const file = await exportFile()
  expect(file.lessons[0].theme).toBe('evergreen')
  const imported = await importFile(file)
  expect(imported.status).toBe(201); expect(imported.body.warnings).toEqual([])
  const copy = await prisma.lesson.findFirstOrThrow({ where: { programId: imported.body.program.id }, orderBy: { position: 'asc' } })
  expect(copy.theme).toBe('evergreen')
  const odd = await importFile({ ...file, lessons: file.lessons.map((l: any, i: number) => (i === 0 ? { ...l, theme: 'from-the-future' } : l)) })
  expect(odd.status).toBe(201)
  expect(odd.body.warnings).toEqual([`Lesson ${file.lessons[0].position}: unknown theme "from-the-future" was removed`])
  expect((await prisma.lesson.findFirstOrThrow({ where: { programId: odd.body.program.id }, orderBy: { position: 'asc' } })).theme).toBeNull()
})
```

- [ ] **Step 1: Write the listed tests** — `test/lesson-theme.test.ts` set up as `test/lesson-cover-on-create.test.ts` is (if the program read nests lessons elsewhere, follow `test/program-lessons.test.ts` and keep every assertion); the export test inside `test/program-export-v2.test.ts`'s `describe`, with its `exportFile` and `importFile`
- [ ] **Step 2: Run `npx vitest run test/lesson-theme.test.ts test/program-export-v2.test.ts` from `packages/server`, watch them fail**
- [ ] **Step 3: Add `theme` to `Lesson` in `schema/schema.yaml`; run `npm run schema:validate`, `schema:generate`, `schema:diff`, `migrate:apply`, `npx prisma generate` and read the migration against the SQL above**
- [ ] **Step 4: Add the two payload fields; add `theme` to the export file's type, schema, export rows and import, collecting the warnings**
- [ ] **Step 5: Run again, with `test/program-lessons.test.ts`, `npm run schema:validate` and `npx tsc --noEmit`, watch them pass**
- [ ] **Step 6: Commit** — `feat(lesson-theme-picker): Lesson.theme is stored, returned, exported and imported`

### Task 7: Add lesson takes a theme and builds the themed cover
App: server
Phase: 2
Recipe: /api
Decisions: D3, D15, D22, D28, D31, D36, D38

**Files:**
- Modify: `packages/server/src/services/lesson-cover-document.ts:66-81`
- Modify: `packages/server/src/services/program-lessons.service.ts:209-246,288-305`
- Modify: `packages/server/src/routes/programs.ts:1238-1293`
- Test: `packages/server/test/lesson-cover-document.test.ts`, `packages/server/test/lesson-theme.test.ts`

**Interfaces:**
- Consumes: `getLessonTheme`, `CatalogueLessonTheme` (Task 3); `findStockBackground` (Task 2); `Lesson.theme` (Task 6); `seedMappedBackgrounds`, `hideBackground` (test helpers)
- Produces: `coverDocumentForLessonTheme` — takes `{ theme, mediaId, title }` (a `CatalogueLessonTheme`, the resolved stock media id or null, the title or null), returns the cover document; `createLesson`'s body is `{ title?, theme? }`; `POST /api/programs/:id/lessons` takes `{ title?: string|null, theme?: string|null }`

**Behaviour:**
- the route's zod gains `theme: z.string().min(1).nullable().optional()` (SC2)
- `resolveProgramAccess` first (404 as today), then: a non-null `theme` unknown to `getLessonTheme` → `ContentError(400, 'VALIDATION', 'Unknown lesson theme')`; null or absent never reads the catalogue (D28, D3)
- the starter photo is resolved with `findStockBackground(theme.cover.stockId)` **before** `prisma.$transaction` opens (D36)
- `createLessonsFromTemplate` gains one optional argument `{ theme: string, cover: (title) => document }`: it writes `theme` on the row and uses `cover` in place of `newCoverDocument`; its other two callers pass nothing (D38, D22)
- the cover starts from `newCoverDocument(title)` with `content.theme` = `theme.cover.design` and `lessonTheme` = `theme.id`; then (D31, D36):

```ts
const design = coverDesign(theme.cover.design)
const tone = theme.cover.tone
if (design.solidColor || !mediaId) doc.background = { color: tone ?? theme.palette.base }
else {
  doc.background.image = { mediaId, focal: { x: 0.5, y: 0.5 } }
  if (tone) doc.background.wash = { color: tone, opacity: 0.78 }
  else if (design.wash) doc.background.wash = { color: design.wash.color, opacity: design.wash.opacity }
}
```

- the title is applied as today; its `fallback` patch keeps `lessonTheme` (D15)

**Tests:**
- `the themed cover follows the proof's rules` — in `lesson-cover-document.test.ts` (D31, D36)

```ts
it("the themed cover follows the proof's rules", () => {
  const make = (id: string, mediaId: string | null) => coverDocumentForLessonTheme({ theme: getLessonTheme(id)!, mediaId, title: 'Psalm 1' })
  const image = (mediaId: string) => ({ mediaId, focal: { x: 0.5, y: 0.5 } })
  expect([make('garden', null).content.theme, make('garden', null).background]).toEqual(['vine', { color: '#1A3A2C' }])   // solid, toned
  expect(make('communion', 'm8').background).toEqual({ color: '#3A1220' })                                              // solid, no tone → base
  expect(make('campfire', 'm5').background).toEqual({ color: '#1C1C1E', image: image('m5'), wash: { color: '#3A2414', opacity: 0.78 } })
  const evergreen = make('evergreen', 'm2')
  expect(evergreen.background).toEqual({ color: '#1C1C1E', image: image('m2'), wash: { color: '#16402C', opacity: 0.8 } })
  expect(make('evergreen', null).background).toEqual({ color: '#1F3B2F' })                                              // photo missing
  expect([(evergreen as any).lessonTheme, evergreen.fallback.title, parseActivityDocument(evergreen, 'cover').ok]).toEqual(['evergreen', 'Psalm 1', true])
})
```

- `Add lesson: a theme, none, an unknown one and a missing photo` — in the `describe` of `lesson-theme.test.ts`; the days paths stay covered by `test/lesson-cover-on-create.test.ts`, which must stay green (D3, D15, D28, D36, D38)

```ts
it('Add lesson: a theme, none, an unknown one and a missing photo', async () => {
  const post = (body: object) => request(app).post(`/api/programs/${w.programId}/lessons`).set('Authorization', bearer(w.leader.token)).send(body)
  const coverOf = async (lessonId: string) => (await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersion: { lessonId }, kind: 'cover' } })).document as any
  const backgrounds = await seedMappedBackgrounds()
  const themed = await post({ title: 'Psalm 1', theme: 'evergreen' })
  expect([themed.status, themed.body.lesson.theme]).toEqual([200, 'evergreen'])
  expect(await coverOf(themed.body.lesson.id)).toEqual(coverDocumentForLessonTheme({ theme: getLessonTheme('evergreen')!, mediaId: backgrounds.river.id, title: 'Psalm 1' }))
  for (const body of [{ title: 'Plain' }, { title: 'Plain', theme: null }]) {
    const res = await post(body)
    expect([res.body.lesson.theme, await coverOf(res.body.lesson.id)]).toEqual([null, newCoverDocument('Plain')])
  }
  const bad = await post({ theme: 'no-such-theme' })
  expect(bad.status).toBe(400); expect(bad.body).toMatchObject({ success: false, code: 'VALIDATION', error: 'Unknown lesson theme' })
  await hideBackground('river')
  try { expect((await coverOf((await post({ theme: 'evergreen' })).body.lesson.id)).background).toEqual({ color: '#1F3B2F' }) } finally { await seedMappedBackgrounds() }
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `npx vitest run test/lesson-cover-document.test.ts test/lesson-theme.test.ts` from `packages/server`, watch them fail**
- [ ] **Step 3: Implement to the Interfaces and Behaviour; widen the route's zod and OpenAPI block**
- [ ] **Step 4: Run again, with `test/lesson-cover-on-create.test.ts`, `test/program-lessons.test.ts` and `npx tsc --noEmit`, watch them pass; then `docker restart makeready-server`**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): Add lesson takes a theme and builds its cover`

### Task 8: Fixtures for the themed screens — and the contract freezes
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D30, D50

**Files:**
- Create: `packages/server/fixtures/screens/lesson-theme-sheet.ts` — a program whose last lesson is in Evergreen
- Modify: `packages/server/fixtures/screens/study-program-home.ts` (themed lessons), `poll-activity.ts` (a styled poll)
- Create or modify: `packages/server/fixtures/screens/write-activity.ts`
- Modify: `packages/server/fixtures/study-content.ts` (the layer that owns MakeReady-org media)
- Modify: `docs/features/lesson-theme-picker/MANIFEST.md`
- Test: `packages/server/fixtures/__tests__/lesson-theme.db.test.ts`

**Interfaces:**
- Consumes: `coverDocumentForLessonTheme`, `getLessonTheme` (Tasks 3, 7); `STOCK_BACKGROUND_KEYS`, `STOCK_IDS`, `listStock`, `findStockBackground` (Task 2)
- Produces: on a fixtures database — nine active MakeReady-org Backgrounds, one per `STOCK_BACKGROUND_KEYS` value; the screen `lesson-theme-sheet` with a `full` scenario, exporting `LESSON_THEME_SHEET_PROGRAM_ID`; themed lessons on `study-program-home` `full`; a poll and a write page carrying `style` and `lessonTheme`

**Behaviour:**
- nine stock Backgrounds are upserted by `collectionKey` under the MakeReady org with images from `fixtures/images.ts` (D50)
- **build-time risk (F12):** a fixtures database has no stock Backgrounds today. If the walk environment cannot draw these images, say so in your report — the photo half of walk step 10 is then owed to the owner's walk
- `lesson-theme-sheet` `full`: one program, three lessons, the last in `evergreen` with its cover from `coverDocumentForLessonTheme` and the `river` Background (D30)
- `study-program-home` `full`: two lessons gain `evergreen` and `morning-prayer`, covers written the same way; one stays null (D30)
- the styled poll: ground `#2D5A50`, `style { ink '#F3EAD6', accent '#C9A96A', font 'classic' }`, `lessonTheme 'evergreen'`; the styled write page: `#1A2E25`, same `style` and marker (D30)

**Tests:**
- `the themed fixtures: stock photos, the sheet's program, the styled pages` (D30, D50)

```ts
it("the themed fixtures: stock photos, the sheet's program, the styled pages", async () => {
  expect((await listStock()).map((s) => s.id)).toEqual(STOCK_IDS)
  const sheet = await prisma.lesson.findMany({ where: { programId: LESSON_THEME_SHEET_PROGRAM_ID }, orderBy: { position: 'asc' } })
  expect(sheet.map((l) => l.theme)).toEqual([null, null, 'evergreen'])
  const cover = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersion: { lessonId: sheet[2].id }, kind: 'cover' } })
  const river = await findStockBackground('river')
  expect(cover.document).toEqual(coverDocumentForLessonTheme({ theme: getLessonTheme('evergreen')!, mediaId: river!.id, title: (cover.document as any).fallback.title }))
  for (const [kind, ground] of [['poll', '#2D5A50'], ['write', '#1A2E25']] as const) {
    const page = await prisma.contentActivity.findFirstOrThrow({ where: { kind, document: { path: ['lessonTheme'], equals: 'evergreen' } } })
    expect(page.document).toMatchObject({ background: { color: ground }, style: { ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' } })
  }
})
```

- [ ] **Step 1: Write the listed tests** — set up as `activities-screens.db.test.ts` is
- [ ] **Step 2: Run `npx vitest run fixtures/__tests__/lesson-theme.db.test.ts` from `packages/server`, watch them fail**
- [ ] **Step 3: Seed the nine stock Backgrounds; write `lesson-theme-sheet.ts`; add the themed lessons and the two styled pages; register the screens; then record the freeze — `node "$BUILDER_DIR/scripts/advance.mjs" docs/features/lesson-theme-picker --set "contract=frozen <YYYY-MM-DD>"`, no `--commit`: it rides in this task's commit**
- [ ] **Step 4: Run again, with `npx vitest run fixtures`, `npx tsc --noEmit -p fixtures` and `npx tsc --noEmit`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): fixtures for themed lessons; the contract is frozen`

### Task 9: d2m — the catalogue's lesson lists, the new covers and their drawings
App: iphone
Phase: 3
Recipe: d2m-channel; main context only — never edit `packages/iphone/MakeReadyUI/` by hand
Decisions: D17, D21, D29, D32, D33, D39, D46

**Files:**
- Create: `docs/features/lesson-theme-picker/d2m-catalogue.md` — the request reference
- Modify (through d2m): `packages/iphone/MakeReadyUI/DesignCatalogue.swift:24-68,229-350`, `TextTheme.swift:124`, `FlowThemeStyle.swift:136-146`, `CoverPage.swift:350-362,1444-1449`, `LineArtLibrary.swift:19-90`
- Test: `packages/iphone/MakeReadyCaptureTests/DesignCatalogueTests.swift`, `LineArtDesignTests.swift`

**Interfaces:**
- Consumes: the frozen `GET /api/design-catalogue` shape (SPEC §Contract); the server's `data/design-catalogue.json` and `data/line-art.json` as test inputs
- Produces (asked of d2m; later tasks use what lands, adjusting only names):
  - `DesignCatalogue.lessonThemes`, `lessonTextThemes`, `lessonBibleThemes` — **required** when decoding, empty by default in the memberwise init and in `builtIn`
  - `LessonThemeEntry` — `id`, `name`, `group`, `look`, `purpose` (wire key `for`), `tags` (`topic`, `season`, `use`), `palette` (`base`, `ink`, `accent`, `font`), `cover` (`design`, optional `stockId` and `tone`), `text`, `bible`, `poll.ground`, `write.ground`, `youtube.ground`
  - `DesignCatalogue.lessonTheme(_:)` — an optional id → the entry or nil
  - `TextTheme.named(_:in:)`, `BibleTheme.named(_:in:)` — unchanged signatures; each also searches the lesson list of its own kind
  - `CoverDesignEntry.block` (optional: `top`, `align`, optional `right`) and `lineArtMore` (optional drawings)
  - `LineArtLibrary.drawings` gains `chalice`, `wheat`, `spring`, `lighthouse`, `crook`, `hills`, `anchor`, `oillamp`, `cairn`, `dove`, `rainbow`
  - `DesignCatalogueTests.servedCatalogue()` — a static test helper: the server's committed catalogue, decoded

**Behaviour:**
- **build-time risk (F9):** which lane each file takes is d2m's answer — `check_project_change` per subject, then follow it
- a catalogue JSON without the three lists fails to decode (D46)
- each `named` searches only its own kind's lesson list — text and Bible share `lt-` ids (D17)
- a cover with `block` places its title block from it, in the proof's 393-wide units scaled as `CoverPage` scales its per-id table; without one the table is used (D32)
- `lineArtMore` is drawn after `lineArt`; a cover naming a drawing the library lacks is not drawable (D33)
- the ten new covers are drawable, so listed in every cover Theme sheet after the 24; each new bundled drawing equals its `data/line-art.json` entry — the existing `testTheBundledDrawingsAreTheLibraryFiles` grows its key set by the eleven new keys (D21, F3)

**Tests:**
- `testTheServedCatalogueDecodesItsLessonLists` (D17, D21, D32, D33)

```swift
static func servedCatalogue() throws -> DesignCatalogue {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../server/data/design-catalogue.json")
    var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    object["version"] = "test"
    return try JSONDecoder().decode(DesignCatalogue.self, from: JSONSerialization.data(withJSONObject: object))
}

func testTheServedCatalogueDecodesItsLessonLists() throws {
    let catalogue = try Self.servedCatalogue()
    XCTAssertEqual([catalogue.lessonThemes.count, catalogue.lessonTextThemes.count, catalogue.lessonBibleThemes.count], [100, 100, 100])
    let evergreen = try XCTUnwrap(catalogue.lessonTheme("evergreen"))
    XCTAssertEqual([evergreen.name, evergreen.group, evergreen.look, evergreen.purpose], ["Evergreen", "Church year", "dark", "Advent, steady faith, Psalm 1"])
    XCTAssertEqual([evergreen.cover.design, evergreen.cover.stockId, evergreen.cover.tone], ["evergreen", "river", nil])
    XCTAssertEqual([evergreen.text, evergreen.bible, evergreen.poll.ground, evergreen.write.ground, evergreen.youtube.ground],
                   ["lt-evergreen", "lt-evergreen", "#2D5A50", "#1A2E25", "#1F3B2F"])
    XCTAssertEqual(catalogue.drawableCoverDesigns.count, 34)
    let shepherd = try XCTUnwrap(catalogue.coverDesigns.first { $0.id == "shepherd" })
    XCTAssertEqual(shepherd.block?.top, 400); XCTAssertEqual(shepherd.block?.align, "left"); XCTAssertEqual(shepherd.block?.right, 120)
    XCTAssertEqual(shepherd.lineArtMore?.map(\.artKey), ["hills"])
    XCTAssertNil(catalogue.coverDesigns.first { $0.id == "northstar" }?.block)
}
```

- `testAnLtIdIsFoundPerKindAndAnOldShapeDoesNotDecode` (D17, D39, D46)

```swift
func testAnLtIdIsFoundPerKindAndAnOldShapeDoesNotDecode() throws {
    let catalogue = try Self.servedCatalogue()
    XCTAssertEqual(TextTheme.named("lt-evergreen", in: catalogue)?.id, "lt-evergreen")
    XCTAssertEqual(BibleTheme.named("lt-evergreen", in: catalogue)?.id, "lt-evergreen")
    let old = #"{"version":"v","textThemes":[],"bibleThemes":[],"coverDesigns":[]}"#
    XCTAssertThrowsError(try JSONDecoder().decode(DesignCatalogue.self, from: Data(old.utf8)))
}
```

- [ ] **Step 1: Write and commit `d2m-catalogue.md`** — Interfaces and Behaviour above, the SPEC text of this task's Decisions, the contract row, and a render asked for each new cover
- [ ] **Step 2: `check_project_change` per subject (catalogue decoding, `TextTheme`, `FlowThemeStyle`, C-173 `CoverPage`, `LineArtLibrary`), then the lane it gives (`references`: the doc and `SPEC.md` on this branch)**
- [ ] **Step 3: Settle every handback from the SPEC**; approve a held render when it matches that cover's proof render in `.builder/lesson-theme-picker/renders/`; on `timedOut` wait again
- [ ] **Step 4: Write the listed tests against what landed (adjust names only); run via `iphone-xctest` and `swiftlint` from `packages/iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the phone decodes lesson themes and draws the ten new covers`

### Task 10: d2m — poll, write and YouTube pages draw their ground and style
App: iphone
Phase: 3
Recipe: d2m-channel; main context only — never edit `packages/iphone/MakeReadyUI/` by hand
Decisions: D29, D43, D44

**Files:**
- Create: `docs/features/lesson-theme-picker/d2m-pages.md` — the request reference
- Modify (through d2m): `packages/iphone/MakeReadyUI/Screens/Activities/PollActivityScreen.swift`, `WriteActivityScreen.swift:61`, `YoutubeActivityScreen.swift:67`; `PollActivityView`, `WriteActivityView`, `PollZeroState` (C-162); the poll, write and YouTube slots of `ActivitiesPlayerScreen`
- Test: `packages/iphone/MakeReadyCaptureTests/ActivityPageStyleTests.swift`

**Interfaces:**
- Produces (asked of d2m):
  - `ActivityPageStyle` — a public `Equatable` value in `MakeReadyUI`: `ink`, `accent` (hex strings), `font` (`serif`, `classic`, `display`, `mono` or `sans`); `ActivityPageStyle.tone(onGround:)` — a hex → `.light` or `.dark` text, whichever contrasts more (WCAG relative luminance); an unreadable hex is `.light`
  - `PollActivityScreen.State` and `WriteActivityScreen.State` gain `ground` (optional hex) and `style` (optional `ActivityPageStyle`), default nil; `YoutubeActivityScreen.State` gains `ground`
  - the same inputs on `PollActivityView`, `WriteActivityView`, `PollZeroState` and the player's poll, write and YouTube slots

**Behaviour:**
- the page ground is `ground` when set and `Token.backgroundAlt` when nil — in the editor, Preview, the player and the zero state (D44)
- drawn only when `style` is set, from the proof (`lesson-themes-proof.html:551-561`): poll question, option title, write title and typed text — ink, theme font; descriptions — ink at 80%; poll hint — ink at 55%, UI font; unselected ring — ink at 55%; a selected option — ring in ink with a 12 pt accent dot; under each option a 1 pt divider, ink at 14%; the write caret (drawn and native) — accent; placeholder — ink at 50% (D43)
- a page with no `style` draws its text exactly as today, with no dividers (D43)
- text with no `style` over a `ground` — the YouTube title and channel — takes light or dark by `tone(onGround:)` (D44)
- placement, swipe, scroll, the chips rail, Done and tap-to-edit are untouched (house rule)

**Tests:**
- `testToneFollowsTheGroundAndStatesDefaultToTodaysLook` (D43, D44)

```swift
func testToneFollowsTheGroundAndStatesDefaultToTodaysLook() {
    XCTAssertEqual(ActivityPageStyle.tone(onGround: "#DCEEF2"), .dark)
    XCTAssertEqual(ActivityPageStyle.tone(onGround: "#1F3B2F"), .light)
    XCTAssertEqual(ActivityPageStyle.tone(onGround: "not a colour"), .light)
    var poll = PollActivityScreen.State(question: "Q", description: "", choice: "one", answers: ["A", "B"])
    XCTAssertNil(poll.ground); XCTAssertNil(poll.style)
    poll.ground = "#2D5A50"; poll.style = ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic")
    XCTAssertEqual(poll.style, ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic"))
}
```

- [ ] **Step 1: Write and commit `d2m-pages.md`** — Interfaces and Behaviour, the SPEC text of D43 and D44, and the renders asked for: poll and write, each unstyled, in Evergreen (`#2D5A50` / `#1A2E25`, ink `#F3EAD6`, accent `#C9A96A`, `classic`); YouTube on `#1F3B2F` and `#DCEEF2`
- [ ] **Step 2: `check_project_change` for C-162, the three screens and the player (F9), then the lane each gives**
- [ ] **Step 3: Settle every handback from the SPEC**; approve a held render when the unstyled one equals today's capture and the styled ones match the proof's renders for those themes; on `timedOut` wait again
- [ ] **Step 4: Write the listed tests against what landed (adjust names only); run via `iphone-xctest` and `swiftlint` from `packages/iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): poll, write and YouTube pages draw their ground and style`

### Task 11: d2m — the Lesson theme sheet screen and the lesson card's label
App: iphone
Phase: 3
Recipe: d2m-channel; main context only — never edit `packages/iphone/MakeReadyUI/` by hand
Decisions: D2, D3, D4, D13, D25, D27, D29, D47, D48, D49

**Files:**
- Create: `docs/features/lesson-theme-picker/d2m-sheet.md` — the screen's requirements
- Create (by d2m): `packages/iphone/MakeReadyUI/Screens/Programs/LessonThemeSheetScreen.swift`, its fixture and `ViewRegistry` case
- Modify (through d2m): `packages/iphone/MakeReadyUI/LessonCard.swift:35-78` (C-063); `packages/iphone/MakeReadyUI/Screens/Programs/StudyProgramHomeScreen.swift:100,391`
- Test: `packages/iphone/MakeReadyCaptureTests/LessonThemeSheetScreenTests.swift`

**Interfaces:**
- Consumes: `SearchFilterHeader` (C-131), `FilterChip` (C-035), `FilterMenuOverlay` (C-036); Figma `nVva9a2WvYmcWQo6zlHupO` frames `4953:13415`, `4953:13634`, flow `4940:12313`
- Produces (asked of d2m):
  - `LessonThemeSheetScreen<Page: View>` — `init(state:onQuery:onChip:onMark:onSelect:onCancel:onRetry:menu:page:)`: `onChip` takes `"group"`, `"look"` or `"tags"`; `onMark` a row id; `menu` a view builder drawn over the screen's content, inside the sheet's layer; `page` a view builder taking a row id and a kind (`"cover"`, `"text"`, `"bible"`, `"poll"`, `"write"`)
  - `LessonThemeSheetScreen.State` — `query`; `groupLabel`, `lookLabel`, `tagsLabel` (nil = the chip at rest); `rows` (`id`, `title`, `subtitle`); `markedID`; `scrollTo` (optional); `loadFailed`; `emptyMessage` (optional)
  - `LessonThemeSheetScreen.noneID` — `"lesson-theme-none"`, the *None* row's id
  - `LessonCard.themeName`, `themeColor` (optional, default nil); `StudyProgramHomeScreen.State.lessonThemeNames`, `lessonThemeColors` — parallel to `lessonTitles`, `""` = no label

**Behaviour:**
- the sheet is D2's, on Figma `4953:13415` / `4953:13634`: its own header (C-174's is private), `SearchFilterHeader`, then a lazily built list — *None* first, then a row per `rows` entry with a horizontally swipeable row of five pages labelled Cover · Text · Bible · Poll · Write, drawn by `page` (D2, D3, D27)
- a tap on a row calls `onMark`; Select is always enabled (D4)
- `loadFailed`: under *None*, a row "Themes couldn't load" with **Retry**; `emptyMessage` with no rows: the message under *None* (D47, D25)
- accessibility identifiers `lesson-theme-<id>`, `lesson-theme-none`, `lesson-theme-select`, `lesson-theme-cancel`, `lesson-theme-chip-group`, `-look`, `-tags` (D29)
- **build-time risk (F10):** a filter menu must appear over the sheet although the overlay host shows one overlay — prove the `menu` slot with a d2m capture holding an open `FilterMenuOverlay` (D48)
- the card label (Figma `4946:12772`): a dot in `themeColor` and `themeName` under the title; none when nil (D13, D49)

**Tests:**
- `testTheSheetStateAndTheNoneRow` (D3, D29)

```swift
func testTheSheetStateAndTheNoneRow() {
    XCTAssertEqual(LessonThemeSheetScreen<EmptyView>.noneID, "lesson-theme-none")
    let state = LessonThemeSheetScreen<EmptyView>.State(
        query: "", groupLabel: nil, lookLabel: "Dark", tagsLabel: "advent +1", rows: [.init(id: "evergreen", title: "Evergreen", subtitle: "Church year · Advent")],
        markedID: "evergreen", scrollTo: "evergreen", loadFailed: false, emptyMessage: nil)
    XCTAssertEqual([state.rows[0].id, state.markedID], ["evergreen", "evergreen"])
}
```

- [ ] **Step 1: Write and commit `d2m-sheet.md`** — Interfaces and Behaviour above, the SPEC text of this task's Decisions, the Figma ids, and the captures asked for (fixture `lesson-theme-sheet`): at rest with Evergreen marked, no match, `loadFailed`, a row swiped to Poll, a filter menu open (F10)
- [ ] **Step 2: `request_project_change` — `subject: "new:lesson-theme-sheet"`, a `screen` block naming the doc as requirements and the two frames, `references`: the doc and `SPEC.md` on this branch — then `wait_project_change`; `check_project_change` for C-063 and `study-program-home`, then its lane**
- [ ] **Step 3: Settle every handback from the SPEC**; approve a held render when it matches frames `4953:13415`/`4953:13634` (an open question is answered from them) and the menu capture shows the menu above the rows; on `timedOut` wait again
- [ ] **Step 4: Write the listed tests against what landed (adjust names only); run via `iphone-xctest` and `swiftlint` from `packages/iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the Lesson theme sheet screen and the lesson card label`

### Task 12: The lesson's theme in state — the model, the version read, Add lesson, the stale cache
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D14, D40, D46

**Files:**
- Modify: `packages/iphone/MakeReady/State/Models/StudyModels.swift:290-350`, `packages/iphone/MakeReady/State/Models/ContentActivityModels.swift:150-154`, `packages/iphone/MakeReady/State/AppState.swift` (`:1122` clears it), `packages/iphone/MakeReady/State/Actions/ActivityActions.swift`, `packages/iphone/MakeReady/State/Actions/ProgramActions+Lessons.swift:80-103`, `packages/iphone/MakeReady/State/Persistence/DesignCatalogueCache.swift:23-40`
- Test: `packages/iphone/MakeReadyCaptureTests/ProgramActionsTests.swift`, `DesignCatalogueCacheTests.swift`

**Interfaces:**
- Consumes: the catalogue with required lesson lists (Task 9); the frozen lesson payload, version read and Add lesson body (SPEC §Contract)
- Produces: `Lesson.theme` — optional, in `==`, `CodingKeys`, the decode (`decodeIfPresent`) and encode; `LessonVersionPayload.lessonTheme` — optional; `AppState.versionLessonThemes` — version id → theme id; `AppState.lessonThemeId(forLesson:versionId:)` — the version's recorded theme, else the lesson's from `lessons`, else nil; `ProgramActions.addLesson(programId:theme:)` — `theme` defaults to nil; `Lesson.fixture(id:position:theme:)` — a test helper

**Behaviour:**
- `Lesson` decodes with `theme`, with null and without the key; `theme` counts in `==`; the disk cache round-trips it (D14)
- `addLesson` posts `{"theme": "<id>"}` given a theme and an empty body otherwise — never `"theme": null` (D14)
- every version payload applied sets `versionLessonThemes[version.id]`, removing the key when `lessonTheme` is nil; the lookup reads it before `lessons` (D40)
- a cached catalogue that fails to decode is deleted and read as no cache, so the next load refetches (D46)

**Tests:**
- `testALessonCarriesItsThemeAndAddLessonPostsIt` (D14)

```swift
private func lessonJSON(_ extra: String) -> String {
    #"{"id":"l9","programId":"p1","position":4,"dayNumber":4,"title":null,"activities":[],"createdAt":"2026-12-17T00:00:00Z","updatedAt":"2026-12-17T00:00:00Z""# + extra + "}"
}

func testALessonCarriesItsThemeAndAddLessonPostsIt() async throws {
    let decode = { (extra: String) in try JSONDecoder.apiDecoder.decode(Lesson.self, from: Data(self.lessonJSON(extra).utf8)) }
    XCTAssertEqual(try decode(#","theme":"evergreen""#).theme, "evergreen")
    XCTAssertNil(try decode(#","theme":null"#).theme); XCTAssertNil(try decode("").theme)
    api.stub("POST", "/api/programs/p1/lessons", json: #"{"success":true,"lesson":"# + lessonJSON(#","theme":"evergreen""#) + #","media":{}}"#)
    _ = try await actions.addLesson(programId: "p1", theme: "evergreen")
    XCTAssertEqual(state.lessons["l9"]?.theme, "evergreen")
    XCTAssertEqual(api.recordedCalls(method: "POST").last?.body?["theme"] as? String, "evergreen")
    _ = try await actions.addLesson(programId: "p1")
    XCTAssertEqual(api.recordedCalls(method: "POST").last?.body?.isEmpty, true)
}
```

- `testAVersionReadRecordsItsLessonsThemeAndAnOldCacheIsDeleted` — the cache half in `DesignCatalogueCacheTests.swift` (D40, D46)

```swift
func testAVersionReadRecordsItsLessonsThemeAndAnOldCacheIsDeleted() async throws {
    let version = #"{"id":"v1","lessonId":"l1","enrollmentId":null,"number":1,"status":"DRAFT","title":null,"estimatedSeconds":0,"publishedAt":null}"#
    api.stub("GET", "/api/lesson-versions/v1", json: #"{"version":"# + version + #","activities":[],"media":{},"lessonTheme":"evergreen"}"#)
    try await ActivityActions(api: api, state: state).loadVersion(id: "v1")
    XCTAssertEqual(state.lessonThemeId(forLesson: "l1", versionId: "v1"), "evergreen")
    state.lessons.upsert(.fixture(id: "l2", position: 1, theme: "garden"))
    XCTAssertEqual(state.lessonThemeId(forLesson: "l2", versionId: nil), "garden")
    api.stub("GET", "/api/lesson-versions/v1", json: #"{"version":"# + version + #","activities":[],"media":{}}"#)
    try await ActivityActions(api: api, state: state).loadVersion(id: "v1")
    XCTAssertNil(state.versionLessonThemes["v1"])
    try Data(#"{"version":"etag-1","textThemes":[],"bibleThemes":[],"coverDesigns":[]}"#.utf8).write(to: cache.fileURL)
    XCTAssertNil(cache.load()); XCTAssertFalse(FileManager.default.fileExists(atPath: cache.fileURL.path))
}
```

- [ ] **Step 1: Write the listed tests** — where `StubAPIClient`'s recorded body or the cache's file URL is named differently, use the file's own names
- [ ] **Step 2: Run via `iphone-xctest` (`ProgramActionsTests`, `DesignCatalogueCacheTests`), watch them fail**
- [ ] **Step 3: Implement to the Interfaces and Behaviour above**
- [ ] **Step 4: Run again; `swiftlint` from `packages/iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the lesson's theme in state, on the version read and on Add lesson`

### Task 13: Poll, write and YouTube pages keep their style and draw their ground
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D20, D44, D45

**Files:**
- Modify: `packages/iphone/MakeReady/State/Models/ActivityDocument.swift:488-560`; `packages/iphone/MakeReady/UI2/Containers/Programs/PollEditorContainer.swift:85-91,146-155`, `WriteEditorContainer.swift:128-141`, `YoutubeEditorContainer.swift:198`; `packages/iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:105-108,192-210`; `packages/iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:659-682` (`hostedPage`), the player's mapper, `ActivityThumbnail.swift:200-240`
- Test: `packages/iphone/MakeReadyCaptureTests/ActivityDocumentTests.swift`, the three editor container test files, `ActivitiesEditorMapperTests.swift`

**Interfaces:**
- Consumes: `ActivityPageStyle` and the `ground`/`style` inputs on the poll, write and YouTube screens and player slots (Task 10)
- Produces: `ActivityDocument.pageStyle` — the document's `style` as an optional `ActivityPageStyle` (nil unless all three fields are there); `ActivityDocument.lessonTheme` — optional string; `ActivityDocument.poll(_:background:previous:)` and `.write(_:background:previous:)` — `previous` an optional document defaulting to nil; `ActivitiesEditorMapper.toolbarTone(forKind:background:in:)` — a kind, an optional `ActivityBackground` and the catalogue → the tone

**Behaviour:**
- a builder given `previous` writes what it builds today and carries every other top-level key of `previous`; without it, exactly today's document (D45)
- the poll, write and YouTube editors save through the document they opened, keeping its `background.color` (D45, D20)
- the editor page, Preview, the player and the thumbnails pass `background.color` as `ground` and, for poll and write, `pageStyle` as `style` (D44)
- the editor header and chips rail take their tone from the ground for `poll`, `write` and `youtube` (D44)

**Tests:**
- `testASaveKeepsTheStyleTheMarkerAndTheGround` — and one test per editor test file asserting the same after an edit, on its save seam (D44, D45)

```swift
func testASaveKeepsTheStyleTheMarkerAndTheGround() {
    let opened = ActivityDocument.poll(.empty, background: "#2D5A50").updating { raw in
        raw[path: ["style"]] = .object(["ink": .string("#F3EAD6"), "accent": .string("#C9A96A"), "font": .string("classic")])
        raw[path: ["lessonTheme"]] = .string("evergreen")
    }
    var content = PollContent.empty
    content.question = "Where did you notice God this week?"
    let saved = ActivityDocument.poll(content, background: opened.background.color, previous: opened)
    XCTAssertEqual(saved.pageStyle, ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic"))
    XCTAssertEqual([saved.lessonTheme, saved.background.color], ["evergreen", "#2D5A50"])
    XCTAssertNil(ActivityDocument.poll(content, background: "#2D5A50", previous: nil).raw[path: ["style"]])
    XCTAssertEqual(ActivityDocument.write(.empty, background: "#1A2E25", previous: opened).pageStyle?.ink, "#F3EAD6")
    XCTAssertEqual(ActivityDocument.youtube(videoId: "abc", startSeconds: 5, previous: opened, background: "#1F3B2F", videoTitle: "T").lessonTheme, "evergreen")
    XCTAssertNil(opened.updating { $0[path: ["style"]] = .object(["ink": .string("#FFFFFF")]) }.pageStyle)
    let pale = ActivityDocument.poll(.empty, background: "#EBE7C6").background
    for kind in ["poll", "write", "youtube"] { XCTAssertEqual(ActivitiesEditorMapper.toolbarTone(forKind: kind, background: pale, in: .builtIn), .dark, kind) }
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Interfaces and Behaviour above**
- [ ] **Step 4: Run again with `ActivityThumbnailTests`; `swiftlint` from `packages/iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): poll, write and YouTube pages keep their lesson look through saves`

### Task 14: New pages take the lesson's theme
App: iphone
Phase: 4
Recipe: /ios-error-surface
Decisions: D6, D16, D19, D31, D36, D38, D39, D40

**Files:**
- Create: `packages/iphone/MakeReady/UI2/Containers/Programs/LessonThemeCreation.swift` — the one themed-creation helper
- Modify: `packages/iphone/MakeReady/UI2/Containers/Programs/ActivityNewContainer.swift:160-214,309-337`; `packages/iphone/MakeReady/UI2/Containers/Bible/BibleSave.swift:33-41` and its callers; `packages/iphone/MakeReady/UI2/Containers/Programs/LessonTitleEditContainer.swift:112-125`, `LessonTitleEditModel.swift:178-196`
- Test: `packages/iphone/MakeReadyCaptureTests/LessonThemeCreationTests.swift`, `ActivityNewContainerTests.swift`, `BibleSaveTests.swift`, `LessonTitleEditModelTests.swift`

**Interfaces:**
- Consumes: Task 9's catalogue (`lessonTheme(_:)`, `LessonThemeEntry`, the `named` lookups, `servedCatalogue()`); `AppState.lessonThemeId(forLesson:versionId:)` (Task 12); `pageStyle`, `lessonTheme` (Task 13); `TextThemeDocument.apply(_:to:stock:measure:in:)`, `BibleTheming.apply(_:to:stock:in:)`, `MediaActions().loadStockPhotos()`
- Produces: `LessonThemeCreation.themed(_:kind:theme:stock:in:)` — a starter document, its kind, an optional `LessonThemeEntry`, the stock photos and the catalogue → the document to post; `LessonThemeCreation.cover(theme:stock:in:)`; `LessonThemeCreation.Context` (`theme`, `stock`, `catalogue`; `themed(_:kind:)`, `cover()`); `LessonThemeCreation.context(lessonId:versionId:)` — async; `ActivityNewContainer.Actions.themeContext` — lesson id and version id → a `Context`; live = `LessonThemeCreation.context`, default unthemed

**Behaviour:**
- a nil theme returns the starter untouched; video and other kinds are untouched (D6, D39)
- text → `TextThemeDocument.apply` with `TextTheme.named(theme.text)`; Bible → `BibleTheming.apply` with `BibleTheme.named(theme.bible)`, wherever `BibleSave.plan(new:…)` is called (D6, D16)
- poll, write → the theme's ground for the kind and `style` from the palette; YouTube → `theme.youtube.ground` (D6)
- every themed document carries `lessonTheme` (D19)
- a text or Bible entry whose photo is not in `stock` keeps its theme on `background` = `{ color: theme.palette.base }` (D36)
- the cover is `ActivityDocument.cover()` with the theme's design and marker and D31's background: a solid design, or a photo not found → `{ color: tone ?? palette.base }`; else the image on `#1C1C1E` with wash `{ tone, 0.78 }`, or the design's own wash without a tone (D31, D36)
- `context` resolves the theme with the version id the page is posted to and loads stock photos when needed and none are in state; a failed load is logged console-only (D40, D36)
- the Edit lesson cover toggle creates the themed cover for a known theme (D38)

**Tests:**
- `testEachKindTakesTheThemesPiece` (D6, D19, D36, D39)

```swift
private let river = StockPhoto(id: "river", mediaId: "m-river", url: "u", thumbnailUrl: nil, width: 1320, height: 2868)

func testEachKindTakesTheThemesPiece() throws {
    let cat = try DesignCatalogueTests.servedCatalogue(); let theme = try XCTUnwrap(cat.lessonTheme("evergreen"))
    let make = { (doc: ActivityDocument, kind: String) in LessonThemeCreation.themed(doc, kind: kind, theme: theme, stock: [self.river], in: cat) }
    let poll = make(ActivityNewContainer.pollDocument(), "poll"), write = make(ActivityNewContainer.writeDocument(), "write")
    XCTAssertEqual([poll.background.color, write.background.color], ["#2D5A50", "#1A2E25"])
    XCTAssertEqual(poll.pageStyle, ActivityPageStyle(ink: "#F3EAD6", accent: "#C9A96A", font: "classic")); XCTAssertEqual(write.pageStyle, poll.pageStyle)
    let youtube = make(ActivityNewContainer.youtubeDocument(), "youtube")
    XCTAssertEqual(youtube.background.color, "#1F3B2F"); XCTAssertNil(youtube.pageStyle)
    let text = make(ActivityNewContainer.textDocument(title: "T"), "text")
    XCTAssertEqual(text.themeId, "lt-evergreen"); XCTAssertEqual(text.raw[path: ["background", "image", "mediaId"]], .string("m-river"))
    let bible = make(newBibleDocument(), "bible")          // the document `BibleSaveTests` builds for a new pick
    XCTAssertEqual([bible.themeId, bible.background.color], ["lt-evergreen", "#1F432C"])
    for doc in [poll, write, youtube, text, bible] { XCTAssertEqual(doc.lessonTheme, "evergreen") }
    let video = ActivityDocument(raw: .object(["schemaVersion": .number(1), "kind": .string("video")]))
    XCTAssertEqual(make(video, "video"), video)
    XCTAssertEqual(LessonThemeCreation.themed(poll, kind: "poll", theme: nil, stock: [], in: cat), poll)
    let noPhoto = LessonThemeCreation.themed(ActivityNewContainer.textDocument(title: "T"), kind: "text", theme: theme, stock: [], in: cat)
    XCTAssertEqual(noPhoto.raw[path: ["background"]], .object(["color": .string("#1F3B2F")])); XCTAssertEqual(noPhoto.themeId, "lt-evergreen")
}
```

- `testTheThemedCoverAndTheCreateSeam` — the seam half in `ActivityNewContainerTests.swift`; `BibleSaveTests.swift` and `LessonTitleEditModelTests.swift` each gain one test that a themed context makes the posted document (the toggle's: `context.cover()`) carry `lessonTheme` `evergreen` (D16, D31, D36, D38, D40)

```swift
func testTheThemedCoverAndTheCreateSeam() async throws {
    let cat = try DesignCatalogueTests.servedCatalogue()
    let cover = { (id: String, stock: [StockPhoto]) in LessonThemeCreation.cover(theme: cat.lessonTheme(id)!, stock: stock, in: cat) }
    let solid = { (hex: String) in JSONValue.object(["color": .string(hex)]) }
    XCTAssertEqual(cover("garden", []).raw[path: ["background"]], solid("#1A3A2C"))             // vine: solid, toned
    XCTAssertEqual(cover("evergreen", []).raw[path: ["background"]], solid("#1F3B2F"))          // photo not found
    let evergreen = cover("evergreen", [river])
    XCTAssertEqual(evergreen.raw[path: ["background", "wash"]], .object(["color": .string("#16402C"), "opacity": .number(0.8)]))
    var posted: ActivityDocument?; var asked: [String] = []
    var actions = ActivityNewContainer.Actions(draftVersionId: { _ in "ver1" }, create: { _, _, _, doc in posted = doc; return "a1" })
    actions.themeContext = { lessonId, versionId in asked = [lessonId, versionId]; return .init(theme: cat.lessonTheme("evergreen"), stock: [], catalogue: cat) }
    await ActivityNewContainer.Model(lessonId: "l1", actions: actions, navigator: RecordingNavigator(), report: { _ in XCTFail("reported") }).selectPoll()
    XCTAssertEqual(asked, ["l1", "ver1"]); XCTAssertEqual([posted?.lessonTheme, posted?.background.color], ["evergreen", "#2D5A50"])
}
```

- [ ] **Step 1: Write the listed tests** — with the tile method name the model has for the poll tile; new test files join the `MakeReadyCaptureTests` target
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement `LessonThemeCreation` (read `/ios-error-surface` for the stock-load failure) and call it at the three create seams; `BibleSave.plan` stays pure — the context is passed in**
- [ ] **Step 4: Run again; `swiftlint` from `packages/iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): new pages take the lesson's theme`

### Task 15: A page's Theme sheet opens on the lesson's own card
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D7, D39, D40, D42

**Files:**
- Modify: `packages/iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:296-374,2740-2775,3005-3110,3170-3270`
- Modify: `packages/iphone/MakeReady/UI2/Containers/Programs/CoverEditModel.swift:72-103`
- Test: `packages/iphone/MakeReadyCaptureTests/LessonThemeCardTests.swift`, `CoverEditModelTests.swift`

**Interfaces:**
- Consumes: `LessonThemeCreation.themed`, `.cover` (Task 14); `AppState.lessonThemeId(forLesson:versionId:)` (Task 12); the catalogue (Task 9)
- Produces: `ActivitiesEditorContainer.lessonThemeItemID` — `"lesson-theme"`; `coverDesignSheetItems(_:lessonTheme:)`, `textThemeSheetItems(_:lessonTheme:)`, `bibleThemeSheetItems(_:lessonTheme:)` — the catalogue and an optional `LessonThemeEntry` → the items (internal statics); `ActivitiesEditorContainer.lessonCardIsChecked(document:kind:theme:)` — pure; `CoverEditModel.applyLessonTheme(_:stock:)` — a `LessonThemeEntry` and the stock photos

**Behaviour:**
- with a known lesson theme each sheet lists one extra first card, id `lesson-theme`, titled with the theme's name, drawing the lesson's piece; then today's entries; with none, today's list (D7, D39)
- the id is synthetic, so the card dictionary (`:2773`) never sees a duplicate (D42)
- checked when — text, Bible: the stored theme id is `lt-<theme id>`; cover: the page's `lessonTheme` is the lesson's theme and its design is the theme's `cover.design` (D42)
- picking it re-applies the lesson's piece (the cover in full: design, photo, tone, marker); any other card clears `lessonTheme` on a cover and leaves it on text and Bible pages (D42)
- the lesson's theme is read with the editor's lesson id and version id (D40)

**Tests:**
- `testTheLessonsCardLeadsEachSheetOnlyInAThemedLesson` (D7, D39, D42)

```swift
func testTheLessonsCardLeadsEachSheetOnlyInAThemedLesson() throws {
    let cat = try DesignCatalogueTests.servedCatalogue(); let theme = cat.lessonTheme("evergreen")
    let text = ActivitiesEditorContainer.textThemeSheetItems(cat, lessonTheme: theme)
    XCTAssertEqual(text.prefix(2).map(\.id), ["lesson-theme", ActivitiesEditorContainer.blankSlateItemID]); XCTAssertEqual(text.first?.title, "Evergreen")
    XCTAssertEqual(text.dropFirst().map(\.id), ActivitiesEditorContainer.textThemeSheetItems(cat, lessonTheme: nil).map(\.id))
    let bible = ActivitiesEditorContainer.bibleThemeSheetItems(cat, lessonTheme: theme)
    let cover = ActivitiesEditorContainer.coverDesignSheetItems(cat, lessonTheme: theme)
    XCTAssertEqual([bible.first?.id, cover.first?.id], ["lesson-theme", "lesson-theme"]); XCTAssertEqual(cover.count, 35)
    for ids in [text.map(\.id), bible.map(\.id), cover.map(\.id)] { XCTAssertEqual(Set(ids).count, ids.count) }
}
```

- `testTheCardIsCheckedOnlyWhileThePageHasTheLessonsPiece` (D42)

```swift
func testTheCardIsCheckedOnlyWhileThePageHasTheLessonsPiece() throws {
    let cat = try DesignCatalogueTests.servedCatalogue(); let theme = try XCTUnwrap(cat.lessonTheme("evergreen"))
    let checked = { (doc: ActivityDocument, kind: String) in ActivitiesEditorContainer.lessonCardIsChecked(document: doc, kind: kind, theme: theme) }
    let text = LessonThemeCreation.themed(ActivityNewContainer.textDocument(title: "T"), kind: "text", theme: theme, stock: [], in: cat)
    let paper = TextThemeDocument.apply(TextTheme.named("paper", in: cat)!, to: text, stock: [], in: cat)
    XCTAssertTrue(checked(text, "text")); XCTAssertFalse(checked(paper, "text")); XCTAssertEqual(paper.lessonTheme, "evergreen")
    let cover = LessonThemeCreation.cover(theme: theme, stock: [], in: cat)
    XCTAssertTrue(checked(cover, "cover"))
    XCTAssertFalse(checked(cover.updating { $0[path: ["content", "theme"]] = .string("middle") }, "cover"))
    let model = makeModel(document: cover, catalogue: cat)                     // `CoverEditModelTests`' factory; this half lives there
    model.applyDesign(.middle, starterMediaId: nil)
    XCTAssertNil(model.document.lessonTheme)
    model.applyLessonTheme(theme, stock: [])
    XCTAssertEqual(model.document, cover)
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Interfaces and Behaviour above**
- [ ] **Step 4: Run again with `CoverEditModelTests`; `swiftlint` from `packages/iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): a page's Theme sheet opens on the lesson's own card`

### Task 16: The Lesson theme sheet's logic — the opening mark, search and filters
App: iphone
Phase: 5
Recipe: test-driven-development
Decisions: D2, D4, D5, D12, D25, D26, D39, D41, D47

**Files:**
- Create: `packages/iphone/MakeReady/UI2/Containers/Programs/LessonThemeSheetModel.swift` — the sheet's state and rules, no views
- Create: `packages/iphone/MakeReady/UI2/Containers/Programs/LessonThemeSearch.swift` — matching, and the synonyms table
- Test: `packages/iphone/MakeReadyCaptureTests/LessonThemeSheetModelTests.swift`

**Interfaces:**
- Consumes: the catalogue's `lessonThemes` (Task 9); `LessonThemeSheetScreen.State`, `noneID` (Task 11); `Lesson.fixture(id:position:theme:)` (Task 12)
- Produces: `LessonThemeSheetModel` — `@Observable`: `init(lessons:catalogue:)`; settable `query`, `group`, `look` (optionals), `tags` (a set); `mark(_:)`; `visible` (entries shown); `state` (the screen's `State`); `selectedTheme` (nil = *None*); `tagSections` (Topic, Season, Use, each with `tags`); static `openingMark(lessons:catalogue:)`
- Produces: `LessonThemeSearch.matches(_:query:)`; `LessonThemeSearch.synonyms` — typed word → tags: the 62 entries of `docs/features/lesson-themes/theme-tags.json` → `synonyms`, as a Swift literal naming that source

**Behaviour:**
- the opening mark is the theme of the lesson with the highest `position` when the catalogue knows it, else *None*; `scrollTo` is that mark (D5, D41, D39)
- a marked theme hidden by a filter stays marked (D4)
- search is trimmed, case- and accent-insensitive: the query is contained in the name, group, `purpose` or a tag, or contains a `synonyms` key one of whose tags the entry carries (D25)
- Group and Look are single-select, Tags any-of; all combine with AND, in catalogue order (D12, D25, D26)
- chip labels are nil at rest; Tags shows the first picked tag in menu order, plus ` +<n−1>`; a row's subtitle is `<group> · <purpose>` (D25, D2)
- `tagSections` holds only tags in use, each A–Z (D12)
- `emptyMessage` — "No themes match. Try another look or group, or clear the search." — only when nothing is visible and the catalogue has themes; `loadFailed` when it has none (D25, D47)

**Tests:**
- `testTheSheetOpensOnTheLastLessonsTheme` (D5, D41, D39, D47)

```swift
private func lesson(_ position: Int, _ theme: String?) -> Lesson { .fixture(id: "l\(position)", position: position, theme: theme) }

func testTheSheetOpensOnTheLastLessonsTheme() throws {
    let cat = try DesignCatalogueTests.servedCatalogue()
    let mark = { (lessons: [Lesson]) in LessonThemeSheetModel.openingMark(lessons: lessons, catalogue: cat) }
    XCTAssertEqual(mark([lesson(2, "evergreen"), lesson(1, "garden")]), "evergreen")
    XCTAssertNil(mark([lesson(1, "evergreen"), lesson(2, nil)])); XCTAssertNil(mark([])); XCTAssertNil(mark([lesson(1, "retired-theme")]))
    let model = LessonThemeSheetModel(lessons: [lesson(3, "evergreen")], catalogue: cat)
    XCTAssertEqual([model.selectedTheme, model.state.markedID, model.state.scrollTo], ["evergreen", "evergreen", "evergreen"])
    XCTAssertEqual(LessonThemeSheetModel(lessons: [], catalogue: cat).state.markedID, LessonThemeSheetScreen<EmptyView>.noneID)
    XCTAssertTrue(LessonThemeSheetModel(lessons: [], catalogue: .builtIn).state.loadFailed)
}
```

- `testSearchAndFiltersNarrowAndTheMarkSurvives` (D4, D12, D25, D26)

```swift
func testSearchAndFiltersNarrowAndTheMarkSurvives() throws {
    let cat = try DesignCatalogueTests.servedCatalogue()
    let model = LessonThemeSheetModel(lessons: [], catalogue: cat)
    XCTAssertEqual(model.visible.count, 100); XCTAssertEqual(model.visible.prefix(2).map(\.id), ["morning-prayer", "evergreen"])
    model.query = "  EASTER "; model.group = "Church year"
    XCTAssertEqual(Set(model.visible.map(\.id)), ["easter-morning", "empty-tomb"]); XCTAssertEqual(model.state.groupLabel, "Church year")
    model.mark("evergreen"); model.query = "zzzz"
    XCTAssertTrue(model.visible.isEmpty); XCTAssertEqual(model.selectedTheme, "evergreen")
    XCTAssertEqual(model.state.emptyMessage, "No themes match. Try another look or group, or clear the search.")
    model.query = ""; model.group = nil; model.tags = ["easter", "communion"]
    let has = { (tag: String) in cat.lessonThemes.filter { ($0.tags.topic + $0.tags.season + $0.tags.use).contains(tag) }.map(\.id) }
    XCTAssertEqual(Set(model.visible.map(\.id)), Set(has("easter") + has("communion")))
    XCTAssertEqual(model.state.tagsLabel, "easter +1")           // Season comes before Use in the menu
    model.look = "dark"
    XCTAssertTrue(model.visible.allSatisfy { $0.look == "dark" }); XCTAssertEqual(model.state.lookLabel, "Dark")
    model.mark(nil)
    XCTAssertNil(model.selectedTheme); XCTAssertEqual(model.tagSections.map(\.tags.count), [46, 12, 21])
    let evergreen = try XCTUnwrap(cat.lessonTheme("evergreen"))
    for query in ["évergrëen", "psalm 1", "advent", "church"] { XCTAssertTrue(LessonThemeSearch.matches(evergreen, query: query), query) }
    XCTAssertTrue(LessonThemeSearch.matches(try XCTUnwrap(cat.lessonThemes.first { $0.tags.use.contains("communion") }), query: "Eucharist"))
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement both files; the synonyms literal is copied from the JSON**
- [ ] **Step 4: Run again; `swiftlint` from `packages/iphone/`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the Lesson theme sheet's opening mark, search and filters`

### Task 17: **+** opens the sheet, Select creates the lesson, the card shows its theme
App: iphone
Phase: 5
Recipe: /present-overlay
Decisions: D1, D4, D12, D13, D27, D39, D41, D47, D48, D49

**Files:**
- Create: `packages/iphone/MakeReady/UI2/Containers/Programs/LessonThemeSheetContainer.swift` — hosts the screen: the model, the example pages, the filter menus
- Modify: `packages/iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:116,390-407`; `packages/iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeMapper.swift:22-66`; `packages/iphone/.swiftlint.yml:101-106`
- Test: `packages/iphone/MakeReadyCaptureTests/StudyProgramHomeContainerTests.swift`, `StudyProgramHomeMapperTests.swift`, `LessonThemeSheetContainerTests.swift`

**Interfaces:**
- Consumes: `LessonThemeSheetScreen` and the home state's label arrays (Task 11); `LessonThemeSheetModel` (Task 16); `ProgramActions.addLesson(programId:theme:)` (Task 12); `LessonThemeCreation` (Task 14); the styled poll and write views (Task 10); the Theme sheet's card views; `AppState.lessonsFor(programId:)`
- Produces: `StudyProgramHomeContainer.ThemeSheetFlow` — an `@Observable` class owning the sheet's part of the page: `init(add:onFailure:)` where `add` takes an optional theme id and throws, and `onFailure` takes the error and a retry closure; `isOpen`; `open()`; `cancel()`; `confirm(theme:)` (async). `LessonThemeSheetContainer.examplePage(theme:kind:stock:catalogue:)` — the document the example page of that kind draws

**Behaviour:**
- **+** calls `open()`; the sheet is presented `.hostedOverlay` → `.ui2OverlayHost()` (`ActivitiesEditorContainer.swift:4231-4258`), its menus in the screen's `menu` slot; the model is rebuilt on each open (D1, D41, D48)
- **Cancel** closes and creates nothing; **Select** closes at once, then calls `add` once — a second `confirm` while one runs does nothing — with the marked theme, nil for *None* (D4, D47)
- the container's `add` is today's guarded add through `ProgramActions().addLesson(programId:theme:)`; on failure the existing banner's Retry calls `add` with the **same theme**, sheet closed (D47)
- **Retry** on the load-failed row runs `DesignCatalogueActions().load()` and rebuilds the model (D47)
- example pages come from `examplePage`, drawn by the real page views with the proof's sample words — poll "Where did you notice God this week?" ("At work", "At home", "With friends", the second selected), write "What is one step you can take this week?" / "Write a sentence or two." (D27)
- the mapper fills the label arrays with the entry's `name` and `palette.base` for a known theme, `""` otherwise (D13, D39, D49)
- the screen file joins `lazy_container_in_overlay_content`'s excluded list, citing D27 (D48)

**Tests:**
- `testSelectCreatesOnceWithTheMarkedThemeAndRetryRepostsIt` — in `StudyProgramHomeContainerTests.swift` (D1, D4, D47)

```swift
func testSelectCreatesOnceWithTheMarkedThemeAndRetryRepostsIt() async {
    struct Boom: Error {}
    var posted: [String?] = []; var fail = false; var retry: (() -> Void)?
    let flow = StudyProgramHomeContainer.ThemeSheetFlow(
        add: { theme in posted.append(theme); try await Task.sleep(nanoseconds: 20_000_000); if fail { throw Boom() } },
        onFailure: { _, again in retry = again })
    flow.open(); flow.cancel()
    XCTAssertFalse(flow.isOpen); XCTAssertTrue(posted.isEmpty)
    flow.open()
    async let first: Void = flow.confirm(theme: "evergreen")
    async let second: Void = flow.confirm(theme: "evergreen")
    _ = await (first, second)
    XCTAssertEqual(posted, ["evergreen"]); XCTAssertFalse(flow.isOpen)
    await flow.confirm(theme: nil)
    fail = true
    await flow.confirm(theme: "garden")
    fail = false; retry?()
    try? await Task.sleep(nanoseconds: 80_000_000)
    XCTAssertEqual(posted, ["evergreen", nil, "garden", "garden"]); XCTAssertFalse(flow.isOpen)
}
```

- `testTheCardLabelsAndTheExamplePages` — labels in `StudyProgramHomeMapperTests.swift`, pages in `LessonThemeSheetContainerTests.swift` (D13, D27, D39)

```swift
func testTheCardLabelsAndTheExamplePages() throws {
    let cat = try DesignCatalogueTests.servedCatalogue(); let theme = try XCTUnwrap(cat.lessonTheme("evergreen"))
    var input = baseInput()
    input.catalogue = cat
    input.lessons = [.fixture(id: "a", position: 1, theme: "evergreen"), .fixture(id: "b", position: 2, theme: nil), .fixture(id: "c", position: 3, theme: "retired-theme")]
    let state = StudyProgramHomeMapper.state(input, timeZone: .gmt)
    XCTAssertEqual(state.lessonThemeNames, ["Evergreen", "", ""]); XCTAssertEqual(state.lessonThemeColors, ["#1F3B2F", "", ""])
    let page = { (kind: String) in LessonThemeSheetContainer.examplePage(theme: theme, kind: kind, stock: [], catalogue: cat) }
    XCTAssertEqual([page("poll").background.color, page("write").background.color], ["#2D5A50", "#1A2E25"])
    XCTAssertEqual(page("poll").raw[path: ["content", "prompt", "text"]], .string("Where did you notice God this week?"))
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Read `/present-overlay`; implement to the Interfaces and Behaviour**
- [ ] **Step 4: Run again; `swiftlint` from `packages/iphone/`; run `/transition-review` on the diff, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): + opens the Lesson theme sheet and Select creates the themed lesson`

### Task 18: The web viewer draws a poll's and a write page's style
App: web
Phase: 6
Recipe: test-driven-development
Decisions: D10, D43

**Files:**
- Modify: `packages/web/src/render/PollPage.tsx:3-11,28-49`, `packages/web/src/render/WritePage.tsx:3-13,66-96`
- Modify: `packages/web/src/viewer/viewer.css:566-745`
- Test: `packages/web/src/render/PollPage.test.ts`, `packages/web/src/render/WritePage.test.ts`

**Interfaces:**
- Consumes: `FAMILY` in `src/render/text-metrics.ts:12-23`; the frozen document `style` (SPEC §Contract)
- Produces: `PollDocument.style`, `WriteDocument.style` — optional `{ ink, accent, font }`; a styled page's root carries the class `is-styled` and the inline variables `--page-ink`, `--page-accent`, `--page-font`

**Behaviour:**
- with `style` the root gets `is-styled` and the variables (`--page-font` = `FAMILY[style.font]`); without it the page is exactly today's (D43)
- the `.is-styled` rules colour each element as D43 lists them, an opacity written as `color-mix(in srgb, var(--page-ink) 80%, transparent)`; the hint keeps its font; each option gets `border-bottom: 1px solid` ink at 14%; a checked ring gets a 12px accent dot (D43, D10)

**Tests:**
- `a styled poll and a styled write page set their variables and the rules read them; unstyled is today's` — in `PollPage.test.ts` (D43)

```ts
const style = { ink: '#F3EAD6', accent: '#C9A96A', font: 'classic' }
const poll = (s?: object) => renderToStaticMarkup(createElement(PollPage, { document: { background: { color: '#2D5A50' }, style: s,
  content: { prompt: { text: 'Where did you notice God this week?' }, options: [{ id: 'a', label: 'At work' }] } } as PollDocument }))
const write = (s?: object) => renderToStaticMarkup(createElement(WritePage, { document: { background: { color: '#1A2E25' }, style: s,
  content: { prompt: { text: 'What is one step you can take this week?' } } } as WriteDocument }))

it("a styled poll and a styled write page set their variables and the rules read them; unstyled is today's", () => {
  expect(poll(style)).toContain('class="poll-page is-styled"')
  for (const part of ['--page-ink:#F3EAD6', '--page-accent:#C9A96A', '--page-font:', 'background:#2D5A50']) expect(poll(style)).toContain(part)
  expect(poll()).toContain('class="poll-page"'); expect(poll()).not.toContain('--page-ink')
  expect(write(style)).toContain('is-styled'); expect(write(style)).toContain('--page-accent:#C9A96A'); expect(write()).not.toContain('is-styled')
  const p = (selector: string) => rule(`.poll-page.is-styled ${selector}`), w = (selector: string) => rule(`.write-page.is-styled ${selector}`)
  expect(p('.poll-question')).toMatch(/color:\s*var\(--page-ink\)/); expect(p('.poll-question')).toMatch(/font-family:\s*var\(--page-font\)/)
  expect(p('.poll-option')).toMatch(/border-bottom:\s*1px solid color-mix\(in srgb, var\(--page-ink\) 14%, transparent\)/)
  expect(p(".poll-option[aria-checked='true'] .poll-option-glyph::after")).toMatch(/background:\s*var\(--page-accent\);?\s*width:\s*12px|width:\s*12px[^}]*background:\s*var\(--page-accent\)/)
  expect(w('.write-caret')).toMatch(/background:\s*var\(--page-accent\)/)
  expect(w('.write-field::placeholder')).toMatch(/var\(--page-ink\) 50%/)
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `npx vitest run src/render/PollPage.test.ts` from `packages/web`, watch them fail**
- [ ] **Step 3: Implement to the Interfaces and Behaviour above**
- [ ] **Step 4: Run again — `npx vitest run`, `npx tsc --noEmit` and `node scripts/check-chrome-tokens.mjs`, watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the web viewer draws poll and write pages in their style`

### Task 19: The web viewer finds lesson-only themes, places the new covers and tones the YouTube title
App: web
Phase: 6
Recipe: test-driven-development
Decisions: D10, D17, D32, D33, D39, D44

**Files:**
- Modify: `packages/web/src/render/catalogue.ts:13-17`
- Modify: `packages/web/src/stores/PreviewStore.ts:24-29`
- Modify: `packages/web/e2e/fixtures/design-catalogue.json`
- Test: `packages/web/src/render/catalogue.test.ts`
- Modify: `packages/web/src/render/CoverPage.tsx:128-136,440-461`
- Modify: `packages/web/src/render/YouTubePage.tsx:20-24`, `packages/web/src/viewer/viewer.css:202-256`
- Test: `packages/web/src/render/CoverPage.test.ts`, `packages/web/src/render/YouTubePage.test.ts`

**Interfaces:**
- Consumes: the frozen `GET /api/design-catalogue` shape (SPEC §Contract)
- Produces: `lookupTheme(catalogue, pageKind, id)` — unchanged signature, returns the entry or null; `DesignCatalogue.lessonThemes`, `lessonTextThemes`, `lessonBibleThemes` — optional arrays of records, read with `?? []`
- Consumes: `markTone`, `parseColour` in `src/viewer/ground.ts`
- Produces: `coverBlock` exported from `CoverPage.tsx` — a catalogue cover entry → `{ top?, bottom?, left?, right?, alignsLeft? }` or undefined; `coverDrawings` exported from `CoverPage.tsx` — a cover's content and its design → the drawings it draws, in order; the YouTube page root carries `data-tone="light"` or `data-tone="dark"`

**Behaviour:**
- a text page's id is looked up in `textThemes`, then `lessonTextThemes`; a Bible page's in `bibleThemes`, then `lessonBibleThemes`; text and Bible share `lt-` ids, so the kinds never cross (D10, D17)
- a catalogue without the lesson lists (an older server) behaves as today; an unknown `lt-` id is null and the page draws its stored styles (D39)
- the e2e fixture catalogue is a byte copy of the server's file; a test fails when they differ (F11)
- `coverBlock` gives `{ top: block.top, right: block.right ?? 28, alignsLeft: block.align === 'left' }` for an entry with `block`, its `lineArtBlock` row otherwise, undefined with neither (D32)
- the layout switch uses the line-art family's branch for any design `coverBlock` answers for, before `default` (D32)
- a page's own `content.lineArt` replaces the design's; otherwise `lineArt`, then `lineArtMore` in order (D33)
- `data-tone` is `markTone` of `background.color` (`light` with none); under `dark` the title and channel take dark text (D44)

**Tests:**
- `lookupTheme finds an lt- id in its own kind's lesson list; the fixture is the server's file` (D10, D17, D39, F11)

```ts
it("lookupTheme finds an lt- id in its own kind's lesson list; the fixture is the server's file", () => {
  const [text, bible] = [lookupTheme(cat, 'text', 'lt-evergreen'), lookupTheme(cat, 'bible', 'lt-evergreen')]
  expect(text).toBe(cat.lessonTextThemes!.find((t) => t.id === 'lt-evergreen'))
  expect(bible).toBe(cat.lessonBibleThemes!.find((t) => t.id === 'lt-evergreen'))
  expect([bible!.verse, text!.verse]).toEqual(['margin', undefined])
  const { lessonTextThemes, lessonBibleThemes, lessonThemes, ...old } = cat
  expect(lookupTheme(old as DesignCatalogue, 'text', 'lt-evergreen')).toBeNull()
  const here = dirname(fileURLToPath(import.meta.url))
  expect(readFileSync(join(here, '../../e2e/fixtures/design-catalogue.json')).equals(readFileSync(join(here, '../../../server/data/design-catalogue.json')))).toBe(true)
})
```

- `a design's block places its title; lineArtMore follows the design's drawing` — in `CoverPage.test.ts` (D32, D33)

```ts
import catalogue from '../../e2e/fixtures/design-catalogue.json'
import { coverBlock, coverDrawings } from './CoverPage'
const design = (id: string) => catalogue.coverDesigns.find((d) => d.id === id)! as Record<string, any>

it("a design's block places its title; lineArtMore follows the design's drawing", () => {
  expect(coverBlock(design('lighthouse'))).toEqual({ top: 590, right: 28, alignsLeft: false })
  expect(coverBlock(design('shepherd'))).toEqual({ top: 400, right: 120, alignsLeft: true })
  expect(coverBlock(design('northstar'))).toEqual({ top: 440 })
  expect(coverDrawings({}, design('shepherd')).map((d: any) => d.artKey)).toEqual(['crook', 'hills'])
  expect(coverDrawings({ lineArt: [] }, design('shepherd'))).toEqual([])
})
```

- `the YouTube title is toned by its ground` — in `YouTubePage.test.ts` (created beside `PollPage.test.ts`, with its `rule` helper, if absent) (D44)

```ts
const page = (color?: string) => renderToStaticMarkup(createElement(YouTubePage, {
  document: { background: color ? { color } : undefined, content: { youtubeVideoId: '' } } as any, youtube: { title: 'A talk', channel: 'A channel' } as any, muted: true }))

it('the YouTube title is toned by its ground', () => {
  expect(page('#DCEEF2')).toContain('data-tone="dark"')
  expect(page('#1F3B2F')).toContain('data-tone="light"')
  expect(rule(".youtube-page[data-tone='dark'] .youtube-title")).toMatch(/color:/)
})
```

- [ ] **Step 1: Write the listed tests** — in the `rule(...)` selectors use the class names the YouTube title and channel already have in `viewer.css:202-256`
- [ ] **Step 2: Run `npx vitest run src/render/catalogue.test.ts src/render/CoverPage.test.ts src/render/YouTubePage.test.ts` from `packages/web`, watch them fail**
- [ ] **Step 3: `cp packages/server/data/design-catalogue.json packages/web/e2e/fixtures/design-catalogue.json`; then implement to the Interfaces and Behaviour above**
- [ ] **Step 4: Run again — `npx vitest run`, `npx tsc --noEmit`, `node scripts/check-chrome-tokens.mjs` and `npm run build` — watch them pass**
- [ ] **Step 5: Commit** — `feat(lesson-theme-picker): the web viewer draws lesson-only themes and the new covers`
