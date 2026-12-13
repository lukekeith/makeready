# theme-backgrounds — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A curated, owner-imported **Backgrounds** collection of MakeReady media that every leader can pick from the iPhone's Choose image page (as a third, sliding tab) and from the group and program cover menus.

**Architecture:** The server marks MakeReady media with a nullable `collection` + unique `collectionKey`, stores Backgrounds full screen, filters `/api/media/browse` by collection with its own cursor, and gains a folder import command and fixture Backgrounds. The contract freezes when the server's second phase verifies. The iPhone then asks d2m for the tabs header and the collection presentation of `media-home`, adds a non-persisted `backgrounds` store, and wires the Backgrounds source into the Choose image page and the cover pick.

**Tech Stack:** server — Prisma via `server/schema/*.yaml` + Atlas, Express + zod, sharp, vitest + supertest, fixtures; iphone — SwiftUI containers over d2m-built `MakeReadyUI`, `@Observable` AppState + Actions, XCTest (`MakeReadyCaptureTests`).

**Spec:** `docs/features/theme-backgrounds/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(theme-backgrounds): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–2 | Media carries `collection`/`collectionKey`; the super-admin create/patch store and manage Backgrounds; browse filters by collection with its own cursor |
| 2 | server | 3–4 | Fixture Backgrounds import on every reset; `npm run media:backgrounds:import` loads a folder; the contract freezes |
| 3 | iphone | 5–7 | d2m has landed the tabs header and the `media-home` collection presentation; AppState holds Backgrounds; the pure rules (sources, mapper order, which kinds) exist |
| 4 | iphone | 8–9 | The Choose image page shows Photos · Media · Backgrounds tabs and picks Backgrounds; the group and program cover menus offer Backgrounds |

---

### Task 1: Schema + the Background writer (create, patch)
App: server
Phase: 1
Recipe: /api
Decisions: D1, D6, D7, D8, D14, D19, D21, D25

**Files:**
- Modify: `server/schema/enums.yaml` — add `MediaCollection` with value `BACKGROUNDS` (SC1)
- Modify: `server/schema/schema.yaml:1020-1170` (Media) — `collection` (`type: enum`, `enum: MediaCollection`, `nullable: true`), `collectionKey` (`type: string`, `nullable: true`, `unique: true`), and an index `fields: [organizationId, collection, collectionKey]` (SC2, SC3)
- Create: the migration, generated by `cd server && npm run schema:diff` — never hand-written
- Modify: `server/src/services/makeready-media.ts` — `MakeReadyMediaInput`, `writeVariants`, `createMakeReadyMedia`, `MakeReadyMediaPatch`, `updateMakeReadyMedia`
- Modify: `server/src/services/makeready-library.ts` — `toWireCollection`, `fromWireCollection`
- Modify: `server/src/routes/makeready-media.ts:25-41` — `createSchema`, `patchSchema`
- Test: `server/test/makeready-media.test.ts` — new `describe('Backgrounds (theme-backgrounds)')`

**Interfaces:**
- Produces: `MediaCollection` (Prisma enum, `BACKGROUNDS`); `Media.collection`, `Media.collectionKey`
- Produces: `MakeReadyMediaInput` gains `collection?: 'backgrounds'` and `collectionKey?: string`; `createMakeReadyMedia(input)` returns the row with `collection` as `"backgrounds" | null` and `tags`
- Produces: `MakeReadyMediaPatch` gains `collection?: 'backgrounds' | null` and `isActive?: boolean`
- Produces: `toWireCollection(value)` — Prisma enum or null → `"backgrounds"` or null; `fromWireCollection(value)` — the reverse; exported from `server/src/services/makeready-library.ts` (which both `makeready-media.ts` and `media-library.ts` already import — no import cycle) for Task 2's `mapRow`
- Produces: `writeVariants(baseName, image, limit)` — `limit` is `{ width, height }` of the original's box
- Frozen contract rows produced here (SPEC §Contract, verbatim):

```
| `POST /api/makeready/media` (EDIT) | server | the import command (`media:backgrounds:import`), the d2m import | session or API key, super admin | existing body + optional `collection: "backgrounds"`, `collectionKey: string` (1–120, `[a-z0-9-]`) (D14) | `201 { success, data: Media & { tags } }`; a Background's `url` is the full-size original (D6) | 400 key without collection or collection without key; 403 not super admin; 409 d2m slug already imported, or `collectionKey` already on any Media row (D19) |
| `PATCH /api/makeready/media/:id` (EDIT) | server | the import command (none yet calls it; future admin UI) | super admin | existing fields + optional `collection: "backgrounds" \| null`, `isActive: boolean` (D19) | unchanged | 400 `collection: "backgrounds"` on a row with no `collectionKey`; 403; 404 not MakeReady media |
```

**Behaviour:**
- zod `createSchema` gains `collection: z.enum(['backgrounds']).optional()` and `collectionKey: z.string().min(1).max(120).regex(/^[a-z0-9-]+$/).optional()`; a `superRefine` rejects one without the other with 400 (D14)
- zod `patchSchema` gains `collection: z.enum(['backgrounds']).nullable().optional()` and `isActive: z.boolean().optional()`; neither schema strips a field it accepts (global constraint)
- a create whose `collectionKey` exists on ANY Media row — any `collection`, any `isActive` — throws `MakeReadyMediaError(409, 'background <key> is already imported')` (D19)
- a Background's original is resized `fit: 'inside'` within 1320×2868, `withoutEnlargement`, JPEG quality 85; every other create keeps 1200×1200; the 400px and 150px variants are unchanged (D6)
- a Background's R2 base name is `<collectionKey>-<Date.now()>` (SPEC §server)
- `width`/`height`/`aspectRatio` are measured from the stored original buffer, for every create (D25)
- a Background created with no `altText` and no `tags` calls `enrichMediaWithAI(media.id, media.url, { title })` without awaiting it, its rejection caught and logged; with either given it is not called (D7, D21)
- PATCH `collection: null` clears `collection` and keeps `collectionKey`; PATCH `collection: "backgrounds"` on a row whose `collectionKey` is null → `MakeReadyMediaError(400, 'a Background needs a collectionKey')`; PATCH `isActive` sets it (D8, D19)

**Tests:**
- `stores a Background full screen with its key` — a 1500×3000 input → 201, `collection` `"backgrounds"`, stored `height` 2868 and `width` ≤1320 (D6, D25)

```ts
it('stores a Background full screen with its key', async () => {
  const tall = (await sharp({ create: { width: 1500, height: 3000, channels: 3, background: '#224466' } }).jpeg().toBuffer()).toString('base64')
  const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token))
    .send({ imageData: tall, title: `MRM ${stamp} bg`, altText: 'a', collection: 'backgrounds', collectionKey: `bg-${stamp}` })
  expect(res.status).toBe(201)
  expect(res.body.data.collection).toBe('backgrounds')
  const row = await prisma.media.findUniqueOrThrow({ where: { id: res.body.data.id } })
  expect(row.collectionKey).toBe(`bg-${stamp}`)
  expect(row.height).toBe(2868)
  expect(row.width).toBeLessThanOrEqual(1320)
  expect(row.url).toContain(`/makeready/bg-${stamp}-`)
})
```

- `a non-Background keeps the 1200 cap and records the stored size` (D6, D25)

```ts
it('a non-Background keeps the 1200 cap and records the stored size', async () => {
  const big = (await sharp({ create: { width: 2400, height: 1200, channels: 3, background: '#112233' } }).jpeg().toBuffer()).toString('base64')
  const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token)).send({ imageData: big, title: `MRM ${stamp} wide` })
  const row = await prisma.media.findUniqueOrThrow({ where: { id: res.body.data.id } })
  expect([row.width, row.height]).toEqual([1200, 600])
  expect(row.collection).toBeNull()
})
```

- `refuses a repeat key — active, hidden, or removed from the collection` (D19)

```ts
it('refuses a repeat key — active, hidden, or removed from the collection', async () => {
  const send = () => request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token))
    .send({ imageData: smallImage, title: `MRM ${stamp} dup`, altText: 'a', collection: 'backgrounds', collectionKey: `dup-${stamp}` })
  const first = await send()
  expect(first.status).toBe(201)
  expect((await send()).status).toBe(409)
  await prisma.media.update({ where: { id: first.body.data.id }, data: { isActive: false } })
  expect((await send()).status).toBe(409)
  await request(app).patch(`/api/makeready/media/${first.body.data.id}`).set('Authorization', bearer(admin.token)).send({ collection: null })
  expect((await send()).status).toBe(409)
})
```

- `the pairing rule is a 400 either way` (D14)

```ts
it('the pairing rule is a 400 either way', async () => {
  const post = (extra: object) => request(app).post('/api/makeready/media').set('Authorization', bearer(admin.token)).send({ imageData: smallImage, title: `MRM ${stamp} p`, ...extra })
  expect((await post({ collection: 'backgrounds' })).status).toBe(400)
  expect((await post({ collectionKey: `k-${stamp}` })).status).toBe(400)
  expect((await post({ collection: 'other', collectionKey: `k2-${stamp}` })).status).toBe(400)
})
```

- `a leader cannot create a Background` (D1)

```ts
it('a leader cannot create a Background', async () => {
  const res = await request(app).post('/api/makeready/media').set('Authorization', bearer(leader.token))
    .send({ imageData: smallImage, title: `MRM ${stamp} l`, collection: 'backgrounds', collectionKey: `l-${stamp}` })
  expect(res.status).toBe(403)
})
```

- `AI enrichment runs only when neither alt text nor tags came` — `enrichMediaWithAI` mocked through `vi.mock('../src/services/media-library.js', …)` keeping the original module (D7)

```ts
it('AI enrichment runs only when neither alt text nor tags came', async () => {
  enrich.mockClear()
  const bare = await createMakeReadyMedia({ image: smallBuffer, title: `MRM ${stamp} ai`, collection: 'backgrounds', collectionKey: `ai-${stamp}` })
  expect(enrich).toHaveBeenCalledWith(bare.id, bare.url, expect.objectContaining({ title: `MRM ${stamp} ai` }))
  enrich.mockClear()
  await createMakeReadyMedia({ image: smallBuffer, title: `MRM ${stamp} ai2`, tags: ['sky'], collection: 'backgrounds', collectionKey: `ai2-${stamp}` })
  expect(enrich).not.toHaveBeenCalled()
})
```

- `PATCH unhides, removes from and refuses re-adding a keyless row` (D8, D19)

```ts
it('PATCH unhides, removes from and refuses re-adding a keyless row', async () => {
  const bg = await createMakeReadyMedia({ image: smallBuffer, title: `MRM ${stamp} h`, altText: 'a', collection: 'backgrounds', collectionKey: `h-${stamp}` })
  await prisma.media.update({ where: { id: bg.id }, data: { isActive: false } })
  const patch = (body: object, id = bg.id) => request(app).patch(`/api/makeready/media/${id}`).set('Authorization', bearer(admin.token)).send(body)
  expect((await patch({ isActive: true })).status).toBe(200)
  expect((await prisma.media.findUniqueOrThrow({ where: { id: bg.id } })).isActive).toBe(true)
  await patch({ collection: null })
  const row = await prisma.media.findUniqueOrThrow({ where: { id: bg.id } })
  expect([row.collection, row.collectionKey]).toEqual([null, `h-${stamp}`])
  const plain = await createMakeReadyMedia({ image: smallBuffer, title: `MRM ${stamp} plain` })
  expect((await patch({ collection: 'backgrounds' }, plain.id)).status).toBe(400)
})
```

- [ ] **Step 1: Edit the two YAML files; run `cd server && npm run schema:validate && npm run schema:diff`** — commit the generated migration as generated
- [ ] **Step 2: Write the listed tests** (shared `smallImage` base64 / `smallBuffer` 16×9 helpers; `enrich` the mocked `enrichMediaWithAI`); afterAll deletes rows whose title starts `MRM ${stamp}`
- [ ] **Step 3: Run `cd server && npx vitest run test/makeready-media.test.ts`, watch them fail**
- [ ] **Step 4: Implement the Behaviour in `makeready-media.ts` and the route's two schemas; `docker restart makeready-server`**
- [ ] **Step 5: Run the same command, watch every test (old and new) pass; `npx tsc --noEmit`**
- [ ] **Step 6: Commit** — `feat(theme-backgrounds): Media.collection and the Background writer`

### Task 2: Browse by collection with its own cursor
App: server
Phase: 1
Recipe: /api
Decisions: D2, D4, D13, D16, D20

**Files:**
- Modify: `server/src/services/media-library.ts:76-94` — a key cursor codec beside the `createdAt|id` one
- Modify: `server/src/services/media-library.ts:332-449` (`listLibrary` `mapRow`) — `collection` mapped to the wire value
- Modify: `server/src/services/media-library.ts:576-591` (`BrowseFilters`, `listBrowse`)
- Modify: `server/src/routes/media.ts:338-358` — `/media/browse` passes `collection`
- Test: `server/test/media-browse.test.ts` — new `describe('browse with collection (theme-backgrounds)')`

**Interfaces:**
- Consumes: `toWireCollection`, `fromWireCollection` (Task 1); `MediaCollection`
- Produces: `encodeKeyCursor(key)` — `string` → base64url of `k|<key>`; `decodeKeyCursor(cursor)` — the key, or null for any other shape
- Produces: `BrowseFilters.collection?: string`; `listBrowse` throws `BrowseError(400, …)` per Behaviour
- Frozen contract row produced here (SPEC §Contract, verbatim):

```
| `GET /api/media/browse` (EDIT) | server | iphone | session | existing `sources, type, tags, q, cursor, limit` + optional `collection=backgrounds` (D13) | existing `{ success, data[], limit, hasMore, nextCursor }`; each item gains `collection: string \| null`, `collectionKey: string \| null` (D16) | 400 unknown `collection`; 400 bad `limit`; 400 a cursor of the wrong kind for the request (D20); 403 unknown source (without `collection`, unchanged) |
```

**Behaviour:**
- `collection=backgrounds` → where `organizationId = MAKEREADY_ORG_ID`, `collection = BACKGROUNDS`, `isActive = true`, `type = 'photo'`; `sources` ignored, `type` ignored; `tags` and `q` applied exactly as `listLibrary` applies them (D13, D20)
- order `collectionKey` ascending; page `limit` rows; `hasMore` when more exist; `nextCursor` = `encodeKeyCursor(last.collectionKey)`; the next page is `collectionKey > key` (D4, D20)
- any `collection` value other than `backgrounds` → 400 `unknown collection` (D13)
- with `collection`, a cursor `decodeKeyCursor` rejects → 400 `bad cursor`; without `collection`, a cursor that decodes as a key cursor → 400 `bad cursor`; without `collection` a malformed `createdAt|id` cursor keeps today's behaviour (D20)
- every browse and library item carries `collection` (`"backgrounds"` or null) and `collectionKey` (string or null), also without `collection=` (D16)
- with `collection`, items keep `isMakeReady: true` as every MakeReady item does today (D2)

**Tests:**
- `only active MakeReady Backgrounds, in key order, paged by key` (D4, D13, D20)

```ts
it('only active MakeReady Backgrounds, in key order, paged by key', async () => {
  const p1 = await request(app).get(`/api/media/browse?collection=backgrounds&q=${stamp}&limit=2`).set('Authorization', bearer(leader.token))
  expect(p1.status).toBe(200)
  expect(p1.body.data.map((i: any) => i.collectionKey)).toEqual([`${stamp}-01-a`, `${stamp}-02-b`])
  expect(p1.body.hasMore).toBe(true)
  const p2 = await request(app).get(`/api/media/browse?collection=backgrounds&q=${stamp}&limit=2&cursor=${p1.body.nextCursor}`).set('Authorization', bearer(leader.token))
  expect(p2.body.data.map((i: any) => i.collectionKey)).toEqual([`${stamp}-03-c`])
  expect(p2.body.data.every((i: any) => i.collection === 'backgrounds' && i.isMakeReady)).toBe(true)
})
```

(seed, every title containing `${stamp}` so `q=${stamp}` keeps fixture Backgrounds out of the page: three active Backgrounds keyed `${stamp}-03-c`, `${stamp}-01-a`, `${stamp}-02-b` created in that order — `-02-b` tagged `dawn-${stamp}` — one inactive `${stamp}-00-x`, a MakeReady photo `mbc-${stamp}-plain` with no collection)

- `tags and q narrow; sources and type are ignored` (D13, D20)

```ts
it('tags and q narrow; sources and type are ignored', async () => {
  const get = (qs: string) => request(app).get(`/api/media/browse?collection=backgrounds&${qs}`).set('Authorization', bearer(leader.token))
  expect((await get(`tags=dawn-${stamp}`)).body.data.map((i: any) => i.collectionKey)).toEqual([`${stamp}-02-b`])
  expect((await get(`q=${stamp}-c`)).body.data.map((i: any) => i.collectionKey)).toEqual([`${stamp}-03-c`])
  const ignored = await get(`q=${stamp}&sources=${orgA}&type=video`)
  expect(ignored.status).toBe(200)
  expect(ignored.body.data).toHaveLength(3)
})
```

- `unknown collection and wrong-kind cursors are 400` (D13, D20)

```ts
it('unknown collection and wrong-kind cursors are 400', async () => {
  const get = (qs: string) => request(app).get(`/api/media/browse?${qs}`).set('Authorization', bearer(leader.token))
  expect((await get('collection=other')).status).toBe(400)
  const dateCursor = encodeLibraryCursor(new Date(), 'x')
  expect((await get(`collection=backgrounds&cursor=${dateCursor}`)).status).toBe(400)
  expect((await get(`cursor=${encodeKeyCursor('01-a')}`)).status).toBe(400)
})
```

- `browse without collection is unchanged and carries the new fields` (D16)

```ts
it('browse without collection is unchanged and carries the new fields', async () => {
  const res = await request(app).get(`/api/media/browse?q=${stamp}`).set('Authorization', bearer(leader.token))
  expect(res.status).toBe(200)
  const bg = res.body.data.find((i: any) => i.collectionKey === `${stamp}-01-a`)
  expect(bg).toMatchObject({ collection: 'backgrounds', isMakeReady: true })
  expect(res.body.data.find((i: any) => i.title === `mbc-${stamp}-plain`)).toMatchObject({ collection: null, collectionKey: null })
})
```

- [ ] **Step 1: Write the listed tests with their seed** (rows made directly with `prisma.media.create`, `collection: 'BACKGROUNDS'`; afterAll deletes them)
- [ ] **Step 2: Run `cd server && npx vitest run test/media-browse.test.ts`, watch them fail**
- [ ] **Step 3: Implement the codec, `listBrowse`'s collection path and the route's pass-through; `docker restart makeready-server`**
- [ ] **Step 4: Run `cd server && npx vitest run test/media-browse.test.ts test/makeready-media.test.ts`, watch them pass; `npx tsc --noEmit`**
- [ ] **Step 5: Commit** — `feat(theme-backgrounds): browse Backgrounds by collection key`

### Task 3: Fixture Backgrounds and `importBackgrounds`
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D4, D5, D6, D7, D15, D21

**Files:**
- Create: `server/fixtures/images/backgrounds/` — six of the owner's images from `/Users/lukekeith/MakeReady/AI` (`01-alpenglow.jpg` … `06-copper-dunes.jpg`), each resized to fit 1320×2868, JPEG quality 85 (D6, D15)
- Create: `server/fixtures/images/backgrounds/index.ts` — `FIXTURE_BACKGROUNDS`: per file `{ key, file, title, altText, tags }` with committed text (D21)
- Modify: `server/src/services/makeready-media.ts` — `importBackgrounds`
- Modify: `server/fixtures/images.ts:324-337` — the MakeReady step also imports Backgrounds (skipped without R2, `:17-20`)
- Modify: `server/fixtures/screens/media-home.ts:80` — a comment that `full` relies on the reset's Backgrounds
- Modify: `server/fixtures/README.md:128` — one line: fixture Backgrounds need R2 like every fixture image
- Test: `server/test/makeready-media.test.ts` (`importBackgrounds`), `server/fixtures/__tests__/images.test.ts` (the index)

**Interfaces:**
- Consumes: `createMakeReadyMedia` with `collection`/`collectionKey`, `writeVariants(baseName, image, limit)` (Task 1)
- Produces: `BackgroundItem` — `{ key: string; title: string; altText: string; tags: string[]; file: Buffer }`
- Produces: `importBackgrounds(items: BackgroundItem[])` → `{ created, skipped, repaired }` numbers
- Produces: `FIXTURE_BACKGROUNDS` — readonly list of `{ key, file, title, altText, tags }`; `file` is the name inside the folder

**Behaviour:**
- per item: no row with `collectionKey = key` → `createMakeReadyMedia({ image, title, altText, description: altText, tags, collection: 'backgrounds', collectionKey: key })`; a row whose R2 object is missing → its variants re-written under the same base name with the Background box; else skipped — the `importFromCatalog` pattern (`makeready-media.ts:135-155`) (D21)
- because every fixture item carries `altText` and `tags`, a reset never calls the AI (D7, D21)
- the reset logs `fixtures: Backgrounds — <c> created, <r> repaired, <s> already there` (D15)
- keys are the lower-cased file stems, `01-alpenglow` … `06-copper-dunes` (D4, D5)

**Tests:**
- `importBackgrounds creates, then skips, then repairs a missing object` (D21)

```ts
it('importBackgrounds creates, then skips, then repairs a missing object', async () => {
  const item = { key: `fx-${stamp}`, title: `MRM ${stamp} fx`, altText: 'a ridge at dawn', tags: ['dawn'], file: smallBuffer }
  expect(await importBackgrounds([item])).toEqual({ created: 1, skipped: 0, repaired: 0 })
  expect(await importBackgrounds([item])).toEqual({ created: 0, skipped: 1, repaired: 0 })
  objectExistsMock.mockResolvedValueOnce(false)
  expect(await importBackgrounds([item])).toEqual({ created: 0, skipped: 0, repaired: 1 })
  const row = await prisma.media.findFirstOrThrow({ where: { collectionKey: `fx-${stamp}` }, include: { tags: true } })
  expect(row).toMatchObject({ collection: 'BACKGROUNDS', altText: 'a ridge at dawn' })
  expect(enrich).not.toHaveBeenCalledWith(row.id, expect.anything(), expect.anything())
})
```

- `the fixture Backgrounds are six, ordered, each with text and a file` (D15, D21)

```ts
it('the fixture Backgrounds are six, ordered, each with text and a file', () => {
  expect(FIXTURE_BACKGROUNDS.map((b) => b.key)).toEqual(['01-alpenglow', '02-midnight-rift', '03-fern-falls', '04-afterglow', '05-boreal-light', '06-copper-dunes'])
  for (const b of FIXTURE_BACKGROUNDS) {
    expect(b.title && b.altText && b.tags.length).toBeTruthy()
    expect(existsSync(new URL(`../images/backgrounds/${b.file}`, import.meta.url))).toBe(true)
  }
})
```

- [ ] **Step 1: Copy and resize the six images** (`sharp(..).rotate().resize(1320, 2868, { fit: 'inside', withoutEnlargement: true }).jpeg({ quality: 85 })`, a one-off command, not committed code); write `index.ts` with title, alt text and 3–6 tags per image from looking at it
- [ ] **Step 2: Write the listed tests** (`objectExistsMock` = the storage mock's `objectExists`)
- [ ] **Step 3: Run `cd server && npx vitest run test/makeready-media.test.ts fixtures/__tests__/images.test.ts`, watch them fail**
- [ ] **Step 4: Implement `importBackgrounds`, the reset step, the media-home comment and the README line; `docker restart makeready-server`**
- [ ] **Step 5: Run the same command plus `npx vitest run fixtures/__tests__/media-home.test.ts`, watch them pass; `npx tsc --noEmit`**
- [ ] **Step 6: Commit** — `feat(theme-backgrounds): fixture Backgrounds import on reset`

### Task 4: `npm run media:backgrounds:import` — and the contract freeze
App: server
Phase: 2
Recipe: test-driven-development
Decisions: D5, D6, D14, D19

**Files:**
- Create: `server/scripts/lib/makeready-api.ts` — `arg` and `postMedia`, moved from `scripts/media-makeready-import.ts:16-44`
- Modify: `server/scripts/media-makeready-import.ts` — imports them from the lib (behaviour unchanged)
- Create: `server/scripts/media-backgrounds-import.ts` — the command; exports `backgroundsFromDir`, `importFolder`; runs `main()` only when executed directly
- Modify: `server/package.json:30` — `"media:backgrounds:import": "tsx scripts/media-backgrounds-import.ts"`
- Test: `server/test/backgrounds-import.test.ts` — over a temp folder, HTTP stubbed

**Interfaces:**
- Produces: `arg(name)` → the value after `--name`, or undefined; `postMedia(api, key, body)` → HTTP status, retrying 429 up to 6 times at `retry-after` (default 1s) × attempt
- Produces: `backgroundsFromDir(dir)` → `{ file, key, title }[]` in file-name order
- Produces: `importFolder({ dir, api, key, post })` → `{ added, skipped, failed }`; `post` defaults to `postMedia`, injectable for the test
- Frozen contract row produced here (SPEC §Contract, verbatim):

```
| `npm run media:backgrounds:import` (ADD) | server | the owner (CLI) | `MAKEREADY_API_KEY` super-admin key | `-- --dir <folder> --api <url>` | prints one line per file (added · skipped · failed, a file over 7 MB failing as too large) and the totals; exit 1 when any failed | missing `--dir`/`--api`/key → usage message, exit 2 |
```

**Behaviour:**
- reads `.jpg`, `.jpeg`, `.png`, `.webp` (any case) directly in `--dir`, not subfolders, sorted by file name (D5)
- `key` = lower-cased stem; `title` = the stem without a leading `\d+-`, hyphens → spaces, each word capitalised: `01-alpenglow` → `Alpenglow`, `02-midnight-rift` → `Midnight Rift` (D5)
- a stem that lower-cases to something outside `[a-z0-9-]` fails that file with `bad name` and sends nothing (D14)
- POST body `{ imageData: <base64 file bytes>, title, collection: 'backgrounds', collectionKey: key }` — no `altText`, no `tags` (so the server enriches, D7); never resized here (D6)
- a file over 7 MB fails with `too large` and is not sent; 201 → added; 409 → skipped (D19); anything else → failed with its status
- prints one line per file — `+ <file>`, `= <file> (already there)`, `✗ <file>: <reason>` — then `Backgrounds → <api>: <a> added · <s> skipped · <f> failed (of <n>)`; exit 1 when any failed
- missing `--dir`, `--api` or `MAKEREADY_API_KEY` → `usage: MAKEREADY_API_KEY=… npm run media:backgrounds:import -- --dir <folder> --api <server url>` and exit 2
- 🔴 the last step records the contract freeze on the manifest (SPEC §Contract; REFERENCE §Contract and the contract freeze)

**Tests:**
- `derives keys and titles in file-name order, ignoring subfolders and other files` (D5)

```ts
it('derives keys and titles in file-name order, ignoring subfolders and other files', async () => {
  const dir = await tempDir({ '02-Midnight-Rift.JPG': 1, '01-alpenglow.jpg': 1, 'notes.txt': 1, 'sub/03-x.jpg': 1, '10-fern.webp': 1 })
  expect(backgroundsFromDir(dir)).toEqual([
    { file: '01-alpenglow.jpg', key: '01-alpenglow', title: 'Alpenglow' },
    { file: '02-Midnight-Rift.JPG', key: '02-midnight-rift', title: 'Midnight Rift' },
    { file: '10-fern.webp', key: '10-fern', title: 'Fern' },
  ])
})
```

- `posts each as a Background, skips a 409, fails too large and a bad name` (D5, D19)

```ts
it('posts each as a Background, skips a 409, fails too large and a bad name', async () => {
  const dir = await tempDir({ '01-a.jpg': 1, '02-b.jpg': 1, '03-big.jpg': 7 * 1024 * 1024 + 1, '04 bad!.jpg': 1 })
  const post = vi.fn(async (_api: string, _key: string, body: any) => (body.collectionKey === '02-b' ? 409 : 201))
  expect(await importFolder({ dir, api: 'http://x', key: 'k', post })).toEqual({ added: 1, skipped: 1, failed: 2 })
  expect(post).toHaveBeenCalledTimes(2)
  expect(post.mock.calls[0][2]).toEqual({ imageData: expect.any(String), title: 'A', collection: 'backgrounds', collectionKey: '01-a' })
})
```

- [ ] **Step 1: Write the listed tests** (`tempDir` writes files of the given byte sizes under `os.tmpdir()`)
- [ ] **Step 2: Run `cd server && npx vitest run test/backgrounds-import.test.ts test/makeready-import.test.ts`, watch the new ones fail**
- [ ] **Step 3: Extract `scripts/lib/makeready-api.ts`, write the command, add the package script**
- [ ] **Step 4: Run the same command, watch them pass; `npx tsc --noEmit`**
- [ ] **Step 5: Commit** — `feat(theme-backgrounds): media:backgrounds:import folder command`
- [ ] **Step 6: Record the freeze** — `node "$BUILDER_DIR/scripts/advance.mjs" docs/features/theme-backgrounds --set "contract=frozen <YYYY-MM-DD>" --commit "chore(theme-backgrounds): contract frozen"` (today's date)

### Task 5: d2m — the tabs header and the Backgrounds presentation of `media-home`
App: iphone
Phase: 3
Recipe: REFERENCE §Contract and the contract freeze
Decisions: D18, D23, D24

**Build-time risks carried here:**
- F2 — the tabs header is a new `PageHeader` style d2m must build and the owner must approve before the iPhone phase can wire it (D18); this is the iPhone's first task, and nothing else waits on it but the header and grid swaps (Tasks 8)
- F12 — d2m reports C-040 PageHeader's build blocked ("4 references changed after the contract"); the D18 request re-specs C-040 first. C-069 has no contract file of its own (it lives in `C-019-top-nav.md` §2b)
- F11 — the d2m request may propose a distinct glyph for the cover menu's Backgrounds row; a nit, not a gate

d2m owns every `iphone/MakeReadyUI/` file (root CLAUDE.md, d2m-built views): this task edits none by hand.

**Files:**
- Create: `docs/features/theme-backgrounds/d2m-request.md` — the two requests' intent, written from D18, D23, D24 and the Interfaces below
- Modify (by d2m, never by hand): `iphone/MakeReadyUI/PageHeader.swift`, `iphone/MakeReadyUI/Screens/Media/MediaHomeScreen.swift`, `iphone/MakeReadyUI/MediaBrowser.swift`, their fixtures and captures
- Test: whatever d2m lands with its captures; this task adds no XCTest

**Interfaces (asked of d2m; the landed names are recorded in `d2m-request.md` §Landed for Task 8):**
- Produces: `PageHeader.Style.tabs` — a back glyph, then a horizontally scrolling row of C-069 `NavTabButton`s (`hasAdd: false`), the selected one in its active treatment collapsed (expansion 0), the others inactive; the selected tab scrolled into view; inputs `tabs: [PageHeader.Tab]` (`id`, `label`), `selectedTabID: String`, `onTabSelect: (String) -> Void` (D18)
- Produces: `MediaHomeScreen` presentation `.collection` (default `.dated`): the C-129 grid anchored at the top, no month pills, no date label, tiles in the given order, Source/Leaders/Time chips hidden, search and Tags kept, empty copy "No backgrounds yet", the existing failed state "Couldn't load photos · Retry" (D23)
- Produces: a cover pick's plain header title is set by the caller ("Backgrounds" or "Choose image") — today's `.default` style already takes a title; no new style (D24)

**Behaviour:**
- one `check_project_change` per subject (`PageHeader`, screen `media-home`), then one `request_project_change` carrying both, `references: ["docs/features/theme-backgrounds/d2m-request.md", "docs/features/theme-backgrounds/SPEC.md"]` on this branch (D18, D23)
- `wait_project_change` until done: answer `questions` from SPEC §Decisions; retry a failed step once with `retry_project_change`; call again on `timedOut`
- a held item awaiting the owner's render approval (D18, D23 say the owner approves before wiring) → `approve_project_change` only if the SPEC or the owner's instructions in this run already approve it; otherwise stop and report it as a `human-step` park — never wire an unapproved render
- `titleMenu` stays for any other caller (SPEC §iphone)
- park only when `next` starts `cannot be done:`

- [ ] **Step 1: Write `d2m-request.md` and commit it** — `docs(theme-backgrounds): d2m request`
- [ ] **Step 2: `check_project_change` per subject, then one `request_project_change`**
- [ ] **Step 3: `wait_project_change` to done** — per Behaviour
- [ ] **Step 4: Append §Landed to `d2m-request.md`** — the exact type, case and parameter names d2m landed and their commit shas; run `cd iphone && swiftlint` and `npm run ios:build-check` from the repo root
- [ ] **Step 5: Commit** — `docs(theme-backgrounds): d2m landed the tabs header and Backgrounds grid`

### Task 6: AppState's Backgrounds store and `loadBackgrounds`
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D16, D24

**Files:**
- Modify: `iphone/MakeReady/State/Models/MediaModels.swift:40-61` — `MediaLibraryItem` gains `var collection: String? = nil`, `var collectionKey: String? = nil`
- Modify: `iphone/MakeReady/State/AppState.swift:125` — `let backgrounds = EntityStore<MediaLibraryItem>()` and `var backgroundIds: [String] = []`; `clearInMemory()` (`:1101` block) clears both
- Modify: `iphone/MakeReady/State/Actions/MediaActions.swift` — `loadBackgrounds()` beside `loadAllMedia` (`:191-243`)
- Modify: `iphone/MakeReady/State/AppState.swift` — `mediaItem(id:)` resolving an id from `mediaLibrary` then `backgrounds`
- Test: `iphone/MakeReadyCaptureTests/MediaBackgroundsStateTests.swift`

**Interfaces:**
- Consumes: `GET /api/media/browse?collection=backgrounds` per §Contract (Task 2); `MediaLibraryResponse` (`MediaModels.swift:140-146`)
- Produces: `AppState.backgrounds` (`EntityStore<MediaLibraryItem>`), `AppState.backgroundIds` (`[String]`, server order)
- Produces: `MediaActions.loadBackgrounds() async -> PhotoLoadOutcome`
- Produces: `MediaActions.backgroundsEndpoint(cursor: String?) -> String` — static, pure
- Produces: `AppState.mediaItem(id: String) -> MediaLibraryItem?`

**Behaviour:**
- endpoint `"/api/media/browse?collection=backgrounds&limit=200"` plus `&cursor=<queryValue>` when paging; pages by `nextCursor` until `hasMore` is false (D24)
- collects every page, then `backgrounds.replaceAll(items)` and `backgroundIds = items.map(\.id)` once, so a failure keeps what was there (D24)
- generation and org guards as `loadAllMedia` (`state.initialLoad.isCurrent(generation)`, `state.organizationId == orgId`) (D24)
- a load error is console-only: `recordError(…, context: "MediaActions.loadBackgrounds", surface: false)` → `.failed`; 401 policy as `loadAllMedia` (D24)
- never written into `mediaLibrary`, never persisted (`PersistedState` unchanged) (D24)
- `collection`/`collectionKey` decode when present and default to nil when absent (D16)

**Tests:**
- `the item decodes collection fields, and their absence` (D16)

```swift
func testItemDecodesCollectionFieldsAndTheirAbsence() throws {
    let with = try decodeItem(#"{"collection":"backgrounds","collectionKey":"01-alpenglow"}"#)
    XCTAssertEqual(with.collection, "backgrounds"); XCTAssertEqual(with.collectionKey, "01-alpenglow")
    let without = try decodeItem("")
    XCTAssertNil(without.collection); XCTAssertNil(without.collectionKey)
}
```

- `the endpoint asks for Backgrounds, 200 at a time, with the cursor` (D24)

```swift
func testBackgroundsEndpoint() {
    XCTAssertEqual(MediaActions.backgroundsEndpoint(cursor: nil), "/api/media/browse?collection=backgrounds&limit=200")
    XCTAssertTrue(MediaActions.backgroundsEndpoint(cursor: "abc").hasSuffix("&cursor=abc"))
}
```

- `an id resolves from the library or the Backgrounds store; sign-out clears Backgrounds` (D24)

```swift
func testMediaItemResolvesFromEitherStoreAndSignOutClears() {
    let state = AppState.shared
    state.backgrounds.replaceAll([item("bg1", collection: "backgrounds")]); state.backgroundIds = ["bg1"]
    XCTAssertEqual(state.mediaItem(id: "bg1")?.id, "bg1")
    XCTAssertNil(state.mediaLibrary["bg1"])
    state.clearAllData()
    XCTAssertTrue(state.backgrounds.all.isEmpty); XCTAssertEqual(state.backgroundIds, [])
}
```

(`decodeItem(_ extra:)` builds a minimal `MediaLibraryItem` JSON with the extra keys spliced in; `clearAllData()` (`AppState.swift:1054`) runs `clearInMemory()`, which holds `mediaLibrary.clear()` at `:1101`)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them through `iphone-xctest` (`-only-testing:MakeReadyCaptureTests/MediaBackgroundsStateTests`), watch them fail**
- [ ] **Step 3: Implement the model fields, the store, `mediaItem(id:)`, `backgroundsEndpoint` and `loadBackgrounds`**
- [ ] **Step 4: Run them through `iphone-xctest`, watch them pass; `cd iphone && swiftlint`**
- [ ] **Step 5: Commit** — `feat(theme-backgrounds): AppState Backgrounds store and loader`

### Task 7: The pure rules — three sources, the collection order, which kinds take an image
App: iphone
Phase: 3
Recipe: test-driven-development
Decisions: D3, D18, D22, D23, D24

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Media/ImageChooserSource.swift` — `case backgrounds` after `library`; titles Photos · Media · Backgrounds
- Create: `iphone/MakeReady/UI2/Containers/Media/CoverLibrarySource.swift` — `enum CoverLibrarySource { case all, backgrounds }`
- Modify: `iphone/MakeReady/UI2/Containers/Media/MediaHomeMapper.swift` — `collectionOutput`
- Modify: `iphone/MakeReady/UI2/Containers/Media/MediaHomeContainer.swift:17-51` — `librarySource(for:)`, `showsLibraryChips(_:)`, `headerTitle(_:)`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — `offersBackgroundImage(canvasContent:)`
- Test: `iphone/MakeReadyCaptureTests/MediaHomeContainerTests.swift` (`:220` becomes the three tabs), `MediaHomeMapperTests.swift`, `ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `MediaLibraryItem.collectionKey` (Task 6); `MediaHomeMapper.Output`, `Selection` (`MediaHomeMapper.swift:52-80`); `ActivitiesEditorContainer.Model.CanvasContent` (`:1902`)
- Produces: `ImageChooserSource.backgrounds`; `CoverLibrarySource` (`.all`, `.backgrounds`)
- Produces: `MediaHomeContainer.librarySource(for chooser: ImageChooserSource) -> CoverLibrarySource` (`.backgrounds` only for `.backgrounds`)
- Produces: `MediaHomeContainer.showsLibraryChips(_ source: CoverLibrarySource) -> Bool` — Source, Leaders and Time chips
- Produces: `MediaHomeContainer.headerTitle(_ mode: Mode, source: CoverLibrarySource) -> String`
- Produces: `MediaHomeMapper.collectionOutput(items: [MediaLibraryItem], selection: Selection, categories: [TagCategory]) -> Output`
- Produces: `ActivitiesEditorContainer.offersBackgroundImage(canvasContent: Model.CanvasContent) -> Bool`

**Behaviour:**
- `ImageChooserSource.allCases.map(\.title)` = `["Photos", "Media", "Backgrounds"]`; raw value `backgrounds`; an unknown stored value is still Photos (D18, SPEC §Apps backward compatibility)
- `showsLibraryChips(.backgrounds)` is false, `(.all)` true; search and Tags are not chips and stay (D3, D23)
- `headerTitle(.pick(_), source: .backgrounds)` = "Backgrounds"; `(.pick(_), .all)` = "Choose image" (D24)
- `collectionOutput` keeps the input order (server key order), drops non-photos, applies the selection's search and tags exactly as `output` does (`:84-97`), never re-sorts by date; `dateRange` nil (D23)
- `offersBackgroundImage` is true for `.activity` (text and Bible pages — `ActivityEntry.swift:15` canvas kinds) and `.cover`; false for `.poll`, `.write`, `.youtube`, `.readOnly` and `.videoRecorder`/`.videoPending` (video), `.typeGrid` (D22)

**Tests:**
- `the chooser has three tabs in order` (D18) — replaces `testTheSourceMenuListsPhotosThenMediaLibrary`

```swift
func testTheChooserHasThreeTabsInOrder() {
    XCTAssertEqual(ImageChooserSource.allCases.map(\.title), ["Photos", "Media", "Backgrounds"])
    XCTAssertEqual(ImageChooserSource(rawValue: "backgrounds"), .backgrounds)
}
```

- `Backgrounds is remembered; unknown still falls back to Photos` (D3, D18)

```swift
func testBackgroundsIsRememberedAndUnknownIsPhotos() throws {
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "image-chooser-bg"))
    defaults.removePersistentDomain(forName: "image-chooser-bg")
    ImageChooserSource.backgrounds.store(in: defaults)
    XCTAssertEqual(ImageChooserSource.stored(in: defaults), .backgrounds)
    defaults.set("stock", forKey: "imageChooser.source")
    XCTAssertEqual(ImageChooserSource.stored(in: defaults), .photos)
}
```

- `Backgrounds hides the Source, Leaders and Time chips; a Backgrounds cover pick is titled Backgrounds` (D23, D24)

```swift
func testBackgroundsChipsAndCoverTitle() {
    XCTAssertEqual(MediaHomeContainer.librarySource(for: .backgrounds), .backgrounds)
    XCTAssertEqual(MediaHomeContainer.librarySource(for: .library), .all)
    XCTAssertFalse(MediaHomeContainer.showsLibraryChips(.backgrounds))
    XCTAssertTrue(MediaHomeContainer.showsLibraryChips(.all))
    XCTAssertEqual(MediaHomeContainer.headerTitle(.pick(.group("g")), source: .backgrounds), "Backgrounds")
    XCTAssertEqual(MediaHomeContainer.headerTitle(.pick(.group("g")), source: .all), "Choose image")
}
```

- `the collection output keeps server order and still filters` (D23)

```swift
func testCollectionOutputKeepsServerOrderAndFilters() {
    let items = [photo("c", key: "03-c", createdAt: 1, tags: ["dawn"]), photo("a", key: "01-a", createdAt: 3), photo("b", key: "02-b", createdAt: 2, tags: ["dawn"])]
    XCTAssertEqual(MediaHomeMapper.collectionOutput(items: items, selection: .init(), categories: []).tiles.map(\.id), ["c", "a", "b"])
    var dawn = MediaHomeMapper.Selection(); dawn.tags = ["dawn"]
    XCTAssertEqual(MediaHomeMapper.collectionOutput(items: items, selection: dawn, categories: []).tiles.map(\.id), ["c", "b"])
}
```

- `only text, Bible and cover take a background image` (D22)

```swift
func testOnlyTextBibleAndCoverTakeABackgroundImage() {
    typealias C = ActivitiesEditorContainer.Model.CanvasContent
    XCTAssertTrue(ActivitiesEditorContainer.offersBackgroundImage(canvasContent: .activity))   // text, bible
    XCTAssertTrue(ActivitiesEditorContainer.offersBackgroundImage(canvasContent: .cover))
    for c: C in [.poll, .write, .youtube, .readOnly, .videoRecorder, .videoPending, .typeGrid] {   // poll, write, youtube, video
        XCTAssertFalse(ActivitiesEditorContainer.offersBackgroundImage(canvasContent: c), "\(c)")
    }
}
```

(`Selection`'s field names are the mapper's own — use them; `photo(_:key:createdAt:tags:)` builds a photo `MediaLibraryItem` with that `collectionKey`)

- [ ] **Step 1: Write the listed tests; delete `testTheSourceMenuListsPhotosThenMediaLibrary`**
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement the Interfaces**
- [ ] **Step 4: Run them through `iphone-xctest`, watch them pass; `cd iphone && swiftlint`**
- [ ] **Step 5: Commit** — `feat(theme-backgrounds): Backgrounds source rules and collection order`

### Task 8: The Choose image page — tabs, the Backgrounds grid, the pick
App: iphone
Phase: 4
Recipe: /present-overlay
Decisions: D3, D6, D18, D23, D24

**Build-time risk carried here:** F2/F12 — wires only what Task 5 recorded in `d2m-request.md` §Landed; a name there that differs from Task 5's Interfaces wins.

**Files:**
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:67,136` — `.chooseCoverFromLibrary(owner:, source: CoverLibrarySource = .all)`, `isFullScreen` match
- Modify: `iphone/MakeReady/UI2/Shell/UI2Shell.swift:351` — passes `source` into `MediaHomeContainer(mode: .pick(owner), coverSource:)`
- Modify: `iphone/MakeReady/UI2/Containers/Media/MediaHomeContainer.swift:130-196,250-259,427-445,524-552` — header, load, mapper choice, pick lookups, the `replaceTop` match at `:532`
- Test: `iphone/MakeReadyCaptureTests/MediaHomeContainerTests.swift`

