# youtube-activity — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Leaders on iPhone add a YouTube activity by pasting a link; the server checks the video against the YouTube Data API, stores its details and our own copy of its cover once per video, serves a `youtube` summary on every payload (healing ID-only rows on first load) and refuses to publish an empty YouTube activity; the app hosts the d2m-built `youtube-activity` page and `youtube-editor`.

**Architecture:** A YouTube activity stays a `ContentActivity` of kind `youtube` whose document holds `youtubeVideoId` + `startSeconds`. A new `YouTubeVideo` table keyed by video ID holds the Data API record and an R2 cover key; `services/youtube.ts` talks to the Data API and copies covers, `services/youtube-video.service.ts` owns lookup and `summariesFor` (fill on load), and `routes/youtube.ts` adds `POST /api/youtube/lookup`. The iPhone decodes the summary, looks links up through `YouTubeActions`, hosts `YoutubeEditorScreen` in a new `YoutubeEditorContainer` and `YoutubeActivityScreen` in a lesson-editor slot d2m adds — the write-activity build, kind for kind.

**Tech Stack:** server — Express + Prisma (schema YAML → Atlas migration) + zod + express-rate-limit + vitest/supertest, R2 via `services/storage.ts`. iphone — Swift/SwiftUI, `@Observable` + Actions, `ActivityDocument` raw-JSON model, XCTest in `MakeReadyCaptureTests`, d2m via the `d2m-channel` MCP server.

**Spec:** `docs/features/youtube-activity/SPEC.md`

**Test helpers:** names in test code that no task produces (`post`, `put`, `order`, `rows`, `publish`, `togglePublished`, `addDraftActivity`, `runScenario`, `wipeFixtures`, `decodeActivity`, `ScriptedAPI`, `editorModel`, `newModel`, `summary`) are the test file's own helpers — reuse the neighbouring test file's helper where one exists (the Pattern line names it), else write it in the test file; match the real response paths and method names the code has, keeping each assertion's meaning.

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(youtube-activity): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–3 | `youtube_videos` exists; YouTube IDs validate per D22 and the new error codes exist; `services/youtube.ts` parses every start-time form, calls the Data API, judges acceptance and copies the cover to R2 |
| 2 | server | 4–6 | `summariesFor` serves summaries with fill on load; `POST /api/youtube/lookup` works (auth, keyless mode, limiter); every serialized `youtube` activity and program summary carries `youtube` |
| 3 | server | 7–8 | Publish refuses an empty YouTube; fixtures seed the YouTube screens; the contract freezes |
| 4 | iphone | 9–12 | d2m has added the lesson-editor slot, the start-time line and the notice copy; the app decodes `youtube`, looks links up and runs `youtube-editor` behind `.youtubeEditor` |
| 5 | iphone | 13–15 | The lesson editor shows the YouTube page and opens the editor; both pickers create a YouTube activity; the rail chip draws the page; the embed passes `rel=0` |

---

### Task 1: `YouTubeVideo` table and its migration
App: server
Phase: 1
Recipe: /api
Decisions: D5, D6, D13

**Files:**
- Modify: `server/schema/schema.yaml` — model `YouTubeVideo` after `AnalyticsRefreshState` (:4348-4373), its string-PK pattern
- Create (generated, never hand-edited): the Atlas migration from `npm run schema:diff`, plus the regenerated `prisma/schema.prisma` and `atlas.sum`
- Test: `server/test/youtube-videos-migration.test.ts` — the table and its columns

**Interfaces:**
- Produces: Prisma model `YouTubeVideo` (`prisma.youTubeVideo`), table `youtube_videos`, the fields below

**Behaviour:**
- the model, exactly (SC1, D5, D6, D13):

```yaml
  YouTubeVideo:
    table_name: youtube_videos
    fields:
      videoId:
        type: string
        primary: true
        description: "YouTube video ID (^[A-Za-z0-9_-]{11}$)"
      title:
        type: text
        default: ""
      channelTitle:
        type: text
        default: ""
      durationSeconds:
        type: int
        nullable: true
      embeddable:
        type: boolean
        default: false
      privacyStatus:
        type: string
        default: ""
      unavailableReason:
        type: string
        nullable: true
        description: "not_found | private | not_embeddable | age_restricted; null = accepted (D2)"
      coverKey:
        type: string
        nullable: true
        description: "R2 key youtube-covers/<videoId>-<epoch ms>.jpg (D6)"
      data:
        type: json
        description: "The Data API videos.list item verbatim; {} for not_found"
      fetchedAt:
        type: datetime
      createdAt:
        type: datetime
        default: now()
      updatedAt:
        type: datetime
        updatedAt: true
```

- the migration comes from `npm run schema:diff` only; `npm run schema:validate` passes (global constraint)

**Tests:**
- `youtube_videos has its columns and a videoId primary key` (SC1)

```ts
it('youtube_videos has its columns and a videoId primary key', async () => {
  const cols = await prisma.$queryRaw<{ column_name: string }[]>`SELECT column_name FROM information_schema.columns WHERE table_name = 'youtube_videos'`
  expect(cols.map((c) => c.column_name).sort()).toEqual(['channelTitle', 'coverKey', 'createdAt', 'data', 'durationSeconds', 'embeddable', 'fetchedAt', 'privacyStatus', 'title', 'unavailableReason', 'updatedAt', 'videoId'].sort())
  const pk = await prisma.$queryRaw<{ indexdef: string }[]>`SELECT indexdef FROM pg_indexes WHERE tablename = 'youtube_videos'`
  expect(pk.some((i) => /UNIQUE/.test(i.indexdef) && /"videoId"/.test(i.indexdef))).toBe(true)
})
```

- `a second row for one video ID is refused` (SC1)

```ts
it('a second row for one video ID is refused', async () => {
  const row = { videoId: 'Mig_Test_01', data: {}, fetchedAt: new Date() }
  await prisma.youTubeVideo.create({ data: row })
  await expect(prisma.youTubeVideo.create({ data: row })).rejects.toThrow()
  await prisma.youTubeVideo.delete({ where: { videoId: row.videoId } })
})
```

- [ ] **Step 1: Write the listed tests** in `server/test/youtube-videos-migration.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/youtube-videos-migration.test.ts`, watch them fail** — relation does not exist
- [ ] **Step 3: Add the model to `schema.yaml`, run `npm run schema:diff`, then `npm run schema:validate`**
- [ ] **Step 4: Run the test again, watch it pass**; `npx tsc --noEmit` in `server/`
- [ ] **Step 5: Commit** — `feat(youtube-activity): youtube_videos table`

### Task 2: YouTube ID pattern and the new error codes
App: server
Phase: 1
Recipe: /api · tiny
Decisions: D2, D15, D16, D22

Build-time risk carried here: **F21** — SC6 binds program import and any rewrite of an old document. Before tightening, query the local dev database for non-matching IDs: `docker exec makeready-postgres psql -U postgres -d makeready_dev -c "SELECT id, document->'content'->>'youtubeVideoId' FROM content_activities WHERE kind='youtube' AND document->'content'->>'youtubeVideoId' !~ '^([A-Za-z0-9_-]{11})?$'"` (adjust the database name from `docker exec makeready-postgres psql -U postgres -l`; read-only, never `server/.env`). Report the count; none is expected. Unreachable → say "F21 unmeasured".

**Files:**
- Modify: `server/src/services/activity-document.ts:186-193` — the `youtube` content schema's `youtubeVideoId`
- Modify: `server/src/services/content-errors.ts:8` — `ContentErrorCode`
- Test: `server/src/services/__tests__/activity-document.test.ts` — youtube cases

**Interfaces:**
- Produces: `ContentErrorCode` gains `'YOUTUBE_INCOMPLETE' | 'YOUTUBE_UNAVAILABLE' | 'YOUTUBE_LOOKUP_FAILED' | 'INVALID_URL'` (SC5)
- Produces: `YOUTUBE_VIDEO_ID` — exported regex `/^[A-Za-z0-9_-]{11}$/` from `activity-document.ts`, used by Tasks 3–6 (D22)

**Behaviour:**
- `youtubeVideoId: z.string().regex(/^([A-Za-z0-9_-]{11})?$/, 'youtubeVideoId: not a YouTube video ID')`; `""` is valid (empty YouTube) (SC6, D22)
- `startSeconds`/`endSeconds` and passthrough unchanged (D11)

**Tests:** add with this fixture:

```ts
const YT = (content: object) => ({
  schemaVersion: 1, kind: 'youtube', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'YouTube', body: '' }, content: { type: 'youtube', youtubeVideoId: '', ...content },
})
```

- `empty and 11-character IDs are valid; the fixture IDs match` (D22, F21)

```ts
it('empty and 11-character IDs are valid; the fixture IDs match', () => {
  for (const id of ['', 'GQI72THyO5I', 'G-2e9mMf7E8']) expect(parseActivityDocument(YT({ youtubeVideoId: id }), 'youtube').ok).toBe(true)
  expect(parseActivityDocument(YT({ youtubeVideoId: 'GQI72THyO5I', startSeconds: 90 }), 'youtube').ok).toBe(true)
})
```

- `a malformed ID is refused` (D22)

```ts
it('a malformed ID is refused', () => {
  for (const id of ['short', 'GQI72THyO5I0', 'GQI72THy/5I', '../../etc/xx']) {
    const r = parseActivityDocument(YT({ youtubeVideoId: id }), 'youtube')
    expect(r.ok).toBe(false)
  }
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts`, watch the malformed case fail**
- [ ] **Step 3: Tighten the schema, export `YOUTUBE_VIDEO_ID`, add the four codes**; run the F21 query
- [ ] **Step 4: Run the test again, watch it pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(youtube-activity): youtube ID pattern and error codes`

### Task 3: Data API lookup, acceptance and the cover copy in `services/youtube.ts`
App: server
Phase: 1
Recipe: /api
Decisions: D2, D5, D6, D7, D23

**Files:**
- Modify: `server/src/services/youtube.ts:41-45` — `extractStartTime`; add the Data API and cover functions below the existing ones (the oEmbed/scrape path at :103-129 stays, used only by `/api/youtube/metadata`)
- Test: `server/src/services/__tests__/youtube.test.ts` (new) — fetch and storage stubbed, no network

**Interfaces:**
- Consumes: `uploadToR2(key, buffer, contentType)` → public URL, `deleteFromR2(key)` from `services/storage.ts`
- Produces: `extractStartTime(url)` → seconds or null, now also `1m30s` / `1h2m3s` / `90s` forms
- Produces: `YouTubeApiItem` — the `videos.list` item type (`id`, `snippet{title, channelTitle, thumbnails}`, `contentDetails{duration, contentRating?{ytRating?}, regionRestriction?}`, `status{privacyStatus, embeddable}`, plus anything else, typed loosely)
- Produces: `lookupVideos(ids, opts?)` — `opts` `{ apiKey?: string; timeoutMs?: number; fetchImpl?: typeof fetch }`; one `GET https://www.googleapis.com/youtube/v3/videos?part=snippet,contentDetails,status,statistics,topicDetails&id=<comma ids>&key=<key>` for ≤50 IDs; resolves to the `items` array; throws `YouTubeApiError` on network error, timeout, or non-2xx (quota included). `apiKey` defaults to `process.env.YOUTUBE_API_KEY` read at call time
- Produces: `acceptance(item)` → `null` (accepted) or `'not_found' | 'private' | 'not_embeddable' | 'age_restricted'`
- Produces: `parseDurationSeconds(iso)` → seconds or null (export the existing `parseISO8601Duration`)
- Produces: `copyCover(videoId, item, opts?)` → the new R2 key or null; `opts` `{ fetchImpl?, now?: Date }`

