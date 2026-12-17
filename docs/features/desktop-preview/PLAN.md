# desktop-preview — implementation plan

> **For agentic workers:** this plan is executed by `/builder:build`, one task at a time, with a
> fresh implementer per task, tested and reviewed as the go-ahead's test plan sets. Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A leader opens any lesson they manage in a desktop browser's member viewer, signed in by the API's Google session, from **Copy desktop link** on the phone.

**Architecture:** Server: session twins of the token preview routes (C12–C14), a link endpoint (C15), and a `desktop:` Google web sign-in that admits existing leaders only (C16). Web: two lesson routes, four access screens, wheel and key paging. iPhone: the menu row, the pasteboard write and C-141's toast.

**Tech Stack:** server — Express, Passport, Prisma, Vitest · web — React 18, react-router 6, MobX, Vitest, Playwright · iphone — SwiftUI, `@Observable`, XCTest.

**Spec:** `docs/features/desktop-preview/SPEC.md`

## Global Constraints

- Read FIRST the recipe skill or REFERENCE section named on your task's `Recipe:` line, then the SPEC section it implements. The spec is the contract, and **SPEC §Contract is frozen** — if the shape you need differs from it, STOP and report it rather than changing either side.
- **Your task touches ONE app.** Its `App:` line says which. Do not edit another app "while you are in there": a consumer change that is not in your task is a contract violation the spec did not authorize.
- Server: route modules stay thin, `src/services/` owns the logic; the schema YAML under `packages/server/schema/` is the source of truth and `npm run schema:diff` generates the migration — **never hand-edit a committed migration**; org-scoped RBAC is checked in the SERVICE layer and authorizes by the org-level check (`canManageOrgContent`), never by `creatorId`; zod validates every mutating body and must not silently strip fields the consumer sends; external integrations stay behind their service module. 🔴 `docker restart makeready-server` after ANY `packages/server/src` edit, or your test hits the old code.
- iPhone: `@Observable` + Actions; any server-derived collection more than one screen reads, or any screen mutates, lives in `AppState` (`EntityStore` when it has identity) and a mutating Action refreshes the derived state in the same call; no `APIClient` calls from Pages or Components; overlays through the typed `Route` system — 🔴 never `.sheet`, never `.fullScreenCover`, never `asyncAfter` choreography; `swiftlint` runs from `packages/iphone/`, never the repo root. Builder agents commit under the owner-approved `apps.iphone.commit: auto` policy; other iPhone commit flows retain their human approval requirements.
- Tests ship WITH the task: a service's unit test, a route's request test, a component's test, a schema change's `schema:validate` in the same commit. TDD: the failing test first.
- Commits: **exactly one commit for this task** — code and tests together — `<type>(desktop-preview): <subject>` where TICKET is the one in your brief. If review sends you back, each fix round is its own commit. **Never `git commit --amend`.**
- Never create a branch, a worktree or a ticket. Never open a PR. Never write to monday.com. Never hand-edit a committed migration. Never write a UI 2.0 contract, registry row or note — those belong to `/ui2-*` and `/d2m-*`.
- Report: status · commits · one-line test summary · concerns, under 15 lines; the detail goes to your report file.

## Phases

| Phase | App | Tasks | Goal |
|---|---|---|---|
| 1 | server | 1–3 | C12–C15 answer behind sign-in, leader and access checks |
| 2 | server | 4–5 | Desktop Google sign-in (C16), no account creation; the contract freezes |
| 3 | iphone | 6–9 | Copy desktop link in both lesson menus, with the "Link copied" toast |
| 4 | web | 10–12 | The lesson routes load by session with their access screens; Close only in the app |
| 5 | web | 13–15 | Wheel and key paging; desktop Playwright over the lesson-route states |

---

### Task 1: Access helpers exported and the payload keyed by version
App: server
Phase: 1
Recipe: /api
Decisions: D1, D5, D6, D22

**Files:** (under `packages/server/`)
- Modify: `src/services/permission.ts` — gains `canAccessIosApp`, moved verbatim from `routes/auth.ts:26-49`
- Modify: `src/routes/auth.ts:20-49` — delete the local function; import `canAccessIosApp` from `../services/permission.js` (callers at `:357`, `:581` unchanged)
- Modify: `src/services/lesson-preview.service.ts:46,57` — export `previewVersionOfLesson` and `resolveScheduledLessonAccess`; rename `previewUrl(token, requestHost)` to exported `viewerUrl(path, requestHost)` taking the path after the origin (`/preview/<token>` for `issue`)
- Modify: `src/services/preview-payload.service.ts:19,55` — new argument shape (Interfaces)
- Modify: `src/services/preview-captions.service.ts:51` — `previewCaptions` takes the version id
- Modify: `src/routes/preview.ts:33-35,70` — pass the new shapes
- Modify: `test/preview-payload.test.ts`, `test/preview-captions.test.ts` — call sites only; every existing assertion unchanged (C3 stays byte-identical)
- Test: `test/desktop-preview-access.test.ts` — `canAccessIosApp` and the `captionsBase` rule

**Interfaces:**
- Produces: `canAccessIosApp(userId)` — `Promise<boolean>`, unchanged rule (D5)
- Produces: `previewVersionOfLesson(tx, lessonId)` — `{ id }` or null, unchanged
- Produces: `resolveScheduledLessonAccess(tx, userId, scheduledLessonId)` — the schedule or null, unchanged
- Produces: `viewerUrl` — takes a path beginning `/` and the request host, returns the viewer URL; outside production `http://<host's hostname>:<MEMBER_APP_PORT or 5180><path>`, in production `<MEMBER_APP_URL without trailing slashes><path>`, throwing 503 `PREVIEW_UNAVAILABLE` when that is unset
- Produces: `buildPreviewPayload` — takes `{ lessonVersionId: string; scheduledLessonId?: string | null; captionsBase: string }`, returns the `PreviewPayload`; each ready transcript's `captionsUrl` is `` `${captionsBase}/captions/${videoId}` ``; still throws 404 `PREVIEW_GONE` for a missing version or schedule
- Produces: `previewCaptions` — takes a lesson version id and a video id, returns the WebVTT string or throws 404 `NO_TRANSCRIPT`

**Behaviour:**
- `canAccessIosApp` lives in `services/permission.ts`; `routes/auth.ts` holds no copy (D5)
- the token route passes `captionsBase: /api/preview/<token>` and the claims' ids, so C3 and C4 answer exactly as before (§Apps)

**Tests:**
- `only an active owner or role-holder is a leader` (D5)

```ts
it('only an active owner or role-holder is a leader', async () => {
  const u = await createUserWithApiKey({ email: `plain-${stamp}@content.test`, name: 'plain' })
  expect(await canAccessIosApp(u.userId)).toBe(false)
  expect(await canAccessIosApp(w.leader.userId)).toBe(true)
  await prisma.user.update({ where: { id: w.leader.userId }, data: { isActive: false } })
  expect(await canAccessIosApp(w.leader.userId)).toBe(false)
  await prisma.user.update({ where: { id: w.leader.userId }, data: { isActive: true } })
})
```

- `captionsUrl follows captionsBase` — the session path shape C12 needs (D1)

```ts
it('captionsUrl follows captionsBase', async () => {
  const payload = await buildPreviewPayload({ lessonVersionId: versionWithReadyVideo, captionsBase: `/api/lessons/${lessonId}/preview` })
  expect(payload.media[readyVideoId].captionsUrl).toBe(`/api/lessons/${lessonId}/preview/captions/${readyVideoId}`)
})
```

Seed `versionWithReadyVideo` / `readyVideoId` the way `test/preview-payload.test.ts` seeds its ready video (`:128-133`).

- [ ] **Step 1: Write the listed tests** — in `test/desktop-preview-access.test.ts` (content world, `test/helpers/content-world.ts`)
- [ ] **Step 2: Run `npx vitest run test/desktop-preview-access.test.ts` from `packages/server`, watch them fail** — FAIL, `canAccessIosApp` is not exported from `permission.ts`
- [ ] **Step 3: Move `canAccessIosApp`, export the two helpers, add `viewerUrl`, reshape `buildPreviewPayload` / `previewCaptions`, update `routes/preview.ts` and the two existing test files' call sites**
- [ ] **Step 4: Run `npx vitest run test/desktop-preview-access.test.ts test/preview-payload.test.ts test/preview-captions.test.ts test/lesson-preview-issue.test.ts` and `npx tsc --noEmit`, watch them pass** — PASS, existing assertions untouched
- [ ] **Step 5: Commit** — `refactor(desktop-preview): export preview access helpers and key the payload by version`

### Task 2: Session preview and captions routes (C12–C14)
App: server
Phase: 1
Recipe: /api
Decisions: D1, D3, D5, D6, D18, D22

**Files:** (under `packages/server/`)
- Create: `src/services/desktop-preview.service.ts` — the check order and the payload / captions by session
- Create: `src/routes/lesson-desktop-preview.ts` — thin router for C12–C14 (C15 joins it in Task 3)
- Modify: `src/services/content-errors.ts:8` — add `'SIGN_IN_REQUIRED' | 'LEADERS_ONLY'` to `ContentErrorCode`
- Modify: `src/index.ts:501` — `app.use('/api', lessonDesktopPreviewRoutes)` immediately before `app.use('/api/lessons', lessonsRoutes)` (after `passport.session()` and `authenticateApiKey`)
- Test: `test/desktop-preview-routes.test.ts`

**Interfaces:**
- Consumes: `canAccessIosApp`, `previewVersionOfLesson`, `resolveScheduledLessonAccess`, `buildPreviewPayload`, `previewCaptions` (Task 1); `resolveLessonAccess` (`lesson-version.service.ts:34-45`)
- Produces: `authorizeDesktopLesson(user, lessonId)` → `{ lessonVersionId }`; `authorizeDesktopScheduledLesson(user, id)` → `{ lessonVersionId, scheduledLessonId }`; `desktopPayload(source, captionsBase)` → the payload, `PREVIEW_GONE` mapped to 404 `NOT_FOUND`
- Produces (frozen contract, SPEC §Contract):

