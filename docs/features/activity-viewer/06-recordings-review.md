# 06 — Review of all five recordings

Written 2026-12-11, before the member rebuild kicks off. Every recording in
`~/MakeReady/member lesson/` was gone through frame by frame and compared with `01`, `02` and `04`.
This file records what the recordings show that those documents miss or get wrong. The owner ruled on
it the same day (`README.md`, R1–R11), and `01`, `02` and `05` have been amended to match; the
"proposed amendment" column below is what was applied.

Labels are the same as `README.md`: **measured** (computed from pixels), **observed** (read from
frames), **inferred**. The finger is never visible in any recording.

## 1. The recordings

| Short name | File | Length | Shows | Analysed before? |
|---|---|---|---|---|
| **Viewer** | `Activity viewer.MP4` | 70.4 s | Guided Scripture, 8 pages, then the next lesson opening | Yes: the source of `01`, `02`, `04`. Re-checked here |
| **Lesson** | `Bible app daily lesson.MP4` | 70.5 s | Entry from Verse of the Day, Guided Scripture, 8 pages, video controls and the ⋯ menu | No |
| **Daily** | `Bible App daily.MP4` | 47.3 s | Verse of the Day story, Guided Scripture (7 pages), Guided Prayer (5 pages), with the Today feed between them | No |
| **Prayer** | `ScreenRecording_08-09-2026 16-42-49_1.mov` | 27.2 s | Guided Prayer, 6 pages over one backdrop | Yes: `docs/features/activities/01`, `05`. Re-checked here |
| **Scripture** | `ScreenRecording_08-09-2026 17-29-32_1.MP4` | 22.1 s | Guided Scripture, 7 pages | Yes: same documents. Re-checked here |

The reference app has **two lesson styles**, and `01`/`02` describe only the first:

| | Guided Scripture style | Guided Prayer style |
|---|---|---|
| Page backgrounds | Each page owns an opaque background; a hard edge between pages | Pages are transparent over **one lesson-wide backdrop** that never moves with the pages |
| Arriving content | Fully drawn while the page travels in | Choreographed: fades, slides, a growing rule, character reveal |
| Last page | Completion: streak, up next, swipe hint | An ordinary "Closing" page with a drawn checkmark |
| Top-right | Share, ⋯, or nothing | A speaker (narration) on every page |

Stills for everything below are in `assets/review/`, named `<recording>-t<seconds>-<what>.jpg`.

## 2. Where `01` is wrong

Each row was measured in at least the recordings named.

| # | `01` says | The recordings show | Proposed amendment |
|---|---|---|---|
| C1 | §8: on pages with no playing media the rail is "always visible (measured: 2.2 s and 2.5 s at rest, no fade)" | The rail fades out about 1.5 s after the last movement on **every** page, over about 0.3 s, and returns in about 0.1 s on movement. The two rests `01` cites both end in a fade (Viewer 61.4 s and 64.8 s). Also Daily 20.0 s, Lesson 69.5 s, Scripture 21.3 s, and every Prayer page | One visibility rule for all pages: hide 1.5 s after the last pager or inner movement |
| C2 | §8 | After an action sheet closes the rail stays hidden until the pager next moves (Lesson 60.5–63.2 s, Scripture 18.6–19.2 s) | Add to §8. The sheet hides the rail as well as the chrome |
| C3 | §5: "Hitting the limit in momentum stops without bounce *(default)*" | Momentum overshoots the end of a long page and springs back. Viewer: 6 pt and 17 pt, back in 0.25 s, **with the pinned pill moving too**. Lesson: 38–41 pt, back in about 0.4 s, and 20–24 pt at the top. The next page's edge shows during the overshoot; the pager never moves (four samples confirm the no-spill rule) | Replace the default with an elastic end: overshoot proportional to arrival speed, capped near 40 pt, critically damped return in 0.25–0.4 s. This changes `viewer-engine-vectors.json` on both platforms (ruled R6: yes) |
| C4 | §9: top-right is "share on text pages" | Some text pages have **no** top-right button ("Be Encouraged", "Share Your Faith" in Viewer, Lesson, Daily, Scripture). Narrated lessons show a speaker | §9 defers to `chrome.topAction`, which already has `none`; add `audio` (`07` S12) |
| C5 | §9: close and top-right are a "1 pt tinted stroke, transparent fill" | They are glass discs that lens what is beneath and take its colour: dark on dark pages, white with a dark glyph over a light hero image (Daily 9.65–10.58 s, about 0.9 s to change). Lesson shows a back chevron where the others show an X | Describe as a blurred, tinted disc whose tint follows the page. The glyph (X or chevron) is the host's choice |
| C6 | §9: scrim is black "fading to transparent over ≈140 pt" | About 55 % black held flat to about 55 pt, then easing to clear by about 150 pt (Viewer). Over a photo backdrop it is not a black gradient at all: the **content** fades (full at 130 pt, about 20 % at 50 pt) while the photo stays as bright (Prayer 1.55–2.0 s) | Two rules: a black scrim over opaque pages, an alpha mask on the content layer over a lesson backdrop |
| C7 | §10: pinned pill "≈30 pt above the safe bottom"; "last line ≈774 pt, pill top ≈846 pt" | The pill spans 857.3–905.7 pt (48.3 tall), which is 16 pt above the 34 pt inset. The last line's bottom is at 724.7 pt (Viewer 60.5 s) | Correct the numbers |
| C8 | §11: on open "content fades in over ≈0.5 s" | Background fades from black in about 0.45 s; all text fades together over about 1.2 s. The rise is an exponential ease-out, 95 % done in 0.23 s (Viewer 67.6–68.9 s) | Correct the numbers |
| C9 | §11: past the last page "pulled 158 pt"; the stack slides down | The pull was 216 pt and ended in a flick. Then the stack slides down, home shows for about 0.4 s with its tab bar, and **the "UP NEXT" lesson opens by itself** (Viewer 66.9–68.1 s). Other exits came from pulls of 75, 109 and 132 pt; a 90 pt pull released slowly did not exit | The swipe on completion means "next lesson", not "close". Keep 150 pt as the slow-release threshold; a flick always commits |
| C10 | §3: short content is vertically centred | Two of three short pages are centred (475 and 474 pt). The scripture block's centre is 519.8 pt, 42 pt low (Viewer 22.6 s). Guided Prayer pages are all **top-anchored** at 151 pt | No change to the rule; `verticalAnchor` and flow `verticalAlignment` already cover both. Noted so nobody "fixes" a top-anchored page |
| C11 | `02` §4: long content starts at `T = 107u` | Long pages start at 265 pt (heading) and 132 pt (hero image). `02` §7: inline action "24u below"; recorded 65 pt | These are authoring choices in the reference, not viewer rules. Keep `T` as the minimum; fix the inline gap default to 48u, which is what the flow layout already uses |
| C12 | `04` Source | The file is in `~/MakeReady/member lesson/` | Correct the path |

