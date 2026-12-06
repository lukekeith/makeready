# youtube-activity — spec
> ✅ SHIPPED 2026-12-06 — merged into main · no ticket · 🤖 agent signed off (walk round 2), not human-tested · quick-checked
> lg · ticket none

## Idea

**Why.** Leaders want to put a YouTube video in a lesson — a BibleProject overview, a sermon clip —
by pasting its link. The lesson editor lists a YouTube tile but it is the only one switched off, and
the existing `youtube` activity kind stores only a video ID: no title, channel, duration or cover,
no check that the video exists or can be embedded, and a thumbnail hot-linked from YouTube.

**What success looks like.** A leader on iPhone taps New activity → YouTube and lands on Edit
YouTube. They paste a link; the app shows "Checking the video…", then either "We couldn't find that
video" (missing, private, not embeddable or age-restricted) or "Video found" with a preview card —
cover, title, channel · duration, and "Starts at 1:30" when the link carried a start time — and
Remove video. Done saves. The lesson shows the video as members will see it — the cover with a play
button, then the title and "channel · duration" — and the activity rail shows the same picture.
Publishing is refused while a YouTube activity has no video. The 8 existing ID-only YouTube
activities show their title and cover the first time they load.

**In your words.** "The only data we should need is a YouTube URL, but we should validate the URL
and make sure it works" → D1, D2 · "a single page experience with a video URL input at the top, and
a validation and preview below the input" → D3, D4 · "the ability to easily remove the video from
the activity edit screen" → D8 · "youtube videos do not have to be watched" → D1 · "collect as much
details about the video from youtube as possible" → D5 · "use the creator's thumbnail" → D6

**The concept.** A YouTube activity stays a `ContentActivity` of kind `youtube` whose document
holds the video ID and an optional start time. Everything YouTube says about a video lives once, in
a new `YouTubeVideo` table keyed by video ID — the full Data API record plus our own copy of the
creator's thumbnail in R2 — filled when a leader checks a link, and filled on first load for any
video ID not yet in it. Every serialized YouTube activity carries a `youtube` summary from that
table. The iPhone app hosts the d2m-built `youtube-activity` page in the lesson editor and pushes
`youtube-editor` from it — the write-activity build, kind for kind.

```mermaid
flowchart LR
  Tile[New activity → YouTube] -->|POST activities kind=youtube| Draft[(ContentActivity youtube)]
  Tile --> Editor[youtube-editor]
  Editor -->|paste → POST /youtube/lookup| Lookup[YouTube Data API v3]
  Lookup --> Cache[(YouTubeVideo + R2 cover)]
  Editor -->|Done → PUT activity| Draft
  Draft --> Page[youtube-activity page]
  Cache -->|youtube summary on every payload| Page
  Draft -->|ID not cached → fill on load| Lookup
```

**How it fits today.** `youtube` is an allowed kind with content `{type, youtubeVideoId,
startSeconds?, endSeconds?}`, passthrough¹; 8 such rows exist in dev. `services/youtube.ts` parses
every link shape (watch, youtu.be, embed, shorts, `t=`/`start=`) and fetches oEmbed + scrapes the
watch page for duration, behind `POST /api/youtube/metadata`². iPhone decodes `youtube`³, the
activity viewer plays it inline in `ViewerYouTubeHost` with every navigation off the embed cancelled⁴,
the program-home rail hot-links `img.youtube.com/…/hqdefault.jpg`⁵, the lesson editor shows it as a
read-only page⁶, and YouTube is the one unavailable New Activity tile⁷. write-activity (shipped
2026-12-05) is the template for every layer⁸. The d2m screens are built and committed (b66c4f71):
`YoutubeActivityScreen`, `YoutubeEditorScreen`, C-167 `YouTubeActivityView`, C-168 `VideoCover`,
C-169 `VideoPreviewCard`, C-170 `DestructiveOutlineButton`, and C-046 `FieldGroup.warning`.
`YOUTUBE_API_KEY` is set in `server/.env` and on Railway staging + production.

**Approaches considered.** Chosen: a `YouTubeVideo` table keyed by video ID — one lookup serves
every lesson, version and org that uses the video, published versions (immutable) get details
without being rewritten, and ID-only legacy rows heal on load. Rejected: copying the details into
each activity document — published versions can't be rewritten, so legacy rows in them would never
heal, and the same video stored N times drifts. Rejected: a one-off backfill script — one more
deploy step per environment (owner, B16). Rejected: looking videos up from the iPhone — it would ship
the API key in the app.

¹ server/src/services/activity-document.ts:12,186-192 · ² server/src/services/youtube.ts; routes/programs.ts:1112 ·
³ iphone/MakeReady/State/Models/ActivityDocument.swift:208 · ⁴ UI2/Viewer/ViewerYouTubeHost.swift:4-11,94-101 ·
⁵ UI2/Containers/Programs/StudyProgramHomeMapper.swift:91 · ⁶ MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift:156 ·
⁷ UI2/Containers/Programs/ActivityNewContainer.swift:27 · ⁸ docs/features/_archive/write-activity/SPEC.md D1–D19

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `YouTubeVideo` table; Data API lookup service + `POST /api/youtube/lookup`; cover copy to R2; `youtube` summary on serialized activities and program summaries with fill-on-load; publish check; fixtures | §server |
| client | ⬜ | No client code changes. The web member player renders only the old step model, not content activities. The web's only YouTube authoring is the 1.0 step-model pane (`leader-app/components/edit-youtube-activity-pane.vue`, twin of iPhone `EditYouTubeActivityPage`), which edits `youtubeUrl` on the old model and calls `/api/youtube/metadata` — untouched here. One behaviour reaches the web: the leader-app publish toggle can get the new 422 `YOUTUBE_INCOMPLETE`; `setPublished` already reverts and shows the server's `error` (leader-program.store.ts:858-870), as for polls and writes | — |
| iphone | ✅ | YouTube tile on; create youtube; host `youtube-activity` and `youtube-editor`; lookup on paste; save; rail thumbnail from the stored cover; viewer start time | §iphone |