**Behaviour:**
- start time: `[?&](t|start)=` followed by plain seconds, or `XhYmZs` with any part optional (`1m30s` = 90, `1h2m3s` = 3723, `90s` = 90); none → null (D7, T2)
- acceptance, exactly (D2):

```ts
export function acceptance(item: YouTubeApiItem | undefined): UnavailableReason | null {
  if (!item) return 'not_found'
  if (!['public', 'unlisted'].includes(item.status?.privacyStatus ?? '')) return 'private'
  if (item.status?.embeddable !== true) return 'not_embeddable'
  if (item.contentDetails?.contentRating?.ytRating === 'ytAgeRestricted') return 'age_restricted'
  return null
}
```

- region restrictions never refuse (stored in `data`) (D2)
- cover: the first present of `snippet.thumbnails` `maxres → standard → high → medium → default`; fetched with a 5 s timeout; refused unless the URL is exactly `https://i.ytimg.com/…`, the response is 2xx with `content-type` starting `image/` and the body is ≤ 5 MB (`5 * 1024 * 1024`; check `content-length` first and the read bytes after) (D6). The host check is security-sensitive — write it as:

```ts
const u = new URL(raw)
if (u.protocol !== 'https:' || u.hostname !== 'i.ytimg.com') return null
```

- the key is `youtube-covers/<videoId>-<now.getTime()>.jpg`, uploaded with the response's content type; any failure (refused, fetch error, R2 error) → null, logged, never thrown (D6)
- `lookupVideos([])` resolves `[]` without a request; more than 50 IDs throws (D13)

**Tests:**
- `start times in every form` (D7)

```ts
it('start times in every form', () => {
  expect(extractStartTime('https://youtu.be/GQI72THyO5I?t=90')).toBe(90)
  expect(extractStartTime('https://www.youtube.com/watch?v=GQI72THyO5I&t=1m30s')).toBe(90)
  expect(extractStartTime('https://www.youtube.com/watch?v=GQI72THyO5I&start=1h2m3s')).toBe(3723)
  expect(extractStartTime('https://youtu.be/GQI72THyO5I?t=90s')).toBe(90)
  expect(extractStartTime('https://youtu.be/GQI72THyO5I')).toBeNull()
})
```

- `acceptance per D2` (D2)

```ts
const item = (over: any = {}) => ({ id: 'GQI72THyO5I', snippet: { title: 'T', channelTitle: 'C', thumbnails: {} }, contentDetails: { duration: 'PT7M43S' }, status: { privacyStatus: 'public', embeddable: true }, ...over })
it('acceptance per D2', () => {
  expect(acceptance(item())).toBeNull()
  expect(acceptance(item({ status: { privacyStatus: 'unlisted', embeddable: true } }))).toBeNull()
  expect(acceptance(undefined)).toBe('not_found')
  expect(acceptance(item({ status: { privacyStatus: 'private', embeddable: true } }))).toBe('private')
  expect(acceptance(item({ status: { privacyStatus: 'public', embeddable: false } }))).toBe('not_embeddable')
  expect(acceptance(item({ contentDetails: { duration: 'PT1M', contentRating: { ytRating: 'ytAgeRestricted' } } }))).toBe('age_restricted')
  expect(acceptance(item({ contentDetails: { duration: 'PT1M', regionRestriction: { blocked: ['DE'] } } }))).toBeNull()
  expect(parseDurationSeconds('PT7M43S')).toBe(463)
})
```

- `lookupVideos calls videos.list once with every part and throws on failure` (D5)

```ts
it('lookupVideos calls videos.list once with every part and throws on failure', async () => {
  const fetchImpl = vi.fn().mockResolvedValue(new Response(JSON.stringify({ items: [item()] }), { status: 200 }))
  expect(await lookupVideos(['GQI72THyO5I', 'G-2e9mMf7E8'], { apiKey: 'k', fetchImpl })).toHaveLength(1)
  const url = new URL(fetchImpl.mock.calls[0][0])
  expect(url.searchParams.get('part')).toBe('snippet,contentDetails,status,statistics,topicDetails')
  expect(url.searchParams.get('id')).toBe('GQI72THyO5I,G-2e9mMf7E8')
  await expect(lookupVideos(['GQI72THyO5I'], { apiKey: 'k', fetchImpl: vi.fn().mockResolvedValue(new Response('{}', { status: 403 })) })).rejects.toThrow()
  await expect(lookupVideos(['GQI72THyO5I'], { apiKey: 'k', fetchImpl: vi.fn().mockRejectedValue(new TypeError('net')) })).rejects.toThrow()
})
```

- `copyCover takes the largest i.ytimg.com thumbnail and a versioned key` (D6)

```ts
it('copyCover takes the largest i.ytimg.com thumbnail and a versioned key', async () => {
  const fetchImpl = vi.fn().mockResolvedValue(new Response(new Uint8Array([1, 2, 3]), { status: 200, headers: { 'content-type': 'image/jpeg' } }))
  const thumbs = { high: { url: 'https://i.ytimg.com/vi/x/hq.jpg' }, maxres: { url: 'https://i.ytimg.com/vi/x/max.jpg' } }
  const key = await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: thumbs } }), { fetchImpl, now: new Date(1700000000000) })
  expect(fetchImpl.mock.calls[0][0]).toBe('https://i.ytimg.com/vi/x/max.jpg')
  expect(key).toBe('youtube-covers/GQI72THyO5I-1700000000000.jpg')
  expect(uploadToR2).toHaveBeenCalledWith(key, expect.any(Buffer), 'image/jpeg')
})
```

- `copyCover refuses other hosts, non-images and failures with null` (D6)

```ts
it('copyCover refuses other hosts, non-images and failures with null', async () => {
  const ok = () => new Response(new Uint8Array([1]), { status: 200, headers: { 'content-type': 'image/jpeg' } })
  expect(await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: { high: { url: 'https://evil.example/x.jpg' } } } }), { fetchImpl: vi.fn().mockResolvedValue(ok()) })).toBeNull()
  expect(await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: { high: { url: 'https://i.ytimg.com/x.jpg' } } } }), { fetchImpl: vi.fn().mockResolvedValue(new Response('<html>', { status: 200, headers: { 'content-type': 'text/html' } })) })).toBeNull()
  expect(await copyCover('GQI72THyO5I', item({ snippet: { thumbnails: { high: { url: 'https://i.ytimg.com/x.jpg' } } } }), { fetchImpl: vi.fn().mockRejectedValue(new Error('x')) })).toBeNull()
})
```

`vi.mock('../storage.js', …)` as `members-edit.request.test.ts:8` does, so `uploadToR2` resolves a URL and is inspectable.

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/youtube.test.ts`, watch them fail**
- [ ] **Step 3: Implement the Interfaces in `services/youtube.ts` to the Behaviour**
- [ ] **Step 4: Run the test again, watch it pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(youtube-activity): Data API lookup, acceptance and cover copy`

### Task 4: `summariesFor` with fill on load
App: server
Phase: 2
Recipe: /api
Decisions: D5, D6, D12, D13, D22, D23

Build-time risk carried here: **F14** — two lookups of one new ID race on the primary key: store with `upsert`, and on Prisma `P2002` fall back to `update`.

**Files:**
- Create: `server/src/services/youtube-video.service.ts` — the cache: storing a Data API answer, the summary shape, `summariesFor`
- Test: `server/test/youtube-video-service.test.ts` — Data API (`lookupVideos`, `copyCover`) mocked via `vi.mock('../src/services/youtube.js', …)` keeping the real `acceptance`/`parseDurationSeconds`; DB real

**Interfaces:**
- Consumes: `lookupVideos`, `acceptance`, `parseDurationSeconds`, `copyCover`, `YouTubeApiItem` (Task 3); `YOUTUBE_VIDEO_ID` (Task 2); `getPublicUrl`, `deleteFromR2` (`services/storage.ts`)
- Produces: `YouTubeSummary` type — `{ videoId: string; title: string; channelTitle: string; durationSeconds: number | null; coverUrl: string | null; embeddable: boolean; privacyStatus: string }` (§Contract)
- Produces: `storeLookup(videoId, item)` — upserts the row from one Data API answer (`item` undefined = not returned), copies the cover for an accepted item, deletes the previous cover key best-effort; resolves to the stored row
- Produces: `summaryOf(row)` → `YouTubeSummary | null` (null when `unavailableReason` is set)
- Produces: `summariesFor(db, videoIds, opts)` → `Map<videoId, YouTubeSummary | null>`; `opts` `{ fill: boolean }`
- Produces: `resetFillState()` — test-only, clears the in-process back-off and in-flight maps

**Behaviour:**
- a stored row: `title`/`channelTitle` from `snippet` (`""` when absent), `durationSeconds` from `contentDetails.duration`, `embeddable` from `status.embeddable ?? false`, `privacyStatus` from `status.privacyStatus ?? ""`, `unavailableReason = acceptance(item)`, `data` = the item verbatim (`{}` when not returned), `fetchedAt` now (D5, D13)
- `storeLookup` always refreshes the row (D5); covers are copied only for accepted items; a failed copy keeps `coverKey: null`; the previous `coverKey` (if any, and different) is deleted with errors swallowed (D6)
- `summaryOf` exposes `coverUrl = getPublicUrl(coverKey)` or null — and null too when `getPublicUrl` throws (no `R2_PUBLIC_URL`) (D6, D12)
- `summariesFor` — the algorithm (D12, D13, D22, D23):

```
ids = unique(videoIds).filter(YOUTUBE_VIDEO_ID.test)     // invalid and "" → no entry (callers read missing as null)
rows = db.youTubeVideo.findMany({ where: { videoId: { in: ids } } })   // ONE query
missing = ids − rows
if opts.fill && process.env.YOUTUBE_API_KEY && missing.length:
  due = missing.filter(id => !(backoffUntil.get(id) > Date.now()))
  for each chunk of 50 in due:
    p = inFlight shared promise per id (ids already in flight await their promise; the rest start one call)
    call: items = await lookupVideos(chunk, { timeoutMs: 3000 })   // network/timeout → backoffUntil.set(id, now + 600_000) for the chunk, store nothing
          for id in chunk: storeRow(id, items.find(i => i.id === id)) WITHOUT the cover
          then copy covers for accepted ids (awaited, after the rows are stored) and update coverKey
  rows += the stored rows
return Map(id → summaryOf(row) ?? null) for every id in ids
```

- fill writes through the global `prisma`, never `db`, so a caller's `tx` is never held open by it; callers inside a transaction pass `fill: false` (D13, F9)
- no key → cache only, no request (D23)

**Tests:** seed rows with `prisma.youTubeVideo.create`, delete them in `afterEach`, call `resetFillState()` in `beforeEach`; `process.env.YOUTUBE_API_KEY = 'test-key'` set and restored per test.

- `cached rows answer without a request; refused rows answer null` (D12)