```
C12 GET /api/lessons/:lessonId/preview — session + D5 + resolveLessonAccess
    200 the C3 preview payload, preview: true, version per D1; captionsUrl /api/lessons/:lessonId/preview/captions/:videoId; Cache-Control: no-store
    401 SIGN_IN_REQUIRED · 403 LEADERS_ONLY · 404 NOT_FOUND · 404 NO_VERSION; body { success: false, error, code }
C13 GET /api/scheduled-lessons/:scheduledLessonId/preview — session + D5 + resolveScheduledLessonAccess
    200 as C12 with the schedule's dayNumber and scheduledDate; captionsUrl /api/scheduled-lessons/:id/preview/captions/:videoId
    errors as C12
C14 GET /api/lessons/:lessonId/preview/captions/:videoId · GET /api/scheduled-lessons/:id/preview/captions/:videoId — as C12 / C13
    200 text/vtt, as C4 · 401 · 403 · 404 NOT_FOUND · 404 NO_TRANSCRIPT
```

**Behaviour:**
- the order of checks is fixed, each a `ContentError` answered by `sendContentError` (D22): no `req.user` → 401 `SIGN_IN_REQUIRED`; `canAccessIosApp` false → 403 `LEADERS_ONLY`; no access (missing or not managed) → 404 `NOT_FOUND` with one body for both (D6); no version (lesson: `previewVersionOfLesson` null; schedule: `currentVersionId` null) → 404 `NO_VERSION`
- the version is resolved per request (D1)
- C13's payload passes `scheduledLessonId`, so `dayNumber` and `scheduledDate` come from the schedule exactly as C2's token does (D1)
- every C12–C14 response, errors included, sets `Cache-Control: no-store` (D22)
- bare `requireAuth` is not used on these routes (D22)
- C14 runs its page route's checks, then `previewCaptions` (D22)

**Tests:** (content world as `test/lesson-preview-issue.test.ts:16-44`; `get(url, token?)` is `request(app).get(url)` with `bearer(token)` when given; `plain` is a `createUserWithApiKey` user with no organisation; `lessonWithVideo` / `readyVideoId` seeded as `test/preview-payload.test.ts:128-133` does)

- `signed out is 401 SIGN_IN_REQUIRED on every session route, no-store` (D22)

```ts
it('signed out is 401 SIGN_IN_REQUIRED on every session route, no-store', async () => {
  const sl = s.scheduledLessonIds[0]
  for (const url of [`/api/lessons/${w.lessonId}/preview`, `/api/scheduled-lessons/${sl}/preview`, `/api/lessons/${w.lessonId}/preview/captions/v1`, `/api/scheduled-lessons/${sl}/preview/captions/v1`]) {
    const res = await get(url)
    expect([res.status, res.body]).toEqual([401, { success: false, error: expect.any(String), code: 'SIGN_IN_REQUIRED' }])
    expect(res.headers['cache-control']).toBe('no-store')
  }
})
```

- `a non-leader is 403; a leader without access gets the missing-lesson 404` (D5, D6)

```ts
it('a non-leader is 403; a leader without access gets the missing-lesson 404', async () => {
  expect((await get(`/api/lessons/${w.lessonId}/preview`, plain.token)).body.code).toBe('LEADERS_ONLY')
  const denied = await get(`/api/lessons/${w.lessonId}/preview`, w.outsider.token)
  const missing = await get('/api/lessons/no-such-lesson/preview', w.outsider.token)
  expect([denied.status, denied.body.code]).toEqual([404, 'NOT_FOUND'])
  expect(denied.body).toEqual(missing.body)
})
```

- `a leader gets the draft as a valid payload with session captions, served as WebVTT` (D1, D22)

```ts
it('a leader gets the draft as a valid payload with session captions, served as WebVTT', async () => {
  const res = await get(`/api/lessons/${lessonWithVideo}/preview`, w.leader.token)
  expect([res.status, res.headers['cache-control'], res.body.preview]).toEqual([200, 'no-store', true])
  expect(previewPayloadSchema.safeParse(res.body).success).toBe(true)
  expect(res.body.media[readyVideoId].captionsUrl).toBe(`/api/lessons/${lessonWithVideo}/preview/captions/${readyVideoId}`)
  const draft = await prisma.lessonVersion.findUniqueOrThrow({ where: { id: w.draftVersionId } })
  expect((await get(`/api/lessons/${w.lessonId}/preview`, w.leader.token)).body.lesson.title).toBe(draft.title)
  const vtt = await get(`/api/lessons/${lessonWithVideo}/preview/captions/${readyVideoId}`, w.leader.token)
  expect([vtt.status, vtt.headers['content-type']]).toEqual([200, expect.stringMatching(/^text\/vtt/)])
  expect((await get(`/api/lessons/${lessonWithVideo}/preview/captions/nope`, w.leader.token)).body.code).toBe('NO_TRANSCRIPT')
})
```

- `published-only plays; no version is NO_VERSION` (D1, D18)

```ts
it('published-only plays; no version is NO_VERSION', async () => {
  const pub = await seedPublishedLesson(w, [{ activityKey: 'k1' }])
  expect((await get(`/api/lessons/${pub.lessonId}/preview`, w.leader.token)).status).toBe(200)
  const none = await get(`/api/lessons/${lessonWithoutVersions}/preview`, w.leader.token)
  expect([none.status, none.body.code]).toEqual([404, 'NO_VERSION'])
})
```

- `a scheduled lesson carries its dayNumber and scheduledDate` (D1)

```ts
it('a scheduled lesson carries its dayNumber and scheduledDate', async () => {
  const id = s.scheduledLessonIds[0]
  const row = await prisma.scheduledLesson.findUniqueOrThrow({ where: { id } })
  const res = await get(`/api/scheduled-lessons/${id}/preview`, w.leader.token)
  expect(res.body.lesson.scheduledDate).toBe(row.scheduledDate.toISOString())
  expect(res.body.lesson.dayNumber).not.toBeNull()
})
```

- `a real session cookie reaches the route` — D3's path (`installLegacyAuthHelpers` / `legacyAgent`, `test/helpers/invitations-legacy-fixtures.ts:48-60`)

```ts
it('a real session cookie reaches the route', async () => {
  const agent = await legacyAgent(app, { userId: w.leader.userId })
  expect((await agent.get(`/api/lessons/${w.lessonId}/preview`)).status).toBe(200)
})
```

- [ ] **Step 1: Write the listed tests** — in `test/desktop-preview-routes.test.ts`
- [ ] **Step 2: Run `npx vitest run test/desktop-preview-routes.test.ts` from `packages/server`, watch them fail** — FAIL, 404 from Express (no route)
- [ ] **Step 3: Add the two error codes, `desktop-preview.service.ts` to the Behaviour, the router (thin: call the service, set `no-store`, `res.json` / `res.type('text/vtt; charset=utf-8').send`, catch → `sendContentError`) and the mount**
- [ ] **Step 4: Run the test file and `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): session preview and captions routes (C12–C14)`

### Task 3: Desktop-link endpoints (C15)
App: server
Phase: 1
Recipe: /api
Decisions: D1, D10, D13, D22

**Files:** (under `packages/server/`)
- Modify: `src/services/desktop-preview.service.ts` — `desktopLink`
- Modify: `src/routes/lesson-desktop-preview.ts` — the two GET routes
- Test: `test/desktop-preview-routes.test.ts` — a `C15` describe block

**Interfaces:**
- Consumes: `viewerUrl`, `resolveScheduledLessonAccess` (Task 1); `resolveLessonAccess`
- Produces: `desktopLink(user, { kind: 'lesson' | 'scheduledLesson'; id }, requestHost)` → `{ url }`
- Produces (frozen contract):

```
C15 GET /api/lessons/:lessonId/desktop-link · GET /api/scheduled-lessons/:id/desktop-link — session + resolveLessonAccess / resolveScheduledLessonAccess
    200 { url }. Production <MEMBER_APP_URL>/preview/lessons/<id> (or /preview/scheduled-lessons/<id>); development http://<request host>:<MEMBER_APP_PORT>/…
    401 · 404 NOT_FOUND · 503 PREVIEW_UNAVAILABLE (no MEMBER_APP_URL)
```

**Behaviour:**
- no user → 401 `SIGN_IN_REQUIRED`; no access → 404 `NOT_FOUND`; there is no leader check and no version check on C15 (§Contract Auth column) (D22)
- the URL is `viewerUrl('/preview/lessons/<id>' | '/preview/scheduled-lessons/<id>', req.get('host'))` — the same origin rules as the token links (D13)
- `Cache-Control: no-store` (D22)

**Tests:**
- `development links use the request host and MEMBER_APP_PORT` (D13)

