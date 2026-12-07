# calendar-home — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** The UI 2.0 Calendar tab shows the d2m-built `CalendarHomeScreen`, filled with every event in the groups the leader manages, over a ±24-month window from one new server read.

**Architecture:** The server adds `GET /api/calendar/events` (a thin route over `calendarService`) that returns each event with its local day already worked out, plus a `calendar-home` fixture layer; its phase close freezes the contract. The iPhone then adds `CalendarActions` + `AppState.calendarWindow` + a pure `CalendarHomeMapper`, and finally a `CalendarHomeContainer` that the shell renders on the Calendar tab, with the shell's own TabBar hidden there and the add menu re-hosted so it survives.

**Tech Stack:** server — Express, zod, Prisma, Vitest + supertest, fixture layers. iphone — Swift 5 / SwiftUI, `@Observable` AppState + Actions, XCTest in MakeReadyCaptureTests.

**Spec:** `docs/features/calendar-home/SPEC.md`

## Global Constraints


- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(calendar-home): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.


## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–3 | `GET /api/calendar/events` returns managed-group events with their local day, the `calendar-home` fixture fills it, and the contract is frozen |
| 2 | iphone | 4–5 | the calendar window loads into `AppState` and maps into the screen's `State` |
| 3 | iphone | 6–7 | the Calendar tab renders the screen with one tab bar and a working + menu |

---

### Task 1: calendarService pure helpers — range, local day, end time
App: server
Phase: 1
Recipe: /api
Decisions: D4, D6, D10, D12, D16

**Files:**
- Create: `server/src/services/calendarService.ts` — the `CalendarEvent` type, `parseRange`, `toCalendarEvent`, `compareCalendarEvents`, `MAX_CALENDAR_SPAN_DAYS` (Task 2 adds `listEvents` here)
- Test: `server/src/services/__tests__/calendar-service.test.ts` — the pure helpers

**Interfaces:**
- Produces the frozen contract type, verbatim from SPEC §Contract:

```ts
export interface CalendarEvent {
  id: string
  groupId: string
  groupName: string
  type: 'LESSON' | 'MEETING' | 'ONLINE' | 'DEADLINE' | 'SOCIAL' | 'OTHER'
  title: string
  localDate: string          // YYYY-MM-DD
  startTime: string | null   // HH:mm; null iff isAllDay
  endTime: string | null     // HH:mm; null iff isAllDay; endTime < startTime = crosses midnight
  isAllDay: boolean
  timezone: string | null
  locationName: string | null
  externalUrl: string | null
  isRecurring: boolean
  enrollmentId: string | null
}
```

- Produces: `MAX_CALENDAR_SPAN_DAYS` = `1500`; `parseRange` — takes `start` and `end` as `string | undefined`, returns `{ start, end }` (both `YYYY-MM-DD`) or `null` meaning 400 "Invalid date range"; `CalendarEventRow` — the Prisma select shape: `id, groupId, type, title, date, startTime, endTime, isAllDay, timezone, locationName, externalUrl, recurrenceGroupId, enrollmentId`, `group: { name }`, `enrollment: { timezone } | null`; `toCalendarEvent` — takes a `CalendarEventRow` and the request `tz`, returns a `CalendarEvent`; `compareCalendarEvents` — a sort comparator over two `CalendarEvent`s.

**Behaviour:**
- `parseRange`: `null` when either is missing, not `YYYY-MM-DD`, not a real date (`2026-02-30`), `end < start`, or `(end − start) + 1 > 1500` days; inclusive span (D4). Copy `isRealDate` from `services/home-dashboard.ts:128-129`.
- `localDate` = `localDate(row.date, zone)` from `utils/timezone.ts`, zone = the first of `row.timezone`, `row.enrollment?.timezone`, the request `tz`, `'UTC'` that `isValidTimezone` accepts — a stored zone Intl rejects is skipped, so one bad row never fails the whole read (D6).
- `isAllDay` = `row.isAllDay || row.startTime == null`; when true, `startTime` and `endTime` are `null` (§Contract).
- Timed with `row.endTime == null` → `endTime` = start + 60 minutes, capped at `'23:59'` (D16):

```ts
const [h, m] = startTime.split(':').map(Number)
const mins = h * 60 + m + 60
endTime = mins > 23 * 60 + 59 ? '23:59' : `${String(Math.floor(mins / 60)).padStart(2, '0')}:${String(mins % 60).padStart(2, '0')}`
```

- A stored `endTime` is returned unchanged, including one earlier than `startTime` (§Contract).
- `isRecurring` = `row.recurrenceGroupId != null`; `groupName` = `row.group.name`; `timezone` = `row.timezone` (§Contract).
- `compareCalendarEvents` orders by `localDate`, then all-day first, then `startTime`, then `title`, then `id` — plain code-unit `<` / `>` comparison, never `localeCompare` (D10).
- 🔶 **build-time risk F5** (copied from SPEC §Findings): LESSON dates from the older weekday walk (`enrollment-schedule.ts:31-49`, `enrollment-sync.ts:150`) and `recurrence.ts:15-35` step with `setDate` in the server zone; across a DST fall-back a local-midnight instant drifts an hour and D6 places it the day before. Add the DST test below and **record in your report what it shows**; no rounding without an owner ruling.

**Tests:** (helper `row(over)` builds a `CalendarEventRow` with `type 'MEETING'`, `title 'T'`, `group { name: 'G' }`, `enrollment: null`, every nullable field `null`, `isAllDay false`)

