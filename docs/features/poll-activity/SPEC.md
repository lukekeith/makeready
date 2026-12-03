# poll-activity — spec
> md · ticket none

## Idea

**Why.** Group leaders want to ask their members a question inside a lesson — "Which passage spoke to
you most this week?" — and see how the group answered. The lesson editor already offers a Poll tile,
but it is switched off, and nothing stores a poll's settings or its answers.

**What success looks like.** A leader on iPhone taps New activity → Poll, sees the poll's zero state
in the lesson, taps it, writes a question, an optional description and 2–6 answers on one screen
(tap a row to edit it, drag to reorder, swipe to delete), chooses one or several answers, sets
Response required and Show results, and saves. The lesson shows the poll exactly as members will see
it. Publishing is refused while a poll is unfinished. Once any member has answered, the poll opens
read-only everywhere with "N members have answered". The server stores who picked what, ready for
the member answering feature and the results views that follow.

**In your words.** "no editing after members answer" → D1 · "leaders can see everything, including
who picked what answer" → D4 · "I don't really want a multiscreen wizard for adding a poll" → D7 ·
"inputs should be drag to sort … use swipe to delete in the normal display view of the answer" → D7 ·
"which can also be used as the poll's thumbnail if the user exits before adding anything" → D8 ·
"Results will be shown on the lesson or engagement home, not the activity itself" → D5

**The concept.** A poll is a `ContentActivity` of kind `poll` whose document carries the question,
description, answers and three settings. Members' picks live in a new `PollResponse` table keyed by
the poll's stable `activityKey`. The server refuses edits to a poll that has responses, reports
`responseCount` on every poll it serializes, and refuses to publish an unfinished poll. The iPhone app
hosts the d2m-built `poll-activity` page inside the lesson editor and pushes `poll-editor` from it.

```mermaid
flowchart LR
  Tile[New activity → Poll] -->|POST /lesson-versions/:id/activities kind=poll| Draft[(ContentActivity poll)]
  Draft --> Page[poll-activity page in the lesson editor]
  Page -->|tap| Editor[poll-editor]
  Editor -->|PUT /content-activities/:id| Draft
  Member[member answering — later feature] -->|PUT /polls/:activityKey/response| Resp[(PollResponse)]
  Resp -->|responseCount > 0| Lock[poll locked everywhere]
```

**How it fits today.** `poll` is already an allowed kind with a minimal document schema¹; leader
edits go through the content-activity routes the Text activity uses²; the lesson editor hosts
non-canvas kinds (video) on a read-only page³; the picker disables Poll by name⁴. No route writes
member activity state today⁵, and the web member player does not render content activities⁶.

**Approaches considered.** Chosen: a dedicated `PollResponse` table — counts, who-picked-what and the
lock check are plain indexed queries. Rejected: storing picks in `ActivityProgress.state` JSON —
every count and the lock check would scan JSON. Rejected: building member answering now — no member
surface renders content activities, so it is its own feature.

¹ server/src/services/activity-document.ts:12,197 · ² server/src/routes/content-activities.ts:12, lesson-versions.ts:25,
server/src/services/lesson-version.service.ts:251 · ³ iphone/MakeReady/UI2/Containers/Programs/ActivityEntry.swift:6 ·
⁴ ActivityNewContainer.swift:27 · ⁵ schema.prisma ActivityProgress (read only by analytics) ·
⁶ client/resources/js/components/domain/lesson-island/steps/

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | poll document fields; `PollResponse` table; lock on edit; publish check; response submit + summary endpoints; `responseCount` on polls | §server |
| client | ⬜ | No client code changes. The web member player renders only the old step model, not content activities, and member answering is a later feature (D2). One behaviour change reaches the web: the leader-app publish toggle gets the server's new 422 `POLL_INCOMPLETE` (D6). `setPublished` already reverts the optimistic flip and throws the server's `error` text (leader-program.store.ts:858-870) | — |
| iphone | ✅ | Poll tile on; create poll; host `poll-activity` and `poll-editor`; save/load; locked state; delete confirm | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone builds
against the frozen contract → the cross-app walk.

