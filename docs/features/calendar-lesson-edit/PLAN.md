# calendar-lesson-edit — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tapping a lesson on the calendar day page opens a menu whose Preview shows that group's lesson and whose Edit changes it for that group only.

**Architecture:** The server adds the schedule and version ids to calendar events, an endpoint that copies a schedule's version into one its enrollment owns, and lets the existing draft writes target that version with group-scoped response counts; its phase close freezes the contract. The iPhone decodes the ids, makes d2m's lesson block tappable, pins the existing editor to one version id, and wires the menu's Preview and Edit from the calendar container.

**Tech Stack:** server — Express, Prisma, PostgreSQL, Vitest + supertest, fixture layers. iphone — Swift 5 / SwiftUI, `@Observable` AppState + Actions, XCTest in MakeReadyCaptureTests, d2m (fast lane).

**Spec:** `docs/features/calendar-lesson-edit/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(calendar-lesson-edit): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–4 | calendar events name their schedule and version, a group gets its own version on first edit, the draft writes change only that group, and the contract is frozen |
| 2 | iphone | 5–8 | a lesson tap opens the four-row menu; Preview and Edit work on the group's own lesson |

---

### Task 1: calendar events carry scheduledLessonId and lessonVersionId, and the fixture links them
App: server
Phase: 1
Recipe: /api
Decisions: D2, D6

**Files:**
- Modify: `server/src/services/calendarService.ts` — the two fields on `CalendarEvent`, `CalendarEventRow`, `toCalendarEvent` and the `listEvents` select
- Modify: `server/src/routes/calendar.ts:26-41` — the OpenAPI 200 description names the two fields
- Modify: `server/fixtures/screens/calendar-home.ts:103-118` — three linked events; the header comment says so
- Test: `server/src/services/__tests__/calendar-service.test.ts`, `server/test/calendar-events.test.ts`, `server/fixtures/__tests__/calendar-home.db.test.ts`

**Interfaces:**
- Produces the amended contract, verbatim from SPEC §Contract:

```
GET /api/calendar/events (EDIT, additive) — consumer iphone — auth, request, errors unchanged
each event adds
  scheduledLessonId: string | null   (Event.scheduledLessonId)
  lessonVersionId: string | null     (that schedule's currentVersionId; null without a schedule)
```

- `CalendarEventRow` gains `scheduledLessonId` (string or null) and `scheduledLesson` (an object with `currentVersionId`, or null).
- Consumes: `scheduleId` from `server/fixtures/base.ts:120` — enrollment index and day number in, schedule id out.

**Behaviour:**
- both fields come from the one existing query through a nested select, and are null on an event with no schedule (SC1)
- event 8025 links `scheduleId(4, 14)` and event 8024 links `scheduleId(2, 30)`; the layer sets that second schedule's `smsSentAt` to `ctx.daysAgo(0)` — the sent lesson (D6)
- a new event 8028 on `day(2)`: enrollment 4 and its group, "Day 16: Foundations of Faith", `dayNumber` 16, `startTime` 08:00, linked to `scheduleId(4, 16)`, which stays on the program's version — the first-edit lesson (F16)
- 8026 and 8027 keep `scheduledLessonId` null, so a lesson with no schedule still exists today (D2)
- a count another layer asserts that moves is settled in this layer and named in the report (global constraint)

**Pattern:**
- `server/src/services/calendarService.ts:88-91` — how the enrollment's nested fields are mapped

**Tests:**
- The pure mapping (SC1)

```ts
it('maps the schedule and its current version', () => {
  const r = row({ type: 'LESSON', scheduledLessonId: 's1', scheduledLesson: { currentVersionId: 'v1' } })
  expect(toCalendarEvent(r, 'UTC')).toMatchObject({ scheduledLessonId: 's1', lessonVersionId: 'v1' })
  expect(toCalendarEvent(row({}), 'UTC')).toMatchObject({ scheduledLessonId: null, lessonVersionId: null })
})
```

- The endpoint: `beforeAll` gives `progCover` a lesson with one PUBLISHED version and a ScheduledLesson on `enCover`, linked from `lessonCover`, and `afterAll` deletes the schedule before the enrollment (SC1)

```ts
it('returns the schedule and version of a linked lesson', async () => {
  const events = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events
  expect(events.find((e: any) => e.id === ids.lessonCover)).toMatchObject({ scheduledLessonId: scheduleRowId, lessonVersionId: versionRowId })
  expect(events.find((e: any) => e.id === ids.lessonLoose)).toMatchObject({ scheduledLessonId: null, lessonVersionId: null })
})
```

- The three walk lessons; 8028 joins the stable-id list, now 18 (D6, F16)

```ts
it('links a group-owned, a sent and an unedited lesson', async () => {
  const { listEvents } = await import('../../src/services/calendarService.js')
  const today = localDate(new Date(), 'America/Chicago')
  const events = await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, today, addDays(today, 2), 'America/Chicago')
  const linked = async (title: string) => {
    const event = events.find((e) => e.title === title)!
    const schedule = await db.prisma.scheduledLesson.findUniqueOrThrow({ where: { id: event.scheduledLessonId! }, include: { currentVersion: true } })
    expect(event.lessonVersionId).toBe(schedule.currentVersionId)
    expect(schedule.enrollmentId).toBe(event.enrollmentId)
    return schedule
  }
  expect((await linked('Day 14: Foundations of Faith')).currentVersion.enrollmentId).not.toBeNull()
  expect((await linked('Day 30: Walking Through John')).smsSentAt).not.toBeNull()
  const fresh = await linked('Day 16: Foundations of Faith')
  expect([fresh.currentVersion.enrollmentId, fresh.smsSentAt]).toEqual([null, null])
  expect(events.find((e) => e.title === 'Hand-made lesson')?.scheduledLessonId).toBeNull()
}, 180_000)
```

- [ ] **Step 1: Write the listed tests** — the `row()` default gains `scheduledLessonId: null, scheduledLesson: null`
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/calendar-service.test.ts`, watch the new case fail**; request commit verification for the two DB test files, watch theirs fail — fields undefined
- [ ] **Step 3: Implement the service fields, the OpenAPI text and the fixture events to the Behaviour**
- [ ] **Step 4: Run the pure test and `npx --no-install tsc --noEmit`, watch them pass; request commit verification for the DB files and the fixtures DB suite, watch them pass**
- [ ] **Step 5: Commit** — `feat(calendar-lesson-edit): calendar events name their scheduled lesson and version`

### Task 2: GET /api/scheduled-lessons/:id/version copies the group's own version on first open
App: server
Phase: 1
Recipe: /api
Decisions: D1, D6, D10, D12, D19

**Files:**
- Modify: `server/src/services/enrollment-lessons.ts:76-126` — `copyToEnrollmentVersion`, `openScheduledLessonVersion`, and `setScheduledLessonTitle` using the shared copy and the row lock
- Modify: `server/src/services/lesson-version.service.ts:93` — `payloadFor` is exported, unchanged
- Create: `server/src/routes/scheduled-lessons.ts` — the one thin route, with its OpenAPI block
- Modify: `server/src/index.ts:475-478` — mount it at `/api/scheduled-lessons`
- Modify: `server/test/helpers/content-world.ts` — `enrollAnotherGroup`
- Test: `server/test/scheduled-lesson-version.test.ts` (new)

