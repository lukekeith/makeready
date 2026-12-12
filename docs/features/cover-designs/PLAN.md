# cover-designs — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A leader editing a lesson cover on iPhone picks one of 18 finished designs from a tall sheet of live previews, swaps the photo, toggles the date line and subtitle, and is done.

**Architecture:** The cover document's `theme` carries a design id; the renderer (`CoverPage`, d2m-built) owns 18 public `CoverDesign` recipes and the document stores only the id, the leader's text overrides, two switches and a date format. The server widens the cover schema (stored exactly as sent), serves five starter photos from the MakeReady media library via `GET /api/media/stock`, and ships a one-time migration script the owner runs after the iPhone release. The iPhone app gets the d2m views first (one handover), then the model, then the container wiring.

**Tech Stack:** server — Express + zod + Prisma, vitest, R2 via `createMakeReadyMedia`; iphone — SwiftUI `@Observable` containers + Actions, d2m-built `MakeReadyUI`, UI 2.0 `hostedOverlay`, XCTest (`MakeReadyCaptureTests`).

**Spec:** docs/features/cover-designs/SPEC.md (code map: `.builder/cover-designs/audit-digest.md`; design values: `docs/features/lesson-themes/design-proof.html` §Covers)

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(cover-designs): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–4 | the cover schema takes 18 designs, switches and a date format (stored as sent); five stock photos live in the MakeReady library behind `GET /api/media/stock`; the D9 migration script exists; fixtures carry the walk's covers — **contract frozen** |
| 2 | iphone | 5 | d2m has landed `CoverDesign` + 18 designs in `CoverPage`, the new ThemeSheet, the two cover bars, Edit lesson without a theme picker, and C-172 removed |
| 3 | server | 12 | the cover schema accepts any well-formed design id (D21) — **contract re-frozen** |
| 4 | iphone | 13 | d2m has landed an open `CoverTheme`, unknown ids drawn as `middle`, and the six line-art designs — 24 in the catalogue (D1, D21, D22) |
| 5 | iphone | 6–8 | the cover model decodes and writes the new fields, applies and resets designs, resolves the date line; stock photos load into `AppState` |
| 6 | iphone | 9–11 | the editor opens the ThemeSheet, applies designs, hosts Elements; the scheduled date reaches every cover surface; Edit lesson creates a D15 cover |

---

### Task 1: Cover schema — 18 designs, switches, date format, stored as sent
App: server
Phase: 1
Recipe: test-driven-development · tiny
Decisions: D1, D2, D7, D8, D10, D12

**Files:**
- Modify: `server/src/services/activity-document.ts:309-322` — the `cover` zod object
- Test: `server/src/services/__tests__/activity-document.test.ts:515-545` — the `cover kind` describe
- Test: `server/test/lesson-cover.test.ts` — a save round-trip

**Interfaces:**
- Produces: the frozen cover content contract (SPEC §Contract row 1), verbatim:

```
{type:'cover', theme: <18 ids> | 'top' | 'bottom',
 eyebrow:{text?: string≤60|null (legacy, D10), visible?: bool=true, format?: 'day'|'monthDay'|'weekday'|'year'|'monthYear'='day', font?, color?},
 title:{font?, color?, size?: 20–72},
 subtitle:{text≤160, visible?: bool=true, font?, color?, size?: 12–28}}
18 ids: middle center poster viewfinder whisper band split arch polaroid porthole tint horizon halo evergreen frame numeral stack notebook
```

**Behaviour:**
- `theme` accepts exactly the 18 ids plus `top` and `bottom`; anything else is a 400 on `content.theme` (D1, D2, D10)
- `eyebrow.text` becomes optional; when present it stays `min(1).max(60).nullable()` as today (D10)
- `eyebrow.visible`, `subtitle.visible` are optional booleans; `eyebrow.format` is an optional enum of the five values (D7, D8)
- `title.size` int 20–72; `subtitle.size` stays 12–28 (D12)
- the document is stored exactly as sent — no rewrite of `top`/`bottom`, no stripping of `eyebrow.text` (D10)

**Tests:**
- `a cover validates for every design id and the two legacy ids` (D1, D10)

```ts
it('a cover validates for every design id and the two legacy ids', () => {
  const ids = ['middle','center','poster','viewfinder','whisper','band','split','arch','polaroid','porthole','tint','horizon','halo','evergreen','frame','numeral','stack','notebook','top','bottom']
  for (const theme of ids) expect(parseActivityDocument(cover({ theme }), 'cover').ok).toBe(true)
  expect(parseActivityDocument(cover({ theme: 'left' }), 'cover').ok).toBe(false)
})
```

- `eyebrow text is optional; switches and format validate` (D7, D8, D10)

```ts
it('eyebrow text is optional; switches and format validate', () => {
  expect(parseActivityDocument(cover({ eyebrow: { visible: false, format: 'monthYear' }, subtitle: { text: '', visible: false } }), 'cover').ok).toBe(true)
  for (const format of ['day','monthDay','weekday','year','monthYear']) expect(parseActivityDocument(cover({ eyebrow: { format } }), 'cover').ok).toBe(true)
  expect(parseActivityDocument(cover({ eyebrow: { format: 'month' } }), 'cover').ok).toBe(false)
  expect(parseActivityDocument(cover({ eyebrow: { visible: 'yes' } }), 'cover').ok).toBe(false)
  expect(parseActivityDocument(cover({ subtitle: { text: '', visible: 1 } }), 'cover').ok).toBe(false)
  expect(parseActivityDocument(cover({ eyebrow: { text: 'x'.repeat(61) } }), 'cover').ok).toBe(false)
})
```

- `title size widens to 20–72` — replaces the 24/56 range-end cases (D12)

```ts
it('title size widens to 20–72', () => {
  for (const size of [20, 72]) expect(parseActivityDocument(cover({ title: { size } }), 'cover').ok).toBe(true)
  for (const size of [19, 73, 40.5]) expect(parseActivityDocument(cover({ title: { size } }), 'cover').ok).toBe(false)
})
```

- `a cover saved with top and a typed eyebrow is stored unchanged` — in `lesson-cover.test.ts`, through the existing `post` helper (D10)

```ts
it('a cover saved with top and a typed eyebrow is stored unchanged', async () => {
  const res = await post(a, versionId, { kind: 'cover', title: 'Cover', document: cover({ theme: 'top', eyebrow: { text: 'WEEK ONE' } }) })
  expect(res.status).toBe(201)
  const row = await prisma.contentActivity.findUniqueOrThrow({ where: { id: res.body.data.id } })
  expect((row.document as any).content.theme).toBe('top')
  expect((row.document as any).content.eyebrow.text).toBe('WEEK ONE')
})
```

