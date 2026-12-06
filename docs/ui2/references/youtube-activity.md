# YouTube activity — reference for d2m

Figma: Make-Ready-Mobile, page **UI v2.0**, section **Youtube Activity** (`4889:12067`).
The in-file notes card "Notes — YouTube proposal" (`4890:12188`) carries the same content.

A YouTube activity is a new lesson activity type: the leader pastes a YouTube link and members watch
that video on the lesson page. It is a sibling of the write activity
(`docs/ui2/references/write-activity.md`) and the poll (`docs/ui2/references/poll-activity.md`):
same lesson-canvas page ground, zero-state pattern, editor header and field treatment. Two screens:

| Screen | What it is | Frames |
|---|---|---|
| `youtube-activity` | The YouTube activity on the lesson canvas, drawn as members see it | `4890:12088` zero state (primary) · `4890:12068` filled |
| `youtube-editor` | The Edit YouTube form that opens when the leader taps the activity | `4890:12108` empty · `4890:12128` checking · `4890:12148` can't use this link · `4890:12168` ready to save |

## Flow

New activity → YouTube adds a YouTube activity to the lesson and opens **Edit YouTube** straight
away (as Poll and Write do). The leader pastes a link; it is checked at once and a preview shows.
Done saves and returns to the lesson, which shows the video as members see it. Tapping the activity
opens Edit YouTube again. Back without a found video leaves the activity in its zero state.

## `youtube-activity` — the activity on the lesson canvas

- **Zero state** (`4890:12088`): the shared activity zero state (C-162, already parameterised with
  `glyph` and `title` for Write) with the IBM **Logo--youtube** glyph at 64pt in white 20% and the
  title "New YouTube", then "Tap to edit" with the arrow centred 8pt below. It is also the
  activity's **thumbnail** in the lesson's activity rail until a video is saved.
- **Filled** (`4890:12068`), top to bottom inside the page's 16pt side padding, 32pt top:
  1. **Player** — a 16:9 frame (408×229.5 at 440 wide), corner radius 12, clipped, showing the
     video's cover image (the creator's YouTube thumbnail) with a centred white play glyph (IBM
     Play--filled--alt, 64pt) on a black 45% circle 16pt larger than the glyph. This is a picture
     of the player: the view takes the cover image and the details as data and plays nothing.
  2. 24pt below, **Details** — the video title in the poll/write prompt title type (Bold 26/32,
     white, wraps) and, 8pt below, "Channel · duration" (Regular 16/22, text/secondary), e.g.
     "BibleProject · 7:43".
- Taller than the page → scrolls; header and activity rail stay pinned.
- The rail/program-home thumbnail is this page on its solid ground, like poll and write.

## `youtube-editor` — the Edit YouTube form

Header style Back and link (back, title "Edit YouTube", trailing **Done** that saves — lit only in
the ready-to-save state, dim (40%) otherwise). One field, then a status area below it, 32pt gap,
16pt side padding:

1. **YouTube link** — Field group (Text), label "YouTube link", "required" muted at the right of
   the label row (the write-editor hint), placeholder "Paste a youtube.com or youtu.be link".

### States

- **Empty** (`4890:12108`): placeholder; under the field the helper "Paste a link to a public
  YouTube video. We'll check it works and show a preview here." (Regular 14, text/secondary,
  wraps). Done dim.
- **Checking** (`4890:12128`): the field shows the pasted link (Text input Has value); below it a
  row: a 16pt white spinner, 8pt, "Checking the video…" (Regular 14, text/secondary). Done dim.
- **Can't use this link** (`4890:12148`): the field's border turns warning orange (the token the
  poll/write locked notice uses); below it the inline notice — "We couldn't find that video"
  (Semibold 14, warning orange) over "Check the link is complete. Private videos, and videos whose
  owner has turned off embedding, can't be used in a lesson." (Regular 14, warning orange at 50%
  opacity), with the Warning--alt icon at the right (24pt), 16pt gap — the locked-notice (C-165)
  layout. Done dim.
- **Ready to save** (`4890:12168`), status area 24pt between items:
  1. "Video found" — a 16pt Checkmark--filled in fg-success, 8pt, the text Regular 14 fg-success.
  2. **Video preview** — the cover image in a 16:9 frame (radius 12, clipped) with the same play
     glyph on its 45% black circle, and a duration badge bottom-right 8pt in (Semibold 12 white
     on black 75%, radius 4, 6/2 padding); 12pt below, the title (Semibold 16, white, wraps) and,
     4pt below, "Channel · duration" (Regular 14, text/secondary).
  3. **Remove video** — a full-width outlined button, 46pt tall, radius 8, 1pt card/border
     stroke, no fill: the Trash-can icon (20pt) and "Remove video" (Regular 16), both fg-error,
     centred with an 8pt gap. Tapping it clears the link and preview and returns to Empty.
  Done lit.

## Behaviour the views must allow for (wired by the app, not drawn)

- Accepted links: youtube.com/watch, youtu.be, youtube.com/shorts, m.youtube.com. Checking starts
  as soon as a link is pasted or typed; the server asks YouTube and refuses videos that don't
  exist, are private, don't allow embedding, or are age-restricted.
- Long titles wrap; a missing duration drops " · duration" and the badge.
- Members play the video in place in YouTube's official embedded player (full controls, full
  screen on request, no autoplay) — app wiring; the d2m views only draw the cover.

## Decided (owner, 2026-12-05)

1. The YouTube link is the only field. Members don't have to watch the video to move on — no
   Watch required toggle.
2. When the link is checked the server saves everything YouTube's Data API returns (title,
   description, channel, published date, thumbnails, duration, tags, category, language, captions
   flag, definition, age rating, made-for-kids, privacy, embeddable, region restrictions, counts).
   The lesson shows them instantly; the video is re-checked only when the leader changes the link.
3. No transcripts in v1.
4. A link is accepted only if the video exists, is public or unlisted, allows embedding and isn't
   age-restricted.
5. The cover image is the creator's own YouTube thumbnail at the largest size available, copied
   into our storage on save.
6. Playback: YouTube's official embedded player with its normal controls, including full screen.
7. It plays inside the activity (inline); full screen only when the member taps the button.
8. No autoplay.
9. YouTube's logo, title-before-play, ads, same-channel end suggestions and logo link stay.

## New for d2m

- YouTube zero state — C-162 with `glyph` = Logo--youtube and `title` = "New YouTube" (no new view
  if the glyph set has the logo; add it to the glyph enum otherwise).
- YouTube activity view — the 16:9 cover player picture + title + channel · duration.
- Video preview card — cover + play + duration badge + title + channel (the editor's ready state);
  share the cover/play part with the activity view.
- `youtube-editor` screen — write-editor's header and Field group with the muted hint, plus the
  checking row, the can't-use notice (reuse C-165's layout) and the Remove video button.

Everything else reuses built components: Header (C-040), Field group (C-046), Text input (C-045),
InlineNotice (C-165), the activity zero state (C-162).

## Out of scope here

- Adding the YouTube tile to the New Activity picker (`activity-new`) — its own change.
- The member lesson player; the embedded YouTube player itself.
- Server model, YouTube lookup and endpoints; app wiring (views ship unwired, per ui2-shell
  D2/D29).
