# preview-hosting — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** Preview lesson opens the member web viewer on Staging and Production exactly as on Local, served by the API from its own origin, and the iPhone app's native viewer is deleted.

**Architecture:** `packages/web` builds under the `/viewer/` base (build only); the API image builds it and the server serves `GET /preview/*` (the built `index.html`) and `GET /viewer/*` (its files) beside its existing static mount, with CORS admitting `MEMBER_APP_URL`'s origin. The iPhone app always pushes `.lessonPreview`, and the environment switch and the native viewer are deleted.

**Tech Stack:** web — Vite 5 + React 18, vitest · server — Express, supertest/vitest, Dockerfile, GitHub Actions · iphone — Swift 5 / SwiftUI, XCTest.

**Spec:** `docs/features/preview-hosting/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `packages/server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `packages/server/src` edit, or your test hits the old code.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `packages/iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(preview-hosting): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | web | 1 | The production build emits every URL under `/viewer/` while the dev server keeps `/preview/:token` (C11) |
| 2 | server | 2–4 | The API serves the viewer at `/preview/*` and `/viewer/*`, CORS admits its own origin, the image builds it and CI triggers on it; the contract freezes |
| 3 | iphone | 5–6 | Both Preview entries always open the web viewer; the environment switch and the native viewer are gone |

---

### Task 1: The viewer builds under `/viewer/`, the dev server is unchanged
App: web
Phase: 1
Recipe: test-driven-development
Decisions: D8, D11, D16

**Files:**
- Modify: `packages/web/vite.config.ts:5-17` — the default export becomes the function form of `defineConfig`, taking `{ command }` and returning the current config unchanged plus `base`
- Modify: `packages/web/src/viteConfig.test.ts:1-9` — calls the exported function instead of reading an object (F8)
- Create: `packages/web/src/viewerBuild.test.ts` — runs a real `vite build` into a temp folder and checks every emitted URL (F10)

**Interfaces:**
- Produces: C11 — `npm run build` in `packages/web` writes `dist/index.html` and `dist/assets/*`, every URL under `/viewer/`; fonts from `public/fonts/` land at `dist/fonts/**` and are referenced as `/viewer/fonts/**`. The server's Dockerfile (Task 4) copies `dist` to `packages/server/viewer/`.
- Produces: the default export of `vite.config.ts` — a Vite config function taking the env (`command`, `mode`) and returning a `UserConfig`.

**Behaviour:**
- the config is exactly `defineConfig(({ command }) => ({ …the current object…, base: command === 'build' ? '/viewer/' : '/' }))` — plugins, the `@makeready/document` alias and every `server` setting unchanged (D16, D11)
- the router keeps `/preview/:token` with no basename; `src/main.tsx`, `src/App.tsx` and `src/styles/fonts.css` are not edited — Vite rewrites the root-absolute `/fonts/...` URLs under `base` (D8)
- the build needs no `VITE_*` variable (§web)

**Tests:**
- `the dev server config accepts the phone's non-IP Host` — the existing assertion, on the `serve` result (D16)
- `serve keeps the root base; build moves it under /viewer/` (D16, D11)

```ts
import config from '../vite.config'
const resolve = (command: 'serve' | 'build') =>
  (config as (env: { command: 'serve' | 'build'; mode: string }) => import('vite').UserConfig)(
    { command, mode: command === 'build' ? 'production' : 'development' })

it("accepts the phone's non-IP Host (the Mac's Tailscale name, D31)", () => {
  expect(resolve('serve').server?.allowedHosts).toBe(true)
})
it('serve keeps the root base; build moves it under /viewer/', () => {
  expect(resolve('serve').base).toBe('/')
  expect(resolve('build').base).toBe('/viewer/')
})
```

- `the production build puts every script, stylesheet and font under /viewer/` — builds with Vite's `build()` (`configFile` = `vite.config.ts`, `root` = the web folder, `build.outDir` = a fresh `mkdtemp` under `os.tmpdir()`, `emptyOutDir: true`, `logLevel: 'silent'`), then reads the output (D8, C11). Timeout 120 s; the temp folder is removed in `afterAll`.

```ts
it('the production build puts every script, stylesheet and font under /viewer/', async () => {
  const html = readFileSync(join(outDir, 'index.html'), 'utf8')
  const refs = [...html.matchAll(/<(?:script[^>]*\ssrc|link[^>]*\shref)="([^"]+)"/g)].map((m) => m[1])
  expect(refs.length).toBeGreaterThan(0)
  for (const ref of refs) expect(ref.startsWith('/viewer/')).toBe(true)
  const css = readdirSync(join(outDir, 'assets')).filter((f) => f.endsWith('.css'))
    .map((f) => readFileSync(join(outDir, 'assets', f), 'utf8')).join('\n')
  const fonts = [...css.matchAll(/url\(\s*['"]?([^'")]*\/fonts\/[^'")]+)/g)].map((m) => m[1])
  expect(fonts.length).toBeGreaterThan(0)
  for (const url of fonts) expect(url.startsWith('/viewer/fonts/')).toBe(true)
  expect(existsSync(join(outDir, 'fonts'))).toBe(true)
}, 120_000)
```

- [ ] **Step 1: Write the listed tests** — rewrite `src/viteConfig.test.ts` and create `src/viewerBuild.test.ts` (the build runs in `beforeAll`)
- [ ] **Step 2: Run `cd packages/web && npx vitest run src/viteConfig.test.ts src/viewerBuild.test.ts`, watch them fail** — `config is not a function`, and the built `index.html` references `/assets/…`
- [ ] **Step 3: Change `vite.config.ts` to the function form with the build-only `base`**, per the Behaviour
- [ ] **Step 4: Run `cd packages/web && npx vitest run && npx tsc --noEmit && npm run build`, watch them pass** — then `grep -c '/viewer/assets/' dist/index.html` ≥ 1, and `npx playwright test` still passes against the dev server (D11)
- [ ] **Step 5: Commit** — `feat(preview-hosting): build the viewer under /viewer/, dev server unchanged`

### Task 2: The API serves the viewer at `/preview/*` and `/viewer/*`
App: server
Phase: 2
Recipe: api
Decisions: D8, D9, D10, D11, D12

**Files:**
- Create: `packages/server/src/lib/member-viewer.ts` — resolves the viewer folder and mounts the two routes on an Express app
- Modify: `packages/server/src/index.ts:237-240` — calls the mount right after `app.use(express.static(publicPath))`
- Modify: `packages/server/src/middleware/request-logger.ts:24-29` — `'/preview/'` joins `SKIP_PREFIXES`
- Test: `packages/server/test/member-viewer.test.ts` — request tests on the real `app` and on a bare Express app
- Test: `packages/server/test/member-viewer-log.test.ts` — no activity-log line for a page load (needs `VERBOSE_LOGGING` hoisted, so its own file)

**Interfaces:**
- Produces: `viewerDir` — takes nothing, returns `process.env.MEMBER_VIEWER_DIR` when set, else `<server root>/viewer` (server root = `path.join(__dirname, '..')` from `src/` or `dist/`, `index.ts:75-77`).
- Produces: `mountMemberViewer` — takes an Express app and an optional folder (default `viewerDir()`), returns `true` when it mounted (the folder holds `index.html`), `false` when it registered nothing.
- Produces: C6 `GET /preview/:token[?muted=1]` → 200 `text/html`, the build's `index.html`, `Cache-Control: no-cache`; 404 without a build. C10 `GET /viewer/*` → 200 the build's files, `/viewer/assets/*` with `Cache-Control: public, max-age=31536000, immutable`; 404 otherwise.

**Behaviour:**
- the folder is checked once, at mount; with no `index.html` nothing is registered and both paths fall through to 404 — local Docker and the test suite are unchanged (D10, D11)
- `/viewer` is `express.static(dir, { index: false })`; files under `assets/` get `public, max-age=31536000, immutable`, everything else the static default (D8)
- `GET /preview/*` sets `Cache-Control: no-cache` then `sendFile`s `index.html` (D8)
- the mount sits beside `express.static(publicPath)` — after helmet, the bot guard, the limiters, CORS and compression, before session, passport and `requestLogger`; nothing is added at `/`, `/assets` or `/fonts`, and `GET /` stays the landing page (D9, D12)
- `'/preview/'` is in `SKIP_PREFIXES`, so a page load never logs its token even when no build is present (D9)

**Pattern:**
- `packages/server/src/index.ts:241-251` — the `/themes` static mount with `setHeaders`
- `packages/server/test/preview-payload.test.ts:9-10,179-186` — hoisted `VERBOSE_LOGGING` and the `activityLog` count

**Tests:** `member-viewer.test.ts` writes a temp folder (`mkdtemp`) holding `index.html` (`<html><script type="module" src="/viewer/assets/app-abc123.js"></script></html>`), `assets/app-abc123.js` and `fonts/x.woff2`, and sets `MEMBER_VIEWER_DIR` to it inside an async `vi.hoisted` block, before `app` is imported.

```ts
it('GET /preview/:token serves the viewer page, uncached (C6, D8)', async () => {
  for (const path of ['/preview/tok123', '/preview/tok123?muted=1']) {
    const res = await request(app).get(path).set('User-Agent', 'Mozilla/5.0')
    expect(res.status).toBe(200)
    expect(res.headers['content-type']).toMatch(/^text\/html/)
    expect(res.headers['cache-control']).toBe('no-cache')
    expect(res.text).toContain('/viewer/assets/app-abc123.js')
  }
})
it('GET /viewer/assets/* is immutable for a year (C10, D8)', async () => {
  const res = await request(app).get('/viewer/assets/app-abc123.js')
  expect(res.status).toBe(200)
  expect(res.headers['cache-control']).toContain('immutable')
  expect(res.headers['cache-control']).toContain('max-age=31536000')
})
it('GET /viewer/fonts/* is served (C10)', async () => {
  expect((await request(app).get('/viewer/fonts/x.woff2')).status).toBe(200)
})
it('GET / is still the landing page (D8)', async () => {
  const res = await request(app).get('/')
  expect(res.status).toBe(200)
  expect(res.text).toBe(readFileSync(new URL('../public/index.html', import.meta.url), 'utf8'))
})
it('with no viewer build nothing is mounted and /preview/* is 404 (D10)', async () => {
  const bare = express()
  expect(mountMemberViewer(bare, mkdtempSync(join(tmpdir(), 'viewer-empty-')))).toBe(false)
  expect((await request(bare).get('/preview/tok123')).status).toBe(404)
  expect((await request(bare).get('/viewer/assets/app-abc123.js')).status).toBe(404)
})
it('viewerDir defaults to <server root>/viewer (D10)', () => {
  vi.stubEnv('MEMBER_VIEWER_DIR', '')
  expect(viewerDir()).toBe(fileURLToPath(new URL('../viewer', import.meta.url)))
  vi.unstubAllEnvs()
})
```

`member-viewer.test.ts` also hoists `VERBOSE_LOGGING = 'true'` and runs the case below with its viewer folder mounted; `member-viewer-log.test.ts` runs the same case with no `MEMBER_VIEWER_DIR`, so the page falls through to `requestLogger` (D9, with and without a viewer folder):

```ts
it('a /preview page load writes no activity-log line (D9)', async () => {
  await request(app).get('/api/lessons/x/preview-token') // control: a line the logger does store
  await request(app).get('/preview/tok-log-check').set('User-Agent', 'Mozilla/5.0')
  await new Promise((r) => setTimeout(r, 500))
  expect(await prisma.activityLog.count({ where: { route: { contains: '/preview-token' } } })).toBeGreaterThan(0)
  expect(await prisma.activityLog.count({ where: { route: { startsWith: '/preview/' } } })).toBe(0)
})
```

- [ ] **Step 1: Write the listed tests** — both files
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/member-viewer.test.ts test/member-viewer-log.test.ts`, watch them fail** — cannot resolve `../src/lib/member-viewer.js`; the log test counts one `/preview/` row
- [ ] **Step 3: Implement `viewerDir` and `mountMemberViewer` in `src/lib/member-viewer.ts`, call `mountMemberViewer(app)` in `index.ts` after the public static mount, and add `'/preview/'` to `SKIP_PREFIXES`**, per the Behaviour; `docker restart makeready-server`
- [ ] **Step 4: Run the two files, then `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(preview-hosting): serve the member viewer at /preview and /viewer`

### Task 3: CORS admits `MEMBER_APP_URL`'s origin
App: server
Phase: 2
Recipe: api
Decisions: D12, D15

> **build-time risk (F6):** production CORS rejects the viewer's own module scripts, CSS and lazy chunks, which WebKit sends with a same-origin `Origin` header; Express then answers 500 and the viewer is blank on staging and production. Hidden on Local and in tests by the non-production allow-all (`packages/server/src/index.ts:191-216`). Settled here by the D15 request test, and finally by the staging walk's step 2.

**Files:**
- Modify: `packages/server/src/index.ts:191-216` — the origin callback also admits `MEMBER_APP_URL`'s origin
- Test: `packages/server/test/member-viewer.test.ts` — two production-CORS cases beside Task 2's (same temp viewer folder)

**Interfaces:**
- Consumes: `mountMemberViewer` and the C10 `/viewer/assets/*` route from Task 2.

**Behaviour:**
- inside the origin callback (read per request, not at import), when `MEMBER_APP_URL` is set and `new URL(...)` parses it, its `.origin` joins `allowedOrigins`; unset or unparsable → skipped, never thrown (D15)
- every other origin rule is unchanged: no `Origin` allowed, the existing list allowed, non-production allow-all, production otherwise rejected (D12)
- helmet, the bot guard and the limiters are untouched (D12)

**Tests:**

```ts
it("production CORS admits the viewer's own origin on its files (D15, F6)", async () => {
  vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
  const res = await request(app).get('/viewer/assets/app-abc123.js').set('Origin', 'https://api.makeready.org')
  vi.unstubAllEnvs()
  expect(res.status).toBe(200)
  expect(res.headers['access-control-allow-origin']).toBe('https://api.makeready.org')
})
it('production CORS still rejects a foreign origin (D15)', async () => {
  vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
  const res = await request(app).get('/viewer/assets/app-abc123.js').set('Origin', 'https://evil.example')
  vi.unstubAllEnvs()
  expect(res.status).not.toBe(200)
})
it('an unparsable MEMBER_APP_URL is skipped, not thrown (D15)', async () => {
  vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'not a url')
  const res = await request(app).get('/viewer/assets/app-abc123.js').set('Origin', 'https://api.makeready.org')
  vi.unstubAllEnvs()
  expect(res.status).not.toBe(200)
})
```

- [ ] **Step 1: Write the listed tests** — in `test/member-viewer.test.ts`
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/member-viewer.test.ts`, watch them fail** — the first case answers 500 (`Not allowed by CORS`)
- [ ] **Step 3: Admit `MEMBER_APP_URL`'s origin in the CORS callback in `src/index.ts`**, per the Behaviour; `docker restart makeready-server`
- [ ] **Step 4: Run the file, then `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `fix(preview-hosting): CORS admits the viewer's own origin`

### Task 4: The image builds the viewer; CI and the image workflow trigger on it; the contract freezes
App: server
Phase: 2
Recipe: REFERENCE §Contract and the contract freeze
Decisions: D4, D7, D10, D13

**Files:**
- Modify: `packages/server/Dockerfile:18-34` (builder stage) and `:75-99` (runtime stage) — builds `packages/web` and copies its `dist` to `./viewer`
- Modify: `.dockerignore:5-11` — stops excluding `packages/web` and `packages/viewer-core`; excludes their build and test leftovers
- Modify: `.github/workflows/build-api-image.yml:23-31` — push paths gain the viewer's folders
- Modify: `.github/workflows/ci.yml:3-17` and its jobs — workflow-level paths and a new web job
- Modify: `packages/server/.env.example:73-79`, `docker-compose.yml:73-77` — comments describe the deployed `MEMBER_APP_URL`
- Test: `packages/server/test/image-build-context.test.ts:7-22` — rewritten (F9)
- Test: `packages/server/test/lesson-preview-issue.test.ts:82-91` — the production `previewUrl` case uses the API's own origin
- Modify: `docs/features/preview-hosting/MANIFEST.md` — `contract: frozen <today>`

**Interfaces:**
- Consumes: C11 from Task 1 — `npm run build -w packages/web` writes `packages/web/dist`; `viewerDir` from Task 2 — `<server root>/viewer` = `/app/packages/server/viewer` in the image.

**Behaviour:**
- builder stage: copies `packages/web/package.json` and `packages/viewer-core/package.json` with the other manifests; installs with `npm ci -w packages/server -w packages/document -w packages/web -w packages/viewer-core` (dev dependencies included — `vite`, `@vitejs/plugin-react`, `zod` through `packages/document`'s source; the substring `npm ci -w packages/server -w packages/document` stays); after the document build copies `packages/viewer-core` and `packages/web` sources and runs `npm run build -w packages/web` (D10)
- runtime stage: `COPY --from=builder /app/packages/web/dist ./viewer` under `WORKDIR /app/packages/server`; its `npm ci --omit=dev` is unchanged (D10)
- `.dockerignore` keeps `packages/iphone` and `docs`; drops the whole-line `packages/web` and `packages/viewer-core`; adds `packages/web/node_modules`, `packages/web/dist`, `packages/web/e2e`, `packages/web/playwright-report`, `packages/web/test-results`, `packages/viewer-core/node_modules`, `packages/viewer-core/dist` (D10)
- `build-api-image.yml` push paths add `packages/web/**` and `packages/viewer-core/**` (D7)
- `ci.yml` workflow-level `paths` for push and pull_request add `packages/web/**`, `packages/viewer-core/**` (`packages/document/**` is already there); a job `web-build-test`, name **Web — Build and Unit Tests**, Node `${{ env.NODE_VERSION }}`, runs `npm ci` at the repo root, then in `packages/web` `npx tsc --noEmit`, `npx vitest run`, `npm run build`; no paths-filter action, no Playwright (D7)
- `.env.example` and the `docker-compose.yml` comment say: on staging and production `MEMBER_APP_URL` is the API's own origin (`https://staging.api.makeready.org`, `https://api.makeready.org`) and `PREVIEW_TOKEN_SECRET` is a per-environment random 32-byte hex value set in the Railway dashboard; no value is written (D4). `previewUrl()` and `previewSecret()` are unchanged
- D13's PROGRAM.md amendments are already committed — check `docs/features/member-experience/PROGRAM.md` P2, P3, P5 carry the 2026-12-16 notes; no edit (D13)

**Tests:**

```ts
it('build-api-image.yml builds from the root with the viewer folders in paths (D7)', () => {
  const wf = root('.github/workflows/build-api-image.yml')
  expect(wf).toMatch(/context:\s*\.\s*$/m)
  expect(wf).toContain('file: packages/server/Dockerfile')
  for (const p of ['packages/document/**', 'packages/web/**', 'packages/viewer-core/**', 'package-lock.json', '.dockerignore'])
    expect(wf).toContain(p)
})
it('the root .dockerignore excludes iphone and docs, and only the viewer folders\' leftovers (D10)', () => {
  const lines = root('.dockerignore').split('\n').map((l) => l.trim())
  for (const p of ['packages/iphone', 'docs']) expect(lines).toContain(p)
  for (const p of ['packages/web', 'packages/viewer-core']) expect(lines).not.toContain(p)
  for (const p of ['packages/web/node_modules', 'packages/web/dist', 'packages/web/e2e', 'packages/viewer-core/node_modules'])
    expect(lines).toContain(p)
})
it('the API Dockerfile builds the viewer and ships it as ./viewer (D10)', () => {
  const df = root('packages/server/Dockerfile')
  expect(df).toContain('npm run build -w packages/web')
  expect(df).toMatch(/COPY --from=builder \/app\/packages\/web\/dist \.\/viewer/)
})
it('ci.yml runs the web job on the viewer folders (D7)', () => {
  const ci = root('.github/workflows/ci.yml')
  expect(ci.match(/packages\/web\/\*\*/g)?.length).toBeGreaterThanOrEqual(2)
  expect(ci.match(/packages\/viewer-core\/\*\*/g)?.length).toBeGreaterThanOrEqual(2)
  expect(ci).toContain('Web — Build and Unit Tests')
})
```

The existing `both Dockerfiles install from the root lockfile` and `compose builds the server…` cases stay as they are. In `lesson-preview-issue.test.ts`, the production case's second half becomes:

```ts
vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
const ok = await c1(w.lessonId, w.leader.token)
expect(ok.status).toBe(201)
expect(ok.body.url).toBe(`https://api.makeready.org/preview/${ok.body.token}`)
```

- [ ] **Step 1: Write the listed tests** — rewrite `test/image-build-context.test.ts`'s first two cases, add the two new ones, update the production `previewUrl` case
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/image-build-context.test.ts test/lesson-preview-issue.test.ts`, watch them fail** — the paths and Dockerfile assertions fail; the `previewUrl` case already passes (configuration only, SC2)
- [ ] **Step 3: Edit the Dockerfile, `.dockerignore`, both workflows, `.env.example` and the compose comment**, per the Behaviour
- [ ] **Step 4: Run the two files, watch them pass; then from the repo root `docker build -f packages/server/Dockerfile -t preview-hosting-check .` and `docker run --rm --entrypoint sh preview-hosting-check -c 'ls viewer/index.html && grep -c /viewer/assets/ viewer/index.html'`** — the file exists and the count is ≥ 1; `docker rmi preview-hosting-check`
- [ ] **Step 5: Record the freeze** — set `contract: frozen <today, YYYY-MM-DD>` in `docs/features/preview-hosting/MANIFEST.md`; from here C1, C2, C6, C10, C11 do not change without `/builder:revise`
- [ ] **Step 6: Commit** — everything above in one commit: `build(preview-hosting): the API image builds and ships the viewer; CI triggers on it`

