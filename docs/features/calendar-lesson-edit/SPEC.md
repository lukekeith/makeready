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
fields and never calls the new endpoint; its draft writes only ever target program drafts, which keep today's rules. Widening draft writes and version reads only admits callers that were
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
| D12 | The copy's status | The copy is created `status: PUBLISHED`, `publishedAt: now`, `number` = the lesson's max version number + 1 — the shape `setScheduledLessonTitle` already writes. When the schedule's **current** version is already owned by its enrollment it is returned as is, never copied again. Rejected: a DRAFT copy — members would read a draft and program code that filters `enrollmentId: null, status: DRAFT` would need to learn a second kind | (assumed at spec) 2026-12-09 |
| D13 | Writes to the group's version | `withDraftLock` admits a version when `status == DRAFT` and the caller can manage the lesson's program (unchanged) **or** `enrollmentId` is set and the caller passes D10 for that enrollment; a caller who can read an enrollment-owned version but fails D10 keeps today's 409 `NOT_DRAFT`; for the latter it throws 409 `LOCKED` when any schedule whose `currentVersionId` is this version has `smsSentAt` set. This covers every existing draft write: POST /api/lesson-versions/:id/activities, PATCH /api/lesson-versions/:id/activities/order, PUT and DELETE /api/content-activities/:id. D14's wider read never widens a write: a leader admitted only by D14 gets 404 `NOT_FOUND` from every draft write, as today. Rejected: new parallel write endpoints — duplicates the editor's whole save path | (assumed at spec) 2026-12-09 |
| D14 | Preview read access | `resolveVersionAccess` also admits a version that is the `currentVersionId` of a schedule whose enrollment the caller can manage (read only; D13 governs writes). Rejected: copying on Preview — a preview must not change data | (assumed at spec) 2026-12-09 |
| D15 | Edit on an empty lesson | A version with no activities: Edit does nothing (no designed empty state). Rejected: opening the type picker — it is program-scoped today | (assumed at spec) 2026-12-09 |
| D16 | Editor scope | The calendar opens the editor **pinned to one version id** — the one the new endpoint returned. While pinned, every load, reload, remap, create, reorder and delete the editor makes targets that version (`GET /api/lesson-versions/:id`) and it never calls `GET /api/lessons/:id/draft` nor reads `AppState.draftVersionId(forLesson:)`. The pin is carried by the destination, never inferred from `enrollmentId`: a sent lesson that was never edited returns the program's published version (D6), and an inferred scope would send that edit to the program's draft. Without a pin (every program entry) behaviour is unchanged. Done and Back return to the calendar day page. Rejected: inferring the scope from the version's owner — it would write a sent lesson's edit into the program's draft | (assumed at spec) 2026-12-09 |
| D17 | Answers when a group's lesson is edited | On an enrollment-owned version, the poll and write locks, the `responseCount` in its payload, and the responses a deleted activity removes all count **only** the responses on scheduled lessons whose `currentVersionId` is that version. Program versions keep today's every-group count. Rejected: today's count by `activityKey` alone — the copy keeps its keys, so deleting a poll for one group would delete every other group's answers, and another group's answers would lock this group's poll | auto (recommended) 2026-12-09 |
| D18 | What a live edit keeps current | Each write to an enrollment-owned version also sets that version's `estimatedSeconds` (the sum of its activities' seconds, as publish does) and `contentHash`, in the same transaction, so the minutes members and the enrollment page show match what was saved. Rejected: leaving them at the copy's values — nothing publishes this version later to refresh them | auto (recommended) 2026-12-09 |
| D19 | Two leaders open Edit at once | The copy runs in one transaction holding `FOR UPDATE` on the `scheduled_lessons` row, and the schedule is read again under that lock, so the second caller gets the first one's copy. `setScheduledLessonTitle` takes the same lock. Rejected: catching P2002 — its unique key includes `number`, so a second copy made just after the first succeeds and would replace the first one's edits | auto (recommended) 2026-12-09 |
| D20 | Program screens after a group edit | `AppState.refreshLessonSummary` ignores a version that is enrollment-owned, and a published version when the lesson has a draft or names another published version, so neither Preview nor Edit from the calendar changes what the Programs tab shows for that lesson. Rejected: refreshing on any loaded version (today) — it would put the group's activities on the program's lesson row | auto (recommended) 2026-12-09 |
| D21 | The calendar after the first Edit | `openScheduledLessonVersion` writes the returned version id onto the matching event in `AppState.calendarWindow` in the same call and drops that enrollment's cached enrollment pages, so Preview straight after Edit shows the group's version. Rejected: waiting for the next calendar load — Preview would show the program's version until it lands | auto (recommended) 2026-12-09 |
| D22 | Menu glyphs | Preview lesson `eye` · Edit lesson `pencil` · Reschedule lesson `calendar-days` (superseded 2026-12-09 at plan: `calendar` is not in the glyph library and would draw C-067's stub) · Cancel lesson `x-circle`, all four `.standard` tone, C-066's own Done button kept, no title. The chosen row runs once the menu has slid away (`onHidden`), as the program page's lesson menu does. Rejected: a destructive tone on Cancel — it does nothing yet | auto (recommended) 2026-12-09 |
| D23 | Which event was tapped | `CalendarHomeScreen` reports positional ids: `event-N` is the Nth event (from 1) of the arrays `CalendarHomeMapper` passed, which are `calendarWindow.events` in order. `CalendarHomeMapper.event(forScreenId:in:)` is the one place that turns it back into a `CalendarEvent`, nil for anything else; the container reads it at the tap and keeps the event itself, so a calendar refresh under an open menu can't switch lessons. Rejected: a d2m change to pass real ids — a round trip for no visible difference | auto (recommended) 2026-12-09 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/calendar/events` (EDIT, additive) | server | iphone | session; events only in groups the caller manages (unchanged) | unchanged | each event adds `scheduledLessonId: string \| null` (Event.scheduledLessonId) and `lessonVersionId: string \| null` (that schedule's `currentVersionId`; null without a schedule) | unchanged |
| `GET /api/scheduled-lessons/:id/version` (ADD) | server | iphone | session; D10 | `:id` = ScheduledLesson id | `{ version, activities, media, locked }` (no `success` key, as `GET /api/lesson-versions/:id`) — the LessonVersionPayload of the schedule's version after D1 (copied on first call unless `locked`); `locked: boolean` = `smsSentAt != null` | 404 `NOT_FOUND` (no schedule, removed schedule, or no access); error body `{ success: false, error, code }` |
| Draft writes (EDIT) — `POST /api/lesson-versions/:id/activities`, `PATCH /api/lesson-versions/:id/activities/order`, `PUT /api/content-activities/:id`, `DELETE /api/content-activities/:id` | server | iphone | session; D13 | unchanged | unchanged | adds 409 `LOCKED` (sent lesson, D6); 409 `NOT_DRAFT` still for a published program version |
| `GET /api/lesson-versions/:id` (EDIT) | server | iphone | session; D14 widens read access | unchanged | same shape; on an enrollment-owned version `responseCount` is that group's count (D17) | unchanged |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | — | `GET /api/calendar/events` + `scheduledLessonId`, `lessonVersionId` | the menu needs the schedule and its version | landed 2026-12-09 (no migration) |
| SC2 | ADD | — | `GET /api/scheduled-lessons/:id/version` | Edit opens the group's own version (D1, D6) | landed 2026-12-09 (no migration) |
| SC3 | EDIT | — | draft writes admit enrollment-owned versions, 409 `LOCKED` | live group edits (D4, D13) | landed 2026-12-09 (no migration) |
| SC4 | EDIT | — | `GET /api/lesson-versions/:id` read access | Preview for leaders who don't manage the program (D14) | landed 2026-12-09 (no migration) |

