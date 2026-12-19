# web-app-hosting — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A new Node service built from `packages/web` answers `app.makeready.org`: it serves the ported marketing pages (pixel-identical) and the lesson viewer, proxies `/api/*` and `/auth/*` to the API, and passes every other path to the frozen Laravel service; the API hands its viewer paths over by a deploy-safe 302.

**Architecture:** The API gains one guard (`mountViewerRedirect`) that redirects `/preview/*` and `/viewer/*` to `MEMBER_APP_URL`'s origin only once that host differs from the request's, so nothing changes until the owner switches a setting. `packages/web/server/` is an Express app whose closed routing table (`routes.ts`) decides web · api · legacy per path; owned pages are Nunjucks ports of the Blade templates rendered per request from the copied YAML and SCSS, and the two upstreams are `http-proxy-middleware` instances that set D20's headers explicitly. The image, a staging workflow and a promote option mirror the API's.

**Tech Stack:** server — Express 4, vitest + supertest. web — Node 20, Express 4, `http-proxy-middleware` 3, Nunjucks, `yaml`, `sass` 1.98.x, TypeScript (NodeNext, `tsconfig.server.json`), vitest, Playwright (chromium, `site-identity` project); Docker (node:20-slim); GitHub Actions + Railway GraphQL.

**Spec:** `docs/features/web-app-hosting/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `packages/server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `packages/server/src` edit, or your test hits the old code.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `packages/iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(<TICKET>): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1 | The API redirects `/preview/*` and `/viewer/*` to `MEMBER_APP_URL`'s origin once its host differs (C2), deploy-safe; the contract freezes |
| 2 | web | 2–3 | An Express server in `packages/web/server/` with the D14 routing table, the API and legacy proxies with D20's headers, the viewer, health, and the type gate |
| 3 | web | 4–6 | The marketing site ported (assets, SCSS build, Nunjucks templates, per-request renderer with the FAQ) and proven pixel-identical by the `site-identity` Playwright project |
| 4 | web | 7–8 | The `makeready-webapp` image, its staging workflow, the promote option, the API trigger's exclusions and the CI steps |

---

### Task 1: The API's deploy-safe viewer redirect guard
App: server
Phase: 1
Recipe: test-driven-development
Decisions: D2, D18, D20

**Files:**
- Modify: `packages/server/src/lib/member-viewer.ts` — add the export `mountViewerRedirect`; `mountMemberViewer` stays byte-for-byte as is.
- Modify: `packages/server/src/index.ts:155` — call `mountViewerRedirect(app)` on the line after `app.use(botGuard)`, so it runs before the rate limiters and before `cors()` (`:193`). `trust proxy` stays `1` (`:137`).
- Test: `packages/server/test/member-viewer.test.ts` — the new C2 cases; the existing cases at `:71-90` gain `.set('Host', 'api.makeready.org')` (F12).

**Interfaces:**
- Produces: `mountViewerRedirect` — takes the Express app, returns nothing; registers a `GET` handler for `/preview/*` and `/viewer/*` that reads `process.env.MEMBER_APP_URL` **on every request** (tests stub it after import).

**Behaviour:**
- When `MEMBER_APP_URL` parses as a URL and its `host` differs from `req.get('host')`, answer `302` with `Location` = `new URL(MEMBER_APP_URL).origin + u.pathname + u.search`, where `u = new URL(req.originalUrl, 'http://x')` (D18).
- Only the origin of `MEMBER_APP_URL` is used; any path on it is dropped (D2).
- `MEMBER_APP_URL` unset, empty, unparsable, or with the same host as the request → `next()`, and the viewer is served exactly as today (D18).
- The status is `302`, never `301` (D18, the rollback in D12).
- Registered before `cors()`, so a request carrying `Origin: https://api.makeready.org` is redirected, not refused (D18).
- Non-GET methods are not redirected (C2 is `GET`).

**Pattern:**
- `packages/server/test/member-viewer.test.ts:83-88` — `vi.stubEnv` / `vi.unstubAllEnvs` around one request.

**Tests:**
- `302s a token link to the app host, keeping path and query` (C2, D18)

```ts
it('302s a token link to the app host, keeping path and query (C2, D18)', async () => {
  vi.stubEnv('MEMBER_APP_URL', 'https://app.makeready.org')
  const res = await request(app).get('/preview/tok123?muted=1').set('Host', 'api.makeready.org').set('User-Agent', 'Mozilla/5.0')
  vi.unstubAllEnvs()
  expect(res.status).toBe(302)
  expect(res.headers.location).toBe('https://app.makeready.org/preview/tok123?muted=1')
})
```

- `302s desktop links and viewer files, keeping only MEMBER_APP_URL's origin` (D2, D18)

```ts
it("302s desktop links and viewer files to MEMBER_APP_URL's origin only (D2, D18)", async () => {
  vi.stubEnv('MEMBER_APP_URL', 'https://staging.app.makeready.org/ignored/path')
  const a = await request(app).get('/preview/lessons/L1').set('Host', 'staging.api.makeready.org').set('User-Agent', 'Mozilla/5.0')
  const b = await request(app).get('/viewer/assets/app-abc123.js').set('Host', 'staging.api.makeready.org').set('Origin', 'https://staging.api.makeready.org')
  vi.unstubAllEnvs()
  expect(a.status).toBe(302)
  expect(a.headers.location).toBe('https://staging.app.makeready.org/preview/lessons/L1')
  expect(b.status).toBe(302)
  expect(b.headers.location).toBe('https://staging.app.makeready.org/viewer/assets/app-abc123.js')
})
```

- `serves the viewer when the hosts match, or MEMBER_APP_URL is unset or unparsable` (D18)

```ts
it('serves the viewer when the hosts match, or MEMBER_APP_URL is unset or unparsable (D18)', async () => {
  for (const value of ['https://api.makeready.org', '', 'not a url']) {
    vi.stubEnv('MEMBER_APP_URL', value)
    const res = await request(app).get('/preview/tok123').set('Host', 'api.makeready.org').set('User-Agent', 'Mozilla/5.0')
    vi.unstubAllEnvs()
    expect(res.status).toBe(200)
    expect(res.text).toContain('/viewer/assets/app-abc123.js')
  }
})
```

- `an absolute-form target never redirects off MEMBER_APP_URL's origin` (D18, F6) — sent with raw `node:http` against `app.listen(0, '127.0.0.1')`, since supertest cannot send an absolute-form target

```ts
it("an absolute-form target never redirects off MEMBER_APP_URL's origin (D18, F6)", async () => {
  vi.stubEnv('MEMBER_APP_URL', 'https://app.makeready.org')
  const server = app.listen(0, '127.0.0.1')
  await new Promise((r) => server.once('listening', r))
  const { port } = server.address() as AddressInfo
  const res = await new Promise<IncomingMessage>((resolve, reject) => {
    const r = http.request({ host: '127.0.0.1', port, path: 'http://evil.com/preview/x?y=1', headers: { Host: 'api.makeready.org', 'User-Agent': 'Mozilla/5.0' } }, resolve)
    r.on('error', reject); r.end()
  })
  server.close(); vi.unstubAllEnvs()
  expect(res.statusCode).toBe(302)
  expect(res.headers.location).toBe('https://app.makeready.org/preview/x?y=1')
})
```

- `protocol-relative and doubled-slash paths stay on the app origin` (D18, F6)

```ts
it('protocol-relative and doubled-slash paths stay on the app origin (D18, F6)', async () => {
  vi.stubEnv('MEMBER_APP_URL', 'https://app.makeready.org')
  for (const path of ['//evil.com/preview/x', '/preview//evil.com/x']) {
    const res = await request(app).get(path).set('Host', 'api.makeready.org').set('User-Agent', 'Mozilla/5.0')
    if (res.status === 302) expect(res.headers.location.startsWith('https://app.makeready.org/')).toBe(true)
  }
  vi.unstubAllEnvs()
})
```

- `a POST to /preview is not redirected` (C2)

```ts
it('a POST to /preview is not redirected (C2)', async () => {
  vi.stubEnv('MEMBER_APP_URL', 'https://app.makeready.org')
  const res = await request(app).post('/preview/tok123').set('Host', 'api.makeready.org').set('User-Agent', 'Mozilla/5.0')
  vi.unstubAllEnvs()
  expect(res.status).not.toBe(302)
})
```

- [ ] **Step 1: Write the listed tests** in `packages/server/test/member-viewer.test.ts` (imports `node:http`, `AddressInfo` from `node:net`, `IncomingMessage` from `node:http`), and add `.set('Host', 'api.makeready.org')` to the existing requests at `:71-90` (F12, build-time risk — this task settles it).
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/member-viewer.test.ts`, watch the new cases fail** — 200 where 302 is expected.
- [ ] **Step 3: Implement `mountViewerRedirect` in `member-viewer.ts` and register it in `index.ts` after `app.use(botGuard)`** to the Behaviour; `docker restart makeready-server`.
- [ ] **Step 4: Run the same command, watch every case pass**, then `cd packages/server && npx tsc --noEmit`.
- [ ] **Step 5: Commit** — `feat(web-app-hosting): API viewer paths 302 to MEMBER_APP_URL once its host differs (C2)`
- [ ] **Step 6: Record the contract freeze** — `node "$BUILDER_DIR"/scripts/advance.mjs docs/features/web-app-hosting --set "contract=frozen <YYYY-MM-DD>" --commit "chore(web-app-hosting): contract frozen"` (today's date), so no web task starts against an open contract.

### Task 2: The web server's scaffold, type gate and routing table
App: web
Phase: 2
Recipe: test-driven-development
Decisions: D7, D8, D14, D16, D19, D24

**Files:**
- Modify: `packages/web/package.json` — `dependencies` add `express` `^4.21.1`, `http-proxy-middleware` `^3.0.3`, `nunjucks` `^3.2.4`, `yaml` `^2.8.2`; `devDependencies` add `sass` `~1.98.0`, `supertest` `^7.1.4`, `@types/express`, `@types/nunjucks`, `@types/supertest`, `@types/node`. Scripts add `"build:server": "tsc -p tsconfig.server.json"` and `"start": "node server-dist/index.js"`; `build` stays `vite build` (D19, D24). Install with `npm install` at the repo root so `package-lock.json` updates.
- Create: `packages/web/tsconfig.server.json` — `module`/`moduleResolution` `NodeNext`, `target` `ES2022`, `strict`, `outDir` `server-dist`, `rootDir` `server`, `include: ["server"]`, `exclude: ["server/**/*.test.ts"]`, `types: ["node"]`, no DOM lib (D19, D24).
- Modify: `packages/web/vitest.config.ts:10` — `include` adds `'server/**/*.test.ts'` (D24).
- Modify: `.gitignore` at `packages/web/` (create if absent) — `server-dist/`, `dist-site/`.
- Create: `packages/web/server/routes.ts` — the D14 table as data plus the lookups below; nothing else.
- Test: `packages/web/server/routes.test.ts` — every listed path.
- Test: `packages/web/server/types.test.ts` — the type gate (D24).