**Interfaces:**
- Produces the contract, verbatim from SPEC §Contract:

```
GET /api/scheduled-lessons/:id/version (ADD) — consumer iphone — auth: session; D10 — :id = ScheduledLesson id
200 { version, activities, media, locked }   (no success key, as GET /api/lesson-versions/:id)
    the LessonVersionPayload of the schedule's version after D1 (copied on first call unless locked)
    locked: boolean = smsSentAt != null
404 { success: false, error, code: "NOT_FOUND" }   no schedule, removed schedule, or no access
```

- Produces: `copyToEnrollmentVersion` — takes the transaction and a schedule with its current version and activities, returns the new version, with the schedule repointed at it; `openScheduledLessonVersion` — takes the user id and schedule id, returns the payload plus `locked`, or null for a 404; `enrollAnotherGroup` — takes an `EnrolledProgram`, makes a second group, member, enrollment and one schedule on lesson 0's program version, returns `enrollmentId`, `memberId`, `groupId`, `scheduledLessonId` (swept by `destroyContentWorld`).

**Behaviour:**
- the transaction, in this order (D10, D19):

```
schedule = scheduledLesson where id, removedAt null, enrollment matches enrollmentManageFilter(userId)
none → return null (the route answers 404 NOT_FOUND)
SELECT id FROM scheduled_lessons WHERE id::text = :id FOR UPDATE
re-read the schedule, its currentVersion and activities under the lock; removed meanwhile → null
smsSentAt set                                        → keep currentVersion, locked true, no copy
currentVersion.enrollmentId == schedule.enrollmentId → keep it, no copy
otherwise                                            → copyToEnrollmentVersion
after commit: payloadFor(the version), plus locked
```

- the copy has the schedule's `enrollmentId`, `basedOnVersionId` = the copied version, `status` PUBLISHED, `publishedAt` now, `number` = the lesson's highest + 1, the same `title`, `estimatedSeconds` and `contentHash`, and every activity's key, position, kind, title, document and seconds (D1, D12)
- nothing else is written: not the base lesson, its versions or another enrollment (D1)
- `setScheduledLessonTitle` takes the same lock; what it writes is unchanged (D19)

**Pattern:**
- `server/src/routes/lesson-versions.ts:14-23` — the route shape; `server/src/routes/calendar.ts:26-41` — the OpenAPI block

**Tests:**
- All in `describe('the group\'s own version')` on `seedEnrolledProgram(w, { lessons: 1, text: 'Hello' })`; `open(actor, scheduleId)` is the GET. The copy (D1, D12)

```ts
it('first open copies the version for the enrollment and leaves the program alone', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1, text: 'Hello' })
  const other = await enrollAnotherGroup(s)
  const before = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] }, include: { activities: true } })
  const res = await open(w.leader, s.scheduledLessonIds[0])
  expect(res.status).toBe(200)
  expect(Object.keys(res.body).sort()).toEqual(['activities', 'locked', 'media', 'version'])
  expect(res.body.version).toMatchObject({ enrollmentId: s.enrollmentId, status: 'PUBLISHED', number: 2, title: before.title })
  expect(res.body.locked).toBe(false)
  expect(res.body.activities.map((a: any) => [a.activityKey, a.position, a.document])).toEqual(before.activities.map((a) => [a.activityKey, a.position, a.document]))
  const copy = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: res.body.version.id } })
  expect(copy).toMatchObject({ basedOnVersionId: s.versionIds[0], contentHash: before.contentHash, estimatedSeconds: before.estimatedSeconds })
  expect(copy.publishedAt).not.toBeNull()
  expect((await prisma.scheduledLesson.findUniqueOrThrow({ where: { id: s.scheduledLessonIds[0] } })).currentVersionId).toBe(copy.id)
  expect(await prisma.lessonVersion.findUniqueOrThrow({ where: { id: s.versionIds[0] }, include: { activities: true } })).toEqual(before)
  expect((await prisma.scheduledLesson.findUniqueOrThrow({ where: { id: other.scheduledLessonId } })).currentVersionId).toBe(s.versionIds[0])
})
```

- One version per schedule (D12, D19)

```ts
it('a second open and a title edit reuse the owned version', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const first = await open(w.leader, s.scheduledLessonIds[0])
  await setScheduledLessonTitle(s.scheduledLessonIds[0], 'Ours')
  const second = await open(w.leader, s.scheduledLessonIds[0])
  expect(second.body.version).toMatchObject({ id: first.body.version.id, title: 'Ours' })
})
it('parallel first opens leave one owned version', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const all = await Promise.all(Array.from({ length: 5 }, () => open(w.leader, s.scheduledLessonIds[0])))
  expect(all.every((r) => r.status === 200)).toBe(true)
  expect(new Set(all.map((r) => r.body.version.id)).size).toBe(1)
  expect(await prisma.lessonVersion.count({ where: { enrollmentId: s.enrollmentId } })).toBe(1)
})
```

- The lock and the 404s (D6, D10)

```ts
it('a sent lesson is locked and not copied', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { smsSentAt: new Date() } })
  const res = await open(w.leader, s.scheduledLessonIds[0])
  expect(res.body).toMatchObject({ locked: true, version: { id: s.versionIds[0], enrollmentId: null } })
  expect(await prisma.lessonVersion.count({ where: { enrollmentId: s.enrollmentId } })).toBe(0)
})
it('no access, an unknown id and a removed schedule are 404 and copy nothing', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const denied = await open(w.outsider, s.scheduledLessonIds[0])
  expect([denied.status, denied.body.success, denied.body.code]).toEqual([404, false, 'NOT_FOUND'])
  expect((await open(w.leader, randomUUID())).status).toBe(404)
  await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { removedAt: new Date() } })
  expect((await open(w.leader, s.scheduledLessonIds[0])).status).toBe(404)
  expect(await prisma.lessonVersion.count({ where: { enrollmentId: s.enrollmentId } })).toBe(0)
})
```

- [ ] **Step 1: Write the listed tests and the `enrollAnotherGroup` helper**
- [ ] **Step 2: Request commit verification for `test/scheduled-lesson-version.test.ts`, watch it fail** — the route is a 404 for everyone
- [ ] **Step 3: Implement the service functions, the route and the mount to the Behaviour**
- [ ] **Step 4: `npx --no-install tsc --noEmit`; request commit verification for that file and `test/enrollment-scheduled-lessons.test.ts`, watch them pass**
- [ ] **Step 5: Commit** — `feat(calendar-lesson-edit): a group's lesson gets its own version on first open`

### Task 3: draft writes accept the group's version, and its leaders can read what it is scheduled on
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D4, D6, D10, D13, D14

**Files:**
- Modify: `server/src/services/lesson-version.service.ts:46-61,162-196` — `resolveVersionAccess` and `withDraftLock`
- Modify: `server/src/services/content-errors.ts:8` — `LOCKED` joins the code union
- Test: `server/test/scheduled-lesson-version.test.ts` — a second `describe('writing it')`

**Interfaces:**
- Consumes: `openScheduledLessonVersion`'s endpoint from Task 2.
- Produces the contract, verbatim from SPEC §Contract:

