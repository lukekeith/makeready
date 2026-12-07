# calendar-home — spec
> lg · none

## Idea

**Why.** The UI 2.0 Calendar tab is an empty page today. d2m has already built the `calendar-home`
screen (month grid, curtain into a week strip and day timeline, Today, search), but nothing feeds it
real data and the shell never shows it. Leaders need one place to see every event across every group
they manage — lessons from enrollments, meetings, deadlines and the rest.

**What success looks like.** A leader taps Calendar and sees the month grid with a dot under every day
that has an event in a group they manage. Tapping a day opens that week with the day's timeline, each
event at its own wall-clock time and on its correct local day, in every time zone. The tab bar looks and behaves exactly as on every other tab.

**In your words.** "for now let's just get the main calendar view working" → D1, D2 · "basically
let's just implement the calendar-home screen" → D1 · "the rest is somewhat obvious" → D3

**The concept.** One new server read returns every event in the leader's managed groups between two
dates, each with its local day already worked out. A new iPhone container loads today ±24 months in
one call, keeps it in `AppState`, and maps it into the screen's flat `State` arrays. The screen does
everything else itself: it windows ±24 months and picks each day's events.

```mermaid
flowchart LR
  Tab[Calendar tab] --> C[CalendarHomeContainer]
  C -->|first load / refresh| A[CalendarActions]
  A -->|GET /api/calendar/events?organizationId&tz| S[calendarService.listEvents]
  S --> DB[(Event · Group · Enrollment)]
  A --> AS[AppState.calendarWindow]
  AS --> M[CalendarHomeMapper] --> V[CalendarHomeScreen]
  V -->|onSelectTab / onAdd| Shell[UI2Shell]
```

**How it fits today.** The screen takes a `State` of parallel arrays (date, title, type, start, end,
location, url, group, recurring) and four callbacks; it renders ±24 months from today and searches the
same array with a word-AND over title and location.¹ The shell maps the Calendar tab to an empty page
and draws its own TabBar, which also hosts the add menu.² No cross-group event read exists: the only
event list is per group, and the legacy iPhone calendar calls an Action that no longer exists.³
`Event.date` has two conventions — LESSON events are local midnight in the enrollment's time zone with
`Event.timezone` null; other events store the instant the caller sent, with `timezone` — and
`localDate(instant, tz)` already exists.⁴ Recurring events are real rows, so no expansion is needed.⁵
Containers follow the Search tab: a container, a pure mapper, Actions over `APIClientProtocol`, errors
through `AppState.recordError`.⁶

¹ `iphone/MakeReadyUI/Screens/Calendar/CalendarHomeScreen.swift:23-62, 213, 258, 313` · ²
`iphone/MakeReady/UI2/Shell/UI2Shell.swift:73-81, 108-136, 297-301`; `UI2ShellModel.swift:205` · ³
`server/src/routes/events.ts:453`; `iphone/MakeReady/Pages/Main/MainCalendar.swift:49` · ⁴
`server/src/services/enrollment-schedule.ts:80`; `enrollment-sync.ts:226`; `server/src/utils/timezone.ts:15` ·
⁵ `server/src/services/recurrence.ts:160` · ⁶ `iphone/MakeReady/UI2/Containers/Search/`; `AppState.swift:435`

**Approaches considered.** *Chosen:* one window of ±24 months in one call, matching what the screen
draws (D4). *Rejected:* a per-month fetch as the leader scrolls — the built screen cannot report its
scroll position, so it would need a d2m change for no gain; a server search endpoint — the screen
re-filters any result locally and cannot show events outside its ±24 months anyway (D5).

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | new `GET /api/calendar/events` (route + `calendarService`) and the `calendar-home` fixture layer | §server |
| client | ⬜ | the web calendar is out of scope (D2); no web code reads the new endpoint (audit 2026-12-07: no `calendar` route in `client/routes/web.php`, no reference to `/api/calendar` under `client/`) | — |
| iphone | ✅ | `CalendarHomeContainer` + mapper + `CalendarActions` + `AppState.calendarWindow`; the shell renders it on the Calendar tab, hides its own TabBar there and hosts the add menu where it survives that | §iphone |

