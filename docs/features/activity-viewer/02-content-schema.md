# 02 — The activity document

**Amended 2026-12-11** to the built validator (`server/src/services/activity-document.ts`) and the
owner's rulings R1–R11 (`README.md`). Parts ruled but not yet built are marked **(planned)**.

One JSON document describes every activity on every platform. The viewer never branches on the
device, and adding a platform means writing a renderer, not changing content.

## 1. The rules that shape it

1. **Layers are separate.** A background layer, a content layer and an actions list, with nothing
   shared between them. Background changes never touch text.
2. **Positions and sizes scale with the screen's width.** The same composition wraps the same way
   on every phone.
3. **Height is never a limit.** Content that doesn't fit makes the page taller, and the viewer
   scrolls it (`01` §3).
4. **The document holds what the author chose, not what a device computed.** Page height, scroll
   ranges and crop rectangles are computed at render time.
5. **An unknown kind degrades, it never fails.** The new app's installed iPhone builds always lag the
   server, so a kind added next year must not break this year's build (§9).

## 2. The envelope

Every activity, of every kind:

```jsonc
{
  "schemaVersion": 1,
  "kind": "text",                      // text | bible | video | youtube | write | poll · cover (planned, lesson-cover spec)
  "background": { /* §5 */ },
  "content":    { /* §3 for canvas kinds, §8 for the rest */ },
  "actions":    [ /* §7 */ ],
  "chrome":     { "topAction": "share" },   // share | menu | none. The first member release draws only menu (R8)
  "fallback":   { "title": "A new activity", "body": "Update the app to see this." }
}
```

## 3. Canvas content

A designed page: text objects at authored positions. `text` uses it today. `bible` pages written
before flow existed may still be stored as canvas; the server and the iPhone convert them to flow
(§3a), so a renderer only needs canvas for `text`.

```jsonc
"content": {
  "type": "canvas",
  "verticalAnchor": "center",          // center | top
  "objects": [ /* drawn in array order, last on top */
    {
      "id": "o1",
      "role": "body",                  // eyebrow | heading | body | scripture | citation | prayer
      "text": "Finally, brothers and sisters…",
      "font": "serif",                 // §6 key, never a platform font name
      "weight": 700,                   // 400 | 500 | 700
      "size": 26,                      // width units (§4)
      "lineHeight": 1.25,              // ratio of size
      "tracking": 0,                   // ratio of size
      "color": "#FFFFFF",
      "alignment": "left",             // left | center | right
      "label": "none",                 // none | solidDark | solidLight
      "listStyle": "none",             // none | bullet | numbered | bibleVerse
      "startNumber": 1,
      "reference": null,               // structured Bible reference, as C-092 §4
      "animation": { "kind": "none", "trigger": "onActive", "loop": false },
      "effect": "none",                // none | sparkle | neon | shimmer | pixel
      "transform": {
        "x": 220, "y": 478,            // object center, width units
        "width": 392,                  // layout width, width units
        "scale": 1,
        "rotation": 0                  // degrees
      },
      "marks": [                       // inline styling, optional
        { "start": 0, "end": 12, "kind": "bold" },
        { "start": 40, "end": 58, "kind": "italic" },
        { "start": 90, "end": 112, "kind": "link", "href": "https://…" }
      ],
      "highlights": [
        { "id": "h1", "start": 12, "end": 30, "noteMarkdown": null }
      ]
    }
  ]
}
```

**Character offsets** in `marks` and `highlights` are **UTF-16 code units**, in all clients.
JavaScript strings and `NSString` use this natively. Swift `String` distances count grapheme
clusters and would disagree after any emoji, so Swift converts at the boundary.

**Roles** carry meaning for screen readers and search. They don't change appearance. Reading order
is top to bottom by `y`, then array order.

**Long text** is one object whose text runs past the screen. There's no size limit other than the
document's (§10).

## 3a. Flow content

An ordered column of blocks. The page grows with its text, which is why Bible pages use it and why
text pages may *(R10)*. Built for `bible`; **(planned)** for `text`.