```ts
it('development links use the request host and MEMBER_APP_PORT', async () => {
  vi.stubEnv('MEMBER_APP_PORT', '5190')
  const res = await get(`/api/lessons/${w.lessonId}/desktop-link`, w.leader.token).set('Host', '192.168.1.20:3010')
  expect(res.body).toEqual({ url: `http://192.168.1.20:5190/preview/lessons/${w.lessonId}` })
  const sch = await get(`/api/scheduled-lessons/${s.scheduledLessonIds[0]}/desktop-link`, w.leader.token).set('Host', '192.168.1.20:3010')
  expect(sch.body.url).toBe(`http://192.168.1.20:5190/preview/scheduled-lessons/${s.scheduledLessonIds[0]}`)
  vi.unstubAllEnvs()
})
```

- `production links use MEMBER_APP_URL, its absence is 503; signed out 401, no access 404` (D10, D22)

```ts
it('production links use MEMBER_APP_URL, its absence is 503; signed out 401, no access 404', async () => {
  vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', '')
  const missing = await get(`/api/lessons/${w.lessonId}/desktop-link`, w.leader.token)
  expect([missing.status, missing.body.code]).toEqual([503, 'PREVIEW_UNAVAILABLE'])
  vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org/')
  const ok = await get(`/api/lessons/${w.lessonId}/desktop-link`, w.leader.token)
  expect(ok.body.url).toBe(`https://api.makeready.org/preview/lessons/${w.lessonId}`)
  vi.unstubAllEnvs()
  expect((await get(`/api/lessons/${w.lessonId}/desktop-link`)).status).toBe(401)
  expect((await get(`/api/lessons/${w.lessonId}/desktop-link`, w.outsider.token)).body.code).toBe('NOT_FOUND')
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `npx vitest run test/desktop-preview-routes.test.ts`, watch them fail** — FAIL, 404 (no route)
- [ ] **Step 3: Implement `desktopLink` and the two routes**
- [ ] **Step 4: Run the file and `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): desktop-link endpoints (C15)`

### Task 4: Desktop sign-in rules and the Google strategy's no-create branch
App: server
Phase: 2
Recipe: /api
Decisions: D7, D8, D16

F9 (build-time risk, settled here): no test drives the Google strategy today (`src/routes/__tests__/auth.test.ts:42-65`) — extract `verifyGoogleSignIn(req, profile)` from `config/passport.ts` and test it with the Twilio mock (`test/invitations-links.test.ts:13-18`).

**Files:** (under `packages/server/`)
- Create: `src/services/desktop-sign-in.ts` — return-path validation, state parsing, the redirect and callback URLs
- Create: `src/services/google-sign-in.ts` — `verifyGoogleSignIn`, the find-or-create moved from `config/passport.ts:14-100`
- Modify: `src/config/passport.ts:7-106` — `passReqToCallback: true`; the verify callback becomes `(req, _a, _r, profile, done)` calling `verifyGoogleSignIn` and mapping its result to `done`
- Test: `test/desktop-sign-in.test.ts`

**Interfaces:**
- Produces: `RETURN_PATH` — the D8 pattern (below)
- Produces: `validReturnPath(value: unknown)` — the string when it matches `RETURN_PATH`, else null
- Produces: `desktopState` — takes a valid path, returns `` `desktop:${path}` ``
- Produces: `desktopPathFromState(state: unknown)` — the path after `desktop:` when it matches `RETURN_PATH`, else null
- Produces: `desktopRedirect(path, { leadersOnly }?)` — the redirect target
- Produces: `desktopCallbackUrl` — no arguments, returns `` `${MEMBER_APP_URL}/auth/google/callback` `` (trailing slashes trimmed) or undefined when `MEMBER_APP_URL` is unset
- Produces: `verifyGoogleSignIn` — takes the request (reads `req.query.state`) and the Google profile, returns `{ user: User } | { user: false; message: string }`, or throws on a profile without email

**Behaviour:**
- the pattern, exactly (D8):

```ts
export const RETURN_PATH = /^\/preview\/(lessons|scheduled-lessons)\/[A-Za-z0-9_-]{1,64}$/
```
- `desktopRedirect(path)` is `<MEMBER_APP_URL trimmed><path>` when `NODE_ENV === 'production'` and `MEMBER_APP_URL` is set, else the bare path; `{ leadersOnly: true }` appends `?signin=leaders-only`. Its origin never comes from the request (D8, F1)
- `verifyGoogleSignIn`: when `desktopPathFromState(req.query.state)` is non-null it finds the user by `googleId` only — an unknown account returns `{ user: false, message: 'No MakeReady account' }` and creates no user, organization or Twilio Verify service (D7)
- a known desktop account is updated as today; an inactive one returns `{ user: false, message: 'User account is inactive' }` (D7)
- every other state — `platform:ios`, `platform:web`, `link-profile:…`, `link-account:…`, a forged `desktop:` whose path fails `RETURN_PATH`, or none — runs today's find-or-create unchanged, Twilio provisioning included (D7, D8)

**Tests:** (`vi.mock('../src/services/twilio.js', …)` with `createVerifyService: vi.fn(async () => ({ success: true, serviceSid: 'VA-test' }))`; `profile(id)` builds `{ id, displayName: 'T', emails: [{ value: `${id}@g.test` }], photos: [] }`; `req(state)` is `{ query: { state } }`)

- `the return path and the state path accept only the two viewer routes` (D8, F6)

```ts
it('the return path and the state path accept only the two viewer routes', () => {
  expect(validReturnPath('/preview/lessons/abc')).toBe('/preview/lessons/abc')
  expect(validReturnPath('/preview/scheduled-lessons/A_b-9')).toBe('/preview/scheduled-lessons/A_b-9')
  for (const bad of ['//evil.com', 'https://evil.com/x', '/preview/../auth', '/preview/lessons/a?b', `/preview/lessons/${'a'.repeat(66)}`, '/preview/t', undefined, ['/preview/lessons/a']]) {
    expect(validReturnPath(bad)).toBeNull()
  }
  expect(desktopPathFromState('desktop:/preview/lessons/abc')).toBe('/preview/lessons/abc')
  for (const forged of ['desktop://evil.com', 'desktop:/auth/x', 'platform:web']) expect(desktopPathFromState(forged)).toBeNull()
})
```

- `the redirect is the bare path in development and MEMBER_APP_URL in production` (D8)

```ts
it('the redirect is the bare path in development and MEMBER_APP_URL in production', () => {
  expect(desktopRedirect('/preview/lessons/abc')).toBe('/preview/lessons/abc')
  expect(desktopRedirect('/preview/lessons/abc', { leadersOnly: true })).toBe('/preview/lessons/abc?signin=leaders-only')
  vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org/')
  expect(desktopRedirect('/preview/lessons/abc')).toBe('https://api.makeready.org/preview/lessons/abc')
  expect(desktopCallbackUrl()).toBe('https://api.makeready.org/auth/google/callback')
  vi.unstubAllEnvs()
})
```

- `a desktop sign-in finds a known account and creates nothing for an unknown one` (D7)

```ts
it('a desktop sign-in finds a known account and creates nothing for an unknown one', async () => {
  const [users, orgs] = [await prisma.user.count(), await prisma.organization.count()]
  const result = await verifyGoogleSignIn(req('desktop:/preview/lessons/abc'), profile(`g-${stamp}-new`))
  expect(result.user).toBe(false)
  expect([await prisma.user.count(), await prisma.organization.count()]).toEqual([users, orgs])
  expect(createVerifyService).not.toHaveBeenCalled()
  const known = await prisma.user.create({ data: { googleId: `g-${stamp}-known`, email: `k-${stamp}@g.test`, name: 'K' } })
  const again = await verifyGoogleSignIn(req('desktop:/preview/lessons/abc'), profile(`g-${stamp}-known`))
  expect(again.user && again.user.id).toBe(known.id)
})
```

- `ios, web and forged-desktop sign-ins still create an unknown user with an organisation` (D7, D8)

```ts
it.each(['platform:ios', 'platform:web', 'desktop:/auth/x'])('%s still creates an unknown user with an organisation', async (state) => {
  const id = `g-${stamp}-${state.replace(/\W/g, '')}`
  const result = await verifyGoogleSignIn(req(state), profile(id))
  expect(result.user).not.toBe(false)
  const user = await prisma.user.findUniqueOrThrow({ where: { googleId: id } })
  expect(await prisma.organization.count({ where: { ownerId: user.id } })).toBe(1)
  expect(createVerifyService).toHaveBeenCalled()
})
```

- [ ] **Step 1: Write the listed tests** — in `test/desktop-sign-in.test.ts`; `afterAll` deletes what the file created by `stamp`
- [ ] **Step 2: Run `npx vitest run test/desktop-sign-in.test.ts`, watch them fail** — FAIL, modules not found
- [ ] **Step 3: Write `desktop-sign-in.ts`; move the verify body into `google-sign-in.ts` adding the desktop branch; switch the strategy to `passReqToCallback: true`**
- [ ] **Step 4: Run the file, `npx vitest run src/routes/__tests__/auth.test.ts` and `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): desktop sign-in rules and no-create Google branch`

### Task 5: `/auth/google` return path and the callback's desktop branch (C16) — the contract freezes
App: server
Phase: 2
Recipe: /api
Decisions: D4, D5, D7, D8, D16, D17, D19

F9 (build-time risk, settled here): stub `passport.authenticate` for the callback tests — `vi.spyOn(passport, 'authenticate')` returning a middleware that invokes the route's custom callback with a chosen `(err, user, info)`.

**Files:** (under `packages/server/`)
- Modify: `src/routes/auth.ts:85-96` — `/auth/google` reads `return` and `account`
- Modify: `src/routes/auth.ts:133-402` — the callback's desktop branch
- Test: `test/desktop-sign-in-routes.test.ts`

**Interfaces:**
- Consumes: `validReturnPath`, `desktopState`, `desktopPathFromState`, `desktopRedirect`, `desktopCallbackUrl` (Task 4); `canAccessIosApp` (Task 1)
- Produces (frozen contract):

```
C16 GET /auth/google?platform=web&return=<path>[&account=choose] → /auth/google/callback
    302 to Google with redirect_uri=<MEMBER_APP_URL>/auth/google/callback (D16)
    on return 302 to <viewer origin><path>, or <path>?signin=leaders-only (D7), or <path> on a cancelled consent (D17)
    an invalid return is ignored (plain web sign-in)
```

**Behaviour:**
- `/auth/google`: when `platform` is not `ios` and `validReturnPath(req.query.return)` is non-null, the state is `desktopState(path)`; `callbackURL: desktopCallbackUrl()` is passed when defined (D16); `prompt: 'select_account'` is added only when `req.query.account === 'choose'` (D19). Otherwise exactly today's `platform:ios` / `platform:web` call (D8)
- callback, before `passport.authenticate`: `path = desktopPathFromState(req.query.state)`; when `path` and `req.query.error` is present → `res.redirect(desktopRedirect(path))`, never calling authenticate (D17)
- callback with `path`: `passport.authenticate` receives `callbackURL: desktopCallbackUrl()` when defined (D16); in the custom callback, `err` or `!user` → `res.redirect(desktopRedirect(path, { leadersOnly: true }))` instead of the 500 / `CLIENT_URL/login` (D7)
- success with `path`, placed ahead of the `platform:ios` and web branches: `canAccessIosApp(user.id)` true → `res.redirect(desktopRedirect(path))`; false → `await new Promise((r) => req.logout(() => r(undefined)))`, then `res.redirect(desktopRedirect(path, { leadersOnly: true }))` (D5, D7). No `memberId` is set in this branch
- a `desktop:` state whose path fails the pattern is `platform:web` throughout (D8)
- `link-profile:`, `link-account:`, `platform:ios` and web are untouched (D7)

**Tests:** (real passport for `/auth/google`; `stubAuthenticate(err, user)` spies `passport.authenticate` for the callback; `cb(state, query = '&code=x', agent = request(app))` GETs `/auth/google/callback?state=${state}${query}` with `.redirects(0)`; `L = 'desktop:/preview/lessons/abc'`; session agent via `installLegacyAuthHelpers`; `nonLeader` is a user with no organisation and no role)

- `a valid return sends a desktop state and the viewer-host callback to Google` (D8, D16)

```ts
it('a valid return sends a desktop state and the viewer-host callback to Google', async () => {
  vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
  const res = await request(app).get('/auth/google?platform=web&return=%2Fpreview%2Flessons%2Fabc').redirects(0)
  const google = new URL(res.headers.location)
  expect(google.searchParams.get('state')).toBe('desktop:/preview/lessons/abc')
  expect(google.searchParams.get('redirect_uri')).toBe('https://api.makeready.org/auth/google/callback')
  expect(google.searchParams.get('prompt')).toBeNull()
  vi.unstubAllEnvs()
})
```

- `account=choose adds select_account; an invalid return is plain web` (D8, D19)

```ts
it('account=choose adds select_account; an invalid return is plain web', async () => {
  const choose = new URL((await request(app).get('/auth/google?platform=web&return=%2Fpreview%2Flessons%2Fabc&account=choose').redirects(0)).headers.location)
  expect(choose.searchParams.get('prompt')).toBe('select_account')
  const evil = new URL((await request(app).get('/auth/google?platform=web&return=%2F%2Fevil.com&account=choose').redirects(0)).headers.location)
  expect(evil.searchParams.get('state')).toBe('platform:web')
  expect(evil.searchParams.get('prompt')).toBeNull()
  expect(evil.searchParams.get('redirect_uri')).toBe(process.env.GOOGLE_CALLBACK_URL)
})
```

- `a leader lands back on the path, in production on MEMBER_APP_URL whatever the Host` (D7, D8, F1)

```ts
it('a leader lands back on the path, in production on MEMBER_APP_URL whatever the Host', async () => {
  stubAuthenticate(null, leaderUser)
  expect((await cb(L)).headers.location).toBe('/preview/lessons/abc')
  vi.stubEnv('NODE_ENV', 'production'); vi.stubEnv('MEMBER_APP_URL', 'https://api.makeready.org')
  expect((await cb(L).set('Host', 'evil.com')).headers.location).toBe('https://api.makeready.org/preview/lessons/abc')
  vi.unstubAllEnvs()
})
```

- `a non-leader is logged out and sent to leaders-only` (D5, D7)

```ts
it('a non-leader is logged out and sent to leaders-only', async () => {
  stubAuthenticate(null, nonLeader)
  const agent = request.agent(app)
  const res = await cb(L, '&code=x', agent)
  expect(res.headers.location).toBe('/preview/lessons/abc?signin=leaders-only')
  expect((await agent.get(`/api/lessons/abc/preview`)).body.code).toBe('SIGN_IN_REQUIRED')
})
```

- `an unknown account and a strategy error both go to leaders-only` (D7)

```ts
it('an unknown account and a strategy error both go to leaders-only', async () => {
  stubAuthenticate(null, false)
  expect((await cb(L)).headers.location).toBe('/preview/lessons/abc?signin=leaders-only')
  stubAuthenticate(new Error('boom'), false)
  expect((await cb(L)).headers.location).toBe('/preview/lessons/abc?signin=leaders-only')
})
```

- `a cancelled consent returns to the bare path without authenticating` (D17)

```ts
it('a cancelled consent returns to the bare path without authenticating', async () => {
  const spy = stubAuthenticate(null, leaderUser)
  const res = await cb(L, '&error=access_denied')
  expect(res.headers.location).toBe('/preview/lessons/abc')
  expect(spy).not.toHaveBeenCalled()
})
```

- `a forged desktop state behaves as plain web` (D8, F6)

```ts
it('a forged desktop state behaves as plain web', async () => {
  stubAuthenticate(null, leaderUser)
  const res = await cb('desktop://evil.com')
  expect(res.headers.location).toBe(`${process.env.CLIENT_URL}/member/groups`)
})
```

- [ ] **Step 1: Write the listed tests** — in `test/desktop-sign-in-routes.test.ts`; `afterEach` restores mocks and env
- [ ] **Step 2: Run `npx vitest run test/desktop-sign-in-routes.test.ts`, watch them fail** — FAIL, state is `platform:web`
- [ ] **Step 3: Implement the `/auth/google` and callback changes; the route stays thin (each rule is a Task 4 function)**
- [ ] **Step 4: Run the file, `test/desktop-sign-in.test.ts`, `src/routes/__tests__/auth.test.ts`, `src/routes/__tests__/auth-fixture.test.ts` and `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): desktop return path on Google web sign-in (C16)`
- [ ] **Step 6: Record the freeze once this phase verifies** — `node "$BUILDER_DIR/scripts/advance.mjs" docs/features/desktop-preview --set "contract=frozen <YYYY-MM-DD>" --commit "chore(desktop-preview): contract frozen"`; C12–C17 are frozen from here

### Task 6: `desktopLink(for:)` on `LessonPreviewActions` (C15)
App: iphone
Phase: 3
Recipe: /ios-error-surface
Decisions: D10

**Files:** (under `packages/iphone/`)
- Modify: `MakeReady/State/Models/LessonPreviewModels.swift` — `LessonDesktopLink`, `LessonPreviewSource.desktopLinkEndpoint`
- Modify: `MakeReady/State/Actions/LessonPreviewActions.swift` — `desktopLink(for:)`
- Test: `MakeReadyCaptureTests/LessonPreviewActionsTests.swift`

**Interfaces:**
- Consumes: C15 (frozen, SPEC §Contract)
- Produces: `LessonDesktopLink` — `Decodable, Equatable`, one field `url: URL`
- Produces: `LessonPreviewSource.desktopLinkEndpoint` — `/api/lessons/<id>/desktop-link` or `/api/scheduled-lessons/<id>/desktop-link`
- Produces: `LessonPreviewActions.desktopLink(for:)` — `@MainActor`, takes a `LessonPreviewSource`, `async throws`, returns the `URL`

**Behaviour:**
- a GET of `source.desktopLinkEndpoint` decoding `LessonDesktopLink`; the URL is returned, never stored in `AppState` (§iphone, D10)
- a 401 (`AuthStatusPolicy.shouldSignOut(after:)` or `APIHTTPError.status == 401`) awaits `onUnauthorized` and throws `CancellationError()`, so callers show no banner (D10)
- any other error is rethrown unchanged for the caller to record (D10)

**Tests:**
- `testDesktopLinkDecodesTheLessonURL` (D10)

```swift
func testDesktopLinkDecodesTheLessonURL() async throws {
    let api = StubAPIClient()
    api.stub("GET", "/api/lessons/L1/desktop-link", json: #"{"url":"http://192.168.1.20:5190/preview/lessons/L1"}"#)
    let url = try await LessonPreviewActions(api: api, state: AppState()).desktopLink(for: .lesson(id: "L1"))
    XCTAssertEqual(url.absoluteString, "http://192.168.1.20:5190/preview/lessons/L1")
    XCTAssertEqual(LessonPreviewSource.scheduledLesson(id: "S1").desktopLinkEndpoint, "/api/scheduled-lessons/S1/desktop-link")
}
```

- `testA401SignsOutSilentlyAndA503IsRethrown` (D10)

```swift
func testA401SignsOutSilentlyAndA503IsRethrown() async {
    for (status, expectSignOut) in [(401, true), (503, false)] {
        let api = StubAPIClient()
        api.stub("GET", "/api/lessons/L1/desktop-link", status: status, json: #"{"success":false}"#)
        var signedOut = false
        do {
            _ = try await LessonPreviewActions(api: api, state: AppState(), onUnauthorized: { signedOut = true }).desktopLink(for: .lesson(id: "L1"))
            XCTFail("expected a throw")
        } catch {
            if expectSignOut { XCTAssertTrue(error is CancellationError) } else { XCTAssertEqual((error as? APIHTTPError)?.status, 503) }
        }
        XCTAssertEqual(signedOut, expectSignOut)
    }
}
```

- [ ] **Step 1: Write the listed tests** — match the existing file's `AppState` construction (`LessonPreviewActionsTests.swift:10-50`)
- [ ] **Step 2: Run the `iphone-xctest` selector `MakeReadyCaptureTests/LessonPreviewActionsTests`, watch them fail** — build error, `desktopLink` not found
- [ ] **Step 3: Add `LessonDesktopLink`, `desktopLinkEndpoint` and `desktopLink(for:)`**
- [ ] **Step 4: Run the selector, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): fetch the desktop link (C15)`

### Task 7: The shell toast, the pasteboard write and the shared copy flow
App: iphone
Phase: 3
Recipe: /transition-review
Decisions: D10, D11, D21

**Files:** (under `packages/iphone/`)
- Modify: `MakeReady/UI2/Shell/UI2ShellModel.swift` — `UI2Toast`, `toast`, `showToast(_:)`
- Modify: `MakeReady/UI2/Shell/UI2Navigation.swift:6-41` — `showToast` on `UI2Navigator`, bound in `bound(to:tab:)`
- Create: `MakeReady/UI2/Shell/UI2ToastHost.swift` — renders `SavedToast(message:)`, the 2 s timer, the announcement
- Modify: `MakeReady/UI2/Shell/UI2Shell.swift:175-177` — mount the host after `.ui2OverlayHost()`
- Create: `MakeReady/UI2/Shell/UI2LinkCopy.swift` — the pasteboard item and the copy flow both menus run
- Test: `MakeReadyCaptureTests/UI2ShellModelTests.swift`, `MakeReadyCaptureTests/UI2LinkCopyTests.swift`

**Interfaces:**
- Consumes: `SavedToast(message:)` (`MakeReadyUI/SavedToast.swift`, d2m-owned, read only — C19); `LessonPreviewActions.desktopLink(for:)` (Task 6)
- Produces: `UI2Toast` — `Equatable`, `id: UUID`, `message: String`
- Produces: `UI2ShellModel.toast: UI2Toast?`; mutating `UI2ShellModel.showToast(_ message: String)`
- Produces: `UI2Navigator.showToast` — `(String) -> Void`, default no-op
- Produces: `UI2ToastHost.duration` — `static let duration: Duration = .seconds(2)`; `UI2ToastHost.cleared(current:expiredId:)` — returns nil when `current?.id == expiredId`, else `current`
- Produces: `UI2LinkCopy.copiedMessage` = "Link copied", `UI2LinkCopy.failedMessage` = "Couldn't copy the link"
- Produces: `UI2LinkCopy.pasteboardItem(for:)` — takes a `URL`, returns `[String: Any]` with `UTType.url.identifier` → the `URL` and `UTType.plainText.identifier` → its `absoluteString`
- Produces: `UI2LinkCopy.write` — `(URL) -> Void`: `UIPasteboard.general.setItems([pasteboardItem(for: url)])`
- Produces: `@MainActor static func UI2LinkCopy.run(fetch: () async throws -> URL, write: (URL) -> Void, showToast: (String) -> Void, report: (Error) -> Void) async`

**Behaviour:**
- `showToast` always makes a new id, so a repeat restarts the timer (D21)
- the host shows `SavedToast(message:)`, no action, `.allowsHitTesting(false)`, `tabBarHeight` above the bottom on every root (Calendar too), above `.ui2OverlayHost()` (D11, D21)
- the timer is a `Task.sleep(for: duration)` started in `.onChange(of: toast?.id)`, cancelled on change, then `toast = cleared(current: toast, expiredId: id)` — the `UI2ErrorBannerHost` pattern (`UI2ErrorBannerHost.swift:37-50`); no `asyncAfter` (D21, global constraints)
- transition `.move(edge: .bottom).combined(with: .opacity)`, animated with `Motion.standard` (D21)
- on show: `AccessibilityNotification.Announcement(message).post()` (D21)
- `run`: `fetch` → `write(url)` → `showToast(copiedMessage)`; a `CancellationError` (the 401 path) does nothing; any other error goes to `report` and nothing is written (D10)

**Tests:**
- `testShowToastMakesANewIdEachTime` — and the bound navigator reaches it (D21)

```swift
func testShowToastMakesANewIdEachTime() {
    var model = UI2ShellModel()
    model.showToast("Link copied")
    let first = model.toast
    model.showToast("Link copied")
    XCTAssertEqual(model.toast?.message, "Link copied")
    XCTAssertNotEqual(model.toast?.id, first?.id)
    var bound = UI2ShellModel()
    UI2Navigator.bound(to: Binding(get: { bound }, set: { bound = $0 }), tab: .calendar).showToast("Hi")
    XCTAssertEqual(bound.toast?.message, "Hi")
}
```

- `testTheToastClearsAfterTwoSecondsOnlyIfStillShown` (D11, D21)

```swift
func testTheToastClearsAfterTwoSecondsOnlyIfStillShown() {
    XCTAssertEqual(UI2ToastHost.duration, .seconds(2))
    let shown = UI2Toast(id: UUID(), message: "Link copied")
    XCTAssertNil(UI2ToastHost.cleared(current: shown, expiredId: shown.id))
    XCTAssertEqual(UI2ToastHost.cleared(current: shown, expiredId: UUID()), shown)
}
```

- `testThePasteboardItemCarriesURLAndText` (D21)

```swift
func testThePasteboardItemCarriesURLAndText() {
    let url = URL(string: "https://api.makeready.org/preview/lessons/L1")!
    let item = UI2LinkCopy.pasteboardItem(for: url)
    XCTAssertEqual(item[UTType.url.identifier] as? URL, url)
    XCTAssertEqual(item[UTType.plainText.identifier] as? String, url.absoluteString)
}
```

- `testRunCopiesThenToastsIsSilentOnCancellationAndReportsOtherErrors` (D10)

```swift
func testRunCopiesThenToastsIsSilentOnCancellationAndReportsOtherErrors() async {
    var reported: [Error] = []; var toasts: [String] = []; var written: URL?
    let url = URL(string: "https://x/preview/lessons/L1")!
    await UI2LinkCopy.run(fetch: { url }, write: { written = $0 }, showToast: { toasts.append($0) }, report: { reported.append($0) })
    XCTAssertEqual(written, url); XCTAssertEqual(toasts, ["Link copied"]); toasts = []
    await UI2LinkCopy.run(fetch: { throw CancellationError() }, write: { _ in XCTFail() }, showToast: { toasts.append($0) }, report: { reported.append($0) })
    XCTAssertTrue(reported.isEmpty)
    await UI2LinkCopy.run(fetch: { throw APIHTTPError(status: 503, message: "x") }, write: { _ in XCTFail() }, showToast: { toasts.append($0) }, report: { reported.append($0) })
    XCTAssertEqual(reported.count, 1); XCTAssertTrue(toasts.isEmpty)
}
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the `iphone-xctest` selectors `MakeReadyCaptureTests/UI2ShellModelTests` and `MakeReadyCaptureTests/UI2LinkCopyTests`, watch them fail** — build error, `showToast` not found
- [ ] **Step 3: Implement the model, binding, `UI2ToastHost`, its mount and `UI2LinkCopy`** (construct `APIHTTPError` with its real initializer; add new files to the Xcode project)
- [ ] **Step 4: Run the selectors, watch them pass; run `/transition-review` on the diff and fix any FAIL; run `swiftlint` from ``** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): shell toast and link copy flow`

### Task 8: Copy desktop link in the program home lesson menu
App: iphone
Phase: 3
Recipe: /ios-error-surface
Decisions: D10, D11

F14 (build-time risk, settled here): `runPendingLessonChoice` clears `heldLessonId` synchronously (`StudyProgramHomeContainer.swift:486-505`) — capture the lesson id before the async copy and in its retry.

**Files:** (under `packages/iphone/`)
- Modify: `MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:486-505,555-575` — the choice, the row, the run
- Test: `MakeReadyCaptureTests/StudyProgramHomeContainerTests.swift`

**Interfaces:**
- Consumes: `LessonPreviewActions.desktopLink(for:)` (Task 6); `UI2LinkCopy.run`, `UI2LinkCopy.write`, `UI2LinkCopy.failedMessage`, `UI2Navigator.showToast` (Task 7)
- Produces: `LessonMenuChoice.copyDesktopLink` — raw value "Copy desktop link"

**Behaviour:**
- `lessonMenuRows` adds `.init(glyph: "copy", label: "Copy desktop link")` directly after Preview lesson, under the same condition (`previewVersionId(of:) != nil`) (D10)
- `.copyDesktopLink` in `runPendingLessonChoice`: `let lessonId = heldLessonId`, `heldLessonId = nil`, then `Task { await copyDesktopLink(lessonId) }` (D10, F14)
- `copyDesktopLink(_:)` calls `UI2LinkCopy.run` with `fetch` = `LessonPreviewActions(onUnauthorized: { await signOut() }).desktopLink(for: .lesson(id:))`, `write` = `UI2LinkCopy.write`, `showToast` = `navigator.showToast`, and `report` = `AppState.shared.recordError(error, context: "StudyProgramHomeContainer.copyDesktopLink", surface: true, friendlyMessage: UI2LinkCopy.failedMessage, retry: { Task { await copyDesktopLink(lessonId) } })` (D10)

**Tests:**
- `testCopyDesktopLinkFollowsPreviewLesson` (D10)

```swift
func testCopyDesktopLinkFollowsPreviewLesson() {
    let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2, lesson: lessonWithDraft)
    XCTAssertEqual(rows.map(\.label).prefix(2), ["Preview lesson", "Copy desktop link"])
    XCTAssertEqual(rows[1].glyph, "copy")
}
```

- `testCopyDesktopLinkHidesWithPreview` (D10)

```swift
func testCopyDesktopLinkHidesWithPreview() {
    let rows = StudyProgramHomeContainer.lessonMenuRows(lessonCount: 2, lesson: lessonWithoutVersions)
    XCTAssertFalse(rows.map(\.label).contains("Copy desktop link"))
    XCTAssertEqual(StudyProgramHomeContainer.LessonMenuChoice(rawValue: "Copy desktop link"), .copyDesktopLink)
}
```

Build `lessonWithDraft` / `lessonWithoutVersions` as the file's existing Preview-row tests do (`StudyProgramHomeContainerTests.swift:88-140`).

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run the selector `MakeReadyCaptureTests/StudyProgramHomeContainerTests`, watch them fail** — no `copyDesktopLink` case
- [ ] **Step 3: Add the choice, the row and the run to the Behaviour**
- [ ] **Step 4: Run the selector and `swiftlint` from ``, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): Copy desktop link in the program lesson menu`

