# calendar-home — spec
> lg · none

## Idea

**Why.** The UI 2.0 Calendar tab is an empty page today. d2m has already built the `calendar-home`
screen (month grid, curtain into a week strip and day timeline, Today, search), but nothing feeds it
real data and the shell never shows it. Leaders need one place to see every event across every group
they manage — lessons from enrollments, meetings, deadlines and the rest.

**What success looks like.** A leader taps Calendar and sees the month grid with a dot under every day
that has an event in a group they manage. Tapping a day opens that week with the day's timeline, each
event at its own wall-clock time and on its correct local day, in every time zone. Typing in search
finds events by title or location. The tab bar looks and behaves exactly as on every other tab.

**In your words.** "for now let's just get the main calendar view working" → D1, D2 · "basically
let's just implement the calendar-home screen" → D1 · "the rest is somewhat obvious" → D3

**The concept.** One new server read returns every event in the leader's managed groups between two
dates, each with its local day already worked out. A new iPhone container loads today ±24 months in
one call, keeps it in `AppState`, and maps it into the screen's flat `State` arrays. The screen does
everything else itself: it windows ±24 months, picks each day's events and filters search locally.

```mermaid
flowchart LR
  Tab[Calendar tab] --> C[CalendarHomeContainer]
  C -->|first load / refresh| A[CalendarActions]
  A -->|GET /api/calendar/events| S[calendarService.listEvents]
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
| client | ⬜ | the web calendar is out of scope (D2); no web code reads the new endpoint | — |
| iphone | ✅ | `CalendarHomeContainer` + mapper + Actions + `AppState.calendarWindow`; the shell renders it on the Calendar tab and hides its own TabBar there | §iphone |

**Sequencing:** contract (§Contract) → server implements and verifies (contract FREEZES) → iphone
builds the container against the frozen contract → the cross-app walk.

**Backward compatibility:** additive only — a new route under `/api/calendar/`; no existing route or
response changes. Released iPhone builds never call it and see nothing different. The UI 2.0 shell
is the only caller.

**Blast radius:** read-only over `Event`, `Group`, `Enrollment`. Authorization reuses
`groupManageFilter`. The shell change touches only the Calendar tab's root and its TabBar visibility.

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
| D5 | Search | No server search. `onSearch` is a no-op; the screen filters the loaded window itself (word-AND over title and location). `searchFetching` and `searchFailed` are always `false`. Rejected: `/api/calendar/search` — the screen drops anything outside its own filter and window. | (assumed at intake) 2026-12-07 |
| D6 | Local day | `localDate` = `Event.date` formatted by `localDate()` in `Event.timezone`, else the event's enrollment's `timezone`, else `UTC`. Rejected: the UTC date part — lessons in UTC+ zones land a day early. | (assumed at intake) 2026-12-07 |
| D7 | One tab bar | `UI2ShellModel.showsTabBar` is `false` while the Calendar tab's root is showing; the screen's own TabBar drives tab switches (`onSelectTab` → `model.apply(.tab(_))`) and +. Rejected: asking d2m to drop the screen's bar — a handover change for no visible gain. | (assumed at intake) 2026-12-07 |
| D8 | The + button | The screen's `onAdd` opens the shell's standard add menu (`UI2Shell.addMenuActions`, the same rows as on Home). Rejected: a no-op — a dead + on one tab only. | (assumed at intake) 2026-12-07 |
| D9 | Loading and errors | `AppState.calendarWindow` holds the last loaded window in memory for the session. Calendar shows the screen's `loading` spinner only when there is no window yet. Every time the Calendar tab becomes visible the container refreshes; a failed refresh keeps the shown window and calls `AppState.recordError(_, context: "calendar", surface: .banner)`. Rejected: blanking the screen on failure — a network blip would wipe a calendar the leader was just reading. | (assumed at intake) 2026-12-07 |
| D10 | Ordering | Events are sorted by `localDate`, then all-day first, then `startTime`, then `title`, then `id`. Rejected: database order — unstable across calls. | (assumed at spec) 2026-12-07 |
| D11 | Org scope | Groups are those matching `groupManageFilter(userId)` inside the session's current organization; events with `isActive = false` and groups with `isActive = false` are excluded. Rejected: every org the user belongs to — the rest of the 2.0 shell is scoped to the current org. | (assumed at spec) 2026-12-07 |
| D12 | Range edge | The query pads the range by one day each side on `Event.date` in UTC, then keeps rows whose computed `localDate` falls in `[start, end]`. Rejected: filtering on the raw instant — drops or duplicates events at time-zone edges. | (assumed at spec) 2026-12-07 |
| D13 | The `now` prop | The container passes `now` as the device's local `yyyy-MM-dd'T'HH:mm`, recomputed on every refresh, and `topMonth` / `selectedDate` as today. `mode` `month`, `origin` `month`, `query` empty. Rejected: a timer — the screen only needs `now` for the red line and Today. | (assumed at spec) 2026-12-07 |
| D14 | Event ids | The screen's positional ids (`event-N`) are left as they are; with taps a no-op (D2) nothing reads them. The real `CalendarEvent.id` stays in `AppState` for the detail screen to come. Rejected: a d2m change now — a handover round trip for ids nothing reads until the detail screen exists. | (assumed at spec) 2026-12-07 |

## Contract

Shared type **CalendarEvent**:
`{ id: string, groupId: string, groupName: string, type: "LESSON"|"MEETING"|"ONLINE"|"DEADLINE"|"SOCIAL"|"OTHER", title: string, localDate: "YYYY-MM-DD", startTime: "HH:mm"|null, endTime: "HH:mm"|null, isAllDay: boolean, timezone: string|null, locationName: string|null, externalUrl: string|null, isRecurring: boolean, enrollmentId: string|null }`
- `isAllDay` is `true` when `Event.isAllDay`, or when `startTime` is null; then `startTime` and
  `endTime` are `null`.
- `isRecurring` = `recurrenceGroupId != null`. `localDate` per D6.

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/calendar/events` | server | iphone (`CalendarActions.loadWindow`) | session (`requireAuth`) | `start=YYYY-MM-DD&end=YYYY-MM-DD`, inclusive, `end ≥ start`, span ≤ 1,500 days | `200 { success: true, events: CalendarEvent[] }`, ordered per D10 | `400 { success: false, error: "Invalid date range" }` (missing, malformed, `end < start`, span > 1,500) · `401` |

