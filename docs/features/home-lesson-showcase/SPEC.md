# home-lesson-showcase — spec
> md · no ticket

## Idea

**Why.** The public home page on `app.makeready.org` still shows screenshots of the old app. Once
web-app-hosting ports the site and lesson-cleanup themes the lessons, the home page can show what
MakeReady looks like now: themed lesson pages, and a real lesson a visitor can walk through as they
scroll.

**What success looks like.**
- **The five screenshot slots.** They are the hero's three tilted phones and the split section's two
  framed phones. They show:
  - three lesson pages in three different themes;
  - your program home with its themed lessons;
  - the Lesson theme sheet.

  The layout is exactly as today.
- **A new section after the split section, at 900px and wider.** A real lesson sits in a phone frame
  on the left and stays in place while the visitor scrolls. On the right, one short explanation per
  page scrolls past, and each time a new one comes into view the phone moves on to that page.
- **On a phone,** the lesson stays at the top and the explanations scroll beneath it.
- **It looks like it was always part of the site:** same type, colours, spacing and motion feel.

**In your words.**
- "update the screenshots on the home page with the new design. Preferably with more activity examples with some of our beautiful themes." → D1, D2, D3
- "a sticky section … the left column is a real lesson preview and the right side is explaining each step. As the user scrolls it continues to the next activity" → D4, D5, D6
- "Make sure this is perfectly in line with the design aesthetic." → D7

**The concept.** Everything the section shows comes from a **snapshot**: the exact JSON the lesson
viewer loads (`GET /api/preview/:token`), exported from Production once and committed to the site. It
is drawn by the viewer's own page components, so it is a real lesson rendered by the real renderer,
and no public endpoint is opened. The hero pictures are rendered from snapshots by the same components
at today's pixel size. The two app pictures are yours, from your phone.

```mermaid
flowchart LR
  P[(Production lessons, after lesson-cleanup)] -- "preview-token + GET /api/preview (API key, a session step)" --> S[site/showcase/*.json]
  S --> R[viewer page components]
  R --> H[hero PNGs, 1320×2868]
  R --> X[sticky lesson section]
  Y[your two phone screenshots] --> F[split-section PNGs]
```

**How it fits today.**
- **The home page.** It is ported identically by web-app-hosting (its D10) to `packages/web/site/`.
  Its order[^1]:
  1. the hero, with 3 raw tilted images (`perspective(900px) rotateY(-22deg) rotateX(4deg)`, radius
     1rem);
  2. the Create/Enroll/Connect band;
  3. the split section, with 2 `IphoneShot` bezels at aspect 440/916;
  4. the six feature cards;
  5. the CTA;
  6. the FAQ.
- **The site's look.**[^2]
  - Inter, white text at 94% (body copy at 72%).
  - Brand purple #6C47FF, eyebrow #A994FF, uppercase with .18em tracking.
  - A dark gradient with a 72px grid.
  - Breakpoints at 900px and 620px.
  - Only CSS transitions (180ms), and no scroll-driven section anywhere.
- **The viewer.** `packages/web/src/render/` draws every page kind (cover, text, Bible, video,
  YouTube, poll, write) from the viewer payload[^3].
- **The snapshot's source.** With the API key, `POST /api/lessons/:id/preview-token` and
  `GET /api/preview/:token` return a lesson's full payload (used 2026-12-18 for the blank-page
  investigation).

**Approaches considered.**
- **Chosen: a committed snapshot drawn by the viewer components** (D4). It is real rendering, fast,
  and opens no endpoint.
- Rejected: loading the lesson live from a new public endpoint. That would expose organisation
  content without sign-in.
- Rejected: a video recording of a lesson. It's heavy, can't follow the scroll, and goes stale.
- Rejected: hand-made mockups. They aren't real, which is the owner's whole point.