**Interfaces:**
- Consumes: `PageHeader.Style.tabs` and `MediaHomeScreen`'s `.collection` presentation as landed (Task 5 §Landed); `AppState.backgrounds`, `backgroundIds`, `mediaItem(id:)`, `MediaActions.loadBackgrounds()` (Task 6); `ImageChooserSource`, `CoverLibrarySource`, `librarySource(for:)`, `showsLibraryChips(_:)`, `headerTitle(_:source:)`, `MediaHomeMapper.collectionOutput` (Task 7)
- Produces: `MediaHomeContainer.headerTabs(selected: ImageChooserSource) -> (tabs: [PageHeader.Tab], selectedID: String)` — pure
- Produces: `MediaHomeContainer.select(tab id: String, defaults: UserDefaults) -> ImageChooserSource?` — stores and returns the source, nil for an unknown id
- Produces: `MediaHomeContainer.backgroundItems(app: AppState) -> [MediaLibraryItem]` — `backgroundIds` resolved through `backgrounds`, in order

**Behaviour:**
- in `.pickActivityBackground` the header is the tabs style over `ImageChooserSource.allCases`, the stored source selected; a tab tap switches the grid at once and stores the source (D18)
- in `.pick(owner)` the header is the plain `.default` style titled `headerTitle(mode, source:)`, no tabs (D24)
- `librarySource` = the selected chooser tab's `librarySource(for:)` in `.pickActivityBackground`, the route's `source` in `.pick` (D24)
- with `.backgrounds`: `loadBackgrounds()` runs each time the source opens; the grid is `collectionOutput` over `backgroundItems`, in the `.collection` presentation with `showsLibraryChips` false; failed → the screen's existing failed state, Retry reloads (D23)
- tiles use `MediaHomeMapper.tileURLs` (the 400px `-md.jpeg` from `url`) as today (D6, SPEC §iphone)
- `pick` and `pickBackground` look items up with `AppState.shared.mediaItem(id:)` so a Background tap delivers the same `ActivityBackgroundPick` / `newPick(…, sourceMediaId:)` as a library tap; `replaceTop` names the same route with its `source` (D3, D24)
- every other `.chooseCoverFromLibrary` match compiles with the new associated value (D24)