**Sequencing:** contract (§Contract) → server implements and verifies (contract FREEZES) → iphone
builds the container against the frozen contract → the cross-app walk.

**Backward compatibility:** additive only — a new route under `/api/calendar/`; no existing route or
response changes. Released iPhone builds never call it and see nothing different. The UI 2.0 shell
is the only caller.

**Blast radius:** read-only over `Event`, `Group`, `Enrollment`. Authorization reuses
`groupManageFilter`, intersected with the requested org (D11). The shell change touches only the Calendar tab's root and its TabBar visibility.

## Decisions
<!-- The one place rulings live. Record the DECISION — and, in one line, why, and why the rejected option lost. A stated preference
     is the INPUT to a row, not the row. Write each Ruling as something later code can be checked
     against without re-interpretation:
       · positive and specific — "store the full number, mask at render", not "don't truncate"
       · scope named — which apps, screens or endpoints it binds
       · "etc." / "and so on" expanded into the list, or the test for membership stated
       · the rejected alternative named, with the reason it lost (check-obligations warns on a bare one)
       · the enforcement hook, where one exists (lint rule, script, test)
     🔴 NEVER quote the user's prompt as the ruling. Operationalize it: a closed list, a measured
     value, an enumerated set of deviations. A ruling a stranger could implement two ways is not
     written yet.
     Who/date carries the provenance, so the Ruling itself needs no quote marks.
     The owner's own words go in §Idea "In your words", linked to this row — never in the Ruling.
     OPEN rows block the build go-ahead. Never delete a ruling; supersede it in place with a date. -->

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D1 | Scope | The UI 2.0 shell's Calendar tab renders the d2m-built `CalendarHomeScreen` through a new `CalendarHomeContainer`, fed by a new `GET /api/calendar/events`. Rejected: the 2026-10-20 spec's "preview only, wire no route" — the Calendar tab now exists in the shell. | owner 2026-12-07 |
| D2 | Not built now | `onOpenEvent` is a no-op; no New event or Event detail screen; no web calendar. Rejected: reusing the legacy create-event screen — the old look inside a 2.0 tab. | owner 2026-12-07 |
| D3 | The 2026-10-20 rulings | `docs/calendar/SPEC.md` D1–D14 stand where they describe behaviour the built screen already has: weeks start Sunday, colour by `Event.type`, events from every group the leader manages, times shown as stored wall-clock, no gestures beyond the screen's. Its D1 (preview-only), D6 (+ = add event), D8 (per-month fetch) and D13 (search endpoint) are superseded here by D1, D8, D4 and D5. Rejected: re-deciding each — the owner accepted them. | owner 2026-12-07 |
| D4 | Data window | The container requests `start` = the first day of the month 24 months before today and `end` = the last day of the month 24 months after today (device calendar, local), in one call. The endpoint accepts an inclusive span of up to 1,500 days. Rejected: per-month fetch (the screen cannot report scroll); the old 186-day cap (nine calls). | (assumed at intake) 2026-12-07 |
| D5 | Search | No server search. `onSearch` is a no-op; `searchFetching` and `searchFailed` are always `false`. The built screen has no control that opens search (`CalendarHomeScreen.swift:347-348, 790-791`, a d2m owner ruling), so search is not reachable in this feature and is not walked; no d2m change is requested (D17). Rejected: `/api/calendar/search` — the screen drops anything outside its own filter and window. | (assumed at intake) 2026-12-07 · amended audit 2026-12-07 |
| D6 | Local day | **Superseded 2026-12-07 (audit):** `localDate` = `Event.date` formatted by `utils/timezone.ts` `localDate()` in `Event.timezone`, else the event's enrollment's `timezone`, else the request's `tz` (D15), else `UTC`. Was: the same chain ending in `UTC` straight after the enrollment — events created through the live POST route and enrollments with a null zone carry no time zone, and UTC put a UTC+ leader's events a day early. Rejected: the UTC date part — lessons in UTC+ zones land a day early. | (assumed at intake) 2026-12-07 · auto (recommended) 2026-12-07 |
| D7 | One tab bar | `UI2ShellModel.showsTabBar` is `false` while the Calendar tab's root is showing; the screen's own TabBar drives tab switches (`onSelectTab` → `model.apply(.tab(_))`) and +. Rejected: asking d2m to drop the screen's bar — a handover change for no visible gain. | (assumed at intake) 2026-12-07 |
| D8 | The + button | The screen's `onAdd` opens the shell's standard add menu (`UI2Shell.addMenuActions`, the same rows as on Home). Rejected: a no-op — a dead + on one tab only. | (assumed at intake) 2026-12-07 |
| D9 | Loading and errors | **Superseded 2026-12-07 (audit):** `AppState.calendarWindow` holds the last loaded window in memory for the session (cleared in `clearInMemory()`). The container refreshes in `.task` on every visit to the Calendar tab (the tab root is mounted only while selected). The screen's `loading` is `true` only while there is no window **and** no load has failed this visit; a failed first load shows the grid with no dots (d2m OQ-calendar-home-004). Every failure is recorded with `AppState.recordError(_, context: "calendar", surface: false)` — console-only, no banner, as background refreshes are app-wide (`AppState.swift:47-51, 427-429`) and as OQ-004 rules until a 2.0 banner is designed; the shown window is kept. A cancellation (leaving the tab mid-load) records nothing; a 401 signs out through `AuthStatusPolicy.shouldSignOut`; a response landing after sign-out is dropped (`initialLoad.isCurrent(generation)`) — all as `SearchActions.swift:45-57, 201-217`. Was: a failed refresh surfaced a banner via a `surface: .banner` argument that does not exist. Rejected: a banner — breaks the app-wide background-refresh rule and OQ-004; blanking the screen on failure — a network blip would wipe a calendar the leader was just reading. | (assumed at intake) 2026-12-07 · auto (recommended) 2026-12-07 |
| D10 | Ordering | Events are sorted by `localDate`, then all-day first, then `startTime`, then `title`, then `id`. Rejected: database order — unstable across calls. | (assumed at spec) 2026-12-07 |
| D11 | Org scope | **Superseded 2026-12-07 (audit):** the server has no session org (`src/types/session.d.ts:10-38`), so the request carries a required `organizationId` (D15). Events are those with `isActive = true` whose group matches `{ organizationId, isActive: true, ...groupManageFilter(userId) }` — the org intersected with the manage filter, so a super admin (filter `{}`) sees the requested org only and an org the user cannot manage returns `200` with `events: []`. Was: "inside the session's current organization". Rejected: every org the user belongs to — the rest of the 2.0 shell is scoped to the current org; `404` for an unmanageable org — the intersection already leaks nothing and an empty calendar is the honest answer. | (assumed at spec) 2026-12-07 · auto (recommended) 2026-12-07 |
| D12 | Range edge | The query pads the range by one day each side on `Event.date` in UTC, then keeps rows whose computed `localDate` falls in `[start, end]`. Rejected: filtering on the raw instant — drops or duplicates events at time-zone edges. | (assumed at spec) 2026-12-07 |
| D13 | The `now` prop | The container passes `now` as the device's local `yyyy-MM-dd'T'HH:mm`, recomputed on every refresh; `topMonth` as today's `yyyy-MM`; `selectedDate` as today's `yyyy-MM-dd`; `mode` `month`, `origin` `month`, `query` empty, `focused` `false`. Every string is formatted with a Gregorian calendar, the device time zone and `en_US_POSIX`. Rejected: a timer — the screen only needs `now` for the red line and Today. | (assumed at spec) 2026-12-07 · amended audit 2026-12-07 |
| D14 | Event ids | The screen's positional ids (`event-N`) are left as they are; with taps a no-op (D2) nothing reads them. The real `CalendarEvent.id` stays in `AppState` for the detail screen to come. Rejected: a d2m change now — a handover round trip for ids nothing reads until the detail screen exists. | (assumed at spec) 2026-12-07 |
| D15 | Request scope params | `GET /api/calendar/events` takes `organizationId` (required, `z.string().min(1).max(64)`) and `tz` (optional IANA zone, checked with `assertValidTimezone`, default `UTC`). The iPhone sends `AppState.organizationId` and `TimeZone.current.identifier`; with no `organizationId` yet the container waits for `initialLoad` as Home does (AppState D24). Rejected: a server session org — none exists and the house pattern is the query param (`routes/home.ts:26`, `DashboardActions.swift:203`). | auto (recommended) 2026-12-07 |
| D16 | Timed event with no end | When `startTime` is set and `Event.endTime` is null, the server returns `endTime` = `startTime` + 60 minutes, capped at `23:59`; when `startTime` + 60 would equal `startTime` after capping (start `23:59`), it returns `23:59`. The contract never returns a non-null `startTime` with a null `endTime`. Applies to LESSON rows (`enrollment-sync.ts:226-237` writes `startTime = smsTime`, no end) and any other row. Rejected: the mapper filling it — one rule at the producer, so a future web consumer gets the same shape; `isAllDay: true` — loses the time the leader set. | auto (recommended) 2026-12-07 |
| D17 | Walking search | Calendar search is not walked and not built further: the built screen has no control that opens it (D5). The d2m screen keeps its search code untouched. Rejected: a d2m `request_project_change` for a search trigger — widens the scope the owner set (D1) for a screen d2m owns. | auto (recommended) 2026-12-07 |
| D18 | Tab bar handover | On the Calendar root: the shell passes `fullScreen: true` to the root page's padding (`UI2Shell.swift:261`) and the container applies `.ignoresSafeArea(.container, edges: .bottom)`, so the screen's own 84 pt bar sits where the shell's does; the shell's bar is removed without animation when the change comes from a tab switch (C-084: tab switches are instant), and keeps `Motion.standard` for a pushed full-screen page. The add menu's `.actionMenuPresentation` moves, unchanged, from the shell TabBar onto the always-mounted tab `ZStack` (`UI2Shell.swift:94-103`); `root(for: .calendar)` passes `onAdd: { addMenuActions = Self.addMenuActions; addMenuOpen = true }`. Rejected: a `libraryAddRequest`-style flag — the closure is already in the shell's scope; animating the bar away — two bars show during the slide. | auto (recommended) 2026-12-07 |