No schema change (established 2026-12-09): `LessonVersion.enrollmentId`, `basedOnVersionId`,
`ScheduledLesson.currentVersionId`, `smsSentAt` and `Event.scheduledLessonId` all exist.

**Data plan:** no existing rows change. The copy is made on first Edit, per schedule; nothing is backfilled.

## server

- `calendarService.ts`: select `scheduledLessonId` and `scheduledLesson.currentVersionId`; serialize as SC1.
- New route file `scheduled-lessons.ts` mounted at `/api/scheduled-lessons`, with an OpenAPI block: SC2. Its
  service function lives beside `setScheduledLessonTitle` in `enrollment-lessons.ts` and shares the copy code
  with it (extract one `copyToEnrollmentVersion(tx, schedule)` used by both); runs in one transaction under D19's row lock.
- `lesson-version.service.ts`: D13 in `withDraftLock`, D14 in `resolveVersionAccess`; `LOCKED` added to the
  content error codes. D17 in `replaceActivity`, `deleteActivity` and `payloadFor`/`activityResult`'s counts
  (`poll-responses.ts`, `write-responses.ts` take an optional schedule scope); D18 after each write.
- **Fixtures** (`server/fixtures/screens/calendar-home.ts`): today's lesson events carry no schedule today, so no
  card would open a menu. Event 8025 ("Day 14: Foundations of Faith") links enrollment 4's day-14 schedule and
  event 8024 ("Day 30: Walking Through John") links enrollment 2's day-30 schedule, whose `smsSentAt` is set — the
  sent lesson. Both fall today in the base plan. Enrollment 4's day 14 already has its own version (`groups-detail`
  customizes it), so one more event, 8028 ("Day 16: Foundations of Faith", two days from today, 8 AM), links enrollment
  4's day-16 schedule, which is still on the program's version — the first-edit lesson. The fixture DB test asserts all
  three links.