- [ ] **Step 1: Write the listed tests**; update the existing 24/56 range-end and out-of-range cases to 20/72 and 19/73
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts test/lesson-cover.test.ts`, watch them fail**
- [ ] **Step 3: Widen the `cover` zod object to the Behaviour**
- [ ] **Step 4: Run the same command, watch them pass**; `docker restart makeready-server`
- [ ] **Step 5: Commit** — `feat(cover-designs): cover schema takes 18 designs, switches and date format`

### Task 2: Stock photos in the MakeReady library + `GET /api/media/stock`
App: server
Phase: 1
Recipe: api
Decisions: D11

Build-time risk F9 rides here: download the five Unsplash photos (mountain ridge, alpine river, night lake, night lake wide, milky way — landscape, ≥2000 px wide, Unsplash licence). If they cannot be fetched, commit same-size solid JPEG placeholders and say so in the report as an owner step ("swap the five stock placeholders").

**Files:**
- Create: `server/fixtures/images/stock/{ridge,river,lake,lake-wide,milkyway}.jpg` — the originals
- Create: `server/fixtures/images/stock/manifest.json` — `[{id, title, file, sourceUrl, photographer, licence: "Unsplash License"}]`
- Create: `server/src/services/stock-photos.ts` — the stock list, the idempotent import, `listStock()`
- Modify: `server/src/services/makeready-media.ts:18-87` — `MakeReadyMediaInput` gains optional `stockId`, written to `exifData.stockId`
- Modify: `server/src/routes/media.ts` — `GET /media/stock` beside `/media/browse` (:338), before `/media/:mediaId` (:489)
- Create: `server/src/scripts/media-stock-import.ts` + `server/package.json` script `media:stock:import` (`tsx src/scripts/media-stock-import.ts`; staging/prod `node dist/scripts/media-stock-import.js`)
- Test: `server/test/media-stock.test.ts`

**Interfaces:**
- Consumes: `createMakeReadyMedia`, `ensureMakeReadyOrg`, `MAKEREADY_ORG_ID`, `MAKEREADY_SYSTEM_USER_ID` (existing)
- Produces: `STOCK_PHOTOS` — the five `{id, title, file, width, height}`; ids exactly `ridge`, `river`, `lake`, `lake-wide`, `milkyway` (proof slots m1–m5 in that order). `findByStockId(id)` — the MakeReady-library row whose `exifData.stockId` is `id`, or null. `importStockPhotos(readFile?)` — returns `{created, skipped, repaired}`; creates missing rows tagged `stock`, re-writes variants when the R2 object is gone (as `importFromCatalog`). `listStock()` — returns the contract's `stock` array.
- Produces: the frozen endpoint (SPEC §Contract row 2), verbatim:

```
GET /api/media/stock   auth: signed in (requireAuth)
200 {success: true, stock: [{id, mediaId, url, thumbnailUrl, width, height}]}  — the five MakeReady-library stock rows, in STOCK_PHOTOS order; a stock id whose row is missing is omitted
401 when not signed in
```

**Behaviour:**
- rows live in `MAKEREADY_ORG_ID`, uploaded by `MAKEREADY_SYSTEM_USER_ID`, tag `stock`, `exifData.stockId` = the stock id; no schema change (D11)
- the import is idempotent: a second run creates nothing (D11)
- any signed-in user may list; the route is thin and calls `listStock()` (D11)
- a leader of another org may save a cover whose `background.image.mediaId` is a stock row — `assertDocumentMediaAllowed` already allows the MakeReady org; this task proves it, changes nothing there (D11)

**Tests:**
- `the stock import creates five rows once` (D11)

```ts
it('the stock import creates five rows once', async () => {
  expect(await importStockPhotos()).toMatchObject({ created: 5 })
  expect(await importStockPhotos()).toMatchObject({ created: 0, skipped: 5 })
  const rows = await prisma.media.findMany({ where: { organizationId: MAKEREADY_ORG_ID, exifData: { path: ['stockId'], not: Prisma.AnyNull } } })
  expect(rows.map((r) => (r.exifData as any).stockId).sort()).toEqual(['lake', 'lake-wide', 'milkyway', 'ridge', 'river'])
})
```

- `GET /api/media/stock returns the five rows with media ids` (D11)

```ts
it('GET /api/media/stock returns the five rows with media ids', async () => {
  const res = await request(app).get('/api/media/stock').set('Authorization', bearer(leader.token))
  expect(res.status).toBe(200)
  expect(res.body.stock.map((s: any) => s.id)).toEqual(['ridge', 'river', 'lake', 'lake-wide', 'milkyway'])
  for (const s of res.body.stock) expect(s).toMatchObject({ mediaId: expect.any(String), url: expect.any(String), width: expect.any(Number), height: expect.any(Number) })
})
```

- `a missing stock row is omitted; unauthenticated is 401` (D11)

```ts
it('a missing stock row is omitted; unauthenticated is 401', async () => {
  await prisma.media.delete({ where: { id: (await findByStockId('lake'))!.id } })
  const res = await request(app).get('/api/media/stock').set('Authorization', bearer(leader.token))
  expect(res.body.stock.map((s: any) => s.id)).not.toContain('lake')
  expect((await request(app).get('/api/media/stock')).status).toBe(401)
})
```

- `a leader of another org saves a cover whose image is a stock media id` (D11)

```ts
it('a leader of another org saves a cover whose image is a stock media id', async () => {
  const mediaId = (await findByStockId('river'))!.id
  const res = await request(app).post(`/api/lesson-versions/${versionId}/activities`).set('Authorization', bearer(w.leader.token))
    .send({ kind: 'cover', title: 'Cover', document: cover({ theme: 'band' }, { background: { color: '#1C1C1E', image: { mediaId } } }) })
  expect(res.status).toBe(201)
})
```

- [ ] **Step 1: Fetch the five photos into `server/fixtures/images/stock/` and write `manifest.json`** (placeholders per F9 if the fetch fails)
- [ ] **Step 2: Write the listed tests** — mock R2 as `server/test/makeready-media.test.ts` does
- [ ] **Step 3: Run `cd server && npx vitest run test/media-stock.test.ts`, watch them fail**
- [ ] **Step 4: Implement `stock-photos.ts`, the `stockId` input, the route and the import script**
- [ ] **Step 5: Run the same command, watch them pass**; `docker restart makeready-server`
- [ ] **Step 6: Commit** — `feat(cover-designs): stock photos in the MakeReady library and GET /api/media/stock`

### Task 3: One-time migration script `migrate:cover-designs`
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D9, D10

**Files:**
- Create: `server/src/scripts/migrate-cover-designs.ts` — the script, modelled on `server/src/scripts/convert-bible-flow.ts`
- Modify: `server/package.json` — `"migrate:cover-designs": "tsx src/scripts/migrate-cover-designs.ts"`
- Test: `server/test/migrate-cover-designs.test.ts`

**Interfaces:**
- Consumes: `hashLessonContent` (existing), the `activity_document_backups` table, the publish lock used by `convert-bible-flow.ts:177-195`
- Produces: `migrateCoverDesigns({ mode: 'dry-run' | 'apply' | 'restore', programIds? })` — returns `{ mode, counts: { scanned, changed, unchanged, restored }, documents: [{ id, outcome: 'changed' | 'unchanged' | 'restored' }] }`. `migrateCoverContent(content)` — pure: returns the rewritten content, or null when nothing changes.

**Behaviour:**
- scope: `content_activities` of kind `cover`, every version (draft, published, group-owned); covers exist nowhere else (D9)
- `migrateCoverContent`: `theme` `top`→`numeral`, `bottom`→`band`; `eyebrow.text` removed; `eyebrow.visible` and `subtitle.visible` set true where absent; `eyebrow.format` set `day` where absent; every other key kept (D9)
- dry run by default, nothing written; `--apply` writes; `--restore` puts back each backup whose page is untouched since; `--apply` and `--restore` together throw (D9)
- one transaction per program under the publish lock; raw-SQL update leaving `updatedAt` untouched; backup to `activity_document_backups` reason `cover-designs` before writing; `contentHash` recomputed on every changed version (D9)
- idempotent: a second `--apply` changes nothing (D9)
- the script is never run at deploy; the owner runs it after the iPhone release (D9, D10) — say so in the file's header comment with both run lines

**Pattern:**
- `server/src/scripts/convert-bible-flow.ts:75-195` — writeDocument, rehash, backup upsert, restore, per-program lock
- `server/test/convert-bible-flow.test.ts` — world seeding and hash assertions

**Tests:**
- `migrateCoverContent rewrites a legacy cover and leaves a new one alone` (D9)

```ts
it('migrateCoverContent rewrites a legacy cover and leaves a new one alone', () => {
  expect(migrateCoverContent({ type: 'cover', theme: 'top', eyebrow: { text: 'WEEK 1', font: 'serif' }, title: {}, subtitle: { text: 's' } }))
    .toEqual({ type: 'cover', theme: 'numeral', eyebrow: { font: 'serif', visible: true, format: 'day' }, title: {}, subtitle: { text: 's', visible: true } })
  expect(migrateCoverContent({ type: 'cover', theme: 'bottom', eyebrow: { text: null }, title: {}, subtitle: { text: '' } })!.theme).toBe('band')
  expect(migrateCoverContent({ type: 'cover', theme: 'halo', eyebrow: { visible: false, format: 'year' }, title: {}, subtitle: { text: '', visible: true } })).toBeNull()
})
```

- `dry run counts and writes nothing; apply rewrites, backs up and rehashes; a second apply changes nothing` (D9)

```ts
it('dry run counts and writes nothing; apply rewrites, backs up and rehashes; a second apply changes nothing', async () => {
  const dry = await migrateCoverDesigns({ mode: 'dry-run', programIds })
  expect(dry.counts.changed).toBe(3)
  expect((await documentOf(rowIds.published)).content.theme).toBe('top')
  const applied = await migrateCoverDesigns({ mode: 'apply', programIds })
  expect(applied.counts.changed).toBe(3)
  expect((await documentOf(rowIds.published)).content.theme).toBe('numeral')
  expect(await prisma.activityDocumentBackup.count({ where: { reason: 'cover-designs' } })).toBe(3)
  for (const v of Object.values(versionIds)) expect(await hashOf(v)).toBe(await recomputed(v))
  expect((await migrateCoverDesigns({ mode: 'apply', programIds })).counts.changed).toBe(0)
})
```

- `restore puts the original back` (D9)

```ts
it('restore puts the original back', async () => {
  await migrateCoverDesigns({ mode: 'apply', programIds })
  await migrateCoverDesigns({ mode: 'restore', programIds })
  expect((await documentOf(rowIds.draft)).content.eyebrow.text).toBe('WEEK ONE')
})
```

- [ ] **Step 1: Write the listed tests** — seed a published, a draft and a group-owned cover (themes `top`, `bottom`, `middle` with `eyebrow.text: 'WEEK ONE'`) as `convert-bible-flow.test.ts` seeds
- [ ] **Step 2: Run `cd server && npx vitest run test/migrate-cover-designs.test.ts`, watch them fail**
- [ ] **Step 3: Implement the script to the Behaviour**
- [ ] **Step 4: Run the same command, watch them pass**
- [ ] **Step 5: Commit** — `feat(cover-designs): migrate:cover-designs one-time script`

### Task 4: Fixtures — stock import on reset, the walk's covers; freeze the contract
App: server
Phase: 1
Recipe: REFERENCE §Walk readiness · server/fixtures/README.md
Decisions: D9, D10, D11, D15

Build-time risk F10 rides here: the walk env's fixtures reset skips images when no `R2_*` variable reaches it (`server/fixtures/images.ts:1-22`). `agent_walk.env` carries `R2_ENDPOINT` etc. — confirm the stock import runs under it; if `images.ts`'s gate would skip it, make the stock import read the R2 env explicitly.

**Files:**
- Modify: `server/fixtures/images.ts` — the reset calls `importStockPhotos()` when storage is configured
- Modify: `server/fixtures/screens/activities-editor.ts:28-48,100-130` — two more lessons in the Cover Samples program, each with one cover (a lesson holds one cover, `lesson-version.service.ts:298`)
- Modify: `server/fixtures/ids.ts:116-118` — ids for the two lessons and versions
- Test: `server/fixtures/__tests__/activities-screens.db.test.ts:55-64`

**Interfaces:**
- Consumes: `importStockPhotos` (Task 2)
- Produces: fixture ids `coverPlainLessonId`/`coverPlainLessonVersionId` ("Cover Samples — Plain": cover `theme: 'middle'`, background `{color: '#1C1C1E'}` only, `eyebrow: {visible: true, format: 'day'}`, `subtitle: {text: 'John 10:1-18', visible: true}`) and `coverLegacyLessonId`/`coverLegacyLessonVersionId` ("Cover Samples — Old layout": cover written raw with `theme: 'top'`, `eyebrow: {text: 'WEEK ONE'}`, `subtitle: {text: 'Psalm 23'}`) — the walk's steps 2 and 6

**Behaviour:**
- both new covers are written raw (as stored), not migrated (D9, D10)
- lesson positions 3 and 4 in the same program; dates from `ctx.now`; no new orgs or users (fixtures house rule)
- a reset with storage configured leaves five stock rows (D11)

**Tests:**
- `the Cover Samples program carries a plain cover and a legacy top cover` (D10, D15)

```ts
it('the Cover Samples program carries a plain cover and a legacy top cover', async () => {
  const plain = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: ids.activitiesEditor.coverPlainLessonVersionId, kind: 'cover' } })
  expect((plain.document as any).background).toEqual({ color: '#1C1C1E' })
  expect(parseActivityDocument(plain.document, 'cover')).toMatchObject({ ok: true })
  const legacy = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: ids.activitiesEditor.coverLegacyLessonVersionId, kind: 'cover' } })
  expect((legacy.document as any).content).toMatchObject({ theme: 'top', eyebrow: { text: 'WEEK ONE' } })
})
```

- [ ] **Step 1: Write the test**
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/activities-screens.db.test.ts`, watch it fail**
- [ ] **Step 3: Add the lessons, ids and the stock import on reset; check F10 against `agent_walk.env`**
- [ ] **Step 4: Run it, watch it pass**; `npx --no-install tsc --noEmit -p fixtures`
- [ ] **Step 5: Commit** — `feat(cover-designs): fixtures carry the walk's covers and stock photos`; then record the freeze: `node "$BUILDER_DIR"/scripts/advance.mjs docs/features/cover-designs --set "contract=frozen <YYYY-MM-DD>" --head --commit "chore(cover-designs): contract frozen"`