```jsonc
"content": {
  "type": "flow",
  "verticalAlignment": "top",          // top | center | bottom; only matters when the stack is shorter than the page
  "padding": 32,                       // 16–64, width units, all four edges
  "blocks": [                          // max 40 (planned: 80 for text)
    { "id": "b1", "kind": "text", "role": "eyebrow",   // eyebrow | heading | body | citation | prayer
      "text": "SCRIPTURE", "font": "sans", "weight": 700, "size": 11, "color": "#FFFFFF",
      "alignment": "left", "lineHeight": 1.2, "tracking": 0.12, "marks": [], "highlights": [] },
    { "id": "b2", "kind": "scripture",
      "text": "…", "font": "classic", "weight": 400, "size": 22, "color": "#FFFFFF", "alignment": "left",
      "lineHeight": 1.4,               // 1–2
      "startNumber": 6,                // must equal the paired passage's verseStart
      "reference": { "start": { "book": 23, "chapter": 9, "verse": 6 }, "end": { "book": 23, "chapter": 9, "verse": 6 }, "translation": "NIV" },
      "verseNumbers": "gutter" },      // gutter | inline | hidden
    { "id": "b3", "kind": "spacer", "height": 48 }     // 8–240; draws nothing
  ],
  "passages": [ /* bible only, max 40; each scripture block claims the first unclaimed match; max 10 scripture blocks */ ]
}
```

**Layout**, in width units (activity-preview-edit D30), then ×`u`:

```
width        = 440 − 2 × padding
first block  = T + padding                         T = 107
gap          = 16 between blocks
required     = T + padding + stack + inline actions + padding + B      B = 85, +46 with a pinned action
pageHeight   = max(viewportHeight, required)       (R2: the viewport, not the 956 reference)
slack        = pageHeight − required → shifts the stack by 0, slack/2 or slack for top, center, bottom
```

Inline actions add `48 + 44n + 24(n − 1)` for `n` actions. A flow page never scales; a short one
fills the viewport and a long one scrolls.

**Verse numbers.** `gutter`: one row per verse, the number at 0.7 × size and 60 % opacity,
right-aligned in a column as wide as the widest number, 8 units from the text. `inline`: one
paragraph, each number at 0.5 × size raised 0.4 × size. `hidden`: verses joined by a space.

**Blocks ruled for `text` flow (planned, R10):**

| Block | Fields | For |
|---|---|---|
| `image` | `mediaId`, `aspect`, `cornerRadius`, `focal`, `caption?` | An image card inside the text |
| `divider` | `width` (`short` or `full`), `color` | A rule between sections |
| `quote` | A `text` or `scripture` block with `rule: true`: a vertical rule as tall as the block | Quote blocks |
| `action` | `actionId`, `style` (`row` or `pill`), `alignment` | A button between paragraphs, not only after the last block |
| `badge` | `kind` (`check`), `entrance` | A drawn mark such as the closing checkmark |

and `listStyle` (`bullet`, `numbered`) with a hanging indent on `text` blocks. An unknown block kind
is skipped and preserved on save. Installed iPhone builds that predate flow for `text` show the
fallback page for it, as they did for flow Bible pages.

**Entrances (planned, `08` §3).** Canvas objects and flow blocks take
`"entrance": { "kind": "fade | rise | slide | scale | typewriter | grow", "step": 1 }`. Steps run in
order once the page is active. This replaces the open-ended `animation.kind`; the iPhone's existing
per-glyph animations and effects stay canvas-only until each has a formula both platforms can follow.

## 4. The coordinate space: why it works on every phone

The author composes on a reference canvas **440 units wide and 956 tall**. One unit at render time:

```
u = viewportWidth / 440
```

Every horizontal and vertical position, every width and every font size is multiplied by `u`. Text
wraps at the same words on a 375 pt phone and a 440 pt phone, because width and font size scale
together. Rotation and `scale` are unitless.

