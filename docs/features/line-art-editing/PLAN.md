# line-art-editing — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Line art becomes a page object on covers and text pages: a leader selects, moves, resizes, rotates, recolours, swaps, adds and deletes drawings from a 141-drawing server library, and every page keeps its own copy of what it uses.

**Architecture:** The server gains a `line_art` table synced from `server/data/line-art.json` (script + every boot), `GET /api/line-art`, and accept-or-reject validation of `content.lineArt` on `text` and `cover` documents. The iPhone gains models, library state and pure document operations first; d2m then rebuilds the views; app code last maps documents into them and wires the editor container.

**Tech Stack:** server — Express, Prisma (schema YAML → Atlas), zod, vitest; iphone — SwiftUI, `@Observable` + Actions, XCTest (`MakeReadyCaptureTests`), d2m-built `MakeReadyUI`.

**Spec:** docs/features/line-art-editing/SPEC.md

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(line-art-editing): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–4 | `line_art` fills from `server/data/line-art.json` by script and on every boot; `GET /api/line-art` serves it; `content.lineArt` validates (contract frozen) |
| 2 | iphone | 5–7 | the app decodes the library and a page's drawings, keeps `content.lineArt` byte-for-byte, loads the library, and has every document operation as pure code |
| 3 | iphone | 8–9 | d2m has built the drawing layer, the cover's line art, the sheet header, the picker and both editor screens — renders approved (D31) |
| 4 | iphone | 10–11 | every surface draws a page's drawings; design, theme and Reset changes follow D14, D15, D25 |
| 5 | iphone | 12–14 | sheets apply on Select; selection, the Line art tool, Color, Artwork and delete work on text pages and covers |

---

### Task 1: The `line_art` table and the library file
App: server
Phase: 1
Recipe: /api (schema part) · server/.claude/CLAUDE.md §Database Management
Decisions: D2, D16, D19

**Files:**
- Modify: `server/schema/schema.yaml` (after `TagCategoryTag`, `:1242`) — the `LineArt` model (SC1); `npm run schema:diff` generates the migration and the Prisma/HCL outputs
- Move: `docs/features/lesson-themes/line-art.json` → `server/data/line-art.json` (`git mv`); Create `docs/features/lesson-themes/README.md` — one line pointing there
- Modify: `server/Dockerfile:62-72` — copy `data/`; `docker-compose.yml:55-60` (repo root, `server` service) — mount `./server/data:/app/data`
- Modify: `server/src/services/activity-document.ts:490` — `stableStringify` becomes an export
- Create: `server/src/services/line-art.ts` — the library file reader and the drawing hash
- Test: `server/src/services/__tests__/line-art-file.test.ts`

**Interfaces:**
- Produces: `LIBRARY_FILE` — the absolute path of `data/line-art.json`, resolved from the module's location (`../../data/line-art.json` from `src/services/` and `dist/services/` alike, as `services/stock-photos.ts:34`); `lineArtStrokeSchema` — zod, `.passthrough()`: `d` 1–8,000 characters, optional `tone` 1|2|3, `opacity` 0–1, `dash` up to 8 positive numbers, `fill` literal `true`; `LibraryDrawing` — `{ key, name, kind, w, h, tags, strokes }`; `readLibraryFile(file?)` — returns `LibraryDrawing[]` in file order, throws `LineArtFileError` on an invalid file; `hashDrawing(drawing)` — sha256 hex of `stableStringify({ name, kind, w, h, tags, strokes })`; `prisma.lineArt`

The generated migration must create (compare `20261102040206_tag_categories.sql`):

```sql
CREATE TABLE "line_art" (
  "id" uuid NOT NULL DEFAULT gen_random_uuid(),
  "key" text NOT NULL, "name" text NOT NULL, "kind" text NOT NULL,
  "w" double precision NOT NULL, "h" double precision NOT NULL,
  "tags" text[] NOT NULL, "strokes" jsonb NOT NULL,
  "position" integer NOT NULL, "contentHash" text NOT NULL,
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL,
  PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "line_art_key_key" ON "line_art" ("key");
```

**Behaviour:**
- `LineArt` follows `TagCategory`'s YAML shape (`schema.yaml:1215-1240`): `key` unique, no relations, `updatedAt` auto-updated (SC1)
- `readLibraryFile` reads at call time (never an `import`), requires `version: 1` and a non-empty `art`, maps `id` to `key`, ignores other top-level keys (D16)
- refused: a duplicate or empty `id`, an empty `name`, a `kind` other than `object`/`edge`, `w` or `h` ≤ 0, non-string tags, 0 or more than 64 strokes, a stroke outside `lineArtStrokeSchema` (D19)
- the production image holds `/app/data/line-art.json`; the dev container sees edits without a rebuild (F4)

**Tests:**
- `the real library file parses: 141 drawings inside the document limits` (D16, D19)

```ts
it('the real library file parses: 141 drawings inside the document limits', () => {
  const art = readLibraryFile()
  expect(art).toHaveLength(141)
  expect(Math.max(...art.map((a) => a.strokes.length))).toBeLessThanOrEqual(64)
  expect(art[0]).toMatchObject({ key: 'mountain', name: 'Mountain', kind: 'object', w: 212, h: 116.3 })
  for (const key of ['waves', 'trail', 'doorway', 'vine', 'star']) expect(art.some((a) => a.key === key)).toBe(true)
  expect(hashDrawing({ ...art[0], key: 'x' })).toBe(hashDrawing(art[0]))
  expect(hashDrawing({ ...art[0], name: 'M' })).not.toBe(hashDrawing(art[0]))
})
```

- `a bad file is refused whole` (D16, D19)

```ts
const write = (body: unknown) => { const p = path.join(mkdtempSync(path.join(tmpdir(), 'la-')), 'line-art.json'); writeFileSync(p, JSON.stringify(body)); return p }
const d = (id: string, over: Record<string, unknown> = {}) => ({ id, name: id, kind: 'object', w: 212, h: 100, tags: ['t'], strokes: [{ d: 'M0,0 L1,1' }], ...over })

it('a bad file is refused whole', () => {
  const bad = [{ version: 1, art: [d('a'), d('a')] }, { version: 1, art: [] }, { version: 2, art: [d('a')] },
    { version: 1, art: [d('a', { strokes: Array(65).fill({ d: 'M0,0' }) })] }, { version: 1, art: [d('a', { kind: 'photo' })] }]
  for (const body of bad) expect(() => readLibraryFile(write(body))).toThrow(LineArtFileError)
})
```

- `the production image and the dev container carry data/` (F4)

```ts
it('the production image and the dev container carry data/', () => {
  expect(readFileSync(resolve(__dirname, '../../../Dockerfile'), 'utf8')).toMatch(/COPY --from=builder \/app\/data \.\/data/)
  expect(readFileSync(resolve(__dirname, '../../../../docker-compose.yml'), 'utf8')).toMatch(/\.\/server\/data:\/app\/data/)
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/line-art-file.test.ts`, watch them fail**
- [ ] **Step 3: Add `LineArt` to `schema.yaml`; `npm run schema:validate`, then `npm run schema:diff`** — one migration, only `line_art`
- [ ] **Step 4: Do the other Files edits; write `services/line-art.ts`**
- [ ] **Step 5: Run again, watch them pass; `npx --no-install tsc --noEmit`**
- [ ] **Step 6: Commit** — `feat(line-art-editing): line_art table and the library file`

### Task 2: The library sync — script, every boot, fixtures
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D16, D17, D18

**Files:**
- Modify: `server/src/services/line-art.ts` — `syncLineArt`, `listLineArt`, `runLineArtSyncOnBoot`
- Create: `server/src/scripts/line-art-sync.ts` — the CLI; Modify `server/package.json:15` — `"data:line-art": "tsx src/scripts/line-art-sync.ts"`
- Modify: `server/src/index.ts:618-660` — the listen callback starts the boot sync, ungated
- Modify: `server/fixtures/runner.ts:148` — `runFixtures` syncs first
- Test: `server/test/line-art-sync.test.ts` (database), `server/fixtures/__tests__/base.db.test.ts` (one case)

**Interfaces:**
- Consumes: `readLibraryFile`, `hashDrawing`, `LineArtFileError`, `prisma.lineArt` (Task 1)
- Produces: `LINE_ART_LOCK_KEY` — `1279873876`; `syncLineArt({ prisma, file? })` — returns `{ added, updated, removed }`, or `null` when another instance holds the lock; `listLineArt()` — returns `{ art, etag }`, `art` in `position` order with the contract's seven fields; `runLineArtSyncOnBoot()` — never rejects

The sync's transaction (the tests do not fix the locking or the order):

```ts
const drawings = readLibraryFile(file)                       // throws before any write
return prisma.$transaction(async (tx) => {
  const [{ locked }] = await tx.$queryRaw<{ locked: boolean }[]>`SELECT pg_try_advisory_xact_lock(${LINE_ART_LOCK_KEY}) AS locked`
  if (!locked) return null
  const rows = await tx.lineArt.findMany()
  // by key: missing → create (added++); contentHash differs → update every field (updated++);
  // same hash, other position → update position only (NOT counted); key the file lacks → delete (removed++)
  return { added, updated, removed }
})
// etag = '"' + sha256(rows.map((r) => `${r.key}:${r.contentHash}`).join('\n')) + '"', rows in position order
```

**Behaviour:**
- `position` is the index in the file, `contentHash` is `hashDrawing`; only `line_art` is read or written (SC1, D17)
- the CLI prints `line-art: +<added> added, ~<updated> updated, -<removed> removed` (or `line-art: skipped — another sync holds the lock`), exit 0; an error exits 1 (D16)
- `runLineArtSyncOnBoot` logs `[line-art] synced: +a ~u -r`, or `[line-art] sync failed: <message>`, and always resolves; `index.ts` starts it ungated, in its neighbours' `import().then().catch()` shape (D16, F12)
- `runFixtures` awaits `syncLineArt({ prisma: o.prisma })` first, before the `new-group` branch (§server)