## iphone

- **d2m** (`check_project_change` on C-120 first; its lane decides — `fast`: make the edit and
  `report_project_change`; `handover`: `request_project_change`): C-120 DayTimeline lesson blocks call
  `onOpenEvent(event.id)` on tap, with a button trait and its label, superseding calendar-lessons D7; no visual
  change. CalendarHomeScreen already forwards `onOpenEvent`.
- **Models + mapper** (`CalendarHomeModels.swift`, `CalendarHomeMapper.swift`): decode `scheduledLessonId`,
  `lessonVersionId` (optional).
- **Container** (`CalendarHomeContainer.swift`): `onOpenEvent(id)` finds the event (D23) and holds it
  until the menu closes; a lesson event with a
  `scheduledLessonId` presents the ActionMenuOverlay through the shell's existing action-menu presentation (the
  pattern `EnrollDiscard` / `BiblePassageMenu` use), rows per D2; others stay no-ops.
- **Actions** (`EnrollmentActions`): `openScheduledLessonVersion(scheduleId:)` calls SC2 and upserts the
  version and its activities into `AppState` (the stores the editor already reads); failures route through
  `recordError(surface: true, friendlyMessage: "Couldn't open the lesson")`.
- **Preview** loads the version by id (`ActivityActions.loadVersion`, every time: another leader may have edited it),
  then pushes `.activityViewer` per D3; a failed load shows the banner "Couldn't open the lesson".
- **Edit** calls the action, then pushes the editor on the first activity by position, pinned to the returned
  version id (D16, D15 when none). A second tap while the call is in flight does nothing.
- **Destination** (`UI2ShellModel`): `.activitiesEditor(activityId:, pinnedVersionId: String? = nil)`; full-screen as
  today. Reached only by pushing — no deep link or notification target.
- **Editor** (`ActivitiesEditorContainer`), when pinned (D16):
  - `resolving` opens from the store whatever the version's status; `load`, `remapToTheNewDraft`,
    `followMissingStill` and `deleteActivity`'s retry reload the pinned version instead of the draft.
  - The in-place type grid (＋) and its Bible save get `ActivityNewContainer.Actions` whose draft id is the pinned
    version; `selectBible`'s used-passages read does too. Left alone they POST to the program's draft.
  - "Delete video everywhere" stays unavailable, as for any published version.
- **Poll and write editors**: `showLocked` reloads by version id when the activity's stored version is not a draft.
- **Errors**: `ActivityActionsError.locked` for 409 `LOCKED`; the editor shows its existing save alert, the sub-editors
  their existing banners, and the video upload queue treats it as a refusal no retry can make
  (`VideoUploadController.isRefusal`).
- **AppState**: D20 in `refreshLessonSummary`; D21 in the action.

## Testing

- **server:** route tests for SC2 — first call copies (new version owned by the enrollment, keys and documents
  equal, schedule repointed, program version untouched), second call reuses, sent schedule returns `locked`
  without copying, a non-manager gets 404; D13 — an activity PUT on the group's version succeeds and on a sent
  one returns 409 `LOCKED`, a PUT on a published program version still returns 409 `NOT_DRAFT`; D14 — a group
  leader without program access reads the schedule's program version; SC1 fields present.
  Also: two parallel first calls leave one owned version (D19); with another group's answers on the same poll, this
  group can edit and delete it and the other group's answers survive (D17); a write updates `estimatedSeconds` (D18);
  a D14-only reader gets 404 from every write; the released shape of a program draft write is unchanged.
- **iphone:** mapper test for the two new fields and a payload without them; a container test that a lesson event id
  resolves to the menu and a non-lesson id, or a lesson without a schedule, does nothing; pinned-editor tests that
  load, save-retry, ＋ create and delete-retry never call `reloadDraft` or the draft id (D16), including a pinned
  published version the enrollment doesn't own; `refreshLessonSummary` leaves the lesson row alone (D20); Preview
  after Edit uses the new version id (D21).
- **Cross-app walk (the human-verification script):**
  1. Sign in as Fixtures, Calendar tab, open the day with lessons, tap the "Foundations of Faith" 8 AM card → the menu shows
     Preview lesson, Edit lesson, Reschedule lesson, Cancel lesson.
  2. Preview lesson → the viewer opens on the lesson's first activity; close returns to the calendar.
  3. On the day two days from today, tap the "Foundations of Faith" card (Day 16, not yet edited for this group), Edit
     lesson → the editor opens on the first activity ("Read"); change its text, Done.
  4. Preview the same card again → the change shows. Open Day 16 of the program (Programs tab, Foundations of Faith) →
     unchanged.
  5. Reschedule lesson and Cancel lesson → the menu closes, nothing changes.
  6. Edit lesson on the Day 16 card, ＋, add a Text activity, Done → it is in Preview, and the program's lesson still
     lacks it.
  7. Tap today's "Walking Through John" card (already sent), Edit, change the text, Done → the "Couldn't save
     activity" alert; Discard changes, Back. The program's lesson is unchanged.

