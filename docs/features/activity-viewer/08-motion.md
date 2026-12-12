# 08 — Motion

What moves in the reference recordings, what MakeReady should take, and what each piece costs. Timings
come from `06`; anything marked *(default)* is a proposal that can be vetoed.

## 1. What creates the feel

The recordings contain **no parallax**: every image measured moves exactly with its text (`06` §4).
The sense of depth and polish comes from five other things.

1. **A still layer behind moving content.** In the Guided Prayer style the backdrop doesn't move while
   pages slide over it, and it drifts slowly on its own. This reads as parallax and costs far less.
2. **Content that arrives after its page.** Text fades, slides or types in once the page is active,
   in a set order.
3. **Soft edges.** Text fades out under the top chrome, the chrome is glass tinted by the page, and
   long pages give a little at their ends.
4. **Small things that are alive at rest.** A bobbing hint, a rail that gets out of the way, a streak
   that flips and bursts.
5. **One physical model.** Every transition is a spring or an ease-out with no overshoot, and the
   finger is followed 1:1.

So "parallax" isn't the priority. A fixed, gently moving backdrop and ordered entrances give the same
impression with less risk on phones.

## 2. Tier 1 — viewer polish, no content changes

The viewer does these for every lesson. No schema change, no authoring. Build them with the first
member release.

| # | Effect | Spec | Source |
|---|---|---|---|
| T1 | Rail auto-hide | Hide 1.5 s after the last movement on any page, 0.3 s fade; show in 0.1 s on movement; stay hidden after a sheet until the pager moves | `06` C1, C2 |
| T2 | Elastic ends | Momentum reaching the end of a long page overshoots up to 40 pt and returns in 0.25–0.4 s, pinned action included. The pager doesn't move | `06` C3 (ruled R6) |
| T3 | Top fade | Opaque page: black scrim, 55 % to 55 pt, clear by 150 pt. Lesson backdrop: alpha mask on content, full at 130 pt to 20 % at 50 pt | `06` C6 |
| T4 | Glass chrome | Blurred disc tinted by the page; over a light image it turns white with a dark glyph in about 0.9 s. Press: fills and grows slightly for 130 ms | `06` C5 |
| T5 | Top-action swap | Fade out, empty disc, fade in, about 200–250 ms; to nothing when the page has no action | `01` §9, `06` C4 |
| T6 | Open | Rise, exponential ease-out, 95 % in 0.23 s; background from black in 0.45 s; text fades together over 1.2 s on the first page only | `06` C8 |
| T7 | Loading | Black sheet with spinner and chrome; poster dimmed with spinner from the midline; brighten and play. No crossfade | `06` M4, M19 |
| T8 | Sheet | Rise 0.45–0.53 s with a long tail to about 72–80 pt; page dims to 50 % in 0.15 s; nothing beneath scales; fall in 0.27 s | `01` §10, `06` |
| T9 | Menu | Panel grows from the ⋯ button in 170 ms; a tapped row highlights 100 ms; shrinks back in 270 ms | `06` M15 |
| T10 | Hint bob | "⌃ Swipe Up" moves 10 pt and back, 2.4 s period, sine | `06` M24 |
| T11 | Streak flip and burst | Pill arrives with the old count, flips to the new on settle; 30–40 dots spread ±90 pt, fall 120 pt, fade over 1.4 s | `06` M22, M23 |
| T12 | Next lesson | A swipe up on completion slides the stack down in 0.25 s, pauses 0.4 s on home, and opens the next lesson | `06` C9 |
| T13 | Confirmation banner | Bar drops over the chrome in 100 ms, holds 1.6 s, leaves in 70 ms. Use for "Saved", "Added to prayers", "Answer saved" | `06` M16 |

## 3. Tier 2 — authored motion, small schema changes

These need `07` S5, S9 and S10. They're what makes one lesson feel different from another.

### Entrances

The four entrances the reference uses, as a closed set *(default names)*. All are time-based, start
when the page crosses the midline, and run once per visit.