**Vertical placement** is the only part that depends on the phone's shape, and it's computed like
this. Let `T = 107u` (clear of the top chrome) and `B = 85u` (the end space from `01` §3, plus the
pinned action's height if the page has one).

```
1. contentTop, contentBottom = bounding box of all objects, rotated and scaled, × u
2. offset = (viewportHeight − 956u) / 2     when verticalAnchor is center
   offset = 0                               when verticalAnchor is top
3. fits = contentBottom − contentTop ≤ viewportHeight − T − B
4. if fits:     nudge offset by the smallest amount that puts the box inside [T, viewportHeight − B]
                pageHeight = viewportHeight
   if not fits: offset = T − contentTop
                pageHeight = contentBottom + offset + B
```

| Phone | Short composition | Long composition |
|---|---|---|
| Taller than the reference | Extra space is shared above and below | Starts at `T`, scrolls |
| Same as the reference | Exactly as authored | Starts at `T`, scrolls |
| Shorter than the reference | Still fits, nudged into the safe band, no scrolling | Starts at `T`, scrolls |

The nudge moves all objects together, so a composition keeps its internal spacing.

**Scale to fit** *(R2)*. A phone browser shows less height than the app: about 760–800 units against
the 956 a leader composes on. A canvas composition that fits the reference band but not the viewport
is **scaled down as a whole**, never scrolled:

```
fitsReference = contentBottom − contentTop ≤ 956u − T − B
if fitsReference and not fits:
    s  = (viewportHeight − T − B) / (956u − T − B)        // (default) exact form
    y' = T + (y·u − T) × s       x' = W/2 + (x·u − W/2) × s       sizes × s
    pageHeight = viewportHeight
```

The background still fills the screen. Only a composition taller than the reference band scrolls
(step 4, unscaled). Flow pages never scale (§3a). The editor's fold guide and the leader preview show
the browser's height (`09` §2).

**Text metrics** *(member-preview D12)*. How text is laid out is defined once, as the iPhone editor
canvas lays it out today, and every renderer matches it:

- **Line spacing applies between lines only.** `lineHeight` adds space between one line and the next;
  there is none above a block's first line and none below its last, so a block is exactly as tall as
  its lines plus the gaps between them.
- **No letter-spacing.** `tracking` is decoded and never applied; the canvas applies none.
- **A stored `lineHeight` on an unthemed canvas text object is ignored**, as the native viewer does.
  Themed text and flow content (§3a) use their own.
- **On the web, block-edge leading is trimmed.** CSS puts half the leading above and below every line,
  so the renderer subtracts that half-leading at the top of the first line and the bottom of the last.
  `text-box: trim-both cap alphabetic` is not relied on.

`render-fixtures.json` in `packages/viewer-core` (documents with the expected page height and line count
at widths 375, 393 and 440) is passed by both renderers: line counts exact, heights within 1 canvas unit.

**Cross-platform tolerance.** CoreText and browsers can wrap one word differently even with the same
font file. Page height is measured from the laid-out text on each client, so this can't clip
content. Authors separate stacked objects with at least one line of space, and the editor warns when
two objects overlap *(default)*.

**Accessibility text size** doesn't reflow canvas objects, since that would break compositions. It's
served by a reader view reachable from the top-right menu, later *(default)*.

## 5. The background layer

```jsonc
"background": {
  "color": "#0E4A4D",                  // always present; also the placeholder while an image loads
  "image": {                           // optional
    "mediaId": "…",
    "focal": { "x": 0.5, "y": 0.4 }    // the point kept visible when cropped, 0–1
  },
  "wash": { "color": "#3B1E8F", "opacity": 0.6 },   // optional; drawn over the image
  "motion": { "mode": "scroll", "rate": 1 },   // validated and stored; no renderer draws it yet (07 S10)
  "inherit": false,                    // (planned, R11) true = draw nothing and show the lesson's backdrop
  "gradient": {                        // optional (text-activity-v2); a generated "blob" gradient
    "style": "blobs",                  // the only style today
    "base": "#1B1F4A",                 // the palette's darkest colour; `color` equals it while the gradient shows
    "hidden": false,                   // optional; true = the leader picked a solid colour, blobs kept for later
    "blobs": [                         // 1–8 (a new activity gets 4)
      { "x": 0.2, "y": 1.4, "r": 0.6, "color": "#3B4BA8" }
    ]
  }
}
```

Draw order, bottom to top: `color`, `gradient` (unless `hidden`), `image` (cover, around `focal`),
`wash`, then the content layer.

**Gradient geometry.** `x`, `y` (the blob's centre) and `r` (its radius) are fractions of the
background box's **width** — the box is the page (`pageHeight` tall, the viewport when the content
fits), so `y` may exceed 1 on a tall page and the picture is the same at any width. Bounds: `x`, `r`
0–1, `y` 0–4. Each blob is a radial gradient from `color` at the centre to fully transparent at `r`,
composited with normal blending over `color`. `base` keeps the gradient's own base colour, so a solid
colour picked over it (`hidden: true`, `color` = the pick) and then undone restores `color = base`.
Every colour is `#RRGGBB`. A new activity's gradient is generated once, at creation, from curated
palettes; renderers draw what is stored and never generate.

**Motion** says how the background moves as the page's **content** scrolls (`inner`):

| Mode | Background | Image height needed |
|---|---|---|
| `scroll` | Moves with the content | `pageHeight` |
| `fixed` | Stays still behind the content | `viewportHeight` |
| `parallax` | Moves at `rate` × the content's speed, 0 < rate < 1 | `viewportHeight + (pageHeight − viewportHeight) × rate` |

```
backgroundOffset = −inner × rate      // scroll: rate = 1. fixed: rate = 0.
```

Rendering only needs one extra transform on the background layer, which is why this has to stay a
separate layer. On a page that doesn't scroll, the three modes look the same.

**Between pages**, in every mode, the background travels rigidly with its page and keeps the hard
edge recorded in `01` §2. Reduce Motion treats `parallax` as `scroll`.

**Lesson backdrop** *(R11, planned)*. A lesson may carry one background for all its pages, in
`LessonVersion.presentation.background` (`05` §8), in this section's shape. It is fixed to the
viewport: it doesn't move with pages, with `inner`, or during the pull past the last page, and it
leaves with the stack on exit (`06` M1). An activity with `background.inherit: true` draws no
background of its own, so there is no hard edge between such pages, and the top scrim becomes a mask
on the content (`01` §9). Ambient motion for backgrounds is in `08` §3.

## 6. Fonts

The document stores a key. Each client ships the same font file for it, so text looks and wraps the
same everywhere.

| Key | Face | Replaces in today's editor | Why |
|---|---|---|---|
| `display` | Poppins | Poppins | Open licence; already in the iPhone bundle, and self-hosted for the web in `packages/web/public/fonts` |
| `sans` | Inter | SF Pro | SF Pro's licence limits it to Apple platforms |
| `serif` | Source Serif 4 | Georgia | Georgia isn't on Android, and web would need a commercial licence |
| `mono` | Courier Prime | American Typewriter | American Typewriter is Apple-only |
| `classic` | Playfair Display | — | Added by bible-activity-defaults D3; the default for new Bible pages |

All five are open-licensed. The owner has said the exact faces don't matter (OQ-activities-editor-016),
so the swap keeps the same roles. *(default)*

An unknown key falls back to `sans`. A file is only added here if it's licensed for every platform.

## 7. Actions

```jsonc
"actions": [
  {
    "id": "a1",
    "kind": "addToPrayerList",         // closed list below; unknown kinds aren't drawn
    "label": "Add to Prayer List",
    "placement": "inline",             // inline | pinned
    "payload": { "title": "A Prayer to Focus My Mind on God", "body": "God, sometimes…" }
  }
]
```

| Kind | What the tap does | Stores to |
|---|---|---|
| `addToPrayerList` | Opens the action sheet, prefilled from `payload` | `Prayer` (`05` §2) |
| `write` | Opens the action sheet with an empty body and the `payload.prompt` as placeholder ("Write your thoughts") | `ActivityResponse` with `actionId` (`05` §2) |
| `openUrl` | Opens `payload.url` | Nothing |
| `nextLesson` | Starts `payload.lessonId`, or the next scheduled one | Nothing |

Actions are authored and rendered by every kind, so a video can carry "Write your thoughts". Inline
actions draw after the last object or block, centered, 48u below it (the built flow layout; the
recording shows 65 pt). In a `text` flow an `action` block may place one between paragraphs (§3a).

**Storage isn't built for two kinds.** There is no `Prayer` table, and `WriteResponse` is unique per
activity, so a `write` action would overwrite a write page's own answer (`07` S6). The member viewer
doesn't draw `addToPrayerList` or `write` actions until that storage exists. At most one pinned action
per page *(default)*. Member data is keyed by `activityKey` and the action's `id`, so a new version of
the document doesn't lose it.

## 8. The other kinds

These fix only the shape the viewer needs. Each kind's editor is specced later on the same surface.

| Kind | `content` | Page height | Notes |
|---|---|---|---|
| `text` | `canvas` (§3), or `flow` (§3a) **(planned, R10)** | Per §4 or §3a | |
| `bible` | `flow` (§3a) with `passages` | Per §3a | Legacy canvas pages are converted on read and on write |
| `cover` **(planned)** | `{ type: "cover", theme, eyebrow, subtitle }`; the title is the lesson version's | Viewport | Always position 1 (`docs/features/lesson-cover/SPEC.md`). The web viewer must render it |
| `video` | `{ type: "video", videoId, posterMediaId, captionsTrack, presenter: { name, avatarMediaId, subtitle } }` | Viewport | Playback per `01` §9 |
| `youtube` | `{ type: "youtube", youtubeVideoId, startSeconds, endSeconds }` | Viewport | Same page layout as `video`, in YouTube's required player. Its controls and caption styling are YouTube's, so it can't fully match §9 |
| `poll` | `{ type: "poll", prompt: { text ≤ 300 }, description?: { text ≤ 1000 }, options: [{ id, label ≤ 120 }] (max 6), multiple?, responseRequired?, showResults? }` | Viewport | `PUT /api/polls/:activityKey/response`; members see counts only, and only when `showResults` |
| `write` | `{ type: "write", prompt: { text ≤ 500 }, description?: { text ≤ 1000 }, responseRequired?, placeholder? }` | Viewport | Inline field; the keyboard pauses the pager. `PUT /api/writes/:activityKey/response`, Markdown, ≤ 20,000 characters |

## 9. Forward compatibility

| Case | Behavior |
|---|---|
| Unknown `kind` | Takes a rail slot and a page. Shows `fallback` centered over `background.color`. The stack keeps working |
| Unknown field | Ignored and preserved on save |
| Higher `schemaVersion` than the client knows | Same as an unknown kind |
| Malformed document | Same as an unknown kind, plus an error logged. Never fails the lesson |
| Unknown `effect`, `animation` or action `kind` | Renders without it |

Clients decode the envelope first and the content second, so one bad activity can't fail its lesson.
Server writes validate strictly; client reads are lenient.

## 10. Storage

A document is one `ContentActivity.document` value, saved whole on Done, validated by the server against this
schema, with a 256 KB limit *(default)*. Everything about versions, groups and progress is in `05`.

Text objects aren't normalized into tables, since nothing queries inside them. Full-text search, if
wanted, reads `role` and `text` from the document.

## 11. A complete example

The recording's prayer page as a document:

```json
{
  "schemaVersion": 1,
  "kind": "text",
  "background": {
    "color": "#0E4A4D",
    "motion": { "mode": "scroll", "rate": 1 },
    "gradient": { "style": "blobs", "base": "#0E4A4D", "blobs": [
      { "x": 0.15, "y": 0.3, "r": 0.7, "color": "#1F6F73" },
      { "x": 0.85, "y": 1.1, "r": 0.6, "color": "#2B4C7E" }
    ] }
  },
  "content": {
    "type": "canvas",
    "verticalAnchor": "center",
    "objects": [
      { "id": "o1", "role": "eyebrow", "text": "PRAYER", "font": "sans", "weight": 700, "size": 11,
        "lineHeight": 1.2, "tracking": 0.12, "color": "#FFFFFF", "alignment": "left",
        "transform": { "x": 220, "y": 182, "width": 392, "scale": 1, "rotation": 0 } },
      { "id": "o2", "role": "prayer", "text": "God, sometimes it's hard to focus my mind on good things…",
        "font": "sans", "weight": 700, "size": 28, "lineHeight": 1.3, "color": "#FFFFFF", "alignment": "left",
        "transform": { "x": 220, "y": 470, "width": 392, "scale": 1, "rotation": 0 } }
    ]
  },
  "actions": [
    { "id": "a1", "kind": "addToPrayerList", "label": "Add to Prayer List", "placement": "inline",
      "payload": { "title": "A Prayer to Focus My Mind on God", "body": "God, sometimes it's hard…" } }
  ],
  "chrome": { "topAction": "share" },
  "fallback": { "title": "A prayer", "body": "Update the app to see this." }
}
```