**Interfaces:**
- Produces: `Upstream` — the union `'web' | 'api' | 'legacy'`.
- Produces: `ROUTES` — a frozen object `{ pages, assets, assetPrefixes, legacyPreview, apiToLegacy }` holding D14's lists as data.
- Produces: `routeFor` — takes a URL pathname (no query), returns an `Upstream`.
- Produces: `pagePath` — takes a pathname, returns the canonical owned page path it names (one trailing slash trimmed; `/pages/*` returned as written) or `null`.
- Produces: `PAGE_PATHS` — the 12 owned page paths, in D14's order.

**Behaviour:**
- `routeFor` checks, in this order — the order is the rule (D14):
  1. `/^\/preview\/(lesson|study|activity)(\/|$)/` → `legacy` (released iPhone builds' leader previews, F5).
  2. `pagePath(p) !== null` → `web`.
  3. exactly `/logo-mark.svg`, `/social-share.png`, `/favicon.ico`, `/robots.txt`, `/iphone-17-pro-max.png`, `/_web/health` → `web`.
  4. starts with `/screenshots/`, `/images/`, `/site/`, `/viewer/` → `web`.
  5. `/^\/preview\/(lessons|scheduled-lessons)\/[^/]+$/` or `/^\/preview\/[^/]+$/` → `web`.
  6. `/^\/api\/bible\/[^/]+\/[^/]+\/[^/]+$/` or exactly `/api/member-session` → `legacy`.
  7. exactly `/api` or `/auth`, or starts with `/api/` or `/auth/` → `api`.
  8. anything else → `legacy` (D7, D8).
- `PAGE_PATHS` is exactly `/`, `/for-leaders`, `/for-members`, `/about`, `/privacy`, `/terms`, `/sms-terms`, `/contact`, `/pages/privacy`, `/pages/terms`, `/pages/sms-opt-in`, `/pages/contact` (D14).
- `pagePath` trims exactly one trailing slash (`/about/` → `/about`; `/about//` → `null`); `/` stays `/` (D14).
- `types.test.ts` runs `npx --no-install tsc --noEmit -p tsconfig.server.json` in `packages/web` and fails on a non-zero exit, printing its output (D24).

**Tests:**
- `routeFor sends every D14 path to its upstream` — the table below (D14, F5)

```ts
const cases: [string, Upstream][] = [
  ['/', 'web'], ['/for-leaders', 'web'], ['/for-members', 'web'], ['/about', 'web'], ['/privacy', 'web'], ['/terms', 'web'],
  ['/sms-terms', 'web'], ['/contact', 'web'], ['/pages/privacy', 'web'], ['/pages/terms', 'web'], ['/pages/sms-opt-in', 'web'],
  ['/pages/contact', 'web'], ['/about/', 'web'], ['/logo-mark.svg', 'web'], ['/social-share.png', 'web'], ['/favicon.ico', 'web'],
  ['/robots.txt', 'web'], ['/iphone-17-pro-max.png', 'web'], ['/screenshots/hero/a.png', 'web'], ['/images/image-01.png', 'web'],
  ['/site/site-abc123.css', 'web'], ['/viewer/assets/app.js', 'web'], ['/preview/lessons/1', 'web'],
  ['/preview/scheduled-lessons/1', 'web'], ['/preview/abc123token', 'web'], ['/_web/health', 'web'],
  ['/preview/lesson/1', 'legacy'], ['/preview/lesson/1/2', 'legacy'], ['/preview/study/1', 'legacy'], ['/preview/activity/1', 'legacy'],
  ['/preview/a/b', 'legacy'], ['/api/bible/kjv/john/3', 'legacy'], ['/api/member-session', 'legacy'],
  ['/api/bible/search', 'api'], ['/api/bible/kjv/john/3/16', 'api'], ['/api/lessons/1', 'api'], ['/api', 'api'],
  ['/auth/google/callback', 'api'], ['/auth/me', 'api'], ['/authx', 'legacy'],
  ['/join/group/ABC/optin', 'legacy'], ['/join-beta/auth/google/callback', 'legacy'], ['/admin/auth/google/callback', 'legacy'],
  ['/admin/api/x', 'legacy'], ['/admin-legacy/x', 'legacy'], ['/member/home', 'legacy'], ['/login', 'legacy'], ['/investor', 'legacy'],
  ['/build/assets/app.js', 'legacy'], ['/sw.js', 'legacy'], ['/up', 'legacy'], ['/foo', 'legacy'], ['/about//', 'legacy'],
  ['/pages/investor', 'legacy'],
]
it.each(cases)('routeFor(%s) is %s (D14)', (path, upstream) => {
  expect(routeFor(path)).toBe(upstream)
})
```

- `PAGE_PATHS is D14's closed list` (D14)

```ts
it("PAGE_PATHS is D14's closed list (D14)", () => {
  expect(PAGE_PATHS).toEqual(['/', '/for-leaders', '/for-members', '/about', '/privacy', '/terms', '/sms-terms', '/contact',
    '/pages/privacy', '/pages/terms', '/pages/sms-opt-in', '/pages/contact'])
})
```

- `pagePath trims one trailing slash only` (D14)

```ts
it('pagePath trims one trailing slash only (D14)', () => {
  expect(pagePath('/about/')).toBe('/about')
  expect(pagePath('/')).toBe('/')
  expect(pagePath('/about//')).toBeNull()
  expect(pagePath('/join')).toBeNull()
})
```

- `tsconfig.server.json type-checks` (D24)

```ts
it('tsconfig.server.json type-checks (D24)', () => {
  const r = spawnSync('npx', ['--no-install', 'tsc', '--noEmit', '-p', 'tsconfig.server.json'], { cwd: webRoot, encoding: 'utf8' })
  expect(r.status, r.stdout + r.stderr).toBe(0)
}, 120_000)
```

- [ ] **Step 1: Add the dependencies, scripts, `tsconfig.server.json`, the vitest include and `.gitignore`**; `npm install` from the repo root.
- [ ] **Step 2: Write `server/routes.test.ts` and `server/types.test.ts`** (`webRoot` = the folder above `server/`, from `import.meta.url`).
- [ ] **Step 3: Run `cd packages/web && npx vitest run server`, watch them fail** — `routes.ts` does not exist.
- [ ] **Step 4: Implement `server/routes.ts`** to the Behaviour.
- [ ] **Step 5: Run `cd packages/web && npx vitest run && npx tsc --noEmit`, watch them pass.**
- [ ] **Step 6: Commit** — `feat(web-app-hosting): web server scaffold and the D14 routing table`

### Task 3: The Express app — proxies, viewer, health, 405 and the log
App: web
Phase: 2
Recipe: test-driven-development
Decisions: D7, D9, D14, D19, D20

**Files:**
- Create: `packages/web/server/app.ts` — `createApp`: the middleware order below; no listening.
- Create: `packages/web/server/proxy.ts` — `createUpstreamProxy` and the 502 page.
- Create: `packages/web/server/index.ts` — reads `PORT`, `API_UPSTREAM`, `LEGACY_UPSTREAM`; builds the app with `viewerDir` = `<web root>/dist`; listens on `$PORT` (default `8080`); exits non-zero with a clear message when either upstream is unset.
- Create: `packages/web/server/paths.ts` — `webRoot`: the package root, `path.join(dirname(fileURLToPath(import.meta.url)), '..')`, valid from both `server/` and `server-dist/`.
- Test: `packages/web/server/app.test.ts` — proxies, headers, 502, health, viewer, 405, log.

**Interfaces:**
- Consumes: `routeFor`, `pagePath` (Task 2).
- Produces: `createApp` — takes `{ apiUpstream: string, legacyUpstream: string, viewerDir: string, renderPage?: (page: string, req: Request) => Promise<string>, siteDirs?: { public: string, css: string } }`, returns the Express app. `renderPage` and `siteDirs` are wired in Task 5.
- Produces: `createUpstreamProxy` — takes the upstream URL, returns an Express request handler.
- Produces: `BAD_GATEWAY_HTML` — the 502 page's exact HTML.
- Produces: `webRoot` — absolute path of `packages/web`.

**Behaviour:**
- `app.set('trust proxy', 1)`; no body parser anywhere, so request bodies stream to the upstream untouched (D20).
- Middleware order: the request log → `GET /_web/health` → a dispatcher calling `routeFor(req.path)`: `api` → the API proxy, `legacy` → the legacy proxy, `web` → `next()` → the viewer → the site static dirs (when `siteDirs`) → the page handler → a 404 (D14).
- `/_web/health` answers `200` JSON `{ "ok": true }` (C4).
- The dispatcher passes `req` with its full original URL to the proxy (never mounted under a path prefix, so nothing is stripped) (D7).
- Each proxy: `changeOrigin: false`, `xfwd` off; in `on.proxyReq` set `host` = the incoming `Host`, `x-forwarded-host` = the incoming `Host`, `x-forwarded-proto` = `https`, `x-forwarded-port` = `443`, `x-forwarded-for` = `req.ip` (replacing any incoming value) (D20).
- Upstream responses, `Set-Cookie` included, pass through unchanged (D20).
- An upstream connection error answers `502`, `Content-Type: text/html; charset=utf-8`, body `BAD_GATEWAY_HTML` (D20):

```html
<!doctype html><html lang="en"><head><meta charset="utf-8"><title>502 Bad Gateway</title></head><body><h1>502 Bad Gateway</h1><p>MakeReady is unavailable for a moment. Please try again shortly.</p></body></html>
```

- The viewer, moved from `packages/server/src/lib/member-viewer.ts:25-36`: `express.static(viewerDir, { index: false })` at `/viewer`, `Cache-Control: public, max-age=31536000, immutable` for files under `assets/`; `GET` `/preview/lessons/:id`, `/preview/scheduled-lessons/:id` and `/preview/:token` send `<viewerDir>/index.html` with `Cache-Control: no-cache` (D14, D16).
- The page handler: when `pagePath(req.path)` is non-null — a method other than `GET`/`HEAD` answers `405` with `Allow: GET, HEAD`; otherwise `renderPage(page, req)` → `200` `text/html; charset=utf-8`, or `404` when no `renderPage` was given (D14).
- The request log writes one `console.log` line `<method> <path> <status> <ms>ms` per response, and none for a path starting with `/preview/` (D20).

**Pattern:**
- `packages/server/src/lib/member-viewer.ts:25-36` — the viewer's static options and cache headers.
- `packages/server/test/member-viewer.test.ts:12-25` — a temp viewer folder with `index.html` and `assets/app-abc123.js`.

**Tests:** every test starts its servers on `127.0.0.1` (standing trap: never `listen(0)` on `::`). Two fake upstreams are `node:http` servers answering JSON `{ upstream, method, url, headers, body }` and `Set-Cookie: connect.sid=s%3Aabc.sig; Path=/; HttpOnly; SameSite=Lax`; the app under test is `createApp(...).listen(0, '127.0.0.1')` driven by supertest.

- `the API proxy sets D20's headers and replaces X-Forwarded-For` (D20)

```ts
it("the API proxy sets D20's headers and replaces X-Forwarded-For (D20)", async () => {
  const res = await request(web).get('/api/lessons/1?x=1')
    .set('Host', 'app.makeready.org').set('X-Forwarded-For', '9.9.9.9, 203.0.113.7').set('X-Forwarded-Port', '80')
  expect(res.body.upstream).toBe('api')
  expect(res.body.url).toBe('/api/lessons/1?x=1')
  expect(res.body.headers.host).toBe('app.makeready.org')
  expect(res.body.headers['x-forwarded-host']).toBe('app.makeready.org')
  expect(res.body.headers['x-forwarded-proto']).toBe('https')
  expect(res.body.headers['x-forwarded-port']).toBe('443')
  expect(res.body.headers['x-forwarded-for']).toBe('203.0.113.7')
})
```

- `legacy gets the same headers, the full path and the request body` (D7, D20)

```ts
it('legacy gets the same headers, the full path and the request body (D7, D20)', async () => {
  const res = await request(web).post('/join-beta/application').set('Host', 'app.makeready.org')
    .type('form').send('name=Ann&phone=555')
  expect(res.body.upstream).toBe('legacy')
  expect(res.body.url).toBe('/join-beta/application')
  expect(res.body.method).toBe('POST')
  expect(res.body.body).toBe('name=Ann&phone=555')
  expect(res.body.headers.host).toBe('app.makeready.org')
  expect(res.body.headers['x-forwarded-port']).toBe('443')
})
```

- `D14's exceptions reach legacy` (D14)

```ts
it("D14's exceptions reach legacy (D14)", async () => {
  for (const path of ['/api/bible/kjv/john/3', '/api/member-session', '/preview/lesson/1', '/login']) {
    expect((await request(web).get(path).set('Host', 'app.makeready.org')).body.upstream).toBe('legacy')
  }
})
```

- `upstream Set-Cookie passes through unchanged` (D20)

```ts
it('upstream Set-Cookie passes through unchanged (D20)', async () => {
  const res = await request(web).get('/auth/me').set('Host', 'app.makeready.org')
  expect(res.headers['set-cookie']).toEqual(['connect.sid=s%3Aabc.sig; Path=/; HttpOnly; SameSite=Lax'])
})
```

- `a dead upstream answers the 502 page` (D20)

```ts
it('a dead upstream answers the 502 page (D20)', async () => {
  const dead = createApp({ apiUpstream: `http://127.0.0.1:${closedPort}`, legacyUpstream: `http://127.0.0.1:${closedPort}`, viewerDir })
  const server = dead.listen(0, '127.0.0.1')
  const res = await request(server).get('/login')
  server.close()
  expect(res.status).toBe(502)
  expect(res.headers['content-type']).toMatch(/^text\/html/)
  expect(res.text).toBe(BAD_GATEWAY_HTML)
})
```

- `/_web/health answers ok` (C4)

```ts
it('/_web/health answers ok (C4)', async () => {
  const res = await request(web).get('/_web/health')
  expect(res.status).toBe(200)
  expect(res.body).toEqual({ ok: true })
})
```

- `the viewer is served as the API serves it today` (D14, D16)

```ts
it('the viewer is served as the API serves it today (D14, D16)', async () => {
  for (const path of ['/preview/tok123', '/preview/lessons/L1', '/preview/scheduled-lessons/S1']) {
    const res = await request(web).get(path)
    expect(res.status).toBe(200)
    expect(res.headers['cache-control']).toBe('no-cache')
    expect(res.text).toContain('/viewer/assets/app-abc123.js')
  }
  const asset = await request(web).get('/viewer/assets/app-abc123.js')
  expect(asset.headers['cache-control']).toBe('public, max-age=31536000, immutable')
})
```

- `a non-GET to an owned page answers 405` (D14, C3)

```ts
it('a non-GET to an owned page answers 405 (D14, C3)', async () => {
  for (const path of ['/about', '/pages/privacy', '/']) {
    const res = await request(web).post(path)
    expect(res.status).toBe(405)
    expect(res.headers.allow).toBe('GET, HEAD')
  }
})
```

- `the request log never writes a /preview path` (D20)

```ts
it('the request log never writes a /preview path (D20)', async () => {
  const log = vi.spyOn(console, 'log').mockImplementation(() => {})
  await request(web).get('/preview/tok-secret-42')
  await request(web).get('/foo').set('Host', 'app.makeready.org')
  const lines = log.mock.calls.map((c) => c.join(' '))
  log.mockRestore()
  expect(lines.some((l) => l.includes('tok-secret-42'))).toBe(false)
  expect(lines.some((l) => l.startsWith('GET /foo '))).toBe(true)
})
```

- [ ] **Step 1: Write `server/app.test.ts`** with the fake upstreams, a temp viewer folder and a `closedPort` (listen on `127.0.0.1:0`, read the port, close).
- [ ] **Step 2: Run `cd packages/web && npx vitest run server/app.test.ts`, watch it fail** — `createApp` does not exist.
- [ ] **Step 3: Implement `paths.ts`, `proxy.ts`, `app.ts` and `index.ts`** to the Behaviour.
- [ ] **Step 4: Run `cd packages/web && npx vitest run && npm run build:server`, watch them pass**; then `API_UPSTREAM=http://127.0.0.1:9 LEGACY_UPSTREAM=http://127.0.0.1:9 PORT=5195 node server-dist/index.js` and `curl -s localhost:5195/_web/health` prints `{"ok":true}`.
- [ ] **Step 5: Commit** — `feat(web-app-hosting): web server proxies, viewer, health and 405 (C3, C4)`