| Kind | Motion | Duration | Seen on |
|---|---|---|---|
| `fade` | Opacity 0→1 in place, near-linear | 0.25–0.7 s | Eyebrows, citations, guidance lines |
| `rise` | Opacity 0→1 while rising 12–35 pt, long ease-out | 0.25–0.7 s | Prayer block, guidance + button |
| `slide` | Opacity 0→1 while moving 12–30 pt in from the right, strong ease-out | 0.55–0.6 s | Welcome text, scripture, the prayer |
| `scale` | Scale 0.37→1 about the centre with opacity 0→1 | 0.9 s | A verse beside a rule |
| `grow` | A rule grows from its centre to full height, ease-in-out | 0.8–0.9 s | Quote rule |
| `typewriter` | Characters appear at 60 ms each, each fading in over 0.1 s; wrapping fixed in advance | Length × 60 ms | Closing question |

**Order** is the `step` field (`07` S9). The recorded "Honor God" page is three steps: eyebrow and rule
(step 1), guidance lines (step 2, 0.85 s after landing), verse then citation (step 3). The recorded
"My Concerns" page is two: verse, then guidance and button 0.1–0.2 s after it.

Rules *(default)*:

- A page with no entrances arrives fully drawn, as Guided Scripture pages do.
- An entrance never delays reading by more than 2 s in total, typewriter excepted.
- A tap anywhere on the page finishes all entrances at once. The reference never shows this; a member
  re-reading a lesson shouldn't have to wait.
- Returning to a page in the same session shows it at rest.
- Reduce Motion: every entrance becomes a 150 ms fade; typewriter shows the full text.
- Leaders choose from **presets** ("Calm", "Staged", "Typewriter"), not per-object timing. A preset
  assigns kinds and steps by block role. Per-block control can come later without a schema change.

### Lesson backdrop

One background for the whole lesson, fixed to the viewport, pages transparent over it (`07` S5). With
it comes the alpha-mask top fade (T3) and an exit where the backdrop leaves with the stack.

### Ambient motion

| Kind | Motion | Use |
|---|---|---|
| `zoom` | Scale 1→1.04 and back over 12–20 s | Photo backdrops and covers. The story's zoom, slowed |
| `drift` | Translate up to 3 pt/s along a slow loop | Photo backdrops |
| Blob drift | Each blob's centre moves 3–6 % of the width on its own slow loop | Every gradient page. MakeReady's own; no reference equivalent, no new assets |

Ambient motion pauses when the page isn't active and under Reduce Motion.

### Scroll-linked motion

| Effect | Motion | Note |
|---|---|---|
| `parallax` background | Already in `02` §5: the background moves at `rate` × the content | Not in the reference. Worth having on long pages with an image; draw it only when the page scrolls |
| Heading fade | A long page's heading fades to 50 % over its first 70 pt of scroll | `06` M13. Viewer rule for `role: heading`, no field |
| Image settle | An inline image scales 1.04→1 as it enters the viewport | MakeReady's own *(default: off until tried on a phone)* |

## 4. Tier 3 — later

| Effect | Needs |
|---|---|
| Narration with a speaker toggle, and text that follows it | An audio track per lesson, cue times per block, `topAction: audio`. The recordings can't show the sync, so this needs its own design |
| Entry from a cover as a rising card (`06` M3) | The member home screen. Shared-element transition from the lesson card |
| Home feedback: streak badge fills, finished card collapses (`06` M6) | The member home screen |
| Drawn checkmark and other badges (`06` M12) | The `badge` block (`07` S3). SVG stroke animation, no library |
| Haptics | Not available to web pages on iOS in a dependable way; native members only |

## 5. Limits that keep it smooth

- Animate only `transform` and `opacity`. Never height, top, or a blur radius per frame.
- At most one blurred layer moving at a time; the chrome's blur is static.
- Entrances are CSS or Web Animations on the compositor, started by adding a class. The engine's
  frame loop does not drive them.
- Only the active page animates. Neighbours hold their rest pose, or their pre-entrance pose if they
  haven't been visited.
- Particles are one small canvas, created on the completion page and removed after 2 s.
- Every effect has a Reduce Motion form, listed above or in `01` §12.
- Nothing plays sound on its own.

## 6. Order of work

1. Tier 1 complete, with the engine change for T2.
2. Lesson backdrop and blob drift: the largest visible change for the least authoring.
3. Entrance presets.
4. Parallax and photo ambient motion.
5. Tier 3 as the member home and narration are designed.