### Task 5: Both Preview entries always open the web viewer
App: iphone
Phase: 3
Recipe: nav-route
Decisions: D2, D3, D14

**Files:**
- Modify: `packages/iphone/MakeReady/Configuration.swift:36-47` — `webLessonPreview(for:)` and `webLessonPreview` are deleted
- Modify: `packages/iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:493,582-589` — `previewDestination(for:)` loses its `environment` parameter and native branch
- Modify: `packages/iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift:24-37,46-47,127-138` — `Ops.loadVersion`, the `webPreview` hook and the native branch of `preview(_:)` are deleted
- Test: `packages/iphone/MakeReadyCaptureTests/StudyProgramHomeContainerTests.swift:128-145`
- Test: `packages/iphone/MakeReadyCaptureTests/CalendarLessonMenuTests.swift:62-78,108-136,201-202`
- Test: `packages/iphone/MakeReadyCaptureTests/LessonPreviewActionsTests.swift:4-5,54-58`

**Interfaces:**
- Consumes: C1 and C2 through the unchanged `LessonPreviewActions` and `.lessonPreview(source:)` (`UI2/Viewer/LessonPreviewHost.swift`), which loads the C6 `url` the server returns.
- Produces: `StudyProgramHomeContainer.previewDestination(for:)` — takes a `Lesson`, returns `UI2Destination?`: `.lessonPreview(source: .lesson(id: lesson.id))` when `previewVersionId(of:)` is non-nil, else nil. `CalendarLessonMenu.Ops` — one member, `openVersion`.