### Task 4: The site's assets, copy and stylesheet build
App: web
Phase: 3
Recipe: test-driven-development
Decisions: D10, D14, D16, D19, D21

**Files:**
- Create: `packages/web/site/content/{home,for-leaders,for-members,about}.yaml` — copied unchanged from `~/www/makeready-legacy/resources/content/marketing/` (D10 (2)).
- Create: `packages/web/site/scss/**` — the whole of legacy `resources/css/` copied unchanged, tree and file names kept (`app.scss`, `marketing` partials, `components/`, `styles/`, `pages/`, `layouts/`, `card-depth.scss`, `compliance.scss`) (D10 (3)).
- Create: `packages/web/site/public/` — byte-for-byte copies of legacy `public/logo-mark.svg`, `social-share.png`, `favicon.ico`, `robots.txt`, `iphone-17-pro-max.png`, `screenshots/**`, `images/**` (D14).
- Create: `packages/web/scripts/build-site.mjs` — compiles `site/scss/app.scss` with `sass.compile` (style `compressed`, `loadPaths: [site/scss, site]`, mirroring legacy `vite.config.js:41-44`), writes `dist-site/site-<first 10 hex of sha256>.css` and `dist-site/manifest.json` `{ "site.css": "site-<hash>.css" }`, after emptying `dist-site/`.
- Modify: `packages/web/package.json` — `"build:site": "node scripts/build-site.mjs"`.
- Test: `packages/web/scripts/build-site.test.ts`.