**Tests:**
- `the header passes every source as a tab with the stored one selected; selecting stores it` (D18)

```swift
func testHeaderTabsAndSelectionStores() throws {
    let header = MediaHomeContainer.headerTabs(selected: .backgrounds)
    XCTAssertEqual(header.tabs.map(\.label), ["Photos", "Media", "Backgrounds"])
    XCTAssertEqual(header.selectedID, "backgrounds")
    let defaults = try XCTUnwrap(UserDefaults(suiteName: "chooser-tabs")); defaults.removePersistentDomain(forName: "chooser-tabs")
    XCTAssertEqual(MediaHomeContainer.select(tab: "library", defaults: defaults), .library)
    XCTAssertEqual(ImageChooserSource.stored(in: defaults), .library)
    XCTAssertNil(MediaHomeContainer.select(tab: "nope", defaults: defaults))
}
```

- `Backgrounds items come in server order from their own store` (D23, D24)

```swift
func testBackgroundItemsInServerOrder() {
    let app = AppState.shared
    app.backgrounds.replaceAll([bg("b"), bg("a")]); app.backgroundIds = ["a", "b"]
    XCTAssertEqual(MediaHomeContainer.backgroundItems(app: app).map(\.id), ["a", "b"])
}
```

- `a Background tap resolves like a library tap` (D3, D24)