```ts
it('places a Sydney lesson at local midnight on its own day', () => {
  const r = row({ type: 'LESSON', date: new Date('2026-03-09T13:00:00Z'), startTime: '08:00', enrollment: { timezone: 'Australia/Sydney' }, enrollmentId: 'en1' })
  expect(toCalendarEvent(r, 'America/Chicago').localDate).toBe('2026-03-10')
})
it('places a Chicago lesson at local midnight on its own day', () => {
  const r = row({ type: 'LESSON', date: new Date('2026-03-10T05:00:00Z'), startTime: '08:00', enrollment: { timezone: 'America/Chicago' } })
  expect(toCalendarEvent(r, 'UTC').localDate).toBe('2026-03-10')
})
it('uses Event.timezone before the enrollment zone', () => {
  const r = row({ date: new Date('2026-03-10T03:00:00Z'), startTime: '22:00', endTime: '23:00', timezone: 'America/Chicago', enrollment: { timezone: 'Australia/Sydney' } })
  expect(toCalendarEvent(r, 'UTC')).toMatchObject({ localDate: '2026-03-09', startTime: '22:00', endTime: '23:00', timezone: 'America/Chicago', isAllDay: false })
})
it('falls back to the request tz for a null-zone event', () => {
  const r = row({ date: new Date('2026-03-09T20:00:00Z'), startTime: '07:00' })
  expect(toCalendarEvent(r, 'Australia/Sydney').localDate).toBe('2026-03-10')
  expect(toCalendarEvent(r, 'UTC').localDate).toBe('2026-03-09')
})
it('skips an invalid stored zone', () => {
  const r = row({ date: new Date('2026-03-09T20:00:00Z'), timezone: 'Not/AZone' })
  expect(toCalendarEvent(r, 'Australia/Sydney').localDate).toBe('2026-03-10')
})
it('nulls both times on an all-day event', () => {
  expect(toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), isAllDay: true, startTime: '09:00', endTime: '10:00' }), 'UTC'))
    .toMatchObject({ isAllDay: true, startTime: null, endTime: null })
  expect(toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), endTime: '10:00' }), 'UTC'))
    .toMatchObject({ isAllDay: true, startTime: null, endTime: null })
})
it('marks a recurring row and passes group, location and url through', () => {
  const e = toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), recurrenceGroupId: 's1', locationName: 'Hall', externalUrl: 'https://x.test', group: { name: 'Men' } }), 'UTC')
  expect(e).toMatchObject({ isRecurring: true, locationName: 'Hall', externalUrl: 'https://x.test', groupName: 'Men' })
  expect(toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z') }), 'UTC').isRecurring).toBe(false)
})
it('fills a missing end with start + 60, capped at 23:59 (D16)', () => {
  const at = (startTime: string) => toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), startTime }), 'UTC').endTime
  expect(at('08:00')).toBe('09:00')
  expect(at('22:59')).toBe('23:59')
  expect(at('23:30')).toBe('23:59')
  expect(at('23:59')).toBe('23:59')
})
it('keeps a stored overnight end', () => {
  expect(toCalendarEvent(row({ date: new Date('2026-03-10T12:00:00Z'), startTime: '22:00', endTime: '01:00' }), 'UTC').endTime).toBe('01:00')
})
it('records where a lesson one hour off local midnight across the DST fall-back lands (F5)', () => {
  // 2026-11-02 local midnight in Chicago is 06:00Z; a setDate walk from CDT leaves 05:00Z (23:00 the day before).
  const r = row({ type: 'LESSON', date: new Date('2026-11-02T05:00:00Z'), startTime: '08:00', enrollment: { timezone: 'America/Chicago' } })
  expect(toCalendarEvent(r, 'UTC').localDate).toBe('2026-11-01')
})
it('parseRange accepts the inclusive 1,500-day boundary and refuses each bad input', () => {
  expect(parseRange('2024-01-01', '2028-02-08')).toEqual({ start: '2024-01-01', end: '2028-02-08' }) // 1,500 days
  expect(parseRange('2024-01-01', '2028-02-09')).toBeNull()                                         // 1,501
  expect(parseRange('2026-03-10', '2026-03-10')).toEqual({ start: '2026-03-10', end: '2026-03-10' })
  expect(parseRange(undefined, '2026-03-10')).toBeNull()
  expect(parseRange('2026-03-10', undefined)).toBeNull()
  expect(parseRange('2026-3-10', '2026-03-12')).toBeNull()
  expect(parseRange('2026-02-30', '2026-03-12')).toBeNull()
  expect(parseRange('2026-03-12', '2026-03-10')).toBeNull()
})
it('orders by day, all-day first, start, title, id (D10)', () => {
  const e = (id: string, localDate: string, startTime: string | null, title: string) =>
    ({ id, localDate, startTime, isAllDay: startTime == null, title } as CalendarEvent)
  const list = [e('5', '2026-03-11', null, 'A'), e('4', '2026-03-10', '09:00', 'B'), e('3', '2026-03-10', '09:00', 'A'),
    e('2b', '2026-03-10', '08:00', 'A'), e('2a', '2026-03-10', '08:00', 'A'), e('1', '2026-03-10', null, 'Z')]
  expect(list.sort(compareCalendarEvents).map((x) => x.id)).toEqual(['1', '2a', '2b', '3', '4', '5'])
})
```