### Task 5: d2m handover — CoverPage designs, ThemeSheet, cover bars, Edit lesson, C-172 removed
App: iphone
Phase: 2
Recipe: d2m-channel (`check_project_change` → `request_project_change` → `wait_project_change`); main context only — implementers have no MCP
Decisions: D1, D3, D6, D6a, D7, D13, D14, D16, D17, D19, D20

Under `--agent-walk` the agent walk stands in for the owner's screen approval; the request still asks d2m for its captures. Build-time risk F11 is noted in the request: 18 live CoverPage canvases in one grid may stutter; the ThemeSheet stays generic over its card view so the container can pass pre-rendered images (Task 10).

**Files:**
- Create: `docs/features/cover-designs/d2m-request.md` — the request reference (the five requests below, each with its decisions operationalized), committed before the request
- Modify (by d2m only): `iphone/MakeReadyUI/CoverPage.swift`, new `iphone/MakeReadyUI/ThemeSheet.swift`, `iphone/MakeReadyUI/Screens/Activities/CoverEditorScreen.swift`, `iphone/MakeReadyUI/Screens/Fields/EditLessonScreen.swift`, `iphone/MakeReadyCaptureTests/ViewRegistry.swift`, `iphone/MakeReady.xcodeproj/project.pbxproj`; removes `iphone/MakeReadyUI/CoverThemePicker.swift`