```ts
it('cached rows answer without a request; refused rows answer null', async () => {
  await seed({ videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, embeddable: true, privacyStatus: 'public', coverKey: 'youtube-covers/GQI72THyO5I-1.jpg' })
  await seed({ videoId: 'Private0001', unavailableReason: 'private' })
  const map = await summariesFor(prisma, ['GQI72THyO5I', 'Private0001', '', 'bad'], { fill: true })
  expect(map.get('GQI72THyO5I')).toEqual({ videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, coverUrl: expect.stringContaining('youtube-covers/GQI72THyO5I-1.jpg'), embeddable: true, privacyStatus: 'public' })
  expect(map.get('Private0001')).toBeNull()
  expect(map.has('bad')).toBe(false)
  expect(lookupVideos).not.toHaveBeenCalled()
})
```

- `fill batches missing IDs in one call and stores accepted and refused rows` (D13)

```ts
it('fill batches missing IDs in one call and stores accepted and refused rows', async () => {
  vi.mocked(lookupVideos).mockResolvedValue([apiItem('Fill_Ok_001')])
  vi.mocked(copyCover).mockResolvedValue('youtube-covers/Fill_Ok_001-5.jpg')
  const map = await summariesFor(prisma, ['Fill_Ok_001', 'Fill_Gone01'], { fill: true })
  expect(lookupVideos).toHaveBeenCalledTimes(1)
  expect(map.get('Fill_Ok_001')?.coverUrl).toContain('Fill_Ok_001-5.jpg')
  expect(map.get('Fill_Gone01')).toBeNull()
  expect((await prisma.youTubeVideo.findUnique({ where: { videoId: 'Fill_Gone01' } }))?.unavailableReason).toBe('not_found')
})
```

- `a failed fill stores nothing, answers null and backs off for 10 minutes` (D13)

```ts
it('a failed fill stores nothing, answers null and backs off for 10 minutes', async () => {
  vi.mocked(lookupVideos).mockRejectedValue(new Error('timeout'))
  expect((await summariesFor(prisma, ['Fill_Fail01'], { fill: true })).get('Fill_Fail01')).toBeNull()
  expect(await prisma.youTubeVideo.findUnique({ where: { videoId: 'Fill_Fail01' } })).toBeNull()
  await summariesFor(prisma, ['Fill_Fail01'], { fill: true })
  expect(lookupVideos).toHaveBeenCalledTimes(1)
})
```

- `concurrent fills of one ID share one call` (D13, F14)

```ts
it('concurrent fills of one ID share one call', async () => {
  vi.mocked(lookupVideos).mockResolvedValue([apiItem('Fill_Same01')])
  await Promise.all([summariesFor(prisma, ['Fill_Same01'], { fill: true }), summariesFor(prisma, ['Fill_Same01'], { fill: true })])
  expect(lookupVideos).toHaveBeenCalledTimes(1)
})
```

- `fill: false and a missing key read the cache only` (D13, D23)

```ts
it('fill: false and a missing key read the cache only', async () => {
  await summariesFor(prisma, ['Fill_Off001'], { fill: false })
  delete process.env.YOUTUBE_API_KEY
  await summariesFor(prisma, ['Fill_Off001'], { fill: true })
  expect(lookupVideos).not.toHaveBeenCalled()
})
```

- `storeLookup refreshes the row and replaces the cover key` (D5, D6, F14)

```ts
it('storeLookup refreshes the row and replaces the cover key', async () => {
  await seed({ videoId: 'Refresh0001', title: 'Old', coverKey: 'youtube-covers/Refresh0001-1.jpg' })
  vi.mocked(copyCover).mockResolvedValue('youtube-covers/Refresh0001-2.jpg')
  const row = await storeLookup('Refresh0001', apiItem('Refresh0001', { title: 'New' }))
  expect(row.title).toBe('New')
  expect(row.coverKey).toBe('youtube-covers/Refresh0001-2.jpg')
  expect(deleteFromR2).toHaveBeenCalledWith('youtube-covers/Refresh0001-1.jpg')
})
```

- [ ] **Step 1: Write the listed tests** (with `seed` and `apiItem` helpers in the file)
- [ ] **Step 2: Run `cd server && npx vitest run test/youtube-video-service.test.ts`, watch them fail**
- [ ] **Step 3: Implement the Interfaces in `youtube-video.service.ts` to the Behaviour**
- [ ] **Step 4: Run the test again, watch it pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(youtube-activity): youtube summaries with fill on load`

### Task 5: `POST /api/youtube/lookup`
App: server
Phase: 2
Recipe: /api
Decisions: D2, D3, D5, D7, D16, D23

Build-time risk carried here: **F13** — every existing limiter skips under `NODE_ENV=test` and keys per IP; export this one and test its 429 on a small express app with the skip off.

**Files:**
- Modify: `server/src/services/youtube-video.service.ts` — `lookupByUrl`
- Create: `server/src/routes/youtube.ts` — thin route, zod body, the limiter
- Modify: `server/src/index.ts:471-476` — `app.use('/api/youtube', youtubeRoutes)`; it must not shadow `POST /api/youtube/metadata` (programs.ts:1112) — mount so both answer, and test that `/metadata` still reaches its handler
- Test: `server/test/youtube-lookup.test.ts` (supertest on `app`, Data API mocked) and `server/src/routes/__tests__/youtube-limiter.request.test.ts`

**Interfaces:**
- Consumes: `storeLookup`, `summaryOf`, `YouTubeSummary` (Task 4); `extractYouTubeVideoId`, `extractStartTime`, `lookupVideos`, `acceptance` (Task 3); `resolveVersionAccess(tx, userId, versionId)` (lesson-version.service.ts:49); `ContentError`, `parseContentBody`, `sendContentError`
- Produces: `lookupByUrl(userId, url, activityId)` → `{ videoId, startSeconds, youtube: YouTubeSummary }` or throws `ContentError`
- Produces: `lookupLimiter` (exported from `routes/youtube.ts`) and `createLookupLimiter({ skip })` for the test
- Produces (§Contract, verbatim):

| Contract | Auth | Request | Response | Errors |
|---|---|---|---|---|
| `POST /api/youtube/lookup` | leader session; `resolveVersionAccess` on the activity's version (D16) | `{url, activityId}` | 200 `{videoId, startSeconds\|null, youtube:{videoId,title,channelTitle,durationSeconds\|null,coverUrl\|null,embeddable,privacyStatus}}` | 400 INVALID_URL · 404 NOT_FOUND · 422 YOUTUBE_UNAVAILABLE `{reason}` · 503 YOUTUBE_LOOKUP_FAILED · 429 |

**Behaviour:**
- body `z.object({ url: z.string().min(1).max(2000), activityId: z.string().min(1) })`; failure → 400 `VALIDATION` (D16)
- order: (1) the activity exists, is `kind === 'youtube'` and `resolveVersionAccess(prisma, userId, activity.lessonVersionId)` passes — else 404 `NOT_FOUND` "Not found"; (2) `extractYouTubeVideoId(url)` — null → 400 `INVALID_URL` "That isn't a YouTube link"; (3) the lookup (D16)
- the authorization rule is the one `PUT /content-activities/:id` uses; no `creatorId` check (D16, global constraint)
- with `YOUTUBE_API_KEY` set: `lookupVideos([id])` — throws → 503 `YOUTUBE_LOOKUP_FAILED` "Couldn't check the video"; else `storeLookup(id, item)`; a refused row → 422 `YOUTUBE_UNAVAILABLE` "We couldn't find that video" with `reason`; accepted → 200 (D2, D5, D16)
- without the key: `NODE_ENV === 'production'` → 503; otherwise the cached row answers (200, or 422 with its `unavailableReason`), none cached → 503 (D23)
- `startSeconds = extractStartTime(url)` (D7); the activity is never written (D16)
- limiter: `windowMs: 60_000`, `max: 30`, `keyGenerator: (req) => req.user.id`, mounted after `requireAuth`, `skip` under `NODE_ENV=test` by default, message `{ success: false, error: 'Too many video checks, please slow down', code: 'RATE_LIMITED' }` (D16, F3)

**Pattern:**
- `server/src/routes/content-activities.ts:1-31` — thin route with `parseContentBody` / `sendContentError`
- `server/src/routes/analytics.ts:46-63` — rateLimit options

**Tests:** world from `createContentWorld`; a `youtube` activity created in `w.draftVersionId` with `prisma.contentActivity.create`; `vi.mock('../src/services/youtube.js', …)` keeping the real parsers and `acceptance`; storage mocked.

- `200 with the summary and start time; the row is stored` (D2, D7, D16)

```ts
it('200 with the summary and start time; the row is stored', async () => {
  vi.mocked(lookupVideos).mockResolvedValue([apiItem('GQI72THyO5I')])
  const res = await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I?t=90', activityId })
  expect(res.status).toBe(200)
  expect(res.body).toMatchObject({ videoId: 'GQI72THyO5I', startSeconds: 90, youtube: { videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, embeddable: true, privacyStatus: 'public' } })
  expect(await prisma.youTubeVideo.findUnique({ where: { videoId: 'GQI72THyO5I' } })).not.toBeNull()
  expect((await prisma.contentActivity.findUnique({ where: { id: activityId } }))!.document).toEqual(emptyDoc)
})
```

- `400 INVALID_URL for a link with no ID` (D16)

```ts
it('400 INVALID_URL for a link with no ID', async () => {
  const res = await lookup(w.leader, { url: 'https://vimeo.com/1', activityId })
  expect(res.status).toBe(400)
  expect(res.body.code).toBe('INVALID_URL')
})
```

- `404 for another org's leader, a missing activity and a non-youtube activity` (D16)

```ts
it('404 for another org\'s leader, a missing activity and a non-youtube activity', async () => {
  expect((await lookup(w.outsider, { url: 'https://youtu.be/GQI72THyO5I', activityId })).status).toBe(404)
  expect((await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId: randomUUID() })).status).toBe(404)
  expect((await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId: textActivityId })).status).toBe(404)
})
```

- `422 with each reason` (D2)

```ts
it.each([
  ['not_found', []],
  ['private', [apiItem('GQI72THyO5I', { privacyStatus: 'private' })]],
  ['not_embeddable', [apiItem('GQI72THyO5I', { embeddable: false })]],
  ['age_restricted', [apiItem('GQI72THyO5I', { ytRating: 'ytAgeRestricted' })]],
])('422 YOUTUBE_UNAVAILABLE %s', async (reason, items) => {
  vi.mocked(lookupVideos).mockResolvedValue(items as any)
  const res = await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId })
  expect(res.status).toBe(422)
  expect(res.body).toMatchObject({ success: false, code: 'YOUTUBE_UNAVAILABLE', reason })
})
```

- `503 when the Data API fails` (D16)

```ts
it('503 when the Data API fails', async () => {
  vi.mocked(lookupVideos).mockRejectedValue(new Error('quota'))
  const res = await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId })
  expect(res.status).toBe(503)
  expect(res.body.code).toBe('YOUTUBE_LOOKUP_FAILED')
})
```

- `keyless outside production answers from the cache, else 503` (D23)