```
Draft writes (EDIT) — POST /api/lesson-versions/:id/activities, PATCH /api/lesson-versions/:id/activities/order,
PUT /api/content-activities/:id, DELETE /api/content-activities/:id — session; D13; request and response unchanged
  adds 409 LOCKED (sent lesson, D6); 409 NOT_DRAFT still for a published program version
GET /api/lesson-versions/:id (EDIT) — D14 widens read access; same shape
```

**Behaviour:**
- who may write, evaluated before and again under the version row lock (D13, D14):

```
version missing or its lesson deleted                        → 404 NOT_FOUND
programManager = may manage the lesson's program (today's check)
groupManager   = version.enrollmentId set AND that enrollment matches enrollmentManageFilter(userId)
neither                                                      → 404 NOT_FOUND   (a D14-only reader lands here)
programManager and status DRAFT                              → write
groupManager and a schedule whose currentVersionId is this version has smsSentAt → 409 LOCKED
groupManager                                                 → write
otherwise                                                    → 409 NOT_DRAFT
```

- the `LOCKED` message is "This lesson was already sent, so it can't be changed." (D6)
- who may read: today's two rules, or any schedule whose `currentVersionId` is this version and whose enrollment matches `enrollmentManageFilter(userId)`; the read changes nothing (D14)
- a write lands on the group's version directly, with no draft and no publish (D4)
- a program draft's writes, responses and errors are unchanged (D13)

**Tests:**
- Setup: `groupLeader(s)` sets the seeded group's `creatorId` to `w.outsider.userId`, so the outsider manages that enrollment but not the program. Every case on all four writes goes through `writes(actor, versionId, activityId)` — POST, PATCH order, PUT, DELETE in that order, returning the responses. A group leader's write (D4, D13)

```ts
it("a group leader edits the group's version and members' schedule reads it", async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  await groupLeader(s)
  const own = (await open(w.outsider, s.scheduledLessonIds[0])).body
  const put = await putDoc(w.outsider, own.activities[0].id, { document: TEXT_CHANGED })
  expect(put.status).toBe(200)
  const schedule = await prisma.scheduledLesson.findUniqueOrThrow({ where: { id: s.scheduledLessonIds[0] }, include: { currentVersion: { include: { activities: true } } } })
  expect(schedule.currentVersion.activities[0].document).toEqual(TEXT_CHANGED)
  expect((await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: s.versionIds[0] } })).document).not.toEqual(TEXT_CHANGED)
  expect((await writes(w.outsider, own.version.id, own.activities[0].id)).map((r) => r.status)).toEqual([201, 200, 200, 200])
})
```

- The lock (D6, D13)

```ts
it('a sent lesson refuses every write with 409 LOCKED', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const own = (await open(w.leader, s.scheduledLessonIds[0])).body
  await prisma.scheduledLesson.update({ where: { id: s.scheduledLessonIds[0] }, data: { smsSentAt: new Date() } })
  const res = await writes(w.leader, own.version.id, own.activities[0].id)
  expect(res.map((r) => [r.status, r.body.code])).toEqual(Array(4).fill([409, 'LOCKED']))
  expect((await prisma.contentActivity.findMany({ where: { lessonVersionId: own.version.id } })).map((a) => a.id)).toEqual([own.activities[0].id])
})
```

- Read without write (D14, D13)

```ts
it("a leader of only the group reads the program's version but cannot write it", async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  expect((await read(w.outsider, s.versionIds[0])).status).toBe(404)
  await groupLeader(s)
  const res = await read(w.outsider, s.versionIds[0])
  expect([res.status, res.body.version.enrollmentId]).toEqual([200, null])
  expect((await writes(w.outsider, s.versionIds[0], res.body.activities[0].id)).map((r) => [r.status, r.body.code])).toEqual(Array(4).fill([404, 'NOT_FOUND']))
  expect((await prisma.scheduledLesson.findUniqueOrThrow({ where: { id: s.scheduledLessonIds[0] } })).currentVersionId).toBe(s.versionIds[0])
})
```

- What NOT_DRAFT still guards; the outsider is briefly the program's creator, so a program manager without the enrollment (D13)

