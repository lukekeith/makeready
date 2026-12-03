# poll-activity — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Leaders on iPhone add a Poll activity to a lesson, write it on one screen and save it; the server stores poll documents and member picks, locks answered polls, refuses to publish unfinished ones, and serves the submit and summary endpoints the later member and results features will use.

**Architecture:** A poll is a `ContentActivity` of kind `poll` whose document envelope carries `{type:'poll', prompt, description, options, multiple, responseRequired, showResults}`. A new `poll_responses` table keyed by `activityKey` drives `responseCount` (one grouped count per payload), the edit/publish lock and a new thin `routes/polls.ts` over `services/poll.service.ts`. The iPhone hosts the d2m-built `PollActivityScreen` in a poll page slot d2m adds to `ActivitiesEditorScreen`, and pushes `PollEditorScreen` through a new container.

**Tech Stack:** server — Express + Prisma (schema YAML → Atlas migration) + zod + vitest/supertest. iphone — Swift/SwiftUI, `@Observable` + Actions, `ActivityDocument` raw-JSON model, XCTest in `MakeReadyCaptureTests`, d2m via the `d2m-channel` MCP server.

**Spec:** `docs/features/poll-activity/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(poll-activity): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–3 | `poll_responses` exists; poll documents validate per D13; every serialized poll carries `responseCount`; answered polls refuse edits and their delete removes the answers |
| 2 | server | 4–6 | Publish refuses unfinished and changed-under-answers polls; the submit and summary endpoints work; fixtures seed the three polls; the contract freezes |
| 3 | iphone | 7–9 | d2m has added the editor's poll page slot; the app decodes polls, `responseCount` and `POLL_LOCKED`; both pickers create a poll |
| 4 | iphone | 10–12 | The poll page shows in the lesson editor and viewer, `poll-editor` loads, saves and locks, and the slide menu and rail chip handle polls |

---

### Task 1: `PollResponse` table and its migration
App: server
Phase: 1
Recipe: /api
Decisions: D3

**Files:**
- Modify: `server/schema/schema.yaml` — add model `PollResponse` (pattern: `ActivityProgress` at :2965) and the back-relations on `Member` (~:664) and `ScheduledLesson`
- Create (generated, never hand-edited): `server/atlas/migrations/<timestamp>_poll_responses.sql` plus the regenerated `prisma/schema.prisma` and `atlas.sum`
- Test: `server/test/poll-responses-migration.test.ts` — the table and its constraints exist

**Interfaces:**
- Produces: Prisma model `PollResponse` (`prisma.pollResponse`), fields `id`, `memberId`, `scheduledLessonId`, `activityKey`, `optionId`, `createdAt`; table `poll_responses`

**Behaviour:**
- fields: `id` uuid primary default uuid(); `memberId` → Member, onDelete Cascade; `scheduledLessonId` → ScheduledLesson, onDelete Cascade; `activityKey` string; `optionId` string; `createdAt` datetime default now() (SC1, D3)
- unique (memberId, scheduledLessonId, activityKey, optionId); index (activityKey, scheduledLessonId) (SC1)
- the migration comes from `npm run schema:diff` only; `npm run schema:validate` passes (global constraint)

**Pattern:**
- `server/test/group-cover-columns-migration.test.ts` — how a migration test asserts columns against the leased DB

**Tests:**
- `poll_responses has its columns, unique key and index` — information_schema / pg_indexes read

```ts
it('poll_responses has its columns, unique key and index', async () => {
  const cols = await prisma.$queryRaw<{ column_name: string }[]>`SELECT column_name FROM information_schema.columns WHERE table_name = 'poll_responses'`
  expect(cols.map(c => c.column_name).sort()).toEqual(['activityKey', 'createdAt', 'id', 'memberId', 'optionId', 'scheduledLessonId'].sort())
  const idx = await prisma.$queryRaw<{ indexdef: string }[]>`SELECT indexdef FROM pg_indexes WHERE tablename = 'poll_responses'`
  expect(idx.some(i => /UNIQUE/.test(i.indexdef) && /"memberId".*"scheduledLessonId".*"activityKey".*"optionId"/.test(i.indexdef))).toBe(true)
  expect(idx.some(i => !/UNIQUE/.test(i.indexdef) && /"activityKey".*"scheduledLessonId"/.test(i.indexdef))).toBe(true)
})
```

- `a second identical pick is refused` — the unique key holds

```ts
it('a second identical pick is refused', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const row = { memberId: s.memberId, scheduledLessonId: s.scheduledLessonIds[0], activityKey: 'k1', optionId: 'o1' }
  await prisma.pollResponse.create({ data: row })
  await expect(prisma.pollResponse.create({ data: row })).rejects.toThrow()
})
```

- [ ] **Step 1: Write the listed tests** in `server/test/poll-responses-migration.test.ts` (world from `createContentWorld`, torn down with `destroyContentWorld`)
- [ ] **Step 2: Run `cd server && npx vitest run test/poll-responses-migration.test.ts`, watch them fail** — relation does not exist
- [ ] **Step 3: Add the model to `schema.yaml`, run `npm run schema:diff`, then `npm run schema:validate`**
- [ ] **Step 4: Run the test again, watch it pass**; `npx tsc --noEmit` in `server/`
- [ ] **Step 5: Commit** — `feat(poll-activity): poll_responses table`

### Task 2: Poll document schema, `documentText` and the new error codes
App: server
Phase: 1
Recipe: /api
Decisions: D6, D13, D19

**Files:**
- Modify: `server/src/services/activity-document.ts:203-210` — the `poll` content schema; `:310-316` `documentText`
- Modify: `server/src/services/content-errors.ts:8-30` — codes and `details`
- Test: `server/src/services/__tests__/activity-document.test.ts` — poll cases (beside :223-239)
- Test: `server/test/content-errors.test.ts` — `details` in the body

**Interfaces:**
- Produces: `ContentErrorCode` gains `'POLL_LOCKED' | 'POLL_INCOMPLETE' | 'FORBIDDEN'`; `ContentError` constructor takes an optional fourth argument `details` (a plain object) that `sendContentError` spreads into the body after `success`, `error`, `code`
- Produces: `documentText` returns, for a poll, the question, the description and every option label, newline-joined (D19b)

**Behaviour:**
- poll `content`: `type:'poll'`; `prompt: {text: string ≤300}` passthrough (replaces `textObject`); `description: {text: string ≤1000}` optional; `options`: array of at most 6 `{id: string, label: string ≤120 after trim}` passthrough; `multiple`, `responseRequired`, `showResults` booleans, each optional; object passthrough kept (D13)
- labels are trimmed before the length check; an empty prompt and zero options are valid (an empty poll is a legal draft, D6, D13)
- the envelope schema at :217-260 is unchanged; a poll still needs `schemaVersion`, `kind`, `background`, `chrome`, `fallback` (D13)
- `sendContentError` body: `{ success:false, error, code, ...details }` (SC6)

**Tests:**
- add to `activity-document.test.ts`, with this fixture:

```ts
const POLL = (content: object) => ({
  schemaVersion: 1, kind: 'poll', background: { color: '#0E4A4D' }, chrome: { topAction: 'none' },
  fallback: { title: 'Poll', body: '' },
  content: { type: 'poll', prompt: { text: '' }, options: [], multiple: false, responseRequired: true, showResults: true, ...content },
})
```

- `an empty poll is valid` (D13)

```ts
it('an empty poll is valid', () => { expect(parseActivityDocument('poll', POLL({})).success).toBe(true) })
```

- `a filled poll with description is valid; prompt needs no canvas styling` (D13)

```ts
it('a filled poll with description is valid', () => {
  const doc = POLL({ prompt: { text: 'Which passage?' }, description: { text: 'Pick one' }, options: [{ id: 'a', label: 'John 1' }, { id: 'b', label: 'John 3' }] })
  expect(parseActivityDocument('poll', doc).success).toBe(true)
})
```

- `seven options, a 301-char prompt, a 121-char label or a 1001-char description are refused` (D13)

```ts
it.each([
  ['options', { options: Array.from({ length: 7 }, (_, i) => ({ id: `${i}`, label: `a${i}` })) }],
  ['prompt', { prompt: { text: 'x'.repeat(301) } }],
  ['label', { options: [{ id: 'a', label: 'x'.repeat(121) }] }],
  ['description', { description: { text: 'x'.repeat(1001) } }],
])('refuses an over-long %s', (_n, content) => { expect(parseActivityDocument('poll', POLL(content)).success).toBe(false) })
```

- `documentText of a poll lists question, description and labels` (D19b)

```ts
it('documentText of a poll lists question, description and labels', () => {
  const doc = POLL({ prompt: { text: 'Q' }, description: { text: 'D' }, options: [{ id: 'a', label: 'A' }, { id: 'b', label: 'B' }] })
  expect(documentText(doc)).toBe('Q\nD\nA\nB')
})
```

- add to `content-errors.test.ts`: `details are spread into the error body` (SC6)

```ts
it('details are spread into the error body', () => {
  const res = mockRes()
  sendContentError(res, new ContentError(422, 'POLL_INCOMPLETE', 'msg', { lessons: [{ lessonId: 'l', title: 't' }] }))
  expect(res.statusCode).toBe(422)
  expect(res.body).toEqual({ success: false, error: 'msg', code: 'POLL_INCOMPLETE', lessons: [{ lessonId: 'l', title: 't' }] })
})
```

(Use the file's existing names for the parse entry point and response double; the names above stand for them.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/activity-document.test.ts test/content-errors.test.ts`, watch them fail**
- [ ] **Step 3: Change the poll schema, `documentText`, `ContentErrorCode`, `ContentError` and `sendContentError` to the Behaviour**
- [ ] **Step 4: Run the same command, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(poll-activity): poll document schema and error codes`

### Task 3: `responseCount`, the edit lock and the delete cascade
App: server
Phase: 1
Recipe: /api
Decisions: D1, D10, D14

**Files:**
- Create: `server/src/services/poll-responses.ts` — the grouped count
- Modify: `server/src/services/lesson-version.service.ts:75-95,201-203,251-286` — serialize with counts; replace lock; delete cascade; reorder returns serialized rows
- Modify: `server/src/routes/lesson-versions.ts:35-45` — the reorder route sends what the service returns
- Modify: `server/src/services/program-lessons.service.ts:26-28,67-77` — summaries carry `responseCount` (SC7)
- Test: `server/test/poll-lock.test.ts` — request tests for all of the above

**Interfaces:**
- Produces: `pollResponseCounts` — takes a db/tx client and a list of activity keys, returns a Map from key to count (one `groupBy` on `activityKey`; missing keys count 0)
- Produces: `serializeContentActivity(a, responseCount?)` and `serializeActivitySummary(a, responseCount?)` — add `responseCount` only when `a.kind === 'poll'` (D14)
- Produces: `reorderActivities` resolves to the serialized activities (with counts), so the route no longer maps rows

**Behaviour:**
- `payloadFor`, `activityResult`, `reorderActivities` and `lessonPayloads` each call `pollResponseCounts` once with the poll keys of their rows, never once per row (D14)
- other kinds carry no `responseCount` key at all (D14)
- `replaceActivity`: after `lockedActivity`, a `poll` whose key has ≥1 `PollResponse` → `ContentError(409, 'POLL_LOCKED', "Members have answered this poll, so it can't be changed.")`; nothing is written (D1)
- the lock counts responses by `activityKey` across every version, program draft and enrollment copy alike (D1)
- `deleteActivity`: in the same transaction, `pollResponse.deleteMany({ where: { activityKey } })` for a poll before deleting the row (D10)

**Tests:** (world from `createContentWorld`, an enrollment from `seedEnrolledProgram`, responses inserted with `prisma.pollResponse.create`; `POLL` fixture as in Task 2's test, copied)

- `a new poll answers responseCount 0` (D14)

```ts
it('a new poll answers responseCount 0', async () => {
  const c = await post(w, w.draftVersionId, { kind: 'poll', title: 'Poll', document: POLL({}) })
  expect(c.status).toBe(201)
  expect(c.body.activity.responseCount).toBe(0)
})
```

- `draft GET, version GET, reorder and the program read carry the count; text activities carry none` (D14)

```ts
it('every read carries the poll count', async () => {
  await answer(pollKey, 3) // three members' rows for this key
  const draft = await request(app).get(`/api/lessons/${lessonId}/draft`).set('Authorization', auth(w))
  const poll = draft.body.activities.find((a: any) => a.kind === 'poll')
  expect(poll.responseCount).toBe(3)
  expect(draft.body.activities.find((a: any) => a.kind === 'text')).not.toHaveProperty('responseCount')
  const ver = await request(app).get(`/api/lesson-versions/${draftId}`).set('Authorization', auth(w))
  expect(ver.body.activities.find((a: any) => a.kind === 'poll').responseCount).toBe(3)
  const ord = await order(w, draftId, [...ids].reverse())
  expect(ord.body.activities.find((a: any) => a.kind === 'poll').responseCount).toBe(3)
  const prog = await request(app).get(`/api/programs/${w.programId}`).set('Authorization', auth(w))
  const summary = prog.body.program.lessons.flatMap((l: any) => l.activities).find((a: any) => a.kind === 'poll')
  expect(summary.responseCount).toBe(3)
})
```

- `replacing an answered poll is 409 POLL_LOCKED and changes nothing` (D1)

```ts
it('replacing an answered poll is 409 POLL_LOCKED', async () => {
  await answer(pollKey, 1)
  const before = await prisma.contentActivity.findUnique({ where: { id: pollId } })
  const r = await put(w, pollId, { document: POLL({ prompt: { text: 'changed' } }) })
  expect(r.status).toBe(409); expect(r.body.code).toBe('POLL_LOCKED')
  expect((await prisma.contentActivity.findUnique({ where: { id: pollId } }))!.document).toEqual(before!.document)
})
```

- `an unanswered poll still saves` (D1)

```ts
it('an unanswered poll still saves', async () => {
  const r = await put(w, freshPollId, { document: POLL({ prompt: { text: 'Q' } }) })
  expect(r.status).toBe(200); expect(r.body.activity.responseCount).toBe(0)
})
```

- `deleting an answered poll removes its responses` (D10)

```ts
it('deleting an answered poll removes its responses', async () => {
  await answer(pollKey, 2)
  expect((await del(w, pollId)).status).toBe(200)
  expect(await prisma.pollResponse.count({ where: { activityKey: pollKey } })).toBe(0)
})
```

(Read the program-read response shape from `test/` before asserting `prog.body…`; adjust the path to it, not the expectation.)

- [ ] **Step 1: Write the listed tests** in `server/test/poll-lock.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/poll-lock.test.ts`, watch them fail**
- [ ] **Step 3: Write `pollResponseCounts`, then the serializer, lock, cascade and reorder changes to the Behaviour**
- [ ] **Step 4: Run it plus `test/content-activities-write.test.ts test/lesson-versions-read.test.ts`, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(poll-activity): responseCount, poll edit lock and delete cascade`