```ts
it('keyless outside production answers from the cache, else 503', async () => {
  delete process.env.YOUTUBE_API_KEY
  await prisma.youTubeVideo.create({ data: { videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject', embeddable: true, privacyStatus: 'public', data: {}, fetchedAt: new Date() } })
  await prisma.youTubeVideo.create({ data: { videoId: 'Private0001', unavailableReason: 'private', data: {}, fetchedAt: new Date() } })
  expect((await lookup(w.leader, { url: 'https://youtu.be/GQI72THyO5I', activityId })).status).toBe(200)
  expect((await lookup(w.leader, { url: 'https://youtu.be/Private0001', activityId })).body.reason).toBe('private')
  expect((await lookup(w.leader, { url: 'https://youtu.be/Uncached001', activityId })).status).toBe(503)
  expect(lookupVideos).not.toHaveBeenCalled()
})
```

- `/api/youtube/metadata still answers` (§Apps blast radius)

```ts
it('/api/youtube/metadata still answers', async () => {
  const res = await request(app).post('/api/youtube/metadata').set('Authorization', bearer(w.leader.token)).send({})
  expect(res.status).toBe(400)
})
```

(Any status but 404 passes: the point is `/metadata` still reaches its handler.)

- `the 31st lookup in a minute from one user is 429` (D16, F13) — in `youtube-limiter.request.test.ts`, a fresh `express()` with a stub `req.user = { id }` middleware, `createLookupLimiter({ skip: () => false })` and a 200 handler

```ts
it('the 31st lookup in a minute from one user is 429', async () => {
  for (let i = 0; i < 30; i++) expect((await request(mini('u1')).post('/lookup')).status).toBe(200)
  expect((await request(mini('u1')).post('/lookup')).status).toBe(429)
  expect((await request(mini('u2')).post('/lookup')).status).toBe(200)
})
```