```ts
it('NOT_DRAFT still guards a published program version and a group version the caller only reads', async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const program = (await read(w.leader, s.versionIds[0])).body
  expect((await writes(w.leader, s.versionIds[0], program.activities[0].id)).map((r) => r.body.code)).toEqual(Array(4).fill('NOT_DRAFT'))
  const own = (await open(w.leader, s.scheduledLessonIds[0])).body
  await prisma.studyProgram.update({ where: { id: w.programId }, data: { creatorId: w.outsider.userId } })
  try {
    expect((await writes(w.outsider, own.version.id, own.activities[0].id)).map((r) => [r.status, r.body.code])).toEqual(Array(4).fill([409, 'NOT_DRAFT']))
  } finally {
    await prisma.studyProgram.update({ where: { id: w.programId }, data: { creatorId: w.leader.userId } })
  }
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Request commit verification for `test/scheduled-lesson-version.test.ts`, watch the new cases fail** — 409 NOT_DRAFT where 200 or LOCKED is expected
- [ ] **Step 3: Implement the two access rules and the code to the Behaviour**
- [ ] **Step 4: `npx --no-install tsc --noEmit`; request commit verification for that file, `test/content-activities-write.test.ts` and `test/lesson-versions-read.test.ts`, watch them pass**
- [ ] **Step 5: Commit** — `feat(calendar-lesson-edit): draft writes accept the version a group owns`

### Task 4: a group's edit counts only its own answers and keeps its minutes current; freeze the contract
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D17, D18

**Files:**
- Modify: `server/src/services/poll-responses.ts`, `server/src/services/write-responses.ts` — an optional version scope on the three count functions
- Modify: `server/src/services/lesson-version.service.ts` — the scope in `payloadFor`, `activityResult`, `replaceActivity`, `deleteActivity`, `reorderActivities`; the refresh after each owned write
- Modify: `docs/features/calendar-lesson-edit/MANIFEST.md` — the freeze, through `advance.mjs`
- Test: `server/test/scheduled-lesson-version.test.ts` — a third `describe('its answers and minutes')`

**Interfaces:**
- Consumes: `enrollAnotherGroup` (Task 2) and `withDraftLock` (Task 3).
- Produces: `pollResponseCounts`, `writeResponseCounts`, `activityResponseCounts` — each takes an optional last argument naming a `lessonVersionId` to scope to; without it they count as today, so `program-lessons.service.ts` and `program-publish.service.ts` don't change.
- Contract, verbatim: `GET /api/lesson-versions/:id` — "same shape; on an enrollment-owned version `responseCount` is that group's count (D17)".

**Behaviour:**
- on a version with `enrollmentId`, every count, both locks and the deletes of `poll_responses` and `write_responses` match only rows whose scheduled lesson has `currentVersionId` = that version; on a program version they match every group's, as today (D17)
- after a create, replace, delete or reorder on a version with `enrollmentId`, the same transaction sets its `estimatedSeconds` to the sum of its activities' seconds (null counts 0) and its `contentHash` to `hashLessonContent` of its title (null as empty) and activities; a program draft's are left alone (D18)

**Pattern:**
- `server/src/services/program-publish.service.ts:179-196` — the hash and the sum

**Tests:**
- Setup: `seedAnswered(kind)` adds a `poll` or `write` activity with key `q-<uuid>` to lesson 0's published version, calls `enrollAnotherGroup`, and stores one response per group under that key; documents as in `poll-lock.test.ts` and `write-lock.test.ts`. Another group's answers (D17)

```ts
it.each(['poll', 'write'] as const)("another group's %s answers neither lock this group nor are deleted by it", async (kind) => {
  const { s, other, key, count, answer, clear, document } = await seedAnswered(kind)
  const own = (await open(w.leader, s.scheduledLessonIds[0])).body
  const mine = own.activities.find((a: any) => a.activityKey === key)
  expect(mine.responseCount).toBe(1)
  expect((await putDoc(w.leader, mine.id, { document })).body.code).toBe(`${kind.toUpperCase()}_LOCKED`)
  await clear(s.scheduledLessonIds[0])
  const put = await putDoc(w.leader, mine.id, { document })
  expect([put.status, put.body.activity.responseCount]).toEqual([200, 0])
  await answer(s.scheduledLessonIds[0], s.memberId)
  expect((await del(w.leader, mine.id)).status).toBe(200)
  expect([await count(s.scheduledLessonIds[0]), await count(other.scheduledLessonId)]).toEqual([0, 1])
})
it("a program version still counts every group's answers", async () => {
  const { s, key } = await seedAnswered('poll')
  const body = (await read(w.leader, s.versionIds[0])).body
  expect(body.activities.find((a: any) => a.activityKey === key).responseCount).toBe(2)
})
```

- Seconds and hash (D18)

```ts
it("each write refreshes the owned version's seconds and hash, never a program draft's", async () => {
  const s = await seedEnrolledProgram(w, { lessons: 1 })
  const own = (await open(w.leader, s.scheduledLessonIds[0])).body
  const check = async () => {
    const v = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: own.version.id }, include: { activities: true } })
    expect(v.estimatedSeconds).toBe(v.activities.reduce((sum, a) => sum + (a.estimatedSeconds ?? 0), 0))
    expect(v.contentHash).toBe(hashLessonContent({ title: v.title ?? '', activities: v.activities }))
    return v.contentHash
  }
  const added = await post(w.leader, own.version.id, { kind: 'text', title: 'New', document: TEXT_CHANGED })
  const id = added.body.activity.id, hashes = [await check()]
  await putDoc(w.leader, id, { title: 'Renamed', document: TEXT_CHANGED }); hashes.push(await check())
  await order(w.leader, own.version.id, [id, own.activities[0].id]); hashes.push(await check())
  await del(w.leader, id); hashes.push(await check())
  expect(new Set(hashes).size).toBe(4)
  const draft = await post(w.leader, w.draftVersionId, { kind: 'text', title: 'Draft', document: TEXT_CHANGED })
  expect(Object.keys(draft.body).sort()).toEqual(['activity', 'media'])
  expect((await prisma.lessonVersion.findUniqueOrThrow({ where: { id: w.draftVersionId } })).contentHash).toBe('')
})
```

- [ ] **Step 1: Write the listed tests** — `TEXT_CHANGED` carries words, so its seconds are above 0
- [ ] **Step 2: Request commit verification for `test/scheduled-lesson-version.test.ts`, watch the new cases fail** — the count is 2, the seconds are stale
- [ ] **Step 3: Implement the scope and the refresh to the Behaviour**
- [ ] **Step 4: `npx --no-install tsc --noEmit`; request commit verification for that file, `test/poll-lock.test.ts`, `test/write-lock.test.ts` and `test/content-activities-write.test.ts`, watch them pass**
- [ ] **Step 5: Commit** — `feat(calendar-lesson-edit): a group's edit counts only its own answers`
- [ ] **Step 6: Freeze the contract at this phase's close (the build's controller, once the phase verifies)** — `node "$BUILDER_DIR/scripts/advance.mjs" docs/features/calendar-lesson-edit --set "contract=frozen <YYYY-MM-DD>" --commit "chore(calendar-lesson-edit): contract frozen"`; no iPhone task starts before it

### Task 5: lesson blocks on the day page are tappable
App: iphone
Phase: 2
Recipe: REFERENCE §The project's own rules — the d2m-built views rule in the root CLAUDE.md (check, edit, report) · tiny
Decisions: D2

**Files:**
- Modify: `iphone/MakeReadyUI/DayTimeline.swift:285-304` — `lessonBlock` becomes a button; nothing else in the file, and no other file
- Test: `iphone/MakeReadyCaptureTests/CalendarHomeContainerTests.swift` — the block keeps its place and size as a button

**Interfaces:**
- Produces: `DayTimeline`'s existing `onOpenEvent` is called with the tapped lesson's `event.id`, as its all-day chips and event blocks already do; `CalendarHomeScreen` forwards it unchanged.

**Behaviour:**
- the block is `SwiftUI.Button` (the module's own `Button` shadows SwiftUI's) whose action is `onOpenEvent(event.id)`, with a plain style that draws nothing on press; no new parameter, no effect of its own (D2)
- its tappable area is the whole block frame, its accessibility label is unchanged and it gains the button trait (D2)
- no visual change: the card, its paddings, its clip and the `ui2Element` names stay; the comment's "No tap action (calendar-lessons D7)" is replaced with the new rule (D2)
- F10, settled: `check_project_change` answered lane `fast`, change id `cmxgd8ean0001v0g99xwutsta`, for this file and kind `wiring`. The implementer has no MCP tools: the build's controller reports the commit (Step 5)

**Pattern:**
- `iphone/MakeReadyUI/CalendarEventBlock.swift:62-90` — the same button, label and trait

**Tests:**
- The layout: hosts a `DayTimeline` 440 × 700 with one lesson at 8 AM inside the file's `UI2ElementMap` harness, and compares the block and its card; it passes before and after, so a button style that pads or shrinks the block fails it. The tap is proved by walk item 1 (D2)

```swift
func testALessonBlockKeepsItsFrameAsAButton() throws {
    let rects = lessonBlockRects()                        // the map's rects for the two element names
    let block = try XCTUnwrap(rects["Lesson block 1"]), card = try XCTUnwrap(rects["C-171 CalendarLessonCard"])
    XCTAssertEqual(block.height, 50, accuracy: 0.5)       // 60 minutes × 50/60 pt
    XCTAssertEqual(card.minX - block.minX, 11, accuracy: 0.5)
    XCTAssertTrue(block.insetBy(dx: -0.5, dy: -0.5).contains(CGPoint(x: card.minX, y: card.minY)))
}
```

- [ ] **Step 1: Write the test and run it on the untouched view** — request commit verification for `CalendarHomeContainerTests`; correct the expected 50 and 11 only if the untouched view measures otherwise, and say so in the report
- [ ] **Step 2: Make `lessonBlock` the button to the Behaviour**
- [ ] **Step 3: Request commit verification for `CalendarHomeContainerTests`, watch it pass; `cd iphone && swiftlint` on the file**
- [ ] **Step 4: Commit** — `feat(calendar-lesson-edit): day-page lesson blocks open their event`
- [ ] **Step 5: The build's controller calls `report_project_change`** — `changeId` `cmxgd8ean0001v0g99xwutsta`, subject `C-120`, kinds `["wiring"]`, summary "DayTimeline lesson blocks call the existing onOpenEvent(event.id) on tap, with a button trait; no visual change, no new input", the commit's sha, files `["iphone/MakeReadyUI/DayTimeline.swift"]`

### Task 6: the app state behind a group's lesson
App: iphone
Phase: 2
Recipe: /ios-error-surface
Decisions: D1, D6, D16, D20, D21, D23