### Task 4: Publish refuses unfinished polls and changed answered polls
App: server
Phase: 2
Recipe: /api
Decisions: D1, D6

**Files:**
- Modify: `server/src/services/program-publish.service.ts:30-80` — the blocker check, called inside `publishProgram`
- Modify: `server/src/routes/programs.ts:752-795` — the PATCH toggle checks before flipping
- Test: `server/test/program-publish-polls.test.ts`

**Interfaces:**
- Consumes: `ContentError` with `details`, codes `POLL_INCOMPLETE`, `POLL_LOCKED` (Task 2); `prisma.pollResponse` (Task 1)
- Produces: `assertPublishable` — takes a db/tx client and a program id, resolves when nothing blocks, throws the 422 or 409 `ContentError` below otherwise

**Behaviour:**
- a draft (`enrollmentId: null, status: 'DRAFT'`) `poll` is incomplete when its trimmed `content.prompt.text` is empty or it has fewer than 2 options whose trimmed label is non-empty (D6)
- any incomplete → `ContentError(422, 'POLL_INCOMPLETE', <message>, { lessons })`, lessons in lesson position order, each `{ lessonId, title }` with title = the draft version's `title`, or "Untitled lesson" when null (D6)
- else, a draft `poll` whose key has ≥1 `PollResponse` and whose `document.content` is not deep-equal (`isDeepStrictEqual`) to the `content` of the activity with the same key in the lesson's latest PUBLISHED program version → `ContentError(409, 'POLL_LOCKED', <locked message>, { lessons })`; a key absent from that version does not block (D1)
- `publishProgram` calls `assertPublishable(tx, programId)` right after the program lock and auth check, so nothing is published (D6)
- `PATCH /programs/:id` with `isPublished` false→true calls `assertPublishable(prisma, id)` before any write; a `ContentError` goes out through `sendContentError` and `isPublished` stays false; the later swallowed `publishProgram` call is unchanged (D6)
- `POST /programs` created published is untouched (D6)

