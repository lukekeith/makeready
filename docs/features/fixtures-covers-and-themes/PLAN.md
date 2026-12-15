# fixtures-covers-and-themes — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** After `npm run fixtures:reset`, every fixture lesson opens on a cover, every text and Bible page is themed, and the example studies hold real titles and varied pages.

**Architecture:** `writeVersions` (`server/fixtures/lesson-content.ts`) dresses each version through one pure function before deriving positions and the content hash: it adds a cover where none exists and themes each unthemed text canvas and Bible flow page from a fixtures-only copy of the iPhone catalogues (`server/fixtures/themes.ts`). A committed content table (`server/fixtures/study-content.ts`) replaces "Day N" and the repeated three pages in twelve studies.

**Tech Stack:** server only — TypeScript, Prisma, vitest (`server/fixtures/__tests__`), `tsc --noEmit -p fixtures`. Nothing under `server/src/` changes.

**Spec:** `docs/features/fixtures-covers-and-themes/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(fixtures-covers-and-themes): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–3 | Every lesson version `writeVersions` writes gets a cover and themed text and Bible pages, with the closed opt-out list |
| 2 | server | 4–6 | The two base studies and the ten list studies hold committed titles, passages and rotating lesson shapes |

---

### Task 1: The fixture theme table and the two theme writers
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D5, D6, D12, D16, D17

**Files:**
- Create: `server/fixtures/themes.ts` — the 24 text and 24 Bible themes and the two pure writers. Imported by fixtures only.
- Test: `server/fixtures/__tests__/themes.test.ts`

**Interfaces:**
- Consumes: nothing from other tasks. Reference only, never imported: `iphone/MakeReadyUI/TextTheme.swift:133-273`; in `iphone/MakeReady/UI2/Containers/Programs/` `TextThemeEngine.swift:75-177` and `TextThemeDocument.swift`; in `iphone/MakeReady/UI2/Containers/Bible/` `BibleThemeCatalog.swift`, `BibleTier.swift`, `BibleTheming.swift`.
- Produces: `TEXT_THEMES`, `BIBLE_THEMES` — read-only lists of theme rows, each with at least `id` (string) and `needsPhoto` (boolean); `eligibleTextThemes`, `eligibleBibleThemes` — take "pictures available" (boolean), return the whole list when true and the `needsPhoto: false` rows when false, in catalogue order; `applyTextTheme`, `applyBibleTheme` — take a document, a theme row and a picture media id or null, return a new document and never mutate the input.

**Behaviour:**
- The table copies both Swift catalogues, Blank slate excluded: id, font, weight (600 and 800 stored as 700), ink, accent, sizes and alignment per tier, background recipe; text themes also zone and panel inset; Bible themes also padding, line height, verse style, citation font and placement (D6).
- Text sizes and zones are the proof values × 440 ÷ 393; the zone follows `TextTheme.zone(pad:decorations:)`; the panel inset is 22 × 440 ÷ 393 for the three panel themes, else 0. Bible sizes and padding are the catalogue numbers unconverted (D6).
- `needsPhoto`: a text theme with a photo, tint or window background (10); a Bible theme with a photo or tint background (8) (D6).
- `applyTextTheme` writes what `TextThemeDocument.apply` writes: `theme.id`, the background, `content.verticalAnchor`, and per object `font`, `weight`, `size`, `color`, `alignment` and `transform` (scale 1, rotation 0); it removes each object's `themeOverrides`, `effect` and `animation` and never writes `lineHeight` (D6).
- Text tier by the objects' summed trimmed character count: ≤ 120 short, ≤ 350 medium, else long; no overflow step-down (D12).
- Text placement: width = zone width − 2 × panel inset; x = zone mid x. Short and medium: anchor `center`, the stack centred on zone mid y. Long: anchor `top`, the stack starting at zone min y + panel inset (D12).
- Text heights (needed for long pages and for several objects): per paragraph (split on newline; an empty one is one line) lines = ceil(characters × size × 0.5 ÷ width); height = lines × size × the tier's line height (1.18 short, 1.35 otherwise); objects stack with a gap of 12 × 440 ÷ 393 (D12).
- Every number written is rounded to one decimal, gradient blob x and y to four — the precision the existing themed fixture page stores (D12).
- Text backgrounds as `TextThemeDocument.background(for:)` stores them (solid, photo, tint at 0.8, gradient as `{style: 'blobs', base, blobs}`, window); `image` is `{mediaId, focal: {x: 0.5, y: 0.5}}`, omitted when the picture is null (D6).
- `applyBibleTheme` ports `BibleTheming.apply` with `BibleTier.resolve`, all of it: the tier by verse count (1 short, 2–5 medium, 6–8 long, 9+ passage); block font, snapped weight, size, ink, alignment, `lineHeight` and stored `verseNumbers`; `content.padding` and `content.verticalAlignment`; citations restyled (weight 700, size 13, accent — the ink for a `badge` theme) and moved before or after their scripture block; backgrounds with tints as hex and a gradient in the `blobGradient(fromLinear:)` form (D16).
- A document whose `background.image` is already set keeps its whole `background` as written and still takes the theme's id, styles and placement (D5, D17).
- build-time risk (F5): the Bible port's fidelity — the tests pin a solid and a gradient Bible theme from the Swift source; read `BibleTier.swift` and `BibleTheming.swift` in full first.
- build-time risk (F6): the exact stored form of a themed page that keeps its own image — read `TextThemeDocument.swift` (`apply`, `image`, `themeOverrides`) and `ActivityBackground.Gradient.jsonValue` first; where the Swift source differs from a line above, follow it and say so.

**Tests:**
- `Paper on a one-line page stores the app's values` — the existing themed fixture page's numbers; Slate's panel inset (D6, D12)

```ts
const SHORT = 'Are you walking with God, or just walking near Him?'
const theme = (id: string) => TEXT_THEMES.find((t) => t.id === id)!
const bible = (id: string) => BIBLE_THEMES.find((t) => t.id === id)!
const one = (text: string, e = {}) => textDocument([textObject({ id: 'o1', text })], e)

it("Paper on a one-line page stores the app's values", () => {
  const doc: any = applyTextTheme(one(SHORT), theme('paper'), null)
  expect(doc.theme).toEqual({ id: 'paper' })
  expect(doc.background).toEqual({ color: '#F4EFE3' })
  expect(doc.content.verticalAnchor).toBe('center')
  expect(doc.content.objects[0]).toMatchObject({
    font: 'serif', weight: 700, size: 35.8, color: '#2A2620', alignment: 'center', lineHeight: 1.3,
    transform: { x: 220, y: 493.7, width: 377.3, scale: 1, rotation: 0 },
  })
  // Slate: a panel theme loses twice its inset, and 600 is stored as 700
  const slate = (applyTextTheme(one(SHORT), theme('slate'), null) as any).content.objects[0]
  expect(slate).toMatchObject({ weight: 700, size: 33.6, alignment: 'left', transform: { x: 220, y: 481.4, width: 328 } })
})
```

