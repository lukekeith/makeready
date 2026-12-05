# write-activity — spec
> lg · ticket none

## Idea

**Why.** Group leaders want to give members something to write about inside a lesson — "How has God
been at work in your life this week?" — and later read what each member wrote. The lesson editor
lists a Write tile but it is switched off, and the existing `write` activity kind (left over from the
old USER_INPUT steps) has a styled-canvas prompt, no description, no Response required and nowhere
to store what members write.

**What success looks like.** A leader on iPhone taps New activity → Write and lands on Edit write.
They type a title, an optional description, set Response required and tap Done. The lesson shows the
prompt exactly as members will see it — title, description, then a caret and "Enter your thoughts" —
and the activity rail shows the same picture. Back without a title leaves the "New Write" zero state.
Publishing is refused while a Write activity has no title. Once any member has written a response,
Edit write opens locked with "N members have written a response", and deleting the activity warns
how many responses it removes. The server stores one response per member per scheduled lesson, ready
for the member writing feature and the leader responses view that follow.

**In your words.** "Title (where the group leader tells the member what to write about)" → D1 ·
"Description (Additional details from the group leader about what to write and why)" → D1 · "Same
toggle for requird response" → D1 · "No more editing or deleting the activity if members have already
answered just like poll" → D2, D7 · "Formatting on the rendered view … is the same styling and layout
of the poll activity" → D3 · "a Notes style UI for writing the note, just like we use when adding a
note from the main bottom nav + button" → D5

**The concept.** A write activity is a `ContentActivity` of kind `write` whose document carries the
title (`prompt.text`), an optional description and Response required. Members' responses live in a
new `WriteResponse` table keyed by the activity's stable `activityKey`. The server refuses edits to a
write activity that has responses, reports `responseCount` on every write activity it serializes, and
refuses to publish one with no title. The iPhone app hosts the d2m-built `write-activity` page in the
lesson editor and pushes `write-editor` from it — the poll-activity build, kind for kind.

```mermaid
flowchart LR
  Tile[New activity → Write] -->|POST /lesson-versions/:id/activities kind=write| Draft[(ContentActivity write)]
  Tile --> Editor[write-editor]
  Draft --> Page[write-activity page in the lesson editor]
  Page -->|tap| Editor
  Editor -->|PUT /content-activities/:id| Draft
  Member[member writing — later feature] -->|PUT /writes/:activityKey/response| Resp[(WriteResponse)]
  Resp -->|responseCount > 0| Lock[write locked everywhere]
```

**How it fits today.** `write` is an allowed kind with a canvas `textObject` prompt and a
placeholder¹, and real `write` rows exist: the content conversion turned every old USER_INPUT step
into one, prompt = title + help text, white background². iPhone decodes `write` and the viewer draws
it as a canvas page³; both pickers list Write as unavailable⁴; the lesson editor shows `write` as a
read-only page⁵. Poll (shipped 2026-12-03) is the template for every layer: document schema, a
responses table, 409 lock, 422 publish check, `responseCount`, an editor container and a d2m page
slot⁶. No member surface renders content activities (poll-activity D2). The d2m screens are built and
committed (dfc2adc8): `WriteActivityScreen`, `WriteEditorScreen`, C-166 `WriteActivityView`, and
`PollZeroState` (C-162, registry name ActivityZeroState) gained `glyph`/`title` props.

**Approaches considered.** Chosen: a dedicated `WriteResponse` table — the lock count and the leader
list are plain indexed queries, independent of anything the member does in Notes. Rejected: saving a
response as a `StudyNote` linked to the activity — a member editing or deleting it in Notes would
change what the leader reads and could unlock the activity. Rejected: both (a table row plus a note
copy) — the two drift after edits. Rejected: building member writing now — the iPhone app is
leader-only and the web player renders no content activities.