**Behaviour:**
- program home's Preview lesson pushes `.lessonPreview(source: .lesson(id:))` whenever the lesson has a draft or a published version, in every environment, whether or not it has activities (D3, F13)
- the calendar menu's Preview pushes `.lessonPreview(source: .scheduledLesson(id:))` for the event's `scheduledLessonId` and loads nothing; with no `scheduledLessonId` it pushes nothing (D3, D2)
- `AppConfiguration.webLessonPreview(for:)` and `webLessonPreview` no longer exist; nothing reads `selectedEnvironment` to choose a viewer (D3, D14)
- the call site at `StudyProgramHomeContainer.swift:493` passes no environment; no other entry point is added (D2)
- `.activityViewer` itself stays until Task 6; this task only stops constructing it

**Tests:**

```swift
func testChevronPreviewAlwaysOpensTheWebViewer() {   // replaces testChevronPreviewRoutesByEnvironment (D3)
    XCTAssertEqual(StudyProgramHomeContainer.previewDestination(for: previewLesson(draft: "D1", published: "P1")),
                   .lessonPreview(source: .lesson(id: "L1")))
    XCTAssertEqual(StudyProgramHomeContainer.previewDestination(for: previewLesson(draft: nil, published: "P1")),
                   .lessonPreview(source: .lesson(id: "L1")))
    XCTAssertEqual(StudyProgramHomeContainer.previewDestination(for: previewLesson(draft: "D1", activities: 0)),
                   .lessonPreview(source: .lesson(id: "L1")))   // F13
}

func testChevronPreviewWithNoVersionHasNoDestination() {
    XCTAssertNil(StudyProgramHomeContainer.previewDestination(for: previewLesson(draft: nil)))
}
```

