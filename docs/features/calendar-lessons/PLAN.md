# calendar-lessons — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** On the calendar-home day page, every LESSON event shows as a lesson card (program cover, program name, "Day N · group") in a pinned stack above the hours, fed by three new fields on `GET /api/calendar/events`.

**Architecture:** The server adds `programName`, `programCoverImageUrl` and `dayNumber` to each calendar event from one nested select, and the `calendar-home` fixture layer gains a busy lesson day; its phase close freezes the contract. The iPhone decodes the fields, d2m builds the lesson card and the day-page stack (it owns `MakeReadyUI`), and `CalendarHomeMapper` fills the three new `State` arrays.

**Tech Stack:** server — Express, Prisma, Vitest + supertest, fixture layers. iphone — Swift 5 / SwiftUI, `@Observable` AppState + Actions, XCTest in MakeReadyCaptureTests, d2m (`request_project_change`).

**Spec:** `docs/features/calendar-lessons/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `server/src` edit, or your test hits the old code.
- Client: Vue islands mounted into Blade, not an SPA (except `/admin`); Pinia domain stores for API data and UI stores for view state, never a component-level `fetch`; admin API through the `/admin/api/{path}` proxy; design-token SCSS only — `npm run guard` enforces it and you report your DELTA, not a green exit; 🔴 never `window.confirm`/`alert`/`prompt` — use the confirm-dialog service with a `.btn--danger` confirm.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(calendar-lessons): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–2 | every calendar event carries its program name, program cover and day number; the fixture has a busy lesson day; the contract is frozen |
| 2 | iphone | 3–5 | the day page shows LESSON events as lesson cards in a pinned, collapsible stack above the hours, filled from the new fields |

---

### Task 1: calendarService returns programName, programCoverImageUrl, dayNumber
App: server
Phase: 1
Recipe: /api
Decisions: D5

**Files:**
- Modify: `server/src/services/calendarService.ts:12-46` — the three fields on `CalendarEvent`; `dayNumber` and `enrollment.studyProgram` on `CalendarEventRow`
- Modify: `server/src/services/calendarService.ts:68-91` — `toCalendarEvent` maps them
- Modify: `server/src/services/calendarService.ts:121-138` — the `listEvents` select gains `dayNumber: true` and `enrollment: { select: { timezone: true, studyProgram: { select: { name: true, coverImageUrl: true } } } }`
- Test: `server/src/services/__tests__/calendar-service.test.ts` — the pure mapping; existing rows that set `enrollment: { timezone }` gain `studyProgram: { name: 'P', coverImageUrl: null }` so they typecheck, and the `row()` default gains `dayNumber: null`
- Test: `server/test/calendar-events.test.ts` — the endpoint, against the real database

**Interfaces:**
- Produces the amended contract, verbatim from SPEC §Contract:

```
GET /api/calendar/events (amended) — producer server — consumers iphone — auth: session, as calendar-home
Request: unchanged: organizationId, start, end, optional tz
Response: unchanged envelope; each event adds
  programName: string | null
  programCoverImageUrl: string | null
  dayNumber: number | null
Errors: unchanged
```

- Produces: `CalendarEvent.programName`, `CalendarEvent.programCoverImageUrl`, `CalendarEvent.dayNumber` (types as above, appended after `enrollmentId`); `CalendarEventRow.dayNumber` (number or null) and `CalendarEventRow.enrollment` becoming `{ timezone: string | null; studyProgram: { name: string; coverImageUrl: string | null } } | null`.
- No route change: `server/src/routes/calendar.ts` serializes what the service returns.

**Behaviour:**
- `programName` and `programCoverImageUrl` come from `row.enrollment.studyProgram`; both null when `row.enrollment` is null (D5)
- `dayNumber` is `row.dayNumber` as stored, whether or not the event has an enrollment (D5)
- one query: the fields come from the nested select, no extra round trip (D5)
- `startTime` / `endTime` / `isAllDay` keep their meaning for LESSON events — a lesson with an SMS time still returns it (SPEC §Testing)

**Tests:**
- `maps the enrollment's program and the day number` — pure (D5)