**Interfaces:**
- Produces (names asked of d2m; later tasks use what d2m lands, adjusting only names — record the landed names in the ledger):
  - `CoverTheme` — `String` raw-valued, 18 cases named as the ids, in `CoverPage.swift` (D17)
  - `CoverDesign` — `static func of(_ theme: CoverTheme) -> CoverDesign`; `family: Family` (`.fullPhoto`, `.photoShape`, `.colourised`, `.solid`); `slot(_ slot: CoverPage.Slot) -> SlotStyle` with `font: String`, `size: CGFloat` (wu), `color: String` (hex), `uppercase: Bool`, `anchor: Anchor` (`.top`, `.centre`, `.bottom`); `wash: (color: String, opacity: Double)?`; `starterStockId: String?` (`ridge` · `river` · `lake` · `lake-wide` · `milkyway`, from proof slots m1–m5); `solidColor: String?`; `baseColor: String?` (D17, D20a)
  - `CoverPage.State` gains `eyebrowVisible: Bool`, `subtitleVisible: Bool`, `day: Int?`; `eyebrow` is the resolved date-line string; the eyebrow is never a tap target (D7, D20c)
  - `ThemeSheet<Card: View>` — `State(selectedId: String?)`, `items: [Item]` (`id`, `title`), `card: (Item) -> Card`, `onSelect(String)`, `onDone()`; header "Designs" + Done, 3 columns, vertical scroll (D3, D19)
  - `CoverEditorScreen.Tool`: `.theme` renamed `.design`, new `.elements`; idle bar `design · background · elements · reset`, editing bar `font · colour` (D6a)
  - `EditLessonScreen.State` loses its theme picker inputs; keeps the cover toggle (D16)

**Behaviour:**
- the 16 new designs carry the proof's values × 440/393; `middle` and `center` keep today's wu values (D1, D14)
- only the five font keys, with the weights and italics the proof fixes (D13)
- shaped designs clip the image to their window on the base colour; an image on a solid design draws full-bleed behind its shapes with the cover's wash (D20a, D20b)
- `numeral`'s number and `split`'s seal ARE the date line: `day` → zero-padded two digits / "DAY" over the number; another format → that text in the same element, fitted to two lines; off or no day → hidden (D20c)
- date line or subtitle off → hidden everywhere, no placeholder, no tap target (D7)

**Tests:**
- d2m's own capture and contract tests for each view; then here: the cover bar's tools in both states (D6a)

```swift
func testCoverBarToolIdsForDesigns() {
    XCTAssertEqual(CoverToolStripFixture.toolIds(editing: false), ["design", "background", "elements", "reset"])
    XCTAssertEqual(CoverToolStripFixture.toolIds(editing: true), ["font", "colour"])
}
```

- every theme has a recipe, and the stock ids are the server's five (D17, D11)

```swift
func testEveryDesignHasARecipe() {
    XCTAssertEqual(CoverTheme.allCases.count, 18)
    let starters = Set(CoverTheme.allCases.compactMap { CoverDesign.of($0).starterStockId })
    XCTAssertTrue(starters.isSubset(of: ["ridge", "river", "lake", "lake-wide", "milkyway"]))
    XCTAssertNil(CoverDesign.of(.frame).starterStockId)
    XCTAssertEqual(CoverDesign.of(.tint).wash?.opacity, 0.80)
    XCTAssertEqual(CoverDesign.of(.halo).wash?.opacity, 0.82)
}
```

- [ ] **Step 1: Write `d2m-request.md` and commit it** — `docs(cover-designs): d2m request`
- [ ] **Step 2: `check_project_change` per subject, then one `request_project_change`** — subjects in order: cover-page (C-173), `new:theme-sheet`, cover-editor, edit-lesson, C-172 removal; references: `d2m-request.md`, `SPEC.md`, `docs/features/lesson-themes/design-proof.html` on the branch
- [ ] **Step 3: `wait_project_change`** — answer questions from SPEC §Decisions; retry failures; call again on `timedOut`
- [ ] **Step 4: Add the two tests to `MakeReadyCaptureTests` against what landed; run them through the verifier's commit tier (`iphone-xctest`), watch them pass**; `npm run ios:build-check`
- [ ] **Step 5: Commit** — `test(cover-designs): cover bar and design recipes`

### Task 6: CoverContent reads the new fields; the date-line resolver; a D15 new cover
App: iphone
Phase: 5
Recipe: test-driven-development
Decisions: D2, D8, D10, D15