Exact copy:

```text
POLL_INCOMPLETE: Finish the poll in <title>[, <title>…]: add a question and at least 2 answers.
POLL_LOCKED:     Members have answered the poll in <title>[, <title>…], so its question and answers can't change.
```

(titles joined with ", ")

**Tests:** (seed polls by writing draft `contentActivity` rows directly or through the create route; `POLL` fixture copied)

- `POST publish with an empty poll is 422 naming the lesson; nothing publishes` (D6)

```ts
it('POST publish with an empty poll is 422', async () => {
  const r = await request(app).post(`/api/programs/${w.programId}/publish`).set('Authorization', auth(w)).send({})
  expect(r.status).toBe(422)
  expect(r.body).toMatchObject({ success: false, code: 'POLL_INCOMPLETE', lessons: [{ lessonId, title: 'Day one' }] })
  expect(r.body.error).toBe('Finish the poll in Day one: add a question and at least 2 answers.')
  expect(await prisma.lessonVersion.count({ where: { id: draftId, status: 'DRAFT' } })).toBe(1)
})
```

- `a poll with one non-empty answer is incomplete` (D6)

```ts
it('one real answer is incomplete', async () => {
  await setPoll(draftPollId, { prompt: { text: 'Q' }, options: [{ id: 'a', label: 'A' }, { id: 'b', label: '  ' }] })
  expect((await publish()).status).toBe(422)
})
```

- `a complete poll publishes` (D6)

```ts
it('a complete poll publishes', async () => {
  await setPoll(draftPollId, { prompt: { text: 'Q' }, options: [{ id: 'a', label: 'A' }, { id: 'b', label: 'B' }] })
  expect((await publish()).status).toBe(200)
})
```

- `the PATCH toggle answers 422 and leaves isPublished false` (D6)