- [ ] **Step 1: Write the listed tests** — in `server/src/services/__tests__/calendar-service.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/calendar-service.test.ts`, watch them fail** — module not found
- [ ] **Step 3: Implement the Interfaces in `server/src/services/calendarService.ts` to the Behaviour** (if the F5 test's expectation is wrong, keep the test, correct the expected day to what the code shows, and say so in the report — it documents behaviour, it does not fix it)
- [ ] **Step 4: Run the same command, watch them pass**; `cd server && npx --no-install tsc --noEmit`
- [ ] **Step 5: Commit** — `feat(calendar-home): calendarService range, local day and end-time helpers`

### Task 2: `listEvents` and `GET /api/calendar/events`
App: server
Phase: 1
Recipe: /api
Decisions: D6, D10, D11, D12, D15

**Files:**
- Modify: `server/src/services/calendarService.ts` — add `listEvents`
- Create: `server/src/routes/calendar.ts` — the thin route
- Modify: `server/src/index.ts:50-55, 521` — import and `app.use('/api/calendar', calendarRoutes)` next to `/api/home`
- Test: `server/src/routes/__tests__/calendar-events.request.test.ts` — validation and 401, service mocked
- Test: `server/test/calendar-events.test.ts` — real-DB scope, filters, order and range edge

**Interfaces:**
- Consumes: `toCalendarEvent`, `compareCalendarEvents`, `parseRange`, `CalendarEventRow` from Task 1; `groupManageFilter` from `services/permission.ts:342`; `isValidTimezone` from `utils/timezone.ts`.
- Produces: `listEvents` — takes `userId`, `orgId`, `start`, `end` (`YYYY-MM-DD`) and `tz`, returns `Promise<CalendarEvent[]>`; the route `GET /api/calendar/events` exactly as SPEC §Contract's row.

**Behaviour:**
- 🔴 Authorization (D11) — the whole rule, in the service:

```ts
where: {
  isActive: true,
  date: { gte: startUtcMidnight - 1 day, lt: endUtcMidnight + 2 days },   // D12 pad, UTC
  group: { organizationId: orgId, isActive: true, ...(await groupManageFilter(userId)) },
}
```

  A super admin (filter `{}`) sees the requested org only; an org the caller cannot manage returns `[]`, never 404 (D11).
- `select` only the `CalendarEventRow` fields (F2: narrow select on `@@index([groupId, date])`).
- After mapping with `toCalendarEvent(row, tz)`, keep rows whose `localDate` is in `[start, end]` (string compare), then sort with `compareCalendarEvents` (D12, D10).
- Route zod query: `organizationId: z.string().min(1).max(64)`, `start: z.string().max(10).optional()`, `end: z.string().max(10).optional()`, `tz: z.string().min(1).max(64).default('UTC')` — every param declared (D15).
- Order of answers: no `req.user.id` → `401 { success: false, error: 'Not authenticated' }`; zod failure or `!isValidTimezone(tz)` → `400 { success: false, error: 'Invalid query' }`; `parseRange` null → `400 { success: false, error: 'Invalid date range' }`; else `200 { success: true, events }`; a thrown error → `500 { success: false, error: 'Failed to load calendar events' }` with `console.error` (§Contract, D15).
- Compact `@openapi` block as `routes/home.ts:73-88`.

**Pattern:**
- `server/src/routes/home.ts:14-100` — zod query, `callerOf`, envelopes
- `server/src/routes/__tests__/home-days-group.request.test.ts:1-50` — `appAs`, mocked service
- `server/test/group-authorization.test.ts:1-60`, `server/test/helpers/api-auth.ts` — real users with API keys, org + `Role` + `UserRole`

**Tests:** mocked request test (`listEvents` mocked to resolve `[]`):

```ts
it('401s without a user id', async () => {
  const res = await request(appAs({ isActive: true })).get('/api/calendar/events?organizationId=o1&start=2026-03-01&end=2026-03-31')
  expect(res.status).toBe(401)
})
it('400s Invalid query without organizationId', async () => {
  const res = await request(appAs({ id: 'u1', isActive: true })).get('/api/calendar/events?start=2026-03-01&end=2026-03-31')
  expect(res.status).toBe(400)
  expect(res.body).toMatchObject({ success: false, error: 'Invalid query' })
})
it('400s Invalid query on a bad tz', async () => {
  const res = await request(appAs({ id: 'u1', isActive: true })).get('/api/calendar/events?organizationId=o1&start=2026-03-01&end=2026-03-31&tz=Not%2FAZone')
  expect(res.body).toMatchObject({ success: false, error: 'Invalid query' })
})
it.each(['', 'start=2026-03-31&end=2026-03-01', 'start=2024-01-01&end=2028-02-09', 'start=2026-02-30&end=2026-03-01'])(
  '400s Invalid date range for %s', async (q) => {
    const res = await request(appAs({ id: 'u1', isActive: true })).get(`/api/calendar/events?organizationId=o1&${q}`)
    expect(res.status).toBe(400)
    expect(res.body).toEqual({ success: false, error: 'Invalid date range' })
    expect(listEvents).not.toHaveBeenCalled()
  })
it('passes user, org, range and tz (default UTC) to the service', async () => {
  const res = await request(appAs({ id: 'u1', isActive: true })).get('/api/calendar/events?organizationId=o1&start=2026-03-01&end=2026-03-31')
  expect(res.body).toEqual({ success: true, events: [] })
  expect(listEvents).toHaveBeenCalledWith('u1', 'o1', '2026-03-01', '2026-03-31', 'UTC')
})
```

Real-DB test (`beforeAll`: `leader` with a role in org A; org B owned by `leader`; org C owned by `stranger`; in A an active group G1 and an inactive group G2; G3 in B; G4 in C; every event at `2026-03-10T12:00Z` with no `timezone` unless stated — `g1Event` is on `2026-03-12`):

```ts
it('401s unauthenticated', async () => {
  expect((await request(app).get(`/api/calendar/events?organizationId=${orgA}&start=2026-03-01&end=2026-03-31`)).status).toBe(401)
})
it('returns only active events in active managed groups of the requested org', async () => {
  const res = await get(leader, orgA, '2026-03-01', '2026-03-31')
  expect(res.status).toBe(200)
  const ids = res.body.events.map((e: any) => e.id)
  expect(ids).toEqual(expect.arrayContaining([g1Event, g1AllDay, g1Early, g1LateA, g1LateB]))
  expect(ids).not.toContain(g1Inactive)     // Event.isActive false
  expect(ids).not.toContain(g2Event)        // Group.isActive false
  expect(ids).not.toContain(g3Event)        // org B, which the leader also manages
})
it('answers an unmanageable org with an empty list', async () => {
  const res = await get(leader, orgC, '2026-03-01', '2026-03-31')
  expect(res.status).toBe(200)
  expect(res.body).toEqual({ success: true, events: [] })
})
it('orders a day all-day first, then start, then title (D10)', async () => {
  const day = (await get(leader, orgA, '2026-03-10', '2026-03-10')).body.events.map((e: any) => e.title)
  expect(day).toEqual(['All day', 'Early 08:00', 'A at 09:00', 'B at 09:00'])
})
it('returns a Sydney event at its range edge exactly once, on its local day (D12)', async () => {
  // edgeEvent: date zonedMidnight('2026-03-01','Australia/Sydney') = 2026-02-28T13:00Z, timezone 'Australia/Sydney', startTime '09:00', endTime '10:00'
  const first = (await get(leader, orgA, '2026-03-01', '2026-03-01')).body.events.filter((e: any) => e.id === edgeEvent)
  expect(first).toHaveLength(1)
  expect(first[0].localDate).toBe('2026-03-01')
  expect((await get(leader, orgA, '2026-02-28', '2026-02-28')).body.events.map((e: any) => e.id)).not.toContain(edgeEvent)
})
```

(`get(user, org, start, end)` = `request(app).get(...).set('Authorization', bearer(user.token))`; the 10 March events other than `g1Event` are titled as the order test reads; `afterAll` deletes what `beforeAll` made.)

- [ ] **Step 1: Write both test files**
- [ ] **Step 2: Run `cd server && npx vitest run src/routes/__tests__/calendar-events.request.test.ts`, watch it fail** — route module missing; the real-DB file fails the same way through the verifier (commit tier)
- [ ] **Step 3: Implement `listEvents`, `routes/calendar.ts` and the mount to the Behaviour**
- [ ] **Step 4: `docker restart makeready-server`; run the request test, watch it pass; request commit verification for both files**; `curl -s -A 'Mozilla/5.0' 'localhost:3010/api/calendar/events?organizationId=x&start=2026-03-01&end=2026-03-31'` → 401
- [ ] **Step 5: Commit** — `feat(calendar-home): GET /api/calendar/events`

### Task 3: `calendar-home` fixture layer, response size, contract freeze
App: server
Phase: 1
Recipe: /api
Decisions: D6, D11, D16

**Files:**
- Create: `server/fixtures/screens/calendar-home.ts` — the `full` scenario (auto-discovered, `runner.ts:89-106`; no index to edit)
- Test: `server/fixtures/__tests__/calendar-home.db.test.ts` — after reset, `listEvents` returns every wired kind
- Modify: `docs/features/calendar-home/MANIFEST.md` — `contract: open` → `contract: frozen <today YYYY-MM-DD>`

**Interfaces:**
- Consumes: `listEvents` from Task 2; `fixtureId`, `FIXTURE_ORG_ID`, `FIXTURE_USER_ID`, `FIXTURE_GROUP_IDS`, `FIXTURE_ENROLLMENT_IDS` from `fixtures/ids.ts`; `zonedTime`, `daysAgo`, `FIXTURE_TZ` from `fixtures/context.ts`; `zonedMidnight`, `localDate` from `src/utils/timezone.ts`.
- Produces: `full(ctx)` in `calendar-home.ts`; nothing a later task consumes by name.

**Behaviour:** (house rule §fixtures: never creates an org, user or group; dates from `ctx.now`; ids `fixtureId('event', n)` with n in 8001–8099 — 1–3 and 7001–7201 are taken; no title contains "Grace"; every non-LESSON row in the future and on `FIXTURE_GROUP_IDS[1]`, so `groups-browse.db.test.ts:83-95` and `search-home.db.test.ts` keep passing). `day(n)` = `localDate` of `ctx.now` in `FIXTURE_TZ` plus n days. Timed non-LESSON rows: `date = zonedTime(day(n), <start hour>)`, `timezone: FIXTURE_TZ`, `createdById: FIXTURE_USER_ID`.
- 8001 MEETING "Leaders huddle", day(2) 18:30–20:00, `locationName 'Fellowship Hall'`
- 8002 ONLINE "Prayer call", day(3) 19:00–20:00, `externalUrl 'https://fixtures.invalid/calendar-home/call'`
- 8003 DEADLINE "Registration closes", day(5), `isAllDay: true`, no times, date `zonedTime(day(5), 0)`
- 8004 SOCIAL "Game night", day(6) `'22:00'`–`'01:00'` (crosses midnight)
- 8005 OTHER "Room setup", day(4) 07:00–07:30
- 8006 MEETING "Sydney partners call", date `zonedMidnight(<the Sydney date of day(8)>, 'Australia/Sydney')`, `timezone 'Australia/Sydney'`, `'09:00'`–`'10:00'` — its `localDate` is the Sydney day, one after the Chicago reading of the same instant (D6)
- 8011–8014 MEETING "Tuesday study", weekly from day(1), `recurrenceFrequency 'WEEKLY'`, `recurrenceCount 4`, `recurrenceGroupId fixtureId('event', 8010)`, `isRecurrenceParent` on the first, 19:00–20:30
- 8021–8023 LESSON "Day k: Morning reading" (k = 1..3) on `FIXTURE_ENROLLMENT_IDS[0]` and that enrollment's group, `date zonedMidnight(day(k − 1), <that enrollment's timezone ?? FIXTURE_TZ>)`, `startTime '08:00'`, no `endTime`, `enrollmentId`, `dayNumber k`, no `timezone` — shaped as `enrollment-sync.ts:226-237` writes them; set `scheduledLessonId` to that enrollment's base `ScheduledLesson` for the same day when one exists and no other event holds it, else leave it null
- 🔶 **build-time risk F2** (copied from SPEC §Findings): a 4-year window for a leader with many groups may be large (≈ 300 B an event). Measure the fixture response for the D4 window (`JSON.stringify` length of `{ success: true, events }`) in the db test and **record the byte count and event count in your report**.

**Pattern:**
- `server/fixtures/screens/search-home.ts:70-108, 140-160` — event rows and the `full` export
- `server/fixtures/__tests__/search-home.db.test.ts` — `openFixturesDb`, `db.run('reset', 'full')`, gated on `TEST_DB_URL`

**Tests:**

```ts
it('fills every kind the calendar wires', async () => {
  const { listEvents } = await import('../../src/services/calendarService.js')
  const today = localDate(new Date(), 'America/Chicago')
  const events = await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, addDays(today, -1), addDays(today, 40), 'America/Chicago')
  expect(new Set(events.map((e) => e.type))).toEqual(new Set(['LESSON', 'MEETING', 'ONLINE', 'DEADLINE', 'SOCIAL', 'OTHER']))
  expect(events.some((e) => e.isAllDay && e.startTime === null)).toBe(true)
  expect(events.filter((e) => e.title === 'Tuesday study' && e.isRecurring)).toHaveLength(4)
  expect(events.find((e) => e.title === 'Game night')).toMatchObject({ startTime: '22:00', endTime: '01:00' })
  expect(events.find((e) => e.title === 'Leaders huddle')?.locationName).toBe('Fellowship Hall')
  expect(events.find((e) => e.title === 'Prayer call')?.externalUrl).toBe('https://fixtures.invalid/calendar-home/call')
  const lesson = events.find((e) => e.title === 'Day 1: Morning reading')
  expect(lesson).toMatchObject({ type: 'LESSON', startTime: '08:00', endTime: '09:00', localDate: today })
}, 180_000)
it('puts the Sydney event on its Sydney day', async () => {
  const { listEvents } = await import('../../src/services/calendarService.js')
  const today = localDate(new Date(), 'America/Chicago')
  const sydney = (await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, addDays(today, -1), addDays(today, 40), 'America/Chicago'))
    .find((e) => e.title === 'Sydney partners call')
  const row = await db.prisma.event.findUniqueOrThrow({ where: { id: fixtureId('event', 8006) }, select: { date: true } })
  expect(sydney?.timezone).toBe('Australia/Sydney')
  expect(sydney?.localDate).toBe(localDate(row.date, 'Australia/Sydney'))
  expect(sydney?.localDate).not.toBe(localDate(row.date, 'America/Chicago'))
}, 180_000)
it('a second reset succeeds with the same event ids', async () => {
  const wanted = [8001, 8002, 8003, 8004, 8005, 8006, 8011, 8012, 8013, 8014, 8021, 8022, 8023].map((n) => fixtureId('event', n))
  const ids = async () => (await db.prisma.event.findMany({ where: { id: { in: wanted } }, orderBy: { id: 'asc' }, select: { id: true } })).map((r) => r.id)
  const first = await ids()
  expect(first).toHaveLength(13)
  await db.run('reset', 'full')
  expect(await ids()).toEqual(first)
}, 180_000)
```

(`addDays` from `fixtures/context.ts`, or a one-line local helper. The response-size measure is a `console.info` in the first test, not an assertion.)

- [ ] **Step 1: Write the test file**
- [ ] **Step 2: Request commit verification for it, watch it fail** — no Tuesday study / missing types
- [ ] **Step 3: Write `server/fixtures/screens/calendar-home.ts` to the Behaviour**; `cd server && npx --no-install tsc --noEmit -p fixtures`
- [ ] **Step 4: Request commit verification (the new file, `groups-browse.db.test.ts`, `search-home.db.test.ts`), watch them pass**; note F2's bytes/events and F5's DST outcome (from Task 1) in the report
- [ ] **Step 5: Record the freeze** — in `docs/features/calendar-home/MANIFEST.md` set the line `contract: frozen <today YYYY-MM-DD>`; from here SPEC §Contract does not change without `/builder:revise`
- [ ] **Step 6: Commit** — `feat(calendar-home): calendar-home fixture layer; contract frozen`

### Task 4: Calendar models, `AppState.calendarWindow`, `CalendarActions`
App: iphone
Phase: 2
Recipe: /ios-error-surface
Decisions: D4, D9, D15

**Files:**
- Create: `iphone/MakeReady/State/Models/CalendarHomeModels.swift` — `CalendarEvent`, `CalendarWindow`, `CalendarEventsResponse`
- Create: `iphone/MakeReady/State/Actions/CalendarActions.swift` — the window load
- Modify: `iphone/MakeReady/State/AppState.swift:175-203` — `var calendarWindow: CalendarWindow?` with the in-memory domains; `:1066` `clearInMemory()` sets it `nil`
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — file reference, group entry and MakeReady Sources entry for each new file, then `ruby iphone/scripts/capture-targets.rb` (`--check` passes)
- Test: `iphone/MakeReadyCaptureTests/CalendarActionsTests.swift`

**Interfaces:**
- Consumes: SPEC §Contract `GET /api/calendar/events` and type `CalendarEvent` (frozen by Task 3).
- Produces: `CalendarEvent` — `Codable`, `Identifiable`, `Equatable`, the §Contract fields with `type`, `localDate`, `startTime`, `endTime` as `String`/`String?` (never `Date`); `CalendarWindow` — `start: String`, `end: String`, `events: [CalendarEvent]`, `loadedAt: Date`; `CalendarEventsResponse` — `success: Bool`, `events: [CalendarEvent]`, `error: String?`; `CalendarActions.init(api:state:onUnauthorized:)` as `SearchActions.swift:12-30`; `CalendarActions.windowRange(now:calendar:)` — static, returns `(start: String, end: String)`; `CalendarActions.loadWindow(now:calendar:)` — `@MainActor async`, returns `Bool`, true when the window was replaced; `AppState.calendarWindow`.

**Behaviour:**
- `windowRange`: start = the first day of the month 24 months before `now`'s month, end = the last day of the month 24 months after, both in `calendar`'s time zone, formatted `yyyy-MM-dd` with `en_US_POSIX` and a Gregorian calendar (D4, D13).
- No `state.organizationId` → return `false`, make no request, record nothing (D15: the container waits for `initialLoad` first).
- Request path, params in this order, values through `DashboardActions.queryValue`: `/api/calendar/events?organizationId=<org>&start=<start>&end=<end>&tz=<calendar.timeZone.identifier>` (D15).
- Success, still current (`!Task.isCancelled && state.initialLoad.isCurrent(generation)`, generation read before the call) → `state.calendarWindow = CalendarWindow(start, end, events, loadedAt: now)`, return `true`; a stale response is dropped (D9).
- Failure: a cancellation (`GroupActions.isCancellation`) records nothing; `AuthStatusPolicy.shouldSignOut(after:)` → `await onUnauthorized()`, records nothing; anything else → `state.recordError(error, context: "calendar", surface: false)` exactly once; the window is kept in every case; return `false` (D9, `SearchActions.swift:201-217`).

**Pattern:**
- `iphone/MakeReady/State/Actions/SearchActions.swift:12-57, 201-234`; `MakeReadyCaptureTests/SearchActionsTests.swift:21-40` (setUp with `AppState()`, `StubAPIClient`)

**Tests:** (`chicago` = Gregorian calendar with `TimeZone(identifier: "America/Chicago")!`; `date("2026-02-15T12:00")` parses in that zone; `path` = `"/api/calendar/events?organizationId=org-1&start=2024-02-01&end=2028-02-29&tz=America/Chicago"`; `json` = `{"success":true,"events":[{"id":"e1","groupId":"g1","groupName":"Tuesday Men","type":"MEETING","title":"Huddle","localDate":"2026-02-16","startTime":"18:30","endTime":"20:00","isAllDay":false,"timezone":"America/Chicago","locationName":"Hall","externalUrl":null,"isRecurring":true,"enrollmentId":null}]}`; `state.organizationId = "org-1"` in setUp)

```swift
func testWindowRangeSpansTwentyFourMonthsEachSideAcrossALeapYear() {
    let r = CalendarActions.windowRange(now: date("2026-02-15T12:00"), calendar: chicago)
    XCTAssertEqual(r.start, "2024-02-01"); XCTAssertEqual(r.end, "2028-02-29")
}
func testWindowRangeAtYearEnd() {
    let r = CalendarActions.windowRange(now: date("2026-12-31T23:30"), calendar: chicago)
    XCTAssertEqual(r.start, "2024-12-01"); XCTAssertEqual(r.end, "2028-12-31")
}
func testLoadSendsOrgRangeAndTzAndStoresTheWindow() async {
    api.stub("GET", path, json: json)
    let ok = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
    XCTAssertTrue(ok)
    XCTAssertEqual(api.calls.map(\.endpoint), [path])
    XCTAssertEqual(state.calendarWindow?.events.map(\.id), ["e1"])
    XCTAssertEqual(state.calendarWindow?.events.first?.startTime, "18:30")
    XCTAssertEqual(state.calendarWindow?.start, "2024-02-01")
}
func testNoOrganizationMakesNoRequest() async {
    state.organizationId = nil
    let ok = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
    XCTAssertFalse(ok); XCTAssertTrue(api.calls.isEmpty); XCTAssertTrue(state.errors.isEmpty)
}
func testAFailedRefreshKeepsTheWindowAndRecordsOneSilentError() async {
    api.stub("GET", path, json: json)
    _ = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
    api.errorToThrow = APIError.serverError("down")
    let ok = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
    XCTAssertFalse(ok)
    XCTAssertEqual(state.calendarWindow?.events.map(\.id), ["e1"])
    XCTAssertEqual(state.errors.count, 1)
    XCTAssertEqual(state.errors.last?.surface, false)
    XCTAssertNil(state.activeSurfacedError)
}
func testACancellationRecordsNothing() async {
    api.errorToThrow = CancellationError()
    _ = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
    XCTAssertTrue(state.errors.isEmpty); XCTAssertNil(state.calendarWindow)
}
func testA401SignsOutAndRecordsNothing() async {
    api.errorFor = { _, _ in APIHTTPError(status: 401, message: "x", details: nil) }
    _ = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
    XCTAssertEqual(signOuts, 1); XCTAssertTrue(state.errors.isEmpty)
}
func testAResponseLandingAfterSignOutIsDropped() async {
    api.stub("GET", path, json: json)
    api.beforeReturn = { [state] _, _ in await MainActor.run { state!.clearAllData(); state!.organizationId = "org-1" } }
    let ok = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
    XCTAssertFalse(ok); XCTAssertNil(state.calendarWindow)
}
func testClearAllDataEmptiesTheWindow() async {
    api.stub("GET", path, json: json)
    _ = await actions.loadWindow(now: date("2026-02-15T12:00"), calendar: chicago)
    state.clearAllData()
    XCTAssertNil(state.calendarWindow)
}
```

(Match `APIHTTPError`'s and `beforeReturn`'s real signatures in `StubAPIClient.swift`; the assertions stay as written.)

- [ ] **Step 1: Write the test file and register it (pbxproj + `capture-targets.rb`)**
- [ ] **Step 2: Request commit verification for `CalendarActionsTests`, watch it fail** — `CalendarActions` undefined
- [ ] **Step 3: Write the models, the AppState domain and `CalendarActions` to the Behaviour; register the new sources; `ruby iphone/scripts/capture-targets.rb --check`**
- [ ] **Step 4: Request commit verification again, watch it pass**; `cd iphone && swiftlint` on the new files
- [ ] **Step 5: Commit** — `feat(calendar-home): CalendarActions and the AppState calendar window`

### Task 5: `CalendarHomeMapper`
App: iphone
Phase: 2
Recipe: test-driven-development
Decisions: D2, D5, D9, D13, D14

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Calendar/CalendarHomeMapper.swift` — pure mapping into `CalendarHomeScreen.State`
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — register it (new `Calendar` group under `UI2/Containers`), then `capture-targets.rb`
- Test: `iphone/MakeReadyCaptureTests/CalendarHomeMapperTests.swift`

