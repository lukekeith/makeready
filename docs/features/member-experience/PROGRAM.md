# member-experience — program
> tier: program · no ticket · the member rebuild specified by `docs/features/activity-viewer/`

## Overview

Members can't take a lesson today: the Vue lesson player calls endpoints that were removed at the 2.0
cutover, and nothing on the new model lets a member read a lesson or records that they finished one.
This program builds the **member lesson experience** fresh, as a new React app in this repo with a new
architecture: the full-screen stitched lesson viewer and everything a member does inside a lesson. It
is the core the new member experience will later be built around. It also gives leaders a preview
inside the iPhone app that is the member viewer itself, so what they check is what members get.

**The rest of the member experience isn't designed yet and is not part of this program.** The existing
Laravel + Vue member app is not touched, linked to or handed off from: nothing in it will survive, so
no work goes into it. Until the member experience is designed, the only way into the new lesson is the
leader preview and a direct address; sign-in, home, join and SMS links come with that later work.

It is cut into three children. **member-preview** builds the viewer and puts it in front of leaders.
**member-lesson** adds the member's side of a lesson: reading it as a member, progress, answers and
completion. **lesson-richness** adds what makes a lesson feel designed: a lesson backdrop, entrances
and article-style text pages.

The reference is `docs/features/activity-viewer/`: `01` (experience), `02` (document) and `05` (data
model) are normative, `06` is the evidence from five recordings, `07` lists the server holes each
child closes, `08` is motion, `09` is the build. Brainstorm record:
`.builder/member-experience/brainstorm.md`.

## Children

| # | Feature (folder) | Size | Apps | One line | Depends on |
|---|---|---|---|---|---|
| 1 | member-preview | lg | server+web+iphone | A leader taps Preview lesson (eye) in a lesson's chevron menu and plays any lesson they manage, drafts included, exactly as members will see it in a browser: the stack, rail, chrome, text, Bible, video, YouTube, poll and write pages, with nothing saved | — |
| 2 | member-lesson | lg | server+web | A signed-in member opening a lesson's address takes the lesson for real: their progress is kept, their poll and write answers are saved, and they finish on a completion page showing their streak and the next lesson | 1 |
| 3 | lesson-richness | lg | server+web+iphone | A leader gives a lesson one backdrop behind all its pages, picks how text arrives, and writes article-style text pages with images, lists, rules and buttons; the viewer plays all of it | 1 |

Order: member-preview first, because it produces the lesson payload both later children read and the
viewer they draw in. member-lesson and lesson-richness both build on it and don't depend on each other.

**What child 2 can't give yet:** it has no sign-in screen and nothing links to it (P1). It uses the
API's existing member session, so it can be exercised on local and staging with a fixture member, and
members reach it only once the member experience provides sign-in and links.

## Shared decisions

