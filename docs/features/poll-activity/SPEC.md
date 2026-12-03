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
| client | ⬜ | The web member player renders only the old step model, not content activities; member answering is a later feature (D2) | — |
| iphone | ✅ | Poll tile on; create poll; host `poll-activity` and `poll-editor`; save/load; locked state; delete confirm | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone builds
against the frozen contract → the cross-app walk.

**Backward compatibility:** every change is additive. A released iPhone build that meets a `poll`
activity renders the existing fallback page "A new activity · Update the app to see this"
(ActivityDocument.swift:346,463) and treats the slide as not editable (ActivityEntry.swift:20). The
new `responseCount` field on serialized activities is ignored by older builds. Older builds cannot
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
| D1 | Lock | A poll whose `activityKey` has ≥1 `PollResponse` row is read-only in every lesson version (program drafts and enrollment copies): `PUT /content-activities/:id` on it returns 409 `POLL_LOCKED`; iPhone opens `poll-editor` in its `locked` state. Not "lock only answered versions" — answers must always match the question members saw. Enforced by a server request test. | owner 2026-12-03 |
| D2 | Member answering | Out of this feature. The server ships `PUT /api/polls/:activityKey/response` and its tests so the member feature only builds UI; no member screen in client or iphone here. Not "web player now" — that player renders no content activities yet. | owner 2026-12-03 |
| D3 | Response storage | New table `poll_responses`: one row per (memberId, scheduledLessonId, activityKey, optionId). Not `ActivityProgress.state` JSON — counts and the lock check would scan JSON. | owner 2026-12-03 |
| D4 | Who sees answers | Org leaders who pass `canManageOrgContent` for the poll's program read the full summary (counts and member names per option); a member reads only counts, and only when the poll's `showResults` is true. Not "everyone sees names" — members see totals only. | owner 2026-12-02 |
| D5 | Results placement | No results inside the poll activity. Results views on the lesson / enrollment home are a later, separately designed feature; this one only serves the summary endpoint. | owner 2026-12-02 |
| D6 | Publish check | `POST /programs/:id/publish` returns 422 `POLL_INCOMPLETE` naming each lesson whose draft holds a poll with an empty question or fewer than 2 non-empty answers; nothing is published. Drafts may hold an empty poll. Not "skip it for members" — a silently hidden activity confuses leaders. | owner 2026-12-03 |
| D7 | Editor shape | One screen (`poll-editor`), no wizard. Answers 2–6, each a C-161 AnswerRow: tap → that row edits; drag the handle to reorder; swipe left → C-142 Delete (no confirm, full swipe allowed); swipe off at 2 answers; `+` on the Answers label adds a row, hidden at 6. Fields in order: Response required, Question, Description (optional), Answers, Members can choose (One answer / Several answers), Show results, Save. Header "Edit poll" in every state. | owner 2026-12-02 |
| D8 | New poll | The Poll tile creates a `poll` activity with an empty document on the lesson's draft and opens it in the lesson editor showing the C-162 zero state; leaving creates nothing more — the empty poll stays and its rail chip shows the zero state. Not "create only on Save" — matches the Text tile and the designed zero state. | owner 2026-12-02 |
| D9 | Defaults | A new poll's `responseRequired` and `showResults` are both true; `multiple` false. Not "both off" — every designed frame shows them on. | owner 2026-12-02 |
| D10 | Delete answered poll | Deleting a poll stays available; when `responseCount > 0` iPhone first asks "N members answered this poll. Deleting it removes their answers." with a destructive Delete. The server deletes the poll's `PollResponse` rows in the same transaction as the activity. Not "block delete" — the leader keeps control of the lesson. | owner 2026-12-03 |
| D11 | Re-answer | `PUT /polls/:activityKey/response` replaces the member's previous picks for that scheduled lesson atomically; latest answer counts. Not "first answer final" — mis-taps must be fixable. | owner 2026-12-03 |
| D12 | Older iPhone builds | Rely on the existing fallback page; no server-side hiding of polls from old builds. | assumed at brainstorm 2026-12-03 |
| D13 | Document fields | `content` = `{type:'poll', prompt:{text}, description:{text}?, options:[{id,label}], multiple:boolean, responseRequired:boolean, showResults:boolean}`; option ids are client-generated UUID strings, stable across edits; labels trimmed, 0–120 chars in a draft; question 0–300 chars; description 0–1000 chars; at most 6 options. | (assumed at spec) 2026-12-03 |
| D14 | Lock signal | Every serialized `poll` activity (GET lesson version, create, replace) carries `responseCount: number`; other kinds omit it. | (assumed at spec) 2026-12-03 |
| D15 | Submit validation | The submit body's `optionIds` must be 1+ ids from the poll's current options, exactly 1 when `multiple` is false; the member must be enrolled in the scheduled lesson's enrollment; the scheduled lesson's version must contain the poll. Errors 400 `VALIDATION`, 404 `NOT_FOUND`. | (assumed at spec) 2026-12-03 |
| D16 | Fixtures | Add `server/fixtures/screens/poll-editor.ts` and `poll-activity.ts`; `full` makes a lesson with one filled poll, one empty poll, and one poll with 14 responses (locked). | (assumed at spec) 2026-12-03 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/lesson-versions/:id/activities` (kind `poll`) | server | iphone | leader session, `canManageOrgContent` | `{kind:'poll', title:'Poll', document}` — document per D13, may be empty | 201 activity + `responseCount: 0` | 400 VALIDATION · 409 NOT_DRAFT · 404 |
| `PUT /api/content-activities/:id` (poll) | server | iphone | leader session | `{title?, document}` per D13 | 200 activity + `responseCount` | 400 VALIDATION · 409 POLL_LOCKED (D1) · 409 NOT_DRAFT · 404 |
| `DELETE /api/content-activities/:id` (poll) | server | iphone | leader session | — | `{success:true}`; deletes the key's PollResponse rows (D10) | 404 · 409 NOT_DRAFT |
| `GET /api/lesson-versions/:id` | server | iphone | leader session | — | activities[]; each `poll` carries `responseCount` (D14) | 404 |
| `POST /api/programs/:id/publish` | server | iphone | leader session | unchanged | unchanged | + 422 `POLL_INCOMPLETE` `{lessons:[{lessonId,title}]}` (D6) |
| `PUT /api/polls/:activityKey/response` | server | member answering feature (later), server tests | member session (`requireMemberAuth`) | `{scheduledLessonId, optionIds: string[]}` | 200 `{optionIds}` | 400 VALIDATION · 404 NOT_FOUND (D15) |
| `GET /api/polls/:activityKey/summary?enrollmentId=` | server | results feature (later), iphone locked note (`count` only), server tests | leader session (full, D4) · member session (counts only if showResults) | — | `{count, options:[{id,label,count,members?:[{id,name}]}], notAnswered?:[{id,name}]}` | 403 · 404 |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | PollResponse (id uuid, memberId → Member Cascade, scheduledLessonId → ScheduledLesson Cascade, activityKey string, optionId string, createdAt) unique (memberId, scheduledLessonId, activityKey, optionId), index (activityKey) | `poll_responses` | D3 | planned |
| SC2 | EDIT | ContentActivity.document (`poll` content schema) — adds `description`, `responseRequired`, `showResults`; option/length limits | document JSON | D13 | planned |
| SC3 | ADD | serialized ContentActivity `responseCount` (poll only) | lesson-version / activity responses | D14 | planned |
| SC4 | ADD | `PUT /api/polls/:activityKey/response`, `GET /api/polls/:activityKey/summary` | new route module `polls.ts` | D2, D4, D11 | planned |
| SC5 | EDIT | publish validation `POLL_INCOMPLETE`; replace guard `POLL_LOCKED`; delete cascades responses | existing routes | D1, D6, D10 | planned |

**Data plan:** additive only — one new empty table, no backfill. Existing `poll` documents (none
expected; the tile was disabled) stay valid because the new fields are optional with D9 defaults
applied on read. Migration generated by `npm run schema:diff` from `server/schema/schema.yaml`;
undone by dropping the table.

## server

- `schema.yaml`: `PollResponse` per SC1; relations on Member and ScheduledLesson.
- `activity-document.ts`: extend the `poll` content schema per D13 (passthrough kept); `documentText`
  also includes the description.
- `lesson-version.service.ts`: `serializeContentActivity` adds `responseCount` for `poll` (one grouped
  count query per payload, not per row); `replaceActivity` checks responses for the key before
  writing → `ContentError(409,'POLL_LOCKED')`; `deleteActivity` deletes `PollResponse` rows for the
  key inside the same transaction.
- `program-publish.service.ts`: before publishing, scan draft activities of kind `poll`; any with an
  empty trimmed prompt or < 2 non-empty labels → `ContentError(422,'POLL_INCOMPLETE')` listing lessons.
- New `services/poll.service.ts` (logic) + thin `routes/polls.ts` mounted at `/api/polls`: submit
  (D11, D15, `requireMemberAuth`) and summary (D4: `canManageOrgContent` for full; member counts only
  when `showResults`).
- Fixtures per D16.

## iphone

- `ActivityNewContainer`: remove `poll` from `unavailableTypes`; `.poll` → `model.selectPoll()` creating
  kind `poll`, title "Poll", empty document (D8, D9), retrying once on `notDraft` like `selectText`,
  then `replace(with: .activitiesEditor(activityId:))`.
- `ActivityEntry`: `poll` is openable; the lesson editor renders a `poll` page with `PollActivityScreen`
  (C-162 zero state when the prompt is empty, C-163 otherwise); tapping it pushes a new
  `UI2Destination.pollEditor(activityId:)` via `/push-page`.
- `PollEditorContainer` (new) maps the activity document to `PollEditorScreen` state; owns the
  editing draft (answer order, which row is editing, swiped row); Save → `ActivityActions.replace`;
  a 409 `POLL_LOCKED` refreshes the activity and shows the locked state; errors via `/ios-error-surface`.
- `ActivityDocument`: decode `poll` content into a `PollContent` renderable (D13), keeping `raw`.
- Locked state when `responseCount > 0`: title "Edit poll", `InlineNotice` "N members have answered",
  controls dimmed, no Save, `+` dimmed (owner-ruled d2m OQ-poll-editor-005).
- Delete from the slide menu: when `responseCount > 0`, confirm per D10 through the typed overlay
  route (`/present-overlay`); never `.sheet`/`.fullScreenCover`.
- Publish: a 422 `POLL_INCOMPLETE` shows "Finish the poll in <lesson title>: add a question and at least 2 answers."
- `ActivityThumbnail`/rail chip: a poll with an empty prompt uses the C-162 zero state as its chip.

## Testing

**server** — `activity-document.test.ts`: poll documents valid/invalid per D13. `lesson-version`
request tests: create poll (responseCount 0); replace locked poll → 409; delete removes responses.
`program-publish` test: incomplete poll → 422 with lesson list; complete → publishes. `polls` route
tests: submit single/multiple, re-submit replaces (D11), invalid option → 400, not enrolled → 404;
summary as leader (names), as member with showResults on (counts) and off (403).
`npm run schema:validate` with the migration.

**iphone** — XCTest: `ActivityDocument` decodes poll content and defaults; `PollEditorContainer`
mapping (empty / filled / locked); `ActivityEntry.isOpenable("poll")`; Save maps 409 to locked.

**Cross-app walk (one):** leader on iPhone (Fixtures identity) opens a lesson → New activity → Poll →
sees the zero state → taps it → writes a question, a description and three answers → reorders one →
swipes one away → saves → sees the poll as members see it → tries Publish with a second, empty poll →
sees the incomplete message → deletes the empty poll → publishes. Then opens the fixture's answered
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
| F1 | Deleting an answered poll from a draft removes its responses while older published or enrollment versions may still show the poll to members (D10). | Acceptable while no member surface answers polls; revisit in the member answering feature. |
| F2 | Lock (D1) cannot be observed end to end until members can answer; the walk relies on fixture responses (D16). | build-time risk — settled by the fixtures task. |
