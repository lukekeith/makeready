# preview-hosting — spec
> lg · no ticket

## Idea

**Why.** Leaders on a released build can't preview a lesson the way members will see it. Preview lesson
opens the member web viewer only when the iPhone app's environment is Local, because the viewer runs only
on the owner's Mac (Vite on :5180). On Staging and Production, both Preview entries open the frozen native
viewer, so build 2.4.0 (3071) and everything before it show leaders a different renderer from the one
the owner tests. This feature makes the existing single-lesson Preview work on Staging and Production
exactly as it does on Local. It builds nothing new in the viewer.

**What success looks like.** On a build whose environment is Staging or Production, a leader taps
**Preview lesson** in a lesson's chevron menu on the program home, or Preview on a calendar lesson. The
lesson plays in the same web viewer the owner sees locally: the cover, the pages, the rail, write and poll
pages, and the end page with Close. Nothing is saved. A viewer fix reaches leaders with the next push to
`main` and promote, with no App Store release.

**In your words.**
- "I need the preview feature to work on production just like it does for me locally" → D1, D3
- "I'm just talking about the preview features currently supported on the app, not new features we haven't built yet. Right now I can preview a single lesson, not an entire program. I want that working on production." → D2
- "I want to use the webviewer everywhere because then I can be 100% certain that the group leader is experiencing exactly what the members are experiencing" → D3, D14

**The concept.** The API serves the viewer. The server image also builds `packages/web` and serves it
from the API's own origin: the page at `/preview/:token`, its files under `/viewer/`. The viewer already
fetches `/api/preview/:token`, its captions and `/api/design-catalogue` by relative path, so it works
unchanged and needs no CORS. Two settings on each deployed API tell the server to sign tokens and where
the viewer lives. The app then always opens the web viewer: the per-environment switch and the native
viewer are deleted (D14), so a leader on the next build can only ever see what members see.

```mermaid
flowchart LR
  A[iPhone · Preview lesson] -- C1/C2 token --> S[api.makeready.org]
  S -- url: https://api.makeready.org/preview/TOKEN --> A
  A -- WKWebView loads C6 --> V[api.makeready.org/preview/TOKEN · the viewer, same image]
  V -- C3 payload · C4 captions · C5 catalogue, same origin --> S
```

**How it fits today.**
- **The server's preview link.** When `NODE_ENV` is `production` (staging's image runs production too) the URL is `MEMBER_APP_URL` + `/preview/<token>`.
  Without that setting, or without `PREVIEW_TOKEN_SECRET`, the server answers 503 `PREVIEW_UNAVAILABLE`[^1].
- **The app's switch.** `AppConfiguration.webLessonPreview` is on for Local only[^2]. It is read by the
  program home's chevron row[^3] and by the calendar's lesson menu[^4].
- **The viewer's requests** are all relative: `/api/preview/:token` and `/api/design-catalogue`[^5],
  and captions at `/api/preview/<token>/captions/<id>`[^6]. The production build has no `base` and no
  router basename, and it emits `/assets/*` and `/fonts/*` at the root[^7].
- **What the server serves today.** Static pages come from `public/` and `/themes`. Nothing is at
  `/preview`, `/viewer`, `/assets` or `/fonts`. CSP is off, CORS rejects any `Origin` outside its allow list when `NODE_ENV` is `production`, and the bot guard checks User-Agents on
  `/api/*` only (a WKWebView sends a Mozilla UA)[^8].
- **The image.** It builds from the repo root with `packages/document`, but `.dockerignore` excludes
  `packages/web` and `packages/viewer-core`[^9]. Its workflow runs only on server, document and lock-file
  changes[^10].
- **The app's web host** loads whatever URL the server returns. https needs no ATS exception, and every
  failure shows "Couldn't open the preview" with Retry and Close[^11].

**Approaches considered.** Chosen: the API serves the viewer (D1), and the native viewer is deleted (D14). Rejected:
- its own Railway service on a new domain (DNS, CORS on the API, a new workflow, and the program's P2
  ruled it out);
- Cloudflare Pages (CORS, and a deploy pipeline outside push-to-main → Railway).