### Task 9: Copy desktop link in the calendar lesson menu
App: iphone
Phase: 3
Recipe: /ios-error-surface
Decisions: D10, D11, D21

F14 (build-time risk, settled here): `hidden()` clears `held` in its `defer` (`CalendarLessonMenu.swift:102-119`) — capture the scheduled lesson id before the async copy and in its retry.

**Files:** (under `packages/iphone/`)
- Modify: `MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift` — the choice, the row, `Ops.copyLink`, the model's copy
- Modify: `MakeReady/UI2/Containers/Calendar/CalendarHomeContainer.swift:55-60` — bind `showToast` and `onUnauthorized` in `onHidden` beside `push`
- Test: `MakeReadyCaptureTests/CalendarLessonMenuTests.swift`

**Interfaces:**
- Consumes: `LessonPreviewActions.desktopLink(for:)` (Task 6); `UI2LinkCopy.run`, `UI2LinkCopy.write`, `UI2LinkCopy.failedMessage`, `UI2Navigator.showToast` (Task 7)
- Produces: `CalendarLessonMenu.Choice.copyDesktopLink` — raw value "Copy desktop link"
- Produces: `CalendarLessonMenu.Ops.copyLink` — `@MainActor (_ scheduleId: String, _ onUnauthorized: @escaping @MainActor () async -> Void) async throws -> URL`; live builds `LessonPreviewActions(onUnauthorized:)` and calls `desktopLink(for: .scheduledLesson(id:))`
- Produces: on `Model`: `showToast: (String) -> Void` and `onUnauthorized: @MainActor () async -> Void` (vars); init-injected `write: (URL) -> Void` (default `UI2LinkCopy.write`) and `reportCopy: @MainActor (Error, @escaping () -> Void) -> Void` (default: `recordError` with context "CalendarLessonMenu.copyLink", `surface: true`, `UI2LinkCopy.failedMessage`, the retry)