R-numbers are the owner's rulings in `docs/features/activity-viewer/README.md`.

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| P1 | Scope (R9, re-ruled) | The lesson experience only, built fresh as a new app that will be the core of the new member experience. The existing web app leaves the repo altogether (`repo-reorg`: `client/` moves to `~/www/makeready-legacy/` for reference) and the deployed `app.makeready.org` stays up, frozen. No link, no hand-off and no sign-in screen bridge to it. Rejected: the whole member area now (it isn't designed); a hand-off from the Vue app; a minimal sign-in screen in the new app. **Leaders' desktop preview excepted, 2026-12-16** (`desktop-preview` D3–D5): leaders sign in with Google on the viewer's origin to open a lesson's desktop link; members still have no sign-in. **Superseded in part 2026-12-18** (`web-app-hosting` D5): the public marketing pages survive as they are, served by the new Web service, and switching `app.makeready.org` is in scope there; the legacy app keeps its functional and signed-in pages behind the shared domain | Luke 2026-12-12, 2026-12-11 (supersedes "whole member area, lesson first" of the same day); desktop-preview exception Luke 2026-12-16; web-app-hosting 2026-12-18 |
| P2 | Hosting (R3, re-ruled) | The member app is **not deployed anywhere** during this program. It runs locally until the whole member experience is done, and then replaces what `app.makeready.org` and `staging.app.makeready.org` serve. No temporary host, no new Railway service, no production CORS change. Locally it calls the API directly with the member session cookie. Rejected: its own Railway service on a temporary host; React inside the Laravel container; Laravel serving and proxying; a static Cloudflare host; token sign-in. **Superseded for Preview only, 2026-12-16** (`preview-hosting` D1): the API serves the leader preview's viewer from its own origin on staging and production (`<api host>/preview/:token`), built into the API image; the rest of the member app is still not deployed. **Superseded 2026-12-18** (`web-app-hosting` D4): the new web app deploys now as its own Railway service on `app.makeready.org` and `staging.app.makeready.org`, sharing the domain with the legacy app | Luke 2026-12-12 (supersedes "new service, switch at end" of 2026-12-11); Preview carve-out Luke 2026-12-16; web-app-hosting 2026-12-18 |
| P3 | Leader preview (R7) | "Preview lesson" shows the member web viewer in a `WKWebView` through a short-lived, read-only preview token. Until the member app launches, the web viewer exists only locally, so both Preview rows open the web viewer when the iPhone app's environment is Local and the native viewer on Staging and Production; at launch each released environment switches with one setting (2026-12-12). The native viewer is frozen: its Swift engine and the shared vectors stay maintained, its pages aren't extended. Rejected: removing it; keeping both renderers in step. **Released-build rule superseded 2026-12-16** (`preview-hosting` D3, D14): both Preview rows always open the web viewer, on Local, Staging and Production, and the native viewer is deleted from the next iPhone build (released builds keep theirs) | Luke 2026-12-11; released-build rule Luke 2026-12-12, superseded Luke 2026-12-16 |
| P16 | Where Preview lives on the iPhone | The lesson's chevron action menu on the program home gains **Preview lesson** with the eye glyph, first in the menu (Preview lesson · Add activity · Edit lesson · Delete lesson); it previews that lesson's current draft. The calendar's lesson menu keeps its existing "Preview lesson" eye row, now opening the same web viewer. No other entry points. Rejected: a Preview entry on every editing screen | Luke 2026-12-11 ("on the chevron action menu for the lesson with an eye icon"); position in the menu and the calendar row assumed at spec |
| P4 | One payload | The preview and the member read return the same shape (`07` S1); preview adds `preview: true` and the server refuses every write on a preview token. Frozen when child 1's server phase verifies | (assumed at spec) 2026-12-11 |
| P5 | The engine | `01` §4–§8 ported to plain TypeScript in a package that imports neither React nor MobX, passing `viewer-engine-vectors.json`. Long pages bounce at their ends on both platforms (R6): the vectors change first, then the Swift and TypeScript engines, in child 1. Rejected: bounce on web only; no bounce. **The Swift engine is deleted 2026-12-16** (`preview-hosting` D14): the vectors drive the TypeScript engine only | Luke 2026-12-11; Swift half lapsed Luke 2026-12-16 |
| P6 | Short browsers (R2) | A canvas page that fits the 956-unit canvas but not the browser scales down as a whole; a flow page takes the viewport as its minimum height and never scales (`02` §4, §3a). Rejected: anchor bands; letting it scroll | Luke 2026-12-11 |
| P7 | Completion and streak (R4) | Completion per `05` §8. A streak is the number of consecutive scheduled lessons completed, counted back from the latest one due; a late finish repairs it. Rejected: days in a row; no streak | Luke 2026-12-11 (completion table assumed) |
| P8 | Required answers (R5) | `responseRequired` never blocks the pager; an unanswered required page keeps the lesson incomplete and is flagged on the completion page. Rejected: blocking forward; a soft nudge | Luke 2026-12-11 |
| P9 | Not in the first release (R8) | No Save, Follow or public share link. The ⋯ menu holds only Captions | Luke 2026-12-11 |
| P10 | Text flow (R10) | `text` pages may be flow or canvas; flow gains image, divider, quote, action and badge blocks and lists (`02` §3a). Child 3 | Luke 2026-12-11 |
| P11 | Lesson backdrop (R11) | `LessonVersion.presentation` carries one background for the lesson; activities opt in with `background.inherit` (`05` §8). Child 3. Narration is out | Luke 2026-12-11 |
| P12 | Stack | React + MobX (owner ruling 2026-11-06), TypeScript, Vite, DOM-rendered. The document's Zod schema moves to a package shared by the server and the member app | (assumed at spec) 2026-12-11 |
| P13 | The web app's home | The React app lives at `packages/web`, beside `packages/server` and `packages/iphone`, with shared code (the viewer engine, the document schema) as further folders under `packages/`. `.claude/builder.md` gains an `apps:` row for it with its gate commands in child 1, before its first phase is gated. Depends on `repo-reorg` | Luke 2026-12-12 (supersedes `member/`, assumed at spec 2026-12-11) |
| P14 | Walks never play audio | No agent walk, test or capture plays sound; the preview page takes a muted flag for them, and video with sound is owed to the owner's phone | owner 2026-11-24 |
| P15 | Browsers | iOS Safari and Android Chrome, the last two major versions; a mid-range Android phone is the performance floor. Wider screens centre a 440-wide stage | (assumed at spec) 2026-12-11 |

## Out of scope

- **The rest of the member experience**: sign-in, home, groups, studies, join, SMS links, lesson
  history. Not designed yet.
- Anything in the legacy web app (moved out of the repo by `repo-reorg`), including links or hand-offs into the new app.
- ~~Switching `app.makeready.org` to the new service.~~ Moved into scope by `web-app-hosting` (2026-12-18).
- Members in the native iPhone app.
- Narration audio and text that follows it.
- Save, Follow, a public share link, and a prayer list (`07` S6, S12).
- A reader view for large text sizes (`02` §4).