One sample that stays open: in Daily the video's glyph turned to play 50 ms **before** the page first
moved (9.267 s vs 9.317 s). `01` §7 pauses at the midline. A tap just before the swipe would explain
it, so §7 stands.

## 3. Missing from `01` and `02`

### Lesson level

| # | Behaviour | Evidence | Carried by |
|---|---|---|---|
| M1 | **Lesson-wide backdrop.** One image behind every page. It moves 0 pt while content travels 900 pt, and 0 pt during the end over-pull. On exit it leaves with the sheet | Prayer 1.55–2.42 s (measured, ratio 0.00); Daily 23–46 s | `07` S5 |
| M2 | **The backdrop moves on its own.** Features drift 1.5–3 pt/s the whole time (a video loop or an animated still; not determinable) | Daily, Guided Prayer | `07` S5, `08` |
| M3 | **Entry from a cover.** A swipe up on a full-screen cover brings the lesson up as a card with rounded top corners in 0.35 s. The card travels 1.03× the outgoing page, closing a 33 pt gap to 19 pt. Chrome stays fixed and re-tints | Lesson 0.62–0.97 s | `08` |
| M4 | **Loading on open.** For about 0.15 s the sheet is black with spinner, chrome and rail; controls arrive at +0.2 s, the first frame at +0.5 s | Scripture 0.72–1.25 s; Daily 7.13–7.65 s | `09` §6 |
| M5 | **Narration control.** A speaker button top right on every Guided Prayer page. It is never tapped, and both files' audio is silent, so its states and any audio sync are unknown | Prayer, Daily | `07` S12 |
| M6 | **Home feedback after finishing.** The lesson's card shows a filled teal "1" where it showed "0"; after Guided Prayer a glyph scales up over the card, the card collapses and the list closes up | Daily 22.5 s, 46.33–46.65 s | `09` §9 |

### Inside a page

| # | Behaviour | Evidence | Carried by |
|---|---|---|---|
| M7 | **Rich article.** One page holds an inline rounded image card, a serif heading, paragraphs, italic runs, a bulleted list with hanging indent, bold run-in labels, a short rule, a sub-heading, a block link with a trailing glyph, and a pinned pill. About 25 blocks whose positions depend on each other's wrapped height | Viewer 50–54 s | `07` S3 |
| M8 | **Quote block.** A vertical rule beside a verse and its citation; the rule's height follows the text | Prayer, Daily | `07` S3 |
| M9 | **Inline button in the text flow.** A small outlined, left-aligned "Add Prayer" pill between paragraphs | Prayer 5.3 s, Daily 30.1 s | `07` S3 |
| M10 | **Entrances.** Four kinds, listed in `08` §3, all time-based and started at about the midline crossing, not at the settle. Guided Scripture pages have none | Prayer, Daily | `07` S9, `08` |
| M11 | **Character reveal.** A constant 59–60 ms per character, each glyph fading in over about 0.1 s, wrapping fixed in advance. It is **not** word by word and shows no narration pacing, which corrects `activities/05` §4 | Prayer 9.45–24.12 s; Daily 35.2–41.9 s | `07` S9 |
| M12 | **Drawn checkmark.** Tick in about 0.27 s, then an arc that travels clockwise from about 1 o'clock and closes; about 1.1 s in all, no spring. Corrects `activities/05` §5 | Prayer 9.4–10.55 s; Daily 35.0–36.1 s | `07` S3 |
| M13 | **Heading fades as it scrolls.** The article title drops to about half brightness after 45–70 pt of scroll while body text at the same height stays bright | Scripture 5.9–6.3 s; Daily 10.7 s | `08` |
| M14 | **Three text columns.** Short pages keep text left of the rail (40–380 pt); long articles run under it (40–400, 24–416) | Viewer | Authoring guidance, `09` §4 |