```swift
func testABackgroundResolvesLikeALibraryItem() {
    let app = AppState.shared
    app.backgrounds.replaceAll([bg("bg9")]); app.backgroundIds = ["bg9"]
    XCTAssertEqual(app.mediaItem(id: "bg9")?.url, bg("bg9").url)
    XCTAssertEqual(UI2Destination.chooseCoverFromLibrary(owner: .group("g"), source: .backgrounds),
                   .chooseCoverFromLibrary(owner: .group("g"), source: .backgrounds))
    XCTAssertNotEqual(UI2Destination.chooseCoverFromLibrary(owner: .group("g")),
                      .chooseCoverFromLibrary(owner: .group("g"), source: .backgrounds))
}
```

- [ ] **Step 1: Read `d2m-request.md` §Landed; write the listed tests**
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Implement the route change and the container wiring to the Behaviour; `/transition-review` over the diff; errors per `/ios-error-surface`**
- [ ] **Step 4: Run `MediaHomeContainerTests`, `MediaHomeMapperTests`, `GroupDetailCoverTapTests` and `StudyProgramHomeContainerTests` through `iphone-xctest`, watch them pass; `cd iphone && swiftlint`**
- [ ] **Step 5: Commit** — `feat(theme-backgrounds): Backgrounds tab on the Choose image page`

