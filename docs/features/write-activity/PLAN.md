# write-activity — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Leaders on iPhone add a Write activity to a lesson, give it a title, optional description and Response required, and see it as members will; the server stores the new write document shape and members' responses, locks answered writes, refuses to publish untitled ones, and serves the submit and read endpoints the later member and responses features will use.

**Architecture:** A write is a `ContentActivity` of kind `write` whose document envelope carries `{type:'write', prompt:{text}, description:{text}?, responseRequired?}` (legacy canvas `textObject` prompts stay valid). A new `write_responses` table keyed by `activityKey` drives `responseCount` (one grouped count per payload, beside poll's), the edit/publish lock, and a thin `routes/writes.ts` over `services/write-response.service.ts`. The iPhone hosts the d2m-built `WriteActivityScreen` in a page slot d2m adds to the lesson editor and player, and pushes `WriteEditorScreen` through a new `WriteEditorContainer` — the poll-activity build, kind for kind.

**Tech Stack:** server — Express + Prisma (schema YAML → Atlas migration) + zod + vitest/supertest. iphone — Swift/SwiftUI, `@Observable` + Actions, `ActivityDocument` raw-JSON model, XCTest in `MakeReadyCaptureTests`, d2m via the `d2m-channel` MCP server.

**Spec:** `docs/features/write-activity/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(write-activity): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–3 | `write_responses` exists; write documents validate per D8 (legacy prompts too); every serialized write carries `responseCount`; answered writes refuse edits and their delete removes the responses |
| 2 | server | 4–6 | Publish refuses untitled and changed-under-responses writes in D11's order; the submit and read endpoints work; fixtures seed the four writes; the contract freezes |
| 3 | iphone | 7–9 | d2m has added the hosted write page to the lesson editor and player; the app decodes the new and legacy write shapes and `WRITE_LOCKED`; `write-editor` loads, saves and locks behind `.writeEditor` |
| 4 | iphone | 10–11 | Both pickers create a write and open `write-editor`; the lesson editor shows the write page (zero or filled) and opens the editor on tap |
| 5 | iphone | 12–14 | The viewer shows the write page, the rail chip draws it, the slide menu warns before deleting an answered write, and the canvas-write paths are retired with a zero-hit sweep |

---

### Task 1: `WriteResponse` table and its migration
App: server
Phase: 1
Recipe: /api
Decisions: D6

**Files:**
- Modify: `server/schema/schema.yaml` — model `WriteResponse` beside `PollResponse` (:3006-3040), back-relations `writeResponses` beside `pollResponses` on `Member` (:773) and `ScheduledLesson` (:2921)
- Create (generated, never hand-edited): the Atlas migration from `npm run schema:diff`, plus the regenerated `prisma/schema.prisma` and `atlas.sum`
- Test: `server/test/write-responses-migration.test.ts` — the table and its constraints

**Interfaces:**
- Produces: Prisma model `WriteResponse` (`prisma.writeResponse`), fields `id`, `memberId`, `scheduledLessonId`, `activityKey`, `body`, `createdAt`, `updatedAt`; table `write_responses`

**Behaviour:**
- `id` uuid primary default uuid(); `memberId` → Member onDelete Cascade; `scheduledLessonId` → ScheduledLesson onDelete Cascade; `activityKey` string; `body` text; `createdAt` default now(); `updatedAt` updated-at (SC1, D6)
- unique (memberId, scheduledLessonId, activityKey); index (activityKey, scheduledLessonId) (SC1)
- the migration comes from `npm run schema:diff` only; `npm run schema:validate` passes (global constraint)

**Pattern:**
- `server/test/poll-responses-migration.test.ts` — copy its shape (world from `createContentWorld`, `seedEnrolledProgram`)

**Tests:**
- `write_responses has its columns, unique key and index` (SC1)

```ts
it('write_responses has its columns, unique key and index', async () => {
  const cols = await prisma.$queryRaw<{ column_name: string }[]>`SELECT column_name FROM information_schema.columns WHERE table_name = 'write_responses'`
  expect(cols.map(c => c.column_name).sort()).toEqual(['activityKey', 'body', 'createdAt', 'id', 'memberId', 'scheduledLessonId', 'updatedAt'].sort())
  const idx = await prisma.$queryRaw<{ indexdef: string }[]>`SELECT indexdef FROM pg_indexes WHERE tablename = 'write_responses'`
  expect(idx.some(i => /UNIQUE/.test(i.indexdef) && /"memberId".*"scheduledLessonId".*"activityKey"/.test(i.indexdef))).toBe(true)
  expect(idx.some(i => !/UNIQUE/.test(i.indexdef) && /"activityKey".*"scheduledLessonId"/.test(i.indexdef))).toBe(true)
})
```

- `a second response for the same member, lesson and key is refused` (D6)

```ts
it('a second response for the same member, lesson and key is refused', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const row = { memberId: s.memberId, scheduledLessonId: s.scheduledLessonIds[0], activityKey: 'k1', body: 'a' }
  await prisma.writeResponse.create({ data: row })
  await expect(prisma.writeResponse.create({ data: { ...row, body: 'b' } })).rejects.toThrow()
})
```

- [ ] **Step 1: Write the listed tests** in `server/test/write-responses-migration.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/write-responses-migration.test.ts`, watch them fail** — relation does not exist
- [ ] **Step 3: Add the model to `schema.yaml`, run `npm run schema:diff`, then `npm run schema:validate`**
- [ ] **Step 4: Run the test again, watch it pass**; `npx tsc --noEmit` in `server/`
- [ ] **Step 5: Commit** — `feat(write-activity): write_responses table`

### Task 2: Write document schema, `documentText` and the new error codes
App: server
Phase: 1
Recipe: /api
Decisions: D1, D8, D9, D10

Build-time risk carried here: **F5** — legacy converted prompts are title + "\n" + an unbounded `helpDescription`. If a read-only staging database is reachable, record `SELECT max(length(document->'content'->'prompt'->>'text')) FROM content_activities WHERE kind='write'` in your report; otherwise say "F5 unmeasured — rides to the walk as a known limit". Never write to staging.

**Files:**
- Modify: `server/src/services/activity-document.ts:194-196` — the `write` content schema; `:313-325` `documentText` (`estimateDocumentSeconds` at :351-356 follows it, no change)
- Modify: `server/src/services/content-errors.ts:8` — `ContentErrorCode`
- Test: `server/src/services/__tests__/activity-document.test.ts` — write cases beside the poll ones (:223)

**Interfaces:**
- Produces: `ContentErrorCode` gains `'WRITE_LOCKED' | 'WRITE_INCOMPLETE'` (SC6)
- Produces: `documentText` returns, for a write, the prompt text then the description text (when present), newline-joined

**Behaviour:**
- write `content`: `type:'write'`; `prompt`: an object with `text: string`, passthrough; `description: {text: string ≤1000}` passthrough, optional; `responseRequired: boolean` optional; `placeholder: string | null` optional; object passthrough kept (D8)
- the 500-char cap applies to a **new-shape** prompt only: a prompt object that carries a `font` key is legacy and its `text` is uncapped (D8). Fix it with a refine, so the rule is exact:

```ts
prompt: z.object({ text: z.string() }).passthrough()
  .refine((p) => 'font' in p || p.text.length <= 500, { message: 'prompt: at most 500 characters', path: ['text'] }),