**Interfaces:**
- Consumes: `CalendarWindow`, `CalendarEvent` from Task 4; `CalendarHomeScreen.State` (`iphone/MakeReadyUI/Screens/Calendar/CalendarHomeScreen.swift:23-62`, read only).
- Produces: `CalendarHomeMapper.state(window:loadFailed:now:timeZone:)` — static; takes `CalendarWindow?`, `Bool`, `Date`, `TimeZone`; returns `CalendarHomeScreen.State`.

**Behaviour:**
- One entry per event, in the window's order: `eventDates` = `localDate`; `eventTitles` = `title`; `eventTypes` = `type.lowercased()`; `eventStarts`/`eventEnds` = the time, or `""` when `isAllDay`; `eventLocations`/`eventURLs` = the value or `""`; `eventGroups` = `groupName`; `eventRecurring` = `isRecurring` (SPEC §iphone). Event ids are not passed (D14).
- `now` = `yyyy-MM-dd'T'HH:mm`, `topMonth` = `yyyy-MM`, `selectedDate` = `yyyy-MM-dd`, each formatted from `now` with a Gregorian calendar, `timeZone` and `Locale(identifier: "en_US_POSIX")` (D13).
- `mode` `"month"`, `origin` `"month"`, `query` `""`, `focused` `false`, `searchFetching` `false`, `searchFailed` `false` (D13, D5).
- `loading` = `window == nil && !loadFailed`; no window → every event array empty (D9).
- 🔶 **build-time risk F9** (copied from SPEC §Findings): the screen parses `now` without `en_US_POSIX` and silently falls back to Nov 14 2023 on failure (`CalendarHomeScreen.swift:911-934`). D13's POSIX formats are the fix; the format tests below pin them.