```ts
it('the PATCH toggle refuses an incomplete poll', async () => {
  await prisma.studyProgram.update({ where: { id: w.programId }, data: { isPublished: false } })
  const r = await request(app).patch(`/api/programs/${w.programId}`).set('Authorization', auth(w)).send({ isPublished: true })
  expect(r.status).toBe(422); expect(r.body.code).toBe('POLL_INCOMPLETE')
  expect((await prisma.studyProgram.findUnique({ where: { id: w.programId } }))!.isPublished).toBe(false)
})
```

- `an answered poll whose draft content differs from the published one is 409 POLL_LOCKED` (D1)

```ts
it('an answered poll changed in the draft blocks publish', async () => {
  // published version holds key K with prompt 'Q'; the draft copy of K says 'Q2'; one PollResponse on K
  const r = await publish()
  expect(r.status).toBe(409); expect(r.body.code).toBe('POLL_LOCKED')
  expect(r.body.lessons).toEqual([{ lessonId, title: 'Day one' }])
})
```

- `an answered poll unchanged in the draft publishes` (D1)

```ts
it('an answered unchanged poll publishes', async () => { expect((await publish()).status).toBe(200) })
```

- [ ] **Step 1: Write the listed tests** in `server/test/program-publish-polls.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/program-publish-polls.test.ts`, watch them fail**
- [ ] **Step 3: Write `assertPublishable` and call it from `publishProgram` and the PATCH route to the Behaviour**
- [ ] **Step 4: Run it plus `test/program-publish.test.ts`, watch them pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(poll-activity): publish refuses unfinished and changed answered polls`

### Task 5: Submit and summary endpoints
App: server
Phase: 2
Recipe: /api
Decisions: D2, D4, D11, D15, D17

**Files:**
- Create: `server/src/services/poll.service.ts` — submit and summary logic
- Create: `server/src/routes/polls.ts` — two thin handlers, strict zod
- Modify: `server/src/index.ts:473-474` — `app.use('/api/polls', pollRoutes)`
- Test: `server/test/polls.test.ts`

**Interfaces:**
- Consumes: `prisma.pollResponse` (Task 1); `ContentError` codes incl. `FORBIDDEN` (Task 2); `requireMemberAuth` (`middleware/auth.ts:58`, sets `req.member`); `enrollmentManageFilter` (`services/permission.ts:372`)
- Produces: `submitPollResponse` — takes memberId, activityKey and `{ scheduledLessonId, optionIds }`, returns `{ optionIds }`; `getPollSummary` — takes an actor (`{ userId }` or `{ memberId }`), activityKey and enrollmentId, returns the summary below

The frozen contract rows this task produces (SPEC §Contract, verbatim):

```text
PUT /api/polls/:activityKey/response   member session (requireMemberAuth)
  body {scheduledLessonId, optionIds: string[]}  → 200 {optionIds}   errors 400 VALIDATION · 404 NOT_FOUND (D15)
GET /api/polls/:activityKey/summary?enrollmentId=   leader session (full, D4, D17) · member session (counts only if showResults, D17)
  → {count, options:[{id,label,count,members?:[{id,name}]}], notAnswered?:[{id,name}]}   errors 403 · 404
