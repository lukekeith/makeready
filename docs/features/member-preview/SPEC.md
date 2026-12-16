# member-preview — spec
> lg · no ticket

## Idea

**Why.** A leader can't see a lesson the way a member will. The only preview today is the calendar's,
in the native viewer, whose text metrics, line breaks and page heights already differ from what a
browser draws (`docs/features/activity-viewer/07-schema-gaps.md` S11). This child of the
member-experience program (`docs/features/member-experience/PROGRAM.md`) builds the member lesson
viewer as the new web app and puts that viewer in front of leaders, inside the iPhone app.

**What success looks like.** On a Local build, a leader taps **Preview lesson** in a lesson's chevron
menu and plays the lesson (its draft, if one exists) in the member web viewer itself: the cover first,
then every page, themed, with its drawings, exactly as a member's phone browser will draw it, and
nothing they do is saved. A change to the viewer reaches the preview without an App Store release.

**In your words.**
- "rendered exactly the same as the member experience in the web app" → D9, D12
- "the lesson preview should be on the chevron action menu for the lesson with an eye icon" → D1 (P16)
- "build the member lesson experience fresh with a new architecture that will serve as the core for the new member experience" → D1 (P1, P12, P13)
- "We are not launching it anywhere, we will run it locally until it's fully done, then we will replace app.makeready.org with it" → D4

**The concept.** One renderer. The leader's preview is the member web viewer in a `WKWebView`,
reached through a short-lived read-only token, so "identical" holds by construction
(`docs/features/activity-viewer/09-member-web-build.md` §2). The editor keeps its native canvas.

```mermaid
flowchart LR
  P[iPhone · Preview lesson] -- C1/C2 token --> S[server]
  P -- loads C6 /preview/:token --> W[packages/web viewer]
  W -- C3 payload · C4 captions --> S
  W -- C5 catalogue --> S
  P -- C5 catalogue (editor + native viewer) --> S
  W --- VC[packages/viewer-core · engine, vectors, render fixtures]
  S --- D[packages/document · the document schema]
```

**How it fits today.** The program home's lesson chevron menu offers Add activity · Edit lesson ·
Delete lesson[^1]; the calendar's lesson menu has a Preview row that pushes the native viewer[^2].
`GET /api/lessons/:id/draft` creates a draft when none exists[^3], so a preview must not use it.
`POST /api/preview-token` never expires and no build since 2026-10-25 calls it[^4]. Since this program was cut, covers,
text and Bible themes and line art shipped: every lesson opens with a cover (lesson-covers-everywhere,
2026-12-14), and theme and cover-design recipes live in Swift catalogues with hand-mirrored
TypeScript copies whose ids alone are checked[^5]. The viewer engine is Swift with 36 shared
vectors[^6]; there is no TypeScript engine and no web app. Design tokens come from d2m's register,
which writes only `Tokens.swift`[^7]. The API image builds with `packages/server` as its context[^8].

**Approaches considered.** Chosen: the web viewer inside a web view (P3). Rejected: keeping the native
viewer and chasing parity (every block and animation built twice and compared by eye); native viewer
with shared render fixtures as the preview (close on layout, never on motion or fonts). The split into
theme-catalogue then member-preview was offered at sizing and declined: one spec, one walk.

[^1]: `packages/iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:549-550`
[^2]: `packages/iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift:8`
[^3]: `packages/server/src/services/lesson-version.service.ts:166`
[^4]: `packages/server/src/routes/programs.ts:84-121`; its last callers, `EditDay.swift:1374` and `ReadActivityPreviewModal.swift:118`, left every Sources phase on 2026-10-25 (`7ddfe30f`)
[^5]: `packages/server/fixtures/themes.ts:1-8,108,298`; `packages/server/src/services/lesson-cover-document.ts:4,26`
[^6]: `packages/iphone/MakeReady/UI2/Viewer/viewer-engine-vectors.json`
[^7]: `packages/iphone/MakeReadyUI/Tokens.swift:1-8`
[^8]: `packages/server/Dockerfile:3-24`; `.github/workflows/build-api-image.yml`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Preview tokens (C1, C2), the preview payload (C3), captions (C4), the served design catalogue (C5); the document schema moves to `packages/document`, which the server phase owns (D46); the old preview-token route goes; the API image and the dev image build from the repo root | §server |
| iphone | ✅ | Preview lesson in the chevron menu; both Preview rows open the web viewer on Local; a web-view host pushed as a `UI2Destination`; the editor and native viewer read the served catalogue with the built-in one as fallback (d2m handover changes, D11); the native viewer's text measurement and the long-page bounce; the vectors read from `packages/viewer-core` | §iphone |
| web | ✅ | New: `packages/web` (the viewer) and `packages/viewer-core` (engine, vectors, render fixtures), which the web phase owns (D46) | §web |

**Sequencing:** contract settled → **server** (with `packages/document`) verifies → contract freezes →
**web**: `packages/viewer-core` first (engine; the vectors *copied* there with the bounce rows added
only to that copy; `render-fixtures.json`) → **iphone** (repoints its tests at viewer-core's files and
deletes its own copy, the bounce, the catalogue, the Preview rows, the host) and **web**'s viewer pages,
which wait for d2m's token output (D14) and the owner's config additions (F10) → the cross-app walk. No
task moves a file out of another app's tree while that app's suite still reads it (F13).

**Backward compatibility:** a released iPhone build calls nothing that changes. `POST /api/preview-token`
is removed: no build since 2026-10-25 calls it, and older builds catch the failure and load their page
without a token. Released builds don't read the catalogue: a theme added on the server
draws plainly there until they update (D11). The native viewer on Staging and Production changes only
in new builds (bounce, text measurement).

