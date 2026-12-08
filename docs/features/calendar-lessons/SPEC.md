# calendar-lessons — spec
> md · no ticket

## Idea

**Why.** A leader opening a day in the UI 2.0 Calendar tab should see at a glance which lessons their groups have that day. Today lessons show only as small chips in the day timeline's all-day row, which reads poorly and gives no sense of which program or group each lesson belongs to.

**What success looks like.** A leader opens a day that has lessons and sees one card per lesson, pinned above the hours: the program's cover image as an avatar, the program name, and "Day 14 · Tuesday Men's Group" beneath it. On a busy day, two cards show, then "+N more" expands the rest. The hours keep their room.

**In your words.** "it's more important that the lesson card actually fits on the list of events on the day page" → D2 · "don't worry about matching their height to the actual time" → D2 · "the card should be simple … [cover image] <lesson name> / lesson number" → D1, D3

**The concept.** The server already sends every lesson as a calendar event (type `LESSON`). It now also sends, for each one, the study program's name and cover image and the lesson's day number. On the phone, the calendar-home day page takes LESSON events out of the all-day chip row and shows them as lesson cards in a pinned stack above the hours. The stack collapses past two cards. Cards are not placed or sized by time, and tapping one does nothing yet.

```mermaid
flowchart LR
  E[Event type LESSON<br/>dayNumber, enrollmentId] --> S["GET /api/calendar/events<br/>+ programName, programCoverImageUrl, dayNumber"]
  S --> M[CalendarHomeMapper<br/>new parallel arrays]
  M --> D[calendar-home day page]
  D --> L[lesson card stack<br/>pinned above C-120 hours]
```

**How it fits today.** Enrollment sync writes one `Event` per scheduled lesson: `type: LESSON`, title `Day <n>: <program name>`, `dayNumber`, `enrollmentId`, no start time.¹ The calendar endpoint built by calendar-home returns these events with `title`, `type`, `groupName` and `enrollmentId`. It does not return the program's name or cover, or the day number, as fields of their own.² Lessons have no cover image of their own; the cover is the study program's `coverImageUrl`.³ On the day page, all-day events, lessons included, render as chips in C-120 DayTimeline's pinned all-day row (3 shown, then an overflow chip).⁴

¹ server/src/services/enrollment-sync.ts:171,229-236 · ² server/src/services/calendarService.ts:12-27,120-137 · ³ server/prisma/schema.prisma model StudyProgram (coverImageUrl), model Lesson (programId, position only) · ⁴ iphone/MakeReadyUI/DayTimeline.swift:15,82-111

**Approaches considered.** Chosen: three additive fields on the existing endpoint plus a card stack in the day page. Rejected: having the phone look up each enrollment's program for its cover. That would mean an extra call per enrollment, and the endpoint already joins the enrollment.

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `GET /api/calendar/events` adds `programName`, `programCoverImageUrl`, `dayNumber` to each event | §server |
| client | ⬜ | The web app has no calendar-home screen and does not call this endpoint | — |
| iphone | ✅ | The calendar-home day page shows LESSON events as lesson cards pinned above the hours (d2m builds the card and its slot); the container maps the new fields | §iphone |

**Sequencing:** contract settled → server adds the fields and its tests pass (contract FREEZES) → d2m builds the lesson card and the day-page slot from a request → the container maps the new fields → agent or owner walk.

**Backward compatibility:** the three fields are additive and nullable. The released iPhone app (2.1.0) decodes calendar events with fields it ignores, so it is unaffected. The released app does not call this endpoint anyway: calendar-home is unreleased.