**Tests:** (`window` holds `e1` = the Task 4 JSON event, and `e2` = `{ type "DEADLINE", title "Due", localDate "2026-02-20", startTime nil, endTime nil, isAllDay true, locationName nil, externalUrl nil, groupName "Women", isRecurring false }`; `now` = 2026-02-15 09:05 in Chicago)

```swift
func testMapsEveryEventFieldInOrder() {
    let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: chicagoTZ)
    XCTAssertEqual(s.eventDates, ["2026-02-16", "2026-02-20"])
    XCTAssertEqual(s.eventTitles, ["Huddle", "Due"])
    XCTAssertEqual(s.eventTypes, ["meeting", "deadline"])
    XCTAssertEqual(s.eventStarts, ["18:30", ""]); XCTAssertEqual(s.eventEnds, ["20:00", ""])
    XCTAssertEqual(s.eventLocations, ["Hall", ""]); XCTAssertEqual(s.eventURLs, ["", ""])
    XCTAssertEqual(s.eventGroups, ["Tuesday Men", "Women"]); XCTAssertEqual(s.eventRecurring, [true, false])
}
func testFixedFieldsAndPOSIXFormats() {
    let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: chicagoTZ)
    XCTAssertEqual(s.now, "2026-02-15T09:05"); XCTAssertEqual(s.topMonth, "2026-02"); XCTAssertEqual(s.selectedDate, "2026-02-15")
    XCTAssertEqual(s.mode, "month"); XCTAssertEqual(s.origin, "month"); XCTAssertEqual(s.query, "")
    XCTAssertFalse(s.focused); XCTAssertFalse(s.searchFetching); XCTAssertFalse(s.searchFailed); XCTAssertFalse(s.loading)
}
func testNowIsTheDeviceZonesDay() {
    let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: TimeZone(identifier: "Australia/Sydney")!)
    XCTAssertEqual(s.selectedDate, "2026-02-16"); XCTAssertEqual(s.now, "2026-02-16T02:05")
}
func testLoadingOnlyBeforeTheFirstWindowAndNotAfterAFailure() {
    XCTAssertTrue(CalendarHomeMapper.state(window: nil, loadFailed: false, now: now, timeZone: chicagoTZ).loading)
    let failed = CalendarHomeMapper.state(window: nil, loadFailed: true, now: now, timeZone: chicagoTZ)
    XCTAssertFalse(failed.loading); XCTAssertTrue(failed.eventDates.isEmpty)
}
```