¹ server/src/services/activity-document.ts:12,31-37,194-196 · ² server/scripts/content-convert.ts:296-303 ·
³ iphone/MakeReady/State/Models/ActivityDocument.swift:262,523; UI2/Viewer/ActivityViewerMapper.swift:311 ·
⁴ UI2/Containers/Programs/ActivityNewContainer.swift:27 · ⁵ MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:154 ·
⁶ docs/features/_archive/poll-activity/SPEC.md D1–D19

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | write document fields; `WriteResponse` table; lock on edit and publish; publish check; response submit + read endpoints; `responseCount` on write activities; delete removes responses; fixtures | §server |
| client | ⬜ | No client code changes. The web member player renders only the old step model, not content activities, and member writing is a later feature (D5). One behaviour change reaches the web: the leader-app publish toggle can get the server's new 422 `WRITE_INCOMPLETE` / 409 `WRITE_LOCKED`; `setPublished` already reverts the optimistic flip and shows the server's `error` text (leader-program.store.ts:858-870), as it does for polls | — |
| iphone | ✅ | Write tile on in both pickers; create write; host `write-activity` and `write-editor`; save/load; locked state; delete confirm; rail thumbnail; viewer page | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone builds
against the frozen contract → the cross-app walk.

**Backward compatibility:** a released iPhone build (2.0.4 and earlier) decodes `write` as
`WriteContent { prompt: TextObject, placeholder }` (ActivityDocument.swift:262). A new-shape document
whose `prompt` is `{text}` only fails that decode, and the lenient decoder falls back to the
"A new activity · Update the app to see this" page (ActivityDocument.swift:355-356,458-463) — no
crash. Older builds still treat `write` as not editable and keep the Write tile disabled. The new
`responseCount` field is ignored by older builds (synthesized Codable). Legacy converted documents
keep their full `textObject` prompt until a leader re-saves them in the new editor (D9), so older
builds keep drawing them until then.