**Sequencing:** contract settled → server implements and verifies (contract FREEZES) → iphone builds
against the frozen contract → the cross-app walk.

**Backward compatibility:** released iPhone builds (2.0.4 and earlier) decode `youtube` as
`YouTubeContent {youtubeVideoId, startSeconds, endSeconds}`; the document shape is unchanged, so they
keep playing every YouTube activity. The new `youtube` summary field is ignored by older builds
(synthesized Codable). An empty new activity (`youtubeVideoId: ""`) makes an older build's player
load an empty embed — only visible in drafts a leader is editing on the new build.

**Blast radius:** `youtube` documents are read by `documentMediaIds` (activity-document.ts:301),
`estimateDocumentSeconds` (:360, null for youtube), program export counts (program-export.ts:172),
next-study thumbnails (next-study-thumbnail.ts:18), the viewer and the program-home rail.
`POST /api/youtube/metadata` keeps working, unchanged — its callers are the legacy 1.0 YouTube editors: iPhone `ProgramActions.fetchYouTubeMetadataTitle` (ProgramActions.swift:665, from `EditYouTubeActivityPage.swift:229`) and the web `edit-youtube-activity-pane.vue`.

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
| D1 | Fields | A YouTube activity has exactly one leader-set input: the YouTube link, from which `youtubeVideoId` and `startSeconds` are derived. No Watch required toggle, no title or description fields, no end time in the editor; members may move on without watching. Not a watch-required toggle — the owner ruled videos optional. | owner 2026-12-05 |
| D2 | Acceptance | `POST /api/youtube/lookup` accepts a video only when the Data API returns it with `status.privacyStatus` ∈ {public, unlisted}, `status.embeddable` true and no `contentDetails.contentRating.ytRating = ytAgeRestricted`; otherwise 422 `YOUTUBE_UNAVAILABLE` with `reason` ∈ {`not_found`, `private`, `not_embeddable`, `age_restricted`}. Region restrictions are stored, not refused. Not "accept any parseable link" — members would hit a dead player. | owner 2026-12-05 · reasons/region (assumed at spec) 2026-12-06 |
| D3 | Editor states | `youtube-editor` drives its four built states: empty (no link), checking (lookup in flight), can't-use (422 or unparseable link → C-046 `warning` + the notice), ready (lookup OK → "Video found", C-169, Remove video). The container starts a lookup 400 ms after the last `onLinkChange` when the text parses as a YouTube link (the screen has no separate paste event, so a paste is one change and takes the same 400 ms); an unparseable non-empty link shows can't-use without a request; an empty field is empty. Done is enabled exactly in ready (the built screen's rule, YoutubeEditorScreen.swift:82); saving the already-saved video is a harmless re-save. Not "Done only on a change" — the built screen has no input for it and a re-save costs nothing. | owner 2026-12-05 · timing (assumed at spec) 2026-12-06 · Done rule superseded auto (recommended) 2026-12-06, audit |
| D4 | Lookup failure | A lookup that fails for any reason other than D2's 422 or a 400 (network, 5xx, 503 `YOUTUBE_LOOKUP_FAILED`) shows the can't-use notice with title "Couldn't check the video" and body "Check your connection and try again."; a field edit retries; Done stays off. 422 and 400 show the built copy "We couldn't find that video" + its message. The built screen hard-codes the notice (YoutubeEditorScreen.swift:200,261-262), so D17's request adds `noticeTitle`/`noticeMessage` to its State. A superseded (cancelled) lookup shows nothing — the container checks `Task.isCancelled` after the await. Lookup failures are console-only (`surface: false`); they are shown inline. | (assumed at spec) 2026-12-06 · mechanics auto (recommended) 2026-12-06, audit |
| D5 | Stored details | The lookup stores the Data API `videos.list?part=snippet,contentDetails,status,statistics,topicDetails` item verbatim in `YouTubeVideo.data` plus typed columns `title`, `channelTitle`, `durationSeconds`, `embeddable`, `privacyStatus`, `fetchedAt`. A lookup always refreshes the row; serving payloads never refreshes an existing row. Not "fetch on every open" — owner wants details stored. | owner 2026-12-05 |
| D6 | Cover | On lookup (and on fill, D13) the server downloads the largest of `snippet.thumbnails` maxres → standard → high → medium → default — only from `https://i.ytimg.com/`, ≤5 MB, `image/*`, 5 s timeout — and stores it in R2 at `youtube-covers/<videoId>-<fetchedAt epoch ms>.jpg`, saving `coverKey` (the previous key is deleted best-effort). A versioned key, because a fixed key leaves the CDN and the app's image cache showing the old cover after a refresh. A failed copy stores the row with `coverKey: null`; payloads expose `coverUrl` = the public URL or null. Not a frame picker — owner chose the creator's thumbnail. | owner 2026-12-05 · at lookup (assumed at spec) 2026-12-06 · key + limits auto (recommended) 2026-12-06, audit |
| D7 | Start time | The link's `t=`/`start=` (seconds, or `1m30s` form) becomes `startSeconds`; none → null. C-169 shows "Starts at m:ss" (h:mm:ss over an hour) under the channel line when set; the viewer passes it to the embed. `endSeconds` is kept as stored and never set by the editor. Not "ignore it" — respects the moment the leader copied. | owner 2026-12-06 |
| D8 | Remove video | Remove video clears the field and the preview and returns the editor to empty with Done off; it does not save — leaving keeps the saved video. Deleting the activity stays in the lesson's activity menu (existing confirm). | owner 2026-12-05 |
| D9 | New flow | The YouTube tile (in `ActivityNewContainer` and the editor's in-place grid) creates a `youtube` activity with the empty document (D11) on the lesson's draft and opens `youtube-editor` straight away; Back lands on the lesson editor's YouTube page. Leaving with no video keeps the empty activity, shown as the zero state. Not "open the zero state first" — matches write and poll. | (assumed at brainstorm) 2026-12-06, write D4 |
| D10 | Lesson page and thumbnail | The lesson editor's YouTube page and the rail thumbnail render `YoutubeActivityScreen`: the C-162 zero state (Logo--youtube, "New YouTube") while `youtubeVideoId` is empty, else C-167 with the stored cover URL, title and "channel · duration". The page draws its own ground and ignores the document's stored background. | owner 2026-12-05 |
| D11 | Document | Standard envelope (`schemaVersion:1, kind:'youtube', background:{color}, chrome:{topAction:'none'}, fallback:{title:'YouTube', body:<video title or "">}`) with `content` = `{type:'youtube', youtubeVideoId, startSeconds?, endSeconds?}`, unchanged schema. Empty YouTube = `youtubeVideoId: ""`. Activity `title` column = the video title (≤200, trimmed) once saved, "YouTube" while empty. No details in the document (D5's table holds them). | (assumed at spec) 2026-12-06 |
| D12 | Summary on payloads | Every serialized `youtube` activity carries `youtube: {videoId, title, channelTitle, durationSeconds, coverUrl, embeddable, privacyStatus} \| null` (`durationSeconds` and `coverUrl` nullable) — `null` when the ID is empty, has no acceptable cached row (D13: unavailable or not yet looked up), or the fill failed. Carried on draft GET, lesson-version GET, create, replace, reorder PATCH and the program-read lesson summaries (`lessonPayloads`), from one `YouTubeVideo` query per payload; not on enrollment `lessonSchedules[]` summaries (F10). | (assumed at spec) 2026-12-06 · nullability auto (recommended) 2026-12-06, audit |
| D13 | Fill on load | When a payload holds valid video IDs (D22) missing from `YouTubeVideo`, the server looks them up in one `videos.list` call (≤50 IDs, 3 s timeout for the call; covers copied after, D6) and stores a row per ID the API answered — accepted or not, with `unavailableReason` set per D2 for refused ones and for IDs the API did not return (`not_found`) — before answering. Refused rows serve `youtube: null`. On network failure or timeout nothing is stored, those answer `null`, and the IDs are not retried for 10 minutes in this process; concurrent fills of one ID share one call. Fill runs only outside transactions: create, replace and reorder attach summaries after `withDraftLock` returns; `createLesson` (in its transaction), program export and `programContentForAi` read the cache only. Without a Data API key it reads the cache only (D23). Not a backfill script — no deploy step (owner). | owner 2026-12-06 · mechanics (assumed at spec) · refined auto (recommended) 2026-12-06, audit |
| D14 | Leaving to YouTube | `ViewerYouTubeHost` keeps cancelling every navigation off the embed (logo, "Watch on YouTube", end suggestions); the embed passes `rel=0` so suggestions stay on the channel. Not "open YouTube" — members stay in the lesson. | owner 2026-12-06 |
| D15 | Publish check | `publishProgram` (and the `PATCH /programs/:id` `isPublished` false→true path, before it flips) returns 422 `YOUTUBE_INCOMPLETE` naming each lesson whose draft holds a `youtube` with an empty `youtubeVideoId`; body `{success:false, error:"Add a video to the YouTube activity in <title>[, <title>…].", code:"YOUTUBE_INCOMPLETE", lessons:[{lessonId,title}]}`. Reported after poll and write checks. Not "hide it" — matches write D11. | (assumed at brainstorm) 2026-12-06 · wording (assumed at spec) |
| D16 | Lookup endpoint | `POST /api/youtube/lookup` (requireAuth) body `{url, activityId}`; authorized by `resolveVersionAccess` on the activity's lesson version — the same check `PUT /content-activities/:id` uses (lesson-version.service.ts:49) — and 404 `NOT_FOUND` when the activity is missing, not `youtube`, or not the user's to edit. → 200 `{videoId, startSeconds, youtube:{…D12 summary}}`; 400 `INVALID_URL` when no ID parses; 422 per D2; 503 `YOUTUBE_LOOKUP_FAILED` on network/quota/missing key in production. Does not change the activity (Done saves it). Rate-limited 30/min per user (`keyGenerator` = user id, after requireAuth). The key is read from `YOUTUBE_API_KEY` server-side only, at call time. Not `{url}` alone — `canManageOrgContent` needs an org and a bare URL names none; tying the lookup to an editable activity also ties its quota spend to content the user can edit. | (assumed at spec) 2026-12-06 · auth superseded auto (recommended) 2026-12-06, audit |
| D17 | Hosting the YouTube page | `ActivitiesEditorScreen` shows `youtube` as a read-only page (:156). The iphone phase's first task sends ONE d2m handover request (`request_project_change`) for: (a) a `canvasContent:"youtube"` page slot `youtubePage` on `ActivitiesEditorScreen`, modelled on `writePage` (:462, :616, :881-885), with `youtube` added to `showsActivity`'s exclusion list (:674); (b) a `startsAt: String?` line on C-169 `VideoPreviewCard` and on `YoutubeEditorScreen.State` (D7); (c) `noticeTitle`/`noticeMessage` on `YoutubeEditorScreen.State`, defaulting to today's copy (D4). Containers never edit `MakeReadyUI/` in place. The editor's header, Done check and focus handling stay inside the built screen (hosted whole — no pinned header, no `onFocusChange`). | (assumed at spec) 2026-12-06, write D15 precedent · list completed auto (recommended) 2026-12-06, audit |
| D18 | Editor save | `YoutubeEditorContainer` saves `{youtubeVideoId, startSeconds}` via `ActivityActions.save` as the whole document (D11) plus the activity title, then pops to the YouTube page; failures surface the "Couldn't save video" banner (/ios-error-surface). Mirrors `WriteEditorContainer`; no lock (nothing members submit). | (assumed at spec) 2026-12-06 |
| D19 | Rail thumbnail | The rail chip of a `youtube` activity is the rendered page: `ActivityThumbnail` gains a `youtube` slide kind drawn as `YoutubeActivityScreen` (D10 mapping), with `renderVersion` 5 → 6. The cover fed into that render is `youtube.coverUrl`, else (summary or cover null) `https://img.youtube.com/vi/<id>/hqdefault.jpg`; the seed fetches it into `Ui2ImageCache` before rendering and skips (renders later) on failure. The thumbnail key includes the summary's `coverUrl` and `title`, so a row healed by fill on load re-renders. `StudyProgramHomeMapper.slideImage`'s hqdefault branch remains only for an empty render key. | (assumed at spec) 2026-12-06 · clarified auto (recommended) 2026-12-06, audit |
| D20 | Viewer | The activity viewer keeps playing `youtube` pages in `ViewerYouTubeHost` (inline, YouTube's controls, fullscreen on request, no autoplay); it already passes `startSeconds` (ActivityViewerContainer.swift:277 → ViewerYouTubeHost.swift:37). No layout change in this feature. | owner 2026-12-05 · no relayout (assumed at spec) |
| D21 | Fixtures | `server/fixtures/screens/youtube-activity.ts` and `youtube-editor.ts`: a lesson with one filled YouTube (BibleProject Genesis `GQI72THyO5I`, cached row + cover), one empty, one legacy ID-only (no cached row), one with `startSeconds: 90`, plus a cached refused row (`unavailableReason: 'private'`) for the can't-use walk item. Fixtures seed `YouTubeVideo` rows directly and upload the cover bytes (a bundled JPEG) to R2 through the `fixtures/images.ts` path (s3mock in the walk); `fixtures/wipe.ts` deletes fixture rows. No network in fixtures or tests. The existing uncached `G-2e9mMf7E8` fixture activities stay uncached (`youtube: null` without a key). | (assumed at spec) 2026-12-06 · refined auto (recommended) 2026-12-06, audit |
| D22 | Video ID format | A video ID is `^[A-Za-z0-9_-]{11}$`. The `youtube` content schema accepts `youtubeVideoId` matching `^([A-Za-z0-9_-]{11})?$` (empty = no video yet) on every write; `summariesFor` ignores IDs that don't match (answers `null`, no lookup). Not "any string" — a leader-set ID reaches the Data API `id=` list and the R2 key. | auto (recommended) 2026-12-06, audit |
| D23 | No Data API key | `YOUTUBE_API_KEY` is read at call time. Unset: fill on load reads the cache only; `POST /lookup` in production answers 503 `YOUTUBE_LOOKUP_FAILED`; outside production it answers from the cached row for that ID (200, or 422 with the row's `unavailableReason`) and 503 when none is cached. So tests, fixture resets and the agent walk (whose env carries no key) never reach the network, and the walk's pasted fixture link resolves. `.env.example` gains the key. | auto (recommended) 2026-12-06, audit |
| D24 | Reopening the editor | Opening `youtube-editor` on a saved video seeds the field with `https://youtu.be/<id>` (`?t=<startSeconds>` when set) and the status from the stored summary: `found` when `youtube` is set, else a lookup at once. Remove video and every re-seed re-key the screen (`.id(generation)`), because the built screen seeds its field once. | auto (recommended) 2026-12-06, audit |
| D25 | Lesson time | A `youtube` activity's `estimatedSeconds` stays null, as today (lesson-version.service.ts:197-201); the duration is not counted into lesson time in this feature. | auto (recommended) 2026-12-06, audit |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `POST /api/youtube/lookup` | server | iphone | leader session; `resolveVersionAccess` on the activity's version (D16) | `{url, activityId}` | 200 `{videoId, startSeconds\|null, youtube:{videoId,title,channelTitle,durationSeconds\|null,coverUrl\|null,embeddable,privacyStatus}}` | 400 INVALID_URL · 404 NOT_FOUND · 422 YOUTUBE_UNAVAILABLE `{reason}` · 503 YOUTUBE_LOOKUP_FAILED · 429 |
| `POST /api/lesson-versions/:id/activities` (kind `youtube`) | server | iphone | leader session | `{kind:'youtube', title, document}` per D11, may be empty; `youtubeVideoId` per D22 | 201 `{activity:{…, youtube}, media}` | 400 VALIDATION · 409 NOT_DRAFT · 404 |
| `PUT /api/content-activities/:id` (youtube) | server | iphone | leader session | `{title?, document}` per D11 | 200 `{activity:{…, youtube}, media}` | 400 VALIDATION · 409 NOT_DRAFT · 404 |
| `GET /api/lesson-versions/:id` · `GET /api/lessons/:id/draft` · `PATCH` reorder | server | iphone | leader session | — | activities[]; each `youtube` carries `youtube` (D12 shape or null; D13) | 404 |
| program read (`GET /api/programs/:id`, lessons[].activities[] summaries) | server | iphone (program-home rail, D19) | leader session | unchanged | each `youtube` summary adds `youtube` (D12) | unchanged |
| `POST /api/programs/:id/publish` · `PATCH /api/programs/:id` (`isPublished` false→true) | server | client leader-app publish toggle (existing error path, no code change), server tests | leader session | unchanged | unchanged | + 422 `YOUTUBE_INCOMPLETE` `{error, code, lessons:[{lessonId,title}]}` (D15) |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | YouTubeVideo (`videoId` string primary key — named for what it is, against the schema's usual `id`, as `AnalyticsRefreshState` precedes a string key; title, channelTitle, durationSeconds int?, embeddable bool, privacyStatus string, unavailableReason string?, coverKey string?, data Json, fetchedAt, createdAt, updatedAt) | `youtube_videos` | D5, D6, D13 · T1 | landed — migration 20261206040039_youtube_videos |
| SC2 | ADD | serialized ContentActivity and program-read summary `youtube` (D12) | lesson-version / activity / program responses | D12 · T5 (server), T8 (iphone `YouTubeSummary`) | landed (server) — 4cb16ef4 (no migration) |
| SC3 | ADD | `POST /api/youtube/lookup` | new route module `youtube.ts` mounted at `/api/youtube` | D16 · T3 | landed — cdce0030 (no migration) |
| SC4 | EDIT | publish validation `YOUTUBE_INCOMPLETE` | existing routes | D15 · T6 | landed — fc430d66 (no migration) |
| SC5 | EDIT | `ContentErrorCode` adds `YOUTUBE_INCOMPLETE`, `YOUTUBE_UNAVAILABLE`, `YOUTUBE_LOOKUP_FAILED`, `INVALID_URL` | content-errors.ts | D2, D15, D16 · T4 | landed — eb20f538 (no migration) |
| SC6 | EDIT | `youtube` content schema `youtubeVideoId` → `^([A-Za-z0-9_-]{11})?$` | activity create/replace validation (400 VALIDATION) | D22 · T4 | landed — eb20f538 (no migration) |

**Alignment (2026-12-06, `/builder:align`)** — every field the two screens render or persist, traced
server model → validation → wire → iPhone property:

| Design field (screen) | Server model / validation | Wire | iPhone property | Verdict |
|---|---|---|---|---|
| `url` (editor field) | not stored; parsed by `extractYouTubeVideoId` (watch, youtu.be, embed, v, shorts; `m.youtube.com/watch` already matches the watch pattern) | request `{url}` only | `YoutubeEditorScreen.State.link` (container-held) | ALIGNED (transient) |
| video ID | `document.content.youtubeVideoId` (activity-document.ts:186-192, passthrough) | `document` | `YouTubeContent.youtubeVideoId` | ALIGNED |
| start time | `content.startSeconds` | `document` | `YouTubeContent.startSeconds: Double?` | ALIGNED (`1m30s` parsing is MISSING in `extractStartTime` → T2) |
| end time | `content.endSeconds` | `document` | `YouTubeContent.endSeconds` | ALIGNED (never set, D7) |
| `title` (both screens) | none | none | `State.title` | MISSING → SC1 `title`, SC2 `youtube.title` |
| channel (`channel`; youtube-activity §5 calls it `authorName`) | none | none | `State.channel` | MISSING → SC1 `channelTitle`; wire `youtube.channelTitle` → Swift `YouTubeSummary.channelTitle` → screen `channel`: a layer rename, written here |
| `duration` | none | none | `State.duration: String` (preformatted, "" = none) | MISSING → SC1 `durationSeconds Int?`; iPhone formats m:ss / h:mm:ss, nil → "" |
| cover (`coverImage` / `cover`) | none (today a hot-linked YouTube URL) | none | `State.coverURL: String`, resolved through `Ui2ImageCache` | MISSING → SC1 `coverKey`, SC2 `youtube.coverUrl` (public R2 URL) |
| "Starts at m:ss" (C-169, D7) | `content.startSeconds` | `document` | no slot on `YoutubeEditorScreen.State` | DESIGN-ONLY until d2m adds it (D17, F5) |
| editor `status` (empty/checking/unusable/found) | lookup outcome: 200 / 400 / 422 `reason` / 503 | lookup response | `State.status` (container-derived) | ALIGNED by D3/D4: not persisted |
| embeddable · privacy · age rating · region | Data API `status`, `contentDetails` | `youtube.embeddable`, `youtube.privacyStatus` | `YouTubeSummary` (decoded, not rendered) | MISSING → SC1 typed columns + `data` |
| everything else the Data API returns (D5) | none | not on the wire | — | MISSING → SC1 `data Json` (server-only) |

No persisted state outside a field was found: the editor's link and status live only while the editor is
open (D8: leaving without Done keeps the saved video), and nothing else survives the app closing.

**Data plan:** additive — one new table, filled lazily (D13), no rewrite of any document; SC6 tightens validation for new writes only (existing documents are never re-validated on read; a replace of a row with a malformed ID is refused with 400 and the leader repastes); the
`youtube` content schema is unchanged. Migration generated by `npm run schema:diff` from
`server/schema/schema.yaml`, checked by `npm run schema:validate`, undone by dropping the table
(covers in R2 under `youtube-covers/` can be left or deleted). Env: `YOUTUBE_API_KEY` (already set
locally, staging and production).

## server

- `schema.yaml`: `YouTubeVideo` per SC1.
- `services/youtube.ts`: keep `extractYouTubeVideoId`; extend start-time parsing to `1m30s`;
  add `lookupVideos(ids)` (Data API `videos.list`, ≤50 IDs) and `acceptance(item)` (D2); cover copy
  via `uploadToR2` (D6); the oEmbed/scrape path stays only behind `/api/youtube/metadata`.
- New `services/youtube-video.service.ts`: `lookupByUrl(url)` (D16), `summariesFor(ids)` with fill on
  load (D12, D13). Thin `routes/youtube.ts` (`POST /lookup`), rate-limited.
- `lesson-version.service.ts` `payloadFor` and `program-lessons.service.ts` summaries: attach
  `youtube` beside write's `responseCount`, one query per payload.
- `program-publish.service.ts`: `YOUTUBE_INCOMPLETE` beside the poll/write checks.
- `content-errors.ts`: SC5. Fixtures per D21.

## iphone

- d2m first (D17): request the editor's `youtubePage` slot and C-169's start-time line.
- `ActivityNewContainer` and the editor's in-place grid: `unavailableTypes` becomes empty; `.youtube`
  → `selectYouTube()` creating kind `youtube`, title "YouTube", empty document (D11), retrying once
  on `notDraft` like `selectWrite`, then opening `.youtubeEditor(activityId:)` (D9).
- `ActivityEntry.isOpenable("youtube")` true; the lesson editor sets `canvasContent = "youtube"` and
  fills the slot with `YoutubeActivityScreen` (D10); `onEdit` pushes `UI2Destination.youtubeEditor`.
- `YoutubeEditorContainer` (new, D3, D4, D18, D24) follows `WriteEditorContainer`'s Model/mapper/save
  shape but hosts `YoutubeEditorScreen` whole (its own header and done check, D17); lookup through a new
  `YouTubeActions.lookup(url:activityId:)` using `api.requestWithStatus` so 400/422 `reason`/503 survive
  (debounced, cancels the in-flight call on edit, `Task.isCancelled` checked after the await).
- Models: `ContentActivity.youtube: YouTubeSummary?` and the program summary's; `YouTubeContent`
  unchanged.
- `ActivityThumbnail` + program-home rail per D19; viewer `rel=0` per D14 (start time already passes, D20).

## Testing

**server** — `youtube.test.ts`: every link shape and start-time form; acceptance for public,
unlisted, private, not embeddable, age-restricted; thumbnail size fallback. `youtube-video.service`
tests (Data API + R2 stubbed): lookup stores row + cover and refreshes on repeat; summaries read from
cache; fill on load batches missing IDs, stores them, and answers `null` on timeout. Lookup route
tests: 200, 400 INVALID_URL, 404 for another org's activity, 422 with each reason, 503 on API error, keyless non-production cache answer (D23); the limiter's 429 on its own small app (F13).
lesson-version request tests: create empty youtube; draft GET carries `youtube` (cached, null).
program-publish tests: empty youtube → 422 with lesson list (POST and PATCH toggle); filled → publishes.
`npm run schema:validate` with the migration.

**iphone** — XCTest: `YoutubeEditorContainer` state mapping (empty / checking / can't-use per reason
and failure / ready / legacy), Done enablement, Remove video; start-time formatting; content and title
from a lookup; `ActivityEntry.isOpenable("youtube")`; `YouTubeSummary` decoding incl. null.

**Cross-app walk (one):** leader on iPhone (Fixtures identity) opens the fixture lesson → New
activity → YouTube → lands on Edit YouTube → pastes `https://youtu.be/GQI72THyO5I?t=90` → sees
"Checking the video…" then "Video found", the Genesis cover, title, "BibleProject · 7:43" and "Starts
at 1:30" → Done → sees the lesson page cover, title and channel and the matching rail chip → reopens
it → Remove video → editor empty, Done off → Back → still the saved video → pastes a private or bogus
link in a new YouTube activity → sees "We couldn't find that video" with the orange field → Back →
zero state → opens the legacy fixture (`G-2e9mMf7E8`, uncached on purpose per D21) → in the keyless
walk env sees the thumbnail-fallback cover and the generic "YouTube video" title, with no channel or
duration line, on the page and its rail chip — D23 makes keyless fill on load cache-only. (Its filled
cover and title — fill on load against the real Data API — are owed to the human walk on the dev
stack, per F12. Playback is owed to the owner's phone: walks never play audio.)

**Human verification:** the same walk on the dev stack after `fixtures:` reset, plus tapping play in
the lesson viewer.

## Out of scope

- Transcripts and captions text (owner, notes D3).
- A watch-required option; tracking whether members watched.
- A cover frame picker; end time editing.
- Restyling the activity viewer's YouTube page; the member lesson player.
- Web client authoring of YouTube activities.

## Prototype

- **Ref:** `--ui2 youtube-activity, youtube-editor` (the manifest's `ui2:` key; not re-resolved).
- **Set:** screen `youtube-activity` (frames zero · filled · filled-no-duration · filled-cover-unresolved) and
  screen `youtube-editor` (empty · checking · cant-use · ready), both **built** (b66c4f71) at
  `iphone/MakeReadyUI/Screens/Activities/YoutubeActivityScreen.swift` and `YoutubeEditorScreen.swift`;
  their roll-call C-040, C-046 (`warning`), C-076, C-081, C-162, C-165, C-167, C-168, C-169, C-170 — all
  specced and built. 0 open questions on either screen. d2m flags `youtube-activity` `updateNeeded`
  (its Figma refs were re-added after the spec) — no content change found; not a build blocker.
- **Design vs SPEC, settled:** the screens' §5 say the cover is copied "on save"; D6 copies it at lookup
  (invisible to the leader). The editor's §3 `.found(VideoPreview)` is built as flat `title`/`channel`/
  `duration`/`coverURL` fields — the container fills them.
- **Frozen paths:** `iphone/MakeReadyUI/**` — changed only through d2m (D17).

## Replaced surfaces

| # | Surface (file:line) | REPLACES/ABSORBS/REUSES | Fingerprint |
|---|---|---|---|
| R1 | `ActivitiesEditorScreen.swift:156` read-only YouTube page | REPLACES (with the `youtubePage` slot, D17) | `canvasContent` youtube → read-only |
| R2 | `ActivityNewContainer.swift:27` `unavailableTypes` | REPLACES (tile enabled, D9) | `.youtube` in `unavailableTypes` |
| R3 | `StudyProgramHomeMapper.swift:91` hqdefault hot-link | ABSORBS (kept as the null fallback, D19) | `img.youtube.com/vi/…/hqdefault.jpg` |
| R4 | `ViewerYouTubeHost.swift` | REUSES (+ `rel=0`, start time) | navigation cancel on the embed |
| R5 | `EditYouTubeActivityPage.swift` (1.0 step model, via `EditDay.swift:186`, `EditEnrollmentDay.swift:503`) | not touched (F11) | title + URL + range slider |

**Adds (N#)** — what the design needs that the app lacks, each with its owner:

| # | Add | Disposition | App |
|---|---|---|---|
| N1 | Stored video details (title, channel, duration, status) per video | SPEC: SC1, T1, T5 | server |
| N2 | Our own copy of the cover in R2 | SPEC: D6, T2 | server |
| N3 | A link check that refuses unusable videos with a reason | SPEC: D2, SC3, T3 | server |
| N4 | The editor's link → check → preview flow and the lesson-page slot | SPEC: T9, T12 (d2m handover for the slot) | iphone |

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Fill on load (D13) puts a YouTube call on a payload's first load per new video ID — up to 3 s once. | Accepted: bounded by the timeout, batched, and once per video ever. |
| F2 | YouTube can change a cached video (made private, deleted) after lookup; D5 never refreshes on load. | Accepted for v1: the player shows YouTube's own "unavailable" message; re-pasting the link refreshes. |
| F3 | Data API quota is 10 000 units/day; lookup and fill cost 1 unit per call. | Accepted: rate limit (D16) caps abuse; far under quota at today's scale. |
| F4 | Released builds play an empty-ID draft as an empty embed (§Apps). | Accepted: drafts only, leaders on the new build. |
| F5 | C-169 has no start-time line yet (built before B14). | build-time — settled by the d2m task (D17). |
| F6 | The built `YoutubeActivityScreen` shows its zero state whenever `state.title` is empty (YoutubeActivityScreen.swift:23-25), but D10 keys the zero state on an empty `youtubeVideoId`. A saved video whose `youtube` summary is `null` (lookup failed, D12/D13) would render as "New YouTube". | build-time risk — settled by T9 (`YoutubeActivityMapper`): with a non-empty ID and `youtube` null, pass the activity's `title` column (else "YouTube video"), channel "", duration "" and the hqdefault URL as the cover. |
| F7 | D19 says `ActivityThumbnail.renderVersion` "bumps to 7"; the code is at 5 (ActivityThumbnail.swift:21). | build-time risk — settled by T10: bump by one, 5 → 6. The value matters only in that it changes. |
| F8 | D16 gates the lookup on `canManageOrgContent(userId, orgId, …)` (permission.ts:276), which needs an org, but the request carries only `{url}`. | Settled by D16: the body carries `activityId`, authorized by `resolveVersionAccess`. |
| F9 | `payloadFor` (lesson-version.service.ts:91) runs outside transactions, but the create/replace serializer `activityResult` (:205-208) and `reorderActivities` (:291-301) run inside `withDraftLock`'s transaction, and `lessonPayloads` runs inside `createLesson`'s (program-lessons.service.ts:260-279). Fill on load (D13) makes a network call of up to 3 s; inside an interactive transaction it holds the transaction open. | Settled by D13: summaries attach after the transaction; cache-only inside it (T5). |
| F10 | The enrollment `lessonSchedules[]` activity summary (enrollment-lessons.ts:41) is decoded by iPhone `LessonSchedule` (LessonModels.swift:72) but never drawn as a rail slide (`slideImage` callers: StudyProgramHomeMapper, ActivitiesEditorMapper, ActivityNewContainer only). | Accepted: no `youtube` on enrollment summaries in this feature. |
| F11 | The legacy 1.0 `EditYouTubeActivityPage` (title + URL + range slider) is still reachable from `EditDay.swift:186` and `EditEnrollmentDay.swift:503`. | Out of scope: the old step-model pages are not this feature's surface; left as they are (§Replaced surfaces). |
| F12 | contract: the agent walk env carries no `YOUTUBE_API_KEY` (`.claude/builder.md` `agent_walk.env`) and must never read `server/.env`, so live lookups there would all 503. | Settled by D23 (keyless non-production lookup answers from the cache) + D21 (fixture rows and cover in s3mock). Real Data API lookups are owed to the human walk on the dev stack. |
| F13 | Every existing limiter skips under `NODE_ENV=test` and keys per IP (analytics.ts:46-63, users.ts:31-60), so a 429 route test cannot pass against the app. | T3: export the lookup limiter and test it on a small express app with the skip off. |
| F14 | Two lookups of one new ID race on the `YouTubeVideo` primary key. | T2/T5: upsert; on Prisma `P2002` fall back to update. |
| F15 | Memberwise copies that would drop `youtube`: `AppState.refreshLessonSummary` (AppState.swift:747), `ActivityActions.moved(to:)` (ActivityActions.swift:226), `ActivitiesEditorMapper.slideSummaries` (:259). | T8 updates all three. |
| F16 | The lesson editor routes youtube nowhere: `CanvasContent` (ActivitiesEditorContainer.swift:1090-1105), `openingContent` (:501-505), `open(_:)` (:1148-1154) and the `screenState` switch (:329-337) have no youtube case, so once `isOpenable("youtube")` is true a tapped slide lands on Load-failed. The in-place grid's allow-list is `pickType` :1574-1577. | T9 adds the youtube case to each, plus `ActivitiesEditorMapper.isYouTube`. |
| F17 | No `ActivityDocument.youtube(...)` builder exists (poll/write at ActivityDocument.swift:474,495); D7 keeps `endSeconds`. | T9: build the saved document from the previous one via `updating` (:465), or a new builder that takes the previous `endSeconds`. |
| F18 | Tests asserting today's behaviour will change: ActivityNewContainerTests.swift:19, ActivityEntryTests.swift:20,42,62, StudyProgramHomeMapperTests.swift:79, ActivitiesEditorMapperTests.swift:152, ViewerYouTubeHostTests.swift:19. New Swift files are registered in `project.pbxproj` by hand. | Carried onto the T8–T11 tasks. |
| F19 | Programs created already published swallow `publishProgram`'s error (programs.ts:217-222), so a template with an empty YouTube is silently left unpublished. | Accepted: existing behaviour for poll/write too. |
| F20 | `assertPublishable` loads only `kind in ['poll','write']` (program-publish.service.ts:68); the PATCH toggle calls the same function (programs.ts:753). | T6 adds `'youtube'` and throws `YOUTUBE_INCOMPLETE` after `WRITE_INCOMPLETE` (:84), before `POLL_LOCKED`. |
| F21 | Pass 2 (contract changes): SC6's pattern also binds program import and any `checkedDocument` write of an old document; existing `youtube` IDs come from `scripts/content-convert.ts:464` (extracted 11-char IDs) and fixtures (`G-2e9mMf7E8`, `GQI72THyO5I`). The lookup's only consumer (iphone) always has an `activityId` (D9 creates first). | build-time risk — settled by T4: its test asserts every fixture ID matches, and the task greps the dev DB's `youtube` documents for non-matching IDs before tightening (none expected). |
| B0 | contract sweep READY · design items 7–10 READY (both screens built, 0 open questions; item 8's render diff not re-run here — d2m captured both at b66c4f71) · obligations exit 0 | audit exit |
| R1 | repoint (iphone): read-only YouTube page ← ActivitiesEditorScreen.swift:156,674 (d2m, D17); ActivitiesEditorContainer.swift:329-337,501-505,1090-1105 | builder:plan's repoint phase (T9, T12) |
| R2 | repoint (iphone): `unavailableTypes` ← ActivityNewContainer.swift:27; ActivitiesEditorContainer.swift:356 | T9 |
| R3 | repoint (iphone): hqdefault hot-link ← StudyProgramHomeMapper.swift:91 (kept as fallback, D19) | T10 |
| T1 | server: `YouTubeVideo` model in `schema/schema.yaml` + generated Atlas migration (SC1) | blocking |
| T2 | server: `services/youtube.ts` — `1m30s`/`1h2m3s` start-time parsing, `lookupVideos(ids)` (Data API `videos.list`, ≤50 IDs, `YOUTUBE_API_KEY`), `acceptance(item)` (D2), largest-thumbnail pick and R2 copy to `youtube-covers/<id>.jpg` (D6) | blocking |
| T3 | server: `services/youtube-video.service.ts` `lookupByUrl(userId, url, activityId)` + `routes/youtube.ts` `POST /lookup` mounted at `/api/youtube`, exported per-user limiter (F13), auth per D16, keyless mode per D23 (SC3) | blocking |
| T4 | server: `content-errors.ts` codes (SC5); `youtube` content schema ID pattern (SC6, D22) | blocking |
| T5 | server: `summariesFor(ids)` with fill on load (D12, D13); `serializeContentActivity` and `serializeActivitySummary` take an optional `youtube` and attach it on `kind === 'youtube'`; `payloadFor` and `lessonPayloads` (program read) load summaries once per payload, outside any transaction (F9) (SC2) | blocking |
| T6 | server: `program-publish.service.ts` `YOUTUBE_INCOMPLETE` after `WRITE_INCOMPLETE` (SC4, D15) | blocking |
| T7 | server: fixtures `screens/youtube-activity.ts` + `youtube-editor.ts` seeding `YouTubeVideo` rows (D21) | trailing |
| T8 | iphone: `YouTubeSummary` model; `ContentActivity.youtube` and `ActivitySummary.youtube` (optional, synthesized Codable); `youtube` copied in every memberwise copy (F15) | blocking |
| T9 | iphone: `YouTubeActions.lookup(url:)`; `YoutubeEditorContainer` (D3, D4, D18); the lesson editor's YouTube page mapping (D10, F6) incl. prefetching the cover into `Ui2ImageCache` via `UI2ImageLoader.seed`; editor routing (F16); document build (F17); reopen (D24); New-activity tile in both grids (D9) | blocking |
| T10 | iphone: `ActivityThumbnail` youtube slide + `renderVersion` 5 → 6 (F7); `StudyProgramHomeMapper.slideImage` uses `youtube.coverUrl`, hqdefault fallback (D19) | trailing |
| T11 | iphone: `ViewerYouTubeHost` `rel=0` (D14) | trailing |
| T12 | iphone: one d2m handover request — D17 (a) slot, (b) `startsAt`, (c) notice copy (F5) | blocking |
| L1 | lesson for §Standing traps: The fixtures seed rows (e.g. YouTube video `GQI72THyO5I`) into the shared server test database, so a server test that creates a row with a fixed unique key must use its own key or delete the fixture row first, or the merge tier goes red on a unique-constraint error (youtube-activity, 2026-12-06) | proposed |

## Fixes

- [x] server: cross-app walk, last step (legacy fixture `G-2e9mMf7E8`) — expected its cover and title filled, saw the thumbnail-fallback cover with the generic "YouTube video" title and no channel/duration line, on the iPhone page and the program-home rail chip (agent walk round 1). Ruling (agent, round 1): the spec contradicts itself here — D21 keeps that ID uncached on purpose and D23 makes keyless fill on load cache-only, so no keyless env can fill it. The fix is to amend SPEC §Testing's cross-app walk: in the keyless walk env the legacy fixture shows the thumbnail-fallback cover and the generic title, and the filled title (fill on load against the real Data API) is owed to the human walk on the dev stack, as F12 already says. No code change and no new fixture row (a cached row would break D21's uncached-legacy case). Then re-walk only E2's last step. Done: §Testing's cross-app walk amended (no code change).