**Tests:** (`write` and `d` as in Task 1's test file; `afterEach` deletes every `line_art` row)
- `sync inserts, updates and deletes by key; a second sync, or a bad file, changes nothing` (D16, D17, F12)

```ts
it('sync inserts, updates and deletes by key; a second sync, or a bad file, changes nothing', async () => {
  expect(await syncLineArt({ prisma, file: write({ version: 1, art: [d('a'), d('b'), d('c')] }) })).toEqual({ added: 3, updated: 0, removed: 0 })
  const next = write({ version: 1, art: [d('c'), d('a', { name: 'Renamed' }), d('z')] })
  expect(await syncLineArt({ prisma, file: next })).toEqual({ added: 1, updated: 1, removed: 1 })
  expect((await prisma.lineArt.findMany({ orderBy: { position: 'asc' } })).map((r) => [r.key, r.name, r.position])).toEqual([['c', 'c', 0], ['a', 'Renamed', 1], ['z', 'z', 2]])
  const stamp = () => prisma.$queryRaw`SELECT count(*)::int AS n, max("updatedAt") AS m FROM content_activities`
  const before = await stamp()
  expect(await syncLineArt({ prisma, file: next })).toEqual({ added: 0, updated: 0, removed: 0 })
  expect(await stamp()).toEqual(before)   // D17
  await expect(syncLineArt({ prisma, file: write({ version: 1, art: [] }) })).rejects.toBeInstanceOf(LineArtFileError)
  expect(await prisma.lineArt.count()).toBe(3)   // F12
})
```

- `an instance that loses the lock skips` (F12)

```ts
it('an instance that loses the lock skips', async () => {
  const pool = new pg.Pool({ connectionString: process.env.DIRECT_URL || process.env.DATABASE_URL, max: 1 })
  const client = await pool.connect()
  try {
    await client.query('BEGIN'); await client.query('SELECT pg_advisory_xact_lock($1)', [LINE_ART_LOCK_KEY])
    expect(await syncLineArt({ prisma, file: write({ version: 1, art: [d('a')] }) })).toBeNull()
    expect(await prisma.lineArt.count()).toBe(0)
  } finally { await client.query('ROLLBACK'); client.release(); await pool.end() }
})
```

- `listLineArt returns the file order, the contract fields and an ETag that follows the content` (D18)

```ts
it('listLineArt returns the file order, the contract fields and an ETag that follows the content', async () => {
  const stroke = { d: 'M0,0', tone: 2, opacity: 0.5, dash: [4, 6], fill: true }
  await syncLineArt({ prisma, file: write({ version: 1, art: [d('b'), d('a', { kind: 'edge', strokes: [stroke] })] }) })
  const first = await listLineArt()
  expect(first.art[1]).toEqual({ key: 'a', name: 'a', kind: 'edge', w: 212, h: 100, tags: ['t'], strokes: [stroke] })
  expect(first.art.map((a) => a.key)).toEqual(['b', 'a'])
  await syncLineArt({ prisma, file: write({ version: 1, art: [d('b', { name: 'B' }), d('a')] }) })
  expect((await listLineArt()).etag).not.toBe(first.etag)
})
```

- `the boot sync never throws and the script exists` (D16) — and in `base.db.test.ts`, after its harness's reset, one case `fixtures:reset fills the line-art library first` asserting `prisma.lineArt.count()` is 141 (§server)

```ts
it('the boot sync never throws and the script exists', async () => {
  expect(JSON.parse(readFileSync(resolve(__dirname, '../package.json'), 'utf8')).scripts['data:line-art']).toBe('tsx src/scripts/line-art-sync.ts')
  expect(readFileSync(resolve(__dirname, '../src/index.ts'), 'utf8')).toMatch(/runLineArtSyncOnBoot\(\)/)
  await expect(runLineArtSyncOnBoot()).resolves.toBeUndefined()
  expect(await prisma.lineArt.count()).toBe(141)
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run test/line-art-sync.test.ts`, watch them fail**
- [ ] **Step 3: Implement the three functions to the fence; write the CLI, the npm script, the boot hook and the first line of `runFixtures`**
- [ ] **Step 4: Run again, watch them pass; also `fixtures/__tests__/base.db.test.ts` and `test/boot-chain.test.ts`; `npx --no-install tsc --noEmit`, and with `-p fixtures`; `docker restart makeready-server`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): sync the line-art library from its file`

### Task 3: `GET /api/line-art`
App: server
Phase: 1
Recipe: /api
Decisions: D18

**Files:**
- Create: `server/src/routes/line-art.ts` — the one route, with its OpenAPI JSDoc
- Modify: `server/src/index.ts:327-542` — `app.use('/api/line-art', lineArtRoutes)` beside the `/api/tags` mount
- Test: `server/src/routes/__tests__/line-art.request.test.ts`

**Interfaces:**
- Consumes: `listLineArt` — returns `{ art, etag }` (Task 2)
- Produces: the frozen contract row below

```ts
// SPEC §Contract — GET /api/line-art · requireAuth (leader session or API key) · If-None-Match optional
// 200 + `ETag: "<sha256 hex>"`; 304 (no body) when If-None-Match equals it; 401; 500 { success: false, error: 'Internal server error' }
{ success: true, art: [{ key: string, name: string, kind: 'object' | 'edge', w: number, h: number, tags: string[],
    strokes: [{ d: string, tone?: 1 | 2 | 3, opacity?: number, dash?: number[], fill?: true }] }] }   // the file's order
```

**Behaviour:**
- `requireAuth`, not `requireLeaderOrMember` — a member phone session is not served; route and test follow `routes/tags.ts:1-34` and `routes/__tests__/tags.request.test.ts:1-40` (D18)
- `res.set('ETag', etag)` before `res.json`; Express's own freshness check answers the 304 (D18)
- the body is exactly `success` and `art` — no row id, `position`, `contentHash` or timestamps (D18)

**Tests:**
- `401 without a session` (D18)

```ts
it('401 without a session', async () => {
  await request(app()).get('/api/line-art').expect(401)
  expect(listLineArt).not.toHaveBeenCalled()
})
```

- `returns the library with its ETag, 304 when the caller already has it, 500 when the service throws` (D18)

```ts
const art = [{ key: 'dove', name: 'Dove', kind: 'object', w: 169.7, h: 212, tags: ['peace'], strokes: [{ d: 'M0,0 L1,1', tone: 2 }] }]
const user = { id: 'u1', isActive: true }