**Files:**
- Modify: `iphone/MakeReady/State/Models/CalendarHomeModels.swift` — two optional fields on `CalendarEvent`
- Modify: `iphone/MakeReady/UI2/Containers/Calendar/CalendarHomeMapper.swift` — `event(forScreenId:in:)`; the header comment's D14 line
- Modify: `iphone/MakeReady/State/Actions/ActivityActions.swift` — `.locked`, `reloadVersion(id:)`, `apply` no longer private
- Modify: `iphone/MakeReady/State/Actions/EnrollmentActions.swift` — `openScheduledLessonVersion(scheduleId:)`
- Modify: `iphone/MakeReady/State/AppState.swift:749-765` — D20 in `refreshLessonSummary`
- Modify: `iphone/MakeReady/Services/Video/VideoUploadController.swift:594` — `.locked` is a refusal
- Test: `CalendarActionsTests.swift`, `CalendarHomeMapperTests.swift`, `ActivityActionsTests.swift`, `EnrollmentBrowseActionsTests.swift`, `VideoUploadControllerTests.swift`, and the four `ActivityActionsProtocol` doubles (editor, poll, write, youtube) in `iphone/MakeReadyCaptureTests/`

**Interfaces:**
- Consumes the frozen contract: `scheduledLessonId` and `lessonVersionId` on each calendar event (string or null); `GET /api/scheduled-lessons/:id/version` returning `version`, `activities`, `media`, `locked`; 409 `LOCKED` on a draft write.
- Produces:
  - `CalendarEvent.scheduledLessonId`, `CalendarEvent.lessonVersionId` — optional strings, declared `var … = nil` after `dayNumber`
  - `CalendarHomeMapper.event(forScreenId:in:)` — a screen id and the window (or nil) in, the `CalendarEvent` or nil out
  - `ActivityActionsError.locked`
  - `reloadVersion(id:)` on `ActivityActionsProtocol` and `ActivityActions` — loads that version into the stores and returns its activities in order
  - `EnrollmentActions.openScheduledLessonVersion(scheduleId:)` — returns the version id and whether it is locked, as `ScheduledLessonVersion` with `id` and `locked`
  - in the doubles: `versionReloads`, the ids asked for; `ScriptedActivityActions.Failure.locked`

**Behaviour:**
- a payload without the two fields, or with null, decodes nil (SC1)
- `event-N` is the Nth event, from 1, of `window.events`; any other text, 0, or past the end is nil (D23)
- 409 with code `LOCKED` throws `ActivityActionsError.locked`; the upload queue treats it as a refusal, with no retry (D6)
- `openScheduledLessonVersion` writes the version, its activities and media into the same stores `loadVersion` does, through the one `apply` (D1)
- in the same call it puts the returned version id on every event of `calendarWindow` with that `scheduledLessonId`, keeping the window's bounds, order and `loadedAt`, and calls `dropBrowseCaches` for the version's enrollment when it has one (D21)
- `refreshLessonSummary` returns early for a version with an `enrollmentId`, and for a published version when `draftVersionId(forLesson:)` is non-nil or the lesson's `publishedVersionId` names another version (D20)
- `reloadVersion(id:)` never asks for a draft (D16)
- the Actions throw; the container that asked surfaces (global constraint, /ios-error-surface)

**Pattern:**
- `iphone/MakeReady/State/Actions/EnrollmentActions.swift:300-318` — a status-keeping read beside `dropBrowseCaches`

**Tests:**
- Decoding, beside `testDecodesTheLessonFields` in `CalendarActionsTests.swift` (`json` there has neither field) (SC1)

```swift
func testDecodesTheScheduleFieldsAndTheirAbsence() throws {
    let linked = json.replacingOccurrences(of: #""enrollmentId":null"#, with: #""enrollmentId":null,"scheduledLessonId":"s1","lessonVersionId":"v1""#)
    let e = try JSONDecoder().decode(CalendarEventsResponse.self, from: Data(linked.utf8)).events[0]
    XCTAssertEqual([e.scheduledLessonId, e.lessonVersionId], ["s1", "v1"])
    let old = try JSONDecoder().decode(CalendarEventsResponse.self, from: Data(json.utf8)).events[0]
    XCTAssertNil(old.scheduledLessonId); XCTAssertNil(old.lessonVersionId)
}
```

- The screen id, in `CalendarHomeMapperTests.swift` (D23)

```swift
func testAScreenIdNamesTheNthEvent() {
    XCTAssertEqual(CalendarHomeMapper.event(forScreenId: "event-1", in: window)?.id, "e1")
    XCTAssertEqual(CalendarHomeMapper.event(forScreenId: "event-3", in: window)?.id, "e3")
    for id in ["event-0", "event-4", "event-", "event-x", "e1", ""] { XCTAssertNil(CalendarHomeMapper.event(forScreenId: id, in: window), id) }
    XCTAssertNil(CalendarHomeMapper.event(forScreenId: "event-1", in: nil))
}
```

- The action, in `EnrollmentBrowseActionsTests.swift`; `seedCalendar()` gives the state a window of two LESSON events on schedules `s1` and `s2`, both on version `v1`; `ownVersionJSON` is the contract's body: version `own` (PUBLISHED, enrollment `e1`), one text activity `a9`, `locked` false (D1, D21)

```swift
func testOpeningAGroupsLessonStoresItAndMovesItsCalendarEvent() async throws {
    try await seedBrowseCaches(); seedCalendar()
    api.stub("GET", "/api/scheduled-lessons/s1/version", json: ownVersionJSON)
    let opened = try await EnrollmentActions(api: api, state: state).openScheduledLessonVersion(scheduleId: "s1")
    XCTAssertEqual(opened.id, "own"); XCTAssertFalse(opened.locked)
    XCTAssertEqual(state.activities(forVersion: "own").map(\.id), ["a9"])
    XCTAssertEqual(state.calendarWindow?.events.map(\.lessonVersionId), ["own", "v1"])
    assertBrowseCachesDropped()
}
```

- The summary, the reload and the code, in `ActivityActionsTests.swift`; `store(_:enrollment:)` puts a PUBLISHED version of `l1` in the state (D20, D16, D6)

```swift
func testAGroupsOrAnOlderPublishedVersionLeavesTheLessonRowAlone() throws {
    try seedLesson(); try seed("mine", position: 0)
    state.refreshLessonSummary(versionId: "v1")
    store("own", enrollment: "en1"); try seed("theirs", position: 0, version: "own")
    store("pub", enrollment: nil); try seed("old", position: 0, version: "pub")
    let before = state.lessons["l1"]
    state.refreshLessonSummary(versionId: "own"); state.refreshLessonSummary(versionId: "pub")
    XCTAssertEqual(state.lessons["l1"], before)
    XCTAssertEqual(state.lessons["l1"]?.activities.map(\.id), ["mine"])
}
func testOnlyTheLessonsOwnPublishedVersionRefreshesIt() throws {
    state.lessons.upsert(Lesson(id: "l1", studyProgramId: "p1", position: 1, publishedVersionId: "pub"))
    for id in ["pub", "older"] { store(id, enrollment: nil); try seed("a-\(id)", position: 0, version: id) }
    state.refreshLessonSummary(versionId: "pub"); state.refreshLessonSummary(versionId: "older")
    XCTAssertEqual(state.lessons["l1"]?.activities.map(\.id), ["a-pub"])
}
func testReloadVersionReturnsThatVersionAndNeverAsksForADraft() async throws {
    // the GET stubbed as in testLoadVersionStoresAPublishedVersion
    let rows = try await actions.reloadVersion(id: "v9")
    XCTAssertEqual(rows.map(\.id), ["a9"])
    XCTAssertEqual(api.calls.map(\.endpoint), ["/api/lesson-versions/v9"])
}
func testASentLessonsWriteThrowsLocked() async {
    api.errorToThrow = APIHTTPError(status: 409, message: nil, details: ["code": "LOCKED"])
    do { try await actions.save(activityId: "a1", title: nil, document: emptyText); XCTFail("saved") } catch { XCTAssertEqual(error as? ActivityActionsError, .locked) }
}
```

