# 09 — Building the member experience

How to build the member lesson viewer in React for phones, how a leader previews it inside the iPhone
app, and what to use. Written 2026-12-11. It extends `01` §12, which stays the engine's specification;
where this file names a library, check its current version at kickoff, since none is installed yet.

## 1. Recommendation in short

| Question | Answer |
|---|---|
| Leader preview on the phone, identical to members | **Show the member web viewer itself in a `WKWebView`**, in a preview mode that writes nothing. One renderer, so "identical" is true by construction (§2) |
| How to build the member experience | A **static React + TypeScript single-page app** built with Vite, DOM-rendered, with the `01` engine ported to TypeScript and driving transforms outside React (§3–§5) |
| Libraries | Few. MobX (ruled), Zod (shared with the server), hls.js where the browser lacks HLS, Motion for sheets and entrances, a service worker for the shell. Everything on the frame path is hand-written (§7) |

## 2. Leader preview

### The options

| Option | Identical to members? | Cost | Verdict |
|---|---|---|---|
| **A. Web viewer in a `WKWebView`** | Yes: it is the same code, and it updates without an App Store release | A host view, a preview endpoint, a token. Needs a connection | **Recommended** |
| B. Keep the native viewer and chase parity | No. Text metrics, line breaks, effects and page heights differ today (`07` S11), and every new block or animation is built twice and compared by eye | Ongoing, per feature | Rejected for preview |
| C. Native viewer, with shared render fixtures | Close on layout, never on motion or fonts; a released build still lags the web | Fixtures plus B's double work | Keep the fixtures (`07` S11) for the **editor**, not as the preview |

The editor keeps its native canvas, because that's where leaders drag and type. Option A replaces only
"Preview lesson" in two menus: the lesson's chevron action menu on the program home, which gains the
row with an eye icon, and the calendar's lesson menu, which has it today[^1]. There are no other entry
points (owner, 2026-12-11).

### How it works

```
iPhone                               server                          member web app
Preview lesson ── POST /api/lesson-versions/:id/preview-token ──►
               ◄── { url, expiresAt } ──
WKWebView loads url ───────────────────────────────────────────────► /preview/:token
                                     ◄── GET /api/preview/:token ───  (same payload as 07 S1,
                                     ── lesson, activities, media ──►   preview: true)
```

