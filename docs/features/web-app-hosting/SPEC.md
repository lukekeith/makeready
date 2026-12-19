# web-app-hosting — spec
> lg · no ticket

## Idea

**Why.** Preview and desktop links point at `api.makeready.org`, because the API serves the lesson
viewer from its own origin (preview-hosting D1). `app.makeready.org` is still the frozen Laravel app,
and the new web app (`packages/web`) has no home of its own. The owner wants the new web app's
infrastructure started now, on `app.makeready.org` and `staging.app.makeready.org`, so lesson links are
`app.makeready.org` links. Nothing a visitor can see without signing in may change.

**What success looks like.**
- A leader's Preview (iPhone) and Copy desktop link open `https://app.makeready.org/preview/...`, and the
  lesson plays exactly as it does today.
- Every public page looks pixel-for-pixel as it does today, served by the new web service: home, For
  Leaders, For Members, About, Privacy, Terms, SMS Terms and Contact.
- Every other page the old app serves keeps working on the same address, untouched, with nothing
  repointed and no Google redirect URI changed for them:
  - the SMS invite links (`/join/...`);
  - member sign-in (`/login`);
  - the beta application (`/join-beta`);
  - the member area;
  - the leader web app (`/admin`).
- Staging gets each change on every push to `main`, and production gets it through `promote.yml`, as
  the API does.

**In your words.**
- "start on the new infrastructure for the web app, that will run on app.makeready.org and staging.app.makeready.org" → D1, D9, D11
- "so we can generate preview links on app.makeready.org" → D2
- "the most important thing I want to preserve is the front facing website on app.makeready.org, I want this to be identical to what it is now. This is what the public can see without authenticating." → D3, D7, D10, D17
- "the new structure is not laravel, I think we specced it out already." → D4, D19

**The concept.** A new Railway service, **Web**, answers `app.makeready.org`. It owns a closed list of
paths: the ported marketing pages and their assets, and the lesson viewer (`/preview/lessons/*`,
`/preview/scheduled-lessons/*`, `/preview/<token>`, `/viewer/*`).
It proxies `/api/*` and `/auth/*` to the API, so the session cookie lands on `app.makeready.org` and
the viewer's requests stay same-origin. Every other path passes through, unchanged, to the frozen
Laravel service, which keeps running on an internal Railway address.

```mermaid
flowchart LR
  B[Browser / iPhone WKWebView] --> W[Web service · app.makeready.org]
  W -- "/, /for-leaders, …, /pages/*  (ported, identical)" --> W
  W -- "/preview/lessons|scheduled-lessons/*, /preview/<token>, /viewer/*  (lesson viewer)" --> W
  W -- "/api/*, /auth/*" --> A[API · api.makeready.org]
  W -- "everything else: /join/*, /login, /join-beta, /member/*, /admin/*, /preview/lesson|study|activity/*, …" --> L[Legacy Laravel · internal address]
  A -- "preview / desktop link url = MEMBER_APP_URL/preview/…" --> B
```

**How it fits today.**
- **What `app.makeready.org` serves today.** It is the legacy Laravel 8.3 app: nginx, php-fpm and the
  scheduler in one container[^1].
  - The marketing pages are Blade templates on `layouts.marketing`, with copy in YAML and the shared
    stylesheet `app.scss` (which pulls in `marketing.scss`). The home page's FAQ is read from the API's
    `GET /public/faqs/:scope` at request time and omitted when that fails[^2].
  - Everything else it serves is functional: `/join/*`, `/login`, `/join-beta`, `/member/*`,
    `/admin/*`, and the leader previews `/preview/lesson/*`, `/preview/study/*` and
    `/preview/activity/*` that the iPhone app opens on this host[^10].
- **What depends on that host.**
  - The API builds invite links on it[^3].
  - Twilio's A2P registration cites `/pages/privacy`, `/pages/terms`, `/pages/sms-opt-in` and the join
    opt-in step[^4].
  - Google has the `/join-beta` and `/admin` callbacks registered on it[^4].
- **How the API serves the viewer today.** It builds `packages/web` into its image (`base: '/viewer/'`)
  and mounts `/viewer/*` and `/preview/*`[^5].
  - `MEMBER_APP_URL` is the API's own origin. It sets the token link, the desktop link and the desktop
    Google callback[^6].
  - Its origin is already admitted by CORS[^7], and the session cookie is host-only[^7].
- **The iPhone app.** It opens whatever `url` the API returns, with no host check[^8]. It also builds
  app-host URLs itself from `Configuration.clientBaseURL`: join links and legacy's
  `/preview/lesson|study|activity/*` pages[^10]. It has no associated domains.
- **Deploys.** `promote.yml` promotes the API only, and the web image workflow was deleted
  (repo-reorg D3)[^9].

**Approaches considered.**
- **Chosen: share the domain, with the new Web service as the router** (D7, D9). Nothing public
  changes or breaks, and the legacy pieces retire one at a time as the member experience replaces them.
- Rejected: moving legacy to its own host. Visible address changes, new Google redirect URIs, and the
  A2P opt-in address changes.
- Rejected: rebuilding the legacy flows in React now. The largest option, and it retires the leader
  web app.
- Rejected: the API answering on `app.makeready.org`. The site would ship only with the API, and the
  API would become a Laravel proxy.
- Rejected: rebuilding the marketing pages in React. Drift, and it needs prerendering for search
  engines.