**Interfaces:**
- Produces: `buildSite` — exported from `scripts/build-site.mjs`; takes `{ siteDir, outDir }`, returns `{ file, hash }`; the script runs it with `packages/web/site` and `packages/web/dist-site` when invoked directly.
- Produces: `dist-site/manifest.json` — key `site.css`, value the hashed file name; Task 5 reads it.

**Behaviour:**
- The copied YAML, SCSS and public files are byte-identical to legacy's — never reformatted (D10, D21).
- An `@use`/`@import` legacy resolved through Vite's `@` alias resolves to the same file here, through a sass importer mapping `@/` to `site/scss/` if any such import exists — the SCSS itself is not edited (D10 (3)).
- The output name carries the content hash, so `/site/*` can be served immutable (D14, D19).
- `dist-site/`, `server-dist/` stay git-ignored (Task 2).

**Tests:**
- `the site CSS compiles from the copied SCSS and carries the marketing rules` (D10)

```ts
it('the site CSS compiles from the copied SCSS and carries the marketing rules (D10)', async () => {
  const out = mkdtempSync(join(tmpdir(), 'site-css-'))
  const { file, hash } = await buildSite({ siteDir: join(webRoot, 'site'), outDir: out })
  expect(file).toBe(`site-${hash}.css`)
  expect(hash).toMatch(/^[0-9a-f]{10}$/)
  const css = readFileSync(join(out, file), 'utf8')
  for (const cls of ['.MarketingBody', '.MarketingNav', '.MarketingFaq', '.MarketingNav__links']) expect(css).toContain(cls)
  expect(JSON.parse(readFileSync(join(out, 'manifest.json'), 'utf8'))).toEqual({ 'site.css': file })
}, 60_000)
```

- `the copied assets and copy match legacy byte for byte` (D10, D14) — skipped when `~/www/makeready-legacy` is absent (CI)