[^1]: ~/www/makeready-legacy/resources/views/pages/marketing/home.blade.php · resources/css/pages/marketing.scss:962-1030 · public/screenshots/hero/*.png
[^2]: legacy marketing.scss:1-36,457-475,493-530,603,1054,1120
[^3]: packages/web/src/render/{CoverPage,TextPage,BiblePage,VideoPage,YouTubePage,PollPage,WritePage}.tsx · packages/document/src/preview-payload.ts:79

## Apps

| App | In scope | What changes | Section |
|---|---|---|---|
| web | ✅ | The ported home page gains the showcase section (a React island), new hero and split PNGs, the snapshot export and the screenshot render scripts | §web |
| server | ⬜ | No change. The export uses the existing preview-token and preview endpoints with the API key; nothing new is served publicly | — |
| iphone | ⬜ | No change. The two app screenshots are taken on the owner's phone (D3) | — |

**Sequencing:**
1. Built after web-app-hosting has merged, because the site it edits arrives there.
2. The finishing step (D9) runs after the owner's lesson-cleanup run, because the snapshots need
   themed Production lessons.

**Backward compatibility:** none affected. No API, app or data change.

**Blast radius:** the public home page only. Until the finishing step commits a snapshot, the page
stays exactly as ported (D8).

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
| D1 | The five screenshot slots | Same five slots, same layout, markup and CSS; only the image files change, at today's sizes (1320×2868 PNG). Hero, left to right: a **cover**, a **text or Bible** page and a **poll or write** page, each from a different lesson theme. Split: left the program home with themed lessons, right the Lesson theme sheet. Rejected: more slots (changes the layout the owner wants kept) | Luke 2026-12-18 |
| D2 | The hero pictures | Rendered by `npm run site:shots` from committed snapshots (D4): each named page drawn at 440×956 by the viewer component for its kind at device scale 3, written over the hero file in `site/public/screenshots/hero/`. No phone chrome or rail is drawn (the hero shows raw tilted pages, as today). Rejected: phone screenshots for these (the viewer renders the member's view exactly) | (assumed at spec) 2026-12-18 |
| D3 | The two app pictures | The owner takes two screenshots on their phone after the lesson-cleanup run (program home with themed lessons; the Lesson theme sheet). They are scaled to 1320×2868 if needed and replace `create-program.png` and `program-with-lessons.png`'s slots, framed by the existing `IphoneShot` bezel. Rejected: d2m renders from fixtures (sample names on the public site) | Luke 2026-12-18 |
| D4 | Where the section's lesson comes from | A snapshot committed at `site/showcase/lesson.json`: the exact `GET /api/preview/:token` payload (`ClientPreviewPayload`) of one Production lesson, plus the media it names copied into `site/public/showcase/` with URLs rewritten to them. Drawn by the viewer's page components. No public endpoint, no live fetch. Rejected: live from a new public endpoint (exposes organisation content) | Luke 2026-12-18 |
| D5 | The section on wide screens (≥ 900px) | Two columns in the site's content width. **Left:** the `IphoneShot` bezel holding the current page at 440×956 scaled to fit, `position: sticky`, vertically centred. **Right:** one step block per page of the lesson, in lesson order, each at least 70vh tall, holding the site's eyebrow (step number and page kind), an H3 in the site's heading style, and one or two sentences in body copy. An `IntersectionObserver` makes the step whose block crosses the viewport's middle the current one, and the left page changes to it. Rejected: scroll-jacking or snapping (fights the visitor's own scroll) | Luke 2026-12-18 (brief) · layout assumed at spec |
| D6 | The page change | The incoming page slides up over the outgoing one in 400ms with the site's ease (the viewer's own paging direction). `prefers-reduced-motion` swaps instantly. The page is display-only: no taps, no typing, no swipes. A video page shows its poster still and a YouTube page its card; nothing plays and nothing loads from YouTube. Rejected: interactive pages (a visitor would take the lesson instead of reading it; playback would make sound) | (assumed at spec) 2026-12-18 |
| D7 | In the site's aesthetic | Only the site's existing values: Inter, white 94% / 72% text, eyebrow #A994FF uppercase with .18em tracking, the existing H2/H3 scale, 8px radii, the IphoneShot bezel, the 900px and 620px breakpoints. No new colour, font or shadow. A test asserts the section's stylesheet introduces no colour, font-family or font-size outside that list. Rejected: a new visual language for the section (the owner asked for it to match the site exactly) | Luke 2026-12-18 (brief) · the list assumed at spec |
| D8 | Below 900px, without JavaScript, and before the finishing step | Below 900px the columns stack: the bezel is sticky at the top at 56% of the viewport height, and the steps scroll beneath it with the same change. Without JavaScript the section shows the steps with the lesson's first page. With no `site/showcase/lesson.json` committed, the section is not rendered at all and the home page is byte-identical to the port. Rejected: hiding the section on phones (most visitors arrive from SMS links on a phone) | (assumed at brainstorm) 2026-12-18 |
| D9 | The finishing step | After the owner's lesson-cleanup run, in a session: (1) the owner picks the showcase lesson (recommended: a Foundations lesson with a cover, text, Bible, video or YouTube, poll and write page) and the three hero pages, from three different themes; (2) the session runs `npm run showcase:snapshot -- --lesson <id>` and `npm run site:shots -- --cover <lesson>:<n> --reading <lesson>:<n> --response <lesson>:<n>` with `MAKEREADY_API_KEY` set in the shell for that command only; (3) the owner sends the two phone screenshots; (4) the assets and snapshot are committed, reviewed by the owner on staging, then promoted. The key is never written to a file. Rejected: an agent picking the content (it is the public face of the product) | (assumed at spec) 2026-12-18 |
| D10 | Where it sits and its words | Between the split section and the feature cards. Its heading, intro and each step's eyebrow, heading and body live in `site/content/home.yaml` under `showcase:`, drafted in the site's voice per page kind and matched to the snapshot's pages by order. The owner approves the words at the walk. Rejected: words hardcoded in the component (copy edits would need code changes) | (assumed at brainstorm) 2026-12-18 |

## Contract

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| C1 The showcase snapshot `site/showcase/lesson.json` | web (`showcase:snapshot`, from the existing `GET /api/preview/:token`) | web (the showcase section, `site:shots`) | API key, at export only | `--lesson <id>` | a `ClientPreviewPayload` validated by `previewPayloadClientSchema`, media URLs rewritten to `/showcase/<file>` | export fails, nothing written, on a non-200, a schema failure or a missing media file |
| C2 `showcase:` in `site/content/home.yaml` | web (owner copy) | web (the showcase section) | — | — | `{ eyebrow, title, intro, steps: [{ kind, heading, body }] }`, steps in lesson page order | a build check fails when the number of steps differs from the snapshot's pages |

## Schema & API changes

No schema change (established 2026-12-18). No API change: the export reads existing endpoints.

**Data plan:** none. The snapshot and media are committed files.

## web

- **`site/templates/pages/home.njk`:** one include between the split section and the feature cards,
  `{% if showcase %}{% include "components/showcase.njk" %}{% endif %}`. The include renders the
  no-JS markup (D8) and mounts the island.
- **`site/islands/showcase/`:**
  - `Showcase.tsx`: the scroll-driven component (D5, D6, D8). It uses the viewer's page components in a
    display-only wrapper (`pointer-events: none`; video and YouTube in their still states).
  - `showcase.css`: the site's values only (D7).
  - The island is a separate Vite entry, emitted under `/site/` and loaded only on `/`.
- **`scripts/showcase-snapshot.mjs`:** D9 step 2.
  - It gets a preview token with the API key, then fetches the payload.
  - It validates the payload with `previewPayloadClientSchema`.
  - It downloads every media URL the payload names into `site/public/showcase/`, rewrites the URLs,
    and writes `site/showcase/lesson.json`.
- **`scripts/site-shots.mjs`:** renders the three D2 pages headlessly (Playwright, 440×956 at scale 3)
  from snapshots exported the same way, and writes the hero PNGs.
- **Server:** `server/render.ts` passes `showcase` (the snapshot plus the YAML block) only for `/`, when
  the file exists.
- **Tests:**
  - the section is absent and the home page is byte-identical without a snapshot (D8);
  - with a fixture snapshot, the right step is current at three scroll positions (Playwright), the
    page changes, and reduced motion swaps instantly;
  - nothing plays, and no request goes to youtube.com;
  - the stacked layout below 900px;
  - the D7 stylesheet check;
  - the C2 step-count check;
  - the snapshot script refuses an invalid payload;
  - web-app-hosting's identity test still passes for every other page.

## Testing

- **web:** the tests above, plus the existing suites.
- **The walk** (local, with a fixture snapshot):
  1. `[risk]` scroll the home page at 1440 wide. The phone stays put, and each step brings its page in.
  2. Scroll at 390 wide. The phone sits at the top and the steps change it.
  3. With reduced motion on, pages swap without sliding.
  4. With JavaScript off, the steps show beside the first page.
  5. Every other part of the home page matches the port.
- **Human verification script** (staging, after D9):
  1. Read every step's words.
  2. Scroll slowly and quickly, on a laptop and on a phone.
  3. Check that the hero and split pictures are the ones picked.
  4. Compare the rest of the page with production.

## Out of scope

- Any other page of the site.
- Changes to the hero or split layout.
- More than one showcase lesson, or the visitor choosing one.
- A live or interactive lesson.
- A video of the app.

## Findings & risks

| # | Finding | Resolution |
|---|---|---|
| F1 | The section ships inert until the finishing step (D8, D9), so merging it changes nothing a visitor sees | Intended: the page stays identical until the owner's content is in |
| F2 | The snapshot's media are copied images. A later edit to the lesson does not change the site | Accepted: re-run D9 step 2 to refresh |
| F3 | The viewer's page components were written for a 440×956 stage, so a scaled stage must not reflow text | build-time risk: settled in the island task by scaling the whole stage with a CSS transform, never by resizing it, as the viewer already does for short browsers (member-experience P6) |