- `long pages anchor to the top and several objects stack` — 400 characters is 11 estimated lines; a 6- and a 60-character object (D12)

```ts
it('long pages anchor to the top and several objects stack', () => {
  const long: any = applyTextTheme(one('a'.repeat(400)), theme('paper'), null)
  expect(long.content.verticalAnchor).toBe('top')
  expect(long.content.objects[0]).toMatchObject({ size: 19, alignment: 'left' })
  expect(long.content.objects[0].transform.y).toBe(298.1)
  const two: any = applyTextTheme(
    textDocument([textObject({ id: 'o1', text: 'PRAYER' }), textObject({ id: 'o2', text: 'b'.repeat(60) })]), theme('paper'), null)
  expect(two.content.objects.map((o: any) => o.transform.y)).toEqual([423.5, 521.5])
})
```

- `Parchment writes every stored field at two tiers` — three verses, then one; Red letter's bottom citation at nine (D16, F5)

```ts
const flow = (verseEnd: number, citeFirst: boolean, e = {}) => {
  const reference = { start: { book: 43, chapter: 3, verse: 16 }, end: { book: 43, chapter: 3, verse: verseEnd }, translation: 'ENGKJV' }
  const cite = textBlock({ id: 'c1', role: 'citation', text: 'John 3:16-18' })
  const verse = scriptureBlock({ id: 's1', text: 'a\nb\nc', startNumber: 16, reference })
  return bibleDocument(citeFirst ? [cite, verse] : [verse, cite],
    [{ bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd }], e)
}

it('Parchment writes every stored field at two tiers', () => {
  const doc: any = applyBibleTheme(flow(18, false), bible('parchment'), null)
  expect(doc.theme).toEqual({ id: 'parchment' })
  expect(doc.background).toEqual({ color: '#F4EFE3' })
  expect(doc.content).toMatchObject({ padding: 28, verticalAlignment: 'center' })
  expect(doc.content.blocks.map((b: any) => b.id)).toEqual(['c1', 's1'])
  expect(doc.content.blocks[0]).toMatchObject({ font: 'sans', weight: 700, size: 13, color: '#B5442C', alignment: 'left' })
  expect(doc.content.blocks[1]).toMatchObject(
    { font: 'serif', weight: 400, size: 20, color: '#2A2620', alignment: 'left', lineHeight: 1.35, verseNumbers: 'inline' })
  const short: any = applyBibleTheme(flow(16, true), bible('parchment'), null)
  expect(short.content.blocks[1]).toMatchObject({ size: 30, alignment: 'center', lineHeight: 1.18, verseNumbers: 'hidden' })
  // Red letter, nine verses: the passage tier, the citation after its scripture
  const passage: any = applyBibleTheme(flow(24, true), bible('redletter'), null)
  expect(passage.content.blocks.map((b: any) => b.id)).toEqual(['s1', 'c1'])
  expect(passage.content).toMatchObject({ verticalAlignment: 'top', blocks: [{ size: 16, verseNumbers: 'inline' }, {}] })
})
```

- `gradients and tints are stored in the app's converted form` — Morning's 170° gradient, Violet tint (D16, F5)

```ts
it("gradients and tints are stored in the app's converted form", () => {
  expect((applyBibleTheme(flow(18, true), bible('morning'), null) as any).background).toEqual({
    color: '#FFF1D6',
    gradient: { style: 'blobs', base: '#FFF1D6', blobs: [
      { x: 0.4132, y: 0.0076, r: 0.9, color: '#FFF1D6' },
      { x: 0.5174, y: 0.5985, r: 0.9, color: '#FFD6C2' },
      { x: 0.5868, y: 0.9924, r: 0.9, color: '#F9B4C8' },
    ] },
  })
  expect((applyTextTheme(one(SHORT), theme('summit'), null) as any).background).toEqual({ color: '#000000', wash: { color: '#000000', opacity: 0.45 } })
  expect((applyBibleTheme(flow(18, true), bible('tintviolet'), 'm2') as any).background).toEqual(
    { color: '#000000', wash: { color: '#34228C', opacity: 0.8 }, image: { mediaId: 'm2', focal: { x: 0.5, y: 0.5 } } })
})
```

- `a page with its own image keeps its background` — text and Bible (D5, D17)

```ts
it('a page with its own image keeps its background', () => {
  const page: any = one(SHORT, { imageMediaId: 'own' })
  const doc: any = applyTextTheme(page, theme('paper'), null)
  expect(doc.background).toEqual(page.background)
  expect([doc.theme.id, doc.content.objects[0].size]).toEqual(['paper', 35.8])
  const verses: any = flow(18, true, { imageMediaId: 'own' })
  expect((applyBibleTheme(verses, bible('parchment'), null) as any).background).toEqual(verses.background)
})
```

- `every themed document parses, and the input is left alone` — all 48 themes (D6)

```ts
it('every themed document parses, and the input is left alone', () => {
  const page = one(SHORT)
  const before = JSON.stringify(page)
  for (const t of TEXT_THEMES) expect(parseActivityDocument(applyTextTheme(page, t, 'm'), 'text').ok, t.id).toBe(true)
  for (const t of BIBLE_THEMES) expect(parseActivityDocument(applyBibleTheme(flow(18, true), t, 'm'), 'bible').ok, t.id).toBe(true)
  expect(JSON.stringify(page)).toBe(before)
  expect([TEXT_THEMES.length, BIBLE_THEMES.length, eligibleTextThemes(false).length, eligibleBibleThemes(false).length]).toEqual([24, 24, 14, 16])
})
```

- `the table's ids are the app's catalogue ids` — reads the Swift files as text; skipped without `iphone/` (D6)

```ts
const IPHONE = path.resolve(__dirname, '../../../iphone')
it.skipIf(!existsSync(IPHONE))("the table's ids are the app's catalogue ids", () => {
  const read = (f: string) => readFileSync(path.join(IPHONE, f), 'utf8')
  const textIds = [...read('MakeReadyUI/TextTheme.swift').matchAll(/TextTheme\("([a-z]+)"/g)].map((m) => m[1])
  const bibleIds = [...read('MakeReady/UI2/Containers/Bible/BibleThemeCatalog.swift').matchAll(/^\s*id: "([a-z]+)",/gm)]
    .map((m) => m[1]).filter((id) => id !== 'blank')
  expect(TEXT_THEMES.map((t) => t.id).sort()).toEqual(textIds.sort())
  expect(BIBLE_THEMES.map((t) => t.id).sort()).toEqual(bibleIds.sort())
})
```