## Contract

Shared type **CalendarEvent**:
`{ id: string, groupId: string, groupName: string, type: "LESSON"|"MEETING"|"ONLINE"|"DEADLINE"|"SOCIAL"|"OTHER", title: string, localDate: "YYYY-MM-DD", startTime: "HH:mm"|null, endTime: "HH:mm"|null, isAllDay: boolean, timezone: string|null, locationName: string|null, externalUrl: string|null, isRecurring: boolean, enrollmentId: string|null }`
- `isAllDay` is `true` when `Event.isAllDay`, or when `startTime` is null; then `startTime` and
  `endTime` are `null`. When `isAllDay` is `false`, both are non-null `HH:mm` local wall clock
  (D16 fills a missing end). `endTime < startTime` means the event crosses midnight; the screen
  splits it (`CalendarHomeScreen.swift:141, 539-546`).
- `isRecurring` = `recurrenceGroupId != null`. `localDate` per D6.

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/calendar/events` | server | iphone (`CalendarActions.loadWindow`) | session (`requireAuth`) | `organizationId=<id>&start=YYYY-MM-DD&end=YYYY-MM-DD[&tz=<IANA>]` (D15); inclusive, `end ≥ start`, `(end − start) + 1 ≤ 1,500` days | `200 { success: true, events: CalendarEvent[] }`, ordered per D10 | `400 { success: false, error: "Invalid date range" }` (missing, malformed, `end < start`, span > 1,500) · `400 { success: false, error: "Invalid query" }` (missing `organizationId`, invalid `tz`) · `401` · an org the caller cannot manage → `200` with `events: []` (D11) |

## Schema & API changes

| # | Change | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | — | `GET /api/calendar/events` | cross-group date-range read for the calendar | landed a5e4e9f4 (no migration — route only) |

No schema change (established 2026-12-07). `Event` already has `@@index([groupId, date])`.

**Data plan:** none — read-only; touches no existing rows.

## server

- `src/routes/calendar.ts`, mounted `app.use('/api/calendar', calendarRoutes)` in `index.ts` (next to
  `/api/home`, `index.ts:521`), `router.get('/events', requireAuth, …)`, thin: validate the query with
  zod (`organizationId`, `start`, `end`, `tz` — every param declared, or `z.object` strips it), call
  the service, return the envelope; `401` when `req.user` has no id. Template: `routes/home.ts:14-100`
  (zod query, `callerOf`, envelopes, compact `@openapi` block).
- `src/services/calendarService.ts`:
  - `listEvents(userId, orgId, start, end, tz): Promise<CalendarEvent[]>` — D11 scope, D12 range, D10
    order. Selects only the fields the contract returns plus `Event.timezone`,
    `enrollment: { select: { timezone } }` and `group: { select: { name } }`.
  - `toCalendarEvent(row, tz): CalendarEvent` — pure; computes `localDate` (D6) with
    `utils/timezone.ts` `localDate`, `isAllDay`, D16's end and `isRecurring`.
  - `parseRange(start, end)` — pure; returns the dates or the 400 reason. Copy `isRealDate` /
    `validateDayRange` (`services/home-dashboard.ts:128-137`).
- Fixture layer `server/fixtures/screens/calendar-home.ts` (house rule; `runner.ts:89-106` discovers
  it, no index to edit): its `full` scenario adds, on the Fixtures user's org-1 groups and relative to
  `ctx.now`, at least one event of each type `MEETING`, `ONLINE`, `DEADLINE`, `SOCIAL`, `OTHER`; one
  all-day event; one recurring series (shared `recurrenceGroupId`); one event crossing midnight
  (`startTime '22:00'`, `endTime '01:00'`); one event with a location and one with an external URL;
  one event at Sydney local midnight with `timezone: 'Australia/Sydney'`
  (`context.ts:108` `zonedTime`). **It also creates its own LESSON events** — the base fixtures write
  only `ScheduledLesson` rows, never `Event` (`fixtures/lesson-content.ts:103-116`): a few, on base
  enrollments, shaped as `enrollment-sync.ts:226-237` writes them (`enrollmentId`,
  `scheduledLessonId`, `startTime '08:00'`, no `endTime`, date = `zonedMidnight` of the local day).
  Ids from `fixtureId('event', n)` in a fresh range (1–3 and 7001–7201 are taken). Non-LESSON events
  go in the future or on groups 2–4, and no title uses the word "Grace", so
  `groups-browse.db.test.ts:89-91` and `search-home.db.test.ts` keep passing.
- 🔴 `docker restart makeready-server` after edits; curl with a non-bot User-Agent.

## iphone

Container and mapper under `iphone/MakeReady/UI2/Containers/Calendar/`; Actions under
`State/Actions/`; models under `State/Models/`. Nothing under `iphone/MakeReadyUI/` changes
(d2m-owned). 🔴 The project is not a synchronized folder: every new file gets a file reference, a
group entry and a MakeReady Sources entry in `project.pbxproj`, then `ruby
iphone/scripts/capture-targets.rb` syncs MakeReadyCapture (`--check` verifies); tests go in
MakeReadyCaptureTests.

- `State/Models/CalendarHomeModels.swift` (new): `CalendarEvent` (`Codable`, `Identifiable`)
  matching §Contract — `type` decoded as `String`, `localDate` / `startTime` / `endTime` as `String`,
  never `Date`; `CalendarWindow`; `CalendarEventsResponse { success, events, error? }`
  (`SearchModels.swift:39-45` shape). The name `CalendarEvent` is free; the legacy
  `CalendarModels.swift`, `calendarEvents` and `SplitCalendarEvent` are untouched.
- `AppState.calendarWindow: CalendarWindow?` — `{ start, end, events: [CalendarEvent], loadedAt }`,
  in memory only (`PersistedState` copies fields explicitly, so nothing to exclude), declared with
  the in-memory domains (`AppState.swift:175-203`) and set to `nil` in `clearInMemory()`.
- `State/Actions/CalendarActions.swift` over `APIClientProtocol`: `loadWindow(now:calendar:) async
  throws` computes D4's range, sends D15's params (`DashboardActions.queryValue` encoding), decodes
  with `JSONDecoder.apiDecoder` and replaces `AppState.calendarWindow`; D9's cancellation, 401 and
  stale-generation handling copied from `SearchActions.swift:45-57, 201-234`.
- `CalendarHomeMapper` — pure: `state(window:loadFailed:now:timeZone:) -> CalendarHomeScreen.State`.
  Per event: `eventDates` = `localDate`; `eventTitles` = `title`; `eventTypes` =
  `type.lowercased()`; `eventStarts` / `eventEnds` = the time or `""` when all-day;
  `eventLocations` / `eventURLs` = the value or `""`; `eventGroups` = `groupName`;
  `eventRecurring` = `isRecurring`. `loading` = no window and not `loadFailed` (D9). Plus D13's
  fixed fields and D5's two `false`s.
- `CalendarHomeContainer` — reads `AppState`, refreshes in `.task` (D9; `SearchHomeContainer.swift:
  26-66` pattern), passes `onSelectTab: { model.apply(.tab($0)) }` (the screen's `TabBar.Tab` is the
  shell's type) and `onAdd` up to the shell (D7, D8, D18); `onOpenEvent` and `onSearch` stay no-ops.
  Never put `.id()` on the screen: it seeds mode and selection once in `init`, and a data-keyed id
  would reset the leader's day view on every refresh. `now` and `timeZone` injected for tests.
- Shell: `UI2Shell.RootPage` gains `.calendar` and loses `.empty` (then unused — delete
  `EmptyPage.swift`); `rootPage(for: .calendar)` = `.calendar`; `root(for:)` renders the container.
  `UI2ShellModel.showsTabBar` (`:205`) adds `&& !(tab == .calendar && path(for: .calendar).isEmpty)`
  (D7). The add menu and padding move per D18 (settles F1).
- Recipes: `/ios-error-surface` for D9, `/transition-review` for D18's TabBar change.

## Testing

- **server** — `calendarService` unit tests: `toCalendarEvent` for a LESSON at local midnight in
  `Australia/Sydney` and `America/Chicago` (correct day), a plain event with `timezone`, all-day,
  recurring; a timed event with no end (D16, incl. start `23:30` → `23:59`); the `tz` fallback (D6)
  for a null-zone event; a LESSON across a DST fall-back (F5); `parseRange` for each 400 reason and
  the 1,500-day inclusive boundary. Route request tests (`home-days-group.request.test.ts` mocked
  style for validation; real-DB `group-authorization.test.ts` + `test/helpers/api-auth.ts` for scope):
  401 unauthenticated; 400 without `organizationId`; 200 returns only managed groups in the requested
  org (a member-only group and another org's group the same user is Admin in excluded); an
  unmanageable org → `events: []`; inactive events and inactive groups excluded; D10 order; an event
  at a range edge appears once.
- **iphone** — XCTest with injected `AppState()` and `StubAPIClient` (`SearchActionsTests.swift:21-40`),
  like `YoutubeEditorContainerTests`: mapper field-by-field (all-day → `""`, nil location → `""`, type
  lowercased, D13's formats incl. `topMonth` `yyyy-MM`); D4's range on a fixed `now` spanning a leap
  year; the request carries `organizationId` and `tz`; first load shows `loading` then the events; a
  failed first load ends `loading` with no events; a failed refresh keeps the window and records one
  non-surfaced error; a cancellation records none; `clearInMemory()` empties the window;
  `rootPage(for: .calendar) == .calendar` (update `UI2ShellModelTests.swift:7-11`, which asserts
  `.empty`); `showsTabBar` false on the Calendar root and true on the other three tabs (`:46-58`).
- **The cross-app walk** (`walk.md`), fixtures reset, signed in as the Fixtures identity on Local:
  1. Calendar tab → the month grid; dots on days with fixture events; one tab bar, Calendar selected,
     sitting at the bottom edge with no gap, and no second bar sliding away during the switch.
  2. Tap a day with events → week strip and timeline; each event at its stored time; the all-day event
     in the all-day row; the overnight event split across two days.
  3. The UTC+ event sits on its local day, not the day before.
  4. Today → back to today. Back → month grid.
  5. + → the standard add menu; Home tab → Home, Calendar again → the calendar, already filled.
  6. Turn the server off, switch tabs and back → the calendar stays filled and no error banner shows
     (D9).
  Search is not walked (D17).

## Out of scope

- New event and Event detail screens, and anything an event tap would open (owner 2026-12-07).
- Calendar search in any form — the built screen has no control that opens it (D5, D17).
- Deep links and notification targets for the calendar: `DeepLink` has no calendar case and the UI 2.0
  shell drops every deep link (its D17) (`PushNotificationManager.swift:13-20`, `UI2Shell.swift:180-185`).
- The stale "PREVIEW ONLY" header in `CalendarHomeScreen.swift:5-8` — d2m-owned.
- The web calendar (owner 2026-12-07).
- Editing `docs/ui2/README.md` / `screen-map.md`, which still say Calendar is not a tab — owned by
  `/ui2-*` and d2m.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | The add menu is presented from the shell's TabBar (`UI2Shell.swift:108-139`; `ActionMenuPresentation.swift:120-146` holds its own `@State` and hands its overlay to `.ui2OverlayHost()`); hiding that bar on Calendar (D7) destroys the menu's host. | settled by D18 — the presentation moves onto the always-mounted tab `ZStack`; walk step 5 checks it |
| F2 | A 4-year window for a leader with many groups may be large (≈ 300 B an event); LESSON rows dominate (one per lesson day per enrollment). | build-time risk — the server task measures the fixture response; the query is one range on `@@index([groupId, date])` with a narrow select |
| F3 | Events created through the API store whatever instant the caller sent. The live `POST /api/groups/:groupId/events` is `routes/enrollments.ts:2057` (mounted `index.ts:489`, ahead of `routes/events.ts:270` at `:501`) and sets no `timezone`; no iPhone or client caller creates events today. | noted, not fixed — D6's `tz` fallback places such events on the leader's day |
| F4 | contract: D11's "session's current organization" does not exist on the server (`src/types/session.d.ts:10-38`), and `groupManageFilter` (`permission.ts:342-348`) spans every org the user manages (`{}` for super admins). | contract corrected — D15 adds `organizationId`, D11 intersects it; pass 2 traced the iPhone side (`AppState.organizationId`, `AppState.swift:133`; the Home precedent) |
| F5 | LESSON dates from the older weekday walk (`enrollment-schedule.ts:31-49`, `enrollment-sync.ts:150`) and `recurrence.ts:15-35` step with `setDate` in the server zone; across a DST fall-back a local-midnight instant drifts an hour and D6 places it the day before. Fixture schedules sit at Chicago noon and are unaffected. | build-time risk — the server service task adds the DST unit test and records what it shows; no rounding without an owner ruling |
| F6 | contract: a timed event with no `endTime` (every LESSON row) gets a month dot but no block on the day timeline — `timedEvents` requires both (`CalendarHomeScreen.swift:532-536`). | contract corrected — D16 |
| F7 | The built screen has no control that opens search (`CalendarHomeScreen.swift:347-348, 790-791`), so the old walk step 5 could not be walked. | settled by D5 / D17 — search dropped from the walk |
| F8 | The screen re-parses every event on each access, and `monthDays` does it for each of 49 months; with ~2,000 events a scroll past a month boundary is ~100k parses (`CalendarHomeScreen.swift:252, 400-414, 436, 459-460, 857-858`). | build-time risk — the iPhone container task checks scroll on the fixture window; a jank fix is a d2m `request_project_change` to cache parsed events, never an edit here |
| F9 | The screen parses `now` without `en_US_POSIX` and silently falls back to Nov 14 2023 on failure (`CalendarHomeScreen.swift:911-934`). | build-time risk — D13 formats with `en_US_POSIX`; the mapper test pins the formats |

## Plan

The plan, task by task: `docs/features/calendar-home/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · calendarService pure helpers — range, local day, end time
- Phase 1 · Task 2 · `listEvents` and `GET /api/calendar/events`
- Phase 1 · Task 3 · `calendar-home` fixture layer, response size, contract freeze
- Phase 2 · Task 4 · Calendar models, `AppState.calendarWindow`, `CalendarActions`
- Phase 2 · Task 5 · `CalendarHomeMapper`
- Phase 3 · Task 6 · `CalendarHomeContainer`
- Phase 3 · Task 7 · Shell — Calendar root, one tab bar, the add menu re-hosted