**Blast radius:** the editor's theme and cover pickers (now served); the server fixtures (read the
catalogue file); the API's Docker build, `Dockerfile.dev`, Compose and CI context; the root workspaces
and lockfile (every root `npm ci` now installs the web toolchain); `.claude/builder.md` (a `web` app; F10).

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
| D1 | Program decisions | P1–P16 of `docs/features/member-experience/PROGRAM.md` bind this child as written. Implemented here: P3 (preview through a token in a `WKWebView`), P4 (one payload), P5 (TypeScript engine passing the vectors; the bounce, vectors first), P6 (short browsers), P12 (React + MobX + Vite; the shared Zod schema), P13 (`packages/web`), P14 (`muted` flag), P15 (iOS Safari and Android Chrome, last two majors; 440-wide stage centred), P16 (Preview lesson first in the chevron menu, eye glyph; the calendar row kept). This child's changes to the native viewer (D11, D12, the bounce) are maintenance P3 allows: no page kind is added to it | owner 2026-12-11/12 (PROGRAM); P3 note audit 2026-12-16 |
| D2 | What the chevron Preview shows | The lesson's program draft (`enrollmentId: null, status: DRAFT`) when one exists, else its latest published program version (`enrollmentId: null, status: PUBLISHED`, highest `number`). Neither → C1 404 `NO_VERSION`, and the iPhone hides the row (D33). No preview path ever creates a draft. Rejected: `GET /api/lessons/:id/draft` (creates one as a side effect) | (assumed at brainstorm) 2026-12-12; version rules audit 2026-12-16 |
| D3 | Where a preview ends | A plain end page: lesson title, "End of lesson", Close. No streak or up-next (member-lesson's). Rejected: the completion page (no member in a preview) | (assumed at brainstorm) 2026-12-12 |
| D4 | Where the web app runs | Locally only, from the owner's Mac, until the whole member experience is done; then it replaces what `app.makeready.org` serves. No temporary host, no Railway service. Rejected: a temporary subdomain (the owner won't put a partial member experience in front of anyone) | owner 2026-12-12 |
| D5 | No connection or a failed load | The iPhone shows a native message with Retry and Close over the web view. No fallback to the native viewer. Rejected: falling back (it shows what members won't see) | owner 2026-12-12 |
| D6 | Captions | In this child. The server serves a video's captions from its stored transcript segments (C4); a video page's ⋯ menu offers Captions On/Off; a video with no transcript has no captions item. Rejected: deferring to member-lesson (a video page without its captions isn't what a member will see) | owner 2026-12-12 |
| D7 | Preview height | Opens at browser height (the stage inset by a phone browser's bars), with a Full screen / In browser toggle in the viewer. Rejected: full screen by default (members see the page inside a browser, shorter than the app); browser height only (leaders also want to check the composition at full height) | owner 2026-12-12 |
| D8 | Preview in released environments | Both Preview rows (program-home chevron, calendar menu) open the web viewer when the app's environment is Local, the native viewer on Staging and Production. One per-environment flag in `Configuration.swift` (Local on, Staging and Production off) is the switch; it is flipped for a released environment in the iPhone release that ships with the member app's launch (D4), since the app has no remote config (D32). Off Local, the chevron row opens the native viewer on `draftVersionId ?? publishedVersionId`, never creating a draft. Rejected: Local only, released builds unchanged (leaders wait for the chevron row); web everywhere (released builds lose a working preview) | owner 2026-12-12; switch mechanism audit 2026-12-16 (D32) |
| D9 | Covers, themes and line art | The web viewer renders, in this child: cover pages with their designs and drawings; text-theme decorations, italic, case and line height on text pages; Bible-theme flow styling (verse styles, reference placements, decorations, quotes, drop cap); line art on text, cover and Bible flow pages, including a theme's default drawing when the page carries none. Rejected: covers now and themes later (themed pages unstyled meanwhile); all later (a fallback card as every lesson's first page) | owner 2026-12-16 |
| D10 | Where theme and cover recipes live | The server serves one design catalogue (C5) holding every text theme, Bible theme and cover design the renderers need, including each theme's default drawing. The web viewer and the iPhone app both read it. Decoration shapes stay code on each platform; the catalogue carries their parameters. A new **text or Bible** theme built from existing shapes ships by deploying the API; a cover design is one of the 24 layouts each renderer has in code, so the catalogue serves only their parameters and a new layout still needs releases. This supersedes bible-themes D7 (the app owned the Bible theme list). Rejected: a shared data file pinned by a Swift test (no release-free themes); a TypeScript copy with a drift test (two definitions, parsing Swift) | owner 2026-12-16; cover limit and bible-themes D7 audit 2026-12-16 |
| D11 | The iPhone's move to the served catalogue | In this child, the editor's pickers and renderers and the native viewer read the served catalogue, cached in `AppState` and on disk; the built-in Swift catalogue stays as the offline and first-launch fallback. d2m-built views change through `request_project_change` (handover): `TextTheme.swift` (C-175, made decodable, its id-keyed `textCase`, `lineHeight` and default `lineArt` turned into data), `CoverPage.swift` (C-173, the design passed in instead of read through `CoverDesign.of`), `ActivityCanvas.swift`, `CoverEditorScreen.swift`, `ActivitiesEditorScreen.swift`, `FlowThemeStyle.swift`. The catalogue lives in `AppState.designCatalogue`, following `AppState.lineArt`. A served entry carrying a value this build cannot draw — a decoration kind, verse style, cite placement, background kind or line-art key it doesn't know — is left out of its pickers; a page already carrying it draws its stored styles without that element; an unknown cover id draws as `middle` (today's behaviour) | (assumed at brainstorm) 2026-12-16; file list and unknown values audit 2026-12-16 |
| D12 | Text metrics, defined once | The definition is how the iPhone editor canvas (C-092) lays text today: line spacing between lines only, none above a block's first line or below its last; no tracking (the canvas applies none); a stored `lineHeight` on an unthemed canvas text object is ignored, as the native viewer does. The first web task writes it in CSS terms into `02-content-schema.md` §4 and marks `07` S11's line-box recommendation superseded. The web trims block-edge leading to match. The native viewer's canvas measurement (`ActivityViewerMapper.textHeight`, `.usesFontLeading`) is changed to the canvas's; the flow path (`BibleScripture`) already matches; the d2m player's height seed is left alone (it re-measures what it drew). `render-fixtures.json` (documents with expected page height and line count at widths 375, 393 and 440) is passed by both renderers: line counts exact, heights within 1 canvas unit. Settled before the first web renderer is written. Rejected: CSS line boxes with the iPhone adapting (existing lessons shift by half a line gap per block; released builds draw the old way) | owner 2026-12-16; measurement paths audit 2026-12-16 |
| D13 | Design tokens on the web | d2m writes a CSS custom-properties file to `packages/web/src/styles/tokens.css` from its token register, in the same step that writes `Tokens.swift`. `docs/ui2/design-system/tokens.md`'s Web mapping column names those properties. Rejected: a repo `tokens:sync` script (needs d2m running, manual); parsing `Tokens.swift` (brittle) | owner 2026-12-16 |
| D14 | When d2m's token output is built | In the d2m project, by the owner or a d2m session, before the web viewer-page phase starts. The server phase, `packages/document` and `packages/viewer-core` proceed meanwhile. No interim tokens file. Rejected: a snapshot replaced later (a drift window); doing it inside this build (two repos, one walk) | owner 2026-12-16 |
| D15 | The preview token | A signed, stateless token (HMAC-SHA256 over the lesson version id, the user id, the scheduled lesson id or none, and an expiry), valid 15 minutes, read-only. Issued only to a user who may read that lesson today: C1 through `resolveLessonAccess`, C2 through D26's rule; anyone else gets 404 `NOT_FOUND` (the house's no-access answer). On every C3 and C4 read the server checks the signature first in constant time (`timingSafeEqual`; forged → 401 whatever the expiry), then the expiry (410), then re-runs the same access rule and that the lesson and version still exist (404 `PREVIEW_GONE`). It is the only credential `GET /api/preview/*` accepts; no session is read there. Secret: D30. Rejected: a stored token table (nothing to revoke within 15 minutes); the old never-expiring token; `canManageOrgContent` alone (locks out group leaders who preview another organisation's program natively today) | (assumed at spec) 2026-12-16; access rule audit 2026-12-16 |
| D16 | Two token endpoints | C1 takes a lesson (the chevron row; resolves D2); C2 takes a **scheduled lesson** (the calendar row; resolves its `currentVersionId` and carries its `scheduledDate` into the token; a scheduled lesson with `removedAt` set is 404 `NOT_FOUND`, so the cover's date line matches the native viewer). Both return the same body. Rejected: one endpoint with alternative bodies (two shapes in one validator); C2 by version id (a version is scheduled in many groups, so the date is lost) | (assumed at spec) 2026-12-16; C2 input audit 2026-12-16 |
| D17 | The preview payload | `07` S1's member-read shape with `preview: true`, `progress: { lesson: null, activities: {} }`, `responses: {}`, `next: null`, `streak: null`. Each video's `media` entry carries `captionsUrl` when a transcript exists. Pinned field lists: D28. member-lesson returns the same shape for members (P4) | (assumed at spec) 2026-12-16 |
| D18 | Captions format | WebVTT built from `Video.transcriptSegments` (`{ text, startMs, endMs }`), one cue per segment, served by C4 only for a `videoId` among the token version's `documentMediaRefs` whose `transcriptStatus` is `ready` (else 404 `NO_TRANSCRIPT`). Malformed segments are skipped, `-->` in text escaped, blank lines collapsed. No stored captions file | (assumed at spec) 2026-12-16; tenancy and parsing audit 2026-12-16 |
| D19 | The catalogue's source and cache | One committed JSON file, `packages/server/data/design-catalogue.json`, ported once from `TextTheme.swift`, `BibleThemeCatalog.swift` and `CoverPage.swift`, validated by a Zod schema in a Vitest test (the gate) and read lazily on first request like `readLibraryFile` (`services/line-art.ts:50-69`); a file failing validation at runtime makes C5 return 503, never stops the API. ETag = sha256 of the file, computed once. Each theme's and design's default drawing is embedded in full (`artKey`, `kind`, `w`, `h`, `strokes[]`, `color`, `tones`, `x`, `y`, `width`, `rotation`), its quote box frozen as numbers at port time, because the line-art route needs a session. Text-theme behaviour keyed on the id in Swift (`textCase`, `lineHeight`) becomes fields. A Swift-to-JSON id drift test (today's `fixtures/__tests__/themes.test.ts`) stays while the built-in Swift catalogue is the fallback. `fixtures/themes.ts` and `COVER_DESIGNS` read the file instead of their copies | (assumed at spec) 2026-12-16; loading and drawings audit 2026-12-16 |
| D20 | Shared packages | `packages/document`: the lesson document's Zod schema and types, moved from `packages/server/src/services/activity-document.ts`, imported by the server and the web app. `packages/viewer-core`: the TypeScript engine (no React, no MobX), with `viewer-engine-vectors.json` copied there (the bounce rows added to that copy) and `render-fixtures.json` authored there; the iPhone phase makes its test target read both through `#filePath` (the `FlowContentTests.swift:43-46` precedent), deletes its own copy and drops it from the Resources of MakeReady, MakeReadyCapture and MakeReadyCaptureTests. Contents of `packages/document`: D46. Workspaces: `packages/server`, `packages/web`, `packages/document`, `packages/viewer-core` | (assumed at spec) 2026-12-16 |
| D21 | The API image's build context | `build-api-image.yml` (context `.`, `file: packages/server/Dockerfile`) and Compose (`Dockerfile.dev`, context `.`, plus a `./packages/document` bind mount) build from the repo root. Both Dockerfiles install from the root `package-lock.json` (`npm ci -w packages/server -w packages/document`) and build `packages/document` before the server; every `COPY` is rewritten for the root context. A root `.dockerignore` (`packages/iphone`, `packages/web`, `packages/viewer-core`, `docs`, `node_modules`) replaces `packages/server/.dockerignore`. The workflow's `paths:` gain `packages/document/**`, `package-lock.json` and `.dockerignore` | (assumed at spec) 2026-12-16; dev image and paths audit 2026-12-16 |
| D22 | Reaching the web app on Local | **Superseded 2026-12-16 (audit) by D31**: a fixed `MEMBER_APP_URL` goes stale when the Mac's IP drifts and can't serve a phone and a simulator at once; development CORS already allows every origin. Was: the server builds the URL from `MEMBER_APP_URL`; dev-only CORS for `/api/preview/*` | (assumed at spec) 2026-12-16 |
| D23 | Web view ↔ app | The page posts `{ type: "close" }` or `{ type: "expired" }` (C3 answered 410) to `window.webkit.messageHandlers.lessonPreview`; the app keeps its own Close control, always shown. The app adds `?muted=1` when launched with `-previewMuted YES` (D34). No other messages | (assumed at spec) 2026-12-16; expired message audit 2026-12-16 |
| D24 | The old route | `POST /api/preview-token` is removed with its now-unused `crypto` import (`routes/programs.ts:1`). No build since 2026-10-25 calls it. The `PreviewToken` and `PreviewState` tables stay (no schema change here; their drop is later cleanup) | (assumed at spec) 2026-12-16 |
| D25 | Builder's `web` app | `.claude/builder.md` gains `web` (`packages/web/`, consumer, `commit: auto`) at spec time so the plan can gate it. **Amended 2026-12-16 (audit):** its suites, checks and walk-env additions are a config change, which is the owner's (the fleet reads the main checkout's config and parks a branch that edits it): F10 carries the exact additions; the web phase starts only once they are on the target branch, and the build parks as a human step at that phase's start otherwise | (assumed at spec) 2026-12-16; amended audit 2026-12-16 |
| D26 | Who may preview a scheduled lesson (C2) | The user manages the scheduled lesson's enrollment (`enrollmentManageFilter`) or passes `canManageOrgContent` for the program's organisation; anyone else 404 `NOT_FOUND`. The same rule re-runs on each C3/C4 read of a C2 token. Rejected: `resolveVersionAccess` on the version alone (a scheduled lesson id is adversarial: it would expose another group's date) | auto (recommended) 2026-12-16 |
| D27 | Error codes | Every C1–C5 error goes through `sendContentError` as `{ success: false, error, code }` with uppercase codes: `NOT_FOUND`, `NO_VERSION`, `PREVIEW_INVALID` (401), `PREVIEW_EXPIRED` (410), `PREVIEW_GONE` (404: lesson or version deleted, or access lost, since issue), `NO_TRANSCRIPT` (404), `PREVIEW_UNAVAILABLE` (503: no secret in production, or no member-app URL). Rejected: the lowercase codes first written (no other `ContentError` uses them) | auto (recommended) 2026-12-16 |
| D28 | C3's pinned fields | `lesson`: `{ id, title, dayNumber (= Lesson.position; null when a scheduled lesson has no `lessonId`), scheduledDate (C2 only, else null), estimatedSeconds }`, no `presentation` (lesson-richness). `activities[]`: `{ activityKey, position, kind, title, document, youtube }`, never `responseCount`, `id` or `lessonVersionId`. `media`: keyed by media id and also by `videoId` (as `buildMediaMap` does), each `{ url, width, height, kind, posterUrl, durationSeconds, ready, playbackUrl (only when the video's status is `ready`), captionsUrl (D18) }`, never `uploaderName`. No image variants in this child (`07` S8 stays with member-lesson); the web uses `url`. A null `scheduledDate` draws the cover's date line from today in the device's time zone, as the native viewer does. Rejected: reusing `payloadFor` unfiltered (leaks member answer counts and an uploader's name to a token holder) | auto (recommended) 2026-12-16 |
| D29 | Bible pages still stored as canvas | C3 converts any canvas Bible document with `canvasBibleToFlow` before sending, whatever `BIBLE_FLOW_CONVERT_ON_WRITE` says; the web draws Bible pages as flow only. Rejected: relying on the write-time conversion (it is behind a flag) | auto (recommended) 2026-12-16 |
| D30 | The token secret | `PREVIEW_TOKEN_SECRET`. Required when `NODE_ENV=production` (unset → C1/C2 503 `PREVIEW_UNAVAILABLE`); in development and test, unset falls back to a fixed development secret, so the dev stack, the verifier and the walk need no new setting. Listed in `.env.example` and `scripts/builder-verify.mjs`'s `safeEnv`. Rejected: `SESSION_SECRET` (falls back to a public literal); required everywhere (a config change to every env for no gain on a laptop) | auto (recommended) 2026-12-16 |
| D31 | Reaching the web app on Local (supersedes D22) | In development the server builds C1/C2's `url` from the request's `Host` hostname plus `MEMBER_APP_PORT` (default 5180), so the phone (LAN IP) and the simulator (127.0.0.1) both get a reachable URL. Outside development it uses `MEMBER_APP_URL`; unset → 503 `PREVIEW_UNAVAILABLE`, never a relative or null URL. The Vite dev server listens on all interfaces and proxies `/api` to `MEMBER_API_TARGET` (default `http://localhost:3010`), so C3, C4 and C5 are same-origin: no CORS or helmet change. Compose and `.env.example` gain `MEMBER_APP_PORT`. Rejected: a fixed `MEMBER_APP_URL` on Local (stale on every IP change) | auto (recommended) 2026-12-16 |
| D32 | How D8's switch reaches released builds | A static flag per environment in `Configuration.swift`; flipping Staging or Production needs an iPhone release, made with the member app's launch. Rejected: a server-driven flag (no remote config exists, and adding one widens this child) | auto (recommended) 2026-12-16 |
| D33 | iPhone flow and errors | A new `LessonPreviewActions` calls C1/C2; no container calls the API. The host is pushed first, then fetches the token and loads the page, so a token error (403/404/503), a network error and a page-load failure all show the same in-host message with Retry and the host's Close; 401 follows the app's existing sign-out. The token is never stored in `AppState`. The chevron row is hidden when the lesson has neither `draftVersionId` nor `publishedVersionId`. Rejected: a banner without opening the host (two error surfaces for one action) | auto (recommended) 2026-12-16 |
| D34 | Sound in the web view | `allowsInlineMediaPlayback` on; playback needs a tap (WKWebView's default), as in Safari. Launched with `-previewMuted YES` (UserDefaults `previewMuted`), the host appends `?muted=1`; every automated walk passes it. Rejected: no-gesture autoplay (Safari doesn't, so it wouldn't be what members see) | auto (recommended) 2026-12-16 |
| D35 | A token that expires while open | The web fetches every video's captions when the preview opens (blob URLs), so a late Captions On never hits C4. A 410 from C3 makes the page post `{ type: "expired" }`; the host then, and on web-content-process termination, mints a new token through the same C1/C2 and reloads. Rejected: a 60-minute token (only moves the edge) | auto (recommended) 2026-12-16 |
| D36 | The catalogue's disk cache | Its own file beside the state cache, keyed by environment and C5's `version`, never inside `PersistedState` (a catalogue shape change must not discard the entity cache). Rejected: a `PersistedState` field (bumping `currentSchemaVersion` wipes everything) | auto (recommended) 2026-12-16 |
| D37 | Theme lookup on the web | A text or Bible page's envelope `theme.id` is looked up in `textThemes` or `bibleThemes` by the page's kind; a cover's `content.theme` in `coverDesigns`. An unknown id, or a value the web build can't draw, renders as on the iPhone (D11): stored styles without the element; an unknown cover id as `middle` | auto (recommended) 2026-12-16 |
| D38 | "In browser" height (D7) | A WKWebView has no browser bars, so the inset is a constant per stage width in `packages/viewer-core`: iOS Safari's visible viewport with its compact tab bar, measured by the first viewer-page task in the iOS simulator's Safari at widths 375, 393 and 440 and recorded with how it was measured. The toggle renders only when `preview: true` | auto (recommended) 2026-12-16 |
| D39 | Video playback on the web | Native HLS wherever `canPlayType('application/vnd.apple.mpegurl')` passes (iOS Safari, WKWebView); hls.js loads only where it doesn't (Android Chrome). Rejected: hls.js everywhere (on iOS it needs ManagedMediaSource, iOS 17.1+, and the app supports 17.0) | auto (recommended) 2026-12-16 |
| D40 | Web test engines | The render fixtures run in Playwright's **WebKit** project (iOS's engine; line counts must be exact) and a smoke of the seeded preview in Chromium (Android). Playwright serves C3/C5 from committed fixture JSON that validates against `packages/document`'s payload schema (D46), so no API or database is needed. The preview test fails if any non-GET request leaves the page. `scripts/builder-verify.mjs setup` installs `webkit` and `chromium` | auto (recommended) 2026-12-16 |
| D41 | The chrome-tokens check | Viewer chrome styles live under `packages/web/src/chrome/`; `packages/web/scripts/check-chrome-tokens.mjs` fails on a hex, `rgb()`/`hsl()` colour or a `px` length other than 0 and 1 there. Lesson content (theme colours, canvas sizes) is outside it | auto (recommended) 2026-12-16 |
| D42 | The token in logs and Referer | `requestLogger` skips `/api/preview/` paths; the web app sets `<meta name="referrer" content="no-referrer">` | auto (recommended) 2026-12-16 |
| D43 | Fonts on the web | The five families' TTFs bundled in `MakeReadyUI/Resources/Fonts/` are converted to WOFF2 losslessly, unsubsetted, under their own names, with their OFL files beside them, so metrics match iOS | auto (recommended) 2026-12-16 |
| D44 | The iPhone host's presentation | A pushed `UI2Destination.lessonPreview(...)` with a `UI2Shell` case and the hide-tab-bar entry, following `.activityViewer`; app code under `MakeReady/UI2/Viewer/`, its WKWebView set up like `ViewerYouTubeHost` (no bounce). No deep link or notification target. The chevron menu rows are app code (`lessonMenuRows`): no d2m request. Rejected: a typed `Route` overlay (UI2 has none; the native viewer is a push) | auto (recommended) 2026-12-16 |
| D45 | Media that isn't there | A video whose Stream status isn't `ready` is sent with `ready: false` and no `playbackUrl`; the web shows a processing card. A media id with no map entry (deleted) draws the page without it. Neither is an error | auto (recommended) 2026-12-16 |
| D46 | What the shared packages hold, and who owns them | `packages/document` (owned by the **server** phase): the Zod schemas, kinds, types, the pure part of `parseActivityDocument`, and C3's payload schema; built to `dist` with `.d.ts` by its own `tsc`, consumed by the server as a workspace package; `zod` pinned to the server's `^3.23.8`, hoisted once. `hashLessonContent`, the env-gated convert-on-write, `Buffer`, `bible-flow` and `reading-wpm` stay in the server, whose `activity-document.ts` re-exports so its ~54 importers don't change; `bible-flow-conversion-cases.json` stays where `FlowContentTests` reads it. Its tests run in the server suite. `packages/viewer-core` (owned by the **web** phase): its tests run in the web suite. Workspaces: `packages/server`, `packages/document`, `packages/viewer-core`, `packages/web`. Rejected: new builder apps for each (two more phases and config rows for code with one owner each) | auto (recommended) 2026-12-16 |
| D47 | Walking the Staging routing (E5) | Owed to the owner's phone, not walked by agents: a walk can reach Staging's lesson menu only by signing in to the real staging server, which no walk may do. The switch itself (`AppConfiguration.webLessonPreview(for:)` and the Preview rows' destination by environment) is covered by the iPhone XCTest the verifier runs. The owner, on Staging, opens a lesson's Preview and sees the native viewer. Rejected: a debug-only signed-in Staging launch argument (an auth bypass in a released app, for one routing check a unit test already pins) | auto (recommended) 2026-12-16 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C1 `POST /api/lessons/:lessonId/preview-token` | server | iphone | session + `resolveLessonAccess` (D15) | — | 201 `{ token, url, expiresAt, lessonVersionId }` (D2, D15, D31) | 401 · 404 `NOT_FOUND` · 404 `NO_VERSION` · 503 `PREVIEW_UNAVAILABLE` (D27) |
| C2 `POST /api/scheduled-lessons/:scheduledLessonId/preview-token` | server | iphone | session + D26 | — | 201 as C1 (D16) | 401 · 404 `NOT_FOUND` · 404 `NO_VERSION` · 503 `PREVIEW_UNAVAILABLE` |
| C3 `GET /api/preview/:token` | server | web | the token only | — | 200 the D17 payload, fields pinned by D28: `lesson`, `activities[]`, `media`, `progress`, `responses`, `next`, `streak`, `preview: true`; Bible pages as flow (D29); validates against `packages/document`'s payload schema (D46) | 401 `PREVIEW_INVALID` · 410 `PREVIEW_EXPIRED` · 404 `PREVIEW_GONE` |
| C4 `GET /api/preview/:token/captions/:videoId` | server | web | the token only | — | 200 `text/vtt` (D18) | 404 `NO_TRANSCRIPT` · 401 · 410 · 404 `PREVIEW_GONE` |
| C5 `GET /api/design-catalogue` | server | web, iphone | none (public) | `If-None-Match` | 200 `{ version, textThemes[], bibleThemes[], coverDesigns[] }` with `ETag`, default drawings inline (D10, D19) | 304 · 503 (file invalid) |
| C6 `GET <C1/C2 url>` = `<member app>/preview/:token[?muted=1]` | web | iphone | the token | — | the viewer; posts `{ type: "close" }` or `{ type: "expired" }` (D23, D35) | the app's Retry/Close (D5, D33) |
| C7 `packages/document` — schemas, `parseActivityDocument`, kinds, types, C3's payload schema (D46) | server | web | — | — | — | — |
| C8 `packages/viewer-core` — engine API, `viewer-engine-vectors.json`, `render-fixtures.json` (the iPhone tests read the two files through `#filePath`, D20) | web | iphone | — | — | — | — |
| C9 `packages/web/src/styles/tokens.css` (d2m output, D13) — a precondition: committed on the target branch before the web viewer-page phase (F12) | d2m (outside this repo) | web | — | — | — | — |

## Schema & API changes

No database schema change (established 2026-12-16): the token is stateless, the catalogue is a file.

| # | Change | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | — | C1 | the chevron Preview | landed 260fac9d (no migration) |
| SC2 | ADD | — | C2 | the calendar Preview | landed 260fac9d (no migration) |
| SC3 | ADD | — | C3 | the preview payload | landed 871371e3 (no migration) |
| SC4 | ADD | — | C4 | captions (D6) | landed e25b1cb1 (no migration) |
| SC5 | ADD | — | C5 | the served catalogue (D10) | landed 59249650 (no migration) |
| SC6 | REMOVE | — | `POST /api/preview-token` | never consumed (D24) | landed 260fac9d (no migration) |

**Data plan:** nothing stored changes. `design-catalogue.json` is new, committed data.

## server

- C1, C2: token issue in a service (`lesson-preview.service.ts`), thin routes on `routes/lessons.ts` and a
  scheduled-lessons route; access per D15/D26; C1 resolves the draft-or-latest-published version without
  creating anything (D2, D16); errors through `sendContentError` (D27); secret per D30; URL per D31.
- C3: the payload assembled from the version's activities and their media (Stream playback when ready,
  poster, `captionsUrl`), filtered to D28, Bible canvas converted (D29), media gaps per D45; every write
  route refuses a preview token by never accepting one (the token is honoured only under `/api/preview/*`).
- C4: WebVTT from `transcriptSegments`, scoped to the token's version (D18).
- C5: `data/design-catalogue.json` ported from the Swift catalogues, validated in a test and lazily at
  first read, ETag (D19); `fixtures/themes.ts` and `COVER_DESIGNS` read it.
- The pure half of `activity-document.ts` moves to `packages/document`; the server re-exports it (D46).
- Build: repo-root Docker context for both Dockerfiles, root `.dockerignore`, workflow `paths:` (D21).
- `MEMBER_APP_PORT` / `MEMBER_APP_URL` (D31); `requestLogger` skips `/api/preview/` (D42); `POST /api/preview-token`
  removed (D24).

## web

- `packages/viewer-core`: the `01` §4–§8 engine in TypeScript passing the vectors, the long-page
  bounce added to the vectors first (P5); `render-fixtures.json` authored here from D12's definition.
- `packages/web` (Vite, React, MobX, TypeScript): route `/preview/:token`; fetches C3 and C5; a
  hand-built pager driving transforms outside React; renderers for cover, text (canvas), Bible (flow),
  video (native HLS, hls.js only where needed, D39; the ⋯ Captions toggle, captions prefetched, D35), YouTube, poll and write (inputs work, labelled Preview,
  nothing sent), the rail (indicator only), the D3 end page; D9's themes, decorations and line art;
  the five font families (`display`, `sans`, `serif`, `mono`, `classic`) self-hosted as WOFF2 (D43);
  theme lookup (D37); a Vite `/api` proxy (D31); `no-referrer` (D42); chrome styles under `src/chrome/` (D41);
  D12's text metrics; short-browser scaling (P6); the D7 toggle (D38); `muted` (P14); the close and expired messages (D23, D35);
  `tokens.css` from d2m (D13, D14).

## iphone

- `StudyProgramHomeContainer`: **Preview lesson** (eye) first in the chevron menu (P16): C1 on Local, the
  native viewer on `draftVersionId ?? publishedVersionId` elsewhere; hidden with neither (D8, D33).
- `CalendarLessonMenu`'s Preview: C2 with `scheduledLessonId` on Local, the native viewer elsewhere (D8, D16).
- A per-environment flag in `Configuration.swift` (Local on; Staging, Production off) (D8, D32).
- A web-view host in `MakeReady/UI2/Viewer/` (app code, not d2m), pushed as `UI2Destination.lessonPreview`
  (D44): `LessonPreviewActions` (D33), inline playback, no bounce, Close control, Retry/Close on failure,
  re-mint on expiry or process termination, `-previewMuted` (D5, D23, D34, D35).
- The served catalogue: an Action loads C5 into `AppState.designCatalogue`, cache-first, in its own disk
  file (D36); pickers and renderers read it; the built-in catalogue is the fallback; the six d2m-built
  files D11 names change through d2m handover requests.
- Native viewer: `ActivityViewerMapper.textHeight` to the canvas's measurement (D12); the bounce from the
  updated vectors (P5); the test target reads the vectors and render fixtures from `packages/viewer-core`
  through `#filePath`, and the vectors leave all three targets' Resources (D20).

## Testing

**server.** Request tests: C1 and C2 for a user with access (201), an outsider (404 `NOT_FOUND`), a
group leader managing the scheduled lesson's enrollment in another organisation (C2 201), and C1 never
adding a `LessonVersion` row; C1 for a lesson with no version (404 `NO_VERSION`); C3 with a valid (200,
`preview: true`, no `responseCount`, no `uploaderName`, the payload schema passes), forged (401, even
when also expired), expired (410) token, and a token whose version was deleted (404 `PREVIEW_GONE`); a
canvas Bible page arrives as flow; C4's VTT for a video with segments, 404 without, 404 for a video
outside the token's version; C5's body and 304 on a matching ETag; production without the secret → 503; the catalogue file against its schema; the fixtures
reading the catalogue; `server-types`, `server-schema`, the full suite; the image builds from the
repo-root context.

**web.** Vitest: the engine passes every vector, bounce included; `packages/document` parses the
fixture documents. Playwright (D40), phone emulation: every `render-fixtures.json` document at the three
widths within D12's tolerance in WebKit; a preview of a fixture payload renders cover, themed text with
line art, themed Bible flow, video with captions, YouTube, poll, write and the end page, sends no
non-GET request, and shows Retry-able state on a 410 after posting `expired`. The viewer's chrome
styles read only `tokens.css` custom properties: a check fails on a raw colour or size in them (C9).

**iphone.** XCTest: the engine vectors with the bounce; the native viewer passes the render fixtures;
the catalogue decodes from C5 and falls back to the built-in one offline, and its cache survives a
`PersistedState` version bump; the Preview rows route by environment and the chevron row hides with no
version; the host closes on `close` and re-mints on `expired`.

**The cross-app walk.** Local stack, the web dev server running, the iPhone on Local signed in as
Fixtures, launched with `-previewMuted YES`: a program's lesson chevron → Preview lesson → its draft plays in the web viewer (cover,
themed text with drawings, themed Bible, video with Captions On/Off, YouTube, poll and write labelled
Preview, end page), Full screen toggle, Close; the database shows no new responses or progress; the
calendar's Preview opens the same viewer; Wi-Fi off → Retry and Close; the environment set to
Staging → the native viewer.