[^1]: `packages/server/src/services/lesson-preview.service.ts:28-43`; `packages/server/src/services/preview-token.ts:31-35`
[^2]: `packages/iphone/MakeReady/Configuration.swift:38-44`
[^3]: `packages/iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:584-589`
[^4]: `packages/iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift:47,127-137`
[^5]: `packages/web/src/stores/PreviewStore.ts:33-34`
[^6]: `packages/server/src/services/preview-payload.service.ts:47`
[^7]: `packages/web/vite.config.ts`; `packages/web/src/main.tsx`; `packages/web/src/styles/fonts.css:6`
[^8]: `packages/server/src/index.ts:142-143,153,191-216,240-254`; `packages/server/src/middleware/bot-guard.ts`
[^9]: `packages/server/Dockerfile:18-34,61-99`; `.dockerignore`
[^10]: `.github/workflows/build-api-image.yml:23-30`
[^11]: `packages/iphone/MakeReady/UI2/Viewer/LessonPreviewWebView.swift:63-73`; `LessonPreviewHost.swift:49-61,139-161`; `packages/iphone/MakeReady/Info.plist:71-92`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | The image builds the viewer. The API serves it at `/preview/:token` and its files at `/viewer/*`. The image and CI triggers gain the viewer's folders. Two settings on staging and production | §server |
| web | ✅ | The production build is served from the API's origin under `/viewer/`. No feature changes | §web |
| iphone | ✅ | Both Preview entries always open the web viewer. The environment switch and the native viewer are deleted; d2m removes its player screen | §iphone |

**Sequencing:**
1. web: its build is servable under `/viewer/`.
2. server: the image builds and serves it, and the triggers change. The contract freezes when this phase verifies.
3. iphone: the switch and the native viewer are deleted. d2m's player screen depends on none of it, so it stays compiling, unused, until d2m removes it after the merge (F5).
4. Rollout (D5): staging settings → push → staging check → production settings → promote → the owner's `/release`.

**Backward compatibility:** builds 2.4.0 (3071) and earlier never request a preview token on Staging or
Production; they open the native viewer directly. Nothing they read changes. They keep their own copy of the native viewer, and the server keeps
`GET /api/lesson-versions/:id`, which that viewer reads. The new build needs D4's
settings on the server it talks to, or Preview shows "Couldn't open the preview". D5's order puts the
settings first.

**Blast radius:**
- A push that touches `packages/web` or `packages/viewer-core` now rebuilds the API image and redeploys
  staging.
- The image's build time grows by one `vite build`.
- `/`, `public/`, `/themes`, `/logs`, `/activity`, `/performance`, `/health` and every `/api` route are
  unchanged.