```

**Behaviour:**
- submit body zod: `{ scheduledLessonId: string, optionIds: string[] min 1 }` strict (D15)
- submit 404 `NOT_FOUND` when: the scheduled lesson does not exist; the member is not a `GroupMember` of its enrollment's group; or its `currentVersion` holds no activity with this key of kind `poll` (D15)
- submit 400 `VALIDATION` when an id is not among that version's poll `options[].id`, ids repeat, or `multiple` is not true and more than one id is sent (D15)
- submit runs in one transaction: `SELECT pg_advisory_xact_lock(hashtext(memberId || scheduledLessonId || activityKey))`, then `deleteMany` the member's rows for (scheduledLessonId, activityKey), then one row per option id; latest answer wins (D11, D15)
- summary needs `enrollmentId` (zod, 400 when missing) (D17)
- leader actor: the enrollment must match `enrollmentManageFilter(userId)` and some scheduled lesson of it must have a `currentVersion` holding the key; else 404 (D17)
- member actor: must be a `GroupMember` of the enrollment's group (else 404) and the poll's `showResults` must not be false (else 403 `FORBIDDEN` "Results are hidden for this poll.") (D4, D17)
- options and labels come from the poll in the newest `currentVersion` among the enrollment's scheduled lessons holding the key; `count` = distinct members with ≥1 row for the key in this enrollment; option `count` = rows with that option id (D4)
- leader only: each option carries `members` `[{id, name}]` and the body carries `notAnswered` — group members with no row; `name` = firstName + " " + lastName, trimmed, or the phone number when both are null. Members never get `members` or `notAnswered` (D4)
- the summary route accepts either auth: a leader session/bearer as `requireAuth` reads it, else `req.session.memberId` through `requireMemberAuth`; neither → 401 (D17)

**Tests:** (`seedEnrolledProgram(w, { lessons: 1 })`, its version given a poll activity with options a, b, c; the member joined to the group as `GroupMember`; the member session made the way existing member tests do — find one with `grep -rn "memberId" test/helpers`)

- `single-choice submit stores one pick and re-submit replaces it` (D11)

```ts
it('re-submit replaces the pick', async () => {
  expect((await submit(['a'])).body).toEqual({ optionIds: ['a'] })
  await submit(['b'])
  const rows = await prisma.pollResponse.findMany({ where: { memberId: s.memberId, activityKey: key } })
  expect(rows.map(r => r.optionId)).toEqual(['b'])
})
```

- `two ids on a single-choice poll, or an unknown id, are 400` (D15)

```ts
it('refuses bad option ids', async () => {
  expect((await submit(['a', 'b'])).status).toBe(400)
  expect((await submit(['zzz'])).status).toBe(400)
})
```

- `a multiple-choice poll stores every pick` (D15)

```ts
it('multiple stores every pick', async () => {
  await makeMultiple(true)
  await submit(['a', 'c'])
  expect(await prisma.pollResponse.count({ where: { memberId: s.memberId, activityKey: key } })).toBe(2)
})
```

- `a member outside the group gets 404` (D15)

```ts
it('a non-member gets 404', async () => { expect((await submitAs(stranger, ['a'])).status).toBe(404) })
```

- `concurrent re-submits leave one pick on a single-choice poll` (D15)

```ts
it('concurrent submits leave one pick', async () => {
  await Promise.all([submit(['a']), submit(['b']), submit(['c']), submit(['a'])])
  expect(await prisma.pollResponse.count({ where: { memberId: s.memberId, activityKey: key } })).toBe(1)
})
```

- `the leader summary names members and the not-answered` (D4)

```ts
it('leader summary has names', async () => {
  await submit(['b'])
  const r = await summaryAsLeader(w.leader)
  expect(r.status).toBe(200)
  expect(r.body.count).toBe(1)
  expect(r.body.options.find((o: any) => o.id === 'b')).toMatchObject({ label: 'B', count: 1, members: [{ id: s.memberId }] })
  expect(r.body.notAnswered).toEqual(expect.any(Array))
})
```

- `a leader who cannot manage the enrollment gets 404` (D17)

```ts
it('another group leader gets 404', async () => { expect((await summaryAsLeader(otherLeader)).status).toBe(404) })
```

- `a member sees counts only when showResults is on, else 403` (D4, D17)

```ts
it('member summary: counts or 403', async () => {
  const on = await summaryAsMember()
  expect(on.status).toBe(200); expect(on.body.options[0]).not.toHaveProperty('members'); expect(on.body).not.toHaveProperty('notAnswered')
  await setShowResults(false)
  expect((await summaryAsMember()).status).toBe(403)
})
```

- [ ] **Step 1: Write the listed tests** in `server/test/polls.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run test/polls.test.ts`, watch them fail** — 404 route
- [ ] **Step 3: Write `poll.service.ts`, `routes/polls.ts` and the mount to the Behaviour**; `docker restart makeready-server`
- [ ] **Step 4: Run the test again, watch it pass**; `npx tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(poll-activity): poll submit and summary endpoints`

### Task 6: Poll fixtures, and the contract freeze
App: server
Phase: 2
Recipe: server/fixtures/README.md (fixture layers) · REFERENCE §Contract and the contract freeze
Decisions: D1, D9, D13, D16

Build-time risks carried here: **F2** — the lock is only observable end to end through these fixture responses; **F12** — the answered poll needs an enrollment, a ScheduledLesson whose `currentVersion` holds the key and 14 group members, and "Activity Editor Samples" is unpublished.

**Files:**
- Create: `server/fixtures/screens/poll-activity.ts` — the lesson with three polls
- Create: `server/fixtures/screens/poll-editor.ts` — the same scenario, keyed to the editor screen id (reuse the poll-activity layer, do not duplicate it)
- Test: `server/fixtures/__tests__/poll-screens.db.test.ts` — on `db-harness.ts`, as `activities-screens.db.test.ts` does
- Modify: `docs/features/poll-activity/MANIFEST.md` — `contract: frozen <date>` (through `advance.mjs`, last step)

**Interfaces:**
- Consumes: `PollResponse` (Task 1); the D13 envelope
- Produces: fixture scenario `full` for screens `poll-activity` and `poll-editor`

**Behaviour:**
- `full` seeds, in one lesson of a program the Fixtures leader can manage: a filled poll (question, description, 3 answers, `multiple` false, both toggles true), an empty poll (D13 empty document, D9 defaults), and an answered poll with 14 `PollResponse` rows (D16)
- the answered poll's key is in a PUBLISHED lesson version that a ScheduledLesson of an enrollment uses as `currentVersion`, and in that lesson's draft with identical content, so the editor opens it locked and publish is not blocked (D1, D16, F12)
- the 14 responders are `GroupMember`s of the enrollment's group; layers read base entities and never create orgs, users or groups — create the members and memberships only where the README allows layer-owned rows, otherwise reuse the base group's members (house rule: fixtures)
- dates from `ctx.now` (house rule)

**Pattern:**
- `server/fixtures/screens/activities-editor.ts` — a screen layer writing lesson content; `server/fixtures/lesson-content.js` `writeVersions`

**Tests:**
- `full seeds a filled, an empty and a 14-response poll` (D16)

```ts
it('full seeds three polls, one answered by 14 members', async () => {
  await runScenario('poll-activity', 'full')
  const polls = await prisma.contentActivity.findMany({ where: { kind: 'poll', lessonVersion: { status: 'DRAFT' } } })
  const counts = await Promise.all(polls.map(p => prisma.pollResponse.count({ where: { activityKey: p.activityKey } })))
  expect(counts.sort((a, b) => a - b)).toEqual([0, 0, 14])
  expect(polls.some(p => (p.document as any).content.options.length === 0)).toBe(true)
})
```

(`runScenario` stands for the run helper `db-harness.ts` exposes.)

- [ ] **Step 1: Write the listed test**
- [ ] **Step 2: Run `cd server && npx vitest run fixtures/__tests__/poll-screens.db.test.ts`, watch it fail**
- [ ] **Step 3: Write both screen layers to the Behaviour** (screens are found by file name; no registry edit)
- [ ] **Step 4: Run it again, watch it pass**; `npx tsc --noEmit -p fixtures`
- [ ] **Step 5: Commit** — `feat(poll-activity): poll fixtures`
- [ ] **Step 6: Record the freeze** — `node <builder>/scripts/advance.mjs docs/features/poll-activity --set "contract=frozen <YYYY-MM-DD>" --commit "chore(poll-activity): contract frozen"` once this phase verifies

### Task 7: Ask d2m for the editor's poll page slot
App: iphone
Phase: 3
Recipe: REFERENCE §Prototype mode (the design is d2m's; this task only requests and records) · tiny
Decisions: D18, D19

Build-time risks carried here: **F9** — every later iphone task depends on this slot landing; **F11** — raise "1 members have answered" (`PollEditorScreen.swift:171`) in the same request. The `d2m-channel` MCP tools are not on the implementer agents: the build orchestrator makes these calls itself.

**Files:**
- Modify (by d2m, never by hand): `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`, `iphone/MakeReadyUI/Screens/Activities/PollEditorScreen.swift`
- Create: `.builder/poll-activity/d2m-api.md` (workspace, git-ignored) — the names d2m shipped, for Tasks 10–12

**Interfaces:**
- Produces (requested names; `d2m-api.md` records any deviation, and Tasks 10–12 use what it records):
  - `ActivitiesEditorScreen.State.canvasContent` accepts `"poll"`: the page area hosts a container-supplied view, the canvas tool stack is hidden as for `readOnly`, header and rail stay
  - a `@ViewBuilder pollPage: () -> some View` init parameter beside `videoRecorder` (:566-645), default `EmptyView()`
  - `PollEditorScreen`'s locked notice reads "1 member has answered" for one and "N members have answered" otherwise

**Behaviour:**
- `check_project_change` on `activities-editor` and `poll-editor` first; on lane `handover`, one `request_project_change` per subject with `references: ["docs/features/poll-activity/SPEC.md"]`, `branch` = this branch, intent naming D18 (slot, modelled on `videoRecorder`) and F11 (D18)
- `wait_project_change` until done; a handback is settled from the SPEC (questions → `answer_project_change` with the ruling's text; held items → `approve_project_change`; a failed step → `retry_project_change`); park only on `next` starting `cannot be done:` (D18)
- the containers never edit `MakeReadyUI/` in place (D18)

**Tests:**
- `the editor accepts a poll page` — added to `ActivitiesEditorScreenContractTests.swift` once d2m lands, with the shipped names

```swift
func testEditorAcceptsAPollPage() {
    var state = ActivitiesEditorScreen.State.preview   // the file's existing seed
    state.canvasContent = "poll"
    let view = ActivitiesEditorScreen(state: state, pollPage: { Text("poll") })
    XCTAssertNotNil(view.body)
}
```

- [ ] **Step 1: `check_project_change` per subject**
- [ ] **Step 2: File the requests** as the Behaviour says
- [ ] **Step 3: Wait and settle handbacks** until both are done
- [ ] **Step 4: Record the shipped names** in `d2m-api.md` from d2m's landed diffs
- [ ] **Step 5: Add the test, run the iphone-xctest suite for `ActivitiesEditorScreenContractTests`, watch it pass; commit** — `test(poll-activity): editor poll page slot contract`

### Task 8: Poll content, `responseCount` and `POLL_LOCKED` in the app model
App: iphone
Phase: 3
Recipe: /ios-error-surface
Decisions: D9, D13, D14, D19

**Files:**
- Modify: `iphone/MakeReady/State/Models/ActivityDocument.swift:347-356,433-468` — `PollContent`, `.poll` renderable, `empty poll` builder
- Modify: `iphone/MakeReady/State/Models/ContentActivityModels.swift:12-24` — `responseCount: Int?` on `ContentActivity` and `ActivitySummary`
- Modify: `iphone/MakeReady/State/Actions/ActivityActions.swift:163-174` — `ActivityActionsError.pollLocked`
- Test: `iphone/MakeReadyCaptureTests/ActivityDocumentTests.swift`, `ContentActivityDecodingTests.swift`, `ActivityActionsTests.swift`

**Interfaces:**
- Produces: `PollContent` — `question: String`, `description: String` ("" when absent), `options: [PollOption]` (`id`, `label`), `multiple: Bool`, `responseRequired: Bool`, `showResults: Bool`; `isEmpty` (question empty and no options)
- Produces: `ActivityDocument.Renderable.poll(PollContent)`
- Produces: `ActivityDocument.poll(_ content: PollContent, background:)` — builds the D13 envelope, `fallback.title` "Poll", `fallback.body` the question; `PollContent.empty` (D9 defaults)
- Produces: `ActivityActionsError.pollLocked` thrown by `send` on 409 with `details["code"] == "POLL_LOCKED"`

**Behaviour:**
- a `poll` document decodes to `.poll`; a missing `multiple` → false, missing `responseRequired`/`showResults` → true (D19a, D9)
- `raw` keeps unknown fields; the builder writes exactly the D13 content keys, omitting `description` when "" (D13)
- `responseCount` decodes when present, nil otherwise (older servers) (D14)
- 409 `POLL_LOCKED` maps beside `NOT_DRAFT`; other 409s keep today's mapping (D19c)

**Tests:**
- `testPollDecodesWithDefaults` (D19a)

```swift
func testPollDecodesWithDefaults() throws {
    let json = #"{"schemaVersion":1,"kind":"poll","background":{"color":"#0E4A4D"},"chrome":{"topAction":"none"},"fallback":{"title":"Poll","body":""},"content":{"type":"poll","prompt":{"text":"Q"},"options":[{"id":"a","label":"A"}]}}"#
    let doc = try JSONDecoder().decode(ActivityDocument.self, from: Data(json.utf8))
    guard case .poll(let p) = doc.renderable else { return XCTFail("not a poll") }
    XCTAssertEqual(p.question, "Q"); XCTAssertEqual(p.options.map(\.label), ["A"])
    XCTAssertFalse(p.multiple); XCTAssertTrue(p.responseRequired); XCTAssertTrue(p.showResults); XCTAssertEqual(p.description, "")
}
```

- `testEmptyPollRoundTrips` (D13)

```swift
func testEmptyPollRoundTrips() throws {
    let doc = ActivityDocument.poll(.empty, background: "#0E4A4D")
    let back = try JSONDecoder().decode(ActivityDocument.self, from: JSONEncoder().encode(doc))
    guard case .poll(let p) = back.renderable else { return XCTFail() }
    XCTAssertTrue(p.isEmpty); XCTAssertTrue(p.showResults); XCTAssertTrue(p.responseRequired)
}
```

- `testResponseCountDecodesOrNil` (D14) — a payload with `"responseCount":14` gives 14, one without gives nil, for both `ContentActivity` and `ActivitySummary`

```swift
XCTAssertEqual(try decodeActivity(responseCount: 14).responseCount, 14)
XCTAssertNil(try decodeActivity(responseCount: nil).responseCount)
```

- `testPollLockedMapsToError` (D19c) — the stub API answers 409 `{code:"POLL_LOCKED"}` to a save

```swift
do { try await actions.save(activityId: "p", title: nil, document: doc); XCTFail() }
catch ActivityActionsError.pollLocked {} catch { XCTFail("\(error)") }
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the iphone-xctest suite for the three classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite for the three classes, watch them pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(poll-activity): poll content and lock in the iPhone model`

### Task 9: Both pickers create a poll
App: iphone
Phase: 3
Recipe: /nav-route
Decisions: D8, D9, D19

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityNewContainer.swift:27,46-53,204-208,222-246` — drop `poll` from `unavailableTypes`; `.poll` → `selectPoll()`; `pendingType`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:309,1497-1512` — the in-place grid enables Poll and routes to the same model call
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityEntry.swift:15-29` — `poll` is openable
- Test: `iphone/MakeReadyCaptureTests/ActivityNewContainerTests.swift`, `ActivityEntryTests.swift`, `ActivitiesEditorContainerTests.swift`