it('returns the library with its ETag, 304 when the caller already has it, 500 when the service throws', async () => {
  listLineArt.mockResolvedValue({ art, etag: '"abc123"' })
  const res = await request(app(user)).get('/api/line-art').expect(200)
  expect(res.body).toEqual({ success: true, art })
  expect(res.headers.etag).toBe('"abc123"')
  expect((await request(app(user)).get('/api/line-art').set('If-None-Match', '"abc123"').expect(304)).text).toBe('')
  listLineArt.mockRejectedValueOnce(new Error('db down'))
  expect((await request(app(user)).get('/api/line-art').expect(500)).body).toEqual({ success: false, error: 'Internal server error' })
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run src/routes/__tests__/line-art.request.test.ts`, watch them fail**
- [ ] **Step 3: Write `routes/line-art.ts` and mount it**
- [ ] **Step 4: Run again, watch them pass; `npx --no-install tsc --noEmit`; `docker restart makeready-server`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): GET /api/line-art`

### Task 4: `content.lineArt` validation, and the contract freeze
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D3, D14, D19, D28

**Files:**
- Modify: `server/src/services/activity-document.ts:96-103,262-263,314-334` — the `lineArt` schema, used at the `text` kind and in the `cover` content object
- Test: `server/src/services/__tests__/activity-document.test.ts` — a new `describe('content.lineArt')`

**Interfaces:**
- Consumes: `lineArtStrokeSchema` (Task 1) — if importing it from `./line-art.js` makes a cycle, move it into this module and re-export it from `line-art.ts`
- Produces: the frozen contract row below — `parseActivityDocument(input, 'text' | 'cover')` accepts or rejects it

```ts
// SPEC §Contract — content.lineArt?: Entry[]  (text and cover documents; stored exactly as sent)
type Entry = {
  id: string                 // non-empty, unique within the array
  artKey: string; name: string /* 1–80 */; kind: 'object' | 'edge'; w: number; h: number /* both > 0 */
  strokes: Stroke[]          // 1–64; Stroke as GET /api/line-art's
  color: string              // #RRGGBB
  tones?: string[]           // at most 2, each #RRGGBB
  transform: { x: number; y: number; width: number /* 40–880 inclusive, wu */; rotation: number /* degrees */ }
}
// errors: 400 VALIDATION (path starts `content.lineArt`), 413 TOO_LARGE (document over 256 KB, checked first)
```

**Behaviour:**
- optional, at most 12 entries, fields as the fence, ids unique; `x`, `y`, `rotation` any finite number; colours the module's `hex`; entries, strokes and `transform` `.passthrough()` (D19, D28)
- `text` validates with `canvasContent.extend({ lineArt })` at `CONTENT_BY_KIND.text` only — `canvasContent` is Bible content's base and stays untouched; the `cover` object gains the same field (F6, D14, D28)
- accept or reject only — no default, transform or clamp; other kinds neither validate nor remove the field (D28)
- the 256 KB check still answers `TOO_LARGE` first (D19)

**Tests:**
- `a valid lineArt is accepted on text and cover and stored as sent` (D3, D28)

```ts
const entry = (over: Record<string, unknown> = {}) => ({
  id: 'a1', artKey: 'dove', name: 'Dove', kind: 'object', w: 169.7, h: 212,
  strokes: [{ d: 'M0,0 L1,1' }, { d: 'M2,2', tone: 3, opacity: 0.4, dash: [4, 6], fill: true }],
  color: '#F6CB61', transform: { x: 220, y: 300, width: 200, rotation: -12.5 }, ...over,
})
const withArt = (kind: string, lineArt: unknown) => { const doc: any = structuredClone(EXAMPLES[kind]); doc.content.lineArt = lineArt; return doc }

it('a valid lineArt is accepted on text and cover and stored as sent', () => {
  for (const kind of ['text', 'cover']) {
    const art = [entry({ future: { glow: 1 }, tones: ['#FFFFFF', '#000000'] }), entry({ id: 'a2', kind: 'edge', transform: { x: 0, y: -40, width: 880, rotation: 720, skew: 1 } })]
    const r: any = parseActivityDocument(withArt(kind, art), kind)
    expect(r.ok && r.document.content.lineArt).toEqual(art)
    expect(parseActivityDocument(withArt(kind, []), kind).ok).toBe(true)
  }
})
```

- `the limits are refused with a content.lineArt path` (D19, D28)

```ts
it('the limits are refused with a content.lineArt path', () => {
  const t = (width: number) => ({ transform: { x: 220, y: 300, width, rotation: 0 } })
  const bad: unknown[][] = [
    Array.from({ length: 13 }, (_, i) => entry({ id: `a${i}` })), [entry(), entry()],
    [entry({ strokes: Array(65).fill({ d: 'M0,0' }) })], [entry({ strokes: [{ d: 'x'.repeat(8001) }] })],
    [entry({ strokes: [{ d: 'M0,0', tone: 4 }] })], [entry({ strokes: [{ d: 'M0,0', fill: false }] })],
    [entry({ color: 'red' })], [entry({ tones: ['#FFFFFF', '#000000', '#111111'] })], [entry({ transform: undefined })],
    [entry({ name: 'n'.repeat(81) })], [entry({ w: 0 })], [entry(t(39))], [entry(t(881))],
  ]
  for (const kind of ['text', 'cover']) for (const art of bad) {
    const r: any = parseActivityDocument(withArt(kind, art), kind)
    expect(r.ok).toBe(false); expect(r.code).toBe('VALIDATION'); expect(r.error).toMatch(/^content\.lineArt/)
  }
})
```

- `a Bible page keeps a lineArt it is given, unvalidated` (D28, F6)

```ts
it('a Bible page keeps a lineArt it is given, unvalidated', () => {
  const r: any = parseActivityDocument(withArt('bible', [{ nonsense: true }]), 'bible')
  expect(r.ok && r.document.content.lineArt).toEqual([{ nonsense: true }])
})
```

- `an oversized document is TOO_LARGE before its shape is checked` (D19)

```ts
it('an oversized document is TOO_LARGE before its shape is checked', () => {
  const huge = Array.from({ length: 12 }, (_, i) => entry({ id: `a${i}`, strokes: Array(64).fill({ d: 'M'.repeat(8000) }) }))
  expect(parseActivityDocument(withArt('text', huge), 'text')).toMatchObject({ ok: false, code: 'TOO_LARGE' })
})
```

- [ ] **Step 1: Write the listed tests** (if `EXAMPLES` has no `cover`, add one built as the `cover kind` describe's `cover()` builds it)
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts`, watch them fail**
- [ ] **Step 3: Add the `lineArt` schema at `CONTENT_BY_KIND.text` and in the cover object**
- [ ] **Step 4: Run again, watch them pass; also `test/lesson-cover-document.test.ts`; `npx --no-install tsc --noEmit`; `docker restart makeready-server`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): validate content.lineArt on text and cover documents`
- [ ] **Step 6: Record the freeze** — `node "$BUILDER_DIR/scripts/advance.mjs" docs/features/line-art-editing --set "contract=frozen <today, YYYY-MM-DD>" --head --commit "chore(line-art-editing): contract frozen"`

### Task 5: Line-art models and the document's `lineArt` accessor
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D3, D14, D18, D22

**Files:**
- Create: `iphone/MakeReady/State/Models/LineArt.swift` — the four types below
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift:605-616` — the `lineArt` accessor, beside `themeId` (the pattern)
- Test: `iphone/MakeReadyCaptureTests/LineArtModelTests.swift`

**Interfaces:**
- Consumes: SPEC §Contract's two rows (frozen in Task 4)
- Produces: `LineArtStroke` — Codable, Hashable: `d`, `tone` Int?, `opacity` Double?, `dash` [Double]?, `fill` Bool?; `LineArtDrawing` — Codable, Hashable, Identifiable by `key`: the contract's seven fields; `LineArtResponse` — `success`, `art`?, `error`?; `LineArtPlacement` — Hashable, Identifiable: `id`, `artKey`, `name`, `kind`, `w`, `h`, `strokes`, `color`, `tones` [String]?, `x`, `y`, `width`, `rotation` (Doubles), `init?(json:)` from a `JSONValue` and `json` back; `ActivityDocument.lineArt` — `[LineArtPlacement]?`, get and set

**Behaviour:**
- get: nil when `content.lineArt` is absent or not an array, `[]` when empty, else the entries that decode, in order (D14)
- set nil removes the key; set an array writes it in order; nothing else changes, on any kind (D14, D3)
- set keeps unknown keys: an entry starts from the raw entry with the same `id` and overwrites only the contract's keys; a nil optional is left out, never written as null (D3)
- `x`, `y`, `width`, `rotation` live under `transform` — box centre in wu, degrees (D22)

**Tests:**
- `testAbsentEmptyAndEntriesAreDistinguishable` (D14)

```swift
private func placement(_ id: String = "a1") -> LineArtPlacement {
    LineArtPlacement(id: id, artKey: "dove", name: "Dove", kind: "object", w: 169.7, h: 212,
                     strokes: [LineArtStroke(d: "M0,0 L1,1", tone: nil, opacity: nil, dash: nil, fill: nil),
                               LineArtStroke(d: "M2,2", tone: 3, opacity: 0.4, dash: [4, 6], fill: true)],
                     color: "#F6CB61", tones: nil, x: 220, y: 300, width: 200, rotation: -12.5)
}

func testAbsentEmptyAndEntriesAreDistinguishable() {
    var doc = ActivityDocument.cover()
    XCTAssertNil(doc.lineArt)
    doc.lineArt = []
    XCTAssertEqual(doc.raw[path: ["content", "lineArt"]], .array([])); XCTAssertEqual(doc.lineArt, [])
    doc.lineArt = [placement()]
    XCTAssertEqual(doc.lineArt, [placement()])
    XCTAssertEqual(doc.raw[path: ["content", "lineArt", .index(0), "transform", "width"]], .number(200))
    XCTAssertNil(doc.raw[path: ["content", "lineArt", .index(0), "tones"]])
    doc.lineArt = nil
    XCTAssertNil(doc.raw[path: ["content", "lineArt"]])
}
```

- `testWritingKeepsUnknownKeysAndSkipsBrokenEntries` (D3)

```swift
func testWritingKeepsUnknownKeysAndSkipsBrokenEntries() {
    var raw = ActivityDocument.cover().raw
    var first = placement().json
    first[path: ["glow"]] = .string("soft"); first[path: ["transform", "skew"]] = .number(1)
    raw[path: ["content", "lineArt"]] = .array([first, .object(["id": .string("broken")]), placement("a2").json])
    var doc = ActivityDocument(raw: raw)
    XCTAssertEqual(doc.lineArt?.map(\.id), ["a1", "a2"])
    var moved = placement(); moved.x = 100
    doc.lineArt = [moved, placement("a2")]
    XCTAssertEqual(doc.raw[path: ["content", "lineArt", .index(0), "glow"]], .string("soft"))
    XCTAssertEqual(doc.raw[path: ["content", "lineArt", .index(0), "transform", "skew"]], .number(1))
    XCTAssertEqual(doc.raw[path: ["content", "lineArt", .index(0), "transform", "x"]], .number(100))
}
```

- `testCodeThatDoesNotKnowTheFieldKeepsItByteForByte` — a design change, text edits, a theme apply, Blank slate and an encode round trip (F2)

```swift
func testCodeThatDoesNotKnowTheFieldKeepsItByteForByte() throws {
    var entry = placement().json; entry[path: ["future"]] = .object(["a": .number(1)])
    var coverRaw = ActivityDocument.cover().raw; coverRaw[path: ["content", "lineArt"]] = .array([entry])
    let model = CoverEditModel(document: ActivityDocument(raw: coverRaw), lessonTitle: "G")
    model.applyDesign(.band, starterMediaId: "m1"); model.setSubtitle("Grace")
    XCTAssertEqual(model.document.raw[path: ["content", "lineArt"]], .array([entry]))

    var textRaw = ActivityDocument.text(objectText: "Hi").raw; textRaw[path: ["content", "lineArt"]] = .array([entry])
    var text = ActivitiesEditorMapper.apply(.init(index: 0, text: "Hello"), to: ActivityDocument(raw: textRaw))
    text = TextThemeDocument.apply(try XCTUnwrap(TextTheme.catalogue.first), to: text, stock: [])
    text = TextThemeDocument.blankSlate(text)
    let decoded = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(text))
    XCTAssertEqual(decoded.raw[path: ["content", "lineArt"]], .array([entry]))
}
```

- [ ] **Step 1: Write the listed tests** (where a real signature differs — `ObjectEdit`, `TextTheme`'s catalogue, `TextThemeDocument.apply` — use it; the assertions stay)
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour; register new files in `project.pbxproj`**
- [ ] **Step 4: Run again, watch them pass; `swiftlint` from `iphone/`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): line-art models and the document accessor`

### Task 6: The library in `AppState`
App: iphone
Phase: 2
Recipe: /ios-error-surface
Decisions: D18, D27

**Files:**
- Create: `iphone/MakeReady/State/Actions/LineArtActions.swift` — the one load action, exposed where `AppState`'s other Actions are
- Modify: `iphone/MakeReady/State/AppState.swift:115,1093-1113` — `lineArt`, cleared in `clearInMemory()`
- Test: `iphone/MakeReadyCaptureTests/LineArtActionsTests.swift`

**Interfaces:**
- Consumes: `LineArtDrawing`, `LineArtResponse` (Task 5)
- Produces: `AppState.lineArt` — `[LineArtDrawing]`, server order, memory only; `LineArtActions.loadLibrary()` — `@MainActor`, async, returns Bool: true when `AppState.lineArt` is non-empty on return

**Behaviour:**
- non-empty `AppState.lineArt` → true, no request; else one plain `GET /api/line-art` with no `If-None-Match` (D18, D27, F10)
- a failure is recorded with `recordError(_, context: "LineArtActions.loadLibrary", surface: false)` and returns false, keeping what was in memory; cancellation and sign-out as `MediaActions.swift:313-331` (D27)
- never written to disk; `clearInMemory()` empties it (D27)

**Tests:**
- `testLoadStoresTheLibraryInServerOrderAndLoadsOnce` (D27)

```swift
func testLoadStoresTheLibraryInServerOrderAndLoadsOnce() async {
    let (actions, state, api) = makeActions(responses: [.success(#"{"success":true,"art":[{"key":"b","name":"B","kind":"edge","w":212,"h":50,"tags":[],"strokes":[{"d":"M0,0"}]},{"key":"a","name":"A","kind":"object","w":212,"h":212,"tags":["x"],"strokes":[{"d":"M1,1"}]}]}"#)])
    let first = await actions.loadLibrary(), second = await actions.loadLibrary()
    XCTAssertTrue(first && second)
    XCTAssertEqual(state.lineArt.map(\.key), ["b", "a"])
    XCTAssertEqual(api.requests.map(\.path), ["/api/line-art"])
    state.clearSession()
    XCTAssertTrue(state.lineArt.isEmpty)   // D27: cleared with the session
}
```

- `testAFailedLoadIsRecordedWithoutTheBanner` (D27)

```swift
func testAFailedLoadIsRecordedWithoutTheBanner() async {
    let (actions, state, _) = makeActions(responses: [.failure(URLError(.notConnectedToInternet))])
    let ok = await actions.loadLibrary()
    XCTAssertFalse(ok); XCTAssertTrue(state.lineArt.isEmpty)
    XCTAssertEqual(state.errors.last?.surface, false)
}
```

- [ ] **Step 1: Write the listed tests** — `makeActions` wraps the scripted API double of `MediaLoadAllPhotosTests.swift:140-170`; `clearSession()` stands for the real public method that reaches `clearInMemory()`
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour; register new files in `project.pbxproj`**
- [ ] **Step 4: Run again, watch them pass; `swiftlint` from `iphone/`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): load the line-art library into AppState`

### Task 7: Document operations — place, swap, move, resize, recolour, delete, filter
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D3, D6, D7, D9, D11, D12, D14, D23, D24

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/LineArtDocument.swift` — pure functions over a document and the library
- Test: `iphone/MakeReadyCaptureTests/LineArtDocumentTests.swift`

**Interfaces:**
- Consumes: `LineArtPlacement`, `LineArtDrawing`, `ActivityDocument.lineArt` (Task 5)
- Produces (static, on the caseless enum `LineArtDocument`): `canAdd(to:)` — Bool; `placing(_:in:center:color:)` — a drawing, a document, a `CGPoint` in wu and a hex in, `(document, id)` or nil out; `swapping(id:with:in:)`, `transforming(id:x:y:width:rotation:in:)` (four optional Doubles), `recoloring(id:hex:in:)`, `removing(id:from:)` — each returns the document; `filter(_:search:tag:)` — the matching drawings in library order; `tagChips(_:)` — the tags in chip order

**Behaviour:**
- `placing` appends last a copy of the drawing's `name`, `kind`, `w`, `h`, `strokes` with `artKey` its `key`, no `tones`, rotation 0, width 200 (`object`) or 440 (`edge`), `id` = `"a"` + 8 lowercase hex, unique in the page; nil at 12 entries (D3, D7, D12, D24)
- `swapping` replaces `artKey`, `name`, `kind`, `w`, `h`, `strokes`; keeps `id`, box, `color` and place (D11)
- `transforming` writes only the values given, `width` clamped 40...880; themed pages included (D6, D23)
- `recoloring` takes only `#RRGGBB`, stored uppercased; `removing` the last entry leaves `[]` (D9, D14)
- an unknown `id` returns the document unchanged (D23)
- `filter`: trimmed search, case-insensitive substring of the name or any tag; `tag` an exact tag; both combine. `tagChips`: most-used first, ties A–Z (D11)

**Tests:**
- `testPlacingCopiesTheDrawingStopsAtTwelveAndSwapKeepsTheBox` (D3, D11, D12, D24)

```swift
private let dove = LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: ["peace", "prayer"],
                                  strokes: [LineArtStroke(d: "M0,0 L1,1", tone: 2, opacity: 0.5, dash: nil, fill: nil)])
private let waves = LineArtDrawing(key: "waves", name: "Waves", kind: "edge", w: 212, h: 51.7, tags: ["peace", "rest"],
                                   strokes: [LineArtStroke(d: "M0,9", tone: nil, opacity: nil, dash: nil, fill: nil)])

func testPlacingCopiesTheDrawingStopsAtTwelveAndSwapKeepsTheBox() throws {
    let placed = try XCTUnwrap(LineArtDocument.placing(dove, in: .text(objectText: "Hi"), center: CGPoint(x: 220, y: 478), color: "#F6CB61"))
    let entry = try XCTUnwrap(placed.document.lineArt?.first)
    XCTAssertEqual(entry.id, placed.id); XCTAssertTrue(entry.id.hasPrefix("a")); XCTAssertEqual(entry.id.count, 9)
    XCTAssertEqual([entry.artKey, entry.name, entry.kind, entry.color], ["dove", "Dove", "object", "#F6CB61"])
    XCTAssertEqual(entry.strokes, dove.strokes); XCTAssertNil(entry.tones)
    XCTAssertEqual([entry.x, entry.y, entry.width, entry.rotation], [220, 478, 200, 0])
    let edge = try XCTUnwrap(LineArtDocument.placing(waves, in: placed.document, center: .zero, color: "#FFFFFF"))
    XCTAssertEqual(edge.document.lineArt?.map(\.width), [200, 440])
    var doc = edge.document
    for _ in 0..<10 { doc = LineArtDocument.placing(dove, in: doc, center: .zero, color: "#FFFFFF")!.document }
    XCTAssertEqual(Set(doc.lineArt!.map(\.id)).count, 12); XCTAssertFalse(LineArtDocument.canAdd(to: doc))
    XCTAssertNil(LineArtDocument.placing(dove, in: doc, center: .zero, color: "#FFFFFF"))   // D24
    let swapped = LineArtDocument.swapping(id: placed.id, with: waves, in: doc).lineArt![0]     // D11: still works at 12
    XCTAssertEqual([swapped.id, swapped.artKey, swapped.kind, swapped.color], [placed.id, "waves", "edge", "#F6CB61"])
    XCTAssertEqual([swapped.x, swapped.y, swapped.width, swapped.w, swapped.h], [220, 478, 200, 212, 51.7])
}
```

- `testTransformRecolourAndRemoveOnAThemedPage` (D6, D9, D14, D23)

```swift
func testTransformRecolourAndRemoveOnAThemedPage() {
    let placed = LineArtDocument.placing(dove, in: .text(objectText: "Hi", themeId: "sage"), center: CGPoint(x: 220, y: 478), color: "#FFFFFF")!
    var doc = LineArtDocument.transforming(id: placed.id, x: 10, y: nil, width: 5000, rotation: nil, in: placed.document)
    XCTAssertEqual([doc.lineArt![0].x, doc.lineArt![0].y, doc.lineArt![0].width, doc.lineArt![0].rotation], [10, 478, 880, 0])
    doc = LineArtDocument.transforming(id: placed.id, x: nil, y: -30, width: 1, rotation: 90, in: doc)
    XCTAssertEqual([doc.lineArt![0].x, doc.lineArt![0].y, doc.lineArt![0].width, doc.lineArt![0].rotation], [10, -30, 40, 90])
    XCTAssertEqual(LineArtDocument.transforming(id: "nope", x: 1, y: 1, width: 100, rotation: 1, in: doc), doc)
    XCTAssertEqual(LineArtDocument.recoloring(id: placed.id, hex: "#f6cb61", in: doc).lineArt?.first?.color, "#F6CB61")
    XCTAssertEqual(LineArtDocument.recoloring(id: placed.id, hex: "red", in: doc), doc)
    XCTAssertEqual(LineArtDocument.removing(id: placed.id, from: doc).raw[path: ["content", "lineArt"]], .array([]))   // D14
}
```

- `testSearchAndTagCombineAndChipsOrderByUse` (D11)

```swift
func testSearchAndTagCombineAndChipsOrderByUse() {
    let star = LineArtDrawing(key: "star", name: "Star", kind: "object", w: 212, h: 212, tags: ["hope", "advent"], strokes: [])
    let library = [dove, waves, star]
    XCTAssertEqual(LineArtDocument.filter(library, search: " DOV ", tag: nil).map(\.key), ["dove"])
    XCTAssertEqual(LineArtDocument.filter(library, search: "", tag: "peace").map(\.key), ["dove", "waves"])
    XCTAssertEqual(LineArtDocument.filter(library, search: "wav", tag: "peace").map(\.key), ["waves"])
    XCTAssertEqual(LineArtDocument.tagChips(library), ["peace", "advent", "hope", "prayer", "rest"])
}
```

- [ ] **Step 1: Write the listed tests** (`ActivityDocument.text(objectText:themeId:)` is the test helper at `ActivitiesEditorMapperTests.swift:538`)
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour; register new files in `project.pbxproj`**
- [ ] **Step 4: Run again, watch them pass; `swiftlint` from `iphone/`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): line-art document operations`

### Task 8: d2m handover — the drawing layer, the cover page, the sheet header and the picker
App: iphone
Phase: 3
Recipe: d2m-channel handover; main context only — implementers have no MCP; never edit `iphone/MakeReadyUI/` by hand
Decisions: D6, D7, D9, D11, D13, D14, D20, D21, D22, D29, D30, D31

**Files:**
- Create: `docs/features/line-art-editing/d2m-components.md` — the request reference
- Modify (by d2m only): `iphone/MakeReadyUI/CoverPage.swift` (C-173), `iphone/MakeReadyUI/ThemeSheet.swift` (C-174), and the two views d2m mints — the line-art layer and the line-art picker sheet
- Test: `iphone/MakeReadyCaptureTests/LineArtDesignTests.swift`

**Interfaces:**
- Consumes: `server/data/line-art.json` — the six designs bundle a copy of their drawing
- Produces (the names asked of d2m; later tasks use what lands, adjusting only names):
  - `LineArtLayer` — draws `items` in order in a 440-wu-wide space; `LineArtLayer.Item` — `id`, `name`, `w`, `h`, `strokes`, `color` (hex), `tones`, `center` and `width` (wu), `rotation` (degrees)
  - `CoverPage.State.lineArt` — the items, default empty; `CoverDesign.lineArt` — nil but for the six designs, else `artKey` and `item` (the bundled drawing in its default box and the design's line colour); `CoverDesign.lineColor`; `CoverPage`'s `onTextFrames` — in `editor` mode, the three text frames in wu
  - `ThemeSheet` — `markedID`, `selectEnabled`, `onMark`, `onSelect`, `onCancel`; the Done header and `onDone` are gone
  - `LineArtPickerSheet` — `State` (`phase`: `loading` · `ready` · `noMatch` · `failed`; `search`, `tags`, `activeTag`, `items`, `markedID`) and `onSearch`, `onTag`, `onMark`, `onSelect`, `onCancel`, `onRetry`

**Behaviour:**
- the layer: a 2-proof-unit stroke (2 × 440/393 wu) at every size, D9's tone rule, hidden from accessibility outside Edit (D6, D9, D20, D30)
- C-173 draws exactly `State.lineArt` — under every text, above background and decorations, array order, top-anchored — in place of the private `LineArt.of(theme)` strokes; the text block placement `LineArt` carries stays with the design (D7, D14, D22)
- each design's default box lands where its strokes are today; the bundled copy is the library's (D13, F1)
- C-174 and the picker are D21 and D11 as written: a card tap only marks; drag-down, dim and escape cancel (D11, D21)
- design and theme cards draw the design alone (D29)
- build-time risk F9, riding with this task: C-174 has an open build stop, C-173 is a draft with no frozen snapshot, C-176's build failed 2026-12-13 — the request names all three; handbacks are worked through d2m (D31)
- under the fleet the building agent approves held renders (D31)

**Tests:**
- `testTheSixLineArtDesignsNameTheirLibraryDrawing` (D13, D14)

```swift
func testTheSixLineArtDesignsNameTheirLibraryDrawing() {
    let expected: [CoverTheme: String] = [.summit: "mountain", .stillwaters: "waves", .pathway: "trail",
                                          .doorway: "doorway", .vine: "vine", .northstar: "star"]
    for theme in CoverTheme.catalogue {
        let art = CoverDesign.of(theme).lineArt
        XCTAssertEqual(art?.artKey, expected[theme])
        guard let item = art?.item else { continue }
        XCTAssertFalse(item.strokes.isEmpty); XCTAssertLessThanOrEqual(item.strokes.count, 64)
        XCTAssertEqual(item.rotation, 0); XCTAssertTrue((40...880).contains(Double(item.width)))
        XCTAssertEqual(item.color, CoverDesign.of(theme).lineColor)
    }
    XCTAssertEqual(CoverDesign.of(.summit).lineArt?.item.w, 212)
    XCTAssertEqual(CoverDesign.of(.summit).lineArt?.item.h, 116.3)
}
```

- [ ] **Step 1: Write and commit `d2m-components.md`** — this task's Interfaces and Behaviour, its Decisions' SPEC text, F1, F9, and a render per state named
- [ ] **Step 2: `check_project_change`** for C-173 and C-174 (kinds `composition`, `new-state`, `input-removed`)
- [ ] **Step 3: `request_project_change`, each followed by `wait_project_change` until done** — (a) subject `C-173`, minting `new:LineArtLayer` through its `references` subjects; (b) subject `C-174`, minting `new:LineArtPickerSheet` the same way; `references`: the doc and `SPEC.md` on `builder/line-art-editing`
- [ ] **Step 4: Settle every handback from the SPEC** — answer, approve held renders (D31), retry once with the fix; on `timedOut` wait again
- [ ] **Step 5: Write the listed test against what landed (adjust names only), register it, run it via `iphone-xctest`, watch it pass**
- [ ] **Step 6: Commit** — `test(line-art-editing): the six line-art designs name their library drawing`

### Task 9: d2m handover — the two editor screens and the text-page hosts
App: iphone
Phase: 3
Recipe: d2m-channel handover; main context only — implementers have no MCP; never edit `iphone/MakeReadyUI/` by hand
Decisions: D4, D5, D6, D7, D8, D9, D10, D12, D20, D23, D24, D26, D30, D31

**Files:**
- Create: `docs/features/line-art-editing/d2m-screens.md` — the request reference
- Modify (by d2m only): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`, `iphone/MakeReadyUI/ActivityCanvas.swift` (C-091), `iphone/MakeReadyUI/Screens/Activities/CoverEditorScreen.swift`, `iphone/MakeReadyUI/Screens/Activities/ActivitiesPlayerScreen.swift`
- Test: `iphone/MakeReadyCaptureTests/LineArtScreenTests.swift`