## Out of scope

- Reschedule and Cancel behaviour, pickers, confirmations and endpoints (D5; rulings D8, D9 kept for later).
- An editor read-only state and a "sent" note (D5, D6).
- The web calendar (client ⬜).
- Editing a lesson's title or adding activities to an empty lesson from the calendar (D15).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | contract: deleting an activity removes every group's answers by `activityKey` (`lesson-version.service.ts:293-294`), and the poll and write locks count every group's (`:273-278`). The group's copy keeps its keys, so opening these writes to it would lose other groups' answers | settled — D17 |
| F2 | The editor's ＋ posts to the lesson's program draft (`ActivityNewContainer.swift:171,293`), so adding an activity to a group's lesson would have added it to the program | settled — D16, §iphone Editor |
| F3 | A sent, never-edited lesson returns the program's published version (D6); the editor would have reloaded and written the program's draft for it (`ActivitiesEditorContainer.swift:528,578,890`) | settled — D16's explicit pin; walk item 7 |
| F4 | Loading any version rewrites the program lesson's row in the app (`AppState.swift:749`) | settled — D20 |
| F5 | After the first Edit the loaded calendar still named the old version, so Preview would show the unedited lesson | settled — D21 |
| F6 | Concurrent first Edits could each make a copy, the second replacing the first's edits; the planned P2002 handling never fires for that | settled — D19 |
| F7 | `estimatedSeconds` is only computed at publish, which the group's version never goes through | settled — D18 |
| F8 | No fixture lesson dated today has a schedule (`fixtures/screens/calendar-home.ts:73-110`; enrollment 1 ended 19 days ago), so the walk had nothing to tap | settled — §server Fixtures |
| F9 | Nothing in the server sets `ScheduledLesson.smsSentAt` today; only tests do. D6's lock is correct but won't trigger until lesson texts record it | accepted — existing behaviour, out of this feature; told to the owner in the hand-off |
| F10 | build-time risk: whether d2m takes the C-120 tap as a fast edit or makes it itself is known only when `check_project_change` answers | settled at plan 2026-12-09: `check_project_change` answered `fast` (change `cmxgd8ean0001v0g99xwutsta`), only `iphone/MakeReadyUI/DayTimeline.swift` |
| F11 | Client ⬜ checked: no file under `client/` reads `/api/calendar/events` or the draft endpoints; members read the same `currentVersionId` through existing routes | confirmed |
| F12 | Breaking for the released iPhone app: none — two added event fields, one added endpoint, one new 409 code only on writes that were refused before | confirmed |
| F13 | Replaced surfaces: none; the lesson tap was a no-op | confirmed |
| F14 | The screen never had real event ids (calendar-home D14), so a lookup by `CalendarEvent.id` would have matched nothing and every tap would do nothing | settled — D23 |
| F15 | D22's `calendar` glyph is not in the library (`Glyph.swift:48-51` has only `calendar-carbon`, `-check`, `-days`, `-range`) | settled at plan — `calendar-days`, the glyph search already uses for events |
| F16 | Today's "Day 14" fixture lesson already has an enrollment-owned version and opens on a YouTube activity (`fixtures/screens/groups-detail.ts:149-180`), so the walk would never have exercised the first-edit copy | settled at plan — event 8028 (§server Fixtures), walk items 3-6 |
| F17 | Adding a Poll, Write or YouTube activity to a group's lesson saves it empty at once (D4 has no publish step to refuse it), and the editor can delete only videos. Member screens list it by title; no endpoint serves members its document today | accepted for now (auto 2026-12-09) — the member rebuild must leave unfinished activities out of a group-owned version, or the editor must remove one left empty |

## Plan

The plan, task by task: `docs/features/calendar-lesson-edit/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · calendar events carry scheduledLessonId and lessonVersionId, and the fixture links them
- Phase 1 · Task 2 · GET /api/scheduled-lessons/:id/version copies the group's own version on first open
- Phase 1 · Task 3 · draft writes accept the group's version, and its leaders can read what it is scheduled on
- Phase 1 · Task 4 · a group's edit counts only its own answers and keeps its minutes current; freeze the contract
- Phase 2 · Task 5 · lesson blocks on the day page are tappable
- Phase 2 · Task 6 · the app state behind a group's lesson
- Phase 2 · Task 7 · the editor can be pinned to one version
- Phase 2 · Task 8 · the calendar's lesson menu, with Preview and Edit