`testNativePreviewOfALessonWithNoActivitiesHasNoDestination` is deleted (D14). In `CalendarLessonMenuTests`: `make` and `makeOverStub` build `Ops` with `openVersion` only and drop `h.model.webPreview = { false }`; `testPreviewPushesTheViewerOnTheFirstActivity`, `testPreviewOnLocalPushesTheWebViewer` and `testPreviewOffLocalStaysNative` are replaced by:

```swift
func testPreviewPushesTheWebViewerOnTheScheduledLesson() async {   // D3
    let t = make(); await run(t, "Preview lesson")
    XCTAssertEqual(t.calls, [])
    XCTAssertEqual(t.pushed, [.lessonPreview(source: .scheduledLesson(id: "s1"))])
}

func testPreviewNeedsAScheduledLesson() async {
    let t = make(); await run(t, "Preview lesson", event: lesson(schedule: nil))
    XCTAssertTrue(t.pushed.isEmpty)
}
```

In `LessonPreviewActionsTests`, `testFlagByEnvironment` is deleted and the header comment drops "and one static flag per environment picks the web viewer" (D14).

- [ ] **Step 1: Write the listed tests** — the replacements above, the deletions, the harness edits
- [ ] **Step 2: Run `cd packages/iphone && xcodebuild test -project MakeReady.xcodeproj -scheme MakeReady -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:MakeReadyCaptureTests/StudyProgramHomeContainerTests -only-testing:MakeReadyCaptureTests/CalendarLessonMenuTests -only-testing:MakeReadyCaptureTests/LessonPreviewActionsTests` on a `builder-*` simulator you create, watch it fail** — compile errors: `previewDestination(for:)` still requires `environment:`, and `Ops` still requires `loadVersion:`
- [ ] **Step 3: Delete the switch and the native branches in `Configuration.swift`, `StudyProgramHomeContainer.swift` and `CalendarLessonMenu.swift`**, per the Behaviour
- [ ] **Step 4: Run the same command, watch them pass; then `swiftlint` from `packages/iphone/`** — PASS, no new findings
- [ ] **Step 5: Commit** — `feat(preview-hosting): Preview always opens the web viewer`