## Fixes

Shared cause for every row below: the agent walk's iPhone UI-test host (`MakeReadyCapture`) won't build — `MakeReadyCaptureTests/ViewRegistry.swift:5154` and `:5685` use `CaptureDevice`, which lives in `CaptureDevices.swift`. That file isn't in the target, and adding it fails on `SnapshotTesting`. The break came from main (19e03e26, activities-player) through the walk-lane merge; calendar-home changes neither file. One iphone fix to the capture harness build unblocks all seven rows, then re-walk.

- [x] iphone: E1 Calendar tab → month grid with dots, one flush tab bar, no second bar while switching — expected the walk to drive it, saw UNVERIFIABLE: capture UI-test build fails (`cannot find 'CaptureDevice' in scope`) (agent walk round 1) — fixed ba731d5d: the capture harness builds again; re-walk owed
- [x] iphone: E2 Day view — events at their stored times, an all-day row, the overnight event split, the LESSON 08:00–09:00 block — expected the walk to drive it, saw UNVERIFIABLE: same build failure (agent walk round 1) — fixed ba731d5d: the capture harness builds again; re-walk owed
- [x] iphone: E3 Sydney call shows on its Sydney local day — expected the walk to drive it, saw UNVERIFIABLE: same build failure (server side passed in row 1) (agent walk round 1) — fixed ba731d5d: the capture harness builds again; re-walk owed
- [x] iphone: E4 Today → today; Back → month grid — expected the walk to drive it, saw UNVERIFIABLE: same build failure (agent walk round 1) — fixed ba731d5d: the capture harness builds again; re-walk owed
- [x] iphone: E5 + → the standard add menu; Home → Calendar is already filled — expected the walk to drive it, saw UNVERIFIABLE: same build failure (agent walk round 1) — fixed ba731d5d: the capture harness builds again; re-walk owed
- [x] iphone: E6 Calendar root + → Invite a member → one tab bar on the push; back (button and swipe) → one bar — expected the walk to drive it, saw UNVERIFIABLE: same build failure (agent walk round 1) — fixed ba731d5d: the capture harness builds again; re-walk owed
- [x] iphone: E7 walk server stopped → Calendar stays filled with no error banner (D9) — expected the walk to drive it, saw UNVERIFIABLE: same build failure (agent walk round 1) — fixed ba731d5d: the capture harness builds again; re-walk owed
- [x] iphone: E1 Calendar root's own tab bar sits flush with the shell bar — expected `C-084 TabBar` at the shell `TabBar`'s frame (y 872–956 on a 956 pt window, iPhone 17 Pro Max), saw y 875–959: it overhangs the bottom edge 3 pt and its icons drop 3 pt on every Home↔Calendar switch; suspect `.ignoresSafeArea(.container, edges: .bottom)` in `UI2/Containers/Calendar/CalendarHomeContainer.swift` with `MakeReadyUI/Screens/Calendar/CalendarHomeScreen.swift`'s layout (agent walk round 2) — fixed 927d2958 (+ tests 06028ef1): the body region was floored at its 813 pt reference seed (`.frame(maxHeight:)` never shrinks below content); `minHeight: 0` lets it take the offered 810, so C-084 ends on the bottom edge; `testTabBarSitsFlushOnAShorterPage` seen red without the fix, phase tier GREEN 06028ef; re-walk owed