**Interfaces:**
- Consumes: `ActivityDocument.poll(_:background:)`, `PollContent.empty` (Task 8)
- Produces: `Model.selectPoll()` — creates kind `poll`, title "Poll", the empty document; retries once on `.notDraft`; then `onCreated(id)` or `replace(with: .activitiesEditor(activityId:))`

**Behaviour:**
- `unavailableTypes` becomes `["youtube", "write"]` in both pickers (D19f)
- `selectPoll` mirrors `selectText` (:222-246): in-flight guard, `pendingType` = poll's raw value while creating, one retry on `notDraft`, failure → banner and the tile stays enabled (D8)
- the new poll's document is the empty poll with D9 defaults on the lesson's existing background colour logic `textDocument` uses (D8, D9)
- `ActivityEntry.isOpenable("poll")` is true; `destination(for:"poll")` opens `.activitiesEditor` (D8)

**Tests:**
- `testSelectPollCreatesAnEmptyPollAndOpensIt` (D8, D9)

```swift
func testSelectPollCreatesAnEmptyPollAndOpensIt() async {
    let spy = ActionsSpy(createdId: "p1")
    let nav = NavSpy()
    let model = ActivityNewContainer.Model(lessonId: "L", actions: spy.actions, navigator: nav)
    await model.selectPoll()
    XCTAssertEqual(spy.created?.kind, "poll"); XCTAssertEqual(spy.created?.title, "Poll")
    guard case .poll(let p) = spy.created!.document.renderable else { return XCTFail() }
    XCTAssertTrue(p.isEmpty)
    XCTAssertEqual(nav.replaced, .activitiesEditor(activityId: "p1"))
}
```