```ts
const legacy = join(homedir(), 'www/makeready-legacy')
it.skipIf(!existsSync(legacy))('the copied assets and copy match legacy byte for byte (D10, D14)', () => {
  const pairs: [string, string][] = [
    ['site/content/home.yaml', 'resources/content/marketing/home.yaml'],
    ['site/scss/app.scss', 'resources/css/app.scss'],
    ['site/public/logo-mark.svg', 'public/logo-mark.svg'],
    ['site/public/favicon.ico', 'public/favicon.ico'],
    ['site/public/robots.txt', 'public/robots.txt'],
  ]
  for (const [ours, theirs] of pairs) expect(readFileSync(join(webRoot, ours)).equals(readFileSync(join(legacy, theirs)))).toBe(true)
  expect(listFiles(join(webRoot, 'site/scss'))).toEqual(listFiles(join(legacy, 'resources/css')))
  expect(listFiles(join(webRoot, 'site/public/screenshots'))).toEqual(listFiles(join(legacy, 'public/screenshots')))
})
```

- [ ] **Step 1: Copy the YAML, SCSS and public files** with `cp -R` from `~/www/makeready-legacy` (never through an editor).
- [ ] **Step 2: Write `scripts/build-site.test.ts`** (`listFiles` = sorted relative paths of every file under a folder).
- [ ] **Step 3: Run `cd packages/web && npx vitest run scripts/build-site.test.ts`, watch it fail** — `buildSite` does not exist.
- [ ] **Step 4: Implement `scripts/build-site.mjs`** and the `build:site` script.
- [ ] **Step 5: Run `cd packages/web && npx vitest run && npm run build:site`, watch them pass.**
- [ ] **Step 6: Commit** — `feat(web-app-hosting): site assets, copy and the hashed stylesheet build`

### Task 5: The ported templates and the per-request renderer
App: web
Phase: 3
Recipe: test-driven-development
Decisions: D3, D10, D14, D15, D21

**Files:**
- Create: `packages/web/site/templates/layouts/marketing.njk` — `layouts/marketing.blade.php`, tag for tag (D10 (1)), its nav script verbatim (D10 (4)).
- Create: `packages/web/site/templates/components/{hero,feature-card,iphone-shot,faq}.njk` — macros from `components/marketing/*.blade.php`; the hero's `<x-slot:visual>` → `{% call %}`/`caller()` and its `<h5>…</p>` kept as is (D10 (6)).
- Create: `packages/web/site/templates/pages/{home,for-leaders,for-members,about}.njk` — from `pages/marketing/*.blade.php`.
- Create: `packages/web/site/templates/pages/{privacy,terms,sms-opt-in}.njk` — from `compliance/*.blade.php`; sms-opt-in's carousel script verbatim (D10 (4)) and its `@php` carousel array as data in the template (D10 (6)).
- Create: `packages/web/site/templates/pages/contact.njk` — from `pages/contact.blade.php`; not a form.
- Create: `packages/web/server/render.ts` — `createRenderer`, `PAGES`, the FAQ cache.
- Modify: `packages/web/server/index.ts` — pass `renderPage` and `siteDirs` (`public` = `site/public`, `css` = `dist-site` served at `/site` with `Cache-Control: public, max-age=31536000, immutable`) to `createApp`.
- Test: `packages/web/server/render.test.ts`.

**Interfaces:**
- Consumes: `createApp` and its `renderPage`/`siteDirs` options, `webRoot` (Task 3); `pagePath`, `PAGE_PATHS` (Task 2); `dist-site/manifest.json` (Task 4).
- Produces: `PAGES` — maps each of the 12 `PAGE_PATHS` to `{ template, content, faqScope }` (`/pages/privacy` → the `/privacy` entry, likewise terms, sms-opt-in, contact).
- Produces: `createRenderer` — takes `{ siteDir, cssManifest, apiUpstream, fetch?: typeof fetch, now?: () => number }`, returns `{ renderPage }`, whose `renderPage` matches `createApp`'s option.
- Produces: `fetchFaqs` — takes a scope, returns the FAQ array (cached).

**Behaviour:**
- `PAGES`: `/` → `pages/home`, content `home`, scope `home`; `/for-leaders` → `for-leaders`, `for-leaders`, `for-leaders`; `/for-members` → `for-members` ×3; `/about` → `about` ×3; `/privacy`, `/terms`, `/sms-terms` → `pages/privacy`, `pages/terms`, `pages/sms-opt-in`, no content, no scope; `/contact` → `pages/contact`, none, none (legacy MarketingController.php:17-56, web.php:209-218).
- The context is legacy's: `content` (the YAML parsed with `yaml`), `faqs`, `current` (the request path, for `is-active` as legacy's `request()->is()`), `url`, `origin`, `title`, `description`, `og_title`, `og_description`, `css` (`/site/<hashed file>`) (D10 (6)).
- `origin` = `https://` + the request's `Host`; every `url()`/`asset()`/`route()` legacy renders becomes `origin` + the path (D10 (6)).
- `url` (`og:url`) = `origin` + the path with no query and no trailing slash (`/` stays `/`) (D15).
- `<html lang="en">`; no `csrf-token` meta, no `app.js` script, no `data-vue="ModalProvider"`; one stylesheet `<link rel="stylesheet" href="{{ css }}">` where `@vite` stood; the Google Fonts `<link>`s kept (D10 (5)).
- `session('error')` blocks are dropped (D10 (6)).
- The FAQ: `GET <apiUpstream>/public/faqs/<encodeURIComponent(scope)>` with `AbortSignal.timeout(3000)`, headers `Accept: application/json` and `User-Agent: Mozilla/5.0 (compatible; MakeReady-Web/1.0)`; the result is `body.faqs` only when the status is `200` and `body.success === true`, else `[]`; a throw or timeout → `[]`; each scope's result (including `[]`) is cached for 300 000 ms by `now()` (D15).
- A page whose `faqs` is empty renders no FAQ block, as legacy (D15).
- `/pages/*` render the same template as their alias; only `url` differs (D14).

**Tests:** a fake `fetch` returns `{ status, json }` per scope and counts calls; `now` is a mutable clock.

- `each page renders with its YAML copy` (D10)

```ts
it.each(['/', '/for-leaders', '/for-members', '/about'])('%s renders with its YAML copy (D10)', async (path) => {
  const html = await render(path)
  const yaml = parse(readFileSync(join(webRoot, `site/content/${PAGES[path].content}.yaml`), 'utf8'))
  const firstString = JSON.stringify(yaml).match(/"[^"]{12,}"/)![0].slice(1, -1)
  expect(html).toContain(escapeHtml(firstString))
  expect(html).toMatch(/^<!DOCTYPE html>\s*<html lang="en">/)
})
```

- `the compliance and contact pages render` (D14)

```ts
it.each(['/privacy', '/terms', '/sms-terms', '/contact'])('%s renders (D14)', async (path) => {
  const html = await render(path)
  expect(html).toContain('class="MarketingBody"')
  expect(html).not.toContain('<form')
})
```

- `the FAQ is shown on success and omitted on any failure` (D15)

```ts
it('the FAQ is shown on success and omitted on any failure (D15)', async () => {
  faqResponse = { status: 200, json: { success: true, faqs: [{ id: '1', question: 'Is it free?', answer: 'Yes.' }] } }
  expect(await render('/about')).toContain('Is it free?')
  for (const bad of [{ status: 500, json: {} }, { status: 200, json: { success: false, faqs: [{ question: 'Hidden?' }] } }, 'throw']) {
    faqResponse = bad; clock += 300_001
    const html = await render('/about')
    expect(html).not.toContain('MarketingFaq')
    expect(html).not.toContain('Hidden?')
  }
})
```