- Local development is unchanged (D11).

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
| D1 | Where the viewer is hosted on Staging and Production | The API serves it from its own origin, built into the API image. The page is `https://api.makeready.org/preview/:token` on production and `https://staging.api.makeready.org/preview/:token` on staging. It deploys with every push to `main` (staging) and `promote.yml` (production). This supersedes member-preview D4 and member-experience P2 **for Preview only**: the rest of the member app is still not deployed anywhere. Rejected: its own Railway service on a new domain (DNS, CORS on the API and a new workflow, and P2 had ruled it out); Cloudflare Pages (CORS, and a pipeline outside push-to-main → Railway) | Luke 2026-12-16 |
| D2 | What is previewed | The two existing entries, each previewing one lesson: the chevron menu's Preview lesson on the program home (the lesson's draft, else its latest published version) and the calendar lesson menu's Preview (that scheduled lesson's current version). No new entry point, no program-wide preview, and no viewer feature beyond what Local has at merge time. Rejected: widening the scope (the owner asked for what works today) | Luke 2026-12-16 |
| D3 | What Preview opens | Both entries open the web viewer in every environment (Local, Staging, Production). A failure shows the existing "Couldn't open the preview" with Retry and Close. Amended 2026-12-16 (D14): the per-environment switch `AppConfiguration.webLessonPreview` is deleted rather than flipped, so there is no path to another viewer. This supersedes member-preview D8 and D32 and member-experience P3's released-build rule. Enforced by `StudyProgramHomeContainerTests` and `CalendarLessonMenuTests` (always `.lessonPreview`). Rejected: the web viewer with a native fallback on 503 (a second path to keep working, and leaders could get two viewers without knowing why) | Luke 2026-12-16 |
| D4 | The two settings | On the Railway API service of each environment the owner adds two settings in the dashboard. `PREVIEW_TOKEN_SECRET` is a random 32-byte hex value, different per environment; the agent generates it and puts it on the owner's clipboard, never in a file, a commit or the transcript. `MEMBER_APP_URL` is `https://staging.api.makeready.org` on staging and `https://api.makeready.org` on production. Rejected: the agent setting them with the Railway CLI (a setting change redeploys, and the owner's rule is that deploy = push to `main` only) | Luke 2026-12-16 |
| D5 | Rollout order | (1) The owner adds staging's settings. (2) Merge to `main` and push; the image builds and deploys to staging. (3) The staging check, on the owner's phone: a Debug build with the environment set to Staging, both entries (§Testing). (4) The owner adds production's settings. (5) The owner runs `promote.yml` or `/release`. (6) The owner's `/release` ships the iPhone build with D3. Never the iPhone build before the production settings. Rejected: shipping the app first (Preview would fail until the settings exist) | (assumed at brainstorm) 2026-12-16 |
| D6 | The native viewer | ~~It stays in the app, frozen as member-experience P3 says, and Preview no longer opens it.~~ **Superseded 2026-12-16 by D14: deleted from the next build.** Builds 3071 and earlier keep opening it on Staging and Production until they update. Rejected: removing it (released builds still use it; answered by D14: they keep their own copy) | (assumed at brainstorm) 2026-12-16; superseded Luke 2026-12-16 |
| D7 | Triggers | `build-api-image.yml` push paths gain `packages/web/**` and `packages/viewer-core/**`. `ci.yml` gains a job, **Web — Build and Unit Tests**, that runs `npm ci` at the repo root, then `npx tsc --noEmit`, `npx vitest run` and `npm run build` in `packages/web`, on `packages/web/**`, `packages/viewer-core/**` and `packages/document/**` plus the workflow file, for push and pull_request. Playwright is not run in CI. Amended 2026-12-16 (audit): `ci.yml` filters paths only at workflow level, so those three paths are added to its workflow-level `paths` for push and pull_request, and a web-only push also runs the server jobs (and a server push the web job); no paths-filter action is added. Rejected: leaving the triggers alone (a viewer fix would never deploy); Playwright in CI (browsers to install, and the local gates already run it); `dorny/paths-filter` per job (a third-party action for CI minutes only) | (assumed at spec) 2026-12-16; amended auto (recommended) 2026-12-16 |
| D8 | Paths and caching | `vite.config.ts` sets `base: '/viewer/'`, so the built `index.html` loads `/viewer/assets/*` and the fonts resolve under `/viewer/fonts/*`. The router keeps `/preview/:token` with no basename. The server answers `GET /preview/*` with the built `index.html`, sent with `Cache-Control: no-cache`. It serves `GET /viewer/*` from the build folder; hashed files under `/viewer/assets/` are sent with `Cache-Control: public, max-age=31536000, immutable`, everything else with the static default. Nothing is added at the API root, and `public/index.html` stays the landing page at `/`. Rejected: assets at the root `/assets` and `/fonts` (mixes the viewer into the API's root namespace) | (assumed at spec) 2026-12-16 |
| D9 | Where the mount sits | The `/viewer` static mount and the `/preview/*` page route are registered next to `express.static(publicPath)` (`index.ts` ~:240). That is after helmet, the bot guard, the limiters and CORS, and before session, passport and `requestLogger`. A page load therefore does no session or database work, and the token in the path is never written to the activity log (extends member-preview D42). Amended 2026-12-16 (audit): because a missing viewer build lets `/preview/<token>` fall through to `requestLogger`, `'/preview/'` is also added to `SKIP_PREFIXES` in `src/middleware/request-logger.ts`. Rejected: mounting after the session (a DB session lookup per page load, and the token logged) | (assumed at spec) 2026-12-16; amended auto (recommended) 2026-12-16 |
| D10 | The image | The Dockerfile's builder stage copies `packages/web/package.json` and `packages/viewer-core/package.json`, runs `npm ci` for those workspaces too, copies their sources after the document build, and runs `npm run build -w packages/web`. The runtime stage copies `packages/web/dist` to `packages/server/viewer/`; its `npm ci --omit=dev` is unchanged. `.dockerignore` stops excluding `packages/web` and `packages/viewer-core`, and excludes their `node_modules`, `dist`, `e2e`, `playwright-report` and `test-results`. The server resolves the folder as `<server root>/viewer`, and `MEMBER_VIEWER_DIR` overrides it for tests. When the folder has no `index.html` (local dev, the test suite), `/preview/*` and `/viewer/*` answer 404 and nothing else changes. Rejected: copying the build into `public/` (its `index.html` would replace the landing page) | (assumed at spec) 2026-12-16 |
| D11 | Local | Unchanged. On Local the server still builds the URL from the request host and `MEMBER_APP_PORT`, and the viewer comes from the Mac's Vite. The local Docker server has no `viewer/` folder and serves no viewer. Rejected: serving the built viewer locally too (the owner iterates on the viewer with Vite's hot reload) | (assumed at spec) 2026-12-16 |
| D12 | Guards on the viewer's pages | The bot guard, the rate limiters and helmet are unchanged; CORS changes as D15 says (superseded for CORS 2026-12-16). WKWebView's Mozilla User-Agent passes the guard, page and static loads are not rate-limited (the limiter covers `/api/` only), and CSP is off. Each Preview makes the same three to four `/api` calls it makes on Local. helmet's `Referrer-Policy: no-referrer` does not reach YouTube: the embed iframe sets its own `referrerPolicy="strict-origin-when-cross-origin"` (`packages/web/src/render/YouTubePage.tsx:33-34`), as it already must against the page's no-referrer `<meta>`. Rejected: a CSP for the viewer pages (no other page has one, and it would need YouTube, Stream and R2 origins listed) | (assumed at spec) 2026-12-16 |
| D13 | The program's record | `docs/features/member-experience/PROGRAM.md` P2 and P3 are superseded in place for Preview, and P5's Swift-engine half is marked lapsed, dated 2026-12-16 and naming this spec, in this spec's commit. Rejected: leaving them (the program would contradict what ships) | (assumed at spec) 2026-12-16 |
| D14 | Deleting the native viewer | The next iPhone build deletes the native lesson viewer. **Deleted:** `UI2/Viewer/ActivityViewerContainer.swift`, `ViewerEngine.swift`, `ViewerVideoHost.swift` and `ViewerYouTubeHost.swift`; the `.activityViewer` case of `UI2Destination` (`UI2ShellModel.swift:95`), its entry in the `isFullScreen` list (`UI2ShellModel.swift:151`) and its branch in `UI2Shell.swift:363`; the native branches of `StudyProgramHomeContainer.previewDestination` and `CalendarLessonMenu`'s preview; `AppConfiguration.webLessonPreview`; `CalendarLessonMenu.Ops.loadVersion` (only the native branch used it) and its test-harness entries; `ActivityViewerMapper.pageHeights` with `pages`, `Page` and `blocksBottom` where nothing else references them, and `ActivitiesEditorContainerTests.testThePreviewAndThePlayerUseOnePageHeight` (the player it compared against is now the web viewer); and the tests whose subject is deleted, closed list: `ViewerEngineTests`, `ViewerYouTubeHostTests`, the player-only `ActivityViewerMapperTests` cases and helpers (`playerState`), `BibleEditorTests.testPlayerDrawsTheTheme` and the player assertions in `testRenderersGetTheRolesAndSpacersThePairingNeeds` (its editor and thumbnail assertions stay), `ActivityEntryTests.swift:33` (its editor assertion stays), `StudyProgramHomeContainerTests.testNativePreviewOfALessonWithNoActivitiesHasNoDestination`, and `LessonPreviewActionsTests.testFlagByEnvironment`. The two doc comments in `ActivityViewerMapper.swift` (:74, :467) that name deleted symbols are reworded. (List completed by the audit 2026-12-16.) **Removed by d2m on request, after the merge** (`request_project_change` from a session with d2m-channel, never edited here): `MakeReadyUI/Screens/Activities/ActivitiesPlayerScreen.swift`, its screen record and its capture registration (`ViewRegistry`, `CatalogueReadersTests`). It references nothing the app deletes, so the app builds with it in place. **Kept:** what the editor, thumbnails, theme cards and `DesignCatalogue` use, namely `LineArtMapper`, `LessonVersionPayload`, and `ActivityViewerMapper`'s shared helpers (`coverState`, `coverBackground`, `objectExtent`, `measuringFont`); `ActivityViewerMapper` functions only the deleted player called go with their tests. The test for membership: a symbol stays exactly when a file outside the deleted set still references it, and the app build proves it. The server's `GET /api/lesson-versions/:id` and `packages/viewer-core`'s vectors stay (released builds; the web engine). The editor's own Preview mode is not the viewer and is unchanged. Rejected: keeping it unreachable behind the switch (the certainty would rest on a flag); deleting it in a follow-up (keeping it buys no runtime safety, since undoing either way needs a build); keeping `pageHeights` as an editor-parity helper (it would be pinned only by its own test) | Luke 2026-12-16; list completed auto (recommended) 2026-12-16 |
| D15 | CORS for the viewer's own files | The CORS allow list in `src/index.ts` (~:197) also admits the origin of `MEMBER_APP_URL` (`new URL(process.env.MEMBER_APP_URL).origin`, read inside the origin callback, skipped when unset or unparsable). Why: Vite's build emits `<script type="module" crossorigin>` and `crossorigin` CSS, and WebKit sends `Origin: https://<api host>` on those same-origin loads and on lazy chunks; in production the current list rejects it and Express answers 500, so the viewer would load blank on staging and production while Local and the test suite (non-production allow-all) pass. Enforced by a request test with `NODE_ENV=production`, `MEMBER_APP_URL=https://api.makeready.org` and `Origin: https://api.makeready.org` on `/viewer/assets/*` → 200, plus a foreign origin → still rejected. Rejected: mounting `/viewer` and `/preview/*` before `cors()` (it also sits before `compression`, so the viewer's JS would ship uncompressed, and D9's position stays one place) | auto (recommended) 2026-12-16 |
| D16 | Vite's base, build only | `packages/web/vite.config.ts` becomes `defineConfig(({ command }) => ({ …the current config, base: command === 'build' ? '/viewer/' : '/' }))`. Why: with `base` in dev, Vite answers `/preview/t` with 404 and serves only `/viewer/preview/t`, which breaks Local's URL (`http://<host>:<MEMBER_APP_PORT>/preview/<token>`), Playwright's `webServer` URL and D11. `src/viteConfig.test.ts` calls the exported function with `{ command: 'serve', mode: 'development' }` for its existing `allowedHosts` assertion and gains a case that `build` yields `base: '/viewer/'` and `serve` yields `/`. Rejected: one `base` for both (Local breaks) | auto (recommended) 2026-12-16 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C1 `POST /api/lessons/:lessonId/preview-token` (shipped, member-preview) | server | iphone | session | — | 201 `{ token, url, expiresAt, lessonVersionId }`. On staging and production `url` is `<MEMBER_APP_URL>/preview/<token>` = `https://<api host>/preview/<token>` (D1, D4) | 401 · 404 `NOT_FOUND` · 404 `NO_VERSION` · 503 `PREVIEW_UNAVAILABLE` (settings missing) |
| C2 `POST /api/scheduled-lessons/:scheduledLessonId/preview-token` (shipped) | server | iphone | session | — | 201 as C1 | as C1 |
| C6 `GET /preview/:token[?muted=1]` on the API origin (new host for member-preview's C6) | server (serving web's build) | iphone | none for the page; the token gates C3 and C4 | — | 200 `text/html`, the built viewer's `index.html`, `Cache-Control: no-cache` (D8). The page posts `{ type: "close" }` or `{ type: "expired" }` to the app, unchanged | 404 when the image has no viewer build (D10) |
| C10 `GET /viewer/*` | server (serving web's build) | web (the page loads its own files) | none | — | 200 the build's files; `/viewer/assets/*` `immutable`, one year (D8) | 404 |
| C11 The viewer's production build: `npm run build` in `packages/web` writes `dist/index.html` and `dist/assets/*`, every URL under `/viewer/` (D8) | web | server (the Dockerfile copies `dist` to `packages/server/viewer/`, D10) | — | — | — | the image build fails |

C3 (`GET /api/preview/:token`), C4 (captions) and C5 (`GET /api/design-catalogue`) are unchanged. The
viewer calls them by relative path, so on the API origin they are same-origin.

## Schema & API changes

No schema change (established 2026-12-16).

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | — | `GET /preview/*` → the viewer's `index.html` · `GET /viewer/*` → its files (C6, C10) | the app opens the viewer from the API's origin (D1, D8, D9) | landed — no migration (route only), 3caffda |
| SC2 | EDIT | — | C1 and C2's `url` on staging and production becomes `https://<api host>/preview/<token>`. This is configuration (D4); `previewUrl()` is unchanged | the app gets a reachable address (D1) | planned |

**Data plan:** nothing stored changes. The two settings are environment configuration, added by the owner
(D4, D5), and can be undone by removing them: Preview then answers 503 again.

## server

- **Static serving (D8, D9, D10).** In `src/index.ts`, beside `express.static(publicPath)`:
  - resolve `viewerDir` (`MEMBER_VIEWER_DIR`, else `<server root>/viewer`);
  - when `viewerDir/index.html` exists, mount `/viewer` with `express.static(viewerDir)` (immutable
    caching for `/viewer/assets/`), and add `GET /preview/*`, which sends `index.html` with
    `Cache-Control: no-cache`;
  - when it doesn't, register nothing, so both paths fall through to 404.
  - Put the folder logic in a small module (`src/lib/member-viewer.ts`) so a test can mount it on a bare
    Express app.
- **CORS (D15).** The allow list admits `MEMBER_APP_URL`'s origin.
- **Activity log (D9).** `'/preview/'` joins `SKIP_PREFIXES` in `src/middleware/request-logger.ts`.
- **Image (D10).** `packages/server/Dockerfile` and the root `.dockerignore`, as D10 says. The builder stage
  needs the root dev dependencies the web build uses (`vite`, `@vitejs/plugin-react`, and `zod` through
  `packages/document`'s source); `vite build` runs no `tsc`, and the web build reads `packages/document`
  and `packages/viewer-core` from source, so neither needs building first. The runtime stage adds
  `COPY --from=builder /app/packages/web/dist ./viewer` (WORKDIR `/app/packages/server`) and its
  `npm ci --omit=dev` is unchanged. `test/image-build-context.test.ts` is rewritten to match: the
  `.dockerignore` still excludes `packages/iphone` and `docs`, no longer excludes `packages/web` or
  `packages/viewer-core` as whole lines, and excludes their `node_modules`, `dist` and `e2e`; the
  workflow paths include `packages/web/**` and `packages/viewer-core/**`.
- **Workflows (D7).** The `build-api-image.yml` paths and the new `ci.yml` job.
- **Settings (D4).** `.env.example` and the comments in `docker-compose.yml` describe the deployed values:
  `MEMBER_APP_URL` is the API's own origin on staging and production. No code change to `previewUrl()` or
  `previewSecret()`.

## web

- `vite.config.ts`: `base: '/viewer/'` for `build` only, `/` for `serve` (D8, D16). Dev-server settings
  unchanged, so Local stays exactly as it is (D11).
- `src/viteConfig.test.ts` follows the config's new function form (D16).
- `src/styles/fonts.css` font URLs must resolve under the base in the build. Absolute `/fonts/...` URLs to
  `public/` files are rewritten by Vite with `base`; the build test proves it (§Testing).
- No component, store or route change. The build needs no `VITE_*` variable, and the app has no other
  root-absolute URL (no favicon, manifest or worker).

## iphone

- **Preview always opens the web viewer (D3).**
  - `StudyProgramHomeContainer.previewDestination(for:)` returns `.lessonPreview(source: .lesson(id:))`
    whenever the lesson has a version (`draftVersionId ?? publishedVersionId`). Its `environment`
    parameter goes.
  - `CalendarLessonMenu`'s preview pushes `.lessonPreview(source: .scheduledLesson(id:))`. Its
    `webPreview` hook goes.
  - `AppConfiguration.webLessonPreview` is deleted.
- **The native viewer is deleted (D14)**, by the closed list in D14.
  - d2m's player screen (`ActivitiesPlayerScreen`) is not touched by this build. It references nothing the
    app deletes (one doc comment names the container), so it keeps compiling, unused. After the merge,
    a session with d2m-channel requests its removal (`request_project_change`, subject the
    activities-player screen, intent: remove it, since nothing presents it). `ActivityViewerMapper`'s
    functions that build its state go with the container.
- **Tests:** `StudyProgramHomeContainerTests` and `CalendarLessonMenuTests` expect `.lessonPreview` with
  no environment input. `LessonPreviewActionsTests` loses its switch assertions. `ViewerEngineTests`,
  `ViewerYouTubeHostTests` and the native-only `ActivityViewerMapperTests` cases are deleted with their
  subjects, with the other cases in D14's closed list. `RenderFixturesTests` stays while its subject does.

## Testing

- **server**
  - A request test (`test/member-viewer.test.ts`), with a temporary viewer folder holding `index.html`,
    `assets/app-abc123.js` and `fonts/x.woff2` (via `MEMBER_VIEWER_DIR`):
    - `GET /preview/tok123` → 200 `text/html` with that `index.html` and `Cache-Control: no-cache`;
    - `GET /preview/tok123?muted=1` → the same;
    - `GET /viewer/assets/app-abc123.js` → 200, `immutable`, `max-age=31536000`;
    - `GET /viewer/fonts/x.woff2` → 200;
    - with an empty folder, `GET /preview/tok123` → 404;
    - `GET /` → the landing page, unchanged;
    - with `NODE_ENV=production` and `MEMBER_APP_URL=https://api.makeready.org`, `GET /viewer/assets/app-abc123.js`
      with `Origin: https://api.makeready.org` → 200, and with `Origin: https://evil.example` → not 200 (D15).
  - `test/image-build-context.test.ts` as rewritten in §server.
  - A test that a `/preview/<token>` page load writes no activity-log line (D9), with and without a viewer
    folder, in the `test/preview-payload.test.ts` pattern (`VERBOSE_LOGGING` hoisted, `activityLog` count).
  - The existing `previewUrl` production test, with `MEMBER_APP_URL=https://api.makeready.org`, returns
    `https://api.makeready.org/preview/<token>`.
- **image**
  - `docker build -f packages/server/Dockerfile .` from the repo root succeeds.
  - In the built image, `ls packages/server/viewer/index.html` and
    `grep -c '/viewer/assets/' packages/server/viewer/index.html` ≥ 1.
  - The image's workflow runs on the merge push.
- **web**
  - `npm run build` (the `web-build` check).
  - A vitest test that runs the build itself (`build()` from `vite` with `vite.config.ts` and `build.outDir` in
    `os.tmpdir()`), so it holds at the commit tier where no `dist/` exists: every `<script src>` and `<link href>`
    in its `index.html` starts with `/viewer/`, and the built CSS's font URLs start with `/viewer/fonts/`.
  - `src/viteConfig.test.ts` per D16.
  - The existing vitest and Playwright suites pass against the dev server unchanged, which proves D11.
- **iphone**
  - The tests in §iphone (`iphone-xctest`). The app and the test target build with the deleted files
    gone (D14's membership test).
  - SwiftLint unchanged.
  - A grep finds no `activityViewer`, `ActivityViewerContainer`, `ViewerEngine` or `webLessonPreview`
    left in `packages/iphone` outside `docs/` and `MakeReadyUI/` (d2m's player screen names the container in a
    doc comment until d2m removes it, F5).
- **The cross-app walk, on staging (owner's phone, D5 step 3).**
  1. Staging's settings are in and the merge is deployed: `curl -A Mozilla https://staging.api.makeready.org/preview/x`
     returns 200 HTML.
  2. A Debug build on the phone, environment switched to Staging, signed in as a leader. Program home → a
     lesson's chevron → Preview lesson: the web viewer opens full screen on the cover and plays every page,
     with the rail, a write page (typing, keyboard), a poll page and the end page. Close returns to the
     program home.
  3. Calendar → a scheduled lesson → Preview: the same viewer, on that lesson. Close returns to the calendar.
  4. A lesson with a captioned video: the captions show. A YouTube page plays (no "error 153").
  5. The lesson is unchanged afterwards: no new draft, nothing saved.
  6. After production's settings and the promote, the same steps with the environment set to Production.
- **Human verification script:** the walk above. Staging and production can't be reached by the headless
  agent walk, so the walk is the owner's (`human=yes`).

## Out of scope

- Program-wide preview, and any new entry point.
- New viewer features, or any change to what the viewer draws.
- The member app's launch: sign-in, member reading, moving the viewer to `app.makeready.org` (member-experience P1, P2).
- The lesson editor's own Preview mode (inside Edit lesson): it is the editing canvas, drawn natively, and unchanged. Making it the web viewer would be new work.
- A server-driven or remote switch (D3).
- CORS, DNS or a new Railway service (D1).
- Setting Railway variables from this session (D4).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Order: an iPhone build with D3 that reaches people before the production settings exist shows "Couldn't open the preview" | D5. The owner's `/release` runs only after production's settings are in and promoted |
| F2 | The token sits in the page path, so Railway's edge access log can record `/preview/<token>` | The token is read-only, expires in 15 minutes (`PREVIEW_TOKEN_TTL_SECONDS`) and gates only a preview. The app's own activity log skips it (D9). Accepted |
| F3 | The viewer shares the API's origin. Lesson text is drawn as escaped React text, not HTML, but a future HTML-rendering block would run on the API's origin | Checked by the audit 2026-12-16: no `dangerouslySetInnerHTML`, `innerHTML`, `insertAdjacentHTML`, `DOMParser` or `document.write` in `packages/web/src`, `packages/viewer-core` or `packages/document/src`; the only interpolated style is `CoverPage.tsx:69`'s `backgroundImage`, which can't run script. A future HTML block needs its own review |
| F4 | `vite`'s `base` also applies in dev | The web task proves Local's dev URL is unchanged, or scopes `base` to the build (§web) |
| F5 | d2m owns `ActivitiesPlayerScreen`; this repo can't delete it | It depends on nothing the app deletes, so the build leaves it in place, unused. After the merge, the owner's session requests its removal from d2m (`request_project_change`, then `wait_project_change`), settling any handback from D14. It never blocks the merge |
| F6 | contract: production CORS rejects the viewer's own module scripts, CSS and lazy chunks, which WebKit sends with a same-origin `Origin` header; Express then answers 500 and the viewer is blank on staging and production. Hidden on Local and in tests by the non-production allow-all (`packages/server/src/index.ts:191-216`; reproduced with Playwright WebKit and Chromium against this helmet+cors config) | D15. **build-time risk:** settled by the server phase's D15 request test, and finally by the staging walk's step 2 |
| F7 | Vite's `base` applies in dev and would move Local's page to `/viewer/preview/…` (reproduced) | D16, build-only base |
| F8 | `packages/web/src/viteConfig.test.ts` reads the config's default export as an object, and breaks under D16's function form | D16 rewrites it |
| F9 | `packages/server/test/image-build-context.test.ts:14-17` pins the old `.dockerignore` ("excludes the other apps" including web and viewer-core) | Rewritten in the server phase (§server) |
| F10 | A `dist/` test can't run at the commit tier (`web-vitest` runs before any build; `web-build` runs at phase/merge only) | The test builds into a temp folder itself (§Testing web) |
| F11 | D14's list missed `UI2ShellModel.swift:151`, `BibleEditorTests`, `ActivityEntryTests`, `CalendarLessonMenu.Ops.loadVersion` and left `pageHeights` undecided; the spec's grep would have failed on d2m's doc comment | D14's list completed; the grep excludes `MakeReadyUI/` |
| F12 | Only the two Preview entries construct `.activityViewer`; no deep link, notification, saved navigation (`UI2Destination` isn't `Codable`) or editor path reaches the native viewer, and no type in a deleted file is used elsewhere. Deleting it removes no capability | Confirmed by the audit 2026-12-16; nothing to do |
| F13 | A lesson with a version but no activities used to open nothing natively and now opens the web viewer, as it already does on Local | Accepted under D2; `testNativePreviewOfALessonWithNoActivitiesHasNoDestination` is deleted (D14) |
| F14 | `GET /api/lesson-versions/:id` is also used by the current editor (`ActivitiesEditorContainer.swift:1268`), not only by released builds | Stays either way; no change |
| F15 | The fixtures layer `packages/server/fixtures/screens/activities-player.ts` seeds the "Activity Player Samples" lesson; it stays, since those lessons remain previewable on the web viewer | No change; noted for the d2m clean-up after the merge (F5) |

## Plan

The plan, task by task: `docs/features/preview-hosting/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · The viewer builds under `/viewer/`, the dev server is unchanged
- Phase 2 · Task 2 · The API serves the viewer at `/preview/*` and `/viewer/*`
- Phase 2 · Task 3 · CORS admits `MEMBER_APP_URL`'s origin
- Phase 2 · Task 4 · The image builds the viewer; CI and the image workflow trigger on it; the contract freezes
- Phase 3 · Task 5 · Both Preview entries always open the web viewer
- Phase 3 · Task 6 · Delete the native lesson viewer