- [ ] **Step 1: Write the test file and register it**
- [ ] **Step 2: Request commit verification for `CalendarHomeMapperTests`, watch it fail**
- [ ] **Step 3: Write `CalendarHomeMapper` to the Behaviour; register it**
- [ ] **Step 4: Request commit verification, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(calendar-home): CalendarHomeMapper`

### Task 6: `CalendarHomeContainer`
App: iphone
Phase: 3
Recipe: /ios-error-surface
Decisions: D2, D5, D7, D8, D9, D13, D15, D18

**Files:**
- Create: `iphone/MakeReady/UI2/Containers/Calendar/CalendarHomeContainer.swift` — reads `AppState`, refreshes per visit, renders the screen
- Modify: `iphone/MakeReady.xcodeproj/project.pbxproj` — register it, then `capture-targets.rb`
- Test: `iphone/MakeReadyCaptureTests/CalendarHomeContainerTests.swift`

**Interfaces:**
- Consumes: `CalendarActions.loadWindow(now:calendar:)`, `AppState.calendarWindow` (Task 4); `CalendarHomeMapper.state(window:loadFailed:now:timeZone:)` (Task 5); `CalendarHomeScreen(state:onOpenEvent:onSearch:onSelectTab:onAdd:)`.
- Produces: `CalendarHomeContainer.init(onSelectTab:onAdd:)` — `onSelectTab` takes a `TabBar.Tab`, `onAdd` takes nothing (both default no-op); internal init params `actions: CalendarActions?`, `now: () -> Date`, `timeZone: TimeZone` for tests; `CalendarHomeContainer.visit(actions:now:calendar:)` — static `@MainActor async`, returns the visit's `loadFailed` `Bool`.

**Behaviour:**
- `.task` on every visit: `loadFailed = false`; `await AppState.shared.loadInitialData()` (D15, as `HomeDashboardContainer.swift:38`); then `loadFailed = await Self.visit(...)` (D9).
- `visit` = `!(await actions.loadWindow(now: now, calendar: <Gregorian, timeZone>))` — a failed load with a window already shown keeps it; the mapper only shows `loading` while there is no window (D9).
- `onUnauthorized` signs out as `SearchHomeContainer.swift:113-120` (D9).
- Body: `CalendarHomeScreen(state: CalendarHomeMapper.state(window: AppState.shared.calendarWindow, loadFailed: loadFailed, now: now(), timeZone: timeZone), onOpenEvent: { _ in }, onSearch: { _ in }, onSelectTab: onSelectTab, onAdd: onAdd)` (D2, D5, D7, D8); `now()` is read each render so a refresh recomputes it (D13).
- `.ignoresSafeArea(.container, edges: .bottom)` on the screen, so its own 84 pt bar sits on the bottom edge (D18).
- 🔴 Never `.id()` on the screen — it seeds mode and selection once in `init`; a data-keyed id resets the leader's day view on every refresh (SPEC §iphone).
- Nothing under `iphone/MakeReadyUI/` changes (d2m-owned).
- 🔶 **build-time risk F8** (copied from SPEC §Findings): the screen re-parses every event on each access, and `monthDays` does it for each of 49 months; with ~2,000 events a scroll past a month boundary is ~100k parses (`CalendarHomeScreen.swift:252, 400-414, 436, 459-460, 857-858`). Check scroll on the fixture window when the app runs (the agent walk); a jank fix is a d2m `request_project_change` to cache parsed events, **never an edit here**. Note in the report what you saw or that it is owed to the walk.

**Tests:** (state, stub and `path`/`json` as Task 4's setUp)

```swift
func testFirstVisitShowsLoadingThenTheEvents() async {
    XCTAssertTrue(CalendarHomeMapper.state(window: state.calendarWindow, loadFailed: false, now: now, timeZone: chicagoTZ).loading)
    api.stub("GET", path, json: json)
    let failed = await CalendarHomeContainer.visit(actions: actions, now: now, calendar: chicago)
    XCTAssertFalse(failed)
    let s = CalendarHomeMapper.state(window: state.calendarWindow, loadFailed: failed, now: now, timeZone: chicagoTZ)
    XCTAssertFalse(s.loading); XCTAssertEqual(s.eventTitles, ["Huddle"])
}
func testAFailedFirstVisitEndsLoadingWithNoEvents() async {
    api.errorToThrow = APIError.serverError("down")
    let failed = await CalendarHomeContainer.visit(actions: actions, now: now, calendar: chicago)
    XCTAssertTrue(failed)
    let s = CalendarHomeMapper.state(window: state.calendarWindow, loadFailed: failed, now: now, timeZone: chicagoTZ)
    XCTAssertFalse(s.loading); XCTAssertTrue(s.eventDates.isEmpty)
}
func testAFailedLaterVisitKeepsTheShownEvents() async {
    api.stub("GET", path, json: json)
    _ = await CalendarHomeContainer.visit(actions: actions, now: now, calendar: chicago)
    api.errorToThrow = APIError.serverError("down")
    let failed = await CalendarHomeContainer.visit(actions: actions, now: now, calendar: chicago)
    XCTAssertEqual(CalendarHomeMapper.state(window: state.calendarWindow, loadFailed: failed, now: now, timeZone: chicagoTZ).eventTitles, ["Huddle"])
    XCTAssertNil(state.activeSurfacedError)
}
```

- [ ] **Step 1: Write the test file and register it**
- [ ] **Step 2: Request commit verification for `CalendarHomeContainerTests`, watch it fail**
- [ ] **Step 3: Write `CalendarHomeContainer` to the Behaviour; register it**
- [ ] **Step 4: Request commit verification, watch it pass**; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(calendar-home): CalendarHomeContainer`