### Task 9: Backgrounds in the group and program cover menus
App: iphone
Phase: 4
Recipe: /nav-route · tiny
Decisions: D9, D24

**Build-time risk carried here:** F11 — keep glyph `image` for the Backgrounds row unless Task 5 §Landed records a d2m-proposed glyph.

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Groups/GroupDetailContainer.swift:131-181` — `CoverChoice.backgrounds`, the two menus, `runPendingCoverChoice`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:330-352` — its choice switch goes through `route(for:owner:)`, which pushes the Backgrounds route
- Test: `iphone/MakeReadyCaptureTests/GroupDetailCoverTapTests.swift`, `StudyProgramHomeContainerTests.swift`

**Interfaces:**
- Consumes: `.chooseCoverFromLibrary(owner:, source:)`, `CoverLibrarySource.backgrounds` (Task 8, Task 7)
- Produces: `GroupDetailContainer.CoverChoice.backgrounds` (raw value `"Backgrounds"`)
- Produces: `StudyProgramHomeContainer.route(for:owner:)` — a `CoverChoice` and the `CoverOwner` → the `UI2Destination` it pushes, or nil

**Behaviour:**
- `coverActions` labels = Edit image · Change image · Choose from library · Backgrounds · View image (D9)
- `noCoverActions` labels = Photos · Choose from library · Backgrounds (D9)
- the Backgrounds row's glyph is `image` (D9, F11)
- choosing it pushes `.chooseCoverFromLibrary(owner: <the owner>, source: .backgrounds)` from the group detail and the program home; the pick goes through the existing framing step (D9, D24)