(`mini` returns one shared app; the user id comes from a header, so the limiter store persists.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run test/youtube-lookup.test.ts src/routes/__tests__/youtube-limiter.request.test.ts`, watch them fail**
- [ ] **Step 3: Implement `lookupByUrl`, the route, the limiter and the mount to the Behaviour**; `docker restart makeready-server`
- [ ] **Step 4: Run the tests again, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(youtube-activity): POST /api/youtube/lookup`

### Task 6: The `youtube` summary on every payload
App: server
Phase: 2
Recipe: /api
Decisions: D11, D12, D13, D23, D25

Build-time risk carried here: **F9** — `activityResult` (:205-208) and `reorderActivities` (:291-301) run inside `withDraftLock`'s transaction, and `lessonPayloads` runs inside `createLesson`'s (program-lessons.service.ts:260-279). Summaries attach **after** the transaction returns; inside it, cache only.

**Files:**
- Modify: `server/src/services/lesson-version.service.ts` — `serializeContentActivity` (:77-89), `payloadFor` (:91-98), `createActivity` (:219), `replaceActivity` (:256), `reorderActivities` (:291)
- Modify: `server/src/services/program-lessons.service.ts` — `serializeActivitySummary` (:28-36), `LessonPayload.activities`, `lessonPayloads` (:56-96) and its three callers (:122 program read, :262 createLesson, :400 programContentForAi)
- Test: `server/test/lesson-versions-youtube.test.ts`

**Interfaces:**
- Consumes: `summariesFor(db, ids, { fill })`, `YouTubeSummary` (Task 4)
- Produces: `serializeContentActivity(a, responseCount = 0, youtube?: YouTubeSummary | null)` and `serializeActivitySummary(a, responseCount = 0, youtube?: YouTubeSummary | null)` — on `kind === 'youtube'` the result carries `youtube: youtube ?? null`; other kinds never carry the key
- Produces: `lessonPayloads(db, lessons, opts: { fillYouTube: boolean })`
- Produces: `youtubeIdsOf(rows)` → the `content.youtubeVideoId` of each `youtube` row (helper in `youtube-video.service.ts`)
- Produces (§Contract): every serialized `youtube` activity on create (201), replace (200), draft GET, version GET, reorder PATCH, and each program-read lesson summary carries `youtube` — the Task 4 `YouTubeSummary` shape, or `null`

**Behaviour:**
- one `summariesFor` call per payload (D12)
- `payloadFor` (outside transactions): `fill: true` (D13)
- create / replace / reorder: the transaction body returns the rows as today; after `withDraftLock` resolves, call `summariesFor(prisma, ids, { fill: true })` and set `youtube` on each serialized `youtube` activity (D13, F9)
- `lessonPayloads`: `summariesFor(db, ids, { fill: opts.fillYouTube })`; program read (:122) passes `true`; `createLesson` (:262) and `programContentForAi` (:400) pass `false`; program export is not touched (D13)
- enrollment `lessonSchedules[]` summaries get nothing (D12, F10)
- a `youtube` activity's `estimatedSeconds` stays null; the duration is not summed into lesson time (D25) — asserted in the create test below

**Tests:** `createContentWorld`; a cached row seeded for `GQI72THyO5I`; `YOUTUBE_API_KEY` unset (cache only); the `post`/`put`/`order` helpers of `content-activities-write.test.ts`.

- `create an empty youtube: 201 with youtube null` (D11, D12)

```ts
it('create an empty youtube: 201 with youtube null', async () => {
  const res = await post(w, w.draftVersionId, { kind: 'youtube', title: 'YouTube', document: YT('') })
  expect(res.status).toBe(201)
  expect(res.body.activity.youtube).toBeNull()
  expect(res.body.activity.estimatedSeconds).toBeNull()
})
```

- `replace with a cached ID carries its summary; the draft GET does too` (D12)

```ts
it('replace with a cached ID carries its summary; the draft GET does too', async () => {
  const created = await post(w, w.draftVersionId, { kind: 'youtube', title: 'YouTube', document: YT('') })
  const res = await put(w, created.body.activity.id, { title: 'Genesis', document: YT('GQI72THyO5I', 90) })
  expect(res.body.activity.youtube).toMatchObject({ videoId: 'GQI72THyO5I', title: 'Genesis', channelTitle: 'BibleProject' })
  const draft = await request(app).get(`/api/lessons/${w.lessonId}/draft`).set('Authorization', bearer(w.leader.token))
  expect(draft.body.activities.find((a: any) => a.kind === 'youtube').youtube.title).toBe('Genesis')
})
```

- `an uncached ID answers null without a key; text activities carry no youtube key` (D12, D23)

```ts
it('an uncached ID answers null without a key; text activities carry no youtube key', async () => {
  await post(w, w.draftVersionId, { kind: 'youtube', title: 'YouTube', document: YT('G-2e9mMf7E8') })
  const draft = await request(app).get(`/api/lessons/${w.lessonId}/draft`).set('Authorization', bearer(w.leader.token))
  expect(draft.body.activities.find((a: any) => a.document.content.youtubeVideoId === 'G-2e9mMf7E8').youtube).toBeNull()
  expect(draft.body.activities.filter((a: any) => a.kind === 'text').every((a: any) => !('youtube' in a))).toBe(true)
})
```

- `reorder and the program read carry the summary` (D12)

```ts
it('reorder and the program read carry the summary', async () => {
  const a = await post(w, w.draftVersionId, { kind: 'youtube', title: 'Genesis', document: YT('GQI72THyO5I') })
  const ids = (await rows(w.draftVersionId)).map((r) => r.id).reverse()
  const res = await order(w, w.draftVersionId, ids)
  expect(res.body.activities.find((x: any) => x.id === a.body.activity.id).youtube.title).toBe('Genesis')
  const program = await request(app).get(`/api/programs/${w.programId}`).set('Authorization', bearer(w.leader.token))
  const summary = program.body.lessons.flatMap((l: any) => l.activities).find((x: any) => x.id === a.body.activity.id)
  expect(summary.youtube.title).toBe('Genesis')
})
```

- `fill runs after the draft lock, not inside it` (D13, F9) — key set, `lookupVideos` mocked to resolve after the create's transaction committed

```ts
it('fill runs after the draft lock, not inside it', async () => {
  process.env.YOUTUBE_API_KEY = 'test-key'
  let committed = false
  vi.mocked(lookupVideos).mockImplementation(async () => {
    committed = (await prisma.contentActivity.count({ where: { lessonVersionId: w.draftVersionId, kind: 'youtube' } })) > 0
    return [apiItem('Fill_Lock01')]
  })
  await post(w, w.draftVersionId, { kind: 'youtube', title: 'YouTube', document: YT('Fill_Lock01') })
  expect(committed).toBe(true)
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run test/lesson-versions-youtube.test.ts`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**; `docker restart makeready-server`
- [ ] **Step 4: Run it plus `test/content-activities-write.test.ts test/lesson-versions-read.test.ts`, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(youtube-activity): youtube summary on activity payloads`

### Task 7: Publish refuses an empty YouTube activity
App: server
Phase: 3
Recipe: /api
Decisions: D15

Build-time risk carried here: **F20** — `assertPublishable` loads only `kind in ['poll','write']` (program-publish.service.ts:68); the PATCH toggle calls the same function (programs.ts:753).

**Files:**
- Modify: `server/src/services/program-publish.service.ts:58-113` — `assertPublishable`
- Test: `server/test/program-publish-youtube.test.ts`

**Interfaces:**
- Consumes: `ContentErrorCode` `'YOUTUBE_INCOMPLETE'` (Task 2)
- Produces (§Contract): `POST /api/programs/:id/publish` and `PATCH /api/programs/:id` (`isPublished` false→true) + 422 `YOUTUBE_INCOMPLETE` `{success:false, error, code, lessons:[{lessonId,title}]}`

**Behaviour:**
- the activity filter becomes `kind: { in: ['poll', 'write', 'youtube'] }` (F20)
- a youtube is incomplete when `content.youtubeVideoId` is missing or `""` (D11, D15)
- thrown after `WRITE_INCOMPLETE` and before the response-count queries (`POLL_LOCKED`) (D15, F20)
- copy, exactly: ``Add a video to the YouTube activity in ${lessonTitles(youtubeIncomplete)}.``; details `{ lessons: toDetails(youtubeIncomplete) }` (D15)
- the lock queries keep considering only poll and write activities (D15)

**Pattern:**
- `program-publish.service.ts:81-84` — the `WRITE_INCOMPLETE` check; `test/program-publish-writes.test.ts` — world and toggle helpers

**Tests:**
- `publish with an empty youtube is 422 naming the lesson` (D15)

```ts
it('publish with an empty youtube is 422 naming the lesson', async () => {
  await addDraftActivity(s, 0, { kind: 'youtube', document: YT('') })
  const res = await publish(w)
  expect(res.status).toBe(422)
  expect(res.body).toMatchObject({ success: false, code: 'YOUTUBE_INCOMPLETE', error: `Add a video to the YouTube activity in ${lessonTitle(s, 0)}.`, lessons: [{ lessonId: s.lessonIds[0], title: lessonTitle(s, 0) }] })
})
```

- `the PATCH isPublished toggle refuses it too` (D15)

```ts
it('the PATCH isPublished toggle refuses it too', async () => {
  await addDraftActivity(s, 0, { kind: 'youtube', document: YT('') })
  const res = await togglePublished(w, true)
  expect(res.status).toBe(422)
  expect(res.body.code).toBe('YOUTUBE_INCOMPLETE')
})
```

- `an untitled write is reported before an empty youtube` (D15)

```ts
it('an untitled write is reported before an empty youtube', async () => {
  await addDraftActivity(s, 0, { kind: 'write', document: WRITE('') })
  await addDraftActivity(s, 0, { kind: 'youtube', document: YT('') })
  expect((await publish(w)).body.code).toBe('WRITE_INCOMPLETE')
})
```

- `a filled youtube publishes` (D15)

```ts
it('a filled youtube publishes', async () => {
  await addDraftActivity(s, 0, { kind: 'youtube', document: YT('GQI72THyO5I') })
  expect((await publish(w)).status).toBe(200)
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run test/program-publish-youtube.test.ts`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**; `docker restart makeready-server`
- [ ] **Step 4: Run it plus `test/program-publish-writes.test.ts test/program-publish-polls.test.ts`, watch them pass**
- [ ] **Step 5: Commit** — `feat(youtube-activity): publish refuses an empty YouTube activity`

### Task 8: YouTube fixtures, and the contract freeze
App: server
Phase: 3
Recipe: REFERENCE §Contract and the contract freeze (fixtures guide: `server/fixtures/README.md`)
Decisions: D21, D23

**Files:**
- Create: `server/fixtures/screens/youtube-activity.ts`, `server/fixtures/screens/youtube-editor.ts` — scenarios per D21
- Create: `server/fixtures/assets/youtube-genesis.jpg` — a small bundled JPEG (any ≤100 KB image; copy one the fixtures already bundle if there is one)
- Modify: the fixture screen registry (wherever `write-activity.ts` is registered), `server/fixtures/activity-documents.ts:103` (`youtubeDocument` takes an optional `startSeconds`), `server/fixtures/wipe.ts` (delete fixture `YouTubeVideo` rows)
- Modify: `docs/features/youtube-activity/MANIFEST.md` — `contract: frozen <date>` (by `advance.mjs`)
- Test: `server/fixtures/__tests__/youtube-screens.db.test.ts`

**Interfaces:**
- Consumes: `prisma.youTubeVideo` (Task 1); the R2 upload path in `fixtures/images.ts`
- Produces: fixture screens `youtube-activity` and `youtube-editor`; fixture IDs `GQI72THyO5I` (cached, accepted, cover in R2), `FixPrivate1` (cached, `unavailableReason: 'private'`), legacy uncached `G-2e9mMf7E8`

**Behaviour:**
- `youtube-activity` `full`: one lesson with four YouTube activities in order — filled `GQI72THyO5I` (title "Genesis", channel "BibleProject", 463 s), empty (`youtubeVideoId: ""`, title "YouTube"), legacy ID-only `G-2e9mMf7E8` (no cached row), filled `GQI72THyO5I` with `startSeconds: 90` (D21)
- cached rows: `GQI72THyO5I` — `title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, embeddable: true, privacyStatus: 'public', coverKey` = the uploaded fixture cover; `FixPrivate1` — `unavailableReason: 'private'` (D21, D23)
- `youtube-editor` `full`: the same lesson shape with one empty YouTube to open, so the walk's paste resolves keyless through the cached rows (D21, D23)
- layers read base entities and never create orgs, users or groups; dates from `ctx.now`; no network (fixtures guide, D21)
- `wipe` deletes the fixture `YouTubeVideo` rows by ID (D21)

**Pattern:**
- `server/fixtures/screens/write-activity.ts` — scenario layout; `server/fixtures/__tests__/write-screens.db.test.ts` — the test shape

**Tests:**
- `youtube-activity full seeds the four YouTube activities and the cached rows` (D21)

```ts
it('youtube-activity full seeds the four YouTube activities and the cached rows', async () => {
  await runScenario('youtube-activity', 'full')
  const acts = await prisma.contentActivity.findMany({ where: { kind: 'youtube', lessonVersion: { lesson: { title: FIXTURE_LESSON_TITLE } } }, orderBy: { position: 'asc' } })
  expect(acts.map((a: any) => [a.document.content.youtubeVideoId, a.document.content.startSeconds ?? null])).toEqual([['GQI72THyO5I', null], ['', null], ['G-2e9mMf7E8', null], ['GQI72THyO5I', 90]])
  const row = await prisma.youTubeVideo.findUnique({ where: { videoId: 'GQI72THyO5I' } })
  expect(row).toMatchObject({ title: 'Genesis', channelTitle: 'BibleProject', durationSeconds: 463, unavailableReason: null })
  expect(row!.coverKey).toMatch(/^youtube-covers\/GQI72THyO5I-\d+\.jpg$/)
  expect((await prisma.youTubeVideo.findUnique({ where: { videoId: 'FixPrivate1' } }))!.unavailableReason).toBe('private')
  expect(await prisma.youTubeVideo.findUnique({ where: { videoId: 'G-2e9mMf7E8' } })).toBeNull()
})
```

- `wipe removes the fixture YouTube rows` (D21)

```ts
it('wipe removes the fixture YouTube rows', async () => {
  await runScenario('youtube-editor', 'full')
  await wipeFixtures()
  expect(await prisma.youTubeVideo.count({ where: { videoId: { in: ['GQI72THyO5I', 'FixPrivate1'] } } })).toBe(0)
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/youtube-screens.db.test.ts`, watch them fail**
- [ ] **Step 3: Write the two screens, the asset, the registry entry and the wipe to the Behaviour**
- [ ] **Step 4: Run the test again, watch it pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(youtube-activity): youtube fixture screens`
- [ ] **Step 6: Freeze the contract** — `node <builder>/scripts/advance.mjs docs/features/youtube-activity --set "contract=frozen <YYYY-MM-DD>" --commit "chore(youtube-activity): contract frozen"`; no iphone task starts before this line is on the manifest

### Task 9: Ask d2m for the lesson-editor slot, the start-time line and the notice copy
App: iphone
Phase: 4
Recipe: REFERENCE §Prototype mode (the design is d2m's; this task only requests and records) · tiny
Decisions: D4, D7, D17

Build-time risk carried here: **F5** — C-169 has no start-time line yet; this request adds it. Tasks 12 and 13 depend on these names landing. The `d2m-channel` MCP tools are not on the implementer agents: the build orchestrator makes these calls itself. The repoint of `ActivitiesEditorScreen.swift:156,674` (SPEC R1) is d2m's, through this request.

**Files:**
- Modify (by d2m, never by hand): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift` (:156, :462, :616, :674, :881-885), `iphone/MakeReadyUI/Screens/Activities/YoutubeEditorScreen.swift` (State, :200, :261-262), the C-169 `VideoPreviewCard` view
- Create: `.builder/youtube-activity/d2m-api.md` (workspace, git-ignored) — the names d2m shipped, for Tasks 12 and 13
- Test: `iphone/MakeReadyCaptureTests/YoutubeScreensContractTests.swift` — the new slot and fields exist

**Interfaces:**
- Produces (requested names; `d2m-api.md` records any deviation, and Tasks 12–13 use what it records):
  - `ActivitiesEditorScreen` `youtubePage: () -> some View` slot (default `EmptyView()`), drawn when `canvasContent == "youtube"`, modelled on `writePage`; `youtube` added to `showsActivity`'s exclusion list (D17 a)
  - `YoutubeEditorScreen.State.startsAt: String?` and C-169 `VideoPreviewCard` `startsAt: String?` — "Starts at m:ss" under the channel line when non-nil (D7, D17 b)
  - `YoutubeEditorScreen.State.noticeTitle: String` / `noticeMessage: String`, defaulting to today's copy at :261-262 (D4, D17 c)

**Behaviour:**
- `check_project_change` on `activities-editor` and `youtube-editor` (and C-169) first; on lane `handover`, ONE `request_project_change` naming D17 (a), (b), (c), `references: ["docs/features/youtube-activity/SPEC.md"]`, `branch` = this branch (D17)
- on lane `fast`: edit only the files it lists, follow its rules, commit, `report_project_change` with the sha (D17)
- `wait_project_change` until done; a handback is settled from the SPEC (questions → `answer_project_change` quoting the ruling; held items → `approve_project_change`; a failed step → `retry_project_change`); park only when `next` starts `cannot be done:` (D17)
- the editor's header, Done check and focus handling stay inside `YoutubeEditorScreen` — the request asks for no pinned header and no `onFocusChange` (D17)

**Tests:**
- `testEditorHostsAYoutubePage` and `testEditorStateCarriesStartsAtAndNotice` — written with the shipped names

```swift
func testEditorHostsAYoutubePage() {
    var state = ActivitiesEditorScreen.State.preview   // the file's existing seed
    state.canvasContent = "youtube"
    let view = ActivitiesEditorScreen(state: state, youtubePage: { Text("yt") })
    XCTAssertNotNil(view.body)
}

func testEditorStateCarriesStartsAtAndNotice() {
    let state = YoutubeEditorScreen.State(status: .found, link: "https://youtu.be/GQI72THyO5I?t=90", title: "Genesis",
                                          channel: "BibleProject", duration: "7:43", coverURL: "", startsAt: "Starts at 1:30")
    XCTAssertEqual(state.startsAt, "Starts at 1:30")
    XCTAssertEqual(state.noticeTitle, "We couldn't find that video")
}
```

- [ ] **Step 1: `check_project_change` per subject**
- [ ] **Step 2: File the request** as the Behaviour says
- [ ] **Step 3: Wait and settle handbacks** until done
- [ ] **Step 4: Record the shipped names** in `d2m-api.md` from d2m's landed diff
- [ ] **Step 5: Add the test (registered in `project.pbxproj`), run the iphone-xctest suite for `YoutubeScreensContractTests`, watch it pass; commit** — `test(youtube-activity): youtube slot and editor state contract`

### Task 10: `YouTubeSummary`, the memberwise copies, the document builder and formatting
App: iphone
Phase: 4
Recipe: test-driven-development
Decisions: D7, D11, D12, D24

Build-time risks carried here: **F15** — memberwise copies that would drop `youtube`: `AppState.refreshLessonSummary` (AppState.swift:747), `ActivityActions.moved(to:)` (ActivityActions.swift:226), `ActivitiesEditorMapper.slideSummaries` (:259). **F17** — no `ActivityDocument.youtube(...)` builder exists; D7 keeps `endSeconds`. **F18** — new Swift files are registered in `project.pbxproj` by hand.

**Files:**
- Modify: `iphone/MakeReady/State/Models/ContentActivityModels.swift:12-35` — `YouTubeSummary`; `youtube` on `ContentActivity` and `ActivitySummary`
- Modify: `iphone/MakeReady/State/AppState.swift:723-756`, `iphone/MakeReady/State/Actions/ActivityActions.swift:224-229`, `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:257-268` — copy `youtube`
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift:474-511` — the `youtube` builder
- Create: `iphone/MakeReady/UI2/Containers/Programs/YouTubeFormat.swift` — duration and start-time strings
- Test: `iphone/MakeReadyCaptureTests/ContentActivityDecodingTests.swift` (add), `iphone/MakeReadyCaptureTests/YouTubeFormatTests.swift` (new)

**Interfaces:**
- Produces: `YouTubeSummary: Codable, Hashable` — `videoId: String`, `title: String`, `channelTitle: String`, `durationSeconds: Int?`, `coverUrl: String?`, `embeddable: Bool`, `privacyStatus: String` (§Contract, D12)
- Produces: `var youtube: YouTubeSummary? = nil` on `ContentActivity` and `ActivitySummary` (synthesized Codable; absent and `null` both decode to nil)
- Produces: `ActivityDocument.youtube(videoId: String, startSeconds: Int?, previous: ActivityDocument?, background: String, videoTitle: String) -> ActivityDocument` — the D11 envelope; keeps `previous`'s `content.endSeconds` when present (F17)
- Produces: `YouTubeFormat.duration(_ seconds: Int?) -> String` ("7:43", "1:02:03", nil → ""), `YouTubeFormat.startsAt(_ seconds: Double?) -> String?` ("Starts at 1:30"; nil or ≤0 → nil), `YouTubeFormat.link(videoId: String, startSeconds: Double?) -> String` (`https://youtu.be/<id>`, `?t=<Int>` when > 0) (D7, D24)

**Behaviour:**
- the document, exactly (D11): `schemaVersion 1`, `kind "youtube"`, `background {color}`, `chrome {topAction:"none"}`, `fallback {title:"YouTube", body: videoTitle}`, `content {type:"youtube", youtubeVideoId, startSeconds (omitted when nil), endSeconds (only when previous had one)}`
- an empty YouTube is `youtube(videoId: "", startSeconds: nil, previous: nil, background: …, videoTitle: "")` (D11)
- the three memberwise copies pass `youtube` through (F15)

**Tests:**
- `testSummaryDecodesAndNullIsNil` (D12)

```swift
func testSummaryDecodesAndNullIsNil() throws {
    let filled = try decodeActivity(kind: "youtube", extra: #","youtube":{"videoId":"GQI72THyO5I","title":"Genesis","channelTitle":"BibleProject","durationSeconds":463,"coverUrl":"https://cdn/x.jpg","embeddable":true,"privacyStatus":"public"}"#)
    XCTAssertEqual(filled.youtube?.title, "Genesis")
    XCTAssertEqual(filled.youtube?.durationSeconds, 463)
    XCTAssertNil(try decodeActivity(kind: "youtube", extra: #","youtube":null"#).youtube)
    XCTAssertNil(try decodeActivity(kind: "youtube", extra: "").youtube)
    let noCover = try decodeActivity(kind: "youtube", extra: #","youtube":{"videoId":"a","title":"","channelTitle":"","durationSeconds":null,"coverUrl":null,"embeddable":true,"privacyStatus":"public"}"#)
    XCTAssertNil(noCover.youtube?.coverUrl)
}
```

- `testFormatting` (D7, D24)

```swift
func testFormatting() {
    XCTAssertEqual(YouTubeFormat.duration(463), "7:43")
    XCTAssertEqual(YouTubeFormat.duration(3723), "1:02:03")
    XCTAssertEqual(YouTubeFormat.duration(nil), "")
    XCTAssertEqual(YouTubeFormat.startsAt(90), "Starts at 1:30")
    XCTAssertEqual(YouTubeFormat.startsAt(3723), "Starts at 1:02:03")
    XCTAssertNil(YouTubeFormat.startsAt(nil))
    XCTAssertEqual(YouTubeFormat.link(videoId: "GQI72THyO5I", startSeconds: 90), "https://youtu.be/GQI72THyO5I?t=90")
    XCTAssertEqual(YouTubeFormat.link(videoId: "GQI72THyO5I", startSeconds: nil), "https://youtu.be/GQI72THyO5I")
}
```

- `testYoutubeDocumentKeepsEndSeconds` (D11, F17)

```swift
func testYoutubeDocumentKeepsEndSeconds() {
    let previous = ActivityDocument.youtube(videoId: "GQI72THyO5I", startSeconds: nil, previous: nil, background: "#000000", videoTitle: "")
        .updating { if case .object(var o) = $0, case .object(var c)? = o["content"] { c["endSeconds"] = .number(120); o["content"] = .object(c); $0 = .object(o) } }
    let doc = ActivityDocument.youtube(videoId: "GQI72THyO5I", startSeconds: 90, previous: previous, background: "#000000", videoTitle: "Genesis")
    guard case .youtube(let clip) = doc.renderable else { return XCTFail("not youtube") }
    XCTAssertEqual(clip.startSeconds, 90)
    XCTAssertEqual(clip.endSeconds, 120)
    XCTAssertEqual(doc.raw["fallback"]?["body"], .string("Genesis"))
}
```

- `testRefreshLessonSummaryKeepsYoutube` (F15) — the same for `moved(to:)` and `slideSummaries` in their test files

```swift
func testRefreshLessonSummaryKeepsYoutube() {
    let app = AppState()
    seedLessonWithYoutube(app, summary: .genesis)   // a lesson summary + a ContentActivity carrying youtube
    app.refreshLessonSummary(lessonId: "l1")
    XCTAssertEqual(app.lessonSummary("l1")?.activities.first?.youtube?.title, "Genesis")
}
```

- [ ] **Step 1: Write the listed tests** (new files registered in `project.pbxproj`)
- [ ] **Step 2: Run the iphone-xctest suite for `ContentActivityDecodingTests`, `YouTubeFormatTests`, `ActivityActionsTests`, watch them fail**
- [ ] **Step 3: Implement the Interfaces and the three copies**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(youtube-activity): YouTubeSummary, document builder and formatting`

### Task 11: `YouTubeActions.lookup`
App: iphone
Phase: 4
Recipe: /ios-error-surface
Decisions: D2, D4, D8, D16

**Files:**
- Create: `iphone/MakeReady/State/Actions/YouTubeActions.swift` — the lookup call and its outcome
- Test: `iphone/MakeReadyCaptureTests/YouTubeActionsTests.swift` — over a scripted `APIClientProtocol`

**Interfaces:**
- Consumes: `APIClientProtocol.requestWithStatus(endpoint:method:body:)` → `Data`, throwing `APIHTTPError(status:message:details:)` for non-2xx and `APIError.networkError` / `.unauthorized`; `YouTubeSummary` (Task 10)
- Produces: `YouTubeLookupOutcome: Equatable` — `.found(videoId: String, startSeconds: Double?, summary: YouTubeSummary)`, `.invalidLink`, `.unavailable(reason: String)`, `.failed`
- Produces: `YouTubeActions(api: APIClientProtocol = APIClient.shared)` with `@MainActor func lookup(url: String, activityId: String) async throws -> YouTubeLookupOutcome` — throws only `CancellationError`

**Behaviour:**
- `POST /api/youtube/lookup` with `{url, activityId}` (D16)
- 200 → `.found`; 400 (any code) → `.invalidLink`; 422 → `.unavailable(reason: details["reason"] ?? "not_found")`; 404, 429, 5xx, network and decode failures → `.failed` (D2, D4)
- a cancelled task (`Task.isCancelled` after the await, or a `URLError.cancelled`) rethrows `CancellationError` (D4)
- failures are recorded console-only: `AppState.shared.recordError(error, context: "YouTubeActions.lookup")` with `surface: false` (D4)
- nothing is written to `AppState` (the outcome is editor-local, D8)

**Pattern:**
- `iphone/MakeReady/State/Actions/SearchActions.swift:12-30` — injected API; `MemberActions.updateMember` — `requestWithStatus` + `APIHTTPError`

**Tests:**
- `testFoundDecodesTheSummary` (D16)

```swift
func testFoundDecodesTheSummary() async throws {
    let api = ScriptedAPI(data: #"{"videoId":"GQI72THyO5I","startSeconds":90,"youtube":{"videoId":"GQI72THyO5I","title":"Genesis","channelTitle":"BibleProject","durationSeconds":463,"coverUrl":null,"embeddable":true,"privacyStatus":"public"}}"#)
    let outcome = try await YouTubeActions(api: api).lookup(url: "https://youtu.be/GQI72THyO5I?t=90", activityId: "a1")
    guard case .found(let id, let start, let summary) = outcome else { return XCTFail("\(outcome)") }
    XCTAssertEqual(id, "GQI72THyO5I"); XCTAssertEqual(start, 90); XCTAssertEqual(summary.title, "Genesis")
    XCTAssertEqual(api.lastEndpoint, "/api/youtube/lookup")
    XCTAssertEqual(api.lastBody?["activityId"] as? String, "a1")
}
```

- `testStatusesMapToOutcomes` (D2, D4)

```swift
func testStatusesMapToOutcomes() async throws {
    func outcome(_ error: Error) async throws -> YouTubeLookupOutcome { try await YouTubeActions(api: ScriptedAPI(error: error)).lookup(url: "x", activityId: "a") }
    XCTAssertEqual(try await outcome(APIHTTPError(status: 400, message: nil, details: ["code": "INVALID_URL"])), .invalidLink)
    XCTAssertEqual(try await outcome(APIHTTPError(status: 422, message: nil, details: ["reason": "private"])), .unavailable(reason: "private"))
    XCTAssertEqual(try await outcome(APIHTTPError(status: 503, message: nil, details: [:])), .failed)
    XCTAssertEqual(try await outcome(APIHTTPError(status: 429, message: nil, details: [:])), .failed)
    XCTAssertEqual(try await outcome(APIError.networkError(URLError(.notConnectedToInternet))), .failed)
}
```

- `testCancellationThrows` (D4)

```swift
func testCancellationThrows() async {
    let task = Task { try await YouTubeActions(api: ScriptedAPI(error: URLError(.cancelled))).lookup(url: "x", activityId: "a") }
    task.cancel()
    do { _ = try await task.value; XCTFail("expected cancellation") } catch { XCTAssertTrue(error is CancellationError) }
}
```

- [ ] **Step 1: Write the listed tests** (files registered in `project.pbxproj`)
- [ ] **Step 2: Run the iphone-xctest suite for `YouTubeActionsTests`, watch them fail**
- [ ] **Step 3: Implement `YouTubeActions` to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(youtube-activity): YouTubeActions lookup`

### Task 12: `YoutubeEditorContainer` and its destination
App: iphone
Phase: 4
Recipe: /push-page
Decisions: D3, D4, D7, D8, D11, D17, D18, D24

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/YoutubeEditorContainer.swift` — the `.youtubeEditor` page: Model (state, debounce, lookup, save), mapping, hosting `YoutubeEditorScreen` whole
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:104-129` — `case youtubeEditor(activityId: String)`, in `isFullScreen`
- Modify: `iphone/MakeReady/UI2/Shell/UI2Shell.swift:353-354` — route `.youtubeEditor` to the container
- Test: `iphone/MakeReadyCaptureTests/YoutubeEditorContainerTests.swift`

**Interfaces:**
- Consumes: `YouTubeActions.lookup(url:activityId:)`, `YouTubeLookupOutcome` (Task 11); `ActivityDocument.youtube(videoId:startSeconds:previous:background:videoTitle:)`, `YouTubeFormat` (Task 10); `ActivityActionsProtocol.save(activityId:title:document:)`; `YoutubeEditorScreen.State` incl. `startsAt`, `noticeTitle`, `noticeMessage` (Task 9 — use the names in `.builder/youtube-activity/d2m-api.md`)
- Produces: `UI2Destination.youtubeEditor(activityId:)`; `YoutubeEditorContainer(activityId:)`; `YoutubeEditorContainer.Model(activityId:app:actions:lookup:report:debounce:)` with `state: YoutubeEditorScreen.State`, `screenGeneration: Int`, `linkChanged(_:)`, `remove()`, `save() async`, `pop`
- Produces: `YoutubeEditorContainer.lookupFailedTitle = "Couldn't check the video"`, `lookupFailedMessage = "Check your connection and try again."`

**Behaviour:**
- the editor's status machine, exactly (D3, D4):

```
linkChanged(text):
  cancel the pending debounce/lookup task
  trimmed empty            → status .empty, preview cleared
  extract id fails         → status .unusable, notice = the built default copy, no request
  else                     → status .checking; after `debounce` (400 ms) → lookup(url: text)
lookup outcome (ignored when Task.isCancelled after the await):
  .found(id, start, s)     → status .found, title s.title, channel s.channelTitle, duration YouTubeFormat.duration(s.durationSeconds),
                             coverURL s.coverUrl ?? hqdefault(id), startsAt YouTubeFormat.startsAt(start); pending = (id, start, s.title)
  .invalidLink/.unavailable → status .unusable, notice = built default copy ("We couldn't find that video" + its message)
  .failed                  → status .unusable, notice = lookupFailedTitle / lookupFailedMessage
```

- link parsing on the device uses a local `YouTubeLink.videoId(from:)` matching the server's five patterns (watch, youtu.be, embed, v, shorts) and `t=`/`start=` in seconds or `1m30s` form — the server's answer is authoritative for the saved values (D3, D7)
- Done is enabled exactly in `.found` (the built screen decides it); `save()` writes `ActivityDocument.youtube(videoId:startSeconds:previous:background:videoTitle:)` with title = the video title trimmed and cut to 200 characters, then pops; a failure surfaces "Couldn't save video" (`surface: true`) and stays (D11, D18)
- `remove()` clears link and preview to `.empty`, bumps `screenGeneration`; nothing is saved (D8, D24)
- opening on a saved video: link = `YouTubeFormat.link(videoId:startSeconds:)`; with `activity.youtube` set → `.found` from it; with it nil → `.checking` and a lookup at once (no debounce); an empty ID → `.empty` (D24)
- the screen is hosted whole with `.id(model.screenGeneration)`; no pinned header, no `onFocusChange` (D17, D24)
- Back pops `.youtubeEditor` only (`navigator.popIfTop(route)`) without saving (D8)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Programs/WriteEditorContainer.swift:1-157` — Model, injected actions/report, save → pop, banner, `.id(screenGeneration)`
- `iphone/MakeReady/UI2/Containers/Groups/GroupsHomeContainer.swift:21,40-45` — the debounce task

**Tests:** a Model with an injected `lookup` closure (records calls, returns a scripted outcome), a scripted `ActivityActionsProtocol`, `debounce: .zero`, an `AppState()` seeded with one youtube activity.

- `testEmptyThenUnparseableThenChecking` (D3)

```swift
func testEmptyThenUnparseableThenChecking() async {
    let m = model(saved: "")
    XCTAssertEqual(m.state.status, .empty)
    m.linkChanged("hello"); XCTAssertEqual(m.state.status, .unusable); XCTAssertTrue(lookups.isEmpty)
    m.linkChanged("https://youtu.be/GQI72THyO5I"); XCTAssertEqual(m.state.status, .checking)
    await m.settle(); XCTAssertEqual(lookups, ["https://youtu.be/GQI72THyO5I"])
}
```

- `testFoundFillsThePreview` (D3, D7)

```swift
func testFoundFillsThePreview() async {
    script = .found(videoId: "GQI72THyO5I", startSeconds: 90, summary: .genesis)   // 463 s, cover nil
    let m = model(saved: ""); m.linkChanged("https://youtu.be/GQI72THyO5I?t=90"); await m.settle()
    XCTAssertEqual(m.state.status, .found)
    XCTAssertEqual(m.state.title, "Genesis"); XCTAssertEqual(m.state.channel, "BibleProject"); XCTAssertEqual(m.state.duration, "7:43")
    XCTAssertEqual(m.state.startsAt, "Starts at 1:30")
    XCTAssertEqual(m.state.coverURL, "https://img.youtube.com/vi/GQI72THyO5I/hqdefault.jpg")
}
```

- `testUnavailableAndFailureCopy` (D4)

```swift
func testUnavailableAndFailureCopy() async {
    script = .unavailable(reason: "private")
    let m = model(saved: ""); m.linkChanged("https://youtu.be/FixPrivate1"); await m.settle()
    XCTAssertEqual(m.state.status, .unusable); XCTAssertEqual(m.state.noticeTitle, "We couldn't find that video")
    script = .failed; m.linkChanged("https://youtu.be/GQI72THyO5I"); await m.settle()
    XCTAssertEqual(m.state.noticeTitle, "Couldn't check the video")
    XCTAssertEqual(m.state.noticeMessage, "Check your connection and try again.")
}
```

- `testSupersededLookupShowsNothing` (D4) — the first lookup's closure suspends until the second link is typed; its late `.found` is ignored

```swift
func testSupersededLookupShowsNothing() async {
    let m = model(saved: "", lookup: slowFirstThen(.unavailable(reason: "private"), first: .found(videoId: "GQI72THyO5I", startSeconds: nil, summary: .genesis)))
    m.linkChanged("https://youtu.be/GQI72THyO5I"); m.linkChanged("https://youtu.be/FixPrivate1"); await m.settleAll()
    XCTAssertEqual(m.state.status, .unusable)
}
```

- `testSaveWritesTheDocumentAndTitleThenPops` (D11, D18)

```swift
func testSaveWritesTheDocumentAndTitleThenPops() async {
    script = .found(videoId: "GQI72THyO5I", startSeconds: 90, summary: .genesis)
    let m = model(saved: ""); var popped = false; m.pop = { popped = true }
    m.linkChanged("https://youtu.be/GQI72THyO5I?t=90"); await m.settle(); await m.save()
    XCTAssertEqual(actions.saved?.title, "Genesis")
    guard case .youtube(let clip)? = actions.saved?.document.renderable else { return XCTFail() }
    XCTAssertEqual(clip.youtubeVideoId, "GQI72THyO5I"); XCTAssertEqual(clip.startSeconds, 90); XCTAssertTrue(popped)
}
```

- `testSaveFailureReportsAndStays` (D18)

```swift
func testSaveFailureReportsAndStays() async {
    actions.saveError = URLError(.notConnectedToInternet)
    script = .found(videoId: "GQI72THyO5I", startSeconds: nil, summary: .genesis)
    let m = model(saved: ""); var popped = false; m.pop = { popped = true }
    m.linkChanged("https://youtu.be/GQI72THyO5I"); await m.settle(); await m.save()
    XCTAssertEqual(reported.count, 1); XCTAssertFalse(popped)
}
```

- `testRemoveReturnsToEmptyWithoutSaving` (D8, D24)

```swift
func testRemoveReturnsToEmptyWithoutSaving() {
    let m = model(saved: "GQI72THyO5I", summary: .genesis)
    let generation = m.screenGeneration
    m.remove()
    XCTAssertEqual(m.state.status, .empty); XCTAssertEqual(m.state.link, ""); XCTAssertGreaterThan(m.screenGeneration, generation)
    XCTAssertNil(actions.saved)
}
```

- `testReopenSeedsFromSummaryOrLooksUp` (D24)

```swift
func testReopenSeedsFromSummaryOrLooksUp() async {
    let filled = model(saved: "GQI72THyO5I", start: 90, summary: .genesis)
    XCTAssertEqual(filled.state.status, .found); XCTAssertEqual(filled.state.link, "https://youtu.be/GQI72THyO5I?t=90"); XCTAssertTrue(lookups.isEmpty)
    let legacy = model(saved: "G-2e9mMf7E8", summary: nil)
    XCTAssertEqual(legacy.state.status, .checking); await legacy.settle()
    XCTAssertEqual(lookups, ["https://youtu.be/G-2e9mMf7E8"])
}
```

- `testYoutubeEditorIsFullScreen` (D17)

```swift
func testYoutubeEditorIsFullScreen() { XCTAssertTrue(UI2Destination.youtubeEditor(activityId: "a").isFullScreen) }
```

(`settle()` awaits the Model's current lookup task; expose it `internal` for tests, as `WriteEditorContainer`'s tests reach the Model.)

- [ ] **Step 1: Write the listed tests** (registered in `project.pbxproj`)
- [ ] **Step 2: Run the iphone-xctest suite for `YoutubeEditorContainerTests`, watch them fail**
- [ ] **Step 3: Implement the container, the destination and the shell route to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`; `/transition-review` over the diff
- [ ] **Step 5: Commit** — `feat(youtube-activity): youtube-editor container`

### Task 13: The YouTube page in the lesson editor
App: iphone
Phase: 5
Recipe: /push-page
Decisions: D10, D17, D19

Build-time risks carried here: **F6** — the built `YoutubeActivityScreen` shows its zero state whenever `state.title` is empty (YoutubeActivityScreen.swift:23-25); with a non-empty ID and `youtube` null, pass the activity's `title` column (else "YouTube video"), channel "", duration "" and the hqdefault URL as the cover. **F16** — the lesson editor routes youtube nowhere: `CanvasContent` (ActivitiesEditorContainer.swift:1090-1105), `openingContent` (:501-505), `open(_:)` (:1148-1154) and the `screenState` switch (:329-337) have no youtube case; add one to each, plus `ActivitiesEditorMapper.isYouTube`. **F18** — `ActivityEntryTests.swift:20,42,62` and `ActivitiesEditorMapperTests.swift:152` assert today's behaviour and change here.

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/YoutubeActivityMapper.swift` — activity → `YoutubeActivityScreen.State`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityEntry.swift:15-18` — `isOpenable("youtube")`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — :128-131 image seed (prefetch the cover), :214-230 slot wiring beside `writePage`, :329-337, :501-505, :1090-1105, :1148-1172
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:165-187` — `isYouTube`
- Test: `iphone/MakeReadyCaptureTests/YoutubeActivityMapperTests.swift` (new), `ActivityEntryTests.swift`, `ActivitiesEditorMapperTests.swift`, `ActivitiesEditorContainerTests.swift:403-429`

**Interfaces:**
- Consumes: `ActivitiesEditorScreen` `youtubePage` slot (Task 9, names in `d2m-api.md`); `UI2Destination.youtubeEditor(activityId:)` (Task 12); `YouTubeFormat.duration` (Task 10); `UI2ImageLoader.seed` (UI2ImageLoader.swift:21-39)
- Produces: `YoutubeActivityMapper.state(videoId: String, summary: YouTubeSummary?, activityTitle: String) -> YoutubeActivityScreen.State`; `YoutubeActivityMapper.coverURL(videoId: String, summary: YouTubeSummary?) -> String`; `ActivitiesEditorMapper.isYouTube(_:)`

**Behaviour:**
- mapping (D10, F6): empty ID → all fields "" (C-162 zero state); summary set → `title`, `channel = channelTitle`, `duration = YouTubeFormat.duration(durationSeconds)`, `coverURL = coverUrl ?? hqdefault`; ID set and summary nil → `title = activityTitle` (or "YouTube video" when it is "" or "YouTube"), channel "", duration "", cover hqdefault
- hqdefault is `https://img.youtube.com/vi/<id>/hqdefault.jpg` (D19)
- tapping a youtube slide opens the editor's YouTube page (`canvasContent = "youtube"`, the slot filled with `YoutubeActivityScreen`); its `onEdit` pushes `.youtubeEditor(activityId:)` (D10, D17)
- the page draws its own ground and ignores the document's background (D10)
- the cover URL is prefetched into `Ui2ImageCache` with `UI2ImageLoader.seed` when the page shows; failures are silent (`// Silent: the cover draws its unresolved frame`) (D10)

**Tests:**
- `testMappingZeroFilledAndLegacy` (D10, F6)

```swift
func testMappingZeroFilledAndLegacy() {
    XCTAssertEqual(YoutubeActivityMapper.state(videoId: "", summary: nil, activityTitle: "YouTube").title, "")
    let filled = YoutubeActivityMapper.state(videoId: "GQI72THyO5I", summary: .genesis(cover: "https://cdn/c.jpg"), activityTitle: "Genesis")
    XCTAssertEqual([filled.title, filled.channel, filled.duration, filled.coverURL], ["Genesis", "BibleProject", "7:43", "https://cdn/c.jpg"])
    let legacy = YoutubeActivityMapper.state(videoId: "G-2e9mMf7E8", summary: nil, activityTitle: "YouTube")
    XCTAssertEqual(legacy.title, "YouTube video")
    XCTAssertEqual(legacy.coverURL, "https://img.youtube.com/vi/G-2e9mMf7E8/hqdefault.jpg")
}
```

- `testYoutubeIsOpenable` (D10, F18)

```swift
func testYoutubeIsOpenable() { XCTAssertTrue(ActivityEntry.isOpenable("youtube")) }
```

- `testTappingAYoutubeSlideOpensItsPageAndEditPushesTheEditor` (D10, D17, F16) — in `ActivitiesEditorContainerTests`, following the write-page test at :403-429

```swift
func testTappingAYoutubeSlideOpensItsPageAndEditPushesTheEditor() {
    let (model, navigator) = editorModel(activities: [youtubeActivity(id: "y1", videoId: "GQI72THyO5I")])
    model.open("y1")
    XCTAssertEqual(model.screenState.canvasContent, "youtube")
    model.editYouTube()
    XCTAssertEqual(navigator.pushed.last, .youtubeEditor(activityId: "y1"))
}
```

- [ ] **Step 1: Write the listed tests; update the F18 assertions in `ActivityEntryTests` and `ActivitiesEditorMapperTests`**
- [ ] **Step 2: Run the iphone-xctest suite for the four classes, watch them fail**
- [ ] **Step 3: Implement the mapper, `isOpenable`, `isYouTube` and the four routing cases plus the slot**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(youtube-activity): youtube page in the lesson editor`

### Task 14: Both pickers create a YouTube activity
App: iphone
Phase: 5
Recipe: /push-page
Decisions: D9, D11

Build-time risk carried here: **F18** — `ActivityNewContainerTests.swift:19` asserts YouTube is unavailable and changes here.

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityNewContainer.swift` — :27 `unavailableTypes` empty; `.youtube` → `selectYouTube()`; the per-kind flag; `create(kind:…)` pushes `.youtubeEditor` for `kind == "youtube"` (:278-296)
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — :356 `unavailableTypes`, `pickType` (:1563-1597) allows `.youtube` and opens the editor after create
- Test: `iphone/MakeReadyCaptureTests/ActivityNewContainerTests.swift`, `ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `ActivityDocument.youtube(...)` (Task 10); `UI2Destination.youtubeEditor(activityId:)` (Task 12)
- Produces: `ActivityNewContainer.Model.youtubeTitle = "YouTube"`; `Model.selectYouTube()`

**Behaviour:**
- the tile creates kind `youtube`, title "YouTube", the empty document (`youtube(videoId: "", startSeconds: nil, previous: nil, background: <the default>, videoTitle: "")`) on the lesson's draft, retrying once on `notDraft` (the shared `create` path) (D9, D11)
- then replaces with `.activitiesEditor(activityId:)` and pushes `.youtubeEditor(activityId:)` — Back lands on the YouTube page (D9)
- a double tap creates one activity (`isCreatingYouTube`, as `isCreatingWrite`) (D9)
- the editor's in-place grid does the same over its own create path (D9)

**Pattern:**
- `ActivityNewContainer.swift:197-296` — `selectWrite` and the shared `create`

**Tests:**
- `testYouTubeTileCreatesAndOpensTheEditor` (D9, D11)

```swift
func testYouTubeTileCreatesAndOpensTheEditor() async {
    let (model, actions, navigator) = newModel()
    XCTAssertTrue(model.unavailableTypes.isEmpty)
    await model.selectYouTube()
    XCTAssertEqual(actions.created.map(\.kind), ["youtube"])
    XCTAssertEqual(actions.created.first?.title, "YouTube")
    guard case .youtube(let clip)? = actions.created.first?.document.renderable else { return XCTFail() }
    XCTAssertEqual(clip.youtubeVideoId, "")
    XCTAssertEqual(navigator.pushed.last, .youtubeEditor(activityId: actions.createdId))
}
```

- `testYouTubeDoubleTapCreatesOnce` (D9)

```swift
func testYouTubeDoubleTapCreatesOnce() async {
    let (model, actions, _) = newModel(createDelay: true)
    async let a: Void = model.selectYouTube(); async let b: Void = model.selectYouTube()
    _ = await (a, b)
    XCTAssertEqual(actions.created.count, 1)
}
```

- `testInPlaceGridCreatesAYouTube` (D9) — in `ActivitiesEditorContainerTests`, as its write case

```swift
func testInPlaceGridCreatesAYouTube() async {
    let (model, navigator) = editorModel(activities: [])
    await model.pickType(.youtube)
    XCTAssertEqual(navigator.pushed.last.map { if case .youtubeEditor = $0 { return true } else { return false } }, true)
}
```

- [ ] **Step 1: Write the listed tests; update `ActivityNewContainerTests.swift:19`**
- [ ] **Step 2: Run the iphone-xctest suite for both classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(youtube-activity): YouTube tile creates and opens the editor`

### Task 15: The rail chip draws the YouTube page; the embed passes `rel=0`
App: iphone
Phase: 5
Recipe: test-driven-development
Decisions: D14, D19, D20

Build-time risks carried here: **F7** — `renderVersion` bumps by one, 5 → 6 (ActivityThumbnail.swift:21); the value matters only in that it changes. **F18** — `StudyProgramHomeMapperTests.swift:79` and `ViewerYouTubeHostTests.swift:19` assert today's behaviour and change here.

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift` — :21 `renderVersion = 6`; `Kind.youtube`; `kind(for:)`, `key(for:)`, `seed`, a `renderYouTube`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeMapper.swift:80-95` — the hqdefault branch only for an empty key
- Modify: `iphone/MakeReady/UI2/Viewer/ViewerYouTubeHost.swift:31-41` — `rel=0`
- Test: `iphone/MakeReadyCaptureTests/ActivityThumbnailTests.swift`, `StudyProgramHomeMapperTests.swift`, `ViewerYouTubeHostTests.swift`

**Interfaces:**
- Consumes: `YoutubeActivityMapper.state(videoId:summary:activityTitle:)`, `YoutubeActivityMapper.coverURL(videoId:summary:)` (Task 13); `ActivitySummary.youtube` (Task 10); `UI2ImageLoader.Fetch`
- Produces: `ActivityThumbnail.Kind.youtube`; `ActivityThumbnail.renderYouTube(_ state: YoutubeActivityScreen.State) -> UIImage?`

**Behaviour:**
- a `youtube` summary is `Kind.youtube`; its key adds `URLQueryItem`s for the summary's `coverUrl` and `title` (empty strings when nil), so a healed row re-renders (D19)
- `seed`: for `.youtube`, fetch the cover (`coverURL(videoId:summary:)`) through `fetch` into `Ui2ImageCache` first; a failed fetch skips the slide (renders on a later seed), cancellation ends the pass; then render `YoutubeActivityScreen` at the slide size on one `Token.backgroundAlt` ground, as `renderWrite` (D19). An empty video ID renders the zero state without a fetch
- `StudyProgramHomeMapper.slideImage` returns the render key for youtube; the hqdefault branch stays only for an empty key (D19)
- `embedURL` adds `rel=0`; navigation cancelling unchanged (D14)

**Tests:**
- `testYoutubeKeyChangesWithTheSummary` (D19, F7)

```swift
func testYoutubeKeyChangesWithTheSummary() {
    let bare = summary(kind: "youtube", videoId: "G-2e9mMf7E8", youtube: nil)
    let healed = summary(kind: "youtube", videoId: "G-2e9mMf7E8", youtube: .genesis(cover: "https://cdn/c.jpg"))
    XCTAssertEqual(ActivityThumbnail.kind(for: bare), .youtube)
    XCTAssertFalse(ActivityThumbnail.key(for: bare).isEmpty)
    XCTAssertNotEqual(ActivityThumbnail.key(for: bare), ActivityThumbnail.key(for: healed))
    XCTAssertTrue(ActivityThumbnail.key(for: bare).contains("r=6"))
}
```

- `testSeedFetchesTheCoverThenRenders` and `testSeedSkipsOnAFailedCover` (D19)

```swift
func testSeedFetchesTheCoverThenRenders() async {
    var fetched: [URL] = []
    let cache = Ui2ImageCache()
    let s = summary(kind: "youtube", videoId: "GQI72THyO5I", youtube: .genesis(cover: "https://cdn/c.jpg"))
    let landed = await ActivityThumbnail.seed([s], media: [:], fetch: { url, _ in fetched.append(url); return UIImage(systemName: "play")! }, cache: cache)
    XCTAssertTrue(landed)
    XCTAssertEqual(fetched.map(\.absoluteString), ["https://cdn/c.jpg"])
}

func testSeedSkipsOnAFailedCover() async {
    let cache = Ui2ImageCache()
    let s = summary(kind: "youtube", videoId: "G-2e9mMf7E8", youtube: nil)
    let landed = await ActivityThumbnail.seed([s], media: [:], fetch: { _, _ in throw URLError(.badServerResponse) }, cache: cache)
    XCTAssertFalse(landed)
    XCTAssertNil(cache.image(for: URL(string: ActivityThumbnail.key(for: s))!))
}
```

- `testSlideImageUsesTheRenderKey` (D19, F18)

```swift
func testSlideImageUsesTheRenderKey() {
    let s = summary(kind: "youtube", videoId: "GQI72THyO5I", youtube: nil)
    XCTAssertEqual(StudyProgramHomeMapper.slideImage(s, media: [:]), ActivityThumbnail.key(for: s))
}
```

- `testEmbedPassesRel0AndStart` (D14, D20, F18)

```swift
func testEmbedPassesRel0AndStart() {
    let url = ViewerYouTubeHost.embedURL(videoId: "GQI72THyO5I", startSeconds: 90)!
    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
    XCTAssertTrue(items.contains(URLQueryItem(name: "rel", value: "0")))
    XCTAssertTrue(items.contains(URLQueryItem(name: "start", value: "90")))
}
```

- [ ] **Step 1: Write the listed tests; update the F18 assertions**
- [ ] **Step 2: Run the iphone-xctest suite for the three classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(youtube-activity): youtube rail chip and rel=0 embed`
