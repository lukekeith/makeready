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
`POST /api/preview-token` never expires and nothing calls it[^4]. Since this program was cut, covers,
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
[^4]: `packages/server/src/routes/programs.ts:94`
[^5]: `packages/server/fixtures/themes.ts:1-8,108,298`; `packages/server/src/services/lesson-cover-document.ts:4,26`
[^6]: `packages/iphone/MakeReady/UI2/Viewer/viewer-engine-vectors.json`
[^7]: `packages/iphone/MakeReadyUI/Tokens.swift:1-8`
[^8]: `packages/server/Dockerfile:3-24`; `.github/workflows/build-api-image.yml`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Preview tokens (C1, C2), the preview payload (C3), captions (C4), the served design catalogue (C5); the document schema moves to `packages/document`; the old preview-token route goes; the API image builds from the repo root | §server |
| iphone | ✅ | Preview lesson in the chevron menu; both Preview rows open the web viewer on Local; a web-view host; the editor and native viewer read the served catalogue with the built-in one as fallback; the native viewer's text measurement and the long-page bounce | §iphone |
| web | ✅ | New: `packages/web` (the viewer) and `packages/viewer-core` (engine, vectors, render fixtures) | §web |

**Sequencing:** contract settled → **server** (with `packages/document`) verifies → contract freezes →
**web**: `packages/viewer-core` first (engine, the bounce in the vectors, `render-fixtures.json`) →
**iphone** (reads the moved vectors and fixtures, the catalogue, the Preview rows, the host) and **web**'s
viewer pages, which wait for d2m's token output (D14) → the cross-app walk.

**Backward compatibility:** a released iPhone build calls nothing that changes. `POST /api/preview-token`
is removed; no build calls it. Released builds don't read the catalogue: a theme added on the server
draws plainly there until they update (D11). The native viewer on Staging and Production changes only
in new builds (bounce, text measurement).