- `testSelectPollRetriesOnceOnNotDraft` (D8)

```swift
func testSelectPollRetriesOnceOnNotDraft() async {
    let spy = ActionsSpy(createdId: "p1", failFirstCreateWith: .notDraft)
    await ActivityNewContainer.Model(lessonId: "L", actions: spy.actions, navigator: NavSpy()).selectPoll()
    XCTAssertEqual(spy.createCalls, 2); XCTAssertEqual(spy.reloads, 1)
}
```

- `testPollIsAvailableAndOpenable` (D19f)

```swift
func testPollIsAvailableAndOpenable() {
    XCTAssertFalse(ActivityNewContainer.unavailableTypes.contains("poll"))
    XCTAssertTrue(ActivityEntry.isOpenable("poll"))
}
```

(Use the spies `ActivityNewContainerTests.swift` already has for `selectText`; the names above stand for them.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the iphone-xctest suite for the three classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(poll-activity): Poll tile creates a poll`

### Task 10: The poll page in the lesson editor and the viewer
App: iphone
Phase: 4
Recipe: /push-page
Decisions: D7, D8, D18, D19

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorMapper.swift:161-170` — a poll maps to `canvasContent "poll"`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:454-457,1085-1095` — supplies `pollPage` with `PollActivityScreen`; its `onEdit` pushes the editor
- Create: `iphone/MakeReady/UI2/Containers/Programs/PollActivityMapper.swift` — `PollContent` → `PollActivityScreen.State`
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:19,77,123` — `UI2Destination.pollEditor(activityId:)` and its view case
- Modify: the activity viewer mapper (`ActivityViewerMapper`) — `.poll` renders `PollActivityScreen` read-only
- Test: `iphone/MakeReadyCaptureTests/ActivitiesEditorMapperTests.swift`, `PollActivityMapperTests.swift` (new), `ActivityViewerMapperTests.swift`

**Interfaces:**
- Consumes: the slot names in `.builder/poll-activity/d2m-api.md` (Task 7); `.poll(PollContent)` (Task 8)
- Produces: `PollActivityMapper.state(_ content: PollContent) -> PollActivityScreen.State` (`choice` "several" when `multiple`, else "one"; `answers` = option labels in order); `UI2Destination.pollEditor(activityId: String)`

**Behaviour:**
- a poll slide in the editor maps to `canvasContent "poll"` and hosts `PollActivityScreen`, which shows C-162 when `isEmpty`, C-163 otherwise (D18, D8)
- tapping the poll page pushes `.pollEditor(activityId:)` through `ui2Navigator.push`, never an overlay (D7)
- the viewer / leader preview renders a poll with `PollActivityScreen` and no `onEdit` (D19e)

**Tests:**
- `testPollSlideMapsToPollCanvas` (D18)

```swift
func testPollSlideMapsToPollCanvas() {
    let state = ActivitiesEditorMapper.state(/* the file's seed with one poll activity */)
    XCTAssertEqual(state.canvasContent, "poll")
}
```

- `testPollActivityStateFromContent` (D7)

```swift
func testPollActivityStateFromContent() {
    let s = PollActivityMapper.state(PollContent(question: "Q", description: "", options: [.init(id: "a", label: "A"), .init(id: "b", label: "B")], multiple: true, responseRequired: true, showResults: true))
    XCTAssertEqual(s.question, "Q"); XCTAssertEqual(s.answers, ["A", "B"]); XCTAssertEqual(s.choice, "several")
    XCTAssertEqual(PollActivityMapper.state(.empty).answers, [])
}
```

- `testViewerRendersPoll` (D19e) — the viewer mapper's page for a poll document is the poll page, not the fallback

```swift
XCTAssertEqual(ActivityViewerMapper.pageKind(for: pollDocument), .poll)
```

(Name the viewer assertion after what `ActivityViewerMapper` exposes; the point is "not `.fallback`".)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the iphone-xctest suite for the three classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(poll-activity): poll page in the lesson editor and viewer`

### Task 11: `PollEditorContainer` — load, save and the locked state
App: iphone
Phase: 4
Recipe: /push-page · /ios-error-surface
Decisions: D1, D7, D13, D19

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Programs/PollEditorContainer.swift` — maps the activity to `PollEditorScreen.State`, saves, handles the lock
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift` — `.pollEditor` shows `PollEditorContainer`
- Test: `iphone/MakeReadyCaptureTests/PollEditorContainerTests.swift` (new)

**Interfaces:**
- Consumes: `PollContent`, `ActivityDocument.poll(_:background:)`, `ActivityActionsError.pollLocked`, `responseCount` (Task 8); `UI2Destination.pollEditor` (Task 10)
- Produces: `PollEditorContainer.Model` with `static func state(_ content: PollContent, responseCount: Int) -> PollEditorScreen.State`, `static func content(from poll: PollEditorScreen.Poll, previous: PollContent, newID: () -> String) -> PollContent`, and `func save(_ poll: PollEditorScreen.Poll) async`

**Behaviour:**
- `state`: an empty poll seeds two "" answers (the editor needs 2–6 rows); `choice` "several" when `multiple`; `editingIndex`/`swipedIndex`/`draggingIndex` -1; `responseCount` from the activity, 0 when nil (D7, D19d)
- `content(from:)`: labels trimmed; an answer whose trimmed label equals a previous option's label keeps that option's id, otherwise gets `newID()` (a UUID string); the description "" is dropped (D13)
- Save → `ActivityActions.save` with the built document, then pop to the poll page (D7)
- `.pollLocked` on Save → reload the lesson draft (the existing draft load, `ActivityActions.swift:49`), stay on the screen, which now shows the locked state; no error banner (D19c)
- any other failure → the banner per `/ios-error-surface` (D19c)
- locked when `responseCount > 0`: the screen's own locked state ("Edit poll", notice, dimmed controls, no Save) — the container passes the count and adds nothing (D1, D19d)

**Tests:**
- `testEmptyPollSeedsTwoBlankAnswers` (D7)

```swift
func testEmptyPollSeedsTwoBlankAnswers() {
    let s = PollEditorContainer.Model.state(.empty, responseCount: 0)
    XCTAssertEqual(s.answers, ["", ""]); XCTAssertEqual(s.choice, "one"); XCTAssertTrue(s.required); XCTAssertTrue(s.showResults)
}
```

- `testLockedStateCarriesTheCount` (D1)

```swift
func testLockedStateCarriesTheCount() { XCTAssertEqual(PollEditorContainer.Model.state(filled, responseCount: 14).responseCount, 14) }
```

- `testSaveKeepsIdsOfUnchangedLabelsAndMintsOthers` (D13)

```swift
func testSaveKeepsIdsOfUnchangedLabelsAndMintsOthers() {
    let prev = PollContent(question: "Q", description: "", options: [.init(id: "a", label: "A"), .init(id: "b", label: "B")], multiple: false, responseRequired: true, showResults: true)
    let poll = PollEditorScreen.Poll(question: " Q2 ", description: "", answers: ["B", " New "], choice: "several", required: false, showResults: true)
    let c = PollEditorContainer.Model.content(from: poll, previous: prev, newID: { "n1" })
    XCTAssertEqual(c.options.map(\.id), ["b", "n1"]); XCTAssertEqual(c.options.map(\.label), ["B", "New"])
    XCTAssertEqual(c.question, "Q2"); XCTAssertTrue(c.multiple); XCTAssertFalse(c.responseRequired)
}
```

- `testPollLockedOnSaveReloadsWithoutBanner` (D19c)

```swift
func testPollLockedOnSaveReloadsWithoutBanner() async {
    let spy = PollActionsSpy(saveError: ActivityActionsError.pollLocked)
    let model = PollEditorContainer.Model(activityId: "p", actions: spy.actions, report: { _ in XCTFail("banner") })
    await model.save(samplePoll)
    XCTAssertEqual(spy.draftReloads, 1); XCTAssertFalse(spy.popped)
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the iphone-xctest suite for `PollEditorContainerTests`, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(poll-activity): poll editor container`

### Task 12: Answered-poll delete confirm and the empty-poll rail chip
App: iphone
Phase: 4
Recipe: /present-overlay
Decisions: D10, D19

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitySlideMenu.swift:19-23,74-79` — the confirm copy for an answered poll
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityThumbnail.swift:24-40` and `StudyProgramHomeMapper.swift:81-95` — an empty poll's chip renders C-162
- Test: `iphone/MakeReadyCaptureTests/ActivitySlideMenuTests.swift`, `ActivityThumbnailTests.swift`

**Interfaces:**
- Consumes: `ActivitySummary.responseCount`, `PollContent.isEmpty` (Task 8)
- Produces: `ActivitySlideMenu.deleteConfirm(for summary: ActivitySummary)` — returns the confirm's title, message and destructive action label

**Behaviour:**
- `responseCount > 0` on a poll summary → the existing confirm (through the typed overlay route already used at :74-79, never `.sheet`/`.fullScreenCover`) keeps its title `deleteConfirmTitle`, its message becomes "N members answered this poll. Deleting it removes their answers." and its destructive action reads "Delete"; one response reads "1 member answered this poll. Deleting it removes their answers." (D10)
- otherwise the existing `deleteConfirmTitle` / `deleteConfirmMessage` / `deleteConfirmAction` confirm is unchanged (D10)
- an empty poll's rail chip renders C-162 (`PollActivityScreen` zero state) through a new `ActivityThumbnail` path; a filled poll keeps the `poll` slide glyph (D19g)

**Tests:**
- `testAnsweredPollConfirmNamesTheCount` (D10)

```swift
func testAnsweredPollConfirmNamesTheCount() {
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 14)).message, "14 members answered this poll. Deleting it removes their answers.")
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 1)).message, "1 member answered this poll. Deleting it removes their answers.")
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 14)).action, "Delete")
    XCTAssertEqual(ActivitySlideMenu.deleteConfirm(for: pollSummary(responseCount: 0)).message, ActivitySlideMenu.deleteConfirmMessage)
}
```

- `testEmptyPollChipIsTheZeroState` (D19g)

```swift
func testEmptyPollChipIsTheZeroState() {
    XCTAssertEqual(ActivityThumbnail.kind(for: emptyPollSummary), .pollZero)
    XCTAssertEqual(ActivityThumbnail.kind(for: filledPollSummary), .glyph("poll"))
}
```

(Name the thumbnail assertion after the path `ActivityThumbnail` exposes; the point is zero-state vs glyph.)

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the iphone-xctest suite for both classes, watch them fail**
- [ ] **Step 3: Implement to the Behaviour**; run `/transition-review` over the diff if it touches an overlay's presentation
- [ ] **Step 4: Run the suite, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(poll-activity): answered-poll delete confirm and empty-poll chip`