**Behaviour:**
- rows become Preview lesson · Copy desktop link (`copy`) · Edit lesson · Reschedule lesson · Cancel lesson (D10)
- `.copyDesktopLink` in `hidden()` runs `copyLink(scheduleId)` with the id taken from the held event before any await; its retry re-runs `copyLink` with that same id (D10, F14)
- `copyLink` calls `UI2LinkCopy.run(fetch: { try await ops.copyLink(id, onUnauthorized) }, write: write, showToast: showToast, report: { reportCopy($0) { Task { await self.copyLink(id) } } })` (D10, D21)
- the container sets `lessonMenu.showToast = navigator.showToast` and `lessonMenu.onUnauthorized` to sign out through its `AuthManager` (as `LessonPreviewHost.swift:74` does) in the same `onHidden` that sets `push` (D21)

**Tests:**
- `testCopyWritesTheScheduledLessonLinkAndToasts` — and the five rows, in order; replaces `testTheMenuHasItsFourRowsInOrder` (D10, D11)

```swift
func testCopyWritesTheScheduledLessonLinkAndToasts() async {
    var asked: [String] = []; var written: [URL] = []; var toasts: [String] = []
    let url = URL(string: "http://h:5190/preview/scheduled-lessons/S1")!
    let model = makeModel(copyLink: { id, _ in asked.append(id); return url }, write: { written.append($0) })
    model.showToast = { toasts.append($0) }
    model.open(lessonEvent(scheduledLessonId: "S1"))
    model.choose("Copy desktop link")
    await model.hidden()
    XCTAssertEqual(asked, ["S1"]); XCTAssertEqual(written, [url]); XCTAssertEqual(toasts, ["Link copied"])
    XCTAssertEqual(CalendarLessonMenu.rows.map(\.label), ["Preview lesson", "Copy desktop link", "Edit lesson", "Reschedule lesson", "Cancel lesson"])
    XCTAssertEqual(CalendarLessonMenu.rows[1].glyph, "copy")
}
```

