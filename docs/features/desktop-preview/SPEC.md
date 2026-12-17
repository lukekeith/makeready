# desktop-preview — spec
> lg · no ticket

## Idea

**Why.** A leader can preview a lesson only on their phone, through a 15-minute link the app opens
itself. There is no way to look at a lesson on a desktop, to bookmark it, or to keep it open while
working. This feature lets a leader open any lesson they manage in their desktop browser, in the same
member web viewer, signed in with their Google account instead of a token.

**What success looks like.**
- The leader taps **Copy desktop link** in a lesson's menu on the phone and pastes it on the Mac
  (Universal Clipboard).
- The first time, they click **Continue with Google**. After that, the lesson plays in the browser
  exactly as members will see it, paged with the trackpad or the arrow keys.
- The link keeps working: it can be bookmarked, and it always shows the lesson's current draft, or its
  latest published version when it has no draft.
- Nobody who isn't a MakeReady leader gets in, and a forwarded link never creates an account.

**In your words.**
- "once this is done, I would like a way to view any lesson I want on my desktop browser" → D1, D2
- "is there a better way than the token method?" → D3

**The concept.** A second way into the viewer. The page is the same and the payload is the same, but
access comes from the API's Google session instead of a token. preview-hosting serves the viewer from
the API's own origin, so the session cookie the API sets at sign-in reaches the viewer's requests with
no cross-site setup. In-app Preview keeps its token.

```mermaid
flowchart LR
  P[iPhone · Copy desktop link] -- C15 --> S[api.makeready.org]
  P -. Universal Clipboard .-> B[Desktop browser]
  B -- /preview/lessons/ID --> V[viewer, same origin]
  V -- C12 session --> S
  S -- 401 --> V
  V -- Continue with Google --> G[/auth/google?platform=web&return=…  C16/]
  G -- back to /preview/lessons/ID --> V
```

**How it fits today.**
- **Google web sign-in.** It exists, but it takes no return path and always lands on the frozen legacy
  app[^1]. Any new Google account that signs in gets a user, an organization and a Twilio Verify service
  in the sign-in itself[^2]. Only the iPhone sign-in and `/auth/leader-access` check for a leader (`canAccessIosApp`)[^3].
- **The session cookie** is host-only on the API, httpOnly, secure in production, `sameSite: lax`, and
  lasts 30 days of activity. The session middleware is mounted after the token routes[^4].
- **The viewer** loads lessons only by token. It pages by pointer drag alone: there is no wheel or
  keyboard handling. Its Close posts to the app host, which a browser ignores[^5].
- **Reusable pieces.**
  - `resolveLessonAccess` takes a plain user id.
  - `resolveScheduledLessonAccess` and `previewVersionOfLesson` exist but are private.
  - The payload builder uses the token only for `captionsUrl` and the scheduled-lesson claims[^6].
- **Menus and toast.**
  - The menu rows are data, and a `copy` glyph exists[^7].
  - d2m's confirmation capsule, C-141 `SavedToast`, exists with a message-only state (`actionLabel`
    optional, on `main` since 7ac48355) and is used on no screen[^8].