**Blast radius:** only `CalendarActions.loadWindow` reads `GET /api/calendar/events`. The card replaces lesson chips in calendar-home's all-day row, and nothing else on the phone renders them.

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
| D1 | What a lesson card is | On the calendar-home day page, every event with `type == "lesson"` on the shown day renders as one lesson card: a circular avatar of the program cover on the leading edge, then two lines. Every other type keeps its current rendering (all-day chips, timed blocks). Rejected: a time-scaled block, because lessons have no start or end time. | owner 2026-12-08 |
| D2 | Where the cards sit | The cards form one stack pinned at the top of the day page, above C-120's hour grid and below the subtitle hairline. Lesson events are removed from the all-day chip row; other all-day events stay as chips. The stack shows the first 2 cards (ordered by program name, then group name), then a "+N more" control that expands it to all cards. It collapses again when the day changes. Rejected: pinning every card (a busy day pushes the hours off screen) and cards at the top of the scroll above 12 AM (out of sight when the day opens at its anchor). | owner 2026-12-08 |
| D3 | Card text | Line 1 is `programName`, single line with a tail ellipsis. Line 2 is `Day <dayNumber> · <groupName>`, single line with a tail ellipsis. Rejected: the program name alone (cards for the same program in two groups look identical) and the group name alone (it drops what is being studied). | owner 2026-12-08 |
| D4 | Avatar source | The avatar is the event's study program `coverImageUrl` (`programCoverImageUrl`). Lessons have no image of their own. When it is null, or the image fails to load, the avatar shows d2m's placeholder state for the card. Rejected: a lesson image, because the Lesson model has no image field and adding one would need a schema change and an authoring UI. | (assumed at brainstorm) 2026-12-08 |
| D5 | Server fields | Each `GET /api/calendar/events` event gains `programName: string \| null` (from `Event.enrollment.studyProgram.name`), `programCoverImageUrl: string \| null` (from `Event.enrollment.studyProgram.coverImageUrl`) and `dayNumber: number \| null` (`Event.dayNumber`). They are null when the event has no enrollment. One query with a nested select; no extra round trip. Rejected: a per-enrollment lookup on the phone (N extra calls). | (assumed at brainstorm) 2026-12-08 |
| D6 | Lesson without program data | A LESSON event whose `programName` is null (a hand-made lesson event with no enrollment) still renders as a card: line 1 is the event `title`, line 2 is `<groupName>` alone, or `Day <n> · <groupName>` when `dayNumber` is set. | (assumed at spec) 2026-12-08 |
| D7 | Tap | Tapping a lesson card does nothing, as every event tap on calendar-home (calendar-home D2). Rejected: opening the lesson, because no lesson-detail destination exists in UI 2.0 yet. | (assumed at brainstorm) 2026-12-08 |
| D8 | Who builds the UI | The lesson card (a new component) and its slot on the calendar-home day page are requested from d2m with `request_project_change`; the container never draws them. The screen's `State` gains the new per-event arrays as inputs with defaults, so existing previews and fixtures still build. Rejected: hand-editing MakeReadyUI, because d2m owns those views. | (assumed at spec) 2026-12-08 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/calendar/events` (amended) | server | iphone | session, as calendar-home | unchanged: `organizationId`, `start`, `end`, optional `tz` | unchanged envelope; each event adds `programName: string \| null`, `programCoverImageUrl: string \| null`, `dayNumber: number \| null` (D5) | unchanged |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | (wire only) CalendarEvent.programName | `GET /api/calendar/events` | card line 1 (D3) | planned |
| SC2 | ADD | (wire only) CalendarEvent.programCoverImageUrl | `GET /api/calendar/events` | card avatar (D4) | planned |
| SC3 | ADD | (wire only) CalendarEvent.dayNumber | `GET /api/calendar/events` | card line 2 (D3) | planned |

No database schema change (established 2026-12-08): every value already exists on `Event` and `StudyProgram`.

**Data plan:** none. The fields are read-only projections of existing columns.

## server

- `calendarService.ts`: add the three fields to `CalendarEvent` and `CalendarEventRow`. The `listEvents` select gains `dayNumber` and `enrollment: { select: { timezone, studyProgram: { select: { name, coverImageUrl } } } }`. `toCalendarEvent` maps them, null when `enrollment` is null (D5).
- No route change: `routes/calendar.ts` serializes what the service returns.

## iphone

- **d2m request (D8):** one `request_project_change` on `calendar-home` asking for:
  - a lesson card component: avatar from a cover URL with a placeholder state, and two single-line text rows (D1, D3, D4);
  - the day-page lesson stack above C-120's hours, with the 2-then-"+N more" collapse (D2);
  - LESSON events removed from the all-day chip row;
  - new `State` arrays `eventProgramNames`, `eventCoverURLs`, `eventDayNumbers` (defaults empty), parallel to the existing event arrays.

  Reference: this SPEC.
- **`CalendarWindow` model / `CalendarActions`:** decode the three new optional fields.
- **`CalendarHomeMapper`:** fill the three new arrays from the window ("" / 0 for null).
- No change to the shell, `AppState` shape beyond the decoded fields, or the tab bar.

## Testing

- **server:** `server/test/calendar-events.test.ts` gains cases for:
  - a LESSON event from an enrollment returns `programName`, `programCoverImageUrl` and `dayNumber` matching the program and event;
  - a non-enrollment event returns all three as null;
  - a program with no cover returns `programCoverImageUrl: null`.
- **iphone:**
  - `CalendarActionsTests` decodes a payload with and without the new fields;
  - `CalendarHomeMapperTests` checks that the arrays are filled in event order and nulls map to "" / 0;
  - d2m's capture previews cover: a day with 1 lesson, a day with 4 lessons (collapsed), the same day expanded, and a lesson with no cover.
- **Cross-app walk:** sign in as Fixtures on Local → Calendar → tap a day that has lessons, then check:
  - each lesson is a card above the hours, showing the cover, the program name and "Day N · group";
  - lessons no longer appear as all-day chips;
  - on a day with 3+ lessons, "+N more" expands and collapses the stack;
  - swiping to another day re-collapses it;
  - a meeting with a time still draws in the hour grid.
- **Human verification:** the owner's phone, as above (images load from R2 on device).

## Out of scope

- Tapping a lesson card to open the lesson (no destination yet, D7).
- Lesson cards in the month grid: its dots are unchanged.
- Lesson cards in search results (search is parked).
- Giving lessons a time of day.
- The web client.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | calendar-home's latest UI work (UIKit month body, curtain, timeline slide, PageHeader) is uncommitted in the working tree at spec time | It must be committed before this feature's build starts, so d2m's request and the agents build on it |
| F2 | Event titles are cached at enrollment sync; a renamed program shows its old name in `title` but its new name in `programName` | Card line 1 uses `programName` (D3), so the card shows the current name |
