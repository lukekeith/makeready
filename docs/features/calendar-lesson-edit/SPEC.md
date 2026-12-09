# calendar-lesson-edit — spec
> md · ticket: none

## Idea

**Why.** A group leader looking at the calendar's day page sees each scheduled lesson as a card but can do
nothing with it: lesson taps are inert (calendar-home D2, calendar-lessons D7). The leader should be able to
act on that group's lesson from where they see it — above all, change what that group will get that day.

**What success looks like.** On the Calendar tab, day mode, a leader taps the 8 AM "Nathan's private study ·
Day 14" card; an action menu offers Preview lesson · Edit lesson · Reschedule lesson · Cancel lesson. Preview
shows the lesson as members see it. Edit opens that group's Day 14 in the activities editor; what they save is
what that group's members get, and the program and every other group are untouched.

**In your words.**
- "tapping it should open an action menu with: Preview lesson, Edit lesson, Reschedule lesson, Cancel lesson" → D2
- "the enrolled lesson should belong to the group and be scheduled on a specific day. This should be a discrete
  object that is not the base lesson object" → D1
- "For the features that don't have UI/UX yet designed in d2m, like reschedule, those don't need to do anything
  yet … For now just wire up the views we do support, which is editing the scheduled lesson from the enrollment" → D5

**The concept.**

```mermaid
flowchart LR
  Card[Lesson block on the day page] -- tap --> Menu[ActionMenuOverlay: 4 rows]
  Menu -- Preview lesson --> Viewer[".activityViewer on the schedule's current version"]
  Menu -- Edit lesson --> Own["GET /api/scheduled-lessons/:id/version → the group's own version (copied on first open)"]
  Own --> Editor[".activitiesEditor on its first activity"]
  Menu -- Reschedule / Cancel --> Nothing[no-op for now]
```

The group's lesson on its day is the `ScheduledLesson` (enrollment + scheduled date). Its content is whatever
`currentVersionId` points to: the program's published version until the group customizes it, then a
`LessonVersion` owned by the enrollment (`enrollmentId` set, `basedOnVersionId` = the version it was copied from).
Edit makes that copy the first time and repoints the schedule; every later edit writes the copy in place, live.

**How it fits today.** The calendar already returns lesson events with their enrollment, program name, cover
and day number¹, and the event row already links its scheduled lesson (`Event.scheduledLessonId`)². The
enrollment-owned version already exists as a concept: a schedule title edit copies the current version into a
PUBLISHED one owned by the enrollment and repoints the schedule³, version reads already admit a leader who
manages that enrollment⁴, and program sync already skips a schedule whose current version is enrollment-owned⁵.
What is missing: draft writes refuse any non-DRAFT version⁶, the UI 2.0 editor only knows program drafts
(`enrollmentId == nil`)⁷, a group leader who doesn't manage the program can't read the program's version for a
preview⁴, and nothing on the calendar is tappable for lessons⁸.