- `testEveryPermanentRefusalKeepsTheVideoAndStopsRetrying` in `VideoUploadControllerTests.swift` gains the row below in its `refusals` list (D6)

```swift
("locked", ActivityActionsError.locked),
```

- [ ] **Step 1: Write the listed tests and give the four doubles `reloadVersion(id:)`** — the editor and poll doubles return their `draft` rows, the other two return none
- [ ] **Step 2: Request commit verification for the five test classes, watch them fail** — no member `scheduledLessonId`, `reloadVersion`
- [ ] **Step 3: Implement the model, mapper, Actions, AppState and upload changes to the Behaviour**
- [ ] **Step 4: Request commit verification for the five classes, `ActivitiesEditorContainerTests`, `PollEditorContainerTests`, `WriteEditorContainerTests` and `YoutubeEditorContainerTests`, watch them pass; `cd iphone && swiftlint`**
- [ ] **Step 5: Commit** — `feat(calendar-lesson-edit): app state for a group's own lesson`

### Task 7: the editor can be pinned to one version
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D6, D15, D16

**Files:**
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:77` and `iphone/MakeReady/UI2/Shell/UI2Shell.swift:354` — the destination's optional pin, passed to the container
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift` — `init`, `Model.init`, `resolving`, `load`, `put`'s remap, `pickBible`/`pickType`'s Actions, `followMissingStill`, `deleteActivity`
- Modify: `iphone/MakeReady/UI2/Containers/Programs/ActivityNewContainer.swift:157-197,341-355` — `Actions.pinned(to:)` and `selectBible`'s used passages
- Modify: `iphone/MakeReady/UI2/Containers/Programs/PollEditorContainer.swift:158-175`, `WriteEditorContainer.swift:140-157` — `showLocked`
- Test: `ActivitiesEditorContainerTests.swift`, `ActivityNewContainerTests.swift`, `PollEditorContainerTests.swift`, `WriteEditorContainerTests.swift`, `ActivityEntryTests.swift`

**Interfaces:**
- Consumes: `reloadVersion(id:)`, `ActivityActionsError.locked`, and the doubles' `versionReloads` (Task 6).
- Produces:
  - `UI2Destination.activitiesEditor(activityId:pinnedVersionId:)` — the second a string or nil, default nil
  - `ActivitiesEditorContainer(activityId:pinnedVersionId:)`, whose `route` carries the pin so Done and Back pop that page
  - `ActivitiesEditorContainer.Model` — `pinnedVersionId` (string or nil) on `init` and on `resolving(activityId:pinnedVersionId:app:)`; `newActivityActions` readable by tests
  - `ActivityNewContainer.Actions.pinned(to:)` — a version id in, Actions out; `Actions.pinnedVersionId` (string or nil, default nil, last member)

**Behaviour:**
- the pin is carried by the destination and never inferred from a version's `enrollmentId`; without one, every path is as today (D16)
- pinned, the Model opens from the store when the activity is in the pinned version, whatever that version's status; otherwise `load` calls `reloadVersion(id:)` with the pin and takes the row with the same id, else the same `activityKey`, else the Load-failed state (D16)
- pinned, `remapToTheNewDraft`, `followMissingStill` and `deleteActivity`'s retry call `reloadVersion(id:)` instead of `reloadDraft(lessonId:)`, and `lessonVersionId` stays the pin, even when the reload comes back empty (D16)
- pinned, the grid and the Bible save get `.pinned(to:)`: `draftVersionId` answers the pin at once, `reloadDraftVersionId` reloads that version and answers the pin, and the create, reorder and update calls are the live ones; neither reads `AppState.draftVersionId(forLesson:)` (D16)
- `selectBible` reads its used passages from `actions.pinnedVersionId` when set, else the draft as today (D16)
- a save refused with `.locked` goes straight to the existing "Couldn't save activity" alert, with no reload and no second PUT (D6)
- the poll's and the write's `showLocked` call `reloadVersion(id:)` with the activity's `lessonVersionId` when that stored version isn't a draft, else `reloadDraft` as today (D16)

**Tests:**
- In `ActivitiesEditorContainerTests.swift`, with `pinned(_:version:)` building a Model on `a1`/`k1`, lesson `l1`, that version as `pinnedVersionId` and `lessonVersionId`, and a silent log. Opening (D16)

```swift
func testAPinnedPublishedVersionOpensFromTheStore() {
    let model = ActivitiesEditorContainer.Model.resolving(activityId: "a1", pinnedVersionId: "v1", app: appWithActivityOutsideADraft())
    XCTAssertEqual(model.phase, .ready)
    XCTAssertEqual([model.activityId, model.lessonVersionId, model.lessonId], ["a1", "v1", "l1"])
    XCTAssertEqual(ActivitiesEditorContainer.Model.resolving(activityId: "a1", app: appWithActivityOutsideADraft()).phase, .loading)
}
func testAPinnedLoadReadsItsVersionAndNeverTheDraft() async {
    let actions = ScriptedActivityActions(draft: .withActivity(id: "a2", key: "k1"))
    let model = ActivitiesEditorContainer.Model(activityId: "a2", activityKey: "", phase: .loading, pinnedVersionId: "v2", actions: actions, log: { _, _ in })
    await model.load(app: AppState())
    XCTAssertEqual(model.phase, .ready); XCTAssertEqual(model.lessonVersionId, "v2")
    XCTAssertEqual(actions.versionReloads, ["v2"]); XCTAssertEqual(actions.reloads, 0)
}
```

- Saving: the remap and the lock (D16, D6)

```swift
func testAPinnedSaveRetriesOnItsOwnVersion() async {
    let actions = ScriptedActivityActions(save: [.failure(.notDraft), .success], draft: .withActivity(id: "a1", key: "k1"))
    let model = pinned(actions, version: "v2")
    model.changeBackground(.colour("#FF0000")); await model.done()
    XCTAssertEqual(actions.savedIds, ["a1", "a1"]); XCTAssertNil(model.saveError)
    XCTAssertEqual(actions.versionReloads, ["v2"]); XCTAssertEqual(actions.reloads, 0)
}
func testALockedSaveShowsTheAlertAtOnce() async {
    let actions = ScriptedActivityActions(save: [.failure(.locked)])
    let model = pinned(actions, version: "v2")
    model.changeBackground(.colour("#FF0000")); await model.done()
    XCTAssertEqual(model.saveError?.message, "Couldn't save activity")
    XCTAssertEqual(actions.savedIds, ["a1"]); XCTAssertEqual(actions.versionReloads, []); XCTAssertEqual(actions.reloads, 0)
}
```