**Backward compatibility:** every change is additive. A released iPhone build that meets a `poll`
activity renders the existing fallback page "A new activity · Update the app to see this"
(ActivityDocument.swift:355-356,458-463; the document's own `fallback.title`/`body` wins when set) and treats
the slide as not editable (ActivityEntry.swift:18). The
new `responseCount` field on serialized activities and summaries is ignored by older builds
(synthesized Codable; ContentActivityModels.swift:12-21). Older builds cannot
create polls (their Poll tile stays disabled).

**Blast radius:** `ContentActivity.document` for `poll` is read by `documentText` (search/indexing,
activity-document.ts:310), program export counts (program-export.ts:172) and the activities player.
`PollResponse` is new; nothing reads it yet besides this feature.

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
| D1 | Lock | A poll whose `activityKey` has ≥1 `PollResponse` row is read-only in every lesson version (program drafts and enrollment copies): `PUT /content-activities/:id` on it returns 409 `POLL_LOCKED`; iPhone opens `poll-editor` in its `locked` state. Not "lock only answered versions" — answers must always match the question members saw. Enforced by a server request test. **Publish too (audit 2026-12-02, A2):** `publishProgram` refuses with 409 `POLL_LOCKED` when a draft `poll` whose `activityKey` has ≥1 response has a `document.content` that differs from that key's activity in the lesson's latest published version (covers a draft edited before the first answer arrived); nothing is published. | owner 2026-12-03 · publish clause auto (recommended) 2026-12-02 |
| D2 | Member answering | Out of this feature. The server ships `PUT /api/polls/:activityKey/response` and its tests so the member feature only builds UI; no member screen in client or iphone here. Not "web player now" — that player renders no content activities yet. | owner 2026-12-03 |
| D3 | Response storage | New table `poll_responses`: one row per (memberId, scheduledLessonId, activityKey, optionId). Not `ActivityProgress.state` JSON — counts and the lock check would scan JSON. | owner 2026-12-03 |
| D4 | Who sees answers | Org leaders who pass `canManageOrgContent` for the poll's program read the full summary (counts and member names per option); a member reads only counts, and only when the poll's `showResults` is true. Not "everyone sees names" — members see totals only. | owner 2026-12-02 |
| D5 | Results placement | No results inside the poll activity. Results views on the lesson / enrollment home are a later, separately designed feature; this one only serves the summary endpoint. | owner 2026-12-02 |
| D6 | Publish check | `POST /programs/:id/publish` returns 422 `POLL_INCOMPLETE` naming each lesson whose draft holds a poll with an empty question or fewer than 2 non-empty answers; nothing is published. Drafts may hold an empty poll. Not "skip it for members" — a silently hidden activity confuses leaders. **Where it runs (audit 2026-12-02, A3):** the check lives in `publishProgram`, so `POST /programs/:id/publish` returns it; `PATCH /programs/:id` with `isPublished` false→true runs the same check **before** writing `isPublished` and returns the 422 without flipping (today that route swallows `publishProgram` errors, programs.ts:789-795); `POST /programs` created published is unaffected (a new program has no lessons). The 422 body is `{success:false, error:"Finish the poll in <title>[, <title>…]: add a question and at least 2 answers.", code:"POLL_INCOMPLETE", lessons:[{lessonId,title}]}`. The iPhone has no compiled publish surface today (ProgramHomePage.swift is not in the build phase; `ProgramActions.publish` has no caller), so no iPhone publish UI is built here; web shows `error` via its existing toggle error path. | owner 2026-12-03 · placement auto (recommended) 2026-12-02 |
| D7 | Editor shape | One screen (`poll-editor`), no wizard. Answers 2–6, each a C-161 AnswerRow: tap → that row edits; drag the handle to reorder; swipe left → C-142 Delete (no confirm, full swipe allowed); swipe off at 2 answers; `+` on the Answers label adds a row, hidden at 6. Fields in order: Response required, Question, Description (optional), Answers, Members can choose (One answer / Several answers), Show results, Save. Header "Edit poll" in every state. | owner 2026-12-02 |
| D8 | New poll | The Poll tile creates a `poll` activity with an empty document on the lesson's draft and opens it in the lesson editor showing the C-162 zero state; leaving creates nothing more — the empty poll stays and its rail chip shows the zero state. Not "create only on Save" — matches the Text tile and the designed zero state. | owner 2026-12-02 |
| D9 | Defaults | A new poll's `responseRequired` and `showResults` are both true; `multiple` false. Not "both off" — every designed frame shows them on. | owner 2026-12-02 |
| D10 | Delete answered poll | Deleting a poll stays available; when `responseCount > 0` (read from the program read's activity summary, D14) iPhone's slide menu replaces its existing "Delete activity?" confirm (ActivitySlideMenu.swift:74-79) and asks "N members answered this poll. Deleting it removes their answers." with a destructive Delete. The server deletes the poll's `PollResponse` rows in the same transaction as the activity. Not "block delete" — the leader keeps control of the lesson. | owner 2026-12-03 |
| D11 | Re-answer | `PUT /polls/:activityKey/response` replaces the member's previous picks for that scheduled lesson atomically; latest answer counts. Not "first answer final" — mis-taps must be fixable. | owner 2026-12-03 |
| D12 | Older iPhone builds | Rely on the existing fallback page; no server-side hiding of polls from old builds. | assumed at brainstorm 2026-12-03 |
| D13 | Document fields | The poll document is the standard envelope (`schemaVersion:1, kind:'poll', background:{color}, chrome:{topAction:'none'}, fallback:{title:'Poll', body:<question or "">}`) whose `content` = `{type:'poll', prompt:{text}, description:{text}?, options:[{id,label}], multiple:boolean, responseRequired:boolean, showResults:boolean}`. The server's poll `prompt` schema changes from the canvas `textObject` to `{text: string ≤300}` passthrough (audit 2026-12-02, A1: the canvas shape requires font/size/transform a poll has no use for, and no build ever wrote a poll). An **empty poll** is that envelope with `prompt:{text:''}, options:[], multiple:false, responseRequired:true, showResults:true`. Option ids are client-generated UUID strings: on Save the iPhone container keeps the id of an option whose label is unchanged and mints a new UUID for any other (PollEditorScreen returns labels only; ids only matter once responses exist, and then edits are refused). Labels trimmed, 0–120 chars in a draft; description 0–1000 chars; at most 6 options. Not "keep textObject" — it would force the iPhone to invent canvas styling for a non-canvas prompt. | (assumed at spec) 2026-12-03 · corrected auto (recommended) 2026-12-02 |
| D14 | Lock signal | Every serialized `poll` activity carries `responseCount: number` (distinct members who answered, not option picks) — `GET /api/lessons/:id/draft` (how the iPhone loads, ActivityActions.swift:49), `GET /api/lesson-versions/:id`, create, replace and the reorder PATCH — computed in `payloadFor` with one grouped count per payload; create/replace still answer `{activity, media}`. The program read's activity summaries (`serializeActivitySummary`) carry it too, for D10's slide-menu confirm. Other kinds omit it. Not "per-row count" — N queries per lesson. | (assumed at spec) 2026-12-03 · paths corrected auto (recommended) 2026-12-02 |
| D15 | Submit validation | The submit body's `optionIds` must be 1+ ids from the poll's current options, exactly 1 when `multiple` is false; the member must be enrolled in the scheduled lesson's enrollment; the scheduled lesson's version must contain the poll. Errors 400 `VALIDATION`, 404 `NOT_FOUND`. "The poll's current options" means the options in the poll document of the scheduled lesson's own `currentVersion` (MANUAL enrollments may sit on an older version, enrollment-sync.ts:52-125). Replacing picks takes `pg_advisory_xact_lock(hashtext(memberId‖scheduledLessonId‖activityKey))` inside the transaction so two concurrent submits cannot leave two picks on a single-choice poll. | (assumed at spec) 2026-12-03 · version + race auto (recommended) 2026-12-02 |
| D16 | Fixtures | Add `server/fixtures/screens/poll-editor.ts` and `poll-activity.ts`; `full` makes a lesson with one filled poll, one empty poll, and one poll with 14 responses (locked). | (assumed at spec) 2026-12-03 |
| D17 | Summary tenancy | `GET /api/polls/:activityKey/summary` requires `enrollmentId`. Leader: the enrollment must pass `enrollmentManageFilter` for the user (a group leader sees only their own groups' enrollments, not every org enrollment `canManageOrgContent` admits), and some scheduled lesson of that enrollment must have a `currentVersion` holding the key; else 404. Member: must be a member of the enrollment's group, and `showResults` true, else 403. Option labels come from the scheduled lesson's version. Not "`canManageOrgContent` alone" — it would show member names across groups. | auto (recommended) 2026-12-02 |
| D18 | Hosting the poll page in the lesson editor | `ActivitiesEditorScreen` (d2m-built) has no slot for a poll page (its read-only page draws title + poster only, ActivitiesEditorScreen.swift:943-975). The iphone phase's first task asks d2m, via `request_project_change` (handover), for a `canvasContent:"poll"` page slot on the editor, modelled on the `videoRecorder` slot (:566-645), that hosts `PollActivityScreen` and forwards its `onEdit`. The containers never edit `MakeReadyUI/` in place. Not "a container overlay on top of the editor" — two owners for one page. | auto (recommended) 2026-12-02 |
| D19 | Small rulings the spec stated without a row | (a) D9 defaults are applied by the iPhone decoder when a field is absent; the server stores the document as sent. (b) `documentText` for a poll returns the question, the description and every option label. (c) A 409 `POLL_LOCKED` on Save makes the container reload the draft and show the locked state with no error banner. (d) Locked editor: `+` dimmed, controls dimmed, no Save (d2m OQ-poll-editor-005, owner-ruled). (e) The activity viewer / leader preview renders a `poll` with C-163 (`PollActivityScreen`, read-only, no `onEdit`). (f) Both type pickers enable Poll: `ActivityNewContainer` and the editor's in-place grid (ActivitiesEditorContainer.swift:309,1497-1512), each with a `poll` `pendingType`, and `selectPoll` honours `onCreated` like `selectText`. (g) Rail chip: an empty poll's chip renders C-162 through a new `ActivityThumbnail` path; a filled poll keeps the existing `poll` slide glyph. | auto (recommended) 2026-12-02 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/lesson-versions/:id/activities` (kind `poll`) | server | iphone | leader session, `canManageOrgContent` | `{kind:'poll', title:'Poll', document}` — document per D13, may be empty | 201 `{activity:{…, responseCount:0}, media}` | 400 VALIDATION · 409 NOT_DRAFT · 404 |
| `PUT /api/content-activities/:id` (poll) | server | iphone | leader session | `{title?, document}` per D13 | 200 `{activity:{…, responseCount}, media}` | 400 VALIDATION · 409 POLL_LOCKED (D1) · 409 NOT_DRAFT · 404 |
| `DELETE /api/content-activities/:id` (poll) | server | iphone | leader session | — | `{success:true}`; deletes the key's PollResponse rows (D10) | 404 · 409 NOT_DRAFT |
| `GET /api/lesson-versions/:id` · `GET /api/lessons/:id/draft` · `PATCH` reorder | server | iphone | leader session | — | activities[]; each `poll` carries `responseCount` (D14) | 404 |
| program read (`GET /api/programs/:id`, lessons[].activities[] summaries) | server | iphone (slide-menu delete confirm, D10) | leader session | unchanged | each `poll` summary adds `responseCount` (D14) | unchanged |
| `POST /api/programs/:id/publish` · `PATCH /api/programs/:id` (`isPublished` false→true) | server | client leader-app publish toggle (existing error path, no code change), iphone (no live caller today, D6), server tests | leader session | unchanged | unchanged | + 422 `POLL_INCOMPLETE` `{error, code, lessons:[{lessonId,title}]}` (D6) · + 409 `POLL_LOCKED` (D1 publish clause) |
| `PUT /api/polls/:activityKey/response` | server | member answering feature (later), server tests | member session (`requireMemberAuth`) | `{scheduledLessonId, optionIds: string[]}` | 200 `{optionIds}` | 400 VALIDATION · 404 NOT_FOUND (D15) |
| `GET /api/polls/:activityKey/summary?enrollmentId=` | server | results feature (later), server tests | leader session (full, D4, D17) · member session (counts only if showResults, D17) | `enrollmentId` required | `{count, options:[{id,label,count,members?:[{id,name}]}], notAnswered?:[{id,name}]}` | 403 · 404 |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | PollResponse (id uuid, memberId → Member Cascade, scheduledLessonId → ScheduledLesson Cascade, activityKey string, optionId string, createdAt) unique (memberId, scheduledLessonId, activityKey, optionId), index (activityKey, scheduledLessonId) — serves the summary and the lock count | `poll_responses` | D3 | landed — migration 20261202225500_poll_responses (0e5bede0) |
| SC2 | EDIT | ContentActivity.document (`poll` content schema) — adds `description`, `responseRequired`, `showResults`; option/length limits | document JSON | D13 | landed 400e9209 |
| SC3 | ADD | serialized ContentActivity `responseCount` (poll only) | lesson-version / activity responses | D14 | landed 76fbfece |
| SC4 | ADD | `PUT /api/polls/:activityKey/response`, `GET /api/polls/:activityKey/summary` | new route module `polls.ts` | D2, D4, D11 | landed 1476a8b2 |
| SC5 | EDIT | publish validation `POLL_INCOMPLETE` + publish lock `POLL_LOCKED` (publishProgram and the PATCH toggle); replace guard `POLL_LOCKED`; delete cascades responses | existing routes | D1, D6, D10 | landed 76fbfece + 5727018d |
| SC6 | EDIT | `ContentErrorCode` adds `POLL_LOCKED`, `POLL_INCOMPLETE`, `FORBIDDEN`; `ContentError` gains optional `details` spread into the error body (for `lessons`) | content-errors.ts:8-40 | D6, D17 | landed 400e9209 |
| SC7 | ADD | program-read activity summary `responseCount` (poll only) | `serializeActivitySummary` | D10, D14 | landed 76fbfece |

**Data plan:** additive only — one new empty table, no backfill. Existing `poll` documents (none
expected; the tile was disabled) stay valid because the new fields are optional with D9 defaults
applied on read. Migration generated by `npm run schema:diff` (package.json:34: schema:generate, then
`atlas migrate diff`) from `server/schema/schema.yaml` into `server/atlas/migrations`; checked by
`npm run schema:validate`; undone by dropping the table. Independent of every other row.

## server

- `schema.yaml`: `PollResponse` per SC1; relations on Member and ScheduledLesson.
- `activity-document.ts`: replace the `poll` content schema per D13 (prompt `{text}`, passthrough kept);
  `documentText` per D19(b).
- `content-errors.ts`: SC6.
- `lesson-version.service.ts`: `payloadFor` adds `responseCount` for `poll` (one grouped count query per
  payload, not per row; reorder and draft GET included, D14); `replaceActivity` checks responses for the key before
  writing → `ContentError(409,'POLL_LOCKED')`; `deleteActivity` deletes `PollResponse` rows for the
  key inside the same transaction.
- `program-publish.service.ts`: before publishing, scan draft activities of kind `poll`; any with an
  empty trimmed prompt or < 2 non-empty labels → `ContentError(422,'POLL_INCOMPLETE')` listing lessons, and the D1 publish lock; `routes/programs.ts` PATCH toggle runs the check before
  flipping `isPublished` (D6). `program-lessons.service.ts`: summaries carry `responseCount` (SC7).
- New `services/poll.service.ts` (logic) + thin `routes/polls.ts` mounted at `/api/polls`: submit
  (D11, D15, `requireMemberAuth`, middleware/auth.ts:58) and summary (D4, D17).
- Fixtures per D16.

## iphone

- d2m first (D18): request the editor's poll page slot; the iphone build depends on it landing.
- `ActivityNewContainer` and the editor's in-place grid (D19f): remove `poll` from `unavailableTypes`; `.poll` → `model.selectPoll()` creating
  kind `poll`, title "Poll", empty document (D8, D9), retrying once on `notDraft` like `selectText`,
  then `replace(with: .activitiesEditor(activityId:))`.
- `ActivityEntry`: `poll` is openable; the lesson editor renders a `poll` page with `PollActivityScreen`
  (C-162 zero state when the question is empty and there are no options, C-163 otherwise) in the D18
  slot; tapping it pushes a new `UI2Destination.pollEditor(activityId:)` via `ui2Navigator.push`
  (UI2ShellModel.swift:19,77,123).
- `PollEditorContainer` (new) maps the activity document to `PollEditorScreen` state; owns the
  editing draft (answer order, which row is editing, swiped row); Save → `ActivityActions.replace`;
  a 409 `POLL_LOCKED` refreshes the activity and shows the locked state; errors via `/ios-error-surface`.
- `ActivityDocument`: decode `poll` content into a `PollContent` renderable (D13), keeping `raw`, applying
  D9 defaults (D19a); the viewer renders it with C-163 (D19e).
- `ContentActivity` / activity summary models: `responseCount: Int?`.
- Locked state when `responseCount > 0`: title "Edit poll", `InlineNotice` "N members have answered",
  controls dimmed, no Save, `+` dimmed (owner-ruled d2m OQ-poll-editor-005).
- Delete from the slide menu: when `responseCount > 0`, confirm per D10 through the typed overlay
  route (`/present-overlay`); never `.sheet`/`.fullScreenCover`.
- `ActivityThumbnail`/rail chip per D19(g).

## Testing

**server** — `activity-document.test.ts`: poll documents valid/invalid per D13. `lesson-version`
request tests: create poll (responseCount 0); replace locked poll → 409; delete removes responses.
`program-publish` test: incomplete poll → 422 with lesson list (POST publish and the PATCH toggle, which
leaves `isPublished` false); complete → publishes; answered poll whose draft content differs → 409. `polls` route
tests: submit single/multiple, re-submit replaces (D11), invalid option → 400, not enrolled → 404;
summary as leader (names), leader of another group (404), as member with showResults on (counts) and
off (403); concurrent re-submits leave one pick on a single-choice poll.
`npm run schema:validate` with the migration.

**iphone** — XCTest: `ActivityDocument` decodes poll content and defaults; `PollEditorContainer`
mapping (empty / filled / locked); `ActivityEntry.isOpenable("poll")`; Save maps 409 to locked.

**Cross-app walk (one):** leader on iPhone (Fixtures identity) opens a lesson → New activity → Poll →
sees the zero state → taps it → writes a question, a description and three answers → reorders one →
swipes one away → saves → sees the poll as members see it → adds a second poll and leaves it empty → sees its zero-state
rail chip → deletes the empty poll. (Publish refusal is covered by server tests: no iPhone publish
surface is compiled, D6.) Then opens the fixture's answered
poll → sees "14 members have answered" and no Save → deletes it from the slide menu → sees the
confirmation naming 14 members.

**Human verification:** the same walk on the dev stack after `fixtures:` reset.

## Out of scope

- Member answering UI (web or iPhone) — later feature (D2).
- Results on the lesson / enrollment home — not designed (D5).
- Web client authoring of polls.
- Notifications or reminders for unanswered polls.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Deleting an answered poll from a draft removes its responses at once — even if the draft is never published — while older published or enrollment versions may still show the poll to members (D10). Scheduled-lesson hard deletes are gated on `lessonProgress` only (enrollment-sync.ts:92-98, enrollment-edit.ts:143,433), so they would cascade-delete poll responses. | Acceptable while no member surface answers polls; the member answering feature must write LessonProgress on submit or make those guards count PollResponse. |
| F2 | Lock (D1) cannot be observed end to end until members can answer; the walk relies on fixture responses (D16). | build-time risk — settled by the fixtures task. |
| F3 | contract: the spec's poll document would have been rejected 400 on create — the server's poll prompt required the canvas `textObject` and every document needs the envelope (activity-document.ts:31-60,197-204,217-260). | Resolved: D13 corrected; the server task changes the poll prompt schema. |
| F4 | contract: publish could change a poll's question under existing answers (draft edited before the first answer, then published; AUTO enrollments move to it — program-publish.service.ts:76-127). | Resolved: D1 publish clause. |
| F5 | design: no iPhone screen publishes (ProgramHomePage.swift has a file ref but no build-phase entry, pbxproj:2421,3857; `ProgramActions.publish` unused); the PATCH toggle and create-published swallow `publishProgram` errors (programs.ts:216-222,789-795). | Resolved: D6 placement; iPhone publish UI dropped from §iphone and the walk; §Apps client row notes the web behaviour change. |
| F6 | contract: `ContentErrorCode` is a closed union and the body cannot carry `lessons` (content-errors.ts:8,29). | Resolved: SC6. |
| F7 | contract: D14 missed `GET /api/lessons/:id/draft` (the iPhone's load path) and the reorder PATCH; create/replace answer `{activity, media}`. | Resolved: D14 + §Contract rows corrected. |
| F8 | design: D10's confirm runs from the slide menu, which reads program-read summaries with no `responseCount` and already has its own confirm (ActivitySlideMenu.swift:19-21,74-79). | Resolved: SC7 + D10 wording. |
| F9 | design: the d2m-built `ActivitiesEditorScreen` cannot host the poll page today. | build-time risk — D18; settled by the iphone phase's first task (the d2m handover request). Every later iphone task depends on it. |
| F10 | design: summary tenancy, version ambiguity of "current options", and the re-answer race. | Resolved: D17, D15. |
| F11 | nit: the locked notice reads "1 members have answered" for one response (PollEditorScreen.swift:171). | build-time risk — raise with d2m in the D18 request; not a blocker. |
| F12 | The fixture's answered poll needs an enrollment, a ScheduledLesson whose `currentVersion` holds the key, and 14 group members; the existing "Activity Editor Samples" program is unpublished (fixtures/screens/activities-editor.ts). | build-time risk — settled by the fixtures task (with F2). |
| F13 | Out of feature, seen in passing: the client calls `/api/programs/:id/publish-updates`, which the server does not serve (leader-program.store.ts:892). | Not this feature; noted for the owner. |
| F14 | The iPhone has no way into the activity viewer: the owner removed the editor's Play entry on 2026-11-08 (547b8752, text-activity device walk), and no member lesson player exists on iPhone, so D19e's viewer poll page cannot be reached by a leader in the app (agent walk round 1, I6). | Restoring an entry reverses an owner ruling and is out of this feature's scope. D19e stays built; it is covered by `ActivityViewerMapperTests` (a poll is its own page kind, hosted read-only), and the walk checks C-163's read-only render on the lesson editor's poll page after Save (walk I6 reworded). The viewer's own poll page is owed to a human walk once an entry to the viewer returns. |

## Plan

The plan, task by task: `docs/features/poll-activity/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · `PollResponse` table and its migration
- Phase 1 · Task 2 · Poll document schema, `documentText` and the new error codes
- Phase 1 · Task 3 · `responseCount`, the edit lock and the delete cascade
- Phase 2 · Task 4 · Publish refuses unfinished polls and changed answered polls
- Phase 2 · Task 5 · Submit and summary endpoints
- Phase 2 · Task 6 · Poll fixtures, and the contract freeze
- Phase 3 · Task 7 · Ask d2m for the editor's poll page slot
- Phase 3 · Task 8 · Poll content, `responseCount` and `POLL_LOCKED` in the app model
- Phase 3 · Task 9 · Both pickers create a poll
- Phase 4 · Task 10 · The poll page in the lesson editor and the viewer
- Phase 4 · Task 11 · `PollEditorContainer` — load, save and the locked state
- Phase 4 · Task 12 · Answered-poll delete confirm and the empty-poll rail chip

## Fixes

- [x] iphone: poll editor text entry (walk I2/E1) — expected the question, description and answer fields to accept typing and Save to return to C-163; saw no keyboard or text field on tap and Save disabled. `PollEditorScreen.swift:191,205` FieldGroups and `AnswerRow.swift:76` `.editing` TextInput pass no `editing:`, so C-045 renders its static branch (`TextInput.swift:80`) (agent walk round 1)
- [x] iphone: poll editor header (walk I2/I4) — expected the title and Back below the status bar, Back responding to a tap; saw them at y≈-10 overlapping the clock, Back responding only to an edge swipe (same on the locked editor, whose notice also scrolls under the status bar); after a drag then a swipe-delete one row stayed in the lifted/drop-slot look (agent walk round 1)
- [x] iphone: lesson viewer preview (walk I6) — expected a leader to open the lesson in the activity viewer and see the filled poll as read-only C-163 clear of the top chrome; saw no path to `.activityViewer` (its entry was removed in 547b8752, before this branch). Ruling for the fix lane: if restoring an entry is out of this feature's scope, walk the viewer's poll page another way (e.g. the member lesson player) and reword walk.md I6 to that path (agent walk round 1)