### Video page

| # | Behaviour | Evidence |
|---|---|---|
| M15 | **⋯ menu.** A glass panel about 240 pt wide grows from the button in 170 ms: Share, Save, Captions ›. Captions expands in place to On / ✓ Off; siblings dim. A tapped row highlights for 100 ms and the panel shrinks back in 270 ms | Lesson 14.5–18.1 s |
| M16 | **Saved.** A near-black bar drops over the status bar and chrome with "✓ Saved" (in 100 ms, holds 1.6 s, out 70 ms). The menu row becomes "Remove from Saved" | Lesson 31.07–34.9 s |
| M17 | **Captions.** Off by default, switched on from the menu, and the choice carries to the next video. Cues change by hard cut | Lesson 21.0 s, 66.5 s; Viewer 2.6 s |
| M18 | **Follow.** The pill toggles to "Following" and back | Lesson 9.0–11.5 s |
| M19 | **Loading.** The poster shows dimmed with a spinner from the midline crossing for 0.3–0.4 s, then brightens. No crossfade | Lesson 65.97 s; Viewer 44.9 s |
| M20 | **Scrubbing** has no visual state: the bar and thumb keep their size and there is no preview | Viewer 2.4–4.6 s |
| M21 | **Share** opens the system share sheet with a public link to the item | Lesson 35.5 s |

### Completion

| # | Behaviour | Evidence |
|---|---|---|
| M22 | **Streak flip.** The pill arrives white with the old count and flips to teal with the new count in one step (≤ 67 ms) as the page settles | Lesson 67.75 s |
| M23 | **Particle burst.** 30–40 small teal dots leave the pill, spread about ±90 pt, fall about 120 pt and fade over 1.2–1.6 s. It starts while the page is still arriving | Lesson 67.82 s; Daily 18.25 s |
| M24 | **Hint bob.** "⌃ Swipe Up" moves 10 pt and back every 2.3–2.6 s | Viewer, Daily, Scripture (all measured) |
| M25 | **Up-next card.** Kind label, title or blurb, a 72 pt thumbnail with a glyph badge | Viewer, Lesson, Daily |

### Outside the lesson

The Verse of the Day **story** (Daily 0–6.75 s) is a single page: photo, eyebrow, reference, verse, and
a like / comment / share bar with counts. Its photo zooms slowly on its own (in 0.9 % over 2 s, then
out 3.8 %; measured) while the text stays still. It dismisses with a swipe up. MakeReady has no
equivalent surface; it's recorded here for the zoom, which `08` reuses.

## 4. What the recordings do not show

So nobody builds from a guess:

- **Parallax.** There is none in any recording. Every pair tracked moved together: hero image and
  heading (ratio 1.000 over 204 pt), wave header and text (1.00), video image and controls (1.00),
  story photo and verse (1.00). The only differential motion is the lesson backdrop, which doesn't
  move at all (ratio 0.00). `08` §1 explains what creates the sense of depth instead.
- A tap on the rail, on Follow's destination, on a link, on Start Plan, or on the video surface.
- A video reaching its end.
- The narration toggle's two states, or any text following audio.
- Tap-to-skip on a reveal, or a reveal replaying on re-entry.
- A page taller than the screen in the Guided Prayer style (so a backdrop behind inner scroll is unseen).
- Sticky or collapsing headers, carousels, inputs, polls, verse-level taps.
- Haptics and sound.

## 5. Corrections to `docs/features/activities/05`

That file is superseded where it differs. For the record, re-measured against the same two recordings
and against Daily:

| `05` says | Measured |
|---|---|
| Entrance starts after the page settles | It starts at about the midline crossing, during the settle |
| Fade + rise 12 px + scale 0.97→1, about 750 ms, the same on every page | Four different entrances (`08` §3). One scales 0.37→1 over 0.9 s; others slide 30 pt from the right over 0.6 s |
| Secondary group staggered 60 ms, buttons 200 ms later | Two sub-groups fading in place over 0.55–0.73 s, no button lag |
| Word by word, 130–260 ms per word, 35 % ghost text, layout reflows | Per character, about 60 ms each, no ghost, no reflow |
| Checkmark about 700 ms with a spring settle | About 1.1 s, a travelling arc, no spring |
| Rail "dims but does not fully disappear" | Fades to nothing after 1.5 s |