**Interfaces:**
- Consumes: `LineArtLayer`, `LineArtLayer.Item`, `CoverPage.State.lineArt`, `onTextFrames`, `LineArtPickerSheet` (Task 8)
- Produces (the names asked of d2m; the wiring tasks use what lands, adjusting only names):
  - `ActivitiesEditorScreen.State` gains `lineArt`, `neighbourLineArt`, `selectedLineArtID`, `lineArtToolEnabled`, `designSwatches`; `Tool` gains `lineArt` and `artwork`; `ActivitiesEditorScreen.LineArtEdit` — `id` plus optional `x`, `y`, `width`, `rotation`; callbacks `onLineArtSelect` (id or nil), `onLineArtEdit` (when a gesture ends), `onLineArtDelete`, `onLineArtColor` (hex)
  - `CoverEditorScreen.State` and `Tool` gain the same, with the same four callbacks; `ActivitiesPlayerScreen`'s page state gains `lineArt`
  - pure entry points: `ActivitiesEditorScreen.snapRotation(_:engaged:)`, `lineArtWidth(from:scale:)`, `lineArtSnap(_:size:rotation:others:page:)` — returns `position` and `guides`; `lineArtSelectedTools` on both screens

**Behaviour:**
- selection, hit-testing and gestures are D5, D6 and D26 as written; the selected look is a box with 4 corner and 4 side handles in the text handles' colour and weight (D5, D6, D26)
- snapping is D8's closed list on the §18 engine's thresholds and hysteresis, the guide drawn while engaged; a cover's text targets are the `onTextFrames` frames (D8)
- `placementLocked` blocks text only; delete is text's drag-to-delete target on both screens (D23, D7)
- the Line art tool draws disabled while `lineArtToolEnabled` is false; a selected drawing shows exactly Color and Artwork (D4, D12, D24)
- Color opens C-094 with `designSwatches` as page one, then `palettePages`; a design swatch resolves to its own hex (D9, D10)
- outside Edit a drawing takes no tap and no swipe; in Edit it is one element "<name>, line art", button trait (D20, D30)
- the layer sits between C-176's decorations and the texts, in the editor and the player (D7, D20)
- build-time risk F8, riding with this task: the cover editor has only taps today — its recognisers, selected state, delete target, guides and text frames are new d2m design
- build-time risk F9, riding with this task: the activities-editor screen has an open spec stop — the request names it (D31)