- `testACopyFailureReportsWithARetryOnTheSameLesson` (D10, F14)

```swift
func testACopyFailureReportsWithARetryOnTheSameLesson() async {
    var asked: [String] = []; var retry: (() -> Void)?
    let model = makeModel(copyLink: { id, _ in asked.append(id); throw URLError(.notConnectedToInternet) }, reportCopy: { _, r in retry = r })
    model.open(lessonEvent(scheduledLessonId: "S1"))
    model.choose("Copy desktop link")
    await model.hidden()
    XCTAssertNotNil(retry)
    retry?()
    for _ in 0..<20 where asked.count < 2 { await Task.yield() }
    XCTAssertEqual(asked, ["S1", "S1"])
}
```

`makeModel` and `lessonEvent` extend the file's existing helpers (`CalendarLessonMenuTests.swift:64-88`).

- [ ] **Step 1: Write the listed tests** (delete the four-row test)
- [ ] **Step 2: Run the selector `MakeReadyCaptureTests/CalendarLessonMenuTests`, watch them fail** — no `copyDesktopLink` case
- [ ] **Step 3: Implement the choice, row, `Ops.copyLink`, the model's copy and the container binding**
- [ ] **Step 4: Run the selector and `swiftlint` from ``, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): Copy desktop link in the calendar lesson menu`

### Task 10: Close only inside the app
App: web
Phase: 4
Recipe: test-driven-development · tiny
Decisions: D14

F12 (build-time risk, settled here): `EndPage.test.ts:49` expects Close with no host — it now renders with a host stubbed.

**Files:** (under `packages/web/`)
- Modify: `src/host.ts` — `hasHost()`
- Modify: `src/viewer/EndPage.tsx:22` — Close only when `hasHost()`
- Test: `src/viewer/EndPage.test.ts`

**Interfaces:**
- Produces: `hasHost` — no arguments, returns true when `window.webkit?.messageHandlers?.lessonPreview` exists

**Behaviour:**
- `EndPage` renders the Close `page-action-button` only when `hasHost()`; otherwise the check and the titles only (D14)

**Tests:**
- `without a host there is no Close` (D14)

```ts
it('without a host there is no Close', () => {
  delete (globalThis as any).window?.webkit
  const markup = renderToStaticMarkup(createElement(EndPage, { lessonTitle: 'T' }))
  expect(markup).not.toContain('>Close</button>')
  expect(markup).toContain('End of lesson')
})
```

- `with a host Close stays` (D14)

```ts
it('with a host Close stays', () => {
  ;(globalThis as any).window = Object.assign((globalThis as any).window ?? {}, { webkit: { messageHandlers: { lessonPreview: { postMessage() {} } } } })
  expect(renderToStaticMarkup(createElement(EndPage, { lessonTitle: 'T' }))).toMatch(/<button[^>]*class="page-action-button"[^>]*>Close<\/button>/)
})
```

Render the existing C-048 button test's `page` with a host stubbed; use `// @vitest-environment happy-dom`.

- [ ] **Step 1: Write the listed tests and adjust the existing render**
- [ ] **Step 2: Run `npx vitest run src/viewer/EndPage.test.ts` from `packages/web`, watch them fail** — Close present without a host
- [ ] **Step 3: Add `hasHost` and the condition**
- [ ] **Step 4: Run the file and `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): hide Close outside the app`

### Task 11: `PreviewStore` loads by source and maps the session errors
App: web
Phase: 4
Recipe: test-driven-development
Decisions: D1, D4, D5, D6, D13, D18, D19

F10 (build-time risk, settled here): a session whose user was deleted makes `deserializeUser` error, so C12 answers 500 — the store shows `failed`, pinned by a test. F12: Retry reloads the stored source, not a token.

**Files:** (under `packages/web/`)
- Modify: `src/stores/PreviewStore.ts` — sources, statuses, `retry`, `devSignIn`
- Modify: `src/App.tsx:35,101` — only the two call sites: `load({ kind: 'token', id: token })` and Retry → `store.retry()`
- Test: `src/stores/PreviewStore.test.ts`

**Interfaces:**
- Consumes: C3, C12, C13 and C17 (frozen, SPEC §Contract)
- Produces: `PreviewSource` — `{ kind: 'token' | 'lesson' | 'scheduledLesson'; id: string }`
- Produces: `PreviewStatus` — `'loading' | 'ready' | 'expired' | 'failed' | 'signIn' | 'leadersOnly' | 'noAccess' | 'nothingToPreview'`
- Produces: `PreviewStore.load(source)` — returns a promise; `PreviewStore.retry()` — reloads the last source; `PreviewStore.devSignIn()` — posts C17 then `retry()`; `PreviewStore.signinLeadersOnly` — readonly boolean from the constructor's `search`

**Behaviour:**
- the URL by kind: token `/api/preview/<encoded id>`, lesson `/api/lessons/<encoded id>/preview`, scheduledLesson `/api/scheduled-lessons/<encoded id>/preview`; C5 is fetched alongside as today (D1)
- token sources behave exactly as today (410 → `expired` + `postToHost({ type: 'expired' })`; other errors → `failed`) (§Apps backward compatibility)
- lesson and scheduledLesson sources, by the preview reply alone (D18, D19):

```
401                         → signinLeadersOnly ? 'leadersOnly' : 'signIn'
403                         → 'leadersOnly'
404 and body.code NOT_FOUND → 'noAccess'
404 and body.code NO_VERSION→ 'nothingToPreview'
200                         → as today ('ready', or 'failed' on a schema miss)
anything else               → 'failed'
```
- whenever the status becomes `signIn` or `leadersOnly`, `window.history.replaceState(null, '', window.location.pathname)` drops the query (D19)
- `devSignIn` posts `/auth/dev-login` with JSON `{ "email": "fixtures@makeready.local" }` and `credentials: 'same-origin'`, then `retry()` (D13)