**Files:**
- Modify: `iphone/MakeReady/State/Models/CoverContent.swift` — new fields, legacy mapping, resolver
- Create: `iphone/MakeReady/State/Models/CoverDateLine.swift` — the format enum and resolver
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift:538-556` — `cover()` writes the D15 shape
- Test: `iphone/MakeReadyCaptureTests/ActivityDocumentTests.swift:40-70`, new `iphone/MakeReadyCaptureTests/CoverDateLineTests.swift`, `iphone/MakeReadyCaptureTests/EditLessonContractTests.swift:13-14`

**Interfaces:**
- Consumes: `CoverTheme`, `CoverDesign` (Task 5)
- Produces: `CoverDateLine.Format` — `String` raw-valued `day`, `monthDay`, `weekday`, `year`, `monthYear`. `CoverDateLine.text(format:day:date:uppercase:) -> String?` — nil when `format == .day` and `day` is nil. `CoverContent` gains `eyebrowVisible: Bool`, `subtitleVisible: Bool`, `eyebrowFormat: CoverDateLine.Format`; `eyebrowText` stays readable (legacy) but no reader shows it. `ActivityDocument.cover()` — no theme parameter.

**Behaviour:**
- `top` decodes as `.numeral`, `bottom` as `.band`; an unknown id still throws (D10)
- absent `visible` → true; absent or unknown `format` → `.day` (D8)
- `day` → "Day 3"; `monthDay` → "Jun 5"; `weekday` → "Sunday"; `year` → "2026"; `monthYear` → "Mar 2026"; formatter `Locale(identifier: "en_US")`, `static` formatters; `uppercase` upper-cases the result (D8)
- `cover()` writes `theme: middle`, background `{color: #1C1C1E}`, `eyebrow: {visible: true, format: "day"}`, `title: {}`, `subtitle: {text: "", visible: true}` — no `eyebrow.text` (D15)

**Tests:**
- `testLegacyThemesReadAsNewDesigns` (D10)

```swift
func testLegacyThemesReadAsNewDesigns() throws {
    XCTAssertEqual(try decodeCover(#"{"type":"cover","theme":"top","eyebrow":{"text":"W1"},"title":{},"subtitle":{"text":""}}"#).theme, .numeral)
    XCTAssertEqual(try decodeCover(#"{"type":"cover","theme":"bottom","eyebrow":{},"title":{},"subtitle":{"text":""}}"#).theme, .band)
    XCTAssertThrowsError(try decodeCover(#"{"type":"cover","theme":"left","eyebrow":{},"title":{},"subtitle":{"text":""}}"#))
}
```

- `testSwitchesAndFormatDefault` (D8)

```swift
func testSwitchesAndFormatDefault() throws {
    let c = try decodeCover(#"{"type":"cover","theme":"halo","eyebrow":{},"title":{},"subtitle":{"text":""}}"#)
    XCTAssertTrue(c.eyebrowVisible); XCTAssertTrue(c.subtitleVisible); XCTAssertEqual(c.eyebrowFormat, .day)
    let off = try decodeCover(#"{"type":"cover","theme":"halo","eyebrow":{"visible":false,"format":"year"},"title":{},"subtitle":{"text":"","visible":false}}"#)
    XCTAssertFalse(off.eyebrowVisible); XCTAssertFalse(off.subtitleVisible); XCTAssertEqual(off.eyebrowFormat, .year)
}
```

- `testEachFormatOnAFixedDate` (D8)

```swift
func testEachFormatOnAFixedDate() {
    let date = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 3, day: 1).date!
    XCTAssertEqual(CoverDateLine.text(format: .day, day: 3, date: date, uppercase: false), "Day 3")
    XCTAssertEqual(CoverDateLine.text(format: .monthDay, day: 3, date: date, uppercase: false), "Mar 1")
    XCTAssertEqual(CoverDateLine.text(format: .weekday, day: 3, date: date, uppercase: false), "Sunday")
    XCTAssertEqual(CoverDateLine.text(format: .year, day: 3, date: date, uppercase: false), "2026")
    XCTAssertEqual(CoverDateLine.text(format: .monthYear, day: 3, date: date, uppercase: true), "MAR 2026")
    XCTAssertNil(CoverDateLine.text(format: .day, day: nil, date: date, uppercase: false))
}
```

- `testNewCoverShape` (D15)

```swift
func testNewCoverShape() {
    let raw = ActivityDocument.cover().raw
    XCTAssertEqual(raw[path: ["content", "theme"]], .string("middle"))
    XCTAssertEqual(raw[path: ["content", "eyebrow"]], .object(["visible": .bool(true), "format": .string("day")]))
    XCTAssertEqual(raw[path: ["content", "subtitle", "visible"]], .bool(true))
    XCTAssertEqual(raw[path: ["background"]], .object(["color": .string("#1C1C1E")]))
}
```

- `EditLessonContractTests` asserts the catalogue's ids in order — the 24 after Task 13 (D1, D21)

- [ ] **Step 1: Write the listed tests**; update `EditLessonContractTests:13-14` to the catalogue's ids (24 after Task 13)
- [ ] **Step 2: Run them through the verifier's commit tier (`iphone-xctest`), watch them fail**
- [ ] **Step 3: Implement `CoverDateLine`, the decoding and `cover()`**; fix `cover(theme:)` callers to `cover()`
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(cover-designs): cover content reads designs, switches and date format`

### Task 7: CoverEditModel — apply a design, Reset to it, Elements, size range
App: iphone
Phase: 5
Recipe: test-driven-development
Decisions: D4, D5, D6, D7, D8, D12

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/CoverEditModel.swift`
- Test: `iphone/MakeReadyCaptureTests/CoverEditModelTests.swift`

**Interfaces:**
- Consumes: `CoverDesign` (Task 5), `CoverDateLine.Format` (Task 6)
- Produces: `applyDesign(_ theme: CoverTheme, starterMediaId: String?)`; `resetToDesign()`; `setEyebrowVisible(Bool)`, `setSubtitleVisible(Bool)`, `setEyebrowFormat(CoverDateLine.Format)`; `static sizeRange(of:)` title `20...72`; `defaultSize(of:)` reads the recipe for the current theme. Removed: `setEyebrow`, `eyebrowLimit`, `setTheme`, `resetLook`.

**Behaviour:**
- `applyDesign` writes `theme`; removes `font`, `color`, `size` from eyebrow, title, subtitle; sets both `visible` true; keeps `eyebrow.format` (D4)
- photo families (full photo, shape, colourised): keep `background.image` if set, else set `background.image.mediaId` to `starterMediaId` (when non-nil); `background.wash` = the recipe's wash, or removed when the recipe has none (D4, D5)
- solid family: remove `background.image`, `gradient`, `wash`; set `background.color` to `solidColor` (D4)
- `resetToDesign` removes every text override and sets both switches true; background and format kept (D6)
- `setSize` clamps title to 20–72 (D12)

**Tests:**
- `testApplyPhotoDesignWithoutImageUsesStarter` (D4)

```swift
func testApplyPhotoDesignWithoutImageUsesStarter() {
    let m = model(.cover())
    m.setFont("mono", slot: .title)
    m.applyDesign(.band, starterMediaId: "stock-river")
    XCTAssertEqual(m.document.raw[path: ["content", "theme"]], .string("band"))
    XCTAssertNil(m.document.raw[path: ["content", "title", "font"]])
    XCTAssertEqual(m.document.raw[path: ["background", "image", "mediaId"]], .string("stock-river"))
}
```

- `testApplyColourisedKeepsImageAndSetsWash` (D4, D5)

```swift
func testApplyColourisedKeepsImageAndSetsWash() {
    let m = model(coverWithImage("m1"))
    m.applyDesign(.tint, starterMediaId: "stock-ridge")
    XCTAssertEqual(m.document.raw[path: ["background", "image", "mediaId"]], .string("m1"))
    XCTAssertEqual(m.document.raw[path: ["background", "wash", "opacity"]], .number(0.80))
}
```

- `testApplySolidClearsImageGradientWash` (D4)

```swift
func testApplySolidClearsImageGradientWash() {
    let m = model(coverWithImage("m1"))
    m.applyDesign(.frame, starterMediaId: nil)
    XCTAssertNil(m.document.raw[path: ["background", "image"]])
    XCTAssertNil(m.document.raw[path: ["background", "wash"]])
    XCTAssertNil(m.document.raw[path: ["background", "gradient"]])
    XCTAssertEqual(m.document.raw[path: ["background", "color"]], .string(CoverDesign.of(.frame).solidColor!))
}
```

- `testResetKeepsBackgroundAndFormat` (D6)

```swift
func testResetKeepsBackgroundAndFormat() {
    let m = model(coverWithImage("m1"))
    m.setEyebrowFormat(.weekday); m.setEyebrowVisible(false); m.setColor("#FF0000", slot: .subtitle)
    m.resetToDesign()
    XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "visible"]], .bool(true))
    XCTAssertEqual(m.document.raw[path: ["content", "eyebrow", "format"]], .string("weekday"))
    XCTAssertNil(m.document.raw[path: ["content", "subtitle", "color"]])
    XCTAssertEqual(m.document.raw[path: ["background", "image", "mediaId"]], .string("m1"))
}
```

- `testTitleSizeClampsTo20Through72` (D12)

```swift
func testTitleSizeClampsTo20Through72() {
    let m = model(.cover())
    m.setSize(90, slot: .title); XCTAssertEqual(m.document.raw[path: ["content", "title", "size"]], .number(72))
    m.setSize(10, slot: .title); XCTAssertEqual(m.document.raw[path: ["content", "title", "size"]], .number(20))
}
```

- [ ] **Step 1: Write the listed tests**; delete the tests of the removed methods
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(cover-designs): cover model applies and resets designs`

### Task 8: Stock photos in AppState — `MediaActions.loadStockPhotos()`
App: iphone
Phase: 5
Recipe: ios-error-surface
Decisions: D4, D11

**Files:**
- Modify: `iphone/MakeReady/State/Actions/MediaActions.swift` — `loadStockPhotos()`
- Modify: `iphone/MakeReady/State/AppState.swift:111,743,1078` — `stockPhotos`, cleared in `clearInMemory()`
- Create: `iphone/MakeReady/State/Models/StockPhoto.swift` — the decoded row
- Test: `iphone/MakeReadyCaptureTests/MediaStockPhotosTests.swift`

**Interfaces:**
- Consumes: `GET /api/media/stock` — the frozen contract row 2 (`{success, stock: [{id, mediaId, url, thumbnailUrl, width, height}]}`)
- Produces: `StockPhoto` (`id`, `mediaId`, `url`, `thumbnailUrl: String?`, `width: Int?`, `height: Int?`); `AppState.stockPhotos: [String: StockPhoto]` keyed by stock id; `MediaActions.loadStockPhotos() async throws` — writes `stockPhotos` and merges each as a `MediaMapEntry` (kind `photo`) into `mediaMap` via `mergeMedia`

**Behaviour:**
- throws on failure so the container decides the surface (D4: `recordError(surface: true)` with Retry); logs through `Log.media`, never `NSLog` (D11)
- a sign-out clears `stockPhotos` (`clearInMemory`) (house rule)

**Tests:**
- `testLoadStockPhotosWritesStateAndMediaMap` (D11)

```swift
func testLoadStockPhotosWritesStateAndMediaMap() async throws {
    api.stub("GET", "/api/media/stock", json: #"{"success":true,"stock":[{"id":"river","mediaId":"m-r","url":"https://img/r.jpeg","thumbnailUrl":null,"width":2400,"height":1600}]}"#)
    try await MediaActions(api: api, state: state).loadStockPhotos()
    XCTAssertEqual(state.stockPhotos["river"]?.mediaId, "m-r")
    XCTAssertEqual(state.mediaMap["m-r"]?.url, "https://img/r.jpeg")
}
```

- `testLoadStockPhotosThrowsOnFailure` (D4)

```swift
func testLoadStockPhotosThrowsOnFailure() async {
    api.stub("GET", "/api/media/stock", status: 500, json: #"{"success":false}"#)
    do { try await MediaActions(api: api, state: state).loadStockPhotos(); XCTFail("expected a throw") } catch {}
    XCTAssertTrue(state.stockPhotos.isEmpty)
}
```

- [ ] **Step 1: Write the listed tests** — `StubAPIClient` as `MediaLoadAllPhotosTests` uses it
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(cover-designs): stock photos load into AppState`

### Task 9: The scheduled date reaches every cover; one date-line resolver; thumbnail key
App: iphone
Phase: 6
Recipe: nav-route
Decisions: D7, D8, D18, D20

**Files:**
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:87,92` — `.activitiesEditor` and `.activityViewer` gain `scheduledDate: Date? = nil`
- Modify: `iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift:112-123` — pass `event.localDate`
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:179-215` — `coverState` takes `date: Date` and resolves the line
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerContainer.swift:278-292` — passes the scheduled date or today
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:33,69-90` — `renderVersion = 9`; the cover key carries the resolved line
- Test: `iphone/MakeReadyCaptureTests/ActivityViewerMapperTests.swift:54-120`, `iphone/MakeReadyCaptureTests/ActivityThumbnailTests.swift:225-260`

**Interfaces:**
- Consumes: `CoverDateLine` (Task 6), `CoverDesign.slot(.eyebrow).uppercase` (Task 5), `CoverPage.State.eyebrowVisible/subtitleVisible/day` (Task 5)
- Produces: `ActivityViewerMapper.coverState(_:lessonTitle:day:date:mode:background:)` — the single resolver; `ActivityThumbnail.key(for:width:lessonTitle:day:dateLine:)` — `dateLine` as query item `l`

**Behaviour:**
- the calendar's Preview and Edit pass `scheduledDate`; every other push passes nil, which means today (D18)
- `coverState` sets `eyebrow` from `CoverDateLine.text(format:day:date:uppercase:)` with the design's case, `eyebrowVisible`/`subtitleVisible` from the content, and `day` (D7, D8, D20c)
- the thumbnail key includes the resolved date line; `renderVersion` is 9 (D20d)

**Tests:**
- `testCoverStateResolvesScheduledDate` (D18)

```swift
func testCoverStateResolvesScheduledDate() throws {
    let content = try decodeCover(#"{"type":"cover","theme":"middle","eyebrow":{"format":"monthDay"},"title":{},"subtitle":{"text":""}}"#)
    let june5 = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 6, day: 5).date!
    let state = ActivityViewerMapper.coverState(content, lessonTitle: "Grace", day: 2, date: june5, mode: .player)
    XCTAssertEqual(state.eyebrow.uppercased(), "JUN 5")
    XCTAssertTrue(state.eyebrowVisible)
}
```

- `testCoverStateHidesSwitchedOffTexts` (D7)

```swift
func testCoverStateHidesSwitchedOffTexts() throws {
    let content = try decodeCover(#"{"type":"cover","theme":"middle","eyebrow":{"visible":false},"title":{},"subtitle":{"text":"s","visible":false}}"#)
    let state = ActivityViewerMapper.coverState(content, lessonTitle: "Grace", day: 2, date: Date(), mode: .player)
    XCTAssertFalse(state.eyebrowVisible); XCTAssertFalse(state.subtitleVisible)
}
```

- `testCoverThumbnailKeyCarriesDateLine` (D20d)

```swift
func testCoverThumbnailKeyCarriesDateLine() {
    let a = ActivityThumbnail.key(for: coverSummary, lessonTitle: "T", day: 1, dateLine: "Jun 5")
    let b = ActivityThumbnail.key(for: coverSummary, lessonTitle: "T", day: 1, dateLine: "Jun 6")
    XCTAssertNotEqual(a, b)
    XCTAssertTrue(a.contains("r=9"))
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Widen the routes, pass the date from the calendar, resolve in `coverState`, update the thumbnail key and its callers** (`ActivityNewContainer:66`, `ActivitySortContainer:124`, `LessonSortContainer:203`, `StudyProgramHomeContainer:260`, `ActivitiesEditorContainer:138`, `LessonPageImages:27`)
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(cover-designs): scheduled date drives the cover's date line`

### Task 10: Editor wiring — ThemeSheet, apply, Elements panel, Reset, tone and lift
App: iphone
Phase: 6
Recipe: present-overlay
Decisions: D3, D4, D6, D6a, D7, D8, D12, D17, D19, D20

Build-time risk F11 rides here: if the 24-card grid stutters while scrolling, render each card once with `ImageRenderer` as `ActivityThumbnail.renderCover` does (`ActivityThumbnail.swift:216-230`) and pass images into `ThemeSheet`'s card closure.

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — coverPage :258-325, coverPageLift :354-369, tools/reset :2171-2392, coverState :2644-2688, toolbarTone :2656, `CoverToolPanel` :2694-2900
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift:618-740`

**Interfaces:**
- Consumes: `ThemeSheet`, `CoverDesign`, `CoverEditorScreen.Tool.design/.elements` (Task 5); `CoverEditModel.applyDesign/resetToDesign/setEyebrowVisible/setSubtitleVisible/setEyebrowFormat` (Task 7); `MediaActions.loadStockPhotos`, `AppState.stockPhotos` (Task 8); `ActivityViewerMapper.coverState(…date:…)` (Task 9)
- Produces: container model `themeSheetOpen: Bool`; `CoverToolPanel.elements`; `selectDesign(_ theme: CoverTheme) async` — applies at once, then sets the starter when the stock list is loaded; a closure seam `loadStock: () async throws -> Void` for tests (as the upload pattern :1373-1418)

**Behaviour:**
- Design opens the ThemeSheet only in Edit mode, through `hostedOverlay` / `.ui2OverlayHost()`; never `.sheet`/`.fullScreenCover`/legacy `Route`; Done closes it (D3, D19)
- before the sheet draws, the cover's image and the five starters are seeded into `Ui2ImageCache`; each card is a scaled `CoverPage` with this lesson's title, subtitle, date line and background — the cover's image, or the design's starter when it has none (D3, D19)
- tapping a card calls `applyDesign` and marks it selected; the starter follows when `stockPhotos` holds it; a failed load → `recordError(surface: true)` with Retry, the design stays applied without a photo (D4)
- Elements opens a panel above the bar with two C-164 `ToggleField` rows, Date line and Subtitle, and under Date line the five format rows each showing its live value (D7, D8)
- Reset (confirm kept) calls `resetToDesign` (D6)
- the size slider's range and starting value, the Font/Colour starting values, `coverPageLift` and the toolbar tone come from the recipe; tone from `baseColor` when the design has one, else `background.color` (D6, D12, D17, D20a)
- `finishCoverText`'s "DAY n" branch and every eyebrow text path are removed; the eyebrow is not a tap target (D7)

**Tests:**
- `testDesignOpensSheetOnlyInEdit` (D19)

```swift
func testDesignOpensSheetOnlyInEdit() {
    let c = coverContainer(mode: .preview)
    c.selectCoverTool(.design); XCTAssertFalse(c.themeSheetOpen)
    c.enterEdit(); c.selectCoverTool(.design); XCTAssertTrue(c.themeSheetOpen)
}
```

- `testSelectDesignAppliesThenSetsStarter` (D4)

```swift
func testSelectDesignAppliesThenSetsStarter() async {
    let c = coverContainer(mode: .edit, stock: ["river": "m-river"])
    await c.selectDesign(.band)
    XCTAssertEqual(c.coverDocument.raw[path: ["content", "theme"]], .string("band"))
    XCTAssertEqual(c.coverDocument.raw[path: ["background", "image", "mediaId"]], .string("m-river"))
}
```

- `testStockFailureSurfacesWithRetryAndKeepsDesign` (D4)

```swift
func testStockFailureSurfacesWithRetryAndKeepsDesign() async {
    let c = coverContainer(mode: .edit, loadStock: { throw URLError(.notConnectedToInternet) })
    await c.selectDesign(.band)
    XCTAssertEqual(c.coverDocument.raw[path: ["content", "theme"]], .string("band"))
    XCTAssertNil(c.coverDocument.raw[path: ["background", "image"]])
    XCTAssertTrue(c.state.errors.last?.surface == true)
}
```

- `testElementsPanelTogglesDateLineAndSubtitle` (D7, D8)

```swift
func testElementsPanelTogglesDateLineAndSubtitle() {
    let c = coverContainer(mode: .edit)
    c.selectCoverTool(.elements); XCTAssertEqual(c.coverToolPanel, .elements)
    c.setEyebrowVisible(false); c.setEyebrowFormat(.year); c.setSubtitleVisible(false)
    XCTAssertEqual(c.coverDocument.raw[path: ["content", "eyebrow", "visible"]], .bool(false))
    XCTAssertEqual(c.coverDocument.raw[path: ["content", "eyebrow", "format"]], .string("year"))
    XCTAssertEqual(c.coverDocument.raw[path: ["content", "subtitle", "visible"]], .bool(false))
}
```

- `testToolbarToneFromBaseColour` (D20a)

```swift
func testToolbarToneFromBaseColour() async {
    let c = coverContainer(mode: .edit, stock: ["ridge": "m-ridge"])
    await c.selectDesign(.arch)
    XCTAssertEqual(c.coverToolbarTone, ActivitiesEditorContainer.tone(forHex: CoverDesign.of(.arch).baseColor!))
}
```

- [ ] **Step 1: Write the listed tests** — the existing helpers in `ActivitiesEditorContainerTests` (:618-740), extended with `stock`/`loadStock`
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Wire to the Behaviour**; run `/transition-review` over the diff
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`; `npm run ios:build-check`
- [ ] **Step 5: Commit** — `feat(cover-designs): editor picks designs from the ThemeSheet and hosts Elements`

### Task 11: Edit lesson — a D15 cover, no theme change
App: iphone
Phase: 6
Recipe: test-driven-development · tiny
Decisions: D15, D16

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LessonTitleEditModel.swift:17-42,68,141` — `StoredCover` without a theme; `CoverOps.create` takes no theme; `setTheme` removed
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LessonTitleEditContainer.swift:36,120-133` — no theme picker inputs to `EditLessonScreen`
- Test: `iphone/MakeReadyCaptureTests/LessonTitleEditModelTests.swift`

**Interfaces:**
- Consumes: `ActivityDocument.cover()` (Task 6); `EditLessonScreen.State` without the picker (Task 5)
- Produces: `CoverOps(create: () async throws -> Void, delete: (String) async throws -> Void)`; `StoredCover(activityId:, isDefault:)`

**Behaviour:**
- turning the cover on creates `ActivityDocument.cover()` (D15)
- `isDefault` compares background and content with the D15 shape, ignoring any `eyebrow.text` (D15)
- no theme write exists on this screen (D16)

**Tests:**
- `testCoverToggleCreatesD15Cover` (D15)

```swift
func testCoverToggleCreatesD15Cover() async throws {
    var created = 0
    let m = model(ops: .init(create: { created += 1 }, delete: { _ in }))
    m.setCoverOn(true); try await m.save()
    XCTAssertEqual(created, 1)
}
```

- `testIsDefaultIgnoresLegacyEyebrowText` (D15)

```swift
func testIsDefaultIgnoresLegacyEyebrowText() {
    var raw = ActivityDocument.cover().raw
    raw[path: ["content", "eyebrow", "text"]] = .null
    XCTAssertTrue(StoredCover(from: activity(ActivityDocument(raw: raw))).isDefault)
}
```

- [ ] **Step 1: Write the listed tests**; delete the theme-change tests
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement**
- [ ] **Step 4: Run them, watch them pass**; `cd iphone && swiftlint`
- [ ] **Step 5: Commit** — `feat(cover-designs): Edit lesson creates a default cover with no theme picker`

### Task 12: Cover schema — an open design id
App: server
Phase: 3
Recipe: test-driven-development · tiny
Decisions: D21

**Files:**
- Modify: `server/src/services/activity-document.ts` — the `cover` object's `theme`
- Test: `server/src/services/__tests__/activity-document.test.ts` — the `cover kind` describe

**Interfaces:**
- Produces: §Contract row 1 as revised 2026-12-12 — `theme` is any string matching `^[a-z][a-z0-9-]{1,39}$`; everything else in the row is unchanged

**Behaviour:**
- `theme` accepts every id of the 24-design catalogue, `top`, `bottom`, and any other well-formed id such as `lighthouse` (D21)
- `theme` rejects an empty string, upper case, a leading digit or hyphen, spaces, and ids over 40 characters with a 400 on `content.theme` (D21)
- documents are still stored exactly as sent (D10)

**Tests:**
- `a cover takes any well-formed design id` (D21)

```ts
it('a cover takes any well-formed design id', () => {
  for (const theme of ['middle','summit','northstar','top','bottom','lighthouse','a1','x-y']) expect(parseActivityDocument(cover({ theme }), 'cover').ok).toBe(true)
  for (const theme of ['', 'Halo', '1abc', '-abc', 'a b', 'a'.repeat(41)]) expect(parseActivityDocument(cover({ theme }), 'cover').ok).toBe(false)
})
```

- the Task 1 test `a cover validates for every design id and the two legacy ids` keeps passing; its `left` rejection case changes to `Left` (now well-formed lower case would pass)

- [ ] **Step 1: Write the test; change the `left` case to `Left`**
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts`, watch it fail**
- [ ] **Step 3: Replace the enum with `z.string().regex(/^[a-z][a-z0-9-]{1,39}$/)`**
- [ ] **Step 4: Run it, watch it pass**; `docker restart makeready-server`
- [ ] **Step 5: Commit** — `feat(cover-designs): cover design ids form an open catalogue`

### Task 13: d2m handover — an open CoverTheme, unknown ids as Middle, six line-art designs
App: iphone
Phase: 4
Recipe: d2m-channel (`check_project_change` → `request_project_change` → `wait_project_change`); main context only — implementers have no MCP
Decisions: D1, D14, D21, D22

d2m writes its edits into the main checkout (/Users/lukekeith/www/makeready), not this worktree — as in Task 5, move them onto this branch (patch, apply, verify byte-identical, clean the main checkout) before Step 4.

**Files:**
- Modify: `docs/features/cover-designs/d2m-request.md` — add §6 (this request), committed before the request
- Modify (by d2m only): `iphone/MakeReadyUI/CoverPage.swift`, `iphone/MakeReadyCaptureTests/ViewRegistry.swift`, `iphone/MakeReadyCaptureTests/CaptureFixture.swift`, the C-173 contract

**Interfaces:**
- Produces: `CoverTheme` becomes an open `struct CoverTheme: RawRepresentable, Hashable { let rawValue: String }` with a static member per catalogue design (`.middle` … `.northstar`), `static let catalogue: [CoverTheme]` (the 24, in the proof's family order: full photo, photo with a shape, colourised, solid, line art), and `init(rawValue:)` that never fails; `CoverDesign.of(_:)` returns the `middle` recipe for an id not in the catalogue; `CoverDesign.Family` gains `.lineArt`
- Later tasks use `CoverTheme.catalogue` wherever they listed `allCases`

**Behaviour:**
- the six line-art designs carry proof v7's values × 440/393: one or two strokes of 2 wu (× 440/393), round caps and joins, in the design's line colour, drawn under the texts; `summit`, `stillwaters`, `doorway`, `northstar` are photo designs with a wash (slate .82, teal .82, plum .84, midnight .86) and starter photos (`river`, `lake`, `milkyway`, `milkyway`); `pathway` (sand #EFE4D0, rust path) and `vine` (forest #16302A, sage vine) are solid (D1)
- an unknown id draws exactly as `middle` and `rawValue` keeps the unknown id (D22)
- stored `top`/`bottom` still draw as `numeral`/`band`

**Tests:**
- `testTheCatalogueHasTwentyFourDesignsAndUnknownIdsDrawAsMiddle` (D1, D21, D22)

```swift
func testTheCatalogueHasTwentyFourDesignsAndUnknownIdsDrawAsMiddle() {
    XCTAssertEqual(CoverTheme.catalogue.count, 24)
    XCTAssertEqual(CoverTheme.catalogue.suffix(6).map(\.rawValue), ["summit", "stillwaters", "pathway", "doorway", "vine", "northstar"])
    let unknown = CoverTheme(rawValue: "lighthouse")
    XCTAssertEqual(unknown.rawValue, "lighthouse")
    XCTAssertEqual(CoverDesign.of(unknown).family, CoverDesign.of(.middle).family)
    XCTAssertEqual(CoverDesign.of(.vine).family, .lineArt)
    XCTAssertNil(CoverDesign.of(.pathway).starterStockId)
}
```

- Task 5's `testEveryDesignHasARecipe` changes `allCases.count, 18` to `catalogue.count, 24`

- [ ] **Step 1: Add §6 to `d2m-request.md` and commit it** — `docs(cover-designs): d2m request §6`
- [ ] **Step 2: `check_project_change` (C-173), then `request_project_change`** with `d2m-request.md` and `docs/features/lesson-themes/design-proof.html` (v7) as references
- [ ] **Step 3: `wait_project_change`** — answer from SPEC §Decisions; retry failures; call again on `timedOut`
- [ ] **Step 4: Move d2m's edits onto this branch; add the test; run through the verifier's commit tier, watch it pass**
- [ ] **Step 5: Commit** — `feat(cover-designs): d2m — open CoverTheme, six line-art designs`