**Tests:**
- `testRotationSnapWidthClampAndTheSelectedTools` (D4, D6)

```swift
func testRotationSnapWidthClampAndTheSelectedTools() {
    XCTAssertEqual(ActivitiesEditorScreen.snapRotation(43, engaged: false), 45)
    XCTAssertEqual(ActivitiesEditorScreen.snapRotation(40, engaged: false), 40)
    XCTAssertEqual(ActivitiesEditorScreen.snapRotation(50, engaged: true), 45)
    XCTAssertEqual(ActivitiesEditorScreen.snapRotation(52, engaged: true), 52)
    XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 10), 880)
    XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 0.01), 40)
    XCTAssertEqual(ActivitiesEditorScreen.lineArtWidth(from: 200, scale: 1.5), 300)
    XCTAssertEqual(ActivitiesEditorScreen.lineArtSelectedTools, [.color, .artwork])   // D4
    XCTAssertEqual(CoverEditorScreen.lineArtSelectedTools, [.colour, .artwork])
}
```

- `testADrawingSnapsToThePageCentresAndToOtherBoxes` — a text page and a cover (D8)

```swift
func testADrawingSnapsToThePageCentresAndToOtherBoxes() {
    let size = CGSize(width: 200, height: 100)
    let snap = { (p: CGPoint, others: [CGRect], page: ActivitiesEditorScreen.LineArtPage) in ActivitiesEditorScreen.lineArtSnap(p, size: size, rotation: 0, others: others, page: page) }
    XCTAssertEqual(snap(CGPoint(x: 218, y: 476), [], .text(height: 956)).position, CGPoint(x: 220, y: 478))
    let other = CGRect(x: 60, y: 600, width: 120, height: 80)
    XCTAssertEqual(snap(CGPoint(x: 158, y: 300), [other], .text(height: 956)).position.x, 160)   // left edges meet at 60
    let cover = snap(CGPoint(x: 300, y: 72), [], .cover(height: 900))
    XCTAssertEqual(cover.position.y, 74)                                                                    // top edge on the 24 wu margin
    XCTAssertFalse(cover.guides.isEmpty)
}
```

- [ ] **Step 1: Write and commit `d2m-screens.md`** — this task's Interfaces and Behaviour, its Decisions' SPEC text, F8, F9, the tests' entry points, and a render per state named (text page, themed page, cover editor, player)
- [ ] **Step 2: `check_project_change`** for `activities-editor`, `cover-editor` and C-091 (kinds `composition`, `new-state`)
- [ ] **Step 3: One `request_project_change`, then `wait_project_change` until done** — subject `activities-editor`, the intent naming `cover-editor`, C-091 and the player host as parts of the same chain; `references`: `d2m-screens.md`, `d2m-components.md` and `SPEC.md` on `builder/line-art-editing`
- [ ] **Step 4: Settle every handback from the SPEC** — answer, approve held renders (D31), retry once with the fix; on `timedOut` wait again
- [ ] **Step 5: Write the listed tests against what landed (adjust names only), register the file, run them via `iphone-xctest`, watch them pass**
- [ ] **Step 6: Commit** — `test(line-art-editing): line-art gestures, snapping and tools on the editor screens`