[^1]: ~/www/makeready-legacy/Dockerfile · entrypoint.sh · nginx.conf
[^2]: legacy routes/web.php:29-32,209-218 · MarketingController.php:14-54 · resources/views/layouts/marketing.blade.php · resources/content/marketing/*.yaml · resources/css/app.scss:308 · resources/css/pages/marketing.scss
[^3]: packages/server/src/routes/groups.ts:713 · enrollments.ts:1791 (both hardcode `https://app.makeready.org`) · join.ts:84,131,182,229,308 · lib/og-meta.ts:13 · routes/sms.ts:297
[^4]: legacy TWILIO_A2P_COMPLIANCE.md:93-109 · JoinBetaController.php:36,58 · .env.example GOOGLE_REDIRECT_URI
[^5]: packages/server/Dockerfile:36-39,93-94 · packages/server/src/lib/member-viewer.ts:21-38 · packages/web/vite.config.ts:8
[^6]: packages/server/src/services/lesson-preview.service.ts:29-46 · desktop-preview.service.ts:78,90 · desktop-sign-in.ts:8-39
[^7]: packages/server/src/index.ts:137 (trust proxy 1) · :193-228 (CORS; MEMBER_APP_URL origin admitted at :208-216) · :273-297 (session cookie, domain undefined)
[^8]: packages/iphone/MakeReady/UI2/Viewer/LessonPreviewWebView.swift:72-76 · LessonPreviewHost.swift:81,144-147
[^9]: .github/workflows/promote.yml:10-25 · build-api-image.yml:21-72 · docs/features/_archive/repo-reorg/SPEC.md:104
[^10]: legacy routes/web.php:82-99 · packages/iphone/MakeReady/Configuration.swift:254-266 · EditDay.swift:1152,1254 · ProgramHomePage.swift:1074 · EnrollmentActionMenu.swift:154 · ReadActivityPreviewModal.swift:123

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `MEMBER_APP_URL` becomes the app host on each environment (setting only), so links follow. `/preview/*` and `/viewer/*` on the API host redirect (302) to `MEMBER_APP_URL` once its host differs; until then the API serves the viewer as today. `trust proxy` stays 1 (D20) | §server |
| web | ✅ | A Node server and Dockerfile for the new Web service: the routing table, the API and legacy proxies, the ported marketing pages and assets, and the viewer served as today. Plus a deploy workflow and promote option | §web |
| iphone | ⬜ | No change. Preview and Copy desktop link open the `url` the API returns, and the WebView has no host check and follows redirects (LessonPreviewWebView.swift:72-76, LessonPreviewHost.swift:144-147). It also opens app-host URLs it builds itself (`Configuration.clientBaseURL`, Configuration.swift:254-266): join links and legacy's `/preview/lesson|study|activity/*`, all of which D14 keeps on legacy, unchanged. No associated domains; ATS has only localhost exceptions | — |

**Sequencing:**
1. The contract is settled.
2. web phase: the Web service is built, deployed to staging, and checked on its Railway address.
3. The owner moves `staging.app.makeready.org` to it and sets staging's `MEMBER_APP_URL`.
4. server phase: the API's redirect guard (D18). It does nothing until an environment's
   `MEMBER_APP_URL` is switched, so the two phases can merge and deploy in either order.
5. The E2E walk on staging.
6. Promote both, with the owner's production cutover steps (D22).

**Backward compatibility:**
- **Released iPhone builds.**
  - 2.4.0 opens the native viewer and never sees these links.
  - 2.4.1 opens the `url` the API returns, so it gets the app host and nothing else changes.
  - A 2.4.1 token link issued just before the switch (15-minute life) is redirected (D18).
  - Every released build's leader previews (`/preview/lesson|study|activity/*` on the app host) and
    join links still reach legacy through the pass-through (D14).
- **Old links.** Desktop links already copied or bookmarked on `api.makeready.org/preview/lessons/...`
  keep working through the redirect (D18).
- **Invite links** are untouched.

**Blast radius:**
- Every visitor to `app.makeready.org`, since all its traffic now passes through the Web service.
- The legacy app now sees requests arrive through a proxy. Host and scheme are preserved (D20).
- The API's rate limiter keys on the client IP (D20).
- The A2P pages, which are ported identically (D10).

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
| D1 | Where the new web app runs | The Web service answers `app.makeready.org` (production) and `staging.app.makeready.org` (staging). Rejected: a new subdomain such as `preview.makeready.org` (the owner wants the app domain itself) | brief pasted 2026-12-18 |
| D2 | Preview links on the app host | The API's `MEMBER_APP_URL` is `https://app.makeready.org` on production and `https://staging.app.makeready.org` on staging. Token links, desktop links and the desktop Google callback (`<MEMBER_APP_URL>/auth/google/callback`) follow it with no code change. `MEMBER_APP_URL` is a bare origin (scheme + host, no path); D18's redirect keeps only its origin. Rejected: hardcoding the host in code (the setting already drives all three) | brief pasted 2026-12-18 |
| D3 | The public site stays identical | Every page in D14's marketing list renders pixel-identical to today's `app.makeready.org`, with the same `<head>` (title, description, OG/Twitter tags, icon), at widths 1440, 900 and 390, enforced by D17. Rejected: a refresh during the move (the screenshots and the new section are home-lesson-showcase) | brief pasted 2026-12-18 |
| D4 | member-experience P2 superseded | The new web app is deployed now, to `app.makeready.org` and `staging.app.makeready.org`, without waiting for the whole member experience. PROGRAM.md P2 is marked superseded by this row. Rejected: keeping P2 (preview links would stay on the API host) | (assumed at brainstorm) 2026-12-18 |
| D5 | member-experience P1 and Out of scope superseded | The public marketing pages survive as they are, and switching `app.makeready.org` is in scope here. PROGRAM.md P1 and its Out-of-scope line are marked superseded by this row. Members still have no sign-in in the new app. Rejected: keeping P1 (the public site would be lost) | (assumed at brainstorm) 2026-12-18 |
| D6 | preview-hosting D1/D4 superseded | The viewer moves from the API origin to the Web service, and `MEMBER_APP_URL` becomes the app host (D2). Rejected: keeping links on `api.makeready.org` (the owner's goal is app-host links, and the viewer would stay coupled to API deploys) | (assumed at brainstorm) 2026-12-18 |
| D7 | Legacy's functional pages | The domain is shared. The Web service serves only D14's owned paths, sends `/api/*` and `/auth/*` to the API, and passes every other path to the legacy Laravel service, unchanged, on its internal Railway address. SMS invite links, the A2P URLs and the `/join-beta` and `/admin` Google callbacks stay as they are. Rejected: moving legacy to its own host (visible URL changes, new OAuth URIs, A2P opt-in URL changes); rebuilding the flows in React now (largest; retires the leader web app) | Luke 2026-12-18 |
| D8 | Signed-in legacy areas | `/member/*`, `/admin/*` and `/admin-legacy/*` stay reachable through the pass-through, frozen and unchanged. Rejected: retiring them now (the leader web app would stop) | Luke 2026-12-18 |
| D9 | Its own service | A new Railway service, **Web**, in the API's project, one per environment, runs the image built from `packages/web` (D19). The API hands the viewer over by redirect once each environment switches (D18). Rejected: the API answering on `app.makeready.org` (the site ships only with the API; the API becomes a Laravel proxy) | Luke 2026-12-18 |
| D10 | How identical is reached | The marketing pages are ported, not rebuilt: (1) each Blade template becomes a Nunjucks template, tag for tag, with `@extends`/`@section`/`@include`/components mapped to `extends`/`block`/`include`/macros; (2) it reads the same YAML copy files, copied unchanged; (3) the stylesheet the marketing layout loads is compiled from the same SCSS, copied unchanged (`app.scss` with the partials it imports, `marketing.scss` among them); (4) the inline scripts are copied verbatim: the layout's nav script and sms-opt-in's carousel script. (5) Legacy's `@vite` `app.js` bundle, its CSS chunk (`app-*.css`, primeicons and Vue component styles), `<div data-vue="ModalProvider">` and `<meta name="csrf-token">` are not carried over; these are the only DOM/`<head>` deviations allowed, and if D17 shows a pixel diff traced to the dropped CSS chunk, that chunk's CSS is added byte for byte as a second stylesheet (settled by the D17 task). (6) Blade-only constructs map as: `url()`/`asset()`/`route()` → absolute URLs built from the context's `origin` (`https://<Host>`); `@yield` fallback chains → per-page `title`, `description`, `og_title`, `og_description` in the context; the hero's `<x-slot:visual>` → `{% call %}`/`caller()`; sms-opt-in's `@php` carousel array → data; `session('error')` dropped (no legacy redirect to these pages flashes one); `lang="en"`; hero's malformed `<h5>…</p>` kept as is. No React on these pages. (Amended at audit 2026-12-18: (4) named only the nav script; (5) and (6) were unstated.) Rejected: rebuilding them in React (drift, needs prerendering) | Luke 2026-12-18 |
| D11 | Staging | Every push to `main` touching `packages/web`, `packages/document`, `packages/viewer-core` or the lock file builds the Web image and deploys it to the staging Web service. `promote.yml` gains a `Web (app.makeready.org)` option that promotes staging's image to production, as it does for the API. Rejected: a separate staging pipeline (the API's flow is the house pattern) | Luke 2026-12-18 (Build it now — my recommendation) |
| D12 | The cutover | D22's owner steps, staging first, then production after the E2E walk passes on staging. Rollback is moving the custom domain back to the legacy service, which this feature never changes. Rejected: a big-bang production switch (no rehearsal) | Luke 2026-12-18 (Build it now — my recommendation) |
| D13 | Split | The new home-page screenshots and the sticky lesson section are home-lesson-showcase, built on the ported home page after this ships. Rejected: one feature (preview links would wait on the showcase) | Luke 2026-12-18 |
| D14 | Path ownership | **Web serves:** `/`, `/for-leaders`, `/for-members`, `/about`, `/privacy`, `/terms`, `/sms-terms`, `/contact`, and `/pages/privacy`, `/pages/terms`, `/pages/sms-opt-in`, `/pages/contact`. It also serves their assets: `/logo-mark.svg`, `/social-share.png`, `/favicon.ico`, `/robots.txt`, `/iphone-17-pro-max.png`, `/screenshots/*`, `/images/*` and `/site/*` (the compiled CSS). Plus the viewer's paths — `/preview/lessons/*`, `/preview/scheduled-lessons/*` and the one-segment `/preview/<token>` — and `/viewer/*` and `/_web/health`. **To the API:** `/api/*` and `/auth/*`, except `/api/bible/<translation>/<book>/<chapter>` (exactly three segments) and `/api/member-session`, which are legacy's own routes and go to legacy; every other `/api/bible/*` goes to the API. **To legacy:** everything else, checked as explicit rules before Web's `/preview` rules: `/preview/lesson/*`, `/preview/study/*` and `/preview/activity/*` (legacy's leader previews, opened by released iPhone builds on `clientBaseURL`; legacy web.php:82-99) — and by fall-through `/investor`, `/slides`, `/join*`, `/login`, `/logout`, `/member/*`, `/admin*`, `/public/*`, `/build/*`, `/icons/*`, `/fonts/*`, `/docs/*`, `/themes/*`, `/offline.html`, `/sw.js`, `/manifest.webmanifest`, `/admin.webmanifest` and `/up`. One trailing slash on an owned page path is trimmed (legacy serves `/about/` too). A non-GET/HEAD request to an owned page path answers 405, as legacy does. The table lives in one module and is unit-tested path by path. (Amended at audit 2026-12-18: the first ruling gave Web all of `/preview/*`, which would have broken the released iPhone app's lesson, study and activity previews, and all of `/api/bible/*`.) Rejected: a pattern guess such as "everything not marketing is legacy" without a closed owned list (a new web route could shadow a legacy one unnoticed) | (assumed at spec) 2026-12-18 |
| D15 | Rendering and the FAQ | The Web server renders the D14 marketing pages per request from the compiled templates. It fetches the FAQ from the API's `GET /public/faqs/<page scope>` (`home`, `for-leaders`, `for-members`, `about`), caches each scope for 5 minutes, and omits the FAQ block when the call fails, exactly as legacy does. The fetch has a 3-second timeout and a browser-like `User-Agent`; it uses `faqs` only on HTTP 200 with `body.success === true`, else `[]` (legacy ApiService.php:29-36,60; server routes/public.ts:20-50). `og:url` is `origin + path` with no query and no trailing slash, as legacy's `url()->current()`. (Amended at audit 2026-12-18: timeout, success test and `og:url` form were unstated.) Rejected: a build-time FAQ snapshot (stale until the next deploy); a client-side fetch (the FAQ would need JavaScript) | (assumed at spec) 2026-12-18 |
| D16 | Where the code lives | `packages/web/site/` holds the templates, YAML, SCSS and assets. `packages/web/server/` holds the Node 20 Express server: the routing table, `http-proxy-middleware` proxies and the page renderer. `packages/web/Dockerfile` builds from the repo root (the viewer needs `packages/document` and `packages/viewer-core`). The viewer build stays at `base: '/viewer/'`. Rejected: a separate package for the site (one service, one image) | (assumed at spec) 2026-12-18 |
| D17 | The identity check | A committed capture script (`packages/web/scripts/capture-site-reference.mjs`, run once by hand, never in a gate) loads each D14 marketing page from the live `https://app.makeready.org` at 1440, 900 and 390 wide, **removes `.MarketingFaq` from the DOM**, scrolls to the bottom, waits for every `img.complete` and `document.fonts.ready`, and saves a full-page PNG plus the page's `<head>` under `packages/web/site/reference/`; those files are committed. A Playwright spec does the same against the built Web server, locally only (no network to the live site), and fails on more than 0.1% differing pixels per page, or on any `<head>` difference other than the stylesheet/script tags, the csrf-token meta (D10) and the host in `og:url`/`og:image`/`twitter:image`. FAQ markup is covered by the render unit test instead. (Amended at audit 2026-12-18: masking the FAQ left its height differing, since the test server has no FAQ data, so the check could not pass; lazy images and fonts were unwaited.) Rejected: eyeballing (the owner asked for identical) | (assumed at spec) 2026-12-18 |
| D18 | The API hands the viewer over, deploy-safe | A guard, `mountViewerRedirect(app)` in `member-viewer.ts`, registered in `index.ts` after botGuard and **before `cors()`**, and independent of whether the image has a viewer build: when `MEMBER_APP_URL` parses and its host differs from `req.get('host')`, `GET /preview/*` and `GET /viewer/*` on the API answer **302** to `new URL(MEMBER_APP_URL).origin + pathname + search`, where `pathname` and `search` come from `new URL(req.originalUrl, 'http://x')` — so an absolute-form request target can never redirect off-site. 302, not 301, so D12's rollback is never stranded by a browser-cached redirect; it becomes 301 in the follow-up that removes the viewer from the API image. (Amended at audit 2026-12-18: the first form compared protocol + host — a misread proto would loop — answered 301, ran after `cors()`, and `new URL(req.originalUrl, MEMBER_APP_URL)` took an absolute-form target's host, an open redirect.) Otherwise (unset, or the API's own origin) the API keeps serving the viewer exactly as today. So merging and pushing this feature changes nothing on an environment until the owner switches its `MEMBER_APP_URL` (D22 step 5), in whatever order the pieces deploy. The API image keeps building the viewer in this feature; removing it is a follow-up once production has cut over (Out of scope). Superseded 2026-12-18 before the go-ahead: the first ruling removed the viewer from the API image here, which would have broken Preview on any environment pushed before its cutover. Rejected: removing the viewer in this feature (deploy-order hazard); a 404 for old links (bookmarked desktop links would break) | (assumed at spec) 2026-12-18 |
| D19 | The Web image | `packages/web/Dockerfile` (node:20-slim) copies the same workspace manifests and `scripts/restore-workspace-deps.mjs` as `packages/server/Dockerfile:18-23` and runs `npm ci`, builds `packages/document`, the viewer (`npm run build` = `vite build`, unchanged, since the API image runs it too), the site CSS (`npm run build:site`, `sass` pinned to 1.98.x as legacy builds with) and the server (`npm run build:server` = `tsc -p tsconfig.server.json`, NodeNext, out to `server-dist/`), then runs `node server-dist/index.js` on `$PORT`. `.dockerignore` excludes `packages/web/site/reference`. (Amended at audit 2026-12-18: the first form ran `node server/index.js` on `.ts` sources nothing compiled.) Environment: `API_UPSTREAM` (the API's internal Railway URL), `LEGACY_UPSTREAM` (legacy's internal Railway URL), `PORT`. Health: `GET /_web/health` → 200 `{ ok: true }`. Rejected: nginx with a static build (the FAQ and `og:url` need a request-time render) | (assumed at spec) 2026-12-18 |
| D20 | Proxy headers | Both proxies run with `changeOrigin: false` and **without** `xfwd`, and set their headers explicitly: the incoming `Host` preserved (legacy builds its URLs and its Google redirect URIs from it), `X-Forwarded-Host: <incoming Host>`, `X-Forwarded-Proto: https`, `X-Forwarded-Port: 443`, and `X-Forwarded-For` **replaced** by Web's own `req.ip` (Web runs `trust proxy 1`, so that is the visitor as Railway's edge saw them). Upstream `Set-Cookie` headers pass through unchanged, so `connect.sid` lands host-only on the app host. The API's `trust proxy` stays `1`: through Web it reads the one XFF entry Web set; direct (`api.makeready.org`, the iPhone) it reads the edge's entry as today — so `req.ip` is the visitor on both paths and no client can spoof it. Proven on staging by a request-log check (D23 step 4). Web never logs `/preview/<token>` paths (as the API's request-logger.ts:28). An upstream that doesn't answer gets a plain 502 page. Rejected: rewriting `Host` to the upstream's (breaks legacy's URL generation); `xfwd` (appends `X-Forwarded-Port: 80` and `…,http`, which legacy's `trustProxies('*')` turns into `https://host:80/…` join-beta Google redirect URIs); raising the API's `trust proxy` to 2 (one count can't fit both paths — direct clients could then forge `req.ip` and dodge the 10/min auth and SMS-verify limiter). (Amended at audit 2026-12-18; supersedes the `TRUST_PROXY_HOPS` form.) | (assumed at spec) 2026-12-18 |
| D21 | Editing the public site from now on | The site's source of truth is `packages/web/site/`. The legacy copy of those templates is never edited again. Copy changes are edits to the YAML there. Rejected: editing legacy and re-porting (legacy is frozen) | (assumed at spec) 2026-12-18 |
| D22 | Owner steps (Railway, DNS, Google) | The owner does these in the dashboard, staging first: (1) create the Web service in the API's Railway project from the GHCR `makeready-webapp` image (D25), set `API_UPSTREAM`, `LEGACY_UPSTREAM` (legacy's `*.railway.internal` address), and put the service's id into the `WEBAPP_SERVICE_ID` placeholder of both workflows (a Railway service has one id across environments); (1b) set `LEGACY_UPSTREAM` to legacy's private host with its explicit port (`http://<name>.railway.internal:<PORT>`), verified by curl from the Web service — never legacy's public Railway domain, because Web passes `Host` unchanged and Railway's edge routes by `Host`, so once the custom domain moves that address loops back to Web: legacy's nginx listens IPv4-only (`listen ${PORT};`, frozen) and Railway's private network may be IPv6-only in older environments, so an unverified private host can answer every pass-through path with Web's 502; confirm `/about-us`-style legacy paths through staging before the DNS switch — if the private-host probe fails, stop before step 3 (no domain moves, nothing breaks) and re-deploy legacy with nginx also listening on `[::]:${PORT}`, a follow-up outside this feature; (2) check it on its Railway address (D23 steps 1-3); (3) move the `staging.app.makeready.org` custom domain from the legacy service to Web, leaving legacy on its internal address; (4) add `https://staging.app.makeready.org/auth/google/callback` to the Google OAuth client; (5) set the staging API's `MEMBER_APP_URL`. Then the same for production after the staging walk, step 4 being `https://app.makeready.org/auth/google/callback`. (Amended at audit 2026-12-18: image name, service id, production callback named.) The agent never changes Railway settings, DNS or Google (deploy = push to `main`). Rejected: the agent applying them with the Railway CLI (a setting change redeploys; owner rule) | (assumed at spec) 2026-12-18 |
| D23 | The staging check | On the staging Railway address, then on `staging.app.makeready.org`: (1) every D14 marketing page matches its reference; (2) `/join/group` and `/login` render legacy's pages, an iPhone editor lesson, study and activity preview (`/preview/lesson|study|activity/*`) opens legacy's preview, and `/join-beta/auth/google` redirects with `redirect_uri=https://<host>/join-beta/auth/google/callback` (no port); (3) `/preview/<token>` from a staging token plays a lesson; (4) the API request log shows the visitor's IP, not Web's; (5) a desktop link signs in with Google and plays. On the bare Railway address only GET flows are checked: the API's CORS rejects POSTs whose `Origin` is the `*.up.railway.app` host. (Amended at audit 2026-12-18.) Rejected: checking production only (a broken pass-through would break live invite links before anyone saw it) | (assumed at spec) 2026-12-18 |
| D24 | How the new Web server code is gated | Without editing `.claude/builder.md`, the existing `web-*` checks cover it: `packages/web/vitest.config.ts` adds `server/**/*.test.ts` to its include (→ `web-vitest`); `tsconfig.server.json` (NodeNext, `include: ["server"]`) is type-checked by a vitest test, `server/types.test.ts`, that runs `tsc --noEmit -p tsconfig.server.json` and fails on a non-zero exit (→ `web-vitest` at every tier); `playwright.config.ts` gains a second project `site-identity` with its own `webServer` (`npm run build:site && npm run build:server && node server-dist/index.js` on a free port, `API_UPSTREAM`/`LEGACY_UPSTREAM` pointed at an unreachable address) and `snapshotPathTemplate` under `site/reference/` (→ `web-playwright`). `ci.yml`'s web job adds `npm run build:site`, `npm run build:server` and the vitest include picks up the server tests. The identity project runs on macOS only (`test.skip` on non-darwin), since its references are macOS renders. Rejected: a new `web-server-types` check in the config's `verify:` block (a config change is the owner's, outside this feature); folding site/server builds into `npm run build` (the API image runs that script) | auto (recommended) 2026-12-18 |
| D25 | The Web image and service names | The GHCR image is `makeready-webapp` and the workflows' service variable is `WEBAPP_SERVICE_ID`, a placeholder until D22 step 1. `build-web-image.yml` and the promote option fail if `WEBAPP_SERVICE_ID` equals `6cb4987b-0344-4e4c-85bd-7490eb0e22d1` (legacy's service) and skip the deploy while it is unset. Rejected: `makeready-web` (it is legacy's frozen image; a copied workflow would deploy over the service D12's rollback relies on) | auto (recommended) 2026-12-18 |
| D26 | The API image ignores site edits | `build-api-image.yml`'s `paths` adds `!packages/web/site/**`, `!packages/web/server/**`, `!packages/web/Dockerfile` and `!packages/web/tsconfig.server.json`, so a marketing copy edit (D21) never rebuilds or redeploys the API (which runs Atlas migrations on boot). `build-web-image.yml`'s paths are D11's plus itself, `.dockerignore` and `scripts/restore-workspace-deps.mjs`. Rejected: leaving the API trigger as is (every copy edit would redeploy the API) | auto (recommended) 2026-12-18 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C1 Preview and desktop link `url` (existing `POST /api/lessons/:id/preview-token`, `…/desktop-link`) | server | iphone, web | session | unchanged | unchanged shape; `url` = `<MEMBER_APP_URL>/preview/<token>` or `/preview/lessons/<id>`, where `MEMBER_APP_URL` is the app host per environment (D2) | unchanged |
| C2 `GET /preview/*` and `GET /viewer/*` on the API host | server | web (old desktop links held by browsers), iphone (token links issued before the switch) | none | path + query | **302** `Location: <MEMBER_APP_URL origin><path><query>` when `MEMBER_APP_URL`'s host differs from the request's `Host`; otherwise the viewer as today (D18) | unchanged |
| C3 The Web routing table on `app.makeready.org` / `staging.app.makeready.org` | web | iphone (Preview WebView; legacy `/preview/lesson|study|activity/*` and join links it builds on `clientBaseURL`), server (invite and join links it builds on `CLIENT_URL` or hardcodes), web (viewer and marketing pages) | as each upstream | any method, path | D14: owned paths served by Web (`/preview/lessons/*`, `/preview/scheduled-lessons/*`, one-segment `/preview/<token>`, not `/preview/lesson|study|activity/*`); `/api/*`, `/auth/*` → API (except `/api/bible/<t>/<b>/<c>`, `/api/member-session` → legacy); everything else → legacy, with Host, cookies and body passed unchanged and D20's headers | 502 page when an upstream doesn't answer; 405 for non-GET/HEAD on an owned page |
| C4 `GET /_web/health` | web | web (Railway health check) | none | — | 200 `{ "ok": true }` | — |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | — (no model) | `GET /preview/*`, `GET /viewer/*` on the API: 302 to `MEMBER_APP_URL`'s origin when its host differs from the request's; served as today otherwise (C2) | the viewer moves to the Web service, deploy-safe (D18) | landed 6d62f47d (no migration) |
| SC2 | EDIT | — (no model) | the D18 guard (`mountViewerRedirect`) registered before `cors()`; `mountMemberViewer` unchanged and the API image still builds the viewer (removal is a follow-up) | deploy-safe handover (D18) | landed 6d62f47d (no migration) |
| SC3 | EDIT | — (no model) | `app.set('trust proxy', …)` counts the Web hop | `req.ip` stays the visitor's (D20) | dropped at audit 2026-12-18 — D20: Web replaces `X-Forwarded-For`, so the API keeps `trust proxy 1` |

No database schema change (established 2026-12-18).

**Data plan:** none. No stored data changes. `MEMBER_APP_URL` is a Railway setting the owner changes (D22).

## server

- **`Dockerfile`:** unchanged in this feature. The API keeps building the viewer until production has
  cut over; removing it is a follow-up (D18).
- **`src/lib/member-viewer.ts`:** a new export `mountViewerRedirect(app)` registers the D18 guard
  for `GET /preview/*` and `GET /viewer/*`. When `MEMBER_APP_URL` parses and its host differs from
  `req.get('host')`, it answers **302** to `new URL(MEMBER_APP_URL).origin + pathname + search` (from
  `new URL(req.originalUrl, 'http://x')`). Otherwise it calls `next()`. `mountMemberViewer` is
  unchanged, so it still returns early when the image has no viewer build — the guard does not depend
  on it.
- **`src/index.ts`:** `mountViewerRedirect(app)` is called after botGuard (`:155`) and before `cors()`
  (`:193`), so a pre-switch viewer page's chunk request carrying `Origin: https://api.makeready.org`
  is redirected rather than refused by CORS. `trust proxy` stays `1` (D20).
- **No change to:**
  - CORS (`MEMBER_APP_URL`'s origin is already admitted, `src/index.ts:208-216`);
  - `CLIENT_URL` and the invite links;
  - `desktop-sign-in.ts` (it already follows `MEMBER_APP_URL`; the session cookie's `secure` flag in
    production relies on Web setting `X-Forwarded-Proto: https`, D20).
- **Tests** (copy `test/member-viewer.test.ts`):
  - request tests for C2: a 302 with path and query kept; no redirect, and the viewer served, when
    the hosts match or `MEMBER_APP_URL` is unset; an absolute-form target
    (`GET http://evil.com/preview/x`) and `//evil.com/x` never redirect off `MEMBER_APP_URL`'s origin;
  - the existing `member-viewer.test.ts:71-90` cases, which stub `MEMBER_APP_URL=https://api.makeready.org`,
    send `.set('Host', 'api.makeready.org')` so they still reach the viewer.

## web

- **`server/routes.ts`:** the D14 table as data: `{ owned: […], api: […], apiToLegacy: […] }` plus
  `routeFor(path) → 'web' | 'api' | 'legacy'`. It is unit-tested for every listed path, for
  `/api/bible/kjv/john/3` (legacy), `/api/bible/search` (api), `/api/member-session` (legacy),
  `/auth/google/callback` (api), `/join/group/ABC/optin`, `/join-beta/auth/google/callback`,
  `/admin/auth/google/callback`, `/admin/api/x`, an unknown `/foo` (legacy), `/preview/lessons/1`,
  `/preview/scheduled-lessons/1`, `/preview/abc123token`, `/about/` (web),
  `/preview/lesson/1`, `/preview/lesson/1/2`, `/preview/study/1`, `/preview/activity/1` (legacy) and
  `/_web/health` (web, 200 `{ ok: true }`, C4).
- **`server/index.ts`:** Express.
  - `/_web/health`.
  - The viewer: `express.static(dist)` at `/viewer` with today's cache headers (moved from
    member-viewer.ts), and Web's three `/preview` routes (D14) → `index.html` with `no-cache`.
  - The site: CSS and assets under `/site/*` and the D14 asset paths.
  - The page renderer for the 12 marketing paths. `/pages/*` render the same page as their alias.
  - Two `createProxyMiddleware` instances, API and legacy, with D20's headers (`changeOrigin: false`,
    no `xfwd`, headers set in `on.proxyReq`).
  - `app.set('trust proxy', 1)`; the request log skips `/preview/<token>` paths (D20).
- **`server/render.ts`:**
  - Nunjucks with `site/templates/`.
  - `loadContent(page)` reads `site/content/<page>.yaml`.
  - `faqs(scope)` is cached for 5 minutes and returns `[]` on any failure (D15).
  - The template context mirrors legacy's: `content`, `faqs`, `current` (path for `is-active`),
    `url` (for `og:url`, D15), `origin` (`https://<Host>`, for the absolute URLs legacy's
    `url()`/`asset()`/`route()` render) and the page's `title`, `description`, `og_title`,
    `og_description` (D10 (6)).
  - The port is 1 layout, 8 pages (home, for-leaders, for-members, about, contact, privacy, terms,
    sms-opt-in) and 4 components (hero, feature-card, iphone-shot, faq). Contact is not a form.
- **`site/`:**
  - `templates/` (ported layout, components, pages, compliance, contact);
  - `content/*.yaml` (copied);
  - `scss/` (copied);
  - `public/` (the D14 assets, copied byte for byte from legacy `public/`).
- **`Dockerfile`** as D19. `package.json` scripts:
  - `build` unchanged (`vite build`, the viewer; the API image runs it);
  - `build:site` (sass, pinned 1.98.x, load paths as legacy's `vite.config.js:8-48` → `dist-site/site.css`, content-hashed);
  - `build:server` (`tsc -p tsconfig.server.json` → `server-dist/`);
  - `start` (`node server-dist/index.js`).
- **Gates** as D24: `vitest.config.ts` include, `tsconfig.server.json`, `server/types.test.ts`, the
  `site-identity` Playwright project, and the `ci.yml` web job steps.
- **`.github/workflows/build-web-image.yml`** (D11, D25, D26): it mirrors `build-api-image.yml`, with
  GHCR image `makeready-webapp`, sets the Web service's image on staging through Railway GraphQL, and
  runs on the paths D26 lists.
  - 🔴 `WEBAPP_SERVICE_ID` is a placeholder until the owner creates the service (D22 step 1). The
    workflow skips the deploy step while it is unset, never fails `main`, and refuses legacy's id (D25).
- **`.github/workflows/promote.yml`:** a `Web (app.makeready.org)` option promotes staging's Web image
  to production on the same service id, with the same guards.
- **`.github/workflows/build-api-image.yml`:** the path exclusions in D26.
- **Tests:**
  - routing (above);
  - render (each page renders with its YAML, the FAQ omitted on a failed fetch, `is-active` on the
    right nav link);
  - the identity check (D17);
  - proxy header behaviour (a fake upstream, bound to 127.0.0.1, echoes `Host`, `X-Forwarded-Host`,
    `X-Forwarded-Proto: https`, `X-Forwarded-Port: 443`, a single-entry `X-Forwarded-For` even when the
    client sent a forged one, and `Set-Cookie`; a dead upstream gives the 502 page);
  - a non-GET to an owned page answers 405;
  - the existing viewer suites unchanged.

## Testing

- **server:** vitest request and unit tests above, in the existing suite.
- **web:**
  - vitest for routes, render and proxy headers;
  - Playwright for the D17 identity check (the `site-identity` project, macOS only), with the
    reference PNGs and `<head>` files committed under `packages/web/site/reference/`;
  - existing viewer tests unchanged;
  - the server type check through `server/types.test.ts`; `ci.yml` runs `build:site` and
    `build:server` (D24).
- **The one cross-app E2E walk** (staging, after D22 steps 1-5): D23's five checks, plus Preview from
  the iPhone on the Staging environment opening a `staging.app.makeready.org/preview/...` URL that plays.
- **Human verification script** (the owner, on staging then production):
  1. Open `/`, `/for-leaders`, `/for-members`, `/about`, `/privacy`, `/terms`, `/sms-terms`, `/contact`
     on a phone and a laptop. They look exactly as they did.
  2. Tap Join → Join a Group. The legacy code-entry page opens on the same address. In the iPhone
     editor, open a lesson, a study and an activity preview: legacy's preview pages open as before.
  3. Tap Member Access. The legacy phone sign-in opens.
  4. On the phone (Staging, then the released build on Production), Preview a lesson. The address is
     the app host and the lesson plays.
  5. Copy desktop link and open it on the Mac. Google sign-in returns to the lesson.
  6. Open an old `api.makeready.org/preview/lessons/<id>` link. It lands on the app host.
  7. Open `/admin`. The leader web app signs in as before.

## Out of scope

- The new home-page screenshots and the sticky lesson section (home-lesson-showcase, D13).
- Rebuilding any legacy flow (`/join/*`, `/login`, `/join-beta`, `/member/*`, `/admin/*`) or retiring
  the legacy service.
- Member sign-in, home or groups in the new app (member-experience).
- SEO changes such as a sitemap, canonical links or a new OG image (identical means identical).
- Changing `CLIENT_URL`, invite links, the SMS HELP text or any A2P registration.
- The legacy service worker (`/sw.js` stays legacy's, network-first for HTML). Registered at scope
  `/` by member pages, it also controls Web's paths on a browser that visited the member area; Web's
  assets are byte-identical or content-hashed, so its stale-while-revalidate cache is harmless (F8).
- Removing the viewer build from the API image — a follow-up once production has cut over (D18).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Private networking needs the Web and legacy services in the API's Railway project | Settled at audit 2026-12-18: the deleted legacy workflow (`git show 5f10dd05^:.github/workflows/build-web-image.yml`) deployed legacy as service `6cb4987b-…` with the API's environment ids, so it is in the API's project; `LEGACY_UPSTREAM` is its `*.railway.internal` address |
| F2 | The legacy and API session cookies share the name `connect.sid` on the app host. Legacy already forwards the API's `connect.sid` (excluded from Laravel's encryption), so it is one session concept. A browser signed in as a member through legacy, then as a leader through a desktop link, holds the latest one | Accepted: the same as today when both happen on the API host. Noted for the member-experience sign-in design |
| F3 | Rate limits key on `req.ip` (index.ts:163-189: `/api/` 200/min; `/auth/`, verify-phone, confirm-verification 10/min). Behind an extra proxy hop, a wrong `trust proxy` count makes every visitor share Web's IP; a count of 2 lets direct clients forge it | D20 (amended at audit): Web replaces `X-Forwarded-For`, the API keeps `trust proxy 1`; proven on staging (D23 step 4) before production |
| F4 | The FAQ and `og:url` differ per request, so D17's pixel check removes the FAQ block and compares `og:url` by path | D17 |
| F5 | contract: legacy serves `/preview/lesson/*`, `/preview/study/*`, `/preview/activity/*` on the app host and released iPhone builds open them (Configuration.swift:254-266 + 5 call sites, [^10]); the spec gave Web all of `/preview/*`, which would have broken them on every released build | Fixed at audit 2026-12-18: D14, C3 and the routes test list keep them on legacy; D23 step 2 and human step 2 check them |
| F6 | contract: the D18 guard as first written was an open redirect (absolute-form request target), could self-loop on a misread proto, answered a 301 that strands D12's rollback, and ran after `cors()` | Fixed at audit 2026-12-18: D18, C2, SC1/SC2 and §server amended; tests for both off-site forms |
| F7 | `http-proxy-middleware`'s `xfwd` appends `X-Forwarded-Port: 80`; legacy trusts every proxy (bootstrap/app.php:15), so `/join-beta`'s Google redirect URI would gain `:80` and mismatch | Fixed at audit 2026-12-18: D20 sets the headers explicitly; D23 step 2 checks the redirect URI |
| F8 | Legacy's service worker (public/sw.js:42-101, scope `/`) controls Web's paths for browsers that used the member area; it never checks `response.ok`, so a transient 502 on an unhashed asset can be served once from cache | Accepted (Out of scope line); Web's assets are byte-identical or hashed |
| F9 | Pixel identity depends on the renderer: references are macOS-rendered, and both sides load Google Fonts (Inter `<link>`, Open Sans `@import`, marketing.blade.php:20-22, app.scss:310) over the network | build-time risk — the D17 task (identity spec): the `site-identity` project skips off macOS (D24); if Google Fonts are unreachable in the verifier, the task routes them to committed copies for the test only and records it |
| F10 | The legacy CSS chunk from `app.js` (primeicons, a `:root{--primary-…}` block) is dropped (D10 (5)); some marketing rule may depend on it | build-time risk — the D17 task: a pixel diff traced to it adds that chunk's CSS byte for byte (D10 (5)) |
| F11 | The Web image's `npm ci` runs the root postinstall (`scripts/restore-workspace-deps.mjs`), which needs every workspace manifest present | build-time risk — the Dockerfile task: copy the manifests as `packages/server/Dockerfile:18-23` (D19) and prove with a local `docker build` |
| F12 | Existing `member-viewer.test.ts:71-90` stub `MEMBER_APP_URL=https://api.makeready.org` and send supertest's `127.0.0.1` Host, so the D18 guard would redirect them | build-time risk — the server guard task adds the Host header (§server Tests) |

## Plan

The plan, task by task: `docs/features/web-app-hosting/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · The API's deploy-safe viewer redirect guard
- Phase 2 · Task 2 · The web server's scaffold, type gate and routing table
- Phase 2 · Task 3 · The Express app — proxies, viewer, health, 405 and the log
- Phase 3 · Task 4 · The site's assets, copy and stylesheet build
- Phase 3 · Task 5 · The ported templates and the per-request renderer
- Phase 3 · Task 6 · The identity check against today's app.makeready.org
- Phase 4 · Task 7 · The Web image
- Phase 4 · Task 8 · The staging workflow, the promote option, the API trigger and CI