### Task 7: Shell — Calendar root, one tab bar, the add menu re-hosted
App: iphone
Phase: 3
Recipe: /transition-review
Decisions: D1, D7, D8, D18

**Files:**
- Modify: `iphone/MakeReady/UI2/Shell/UI2Shell.swift:73-82` — `RootPage` gains `.calendar`, loses `.empty`; `rootPage(for: .calendar)` = `.calendar`; `:91-142` — the add menu's `.actionMenuPresentation` moves from the TabBar onto the tab `ZStack`; tab switches go through one `selectTab`; `:258-262` — root padding `fullScreen:` from `rootFullScreen(for:)`; `:297-303` — `root(for:)` renders the container
- Modify: `iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:205` — `showsTabBar`
- Delete: `iphone/MakeReady/UI2/Shell/EmptyPage.swift` (path as found) and its pbxproj entries; then `capture-targets.rb`
- Test: `iphone/MakeReadyCaptureTests/UI2ShellModelTests.swift:7-11, 46-58`

**Interfaces:**
- Consumes: `CalendarHomeContainer.init(onSelectTab:onAdd:)` from Task 6.
- Produces: `UI2Shell.RootPage.calendar`; `UI2Shell.rootFullScreen(for:)` — static, takes a `TabBar.Tab`, returns `Bool`, `true` only for `.calendar`; `UI2ShellModel.showsTabBar` (changed).