```

- lengths are checked on the text as sent (no trim on the server; the document is stored as sent) (D8)
- an empty write (`prompt:{text:''}`, `responseRequired:true`) is valid — it is a legal draft (D8, D10)
- the envelope schema is unchanged; a write still needs `schemaVersion`, `kind`, `background`, `chrome`, `fallback` (D8)
- `documentText` of a legacy write keeps returning its prompt text alone (D9)

**Tests:** add to `activity-document.test.ts`, with this fixture:

```ts
const WRITE = (content: object) => ({
  schemaVersion: 1, kind: 'write', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Write', body: '' },
  content: { type: 'write', prompt: { text: '' }, responseRequired: true, ...content },
})
const LEGACY_PROMPT = (text: string) => ({ id: 'p', text, transform: { x: 0, y: 0, width: 300, rotation: 0 }, font: { family: 'Inter', size: 28, weight: 700, color: '#FFFFFF' } })
```

(Copy the legacy `textObject` keys from an existing canvas fixture in the file if `LEGACY_PROMPT`'s are not the schema's — the point is a prompt carrying `font`.)

- `an empty write is valid; a filled one with description is valid` (D8)

```ts
it('empty and filled writes are valid', () => {
  expect(parseActivityDocument('write', WRITE({})).success).toBe(true)
  expect(parseActivityDocument('write', WRITE({ prompt: { text: 'How has God been at work?' }, description: { text: 'Think about this week.' }, responseRequired: false })).success).toBe(true)
})
```

- `a legacy textObject prompt still validates, even over 500 chars` (D8, D9)

```ts
it('a legacy prompt validates uncapped', () => {
  expect(parseActivityDocument('write', WRITE({ prompt: LEGACY_PROMPT('Title\nHelp') })).success).toBe(true)
  expect(parseActivityDocument('write', WRITE({ prompt: LEGACY_PROMPT('x'.repeat(800)) })).success).toBe(true)
})
```

- `a new-shape 501-char title or a 1001-char description is refused; 500 and 1000 pass` (D8)

```ts
it.each([
  ['title', { prompt: { text: 'x'.repeat(501) } }, false],
  ['title at cap', { prompt: { text: 'x'.repeat(500) } }, true],
  ['description', { description: { text: 'x'.repeat(1001) } }, false],
  ['description at cap', { description: { text: 'x'.repeat(1000) } }, true],
])('%s', (_n, content, ok) => { expect(parseActivityDocument('write', WRITE(content)).success).toBe(ok) })
```

- `documentText of a write reads title then description; a legacy one its prompt` (D9)

```ts
it('documentText of a write', () => {
  expect(documentText(WRITE({ prompt: { text: 'T' }, description: { text: 'D' } }))).toBe('T\nD')
  expect(documentText(WRITE({ prompt: { text: 'T' } }))).toBe('T')
  expect(documentText(WRITE({ prompt: LEGACY_PROMPT('Title\nHelp') }))).toBe('Title\nHelp')
})
```

(Use the file's existing names for the parse entry point; `parseActivityDocument` stands for it.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts`, watch them fail**
- [ ] **Step 3: Change the write schema, `documentText` and `ContentErrorCode` to the Behaviour**
- [ ] **Step 4: Run the same command plus `test/content-activities-write.test.ts`, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(write-activity): write document schema and error codes`

### Task 3: `responseCount`, the edit lock and the delete cascade
App: server
Phase: 1
Recipe: /api
Decisions: D2, D7, D12

**Files:**
- Create: `server/src/services/write-responses.ts` — `writeKeys`, `writeResponseCounts`, `activityResponseCounts`
- Modify: `server/src/services/lesson-version.service.ts:76-99,205-208,256-299` — serializer, `payloadFor`, `activityResult`, `replaceActivity`, `deleteActivity`, `reorderActivities`
- Modify: `server/src/services/program-lessons.service.ts:27-35,75` — `serializeActivitySummary` and the grouped count
- Test: `server/test/write-lock.test.ts` — request tests for all of the above

**Interfaces:**
- Consumes: `prisma.writeResponse` (Task 1); `pollKeys`, `pollResponseCounts` (`services/poll-responses.ts`); code `WRITE_LOCKED` (Task 2)
- Produces: `writeKeys(rows)` — the distinct `activityKey`s of rows whose kind is `write`; `writeResponseCounts(db, keys)` — Map key → distinct members with a `WriteResponse` (one `groupBy` on `activityKey, memberId`; missing keys 0); `activityResponseCounts(db, rows)` — runs `pollResponseCounts(pollKeys(rows))` and `writeResponseCounts(writeKeys(rows))` and returns one merged Map
- Produces: `serializeContentActivity` and `serializeActivitySummary` add `responseCount` when `kind` is `poll` **or** `write`

**Behaviour:**
- `payloadFor`, `activityResult`, `reorderActivities` and the program-lessons payload each call `activityResponseCounts` once with all their rows — at most one poll and one write grouped query per payload, never one per row (D12)
- other kinds carry no `responseCount` key (D12)
- the count is distinct members per key across every scheduled lesson (D12)
- `replaceActivity`: after `lockedActivity`, a `write` whose key has ≥1 `WriteResponse` → `ContentError(409, 'WRITE_LOCKED', "Members have responded to this write activity, so it can't be changed.")`; nothing is written (D2)
- `deleteActivity`: in the same transaction, `writeResponse.deleteMany({ where: { activityKey } })` for a write before deleting the row (D7)

**Pattern:**
- `server/test/poll-lock.test.ts` — the world, `post`/`put`/`del`/`order` helpers and `answer` seeding; copy them with `WRITE` documents and `prisma.writeResponse.create`

**Tests:** (`WRITE` fixture copied from Task 2's test; `respond(key, memberId, scheduledLessonId)` inserts one `WriteResponse`)

- `a new write answers responseCount 0` (D12)

```ts
it('a new write answers responseCount 0', async () => {
  const c = await post(w, w.draftVersionId, { kind: 'write', title: 'Write', document: WRITE({}) })
  expect(c.status).toBe(201)
  expect(c.body.activity.responseCount).toBe(0)
})
```

- `draft GET, version GET, reorder and the program read carry the write count; text carries none` (D12)

```ts
it('every read carries the write count', async () => {
  const write = await newWrite()
  const text = (await post(w, w.draftVersionId, { kind: 'text', title: 'Text', document: TEXT })).body.activity
  await respond(write.activityKey, s.memberId, s.scheduledLessonIds[0])
  const draft = await request(app).get(`/api/lessons/${w.lessonId}/draft`).set('Authorization', auth(w))
  expect(draft.body.activities.find((a: any) => a.id === write.id).responseCount).toBe(1)
  expect(draft.body.activities.find((a: any) => a.id === text.id)).not.toHaveProperty('responseCount')
  const ver = await request(app).get(`/api/lesson-versions/${w.draftVersionId}`).set('Authorization', auth(w))
  expect(ver.body.activities.find((a: any) => a.id === write.id).responseCount).toBe(1)
  const ids = ver.body.activities.map((a: any) => a.id)
  const ord = await order(w, w.draftVersionId, [...ids].reverse())
  expect(ord.body.activities.find((a: any) => a.id === write.id).responseCount).toBe(1)
  const prog = await request(app).get(`/api/programs/${w.programId}`).set('Authorization', auth(w))
  const summary = prog.body.program.lessons.flatMap((l: any) => l.activities).find((a: any) => a.id === write.id)
  expect(summary.responseCount).toBe(1)
})
```

- `one member writing on two scheduled lessons counts once` (D12)

```ts
it('counts distinct members', async () => {
  const s2 = await seedEnrolledProgram(w, { lessons: 2 })
  const write = await newWrite()
  await respond(write.activityKey, s2.memberId, s2.scheduledLessonIds[0])
  await respond(write.activityKey, s2.memberId, s2.scheduledLessonIds[1])
  const ver = await request(app).get(`/api/lesson-versions/${w.draftVersionId}`).set('Authorization', auth(w))
  expect(ver.body.activities.find((a: any) => a.id === write.id).responseCount).toBe(1)
})
```

- `replacing an answered write is 409 WRITE_LOCKED and changes nothing` (D2)

```ts
it('replacing an answered write is 409 WRITE_LOCKED', async () => {
  const write = await newWrite()
  await respond(write.activityKey, s.memberId, s.scheduledLessonIds[0])
  const r = await put(w, write.id, { document: WRITE({ prompt: { text: 'changed' } }) })
  expect(r.status).toBe(409); expect(r.body.code).toBe('WRITE_LOCKED')
  expect(((await prisma.contentActivity.findUnique({ where: { id: write.id } }))!.document as any).content.prompt.text).toBe('')
})
```

- `an unanswered write still saves` (D2)

```ts
it('an unanswered write still saves', async () => {
  const write = await newWrite()
  const r = await put(w, write.id, { document: WRITE({ prompt: { text: 'T' }, description: { text: 'D' } }) })
  expect(r.status).toBe(200); expect(r.body.activity.responseCount).toBe(0)
})
```

- `deleting an answered write removes its responses` (D7)

```ts
it('deleting an answered write removes its responses', async () => {
  const write = await newWrite()
  await respond(write.activityKey, s.memberId, s.scheduledLessonIds[0])
  expect((await del(w, write.id)).status).toBe(200)
  expect(await prisma.writeResponse.count({ where: { activityKey: write.activityKey } })).toBe(0)
})
```

- [ ] **Step 1: Write the listed tests** in `server/test/write-lock.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/write-lock.test.ts`, watch them fail**
- [ ] **Step 3: Write `write-responses.ts`, then the serializer, count, lock and cascade changes to the Behaviour**; `docker restart makeready-server`
- [ ] **Step 4: Run it plus `test/poll-lock.test.ts test/program-lessons.test.ts test/lesson-versions-read.test.ts`, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(write-activity): responseCount, write edit lock and delete cascade`

### Task 4: Publish refuses untitled writes and changed answered writes
App: server
Phase: 2
Recipe: /api
Decisions: D2, D11

**Files:**
- Modify: `server/src/services/program-publish.service.ts:32-90` — `assertPublishable` covers writes
- Test: `server/test/program-publish-writes.test.ts`

**Interfaces:**
- Consumes: `writeResponseCounts`, `writeKeys` (Task 3); codes `WRITE_INCOMPLETE`, `WRITE_LOCKED` (Task 2)
- Produces: `assertPublishable(db, programId)` — unchanged signature; now also throws the write errors below