### Task 6: Delete the native lesson viewer
App: iphone
Phase: 3
Recipe: verification-before-completion
Decisions: D6, D14

**Files:**
- Delete: `packages/iphone/MakeReady/UI2/Viewer/ActivityViewerContainer.swift`, `ViewerEngine.swift`, `ViewerVideoHost.swift`, `ViewerYouTubeHost.swift`
- Delete: `packages/iphone/MakeReadyCaptureTests/ViewerEngineTests.swift`, `ViewerYouTubeHostTests.swift`
- Modify: `packages/iphone/MakeReady.xcodeproj/project.pbxproj` — the six files' build files, file refs, group entries and Sources entries in both targets (MakeReady and the MakeReadyCapture host; audit sites: build files 52,166,211,379,426,1004,1023,1247,1385,1561; file refs 1925,1951,2042,2077,2187,2620; groups 2941-2946,3550-3552; sources 5087-5089,5585-5591,6387-6393)
- Modify: `packages/iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:93-95,151` — the `.activityViewer` case and its `isFullScreen` entry
- Modify: `packages/iphone/MakeReady/UI2/Shell/UI2Shell.swift:363-364` — its branch
- Modify: `packages/iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift` — the player-only members go; doc comments at :74 and :467 reworded
- Test: `packages/iphone/MakeReadyCaptureTests/ActivityViewerMapperTests.swift` — player-only cases and `playerState` go (audit keeps 68-120, 155-167, 277-285, 500-504, 534-545)
- Test: `packages/iphone/MakeReadyCaptureTests/BibleEditorTests.swift:951-957,967-976`, `ActivityEntryTests.swift:33`, `ActivitiesEditorContainerTests.swift:2706-2718`