- Deleting and the missing still; `videoEditor` gains a `pin` argument, and the app also holds a program draft `ver9` of `l1` (D16)

```swift
func testAPinnedDeleteRetryAndStillStayOnTheirVersion() async {
    let app = appWithDraft([videoActivity("a", key: "k-a", version: "ver1")])
    app.lessonVersions.upsert(LessonVersion(id: "ver9", lessonId: "l1", enrollmentId: nil, number: 9, status: .draft, title: nil, estimatedSeconds: nil, publishedAt: nil))
    let actions = ScriptedActivityActions(deleteSteps: [.failure(.gone)], draft: [])
    let model = videoEditor(app: app, actions: actions, at: "a", pin: "ver1")
    model.readDeleteEverywhere = { _ in .allowed }; model.readVersionStatus = { _ in .published }
    model.waitForVideo = { _ in true }
    await model.followMissingStill(app: app)
    await model.openDeleteConfirm(app: app); await model.removeVideo(everywhere: false, app: app)
    XCTAssertEqual(actions.versionReloads, ["ver1", "ver1"]); XCTAssertEqual(actions.reloads, 0)
    XCTAssertEqual(model.lessonVersionId, "ver1")
}
```

- Creating: the Actions the editor hands the grid (D16)

```swift
func testThePinnedGridCreatesInItsVersion() async throws {           // ActivitiesEditorContainerTests
    XCTAssertEqual(pinned(ScriptedActivityActions(), version: "v2").newActivityActions.pinnedVersionId, "v2")
    XCTAssertNil(ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1").newActivityActions.pinnedVersionId)
}
func testPinnedActionsAnswerThePinWhateverTheLessonsDraftIs() async throws {  // ActivityNewContainerTests
    AppState.shared.lessons.upsert(Lesson(id: "pin-l", position: 1, draftVersionId: "program-draft"))
    defer { AppState.shared.lessons.remove("pin-l") }
    let id = try await ActivityNewContainer.Actions.pinned(to: "own").draftVersionId("pin-l")
    XCTAssertEqual(id, "own")
}
func testThePinnedBibleTileOutlinesItsOwnVersionsPassages() {                  // ActivityNewContainerTests
    let app = AppState.shared, nav = RecordingNavigator()
    app.activities.upsert(ContentActivity(id: "pin-b", lessonVersionId: "own", activityKey: "k", position: 0, kind: "bible", title: "John", document: BibleEditorTests.bibleDoc, estimatedSeconds: nil))
    defer { app.activities.remove("pin-b") }
    let model = ActivityNewContainer.Model(lessonId: "pin-l", actions: .pinned(to: "own"), navigator: nav)
    model.selectBible()
    guard case .bibleBooks(let flowId)? = nav.pushed.first else { return XCTFail("no Books push") }
    defer { app.endBiblePickFlow(flowId) }
    XCTAssertEqual(app.biblePickFlows[flowId]?.used, BibleScripture.used(in: app.activities(forVersion: "own")))
    XCTAssertFalse(app.biblePickFlows[flowId]?.used.isEmpty ?? true)
}
```

- The sub-editors' lock, on a published stored version; the write editor's twin uses `appWithWrite` with a `status` argument and `.writeLocked` (D16)

```swift
func testPollLockedOnAPublishedVersionReloadsThatVersion() async {
    AppState.shared.lessonVersions.upsert(LessonVersion(id: "v1", lessonId: "l1", enrollmentId: "en1", number: 2, status: .published, title: nil, estimatedSeconds: nil, publishedAt: nil))
    let spy = PollActionsSpy(saveError: ActivityActionsError.pollLocked, draft: [lockedRow(count: 3)])
    let model = PollEditorContainer.Model(activityId: "p", actions: spy.actions, report: { _ in XCTFail("banner") })
    await model.save(samplePoll)
    XCTAssertEqual(spy.versionReloads, ["v1"]); XCTAssertEqual(spy.draftReloads, 0); XCTAssertEqual(model.state.responseCount, 3)
}
func testWriteLockedOnAPublishedVersionReloadsThatVersion() async {
    let spy = WriteActionsSpy(saveError: ActivityActionsError.writeLocked)
    let model = WriteEditorContainer.Model(activityId: "w", app: appWithWrite(background: "#123456", status: .published), actions: spy, report: { _ in XCTFail("banner") })
    await model.save(.init(title: "T", description: "", required: true))
    XCTAssertEqual(spy.versionReloads, ["v1"]); XCTAssertEqual(spy.draftReloads, 0)
}
```

- The destination, in `ActivityEntryTests.swift` (D16)