**Tests:** (`mockFetch` as in the file today, extended to record `init.body`; `serve(replies)` is `mockFetch` over `replies` plus C5's fixture; `ok = { status: 200, body: fixture('preview-payload.json') }`; `lesson = { kind: 'lesson', id: 'L1' } as const`)

- `a lesson source fetches C12, a scheduled one C13` (D1)

```ts
it('a lesson source fetches C12, a scheduled one C13', async () => {
  const calls = serve({ '/api/lessons/L1/preview': ok, '/api/scheduled-lessons/S1/preview': ok })
  const s = new PreviewStore('')
  await s.load(lesson); expect(s.status).toBe('ready')
  await s.load({ kind: 'scheduledLesson', id: 'S1' })
  expect(calls.map((c) => c.url)).toContain('/api/scheduled-lessons/S1/preview')
})
```

- `401 is sign-in, 403 leaders-only, NOT_FOUND no-access, NO_VERSION nothing-to-preview` (D4, D5, D6, D18)

```ts
it.each([
  [401, 'SIGN_IN_REQUIRED', 'signIn'], [403, 'LEADERS_ONLY', 'leadersOnly'],
  [404, 'NOT_FOUND', 'noAccess'], [404, 'NO_VERSION', 'nothingToPreview'], [500, 'INTERNAL', 'failed'],
])('%i %s → %s', async (status, code, expected) => {
  serve({ '/api/lessons/L1/preview': { status, body: { success: false, error: 'x', code } } })
  const s = new PreviewStore('')
  await s.load(lesson)
  expect(s.status).toBe(expected)
})
```

- `?signin=leaders-only turns a 401 into leaders-only, but a 200 still plays` (D19)

```ts
it('?signin=leaders-only turns a 401 into leaders-only, but a 200 still plays', async () => {
  serve({ '/api/lessons/L1/preview': { status: 401, body: { code: 'SIGN_IN_REQUIRED' } } })
  const s = new PreviewStore('?signin=leaders-only')
  await s.load(lesson)
  expect(s.status).toBe('leadersOnly')
  serve({ '/api/lessons/L1/preview': ok })
  await s.retry()
  expect(s.status).toBe('ready')
})
```

- `retry reloads the stored source; devSignIn posts the Fixtures login, then reloads` (F12, D13)

```ts
it('retry reloads the stored source; devSignIn posts the Fixtures login, then reloads', async () => {
  const calls = serve({ '/api/scheduled-lessons/S1/preview': { status: 500, body: {} } })
  const s = new PreviewStore('')
  await s.load({ kind: 'scheduledLesson', id: 'S1' })
  await s.retry()
  expect(calls.filter((c) => c.url === '/api/scheduled-lessons/S1/preview')).toHaveLength(2)
  const more = serve({ '/auth/dev-login': { status: 200, body: { success: true } }, '/api/scheduled-lessons/S1/preview': ok })
  await s.devSignIn()
  expect(more.find((c) => c.url === '/auth/dev-login')?.method).toBe('POST')
  expect(s.status).toBe('ready')
})
```

Also assert the dev-login body is `{"email":"fixtures@makeready.local"}`. Existing `load('t')` calls become `load({ kind: 'token', id: 't' })`.

- [ ] **Step 1: Write the listed tests and update the existing ones' calls**
- [ ] **Step 2: Run `npx vitest run src/stores/PreviewStore.test.ts`, watch them fail** — `load` treats the object as a token
- [ ] **Step 3: Implement the store to the Behaviour**
- [ ] **Step 4: Run the file and `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): preview store loads by source with session states`

### Task 12: Lesson routes and the access screens
App: web
Phase: 4
Recipe: test-driven-development
Decisions: D4, D5, D6, D13, D18, D19

F11 (build-time risk, part settled here): the sign-in copy is pinned by the `dev` prop in unit tests, so Playwright never depends on `import.meta.env.DEV`.

**Files:** (under `packages/web/`)
- Create: `src/chrome/AccessPages.tsx` — `SignInPage`, `LeadersOnlyPage`, `NoAccessPage`, `NothingToPreviewPage`
- Modify: `src/chrome/chrome.css` — at most one `.access-page` rule (max width 440 px, existing tokens only)
- Modify: `src/App.tsx:32-112` — `PreviewPage` takes the source kind; two new routes; the four screens; Retry → `store.retry()`
- Modify: `vite.config.ts:18` — proxy `/auth` to the same target as `/api`
- Test: `src/chrome/AccessPages.test.ts`, `src/viteConfig.test.ts`

**Interfaces:**
- Consumes: `PreviewStore.load`, `retry`, `devSignIn`, `PreviewStatus` (Task 11); C16 (frozen)
- Produces: `SignInPage` — props `{ path: string; dev: boolean; onDevSignIn: () => void }`; `LeadersOnlyPage` — the same props; `NoAccessPage` and `NothingToPreviewPage` — no props
- Produces (C18): routes `/preview/lessons/:lessonId` → source `lesson`, `/preview/scheduled-lessons/:scheduledLessonId` → source `scheduledLesson`; `/preview/:token` unchanged

**Behaviour:**
- copy, exactly (D4, D5, D6, D13, D18, D19):

```
SignInPage        title "Sign in to preview this lesson"
                  line  "Use the Google account you use in the MakeReady app."
                  action "Continue with Google" → <a href="/auth/google?platform=web&return={encodeURIComponent(path)}">
                  dev:   "Sign in as Fixtures (Local)" → <button> calling onDevSignIn
LeadersOnlyPage   title "Desktop preview is for MakeReady leaders"
                  action "Use another Google account" → <a href="/auth/google?platform=web&return={encodeURIComponent(path)}&account=choose">
                  dev:   "Sign in as Fixtures (Local)" → <button> calling onDevSignIn
NoAccessPage      title "You don't have access to this lesson"
NothingToPreviewPage title "This lesson has nothing to preview yet"
```
- `path` is `location.pathname`, never the query (D4)
- every screen is a `<main className="chrome-stage access-page" data-status=…>` with `chrome-title`, `chrome-message` and the one action as `page-action-button`; no lesson details anywhere on them (D5, D6, D18); no new design tokens (§web)
- `App` passes `dev={import.meta.env.DEV}` and `onDevSignIn={() => void store.devSignIn()}` (D13)
- Vite proxies `/auth` as it does `/api` (D13)

**Tests:**
- `the sign-in screen sends the path to Google` (D4)

```ts
it('the sign-in screen sends the path to Google', () => {
  const html = renderToStaticMarkup(createElement(SignInPage, { path: '/preview/lessons/L1', dev: false, onDevSignIn: () => {} }))
  expect(html).toContain('Sign in to preview this lesson')
  expect(html).toContain('Use the Google account you use in the MakeReady app.')
  expect(html).toContain('href="/auth/google?platform=web&amp;return=%2Fpreview%2Flessons%2FL1"')
  expect(html).toMatch(/class="page-action-button"[^>]*>Continue with Google</)
})
```

- `on Local the action signs in as Fixtures` (D13)

```ts
it('on Local the action signs in as Fixtures', () => {
  const html = renderToStaticMarkup(createElement(SignInPage, { path: '/preview/lessons/L1', dev: true, onDevSignIn: () => {} }))
  expect(html).toMatch(/<button[^>]*class="page-action-button"[^>]*>Sign in as Fixtures \(Local\)<\/button>/)
  expect(html).not.toContain('Continue with Google')
})
```

- `leaders-only offers another account; no-access and nothing-to-preview say only their line` (D5, D6, D18, D19)

```ts
it('leaders-only offers another account; no-access and nothing-to-preview say only their line', () => {
  const html = renderToStaticMarkup(createElement(LeadersOnlyPage, { path: '/preview/scheduled-lessons/S1', dev: false, onDevSignIn: () => {} }))
  expect(html).toContain('Desktop preview is for MakeReady leaders')
  expect(html).toContain('href="/auth/google?platform=web&amp;return=%2Fpreview%2Fscheduled-lessons%2FS1&amp;account=choose"')
  expect(html).toContain('>Use another Google account<')
  expect(renderToStaticMarkup(createElement(NoAccessPage))).toContain('You don&#x27;t have access to this lesson')
  expect(renderToStaticMarkup(createElement(NothingToPreviewPage))).toContain('This lesson has nothing to preview yet')
})
```

- `the dev server proxies /auth with /api` (D13) — in `viteConfig.test.ts`, following its existing proxy assertion

```ts
it('the dev server proxies /auth with /api', () => {
  const server = (config as any)({ command: 'serve', mode: 'development' }).server
  expect(Object.keys(server.proxy)).toEqual(expect.arrayContaining(['/api', '/auth']))
  expect(server.proxy['/auth']).toBe(server.proxy['/api'])
})
```

- [ ] **Step 1: Write the listed tests**
- [ ] **Step 2: Run `npx vitest run src/chrome/AccessPages.test.ts src/viteConfig.test.ts`, watch them fail** — module not found
- [ ] **Step 3: Write `AccessPages.tsx`, the CSS rule, the routes and status branches in `App.tsx`, and the proxy**
- [ ] **Step 4: Run `npx vitest run`, `npx tsc --noEmit` and `node scripts/check-chrome-tokens.mjs`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): lesson routes and access screens`

### Task 13: Wheel and key paging helpers
App: web
Phase: 5
Recipe: test-driven-development
Decisions: D9

**Files:** (under `packages/web/`)
- Create: `src/viewer/desktopInput.ts` — the pure helpers and the selectors `interactive` / `editable` (moved from `Pager.tsx:17-18`, which imports them)
- Test: `src/viewer/desktopInput.test.ts`

**Interfaces:**
- Produces: `WHEEL_IDLE_MS` = 120, `WHEEL_VELOCITY_WINDOW_MS` = 80, `WHEEL_COMMIT_PX` = 60, `KEY_SCROLL_FRACTION` = 0.8, `TURN_VELOCITY_STAGES` = 3
- Produces: `wheelDeltaPx(e, height)` — `{ deltaX, deltaY, deltaMode, ctrlKey }` → pixels or null
- Produces: `wheelLiftVelocity(sum, samples, height)` — samples `{ t, delta }[]` → px/s
- Produces: `keyDirection(e)` — `{ key, shiftKey, metaKey, ctrlKey, altKey, repeat, isComposing, target }` → `'next' | 'previous' | null`
- Produces: `keyGesture(direction, thumb, height)` — `thumb: number | null` → `{ move, lift }`
- Produces: `interactive`, `editable` — the selector strings, unchanged

**Behaviour:**
- `wheelDeltaPx`: null when `ctrlKey` or `|deltaX| > |deltaY|`; else `deltaY` × 1 (mode 0), × 16 (mode 1), × stage height (mode 2) (D9)
- `wheelLiftVelocity`: `|sum| > 60` → `sign(sum) × 3 × height`; else the samples within 80 ms of the last one, their delta sum ÷ (last t − first t) × 1000, 0 when the span is 0 (D9)
- `keyDirection` (D9):

```
null when: repeat · metaKey · ctrlKey · altKey · isComposing · target matches `${interactive}, ${editable}, video`
next:      ArrowDown · ArrowRight · PageDown · ' ' without Shift
previous:  ArrowUp · ArrowLeft · PageUp · ' ' with Shift
else null
```
- `keyGesture`: a scrollable page not yet at its end in that direction (next: `thumb !== null && thumb < 0.999`; previous: `thumb !== null && thumb > 0.001`) → `{ move: ±0.8 × height, lift: 0 }`; otherwise `{ move: ±1, lift: ±3 × height }`; next is positive (D9)

**Tests:**
- `one 4-line mouse notch is a turn; pinch and horizontal wheels are ignored; page mode scales by the stage` (D9)

```ts
it('one 4-line mouse notch is a turn', () => {
  const px = wheelDeltaPx({ deltaX: 0, deltaY: 4, deltaMode: 1, ctrlKey: false }, 900)!
  expect(px).toBe(64)
  expect(wheelLiftVelocity(px, [{ t: 0, delta: px }], 900)).toBe(2700)
  expect(wheelDeltaPx({ deltaX: 0, deltaY: 10, deltaMode: 0, ctrlKey: true }, 900)).toBeNull()
  expect(wheelDeltaPx({ deltaX: 30, deltaY: 10, deltaMode: 0, ctrlKey: false }, 900)).toBeNull()
  expect(wheelDeltaPx({ deltaX: 0, deltaY: -1, deltaMode: 2, ctrlKey: false }, 900)).toBe(-900)
})
```

- `a 40 px trackpad nudge lifts with its measured velocity` (D9)

```ts
it('a 40 px trackpad nudge lifts with its measured velocity', () => {
  const samples = [0, 16, 32, 48].map((t) => ({ t, delta: 10 }))
  expect(wheelLiftVelocity(40, samples, 900)).toBeCloseTo((40 / 48) * 1000, 3)
})
```

- `keys page forward and back, and are ignored on the write field, a button, a video, with modifiers, on repeat and while composing` (D9)

```ts
it('keys page forward and back, and are ignored on fields, buttons, videos, modifiers, repeats and composition', () => {
  const k = (key: string, shiftKey = false) => keyDirection({ key, shiftKey, metaKey: false, ctrlKey: false, altKey: false, repeat: false, isComposing: false, target: document.body })
  expect(['ArrowDown', 'ArrowRight', 'PageDown', ' '].map((key) => k(key))).toEqual(['next', 'next', 'next', 'next'])
  expect([k('ArrowUp'), k('ArrowLeft'), k('PageUp'), k(' ', true)]).toEqual(['previous', 'previous', 'previous', 'previous'])
  expect(k('a')).toBeNull()
  const base = { key: 'ArrowDown', shiftKey: false, metaKey: false, ctrlKey: false, altKey: false, repeat: false, isComposing: false, target: document.body as Element }
  for (const tag of ['textarea', 'button', 'video']) expect(keyDirection({ ...base, target: document.createElement(tag) })).toBeNull()
  for (const flag of ['metaKey', 'ctrlKey', 'altKey', 'repeat', 'isComposing'] as const) expect(keyDirection({ ...base, [flag]: true })).toBeNull()
})
```

- `a long page steps by 80% before paging` (D9)

```ts
it('a long page steps by 80% before paging', () => {
  expect(keyGesture('next', 0.4, 900)).toEqual({ move: 720, lift: 0 })
  expect(keyGesture('next', 1, 900)).toEqual({ move: 1, lift: 2700 })
  expect(keyGesture('previous', 0, 900)).toEqual({ move: -1, lift: -2700 })
  expect(keyGesture('previous', null, 900)).toEqual({ move: -1, lift: -2700 })
})
```

- [ ] **Step 1: Write the listed tests** — `// @vitest-environment happy-dom` (they build elements)
- [ ] **Step 2: Run `npx vitest run src/viewer/desktopInput.test.ts`, watch them fail** — module not found
- [ ] **Step 3: Write `desktopInput.ts` to the Behaviour; `Pager.tsx` imports the two selectors from it**
- [ ] **Step 4: Run `npx vitest run` and `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `feat(desktop-preview): wheel and key paging helpers`

### Task 14: Wheel and keyboard paging in the Pager, on a desktop Playwright project
App: web
Phase: 5
Recipe: test-driven-development
Decisions: D9

F11 (build-time risk, part settled here): Playwright has mobile projects only (`playwright.config.ts:24-27`) — add a desktop Chromium project limited to `e2e/desktop.spec.ts`, and keep the mobile projects off that file. F13 (accepted): wheel and keys don't reach the page while the YouTube iframe has focus or the pointer.

**Files:** (under `packages/web/`)
- Modify: `src/viewer/Pager.tsx:132-150` — the wheel and keydown listeners
- Modify: `playwright.config.ts:24-27` — project `{ name: 'desktop', testMatch: /desktop\.spec\.ts$/, use: { ...devices['Desktop Chrome'] } }`; the `webkit` and `chromium` projects gain `testIgnore: /desktop\.spec\.ts$/`
- Create: `e2e/desktop.spec.ts` — the paging cases (on `/preview/t` with `serveFixtures`)

**Interfaces:**
- Consumes: `wheelDeltaPx`, `wheelLiftVelocity`, `keyDirection`, `keyGesture`, `WHEEL_IDLE_MS`, `WHEEL_VELOCITY_WINDOW_MS` (Task 13); the engine's `begin`, `move`, `lift`, `state`, `thumb` (`packages/viewer-core/src/engine.ts:39-48`)

**Behaviour:**
- one `window` `wheel` listener with `{ passive: false }`; an event with `wheelDeltaPx` null is left alone; a used one calls `preventDefault` and `wakeRail` (D9)
- a gesture's first used event (no pointer drag) does `stop()`, `begin()`, `data-settled="false"`; every event `move(px)`, `paint()`, records `{ t: e.timeStamp, delta: px }` and restarts a 120 ms timer that lifts with `wheelLiftVelocity` and calls `run()` (D9)
- one `document` `keydown` listener: `keyDirection(e)` null → ignored; else `preventDefault`, `wakeRail`, `stop()`, `begin()`, `move(g.move)`, `lift(g.lift)` with `g = keyGesture(dir, engine.thumb(), height)`, `paint()`; then `run()` if `engine.state().settling` or `overshoot !== 0`, else `restRail()` (D9)
- both are removed on unmount with any open timer; nothing is host-conditional (D9)

**Tests:** (helpers at the top of `e2e/desktop.spec.ts`, reused by Task 15: `openFixturePreview` and `pageCount` as in `e2e/pager.spec.ts:5-16`; `active(page)` returns the index of `.pager-page[data-active='true']`; `settled(page)` waits for the stage's `data-settled="true"`)

- `one mouse notch turns a page and a small trackpad nudge springs back` (D9)

```ts
test('one mouse notch turns a page and a small trackpad nudge springs back', async ({ page }) => {
  await openFixturePreview(page)
  const box = (await page.getByTestId('stage').boundingBox())!
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2)
  await page.mouse.wheel(0, 100)
  await settled(page)
  expect(await active(page)).toBe(1)
  for (let i = 0; i < 4; i++) await page.mouse.wheel(0, 10)
  await settled(page)
  expect(await active(page)).toBe(1)
})
```

- `arrow keys, Space and Shift+Space page` (D9)

```ts
test('arrow keys, Space and Shift+Space page', async ({ page }) => {
  await openFixturePreview(page)
  await page.keyboard.press('ArrowDown'); await settled(page)
  await page.keyboard.press('Space'); await settled(page)
  expect(await active(page)).toBe(2)
  await page.keyboard.press('Shift+Space'); await settled(page)
  await page.keyboard.press('ArrowUp'); await settled(page)
  expect(await active(page)).toBe(0)
})
```

- [ ] **Step 1: Write the project change and `e2e/desktop.spec.ts` with the listed tests**
- [ ] **Step 2: Run `npx playwright test --project=desktop` from `packages/web`, watch them fail** — the active page stays 0
- [ ] **Step 3: Add the listeners to `Pager.tsx` to the Behaviour**
- [ ] **Step 4: Run `npx playwright test` (all projects), `npx vitest run` and `npx tsc --noEmit`, watch them pass** — PASS, mobile projects unchanged
- [ ] **Step 5: Commit** — `feat(desktop-preview): wheel and keyboard paging`

### Task 15: Lesson-route states end to end on desktop
App: web
Phase: 5
Recipe: test-driven-development
Decisions: D4, D5, D6, D14, D18, D19

F11 (build-time risk, settled here): `serveFixtures` mocks only `**/api/preview/*` (`e2e/routes.ts:10`) — add globs for C12/C13 with a status option.

**Files:** (under `packages/web/`)
- Modify: `e2e/routes.ts` — `serveLessonPreview(page, { status?, code? })`
- Modify: `e2e/desktop.spec.ts` — the state cases

**Interfaces:**
- Consumes: C12, C13 (frozen); the screens' copy (Task 12)
- Produces: `serveLessonPreview(page, { status = 200, code })` — routes `**/api/lessons/*/preview` and `**/api/scheduled-lessons/*/preview` to the fixture payload on 200, else `{ success: false, error: 'x', code }`; C5 and YouTube as `serveFixtures`

**Behaviour:**
- `/preview/lessons/<id>` plays the lesson on a 200, with no Close on the end page (D14)
- 401 → the sign-in screen; 403 → leaders-only; 404 `NOT_FOUND` → no-access; 404 `NO_VERSION` → nothing-to-preview (D4, D5, D6, D18)
- a 401 with `?signin=leaders-only` shows leaders-only and leaves the address at the bare path (D19)

**Tests:** (`pageCount`, `active` and `settled` are Task 14's helpers in this file)
- `a lesson link plays, and the end page has no Close` (D1, D14)

```ts
test('a lesson link plays, and the end page has no Close', async ({ page }) => {
  await serveLessonPreview(page)
  await page.goto('/preview/lessons/L1')
  await expect(page.locator('[data-status="ready"]')).toBeVisible()
  for (let i = 0; i < pageCount; i++) { await page.keyboard.press('ArrowDown'); await settled(page) }
  await expect(page.getByText('End of lesson')).toBeVisible()
  await expect(page.getByRole('button', { name: 'Close' })).toHaveCount(0)
})
```

- `each error reply shows its screen` (D4, D5, D6, D18)

```ts
for (const [status, code, text] of [
  [401, 'SIGN_IN_REQUIRED', 'Sign in to preview this lesson'],
  [403, 'LEADERS_ONLY', 'Desktop preview is for MakeReady leaders'],
  [404, 'NOT_FOUND', "You don't have access to this lesson"],
  [404, 'NO_VERSION', 'This lesson has nothing to preview yet'],
] as const) {
  test(`${status} ${code} shows "${text}"`, async ({ page }) => {
    await serveLessonPreview(page, { status, code })
    await page.goto('/preview/lessons/L1')
    await expect(page.getByText(text)).toBeVisible()
  })
}
```

- `a 401 after a leaders-only sign-in shows leaders-only and drops the query` (D19)

```ts
test('a 401 after a leaders-only sign-in shows leaders-only and drops the query', async ({ page }) => {
  await serveLessonPreview(page, { status: 401, code: 'SIGN_IN_REQUIRED' })
  await page.goto('/preview/scheduled-lessons/S1?signin=leaders-only')
  await expect(page.getByText('Desktop preview is for MakeReady leaders')).toBeVisible()
  expect(new URL(page.url()).search).toBe('')
})
```

- [ ] **Step 1: Add `serveLessonPreview` and the listed tests**
- [ ] **Step 2: Run `npx playwright test --project=desktop`, watch the new cases fail** — `serveLessonPreview` is not exported
- [ ] **Step 3: Implement `serveLessonPreview` to the Interfaces**
- [ ] **Step 4: Run `npx playwright test` and `npx tsc --noEmit`, watch them pass** — PASS
- [ ] **Step 5: Commit** — `test(desktop-preview): lesson-route states on desktop`