**Behaviour:**
- both draft queries (:60-63 drafts, the published lookup) select activities with `kind in ['poll','write']`; the early return at :78 fires only when no draft holds a poll or a write, so a write-only program is checked (D11)
- a draft `write` is incomplete when `content.prompt.text`, trimmed, is empty or not a string (D11)
- one error per request, in exactly this order: POLL_INCOMPLETE (422) → WRITE_INCOMPLETE (422) → POLL_LOCKED (409) → WRITE_LOCKED (409); every 422 is checked before any 409 (D11)
- WRITE_LOCKED: a draft `write` whose key has ≥1 `WriteResponse` and whose `document.content` is not `isDeepStrictEqual` to the `content` of the same key's activity in the lesson's latest PUBLISHED program version; a key absent from that version does not block (D2)
- lessons in each error are in lesson position order, `{ lessonId, title }`, title = the draft's title or "Untitled lesson" (D11)
- `publishProgram` and the `PATCH /programs/:id` `isPublished` false→true path already call `assertPublishable` before any write; no route change (D11)
- the poll checks and messages are unchanged

Exact copy:

```text
WRITE_INCOMPLETE: Add a title to the write activity in <title>[, <title>…].
WRITE_LOCKED:     Members have responded to the write activity in <title>[, <title>…], so it can't change.
```

(titles joined with ", ", as `lessonTitles` does)

**Pattern:**
- `server/test/program-publish-polls.test.ts` — world per test, `publish()`, `addPoll` → an `addWrite` writing a draft row directly

**Tests:** (`WRITE` fixture; `TITLED = { prompt: { text: 'T' } }`; the draft titled "Day one")

- `POST publish with an untitled write is 422 naming the lesson; nothing publishes` (D11)

```ts
it('POST publish with an untitled write is 422', async () => {
  await addWrite(w.draftVersionId, 'write-empty', WRITE({ prompt: { text: '   ' } }))
  const r = await publish()
  expect(r.status).toBe(422)
  expect(r.body).toEqual({ success: false, code: 'WRITE_INCOMPLETE', error: 'Add a title to the write activity in Day one.', lessons: [{ lessonId: w.lessonId, title: 'Day one' }] })
  expect(await prisma.lessonVersion.count({ where: { id: w.draftVersionId, status: 'DRAFT' } })).toBe(1)
})
```

- `the PATCH toggle answers 422 and leaves isPublished false` (D11)

```ts
it('the PATCH toggle refuses an untitled write', async () => {
  await addWrite(w.draftVersionId, 'write-empty', WRITE({}))
  await prisma.studyProgram.update({ where: { id: w.programId }, data: { isPublished: false } })
  const r = await request(app).patch(`/api/programs/${w.programId}`).set('Authorization', auth()).send({ isPublished: true })
  expect(r.status).toBe(422); expect(r.body.code).toBe('WRITE_INCOMPLETE')
  expect((await prisma.studyProgram.findUnique({ where: { id: w.programId } }))!.isPublished).toBe(false)
})
```

- `a titled write publishes (a write-only program is checked and passes)` (D11)

```ts
it('a titled write publishes', async () => {
  await addWrite(w.draftVersionId, 'write-ok', WRITE(TITLED))
  expect((await publish()).status).toBe(200)
})
```

- `poll and write both incomplete → POLL_INCOMPLETE` (D11)

```ts
it('poll incomplete wins over write incomplete', async () => {
  await addPoll(w.draftVersionId, 'poll-empty', POLL(), 1)
  await addWrite(w.draftVersionId, 'write-empty', WRITE({}), 2)
  expect((await publish()).body.code).toBe('POLL_INCOMPLETE')
})
```