- [ ] **Step 1: Read the Swift files named under Interfaces, then write the listed tests** — in `themes.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/themes.test.ts`, watch them fail** — FAIL, `../themes.js` not found
- [ ] **Step 3: Implement the two tables, the two `eligible…` functions, `applyTextTheme` and `applyBibleTheme` in `server/fixtures/themes.ts` to the Behaviour**
- [ ] **Step 4: Run the same command and `cd server && npx tsc --noEmit -p fixtures`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(fixtures-covers-and-themes): fixture theme table and theme writers`

### Task 2: Fixture Backgrounds on the run context, ahead of the lessons
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D15

**Files:**
- Modify: `server/fixtures/context.ts:153-189` — `FixtureContext` gains `backgrounds`; `createContext` starts it empty.
- Modify: `server/fixtures/images.ts:230-347` — the images switch becomes one exported function; the Background import moves out of `seedImages` into its own.
- Modify: `server/fixtures/base.ts:255-365` — `seedBase` runs the Background step before the lessons are written.
- Test: `server/fixtures/__tests__/images.test.ts`

**Interfaces:**
- Consumes: nothing from other tasks.
- Produces: `FixtureContext.backgrounds` — a mutable list of Media ids, the fixture Backgrounds in `FIXTURE_BACKGROUNDS` key order, empty when images are off; `fixtureImagesOn` — takes an env (default `process.env`), returns a boolean; `seedBackgrounds` — takes the context, returns a promise of nothing.

**Behaviour:**
- `fixtureImagesOn` is false when `FIXTURE_IMAGES` is `off`, when `VITEST` is set and `FIXTURE_IMAGES` is not `on`, and when `FIXTURE_IMAGES` is not `on` and no R2 setting is present (`r2Unconfigured`); otherwise true. `seedImages` uses it and keeps its "no R2 settings" warning (D15).
- `seedBackgrounds` with the switch off returns at once, makes no database or storage call and leaves `ctx.backgrounds` empty — a fresh database and a reused one dress the same (D15).
- With the switch on it runs `assertFixtureBucket`, imports the six Backgrounds as `seedImages` did (same call and log line), then looks them up once through `ctx.prisma.media` by `collectionKey` and sets `ctx.backgrounds` to their ids in `FIXTURE_BACKGROUNDS` order (D15).
- `seedImages` no longer imports the Backgrounds; `seedBase` calls `seedBackgrounds(ctx)` before its `publishProgramVersion` loop and still calls `seedImages(ctx)` last (D15).

**Tests:**
- `the images switch is off under vitest, without R2, and when told` — (D15)

```ts
it('the images switch is off under vitest, without R2, and when told', () => {
  const r2 = { R2_ACCOUNT_ID: 'a', R2_ACCESS_KEY_ID: 'b', R2_SECRET_ACCESS_KEY: 'c', R2_BUCKET_NAME: 'makeready-dev', R2_PUBLIC_URL: 'http://x' }
  expect(fixtureImagesOn({ ...r2 })).toBe(true)
  expect(fixtureImagesOn({ ...r2, FIXTURE_IMAGES: 'off' })).toBe(false)
  expect(fixtureImagesOn({ ...r2, VITEST: 'true' })).toBe(false)
  expect(fixtureImagesOn({})).toBe(false)
})
```

- `with images off the Background step touches nothing, and a new context has none` — (D15)

```ts
it('with images off the Background step touches nothing, and a new context has none', async () => {
  const findMany = vi.fn()
  const ctx = { prisma: { media: { findMany } }, backgrounds: [] as string[] }
  await seedBackgrounds(ctx as unknown as FixtureContext)
  expect(findMany).not.toHaveBeenCalled()
  expect(ctx.backgrounds).toEqual([])
  expect(createContext({} as never, new Date('2026-12-14T12:00:00Z')).backgrounds).toEqual([])
})
```

- [ ] **Step 1: Write the listed tests** — in `images.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/images.test.ts`, watch them fail** — FAIL, `fixtureImagesOn` is not exported
- [ ] **Step 3: Add `backgrounds` to `FixtureContext` and `createContext`; implement `fixtureImagesOn` and `seedBackgrounds` in `images.ts`; move the call in `base.ts`**
- [ ] **Step 4: Run `cd server && npx vitest run fixtures/__tests__` and `cd server && npx tsc --noEmit -p fixtures`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(fixtures-covers-and-themes): fixture Backgrounds ride the run context`

### Task 3: Dress every version in `writeVersions`, with the closed opt-out list
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D1, D2, D3, D4, D5, D7, D8, D13, D14, D15

**Files:**
- Create: `server/fixtures/dressing.ts` — the pure dressing step: the cover, the themes, the deterministic choice.
- Modify: `server/fixtures/lesson-content.ts:14-72` — the opt-out flags and cover subtitle on the seeds; `writeVersions` dresses first.
- Modify: `server/fixtures/screens/activities-editor.ts:113-142`, `screens/bible-reader.ts:86`, `screens/groups-enroll-program.ts:71-76` — the opt-out flags.
- Modify: `server/fixtures/README.md` — a new section, "Covers and themes".
- Test: `server/fixtures/__tests__/dressing.test.ts` (pure), `server/fixtures/__tests__/dressing.db.test.ts` (after a `full` reset).
- Modify (pins the dressing moves), in `server/fixtures/__tests__/`: `activity-sort`, `lesson-sort`, `activity-new` (`.test.ts`); `base`, `groups-browse`, `enrollments-home`, `activities-screens`, `bible-screens` (`.db.test.ts`).

**Interfaces:**
- Consumes: `eligibleTextThemes`, `eligibleBibleThemes`, `applyTextTheme`, `applyBibleTheme` and a theme row's `id` and `needsPhoto` (Task 1 — `eligible…` take "pictures available", a boolean; `apply…` take a document, a theme row and a picture media id or null); `FixtureContext.backgrounds` (Task 2 — Background media ids, empty when images are off); `coverDocumentForDesign`, `COVER_DESIGNS`, `designNeedsPhoto`, `COVER_ACTIVITY_TITLE` from `server/src/services/lesson-cover-document.ts`.
- Produces: `dressVersion` — takes a `VersionSeed` and the Background media ids, returns a `VersionSeed`; `stableHash` — takes a string, returns an unsigned 32-bit integer; `fixtureNumber` — takes a fixture id, returns the integer in its last twelve hex digits; `VersionSeed.bare` and `ActivitySeed.unthemed` — optional strings holding the opt-out's reason; `VersionSeed.coverSubtitle` — optional string.