- `the FAQ call carries the timeout and a browser-like User-Agent, and is cached for 5 minutes` (D15)

```ts
it('the FAQ call carries the timeout and a browser-like User-Agent, and is cached for 5 minutes (D15)', async () => {
  await render('/'); await render('/')
  expect(fetchCalls).toHaveLength(1)
  expect(fetchCalls[0].url).toBe('http://api.test/public/faqs/home')
  expect(fetchCalls[0].init.headers['User-Agent']).toBe('Mozilla/5.0 (compatible; MakeReady-Web/1.0)')
  expect(fetchCalls[0].init.signal).toBeInstanceOf(AbortSignal)
  clock += 300_001
  await render('/')
  expect(fetchCalls).toHaveLength(2)
})
```

- `og:url is origin and path, without query or trailing slash` (D15)

```ts
it('og:url is origin and path, without query or trailing slash (D15)', async () => {
  expect(await render('/about/', 'app.makeready.org', '?utm=x')).toContain('<meta property="og:url" content="https://app.makeready.org/about">')
  expect(await render('/', 'staging.app.makeready.org')).toContain('<meta property="og:image" content="https://staging.app.makeready.org/social-share.png">')
})
```

- `is-active marks only the current nav link` (D10)

```ts
it('is-active marks only the current nav link (D10)', async () => {
  const html = await render('/for-leaders')
  expect(html).toMatch(/<a href="\/for-leaders" class="is-active">/)
  expect(html.match(/class="is-active"/g)).toHaveLength(1)
})
```

- `the dropped legacy pieces are absent and the hashed stylesheet is linked` (D10 (5))

```ts
it('the dropped legacy pieces are absent and the hashed stylesheet is linked (D10)', async () => {
  const html = await render('/')
  expect(html).not.toContain('csrf-token')
  expect(html).not.toContain('data-vue')
  expect(html).not.toContain('/build/')
  expect(html).toContain(`<link rel="stylesheet" href="/site/${manifest['site.css']}">`)
  expect(html).toContain('https://fonts.googleapis.com/css2?family=Inter')
})
```

- `a /pages alias renders its page, differing only in og:url` (D14)

```ts
it('a /pages alias renders its page, differing only in og:url (D14)', async () => {
  for (const [alias, page] of [['/pages/privacy', '/privacy'], ['/pages/terms', '/terms'], ['/pages/sms-opt-in', '/sms-terms'], ['/pages/contact', '/contact']]) {
    const strip = (h: string) => h.replace(/<meta property="og:url"[^>]*>/, '')
    expect(strip(await render(alias))).toBe(strip(await render(page)))
  }
})
```

- `the wired app serves a page, its stylesheet and an asset` (D14)

```ts
it('the wired app serves a page, its stylesheet and an asset (D14)', async () => {
  expect((await request(site).get('/about').set('Host', 'app.makeready.org')).status).toBe(200)
  const css = await request(site).get(`/site/${manifest['site.css']}`)
  expect(css.status).toBe(200)
  expect(css.headers['cache-control']).toBe('public, max-age=31536000, immutable')
  expect((await request(site).get('/logo-mark.svg')).status).toBe(200)
})
```

- [ ] **Step 1: Read the legacy Blade files named under Files, `MarketingController.php:17-56` and `ApiService.php:29-36,60`** before porting.
- [ ] **Step 2: Write `server/render.test.ts`** (`render(path, host = 'app.makeready.org', query = '')` calls `renderPage` with a minimal request carrying `path`, `originalUrl` and the `Host` header; `site` = `createApp` wired as `index.ts` wires it, listening on `127.0.0.1`; it runs `buildSite` into a temp folder first).
- [ ] **Step 3: Run `cd packages/web && npx vitest run server/render.test.ts`, watch it fail.**
- [ ] **Step 4: Port the 13 templates and implement `server/render.ts`**, then wire it in `server/index.ts`.
- [ ] **Step 5: Run `cd packages/web && npx vitest run && npm run build:site && npm run build:server`, watch them pass.**
- [ ] **Step 6: Commit** — `feat(web-app-hosting): marketing pages ported to Nunjucks, rendered per request`

### Task 6: The identity check against today's app.makeready.org
App: web
Phase: 3
Recipe: test-driven-development
Decisions: D3, D10, D17, D24