## Schema & API changes

| # | Change | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | — | `GET /api/calendar/events` | cross-group date-range read for the calendar | planned |

No schema change (established 2026-12-07). `Event` already has `@@index([groupId, date])`.

**Data plan:** none — read-only; touches no existing rows.

## server

- `src/routes/calendar.ts`, mounted with `app.use('/api', …)` in `index.ts`, thin: validate the query
  with zod, call the service, return the envelope. OpenAPI annotation like the neighbouring routes.
- `src/services/calendarService.ts`:
  - `listEvents(userId, orgId, start, end): Promise<CalendarEvent[]>` — D11 scope, D12 range, D10
    order. Selects only the fields the contract returns plus `Event.timezone`, the enrollment's
    `timezone` and the group's `name`.
  - `toCalendarEvent(row): CalendarEvent` — pure; computes `localDate` (D6) with `utils/timezone.ts`
    `localDate`, `isAllDay` and `isRecurring`.
  - `parseRange(start, end)` — pure; returns the dates or the 400 reason.
- Fixture layer `server/fixtures/screens/calendar-home.ts` (house rule): its `full` scenario adds, on
  the fixture groups and relative to `ctx.now`, at least one event of each type `MEETING`, `ONLINE`,
  `DEADLINE`, `SOCIAL`, `OTHER`; one all-day event; one recurring series; one event crossing midnight;
  one event with a location and one with an external URL; one event in a UTC+ time zone. LESSON events
  come from the base enrollments.
- 🔴 `docker restart makeready-server` after edits; curl with a non-bot User-Agent.

## iphone

All new files under `iphone/MakeReady/UI2/Containers/Calendar/`. Nothing under `iphone/MakeReadyUI/`
changes (d2m-owned).

- `CalendarEvent` model (`Codable`, `Identifiable`) matching §Contract, in `State/Models/`.
- `AppState.calendarWindow: CalendarWindow?` — `{ start, end, events: [CalendarEvent], loadedAt }`,
  in memory (not disk-persisted). The legacy `calendarEvents` / `SplitCalendarEvent` are untouched.