```swift
func testThePinIsPartOfTheEditorsDestination() {
    let pinned = UI2Destination.activitiesEditor(activityId: "a", pinnedVersionId: "v")
    XCTAssertTrue(pinned.isFullScreen)
    XCTAssertNotEqual(pinned, .activitiesEditor(activityId: "a"))
    XCTAssertEqual(UI2Destination.activitiesEditor(activityId: "a"), .activitiesEditor(activityId: "a", pinnedVersionId: nil))
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Request commit verification for the five test classes, watch them fail** — no argument `pinnedVersionId`
- [ ] **Step 3: Implement the pin to the Behaviour**; every remaining `reloadDraft(` and `draftVersionId(forLesson:` there is on an unpinned path
- [ ] **Step 4: Request commit verification for the five classes and `BibleEditorTests`, watch them pass; `cd iphone && swiftlint`**
- [ ] **Step 5: Commit** — `feat(calendar-lesson-edit): the activities editor can be pinned to one version`

### Task 8: the calendar's lesson menu, with Preview and Edit
App: iphone
Phase: 2
Recipe: /present-overlay
Decisions: D2, D3, D5, D7, D15, D16, D21, D22, D23

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift` — the rows, the calls it makes and the model that runs the chosen row
- Modify: `iphone/MakeReady/UI2/Containers/Calendar/CalendarHomeContainer.swift` — `onOpenEvent`, the navigator and the menu presentation
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — the two new files in their targets, as the sibling files are
- Test: `iphone/MakeReadyCaptureTests/CalendarLessonMenuTests.swift` (new)

**Interfaces:**
- Consumes: `CalendarHomeMapper.event(forScreenId:in:)`, `openScheduledLessonVersion(scheduleId:)`, `reloadVersion(id:)` (Task 6); `.activitiesEditor(activityId:pinnedVersionId:)` (Task 7); the existing `.activityViewer(lessonVersionId:activityId:)`.
- Produces:
  - `CalendarLessonMenu.rows` — the four `ActionMenuOverlay.ActionItem`s; `CalendarLessonMenu.Choice` — `preview`, `edit`, `reschedule`, `cancel`, raw values the labels
  - `CalendarLessonMenu.Ops` — `loadVersion` (a version id in, its activities out) and `openVersion` (a schedule id in, the version id and its activities out), both async and throwing, with a `live` value over the Actions
  - `CalendarLessonMenu.Model` — `isOpen`, `open(_:)` taking an optional `CalendarEvent`, `choose(_:)` taking a label, `dismiss()`, `hidden()` (async), and a settable `push` taking a `UI2Destination`; `init` takes `ops` and `report`, defaulting to live and the banner

**Behaviour:**
- only an event whose `type` is `LESSON` with a `scheduledLessonId` opens the menu, from a block or an all-day chip; anything else does nothing (D2)
- the rows, in order, all `.standard` and all enabled even on a sent lesson: `eye` Preview lesson · `pencil` Edit lesson · `calendar-days` Reschedule lesson · `x-circle` Cancel lesson; no title; the overlay's own Done stays (D2, D7, D22)
- the event is read from `AppState.shared.calendarWindow` at the tap and held, so a refresh under an open menu can't change the lesson (D23)
- a chosen row runs from `onHidden`, once the menu has slid away; Done or a tap outside runs nothing (D22)
- Preview loads the event's `lessonVersionId` every time, then pushes the viewer on its first activity by position; it creates nothing (D3)
- Edit opens the group's version, then pushes the editor on its first activity by position, pinned to the returned version id, locked or not (D16, D6)
- a version with no activities pushes nothing, in both (D3, D15)
- Reschedule and Cancel make no call and push nothing (D5)
- while the menu is open, sliding away or a call is running, another tap does nothing (§iphone Edit)
- a failed load or open calls `report`: the banner "Couldn't open the lesson", with no push; a cancellation is silent (§iphone Actions)
- the next tap after an Edit previews the group's version (D21)

**Pattern:**
- `iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:182-200,445-452` — `actionMenuPresentation`, the pending choice and `onHidden`; `ActivitySlideMenu.swift` — rows, Choice and Ops in one file

**Tests:**
- Helpers: `lesson(schedule:version:type:)` builds a `CalendarEvent`; `make(...)` returns a Model over recording Ops (each call appended to `calls` as `load v1` / `open s1`), a `pushed` list and a `failures` count; `run(_:_:)` opens the event, chooses the label and awaits `hidden()`. Rows (D2, D7, D22)

```swift
func testTheMenuHasItsFourRowsInOrder() {
    XCTAssertEqual(CalendarLessonMenu.rows.map(\.label), ["Preview lesson", "Edit lesson", "Reschedule lesson", "Cancel lesson"])
    XCTAssertEqual(CalendarLessonMenu.rows.map(\.glyph), ["eye", "pencil", "calendar-days", "x-circle"])
    XCTAssertTrue(CalendarLessonMenu.rows.allSatisfy { $0.enabled && $0.tone == .standard && GlyphName(rawValue: $0.glyph) != nil })
}
```

- What opens it (D2)

```swift
func testOnlyAScheduledLessonOpensTheMenu() {
    for event in [nil, lesson(schedule: nil), lesson(type: "MEETING")] {
        let t = make(); t.model.open(event); XCTAssertFalse(t.model.isOpen)
    }
    let t = make(); t.model.open(lesson()); XCTAssertTrue(t.model.isOpen)
}
```

- Preview and Edit, with Ops returning rows out of order (`b` at 1, `a` at 0) and `openVersion` answering `own` (D3, D16)

```swift
func testPreviewPushesTheViewerOnTheFirstActivity() async {
    let t = make(); await run(t, "Preview lesson")
    XCTAssertEqual(t.calls, ["load v1"])
    XCTAssertEqual(t.pushed, [.activityViewer(lessonVersionId: "v1", activityId: "a")])
}
func testEditPushesTheEditorPinnedToTheReturnedVersion() async {
    let t = make(); await run(t, "Edit lesson")
    XCTAssertEqual(t.calls, ["open s1"])
    XCTAssertEqual(t.pushed, [.activitiesEditor(activityId: "a", pinnedVersionId: "own")])
}
```

- The rows and lessons that do nothing, and Done (D5, D3, D15, D22)

```swift
func testRescheduleCancelDoneAndEmptyLessonsDoNothing() async {
    for label in ["Reschedule lesson", "Cancel lesson"] {
        let t = make(); await run(t, label)
        XCTAssertFalse(t.model.isOpen); XCTAssertEqual(t.calls, []); XCTAssertTrue(t.pushed.isEmpty)
    }
    for label in ["Preview lesson", "Edit lesson"] {
        let t = make(activities: []); await run(t, label)
        XCTAssertTrue(t.pushed.isEmpty); XCTAssertEqual(t.failures, 0)
    }
    let t = make(); t.model.open(lesson()); t.model.dismiss(); await t.model.hidden()
    XCTAssertEqual(t.calls, []); t.model.open(lesson()); XCTAssertTrue(t.model.isOpen)
}
```

- Timing, the held event, double taps and failure (D22, D23, §iphone)

```swift
func testTheRowRunsOnlyOnceTheMenuHasHiddenAndForTheHeldLesson() async {
    let t = make(); t.model.open(lesson()); t.model.open(lesson(schedule: "s2", version: "v2"))
    t.model.choose("Preview lesson")
    XCTAssertFalse(t.model.isOpen); XCTAssertEqual(t.calls, [])
    t.model.open(lesson(schedule: "s2", version: "v2")); XCTAssertFalse(t.model.isOpen)
    await t.model.hidden()
    XCTAssertEqual(t.calls, ["load v1"])
}
func testATapWhileALessonIsOpeningIsIgnored() async {
    let gate = Gate(), t = make(gate: gate)                 // openVersion waits on the gate
    t.model.open(lesson()); t.model.choose("Edit lesson")
    let running = Task { await t.model.hidden() }
    await gate.entered()
    t.model.open(lesson()); XCTAssertFalse(t.model.isOpen)
    gate.release(); await running.value
    XCTAssertEqual(t.pushed.count, 1)
}
func testAFailureReportsOnceAndACancellationNever() async {
    let failed = make(error: URLError(.timedOut)); await run(failed, "Edit lesson"); await run(failed, "Preview lesson")
    XCTAssertEqual(failed.failures, 2); XCTAssertTrue(failed.pushed.isEmpty)
    let cancelled = make(error: CancellationError()); await run(cancelled, "Edit lesson")
    XCTAssertEqual(cancelled.failures, 0)
}
```

- Preview after Edit — the window through the real Action: `AppState.shared.calendarWindow` holds lesson `s1` on `v1`; `openVersion` is `EnrollmentActions(api: stub).openScheduledLessonVersion` on a stub answering version `own`; the second tap re-reads the window (D21, D23)

```swift
func testPreviewAfterEditUsesTheGroupsVersion() async {
    let t = makeOverStub(versionId: "own")
    for label in ["Edit lesson", "Preview lesson"] {
        await run(t, label, event: CalendarHomeMapper.event(forScreenId: "event-1", in: AppState.shared.calendarWindow))
    }
    XCTAssertEqual(t.calls.last, "load own")
}
```

- [ ] **Step 1: Write the listed tests in the new file, and add both new files to the project**
- [ ] **Step 2: Request commit verification for `CalendarLessonMenuTests`, watch it fail** — cannot find `CalendarLessonMenu`
- [ ] **Step 3: Implement `CalendarLessonMenu` and wire it in `CalendarHomeContainer` to the Behaviour**
- [ ] **Step 4: Request commit verification for `CalendarLessonMenuTests`, `CalendarHomeContainerTests` and `CalendarHomeMapperTests`, watch them pass; `cd iphone && swiftlint`; run the `/transition-review` checks on the diff**
- [ ] **Step 5: Commit** — `feat(calendar-lesson-edit): lesson menu on the calendar with Preview and Edit`