### Task 10: Every surface draws the page's drawings
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D3, D7, D14, D20, D28, D29

**Files:**
- Create: `iphone/MakeReady/UI2/Viewer/LineArtMapper.swift` — a document's placements as the layer's items
- Modify: `iphone/MakeReady/State/Models/CoverContent.swift` — `lineArt`, decoded from the cover's content
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:179-203` — `coverState` and the player's text page states
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift` — the editor state's `lineArt` and `neighbourLineArt`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:74-101,239` — the canvas render and `renderVersion`
- Test: `iphone/MakeReadyCaptureTests/LineArtMapperTests.swift`

**Interfaces:**
- Consumes: `LineArtLayer.Item`, `CoverPage.State.lineArt`, `CoverDesign.lineArt` (Task 8); the editor and player states' `lineArt` (Task 9); `ActivityDocument.lineArt` (Task 5); `LineArtDocument.placing` (Task 7)
- Produces: `LineArtMapper.item(_:)` — a `LineArtPlacement` in, a `LineArtLayer.Item` out; `LineArtMapper.items(for:)` — a document in, the items its page draws out; `LineArtMapper.placement(defaultOf:)` — a `CoverTheme` in, the design's default as a `LineArtPlacement` with id `"design"`, or nil; `CoverContent.lineArt` — `[LineArtPlacement]?`

**Behaviour:**
- cover: absent + a line-art design → the design's default; `[]` → none; entries → as stored, in order, no default added (D14, D7)
- text canvas page: its entries; any other kind none, even with the field there (D14, D28)
- items come only from the page's own copy — nothing reads `AppState.lineArt` to draw (D3)
- `coverState` is the one cover builder; text hosts take `LineArtMapper.items(for:)`; theme and design cards get no page drawings (D20, D29)
- `renderVersion` is 11: the line-art covers' pixels change (F1)

**Tests:**
- `testAbsentDrawsTheDesignDefaultAndEmptyDrawsNone` (D14)

```swift
private func cover(_ theme: String, lineArt: JSONValue? = nil) -> ActivityDocument {
    var raw = ActivityDocument.cover().raw
    raw[path: ["content", "theme"]] = .string(theme)
    if let lineArt { raw[path: ["content", "lineArt"]] = lineArt }
    return ActivityDocument(raw: raw)
}
private let dove = LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: [],
                                  strokes: [LineArtStroke(d: "M0,0", tone: 2, opacity: 0.5, dash: nil, fill: nil)])

func testAbsentDrawsTheDesignDefaultAndEmptyDrawsNone() {
    let implicit = LineArtMapper.items(for: cover("summit"))
    XCTAssertEqual(implicit.count, 1)
    XCTAssertEqual(implicit.first?.strokes, CoverDesign.of(.summit).lineArt?.item.strokes)
    XCTAssertTrue(LineArtMapper.items(for: cover("summit", lineArt: .array([]))).isEmpty)
}
```

- `testEntriesDrawAsStoredAndOnlyOnCoversAndTextPages` (D3, D7, D14, D28)

```swift
func testEntriesDrawAsStoredAndOnlyOnCoversAndTextPages() {
    var doc = LineArtDocument.placing(dove, in: cover("summit"), center: CGPoint(x: 100, y: 200), color: "#112233")!.document
    doc = LineArtDocument.placing(dove, in: doc, center: CGPoint(x: 300, y: 400), color: "#FFFFFF")!.document
    let items = LineArtMapper.items(for: doc)
    XCTAssertEqual(items.map(\.center), [CGPoint(x: 100, y: 200), CGPoint(x: 300, y: 400)])
    XCTAssertEqual(items.map(\.color), ["#112233", "#FFFFFF"])
    XCTAssertEqual(items.first?.width, 200); XCTAssertEqual(items.first?.name, "Dove"); XCTAssertEqual(items.first?.strokes.first?.tone, 2)
    let text = LineArtDocument.placing(dove, in: .text(objectText: "Hi"), center: .zero, color: "#FFFFFF")!.document
    XCTAssertEqual(LineArtMapper.items(for: text).count, 1); XCTAssertTrue(LineArtMapper.items(for: .text(objectText: "Hi")).isEmpty)
    var bible = text.raw; bible[path: ["kind"]] = .string("bible")
    XCTAssertTrue(LineArtMapper.items(for: ActivityDocument(raw: bible)).isEmpty)   // D28
}
```

- `testTheCoverStateCarriesTheItemsAndThumbnailsRenderAgain` (D20, F1)

```swift
func testTheCoverStateCarriesTheItemsAndThumbnailsRenderAgain() {
    guard case .cover(let content) = cover("vine").renderable, case .cover(let none) = cover("vine", lineArt: .array([])).renderable else { return XCTFail("not a cover") }
    XCTAssertEqual(ActivityViewerMapper.coverState(content, lessonTitle: "G", day: 1, mode: .player).lineArt.count, 1)
    XCTAssertTrue(ActivityViewerMapper.coverState(none, lessonTitle: "G", day: 1, mode: .thumbnail).lineArt.isEmpty)
    XCTAssertEqual(ActivityThumbnail.renderVersion, 11)
}
```

- [ ] **Step 1: Write the listed tests** (adjust `LineArtLayer.Item`'s property names to what Task 8 landed)
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour; register new files in `project.pbxproj`**
- [ ] **Step 4: Run again, watch them pass; also `ActivityViewerMapperTests` and `ActivityThumbnailTests`; `swiftlint` from `iphone/`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): covers, text pages, the player and thumbnails draw placed line art`

### Task 11: Design, theme and Reset rules, and the design's swatch page
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D10, D12, D14, D15, D25

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/CoverEditModel.swift:76-129` — `applyDesign`, `resetToDesign`, `editLineArt`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/LineArtDocument.swift` — `materialized(_:)`
- Create: `iphone/MakeReady/UI2/Containers/Programs/LineArtPalette.swift` — the first swatch page
- Test: `iphone/MakeReadyCaptureTests/CoverEditModelTests.swift`, `iphone/MakeReadyCaptureTests/LineArtPaletteTests.swift`

**Interfaces:**
- Consumes: `LineArtMapper.placement(defaultOf:)`, `LineArtMapper.items(for:)` (Task 10); `LineArtDocument` (Task 7); `CoverDesign.lineArt`, `CoverDesign.lineColor` (Task 8)
- Produces: `LineArtDocument.materialized(_:)` — a document in, the same with a line-art cover's implicit default written out; `CoverEditModel.editLineArt(_:)` — takes a document-to-document closure, materialises first; `LineArtPalette.coverPage(_:)` — a `CoverTheme` in, up to 9 hexes out; `LineArtPalette.textPage(themeId:)` — hexes, or nil when unthemed or unknown; `LineArtPalette.defaultColor(for:)` — a document in, a hex out

**Behaviour:**
- `materialized` writes `[default]` only for a cover with `content.lineArt` absent and a line-art design, under a fresh `"a"` + 8 hex id (D14)
- `applyDesign` materialises before changing the theme; then, if the new design is a line-art design and `lineArt` is `[]`, removes the key so the design's own drawing shows; entries are never touched (D15)
- `resetToDesign` also removes `content.lineArt` (D25)
- `coverPage`: line colour, title, subtitle, date-line colour, solid or base colour, wash colour — uppercased, de-duplicated in that order, cut to 9, then `#FFFFFF` and `#000000` appended (if missing) while under 9 (D10)
- `textPage`: ink, accent, each decoration's colour, background colours, same rule (D10)
- `defaultColor`: the first colour of the document's page, else `#FFFFFF` (D12)

**Tests:**
- `testFirstEditMaterialisesTheImplicitDrawing` (D14)

```swift
private func designed(_ theme: CoverTheme) -> ActivityDocument {
    var raw = ActivityDocument.cover().raw; raw[path: ["content", "theme"]] = .string(theme.rawValue)
    return ActivityDocument(raw: raw)
}

func testFirstEditMaterialisesTheImplicitDrawing() throws {
    let m = model(designed(.summit))
    m.editLineArt { doc in LineArtDocument.recoloring(id: doc.lineArt![0].id, hex: "#FF0000", in: doc) }
    let entry = try XCTUnwrap(m.document.lineArt?.first)
    XCTAssertEqual([entry.artKey, entry.color], ["mountain", "#FF0000"]); XCTAssertNotEqual(entry.id, "design")
    XCTAssertEqual(LineArtDocument.materialized(designed(.middle)), designed(.middle))
}
```

- `testChangingDesignKeepsEveryDrawingAndResetRemovesThem` (D15, D25)

```swift
func testChangingDesignKeepsEveryDrawingAndResetRemovesThem() {
    let m = model(designed(.summit))
    m.applyDesign(.band, starterMediaId: nil)
    XCTAssertEqual(m.document.lineArt?.map(\.artKey), ["mountain"])
    let kept = m.document.lineArt
    m.applyDesign(.vine, starterMediaId: nil)
    XCTAssertEqual(m.document.lineArt, kept)
    m.resetToDesign()
    XCTAssertNil(m.document.raw[path: ["content", "lineArt"]])   // D25
}
```

- `testALineArtDesignAddsItsDrawingOnlyToAPageWithNone` (D15)

```swift
func testALineArtDesignAddsItsDrawingOnlyToAPageWithNone() {
    let m = model(.cover())
    m.applyDesign(.vine, starterMediaId: nil)
    XCTAssertNil(m.document.raw[path: ["content", "lineArt"]]); XCTAssertEqual(LineArtMapper.items(for: m.document).count, 1)
    m.editLineArt { LineArtDocument.removing(id: $0.lineArt![0].id, from: $0) }
    XCTAssertEqual(m.document.lineArt, [])
    m.applyDesign(.northstar, starterMediaId: nil)
    XCTAssertNil(m.document.raw[path: ["content", "lineArt"]]); XCTAssertEqual(LineArtMapper.items(for: m.document).count, 1)
}
```