**Blast radius:** the editor's theme and cover pickers (now served); the server fixtures (read the
catalogue file); the API's Docker build and CI context; `.claude/builder.md` (a `web` app).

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
| D1 | Program decisions | P1–P16 of `docs/features/member-experience/PROGRAM.md` bind this child as written. Implemented here: P3 (preview through a token in a `WKWebView`), P4 (one payload), P5 (TypeScript engine passing the vectors; the bounce, vectors first), P6 (short browsers), P12 (React + MobX + Vite; the shared Zod schema), P13 (`packages/web`), P14 (`muted` flag), P15 (iOS Safari and Android Chrome, last two majors; 440-wide stage centred), P16 (Preview lesson first in the chevron menu, eye glyph; the calendar row kept) | owner 2026-12-11/12 (PROGRAM) |
| D2 | What the chevron Preview shows | The lesson's draft when one exists, else its latest published version. No preview path ever creates a draft. Rejected: `GET /api/lessons/:id/draft` (creates one as a side effect) | (assumed at brainstorm) 2026-12-12 |
| D3 | Where a preview ends | A plain end page: lesson title, "End of lesson", Close. No streak or up-next (member-lesson's). Rejected: the completion page (no member in a preview) | (assumed at brainstorm) 2026-12-12 |
| D4 | Where the web app runs | Locally only, from the owner's Mac, until the whole member experience is done; then it replaces what `app.makeready.org` serves. No temporary host, no Railway service. Rejected: a temporary subdomain (the owner won't put a partial member experience in front of anyone) | owner 2026-12-12 |
| D5 | No connection or a failed load | The iPhone shows a native message with Retry and Close over the web view. No fallback to the native viewer. Rejected: falling back (it shows what members won't see) | owner 2026-12-12 |
| D6 | Captions | In this child. The server serves a video's captions from its stored transcript segments (C4); a video page's ⋯ menu offers Captions On/Off; a video with no transcript has no captions item. Rejected: deferring to member-lesson (a video page without its captions isn't what a member will see) | owner 2026-12-12 |
| D7 | Preview height | Opens at browser height (the stage inset by a phone browser's bars), with a Full screen / In browser toggle in the viewer. Rejected: full screen by default (members see the page inside a browser, shorter than the app); browser height only (leaders also want to check the composition at full height) | owner 2026-12-12 |
| D8 | Preview in released environments | Both Preview rows (program-home chevron, calendar menu) open the web viewer when the app's environment is Local, the native viewer on Staging and Production. One per-environment setting switches a released environment at launch. Rejected: Local only, released builds unchanged (leaders wait for the chevron row); web everywhere (released builds lose a working preview) | owner 2026-12-12 |
| D9 | Covers, themes and line art | The web viewer renders, in this child: cover pages with their designs and drawings; text-theme decorations, italic, case and line height on text pages; Bible-theme flow styling (verse styles, reference placements, decorations, quotes, drop cap); line art on text, cover and Bible flow pages, including a theme's default drawing when the page carries none. Rejected: covers now and themes later (themed pages unstyled meanwhile); all later (a fallback card as every lesson's first page) | owner 2026-12-16 |
| D10 | Where theme and cover recipes live | The server serves one design catalogue (C5) holding every text theme, Bible theme and cover design the renderers need, including each theme's default drawing. The web viewer and the iPhone app both read it. Decoration shapes stay code on each platform; the catalogue carries their parameters. A new theme built from existing shapes ships by deploying the API. Rejected: a shared data file pinned by a Swift test (no release-free themes); a TypeScript copy with a drift test (two definitions, parsing Swift) | owner 2026-12-16 |
| D11 | The iPhone's move to the served catalogue | In this child, the editor's pickers and renderers and the native viewer read the served catalogue, cached in `AppState` and on disk; the built-in Swift catalogue stays as the offline and first-launch fallback. d2m-built views change through `request_project_change`. A served theme whose decoration kind this build cannot draw is left out of its pickers; a page already carrying it draws its stored styles without decoration | (assumed at brainstorm) 2026-12-16 |
| D12 | Text metrics, defined once | The definition is how the iPhone editor canvas (C-092) lays text today: line spacing between lines only, none above a block's first line or below its last; tracking as that canvas applies it. It is written in CSS terms in `02-content-schema.md` §4. The web trims block-edge leading to match. The native viewer's second measurement path is changed to the canvas's. `render-fixtures.json` (documents with expected page height and line count at widths 375, 393 and 440) is passed by both renderers: line counts exact, heights within 1 canvas unit. Settled before the first web renderer is written. Rejected: CSS line boxes with the iPhone adapting (existing lessons shift by half a line gap per block; released builds draw the old way) | owner 2026-12-16 |
| D13 | Design tokens on the web | d2m writes a CSS custom-properties file to `packages/web/src/styles/tokens.css` from its token register, in the same step that writes `Tokens.swift`. `docs/ui2/design-system/tokens.md`'s Web mapping column names those properties. Rejected: a repo `tokens:sync` script (needs d2m running, manual); parsing `Tokens.swift` (brittle) | owner 2026-12-16 |
| D14 | When d2m's token output is built | In the d2m project, by the owner or a d2m session, before the web viewer-page phase starts. The server phase, `packages/document` and `packages/viewer-core` proceed meanwhile. No interim tokens file. Rejected: a snapshot replaced later (a drift window); doing it inside this build (two repos, one walk) | owner 2026-12-16 |
| D15 | The preview token | A signed, stateless token (HMAC over the lesson version id, the leader's user id and an expiry), valid 15 minutes, read-only. Issued only to a user who passes `canManageOrgContent` for the lesson's organisation. It is the only credential `GET /api/preview/*` accepts; no session is read there. Rejected: a stored token table (nothing to revoke within 15 minutes); the old never-expiring token | (assumed at spec) 2026-12-16 |
| D16 | Two token endpoints | C1 takes a lesson (the chevron row; resolves D2); C2 takes a version (the calendar row; the scheduled lesson's current version). Both return the same body. Rejected: one endpoint with alternative bodies (two shapes in one validator) | (assumed at spec) 2026-12-16 |
| D17 | The preview payload | `07` S1's member-read shape with `preview: true`, `progress: { lesson: null, activities: {} }`, `responses: {}`, `next: null`, `streak: null`. Each video's `media` entry carries `captionsUrl` when a transcript exists. member-lesson returns the same shape for members (P4) | (assumed at spec) 2026-12-16 |
| D18 | Captions format | WebVTT built from `Video.transcriptSegments` (`startMs`, `endMs`, text), one cue per segment, served by C4. No stored captions file | (assumed at spec) 2026-12-16 |
| D19 | The catalogue's source and cache | One committed JSON file, `packages/server/data/design-catalogue.json`, ported once from `TextTheme.swift`, `BibleThemeCatalog.swift` and `CoverPage.swift`, validated by a Zod schema at boot. C5 is public, read-only, served with an ETag. `fixtures/themes.ts` and `COVER_DESIGNS` read the file instead of their copies | (assumed at spec) 2026-12-16 |
| D20 | Shared packages | `packages/document`: the lesson document's Zod schema and types, moved from `packages/server/src/services/activity-document.ts`, imported by the server and the web app. `packages/viewer-core`: the TypeScript engine (no React, no MobX), with `viewer-engine-vectors.json` and `render-fixtures.json` moved there; the iPhone test target references those two files at their new path. Workspaces: `packages/server`, `packages/web`, `packages/document`, `packages/viewer-core` | (assumed at spec) 2026-12-16 |
| D21 | The API image's build context | `build-api-image.yml` and Compose build from the repo root with `file: packages/server/Dockerfile`, so the image includes `packages/document`; a root `.dockerignore` keeps `packages/iphone`, `packages/web` and `docs` out of the context | (assumed at spec) 2026-12-16 |
| D22 | Reaching the web app on Local | The server builds the preview URL from a `MEMBER_APP_URL` environment value. Locally the web app's dev server listens on the LAN on port 5180, and `MEMBER_APP_URL` names the Mac's host, the one the iPhone's Local environment already uses. The server allows that origin in CORS for `/api/preview/*` in development only. No production CORS change | (assumed at spec) 2026-12-16 |
| D23 | Web view ↔ app | The page posts `{ type: "close" }` to `window.webkit.messageHandlers.lessonPreview`; the app also keeps its own Close control for a page that failed to load. The app adds `?muted=1` for automated walks. No other messages | (assumed at spec) 2026-12-16 |
| D24 | The old route | `POST /api/preview-token` is removed. No build calls it | (assumed at spec) 2026-12-16 |
| D25 | Builder's `web` app | `.claude/builder.md` gains `web` (`packages/web/`, consumer, `commit: auto`) at spec time so the plan can gate it; its suites and checks (Vitest, types, build, the Playwright render fixtures) are added by the first web task | (assumed at spec) 2026-12-16 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C1 `POST /api/lessons/:lessonId/preview-token` | server | iphone | session + `canManageOrgContent` | — | 201 `{ token, url, expiresAt, lessonVersionId }` (D2, D15) | 401 · 403 · 404 `no_version` |
| C2 `POST /api/lesson-versions/:versionId/preview-token` | server | iphone | session + `canManageOrgContent` | — | 201 as C1 | 401 · 403 · 404 |
| C3 `GET /api/preview/:token` | server | web | the token only | — | 200 the D17 payload: `lesson`, `activities[]` (`activityKey`, `position`, `kind`, `title`, `document`), `media`, `progress`, `responses`, `next`, `streak`, `preview: true` | 401 `preview_invalid` · 410 `preview_expired` |
| C4 `GET /api/preview/:token/captions/:videoId` | server | web | the token only | — | 200 `text/vtt` (D18) | 404 `no_transcript` · 401 · 410 |
| C5 `GET /api/design-catalogue` | server | web, iphone | none (public) | `If-None-Match` | 200 `{ version, textThemes[], bibleThemes[], coverDesigns[] }` with `ETag` (D10, D19) | 304 |
| C6 `GET <MEMBER_APP_URL>/preview/:token[?muted=1]` | web | iphone | the token | — | the viewer; posts `{ type: "close" }` (D23) | the app's Retry/Close (D5) |
| C7 `packages/document` — `parseActivityDocument`, kinds, types | server | web | — | — | — | — |
| C8 `packages/viewer-core` — engine API, `viewer-engine-vectors.json`, `render-fixtures.json` | web | iphone | — | — | — | — |
| C9 `packages/web/src/styles/tokens.css` (d2m output, D13) | d2m (outside this repo) | web | — | — | — | — |

## Schema & API changes

No database schema change (established 2026-12-16): the token is stateless, the catalogue is a file.

| # | Change | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | — | C1 | the chevron Preview | planned |
| SC2 | ADD | — | C2 | the calendar Preview | planned |
| SC3 | ADD | — | C3 | the preview payload | planned |
| SC4 | ADD | — | C4 | captions (D6) | planned |
| SC5 | ADD | — | C5 | the served catalogue (D10) | planned |
| SC6 | REMOVE | — | `POST /api/preview-token` | never consumed (D24) | planned |

**Data plan:** nothing stored changes. `design-catalogue.json` is new, committed data.

## server

- C1, C2: token issue in a service, `canManageOrgContent` on the lesson's organisation; C1 resolves
  the draft-or-latest-published version without creating anything (D2, D15, D16).
- C3: the payload assembled from the version's activities and their media (image variants, Stream
  playback and poster, `captionsUrl`), D17; every write route refuses a preview token by never
  accepting one (the token is honoured only under `/api/preview/*`).
- C4: WebVTT from `transcriptSegments` (D18).
- C5: `data/design-catalogue.json` ported from the Swift catalogues, Zod-validated at boot, ETag (D19);
  `fixtures/themes.ts` and `COVER_DESIGNS` read it.
- `activity-document.ts` moves to `packages/document`; the server imports it (D20).
- Build: repo-root Docker context, root `.dockerignore`, `build-api-image.yml` and Compose follow (D21).
- `MEMBER_APP_URL`, development-only CORS for `/api/preview/*` (D22); `POST /api/preview-token` removed (D24).

## web

- `packages/viewer-core`: the `01` §4–§8 engine in TypeScript passing the vectors, the long-page
  bounce added to the vectors first (P5); `render-fixtures.json` authored here from D12's definition.
- `packages/web` (Vite, React, MobX, TypeScript): route `/preview/:token`; fetches C3 and C5; a
  hand-built pager driving transforms outside React; renderers for cover, text (canvas), Bible (flow),
  video (hls.js, the ⋯ Captions toggle), YouTube, poll and write (inputs work, labelled Preview,
  nothing sent), the rail (indicator only), the D3 end page; D9's themes, decorations and line art;
  the five font families (`display`, `sans`, `serif`, `mono`, `classic`) self-hosted as WOFF2;
  D12's text metrics; short-browser scaling (P6); the D7 toggle; `muted` (P14); the close message (D23);
  `tokens.css` from d2m (D13, D14).

## iphone

- `StudyProgramHomeContainer`: **Preview lesson** (eye) first in the chevron menu (P16), calling C1.
- `CalendarLessonMenu`'s Preview: C2 on Local, the native viewer elsewhere (D8).
- A per-environment setting in `Configuration.swift` (Local on; Staging, Production off) (D8).
- A web-view host in `MakeReady/UI2/Viewer/` (app code, not d2m), presented through a typed `Route`
  (`/present-overlay`): inline playback, no bounce, Close control, Retry/Close on failure (D5, D23).
- The served catalogue: an Action loads C5 into `AppState`, cache-first and persisted; pickers and
  renderers read it; the built-in catalogue is the fallback; d2m-built views through d2m (D11).
- Native viewer: text measurement to the canvas's (D12); the bounce from the updated vectors (P5);
  the test target reads the vectors and render fixtures from `packages/viewer-core` (D20).

## Testing

**server.** Request tests: C1 and C2 for a leader of the lesson's organisation (201), another
organisation's leader (403), and C1 never adding a `LessonVersion` row; C3 with a valid (200,
`preview: true`), forged (401) and expired (410) token; C4's VTT for a video with segments, 404
without; C5's body and 304 on a matching ETag; the catalogue file against its schema; the fixtures
reading the catalogue; `server-types`, `server-schema`, the full suite; the image builds from the
repo-root context.

**web.** Vitest: the engine passes every vector, bounce included; `packages/document` parses the
fixture documents. Playwright, phone emulation: every `render-fixtures.json` document at the three
widths within D12's tolerance; a preview of a seeded lesson renders cover, themed text with line art,
themed Bible flow, video with captions, YouTube, poll, write and the end page. The viewer's chrome
styles read only `tokens.css` custom properties: a check fails on a raw colour or size in them (C9).

**iphone.** XCTest: the engine vectors with the bounce; the native viewer passes the render fixtures;
the catalogue decodes from C5 and falls back to the built-in one offline; the Preview rows route by
environment; the host closes on the page's message.

**The cross-app walk.** Local stack, the web dev server running, the iPhone on Local signed in as
Fixtures: a program's lesson chevron → Preview lesson → its draft plays in the web viewer (cover,
themed text with drawings, themed Bible, video with Captions On/Off, YouTube, poll and write labelled
Preview, end page), Full screen toggle, Close; the database shows no new responses or progress; the
calendar's Preview opens the same viewer; Wi-Fi off → Retry and Close; the environment set to
Staging → the native viewer.

**Human verification.** The owner previews two real lessons on their phone (one with a Bible theme,
one with a video) and compares each page against the editor's Preview mode.

## Out of scope

- Members reading lessons for real: progress, answers, completion, streak (member-lesson).
- The lesson backdrop and flow text blocks (lesson-richness, P10, P11).
- Member sign-in, home, groups, join, SMS links; deploying the web app; Save, Follow, share links.
- Live preview while editing (posting the unsaved document into the page).
- Captions in the native viewer.
- Members in the native iPhone app.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | The API image's context is `packages/server`; a shared package outside it isn't in the image | D21 — build-time risk, settled by the server task that moves the schema |
| F2 | d2m has one token output (`tokensOutPath`, Swift) | D13, D14 — the d2m change precedes the web viewer-page phase |
| F3 | Released iPhone builds don't read the catalogue | Accepted (D11): server-added themes draw plainly there until they update |
| F4 | Decoration drawing exists in Swift and in web code | Parity through the render fixtures (D12) and the preview itself; decorations get fixture documents of their own |
| F5 | Self-hosting the five font families | build-time risk — the web task that adds fonts confirms each family's licence allows self-hosting |
| F6 | Preview on Local needs the web dev server on the Mac as well as the API | Stated in the walk; `/dev-start` gains the web app |