```ts
it('maps the enrollment program and the day number', () => {
  const r = row({ type: 'LESSON', dayNumber: 14, enrollmentId: 'en1', enrollment: { timezone: 'America/Chicago', studyProgram: { name: 'Walking Through John', coverImageUrl: 'https://img.test/john.jpg' } } })
  expect(toCalendarEvent(r, 'UTC')).toMatchObject({ programName: 'Walking Through John', programCoverImageUrl: 'https://img.test/john.jpg', dayNumber: 14 })
})
it('nulls the program fields without an enrollment but keeps dayNumber', () => {
  expect(toCalendarEvent(row({ type: 'LESSON', dayNumber: 3 }), 'UTC')).toMatchObject({ programName: null, programCoverImageUrl: null, dayNumber: 3 })
  expect(toCalendarEvent(row({}), 'UTC')).toMatchObject({ programName: null, programCoverImageUrl: null, dayNumber: null })
})
```

- In `calendar-events.test.ts`, `beforeAll` adds to org A: a study program `Cal Program ${stamp}` with `coverImageUrl: 'https://img.test/cal.jpg'`, a second `Cal Bare ${stamp}` with no cover, an enrollment on `g1` for each (`startDate`/`endDate` `at('2026-03-11')`, `enabledDays: '["Wed"]'`, `smsTime: '08:00'`, `timezone: 'America/Chicago'`), and three LESSON events on `g1` dated `at('2026-03-11')`: `lessonCover` (first enrollment, `dayNumber: 14`, `startTime: '08:00'`, `endTime: null`), `lessonBare` (second enrollment, `dayNumber: 2`, `startTime: null`), `lessonLoose` (no enrollment, `dayNumber: null`). `afterAll` deletes the enrollments and programs before the groups (D5)

```ts
it('returns the program name, cover and day number on an enrollment lesson (D5)', async () => {
  const ev = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events.find((e: any) => e.id === ids.lessonCover)
  expect(ev).toMatchObject({ type: 'LESSON', programName: `Cal Program ${stamp}`, programCoverImageUrl: 'https://img.test/cal.jpg', dayNumber: 14 })
})
it('returns a null cover for a program without one (D5)', async () => {
  const ev = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events.find((e: any) => e.id === ids.lessonBare)
  expect(ev).toMatchObject({ programName: `Cal Bare ${stamp}`, programCoverImageUrl: null, dayNumber: 2 })
})
it('returns all three as null on a non-enrollment event (D5)', async () => {
  const ev = (await get(leader, orgA, '2026-03-12', '2026-03-12')).body.events.find((e: any) => e.id === ids.g1Event)
  expect(ev).toMatchObject({ programName: null, programCoverImageUrl: null, dayNumber: null })
  const loose = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events.find((e: any) => e.id === ids.lessonLoose)
  expect(loose).toMatchObject({ programName: null, programCoverImageUrl: null, dayNumber: null })
})
it('still returns a lesson SMS time as its startTime', async () => {
  const ev = (await get(leader, orgA, '2026-03-11', '2026-03-11')).body.events.find((e: any) => e.id === ids.lessonCover)
  expect(ev).toMatchObject({ startTime: '08:00', endTime: '09:00', isAllDay: false })
})
```