**Human verification.** The owner previews two real lessons on their phone (one with a Bible theme,
one with a video) and compares each page against the editor's Preview mode. On Staging, a lesson's Preview opens
the native viewer (E5, owed to the phone per D47).

## Out of scope

- Members reading lessons for real: progress, answers, completion, streak (member-lesson).
- The lesson backdrop and flow text blocks (lesson-richness, P10, P11).
- Member sign-in, home, groups, join, SMS links; deploying the web app; Save, Follow, share links.
- Live preview while editing (posting the unsaved document into the page).
- Captions in the native viewer.
- Members in the native iPhone app.
- Image variants in the payload (`07` S8, member-lesson).
- Dropping the `PreviewToken` and `PreviewState` tables and the dead `EditDay.swift` /
  `ReadActivityPreviewModal.swift` files (later cleanup).
- A remote switch for D8 (D32).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | The API image's context is `packages/server`; a shared package outside it isn't in the image, the server's `tsc` (`rootDir: ./src`) can't compile raw TS from it, and both Dockerfiles install lockfile-less from the server's `package.json` | D21, D46 — build-time risk, settled by the server task that moves the schema: `docker build` from the root and Compose's dev image both come up, and `server-types` resolves `packages/document` without a stale `dist` (else F10's `setup_inputs` line applies) |
| F2 | d2m has one token output (`tokensOutPath`, Swift) | D13, D14 — the d2m change precedes the web viewer-page phase |
| F3 | Released iPhone builds don't read the catalogue | Accepted (D11): server-added themes draw plainly there until they update |
| F4 | Decoration drawing exists in Swift and in web code | Parity through the render fixtures (D12) and the preview itself; decorations get fixture documents of their own |
| F5 | Self-hosting the five font families | All five ship OFL files; Playfair Display and Source Serif 4 declare Reserved Font Names. D43 converts without modifying or renaming. build-time risk — the web font task confirms against the OFL FAQ that a lossless WOFF2 conversion is not a Modified Version, and fixes `02` §6's stale `client/public/fonts` path |
| F6 | Preview on Local needs the web dev server on the Mac as well as the API | Stated in the walk; `/dev-start` gains the web app |
| F7 | `contract:` the first draft's C1/C2 auth (`canManageOrgContent`) would 403 group leaders who preview another organisation's program in the calendar today (`CalendarLessonMenu.swift:125-129` → `resolveVersionAccess`, `lesson-version.service.ts:55-66`); its errors used 403 and lowercase codes the house doesn't | Corrected: D15, D26, D27; C1/C2 rows |
| F8 | `contract:` C3 had no field list; `payloadFor`/`buildMediaMap` would leak `responseCount` and `uploaderName`, send unplayable `playbackUrl`s, and canvas Bible pages the web can't draw; the cover had no date input; C2 by version lost the scheduled date | Corrected: D16, D28, D29, D45 |
| F9 | `contract:` a 15-minute token expires under a lazy captions fetch and a reload after backgrounding; one `MEMBER_APP_URL` goes stale with the Mac's IP | Corrected: D31, D35 |
| F10 | The web phase's gates and the walk's web server are `.claude/builder.md` changes, which the owner makes (AGENT-MODE: never edited by a run) | build-time risk — **human step before the web phase**: add to the main checkout's config — `verify.suites.web-vitest: { runner: vitest, app: web, cwd: packages/web, files: "**/*.{test,spec}.{ts,tsx}", needs: [verify-safe], tiers: [commit, phase, merge] }`; `verify.checks`: `web-types: { cwd: packages/web, run: npx --no-install tsc --noEmit, needs: [verify-safe], tiers: [commit, phase, merge] }`, `web-build: { cwd: packages/web, run: npm run build, needs: [verify-safe], tiers: [phase, merge] }`, `web-playwright: { cwd: packages/web, run: npx --no-install playwright test, needs: [verify-safe], tiers: [phase, merge] }`, `web-chrome-tokens: { cwd: packages/web, run: node scripts/check-chrome-tokens.mjs, needs: [verify-safe], tiers: [commit, phase, merge] }`; `agent_walk.env` += `MEMBER_APP_PORT=5190`; `agent_walk.start` launches `(cd packages/web && MEMBER_API_TARGET=http://127.0.0.1:3110 npx vite --host --port 5190 > ../../.builder/walk-web.log 2>&1 &)` before the server; `smoke` += `curl -sf -o /dev/null localhost:5190`; `stop` += `lsof -ti tcp:5190 -sTCP:LISTEN \| xargs kill`; and, only if F1 needs it, `verify.setup_inputs` += `packages/document/**`. The build parks as a human step at the web phase's start while they are absent |
| F11 | D11 moves six d2m-built files (C-175 `TextTheme`, C-173 `CoverPage`, `ActivityCanvas`, `CoverEditorScreen`, `ActivitiesEditorScreen`, `FlowThemeStyle`) and ~11 app files and ~15 tests off static catalogues | build-time risk — the iPhone catalogue task sends one `request_project_change` (handover) naming every d2m file and waits on it; app readers change in the same phase |
| F12 | C9 is produced outside this repo; d2m writes into its configured repo path, not a fleet worktree | build-time risk — the web viewer-page phase starts only when `packages/web/src/styles/tokens.css` is committed on the target branch (D14); absent → the build parks as a human step there |
| F13 | Moving the vectors out of `packages/iphone` inside a web phase would break all three iPhone targets, and bounce rows would turn the Swift engine tests red before the iPhone phase | Corrected: D20 and §Apps sequencing — the web phase copies, the iPhone phase repoints and deletes |
| F14 | Root `npm ci` (verifier and walk setup) will install the web toolchain; Playwright browsers need their own install | D40 — `scripts/builder-verify.mjs setup` installs them; `.gitignore` gains `packages/web/dist`, `test-results`, `playwright-report` |
| F15 | Bot-guard, the API-key middleware and rate limits don't block token-only or public GETs (`middleware/bot-guard.ts:12-60`, `api-key.ts`, `index.ts:164-172`) | No change needed |
| F16 | The chevron menu has no role gate; any user reaching the program home sees it | C1's access rule (D15) is the gate; nothing to add |

## Plan

The plan, task by task: `docs/features/member-preview/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · `packages/document` — the shared document schema
- Phase 1 · Task 2 · The API image builds from the repo root
- Phase 1 · Task 3 · C5 — the served design catalogue
- Phase 2 · Task 4 · C1/C2 — preview tokens, and the old route removed
- Phase 2 · Task 5 · C3 — the preview payload
- Phase 2 · Task 6 · C4 — captions, and the contract freeze
- Phase 3 · Task 7 · `packages/viewer-core` scaffold, D12 written, the bounce in the vectors
- Phase 3 · Task 8 · The TypeScript engine passes every vector
- Phase 3 · Task 9 · `render-fixtures.json` — D12 as numbers
- Phase 4 · Task 10 · The Swift engine reads viewer-core's vectors and bounces
- Phase 4 · Task 11 · The native viewer measures text as the canvas does
- Phase 4 · Task 12 · `LessonPreviewActions` and the environment switch
- Phase 4 · Task 13 · The web-view host and both Preview rows
- Phase 5 · Task 14 · `AppState.designCatalogue` from C5, cached on disk
- Phase 5 · Task 15 · The six d2m-built files, through a handover request
- Phase 5 · Task 16 · App readers and pickers read the served catalogue
- Phase 6 · Task 17 · `packages/web` — the app, its data and its checks
- Phase 6 · Task 18 · The pager, the rail, the end page and the browser-height toggle
- Phase 6 · Task 19 · Fonts and text metrics pass the render fixtures in WebKit
- Phase 7 · Task 20 · Cover pages, theme lookup and line art
- Phase 7 · Task 21 · Themed text and Bible flow pages
- Phase 7 · Task 22 · Video with captions, and YouTube
- Phase 7 · Task 23 · Poll and write pages, and the whole preview smoke

## Fixes

- [x] web (seen on iphone): E1 Full screen toggle in the preview host — expected tapping Full screen grows the stage from browser height to full height and relabels it "In browser" (it does in plain WebKit, 796→956px), saw the tap do nothing: the host's web view ignores the safe area, so the button sits at y 16–46 under the status bar and the clock/Wi-Fi/battery draw over its label (agent walk round 1) — fixed in the web chrome: the host is edge to edge by design (Full screen = the device height), so `.height-toggle` now sits at `env(safe-area-inset-top) + --space-page-margin`; a phone browser reports 0 there, so members see no change (`packages/web/src/chrome/chrome.test.ts`)
- [x] iphone: E5 Staging routes the chevron's Preview to the native viewer — expected a walk on Staging to reach the lesson menu and open the native viewer with no web view, saw the app open on Login (no Staging session, and the walk must not sign in to the real staging server), so the routing could not be walked; give the walk a way to exercise the environment routing without a staging sign-in, or rule the item owed to the owner's phone (agent walk round 1) — ruled owed to the owner's phone (D47); the routing is pinned by the verifier's XCTest