**Behaviour:**
- `showsTabBar` = `!(path(for: tab).last?.isFullScreen ?? false) && !(tab == .calendar && path(for: .calendar).isEmpty)` (D7).
- `root(for: .calendar)` → `CalendarHomeContainer(onSelectTab: { selectTab($0) }, onAdd: { addMenuActions = Self.addMenuActions; addMenuOpen = true })` (D7, D8, D18).
- The root page's `pageBottomPadding(fullScreen: Self.rootFullScreen(for: tab), …)` (D18).
- `.actionMenuPresentation(isPresented:onDismiss:onHidden:)` with its `ActionMenuOverlay` content moves **unchanged** from the shell TabBar onto the always-mounted tab `ZStack` (`UI2Shell.swift:94-103`), so the menu keeps its host while the shell bar is gone (D18, F1).
- A bar change that comes from a tab switch is instant: both the shell TabBar's `onSelect` and the container's `onSelectTab` call `selectTab(_:)`, which applies `model.apply(.tab(tab))` inside `withTransaction` with `disablesAnimations = true`; a pushed full-screen page keeps `Motion.standard` (C-084: tab switches are instant; D18). Never `asyncAfter`.
- `EmptyPage` is unused after this and is deleted (SPEC §iphone).

**Tests:**

```swift
func testSearchTabRendersSearchAndCalendarRendersTheCalendar() {
    XCTAssertEqual(UI2Shell.rootPage(for: .search), .search)
    XCTAssertEqual(UI2Shell.rootPage(for: .calendar), .calendar)
}
func testTheCalendarRootHidesTheShellTabBarAndEveryOtherRootShowsIt() {
    var m = UI2ShellModel()
    for tab in [TabBar.Tab.home, .search, .profile] {
        m.apply(.tab(tab)); XCTAssertTrue(m.showsTabBar, "\(tab)")
    }
    m.apply(.tab(.calendar)); XCTAssertFalse(m.showsTabBar)
    m.apply(.tab(.home)); XCTAssertTrue(m.showsTabBar)
}
func testOnlyTheCalendarRootIsFullScreen() {
    XCTAssertTrue(UI2Shell.rootFullScreen(for: .calendar))
    for tab in [TabBar.Tab.home, .search, .profile] { XCTAssertFalse(UI2Shell.rootFullScreen(for: tab)) }
}
```

(Replace the old `testSearchTabRendersSearchAndCalendarStaysEmpty`; keep `testTabBarHidesUnderTheImageEditors` passing.)

- [ ] **Step 1: Update `UI2ShellModelTests.swift` with the listed tests**
- [ ] **Step 2: Request commit verification for `UI2ShellModelTests`, watch them fail** — `.calendar` / `rootFullScreen` undefined
- [ ] **Step 3: Make the shell and model changes to the Behaviour; delete `EmptyPage.swift` and its pbxproj entries; `ruby iphone/scripts/capture-targets.rb --check`**
- [ ] **Step 4: Request commit verification, watch them pass**; run `/transition-review` over the diff and fix every FAIL; `swiftlint` from `iphone/`
- [ ] **Step 5: Commit** — `feat(calendar-home): Calendar tab renders the calendar with one tab bar`