- [ ] **Step 1: Write the listed tests** — the pure cases in `calendar-service.test.ts` (with the existing rows' `studyProgram` added), the fixtures and four cases in `calendar-events.test.ts`
- [ ] **Step 2: Run `cd server && npx vitest run src/services/__tests__/calendar-service.test.ts`, watch the new cases fail**; request commit verification for `test/calendar-events.test.ts`, watch its new cases fail — fields undefined
- [ ] **Step 3: Extend `CalendarEvent`, `CalendarEventRow`, `toCalendarEvent` and the `listEvents` select in `calendarService.ts` to the Behaviour**
- [ ] **Step 4: `docker restart makeready-server`; run the pure tests and `cd server && npx --no-install tsc --noEmit`, watch them pass; request commit verification for both test files, watch them pass**
- [ ] **Step 5: Commit** — `feat(calendar-lessons): calendar events carry program name, cover and day number`

### Task 2: calendar-home fixture — a busy lesson day; freeze the contract
App: server
Phase: 1
Recipe: REFERENCE §Contract and the contract freeze — and `server/fixtures/README.md` for the layer rules
Decisions: D6, D10

**Files:**
- Modify: `server/fixtures/screens/calendar-home.ts:61-85` — the D10 lesson rows after the existing three; header comment updated
- Test: `server/fixtures/__tests__/calendar-home.db.test.ts` — the D10 day and the extended id list
- Modify: `docs/features/calendar-lessons/MANIFEST.md` — `contract: frozen <date>` (through `advance.mjs`, Step 6)

**Interfaces:**
- Consumes: Task 1's `listEvents` returning `programName`, `programCoverImageUrl`, `dayNumber`.
- Consumes: `FIXTURE_ENROLLMENT_IDS`, `FIXTURE_GROUP_IDS`, `ACTIVITIES_PLAYER_IDS.programId` from `server/fixtures/ids.ts` (program 211 "Activity Player Samples", made by the `activities-player` layer, which runs before `calendar-home` in the runner's alphabetical order, and has no cover).
- Produces: event rows `fixtureId('event', 8024)` … `fixtureId('event', 8027)` and enrollment `fixtureId('enrollment', 8030)`.

**Behaviour:**
- all new rows sit on `day(0)` (today in Chicago), where the existing `Day 1: Morning reading` lesson (enrollment 1) already is, so today has five lessons — 2 cards and "+3 more" on the phone (D10)
- `8024`: enrollment 2 (`FIXTURE_ENROLLMENT_IDS[1]`, base group 1, "Walking Through John", whose last lesson is today), `title: 'Day 30: Walking Through John'`, `dayNumber: 30`, `startTime: '08:00'` (D10)
- `8025`: enrollment 4 (`FIXTURE_ENROLLMENT_IDS[3]`, base group 0, "Foundations of Faith", started 13 days ago on every day), `title: 'Day 14: Foundations of Faith'`, `dayNumber: 14`, `startTime: '08:00'` (D10)
- `8030` enrollment: on base group 2 for `ACTIVITIES_PLAYER_IDS.programId`, `startDate` and `endDate` = `ctx.at(0, 12)`, `enabledDays` all seven days, `smsTime: '08:00'`, `timezone: FIXTURE_TZ`, `createdById: FIXTURE_USER_ID`, no scheduled lessons; `8026` is its lesson: `title: 'Day 1: Activity Player Samples'`, `dayNumber: 1`, `startTime: '08:00'` — the no-cover avatar (D4, D10)
- `8027`: a hand-made LESSON on `GROUP_ID` (base group 1) with no enrollment, `title: 'Hand-made lesson'`, `dayNumber: null`, `startTime: null`, `isAllDay: true` — D6's fallback card (D6, D10)
- every new row: `date: zonedMidnight(day(0), FIXTURE_TZ)`, `scheduledLessonId: null`, `createdAt: ctx.daysAgo(2)`; no title uses "Grace"; no org, user or group created; never touches `ctx.rand` (D10)
- 🔶 **build-time risk F4** (copied from SPEC §Findings): `calendar-home.db.test.ts` and other layers' counts (groups-browse, search-home) may key on the current lesson rows — and the new enrollment `8030` may shift enrollment counts (enrollments-home, groups-detail, home-dashboard, study-program-home). Run the whole fixtures DB suite; a count that moves is fixed by keeping the new rows out of what that layer counts, never by editing another layer's assertion without saying why in the report.

**Tests:**
- `has a lesson day of five with a no-cover program and a hand-made lesson` (D10, D6)

```ts
it('has a busy lesson day: three enrollments, a no-cover program, a hand-made lesson (D10)', async () => {
  const { listEvents } = await import('../../src/services/calendarService.js')
  const today = localDate(new Date(), 'America/Chicago')
  const lessons = (await listEvents(FIXTURE_USER_ID, FIXTURE_ORG_ID, today, today, 'America/Chicago')).filter((e) => e.type === 'LESSON')
  expect(lessons.length).toBeGreaterThanOrEqual(3)
  expect(new Set(lessons.map((e) => e.enrollmentId).filter(Boolean)).size).toBeGreaterThanOrEqual(3)
  expect(lessons.find((e) => e.title === 'Day 1: Activity Player Samples')).toMatchObject({ programName: 'Activity Player Samples', programCoverImageUrl: null, dayNumber: 1 })
  expect(lessons.find((e) => e.title === 'Hand-made lesson')).toMatchObject({ enrollmentId: null, programName: null, dayNumber: null, isAllDay: true })
  expect(lessons.find((e) => e.title === 'Day 14: Foundations of Faith')).toMatchObject({ programName: 'Foundations of Faith', dayNumber: 14 })
}, 180_000)
```

- `a second reset succeeds with the same event ids` — the `wanted` list adds `8024, 8025, 8026, 8027` and `toHaveLength(13)` becomes `toHaveLength(17)` (D10)

- [ ] **Step 1: Write the listed test and extend the id list** in `calendar-home.db.test.ts`
- [ ] **Step 2: Request commit verification for `calendar-home.db.test.ts`, watch it fail** — no "Day 1: Activity Player Samples"
- [ ] **Step 3: Add the enrollment and four LESSON rows to `full` in `calendar-home.ts` to the Behaviour**
- [ ] **Step 4: Request commit verification for the fixtures DB suite (`server/fixtures/__tests__/*.db.test.ts`) and `npx --no-install tsc --noEmit -p fixtures`, watch them pass**; report any other layer's count that moved and how it was settled (F4)
- [ ] **Step 5: Commit** — `feat(calendar-lessons): calendar-home fixture lesson day`
- [ ] **Step 6: Freeze the contract** — `node "$BUILDER_DIR/scripts/advance.mjs" docs/features/calendar-lessons --set "contract=frozen <YYYY-MM-DD>" --commit "chore(calendar-lessons): contract frozen"` (the server phase's close; no iPhone task starts before it)

### Task 3: CalendarEvent decodes the three new fields
App: iphone
Phase: 2
Recipe: test-driven-development · tiny
Decisions: D5

**Files:**
- Modify: `iphone/MakeReady/State/Models/CalendarHomeModels.swift:12-31` — three optional fields on `CalendarEvent`
- Test: `iphone/MakeReadyCaptureTests/CalendarActionsTests.swift` — decoding with and without them

**Interfaces:**
- Consumes: the frozen contract (Task 1's `programName`, `programCoverImageUrl`, `dayNumber`).
- Produces: `CalendarEvent.programName` (`String?`), `CalendarEvent.programCoverImageUrl` (`String?`), `CalendarEvent.dayNumber` (`Int?`), declared after `enrollmentId` as `var … = nil` so the synthesized decoder treats a missing key as nil and every existing memberwise call site (tests, previews) still compiles.

**Behaviour:**
- a payload with the fields decodes them; a payload without them (or with `null`) decodes nil — the released contract is additive (D5, SPEC §Apps backward compatibility)
- `CalendarWindow` stays unpersisted; nothing else in `AppState` changes (SPEC §iphone)

**Tests:**
- `testDecodesTheLessonFields` / `testDecodesWithoutTheLessonFields` (D5)

```swift
func testDecodesTheLessonFields() throws {
    let lesson = #"{"success":true,"events":[{"id":"l1","groupId":"g1","groupName":"Tuesday Men","type":"LESSON","title":"Day 14: John","localDate":"2026-02-16","startTime":"08:00","endTime":"09:00","isAllDay":false,"timezone":null,"locationName":null,"externalUrl":null,"isRecurring":false,"enrollmentId":"en1","programName":"Walking Through John","programCoverImageUrl":"https://img.test/john.jpg","dayNumber":14}]}"#
    let e = try JSONDecoder().decode(CalendarEventsResponse.self, from: Data(lesson.utf8)).events[0]
    XCTAssertEqual(e.programName, "Walking Through John")
    XCTAssertEqual(e.programCoverImageUrl, "https://img.test/john.jpg")
    XCTAssertEqual(e.dayNumber, 14)
}
func testDecodesWithoutTheLessonFields() throws {
    let e = try JSONDecoder().decode(CalendarEventsResponse.self, from: Data(json.utf8)).events[0]
    XCTAssertNil(e.programName); XCTAssertNil(e.programCoverImageUrl); XCTAssertNil(e.dayNumber)
}
```

- [ ] **Step 1: Write the two tests** in `CalendarActionsTests.swift` (`json` is the file's existing fixture, which has none of the fields)
- [ ] **Step 2: Request commit verification for `CalendarActionsTests`, watch it fail** — no member `programName`
- [ ] **Step 3: Add the three fields to `CalendarEvent`**
- [ ] **Step 4: Request commit verification for `CalendarActionsTests` and `CalendarHomeMapperTests`, watch them pass**; `cd iphone && swiftlint` on the changed file
- [ ] **Step 5: Commit** — `feat(calendar-lessons): decode program name, cover and day number on calendar events`

### Task 4: d2m builds the lesson card and the day-page lesson stack
App: iphone
Phase: 2
Recipe: REFERENCE §The project's own rules — the d2m-channel rule in the root CLAUDE.md (check_project_change, then request_project_change with references, then wait_project_change)
Decisions: D1, D2, D3, D4, D6, D7, D8, D9

**Files:**
- Create: `docs/features/calendar-lessons/d2m-request.md` — the brief d2m builds from: the closed list under Behaviour, with the SPEC rows that bind each (≤ 6 000 chars); committed on this branch before the request, passed as a `references` entry with `docs/features/calendar-lessons/SPEC.md`
- Modify (by d2m, not by hand): `iphone/MakeReadyUI/Screens/Calendar/CalendarHomeScreen.swift` (State arrays, the day-page stack, lessons out of the all-day row and the hour grid), a new lesson-card view under `iphone/MakeReadyUI/`, `iphone/MakeReadyUI/DayTimeline.swift` only if d2m needs it, and their fixtures in `iphone/MakeReadyCaptureTests/ViewRegistry.swift`
- Test: `iphone/MakeReadyCaptureTests/CalendarHomeMapperTests.swift` — a `// MARK: lesson card text (d2m)` section for d2m's pure helpers

**Interfaces:**
- Consumes: nothing from Task 3 — the screen takes plain arrays.
- Produces (requested of d2m, its final names recorded in the report and used by Task 5): `CalendarHomeScreen.State.eventProgramNames: [String]` ("" = null), `eventCoverURLs: [String]` ("" = null), `eventDayNumbers: [Int]` (0 = null), each declared with a default of `[]` so existing previews, fixtures and `CalendarHomeMapper` compile unchanged.
- Produces (requested of d2m): a pure static `CalendarHomeScreen.lessonLines(programName:title:dayNumber:group:)` returning the card's two lines `(String, String)`, so D3/D6 are unit-testable.

**Behaviour:** (each one a line of `d2m-request.md`)
- on the day page, every event whose type is `"lesson"` on the shown day renders as one lesson card: a circular avatar from its cover URL on the leading edge, then two single-line rows with a tail ellipsis; every other type keeps its rendering (D1, D3)
- line 1 is the program name; line 2 is `Day <n> · <group>` (D3)
- program name "" → line 1 is the event title; line 2 is `<group>` alone when the day number is 0, else `Day <n> · <group>` (D6)
- cover URL "" or an image that fails to load → the card's placeholder avatar state (D4)
- the cards form one stack pinned at the top of the day page, above C-120's hour grid and below the subtitle hairline; lesson events leave both the all-day chip row and the timed hour grid whatever their start (D2)
- the stack shows the first 2 cards ordered by line 1, then group, then input order (the screen gets no event ids — calendar-home D14 — and the input already follows the server's id-final order), in code-unit order; past 2 a "+N more" control expands to all; it collapses when the day changes (D2)
- tapping a card does nothing (D7); the week view and month grid are unchanged (D9)
- d2m captures: a day with 1 lesson, a day with 4 lessons collapsed, the same day expanded, a lesson with no cover; captures make no sound (§Standing traps)
- 🔶 **build-time risk F7** (copied from SPEC §Findings): d2m's handback may ask questions — settle them from D1–D4, D9 (and D6/D7 above); a question those rows cannot answer goes in the report as a ruling taken, never a park

**Tests:**
- `testLessonLinesUseProgramAndDay` / `testLessonLinesFallBackToTitleWithoutAProgram` (D3, D6) — against d2m's helper; a failure goes back to d2m as a follow-up request, not a hand edit

```swift
func testLessonLinesUseProgramAndDay() {
    let l = CalendarHomeScreen.lessonLines(programName: "Walking Through John", title: "Day 14: Walking Through John", dayNumber: 14, group: "Tuesday Men's Group")
    XCTAssertEqual(l.0, "Walking Through John"); XCTAssertEqual(l.1, "Day 14 · Tuesday Men's Group")
}
func testLessonLinesFallBackToTitleWithoutAProgram() {
    let bare = CalendarHomeScreen.lessonLines(programName: "", title: "Hand-made lesson", dayNumber: 0, group: "Young Adults")
    XCTAssertEqual(bare.0, "Hand-made lesson"); XCTAssertEqual(bare.1, "Young Adults")
    XCTAssertEqual(CalendarHomeScreen.lessonLines(programName: "", title: "T", dayNumber: 3, group: "G").1, "Day 3 · G")
}
```

- `testNewStateArraysDefaultEmpty` — the mapper's current output (no new arguments) has `eventProgramNames`, `eventCoverURLs`, `eventDayNumbers` all `[]` (D8)

```swift
func testNewStateArraysDefaultEmpty() {
    let s = CalendarHomeMapper.state(window: nil, loadFailed: true, now: now, timeZone: chicagoTZ)
    XCTAssertEqual(s.eventProgramNames, []); XCTAssertEqual(s.eventCoverURLs, []); XCTAssertEqual(s.eventDayNumbers, [])
}
```

- [ ] **Step 1: `check_project_change` for `calendar-home`; write `d2m-request.md` from the Behaviour list and commit it** — `docs(calendar-lessons): d2m request for the lesson card`
- [ ] **Step 2: `request_project_change` on subject `calendar-home` with `references` = `d2m-request.md` and `SPEC.md`, `branch` = the current branch; `wait_project_change` until done, settling every handback from the rows above (call again on `timedOut`)**
- [ ] **Step 3: Write the three tests in `CalendarHomeMapperTests.swift`; request commit verification, watch them pass against d2m's output** — a name d2m chose differently is used as d2m wrote it and recorded in the report for Task 5
- [ ] **Step 4: Put the captures' paths in the report for the owner's look (agent mode: no stop); `cd iphone && swiftlint` on d2m's files**
- [ ] **Step 5: Commit the tests (and any d2m output not already committed)** — `feat(calendar-lessons): d2m lesson card and day-page lesson stack`

### Task 5: CalendarHomeMapper fills the lesson arrays
App: iphone
Phase: 2
Recipe: test-driven-development · tiny
Decisions: D3, D4, D5, D6

**Files:**
- Modify: `iphone/MakeReady/UI2/Containers/Calendar/CalendarHomeMapper.swift:26-46` — three more arguments to `CalendarHomeScreen.State`
- Test: `iphone/MakeReadyCaptureTests/CalendarHomeMapperTests.swift` — arrays in event order, nulls mapped

**Interfaces:**
- Consumes: Task 3's `CalendarEvent.programName`, `programCoverImageUrl`, `dayNumber`; Task 4's `State.eventProgramNames`, `eventCoverURLs`, `eventDayNumbers` (as d2m named them — Task 4's report).
- Produces: `CalendarHomeMapper.state(window:loadFailed:now:timeZone:)` unchanged in signature, filling the three arrays.

**Behaviour:**
- each array is parallel to `eventDates`, one entry per window event in the window's order (SPEC §iphone)
- `programName` nil → "", `programCoverImageUrl` nil → "", `dayNumber` nil → 0 (D5, D6, D4)
- the mapper composes no card text — the lines are the screen's (D3, D8)

**Tests:**
- `testMapsTheLessonFieldsInEventOrder` / `testNullLessonFieldsMapToEmptyAndZero` (D3–D6) — `e3` is a LESSON built with the memberwise init plus `programName: "Walking Through John"`, `programCoverImageUrl: "https://img.test/john.jpg"`, `dayNumber: 14`; the window becomes `[e1, e2, e3]`

```swift
func testMapsTheLessonFieldsInEventOrder() {
    let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: chicagoTZ)
    XCTAssertEqual(s.eventProgramNames, ["", "", "Walking Through John"])
    XCTAssertEqual(s.eventCoverURLs, ["", "", "https://img.test/john.jpg"])
    XCTAssertEqual(s.eventDayNumbers, [0, 0, 14])
}
func testNullLessonFieldsMapToEmptyAndZero() {
    let s = CalendarHomeMapper.state(window: window, loadFailed: false, now: now, timeZone: chicagoTZ)
    XCTAssertEqual(s.eventProgramNames.count, s.eventDates.count)
    XCTAssertEqual(s.eventProgramNames[0], ""); XCTAssertEqual(s.eventCoverURLs[1], ""); XCTAssertEqual(s.eventDayNumbers[1], 0)
}
```

- `testNewStateArraysDefaultEmpty` (Task 4) still passes; `testMapsEveryEventFieldInOrder` is updated for the third event

- [ ] **Step 1: Add `e3`, extend `window`, write the two tests, update `testMapsEveryEventFieldInOrder` for three events**
- [ ] **Step 2: Request commit verification for `CalendarHomeMapperTests`, watch the new tests fail** — arrays empty
- [ ] **Step 3: Fill the three arrays in `CalendarHomeMapper.state` to the Behaviour**
- [ ] **Step 4: Request commit verification for `CalendarHomeMapperTests`, watch them pass**; `cd iphone && swiftlint` on the changed files
- [ ] **Step 5: Commit** — `feat(calendar-lessons): map lesson program, cover and day number into the calendar screen`