**Interfaces:**
- Consumes: Task 5's state — nothing constructs `.activityViewer` any more.
- Produces: nothing new. Kept for the editor, thumbnails, theme cards and `DesignCatalogue`: `LineArtMapper`, `LessonVersionPayload`, and `ActivityViewerMapper.coverState`, `coverBackground`, `objectExtent`, `themeMeasure`/`ThemeMeasure`, `contentExtent`, `measure`, `textLayout`, `measuringFont`, `Layout`.

**Behaviour:**
- delete exactly D14's closed list: the four viewer files; `UI2Destination.activityViewer`, its `isFullScreen` entry and its `UI2Shell` branch; `ActivityViewerMapper.pageHeights` with `pages`, `Page` and `blocksBottom` where nothing else references them; the mapper's player-state members (audit: `Playback` 17-31, `mountedPages`/`pageIndex`/`state` 46-101, `emptyState`…`groundImageURLs`, `write`/`isVideoPage`/`action` 227-248, `empty`/`append` 414-500, `payloadString`, the `ActivitiesPlayerScreen.State` extension from 558, `clock` 672) (D14)
- the membership test for every mapper symbol: it stays exactly when a file outside the deleted set still references it — including `MakeReadyCaptureTests/ViewRegistry.swift`, `CatalogueReadersTests.swift` and `MakeReadyUI/` — and the app and test-target build proves it (D14)
- tests deleted with their subject, closed list: `ViewerEngineTests`, `ViewerYouTubeHostTests`, the player-only `ActivityViewerMapperTests` cases and `playerState`, `BibleEditorTests.testPlayerDrawsTheTheme`, the player assertions in `testRenderersGetTheRolesAndSpacersThePairingNeeds` (editor and thumbnail assertions stay), the player assertion at `ActivityEntryTests.swift:33` (its editor assertion stays), `ActivitiesEditorContainerTests.testThePreviewAndThePlayerUseOnePageHeight` (D14)
- 🔴 nothing under `packages/iphone/MakeReadyUI/` is edited, and `ViewRegistry.swift` / `CatalogueReadersTests.swift` keep their `ActivitiesPlayerScreen` entries — d2m removes its player screen after the merge (F5, D14)
- `RenderFixturesTests`, `LessonPreviewHost.swift`, `LessonPreviewWebView.swift`, `LessonPreviewActions.swift`, `Info.plist` and the editor's own Preview mode are unchanged (D14)
- builds 3071 and earlier keep their own copy; nothing on the server changes (D6)