- `CalendarActions` over `APIClientProtocol`: `loadWindow(now:calendar:) async throws` computes D4's
  range, calls the endpoint and replaces `AppState.calendarWindow`.
- `CalendarHomeMapper` — pure: `state(window:now:timeZone:) -> CalendarHomeScreen.State`. Per event:
  `eventDates` = `localDate`; `eventTitles` = `title`; `eventTypes` = `type.lowercased()`;
  `eventStarts` / `eventEnds` = the time or `""` when all-day; `eventLocations` / `eventURLs` = the
  value or `""`; `eventGroups` = `groupName`; `eventRecurring` = `isRecurring`. `loading` = no window.
  Plus D13's fixed fields and D5's two `false`s.
- `CalendarHomeContainer` — reads `AppState`, refreshes on appear (D9), passes `onSelectTab` and
  `onAdd` up to the shell (D7, D8); `onOpenEvent` and `onSearch` stay no-ops. `now` and `timeZone`
  injected for tests.
- Shell: `UI2Shell.RootPage` gains `.calendar`; `rootPage(for: .calendar)` = `.calendar`;
  `root(for:)` renders the container. `showsTabBar` is `false` on the Calendar root (D7). The add menu
  must still open there: today its presentation hangs off the shell's TabBar (`UI2Shell.swift:115`),
  so it moves to a host that stays mounted, or the Calendar request goes through a model flag like
  `libraryAddRequest` (F1).
- Recipes: `/ios-error-surface` for D9, `/transition-review` for the TabBar visibility change.

## Testing

- **server** — `calendarService` unit tests: `toCalendarEvent` for a LESSON at local midnight in
  `Australia/Sydney` and `America/Chicago` (correct day), a plain event with `timezone`, all-day,
  recurring; `parseRange` for each 400 reason and the 1,500-day boundary. Route request tests: 401
  unauthenticated; 200 returns only managed groups in the current org (a member-only group and another
  org's group excluded); inactive events excluded; D10 order; an event at a range edge appears once.
- **iphone** — XCTest with injected `AppState()` and closures, like `YoutubeEditorContainerTests`:
  mapper field-by-field (all-day → `""`, nil location → `""`, type lowercased); D4's range on a fixed
  `now`; first load shows `loading` then the events; a failed refresh keeps the window and records one
  error; `rootPage(for: .calendar) == .calendar`; `showsTabBar` false on the Calendar root and true on
  the other three tabs.
- **The cross-app walk** (`walk.md`), fixtures reset, signed in as the Fixtures identity on Local:
  1. Calendar tab → the month grid; dots on days with fixture events; one tab bar, Calendar selected.
  2. Tap a day with events → week strip and timeline; each event at its stored time; the all-day event
     in the all-day row; the overnight event split across two days.
  3. The UTC+ event sits on its local day, not the day before.
  4. Today → back to today. Back → month grid.
  5. Search a fixture event's title word → it is listed; a location word → found.
  6. + → the standard add menu; Home tab → Home, Calendar again → the calendar, already filled.
  7. Turn the server off, switch tabs and back → the calendar stays filled and an error banner shows.

## Out of scope

- New event and Event detail screens, and anything an event tap would open (owner 2026-12-07).
- Searching beyond ±24 months, or by description (D5).
- The web calendar (owner 2026-12-07).
- Editing `docs/ui2/README.md` / `screen-map.md`, which still say Calendar is not a tab — owned by
  `/ui2-*` and d2m.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | The add menu is presented from the shell's TabBar (`UI2Shell.swift:115`); hiding that bar on Calendar (D7) removes the menu's host. | build-time risk — the shell task moves the presentation or routes a request flag; the walk's step 6 checks it |
| F2 | A 4-year window for a leader with many groups may be large (≈ 300 B an event). | audit measures the response on the fixtures; the query uses `@@index([groupId, date])` |
| F3 | Events created through the API store whatever instant the caller sent; a caller sending UTC midnight with a UTC+ `timezone` would land a day early. No such caller exists in this repo. | noted, not fixed |
