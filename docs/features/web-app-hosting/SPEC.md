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
paths: the ported marketing pages and their assets, and the lesson viewer (`/preview/*`, `/viewer/*`).
It proxies `/api/*` and `/auth/*` to the API, so the session cookie lands on `app.makeready.org` and
the viewer's requests stay same-origin. Every other path passes through, unchanged, to the frozen
Laravel service, which keeps running on an internal Railway address.

```mermaid
flowchart LR
  B[Browser / iPhone WKWebView] --> W[Web service · app.makeready.org]
  W -- "/, /for-leaders, …, /pages/*  (ported, identical)" --> W
  W -- "/preview/*, /viewer/*  (lesson viewer)" --> W
  W -- "/api/*, /auth/*" --> A[API · api.makeready.org]
  W -- "everything else: /join/*, /login, /join-beta, /member/*, /admin/*, …" --> L[Legacy Laravel · internal address]
  A -- "preview / desktop link url = MEMBER_APP_URL/preview/…" --> B
```

**How it fits today.**
- **What `app.makeready.org` serves today.** It is the legacy Laravel 8.3 app: nginx, php-fpm and the
  scheduler in one container[^1].
  - The marketing pages are Blade templates on `layouts.marketing`, with copy in YAML and the shared
    stylesheet `app.scss` (which pulls in `marketing.scss`). The home page's FAQ is read from the API's
    `GET /public/faqs/:scope` at request time and omitted when that fails[^2].
  - Everything else it serves is functional: `/join/*`, `/login`, `/join-beta`, `/member/*` and
    `/admin/*`.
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
- **The iPhone app.** It opens whatever `url` the API returns, with no host check[^8].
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
[^2]: legacy routes/web.php:29-32,190-199 · MarketingController.php:14-54 · resources/views/layouts/marketing.blade.php · resources/content/marketing/*.yaml · resources/css/app.scss:308 · resources/css/pages/marketing.scss
[^3]: packages/server/src/routes/groups.ts:713 · enrollments.ts:1791 · join.ts:84,131,182,229,308 · lib/og-meta.ts:13 · routes/sms.ts:297
[^4]: legacy TWILIO_A2P_COMPLIANCE.md:93-109 · JoinBetaController.php:36,58 · .env.example GOOGLE_REDIRECT_URI
[^5]: packages/server/Dockerfile:34-37,96 · packages/server/src/lib/member-viewer.ts:21-38 · packages/web/vite.config.ts:8
[^6]: packages/server/src/services/lesson-preview.service.ts:29-46 · desktop-preview.service.ts:78,90 · desktop-sign-in.ts:8-39
[^7]: packages/server/src/index.ts:137 (trust proxy 1) · :195-216 (CORS, MEMBER_APP_URL origin admitted) · :272-297 (session cookie, domain undefined)
[^8]: packages/iphone/MakeReady/UI2/Viewer/LessonPreviewWebView.swift:72-76 · LessonPreviewHost.swift:81
[^9]: .github/workflows/promote.yml:10-25 · build-api-image.yml:21-72 · docs/features/_archive/repo-reorg/SPEC.md:104

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | `MEMBER_APP_URL` becomes the app host on each environment (setting only), so links follow. `/preview/*` and `/viewer/*` on the API host redirect to `MEMBER_APP_URL` once it points elsewhere; until then the API serves the viewer as today. `trust proxy` counts the Web hop | §server |
| web | ✅ | A Node server and Dockerfile for the new Web service: the routing table, the API and legacy proxies, the ported marketing pages and assets, and the viewer served as today. Plus a deploy workflow and promote option | §web |
| iphone | ⬜ | No change. Preview and Copy desktop link open the `url` the API returns, and the WebView has no host check (LessonPreviewWebView.swift:72-76). Invite links come from the server's `CLIENT_URL`, which stays as it is | — |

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
- **Old links.** Desktop links already copied or bookmarked on `api.makeready.org/preview/lessons/...`
  keep working through the 301 (D18).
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
| D2 | Preview links on the app host | The API's `MEMBER_APP_URL` is `https://app.makeready.org` on production and `https://staging.app.makeready.org` on staging. Token links, desktop links and the desktop Google callback (`<MEMBER_APP_URL>/auth/google/callback`) follow it with no code change. Rejected: hardcoding the host in code (the setting already drives all three) | brief pasted 2026-12-18 |
| D3 | The public site stays identical | Every page in D14's marketing list renders pixel-identical to today's `app.makeready.org`, with the same `<head>` (title, description, OG/Twitter tags, icon), at widths 1440, 900 and 390, enforced by D17. Rejected: a refresh during the move (the screenshots and the new section are home-lesson-showcase) | brief pasted 2026-12-18 |
| D4 | member-experience P2 superseded | The new web app is deployed now, to `app.makeready.org` and `staging.app.makeready.org`, without waiting for the whole member experience. PROGRAM.md P2 is marked superseded by this row. Rejected: keeping P2 (preview links would stay on the API host) | (assumed at brainstorm) 2026-12-18 |
| D5 | member-experience P1 and Out of scope superseded | The public marketing pages survive as they are, and switching `app.makeready.org` is in scope here. PROGRAM.md P1 and its Out-of-scope line are marked superseded by this row. Members still have no sign-in in the new app. Rejected: keeping P1 (the public site would be lost) | (assumed at brainstorm) 2026-12-18 |
| D6 | preview-hosting D1/D4 superseded | The viewer moves from the API origin to the Web service, and `MEMBER_APP_URL` becomes the app host (D2). Rejected: keeping links on `api.makeready.org` (the owner's goal is app-host links, and the viewer would stay coupled to API deploys) | (assumed at brainstorm) 2026-12-18 |
| D7 | Legacy's functional pages | The domain is shared. The Web service serves only D14's owned paths, sends `/api/*` and `/auth/*` to the API, and passes every other path to the legacy Laravel service, unchanged, on its internal Railway address. SMS invite links, the A2P URLs and the `/join-beta` and `/admin` Google callbacks stay as they are. Rejected: moving legacy to its own host (visible URL changes, new OAuth URIs, A2P opt-in URL changes); rebuilding the flows in React now (largest; retires the leader web app) | Luke 2026-12-18 |
| D8 | Signed-in legacy areas | `/member/*`, `/admin/*` and `/admin-legacy/*` stay reachable through the pass-through, frozen and unchanged. Rejected: retiring them now (the leader web app would stop) | Luke 2026-12-18 |
| D9 | Its own service | A new Railway service, **Web**, in the API's project, one per environment, runs the image built from `packages/web` (D19). The API hands the viewer over by redirect once each environment switches (D18). Rejected: the API answering on `app.makeready.org` (the site ships only with the API; the API becomes a Laravel proxy) | Luke 2026-12-18 |
| D10 | How identical is reached | The marketing pages are ported, not rebuilt: (1) each Blade template becomes a Nunjucks template, tag for tag, with `@extends`/`@section`/`@include`/components mapped to `extends`/`block`/`include`/macros; (2) it reads the same YAML copy files, copied unchanged; (3) the stylesheet the marketing layout loads is compiled from the same SCSS, copied unchanged (`app.scss` with the partials it imports, `marketing.scss` among them); (4) the inline nav script is copied verbatim. No React on these pages. Rejected: rebuilding them in React (drift, needs prerendering) | Luke 2026-12-18 |
| D11 | Staging | Every push to `main` touching `packages/web`, `packages/document`, `packages/viewer-core` or the lock file builds the Web image and deploys it to the staging Web service. `promote.yml` gains a `Web (app.makeready.org)` option that promotes staging's image to production, as it does for the API. Rejected: a separate staging pipeline (the API's flow is the house pattern) | Luke 2026-12-18 (Build it now — my recommendation) |
| D12 | The cutover | D22's owner steps, staging first, then production after the E2E walk passes on staging. Rollback is moving the custom domain back to the legacy service, which this feature never changes. Rejected: a big-bang production switch (no rehearsal) | Luke 2026-12-18 (Build it now — my recommendation) |
| D13 | Split | The new home-page screenshots and the sticky lesson section are home-lesson-showcase, built on the ported home page after this ships. Rejected: one feature (preview links would wait on the showcase) | Luke 2026-12-18 |
| D14 | Path ownership | **Web serves:** `/`, `/for-leaders`, `/for-members`, `/about`, `/privacy`, `/terms`, `/sms-terms`, `/contact`, and `/pages/privacy`, `/pages/terms`, `/pages/sms-opt-in`, `/pages/contact`. It also serves their assets: `/logo-mark.svg`, `/social-share.png`, `/favicon.ico`, `/robots.txt`, `/iphone-17-pro-max.png`, `/screenshots/*`, `/images/*` and `/site/*` (the compiled CSS). Plus `/preview/*`, `/viewer/*` and `/_web/health`. **To the API:** `/api/*` and `/auth/*`, except `/api/bible/*` and `/api/member-session`, which are legacy's own routes and go to legacy. **To legacy:** everything else, including `/investor`, `/slides`, `/join*`, `/login`, `/logout`, `/member/*`, `/admin*`, `/public/*`, `/build/*`, `/icons/*`, `/docs/*`, `/themes/*`, `/sw.js`, `/manifest.webmanifest`, `/admin.webmanifest` and `/up`. The table lives in one module and is unit-tested path by path. Rejected: a pattern guess such as "everything not marketing is legacy" without a closed owned list (a new web route could shadow a legacy one unnoticed) | (assumed at spec) 2026-12-18 |
| D15 | Rendering and the FAQ | The Web server renders the D14 marketing pages per request from the compiled templates. It fetches the FAQ from the API's `GET /public/faqs/<page scope>` (`home`, `for-leaders`, `for-members`, `about`), caches each scope for 5 minutes, and omits the FAQ block when the call fails, exactly as legacy does. `og:url` is the request's URL, as legacy's `url()->current()`. Rejected: a build-time FAQ snapshot (stale until the next deploy); a client-side fetch (the FAQ would need JavaScript) | (assumed at spec) 2026-12-18 |
| D16 | Where the code lives | `packages/web/site/` holds the templates, YAML, SCSS and assets. `packages/web/server/` holds the Node 20 Express server: the routing table, `http-proxy-middleware` proxies and the page renderer. `packages/web/Dockerfile` builds from the repo root (the viewer needs `packages/document` and `packages/viewer-core`). The viewer build stays at `base: '/viewer/'`. Rejected: a separate package for the site (one service, one image) | (assumed at spec) 2026-12-18 |
| D17 | The identity check | Before cutover, Playwright captures each D14 marketing page from the live `https://app.makeready.org` at 1440, 900 and 390 wide, full page, with the FAQ section masked (it changes), and the reference PNGs are committed. A Web test renders the same pages from the new server and fails on more than 0.1% differing pixels per page, or on any `<head>` difference other than the asset URL hashes. Rejected: eyeballing (the owner asked for identical) | (assumed at spec) 2026-12-18 |
| D18 | The API hands the viewer over, deploy-safe | `mountMemberViewer` gains a guard: when `MEMBER_APP_URL` parses and its origin differs from the request's (`req.protocol + '://' + req.get('host')`), `GET /preview/*` and `GET /viewer/*` on the API answer **301** to `new URL(req.originalUrl, MEMBER_APP_URL)`; otherwise (unset, or the API's own origin) the API keeps serving the viewer exactly as today. So merging and pushing this feature changes nothing on an environment until the owner switches its `MEMBER_APP_URL` (D22 step 5), in whatever order the pieces deploy. The API image keeps building the viewer in this feature; removing it is a follow-up once production has cut over (Out of scope). Superseded 2026-12-18 before the go-ahead: the first ruling removed the viewer from the API image here, which would have broken Preview on any environment pushed before its cutover. Rejected: removing the viewer in this feature (deploy-order hazard); a 404 for old links (bookmarked desktop links would break) | (assumed at spec) 2026-12-18 |
| D19 | The Web image | `packages/web/Dockerfile` (node:20-slim) runs `npm ci`, builds `packages/document`, the viewer (`vite build`) and the site CSS (`sass`), then runs `node server/index.js` on `$PORT`. Environment: `API_UPSTREAM` (the API's internal Railway URL), `LEGACY_UPSTREAM` (legacy's internal Railway URL), `PORT`. Health: `GET /_web/health` → 200 `{ ok: true }`. Rejected: nginx with a static build (the FAQ and `og:url` need a request-time render) | (assumed at spec) 2026-12-18 |
| D20 | Proxy headers | Both proxies preserve the incoming `Host` (legacy builds its URLs and its Google redirect URIs from it), set `X-Forwarded-Proto: https`, and append the client to `X-Forwarded-For`. Upstream `Set-Cookie` headers pass through unchanged, so `connect.sid` lands host-only on the app host. The API's `trust proxy` is raised to count the Web hop, so `req.ip` (rate limits, logs) is the visitor's IP. The value is proven on staging by a request-log check (D23 step 4). An upstream that doesn't answer gets a plain 502 page. Rejected: rewriting `Host` to the upstream's (breaks legacy's URL generation) | (assumed at spec) 2026-12-18 |
| D21 | Editing the public site from now on | The site's source of truth is `packages/web/site/`. The legacy copy of those templates is never edited again. Copy changes are edits to the YAML there. Rejected: editing legacy and re-porting (legacy is frozen) | (assumed at spec) 2026-12-18 |
| D22 | Owner steps (Railway, DNS, Google) | The owner does these in the dashboard, staging first: (1) create the Web service in the API's Railway project from the GHCR `makeready-web` image and set `API_UPSTREAM`, `LEGACY_UPSTREAM`; (2) check it on its Railway address (D23 steps 1-3); (3) move the `staging.app.makeready.org` custom domain from the legacy service to Web, leaving legacy on its internal address; (4) add `https://staging.app.makeready.org/auth/google/callback` to the Google OAuth client; (5) set the staging API's `MEMBER_APP_URL`. Then the same for production after the staging walk. The agent never changes Railway settings, DNS or Google (deploy = push to `main`). Rejected: the agent applying them with the Railway CLI (a setting change redeploys; owner rule) | (assumed at spec) 2026-12-18 |
| D23 | The staging check | On the staging Railway address, then on `staging.app.makeready.org`: (1) every D14 marketing page matches its reference; (2) `/join/group` and `/login` render legacy's pages; (3) `/preview/<token>` from a staging token plays a lesson; (4) the API request log shows the visitor's IP, not Web's; (5) a desktop link signs in with Google and plays. Rejected: checking production only (a broken pass-through would break live invite links before anyone saw it) | (assumed at spec) 2026-12-18 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C1 Preview and desktop link `url` (existing `POST /api/lessons/:id/preview-token`, `…/desktop-link`) | server | iphone, web | session | unchanged | unchanged shape; `url` = `<MEMBER_APP_URL>/preview/<token>` or `/preview/lessons/<id>`, where `MEMBER_APP_URL` is the app host per environment (D2) | unchanged |
| C2 `GET /preview/*` and `GET /viewer/*` on the API host | server | web (old desktop links held by browsers), iphone (token links issued before the switch) | none | path + query | **301** `Location: <MEMBER_APP_URL><path><query>` when `MEMBER_APP_URL`'s origin differs from the request's; otherwise the viewer as today (D18) | unchanged |
| C3 The Web routing table on `app.makeready.org` / `staging.app.makeready.org` | web | iphone (Preview WebView), server (invite and join links it builds on `CLIENT_URL`), web (viewer and marketing pages) | as each upstream | any method, path | D14: owned paths served by Web; `/api/*`, `/auth/*` → API (except `/api/bible/*`, `/api/member-session` → legacy); everything else → legacy, with Host, cookies and body passed unchanged (D20) | 502 page when an upstream doesn't answer |
| C4 `GET /_web/health` | web | web (Railway health check) | none | — | 200 `{ "ok": true }` | — |

## Schema & API changes

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | EDIT | — (no model) | `GET /preview/*`, `GET /viewer/*` on the API: 301 to `MEMBER_APP_URL` when its origin differs from the request's; served as today otherwise (C2) | the viewer moves to the Web service, deploy-safe (D18) | planned |
| SC2 | EDIT | — (no model) | `mountMemberViewer` takes the D18 guard; the API image still builds the viewer (removal is a follow-up) | deploy-safe handover (D18) | planned |
| SC3 | EDIT | — (no model) | `app.set('trust proxy', …)` counts the Web hop | `req.ip` stays the visitor's (D20) | planned |

No database schema change (established 2026-12-18).

**Data plan:** none. No stored data changes. `MEMBER_APP_URL` is a Railway setting the owner changes (D22).

## server

- **`Dockerfile`:** unchanged in this feature. The API keeps building the viewer until production has
  cut over; removing it is a follow-up (D18).
- **`src/lib/member-viewer.ts`:** `mountMemberViewer` registers a guard for `/preview/*` and
  `/viewer/*`, before its static and page routes. When `MEMBER_APP_URL` parses and its origin differs
  from `req.protocol + '://' + req.get('host')`, it redirects with **301** to
  `new URL(req.originalUrl, MEMBER_APP_URL)`. Otherwise it calls `next()` into today's serving. The
  guard is mounted even when the image has no viewer build, so it always redirects.
- **`src/index.ts:137`:** `trust proxy` takes the hop count proven on staging (D20). It is read from
  `TRUST_PROXY_HOPS` (default `1`, today's value), so the setting can change without a code change.
- **No change to:**
  - CORS (`MEMBER_APP_URL`'s origin is already admitted, `src/index.ts:209-216`);
  - `CLIENT_URL` and the invite links;
  - `desktop-sign-in.ts` (it already follows `MEMBER_APP_URL`).
- **Tests:**
  - request tests for C2: a redirect with path and query kept; no redirect, and the viewer served, when
    the origins match or `MEMBER_APP_URL` is unset;
  - a unit test that `TRUST_PROXY_HOPS` sets `trust proxy`.

## web

- **`server/routes.ts`:** the D14 table as data: `{ owned: […], api: […], apiToLegacy: […] }` plus
  `routeFor(path) → 'web' | 'api' | 'legacy'`. It is unit-tested for every listed path, for
  `/api/bible/kjv/john/3`, `/api/member-session`, `/auth/google/callback`,
  `/join/group/ABC/optin`, `/admin/api/x`, an unknown `/foo` (legacy), `/preview/lessons/1` (web) and `/_web/health` (web, 200 `{ ok: true }`, C4).
- **`server/index.ts`:** Express.
  - `/_web/health`.
  - The viewer: `express.static(dist)` at `/viewer` with today's cache headers (moved from
    member-viewer.ts), and `/preview/*` → `index.html` with `no-cache`.
  - The site: CSS and assets under `/site/*` and the D14 asset paths.
  - The page renderer for the 12 marketing paths. `/pages/*` render the same page as their alias.
  - Two `createProxyMiddleware` instances, API and legacy, with D20's headers.
- **`server/render.ts`:**
  - Nunjucks with `site/templates/`.
  - `loadContent(page)` reads `site/content/<page>.yaml`.
  - `faqs(scope)` is cached for 5 minutes and returns `[]` on any failure (D15).
  - The template context mirrors legacy's: `content`, `faqs`, `current` (path for `is-active`) and
    `url` (for `og:url`).
- **`site/`:**
  - `templates/` (ported layout, components, pages, compliance, contact);
  - `content/*.yaml` (copied);
  - `scss/` (copied);
  - `public/` (the D14 assets, copied byte for byte from legacy `public/`).
- **`Dockerfile`** as D19. `package.json` scripts:
  - `build:site` (sass → `dist-site/site.css`, content-hashed);
  - `start` (`node server/index.js`).
- **`.github/workflows/build-web-image.yml`** (D11): it mirrors `build-api-image.yml`, with GHCR image
  `makeready-web`, sets the staging Web service's image through Railway GraphQL, and runs on the paths
  D11 lists.
  - 🔴 The staging Web service id is a placeholder until the owner creates the service (D22 step 1).
    The workflow skips the deploy step while it is unset, and never fails `main`.
- **`.github/workflows/promote.yml`:** a `Web (app.makeready.org)` option promotes staging's Web image
  to the production Web service. Its id is filled in the same way.
- **Tests:**
  - routing (above);
  - render (each page renders with its YAML, the FAQ omitted on a failed fetch, `is-active` on the
    right nav link);
  - the identity check (D17);
  - proxy header behaviour (a fake upstream echoes `Host`, `X-Forwarded-*` and `Set-Cookie`);
  - the existing viewer suites unchanged.

## Testing

- **server:** vitest request and unit tests above, in the existing suite.
- **web:**
  - vitest for routes, render and proxy headers;
  - Playwright for the D17 identity check, with the reference PNGs committed under
    `packages/web/site/reference/`;
  - existing viewer tests unchanged;
  - the web-build check also runs `build:site`.
- **The one cross-app E2E walk** (staging, after D22 steps 1-5): D23's five checks, plus Preview from
  the iPhone on the Staging environment opening a `staging.app.makeready.org/preview/...` URL that plays.
- **Human verification script** (the owner, on staging then production):
  1. Open `/`, `/for-leaders`, `/for-members`, `/about`, `/privacy`, `/terms`, `/sms-terms`, `/contact`
     on a phone and a laptop. They look exactly as they did.
  2. Tap Join → Join a Group. The legacy code-entry page opens on the same address.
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
- The legacy service worker (`/sw.js` stays legacy's, network-first for HTML).
- Removing the viewer build from the API image — a follow-up once production has cut over (D18).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Private networking needs the Web and legacy services in the API's Railway project. The old `promote.yml` (repo-reorg inventory) promoted both from one workflow, which suggests one project, but the repo doesn't record it | build-time risk — settled at D22 step 1. If legacy is in another project, `LEGACY_UPSTREAM` is legacy's public Railway domain (`*.up.railway.app`) instead |
| F2 | The legacy and API session cookies share the name `connect.sid` on the app host. Legacy already forwards the API's `connect.sid` (excluded from Laravel's encryption), so it is one session concept. A browser signed in as a member through legacy, then as a leader through a desktop link, holds the latest one | Accepted: the same as today when both happen on the API host. Noted for the member-experience sign-in design |
| F3 | Rate limits key on `req.ip`. Behind an extra proxy hop, a wrong `trust proxy` count makes every visitor share Web's IP | D20: `TRUST_PROXY_HOPS`, proven on staging (D23 step 4) before production |
| F4 | The FAQ and `og:url` differ per request, so D17's pixel check masks the FAQ block and compares `og:url` by path | D17 |