- `write incomplete and poll locked → WRITE_INCOMPLETE` (D11) — seed an answered poll whose draft differs from the published copy (as the poll suite's D1 block does), plus an untitled draft write

```ts
it('write incomplete wins over poll locked', async () => {
  await seedChangedAnsweredPoll()
  await addWrite(draftOfEnrolledLesson, 'write-empty', WRITE({}), 5)
  expect((await publish()).body.code).toBe('WRITE_INCOMPLETE')
})
```

- `an answered write whose draft content differs from the published one is 409 WRITE_LOCKED` (D2)

```ts
it('an answered write changed in the draft blocks publish', async () => {
  await seedAnsweredWrite({ published: WRITE(TITLED), draft: WRITE({ prompt: { text: 'T2' } }) })
  const r = await publish()
  expect(r.status).toBe(409); expect(r.body.code).toBe('WRITE_LOCKED')
  expect(r.body.error).toBe('Members have responded to the write activity in Day one, so it can\'t change.')
})
```

- `an answered write unchanged in the draft publishes; an answered key missing from the published version does not block` (D2)

```ts
it('answered but unchanged publishes', async () => {
  await seedAnsweredWrite({ published: WRITE(TITLED), draft: WRITE(TITLED) })
  expect((await publish()).status).toBe(200)
})
it('an answered key absent from the published version does not block', async () => {
  await seedAnsweredWrite({ published: null, draft: WRITE(TITLED) })
  expect((await publish()).status).toBe(200)
})
```

(`seedAnsweredWrite` puts the key in a published version used by a `seedEnrolledProgram` scheduled lesson — or not, when `published` is null — the draft copy in that lesson's draft titled "Day one", and one `WriteResponse` on the key; follow how the poll suite's D1 block seeds its answered poll.)

- [ ] **Step 1: Write the listed tests** in `server/test/program-publish-writes.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/program-publish-writes.test.ts`, watch them fail**
- [ ] **Step 3: Extend `assertPublishable` to the Behaviour**; `docker restart makeready-server`
- [ ] **Step 4: Run it plus `test/program-publish-polls.test.ts test/program-publish.test.ts`, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(write-activity): publish refuses untitled and changed answered writes`

### Task 5: Write response submit and read endpoints
App: server
Phase: 2
Recipe: /api
Decisions: D5, D6, D13, D14

**Files:**
- Create: `server/src/services/write-response.service.ts` — submit and read logic
- Create: `server/src/routes/writes.ts` — two thin handlers, strict zod
- Modify: `server/src/middleware/auth.ts` — export `requireLeaderOrMember`, moved verbatim from `server/src/routes/polls.ts:13-18`; `polls.ts` imports it (behaviour unchanged)
- Modify: `server/src/index.ts:40,477` — import and `app.use('/api/writes', writeRoutes)` beside polls
- Test: `server/test/writes.test.ts`

**Interfaces:**
- Consumes: `prisma.writeResponse` (Task 1); `ContentError`, `parseContentBody`, `sendContentError` (`services/content-errors.ts`); `requireMemberAuth` (`middleware/auth.ts:58`, sets `req.member`); `enrollmentManageFilter` (`services/permission.ts:372`)
- Produces: `submitWriteResponse(memberId, activityKey, { scheduledLessonId, body })` → `{ body, updatedAt }`; `getWriteResponses(actor, activityKey, enrollmentId)` with actor `{ userId }` or `{ memberId }` → the leader or member body below

The frozen contract rows this task produces (SPEC §Contract, verbatim):

```text
PUT /api/writes/:activityKey/response   member session (requireMemberAuth)
  body {scheduledLessonId, body}  → 200 {body, updatedAt}   errors 400 VALIDATION · 401 · 404 NOT_FOUND (D13)
GET /api/writes/:activityKey/responses?enrollmentId=   leader session (all, D14) · member session (own only)
  leader → {count, responses:[{member:{id,name}, body, updatedAt}], notResponded:[{id,name}]}
  member → {response: {body, updatedAt} | null}
  errors 400 (no enrollmentId) · 401 · 404 NOT_FOUND (D14)
```

**Behaviour:**
- submit body zod: `z.object({ scheduledLessonId: z.string().min(1), body: z.string().trim().min(1).max(20000) }).strict()`; the trimmed body is what is stored and returned (D13)
- submit 404 `NOT_FOUND` when the scheduled lesson does not exist, the member is not an **active** `GroupMember` of its enrollment's group, or its `currentVersion` holds no activity with this key of kind `write` (a key that is a poll is 404) (D13)
- submit upserts in one transaction: `SELECT pg_advisory_xact_lock(hashtext(memberId || scheduledLessonId || activityKey))`, then upsert on the unique (memberId, scheduledLessonId, activityKey) — re-submitting replaces `body` and bumps `updatedAt`; concurrent submits leave one row (D13)
- read needs `enrollmentId` (400 `VALIDATION` when missing) (D14)
- leader actor: the enrollment must match `enrollmentManageFilter(userId)` and some scheduled lesson of it must have a `currentVersion` holding the key as a `write`; else 404 (D14)
- member actor: must be an active `GroupMember` of the enrollment's group and a scheduled lesson must hold the key as a `write`; else 404 — never 403, so nobody can probe which enrollments exist (D14)
- leader body: `responses` = every row for the key whose scheduled lesson belongs to the enrollment, newest `updatedAt` first, each `{ member: {id, name}, body, updatedAt }`; `count` = distinct members among them; `notResponded` = active group members with no row; `name` = first + last trimmed, or the phone number when both are empty (copy `memberName` from `poll.service.ts`) (D14)
- member body: `{ response: { body, updatedAt } }` for their own newest row in the enrollment, or `{ response: null }`; never another member's (D14)
- read route accepts either auth through `requireLeaderOrMember`; neither → 401 (D14)

**Pattern:**
- `server/src/services/poll.service.ts:36-120` and `server/src/routes/polls.ts` — the shape to copy; `server/test/polls.test.ts` — the world, `legacyAgent` member sessions, `bearer` leader auth, the concurrency case (:123) and the 404 case (:187)

**Tests:** (a `seedEnrolledProgram(w, { lessons: 1 })` world whose version holds a `write` with a title; the member an active `GroupMember`; a stranger member; a second world for "another group's leader")

- `submit stores the trimmed body; re-submit replaces it and bumps updatedAt` (D13)

```ts
it('re-submit replaces the response', async () => {
  const first = await submit('  First  ')
  expect(first.status).toBe(200); expect(first.body.body).toBe('First')
  const second = await submit('Second')
  const rows = await prisma.writeResponse.findMany({ where: { memberId: s.memberId, activityKey: key } })
  expect(rows.map(r => r.body)).toEqual(['Second'])
  expect(new Date(second.body.updatedAt).getTime()).toBeGreaterThanOrEqual(new Date(first.body.updatedAt).getTime())
})
```

- `an empty or 20 001-char body is 400; an extra field is 400` (D13)

```ts
it('refuses a bad body', async () => {
  expect((await submit('   ')).status).toBe(400)
  expect((await submit('x'.repeat(20001))).status).toBe(400)
  expect((await submitRaw({ scheduledLessonId: s.scheduledLessonIds[0], body: 'ok', extra: 1 })).status).toBe(400)
})
```

- `not in the group, an inactive member, a key not in the version or a poll key are 404; no session is 401` (D13)

```ts
it('submit 404s and 401', async () => {
  expect((await submitAs(strangerAgent, 'hi')).status).toBe(404)
  expect((await submitTo('not-a-key', 'hi')).status).toBe(404)
  expect((await submitTo(pollKey, 'hi')).status).toBe(404)
  await prisma.groupMember.update({ where: { groupId_memberId: { groupId: s.groupId, memberId: s.memberId } }, data: { isActive: false } })
  expect((await submit('hi')).status).toBe(404)
  expect((await request(app).put(`/api/writes/${key}/response`).send({ scheduledLessonId: s.scheduledLessonIds[0], body: 'hi' })).status).toBe(401)
})
```

- `concurrent submits leave one row` (D13)

```ts
it('concurrent submits leave one row', async () => {
  await Promise.all(['a', 'b', 'c', 'd'].map(b => submit(b)))
  expect(await prisma.writeResponse.count({ where: { memberId: s.memberId, activityKey: key } })).toBe(1)
})
```

- `a leader reads every response and the not-responded` (D14)

```ts
it('leader read', async () => {
  await submit('Mine')
  const r = await readAsLeader(w.leader)
  expect(r.status).toBe(200)
  expect(r.body.count).toBe(1)
  expect(r.body.responses).toEqual([{ member: { id: s.memberId, name: expect.any(String) }, body: 'Mine', updatedAt: expect.any(String) }])
  expect(r.body.notResponded.map((m: any) => m.id)).toEqual(expect.arrayContaining([idle.id]))
  expect(r.body.notResponded.map((m: any) => m.id)).not.toContain(s.memberId)
})
```

- `another group's leader gets 404; missing enrollmentId is 400; no session is 401` (D14)

```ts
it('read 404, 400 and 401', async () => {
  expect((await readAsLeader(w2.leader)).status).toBe(404)
  expect((await request(app).get(`/api/writes/${key}/responses`).set('Authorization', bearer(w.leader.token))).status).toBe(400)
  expect((await request(app).get(`/api/writes/${key}/responses?enrollmentId=${s.enrollmentId}`)).status).toBe(401)
})
```

- `a member reads only their own response, or null; a non-member gets 404` (D14)

```ts
it('member read', async () => {
  expect((await readAsMember(memberAgent)).body).toEqual({ response: null })
  await submit('Mine')
  await submitOther('Theirs') // `idle` writes too
  const own = await readAsMember(memberAgent)
  expect(own.body).toEqual({ response: { body: 'Mine', updatedAt: expect.any(String) } })
  expect((await readAsMember(strangerAgent)).status).toBe(404)
})
```

(Use the helper names `polls.test.ts` uses for worlds and sessions; the names above stand for them. Reset rows between cases.)

- [ ] **Step 1: Write the listed tests** in `server/test/writes.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/writes.test.ts`, watch them fail** — 404 route
- [ ] **Step 3: Write the service, the route, the `requireLeaderOrMember` move and the mount to the Behaviour**; `docker restart makeready-server`
- [ ] **Step 4: Run it plus `test/polls.test.ts`, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(write-activity): write response submit and read endpoints`

### Task 6: Write fixtures, and the contract freeze
App: server
Phase: 2
Recipe: server/fixtures/README.md (fixture layers) · REFERENCE §Contract and the contract freeze
Decisions: D2, D8, D9, D17

Build-time risk carried here: **F1** — the lock is only observable end to end through these fixture responses; the walk depends on them.

**Files:**
- Create: `server/fixtures/screens/write-activity.ts` — the lesson with four writes
- Create: `server/fixtures/screens/write-editor.ts` — an intentionally empty layer keyed to the editor's screen id (as `screens/poll-editor.ts`)
- Modify: `server/fixtures/ids.ts` — `WRITE_ACTIVITY_IDS` and `WRITE_MEMBER_IDS` (pattern :130-159), a `writeResponse` id prefix beside `pollResponse` (:56), the next free program number after poll's 213
- Modify: `server/fixtures/activity-documents.ts` — `writeDocument({ title, description?, responseRequired? })` building the D8 envelope (fallback title "Write", body = title), beside `pollDocument` (:116)
- Modify: `server/fixtures/wipe.ts` — delete the 14 write responders (as poll's at :27)
- Test: `server/fixtures/__tests__/write-screens.db.test.ts`
- Modify: `docs/features/write-activity/MANIFEST.md` — `contract: frozen <date>` (through `advance.mjs`, last step)

**Interfaces:**
- Consumes: `WriteResponse` (Task 1); the D8 envelope (Task 2)
- Produces: fixture scenario `full` for screens `write-activity` and `write-editor`; `writeDocument` in `fixtures/activity-documents.ts`

**Behaviour:**
- `full` seeds, in one lesson of a published program "Write Samples" the Fixtures leader can manage, four writes in the draft: a filled write (title "How has God been at work in your life this week?", a description, `responseRequired` true), an empty write (D8 empty document), a legacy-shaped write (a canvas `textObject` prompt carrying `font`, text "Prayer journal\nWrite one thing you are thankful for.", white background, no description — as `scripts/content-convert.ts:296-303` writes them), and an answered write with 14 `WriteResponse` rows (D17)
- the answered write's key is in a PUBLISHED lesson version that a ScheduledLesson of a base group's enrollment uses as `currentVersion`, and in the draft with identical content, so the editor opens it locked and publish is not blocked (D2, D17)
- the 14 responders are layer-owned members, active `GroupMember`s of that enrollment's group, deleted by `wipe.ts`; the layer creates no org, user or group (house rule: fixtures)
- dates from `ctx.now`; never `ctx.rand` (house rule)

**Pattern:**
- `server/fixtures/screens/poll-activity.ts` — the whole shape (published + draft versions, `scheduleLessons`, responders); `server/fixtures/__tests__/poll-screens.db.test.ts` — the db harness

**Tests:**
- `full seeds four writes, one answered by 14 members, all valid documents` (D17)

```ts
it('full seeds four writes, one answered by 14 members', async () => {
  await runScenario('write-activity', 'full')
  const writes = await db.prisma.contentActivity.findMany({ where: { kind: 'write', lessonVersion: { status: 'DRAFT', lesson: { program: { title: 'Write Samples' } } } } })
  expect(writes).toHaveLength(4)
  const counts = await Promise.all(writes.map((a) => db.prisma.writeResponse.count({ where: { activityKey: a.activityKey } })))
  expect(counts.sort((a, b) => a - b)).toEqual([0, 0, 0, 14])
  for (const a of writes) expect(parseActivityDocument('write', a.document).success).toBe(true)
  expect(writes.some((a) => (a.document as any).content.prompt.text === '')).toBe(true)
  expect(writes.some((a) => 'font' in (a.document as any).content.prompt)).toBe(true)
})
```

- `the answered write is in the published version an enrollment uses, the draft identical, answered by active group members` (D2, D17)

```ts
it('the answered write is locked but publishable', async () => {
  await runScenario('write-editor', 'full')
  const rows = await db.prisma.writeResponse.findMany({ include: { scheduledLesson: { include: { currentVersion: true, enrollment: true } } } })
  expect(rows).toHaveLength(14)
  const sl = rows[0].scheduledLesson
  expect(sl.currentVersion.status).toBe('PUBLISHED')
  const published = await db.prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: sl.currentVersionId, activityKey: rows[0].activityKey } })
  const draft = await db.prisma.contentActivity.findFirstOrThrow({ where: { activityKey: rows[0].activityKey, lessonVersion: { status: 'DRAFT', lessonId: sl.currentVersion.lessonId } } })
  expect(draft.document).toEqual(published.document)
  const members = await db.prisma.groupMember.findMany({ where: { groupId: sl.enrollment.groupId, isActive: true, memberId: { in: rows.map((r) => r.memberId) } } })
  expect(members).toHaveLength(14)
})
```

(`runScenario` is the run helper `poll-screens.db.test.ts` defines over `db-harness.ts`; adjust the program-title path to the schema's relation names, not the expectation.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/write-screens.db.test.ts`, watch them fail**
- [ ] **Step 3: Write `writeDocument`, the ids, the wipe line and both screen layers to the Behaviour** (screens are found by file name; no registry edit)
- [ ] **Step 4: Run it plus `fixtures/__tests__/poll-screens.db.test.ts`, watch them pass**; `npx tsc --noEmit -p fixtures`
- [ ] **Step 5: Commit** — `feat(write-activity): write fixtures`
- [ ] **Step 6: Record the freeze** — `node <builder>/scripts/advance.mjs docs/features/write-activity --set "contract=frozen <YYYY-MM-DD>" --commit "chore(write-activity): contract frozen"` once this phase verifies