**Files:**
- Create: `packages/web/scripts/site-identity.mjs` — shared by the capture script and the spec: `SITE_PAGES`, `WIDTHS`, `slug`, `referenceName`, `preparePage`, `headElements`, `normalizeHead`.
- Create: `packages/web/scripts/capture-site-reference.mjs` — run by hand once (here, by this task), never in a gate: loads each page from `https://app.makeready.org` with Playwright chromium and writes the references (D17).
- Create: `packages/web/site/reference/<slug>-<width>.png` and `<slug>-head.json` — the committed references, `slug` = `home` for `/`, else the path without its slash.
- Create: `packages/web/e2e/site-identity.spec.ts` — the comparison against the built Web server.
- Modify: `packages/web/playwright.config.ts` — `webServer` becomes an array (today's entry, plus the site server); the three existing projects add `testIgnore` for `site-identity.spec.ts`; a fourth project `site-identity` (D24).
- Test: `packages/web/scripts/site-identity.test.ts` — the head normalisation.

**Interfaces:**
- Consumes: the built server (`npm run build:site && npm run build:server`, Tasks 3–5) and its `/_web/health`.
- Produces: `SITE_PAGES` — `['/', '/for-leaders', '/for-members', '/about', '/privacy', '/terms', '/sms-terms', '/contact']`; `WIDTHS` — `[1440, 900, 390]`.
- Produces: `slug` — takes a page path, returns `home` for `/`, else the path without its leading slash; `referenceName` — takes a path and a width, returns `<slug>-<width>.png`.
- Produces: `preparePage` — takes a Playwright page, resolves when it is ready to capture.
- Produces: `headElements` — takes a page and an HTML string, returns the `outerHTML` of each child of the parsed `<head>`, in order.
- Produces: `normalizeHead` — takes that list, returns it with D17's allowed differences removed.

**Behaviour:**
- `preparePage`, in this order: remove every `.MarketingFaq` element; scroll to the bottom in 400 px steps; await every `img` reaching `complete`; await `document.fonts.ready`; `scrollTo(0, 0)`; wait two animation frames (D17).
- Viewport `{ width, height: 900 }`, `deviceScaleFactor: 1`, chromium, full-page PNG (D17).
- `headElements` parses the raw response HTML with `DOMParser` inside the page (so scripts never alter it) (D17).
- `normalizeHead` drops: `<link>` elements whose `href` contains `/build/` or `/site/`; `<script>` elements whose `src` contains `/build/` or `/site/`; the `csrf-token` meta; and replaces `https?://<host>` with `ORIGIN` in the `content` of `og:url`, `og:image` and `twitter:image` only. Nothing else is dropped or rewritten (D10 (5), D17).
- The spec fails on more than 0.1 % differing pixels per page and width (`toHaveScreenshot(name, { fullPage: true, maxDiffPixelRatio: 0.001 })`, `snapshotPathTemplate: 'site/reference/{arg}{ext}'` on the project), and on any difference between the normalised head lists (D17).
- The `site-identity` project: `testMatch: /site-identity\.spec\.ts$/`, `use: { ...devices['Desktop Chrome'], baseURL: 'http://127.0.0.1:5191' }`; its `webServer` runs `npm run build:site && npm run build:server && node server-dist/index.js` with `PORT=5191`, `API_UPSTREAM=http://127.0.0.1:9`, `LEGACY_UPSTREAM=http://127.0.0.1:9`, `url: 'http://127.0.0.1:5191/_web/health'`, `reuseExistingServer: false`; the spec `test.skip(process.platform !== 'darwin', 'references are macOS renders')` (D24).
- **build-time risk F9** (this task settles it): both sides load Google Fonts. If they are unreachable where the spec runs, route `fonts.googleapis.com`/`fonts.gstatic.com` to committed copies under `packages/web/e2e/fixtures/site-fonts/` in the spec only (`page.route`), and record that in the commit body.
- **build-time risk F10** (this task settles it): if a pixel diff traces to the dropped `app.js` CSS chunk (primeicons, `:root{--primary-…}`), fetch that chunk from the live site's `/build/assets/app-*.css`, commit it byte for byte as `site/public/site/app-chunk.css`, and link it as a second stylesheet after `{{ css }}` in the layout (D10 (5)); otherwise add nothing.

**Tests:**
- `normalizeHead removes only D17's allowed differences` (D17)

```ts
it("normalizeHead removes only D17's allowed differences (D17)", () => {
  const legacy = ['<meta charset="UTF-8">', '<meta name="csrf-token" content="abc">', '<title>About — MakeReady</title>',
    '<meta property="og:url" content="https://app.makeready.org/about">', '<meta property="og:image" content="https://app.makeready.org/social-share.png">',
    '<link rel="preload" as="style" href="https://app.makeready.org/build/assets/app-1.css">', '<link rel="stylesheet" href="https://app.makeready.org/build/assets/app-1.css">',
    '<script type="module" src="https://app.makeready.org/build/assets/app-2.js"></script>', '<link href="https://fonts.googleapis.com/css2?family=Inter" rel="stylesheet">']
  const ours = ['<meta charset="UTF-8">', '<title>About — MakeReady</title>',
    '<meta property="og:url" content="https://127.0.0.1:5191/about">', '<meta property="og:image" content="https://127.0.0.1:5191/social-share.png">',
    '<link rel="stylesheet" href="/site/site-0123456789.css">', '<link href="https://fonts.googleapis.com/css2?family=Inter" rel="stylesheet">']
  expect(normalizeHead(ours)).toEqual(normalizeHead(legacy))
  expect(normalizeHead(['<title>Other</title>'])).not.toEqual(normalizeHead(['<title>About — MakeReady</title>']))
  expect(normalizeHead(['<link rel="icon" href="/logo-mark.svg">'])).toEqual(['<link rel="icon" href="/logo-mark.svg">'])
})
```

- `every page matches today's app.makeready.org at 1440, 900 and 390` (D3, D17) — in `e2e/site-identity.spec.ts`

```ts
for (const path of SITE_PAGES) for (const width of WIDTHS) {
  test(`${path} at ${width} matches today's app.makeready.org (D3, D17)`, async ({ page }) => {
    await page.setViewportSize({ width, height: 900 })
    const res = await page.goto(path)
    expect(res!.status()).toBe(200)
    await preparePage(page)
    await expect(page).toHaveScreenshot(referenceName(path, width), { fullPage: true, maxDiffPixelRatio: 0.001 })
  })
}
for (const path of SITE_PAGES) {
  test(`${path} has today's <head> (D3, D17)`, async ({ page, request }) => {
    await page.goto('about:blank')
    const ours = normalizeHead(await headElements(page, await (await request.get(path)).text()))
    const theirs = normalizeHead(JSON.parse(readFileSync(join(webRoot, 'site/reference', `${slug(path)}-head.json`), 'utf8')))
    expect(ours).toEqual(theirs)
  })
}
```

- [ ] **Step 1: Write `scripts/site-identity.test.ts` and the helpers' signatures; run `cd packages/web && npx vitest run scripts/site-identity.test.ts`, watch it fail.**
- [ ] **Step 2: Implement `scripts/site-identity.mjs`; run the same command, watch it pass.**
- [ ] **Step 3: Write `capture-site-reference.mjs` and run it once: `cd packages/web && node scripts/capture-site-reference.mjs`** — 24 PNGs and 8 head files under `site/reference/`. Look at two of the PNGs to confirm the FAQ is gone and images loaded.
- [ ] **Step 4: Write `e2e/site-identity.spec.ts` and the `playwright.config.ts` changes; run `cd packages/web && npx playwright test --project=site-identity`, watch it fail or pass** — on a failure, read the diff images under `test-results/`, settle F9/F10 as written above, and fix the template that drifted (never the reference).
- [ ] **Step 5: Run `cd packages/web && npx playwright test && npx vitest run && npx tsc --noEmit`, watch them pass** — the existing viewer projects included.
- [ ] **Step 6: Commit** — `test(web-app-hosting): the public site is pixel-identical to app.makeready.org (D17)`, references included.

### Task 7: The Web image
App: web
Phase: 4
Recipe: test-driven-development
Decisions: D16, D19

**Files:**
- Create: `packages/web/Dockerfile` — node:20-slim, built from the repo root.
- Modify: `.dockerignore` — add `packages/web/site/reference`, `packages/web/dist-site`, `packages/web/server-dist`.
- Test: `packages/web/scripts/dockerfile.test.ts` — the Dockerfile's load-bearing lines.

**Interfaces:**
- Consumes: the scripts `build`, `build:site`, `build:server`, `start` (Tasks 2, 4) and `webRoot`-relative `site/`, `dist/`, `dist-site/` (Tasks 3–5).
- Produces: the image's contract — listens on `$PORT`, reads `API_UPSTREAM` and `LEGACY_UPSTREAM`, health at `/_web/health` (D19).

**Behaviour:**
- Copies `package.json`, `package-lock.json`, `scripts/restore-workspace-deps.mjs` and the four workspace manifests (`packages/{server,document,web,viewer-core}/package.json`) before `npm ci -w packages/web -w packages/document -w packages/viewer-core`, as `packages/server/Dockerfile:18-26` (D19; **build-time risk F11** — this task settles it).
- Then copies `packages/document`, `packages/viewer-core`, `packages/web` and runs, in order, `npm run build -w packages/document`, `npm run build -w packages/web`, `npm run build:site -w packages/web`, `npm run build:server -w packages/web` (D19).
- `WORKDIR /app/packages/web`, `ENV NODE_ENV=production`, `CMD ["node", "server-dist/index.js"]` (D19).
- The references never enter the build context (D19).

**Tests:**
- `the Dockerfile installs from the workspace manifests and runs the built server` (D19, F11)

```ts
it('the Dockerfile installs from the workspace manifests and runs the built server (D19, F11)', () => {
  const df = readFileSync(join(webRoot, 'Dockerfile'), 'utf8')
  expect(df).toMatch(/^FROM node:20-slim/m)
  for (const m of ['package.json package-lock.json', 'scripts/restore-workspace-deps.mjs', 'packages/server/package.json',
    'packages/document/package.json', 'packages/web/package.json', 'packages/viewer-core/package.json']) expect(df).toContain(m)
  for (const s of ['npm run build -w packages/document', 'npm run build -w packages/web', 'npm run build:site -w packages/web', 'npm run build:server -w packages/web']) expect(df).toContain(s)
  expect(df).toContain('CMD ["node", "server-dist/index.js"]')
  expect(df.indexOf('npm ci')).toBeLessThan(df.indexOf('COPY packages/web ./packages/web'))
})
```

- `the build context excludes the references and build outputs` (D19)

```ts
it('the build context excludes the references and build outputs (D19)', () => {
  const ignore = readFileSync(join(webRoot, '../../.dockerignore'), 'utf8').split('\n')
  for (const p of ['packages/web/site/reference', 'packages/web/dist-site', 'packages/web/server-dist']) expect(ignore).toContain(p)
})
```

- [ ] **Step 1: Write `scripts/dockerfile.test.ts`; run `cd packages/web && npx vitest run scripts/dockerfile.test.ts`, watch it fail.**
- [ ] **Step 2: Write `packages/web/Dockerfile` and the `.dockerignore` lines; run the same command, watch it pass.**
- [ ] **Step 3: Prove it (F11)** — from the repo root `docker build -f packages/web/Dockerfile -t makeready-webapp:local .`, then `docker run --rm -d -p 5196:8080 -e PORT=8080 -e API_UPSTREAM=http://127.0.0.1:9 -e LEGACY_UPSTREAM=http://127.0.0.1:9 --name webapp-check makeready-webapp:local`, `curl -sf localhost:5196/_web/health` prints `{"ok":true}` and `curl -s -o /dev/null -w '%{http_code}' localhost:5196/about` prints `200`; `docker rm -f webapp-check`. Quote both outputs in the report.
- [ ] **Step 4: Commit** — `build(web-app-hosting): the makeready-webapp image`