**Approaches considered.** Chosen: copy-on-first-edit into an enrollment-owned version, edited live (D1, D4).
Rejected: editing the program lesson (reaches every group; a group leader may not own the program); a draft +
publish step per group (needs a Publish row and a "has changes" state d2m hasn't designed); straight into the
editor with no menu (owner reversed it for the menu, D2).

¹ server/src/services/calendarService.ts:26-29,93-96 · ² server/prisma/schema.prisma (model Event, scheduledLessonId) ·
³ server/src/services/enrollment-lessons.ts:82-123 · ⁴ server/src/services/lesson-version.service.ts:50-61 ·
⁵ server/src/services/enrollment-sync-changes.ts:147 · ⁶ lesson-version.service.ts:170-190 ·
⁷ iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:1475 ·
⁸ iphone/MakeReady/UI2/Containers/Calendar/CalendarHomeContainer.swift:42, iphone/MakeReadyUI/DayTimeline.swift:259

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `scheduledLessonId` + `lessonVersionId` on calendar events; a new endpoint returning the group's own version (copied on first call); the existing draft writes accept an enrollment-owned version; version reads admit a leader who manages an enrollment scheduled on that version | §server |
| client | ⬜ | The web calendar is not part of this feature; the new fields are additive and the web ignores them | — |
| iphone | ✅ | Lesson blocks become tappable (d2m); the calendar container presents the 4-row action menu; Preview opens the existing viewer; Edit opens the existing editor scoped to the group's version | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone builds against it
(the d2m tap change can run in parallel) → the cross-app walk.

**Backward compatibility:** every server change is additive. The released iPhone app ignores the two new event
fields and never calls the new endpoint. Widening draft writes and version reads only admits callers that were
refused before; no response shape changes.

**Blast radius:** the enrollment-owned version is read by member lesson playback, progress and analytics through
`ScheduledLesson.currentVersionId` — the same path a schedule title edit already uses³, so they need no change.
Program sync reads `currentVersion.enrollmentId` and skips it⁵.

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
| D1 | What an edit changes | The group's lesson is the `ScheduledLesson`. Edit works on a `LessonVersion` owned by its enrollment: on the first Edit, the server copies the schedule's current version (title, estimatedSeconds, every activity with its `activityKey`, position, kind, title, document) into a new version with `enrollmentId` = the schedule's enrollment, `basedOnVersionId` = the copied version, and repoints `currentVersionId`. The base lesson, its program versions and every other enrollment are never written. Rejected: editing the program's lesson — it reaches every group and a group leader may not manage the program | owner 2026-12-09 |
| D2 | What a tap opens | Tapping a lesson block (`type == .lesson`, with a `scheduledLessonId`) on the calendar-home day page presents the UI 2.0 action menu (ActionMenuOverlay) with exactly four rows in this order: Preview lesson · Edit lesson · Reschedule lesson · Cancel lesson. Lesson all-day chips do the same. Other event taps stay no-ops. Supersedes calendar-lessons D7 (no-op lesson tap) for lessons. Rejected: straight into the editor (the owner chose the menu instead) | owner 2026-12-09 |
| D3 | Preview lesson | Pushes `.activityViewer(lessonVersionId: <the schedule's current version>, activityId: <its first activity by position>)`. Writes no progress and no response (the viewer is preview-only, text-activity D9). Creates no copy. A version with no activities: the row does nothing. Rejected: a member-style lesson player (none exists in UI 2.0) | (assumed at brainstorm) 2026-12-09 |
| D4 | When members see an edit | Live when saved. The enrollment-owned version is what members read, and each activity save writes it directly (no draft, no publish step). Rejected: draft then publish — needs a Publish row and a "has changes" state d2m hasn't designed | owner 2026-12-09 |
| D5 | Scope now | Build only the menu, Preview and Edit. The Reschedule lesson and Cancel lesson rows are shown and do nothing when tapped (no server call, menu dismisses). Their pickers, confirmations and endpoints, and an editor read-only state, are later work. Rejected: building all four now — their screens aren't designed in d2m | owner 2026-12-09 |
| D6 | Sent lessons | A lesson whose text went out (`ScheduledLesson.smsSentAt` set) cannot be edited: the server refuses writes to an enrollment-owned version that a sent schedule points at with 409 `LOCKED`, and the new endpoint returns the current version without copying it, with `locked: true`. Until the read-only state is designed (D5), Edit on a sent lesson still opens the editor and its existing save-failure alert reports the refusal. Rejected: lifting the lock — reverses an existing rule and member progress could stop matching | owner 2026-12-09 |
| D7 | Menu on sent lessons | All four rows stay enabled whatever `smsSentAt` says (Edit is limited by D6). Rejected: greying out Reschedule and Cancel once sent (recommended, not taken) | owner 2026-12-09 |
| D8 | Reschedule (later) | When built, Reschedule moves only this schedule and its calendar event to the picked date; other lessons keep their dates; a sent lesson keeps `smsSentAt`, so no second text. Recorded now so the deferred work starts settled. Rejected: shifting this and later lessons — that is the enrollment start-date edit | owner 2026-12-09 |
| D9 | Cancel (later) | When built, Cancel soft-removes only this schedule (`removedAt`), takes its event off the calendar and keeps member progress and responses; the program and other groups untouched; never through `DELETE /enrollments/:id/schedules/:sid`, which also deletes the program lesson. Rejected: deleting outright — irreversible and loses progress | owner 2026-12-09 |
| D10 | Who can use it | A caller who passes `enrollmentManageFilter` for the schedule's enrollment; anyone else gets 404 from the new endpoint. The calendar only lists events in groups the caller manages, so others never see the card. Rejected: program managers only — group leaders often don't own the program | (assumed at brainstorm) 2026-12-09 |
| D11 | Sync after an edit | No change: program sync already skips a schedule whose current version is enrollment-owned; the group's other lessons keep syncing. Rejected: a new sync rule — the existing one already does this | (assumed at brainstorm) 2026-12-09 |
| D12 | The copy's status | The copy is created `status: PUBLISHED`, `publishedAt: now`, `number` = the lesson's max version number + 1 — the shape `setScheduledLessonTitle` already writes. A version the enrollment already owns is reused, never copied again. Rejected: a DRAFT copy — members would read a draft and program code that filters `enrollmentId: null, status: DRAFT` would need to learn a second kind | (assumed at spec) 2026-12-09 |
| D13 | Writes to the group's version | `withDraftLock` admits a version when `status == DRAFT` (unchanged) **or** `enrollmentId` is set and the caller passes D10 for that enrollment; for the latter it throws 409 `LOCKED` when any schedule whose `currentVersionId` is this version has `smsSentAt` set. This covers every existing draft write: POST /api/lesson-versions/:id/activities, PATCH /api/lesson-versions/:id/activities/order, PUT and DELETE /api/content-activities/:id. Rejected: new parallel write endpoints — duplicates the editor's whole save path | (assumed at spec) 2026-12-09 |
| D14 | Preview read access | `resolveVersionAccess` also admits a version that is the `currentVersionId` of a schedule whose enrollment the caller can manage (read only; D13 governs writes). Rejected: copying on Preview — a preview must not change data | (assumed at spec) 2026-12-09 |
| D15 | Edit on an empty lesson | A version with no activities: Edit does nothing (no designed empty state). Rejected: opening the type picker — it is program-scoped today | (assumed at spec) 2026-12-09 |
| D16 | Editor scope | The editor reads and reloads by version id when its activity belongs to an enrollment-owned version (`GET /api/lesson-versions/:id`), not by `GET /api/lessons/:id/draft`; the program path is unchanged. Done returns to the calendar day page | (assumed at spec) 2026-12-09 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/calendar/events` (EDIT, additive) | server | iphone | session; events only in groups the caller manages (unchanged) | unchanged | each event adds `scheduledLessonId: string \| null` (Event.scheduledLessonId) and `lessonVersionId: string \| null` (that schedule's `currentVersionId`; null without a schedule) | unchanged |
| `GET /api/scheduled-lessons/:id/version` (ADD) | server | iphone | session; D10 | `:id` = ScheduledLesson id | `{ version, activities, media, locked }` — the LessonVersionPayload of the schedule's version after D1 (copied on first call unless `locked`); `locked: boolean` = `smsSentAt != null` | 404 `NOT_FOUND` (no schedule, removed schedule, or no access) |
| Draft writes (EDIT) — `POST /api/lesson-versions/:id/activities`, `PATCH /api/lesson-versions/:id/activities/order`, `PUT /api/content-activities/:id`, `DELETE /api/content-activities/:id` | server | iphone | session; D13 | unchanged | unchanged | adds 409 `LOCKED` (sent lesson, D6); 409 `NOT_DRAFT` still for a published program version |
| `GET /api/lesson-versions/:id` (EDIT) | server | iphone | session; D14 widens read access | unchanged | unchanged | unchanged |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | — | `GET /api/calendar/events` + `scheduledLessonId`, `lessonVersionId` | the menu needs the schedule and its version | planned |
| SC2 | ADD | — | `GET /api/scheduled-lessons/:id/version` | Edit opens the group's own version (D1, D6) | planned |
| SC3 | EDIT | — | draft writes admit enrollment-owned versions, 409 `LOCKED` | live group edits (D4, D13) | planned |
| SC4 | EDIT | — | `GET /api/lesson-versions/:id` read access | Preview for leaders who don't manage the program (D14) | planned |

No schema change (established 2026-12-09): `LessonVersion.enrollmentId`, `basedOnVersionId`,
`ScheduledLesson.currentVersionId`, `smsSentAt` and `Event.scheduledLessonId` all exist.

**Data plan:** no existing rows change. The copy is made on first Edit, per schedule; nothing is backfilled.

## server

- `calendarService.ts`: select `scheduledLessonId` and `scheduledLesson.currentVersionId`; serialize as SC1.
- New route file `scheduled-lessons.ts` mounted at `/api/scheduled-lessons`, with an OpenAPI block: SC2. Its
  service function lives beside `setScheduledLessonTitle` in `enrollment-lessons.ts` and shares the copy code
  with it (extract one `copyToEnrollmentVersion(tx, schedule)` used by both); runs in one transaction; a P2002 or
  race re-reads the schedule and returns its now-owned version.
- `lesson-version.service.ts`: D13 in `withDraftLock`, D14 in `resolveVersionAccess`; `LOCKED` added to the
  content error codes.

## iphone

- **d2m (handover, `check_project_change` → `request_project_change`):** C-120 DayTimeline lesson blocks call
  `onOpenEvent(event.id)` on tap, with a button trait and its label, superseding calendar-lessons D7; no visual
  change. CalendarHomeScreen already forwards `onOpenEvent`.
- **Models + mapper** (`CalendarHomeModels.swift`, `CalendarHomeMapper.swift`): decode `scheduledLessonId`,
  `lessonVersionId` (optional).
- **Container** (`CalendarHomeContainer.swift`): `onOpenEvent(id)` finds the event; a lesson event with a
  `scheduledLessonId` presents the ActionMenuOverlay through the shell's existing action-menu presentation (the
  pattern `EnrollDiscard` / `BiblePassageMenu` use), rows per D2; others stay no-ops.
- **Actions** (`EnrollmentActions`): `openScheduledLessonVersion(scheduleId:)` calls SC2 and upserts the
  version and its activities into `AppState` (the stores the editor already reads); failures route through
  `recordError(surface: true, friendlyMessage: "Couldn't open the lesson")`.
- **Preview** pushes `.activityViewer` per D3 (loading the version first when the store lacks it).
- **Edit** calls the action, then pushes `.activitiesEditor(activityId:)` on the first activity (D15 when none).
- **Editor** (`ActivitiesEditorContainer`): D16 — the `reloadDraft(lessonId:)` paths and the draft lookup at
  :1475 take the activity's own version when it is enrollment-owned; 409 `LOCKED` maps to the existing save
  alert.

## Testing

- **server:** route tests for SC2 — first call copies (new version owned by the enrollment, keys and documents
  equal, schedule repointed, program version untouched), second call reuses, sent schedule returns `locked`
  without copying, a non-manager gets 404; D13 — an activity PUT on the group's version succeeds and on a sent
  one returns 409 `LOCKED`, a PUT on a published program version still returns 409 `NOT_DRAFT`; D14 — a group
  leader without program access reads the schedule's program version; SC1 fields present.
- **iphone:** mapper test for the two new fields; a container test that a lesson event id resolves to the menu
  and a non-lesson id does nothing.
- **Cross-app walk (the human-verification script):**
  1. Sign in as Fixtures, Calendar tab, open the day with lessons, tap the 8 AM lesson card → the menu shows
     Preview lesson, Edit lesson, Reschedule lesson, Cancel lesson.
  2. Preview lesson → the viewer opens on the lesson's first activity; close returns to the calendar.
  3. Edit lesson → the editor opens on the first activity; change its text, Done.
  4. Preview again → the change shows. Open the same lesson from the program (Programs tab) → unchanged.
  5. Reschedule lesson and Cancel lesson → the menu closes, nothing changes.

## Out of scope

- Reschedule and Cancel behaviour, pickers, confirmations and endpoints (D5; rulings D8, D9 kept for later).
- An editor read-only state and a "sent" note (D5, D6).
- The web calendar (client ⬜).
- Editing a lesson's title or adding activities to an empty lesson from the calendar (D15).