### Task 7: Ask d2m to host the write page in the lesson editor and the player
App: iphone
Phase: 3
Recipe: REFERENCE §Prototype mode (the design is d2m's; this task only requests and records) · tiny
Decisions: D3, D15, D16

Build-time risk carried here: every later iphone task that hosts the write page (Tasks 11, 12) depends on these slots landing. The `d2m-channel` MCP tools are not on the implementer agents: the build orchestrator makes these calls itself. The repoint of the player's canvas `write` kind (SPEC R1: `ActivitiesPlayerScreen.swift:370,461,589,694,1072,1375`) is d2m's, through this request.

**Files:**
- Modify (by d2m, never by hand): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift` (slot at :148,610,651,666,867-871), `iphone/MakeReadyUI/Screens/Activities/ActivitiesPlayerScreen.swift` (`write` kind at :370,461,1072)
- Create: `.builder/write-activity/d2m-api.md` (workspace, git-ignored) — the names d2m shipped, for Tasks 11 and 12
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorScreenContractTests.swift` — the editor accepts a write page

**Interfaces:**
- Produces (requested names; `d2m-api.md` records any deviation, and Tasks 11–12 use what it records):
  - `ActivitiesEditorScreen.State.canvasContent` accepts `"write"`: the page area hosts a container-supplied view exactly as for `"poll"` (canvas tool stack hidden, header and rail kept), through a slot of d2m's choosing — a generic `hostedPage` or a `writePage: () -> some View` beside `pollPage`, default `EmptyView()`
  - `ActivitiesPlayerScreen`'s `write` page kind draws only the page ground and hosts a container-supplied view per index, as `pollPage(index)` does — a `writePage: (Int) -> AnyView` (or the generic slot) — replacing its canvas prompt and write field

**Behaviour:**
- `check_project_change` on `activities-editor` and `activities-player` first; on lane `handover`, one `request_project_change` per subject with `references: ["docs/features/write-activity/SPEC.md"]`, `branch` = this branch, intent naming D15 (a) and (b) and "not canvasContent poll for writes" (D15)
- on lane `fast`: edit only the files it lists, follow its rules, commit, `report_project_change` with the sha (D15)
- `wait_project_change` until done; a handback is settled from the SPEC (questions → `answer_project_change` quoting the ruling; held items → `approve_project_change`; a failed step → `retry_project_change`); park only when `next` starts `cannot be done:` (D15)
- the containers never edit `MakeReadyUI/` in place (D15, SPEC §Prototype frozen paths)

**Tests:**
- `testEditorAcceptsAWritePage` — added once d2m lands, with the shipped names

```swift
func testEditorAcceptsAWritePage() {
    var state = ActivitiesEditorScreen.State.preview   // the file's existing seed
    state.canvasContent = "write"
    let view = ActivitiesEditorScreen(state: state, writePage: { Text("write") })
    XCTAssertNotNil(view.body)
}
```

- [ ] **Step 1: `check_project_change` per subject**
- [ ] **Step 2: File the requests** as the Behaviour says
- [ ] **Step 3: Wait and settle handbacks** until both are done
- [ ] **Step 4: Record the shipped names** in `d2m-api.md` from d2m's landed diffs
- [ ] **Step 5: Add the test, run the iphone-xctest suite for `ActivitiesEditorScreenContractTests`, watch it pass; commit** — `test(write-activity): editor write page slot contract`

### Task 8: Write content, `WRITE_LOCKED` and the viewer mapper in the app model
App: iphone
Phase: 3
Recipe: /ios-error-surface
Decisions: D8, D9, D10, D16, D22

**Files:**
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift:262-265,444-464` — `WriteContent`, an `ActivityDocument.write(_:background:)` builder beside `.poll`
- Modify: `iphone/MakeReady/State/Actions/ActivityActions.swift:13-20,165-178` — `ActivityActionsError.writeLocked` and its 409 mapping
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:147-153,193-195,311-314` — stop reading the prompt as a `TextObject`; add `write(at:in:)`
- Test: `iphone/MakeReadyCaptureTests/ActivityDocumentTests.swift`, `ActivityActionsTests.swift`, `ActivityViewerMapperTests.swift` (existing cases at :47-52,251 change)

**Interfaces:**
- Produces: `WriteContent` (Decodable, Hashable, as `PollContent`) — `title: String` (from `prompt.text`), `description: String` ("" when absent), `responseRequired: Bool`, `placeholder: String?`; a memberwise `init(title:description:responseRequired:placeholder:)` with `description` "", `responseRequired` true and `placeholder` nil as defaults; `static let empty`; `var isEmpty: Bool` (trimmed title empty)
- Produces: `ActivityDocument.write(_ content: WriteContent, background: String) -> ActivityDocument`
- Produces: `ActivityActionsError.writeLocked`, thrown by `send` on 409 with `details["code"] == "WRITE_LOCKED"`
- Produces: `ActivityViewerMapper.write(at index: Int, in payload: LessonVersionPayload) -> WriteContent?` — what the viewer hosts in the write slot (Task 12)

**Behaviour:**
- a `write` document decodes to `.write(WriteContent)`: `prompt` is decoded leniently as any object with a `text` string, so a legacy canvas `textObject` prompt reads its `text` as the title (D9)
- missing `description` → ""; missing `responseRequired` → true (D10)
- the builder writes the D8 envelope: `schemaVersion` 1, `kind` "write", `background.color` = the given colour, `chrome.topAction` "none", `fallback` `{title:"Write", body:<title>}`, `content` `{type:"write", prompt:{text}, responseRequired}` plus `description:{text}` only when non-empty; no canvas styling keys in `prompt` (D8, D9)
- `WriteContent.empty` = title "", description "", `responseRequired` true (D8)
- 409 `WRITE_LOCKED` maps beside `NOT_DRAFT` and `POLL_LOCKED`; other 409s keep today's mapping (D22)
- the viewer mapper: a `write` page's height is the viewport (no canvas extent, as a poll page); the page entry appends `pageKinds` "write" and the page ground only — no prompt object, no write field; the screen's hosted slot draws the content (D16)

**Tests:**
- `testWriteDecodesNewShapeWithDefaults` (D8, D10)

```swift
func testWriteDecodesNewShapeWithDefaults() throws {
    let json = #"{"schemaVersion":1,"kind":"write","background":{"color":"#0E4A4D"},"chrome":{"topAction":"none"},"fallback":{"title":"Write","body":"T"},"content":{"type":"write","prompt":{"text":"T"}}}"#
    let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
    guard case .write(let w) = doc.renderable else { return XCTFail("not a write") }
    XCTAssertEqual(w.title, "T"); XCTAssertEqual(w.description, ""); XCTAssertTrue(w.responseRequired)
}
```

- `testLegacyWritePromptReadsItsText` (D9)

```swift
func testLegacyWritePromptReadsItsText() throws {
    let json = #"{"schemaVersion":1,"kind":"write","background":{"color":"#FFFFFF"},"chrome":{"topAction":"none"},"fallback":{"title":"Write","body":""},"content":{"type":"write","prompt":{"id":"p","text":"Title\nHelp","transform":{"x":0,"y":0,"width":300,"rotation":0},"font":{"family":"Inter","size":28,"weight":700,"color":"#000000"}},"placeholder":"Type here"}}"#
    let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
    guard case .write(let w) = doc.renderable else { return XCTFail("not a write") }
    XCTAssertEqual(w.title, "Title\nHelp"); XCTAssertEqual(w.placeholder, "Type here"); XCTAssertTrue(w.responseRequired)
}
```

- `testWriteBuilderWritesTheD8Envelope` (D8)

```swift
func testWriteBuilderWritesTheD8Envelope() throws {
    let doc = ActivityDocument.write(WriteContent(title: "T", description: "", responseRequired: false), background: "#123456")
    let back = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(doc))
    guard case .write(let w) = back.renderable else { return XCTFail() }
    XCTAssertEqual(w.title, "T"); XCTAssertFalse(w.responseRequired)
    XCTAssertNil(doc.raw[path: ["content", "description"]])
    XCTAssertNil(doc.raw[path: ["content", "prompt", "font"]])
    XCTAssertEqual(doc.raw[path: ["fallback", "title"]], .string("Write"))
    XCTAssertEqual(doc.raw[path: ["fallback", "body"]], .string("T"))
    XCTAssertTrue(WriteContent.empty.isEmpty); XCTAssertTrue(WriteContent.empty.responseRequired)
}
```

- `testWriteLockedMapsToError` (D22) — the stub API answers 409 `{code:"WRITE_LOCKED"}` to a save

```swift
do { try await actions.save(activityId: "w", title: nil, document: doc); XCTFail() }
catch ActivityActionsError.writeLocked {} catch { XCTFail("\(error)") }
```

- `testViewerWritePageIsHosted` (D16) — replaces the canvas-write expectations at `ActivityViewerMapperTests.swift:47-52,251`

```swift
func testViewerWritePageIsHosted() {
    let payload = payloadWith(writeDocument(title: "T"))   // the file's payload seed
    let state = ActivityViewerMapper.state(payload)          // the file's state entry point
    XCTAssertEqual(state.pageKinds, ["write"])
    XCTAssertEqual(ActivityViewerMapper.write(at: 0, in: payload)?.title, "T")
    XCTAssertEqual(ActivityViewerMapper.pageHeights(payload, size: CGSize(width: 440, height: 956)), [956])
}
```

(Use the names the test files already have for the stub API, payload seeds and the mapper's state entry point; the names above stand for them.)

- [ ] **Step 1: Write the listed tests and update the viewer cases**
- [ ] **Step 2: Run the iphone-xctest suite for the three classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour** (grep every `.write(` match on `Renderable` and every `WriteContent` use so the build compiles; the rail thumbnail stays as it is until Task 13)
- [ ] **Step 4: Run the suite for the three classes, watch them pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(write-activity): write content and lock in the iPhone model`

### Task 9: `WriteEditorContainer` — load, save, the locked state and its destination
App: iphone
Phase: 3
Recipe: /push-page · /ios-error-surface
Decisions: D1, D2, D8, D18, D20, D22, D23

Build-time risk carried here: **F5** — a legacy title over 500 chars re-saved gets 400, which surfaces the "Couldn't save write" banner (D20); no special handling.

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/WriteEditorContainer.swift` — maps the activity to `WriteEditorScreen.State`, saves, handles the lock
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:104-106,126` — `UI2Destination.writeEditor(activityId:)`, full screen
- Modify: `iphone/MakeReady/UI2/Shell/UI2Shell.swift:353` — `.writeEditor` shows `WriteEditorContainer(activityId:).id(activityId)`
- Test: `iphone/MakeReadyCaptureTests/WriteEditorContainerTests.swift` (new), `UI2ShellModelTests.swift` (or the file that tests `isFullScreen`)

**Interfaces:**
- Consumes: `WriteContent`, `ActivityDocument.write(_:background:)`, `ActivityActionsError.writeLocked` (Task 8); `ContentActivity.responseCount`
- Produces: `UI2Destination.writeEditor(activityId: String)`
- Produces: `WriteEditorContainer.Model` with `static func state(_ content: WriteContent, responseCount: Int) -> WriteEditorScreen.State`, `static func content(from write: WriteEditorScreen.Write, previous: WriteContent) -> WriteContent`, `func save(_ write: WriteEditorScreen.Write) async`, `private(set) var isSaving`, `screenGeneration`, `pop`

**Behaviour:**
- the container mirrors `PollEditorContainer` (`PollEditorContainer.swift:1-175`): `WriteEditorScreen.header(locked:onBack:showsDone:onDone:doneEnabled:onSave:)` pinned above a `ScrollView` holding `WriteEditorScreen(showsHeader: false, …)`; `onFormChange` drives the header's Done, `onFocusChange` its done check; `.id(model.screenGeneration)` re-seeds; Back pops through `navigator.popIfTop(route)` (D18)
- `state`: `title`/`description`/`required` **and** `savedTitle`/`savedDescription`/`savedRequired` all seed from the stored content, so an untouched write (legacy included) keeps Done dim; `focused` false; `responseCount` from `AppState.activities`, 0 when nil (D20)
- a missing activity row seeds `WriteContent.empty` (D20)
- `content(from:)`: title and description trimmed; `responseRequired` = `required`; `placeholder` kept from `previous` (D8)
- Save → `ActivityActions.save(activityId:title:nil, document: .write(content, background: <the stored background.color>))`, then pop to the write page; re-entry guarded by `isSaving`, no saving state drawn (D18, D20)
- `.writeLocked` on Save → reload the lesson draft (`actions.reloadDraft`), re-seed the screen with `responseCount = max(reloaded ?? current, 1)`, bump `screenGeneration`; no banner (D2, D18, D22)
- any other failure → `AppState.shared.recordError(error, context: "WriteEditorContainer.save", surface: true, friendlyMessage: "Couldn't save write")` (D18)
- locked when `responseCount > 0`: the screen's own locked state ("N members have written a response", dimmed fields, no Done); the container passes the count and adds nothing (D2)
- `UI2ShellModel.isFullScreen` returns true for `.writeEditor` (no TabBar), beside `.pollEditor` (D23)

**Tests:**
- `testEmptyWriteSeedsAnEmptyForm` (D20)

```swift
func testEmptyWriteSeedsAnEmptyForm() {
    let s = WriteEditorContainer.Model.state(.empty, responseCount: 0)
    XCTAssertEqual(s.title, ""); XCTAssertEqual(s.description, ""); XCTAssertTrue(s.required)
    XCTAssertEqual(s.savedTitle, ""); XCTAssertTrue(s.savedRequired); XCTAssertEqual(s.responseCount, 0)
}
```

- `testFilledAndLegacyWritesSeedSavedValues` (D9, D20)

```swift
func testFilledAndLegacyWritesSeedSavedValues() {
    let s = WriteEditorContainer.Model.state(WriteContent(title: "Title\nHelp", description: "", responseRequired: true), responseCount: 0)
    XCTAssertEqual(s.title, "Title\nHelp"); XCTAssertEqual(s.savedTitle, "Title\nHelp")
    XCTAssertEqual(s.description, s.savedDescription); XCTAssertEqual(s.required, s.savedRequired)
}
```

- `testLockedStateCarriesTheCount` (D2)

```swift
func testLockedStateCarriesTheCount() {
    XCTAssertEqual(WriteEditorContainer.Model.state(WriteContent(title: "T", description: "", responseRequired: true), responseCount: 14).responseCount, 14)
}
```

- `testContentFromFormTrimsAndKeepsPlaceholder` (D8)

```swift
func testContentFromFormTrimsAndKeepsPlaceholder() {
    var prev = WriteContent.empty; prev.placeholder = "Type here"
    let c = WriteEditorContainer.Model.content(from: .init(title: "  T  ", description: " D ", required: false), previous: prev)
    XCTAssertEqual(c.title, "T"); XCTAssertEqual(c.description, "D"); XCTAssertFalse(c.responseRequired); XCTAssertEqual(c.placeholder, "Type here")
}
```

- `testSaveSendsTheWriteDocumentAndPops` (D18)

```swift
func testSaveSendsTheWriteDocumentAndPops() async {
    let spy = WriteActionsSpy()
    let model = WriteEditorContainer.Model(activityId: "w", app: appWithWrite(background: "#123456"), actions: spy, report: { _ in XCTFail("banner") })
    var popped = false; model.pop = { popped = true }
    await model.save(.init(title: "T", description: "", required: true))
    guard case .write(let w)? = spy.savedDocument?.renderable else { return XCTFail() }
    XCTAssertEqual(w.title, "T"); XCTAssertEqual(spy.savedDocument?.background.color, "#123456"); XCTAssertTrue(popped)
}
```

- `testWriteLockedOnSaveReloadsWithoutBanner` (D22)

```swift
func testWriteLockedOnSaveReloadsWithoutBanner() async {
    let spy = WriteActionsSpy(saveError: ActivityActionsError.writeLocked)
    let model = WriteEditorContainer.Model(activityId: "w", app: appWithWrite(background: "#123456"), actions: spy, report: { _ in XCTFail("banner") })
    var popped = false; model.pop = { popped = true }
    await model.save(.init(title: "T", description: "", required: true))
    XCTAssertEqual(spy.draftReloads, 1); XCTAssertFalse(popped)
    XCTAssertGreaterThanOrEqual(model.state.responseCount, 1); XCTAssertEqual(model.screenGeneration, 1)
}
```

- `testOtherSaveFailureReportsTheBanner` (D18)

```swift
func testOtherSaveFailureReportsTheBanner() async {
    var reported: Error?
    let model = WriteEditorContainer.Model(activityId: "w", app: appWithWrite(background: "#123456"), actions: WriteActionsSpy(saveError: URLError(.timedOut)), report: { reported = $0 })
    await model.save(.init(title: "T", description: "", required: true))
    XCTAssertNotNil(reported)
}
```

- `testWriteEditorIsFullScreen` (D23)

```swift
func testWriteEditorIsFullScreen() { XCTAssertTrue(UI2ShellModel.isFullScreen(.writeEditor(activityId: "w"))) }
```

(`PollEditorContainerTests.swift` has the actions spy and app seed to copy; name them after what it uses. Call `isFullScreen` the way the shell model exposes it.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the iphone-xctest suite for `WriteEditorContainerTests` and the shell test, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(write-activity): write editor container and destination`

### Task 10: Both pickers create a write and open `write-editor`
App: iphone
Phase: 4
Recipe: /nav-route
Decisions: D4, D8, D21

Repoints carried here (SPEC R3): `ActivityNewContainer.swift:27` (`unavailableTypes`) and the editor grid allow-list `ActivitiesEditorContainer.swift:1535-1537`.

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityNewContainer.swift:27,46-53,133-137,199-272` — drop `write` from `unavailableTypes`; `.write` → `selectWrite()`; `writeDocument()`; `isCreatingWrite` in every guard and `pendingType`; open the editor after create
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:1524-1551` — `pickType` allows `write`, calls `selectWrite`, then opens the write editor
- Test: `iphone/MakeReadyCaptureTests/ActivityNewContainerTests.swift` (existing case at :19 changes), `ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `ActivityDocument.write(_:background:)`, `WriteContent.empty` (Task 8); `UI2Destination.writeEditor(activityId:)` (Task 9)
- Produces: `ActivityNewContainer.writeDocument() -> ActivityDocument`; `Model.selectWrite() async`; `Model.writeTitle` = "Write"; `ActivitiesEditorContainer.Model.openWriteEditor()` — pushes `.writeEditor(activityId:)` for the current activity

**Behaviour:**
- `unavailableTypes` becomes `["youtube"]` (D4)
- `selectWrite` mirrors `selectPoll`: `isCreatingWrite` set for the call; it and every other select guard (`selectText`, `selectPoll`, `selectVideo`, `selectBible`) check `isCreatingWrite`; `pendingType` returns the write tile's raw value while it is set — a double tap creates one activity (D21)
- creates kind `write`, title "Write", document `writeDocument()` = `.write(.empty, background:)` on the base colour of a generated gradient, exactly as `pollDocument()` picks it (`ActivityNewContainer.swift:133-137`) (D8)
- one retry on `notDraft` through the shared `create` (D4)
- after create on the New Activity page: `replace(with: .activitiesEditor(activityId:))` then `push(.writeEditor(activityId:))`, so Back from the editor lands on the write page (D4)
- in the editor's in-place grid: `pickType` accepts the write raw value, `selectWrite`, place and select the new slide, then `openWriteEditor()` (D4, D21)
- leaving the editor with no title keeps the empty activity (nothing is deleted) (D4)

**Tests:**
- `testWriteIsAvailable` (D4) — replaces the expectation at `ActivityNewContainerTests.swift:19`

```swift
func testWriteIsAvailable() { XCTAssertEqual(ActivityNewContainer.unavailableTypes, ["youtube"]) }
```

- `testSelectWriteCreatesAnEmptyWriteAndOpensTheEditor` (D4, D8)

```swift
func testSelectWriteCreatesAnEmptyWriteAndOpensTheEditor() async {
    let spy = ActionsSpy(createdId: "w1"); let nav = NavSpy()
    await ActivityNewContainer.Model(lessonId: "L", actions: spy.actions, navigator: nav).selectWrite()
    XCTAssertEqual(spy.created?.kind, "write"); XCTAssertEqual(spy.created?.title, "Write")
    guard case .write(let w) = spy.created!.document.renderable else { return XCTFail() }
    XCTAssertTrue(w.isEmpty); XCTAssertTrue(w.responseRequired)
    XCTAssertEqual(nav.replaced, .activitiesEditor(activityId: "w1"))
    XCTAssertEqual(nav.pushed, [.writeEditor(activityId: "w1")])
}
```

- `testSelectWriteRetriesOnceOnNotDraft` (D4)

```swift
func testSelectWriteRetriesOnceOnNotDraft() async {
    let spy = ActionsSpy(createdId: "w1", failFirstCreateWith: .notDraft)
    await ActivityNewContainer.Model(lessonId: "L", actions: spy.actions, navigator: NavSpy()).selectWrite()
    XCTAssertEqual(spy.createCalls, 2)
}
```

- `testDoubleTapCreatesOneWrite` (D21)

```swift
func testDoubleTapCreatesOneWrite() async {
    let spy = ActionsSpy(createdId: "w1", createDelay: .milliseconds(50))
    let model = ActivityNewContainer.Model(lessonId: "L", actions: spy.actions, navigator: NavSpy())
    async let a: Void = model.selectWrite(); async let b: Void = model.selectWrite(); async let c: Void = model.selectText()
    _ = await (a, b, c)
    XCTAssertEqual(spy.createCalls, 1)
}
```

- `testGridPickWriteCreatesAndOpensTheEditor` (D4)

```swift
func testGridPickWriteCreatesAndOpensTheEditor() async {
    let model = editorModelOnTypeGrid()   // the file's seed for the in-place grid
    await model.pickType(ActivityTypeGrid.ActivityType.write.rawValue, app: app)
    XCTAssertEqual(createdKinds, ["write"]); XCTAssertEqual(pushed.last, .writeEditor(activityId: model.activityId))
}
```

(Use the spies, delays and seeds `ActivityNewContainerTests.swift` and `ActivitiesEditorContainerTests.swift` already have for `selectPoll`; the names above stand for them.)

- [ ] **Step 1: Write the listed tests and update the existing case**
- [ ] **Step 2: Run the iphone-xctest suite for both classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(write-activity): Write tile creates a write`

### Task 11: The write page in the lesson editor
App: iphone
Phase: 4
Recipe: /push-page
Decisions: D3, D15

Repoints carried here (SPEC R2): `ActivitiesEditorContainer.swift:1122` (a write fell to `readOnly`) and `ActivitiesEditorMapper.swift:174-178`.

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/WriteActivityMapper.swift` — `WriteContent` → `WriteActivityScreen.State`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:94-95,174-178` — `isWrite(_:)`; a write maps to `canvasContent "write"`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:185,196-215,306-314,1066-1133` — `CanvasContent.write`; supply the write page through the Task 7 slot; `openWriteEditor` wired to its tap
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityEntry.swift:18` — `write` is openable
- Test: `iphone/MakeReadyCaptureTests/WriteActivityMapperTests.swift` (new), `ActivitiesEditorMapperTests.swift`, `ActivityEntryTests.swift` (existing cases at :20,55 change)

**Interfaces:**
- Consumes: the slot names in `.builder/write-activity/d2m-api.md` (Task 7); `.write(WriteContent)` (Task 8); `openWriteEditor()` (Task 10)
- Produces: `WriteActivityMapper.state(_ content: WriteContent) -> WriteActivityScreen.State`; `ActivitiesEditorMapper.isWrite(_ document: ActivityDocument) -> Bool`; `ActivitiesEditorContainer.writeContent(of:) -> WriteContent`

**Behaviour:**
- `WriteActivityMapper.state` passes the **trimmed** title and trimmed description, so a whitespace-only title shows the zero state (the screen tests `isEmpty`) (D3)
- a write slide maps to `canvasContent "write"` and `CanvasContent.write`, never `.readOnly` and never `"poll"` (D3, D15)
- the write page reads the stored activity (`AppState.shared.activities[activityId]?.document`, falling back to the model's document) so a save from `write-editor` shows on return; it wraps `WriteActivityScreen` in a `ScrollView`, and a tap anywhere on the page calls `openWriteEditor()` (`.contentShape(Rectangle())` + `.onTapGesture`), copying the poll page at `ActivitiesEditorContainer.swift:196-209` (D3)
- the page draws the screen's own ground and ignores `document.background.color` (D3)
- `ActivityEntry.isOpenable("write")` is true; `destination(for:"write")` opens `.activitiesEditor` (D3)

**Tests:**
- `testWriteActivityStateTrimsTitle` (D3)

```swift
func testWriteActivityStateTrimsTitle() {
    XCTAssertEqual(WriteActivityMapper.state(WriteContent(title: "  T ", description: " D ", responseRequired: true)).title, "T")
    XCTAssertEqual(WriteActivityMapper.state(WriteContent(title: "  T ", description: " D ", responseRequired: true)).description, "D")
    XCTAssertEqual(WriteActivityMapper.state(WriteContent(title: "   ", description: "", responseRequired: true)).title, "")
}
```

- `testWriteSlideMapsToWriteCanvas` (D3, D15)

```swift
func testWriteSlideMapsToWriteCanvas() {
    let state = ActivitiesEditorMapper.state(/* the file's seed with one write activity */)
    XCTAssertEqual(state.canvasContent, "write")
    XCTAssertTrue(ActivitiesEditorMapper.isWrite(writeDocument)); XCTAssertFalse(ActivitiesEditorMapper.isPoll(writeDocument))
}
```

- `testWriteIsOpenable` (D3) — replaces the expectations at `ActivityEntryTests.swift:20,55`

```swift
func testWriteIsOpenable() {
    XCTAssertTrue(ActivityEntry.isOpenable("write"))
    XCTAssertEqual(ActivityEntry.destination(for: "write", activityId: "w"), .open(.activitiesEditor(activityId: "w")))
}
```

- [ ] **Step 1: Write the listed tests and update the existing cases**
- [ ] **Step 2: Run the iphone-xctest suite for the three classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(write-activity): write page in the lesson editor`

### Task 12: The write page in the viewer
App: iphone
Phase: 5
Recipe: /push-page
Decisions: D3, D16

Repoint carried here (SPEC R1, container side): the viewer's canvas `write` page (`ActivityViewerMapper.swift:311`), now hosted.

**Files:**
- Modify: `iphone/MakeReady/UI2/Viewer/ActivityViewerContainer.swift:52,251-256` — supply the player's write slot (Task 7 names) with `WriteActivityScreen`, read-only
- Test: `iphone/MakeReadyCaptureTests/ActivityViewerContainerTests.swift` (or the file that tests `pollPage`)

**Interfaces:**
- Consumes: the player slot name in `.builder/write-activity/d2m-api.md` (Task 7); `ActivityViewerMapper.write(at:in:)` (Task 8); `WriteActivityMapper.state` (Task 11)
- Produces: `ActivityViewerContainer.Model.writePage(_ index: Int, topInset: CGFloat) -> AnyView` (beside `pollPage`); `hasWritePage(at index: Int) -> Bool` — true when `ActivityViewerMapper.write(at:in:)` finds a write there (the test seam)

**Behaviour:**
- the viewer / leader preview renders a write page as `WriteActivityScreen(state: WriteActivityMapper.state(content))` with no `onEdit`, top-inset as `pollPage` does (D16)
- an index that is not a write page returns `AnyView(EmptyView())` (D16)
- the zero state's "Tap to edit" stays as d2m draws it (SPEC F6, accepted)

**Tests:**
- `testWritePageIsHostedAtItsIndexOnly` (D16)

```swift
func testWritePageIsHostedAtItsIndexOnly() {
    let model = viewerModel(payload: payloadWith([textDocument, writeDocument(title: "T")]))   // the file's seed
    XCTAssertTrue(model.hasWritePage(at: 1))
    XCTAssertFalse(model.hasWritePage(at: 0))
}
```

(Expose whatever small seam lets the test tell a hosted page from `EmptyView` — e.g. route `writePage` through `ActivityViewerMapper.write(at:in:)` and assert on that; the point is "write at its index, nothing elsewhere".)

- [ ] **Step 1: Write the listed test**
- [ ] **Step 2: Run the iphone-xctest suite for the class, watch it fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(write-activity): write page in the viewer`

### Task 13: The write rail chip and the answered-write delete confirm
App: iphone
Phase: 5
Recipe: /present-overlay
Decisions: D3, D7, D19

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:21,24-49,68-73,95-111` — `Kind.write`, `renderWrite`, `key(for:)` and `seed` cover writes; `renderVersion` stays 5
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitySlideMenu.swift:30-38` — `deleteConfirm(for:)` covers an answered write
- Test: `iphone/MakeReadyCaptureTests/ActivityThumbnailTests.swift`, `ActivitySlideMenuTests.swift`

**Interfaces:**
- Consumes: `.write(WriteContent)` (Task 8); `WriteActivityMapper.state` (Task 11); `ActivitySummary.responseCount`
- Produces: `ActivityThumbnail.Kind.write`; `ActivityThumbnail.renderWrite(_ content: WriteContent) -> UIImage?`

**Behaviour:**
- `kind(for:)` returns `.write` for a `.write` document; `key(for:)` returns a non-empty key for it (D19)
- `renderWrite` draws `WriteActivityScreen(state: WriteActivityMapper.state(content))` at the slide's size on one solid `Token.backgroundAlt` ground, exactly as `renderPoll`; the zero state for an empty title (D3, D19)
- `renderVersion` stays 5: writes keyed to "" before, so no cached write slide exists (D19)
- `deleteConfirm(for:)`: a `write` summary with `responseCount > 0` → title `deleteConfirmTitle`, message "N members wrote a response. Deleting it removes their responses." (1 → "1 member wrote a response. Deleting it removes their responses."), action "Delete" destructive; the poll copy is unchanged; anything else keeps the plain confirm (D7)
- the confirm stays a plain builder; no new overlay route (D7)

**Tests:**
- `testWriteSlideKindAndKey` (D19)

```swift
func testWriteSlideKindAndKey() {
    XCTAssertEqual(ActivityThumbnail.kind(for: writeSummary(title: "T")), .write)
    XCTAssertFalse(ActivityThumbnail.key(for: writeSummary(title: "T")).isEmpty)
    XCTAssertEqual(ActivityThumbnail.renderVersion, 5)
}
```

- `testWriteSlideRenders` (D3, D19)

```swift
@MainActor func testWriteSlideRenders() {
    XCTAssertNotNil(ActivityThumbnail.renderWrite(WriteContent(title: "T", description: "D", responseRequired: true)))
    XCTAssertNotNil(ActivityThumbnail.renderWrite(.empty))
}
```

- `testAnsweredWriteConfirmNamesTheCount` (D7)

```swift
func testAnsweredWriteConfirmNamesTheCount() {
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: writeSummary(responseCount: 14)).message, "14 members wrote a response. Deleting it removes their responses.")
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: writeSummary(responseCount: 1)).message, "1 member wrote a response. Deleting it removes their responses.")
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: writeSummary(responseCount: 14)).action.label, "Delete")
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: writeSummary(responseCount: 0)).message, ActivitySlideMenu.deleteConfirmMessage)
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 2)).message, "2 members answered this poll. Deleting it removes their answers.")
}
```

(Use the summary seeds the two test files already have; the names above stand for them.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the iphone-xctest suite for both classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(write-activity): write rail chip and answered-write delete confirm`

### Task 14: Retire the canvas write paths and sweep
App: iphone
Phase: 5
Recipe: REFERENCE §Prototype mode (repoint + retire, residual sweep)
Decisions: D3, D15, D16

**Files:**
- Modify: any container file under `iphone/MakeReady/` still drawing a write as a canvas text object or a `readOnly` page — found by the sweep below
- Test: `iphone/MakeReadyCaptureTests/ActivityViewerMapperTests.swift`, `ActivitiesEditorMapperTests.swift` — the guard cases below

**Interfaces:**
- Consumes: everything Tasks 8–13 produced
- Produces: none

**Behaviour:**
- R1 (container side), R2, R3 are repointed by Tasks 8, 10, 11 and 12; this task proves none of the old paths remain in `iphone/MakeReady/` (`MakeReadyUI/` is d2m's and frozen — leave it) (D15, D16)
- re-grep, each to **zero hits** in `iphone/MakeReady/`: `write.prompt.` used as a `TextObject` (e.g. `write.prompt.transform`, `appendObject(write.prompt`), `"content", "prompt"]` read for a write page's object, `unavailableTypes = ["youtube", "write"]`, and a `write` kind falling to `.readOnly` (D3, D16)
- any behavioural test that guarded the old canvas-write surface is **ported** to the hosted page (asserting `pageKinds == ["write"]` / `canvasContent == "write"`), never deleted (prototype mode)
- the retirement is its own commit, separate from any port (prototype mode)

**Tests:**
- `testNoWriteFallsToReadOnly` (D3)

```swift
func testNoWriteFallsToReadOnly() {
    for doc in [writeDocument(title: ""), writeDocument(title: "T"), legacyWriteDocument()] {
        XCTAssertEqual(ActivitiesEditorMapper.state(/* seed with doc */).canvasContent, "write")
    }
}
```

- `testLegacyWriteIsHostedInTheViewer` (D16)

```swift
func testLegacyWriteIsHostedInTheViewer() {
    let payload = payloadWith(legacyWriteDocument())
    XCTAssertEqual(ActivityViewerMapper.state(payload).pageKinds, ["write"])
    XCTAssertEqual(ActivityViewerMapper.write(at: 0, in: payload)?.title, "Title\nHelp")
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the iphone-xctest suite for both classes** — they pass if Tasks 8–11 landed; a failure names a path still to retire
- [ ] **Step 3: Run the greps above from the repo root over `iphone/MakeReady/`; remove each remaining hit** (dead helpers that only served the canvas write page, e.g. a write branch in `contentExtent`), and record the zero-hit greps in your report
- [ ] **Step 4: Run the full iphone-xctest suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `refactor(write-activity): retire the canvas write paths`