**Behaviour:**
- `writeVersions` maps every version through `dressVersion(v, ctx.backgrounds ?? [])` first and derives rows, positions (1…n) and the content hash from the result; a version's `estimatedSeconds` stays what its seed says; the flags never reach a database row (D1).
- `dressVersion` is pure — no database call, randomness or clock (D1, D7, D15).
- A version with `bare` set is returned unchanged (D8).
- A version with no `cover` activity gains one, first; a version that holds a `cover` keeps it and its order untouched (D2).
- The added cover: `activityKey` `fixture-cover-<n>`, n = `fixtureNumber(lessonId)` in decimal; row id `fixtureId('contentActivity', 2 ** 47 + fixtureNumber(version id))`; kind `cover`; title `COVER_ACTIVITY_TITLE`; `estimatedSeconds` 3 (D1, D3).
- Its document is `coverDocumentForDesign({ designId, mediaId, title })` with the version's title, then `content.subtitle.text` set to `coverSubtitle` cut to 160 characters (left empty without one) (D4).
- Design: h = `stableHash(lessonId)`; eligible = all of `COVER_DESIGNS` when there are Backgrounds, else those where `designNeedsPhoto` is false; design = eligible[h mod length]; `mediaId` = backgrounds[h mod length] when the design needs a photo, else null (D4, D7).
- Themes: an activity with `unthemed` set, or whose document has its own `theme` key (any id), stays the same object. Otherwise a `text` page with `content.type` `canvas` gets a text theme and a `bible` page with `content.type` `flow` a Bible theme; Bible canvas pages and other kinds are left alone (D5, D8).
- Theme choice: h = `stableHash(activityKey)`; theme = eligible[h mod length] (pictures available = there are Backgrounds); picture = backgrounds[h mod length] when the theme's `needsPhoto` is true, else null (D7).
- `stableHash` is 32-bit FNV-1a over the string's UTF-16 code units: start `0x811c9dc5`; per unit, xor then `Math.imul` by `0x01000193`; return `>>> 0` (D7).
- Only the cover's row id depends on the version id, so a draft and its published copy hash the same (D3).
- The opt-outs are exactly: `unthemed` on `fixture-editor-theme-1`, `-2`, `-5`, `-6` (the text-themes walk's unthemed pages) and on `fixture-bible-1` (the new-Bible-page defaults `bible-screens.db.test.ts` pins); `bare` on Romans in 12 Days' twelve versions (`npm run data:lesson-covers` needs lessons to act on). Page 4 (`harvest-moon`) needs no flag. Each flag's value is its reason (D8).
- An existing fixture test changes only where it pins what the dressing moves — an activity count, a kind list, a position, an id list, a thumbnail or background check; fake clients stay as they are; no progress or analytics row or assertion changes (D13).
- README "Covers and themes": both are automatic; how to opt a page (`unthemed`) or a study (`bare`) out, and that the list is tested; `fixtures/themes.ts` must follow the app's catalogue (D8).
- build-time risk (F16): SPEC §Idea's before-counts (284 / 3 / 86 / 11) were never re-counted — assert the after-state only.

**Pattern:**
- `server/fixtures/__tests__/activities-screens.db.test.ts:1-40,119-124` — the DB harness and the parse-every-row check.

**Tests:**
- `a version with no cover gains one, first` — key, row id, seconds, title, subtitle; an empty lesson too; an existing cover is kept (D1, D2, D3, D4)

```ts
const L = fixtureId('lesson', 1005)
const text = (key: string, extra: Partial<ActivitySeed> = {}): ActivitySeed => ({
  id: key, activityKey: key, kind: 'text', title: 'Read', document: textDocument([textObject({ id: 'o1', text: 'Read slowly.' })]), ...extra,
})
const seed = (o: Partial<VersionSeed> = {}): VersionSeed =>
  ({ id: fixtureId('lessonVersion', 1005), lessonId: L, number: 1, title: 'The Word Made Flesh', activities: [text('k1')], ...o })

it('a version with no cover gains one, first', () => {
  const out = dressVersion(seed({ coverSubtitle: 'John 1' }), [])
  expect(out.activities!.map((a) => a.kind)).toEqual(['cover', 'text'])
  expect(out.activities![0]).toMatchObject({
    id: fixtureId('contentActivity', 2 ** 47 + 1005), activityKey: 'fixture-cover-1005', title: 'Cover sheet', estimatedSeconds: 3,
  })
  const doc: any = out.activities![0].document
  expect([doc.content.subtitle.text, doc.fallback.title]).toEqual(['John 1', 'The Word Made Flesh'])
  expect(parseActivityDocument(doc, 'cover').ok).toBe(true)
  const empty = dressVersion(seed({ activities: undefined, coverSubtitle: 'x'.repeat(200) }), [])
  expect(empty.activities!.map((a) => a.kind)).toEqual(['cover'])
  expect((empty.activities![0].document as any).content.subtitle.text).toHaveLength(160)
  const own: ActivitySeed = { id: 'c', activityKey: 'own-cover', kind: 'cover', title: 'Cover sheet', document: { kind: 'cover' } }
  const kept = dressVersion(seed({ activities: [own, text('k1')] }), []).activities!
  expect([kept.length, kept[0]]).toEqual([2, own])
})
```

- `the design and the themes come from the hash` — lesson id for the design, activity key for the theme (D7)

```ts
it('the design and the themes come from the hash', () => {
  const noPhoto = COVER_DESIGNS.filter((d) => !designNeedsPhoto(d.id))
  const out = dressVersion(seed(), [])
  expect((out.activities![0].document as any).content.theme).toBe(noPhoto[stableHash(L) % noPhoto.length].id)
  const themes = eligibleTextThemes(false)
  expect((out.activities![1].document as any).theme).toEqual({ id: themes[stableHash('k1') % themes.length].id })
  expect([stableHash(''), stableHash('a')]).toEqual([0x811c9dc5, 0xe40c292c])
  expect(JSON.stringify(dressVersion(seed(), ['bg-1']))).toBe(JSON.stringify(dressVersion(seed(), ['bg-1'])))
})
```

- `pictures are used only when there are some` — no media id without; a fixture Background with (D4, D7)

```ts
it('pictures are used only when there are some', () => {
  const sixty = (pictures: string[]) => Array.from({ length: 60 }, (_, i) =>
    dressVersion({ ...seed(), lessonId: fixtureId('lesson', i), activities: [text(`key-${i}`)] }, pictures))
  expect(JSON.stringify(sixty([]))).not.toContain('mediaId')
  const pictures = ['bg-1', 'bg-2', 'bg-3', 'bg-4', 'bg-5', 'bg-6']
  const covers = sixty(pictures).map((v) => v.activities![0].document as any)
  expect(covers.some((d) => d.background.image)).toBe(true)
  for (const d of covers) expect(pictures.includes(d.background.image?.mediaId)).toBe(designNeedsPhoto(d.content.theme))
})
```

- `a draft and its published copy store the same content` — same keys, same hash (D3)

```ts
it('a draft and its published copy store the same content', () => {
  const hash = (v: VersionSeed) => hashLessonContent({
    title: v.title,
    activities: v.activities!.map((a, k) => ({ activityKey: a.activityKey, position: k + 1, kind: a.kind, title: a.title, document: a.document })),
  })
  const published = dressVersion(seed(), [])
  const draft = dressVersion(seed({ id: fixtureId('lessonVersion', 9999), status: 'DRAFT' }), [])
  expect(hash(draft)).toBe(hash(published))
})
```

- `opted-out and already-themed pages are untouched; only text canvas and Bible flow pages are themed` — (D5, D8)

```ts
it('opted-out and already-themed pages are untouched; only text canvas and Bible flow pages are themed', () => {
  const passages = [{ bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16 }]
  const page = (key: string, kind: string, document: unknown): ActivitySeed => ({ id: key, activityKey: key, kind, title: key, document })
  const themed = text('k2', { document: { ...textDocument([textObject({ id: 'o1', text: 'x' })]), theme: { id: 'harvest-moon' } } })
  const flagged = text('k3', { unthemed: 'walk page' })
  const out = dressVersion(seed({ activities: [
    themed, flagged,
    page('flow', 'bible', bibleDocument([scriptureBlock({ id: 'b1', text: 'v', startNumber: 16, reference: {} })], passages)),
    page('canvas', 'bible', canvasBibleDocument([textObject({ id: 'o1', text: 'v' })], passages)),
    page('write', 'write', writeDocument('Why?')),
  ] }), []).activities!
  expect([out[1], out[2]]).toEqual([themed, flagged])
  expect(out[1]).toBe(themed)
  const themes = eligibleBibleThemes(false)
  expect(out.slice(3).map((a) => (a.document as any).theme)).toEqual([{ id: themes[stableHash('flow') % themes.length].id }, undefined, undefined])
  const bare = seed({ bare: 'backfill trial', activities: undefined })
  expect(dressVersion(bare, [])).toBe(bare)
})
```

- `writeVersions stores the dressed list with positions from 1` — on a fake client with no `backgrounds` (D1)

```ts
it('writeVersions stores the dressed list with positions from 1', async () => {
  const prisma = { lessonVersion: { createMany: vi.fn() }, contentActivity: { createMany: vi.fn() } }
  await writeVersions({ prisma } as unknown as FixtureContext, [seed({ estimatedSeconds: 180, activities: [text('k1', { unthemed: 'x' })] })], new Date(0))
  const rows = prisma.contentActivity.createMany.mock.calls[0][0].data
  expect(rows.map((r: any) => [r.kind, r.position, r.estimatedSeconds])).toEqual([['cover', 1, 3], ['text', 2, null]])
  expect(rows[1]).not.toHaveProperty('unthemed')
  expect(prisma.lessonVersion.createMany.mock.calls[0][0].data[0].estimatedSeconds).toBe(180)
})
```

- `after a full reset every lesson version has exactly one cover, first, except Romans in 12 Days` — DB (D2, D8)

```ts
it('after a full reset every lesson version has exactly one cover, first, except Romans in 12 Days', async () => {
  const romans = new Set((await db.prisma.lesson.findMany({ where: { programId: ENROLL_PROGRAM_ID } })).map((l) => l.id))
  const versions = await db.prisma.lessonVersion.findMany({ select: { id: true, lessonId: true } })
  const covers = await db.prisma.contentActivity.findMany({ where: { kind: 'cover' }, select: { lessonVersionId: true, position: true } })
  const count = new Map<string, number>()
  for (const c of covers) count.set(c.lessonVersionId, (count.get(c.lessonVersionId) ?? 0) + 1)
  expect(covers.every((c) => c.position === 1)).toBe(true)
  expect(versions.filter((v) => !romans.has(v.lessonId) && count.get(v.id) !== 1)).toEqual([])
  const bare = versions.filter((v) => romans.has(v.lessonId)).map((v) => v.id)
  expect([bare.length, await db.prisma.contentActivity.count({ where: { lessonVersionId: { in: bare } } })]).toEqual([12, 0])
})
```

- `after a full reset the unthemed pages are exactly the opt-out list, and every document parses` — DB (D5, D8, D14)

```ts
it('after a full reset the unthemed pages are exactly the opt-out list, and every document parses', async () => {
  const rows = await db.prisma.contentActivity.findMany()
  const themable = rows.filter((a) => {
    const type = (a.document as any)?.content?.type
    return (a.kind === 'text' && type === 'canvas') || (a.kind === 'bible' && type === 'flow')
  })
  expect(themable.length).toBeGreaterThan(20)
  expect([...new Set(themable.filter((a) => !('theme' in (a.document as object))).map((a) => a.activityKey))].sort()).toEqual(
    ['fixture-bible-1', 'fixture-editor-theme-1', 'fixture-editor-theme-2', 'fixture-editor-theme-5', 'fixture-editor-theme-6'])
  expect(rows.filter((a) => !parseActivityDocument(a.document, a.kind).ok).map((a) => a.id)).toEqual([])
}, 180_000)
```

- [ ] **Step 1: Write the listed tests** — pure ones in `dressing.test.ts`; the two DB ones in `dressing.db.test.ts` on the harness pattern, one `full` reset in `beforeAll`
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/dressing.test.ts`, watch them fail** — FAIL, `../dressing.js` not found
- [ ] **Step 3: Add `bare`, `coverSubtitle` and `unthemed` to the seeds; implement `stableHash`, `fixtureNumber` and `dressVersion` in `dressing.ts`; make `writeVersions` dress first**
- [ ] **Step 4: Set the flags, each with its reason, in `activities-editor.ts` (pages 1, 2, 5, 6), `bible-reader.ts` (`fixture-bible-1`) and `groups-enroll-program.ts` (Romans' versions)**
- [ ] **Step 5: Run `cd server && npx vitest run fixtures/__tests__`; update the moved pins in the eight listed test files, and only those kinds of pin** — PASS (DB suites skip without `FIXTURES_TEST_DATABASE_URL`: then update their pins by reading and say so; commit verification runs them)
- [ ] **Step 6: Write the README section; run `cd server && npx tsc --noEmit -p fixtures`** — PASS
- [ ] **Step 7: Commit** — `feat(fixtures-covers-and-themes): every fixture lesson gets a cover and themed pages`

### Task 4: The study content module, with the two base studies' lessons
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D9, D10

**Files:**
- Create: `server/fixtures/study-content.ts` — the content type, the six shapes, the page builder, and the lessons of Foundations of Faith (21) and Walking Through John (30).
- Test: `server/fixtures/__tests__/study-content.test.ts`

**Interfaces:**
- Consumes: the builders in `server/fixtures/activity-documents.ts`; `fixtureId`.
- Produces: `LessonContent` — `title`; `reference` (optional, the passage the lesson is on, e.g. "John 3"); `text` (the text page's words); `prompt` (the write prompt); `excerpt` (optional: `reference`, `bookNumber`, `chapter`, `verseStart`, `verseEnd`, and `verses`, 1–5 verse strings); `poll` (optional: `question`, and `options`, 2–4 strings); `STUDY_CONTENT` — record from a study's exact program name to its `LessonContent` list in lesson order; `studyLessons` — takes a program name, returns its list, throws on an unknown name; `shapeOf` — takes a lesson position from 1, returns 1–6; `SHAPES` — record from shape number to its ordered kinds; `shapePages` — takes a `LessonContent` and a position, returns the shape's pages in order, each `{ kind, title, document, estimatedSeconds? }`, with no ids.

**Behaviour:**
- `shapeOf(position)` = ((position − 1) mod 6) + 1, so neighbours never share a shape; the shapes are the six D10 lists (pinned in the test) (D10).
- Every lesson has `title`, `text` and `prompt`; a lesson whose shape has a `bible` page (1, 3, 5) has `excerpt`; one whose shape has a `poll` page (3, 5) has `poll` (D10).
- Titles are 2–6 words, never "Day N", unique within a study, and never contain "Grace" in any case (D10).
- Walking Through John: lesson n has `reference` "John n" for n ≤ 21 with its excerpt from chapter n; lessons 22–30 each name a passage from John ("John c:v-v") and take their excerpt from it. Foundations of Faith follows no one book: a lesson's `reference` is its excerpt's reference where it has an excerpt (D10).
- An excerpt is 1–5 consecutive King James Version verses, one string per verse with no verse number, written as accurately as you can; `verses.length` = `verseEnd − verseStart + 1` (D10).
- `shapePages` builds: text — title "Read", `textDocument` with one body object holding `text`; Bible — title = the excerpt's reference, `bibleDocument` with a citation `textBlock` (the reference) then one `scriptureBlock` (verses joined by newline, `startNumber` = `verseStart`, `reference` with `start`, `end` and `translation: 'ENGKJV'`, as `server/fixtures/activity-samples.ts:71-78`) and one ENGKJV passage; write — title "Reflect", `writeDocument({ title: prompt })`; poll — title "Poll", `pollDocument` with option ids `a`, `b`, `c`, `d` in order; video — title "Watch", `videoDocument(fixtureId('video', 1))`, `estimatedSeconds` 1200; YouTube — title "Watch: Overview", `youtubeDocument('G-2e9mMf7E8')` (D10).
- Wording differs lesson to lesson; all of it is committed literals (D10).

**Tests:**
- `titles are 2-6 words, unique, never "Day N" and never mention Grace` — and the lesson counts (D9, D10)

```ts
const BASE = ['Foundations of Faith', 'Walking Through John']
const each = (names: readonly string[]) => names.flatMap((name) => studyLessons(name).map((lesson, i) => ({ name, lesson, position: i + 1 })))

it('titles are 2-6 words, unique, never "Day N" and never mention Grace', () => {
  expect(BASE.map((n) => studyLessons(n).length)).toEqual([21, 30])
  expect(() => studyLessons('No Such Study')).toThrow()
  for (const { lesson } of each(BASE)) {
    const words = lesson.title.trim().split(/\s+/).length
    expect(words >= 2 && words <= 6, lesson.title).toBe(true)
    expect(lesson.title).not.toMatch(/^Day \d+$|grace/i)
  }
  for (const n of BASE) expect(new Set(studyLessons(n).map((l) => l.title)).size).toBe(studyLessons(n).length)
})
```

- `neighbouring lessons never share a shape` — the rotation and the six shapes (D10)

```ts
it('neighbouring lessons never share a shape', () => {
  expect([1, 2, 3, 4, 5, 6, 7, 30].map(shapeOf)).toEqual([1, 2, 3, 4, 5, 6, 1, 6])
  expect(SHAPES).toEqual({
    1: ['text', 'bible', 'write'], 2: ['text', 'video', 'write'], 3: ['bible', 'poll', 'text'],
    4: ['text', 'youtube', 'write'], 5: ['bible', 'text', 'poll', 'write'], 6: ['text', 'write'],
  })
})
```

- `every lesson holds what its shape needs, and its pages are valid` — excerpt, poll, wording, kinds (D10)

```ts
it('every lesson holds what its shape needs, and its pages are valid', () => {
  for (const { lesson, position } of each(BASE)) {
    const kinds = SHAPES[shapeOf(position)]
    expect(lesson.text.length > 20 && lesson.prompt.length > 10, lesson.title).toBe(true)
    if (kinds.includes('bible')) {
      const e = lesson.excerpt!
      expect(e.verses.length, lesson.title).toBe(e.verseEnd - e.verseStart + 1)
      expect(e.verses.length >= 1 && e.verses.length <= 5).toBe(true)
      expect(e.verses.every((v) => !/^\d/.test(v))).toBe(true)
    }
    if (kinds.includes('poll')) expect(lesson.poll!.options.length >= 2 && lesson.poll!.options.length <= 4).toBe(true)
    const pages = shapePages(lesson, position)
    expect(pages.map((p) => p.kind)).toEqual(kinds)
    for (const p of pages) expect(parseActivityDocument(p.document, p.kind).ok, `${lesson.title} ${p.kind}`).toBe(true)
  }
  for (const n of BASE) expect(new Set(studyLessons(n).map((l) => l.text)).size).toBe(studyLessons(n).length)
})
```

- `Walking Through John follows the chapters, then named passages` — and the Bible page's numbering (D10)

```ts
it('Walking Through John follows the chapters, then named passages', () => {
  const john = studyLessons('Walking Through John')
  john.slice(0, 21).forEach((l, i) => {
    expect(l.reference).toBe(`John ${i + 1}`)
    if (l.excerpt) expect([l.excerpt.bookNumber, l.excerpt.chapter]).toEqual([43, i + 1])
  })
  john.slice(21).forEach((l) => expect(l.reference).toMatch(/^John \d+:\d+/))
  const bible: any = shapePages(john[0], 1)[1].document
  const scripture = bible.content.blocks.find((b: any) => b.kind === 'scripture')
  expect([scripture.startNumber, scripture.text]).toEqual([john[0].excerpt!.verseStart, john[0].excerpt!.verses.join('\n')])
  expect(shapePages(john[1], 2)[1]).toMatchObject({ kind: 'video', estimatedSeconds: 1200 })
})
```

- [ ] **Step 1: Write the listed tests** — in `study-content.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/study-content.test.ts`, watch them fail** — FAIL, `../study-content.js` not found
- [ ] **Step 3: Implement `LessonContent`, `SHAPES`, `shapeOf`, `shapePages`, `studyLessons` and `STUDY_CONTENT` (the two base studies, 51 lessons) in `study-content.ts` to the Behaviour**
- [ ] **Step 4: Run the same command and `cd server && npx tsc --noEmit -p fixtures`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(fixtures-covers-and-themes): study content module with the base studies' lessons`

### Task 5: The base studies and their customized copies use the content
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D9, D10, D11, D13

**Files:**
- Modify: `server/fixtures/base.ts:270-307` — each base lesson is built from its content: title, cover subtitle, the shape's pages merged with the three kept pages.
- Modify: `server/fixtures/screens/groups-detail.ts:170`, `server/fixtures/screens/enrollment-home.ts:66` — a customized copy takes its base lesson's heading.
- Test: `server/fixtures/__tests__/base-lessons.test.ts` (pure, new), `server/fixtures/__tests__/base.db.test.ts`
- Modify (pins this task moves), in `server/fixtures/__tests__/`: `enrollments-home`, `groups-browse`, `activities-screens`, `home-dashboard` (`.db.test.ts`).

**Interfaces:**
- Consumes: `studyLessons`, `shapePages`, `shapeOf` (Task 4 — `studyLessons` takes a program name and returns its lessons; `shapePages` takes a lesson and its position and returns `{ kind, title, document, estimatedSeconds? }` pages in shape order); `VersionSeed.coverSubtitle` (Task 3 — the optional string the dressing writes onto the cover); `lessonId`, `activityId`, `videoActivityKey`, `lessonVersionId`, `PROGRAMS`, `VIDEO_SECONDS` in `server/fixtures/base.ts`.
- Produces: `baseLessonActivities` — takes a program index and a day, returns the lesson's `ActivitySeed` list; `baseLessonHeading` — takes a program index and a day, returns `{ title, coverSubtitle }` (`coverSubtitle` undefined when the lesson has no `reference`).

**Behaviour:**
- Program index 1 (Foundations of Faith) and 2 (Walking Through John) read `studyLessons(PROGRAMS[…].name)`; a base version's title is its lesson's `title`, its `coverSubtitle` the lesson's `reference`; `estimatedSeconds` stays 1500 (D9, D10).
- A base lesson's pages are `shapePages(content, day)` merged with the three kept pages: one page keyed `activityId(p, day, 1)` (text), one keyed `videoActivityKey(p, day)` (kind `video`, 1200 s), one keyed `activityId(p, day, 3)` (write), and never a second `video` (D11).
- Keys: the shape's first `text` page takes order 1; its `write` page order 3; shape 2's `video` page order 2; every other shape page takes orders 4, 5… in shape order. Key = `activityId(p, day, order)`; row id = `fixtureId('contentActivity', (p × 1000 + day) × 10 + order)` (D11).
- A shape with no `video` page gets the kept video — title "Watch", `videoDocument(fixtureId('video', 1))`, 1200 s — directly after the lesson's first page; a shape with no `write` page (3) gets the kept write — title "Reflect", `writeDocument({ title: content.prompt })` — last (D11).
- The customized copies in `groups-detail.ts` and `enrollment-home.ts` take `title` and `coverSubtitle` from `baseLessonHeading` in place of "Day N"; their activities are unchanged (D10).
- No progress or analytics fixture row changes; a test changes only where it pins a title, a count, a kind list, a position or an id list this task moves (D13).

**Tests:**
- `each shape merges with the three kept pages` — kinds and keys for days 1–6 (D11)

```ts
it('each shape merges with the three kept pages', () => {
  expect([1, 2, 3, 4, 5, 6].map((day) => baseLessonActivities(2, day).map((a) => a.kind))).toEqual([
    ['text', 'video', 'bible', 'write'],
    ['text', 'video', 'write'],
    ['bible', 'video', 'poll', 'text', 'write'],
    ['text', 'video', 'youtube', 'write'],
    ['bible', 'video', 'text', 'poll', 'write'],
    ['text', 'video', 'write'],
  ])
  const day3 = baseLessonActivities(2, 3)
  expect(day3.map((a) => a.activityKey)).toEqual(
    [activityId(2, 3, 4), videoActivityKey(2, 3), activityId(2, 3, 5), activityId(2, 3, 1), activityId(2, 3, 3)])
  expect(day3[0].id).toBe(fixtureId('contentActivity', 20034))
})
```

- `every base lesson keeps one text-keyed, one video and one write page from the old set` — all 51; and the heading (D10, D11)

```ts
it('every base lesson keeps one text-keyed, one video and one write page from the old set', () => {
  for (const p of PROGRAMS) for (let day = 1; day <= p.days; day++) {
    const pages = baseLessonActivities(p.index, day)
    const byKey = new Map(pages.map((a) => [a.activityKey, a]))
    expect(byKey.get(activityId(p.index, day, 1))?.kind).toBe('text')
    expect(byKey.get(activityId(p.index, day, 3))?.kind).toBe('write')
    expect(byKey.get(videoActivityKey(p.index, day))).toMatchObject({ kind: 'video', estimatedSeconds: VIDEO_SECONDS })
    expect(pages.filter((a) => a.kind === 'video')).toHaveLength(1)
  }
  expect(baseLessonHeading(2, 3)).toEqual({ title: studyLessons('Walking Through John')[2].title, coverSubtitle: 'John 3' })
})
```

- `no base lesson version is titled "Day N", copies included, and each keeps its 20-minute video` — DB; the base graph is 255 activities (84 + 21 covers, 120 + 30 covers), replacing the 153 pin (D10, D11, D13)

```ts
it('no base lesson version is titled "Day N", copies included, and each keeps its 20-minute video', async () => {
  expect((await db.run('reset', 'empty')).content_activities).toBe(255)
  await db.run('reset', 'full')
  const lessons = await db.prisma.lesson.findMany({ where: { programId: { in: PROGRAMS.map((p) => p.id) } }, select: { id: true } })
  const versions = await db.prisma.lessonVersion.findMany({ where: { lessonId: { in: lessons.map((l) => l.id) } } })
  expect(versions.length).toBeGreaterThan(51)
  expect(versions.filter((v) => /^Day \d+$/.test(v.title)).map((v) => v.id)).toEqual([])
  for (const p of PROGRAMS) {
    const rows = await db.prisma.contentActivity.findMany({ where: { kind: 'video', estimatedSeconds: 1200, lessonVersion: { lesson: { programId: p.id }, enrollmentId: null } } })
    expect(rows.map((r) => r.activityKey).sort()).toEqual(Array.from({ length: p.days }, (_, i) => videoActivityKey(p.index, i + 1)).sort())
  }
}, 180_000)
```

- [ ] **Step 1: Write the listed tests** — the pure ones in `base-lessons.test.ts`; the DB one in `base.db.test.ts`, whose `content_activities: 153` pin becomes 255
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/base-lessons.test.ts`, watch them fail** — FAIL, `baseLessonActivities` is not exported
- [ ] **Step 3: Implement `baseLessonActivities` and `baseLessonHeading` in `base.ts` and build the base versions from them; use `baseLessonHeading` in `groups-detail.ts` and `enrollment-home.ts`**
- [ ] **Step 4: Run `cd server && npx vitest run fixtures/__tests__` and `cd server && npx tsc --noEmit -p fixtures`; update the moved pins in the four listed test files, and only those kinds of pin** — PASS (DB suites skip without `FIXTURES_TEST_DATABASE_URL`: then update their pins by reading and say so)
- [ ] **Step 5: Commit** — `feat(fixtures-covers-and-themes): base studies built from the study content`

### Task 6: The ten list studies get their lessons
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D8, D9, D10, D13

**Files:**
- Modify: `server/fixtures/study-content.ts` — `STUDY_CONTENT` gains the ten list studies' lessons (185).
- Modify: `server/fixtures/screens/home-dashboard.ts:489-503` — each history program's versions carry a title, a cover subtitle and the shape's pages.
- Test: in `server/fixtures/__tests__/` — `study-content.test.ts`, `home-dashboard.test.ts` (pure), `home-dashboard.db.test.ts` (after a `full` reset).

**Interfaces:**
- Consumes: `STUDY_CONTENT`, `studyLessons`, `shapePages`, `shapeOf`, `SHAPES`, `LessonContent` (Task 4 — `shapePages` takes a lesson and its position, returns `{ kind, title, document, estimatedSeconds? }` pages in shape order); `VersionSeed.coverSubtitle` (Task 3); `HISTORY_PROGRAMS` (name, days, index, id) in `server/fixtures/screens/home-dashboard.ts:60-71`; `lessonId`, `lessonVersionId`, `activityId` from `server/fixtures/base.ts`; `ENROLL_PROGRAM_ID` from `server/fixtures/screens/groups-enroll-program.ts`.
- Produces: `historyLessonVersions` — exported from `home-dashboard.ts`; takes one `HISTORY_PROGRAMS` entry, returns its `VersionSeed` list in lesson order.

**Behaviour:**
- `STUDY_CONTENT` gains one list per history program, keyed by its exact name (the curly apostrophe in "The Lord’s Prayer" included), with exactly its `days` lessons — the counts the first test pins (D9).
- Every lesson added has `title`, `text` and `prompt`; a 2–6-word title unique in its study, never "Day N", never "Grace"; an `excerpt` of 1–5 consecutive KJV verses (one string per verse, no verse number) where `shapeOf(position)` is 1, 3 or 5; a `poll` (question, 2–4 options) where it is 3 or 5; wording that differs lesson to lesson (D10).
- A study on a book or passage gives every lesson a `reference` in it; the two topical studies (prayer, parables) give one wherever the lesson has an excerpt (D10).
- `historyLessonVersions(p)`: one version per lesson n — id `lessonVersionId(p.index, n)`, lesson `lessonId(p.index, n)`, number 1, `title` and `coverSubtitle` (the `reference`) from the content, activities = `shapePages(content, n)` in order, each with `activityKey` `activityId(p.index, n, order)` and row id `fixtureId('contentActivity', (p.index × 1000 + n) × 10 + order)`, order from 1. The shapes are used as written (D10).
- `home-dashboard.ts` passes `historyLessonVersions(p)` to `publishProgramVersion` in place of the "Day N" versions; nothing else in the layer changes — no progress or analytics row (D13).
- Romans in 12 Days is untouched: "Day N" titles, no cover, no pages (D8).

**Tests:**
- `the ten list studies have their lesson counts and obey the table's rules` — in `study-content.test.ts`, with its `each` helper (D9, D10)

```ts
const LIST: Array<[string, number]> = [
  ['The Sermon on the Mount', 14], ['Psalms of Ascent', 15], ['Acts: The Early Church', 28], ['Prayer That Changes Things', 21],
  ['Parables of Jesus', 18], ['Genesis: Beginnings', 24], ['James: Faith at Work', 15], ['Philippians: Joy', 16],
  ['Ruth and Esther', 20], ['The Lord’s Prayer', 14],
]

it("the ten list studies have their lesson counts and obey the table's rules", () => {
  expect(LIST.map(([name]) => studyLessons(name).length)).toEqual(LIST.map(([, days]) => days))
  expect(Object.keys(STUDY_CONTENT)).toHaveLength(12)
  for (const { name, lesson, position } of each(LIST.map(([n]) => n))) {
    const words = lesson.title.trim().split(/\s+/).length
    expect(words >= 2 && words <= 6, `${name}: ${lesson.title}`).toBe(true)
    expect(lesson.title).not.toMatch(/^Day \d+$|grace/i)
    const pages = shapePages(lesson, position)
    expect(pages.map((p) => p.kind)).toEqual(SHAPES[shapeOf(position)])
    for (const p of pages) expect(parseActivityDocument(p.document, p.kind).ok, `${lesson.title} ${p.kind}`).toBe(true)
    if (lesson.excerpt) {
      expect([1, 2, 3, 4, 5]).toContain(lesson.excerpt.verses.length)
      expect(lesson.excerpt.verses.length).toBe(lesson.excerpt.verseEnd - lesson.excerpt.verseStart + 1)
      expect(lesson.reference, lesson.title).toBeTruthy()
    }
  }
  for (const [name] of LIST) expect(new Set(studyLessons(name).map((l) => l.title)).size).toBe(studyLessons(name).length)
})
```

- `a history program's versions carry the table's lessons` — in `home-dashboard.test.ts`: titles, ids, kinds (D10)

```ts
it("a history program's versions carry the table's lessons", () => {
  const p = HISTORY_PROGRAMS[0]
  const versions = historyLessonVersions(p)
  expect(versions.map((v) => v.title)).toEqual(studyLessons(p.name).map((l) => l.title))
  expect(versions[2]).toMatchObject({ id: lessonVersionId(p.index, 3), lessonId: lessonId(p.index, 3), number: 1 })
  expect(versions[2].activities!.map((a) => a.kind)).toEqual(['bible', 'poll', 'text'])
  expect(versions[2].activities!.map((a) => a.activityKey)).toEqual([1, 2, 3].map((o) => activityId(p.index, 3, o)))
  expect(versions[2].activities![0].id).toBe(fixtureId('contentActivity', 1000031))
  expect(versions[2].coverSubtitle).toBe(studyLessons(p.name)[2].reference)
})
```

- `after a full reset the list studies hold real lessons and Romans stays bare` — in `home-dashboard.db.test.ts` (D8, D9, D10)

```ts
it('after a full reset the list studies hold real lessons and Romans stays bare', async () => {
  const lessons = await db.prisma.lesson.findMany({ where: { programId: { in: HISTORY_PROGRAMS.map((p) => p.id) } }, select: { id: true } })
  const list = await db.prisma.lessonVersion.findMany({ where: { lessonId: { in: lessons.map((l) => l.id) } } })
  expect(list).toHaveLength(185)
  expect(list.filter((v) => /^Day \d+$/.test(v.title))).toEqual([])
  expect(await db.prisma.contentActivity.count({ where: { lessonVersionId: { in: list.map((v) => v.id) }, kind: 'cover' } })).toBe(185)
  expect(await db.prisma.contentActivity.count({ where: { lessonVersionId: { in: list.map((v) => v.id) } } })).toBeGreaterThanOrEqual(555)
  const romans = await db.prisma.lessonVersion.findMany({ where: { lesson: { programId: ENROLL_PROGRAM_ID } } })
  expect(romans.map((v) => v.title).sort()).toEqual(Array.from({ length: 12 }, (_, i) => `Day ${i + 1}`).sort())
}, 180_000)
```

- [ ] **Step 1: Write the listed tests** — one in each of the three test files; the DB one inside the suite's existing `full`-reset setup
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/study-content.test.ts fixtures/__tests__/home-dashboard.test.ts`, watch them fail** — FAIL, `historyLessonVersions` is not exported
- [ ] **Step 3: Add the ten studies' lessons to `STUDY_CONTENT` in `study-content.ts`**
- [ ] **Step 4: Implement `historyLessonVersions` in `home-dashboard.ts` and pass it to `publishProgramVersion`**
- [ ] **Step 5: Run `cd server && npx vitest run fixtures/__tests__` and `cd server && npx tsc --noEmit -p fixtures`, watch them pass** — PASS; update only a DB pin this task moved (DB suites skip without `FIXTURES_TEST_DATABASE_URL`: then update by reading and say so)
- [ ] **Step 6: Commit** — `feat(fixtures-covers-and-themes): the ten list studies get real lessons`