- `testTheFirstSwatchPageIsTheDesignsOwnColours` (D10, D12)

```swift
func testTheFirstSwatchPageIsTheDesignsOwnColours() throws {
    let summit = LineArtPalette.coverPage(.summit)
    XCTAssertEqual(summit.first, CoverDesign.of(.summit).lineColor?.uppercased())
    let order = ["#FFFFFF", "#D7E0EA", "#E8D9A8"].compactMap { summit.firstIndex(of: $0) }   // title, subtitle, date line
    XCTAssertEqual(order.count, 3); XCTAssertEqual(order, order.sorted())
    XCTAssertTrue(summit.contains("#1C2A4A")); XCTAssertTrue(summit.contains("#000000"))
    let theme = try XCTUnwrap(TextTheme.named("sage"))
    let page = try XCTUnwrap(LineArtPalette.textPage(themeId: "sage"))
    XCTAssertEqual(page.first, theme.ink.uppercased()); XCTAssertTrue(page.contains(theme.accent.uppercased()))
    XCTAssertNil(LineArtPalette.textPage(themeId: nil)); XCTAssertNil(LineArtPalette.textPage(themeId: "not-a-theme"))
    XCTAssertEqual(LineArtPalette.defaultColor(for: .text(objectText: "Hi")), "#FFFFFF")
    XCTAssertEqual(LineArtPalette.defaultColor(for: .text(objectText: "Hi", themeId: "sage")), theme.ink.uppercased())
}
```

- [ ] **Step 1: Write the listed tests** (if `sage` is not a `TextTheme` id, use the catalogue's first id wherever it appears)
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour; register new files in `project.pbxproj`**
- [ ] **Step 4: Run again, watch them pass; also the whole `CoverEditModelTests`; `swiftlint` from `iphone/`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): design, theme and Reset rules and the design swatch page`

### Task 12: The theme sheets apply on Select
App: iphone
Phase: 5
Recipe: /present-overlay · /transition-review
Decisions: D11, D21

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:126-139,2575-2830` — the three theme sheets pass their titles, mark on tap and apply on Select
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `ThemeSheet`'s `markedID`, `selectEnabled`, `onMark`, `onSelect`, `onCancel` (Task 8); the Model's existing `selectDesign`, `selectTextTheme`, `selectBlankSlate`, `selectBibleTheme`, `closeThemeSheet`
- Produces (on `ActivitiesEditorContainer.Model`): `themeSheetTitle`, `markedThemeID` (String?), `themeSheetSelectEnabled`, `markTheme(_:)`, `confirmThemeSheet(app:)` and `cancelThemeSheet()` (async), `Model.blankSlateID`

**Behaviour:**
- titles "Cover themes", "Text activity themes", "Bible activity themes"; opening marks the current design, or the page's theme when this build knows it (D21)
- `markTheme` only sets `markedThemeID` — no document change, no save; Select is enabled exactly while something is marked (D21)
- `confirmThemeSheet` applies the marked card through the kind's existing apply path (`selectBlankSlate` for `blankSlateID`), closes and saves once; an unchanged mark just closes (D21)
- `closeThemeSheet(opensEmptyBox: true)` is reached from Select only; `cancelThemeSheet` saves nothing (D21)
- the sheets stay in the `ThemeSheetPresentation` slot, not a typed Route — kept on purpose (D11)

**Tests:**
- `testATapMarksWithoutChangingTheDocumentAndSelectApplies` (D21)

```swift
func testATapMarksWithoutChangingTheDocumentAndSelectApplies() async {
    let (model, app) = stockedApp(["river": "m-river"])
    model.enterCoverEdit()
    await model.selectCoverTool(.design, app: app)
    XCTAssertEqual(model.themeSheetTitle, "Cover themes")
    XCTAssertEqual(model.markedThemeID, model.cover?.theme.rawValue)
    let before = model.document
    model.markTheme("band")
    XCTAssertEqual(model.document, before); XCTAssertTrue(model.themeSheetSelectEnabled)
    await model.confirmThemeSheet(app: app)
    XCTAssertEqual(model.document.raw[path: ["content", "theme"]], .string("band")); XCTAssertFalse(model.themeSheetOpen)
}
```

- `testCancelAndAnUnchangedSelectLeaveThePageAsItWas` (D21)

```swift
func testCancelAndAnUnchangedSelectLeaveThePageAsItWas() async {
    let (model, app) = stockedApp(["river": "m-river"])
    model.enterCoverEdit()
    let before = model.document
    await model.selectCoverTool(.design, app: app); model.markTheme("frame"); await model.cancelThemeSheet()
    XCTAssertEqual(model.document, before); XCTAssertFalse(model.themeSheetOpen)
    await model.selectCoverTool(.design, app: app); await model.confirmThemeSheet(app: app)
    XCTAssertEqual(model.document, before); XCTAssertFalse(model.themeSheetOpen)
}
```

- `testAnUnthemedTextPageStartsWithSelectDisabledAndBlankSlateAppliesOnSelect` (D21)

```swift
func testAnUnthemedTextPageStartsWithSelectDisabledAndBlankSlateAppliesOnSelect() async {
    let model = textModel(objects: 1)
    await model.openTextThemeSheet(app: AppState())
    XCTAssertNil(model.markedThemeID); XCTAssertFalse(model.themeSheetSelectEnabled)
    let before = model.document
    model.markTheme(ActivitiesEditorContainer.Model.blankSlateID)
    XCTAssertEqual(model.document, before)
    await model.confirmThemeSheet(app: AppState())
    XCTAssertEqual(model.document.background.color.uppercased(), "#FFFFFF"); XCTAssertFalse(model.themeSheetOpen)
}
```

- [ ] **Step 1: Write the listed tests** with the file's own `stockedApp` and `textModel` helpers; its existing tests that expect a card tap to apply now mark, then confirm
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Add the mark, confirm and cancel paths; pass title, mark and callbacks at the three `ThemeSheet` call sites**
- [ ] **Step 4: Run again, watch them pass; also the whole `ActivitiesEditorContainerTests`; `swiftlint` from `iphone/`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): theme sheets mark on tap and apply on Select`

### Task 13: Line art on text pages — the tool, selection, Color, Artwork and the picker
App: iphone
Phase: 5
Recipe: /present-overlay · /ios-error-surface
Decisions: D3, D4, D5, D6, D9, D10, D11, D12, D21, D23, D24, D26, D27

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/LineArtPickerModel.swift` — the picker's state
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — the text page's line-art state and the picker
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:130` — the Line art tool on a `text` canvas page's bar
- Test: `iphone/MakeReadyCaptureTests/LineArtPickerModelTests.swift`, `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `LineArtDocument` (Task 7); `LineArtPalette` (Task 11); `LineArtActions.loadLibrary`, `AppState.lineArt` (Task 6); `LineArtPickerSheet`, the editor screen's line-art state and `LineArtEdit` (Tasks 8, 9); `LineArtMapper.item(_:)` (Task 10)
- Produces: `LineArtPickerModel` — `@Observable`: `Mode` (`add`, or `swap(id:artKey:)`), `phase`, `search`, `activeTag`, `tags`, `results`, `markedKey`, `markedDrawing`, `selectEnabled`, `open(app:load:)` and `retry(app:load:)` (async; `load` returns Bool), `setSearch(_:)`, `toggleTag(_:)`, `mark(_:)`. On `ActivitiesEditorContainer.Model`: `selectedLineArtID`, `lineArtToolEnabled`, `lineArtPicker`, `lineArtSwatches` (hexes or nil), `selectLineArt(_:)`, `editLineArt(_:)`, `setLineArtColor(_:)`, `cancelLineArtPicker()`, and async `deleteLineArt(_:)`, `openLineArtPicker(swap:app:)`, `confirmLineArtPicker()`

**Behaviour:**
- `open`: `ready` at once with a loaded library, else `loading` then `ready` or `failed`; the failure never reaches the top banner (D11, D27)
- `results` and `tags` are `LineArtDocument.filter` and `tagChips`; `noMatch` when loaded with no results (D11)
- `selectEnabled`: `ready` and a marked drawing still in the library — so false at first in `add`; `swap` starts on the placement's `artKey` (D21)
- the tool is on a `text` canvas page's bar only; `lineArtToolEnabled` is `canAdd`; an add does nothing at 12, a swap still opens (D12, D24)
- confirm in `add` places the marked drawing at x 220, the visible canvas's centre y, in `LineArtPalette.defaultColor(for:)`, selected; in `swap` swaps in place; then closes and saves once through the existing save path (D11, D12)
- cancel, or leaving Edit, closes with the document unchanged (D21)
- one selection at a time: `selectLineArt` ends text selection and typing; selecting a text clears `selectedLineArtID` (D5, D26)
- `editLineArt` writes through `transforming`, themed pages too; `deleteLineArt` removes, deselects and saves (D6, D23)
- `lineArtSwatches` is `LineArtPalette.textPage(themeId:)`; Artwork swaps the selected drawing; the picker uses the `ThemeSheetPresentation` slot (D10, D4, D11)

**Tests:**
- `testThePickerLoadsFiltersAndMarks` — in `LineArtPickerModelTests.swift` (D3, D11, D21, D27)

```swift
private let library = [
    LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: ["peace", "prayer"], strokes: []),
    LineArtDrawing(key: "waves", name: "Waves", kind: "edge", w: 212, h: 51.7, tags: ["peace"], strokes: []),
]

func testThePickerLoadsFiltersAndMarks() async {
    let app = AppState(), picker = LineArtPickerModel(mode: .add)
    await picker.open(app: app, load: { false })
    XCTAssertEqual(picker.phase, .failed); XCTAssertFalse(picker.selectEnabled)
    await picker.retry(app: app, load: { app.lineArt = self.library; return true })
    XCTAssertEqual(picker.phase, .ready); XCTAssertEqual(picker.tags, ["peace", "prayer"]); XCTAssertFalse(picker.selectEnabled)
    picker.setSearch("dov"); XCTAssertEqual(picker.results.map(\.key), ["dove"])
    picker.mark("dove"); XCTAssertTrue(picker.selectEnabled)
    picker.setSearch("zzz"); XCTAssertEqual(picker.phase, .noMatch); XCTAssertEqual(picker.markedKey, "dove")
    picker.setSearch(""); picker.toggleTag("prayer"); XCTAssertEqual(picker.results.map(\.key), ["dove"])
    picker.toggleTag("prayer"); XCTAssertNil(picker.activeTag); XCTAssertEqual(picker.markedDrawing?.key, "dove")
    let gone = LineArtPickerModel(mode: .swap(id: "a1", artKey: "deleted-from-library"))   // D3: the page keeps its copy
    await gone.open(app: app, load: { true })
    XCTAssertNil(gone.markedDrawing); XCTAssertFalse(gone.selectEnabled)
}
```