**Tests:** the proof is the residual sweep plus the full test target building and passing without the deleted files (D14's membership test). Run this sweep before the deletion (it must print hits) and after (it must print nothing):

```sh
cd packages/iphone && grep -rnE 'activityViewer|ActivityViewerContainer|ViewerEngine|webLessonPreview' \
  --include='*.swift' --include='*.pbxproj' . | grep -v -e '^./docs/' -e '^./MakeReadyUI/'
```

- [ ] **Step 1: Run the sweep, watch it print hits** — the four files, the destination case, the shell branch, the pbxproj entries
- [ ] **Step 2: Delete the files and pbxproj entries, the destination case, its `isFullScreen` entry and shell branch, and the player-only mapper members and tests**, per the Behaviour; reword the two mapper doc comments
- [ ] **Step 3: Run the sweep, watch it print nothing**
- [ ] **Step 4: Build and run the whole `MakeReadyCaptureTests` target on a `builder-*` simulator you create (`xcodebuild test -project MakeReady.xcodeproj -scheme MakeReady -destination id=<udid>`), and build the `MakeReadyCapture` scheme; then `swiftlint` from `packages/iphone/`** — both build, every test passes, no new lint findings; delete the simulator
- [ ] **Step 5: Commit** — `refactor(preview-hosting): delete the native lesson viewer`