**Tests:**
- `the cover menus offer Backgrounds after Choose from library` (D9)

```swift
func testCoverMenusOfferBackgrounds() {
    XCTAssertEqual(GroupDetailContainer.coverActions.map(\.label), ["Edit image", "Change image", "Choose from library", "Backgrounds", "View image"])
    XCTAssertEqual(GroupDetailContainer.noCoverActions.map(\.label), ["Photos", "Choose from library", "Backgrounds"])
    XCTAssertEqual(GroupDetailContainer.coverActions[3].glyph, "image")
    XCTAssertEqual(GroupDetailContainer.CoverChoice(label: "Backgrounds"), .backgrounds)
}
```

- `the program home pushes the Backgrounds cover pick` (D9, D24) — the program reuses the group's rows (`StudyProgramHomeContainer.swift:58,337-340`); its choice → route mapping is made a pure static `StudyProgramHomeContainer.route(for: GroupDetailContainer.CoverChoice, owner: CoverOwner) -> UI2Destination?` (nil for the choices it handles in place)

```swift
func testProgramBackgroundsChoicePushesTheBackgroundsPick() {
    XCTAssertEqual(StudyProgramHomeContainer.route(for: .backgrounds, owner: .program("p")),
                   .chooseCoverFromLibrary(owner: .program("p"), source: .backgrounds))
    XCTAssertEqual(StudyProgramHomeContainer.route(for: .library, owner: .program("p")),
                   .chooseCoverFromLibrary(owner: .program("p")))
}
```

- [ ] **Step 1: Write the listed tests; update any existing row-list assertion (`GroupDetailCoverTapTests.swift:29,38`)**
- [ ] **Step 2: Run them through `iphone-xctest`, watch them fail**
- [ ] **Step 3: Add the choice, the rows and both pushes**
- [ ] **Step 4: Run them through `iphone-xctest`, watch them pass; `cd iphone && swiftlint`**
- [ ] **Step 5: Commit** — `feat(theme-backgrounds): Backgrounds in the cover menus`