| Part | Rule |
|---|---|
| Token | Signed, bound to one lesson version and the leader, 15 minutes, read-only. Replaces `POST /api/preview-token`, which never expires and has no consumer |
| What it shows | Any version the leader can manage, **drafts included**, so a leader sees edits before publishing |
| Writes | None. The server refuses progress and responses on a preview token; the viewer shows inputs working but labels the sheet "Preview" (`01` §12's existing rule) |
| Freshness | The app reloads the web view when the editor saves. Later, if wanted: the app posts the edited document to the page through a script message for a live preview without saving |
| Web view | Inline media playback on, no user gesture required for playback, scrolling and bounce off, content inset adjustment off, inspectable in debug builds. Presented full screen, so the navigation stack's edge swipe can't fight the viewer |
| Close | The page posts `close` to the app; the app also keeps its own close control as a fallback if the page fails to load |
| Audio | Automated walks never play sound (standing rule); the preview page takes a `muted=1` flag for them |
| Failure | No connection or a load error shows a native message with Retry. A leader can still edit offline; only preview needs the network |

### What the web view doesn't settle

- **The browser is shorter than the app.** A full-screen web view is 956 units tall; a member's Safari
  shows about 760–800 (`07` S4). Give the preview a toggle, **Full screen / In browser**, that insets
  the stage by Safari's bars, and default it to In browser while members are web-only.
- **The native viewer.** It has a complete engine with 36 vectors and partial pages. Either retire it
  once the web preview ships, or keep it as the start of native members (owner ruling 1 says members
  come to iOS later). Its engine vectors stay valuable either way: they are the TypeScript engine's
  test suite. **Ruled (R7): frozen.** The Swift engine and vectors stay maintained; native pages
  aren't extended until members come to iOS.
- **House rule.** The web view host is app code (`iphone/MakeReady/UI2/Viewer/`, beside
  `ViewerYouTubeHost`), not a d2m view, so it needs no d2m request.

## 3. The app

### Shape

```
makeready/
├── member/                     new app: React + TypeScript + Vite, static build
│   └── src/
│       ├── viewer/             ActivityViewer, pages, rail, chrome, sheets
│       ├── kinds/              one renderer per kind: text, bible, video, youtube, write, poll, cover
│       ├── stores/             MobX: session, lesson, viewer, media
│       └── routes/             lesson, preview (the rest of the member experience comes later, R9)
└── packages/
    ├── viewer-core/            the 01 engine in plain TypeScript; no React, no MobX
    └── activity-schema/        the Zod document schema, moved out of server/src/services/activity-document.ts
```

- **A fifth app.** `.claude/builder.md` needs a row for it with its own gate commands. Root workspaces
  are `client` and `server` today.
- **One schema.** The server's validator is already Zod and already pure. Moving it to a shared package
  gives the web app the same types and the same lenient-read rules for free, and ends the drift in
  `07` §1.
- **Static, not server-rendered.** A lesson is behind sign-in, so there is nothing to index, and link
  previews are already served by the API's `/join` routes. A static build on a CDN is the fastest first
  load from an SMS link and has no server to run.
- **Hosting** *(R3, R9)*: the member app's home stays `app.makeready.org` and
  `staging.app.makeready.org` on Railway. The React app runs as **its own Railway service** on a
  temporary `*.makeready.org` host and takes over those two hosts when every member screen has been
  rebuilt; until then the Laravel service keeps them.
  - The temporary host must be under `makeready.org`, or the member session cookie won't be sent; the
    API's CORS list gains it.
  - React calls the API directly with the session cookie. The Laravel proxy isn't in its path.
  - Until then only the leader preview and a direct address reach the new service. Nothing in the
    existing member app links or hands off to it, and SMS links are not repointed.
  - Scope *(R9, re-ruled)*: the lesson experience only, as the core of the new member experience. The
    rest of the member experience isn't designed yet; the Laravel + Vue member app is not touched.

### Layers

`01` §12's table stands. In full:

| Layer | Holds | Updates |
|---|---|---|
| `viewer-core` | Position, ownership, snapping, rail window | Per frame. Pure functions and one state object; tested by `viewer-engine-vectors.json` |
| Frame loop | Reads the engine, writes `transform` and a few CSS variables to element refs | Per frame, **never through React** |
| `ViewerStore` (MobX) | Active page, rail slots, media state, sheet state, measured page heights | A few times per gesture |
| React | Structure: which pages are mounted, each kind's markup | When the store changes |
| CSS | All typography, entrances, sheets, chrome | Compositor |

## 4. Rendering a document

**Use the DOM, not a canvas.** Text stays selectable, accessible, and laid out by the browser.

| Concern | How |
|---|---|
| The unit | `--u: calc(100vw / 440)` on the stage. Every size is `calc(var(--u) * n)`. Desktop and tablets centre a 440-wide stage (`01` §14) |
| Flow pages | A flex column: padding, a 16u gap, blocks in order. This is what browsers do natively; page height is whatever the browser measures (`ResizeObserver`), after fonts load |
| Canvas pages | Absolutely positioned objects: `left`/`top` at the object's centre, `transform: translate(-50%,-50%) rotate() scale()`, fixed width. Height from the objects' measured boxes, then `02` §4 |
| Fonts | The same five families as the iPhone, self-hosted WOFF2, preloaded for the fonts a lesson uses, `font-display: block` in the viewer, `font-synthesis: none`. Measure only after `document.fonts.ready` |
| Text settings | `-webkit-text-size-adjust: 100%`, kerning on, no automatic hyphenation, plain `text-wrap` so line breaks are predictable |
| Marks and highlights | Offsets are UTF-16, which is what JavaScript strings use. Split each block's text into spans once, when the document loads |
| Backgrounds | A separate layer per page (`02` §5): colour, blob gradients as CSS radial gradients, image with `object-position` from `focal`, wash. The lesson backdrop is one fixed layer behind the stack |
| Images | Request the variant nearest the device width; show `background.color` until loaded; decode off the main thread (`decoding="async"`); preload the next page's image |
| Text columns | Short pages keep text clear of the rail; long pages may run under it (`06` M14). An authoring guide, not a renderer rule |
| Unknown kinds | Decode the envelope first, then the content; anything unknown draws the fallback page (`02` §9). The web app is always current, so this mostly protects against bad data |

Typography metrics must be defined once for both platforms (`07` S11) before the first renderer is
written.

## 5. The stage on a phone browser

`01` §12 chose a hand-built pager over CSS scroll snapping, and the native engine proves the model.
The browser adds its own problems.

| Problem | Handling |
|---|---|
| Browser bars change the height | Size the stage with `100dvh`, read it once per orientation, and ignore changes while a finger is down. Lay pages out against the small viewport so nothing sits under a bar |
| Pull-to-refresh, rubber-banding, pinch | `overscroll-behavior: none` on the root, `touch-action: none` on the stage, a non-scrolling `body` |
| Safari's edge swipe goes back | It can't be disabled. Opening a lesson pushes a history entry, so the swipe closes the lesson instead of leaving the app |
| Notch and home indicator | `viewport-fit=cover` and `env(safe-area-inset-*)` for chrome, rail and pinned actions |
| Keyboard on a write page | Track `visualViewport`, pause the pager while a field has focus (`02` §8), keep the field above the keyboard |
| Touch input | Pointer events on the stage with pointer capture; velocity by least squares over the last 100 ms (`01` §12). Controls stop propagation on `pointerdown` |
| Frame rate | Safari runs `requestAnimationFrame` at 60 Hz. The engine takes real elapsed time per tick, so it's correct at any rate |
| Text selection and callouts | Off on the stage (`user-select: none`, no touch callout); on inside the write field and sheets |
| Lost context | iOS drops background tabs under memory pressure. Keep the current page and inner offsets in `sessionStorage` and restore on reload |
| Android | Chrome on a mid-range phone is the performance floor, not the iPhone. Test there from the first week. Supported: iOS Safari and Android Chrome, the last two major versions *(default)* |

**Engine changes ruled:** elastic ends (R6) and one rail-visibility rule (`06` C1). Each is a change to
the shared vectors first, then to both engines. No page ever holds the member back (R5).

## 6. Media

| Concern | How |
|---|---|
| Uploaded video | Cloudflare Stream HLS in a plain `<video playsinline>` with our own controls. Safari plays HLS natively; load hls.js only where it's missing. Not Stream's iframe player, which can't be styled to `01` §9 |
| Preparing | Active page plays; neighbours hold a poster and `preload="metadata"`. Release the source of pages more than one away: phones limit concurrent decoders |
| Sound | Browsers allow sound only after a tap in the same page. Opening a lesson by tapping its card counts. A cold load from an SMS link doesn't, so the first video starts muted with a clear unmute control (`01` §12) |
| Captions | WebVTT from `transcriptSegments` (`07` S8) on a hidden `<track>`; draw cues ourselves from cue-change events so they match `01` §9. Off by default; the choice is kept on the device |
| Loading | Dimmed poster and spinner from the midline crossing; no crossfade (`08` T7) |
| YouTube | The IFrame Player API on the no-cookie host, inline, no autoplay, paused at the midline, navigation off the embed blocked (youtube-activity D14, D20) |
| Progress | Report `watchedSeconds` every 10 s and on pause, through the queued progress write (§8) |

## 7. Libraries

| Use | Choice | Why, and what was passed over |
|---|---|---|
| Build | Vite, React, TypeScript | Static output served by a small container on Railway (R3). A server-rendering framework adds a server process for no gain here |
| State | MobX with `mobx-react-lite` | Owner ruling 2. Keep frame values out of it |
| Schema | Zod, shared | Already the server's validator |
| Data | A small typed fetch client in the stores | One lesson payload and one progress write don't need a query library. Add one if the member area grows |
| Pager and gestures | Hand-written, `viewer-core` | It is the product, and it must match the Swift engine vector for vector. Carousel and gesture libraries can't hold ownership across a reversal (`01` §12) |
| Entrances, sheets, menus | CSS and the Web Animations API; **Motion** for springs and sequencing where CSS gets awkward | Runs on the compositor. Import only its small `animate` entry, not the full component layer |
| Particles | One small hand-written canvas | 40 dots for 1.4 s don't justify a confetti package |
| Checkmark and badges | Inline SVG with stroke animation | No Lottie or Rive runtime until a designer needs one |
| Video | `<video>` plus hls.js, loaded on demand | Player frameworks bring their own UI |
| Text measurement | The browser, via `ResizeObserver` | A pure-JavaScript text layout library (for example `pretext`) is worth a trial only if measuring before paint becomes a bottleneck |
| Offline shell | A service worker through Vite's PWA plugin | Caches the app shell and fonts, so a second visit opens instantly on a weak signal |
| Component workbench | Storybook or Ladle | One story per kind and per fixture document |
| Tests | Vitest for the engine vectors and schema; Playwright with phone emulation for flows; the repo's `capture` tool for screenshots | `capture` already runs Playwright against the client |
| Monitoring | An error reporter and Web Vitals reporting | Members are on unknown phones and networks; without field data, problems stay invisible |

Deliberately not used: a CSS-in-JS runtime (style recalculation on the frame path), a UI kit (the
viewer has six controls), virtual-list libraries (the stack mounts three pages), smooth-scroll
libraries (they fight the engine), and CSS scroll-driven animations for the pager (the stack moves by
transform, so there is no scroll position to drive them; set a CSS variable per frame instead).

## 8. Performance

Targets *(default)*, measured on a mid-range Android phone on a 4G profile:

| Measure | Target |
|---|---|
| Lesson link to first page readable | Under 2.0 s |
| JavaScript to open a lesson, compressed | Under 150 KB; video and YouTube code loads on demand |
| Dragging and settling | 60 frames a second, no frame over 20 ms |
| Lesson payload | One request; under 100 KB compressed for a typical lesson |

How:

- **One request opens a lesson** (`07` S1): activities, media, progress and the next lesson together.
- **Only transforms and opacity change per frame.** `will-change: transform` on mounted pages while
  moving, removed at rest.
- **Isolate pages.** `contain: layout paint style` on each page so a neighbour's layout never
  invalidates the active one.
- **Mount three pages.** Measure a page's height once after fonts load, and again only if its width
  changes.
- **Don't re-render while moving.** No store writes inside the frame loop.
- **Blur is expensive.** The chrome's glass is one small static blur. Don't blur behind sheets on
  Android if frames drop; a plain dim reads the same.
- **Writes can wait.** Progress and answers go into a small queue in `localStorage`, sent in order and
  retried with backoff; the write is idempotent (`07` S2). A member in a car park with one bar still
  finishes the lesson.
- **Preload one step ahead:** the next page's image and poster, the fonts the lesson names.

## 9. What else the member build needs

The viewer is the centre of the member experience, not all of it.

| Area | Note |
|---|---|
| Scope | Ruled (R9): the lesson experience only. Sign-in, group home, study home, join and lesson summary wait for the member experience to be designed |
| SMS links | `/join/study/{code}` reaches removed endpoints today. Left as it is (R9); repointing it belongs to the member experience work |
| Sign-in | Phone verification exists on the API, and the lesson app uses that member session. It builds no sign-in screen (R9); a signed-out visit shows a plain "sign in to continue" state. The new service's host joins the CORS list |
| Home feedback | Streak badges and finished cards (`06` M6) belong to the member home |
| Leaders' view of answers | Poll summaries and write responses already have leader endpoints; progress starts filling analytics once S2 writes it |
| Fixtures | A member-viewer fixture lesson covering every kind, long and short pages, an action of each kind and an unknown kind. Fixtures seed only what is built (standing rule) |
| Accessibility | Screen-reader order and page announcements (`01` §12); Reduce Motion (`08`); and text size: sizes scale with screen width, so the phone's text-size setting has no effect. `02` §4 defers a reader view; decide whether the first release needs it |
| Errors | No connection on open, a lesson that isn't available yet, a lesson removed by sync, a video that fails, a session that expired mid-lesson |
| A lesson that changes while open | The payload is read once per open; a new version appears next time. Pinning protects finished lessons |
| Feel check | `01` §13: the web and native builds on one phone with the same fixture, recorded at 60 fps, settles within 50 ms of each other |

## 10. Suggested order

Each step gives something a person can use.

1. **Server:** member read endpoint, progress write, preview token (`07` S1, S2). Documents brought up
   to date (R1).
2. **Web viewer, read-only:** engine, stack, rail, chrome, text and Bible pages, video. Reachable by
   preview token. *A leader can preview a lesson on their phone as members will see it.*
3. **iPhone:** the web view host and Preview entries. *Preview ships to leaders.*
4. **Member's side of a lesson:** the member read endpoint, progress, poll and write answers,
   completion. *A signed-in member takes a lesson for real.* No sign-in screen and no links yet (R9).
5. **Polish:** Tier 1 motion complete, then lesson backdrop and entrances (`08`).
6. **Richer content:** text flow and its new blocks (`07` S3).

[^1]: `iphone/MakeReady/UI2/Containers/Calendar/CalendarLessonMenu.swift:112-117`
