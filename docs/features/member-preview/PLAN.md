# member-preview — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A leader taps **Preview lesson** (or the calendar's Preview) on a Local build and plays the lesson in the new member web viewer inside a `WKWebView`, through a 15-minute read-only token, with nothing saved.

**Architecture:** The server issues stateless HMAC preview tokens (C1/C2), serves a filtered read-only payload (C3), WebVTT captions (C4) and a served design catalogue (C5); the lesson document schema moves to `packages/document`. The web side is `packages/viewer-core` (a pure TypeScript engine sharing vectors and render fixtures with Swift) and `packages/web` (Vite + React + MobX viewer at `/preview/:token`). The iPhone pushes a web-view host on Local, keeps the native viewer elsewhere, reads the served catalogue with the built-in one as fallback, and adopts the shared vectors, the bounce and D12's text measurement.

**Tech Stack:** server — Express, Prisma, Zod, Vitest + supertest, Docker; web — Vite, React, MobX, TypeScript, Vitest, Playwright (WebKit, Chromium), hls.js; iphone — Swift 5, SwiftUI, WebKit, XCTest.

**Spec:** `docs/features/member-preview/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `packages/server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `packages/server/src` edit, or your test hits the old code.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `packages/iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(member-preview): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–3 | `packages/document` exists and the server builds on it from a repo-root image; C5 serves the design catalogue |
| 2 | server | 4–6 | C1–C4 live (tokens, payload, captions), the old preview-token route gone; the contract freezes |
| 3 | web | 7–9 | `packages/viewer-core`: the bounce-bearing vectors, the TypeScript engine passing them, D12 written and `render-fixtures.json` authored |
| 4 | iphone | 10–13 | The Swift engine and native viewer pass viewer-core's vectors and render fixtures; Preview lesson opens the web-view host on Local |
| 5 | iphone | 14–16 | The editor and native viewer read the served catalogue from `AppState`, with the built-in one as fallback |
| 6 | web | 17–19 | `packages/web` runs `/preview/:token`: data, pager, chrome, fonts and text metrics, checks and Playwright |
| 7 | web | 20–23 | Every page kind renders (cover, text, Bible, video, YouTube, poll, write) with themes and line art |

---

### Task 1: `packages/document` — the shared document schema
App: server
Phase: 1
Recipe: `/api`
Decisions: D20, D46

**Files:**
- Modify: `package.json` — `workspaces` becomes `["packages/server", "packages/document"]` (Task 7 adds the web two)
- Create: `packages/document/package.json` — name `@makeready/document`, `main: dist/index.js`, `types: dist/index.d.ts`, `type: module`, `scripts.build: tsc -p .`, dependency `zod: ^3.23.8` (the server's pin; hoisted once)
- Create: `packages/document/tsconfig.json` — `rootDir: src`, `outDir: dist`, `declaration: true`, ESM, strict
- Create: `packages/document/src/index.ts` — re-exports the modules below
- Create: `packages/document/src/schema.ts` — the Zod schemas, kinds, font keys, types and the pure part of `parseActivityDocument`, moved from `packages/server/src/services/activity-document.ts:8-19,35,311-441,450-568`
- Create: `packages/document/src/__tests__/document.test.ts`
- Modify: `packages/server/src/services/activity-document.ts` — imports from `@makeready/document` and re-exports every moved name, so its ~54 importers don't change; keeps `hashLessonContent`, the env-gated convert-on-write, `Buffer`, `bible-flow` and `reading-wpm` use
- Modify: `packages/server/package.json` — dependency `"@makeready/document": "*"`; `prebuild`/`pretest`/`pretypecheck` hooks run `npm run build -w packages/document`
- Modify: `packages/server/vitest.config.ts` — `include` adds `../document/src/**/*.test.ts` (its tests run in the server suite, D46)
- Modify: `.gitignore` — `packages/document/dist`

**Interfaces:**
- Produces (C7): `@makeready/document` exporting the activity-document Zod schemas, the kind union, font keys, `parseActivityDocument` (pure: takes unknown JSON and a kind, returns the parsed document or throws the same errors as today, never reads env or `Buffer`), `documentMediaRefs`. Task 5 adds `previewPayloadSchema` to it.

**Behaviour:**
- `parseActivityDocument` in the server keeps its exact current behaviour: the server wrapper adds the env-gated convert-on-write around the pure parse (D46)
- `bible-flow-conversion-cases.json` stays where `FlowContentTests` reads it (D46)
- build-time risk (F1): `server-types` must resolve `packages/document` without a stale `dist` — the `pre*` hooks build it; if the verifier still sees a stale `dist`, report that F10's `setup_inputs += packages/document/**` line is needed (an owner config change — never edit `.claude/builder.md`)

**Tests:**
- `document parses every fixture kind` — the existing `activity-document.test.ts` cases, now run against both entry points (D46)

```ts
import { parseActivityDocument as pure } from '@makeready/document'
import { parseActivityDocument as server } from '../../../server/src/services/activity-document'
it('the pure parse and the server re-export agree on a text document', () => {
  const doc = { kind: 'text', schemaVersion: 1, content: { objects: [] } }
  expect(pure(doc, 'text')).toEqual(server(doc, 'text'))
})
it('document imports neither node:crypto nor process.env', async () => {
  const src = await import('node:fs').then(fs => fs.readFileSync(new URL('../schema.ts', import.meta.url), 'utf8'))
  expect(src).not.toMatch(/node:crypto|process\.env|Buffer/)
})
```

- [ ] **Step 1: Write the listed tests** in `packages/document/src/__tests__/document.test.ts`
- [ ] **Step 2: Run `cd packages/server && npx vitest run ../document`, watch them fail** — module not found
- [ ] **Step 3: Create the package, move the pure half, re-export from the server, wire workspaces and hooks; `npm install` at the root**
- [ ] **Step 4: Run `cd packages/server && npx vitest run src/services/__tests__/activity-document.test.ts ../document && npx --no-install tsc --noEmit`** — PASS
- [ ] **Step 5: Commit** — `refactor(member-preview): move the document schema to packages/document`

### Task 2: The API image builds from the repo root
App: server
Phase: 1
Recipe: `test-driven-development`
Decisions: D21, D46

**Files:**
- Modify: `packages/server/Dockerfile` — every `COPY` rewritten for context `.`; installs `npm ci -w packages/server -w packages/document` from the root `package.json` + `package-lock.json`; builds `packages/document` before the server
- Modify: `packages/server/Dockerfile.dev` — the same for the dev image
- Modify: `docker-compose.yml` — the server service's build context `.`, `dockerfile: packages/server/Dockerfile.dev`, plus a `./packages/document:/app/packages/document` bind mount
- Create: `.dockerignore` — `packages/iphone`, `packages/web`, `packages/viewer-core`, `docs`, `node_modules`, `**/node_modules`, `**/dist`
- Delete: `packages/server/.dockerignore`
- Modify: `.github/workflows/build-api-image.yml` — `context: .`, `file: packages/server/Dockerfile`; `paths:` gains `packages/document/**`, `package-lock.json`, `.dockerignore`
- Create: `packages/server/test/image-build-context.test.ts`

**Interfaces:**
- Consumes: `@makeready/document` from Task 1.

**Behaviour:**
- both images build from the repo root and install from the root lockfile (D21)
- build-time risk (F1): settled here — `docker build -f packages/server/Dockerfile .` and `docker compose build server` both succeed, and the dev container starts and answers `/health`

**Tests:**
- `the workflow, compose and dockerignore name the root context` — static guards against a revert (D21)

```ts
import { readFileSync } from 'node:fs'
const root = (p: string) => readFileSync(new URL(`../../../${p}`, import.meta.url), 'utf8')
it('build-api-image.yml builds from the root with the shared package in paths', () => {
  const wf = root('.github/workflows/build-api-image.yml')
  expect(wf).toMatch(/context:\s*\.\s*$/m)
  expect(wf).toContain('file: packages/server/Dockerfile')
  for (const p of ['packages/document/**', 'package-lock.json', '.dockerignore']) expect(wf).toContain(p)
})
it('the root .dockerignore excludes the other apps', () => {
  const di = root('.dockerignore')
  for (const p of ['packages/iphone', 'packages/web', 'packages/viewer-core', 'docs']) expect(di).toContain(p)
})
it('both Dockerfiles install from the root lockfile', () => {
  for (const f of ['packages/server/Dockerfile', 'packages/server/Dockerfile.dev'])
    expect(root(f)).toContain('npm ci -w packages/server -w packages/document')
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/image-build-context.test.ts`, watch them fail**
- [ ] **Step 3: Rewrite both Dockerfiles, Compose, the workflow; add the root `.dockerignore`, delete the server one**
- [ ] **Step 4: Run the test (PASS), then `docker build -f packages/server/Dockerfile -t mr-api-check .` and `docker compose build server && docker compose up -d server && curl -sf -A 'Mozilla/5.0' localhost:3010/health`** — all succeed; quote their last lines in the report
- [ ] **Step 5: Commit** — `build(member-preview): build the API image from the repo root`

### Task 3: C5 — the served design catalogue
App: server
Phase: 1
Recipe: `/api`
Decisions: D10, D19, D27

**Files:**
- Create: `packages/server/data/design-catalogue.json` — ported once from `packages/iphone/MakeReadyUI/TextTheme.swift`, `packages/iphone/MakeReady/UI2/Containers/Bible/BibleThemeCatalog.swift` and `packages/iphone/MakeReadyUI/CoverPage.swift` (read them; do not edit them)
- Create: `packages/server/src/services/design-catalogue.service.ts` — the Zod schema, lazy read + validate + sha256 ETag
- Create: `packages/server/src/routes/design-catalogue.ts` — thin `GET /api/design-catalogue`; mounted in `src/index.ts` beside the other public routes
- Modify: `packages/server/fixtures/themes.ts` — `TEXT_THEMES` and `BIBLE_THEMES` read the file instead of their hand copies
- Modify: `packages/server/src/services/lesson-cover-document.ts` — `COVER_DESIGNS` reads the file
- Keep: `packages/server/fixtures/__tests__/themes.test.ts` — the Swift-to-JSON id drift test now compares Swift ids with the file's (D19)
- Test: `packages/server/test/design-catalogue.test.ts`

**Interfaces:**
- Produces (C5): `GET /api/design-catalogue`, public. 200 `{ version, textThemes[], bibleThemes[], coverDesigns[] }` with `ETag: "<sha256 of the file>"`; `If-None-Match` matching → 304; file failing validation → 503 `{ success: false, error, code: 'CATALOGUE_INVALID' }` via `sendContentError`. `version` is the same sha256.
- Produces: `getDesignCatalogue` — returns the parsed catalogue and its etag, or throws a `ContentError` 503; `designCatalogueSchema` — the Zod schema (exported for the fixtures and the test).
- Every theme and cover design carries its default drawing embedded in full: `{ artKey, kind, w, h, strokes[], color, tones, x, y, width, rotation }`, quote box frozen as numbers (D19). Text themes carry `textCase` and `lineHeight` as fields (formerly keyed on the id in Swift).

**Behaviour:**
- read lazily on first request, validated, cached with its etag; never read at boot, so an invalid file never stops the API (D19), following `services/line-art.ts:50-69`
- a cover design carries only the parameters of one of the 24 layouts (D10)

**Pattern:**
- `packages/server/src/services/line-art.ts:50-69` — lazy read and validate
- `packages/server/src/routes/lessons.ts:9-13` — thin route

**Tests:**
- `the committed file passes its schema` (D19 — the gate)
- `C5 returns the catalogue with an ETag and 304 on a match` (D19)
- `an invalid file answers 503 and the API stays up` (D19)
- `the fixtures read the catalogue` (D19)

```ts
it('the committed file passes its schema', () => {
  const raw = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
  expect(designCatalogueSchema.safeParse(raw).success).toBe(true)
  expect(raw.textThemes.length).toBeGreaterThan(0)
  expect(raw.bibleThemes.length).toBeGreaterThan(0)
  expect(raw.coverDesigns.length).toBe(24)
})
it('C5 returns the catalogue with an ETag and 304 on a match', async () => {
  const a = await request(app).get('/api/design-catalogue')
  expect(a.status).toBe(200)
  expect(a.headers.etag).toMatch(/^"[0-9a-f]{64}"$/)
  expect(a.body.version).toBe(a.headers.etag.slice(1, -1))
  const b = await request(app).get('/api/design-catalogue').set('If-None-Match', a.headers.etag)
  expect(b.status).toBe(304)
})
it('an invalid file answers 503 and the API stays up', async () => {
  __setCatalogueSourceForTest('{"version":1}')
  const res = await request(app).get('/api/design-catalogue')
  expect(res.status).toBe(503)
  expect((await request(app).get('/health').set('User-Agent', 'Mozilla/5.0')).status).toBe(200)
  __setCatalogueSourceForTest(null)
})
it('the fixtures read the catalogue', () => {
  const file = JSON.parse(readFileSync('data/design-catalogue.json', 'utf8'))
  expect(TEXT_THEMES.map(t => t.id)).toEqual(file.textThemes.map((t: any) => t.id))
  expect(COVER_DESIGNS.map(d => d.id)).toEqual(file.coverDesigns.map((d: any) => d.id))
})
```

- [ ] **Step 1: Write the listed tests** (export a test-only `__setCatalogueSourceForTest` from the service)
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/design-catalogue.test.ts`, watch them fail**
- [ ] **Step 3: Port the JSON, write the service and route, repoint the fixtures and `COVER_DESIGNS`; `docker restart makeready-server`**
- [ ] **Step 4: Run the test plus `fixtures/__tests__/themes.test.ts`, `test/lesson-cover-document.test.ts`, `npx --no-install tsc --noEmit -p fixtures`** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): serve the design catalogue (C5)`

### Task 4: C1/C2 — preview tokens, and the old route removed
App: server
Phase: 2
Recipe: `/api`
Decisions: D2, D15, D16, D24, D26, D27, D30, D31

**Files:**
- Create: `packages/server/src/services/preview-token.ts` — sign and verify
- Create: `packages/server/src/services/lesson-preview.service.ts` — issue for a lesson and for a scheduled lesson, the access rules, the URL
- Modify: `packages/server/src/routes/lessons.ts` — `POST /:lessonId/preview-token` (thin)
- Modify: the scheduled-lessons route module (find it under `src/routes/`) — `POST /:scheduledLessonId/preview-token` (thin)
- Modify: `packages/server/src/routes/programs.ts:1,84-121` — delete `POST /api/preview-token` and the `crypto` import (D24)
- Modify: `packages/server/.env.example`, `docker-compose.yml` (server env) — `PREVIEW_TOKEN_SECRET` (commented), `MEMBER_APP_PORT=5180`, `MEMBER_APP_URL` (commented)
- Modify: `scripts/builder-verify.mjs` — `safeEnv` passes `PREVIEW_TOKEN_SECRET`, `MEMBER_APP_PORT`, `MEMBER_APP_URL` through (D30)
- Test: `packages/server/test/preview-token.test.ts`, `packages/server/test/lesson-preview-issue.test.ts`

**Interfaces:**
- Produces (C1): `POST /api/lessons/:lessonId/preview-token`, session auth → 201 `{ token, url, expiresAt, lessonVersionId }`; 401 · 404 `NOT_FOUND` · 404 `NO_VERSION` · 503 `PREVIEW_UNAVAILABLE`
- Produces (C2): `POST /api/scheduled-lessons/:scheduledLessonId/preview-token` → 201 as C1; 401 · 404 `NOT_FOUND` · 404 `NO_VERSION` · 503 `PREVIEW_UNAVAILABLE`
- Produces: `signPreviewToken` — takes `{ lessonVersionId, userId, scheduledLessonId (string or null), exp (unix seconds) }`, returns the token string; `verifyPreviewToken` — takes a token, returns the claims or a failure `'invalid' | 'expired'`; `assertPreviewAccess` — takes the claims, re-runs the issuing access rule and the lesson/version existence, throws `ContentError` 404 `PREVIEW_GONE` (Task 5 and Task 6 call it).

**Behaviour:**
- token = `base64url(JSON claims) + '.' + base64url(HMAC-SHA256(secret, that first part))`; 15-minute expiry; verification compares the MAC with `timingSafeEqual` first (any mismatch or malformed token → `invalid`, whatever the expiry), then checks `exp` (`expired`) (D15)
- secret: `PREVIEW_TOKEN_SECRET`; unset with `NODE_ENV=production` → C1/C2 503 `PREVIEW_UNAVAILABLE`; unset otherwise → the fixed literal `makeready-dev-preview-secret` (D30)
- C1 access: `resolveLessonAccess(tx, userId, lessonId)`; none → 404 `NOT_FOUND` (D15)
- C1 version: the program draft (`enrollmentId: null, status: DRAFT`) else the latest published (`enrollmentId: null, status: PUBLISHED`, highest `number`); neither → 404 `NO_VERSION`; never calls `getOrCreateDraft`, never creates a row (D2)
- C2 access: the user manages the scheduled lesson's enrollment (`enrollmentManageFilter`) or passes `canManageOrgContent` for the program's organisation; else 404 `NOT_FOUND`; `removedAt` set → 404 `NOT_FOUND`; version = its `currentVersionId`, none → 404 `NO_VERSION` (D16, D26)
- `url`: in development `http://<request Host's hostname>:<MEMBER_APP_PORT or 5180>/preview/<token>`; otherwise `<MEMBER_APP_URL>/preview/<token>`, unset → 503 `PREVIEW_UNAVAILABLE` (D31)
- every error through `sendContentError` with D27's codes (D27)

**Pattern:**
- `packages/server/src/services/fixture-access.ts:7,19` — `timingSafeEqual`
- `packages/server/src/services/lesson-version.service.ts:134-138,162` — the published and draft queries

**Tests:**

```ts
it('a forged token is invalid even when also expired', () => {
  const t = signPreviewToken({ lessonVersionId: 'v', userId: 'u', scheduledLessonId: null, exp: 1 })
  const forged = t.slice(0, -2) + (t.endsWith('A') ? 'BB' : 'AA')
  expect(verifyPreviewToken(forged)).toEqual({ ok: false, reason: 'invalid' })
  expect(verifyPreviewToken(t)).toEqual({ ok: false, reason: 'expired' })
})
it('C1 issues a token for the draft and creates no version', async () => {
  const before = await prisma.lessonVersion.count({ where: { lessonId: w.lessonId } })
  const res = await request(app).post(`/api/lessons/${w.lessonId}/preview-token`).set('Authorization', bearer(w.leader.token)).set('Host', '192.168.1.20:3010')
  expect(res.status).toBe(201)
  expect(res.body.lessonVersionId).toBe(w.draftVersionId)
  expect(res.body.url).toBe(`http://192.168.1.20:5180/preview/${res.body.token}`)
  expect(Date.parse(res.body.expiresAt) - Date.now()).toBeGreaterThan(14 * 60_000)
  expect(await prisma.lessonVersion.count({ where: { lessonId: w.lessonId } })).toBe(before)
})
it('C1 falls back to the latest published version', async () => {
  const pub = await seedPublishedLesson(w, [{ activityKey: 'k1' }])
  const res = await request(app).post(`/api/lessons/${pub.lessonId}/preview-token`).set('Authorization', bearer(w.leader.token))
  expect(res.body.lessonVersionId).toBe(pub.versionId)
})
it('C1 for a lesson with no version is 404 NO_VERSION', async () => {
  const res = await request(app).post(`/api/lessons/${lessonWithoutVersions}/preview-token`).set('Authorization', bearer(w.leader.token))
  expect(res.status).toBe(404); expect(res.body.code).toBe('NO_VERSION')
})
it('an outsider gets 404 NOT_FOUND on C1 and C2', async () => {
  const a = await request(app).post(`/api/lessons/${w.lessonId}/preview-token`).set('Authorization', bearer(w.outsider.token))
  const b = await request(app).post(`/api/scheduled-lessons/${s.scheduledLessonId}/preview-token`).set('Authorization', bearer(w.outsider.token))
  expect([a.status, a.body.code, b.status, b.body.code]).toEqual([404, 'NOT_FOUND', 404, 'NOT_FOUND'])
})
it("C2 issues to a group leader managing the enrollment in another organisation", async () => {
  const res = await request(app).post(`/api/scheduled-lessons/${s.scheduledLessonId}/preview-token`).set('Authorization', bearer(s.otherOrgGroupLeader.token))
  expect(res.status).toBe(201)
})
it('C2 on a removed scheduled lesson is 404 NOT_FOUND', async () => { /* set removedAt, expect 404 NOT_FOUND */ })
it('production without the secret answers 503 PREVIEW_UNAVAILABLE', async () => {
  vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('PREVIEW_TOKEN_SECRET', '')
  const res = await request(app).post(`/api/lessons/${w.lessonId}/preview-token`).set('Authorization', bearer(w.leader.token))
  expect([res.status, res.body.code]).toEqual([503, 'PREVIEW_UNAVAILABLE'])
  vi.unstubAllEnvs()
})
it('the old POST /api/preview-token is gone', async () => {
  const res = await request(app).post('/api/preview-token').set('Authorization', bearer(w.leader.token)).send({})
  expect(res.status).toBe(404)
})
```

- [ ] **Step 1: Write the listed tests** — build the C2 world with `seedEnrolledProgram` and a group leader from a second org (extend `test/helpers/content-world.ts` if needed)
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/preview-token.test.ts test/lesson-preview-issue.test.ts`, watch them fail**
- [ ] **Step 3: Implement the token module, the service, the two thin routes; delete the old route; add the env lines**
- [ ] **Step 4: `docker restart makeready-server`; run the tests and `npx --no-install tsc --noEmit`** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): preview tokens for a lesson and a scheduled lesson (C1, C2)`

### Task 5: C3 — the preview payload
App: server
Phase: 2
Recipe: `/api`
Decisions: D15, D17, D27, D28, D29, D42, D45, D46

**Files:**
- Create: `packages/document/src/preview-payload.ts` — `previewPayloadSchema` (C3's shape); exported from `packages/document/src/index.ts`
- Create: `packages/server/src/services/preview-payload.service.ts` — assemble, filter, convert
- Create: `packages/server/src/routes/preview.ts` — thin `GET /api/preview/:token`; mounted at `/api/preview` before any session middleware; reads no session
- Modify: `packages/server/src/middleware/request-logger.ts:30-35` — skip `/api/preview/` paths (D42)
- Test: `packages/server/test/preview-payload.test.ts`

**Interfaces:**
- Consumes: `verifyPreviewToken`, `assertPreviewAccess` (Task 4).
- Produces (C3): `GET /api/preview/:token` → 200, or 401 `PREVIEW_INVALID` · 410 `PREVIEW_EXPIRED` · 404 `PREVIEW_GONE`. The body, verbatim from D17/D28:

```ts
{
  preview: true,
  lesson: { id, title, dayNumber /* Lesson.position; null when the scheduled lesson has no lessonId */,
            scheduledDate /* C2 only, ISO timestamp (send time); else null */, estimatedSeconds },
  activities: [{ activityKey, position, kind, title, document, youtube }],
  media: { [mediaIdOrVideoId]: { url, width, height, kind, posterUrl, durationSeconds, ready,
                                 playbackUrl? /* only when the video's status is ready */,
                                 captionsUrl? /* /api/preview/<token>/captions/<videoId>, only when transcriptStatus is ready */ } },
  progress: { lesson: null, activities: {} },
  responses: {}, next: null, streak: null,
}
```

- Produces: `previewPayloadSchema` in `@makeready/document` (C7) — the Zod schema of that body; the web validates its Playwright fixtures against it.

**Behaviour:**
- order: signature (401) → expiry (410) → `assertPreviewAccess` (404 `PREVIEW_GONE`) (D15)
- never `responseCount`, `id` or `lessonVersionId` on an activity; never `uploaderName`; no `presentation`; no image variants (D28)
- every canvas Bible document converted with `canvasBibleToFlow` before sending, whatever `BIBLE_FLOW_CONVERT_ON_WRITE` says (D29)
- a video not `ready` → `ready: false`, no `playbackUrl`; a media ref with no row is simply absent from `media` (D45)
- the token is honoured only under `/api/preview/*`; no write route accepts it (§server)
- request logs never persist a `/api/preview/` path (D42)

**Pattern:**
- `packages/server/src/services/lesson-version.service.ts:97-129` — `payloadFor` (start from it, then filter)
- `packages/server/src/services/content-media.service.ts:99-129` — `buildMediaMap`, dual-keyed

**Tests:**

```ts
it('a valid token returns the filtered payload that the schema accepts', async () => {
  const res = await request(app).get(`/api/preview/${token}`)
  expect(res.status).toBe(200)
  expect(res.body.preview).toBe(true)
  expect(res.body.progress).toEqual({ lesson: null, activities: {} })
  expect(previewPayloadSchema.safeParse(res.body).success).toBe(true)
  expect(JSON.stringify(res.body)).not.toMatch(/responseCount|uploaderName|lessonVersionId/)
})
it('a forged token is 401 even when also expired', async () => {
  const res = await request(app).get(`/api/preview/${forgedExpired}`)
  expect([res.status, res.body.code]).toEqual([401, 'PREVIEW_INVALID'])
})
it('an expired token is 410', async () => {
  const res = await request(app).get(`/api/preview/${expired}`)
  expect([res.status, res.body.code]).toEqual([410, 'PREVIEW_EXPIRED'])
})
it('a token whose version was deleted is 404 PREVIEW_GONE', async () => { /* delete the version, expect 404 PREVIEW_GONE */ })
it('a canvas Bible page arrives as flow', async () => {
  const bible = (await request(app).get(`/api/preview/${bibleToken}`)).body.activities.find((a: any) => a.kind === 'bible')
  expect(bible.document.content.layout).toBe('flow')
})
it('a processing video has ready false and no playbackUrl', async () => {
  const m = (await request(app).get(`/api/preview/${token}`)).body.media[processingVideoId]
  expect(m.ready).toBe(false); expect(m).not.toHaveProperty('playbackUrl')
})
it('the request log never stores a preview path', async () => {
  await request(app).get(`/api/preview/${token}`)
  expect(await prisma.requestLog.count({ where: { path: { startsWith: '/api/preview/' } } })).toBe(0)
})
```

- [ ] **Step 1: Write the listed tests** (adjust the request-log model name to the one `request-logger.ts` writes; use the flow marker `canvasBibleToFlow` produces)
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/preview-payload.test.ts`, watch them fail**
- [ ] **Step 3: Write `previewPayloadSchema`, the service, the route; add the logger skip**
- [ ] **Step 4: `docker restart makeready-server`; run the tests and `npx --no-install tsc --noEmit`** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): the read-only preview payload (C3)`

### Task 6: C4 — captions, and the contract freeze
App: server
Phase: 2
Recipe: `/api`
Decisions: D6, D15, D18, D27

**Files:**
- Create: `packages/server/src/services/preview-captions.service.ts` — WebVTT from segments
- Modify: `packages/server/src/routes/preview.ts` — `GET /:token/captions/:videoId`
- Test: `packages/server/test/preview-captions.test.ts`

**Interfaces:**
- Consumes: `verifyPreviewToken`, `assertPreviewAccess` (Task 4); `documentMediaRefs` (`@makeready/document`).
- Produces (C4): `GET /api/preview/:token/captions/:videoId` → 200 `Content-Type: text/vtt; charset=utf-8`; 404 `NO_TRANSCRIPT` · 401 · 410 · 404 `PREVIEW_GONE`.
- Produces: `segmentsToVtt` — takes the segments array (unknown JSON), returns the VTT string.

**Behaviour:**
- served only for a `videoId` among the token version's `documentMediaRefs` whose `transcriptStatus` is `ready`; anything else 404 `NO_TRANSCRIPT` (D18)
- one cue per segment `{ text, startMs, endMs }`; a segment missing a field, with non-finite times or `endMs <= startMs` is skipped; `-->` in text becomes `--&gt;`; runs of blank lines inside text collapse to one line break (D18)
- timestamps `HH:MM:SS.mmm` (D18)

**Tests:**

```ts
it('segmentsToVtt writes one cue per segment and skips malformed ones', () => {
  const vtt = segmentsToVtt([
    { text: 'Hello --> world', startMs: 0, endMs: 1500 },
    { text: 'bad', startMs: 2000, endMs: 1000 },
    { text: 'a\n\n\nb', startMs: 3_600_000, endMs: 3_601_250 },
  ])
  expect(vtt).toBe('WEBVTT\n\n00:00:00.000 --> 00:00:01.500\nHello --&gt; world\n\n01:00:00.000 --> 01:00:01.250\na\nb\n')
})
it('C4 serves VTT for a video in the token version', async () => {
  const res = await request(app).get(`/api/preview/${token}/captions/${videoWithSegments}`)
  expect(res.status).toBe(200); expect(res.headers['content-type']).toMatch(/^text\/vtt/)
})
it('C4 is 404 NO_TRANSCRIPT without segments and for a video outside the version', async () => {
  const a = await request(app).get(`/api/preview/${token}/captions/${videoWithoutTranscript}`)
  const b = await request(app).get(`/api/preview/${token}/captions/${otherOrgVideo}`)
  expect([a.status, a.body.code, b.status, b.body.code]).toEqual([404, 'NO_TRANSCRIPT', 404, 'NO_TRANSCRIPT'])
})
it('C4 answers 401 for a forged token', async () => {
  expect((await request(app).get(`/api/preview/${forged}/captions/${videoWithSegments}`)).status).toBe(401)
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd packages/server && npx vitest run test/preview-captions.test.ts`, watch them fail**
- [ ] **Step 3: Implement `segmentsToVtt`, the service and the route**
- [ ] **Step 4: `docker restart makeready-server`; run the full server suite (`npx vitest run --exclude=test/integration/production.test.ts`), `npx --no-install tsc --noEmit`, `npm run schema:validate`** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): preview captions as WebVTT (C4)`
- [ ] **Step 6: Record the freeze** — `node "$BUILDER_DIR"/scripts/advance.mjs docs/features/member-preview --set "contract=frozen <YYYY-MM-DD>" --commit "chore(member-preview): contract frozen"` once the phase verifies

### Task 7: `packages/viewer-core` scaffold, D12 written, the bounce in the vectors
App: web
Phase: 3
Recipe: `test-driven-development`
Decisions: D1, D12, D20, D25, D46

**Files:**
- Modify: `package.json` — `workspaces`: `packages/server`, `packages/document`, `packages/viewer-core`, `packages/web` (D46)
- Create: `packages/viewer-core/package.json` (`@makeready/viewer-core`, ESM, no React, no MobX), `tsconfig.json`, `src/index.ts`
- Create: `packages/web/package.json` (`@makeready/web`, private; `scripts.test: vitest run`), `packages/web/tsconfig.json`, `packages/web/vitest.config.ts` — `include: ['src/**/*.test.{ts,tsx}', '../viewer-core/src/**/*.test.ts']` (viewer-core's tests run in the web suite, D46)
- Create: `packages/viewer-core/viewer-engine-vectors.json` — a **copy** of `packages/iphone/MakeReady/UI2/Viewer/viewer-engine-vectors.json` with the three R6 bounce rows added (never edit or move the iPhone copy, F13)
- Create: `packages/viewer-core/src/__tests__/vectors-file.test.ts`
- Modify: `docs/features/activity-viewer/02-content-schema.md` §4 — D12's definition in CSS terms; `07-schema-gaps.md` S11 — its line-box recommendation marked superseded by member-preview D12

**Interfaces:**
- Produces (C8, part): `packages/viewer-core/viewer-engine-vectors.json` — 39 rows: the 36 existing plus the bounce rows below.

**Behaviour:**
- the bounce rows, from `01` §5/§13 (P5, R6): overshoot `min(40, 0.012 × arrival speed)` pt, return on the §6 spring, `drag` stays 0; they replace the expectation of `"inner limit stops momentum at max"` (row 11), which becomes `"inner limit overshoots"` (D1)
- D12 text, written into `02` §4: line spacing applies between lines only, none above a block's first line or below its last; no letter-spacing; a stored `lineHeight` on an unthemed canvas text object is ignored; on the web, block-edge leading is trimmed (`text-box: trim-both cap alphabetic` is not relied on — the renderer subtracts the half-leading at each edge) (D12)
- build-time risk (F10): **human step before this phase** — the main checkout's `.claude/builder.md` must carry F10's `web-vitest`, `web-types`, `web-build`, `web-playwright`, `web-chrome-tokens` and the `agent_walk` web additions. Before Step 1, `grep -q web-vitest .claude/builder.md` on the target branch; absent → stop and park as a `human-step` naming F10 (never edit the config)

**Tests:**

```ts
import vectors from '../../viewer-engine-vectors.json'
it('the copy keeps the 36 shared rows and adds the bounce', () => {
  expect(vectors).toHaveLength(39)
  const names = vectors.map((v: any) => v.name)
  for (const n of ['inner limit overshoots', 'overshoot is capped', 'top overshoots too']) expect(names).toContain(n)
  expect(names).not.toContain('inner limit stops momentum at max')
})
it('the bounce rows state their peak and return', () => {
  const byName = Object.fromEntries(vectors.map((v: any) => [v.name, v]))
  expect(byName['inner limit overshoots'].expect).toMatchObject({ peakOvershoot: 24, inner: [900, 0], drag: 0 })
  expect(byName['overshoot is capped'].expect).toMatchObject({ peakOvershoot: 40, inner: [900, 0] })
  expect(byName['top overshoots too'].expect).toMatchObject({ peakOvershoot: -24, inner: [0, 0] })
})
```

- [ ] **Step 1: Check F10's config lines are on the target (else park); write the listed tests**
- [ ] **Step 2: Run `cd packages/web && npx vitest run`, watch them fail**
- [ ] **Step 3: Scaffold both packages, copy the vectors and add the three rows (`input: { kind: 'tick', ticks: 60 }`, start `owner: inner`, momentum 2000 / 6000 / −2000, `expect.peakOvershoot` as above); write D12 into `02` §4 and mark `07` S11; `npm install` at the root**
- [ ] **Step 4: Run `cd packages/web && npx vitest run && npx --no-install tsc --noEmit`; `node scripts/check-repo-layout.mjs --all`** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): viewer-core with the bounce in the shared vectors`

### Task 8: The TypeScript engine passes every vector
App: web
Phase: 3
Recipe: `test-driven-development`
Decisions: D1

**Files:**
- Create: `packages/viewer-core/src/engine.ts` — the `01` §4–§8 position model, ownership, snapping, active page, momentum and the bounce
- Create: `packages/viewer-core/src/rail.ts` — the §8 rail window
- Create: `packages/viewer-core/src/__tests__/engine.test.ts`

**Interfaces:**
- Produces (C8): `createEngine` — takes `{ viewportHeight, pageHeights, anchor?, drag?, owner?, inner?, momentum?, visited? }`, returns an engine with `move(dy)`, `lift(velocity)`, `tick(dtMs)` (each returns the output strings, e.g. `'commitStarted:1'`, `'settled:1'`), `state()` → `{ anchor, drag, owner, inner, settling, activeIndex, peakOvershoot }`, `thumb()`; `railWindow` — takes `{ active, pageCount }`, returns `{ start, slots }`. No React, no MobX, no DOM (P5).

**Behaviour:**
- the engine mirrors `packages/iphone/MakeReady/UI2/Viewer/ViewerEngine.swift` constant for constant (deceleration 0.998/ms, `endEpsilon 0.5`, `endSpeed 5`, outer limit 0.55×, tick = 1/60 s) (D1, P5)
- momentum reaching a limit overshoots `min(40, 0.012 × speed)` and returns on the §6 spring; `drag` stays 0 (P5, R6)

**Pattern:**
- `packages/iphone/MakeReady/UI2/Viewer/ViewerEngine.swift:1-80` — read it, port it; do not edit it

**Tests:**

```ts
import vectors from '../../viewer-engine-vectors.json'
describe.each(vectors as any[])('$name', (v) => {
  it('matches its expectation', () => {
    if (v.input.kind === 'rail') { expect(railWindow(v.input)).toEqual(v.expect); return }
    const e = createEngine(v.start)
    const outputs = runVector(e, v.input)   // drives move/lift/tick per input.kind, collecting outputs
    const { peakOvershoot, outputs: wantOut, ...want } = v.expect
    expect(e.state()).toMatchObject(want)
    if (wantOut) expect(outputs).toEqual(wantOut)
    if (peakOvershoot !== undefined) expect(e.state().peakOvershoot).toBeCloseTo(peakOvershoot, 0)
  })
})
```

- [ ] **Step 1: Write the test** (with a small `runVector` helper in the test file)
- [ ] **Step 2: Run `cd packages/web && npx vitest run ../viewer-core`, watch 39 fail**
- [ ] **Step 3: Port the engine and the rail**
- [ ] **Step 4: Run it** — 39 PASS
- [ ] **Step 5: Commit** — `feat(member-preview): the TypeScript viewer engine`

### Task 9: `render-fixtures.json` — D12 as numbers
App: web
Phase: 3
Recipe: `test-driven-development`
Decisions: D12, D20

**Files:**
- Create: `packages/viewer-core/scripts/measure-canvas.swift` — a macOS `swift` script that lays each fixture document's text with CoreText under D12's rule (the C-092 canvas rule: `packages/iphone/MakeReadyUI/CanvasTextObject.swift:45,510,553-557,1249-1270`), using the TTFs in `packages/iphone/MakeReadyUI/Resources/Fonts/`, and prints page height and line count per width
- Create: `packages/viewer-core/render-fixtures.json` — `[{ name, document, expect: { "375": { height, lines }, "393": {...}, "440": {...} } }]`
- Create: `packages/viewer-core/src/__tests__/render-fixtures-file.test.ts`

**Interfaces:**
- Produces (C8): `packages/viewer-core/render-fixtures.json` — documents valid against `@makeready/document`'s canvas schema, expectations measured at widths 375, 393, 440.

**Behaviour:**
- at least: a one-line block, a wrapping paragraph, two stacked blocks (no leading above the first or below the last), each of the five font families, an unthemed object carrying `lineHeight` (ignored), a themed text page per text-case/line-height variant, a decoration fixture per decoration kind (F4) (D12)
- expected values come only from `measure-canvas.swift`, re-runnable with `swift packages/viewer-core/scripts/measure-canvas.swift --write` (D12)

**Tests:**

```ts
import fixtures from '../../render-fixtures.json'
import { parseActivityDocument } from '@makeready/document'
it('every fixture is a valid document with three widths measured', () => {
  expect(fixtures.length).toBeGreaterThanOrEqual(10)
  for (const f of fixtures as any[]) {
    expect(() => parseActivityDocument(f.document, f.document.kind)).not.toThrow()
    for (const w of ['375', '393', '440']) {
      expect(Number.isInteger(f.expect[w].lines)).toBe(true)
      expect(f.expect[w].height).toBeGreaterThan(0)
    }
  }
})
it('the file is what measure-canvas.swift writes', () => {
  const out = execFileSync('swift', ['scripts/measure-canvas.swift', '--check'], { cwd: '../viewer-core' })
  expect(out.toString()).toContain('render-fixtures.json up to date')
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `cd packages/web && npx vitest run ../viewer-core`, watch them fail**
- [ ] **Step 3: Write the documents and the script; run it with `--write`**
- [ ] **Step 4: Run the tests** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): render fixtures from the canvas text rule`

### Task 10: The Swift engine reads viewer-core's vectors and bounces
App: iphone
Phase: 4
Recipe: `/animation-debug` · `/transition-review`
Decisions: D1, D20

**Files:**
- Modify: `packages/iphone/MakeReadyCaptureTests/ViewerEngineTests.swift:8` — loads `packages/viewer-core/viewer-engine-vectors.json` through `#filePath`, and asserts `peakOvershoot` when a row has one
- Modify: `packages/iphone/MakeReady/UI2/Viewer/ViewerEngine.swift` — the R6 bounce: momentum reaching a limit overshoots `min(40, 0.012 × speed)` and returns on the §6 spring; tracks `peakOvershoot`
- Delete: `packages/iphone/MakeReady/UI2/Viewer/viewer-engine-vectors.json`
- Modify: `packages/iphone/MakeReady.xcodeproj/project.pbxproj:454,698,1246,1940,2903,4753,4767,4797` — the file reference and its Resources membership in MakeReady, MakeReadyCapture and MakeReadyCaptureTests removed
- Modify: the native viewer's page view that applies `inner` (find it from `ActivityViewerContainer.swift:40,103`) — the whole page, pinned action included, moves by the overshoot

**Interfaces:**
- Consumes (C8): `packages/viewer-core/viewer-engine-vectors.json` (39 rows).

**Behaviour:**
- the vectors are read from viewer-core, never bundled (D20); the path is resolved from `#filePath` as `FlowContentTests.swift:43-46` does
- the bounce moves the whole page; `drag` stays 0 (P5, R6)

**Pattern:**
- `packages/iphone/MakeReadyCaptureTests/FlowContentTests.swift:43-46` — `#filePath` loading

**Tests:**

```swift
func testEveryVectorFromViewerCore() throws {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../viewer-core/viewer-engine-vectors.json").standardized
    let vectors = try JSONDecoder().decode([EngineVector].self, from: Data(contentsOf: url))
    XCTAssertEqual(vectors.count, 39)
    for v in vectors { try assertVector(v) }   // existing helper, plus peakOvershoot within 0.5
}
func testVectorsAreNotBundled() {
    XCTAssertNil(Bundle.main.url(forResource: "viewer-engine-vectors", withExtension: "json"))
}
```

- [ ] **Step 1: Repoint the test and add the bundle assertion**
- [ ] **Step 2: Run the `iphone-xctest` suite filtered to `ViewerEngineTests`, watch the three bounce rows fail**
- [ ] **Step 3: Add the bounce to `ViewerEngine.swift` and the page offset; delete the bundled copy and its pbxproj entries**
- [ ] **Step 4: Run it** — PASS; `swiftlint` from `packages/iphone/`
- [ ] **Step 5: Commit** — `feat(member-preview): the native viewer bounces and reads the shared vectors`

### Task 11: The native viewer measures text as the canvas does
App: iphone
Phase: 4
Recipe: `test-driven-development`
Decisions: D12, D20

**Files:**
- Modify: `packages/iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:291-351` — `textHeight` drops `.usesFontLeading` and measures with the C-092 rule
- Create: `packages/iphone/MakeReadyCaptureTests/RenderFixturesTests.swift`

**Interfaces:**
- Consumes (C8): `packages/viewer-core/render-fixtures.json` through `#filePath`.

**Behaviour:**
- line spacing between lines only; none above the first or below the last line; no tracking; an unthemed object's `lineHeight` ignored (D12)
- `BibleScripture` (flow) and the d2m player's height seed are not changed (D12)

**Tests:**

```swift
func testNativeViewerMatchesRenderFixtures() throws {
    for f in try loadRenderFixtures() {            // via #filePath
        for width in [375, 393, 440] {
            let m = ActivityViewerMapper.measure(document: f.document, width: CGFloat(width))
            let want = f.expect["\(width)"]!
            XCTAssertEqual(m.lines, want.lines, "\(f.name) @\(width)")
            XCTAssertEqual(m.height, want.height, accuracy: 1, "\(f.name) @\(width)")
        }
    }
}
```

- [ ] **Step 1: Write the test** (expose `measure(document:width:)` on the mapper if it has no such seam)
- [ ] **Step 2: Run it, watch it fail on the multi-block fixtures**
- [ ] **Step 3: Change `textHeight` to the canvas rule**
- [ ] **Step 4: Run it and the existing `ActivityViewerMapper` tests** — PASS
- [ ] **Step 5: Commit** — `fix(member-preview): the native viewer measures text as the canvas does`

### Task 12: `LessonPreviewActions` and the environment switch
App: iphone
Phase: 4
Recipe: `/ios-error-surface`
Decisions: D8, D15, D16, D32, D33

**Files:**
- Modify: `packages/iphone/MakeReady/Configuration.swift:29-60` — `webLessonPreview: Bool` per environment: Local `true`, Staging `false`, Production `false`
- Create: `packages/iphone/MakeReady/State/Actions/LessonPreviewActions.swift`
- Create: `packages/iphone/MakeReady/State/Models/LessonPreviewModels.swift` — `LessonPreviewToken` (`token`, `url`, `expiresAt`, `lessonVersionId`)
- Create: `packages/iphone/MakeReadyCaptureTests/LessonPreviewActionsTests.swift`
- Modify: `project.pbxproj` — the new files in the MakeReady target; then `ruby packages/iphone/scripts/capture-targets.rb`

**Interfaces:**
- Consumes: C1 `POST /api/lessons/:lessonId/preview-token`, C2 `POST /api/scheduled-lessons/:scheduledLessonId/preview-token` → 201 `{ token, url, expiresAt, lessonVersionId }`; errors `{ success: false, error, code }`.
- Produces: `LessonPreviewActions(api:state:onUnauthorized:)` with `mintToken(for: LessonPreviewSource) async -> Result<LessonPreviewToken, LessonPreviewFailure>`; `LessonPreviewSource` — `.lesson(id: String)` or `.scheduledLesson(id: String)`; `LessonPreviewFailure` — `.unavailable` (403/404/503), `.network`; `Configuration.webLessonPreview`.

**Behaviour:**
- 401 runs `onUnauthorized` (the app's sign-out) and returns `.unavailable` (D33)
- the token is never written to `AppState` (D33)
- one static flag per environment; no remote config (D8, D32)

**Pattern:**
- `packages/iphone/MakeReady/State/Actions/LineArtActions.swift:9-40` — init, injection, 401 handling

**Tests:**

```swift
func testMintForLessonPostsC1() async {
    let api = StubAPI(post: ["/api/lessons/L1/preview-token": tokenJSON])
    let r = await LessonPreviewActions(api: api).mintToken(for: .lesson(id: "L1"))
    XCTAssertEqual(try r.get().url.absoluteString, "http://127.0.0.1:5180/preview/abc")
}
func testMintForScheduledLessonPostsC2() async { /* .scheduledLesson(id: "S1") → /api/scheduled-lessons/S1/preview-token */ }
func test404AndNetworkAreFailures() async {
    let api = StubAPI(post: ["/api/lessons/L1/preview-token": .status(404)])
    XCTAssertEqual(await LessonPreviewActions(api: api).mintToken(for: .lesson(id: "L1")).failure, .unavailable)
}
func test401SignsOut() async { /* onUnauthorized called once */ }
func testFlagByEnvironment() {
    XCTAssertTrue(Configuration.webLessonPreview(for: .local))
    XCTAssertFalse(Configuration.webLessonPreview(for: .staging))
    XCTAssertFalse(Configuration.webLessonPreview(for: .production))
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the suite filtered to `LessonPreviewActionsTests`, watch them fail**
- [ ] **Step 3: Add the flag, the models and the Action**
- [ ] **Step 4: Run them** — PASS; `swiftlint`
- [ ] **Step 5: Commit** — `feat(member-preview): mint preview tokens from the app`

### Task 13: The web-view host and both Preview rows
App: iphone
Phase: 4
Recipe: `/push-page` · `/ios-error-surface`
Decisions: D2, D5, D8, D23, D33, D34, D35, D44, P16

**Files:**
- Create: `packages/iphone/MakeReady/UI2/Viewer/LessonPreviewHost.swift` — the container: pushes in, mints, loads, shows Retry/Close on failure
- Create: `packages/iphone/MakeReady/UI2/Viewer/LessonPreviewWebView.swift` — the `UIViewRepresentable` `WKWebView`
- Modify: `packages/iphone/MakeReady/UI2/Shell/UI2ShellModel.swift:19,95,148` — `case lessonPreview(source: LessonPreviewSource)`; in the hide-tab-bar list
- Modify: `packages/iphone/MakeReady/UI2/Shell/UI2Shell.swift:361` — the destination → `LessonPreviewHost`
- Modify: `packages/iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:485-562` — `lessonMenuRows`: **Preview lesson** with glyph `eye` first; hidden when the lesson has neither `draftVersionId` nor `publishedVersionId`; on Local pushes `.lessonPreview(.lesson(id:))`, elsewhere `.activityViewer(lessonVersionId: draftVersionId ?? publishedVersionId, …)`
- Modify: `packages/iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift:124-130` — Preview on Local pushes `.lessonPreview(.scheduledLesson(id:))`, else unchanged
- Tests: `packages/iphone/MakeReadyCaptureTests/LessonPreviewHostTests.swift`; extend `StudyProgramHomeContainerTests`

**Interfaces:**
- Consumes: `LessonPreviewActions.mintToken(for:)`, `LessonPreviewSource`, `Configuration.webLessonPreview` (Task 12); C6 `<url>[?muted=1]`, posting `{ type: "close" }` or `{ type: "expired" }` to `window.webkit.messageHandlers.lessonPreview`.
- Produces: `UI2Destination.lessonPreview(source:)`; `LessonPreviewHostModel` (`@Observable`) with `state` (`.loading`, `.loaded(URL)`, `.failed`), `start()`, `retry()`, `handle(message: [String: Any])`, `webContentProcessTerminated()`.

**Behaviour:**
- pushed first, then mints and loads; any mint failure or page-load failure → the same in-host message with Retry and Close over the web view; never the native viewer as fallback (D5, D33)
- Close is always shown; `close` message pops; `expired` and web-content-process termination mint again through the same source and reload (D23, D35)
- `allowsInlineMediaPlayback = true`; media needs a user gesture; scroll bounce and content inset adjustment off; inspectable in Debug (D34, D44)
- `UserDefaults` `previewMuted` true → `?muted=1` appended (D23, D34)
- no deep link, no notification target; no `.sheet`/`.fullScreenCover` (D44)

**Pattern:**
- `packages/iphone/MakeReady/UI2/Viewer/ViewerYouTubeHost.swift:58-70` — `WKWebView` set-up
- `.activityViewer` in `UI2ShellModel.swift:95` and `UI2Shell.swift:361` — destination wiring

**Tests:**

```swift
func testCloseMessagePops() { let m = model(); m.handle(message: ["type": "close"]); XCTAssertTrue(popped) }
func testExpiredRemints() async {
    let m = model(); await m.start(); m.handle(message: ["type": "expired"]); await settle()
    XCTAssertEqual(stub.mintCount, 2); XCTAssertEqual(m.state, .loaded(secondURL))
}
func testMintFailureShowsRetry() async {
    stub.next = .failure(.unavailable); let m = model(); await m.start()
    XCTAssertEqual(m.state, .failed); stub.next = .success(token); await m.retry()
    XCTAssertEqual(m.state, .loaded(token.url))
}
func testMutedAppendsQuery() async {
    UserDefaults.standard.set(true, forKey: "previewMuted"); defer { UserDefaults.standard.removeObject(forKey: "previewMuted") }
    let m = model(); await m.start()
    XCTAssertEqual(m.state, .loaded(URL(string: token.url.absoluteString + "?muted=1")!))
}
func testChevronPreviewIsFirstAndRoutesByEnvironment() {
    XCTAssertEqual(rows(lesson: withDraft, env: .local).first?.title, "Preview lesson")
    XCTAssertEqual(rows(lesson: withDraft, env: .local).first?.glyph, "eye")
    XCTAssertEqual(destination(for: withDraft, env: .local), .lessonPreview(source: .lesson(id: withDraft.id)))
    XCTAssertEqual(destination(for: withDraft, env: .staging), .activityViewer(lessonVersionId: withDraft.draftVersionId!, activityId: first))
}
func testChevronPreviewHiddenWithNoVersion() { XCTAssertFalse(rows(lesson: noVersions, env: .local).contains { $0.title == "Preview lesson" }) }
func testCalendarPreviewRoutesByEnvironment() { /* .local → .lessonPreview(.scheduledLesson(id:)); .production → .activityViewer */ }
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the filtered suite, watch them fail**
- [ ] **Step 3: Build the host model, the web view, the destination and both rows**
- [ ] **Step 4: Run them and `StudyProgramHomeContainerTests`** — PASS; `swiftlint`; run `/transition-review` over the diff
- [ ] **Step 5: Commit** — `feat(member-preview): preview a lesson in the web viewer on Local`

### Task 14: `AppState.designCatalogue` from C5, cached on disk
App: iphone
Phase: 5
Recipe: `/ios-error-surface`
Decisions: D10, D11, D19, D36

**Files:**
- Create: `packages/iphone/MakeReady/State/Models/DesignCatalogue.swift` — `Decodable` `DesignCatalogue { version, textThemes, bibleThemes, coverDesigns }` matching C5, plus `DesignCatalogue.builtIn` built from today's Swift catalogues
- Create: `packages/iphone/MakeReady/State/Actions/DesignCatalogueActions.swift`
- Create: `packages/iphone/MakeReady/State/Persistence/DesignCatalogueCache.swift` — its own file beside the state cache, keyed by environment and `version`
- Modify: `packages/iphone/MakeReady/State/AppState.swift:110-119` — `designCatalogue: DesignCatalogue` (starts as `.builtIn`), following `lineArt`
- Modify: the app's launch/sign-in load path where `LineArtActions` is first called — also call `DesignCatalogueActions.load()`
- Create: `packages/iphone/MakeReadyCaptureTests/DesignCatalogueTests.swift`

**Interfaces:**
- Consumes (C5): `GET /api/design-catalogue` with `If-None-Match`; 200 `{ version, textThemes[], bibleThemes[], coverDesigns[] }` + `ETag`; 304.
- Produces: `AppState.designCatalogue`; `DesignCatalogueActions(api:state:cache:)` with `load() async`; `DesignCatalogueCache` with `read(environment:) -> DesignCatalogue?` and `write(_:environment:)`.

**Behaviour:**
- cache-first: the disk copy goes into `AppState` before the request; the request sends `If-None-Match: "<version>"`; 200 replaces memory and disk; 304 keeps them (D11, D36)
- offline or a failure leaves `.builtIn` or the cached copy; no top banner (D11)
- never inside `PersistedState`; a `currentSchemaVersion` bump doesn't touch it (D36)
- entries carrying a decoration kind, verse style, cite placement, background kind or line-art key this build doesn't know decode, and are flagged `drawable == false` (D11)

**Tests:**

```swift
func testDecodesC5AndReplacesBuiltIn() async {
    let s = AppState(); await DesignCatalogueActions(api: stub(200, c5JSON), state: s, cache: tmpCache).load()
    XCTAssertEqual(s.designCatalogue.version, "abc"); XCTAssertEqual(try tmpCache.read(environment: .local)?.version, "abc")
}
func testOfflineFallsBackToBuiltIn() async {
    let s = AppState(); await DesignCatalogueActions(api: stub(.offline), state: s, cache: emptyCache).load()
    XCTAssertEqual(s.designCatalogue.textThemes.map(\.id), DesignCatalogue.builtIn.textThemes.map(\.id))
}
func test304KeepsCachedCopy() async { /* cache holds v1; stub 304; state ends at v1; request carried If-None-Match "v1" */ }
func testCacheSurvivesPersistedStateVersionBump() { /* write cache, wipe via StatePersistence schema bump path, read cache → still v1 */ }
func testUnknownDecorationIsNotDrawable() throws {
    let c = try JSONDecoder().decode(DesignCatalogue.self, from: c5JSONWithDecoration("sparkle"))
    XCTAssertFalse(c.textThemes.first { $0.id == "t-new" }!.drawable)
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the filtered suite, watch them fail**
- [ ] **Step 3: Model, cache, Action, `AppState` property, launch call**
- [ ] **Step 4: Run them** — PASS; `swiftlint`
- [ ] **Step 5: Commit** — `feat(member-preview): load the served design catalogue into AppState`

### Task 15: The six d2m-built files, through a handover request
App: iphone
Phase: 5
Recipe: `/ui2-resolve` (d2m-channel: `request_project_change`, never an edit)
Decisions: D11

**Files:**
- (d2m edits) `packages/iphone/MakeReadyUI/TextTheme.swift` (C-175), `CoverPage.swift` (C-173), `ActivityCanvas.swift`, `Screens/Activities/CoverEditorScreen.swift`, `ActivitiesEditorScreen.swift`, `FlowThemeStyle.swift`
- Create: `docs/features/member-preview/d2m-catalogue-request.md` — the request's reference doc, committed on the branch

**Interfaces:**
- Consumes: `DesignCatalogue` and its entry types (Task 14).
- Produces (via d2m): `TextTheme` decodable, its `textCase`, `lineHeight` and default `lineArt` as data, not id-keyed switches; `CoverPage` taking the `CoverDesign` passed in instead of `CoverDesign.of`; the other four reading themes and designs from a passed-in catalogue.

**Behaviour:**
- the reference doc names every file, the target shape above and D11's unknown-value rule (left out of pickers; a page carrying it draws its stored styles without that element; an unknown cover id draws as `middle`) (D11)
- build-time risk (F11): one `request_project_change` (lane `handover`, `references: ["docs/features/member-preview/d2m-catalogue-request.md"]`, `branch`: this branch) naming all six; then `wait_project_change` until done, answering any `questions` from D11 and calling it again on `timedOut`; park only when `next` starts `cannot be done:`

**Tests:**
- d2m's own capture and the iPhone suite after it lands

```swift
func testTextThemeDecodesWithBehaviourAsData() throws {
    let t = try JSONDecoder().decode(TextTheme.self, from: #"{"id":"x","textCase":"upper","lineHeight":1.4,"decorations":[]}"#.data(using: .utf8)!)
    XCTAssertEqual(t.textCase, .upper); XCTAssertEqual(t.lineHeight, 1.4)
}
func testCoverPageUnknownDesignDrawsMiddle() { XCTAssertEqual(CoverDesign.resolve(id: "nope", in: .builtIn).layout, .middle) }
```

- [ ] **Step 1: Commit the reference doc with these two tests in `MakeReadyCaptureTests/DesignCatalogueD2MTests.swift`**
- [ ] **Step 2: Run them, watch them fail to compile**
- [ ] **Step 3: `check_project_change`, then `request_project_change` (handover) and `wait_project_change` to done**
- [ ] **Step 4: Pull d2m's commits; run the full `iphone-xctest` suite** — PASS
- [ ] **Step 5: Commit** — `test(member-preview): d2m views read the served catalogue`

### Task 16: App readers and pickers read the served catalogue
App: iphone
Phase: 5
Recipe: `test-driven-development`
Decisions: D11, D37

**Files:**
- Modify: `packages/iphone/MakeReady/UI2/Containers/Programs/ActivitiesEditorContainer.swift:295,357,365,389,2725,3026-3188` — pickers read `AppState.designCatalogue`, drawable entries only
- Modify: `packages/iphone/MakeReady/UI2/Containers/Bible/BibleThemeCatalog.swift:1-75` — becomes the built-in fallback source for `DesignCatalogue.builtIn` only
- Modify: the app readers — `TextThemeEngine`, `TextThemeDocument`, `ActivitiesEditorMapper`, `ActivityThumbnail`, `LineArtPalette`, `FlowThemeCard`, `BibleTheming`, `BibleTier`, `UI2/Viewer/LineArtMapper` — look themes and designs up in `AppState.designCatalogue` and pass them into the d2m views (Task 15's shape)
- Modify: the ~15 tests that used the static catalogues — inject a `DesignCatalogue`
- Create: `packages/iphone/MakeReadyCaptureTests/CatalogueReadersTests.swift`

**Interfaces:**
- Consumes: `AppState.designCatalogue`, `DesignCatalogue.builtIn`, entry `drawable` (Task 14); Task 15's d2m shapes.

**Behaviour:**
- a non-drawable entry never appears in a picker; a page already carrying it draws its stored styles without that element; an unknown cover id draws as `middle` (D11)
- a text or Bible page's `theme.id` is looked up by page kind; a cover's `content.theme` in `coverDesigns` (D37)

**Tests:**

```swift
func testPickerHidesUndrawableTheme() {
    let s = AppState(); s.designCatalogue = catalogue(with: [drawable("a"), undrawable("b")])
    XCTAssertEqual(textThemePickerIDs(state: s), ["a"])
}
func testServedThemeAddedOnServerAppearsInPicker() { /* catalogue with a new drawable "t-new" → in picker */ }
func testUnknownCoverIdRendersMiddle() { XCTAssertEqual(coverLayout(for: "missing", state: AppState()), .middle) }
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them, watch them fail**
- [ ] **Step 3: Repoint the readers and pickers; update the tests that used the static catalogues**
- [ ] **Step 4: Run the full `iphone-xctest` suite** — PASS; `swiftlint`
- [ ] **Step 5: Commit** — `feat(member-preview): the editor and native viewer read the served catalogue`

### Task 17: `packages/web` — the app, its data and its checks
App: web
Phase: 6
Recipe: `test-driven-development`
Decisions: D4, D13, D14, D31, D40, D41, D42

**Files:**
- Modify: `packages/web/package.json` — Vite, React, MobX, `mobx-react-lite`, `react-router-dom`, `hls.js`, `@playwright/test`; `@makeready/document`, `@makeready/viewer-core`; scripts `dev`, `build`, `test`
- Create: `packages/web/index.html` — `<meta name="referrer" content="no-referrer">` (D42), viewport meta
- Create: `packages/web/vite.config.ts` — `server.host: true`, port from `MEMBER_APP_PORT` (default 5180), proxy `/api` → `MEMBER_API_TARGET` (default `http://localhost:3010`) (D31)
- Create: `packages/web/src/main.tsx`, `src/App.tsx` — route `/preview/:token`
- Create: `packages/web/src/stores/PreviewStore.ts` — MobX: loads C3 and C5, status `loading | ready | expired | failed`
- Create: `packages/web/src/chrome/` — chrome styles only, reading `var(--…)` from `src/styles/tokens.css`
- Create: `packages/web/scripts/check-chrome-tokens.mjs` (D41)
- Create: `packages/web/playwright.config.ts` — projects `webkit` (iPhone emulation) and `chromium` (Pixel emulation); serves C3/C5 from `packages/web/e2e/fixtures/*.json` via `page.route` (D40)
- Create: `packages/web/e2e/fixtures/preview-payload.json`, `design-catalogue.json` — validated against `previewPayloadSchema`
- Modify: `scripts/builder-verify.mjs` `setup` — `npx playwright install webkit chromium` (D40, F14)
- Modify: `.gitignore` — `packages/web/dist`, `packages/web/test-results`, `packages/web/playwright-report` (F14)
- Modify: `.claude/commands/dev-start.md` (or the skill it names) — starts `npm run dev -w packages/web` (F6)
- Tests: `packages/web/src/stores/PreviewStore.test.ts`, `packages/web/scripts/check-chrome-tokens.test.ts`

**Interfaces:**
- Consumes: C3 `GET /api/preview/:token` (Task 5's body; `previewPayloadSchema` from `@makeready/document`), C5 `GET /api/design-catalogue`; C9 `src/styles/tokens.css`.
- Produces: `PreviewStore` with `load(token)`, `status`, `payload`, `catalogue`, `muted`; `postToHost` — posts `{ type }` to `window.webkit?.messageHandlers?.lessonPreview` when present.

**Behaviour:**
- C3 410 → `status = 'expired'` and `postToHost({ type: 'expired' })` (D23, D35)
- the app never sends a non-GET request (§web)
- `?muted=1` → `muted = true` (P14)
- `check-chrome-tokens.mjs` fails on a hex colour, `rgb()`/`hsl()`, or a `px` length other than `0px`/`1px` in `src/chrome/` (D41)
- build-time risk (F12): this phase starts only when `packages/web/src/styles/tokens.css` is committed on the target branch (D14). Before Step 1, `git show <target>:packages/web/src/styles/tokens.css`; absent → stop and park as a `human-step` naming F12 (no interim tokens file)
- local only; no deploy config, no Railway service (D4)

**Tests:**

```ts
it('a 410 marks the store expired and tells the host', async () => {
  const posted: any[] = []; (window as any).webkit = { messageHandlers: { lessonPreview: { postMessage: (m: any) => posted.push(m) } } }
  fetchMock.get('/api/preview/t', { status: 410, body: { success: false, code: 'PREVIEW_EXPIRED' } })
  const s = new PreviewStore(); await s.load('t')
  expect(s.status).toBe('expired'); expect(posted).toEqual([{ type: 'expired' }])
})
it('a valid payload and catalogue make the store ready', async () => { /* both 200 from fixtures → status ready, payload.preview true */ })
it('the chrome check fails on a raw colour and passes on tokens', () => {
  expect(checkChrome({ 'a.css': '.x{color:#fff}' })).toEqual(['a.css: raw colour #fff'])
  expect(checkChrome({ 'a.css': '.x{color:var(--color-text);border-width:1px}' })).toEqual([])
  expect(checkChrome({ 'a.css': '.x{padding:12px}' })).toEqual(['a.css: raw length 12px'])
})
```

- [ ] **Step 1: Check `tokens.css` is on the target (else park); write the listed tests**
- [ ] **Step 2: Run `cd packages/web && npx vitest run`, watch them fail**
- [ ] **Step 3: Scaffold the app, the store, the check, the Playwright config and fixtures; `npm install` at the root**
- [ ] **Step 4: Run `npx vitest run && npx --no-install tsc --noEmit && npm run build && node scripts/check-chrome-tokens.mjs`** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): the member web app at /preview/:token`

### Task 18: The pager, the rail, the end page and the browser-height toggle
App: web
Phase: 6
Recipe: `test-driven-development`
Decisions: D3, D7, D23, D38, P6, P14, P15

**Files:**
- Create: `packages/web/src/viewer/Pager.tsx` — hand-built; drives transforms from `createEngine` outside React (refs + `requestAnimationFrame`)
- Create: `packages/web/src/viewer/Rail.tsx` — indicator only, from `railWindow`
- Create: `packages/web/src/viewer/EndPage.tsx` — lesson title, "End of lesson", Close
- Create: `packages/web/src/chrome/HeightToggle.tsx` — Full screen / In browser, rendered only when `preview: true`
- Create: `packages/viewer-core/src/browser-inset.ts` — the measured inset constants (D38)
- Create: `packages/web/src/viewer/stage.ts` — 440-wide stage centred; P6 scaling
- Tests: `packages/web/e2e/pager.spec.ts`, `packages/web/src/viewer/stage.test.ts`

**Interfaces:**
- Consumes: `createEngine`, `railWindow` (Task 8); `PreviewStore`, `postToHost` (Task 17).
- Produces: `browserInset` — takes a stage width (375, 393 or 440), returns the inset in points; `stageScale` — takes `{ pageHeight, viewportHeight, kind }`, returns the scale (1 for flow pages).

**Behaviour:**
- the end page has no streak and no up-next; Close posts `{ type: 'close' }` (D3, D23)
- opens at browser height (viewport minus `browserInset`); the toggle switches to full height (D7)
- `browserInset` values measured once in the iOS simulator's Safari (compact tab bar) at 375, 393, 440 and recorded in a comment with how they were measured (D38)
- a canvas page that fits 956 but not the viewport scales down whole; a flow page never scales (P6)
- stage 440 wide, centred (P15)

**Tests:**

```ts
it('a canvas page taller than the viewport scales; a flow page does not', () => {
  expect(stageScale({ pageHeight: 956, viewportHeight: 700, kind: 'canvas' })).toBeCloseTo(700 / 956)
  expect(stageScale({ pageHeight: 956, viewportHeight: 700, kind: 'flow' })).toBe(1)
})
test('swiping through to the end page and closing', async ({ page }) => {
  await openFixturePreview(page)
  for (let i = 0; i < pageCount; i++) await swipeUp(page)
  await expect(page.getByText('End of lesson')).toBeVisible()
  await page.getByRole('button', { name: 'Close' }).click()
  expect(await hostMessages(page)).toContainEqual({ type: 'close' })
})
test('the toggle switches between browser and full height', async ({ page }) => {
  await openFixturePreview(page)
  const h0 = await stageHeight(page)
  await page.getByRole('button', { name: 'Full screen' }).click()
  expect(await stageHeight(page)).toBeGreaterThan(h0)
})
```

- [ ] **Step 1: Measure the insets in the simulator's Safari (your own `builder-*` simulator, created and deleted by you); write the listed tests**
- [ ] **Step 2: Run `npx vitest run src/viewer && npx playwright test e2e/pager.spec.ts`, watch them fail**
- [ ] **Step 3: Build the pager, rail, end page, toggle and stage**
- [ ] **Step 4: Run them, plus `node scripts/check-chrome-tokens.mjs`** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): the web pager, rail, end page and height toggle`

### Task 19: Fonts and text metrics pass the render fixtures in WebKit
App: web
Phase: 6
Recipe: `test-driven-development`
Decisions: D12, D43

**Files:**
- Create: `packages/web/public/fonts/<family>/*.woff2` + each family's `OFL.txt` — lossless, unsubsetted WOFF2 of the TTFs in `packages/iphone/MakeReadyUI/Resources/Fonts/`, under their own names
- Create: `packages/web/scripts/convert-fonts.mjs` — the conversion (reproducible)
- Create: `packages/web/src/styles/fonts.css` — `@font-face` for `display`, `sans`, `serif`, `mono`, `classic`
- Create: `packages/web/src/render/text-metrics.ts` — D12 in CSS: line spacing between lines, block-edge half-leading trimmed, no letter-spacing, unthemed `lineHeight` ignored
- Create: `packages/web/e2e/render-fixtures.spec.ts`
- Modify: `docs/features/activity-viewer/02-content-schema.md` §6 — the stale `client/public/fonts` path → `packages/web/public/fonts` (F5)

**Interfaces:**
- Consumes (C8): `packages/viewer-core/render-fixtures.json`.
- Produces: `textBlockStyle` — takes a canvas text object and its theme (or none), returns the CSS properties; `measureRendered` — a test helper returning `{ height, lines }` for a rendered fixture.

**Behaviour:**
- WOFF2 conversion is lossless and the fonts keep their names (D43); build-time risk (F5): confirm against the OFL FAQ that a lossless WOFF2 conversion is not a Modified Version and quote the FAQ line in the report
- line counts exact, heights within 1 canvas unit, in WebKit (D12, D40)

**Tests:**

```ts
for (const f of fixtures) for (const w of [375, 393, 440])
  test(`${f.name} @${w}`, async ({ page }) => {
    test.skip(test.info().project.name !== 'webkit')
    await page.setViewportSize({ width: w, height: 956 })
    const m = await renderFixture(page, f.document)
    expect(m.lines).toBe(f.expect[w].lines)
    expect(Math.abs(m.height - f.expect[w].height)).toBeLessThanOrEqual(1)
  })
```

- [ ] **Step 1: Write the spec**
- [ ] **Step 2: Run `npx playwright test e2e/render-fixtures.spec.ts --project webkit`, watch it fail**
- [ ] **Step 3: Convert the fonts, write `fonts.css` and `text-metrics.ts`, fix `02` §6**
- [ ] **Step 4: Run it** — PASS; `node ../../scripts/check-repo-layout.mjs --all`
- [ ] **Step 5: Commit** — `feat(member-preview): self-hosted fonts and the canvas text metrics on the web`

### Task 20: Cover pages, theme lookup and line art
App: web
Phase: 7
Recipe: `test-driven-development`
Decisions: D9, D10, D11, D37

**Files:**
- Create: `packages/web/src/render/catalogue.ts` — theme lookup by page kind
- Create: `packages/web/src/render/LineArt.tsx` — draws an embedded drawing (`strokes[]`, `color`, `tones`, `x`, `y`, `width`, `rotation`)
- Create: `packages/web/src/render/CoverPage.tsx` — the 24 layouts, parameters from `coverDesigns`, the date line
- Tests: `packages/web/src/render/catalogue.test.ts`, `packages/web/e2e/cover.spec.ts`

**Interfaces:**
- Consumes: `PreviewStore.catalogue` (C5 shape), `lesson.scheduledDate`.
- Produces: `lookupTheme` — takes `(catalogue, pageKind, id)`, returns the theme or `null`; `lookupCover` — takes `(catalogue, id)`, returns the design or the `middle` design; `<LineArt drawing />`.

**Behaviour:**
- an unknown id, or a value this build can't draw, renders the stored styles without that element; an unknown cover id as `middle` (D37, D11)
- a theme's default drawing draws when the page carries none (D9)
- a null `scheduledDate` draws the date line from today in the device's time zone (D28)

**Tests:**

```ts
it('lookupCover falls back to middle', () => { expect(lookupCover(cat, 'nope').id).toBe('middle') })
it('lookupTheme searches by page kind', () => {
  expect(lookupTheme(cat, 'text', cat.textThemes[0].id)).toBe(cat.textThemes[0])
  expect(lookupTheme(cat, 'bible', cat.textThemes[0].id)).toBeNull()
})
test('the cover renders its design, title and default drawing', async ({ page }) => {
  await openFixturePreview(page)
  await expect(page.getByTestId('cover-page')).toHaveAttribute('data-design', fixtureCoverId)
  await expect(page.getByTestId('line-art')).toBeVisible()
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them, watch them fail**
- [ ] **Step 3: Implement lookup, line art and the cover**
- [ ] **Step 4: Run them** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): cover pages and line art on the web`

### Task 21: Themed text and Bible flow pages
App: web
Phase: 7
Recipe: `test-driven-development`
Decisions: D9, D12, D29, D37

**Files:**
- Create: `packages/web/src/render/TextPage.tsx` — canvas text page: text-theme decorations, italic, case, line height, line art
- Create: `packages/web/src/render/BiblePage.tsx` — flow only: verse styles, reference placements, decorations, quotes, drop cap, line art
- Create: `packages/web/src/render/decorations.tsx` — decoration shapes drawn from catalogue parameters
- Tests: `packages/web/e2e/themed-pages.spec.ts`

**Interfaces:**
- Consumes: `lookupTheme`, `<LineArt>` (Task 20); `textBlockStyle` (Task 19).

**Behaviour:**
- text themes apply decorations, italic, case and line height; Bible themes apply the flow styling list in D9 (D9)
- Bible pages are drawn as flow only (C3 converts canvas, D29)
- each decoration-kind render fixture (Task 9) passes in WebKit (F4, D12)

**Tests:**

```ts
test('a themed text page draws its decoration and case', async ({ page }) => {
  await gotoPage(page, 'themed-text')
  await expect(page.getByTestId('decoration')).toBeVisible()
  await expect(page.getByTestId('text-block').first()).toHaveCSS('text-transform', 'uppercase')
})
test('a themed Bible page draws verse styles and a drop cap', async ({ page }) => {
  await gotoPage(page, 'themed-bible')
  await expect(page.getByTestId('drop-cap')).toBeVisible()
  await expect(page.getByTestId('bible-reference')).toBeVisible()
})
```

- [ ] **Step 1: Write the spec**
- [ ] **Step 2: Run `npx playwright test e2e/themed-pages.spec.ts e2e/render-fixtures.spec.ts`, watch it fail**
- [ ] **Step 3: Implement the two pages and the decorations**
- [ ] **Step 4: Run them** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): themed text and Bible pages on the web`

### Task 22: Video with captions, and YouTube
App: web
Phase: 7
Recipe: `test-driven-development`
Decisions: D6, D18, D35, D39, D45, P14

**Files:**
- Create: `packages/web/src/render/VideoPage.tsx` — native HLS when `canPlayType('application/vnd.apple.mpegurl')`, else hls.js loaded dynamically; processing card when `ready: false`; ⋯ menu with Captions On/Off only when `captionsUrl` exists
- Create: `packages/web/src/render/captions.ts` — prefetches every video's VTT when the preview opens, as blob URLs
- Create: `packages/web/src/render/YouTubePage.tsx`
- Tests: `packages/web/src/render/captions.test.ts`, `packages/web/e2e/video.spec.ts`

**Interfaces:**
- Consumes: `media[*].playbackUrl`, `ready`, `captionsUrl`, `posterUrl` (C3); C4 `GET /api/preview/:token/captions/:videoId`.
- Produces: `prefetchCaptions` — takes the media map, returns a map of videoId → blob URL (failures omitted).

**Behaviour:**
- every captions file is fetched at open, so a late Captions On never hits C4 (D35)
- muted → every video starts muted (P14)
- `ready: false` → a processing card, no player; missing media → the page without it (D45)

**Tests:**

```ts
it('prefetchCaptions fetches each captionsUrl once and skips failures', async () => {
  fetchMock.get('/c/1', 'WEBVTT\n'); fetchMock.get('/c/2', 404)
  const m = await prefetchCaptions({ a: { captionsUrl: '/c/1' }, b: { captionsUrl: '/c/2' }, c: {} } as any)
  expect(Object.keys(m)).toEqual(['a']); expect(fetchMock.calls()).toHaveLength(2)
})
test('captions toggle on a video with a transcript, none without', async ({ page }) => {
  await gotoPage(page, 'video-with-captions')
  await page.getByRole('button', { name: 'More' }).click()
  await page.getByRole('menuitem', { name: 'Captions On' }).click()
  await expect(page.locator('video track')).toHaveAttribute('mode', /showing/)
  await gotoPage(page, 'video-no-captions'); await page.getByRole('button', { name: 'More' }).click()
  await expect(page.getByRole('menuitem', { name: /Captions/ })).toHaveCount(0)
})
test('a processing video shows its card', async ({ page }) => { await gotoPage(page, 'video-processing'); await expect(page.getByText('Processing')).toBeVisible() })
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run them, watch them fail**
- [ ] **Step 3: Implement the video page, captions prefetch and YouTube page**
- [ ] **Step 4: Run them** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): video with captions and YouTube on the web`

### Task 23: Poll and write pages, and the whole preview smoke
App: web
Phase: 7
Recipe: `test-driven-development`
Decisions: D3, D23, D35, D40

**Files:**
- Create: `packages/web/src/render/PollPage.tsx`, `packages/web/src/render/WritePage.tsx` — inputs work, labelled Preview, nothing sent
- Create: `packages/web/e2e/preview.spec.ts` — the whole fixture preview in WebKit and Chromium

**Interfaces:**
- Consumes: every renderer (Tasks 18–22), `PreviewStore`, `postToHost`.

**Behaviour:**
- poll and write accept input and show a "Preview" label; no request is sent (§web)
- the preview test fails if any non-GET request leaves the page (D40)
- a C3 410 posts `expired` and shows a Retry-able state (D35)

**Tests:**

```ts
test('the whole preview renders and sends nothing', async ({ page }) => {
  const writes: string[] = []
  page.on('request', r => { if (r.method() !== 'GET') writes.push(`${r.method()} ${r.url()}`) })
  await openFixturePreview(page)
  for (const id of ['cover-page', 'text-page', 'bible-page', 'video-page', 'youtube-page', 'poll-page', 'write-page']) {
    await expect(page.getByTestId(id)).toBeVisible(); await swipeUp(page)
  }
  await page.getByTestId('poll-option').first().click()
  await expect(page.getByText('End of lesson')).toBeVisible()
  expect(writes).toEqual([])
})
test('a 410 posts expired and offers retry', async ({ page }) => {
  await page.route('**/api/preview/*', r => r.fulfill({ status: 410, json: { success: false, code: 'PREVIEW_EXPIRED' } }))
  await page.goto('/preview/x')
  expect(await hostMessages(page)).toContainEqual({ type: 'expired' })
  await expect(page.getByRole('button', { name: 'Retry' })).toBeVisible()
})
```

- [ ] **Step 1: Write the spec**
- [ ] **Step 2: Run `npx playwright test e2e/preview.spec.ts`, watch it fail**
- [ ] **Step 3: Implement poll and write**
- [ ] **Step 4: Run the whole web suite: `npx vitest run && npx --no-install tsc --noEmit && npm run build && npx playwright test && node scripts/check-chrome-tokens.mjs`** — PASS
- [ ] **Step 5: Commit** — `feat(member-preview): poll and write pages, and the full preview smoke`