**Approaches considered.** Chosen: a Google session on the viewer's origin (D3). Rejected:
- short-lived token links (they expire in 15 minutes and can't be bookmarked);
- permanent "anyone with the link" links (forwarded drafts leak, and revoking needs its own feature);
- a phone-scanned QR sign-in (more machinery than Google sign-in for the same result);
- a web lesson picker now (the start of a leader web app; later work).

[^1]: `packages/server/src/routes/auth.ts:85-96,134-175,355-400`
[^2]: `packages/server/src/config/passport.ts:25-75`
[^3]: `packages/server/src/routes/auth.ts:26,357,581`
[^4]: `packages/server/src/index.ts:253-300` (session `:272-296`, cookie flags `:286-292`, passport `:299-300`)
[^5]: `packages/web/src/App.tsx:110-112`; `packages/web/src/viewer/Pager.tsx:178-215`; `packages/web/src/host.ts:7-9`; `packages/web/src/viewer/EndPage.tsx:22`
[^6]: `packages/server/src/services/lesson-version.service.ts:41-83`; `packages/server/src/services/lesson-preview.service.ts:50-100`; `packages/server/src/services/preview-payload.service.ts:46-80`
[^7]: `packages/iphone/MakeReady/UI2/Containers/Programs/StudyProgramHomeContainer.swift:555-575`; `packages/iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift:5-20`; `ActivitySlideMenu.swift:25`
[^8]: `packages/iphone/MakeReadyUI/SavedToast.swift:1-30`

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| server | ✅ | Session-based preview payload and captions for a lesson and a scheduled lesson; desktop-link endpoints; Google web sign-in takes a return path and, for the desktop flow, never creates accounts and admits leaders only | §server |
| web | ✅ | Lesson and scheduled-lesson pages; sign-in, leaders-only and no-access pages; wheel, trackpad and keyboard paging; Close hidden outside the app | §web |
| iphone | ✅ | **Copy desktop link** in the program home's lesson menu and the calendar's lesson menu, with a 2-second "Link copied" toast | §iphone |

**Sequencing:**
1. **Precondition (D12).** preview-hosting is merged into `main`, and d2m's no-action state for C-141 is
   committed on `main` — both met at the audit (2026-12-16).
2. **server.** The contract freezes when this phase verifies.
3. **web and iphone.** They consume the frozen contract and don't import each other, so they can run in
   parallel.
4. **The walk.**

**Backward compatibility:** every server change is additive.
- New routes.
- `/auth/google` reads one new optional query parameter.
- The Google strategy behaves differently only when the OAuth state names the desktop flow.

Released iPhone builds never send that state, so their sign-in (account creation included) and their
Preview are unchanged. C3's token payload stays byte-identical through the `buildPreviewPayload`
refactor, pinned by its existing tests. They show no Copy desktop link row until they update.

**Blast radius:**
- The Google strategy is shared by the iPhone and web sign-ins. Only the `desktop:` state changes its
  behaviour, and tests pin the other two paths (D7).
- `canAccessIosApp` moves; both its callers (the iPhone callback, `/auth/leader-access`) import it.
- Wheel and keyboard paging change the viewer for every future reader. Members get it too, which is
  intended.
- In-app Preview, the token routes and the editor are untouched.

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
| D1 | What a desktop link opens | Two page addresses on the viewer's origin. `/preview/lessons/:lessonId` shows the program lesson's draft, else its latest published version (as Preview lesson does). `/preview/scheduled-lessons/:scheduledLessonId` shows that scheduled lesson's current version, with its day number and date (as the calendar's Preview does). They are read-only: nothing a viewer does is saved (`preview: true`). The version is resolved on every load, so a bookmark always shows the current draft. Rejected: program lessons only (calendar lessons would have no desktop link) | Luke 2026-12-16 |
| D2 | No lesson picker | There is no web page that lists programs or lessons. A desktop link comes only from the app (D10) or a bookmark. Rejected: a picker now (the start of a leader web app; later work) | Luke 2026-12-16 |
| D3 | Access | The API's Google session, not a token. The session cookie is set by `/auth/google` on the API host and sent by the viewer's same-origin requests. It lasts 30 days of activity, unchanged. In-app Preview keeps its token unchanged. This reopens member-experience P1's "no sign-in screen in the new web app" for leaders' desktop preview only. Rejected: short-lived token links (expire, can't be bookmarked); permanent anyone-with-the-link links (forwarded drafts leak, no revoke); QR sign-in from the phone (more machinery) | Luke 2026-12-16 |
| D4 | Signed-out visitor | The page shows a sign-in screen: the title "Sign in to preview this lesson", the line "Use the Google account you use in the MakeReady app.", and one C-048 prominent PageActionButton, **Continue with Google**. It navigates to `/auth/google?platform=web&return=<encodeURIComponent(location.pathname)>` — the path only, never the query. After Google, the visitor lands back on that path. Rejected: an immediate redirect to Google (no context on a forwarded link) | Luke 2026-12-16 |
| D5 | Who is admitted | Leaders only, by the iPhone app's rule: `canAccessIosApp` (a Super Admin, the owner of any active organization, or an Owner, Admin or Group Leader role in any organization), moved from `routes/auth.ts` to `services/permission.ts` and exported. Signed in but not a leader → the leaders-only screen, "Desktop preview is for MakeReady leaders", with no lesson details. Every Google account that ever signed in through the iPhone or the legacy web owns an organization and so passes D5; the tenancy guard is D6's 404, not D5 (audit 2026-12-16). Rejected: anyone with a Google account (strangers given a link would get in as far as the access check) | Luke 2026-12-16 |
| D6 | Leader without access to this lesson | The no-access screen, "You don't have access to this lesson", which names nothing about the lesson. The API answers 404 `NOT_FOUND` for a missing lesson and for one the leader can't manage alike, so existence never leaks. The same rules as the app's Preview apply: `resolveLessonAccess` (program lesson) and `resolveScheduledLessonAccess` (scheduled lesson, D26 of member-preview) | (assumed at brainstorm) 2026-12-16 |
| D7 | No accounts from desktop sign-ins | The Google strategy gets `passReqToCallback: true`. When the OAuth state starts with `desktop:`, it only finds an existing user by `googleId` and never creates a user, an organization or a Twilio Verify service. An unknown account fails the sign-in. The callback sends both an unknown account and a non-leader to `<return path>?signin=leaders-only`, logging a non-leader out first. Every other state (`platform:ios`, `platform:web`, `link-profile:`, `link-account:`) behaves exactly as today, pinned by tests. D7 keeps a forwarded desktop link from creating accounts; it is not a security boundary (`state` is client-editable, and `?platform=web` still creates accounts). A cancelled Google consent is D17, not leaders-only (audit 2026-12-16). Rejected: today's web behaviour (a forwarded link would create organizations and provision Twilio services) | Luke 2026-12-16 |
| D8 | The return path | `/auth/google` accepts `return` only when it matches `^/preview/(lessons\|scheduled-lessons)/[A-Za-z0-9_-]{1,64}$`. Anything else is ignored and the sign-in behaves as plain `platform=web`. A valid one sets the state to `desktop:<path>`. On success the callback redirects to `<MEMBER_APP_URL><path>` in production, or to the bare path (same host) in development. It never redirects to a host taken from the request, so open redirects are closed. passport-oauth2 does not verify `state` (`NullStore`), so the callback re-applies the same pattern to the path read from `state` and, on a mismatch, behaves as plain `platform:web` (audit 2026-12-16). Rejected: storing the return path in the session (`req.logIn` regenerates it, so it would need the same save-and-restore `memberId` needs) | (assumed at spec) 2026-12-16 |
| D9 | Paging on desktop | **Wheel and trackpad:** vertical wheel deltas drive the engine as a drag does: `begin` on the first event, `move` by the summed delta, `lift` with the measured velocity after 120 ms without an event. A long page scrolls first and pages at its ends, exactly as a drag. **Keys:** ArrowDown, ArrowRight, PageDown and Space go to the next page; ArrowUp, ArrowLeft, PageUp and Shift+Space go back. On a long page they first scroll by 80% of the stage height until its end. Keys are ignored while a text field (the write page) has focus. Wheel and keys wake the rail as a touch does. Members get the same behaviour. **Audit details (auto (recommended) 2026-12-16):** one non-passive `wheel` listener on `window`, calling `preventDefault` only for events it uses; it ignores `ctrlKey` events (pinch-zoom) and events with \|deltaX\| > \|deltaY\|, and converts `deltaMode` 1 to ×16 px and 2 to × the stage height. Velocity is taken over the last 80 ms of wheel events, ending at the last event. A lifted wheel gesture whose summed delta exceeds 60 px commits a page turn (lift with velocity ±3 × stage height px/s); otherwise the engine's own rule applies — so one mouse notch turns a page. A key page turn is `begin(); move(±1); lift(±3 × height)`; a long-page key step is `begin(); move(±0.8 × height); lift(0)`, and the Pager calls `restRail()` after any key action that does not settle. Repeated keydowns (`e.repeat`) are ignored. Keys are ignored when the target matches the Pager's `interactive` or `editable` selectors or is a `video`, when Meta, Ctrl or Alt is held, or during IME composition; keys it handles call `preventDefault`. Rejected: drag only (awkward with a mouse); per-notch gestures under the engine's half-height rule (a mouse wheel would almost never page) | Luke 2026-12-16 |
| D10 | Copy desktop link | A row **Copy desktop link** with the `copy` glyph, directly after Preview lesson. It sits in the program home's lesson chevron menu (shown when Preview lesson is shown) and in the calendar's lesson menu. Once the menu has slid away, the app asks C15 for the link, writes it to `UIPasteboard.general` (as a URL and as a string), and shows the "Link copied" toast (D11). A failure shows the error banner "Couldn't copy the link" with Retry (`/ios-error-surface`, surfaced). Rejected: a share sheet (more taps for the common case; Universal Clipboard already reaches the Mac) | Luke 2026-12-16 |
| D11 | "Link copied" | d2m's C-141 floating confirmation capsule, with a no-action state that d2m adds on request before the build (Sequencing). It shows the message **Link copied**, placed by the shell above the tab bar, for 2 seconds, and is not tappable. The shell owns placement, timing and motion (C-141 deviation 1); how is D21. Rejected: haptic only (no visible confirmation) | Luke 2026-12-16 |
| D12 | Preconditions | (1) preview-hosting is merged into `main`, because it serves the viewer on the API origin and its `GET /preview/*` already returns the viewer for these paths. (2) d2m's C-141 no-action state is committed on `main`, requested by the owner's session with `request_project_change` once this spec is approved. Both met on `main` at the audit: preview-hosting (0ce6f5f5) and C-141 message-only (7ac48355). Rejected: building before preview-hosting lands (the desktop link would have no viewer to open on staging or production) | (assumed at spec) 2026-12-16 |
| D13 | On Local | The viewer is the Mac's Vite (the preview-hosting D11 ruling), and Google sign-in isn't wired for it: the OAuth callback is bound to the API's own host. When `import.meta.env.DEV`, the sign-in screen shows **Sign in as Fixtures (Local)** instead, which posts `/auth/dev-login` `{ email: "fixtures@makeready.local" }` through Vite's proxy. Vite proxies `/auth` as well as `/api`. C15 builds Local links from the request host and `MEMBER_APP_PORT`, as the preview-hosting D31 ruling does. Rejected: Google sign-in on Local (the callback host differs from the viewer host, so the cookie wouldn't reach the viewer) | (assumed at spec) 2026-12-16 |
| D14 | Close outside the app | The end page renders Close only when the app host is present (`window.webkit?.messageHandlers?.lessonPreview`). In a browser the end page shows the check and the titles only. Rejected: a Close that does nothing; a Start-over button (not asked for) | Luke 2026-12-16 |
| D15 | Signing out | No sign-out control this round. The session ends after 30 days without activity, or when the leader signs out elsewhere on the web. Rejected: a sign-out link in the viewer (no other viewer chrome has one; later with the leader web app) | (assumed at brainstorm) 2026-12-16 |
| D16 | Where Google returns a desktop sign-in | For a `desktop:` sign-in, `/auth/google` and `/auth/google/callback` pass `callbackURL: <MEMBER_APP_URL>/auth/google/callback` to `passport.authenticate`, so Google returns the visitor to the viewer's host and the session cookie is set there. Without `MEMBER_APP_URL` (Local) the configured `GOOGLE_CALLBACK_URL` is used, unchanged (Google sign-in is unused on Local, D13). iPhone and plain web sign-in keep `GOOGLE_CALLBACK_URL`. Tested: the desktop redirect to Google carries `redirect_uri=<MEMBER_APP_URL>/auth/google/callback`. Owner deploy prerequisite: add `https://api.makeready.org/auth/google/callback` and `https://staging.api.makeready.org/auth/google/callback` to the Google OAuth client's authorized redirect URIs, and confirm `MEMBER_APP_URL` equals the API origin on each environment (F5). Rejected: relying on `GOOGLE_CALLBACK_URL` (its recorded production value is the legacy `app.makeready.org` host, where the cookie would never reach the viewer) | auto (recommended) 2026-12-16 |
| D17 | A cancelled Google consent | When the callback carries `error` (e.g. `access_denied`) and the state is `desktop:<valid path>`, it redirects to the bare path, so the sign-in screen shows again; no leaders-only. Rejected: the leaders-only path (it tells a real leader they aren't one) | auto (recommended) 2026-12-16 |
| D18 | A lesson with nothing to preview | The web branches on the error `code`, not only the status: 404 `NOT_FOUND` → the no-access screen; 404 `NO_VERSION` → a nothing-to-preview screen, "This lesson has nothing to preview yet", with no lesson details (it is reached only after the access check, so it leaks nothing). Rejected: every 404 as no-access (tells a leader with access that they lack it) | auto (recommended) 2026-12-16 |
| D19 | The leaders-only screen and its query | The page always fetches. It shows leaders-only on a 403, or on a 401 when `?signin=leaders-only` is present; any other reply wins (a 200 plays the lesson). Once the sign-in or leaders-only screen shows, `history.replaceState` drops the query. The leaders-only screen has one action, **Use another Google account**, to `/auth/google?platform=web&return=<path>&account=choose`; `account=choose` (desktop state only) adds Google's `prompt: 'select_account'`. On Local (D13) the action is Sign in as Fixtures (Local). Rejected: starting in leaders-only without a fetch (a bookmark keeps the query and sticks after a proper sign-in); no action (a leader on the wrong Google account has no way out) | auto (recommended) 2026-12-16 |
| D20 | The height toggle on desktop | Unchanged: the viewer's height toggle shows on desktop as it does in any browser. Rejected: hiding it without a host (viewer chrome change nobody asked for) | auto (recommended) 2026-12-16 |
| D21 | How a container shows the toast | `UI2Navigator` gains `showToast: (String) -> Void`, bound in `bound(to:tab:)`; the calendar `Model` receives it in `onHidden` as it receives `push`. `UI2ShellModel.toast` is `UI2Toast?` (`id: UUID`, `message`), so an identical repeat restarts the timer. The 2 s is a static `Duration`; the timer lives in the view (the `UI2ErrorBannerHost` `Task.sleep` pattern, cancelled on change). Placed `tabBarHeight` above the bottom edge (the Calendar root included, which draws its own bar), above `.ui2OverlayHost()`; transition `.move(edge: .bottom).combined(with: .opacity)` with `Motion.standard`; posts a VoiceOver announcement of the message. The pasteboard write is one item carrying `UTType.url` and `UTType.plainText`, behind an injectable closure. Rejected: `toast: String?` (a repeat within 2 s would not restart the timer) | auto (recommended) 2026-12-16 |
| D22 | Session-route errors | C12–C15 answer errors through `sendContentError`, body `{ success: false, error, code }`. The signed-in and leader checks throw `ContentError(401, 'SIGN_IN_REQUIRED')` and `ContentError(403, 'LEADERS_ONLY')`, both added to `ContentErrorCode`; bare `requireAuth` is not used on these routes (its 401 carries no `code`). `PREVIEW_GONE` from the payload builder maps to 404 `NOT_FOUND` on the session routes. Every C12–C14 response sends `Cache-Control: no-store`, as the token routes do. Rejected: `requireAuth` as is (the web could not tell a signed-out visitor from other 401s by code) | auto (recommended) 2026-12-16 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C12 `GET /api/lessons/:lessonId/preview` | server | web | session (D22) + D5 + `resolveLessonAccess` | — | 200 the preview payload exactly as C3 (`packages/document`'s payload schema), `preview: true`, version per D1; each `captionsUrl` is `/api/lessons/:lessonId/preview/captions/:videoId`; `Cache-Control: no-store` | 401 `SIGN_IN_REQUIRED` · 403 `LEADERS_ONLY` · 404 `NOT_FOUND` · 404 `NO_VERSION`; body `{ success: false, error, code }` (D22) |
| C13 `GET /api/scheduled-lessons/:scheduledLessonId/preview` | server | web | session + D5 + `resolveScheduledLessonAccess` | — | 200 as C12, with the schedule's `dayNumber` and `scheduledDate`; `captionsUrl` is `/api/scheduled-lessons/:id/preview/captions/:videoId` | as C12 |
| C14 `GET /api/lessons/:lessonId/preview/captions/:videoId` · `GET /api/scheduled-lessons/:id/preview/captions/:videoId` | server | web | as C12 / C13 | — | 200 `text/vtt`, as C4 | 401 · 403 · 404 `NOT_FOUND` · 404 `NO_TRANSCRIPT` |
| C15 `GET /api/lessons/:lessonId/desktop-link` · `GET /api/scheduled-lessons/:id/desktop-link` | server | iphone | session (D22) + `resolveLessonAccess` / `resolveScheduledLessonAccess` | — | 200 `{ url }`. In production `<MEMBER_APP_URL>/preview/lessons/<id>` (or `/preview/scheduled-lessons/<id>`); in development `http://<request host>:<MEMBER_APP_PORT>/…` (D13) | 401 · 404 `NOT_FOUND` · 503 `PREVIEW_UNAVAILABLE` (no `MEMBER_APP_URL`) |
| C16 `GET /auth/google?platform=web&return=<path>` → `/auth/google/callback` | server | web | none | `return` per D8; `account=choose` per D19 | 302 to Google with `redirect_uri=<MEMBER_APP_URL>/auth/google/callback` (D16); on return 302 to `<viewer origin><path>`, or `<path>?signin=leaders-only` (D7), or `<path>` on a cancelled consent (D17) | an invalid `return` is ignored (plain web sign-in) |
| C17 `POST /auth/dev-login` (existing, development only) | server | web (Local only, D13) | none | `{ email }` | 200, sets the session cookie | 404 outside development |
| C18 viewer pages `/preview/lessons/:lessonId` · `/preview/scheduled-lessons/:scheduledLessonId` | web | iphone (the copied link), desktop browsers | the session (C12/C13) | `?signin=leaders-only` per D19 | the viewer, or the sign-in, leaders-only, no-access or nothing-to-preview screen (D4–D6, D18) | — |
| C19 C-141 `SavedToast` no-action state (`actionLabel` optional; absent → message only) | d2m (outside this repo) | iphone | — | — | — | met on `main` (7ac48355) |

C3 and C4 (the token routes), C5 (`/api/design-catalogue`) and preview-hosting's C6 and C10 are unchanged.
The new routes mount after `passport.session()` (`index.ts:299-300`).

## Schema & API changes

No schema change (established 2026-12-16).

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | — | C12, C13, C14 session preview and captions routes | desktop viewing by session (D1, D3) | landed — no migration (fbe558b) |
| SC2 | ADD | — | C15 desktop-link routes | the app gets an environment-correct link (D10, D13) | landed — no migration (fbe558b) |
| SC3 | EDIT | — | C16 `/auth/google` takes `return`; the callback's `desktop:` branch; the strategy's no-create branch | the return path, and no accounts from desktop links (D7, D8) | landed — no migration (fbe558b) |

**Data plan:** nothing stored changes. D7 means a desktop sign-in writes only a session row, which the
session store already does for every sign-in.

## server

- **Access helpers.** Export `resolveScheduledLessonAccess` and `previewVersionOfLesson` from
  `lesson-preview.service.ts`. Move `canAccessIosApp` to `services/permission.ts` and export it; both
  `auth.ts` call sites (the iPhone callback, `/auth/leader-access`) import it from there.
- **Payload (C12–C14).** `buildPreviewPayload` takes `{ lessonVersionId, scheduledLessonId?,
  captionsBase }` instead of claims plus a token. The token route passes `/api/preview/<token>`.
  `previewCaptions` takes the resolved version. New `routes/lesson-desktop-preview.ts` holds C12–C15,
  mounted after the session middleware. Its order of checks is: signed in (401), then a leader (403),
  then access (404), then a version (404 `NO_VERSION`), each through `sendContentError` (D22).
- **Sign-in (C16, D7, D8).**
  - In `/auth/google`, validate `return` and set the state to `desktop:<path>`.
  - In `config/passport.ts`, add `passReqToCallback: true`; when the state starts with `desktop:`, find
    by `googleId` only, with no create.
  - In the callback, the `desktop:` branch logs in, checks `canAccessIosApp`, and either redirects to
    the path or logs out and redirects to `?signin=leaders-only`. A failed authenticate for this state
    goes to the same leaders-only path.
  - Return-path validation and the redirect decision live in a service (`services/desktop-sign-in.ts`);
    the route stays thin. The callback re-validates the state path (D8), passes `callbackURL` (D16),
    handles a cancel (D17) and `account=choose` (D19), and awaits `req.logout` before redirecting
    (passport 0.7 regenerates the session). The `desktop:` branch sits in the custom callback's `!user`
    and `err` branches and ahead of the generic web branch.
  - Every other branch is untouched.
- **Desktop link (C15).** Reuse `previewUrl()`'s origin rules: production uses `MEMBER_APP_URL`,
  development uses the request host and `MEMBER_APP_PORT`.

## web

- **Routes.** `App.tsx` gains `/preview/lessons/:lessonId` and `/preview/scheduled-lessons/:scheduledLessonId`.
  `PreviewStore.load` takes a source, `{ kind: 'token' | 'lesson' | 'scheduledLesson', id }`, and
  fetches C3, C12 or C13. It maps 401 to the `signIn` state, 403 to `leadersOnly`, 404 `NOT_FOUND` to
  `noAccess` and 404 `NO_VERSION` to `nothingToPreview` (D18); everything else keeps today's failed
  state. `?signin=leaders-only` per D19. Retry reloads the stored source, not a token.
- **Screens (D4–D6, D13, D18, D19).** `SignInPage` (a `dev` prop picks the D13 variant, so both render in
  unit tests), `LeadersOnlyPage`, `NoAccessPage` and `NothingToPreviewPage` are centred in the
  440-wide stage on the viewer's dark ground. They use the viewer's type tokens and the
  `page-action-button` class (C-048) for the one action. No new design tokens.
- **Paging (D9).** In `Pager.tsx`, a non-passive `window` `wheel` listener and a document `keydown`
  listener, both through the engine's `begin/move/lift` with D9's numbers, and both calling `wakeRail`.
  The delta normaliser and the key filter are pure helpers with unit tests (the `viewer/stage.ts` pattern).
- **Close (D14).** `EndPage` renders the Close button only when `hasHost()` (new, `host.ts`) is true.
- **Vite (D13).** The dev proxy adds `/auth`.

## iphone

- **Menus (D10).**
  - `LessonMenuChoice` gains `copyDesktopLink = "Copy desktop link"`. `lessonMenuRows` adds it, with the
    `copy` glyph, right after Preview lesson under the same condition.
  - `CalendarLessonMenu.Choice` gains the same case, after Preview.
  - Both run it after the menu has slid away, the pattern the D22 ruling set for Preview and Edit.
- **Action.** The existing `LessonPreviewActions(onUnauthorized:)` gains
  `desktopLink(for: LessonPreviewSource) async throws -> URL`, a GET of a new
  `source.desktopLinkEndpoint` decoding `LessonDesktopLink { url }`. A 401 runs `onUnauthorized` with no
  banner; other errors are thrown for the caller to record. A URL is not a server collection, so it
  stays out of `AppState`. The container writes it to the pasteboard and calls `showToast` (D21). The
  calendar's `Ops` gains `copyLink`, with a copy-specific report carrying the message and retry. Failures go through `AppState.recordError(…, surface: true,
  friendlyMessage: "Couldn't copy the link", retry:)`.
- **Toast (D11, D21).** `UI2ShellModel` gains `toast: UI2Toast?`, and `UI2Shell` renders
  `SavedToast(message:)` `tabBarHeight` above the bottom for 2 seconds, with no `asyncAfter`
  choreography: a `Task.sleep` cancelled on replace or dismiss. `/transition-review` runs on the diff.
- No change under `MakeReadyUI/` from this repo. C-141's new state is d2m's (D12).

## Testing

- **server**
  - **Request tests for C12–C15:**
    - signed out → 401;
    - signed in as a non-leader → 403;
    - a leader without access → 404, with the same body as for a missing lesson;
    - a leader with access → 200, a payload that passes the shared schema, a draft preferred over
      published, and captions URLs on the session paths;
    - a scheduled lesson returns its `dayNumber` and `scheduledDate`;
    - C15 production and development URLs, and 503 without `MEMBER_APP_URL`.
  - **Return path (D8):**
    - accepted: `/preview/lessons/abc`;
    - ignored: `//evil.com`, `https://evil.com/x`, `/preview/../auth`, `/preview/lessons/a?b`, and a
      66-character id.
  - **Strategy and callback (D7):**
    - with state `desktop:…`, an unknown `googleId` creates no user, organization or Twilio call, and
      redirects to the leaders-only path;
    - a non-leader is logged out and redirected the same way;
    - a leader is redirected to the path;
    - `platform:ios` and `platform:web` still create an unknown user exactly as before;
    - a forged state (`desktop://evil.com`, `desktop:/auth/x`) behaves as plain web (D8);
    - the desktop redirect carries `redirect_uri=<MEMBER_APP_URL>/auth/google/callback` (D16);
    - `error=access_denied` with a desktop state redirects to the bare path (D17);
    - `account=choose` adds `prompt=select_account` (D19).
  - The token routes' existing tests are unchanged.
- **web**
  - `PreviewStore` source and error-state tests.
  - Each screen's render test.
  - Paging helpers: one mouse notch (`deltaMode` 1) → a turn; a 40 px trackpad nudge → springs back;
    `ctrlKey` and horizontal wheels ignored; keys → next and previous; keys ignored on the write field,
    a button, a video, with modifiers or on repeat; a long page steps before paging.
  - `EndPage` without a host has no Close, and with one it keeps it.
  - Playwright, on a new desktop Chromium project limited to `e2e/desktop.spec.ts`:
    `/preview/lessons/<id>` against mocked C12 for 200, 401 → sign-in screen, 403, 404 `NOT_FOUND`
    and 404 `NO_VERSION`; wheel and keyboard paging.
- **iphone**
  - `StudyProgramHomeContainerTests` and `CalendarLessonMenuTests`: the row, its position and its
    condition.
  - A `LessonPreviewActions` test for C15 decoding.
  - Toast state set and cleared after 2 seconds.
- **The cross-app walk (agent, Local):**
  1. Program home → a lesson's chevron → Copy desktop link. The pasteboard holds
     `http://<host>:5190/preview/lessons/<id>` and "Link copied" shows.
  2. In a browser (Playwright), open it signed out → the sign-in screen → Sign in as Fixtures (Local)
     → the lesson plays.
  3. Wheel and arrow keys page through it, and the end page has no Close.
  4. A lesson outside Fixtures' organization → "You don't have access to this lesson".
  5. Calendar → a scheduled lesson → Copy desktop link → its link plays with the day and date.
- **Human verification script (staging, then production, after deploy):** Copy desktop link on the
  phone, paste on the Mac, Continue with Google with your account → back on the lesson. A private
  window with a Google account that has never signed in to MakeReady → "Desktop preview is for
  MakeReady leaders", and no new user or organization appears in the database. Before it: the D16
  owner prerequisite (redirect URIs, `MEMBER_APP_URL`).

## Out of scope

- A web lesson or program picker (D2).
- A sign-out control (D15).
- Member sign-in, or members reading lessons on the web (member-experience's later children).
- Any change to in-app Preview or the token routes.
- A nicer domain than the API's for desktop links.
- Changing who the iPhone or plain web sign-in creates accounts for (D7 changes only the desktop flow).

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | Open redirect through `return` | D8's strict path pattern, and a redirect origin taken from configuration, never the query. Tested |
| F2 | The Google strategy is shared with the iPhone and web sign-ins | Only the `desktop:` state changes behaviour (D7); tests pin `platform:ios` and `platform:web` |
| F3 | The session cookie now reaches a page that draws lesson content on the API origin | Checked at audit: no `dangerouslySetInnerHTML`, `innerHTML`, `outerHTML` or `insertAdjacentHTML` in `packages/web`, `viewer-core` or `document`. Helmet's CSP is off on the API (`index.ts:143-147`), so any future HTML sink on this origin would run with a leader's session |
| F4 | Depends on preview-hosting and on d2m's C-141 change (D12) | Both on `main` at the audit (0ce6f5f5, 7ac48355) — settled |
| F5 | contract: the OAuth callback host is set only by `GOOGLE_CALLBACK_URL`, whose recorded production value is the legacy `app.makeready.org` (`DEPLOYMENT_STATUS.md:101`), so the host-only cookie could land where the viewer never sees it; nothing checks `MEMBER_APP_URL` equals the API origin | D16. The redirect-URI registration and the `MEMBER_APP_URL` check are an owner deploy step, before the human verification script; the Local walk uses dev-login and doesn't need them |
| F6 | contract: OAuth `state` is not verified (`passport-oauth2` `NullStore`; `auth.ts:189` reads raw `state`) | D8's re-validation of the state path; forged-state test |
| F7 | D5 admits every account that ever signed in (`passport.ts:30-59` creates an owned org; `auth.ts:36-39` admits org owners) | D5 corrected; tenancy is D6's 404. The verification script uses a never-signed-in account |
| F8 | `resolveLessonAccess` and `resolveScheduledLessonAccess` keep a creator / `createdById` shortcut beside `canManageOrgContent` (`permission.ts:276-306,372-386`) | Accepted as inherited (member-preview D26); this feature adds no creator-identity check |
| F9 | No test drives the Google strategy or a successful callback (`src/routes/__tests__/auth.test.ts:42-65`) | build-time risk — the server sign-in task: extract `verifyGoogleSignIn(req, profile)` from `config/passport.ts`, test it with the Twilio mock (`test/invitations-links.test.ts:13-18`), and stub `passport.authenticate` for the callback |
| F10 | A session whose user was deleted or deactivated makes `deserializeUser` error (`passport.ts:136-168`), so the viewer gets a 500 and shows failed, not sign-in | Pre-existing, not fixed here; build-time risk noted in the web store task's tests |
| F11 | Playwright has mobile projects only (`playwright.config.ts:24-27`) and runs Vite dev; `serveFixtures` mocks only `**/api/preview/*` (`e2e/routes.ts:10`) | build-time risk — the web e2e task: desktop Chromium project, new globs for C12/C13 with a status option, sign-in copy pinned by the `dev` prop in unit tests |
| F12 | `EndPage.test.ts:49` expects Close with no host; Retry calls `store.load(token)` (`App.tsx:101`) | build-time risk — the web EndPage and store tasks update both |
| F13 | Wheel and keys don't reach the page while the YouTube iframe has focus or the pointer (`YouTubePage.tsx:27`) | build-time risk — accepted; the walk notes it |
| F14 | The menus clear `heldLessonId` / `held` synchronously in `onHidden` (`StudyProgramHomeContainer.swift:486-505`; `CalendarLessonMenu.swift:102-119`) | build-time risk — the iPhone menu tasks capture the id before the async copy and in its retry |
| F15 | On Local, `connect.sid` on `localhost` is shared across ports (:3010 and :5190), and a LAN-IP host is a separate cookie jar | Note for the walk: sign in once per host |

## Plan

The plan, task by task: `docs/features/desktop-preview/PLAN.md` (§PLAN.md).

- Phase 1 · Task 1 · Access helpers exported and the payload keyed by version
- Phase 1 · Task 2 · Session preview and captions routes (C12–C14)
- Phase 1 · Task 3 · Desktop-link endpoints (C15)
- Phase 2 · Task 4 · Desktop sign-in rules and the Google strategy's no-create branch
- Phase 2 · Task 5 · `/auth/google` return path and the callback's desktop branch (C16) — the contract freezes
- Phase 3 · Task 6 · `desktopLink(for:)` on `LessonPreviewActions` (C15)
- Phase 3 · Task 7 · The shell toast, the pasteboard write and the shared copy flow
- Phase 3 · Task 8 · Copy desktop link in the program home lesson menu
- Phase 3 · Task 9 · Copy desktop link in the calendar lesson menu
- Phase 4 · Task 10 · Close only inside the app
- Phase 4 · Task 11 · `PreviewStore` loads by source and maps the session errors
- Phase 4 · Task 12 · Lesson routes and the access screens
- Phase 5 · Task 13 · Wheel and key paging helpers
- Phase 5 · Task 14 · Wheel and keyboard paging in the Pager, on a desktop Playwright project
- Phase 5 · Task 15 · Lesson-route states end to end on desktop