- `testAddSelectSwapCancelAndDeleteOnATextPage` — in `ActivitiesEditorContainerTests.swift` (D5, D11, D12, D21, D26)

```swift
private func add(_ key: String, to model: ActivitiesEditorContainer.Model, app: AppState) async {
    await model.openLineArtPicker(swap: nil, app: app); model.lineArtPicker?.mark(key); await model.confirmLineArtPicker()
}

func testAddSelectSwapCancelAndDeleteOnATextPage() async throws {
    let app = AppState(); app.lineArt = lineArtLibrary   // dove (object), waves (edge), as Task 7's
    let model = textModel(objects: 1)
    await add("dove", to: model, app: app)
    var entry = try XCTUnwrap(model.document.lineArt?.first)
    XCTAssertEqual([entry.artKey, entry.color], ["dove", "#FFFFFF"]); XCTAssertEqual([entry.x, entry.width, entry.rotation], [220, 200, 0])
    XCTAssertEqual(model.selectedLineArtID, entry.id); XCTAssertNil(model.lineArtPicker)
    await model.tapObject(0); XCTAssertNil(model.selectedLineArtID)                     // D26: one selection at a time
    model.selectLineArt(entry.id); XCTAssertLessThan(model.editingIndex, 0)
    model.editLineArt(.init(id: entry.id, x: 100, y: 200, width: 320, rotation: 45)); model.setLineArtColor("#112233")
    await model.openLineArtPicker(swap: entry.id, app: app)
    XCTAssertEqual(model.lineArtPicker?.markedKey, "dove")
    let before = model.document
    model.lineArtPicker?.mark("waves"); model.cancelLineArtPicker()
    XCTAssertEqual(model.document, before)
    await model.openLineArtPicker(swap: entry.id, app: app); model.lineArtPicker?.mark("waves"); await model.confirmLineArtPicker()
    let id = entry.id; entry = try XCTUnwrap(model.document.lineArt?.first)
    XCTAssertEqual([entry.id, entry.artKey, entry.color], [id, "waves", "#112233"])
    XCTAssertEqual([entry.x, entry.y, entry.width, entry.rotation], [100, 200, 320, 45])
    await model.deleteLineArt(id)
    XCTAssertEqual(model.document.lineArt, []); XCTAssertNil(model.selectedLineArtID)
}
```

- `testADrawingMovesOnAThemedPageAndTheToolDisablesAtTwelve` (D10, D23, D24)

```swift
func testADrawingMovesOnAThemedPageAndTheToolDisablesAtTwelve() async throws {
    let app = AppState(); app.lineArt = lineArtLibrary
    let model = textModel(objects: 1, themeId: "sage")
    XCTAssertNotNil(model.lineArtSwatches)
    XCTAssertTrue(ActivitiesEditorMapper.pageBarTools(kind: "text", isFlow: false).contains(.lineArt))
    for _ in 0..<12 { await add("dove", to: model, app: app) }
    XCTAssertEqual(model.document.lineArt?.count, 12); XCTAssertFalse(model.lineArtToolEnabled)
    await model.openLineArtPicker(swap: nil, app: app)
    XCTAssertNil(model.lineArtPicker)
    let id = try XCTUnwrap(model.document.lineArt?.first?.id)
    model.editLineArt(.init(id: id, x: 50, y: 60, width: nil, rotation: nil))
    XCTAssertEqual(model.document.lineArt?.first?.x, 50)
}
```

- [ ] **Step 1: Write the listed tests** — give `textModel` a `themeId` parameter if it has none; `LineArtEdit`'s initialiser is what Task 9 landed
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour; register new files in `project.pbxproj`**
- [ ] **Step 4: Run again, watch them pass; also the whole `ActivitiesEditorContainerTests` and `ActivitiesEditorMapperTests`; `swiftlint` from `iphone/`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): add, select, recolour, swap and delete line art on text pages`

### Task 14: Line art on covers — the tool, selection, Color, Artwork and Reset
App: iphone
Phase: 5
Recipe: /present-overlay · /transition-review
Decisions: D4, D8, D10, D12, D14, D15, D22, D24, D25, D26

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:2575-2600,3002-3050` — the cover's line-art state and callbacks, on `CoverEditModel`
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: the Model's line-art members (Task 13) and sheet members (Task 12); `CoverEditModel.editLineArt`, `LineArtPalette` (Task 11); `LineArtMapper.placement(defaultOf:)` (Task 10); `CoverEditorScreen`'s line-art state, `onTextFrames` (Tasks 8, 9)
- Produces: the same Model functions working on a cover in Edit; `selectCoverTool(.lineArt)` and `selectCoverTool(.artwork)` open the picker

**Behaviour:**
- on a cover every line-art function runs through `CoverEditModel.editLineArt` and saves through `saveCover` (D14)
- the implicit default is selectable as id `"design"` without writing; its first edit, recolour, swap or delete materialises it and moves the selection to the new id (D14)
- `lineArtToolEnabled` counts what the cover draws — an implicit default is one (D24)
- `lineArtSwatches` is `LineArtPalette.coverPage(theme)`; a new drawing lands at x 220, y half the cover's drawn height (D10, D12, D22)
- selecting a drawing closes the cover panel and the edited slot, and opening either deselects; the Colour panel recolours a selected drawing (D26, D4)
- a confirmed Reset removes `content.lineArt` and the selection; a design change keeps both (D25, D15)
- the `onTextFrames` frames go back to the screen as snap targets (D8)

**Tests:**
- `testTheDesignsDrawingIsWrittenOnItsFirstEditAndDeleteLeavesAnEmptyArray` (D14)

```swift
private func summitCover() async -> (ActivitiesEditorContainer.Model, AppState) {
    let (model, app) = coverModel()
    app.lineArt = lineArtLibrary
    model.enterCoverEdit()
    await model.selectDesign(.summit, app: app)
    return (model, app)
}

func testTheDesignsDrawingIsWrittenOnItsFirstEditAndDeleteLeavesAnEmptyArray() async throws {
    let (model, _) = await summitCover()
    model.selectLineArt("design")
    XCTAssertNil(model.document.lineArt); XCTAssertEqual(model.selectedLineArtID, "design")
    model.setLineArtColor("#FF0000")
    let entry = try XCTUnwrap(model.document.lineArt?.first)
    XCTAssertEqual([entry.artKey, entry.color], ["mountain", "#FF0000"]); XCTAssertEqual(model.selectedLineArtID, entry.id)
    await model.deleteLineArt(entry.id)
    XCTAssertEqual(model.document.raw[path: ["content", "lineArt"]], .array([])); XCTAssertNil(model.selectedLineArtID)
}
```

- `testAddingToACoverUsesTheDesignsFirstColourKeepsTheDefaultAndStopsAtTwelve` (D10, D12, D24, D26)

```swift
func testAddingToACoverUsesTheDesignsFirstColourKeepsTheDefaultAndStopsAtTwelve() async throws {
    let (model, app) = await summitCover()
    XCTAssertEqual(model.lineArtSwatches, LineArtPalette.coverPage(.summit))
    await model.selectCoverTool(.lineArt, app: app); model.lineArtPicker?.mark("waves"); await model.confirmLineArtPicker()
    let art = try XCTUnwrap(model.document.lineArt)
    XCTAssertEqual(art.map(\.artKey), ["mountain", "waves"])
    XCTAssertEqual(art.last?.color, LineArtPalette.coverPage(.summit).first)
    XCTAssertEqual([art.last?.x, art.last?.width], [220, 440]); XCTAssertEqual(model.selectedLineArtID, art.last?.id)
    await model.selectCoverTool(.elements)
    XCTAssertNil(model.selectedLineArtID)   // D26
    for _ in 0..<10 { await model.selectCoverTool(.lineArt, app: app); model.lineArtPicker?.mark("dove"); await model.confirmLineArtPicker() }
    XCTAssertEqual(model.document.lineArt?.count, 12); XCTAssertFalse(model.lineArtToolEnabled)   // D24
}
```

- `testADesignChangeKeepsTheDrawingAndResetRemovesIt` (D15, D25)

```swift
func testADesignChangeKeepsTheDrawingAndResetRemovesIt() async throws {
    let (model, app) = await summitCover()
    model.selectLineArt("design"); model.editLineArt(.init(id: "design", x: 100, y: 100, width: 300, rotation: 45))
    let moved = try XCTUnwrap(model.document.lineArt)
    await model.selectCoverTool(.design, app: app); model.markTheme("frame"); await model.confirmThemeSheet(app: app)
    XCTAssertEqual(model.document.lineArt, moved); XCTAssertEqual(model.selectedLineArtID, moved.first?.id)
    await model.confirmResetCover()
    XCTAssertNil(model.document.raw[path: ["content", "lineArt"]]); XCTAssertNil(model.selectedLineArtID)
}
```

- [ ] **Step 1: Write the listed tests** (`lineArtLibrary` is Task 13's constant)
- [ ] **Step 2: Run via `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour; pass state, swatches, callbacks and text frames to `CoverEditorScreen`**
- [ ] **Step 4: Run again, watch them pass; also the whole `ActivitiesEditorContainerTests` and `CoverEditModelTests`; `swiftlint` from `iphone/`**
- [ ] **Step 5: Commit** — `feat(line-art-editing): add, select, recolour, swap and delete line art on covers`