**Blast radius:** `ContentActivity.document` for `write` is read by `documentText` (search/indexing,
activity-document.ts:320), `estimateDocumentSeconds` (:352), program export counts
(program-export.ts:172), next-study (next-study.request.test.ts:51) and the activities player.
`WriteResponse` is new; nothing reads it yet besides this feature.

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
| D1 | Fields | A write activity has exactly three leader-set fields: Title (required to publish, `prompt.text`), Description (optional, `description.text`) and Response required (`responseRequired`). No answers, choice mode, results setting or placeholder field in the editor. Not poll's answers/settings — a write prompt has nothing to choose from. | owner 2026-12-05 |
| D2 | Lock | A write activity whose `activityKey` has ≥1 `WriteResponse` row is read-only in every lesson version: `PUT /content-activities/:id` on it returns 409 `WRITE_LOCKED`; iPhone opens `write-editor` locked. `publishProgram` refuses with 409 `WRITE_LOCKED` when a draft `write` whose key has ≥1 response has `document.content` that differs from that key's activity in the lesson's latest published version. Not "lock only answered versions" — responses must match the prompt members saw. Enforced by server request tests. | owner 2026-12-05 · publish clause (assumed at spec) 2026-12-05, poll D1 precedent |
| D3 | Lesson page and thumbnail | The lesson editor's write page and the rail thumbnail render `WriteActivityScreen`: the C-162 zero state (pencil glyph, "New Write") while the trimmed title is empty, else C-166 (title, description, caret + "Enter your thoughts"). The page draws its own design ground and ignores the document's stored `background.color` (legacy rows are white, which would hide white text). Not the legacy canvas rendering. | owner 2026-12-05 · background (assumed at spec) 2026-12-05 |
| D4 | New write flow | The Write tile (in `ActivityNewContainer` and the editor's in-place grid) creates a `write` activity with the empty document (D8) on the lesson's draft and opens `write-editor` for it straight away; Back from the editor lands on the lesson editor's write page. Leaving with no title keeps the empty activity, shown as the zero state. Not "open the zero state first" — matches today's poll flow. | owner 2026-12-05 |
| D5 | Member writing | Out of this feature. The server ships `PUT /api/writes/:activityKey/response` and `GET /api/writes/:activityKey/responses` with tests so the member feature (writing in the Notes editor) and the leader responses view only build UI; no member screen in client or iphone here. Not member writing on iPhone now (no member mode in a leader-only app) or on the web now (the player renders no content activities). | owner 2026-12-05 |
| D6 | Response storage | New table `write_responses`: one row per (memberId, scheduledLessonId, activityKey) holding the response `body` (Markdown, as the Notes editor writes it). Not a `StudyNote` linked to the activity — Notes edits/deletes would change the leader's view and the lock; not both — copies drift. | owner 2026-12-05 |
| D7 | Delete answered write | Deleting a write activity stays available; when `responseCount > 0` iPhone's slide menu replaces its "Delete activity?" confirm with "N members wrote a response. Deleting it removes their responses." (1 → "1 member wrote a response.") and a destructive Delete; the server deletes the key's `WriteResponse` rows in the same transaction. Not "block delete" — the leader keeps control of the lesson. | owner 2026-12-05 |
| D8 | Document fields | Standard envelope (`schemaVersion:1, kind:'write', background:{color}, chrome:{topAction:'none'}, fallback:{title:'Write', body:<title or "">}`) whose `content` = `{type:'write', prompt:{text}, description:{text}?, responseRequired:boolean?, placeholder?:string\|null}`, passthrough kept. The server's `write` prompt schema changes from `textObject` to `{text: string ≤500}` passthrough, so legacy documents (whose `textObject` carries `text`) still validate. Trimmed; description ≤1000. Empty write = `prompt:{text:''}, responseRequired:true`. Activity `title` column = "Write". Not "keep textObject" — the editor has no canvas styling to supply. | (assumed at spec) 2026-12-05 |
| D9 | Legacy write rows | No data migration. iPhone reads `prompt.text` as the Title and `description.text` (absent → "") as the Description, so a converted row shows its joined title + help text as the Title. Saving in the editor writes the D8 shape (dropping the canvas styling keys from `prompt`). Not "split title/help by newline" — the join lost the boundary when help text itself spans lines. | (assumed at brainstorm) 2026-12-05 |
| D10 | Defaults | A missing `responseRequired` reads as true (iPhone decoder); the server stores the document as sent. Not "off" — every designed frame shows it on. | (assumed at spec) 2026-12-05 |
| D11 | Publish check | `publishProgram` (and the `PATCH /programs/:id` `isPublished` false→true path, before it flips) returns 422 `WRITE_INCOMPLETE` naming each lesson whose draft holds a `write` with an empty trimmed `prompt.text`; nothing is published. Body `{success:false, error:"Add a title to the write activity in <title>[, <title>…].", code:"WRITE_INCOMPLETE", lessons:[{lessonId,title}]}`. When both a poll and a write are incomplete, polls are reported first (one error per request). Not "hide it from members" — a silently hidden activity confuses leaders. | (assumed at brainstorm) 2026-12-05 · wording (assumed at spec) |
| D12 | Lock signal | Every serialized `write` activity carries `responseCount: number` (distinct members with a response for the key) on the same payloads poll does — `GET /api/lessons/:id/draft`, `GET /api/lesson-versions/:id`, create, replace, reorder PATCH and program-read activity summaries — one grouped count per payload. Other kinds unchanged. | (assumed at spec) 2026-12-05 |
| D13 | Submit | `PUT /api/writes/:activityKey/response` (member session) body `{scheduledLessonId, body}`; `body` trimmed, 1–20 000 chars; upserts the member's row for (scheduledLessonId, activityKey) — re-submitting replaces it and bumps `updatedAt`. The member must be in the scheduled lesson's enrollment group and the scheduled lesson's `currentVersion` must contain a `write` with that key; else 404 `NOT_FOUND`; bad body 400 `VALIDATION`. Not "first response final" — members can fix what they wrote. | (assumed at brainstorm) 2026-12-05 · limits (assumed at spec) |
| D14 | Who reads responses | `GET /api/writes/:activityKey/responses?enrollmentId=` — leader: the enrollment must pass `enrollmentManageFilter` and one of its scheduled lessons' `currentVersion` must hold the key, else 404; returns every response with member id/name, body, updatedAt, plus `notResponded:[{id,name}]`. Member: must be in the enrollment's group, else 403; returns only their own response (or none). Not "members read each other's" — responses are personal. | (assumed at brainstorm) 2026-12-05 |
| D15 | Hosting the write page | `ActivitiesEditorScreen` has no slot for a write page (`write` is a `readOnly` kind, :154). The iphone phase's first task asks d2m (handover) for a `canvasContent:"write"` page slot (`writePage`), modelled on §37's `pollPage`, and for an `activities-player` `write` page kind with a `writePage(index)` slot modelled on `pollPage`. Containers never edit `MakeReadyUI/` in place. | (assumed at spec) 2026-12-05, poll D18 precedent |
| D16 | Viewer | The activity viewer / leader preview renders a `write` page with `WriteActivityScreen` read-only (no `onEdit`), replacing the canvas `write` page (ActivityViewerMapper.swift:311). | (assumed at spec) 2026-12-05 |
| D17 | Fixtures | `server/fixtures/screens/write-editor.ts` and `write-activity.ts`; `full` makes a lesson with one filled write, one empty write, one legacy-shaped write and one write with 14 responses (locked, in a published program with an enrollment). | (assumed at spec) 2026-12-05 |
| D18 | Editor save | `WriteEditorContainer` saves `{title, description, required}` from `WriteEditorScreen` via `ActivityActions.save` as the whole document (D8), keeping the stored background, then pops to the write page. A 409 `WRITE_LOCKED` reloads the draft and re-seeds the screen locked, no banner; other failures surface the "Couldn't save write" banner (/ios-error-surface). Mirrors `PollEditorContainer`. | (assumed at spec) 2026-12-05 |
| D19 | Rail thumbnail | `ActivityThumbnail` gains a `write` slide kind drawn as `WriteActivityScreen` on one solid ground (as poll's); `renderVersion` bumps to 6 so cached slides redraw. | (assumed at spec) 2026-12-05 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/lesson-versions/:id/activities` (kind `write`) | server | iphone | leader session, `canManageOrgContent` | `{kind:'write', title:'Write', document}` per D8, may be empty | 201 `{activity:{…, responseCount:0}, media}` | 400 VALIDATION · 409 NOT_DRAFT · 404 |
| `PUT /api/content-activities/:id` (write) | server | iphone | leader session | `{title?, document}` per D8 | 200 `{activity:{…, responseCount}, media}` | 400 VALIDATION · 409 WRITE_LOCKED (D2) · 409 NOT_DRAFT · 404 |
| `DELETE /api/content-activities/:id` (write) | server | iphone | leader session | — | `{success:true}`; deletes the key's WriteResponse rows (D7) | 404 · 409 NOT_DRAFT |
| `GET /api/lesson-versions/:id` · `GET /api/lessons/:id/draft` · `PATCH` reorder | server | iphone | leader session | — | activities[]; each `write` carries `responseCount` (D12) | 404 |
| program read (`GET /api/programs/:id`, lessons[].activities[] summaries) | server | iphone (slide-menu delete confirm, D7) | leader session | unchanged | each `write` summary adds `responseCount` (D12) | unchanged |
| `POST /api/programs/:id/publish` · `PATCH /api/programs/:id` (`isPublished` false→true) | server | client leader-app publish toggle (existing error path, no code change), server tests | leader session | unchanged | unchanged | + 422 `WRITE_INCOMPLETE` `{error, code, lessons:[{lessonId,title}]}` (D11) · + 409 `WRITE_LOCKED` (D2 publish clause) |
| `PUT /api/writes/:activityKey/response` | server | member writing feature (later), server tests | member session (`requireMemberAuth`) | `{scheduledLessonId, body}` | 200 `{body, updatedAt}` | 400 VALIDATION · 404 NOT_FOUND (D13) |
| `GET /api/writes/:activityKey/responses?enrollmentId=` | server | leader responses view (later), member writing feature (later), server tests | leader session (all, D14) · member session (own only) | `enrollmentId` required | leader `{count, responses:[{member:{id,name}, body, updatedAt}], notResponded:[{id,name}]}` · member `{response: {body, updatedAt} \| null}` | 403 · 404 |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | WriteResponse (id uuid, memberId → Member Cascade, scheduledLessonId → ScheduledLesson Cascade, activityKey string, body text, createdAt, updatedAt) unique (memberId, scheduledLessonId, activityKey), index (activityKey, scheduledLessonId) | `write_responses` | D6 | planned |
| SC2 | EDIT | ContentActivity.document (`write` content schema) — prompt `{text ≤500}` passthrough, adds `description`, `responseRequired` | document JSON | D8 | planned |
| SC3 | ADD | serialized ContentActivity and program-read summary `responseCount` (write, alongside poll) | lesson-version / activity / program responses | D12 | planned |
| SC4 | ADD | `PUT /api/writes/:activityKey/response`, `GET /api/writes/:activityKey/responses` | new route module `writes.ts` | D5, D13, D14 | planned |
| SC5 | EDIT | publish validation `WRITE_INCOMPLETE` + publish lock `WRITE_LOCKED`; replace guard `WRITE_LOCKED`; delete cascades responses | existing routes | D2, D7, D11 | planned |
| SC6 | EDIT | `ContentErrorCode` adds `WRITE_LOCKED`, `WRITE_INCOMPLETE` | content-errors.ts | D2, D11 | planned |

**Field trace (align 2026-12-05).** Every value the two d2m screens render or the editor sends,
traced design → server zod/model → wire → write path → iPhone property. The app wins for names that
exist; naming differs by layer (camelCase Swift beside the document's JSON keys) and that is ALIGNED.

| Design value (screen · state key) | Server (model / validation) | Wire | iPhone today | Verdict | Row |
|---|---|---|---|---|---|
| Title (`write-editor` `title`, `write-activity` `title`) | `document.content.prompt` validated as a canvas `textObject` (activity-document.ts:194-196) — an editor `{text}` prompt is rejected 400 | `document.content.prompt.text` | `WriteContent.prompt: TextObject` (ActivityDocument.swift:262); a `{text}`-only prompt fails decode → "Update the app" fallback | RESHAPE (both sides) | SC2 · T2, T8 |
| Description (`description`) | not in the `write` schema; passthrough keeps it but nothing bounds it | `document.content.description.text` | not decoded | MISSING | SC2 · T2, T8 |
| Response required (`required`) | not in the `write` schema (passthrough only) | `document.content.responseRequired` | not decoded | MISSING | SC2 · T2, T8 |
| Locked (`responseCount`) — derived | no write responses exist; `serializeContentActivity` and program summaries add `responseCount` for `poll` only (lesson-version.service.ts:76-87, program-lessons.service.ts:27-34); `pollResponseCounts` counts distinct members over `PollResponse` | `activity.responseCount`, summary `responseCount` | `ContentActivity.responseCount: Int?` and the summary's (ContentActivityModels.swift:22,34) already exist; the slide-menu confirm reads them for `poll` only (ActivitySlideMenu.swift:31) | MISSING (server) · ALIGNED property, MISSING use (iphone) | SC1, SC3 · T1, T3, T12 |
| Member response body (`write-activity` "Enter your thoughts" is a picture of it) | none | `write_responses.body` via `/api/writes` | none — out of scope (D5) | MISSING (server only) | SC1, SC4 · T1, T4 |
| Activity `title` column ("Write") | `ContentActivity.title` string | `activity.title` | `ContentActivity.title` | ALIGNED | — |
| Page ground | `document.background.color` (hex, existing) | `document.background` | `ActivityBackground` | ALIGNED (stored as is; the page ignores it, D3) | — |

**State that is not a field (N1 check).** The editor's unsaved form lives only in `WriteEditorContainer`
memory, like poll's — Back discards it and nothing promises otherwise. The rail thumbnail is a
cached render keyed by `ActivityThumbnail.renderVersion` (5 today) → D19's bump. No parked draft, filter
or per-user position is designed.

**Data plan:** additive — one new empty table, no backfill. Existing legacy `write` documents stay
valid: the new prompt schema is passthrough on `{text}`, which their `textObject` satisfies, and the
new fields are optional (D10 default on read). No existing row is rewritten. Migration generated by
`npm run schema:diff` from `server/schema/schema.yaml`, checked by `npm run schema:validate`, undone
by dropping the table. Independent of every other row.

## server

- `schema.yaml`: `WriteResponse` per SC1; relations on Member and ScheduledLesson.
- `activity-document.ts`: `write` content schema per D8; `documentText` returns title + description for
  the new shape and keeps today's prompt text for legacy rows (`estimateDocumentSeconds` follows).
- `content-errors.ts`: SC6.
- `lesson-version.service.ts`: `payloadFor` adds `responseCount` for `write` (the poll grouped count
  extended, not a second query per row); `replaceActivity` → 409 `WRITE_LOCKED` when the key has
  responses; `deleteActivity` deletes `WriteResponse` rows for the key in the same transaction.
- `program-publish.service.ts`: `WRITE_INCOMPLETE` (D11) and the D2 publish lock beside the poll checks;
  the PATCH toggle path already runs the shared check before flipping. `program-lessons.service.ts`:
  summaries carry `responseCount` for `write`.
- New `services/write-response.service.ts` (logic) + thin `routes/writes.ts` mounted at `/api/writes`:
  submit (D13, `requireMemberAuth`) and read (D14).
- Fixtures per D17.

## iphone

- d2m first (D15): request the editor's `writePage` slot and the player's `write` page kind; later
  iphone tasks depend on them landing.
- `ActivityNewContainer` and the editor's in-place grid: remove `write` from `unavailableTypes`;
  `.write` → `selectWrite()` creating kind `write`, title "Write", empty document (D8), retrying once on
  `notDraft` like `selectPoll`, then opening `.writeEditor(activityId:)` (D4).
- `ActivityEntry.isOpenable("write")` true; the lesson editor sets `canvasContent = "write"` and fills
  the D15 slot with `WriteActivityScreen` (D3); its `onEdit` pushes `UI2Destination.writeEditor(activityId:)`.
- `WriteEditorContainer` (new, D18) mirrors `PollEditorContainer`: pinned `WriteEditorScreen.header`,
  scrolling form, `onFormChange` drives Done, `onFocusChange` drives the done check.
- `ActivityDocument`: `WriteContent` becomes `{prompt: {text}, description: {text}?, responseRequired: Bool?,
  placeholder: String?}` decoded leniently so legacy `textObject` prompts read their `text` (D9, D10).
- `ContentActivity` / activity summaries: `responseCount` for `write` (field already optional).
- Locked editor when `responseCount > 0` (the screen's own locked state).
- Slide-menu delete confirm per D7 through the typed overlay route (`/present-overlay`), sharing poll's
  count confirm with write copy.
- `ActivityThumbnail` per D19; viewer per D16.

## Testing

**server** — `activity-document.test.ts`: new-shape write valid; legacy `textObject` write still valid;
over-length title/description rejected. lesson-version request tests: create write (responseCount 0);
replace locked write → 409 `WRITE_LOCKED`; delete removes responses; draft GET carries responseCount.
program-publish tests: untitled write → 422 with lesson list (POST publish and the PATCH toggle, which
leaves `isPublished` false); titled → publishes; answered write whose draft differs → 409. writes route
tests: submit, re-submit replaces, empty body → 400, not enrolled → 404, key not in version → 404; read
as leader (all + notResponded), leader of another group (404), member (own only), non-member (403).
`npm run schema:validate` with the migration.

**iphone** — XCTest: `ActivityDocument` decodes new-shape and legacy write content and the default;
`WriteEditorContainer` mapping (empty / filled / legacy / locked) and content-from-form; Save maps 409
to locked; `ActivityEntry.isOpenable("write")`; `ActivityViewerMapper` makes `write` its own hosted page.

**Cross-app walk (one):** leader on iPhone (Fixtures identity) opens a lesson → New activity → Write →
lands on Edit write → types a title and description → Done → sees the write page as members see it and
the matching rail chip → adds a second write and taps Back without a title → sees the "New Write" zero
state and its chip → deletes it → opens the fixture's legacy write → sees its text as the title → opens
the fixture's answered write → sees "14 members have written a response", fields dimmed, no Done →
deletes it from the slide menu → sees the confirm naming 14 members. (Publish refusal is covered by
server tests: no iPhone publish surface is compiled.)

**Human verification:** the same walk on the dev stack after `fixtures:` reset.

## Out of scope

- Member writing UI (web or iPhone), including hosting the Notes editor for a response (D5).
- The leader responses view and the member's view after writing.
- Responses appearing in the member's Notes library (D6).
- Web client authoring of write activities.
- Reminders for members who haven't written.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Lock (D2) can't be seen end to end until members can write; the walk relies on fixture responses (D17). | build-time risk — settled by the fixtures task. |
| F2 | Deleting an answered write from a draft removes its responses at once while older published or enrollment versions may still show it; scheduled-lesson hard deletes gated on `lessonProgress` would cascade-delete responses (poll F1). | Acceptable while no member surface writes; the member writing feature must write LessonProgress on submit or make those guards count WriteResponse. |
| F3 | A released build shows "Update the app" for any write saved in the new shape (§Apps Backward compatibility). | Acceptable: older builds can't edit write activities today; leaders on 2.0.4 see the fallback until they update. |
| F4 | Response required has no effect until members can write. | Stored and shown now; enforced by the member feature. |
| T1 | server: `WriteResponse` model + Atlas migration (`schema.yaml` → `npm run schema:diff`), relations on Member and ScheduledLesson | blocking (SC1) |
| T2 | server: `write` content schema → `prompt:{text ≤500}` passthrough + `description:{text ≤1000}?` + `responseRequired?`; `documentText`/`estimateDocumentSeconds` read title + description, legacy prompt text unchanged | blocking (SC2) |
| T3 | server: `writeResponseCounts` (distinct members per key, one grouped query — the `pollResponseCounts` shape) and `responseCount` on every serialized `write` activity and program summary | blocking (SC3) |
| T4 | server: `write-response.service.ts` + thin `routes/writes.ts` at `/api/writes` — submit (D13) and read (D14) | blocking (SC4) |
| T5 | server: `ContentErrorCode` `WRITE_LOCKED`/`WRITE_INCOMPLETE`; replace guard 409; delete removes the key's responses in the transaction; publish 422 + publish lock 409 beside the poll checks | blocking (SC5, SC6) |
| T6 | server: fixtures `write-editor.ts`, `write-activity.ts` and the `full` set (D17) | blocking (service-only, no SC) |
| T7 | iphone: d2m handover for the editor's `writePage` slot and the player's `write` page kind (D15) — every later iphone task that hosts the page depends on it | blocking (no SC — design layer) |
| T8 | iphone: `WriteContent` → `{prompt:{text}, description:{text}?, responseRequired?, placeholder?}`, lenient so a legacy `textObject` prompt reads its `text`; `ActivityViewerMapper` (:193 extent, :311 page) stops reading `prompt` as a `TextObject` | trailing |
| T9 | iphone: Write tile on in `ActivityNewContainer` (`unavailableTypes`, :27) and the editor's in-place grid; `selectWrite()` creates and opens `.writeEditor` (D4) | trailing |
| T10 | iphone: `WriteEditorContainer` (D18) + `UI2Destination.writeEditor`; `ActivityEntry.isOpenable("write")` | trailing |
| T11 | iphone: lesson editor hosts `WriteActivityScreen` in the D15 slot (D3); viewer page (D16); `ActivityThumbnail` write slide + `renderVersion` 6 (D19) | trailing |
| T12 | iphone: slide-menu delete confirm reads `responseCount` for `write` with the D7 copy (ActivitySlideMenu.swift:31 is `poll`-only) | trailing |

## Prototype

Ref `--ui2 write-activity, write-editor` (manifest `ui2:`), settled at design. Requirements source:
`docs/ui2/references/write-activity.md` (owner decisions 2026-12-05) and the d2m contracts.

| Item | Contract | Built | Open questions |
|---|---|---|---|
| screen `write-activity` (zero, filled, filled-no-description) | d2m `get_screen write-activity` | ✅ `MakeReadyUI/Screens/Activities/WriteActivityScreen.swift` (dfc2adc8) | none |
| screen `write-editor` (empty, typing, ready, locked) | d2m `get_screen write-editor` | ✅ `MakeReadyUI/Screens/Activities/WriteEditorScreen.swift` (dfc2adc8) | none |
| C-166 WriteActivityView | d2m `get_component C-166` | ✅ `MakeReadyUI/WriteActivityView.swift` | none |
| C-162 ActivityZeroState (`PollZeroState`, gained `glyph`/`title`) | d2m `get_component C-162` | ✅ `MakeReadyUI/PollZeroState.swift` | none |

Not designed and owed by d2m (D15, T7): the editor's `writePage` slot and the player's `write` page
kind. Frozen paths: `iphone/MakeReadyUI/` — containers never edit it in place.

## Replaced surfaces

| # | Surface (file:line) | REPLACES/ABSORBS/REUSES | Fingerprint |
|---|---|---|---|
| R1 | `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:311` canvas `write` page | REPLACES (D16, T8, T11) | `case .write(let write):` drawing `write.prompt` as a text object |
| R2 | `iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:154` `readOnly` write page | REPLACES (D3, D15, T7, T11) | `readOnlyKind` lists `write` |
| R3 | `iphone/MakeReady/UI2/Containers/Programs/ActivityNewContainer.swift:27` disabled Write tile | REPLACES (D4, T9) | `unavailableTypes = ["youtube", "write"]` |
| R4 | `iphone/MakeReady/UI2/Containers/Programs/PollEditorContainer.swift` | REUSES as the template (D18, T10) | `PollEditorContainer` save/409 mapping |


**Adds** — what the design does that the app has no capability for today, each with its owning app:

| # | Add | Disposition | App |
|---|---|---|---|
| N1 | Editing a write's title, description and Response required (persisted in the document) | SPEC — SC2 · T2 (server), T8, T10 (iphone) | server + iphone |
| N2 | The lock once members have written (a count, not a field) | SPEC — SC1, SC3, SC5 · T1, T3, T5 (server), T10, T12 (iphone) | server + iphone |
| N3 | Where a member's response lives when the app is closed | SPEC — SC1, SC4 · T1, T4 (server); member UI out of scope (D5) | server |
