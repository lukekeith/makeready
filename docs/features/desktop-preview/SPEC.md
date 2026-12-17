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
  in the sign-in itself[^2]. Only the iPhone path checks for a leader (`canAccessIosApp`)[^3].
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
  - d2m's confirmation capsule, C-141 `SavedToast`, exists but requires an action and is used on no
    screen[^8].

**Approaches considered.** Chosen: a Google session on the viewer's origin (D3). Rejected:
- short-lived token links (they expire in 15 minutes and can't be bookmarked);
- permanent "anyone with the link" links (forwarded drafts leak, and revoking needs its own feature);
- a phone-scanned QR sign-in (more machinery than Google sign-in for the same result);
- a web lesson picker now (the start of a leader web app; later work).

[^1]: `packages/server/src/routes/auth.ts:85-96,134-175,355-400`
[^2]: `packages/server/src/config/passport.ts:25-75`
[^3]: `packages/server/src/routes/auth.ts:26,357`
[^4]: `packages/server/src/index.ts:253-280`
[^5]: `packages/web/src/App.tsx:110-112`; `packages/web/src/viewer/Pager.tsx:176-215`; `packages/web/src/host.ts:7-9`; `packages/web/src/viewer/EndPage.tsx:22`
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
   committed on `main`.
2. **server.** The contract freezes when this phase verifies.
3. **web and iphone.** They consume the frozen contract and don't import each other, so they can run in
   parallel.
4. **The walk.**

**Backward compatibility:** every server change is additive.
- New routes.
- `/auth/google` reads one new optional query parameter.
- The Google strategy behaves differently only when the OAuth state names the desktop flow.

Released iPhone builds never send that state, so their sign-in (account creation included) and their
Preview are unchanged. They show no Copy desktop link row until they update.

**Blast radius:**
- The Google strategy is shared by the iPhone and web sign-ins. Only the `desktop:` state changes its
  behaviour, and tests pin the other two paths (D7).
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
| D4 | Signed-out visitor | The page shows a sign-in screen: the title "Sign in to preview this lesson", the line "Use the Google account you use in the MakeReady app.", and one C-048 prominent PageActionButton, **Continue with Google**. It navigates to `/auth/google?platform=web&return=<the page's path>`. After Google, the visitor lands back on that path. Rejected: an immediate redirect to Google (no context on a forwarded link) | Luke 2026-12-16 |
| D5 | Who is admitted | Leaders only, by the iPhone app's rule: `canAccessIosApp` (an Owner, Admin or Group Leader role), moved from `routes/auth.ts` to `services/permission.ts` and exported. Signed in but not a leader → the leaders-only screen, "Desktop preview is for MakeReady leaders", with no lesson details. Rejected: anyone with a Google account (strangers given a link would get in as far as the access check) | Luke 2026-12-16 |
| D6 | Leader without access to this lesson | The no-access screen, "You don't have access to this lesson", which names nothing about the lesson. The API answers 404 `NOT_FOUND` for a missing lesson and for one the leader can't manage alike, so existence never leaks. The same rules as the app's Preview apply: `resolveLessonAccess` (program lesson) and `resolveScheduledLessonAccess` (scheduled lesson, D26 of member-preview) | (assumed at brainstorm) 2026-12-16 |
| D7 | No accounts from desktop sign-ins | The Google strategy gets `passReqToCallback: true`. When the OAuth state starts with `desktop:`, it only finds an existing user by `googleId` and never creates a user, an organization or a Twilio Verify service. An unknown account fails the sign-in. The callback sends both an unknown account and a non-leader to `<return path>?signin=leaders-only`, logging a non-leader out first. Every other state (`platform:ios`, `platform:web`, `link-profile:`, `link-account:`) behaves exactly as today, pinned by tests. Rejected: today's web behaviour (a forwarded link would create organizations and provision Twilio services) | Luke 2026-12-16 |
| D8 | The return path | `/auth/google` accepts `return` only when it matches `^/preview/(lessons\|scheduled-lessons)/[A-Za-z0-9_-]{1,64}$`. Anything else is ignored and the sign-in behaves as plain `platform=web`. A valid one sets the state to `desktop:<path>`. On success the callback redirects to `<MEMBER_APP_URL><path>` in production, or to the bare path (same host) in development. It never redirects to a host taken from the request, so open redirects are closed. Rejected: storing the return path in the session (`req.logIn` regenerates it, so it would need the same save-and-restore `memberId` needs) | (assumed at spec) 2026-12-16 |
| D9 | Paging on desktop | **Wheel and trackpad:** vertical wheel deltas drive the engine as a drag does: `begin` on the first event, `move` by the summed delta, `lift` with the measured velocity after 120 ms without an event. A long page scrolls first and pages at its ends, exactly as a drag. **Keys:** ArrowDown, ArrowRight, PageDown and Space go to the next page; ArrowUp, ArrowLeft, PageUp and Shift+Space go back. On a long page they first scroll by 80% of the stage height until its end. Keys are ignored while a text field (the write page) has focus. Wheel and keys wake the rail as a touch does. Members get the same behaviour. Rejected: drag only (awkward with a mouse) | Luke 2026-12-16 |
| D10 | Copy desktop link | A row **Copy desktop link** with the `copy` glyph, directly after Preview lesson. It sits in the program home's lesson chevron menu (shown when Preview lesson is shown) and in the calendar's lesson menu. Once the menu has slid away, the app asks C15 for the link, writes it to `UIPasteboard.general` (as a URL and as a string), and shows the "Link copied" toast (D11). A failure shows the error banner "Couldn't copy the link" with Retry (`/ios-error-surface`, surfaced). Rejected: a share sheet (more taps for the common case; Universal Clipboard already reaches the Mac) | Luke 2026-12-16 |
| D11 | "Link copied" | d2m's C-141 floating confirmation capsule, with a no-action state that d2m adds on request before the build (Sequencing). It shows the message **Link copied**, placed by the shell above the tab bar, for 2 seconds, and is not tappable. The shell owns placement, timing and motion (C-141 deviation 1). Rejected: haptic only (no visible confirmation) | Luke 2026-12-16 |
| D12 | Preconditions | (1) preview-hosting is merged into `main`, because it serves the viewer on the API origin and its `GET /preview/*` already returns the viewer for these paths. (2) d2m's C-141 no-action state is committed on `main`, requested by the owner's session with `request_project_change` once this spec is approved. Rejected: building before preview-hosting lands (the desktop link would have no viewer to open on staging or production) | (assumed at spec) 2026-12-16 |
| D13 | On Local | The viewer is the Mac's Vite (the preview-hosting D11 ruling), and Google sign-in isn't wired for it: the OAuth callback is bound to the API's own host. When `import.meta.env.DEV`, the sign-in screen shows **Sign in as Fixtures (Local)** instead, which posts `/auth/dev-login` `{ email: "fixtures@makeready.local" }` through Vite's proxy. Vite proxies `/auth` as well as `/api`. C15 builds Local links from the request host and `MEMBER_APP_PORT`, as the preview-hosting D31 ruling does. Rejected: Google sign-in on Local (the callback host differs from the viewer host, so the cookie wouldn't reach the viewer) | (assumed at spec) 2026-12-16 |
| D14 | Close outside the app | The end page renders Close only when the app host is present (`window.webkit?.messageHandlers?.lessonPreview`). In a browser the end page shows the check and the titles only. Rejected: a Close that does nothing; a Start-over button (not asked for) | Luke 2026-12-16 |
| D15 | Signing out | No sign-out control this round. The session ends after 30 days without activity, or when the leader signs out elsewhere on the web. Rejected: a sign-out link in the viewer (no other viewer chrome has one; later with the leader web app) | (assumed at brainstorm) 2026-12-16 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C12 `GET /api/lessons/:lessonId/preview` | server | web | session (`requireAuth`) + D5 + `resolveLessonAccess` | — | 200 the preview payload exactly as C3 (`packages/document`'s payload schema), `preview: true`, version per D1; each `captionsUrl` is `/api/lessons/:lessonId/preview/captions/:videoId` | 401 `SIGN_IN_REQUIRED` · 403 `LEADERS_ONLY` · 404 `NOT_FOUND` · 404 `NO_VERSION` |
| C13 `GET /api/scheduled-lessons/:scheduledLessonId/preview` | server | web | session + D5 + `resolveScheduledLessonAccess` | — | 200 as C12, with the schedule's `dayNumber` and `scheduledDate`; `captionsUrl` is `/api/scheduled-lessons/:id/preview/captions/:videoId` | as C12 |
| C14 `GET /api/lessons/:lessonId/preview/captions/:videoId` · `GET /api/scheduled-lessons/:id/preview/captions/:videoId` | server | web | as C12 / C13 | — | 200 `text/vtt`, as C4 | 401 · 403 · 404 `NOT_FOUND` · 404 `NO_TRANSCRIPT` |
| C15 `GET /api/lessons/:lessonId/desktop-link` · `GET /api/scheduled-lessons/:id/desktop-link` | server | iphone | session + `resolveLessonAccess` / `resolveScheduledLessonAccess` | — | 200 `{ url }`. In production `<MEMBER_APP_URL>/preview/lessons/<id>` (or `/preview/scheduled-lessons/<id>`); in development `http://<request host>:<MEMBER_APP_PORT>/…` (D13) | 401 · 404 `NOT_FOUND` · 503 `PREVIEW_UNAVAILABLE` (no `MEMBER_APP_URL`) |
| C16 `GET /auth/google?platform=web&return=<path>` → `/auth/google/callback` | server | web | none | `return` per D8 | 302 to Google; on return 302 to `<viewer origin><path>`, or `<path>?signin=leaders-only` (D7) | an invalid `return` is ignored (plain web sign-in) |
| C17 `POST /auth/dev-login` (existing, development only) | server | web (Local only, D13) | none | `{ email }` | 200, sets the session cookie | 404 outside development |
| C18 viewer pages `/preview/lessons/:lessonId` · `/preview/scheduled-lessons/:scheduledLessonId` | web | iphone (the copied link), desktop browsers | the session (C12/C13) | `?signin=leaders-only` shows D5's screen | the viewer, or the sign-in, leaders-only or no-access screen (D4–D6) | — |
| C19 C-141 `SavedToast` no-action state (`actionLabel` optional; absent → message only) | d2m (outside this repo) | iphone | — | — | — | a precondition (D12) |

C3 and C4 (the token routes), C5 (`/api/design-catalogue`) and preview-hosting's C6 and C10 are unchanged.
The new routes mount after the session middleware (`index.ts` ~:280).

## Schema & API changes

No schema change (established 2026-12-16).

| # | ADD/EDIT/RENAME/REMOVE | Model.field | Wire | Reason | Status |
|---|---|---|---|---|---|
| SC1 | ADD | — | C12, C13, C14 session preview and captions routes | desktop viewing by session (D1, D3) | planned |
| SC2 | ADD | — | C15 desktop-link routes | the app gets an environment-correct link (D10, D13) | planned |
| SC3 | EDIT | — | C16 `/auth/google` takes `return`; the callback's `desktop:` branch; the strategy's no-create branch | the return path, and no accounts from desktop links (D7, D8) | planned |

**Data plan:** nothing stored changes. D7 means a desktop sign-in writes only a session row, which the
session store already does for every sign-in.

## server

- **Access helpers.** Export `resolveScheduledLessonAccess` and `previewVersionOfLesson` from
  `lesson-preview.service.ts`. Move `canAccessIosApp` to `services/permission.ts` and export it; the
  iPhone callback imports it from there.
- **Payload (C12–C14).** `buildPreviewPayload` takes `{ lessonVersionId, scheduledLessonId?,
  captionsBase }` instead of claims plus a token. The token route passes `/api/preview/<token>`.
  `previewCaptions` takes the resolved version. New `routes/lesson-desktop-preview.ts` holds C12–C15,
  mounted after the session middleware. Its order of checks is: signed in (401), then a leader (403),
  then access (404), then a version (404 `NO_VERSION`).
- **Sign-in (C16, D7, D8).**
  - In `/auth/google`, validate `return` and set the state to `desktop:<path>`.
  - In `config/passport.ts`, add `passReqToCallback: true`; when the state starts with `desktop:`, find
    by `googleId` only, with no create.
  - In the callback, the `desktop:` branch logs in, checks `canAccessIosApp`, and either redirects to
    the path or logs out and redirects to `?signin=leaders-only`. A failed authenticate for this state
    goes to the same leaders-only path.
  - Every other branch is untouched.
- **Desktop link (C15).** Reuse `previewUrl()`'s origin rules: production uses `MEMBER_APP_URL`,
  development uses the request host and `MEMBER_APP_PORT`.

## web

- **Routes.** `App.tsx` gains `/preview/lessons/:lessonId` and `/preview/scheduled-lessons/:scheduledLessonId`.
  `PreviewStore.load` takes a source, `{ kind: 'token' | 'lesson' | 'scheduledLesson', id }`, and
  fetches C3, C12 or C13. It maps 401 to the `signIn` state, 403 to `leadersOnly` and 404 to
  `noAccess`; everything else keeps today's failed state. `?signin=leaders-only` starts in
  `leadersOnly`.
- **Screens (D4–D6, D13).** `SignInPage`, `LeadersOnlyPage` and `NoAccessPage` are centred in the
  440-wide stage on the viewer's dark ground. They use the viewer's type tokens and the
  `page-action-button` class (C-048) for the one action. No new design tokens.
- **Paging (D9).** In `Pager.tsx`, a `wheel` listener (passive: false while it drives the engine) and a
  document `keydown` listener, both through the engine's `begin/move/lift`. Both call `wakeRail`.
- **Close (D14).** `EndPage` renders the Close button only when `hasHost()` (new, `host.ts`) is true.
- **Vite (D13).** The dev proxy adds `/auth`.

## iphone

- **Menus (D10).**
  - `LessonMenuChoice` gains `copyDesktopLink = "Copy desktop link"`. `lessonMenuRows` adds it, with the
    `copy` glyph, right after Preview lesson under the same condition.
  - `CalendarLessonMenu.Choice` gains the same case, after Preview.
  - Both run it after the menu has slid away, the pattern the D22 ruling set for Preview and Edit.
- **Action.** `LessonPreviewActions().desktopLink(source:)` calls C15 and returns the URL; a URL is not a
  server collection, so it stays out of `AppState`. The container writes it to the pasteboard and asks
  the shell to show the toast. Failures go through `AppState.recordError(…, surface: true,
  friendlyMessage: "Couldn't copy the link", retry:)`.
- **Toast (D11).** `UI2ShellModel` gains a transient `toast: String?`, and `UI2Shell` renders C-141's
  no-action state above the tab bar for 2 seconds. That covers placement, timing and its own motion,
  with no `asyncAfter` choreography: a `Task.sleep` cancelled on replace or dismiss. `/transition-review`
  runs on the diff.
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
    - `platform:ios` and `platform:web` still create an unknown user exactly as before.
  - The token routes' existing tests are unchanged.
- **web**
  - `PreviewStore` source and error-state tests.
  - Each screen's render test.
  - Paging: wheel past the threshold → next page; under it → back; keys → next and previous; keys
    ignored in the write field; a long page scrolls before paging.
  - `EndPage` without a host has no Close, and with one it keeps it.
  - Playwright: `/preview/lessons/<id>` against mocked C12 for 200, 401 → sign-in screen, 403 and 404;
    wheel and keyboard paging.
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
  window with a non-leader Google account → "Desktop preview is for MakeReady leaders", and no new
  user or organization appears in the database.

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
| F3 | The session cookie now reaches a page that draws lesson content on the API origin | The viewer draws lesson text as escaped React text. The audit checks for any `dangerouslySetInnerHTML` on lesson content (as preview-hosting F3) |
| F4 | Depends on preview-hosting and on d2m's C-141 change (D12) | The go-ahead waits for both on `main` |