### Task 8: The staging workflow, the promote option, the API trigger and CI
App: web
Phase: 4
Recipe: test-driven-development
Decisions: D4, D5, D6, D11, D22, D24, D25, D26

**Files:**
- Create: `.github/workflows/build-web-image.yml` — mirrors `build-api-image.yml`: GHCR image `makeready-webapp`, `file: packages/web/Dockerfile`, staging deploy through Railway GraphQL on `WEBAPP_SERVICE_ID`.
- Modify: `.github/workflows/promote.yml` — option `Web (app.makeready.org)` and its step.
- Modify: `.github/workflows/build-api-image.yml:26-33` — D26's exclusions.
- Modify: `.github/workflows/ci.yml` (web job, `:31-56`) — `Build site` (`npm run build:site`) and `Build server` (`npm run build:server`) steps after `Build`, in `packages/web`.
- Modify: `docs/features/_archive/preview-hosting/SPEC.md` — D1 and D4 rows gain `**Superseded 2026-12-18** (web-app-hosting D6): the viewer moves to the Web service on the app host and MEMBER_APP_URL becomes the app host` (D6; PROGRAM.md P1/P2 already carry D4/D5's notes).
- Test: `packages/web/scripts/workflows.test.ts` — parses the four workflows with `yaml`.

**Interfaces:**
- Consumes: `packages/web/Dockerfile` (Task 7).
- Produces: the `Build Web Image` workflow and the `Web (app.makeready.org)` promote option, both keyed on the env `WEBAPP_SERVICE_ID`.

**Behaviour:**
- `build-web-image.yml` triggers on `push` to `main` with `paths` exactly: `packages/web/**`, `packages/document/**`, `packages/viewer-core/**`, `package-lock.json`, `.dockerignore`, `scripts/restore-workspace-deps.mjs`, `.github/workflows/build-web-image.yml`; plus `workflow_dispatch` (D11, D26).
- Its env: `IMAGE: ghcr.io/${{ github.repository_owner }}/makeready-webapp`, `STG_ENV_ID: "2175d60b-5e6e-49e1-bee1-5a4903ae1920"`, `WEBAPP_SERVICE_ID: ""` with the comment `# set by the owner after creating the Web service (web-app-hosting D22 step 1)` (D25).
- Its deploy step, before any mutation: `WEBAPP_SERVICE_ID` empty → `echo "::notice::WEBAPP_SERVICE_ID is unset — image pushed, staging deploy skipped (web-app-hosting D22)"` and `exit 0`; equal to `6cb4987b-0344-4e4c-85bd-7490eb0e22d1` → `echo "::error::WEBAPP_SERVICE_ID is the legacy service — refusing to deploy over it (web-app-hosting D25)"` and `exit 1` (D25). The image build and push always run.
- `promote.yml`: `options` gains `Web (app.makeready.org)`; a step `if: contains(github.event.inputs.service, 'Web')` promotes staging's `source.image` of `WEBAPP_SERVICE_ID` to production exactly as the API step does, with the same two guards (unset → `::error::` and `exit 1` here, since a promote with no service is a mistake; legacy id → `exit 1`); env gains `WEBAPP_SERVICE_ID: ""`. The header comment's "API only" lines are updated to name the Web image (D11, D25).
- `build-api-image.yml` `paths` gains `!packages/web/site/**`, `!packages/web/server/**`, `!packages/web/Dockerfile`, `!packages/web/tsconfig.server.json`, after `packages/web/**` (D26).
- The agent changes no Railway, DNS or Google setting (D22).

**Tests:**
- `build-web-image runs on D26's paths, builds makeready-webapp and guards the service id` (D11, D25, D26)

```ts
it("build-web-image runs on D26's paths, builds makeready-webapp and guards the service id (D11, D25, D26)", () => {
  const wf = load('build-web-image.yml')
  expect(wf.on.push.branches).toEqual(['main'])
  expect(wf.on.push.paths).toEqual(['packages/web/**', 'packages/document/**', 'packages/viewer-core/**', 'package-lock.json',
    '.dockerignore', 'scripts/restore-workspace-deps.mjs', '.github/workflows/build-web-image.yml'])
  expect(wf.env.IMAGE).toBe('ghcr.io/${{ github.repository_owner }}/makeready-webapp')
  expect(wf.env.WEBAPP_SERVICE_ID).toBe('')
  const text = raw('build-web-image.yml')
  expect(text).toContain('file: packages/web/Dockerfile')
  expect(text).toContain('6cb4987b-0344-4e4c-85bd-7490eb0e22d1')
  expect(text).not.toMatch(/makeready-web[:"'\s]/)
})
```

- `promote offers the Web option with the same guards` (D11, D25)

```ts
it('promote offers the Web option with the same guards (D11, D25)', () => {
  const wf = load('promote.yml')
  expect(wf.on.workflow_dispatch.inputs.service.options).toEqual(['API (api.makeready.org)', 'Web (app.makeready.org)'])
  const step = wf.jobs.promote.steps.find((s: any) => String(s.if).includes("'Web'"))
  expect(step.run).toContain('WEBAPP_SERVICE_ID')
  expect(step.run).toContain('6cb4987b-0344-4e4c-85bd-7490eb0e22d1')
})
```

- `the API image ignores site and web-server edits` (D26)

```ts
it('the API image ignores site and web-server edits (D26)', () => {
  const paths = load('build-api-image.yml').on.push.paths
  for (const p of ['!packages/web/site/**', '!packages/web/server/**', '!packages/web/Dockerfile', '!packages/web/tsconfig.server.json']) expect(paths).toContain(p)
  expect(paths.indexOf('!packages/web/site/**')).toBeGreaterThan(paths.indexOf('packages/web/**'))
})
```

- `CI's web job builds the site and the server` (D24)

```ts
it("CI's web job builds the site and the server (D24)", () => {
  const runs = load('ci.yml').jobs['web-build-test'].steps.map((s: any) => s.run)
  expect(runs).toContain('npm run build:site')
  expect(runs).toContain('npm run build:server')
})
```

- [ ] **Step 1: Write `scripts/workflows.test.ts`** (`load(name)` parses `.github/workflows/<name>` from the repo root with `yaml`, `raw(name)` reads it as text); run `cd packages/web && npx vitest run scripts/workflows.test.ts`, watch it fail.
- [ ] **Step 2: Write `build-web-image.yml`, then the `promote.yml`, `build-api-image.yml` and `ci.yml` edits** to the Behaviour.
- [ ] **Step 3: Run the same command, watch it pass**; then `npx --yes @action-validator/cli .github/workflows/build-web-image.yml` if it is available offline, else `node -e` parsing each file with `yaml` — report which ran.
- [ ] **Step 4: Mark preview-hosting D1 and D4 superseded** in the archived SPEC as written under Files.
- [ ] **Step 5: Run `cd packages/web && npx vitest run`, watch it pass.**
- [ ] **Step 6: Commit** — `ci(web-app-hosting): Web image to staging, promote option, API trigger exclusions`
