# 07 — Holes in the 2.0 lesson and activity model

Checked 2026-12-11 against the code on `main`, not against `02` and `05`, which have drifted from
what was built (§1). Each hole says what the member experience needs, what exists, and the smallest
change that closes it. Severity:

- **Blocks**: the member viewer can't ship without it.
- **Limits**: the viewer ships, but can't do something the recordings show (`06`).
- **Risk**: works today, likely to hurt during the build.

**Ruled 2026-12-11** (`README.md`): R1 applied to `02` and `05`; S3 text flow with new blocks (R10);
S4 scale to fit (R2); S5 lesson backdrop in the first build (R11); S2's completion table, with
`responseRequired` never blocking (R4, R5); streak = scheduled lessons in a row (R4); S12's Save,
Follow and share link are out of the first release (R8); S16 hosting (R3). Still open, because nobody
was asked: S6 prayer and write-action storage, S8 captions and image variants, S11 text metrics, and
the risks in §5.

## 1. Where the documents and the code disagree

`02` and `05` are marked normative but describe a model that was narrowed and then extended.

| Document | Says | Code |
|---|---|---|
| `02` §3 | `text` and `bible` are both `canvas` | `bible` may be `canvas` or **`flow`**; the iPhone converts every canvas Bible page to flow on read. `flow` is described nowhere in this folder[^1] |
| `02` §6 | Four font keys | Five: `classic` (Playfair Display) was added[^2] |
| `02` §8 | `write` and `poll` carry a `prompt: TextObject` | Both carry `prompt.text`, `description`, `responseRequired`; poll adds `showResults`, max 6 options[^3] |
| `02` §2 | Kinds: text, bible, video, youtube, write, poll | The same six. `cover` is specced, not built (`docs/features/lesson-cover/SPEC.md`) |
| `05` §2 | `Activity`, `ActivityResponse`, `Prayer` | `ContentActivity`, `PollResponse`, `WriteResponse`; no `Prayer`[^4] |
| `05` §3 | `GET /api/scheduled-lessons/:id`, `PUT …/progress/:activityKey`, `POST …/responses` | None exist. Poll and write have their own routes (§2) |
| `05` §2 | `LessonVersion.lessonId` nullable | Never null; lessons soft-delete |

**Fix:** bring `02` and `05` up to the code before anyone builds from them (ruling R1). The flow
content is specified today only in `docs/features/_archive/activity-preview-edit/SPEC.md` (D7, D9, D10,
D20, D30) and in the validator.

## 2. What a member can reach today

| Need | Exists? |
|---|---|
| Sign in by phone | Yes. `POST /api/members/verify-phone`, `/confirm-verification` set `session.memberId`; `requireMemberAuth` guards member routes. Cookie session, 30 days, no token[^5] |
| List a group's lessons | Yes, but **with no authentication**: `GET /api/groups/:groupId/study-enrollment*` trusts a `memberId` query parameter[^6] |
| Read a lesson's activities and media | **No** |
| Record progress or completion | **No.** `LessonProgress` and `ActivityProgress` have readers and no writer |
| Answer a poll | Yes. `PUT /api/polls/:activityKey/response` |
| Answer a write page | Yes. `PUT /api/writes/:activityKey/response`, Markdown body, 20,000 characters |
| Read Bible text | Yes, unauthenticated `GET /api/bible/*` |
| Open an SMS link | **No.** `/join/study/{code}` reaches Laravel, which calls endpoints that were removed |

The Vue lesson player has been dead since the cutover: every call it makes returns 404. Lesson lists
still load; tapping a lesson fails.

## 3. Blocks

### S1. No member read path

Nothing returns a scheduled lesson's activities to a member. `pinnedVersionId` is never read, and
`lesson-availability.ts` (the `ONE_AT_A_TIME` date lock) has had no caller since the old member routes
were deleted.

**Add** `GET /api/member/scheduled-lessons/:id` (and by `code`, for SMS links), `requireMemberAuth`:

```jsonc
{
  "lesson":     { "id", "title", "dayNumber", "scheduledDate", "estimatedSeconds", "presentation" },  // S5
  "activities": [ { "activityKey", "position", "kind", "title", "document" } ],
  "media":      { "<id>": { "url", "variants", "width", "height", "playbackUrl", "posterUrl", "captionsUrl", "durationSeconds" } },
  "progress":   { "lesson": { "startedAt", "completedAt" }, "activities": { "<activityKey>": { "completedAt", "state" } } },
  "responses":  { "<activityKey>": { /* this member's poll or write answer */ } },
  "next":       { "scheduledLessonId", "title", "kind", "thumbnailUrl" } | null,   // S7
  "streak":     { "current", "previous" },                                          // S7
  "preview":    false
}
```

Rules: the version is `pinnedVersionId` if set, otherwise `currentVersionId`; membership in the
enrollment's group is checked; a date-locked lesson returns the existing `not_yet_available` body. The
leader preview (`09` §2) returns the same shape from any version the leader can manage, with
`preview: true`, so one renderer serves both.

### S2. Nothing writes progress, and "done" is undefined

`ActivityProgress.state` has no defined shape. Nothing sets `completedAt` or `pinnedVersionId`.

**Add** one idempotent write, safe to retry and to send out of order:

```
PUT /api/member/scheduled-lessons/:id/progress
{ "activities": { "<activityKey>": { "state": {…}, "completed": true } }, "lessonCompleted": true }
```

| Kind | `state` | Completes when *(default, R4)* |
|---|---|---|
| text, bible, cover | `{}` | A settle lands on it (`01` §7), and for a long page its end has been reached |
| video | `{ watchedSeconds, totalSeconds }` | 90 % watched |
| youtube | `{}` | A settle lands on it (youtube-activity D1: members may move on without watching) |
| write, poll | `{}` | A response exists; if `responseRequired` is false, a settle is enough |

The lesson completes when the completion page settles. That sets `completedAt` and pins the version.
The server merges: `completedAt` is set once and never cleared, `watchedSeconds` takes the maximum.

**Open:** `responseRequired` exists on write and poll, but the viewer engine has no notion of a page
that holds the member back. Either it blocks the pager at that page (new engine state and vectors) or
it only marks the lesson incomplete (ruling R5).

### S3. A text page can't hold an article

`text` accepts only `canvas`: text objects at fixed positions, and no object can depend on the wrapped
height of the one above it. The recorded article (`06` M7) is about 25 blocks that all do. A leader can
only paste it as one long text object, with no image, list or rule. Flow already solves this for
Bible pages, and the owner's reason for flow (pages grow with long text) applies to text pages equally.

**Change:** let `text` use `flow`, and grow the block list. Today's blocks are `text`, `scripture`,
`spacer`.

| New block | Fields | Needed for |
|---|---|---|
| `image` | `mediaId`, `aspect`, `cornerRadius`, `focal`, `caption?` | Inline image card (M7) |
| `divider` | `width` (short or full), `color` | The short rule (M7) |
| `quote` (or `rule: true` on text and scripture blocks) | A vertical rule whose height follows the block | Quote block (M8) |
| `action` | `actionId`, `style` (text row or outlined pill), `alignment` | A button between paragraphs (M9); today inline actions always come last and centred |
| `badge` | `kind` (`check`…), `animation` | Drawn checkmark (M12) |

And on the `text` block: `listStyle` (`bullet`, `numbered`) with a hanging indent. The canvas object
has `listStyle`; the flow conversion drops it[^7].

Canvas stays for designed pages. Released iPhone builds show the fallback page for a flow `text`
document (the decoder only accepts canvas for `text`[^8]), which is the same trade already accepted for
flow Bible pages (activity-preview-edit D15).

### S4. Page heights assume a 956-unit screen, and mobile browsers are much shorter

`02` §4 places canvas content against the phone's real height and scrolls when it doesn't fit. A flow
page is laid out to at least 956 units and then re-centred, so on a viewport shorter than about 956
units it scrolls even when its content would fit[^9].

A phone browser shows far less than the screen. With Safari's bars, a 440-wide iPhone has roughly
760–800 units of height; a small Android phone about 780. So in the member web app **every composition
designed to fill the editor's 956-unit canvas becomes a scrolling page**, and a short flow page scrolls
through empty space. The native leader preview, at full screen, would not show this.

**Change:** (a) a flow page's minimum height is the viewport, not 956 units: `pageHeight =
max(viewportHeight, required)`; (b) for canvas pages pick one of two behaviours (ruling R2): scale the
whole composition down to fit the viewport's height, or anchor objects to the top, centre or bottom
band so they spread or close up with the screen. The editor's fold guide (`03` D3) should show the
browser's fold, since that is what members see.

### S5. Nothing lives at lesson level

`LessonVersion` holds a title and an estimate. The Guided Prayer style (`06` M1, M2, M5) needs a
backdrop shared by all pages, narration, and a choice of ending.

**Add** `LessonVersion.presentation Json`, validated and included in `contentHash`:

```jsonc
{
  "background": { /* the 02 §5 shape, plus S10's ambient */ },   // optional
  "audio":      { "mediaId": "…" },                              // optional, later
  "completion": "streak"                                         // streak | none
}
```

and `background.inherit: true` on an activity, meaning "draw nothing; show the lesson's". Draw rule: a
lesson background is fixed to the viewport, pages over it are transparent, and the top scrim becomes an
alpha mask on content (`06` C6).

The lesson cover is specced as an activity kind at position 1, which is consistent with this. But its
spec's client row says the web renders no documents; the React viewer must render `cover` from day one.

### S6. Actions have nowhere to save

The validator accepts `addToPrayerList`, `write`, `openUrl`, `nextLesson`. There is no `Prayer` table.
A `write` action can't use `WriteResponse`, which is unique per activity, so it would overwrite a write
page's own answer.

**Add** the `Prayer` table from `05` §2 with its endpoints, and an `actionId` column in
`WriteResponse`'s unique key (empty for the page's own input). Until then the member viewer must not
draw these two actions.

### S7. Completion has no data

No streak, and no "up next" for a member (`next-study` is leader-only). The completion page (`01` §11)
and its flip and burst (`06` M22, M23) need the previous count, the new count and the next lesson.

**Add:** a streak computed from `LessonProgress.completedAt` (the rule for what breaks a streak is a
product decision, R4), and `next` and `streak` in the S1 payload and in the S2 response.

### S8. Members can't resolve media

`media` is returned only on leader routes. It carries one `url` per image, though `-md`, `-thumb` and
`.webp` siblings exist by naming convention. `Video.transcriptSegments` exists; no captions file is
produced; `captionsTrack` in the document is an unvalidated placeholder.

**Add** to the S1 payload: image `variants` (so a phone doesn't download originals), and `captionsUrl`
pointing at WebVTT generated from `transcriptSegments`. Playback URLs are unsigned Cloudflare Stream
HLS, which a `<video>` element can use directly.

## 4. Limits

### S9. The animation model can't express a sequence

A canvas object has `animation: { kind, trigger, loop }` with an unvalidated `kind`, no delay, no
duration and no order. Flow blocks have no animation at all; the conversion drops it. The iPhone's
kinds (typewriter, pop, jump) and effects (sparkle, neon, shimmer, pixel) are per-glyph renderer code
with no web definition (`03` D11 was only partly closed).

**Change:** a closed, documented set that both platforms implement from a formula, on canvas objects
and flow blocks alike:

```jsonc
"entrance": { "kind": "fade | rise | slide | scale | typewriter | grow", "step": 1, "delay": 0, "duration": 600 }
```

`step` orders groups: everything in step 1 starts when the page becomes active; step 2 starts when
step 1 ends. That one field covers the staged reveal, the rule that grows before its verse, and the
button that arrives last (`08` §3). Effects with no formula stay iPhone-only until they have one, and
the web draws the text without them (already the rule in `02` §9).

### S10. Backgrounds can't move on their own

`background.motion` describes the response to scrolling. It is validated and stored, and **no renderer
draws it**[^10]. Nothing describes a background that moves by itself (`06` M2 and the story's zoom).

**Change:** draw `motion` (`fixed`, `parallax`) in the web viewer, and add
`background.ambient: { kind: "drift" | "zoom", amount, period }`. Blob gradients are the cheap first
case: drifting each blob's centre a few percent needs no new asset (`08` §4).

### S11. Rendering won't match across platforms without a definition

The iPhone draws `lineHeight` as extra spacing **between** lines only; CSS splits it above and below
every line. So the first line of every block sits at a different height on web, and a block's height
differs by one line gap. Other differences: `tracking` is decoded and never applied; canvas objects
ignore `lineHeight` in the viewer; the two native measurement paths disagree with each other; and there
are no shared fixtures for layout, only for the engine and the flow conversion[^11].

**Superseded by member-preview D12 (2026-12-16): the line-box recommendation below is not adopted.** Text metrics are
defined in `02` §4 as the iPhone canvas lays text out (spacing between lines only, no tracking, a stored
`lineHeight` ignored on unthemed canvas text), and the web trims block-edge leading to match.

**Change:** define text metrics once in `02` in CSS terms, since the member's browser is the
experience and the iPhone is the preview: a line box of `lineHeight × size`, text centred in it,
tracking in em. Add `render-fixtures.json` (documents with expected page height and line count at
three widths) that both renderers must pass within a stated tolerance. `09` §2 recommends making this
moot for preview by showing the web renderer inside the app.

### S12. Chrome and per-member state

`chrome.topAction` is `share | menu | none`. Missing: `audio` (`06` M5), the menu's items (M15), a
saved state (M16), a caption preference (M17), follow (M18), and a public link to share (M21). Share
and ⋯ are inert in the native viewer.

**Change:** add `audio`. Treat Save, Follow and a share link as product features with their own
decisions (R8); they aren't needed for a first member release. Caption preference is per device and
needs no server.

## 5. Risks

| # | Risk | Detail |
|---|---|---|
| S13 | Unauthenticated member data | `GET /api/groups/:groupId/study-enrollment*` returns a member's lesson list and completion to anyone holding a `memberId`[^6]. Move them behind `requireMemberAuth` when the member app stops needing the query parameter |
| S14 | Poll and write submit ignore the date lock and pinned version | They validate against `currentVersion` only. A member answering a pinned lesson whose poll changed gets a validation error |
| S15 | Scripture licensing | API.Bible text shown to members carries a FUMS reporting duty and a copyright line (`GET /api/bible/:translation/…` returns both). Scripture stored inside a document is shown without either. Confirm what each translation's licence needs before members see it |
| S16 | Hosting and cookies | The member session cookie is host-only on the API, `sameSite: lax`. A React app on another `*.makeready.org` host can use it with credentialed requests once its origin is in the CORS list; a different registrable domain can't. `03` S6 is still undecided (R3) |
| S17 | `schemaVersion` is the literal `1` | A `text` flow or a new block is additive, so version 1 can stay. Anything that changes the meaning of an existing field must bump it, and released iPhone builds then show the fallback |
| S18 | Limits | 256 KB per document, 40 blocks, 10 scripture blocks. The recorded article is about 25 blocks, so 40 is close for S3; raise it to 80 for text |
| S19 | Background images in the native viewer | The viewer reads images from a cache the editor fills and never fetches them itself, so a lesson opened from the calendar can show no background image. A defect in today's preview, independent of the member build |

## 6. What already fits

Worth saying, because it's most of the model:

- Versions, pinning, group forks and `activityKey` need no change for members.
- The envelope (`background`, `content`, `actions`, `chrome`, `fallback`) and the unknown-kind rule
  suit a web renderer as written.
- Flow is the easy case on web: blocks in a column with a gap is what a browser does natively, and page
  height is whatever the browser measures.
- Every Guided Scripture text page in the recordings (eyebrow, statement, scripture, citation, inline
  action) can be authored today.
- Fonts are five open-licensed families already bundled for iOS; the web ships the same files.
- Poll and write member endpoints exist and are tested.

[^1]: `server/src/services/activity-document.ts:189-255`; `iphone/MakeReady/State/Models/ActivityDocument.swift:443-446`
[^2]: `server/src/services/activity-document.ts:35`
[^3]: `server/src/services/activity-document.ts:284-307`
[^4]: `server/prisma/schema.prisma:1111-1267`
[^5]: `server/src/routes/members.ts:590-850`; `server/src/middleware/auth.ts:58`
[^6]: `server/src/routes/enrollments.ts:625,685,743`
[^7]: `server/src/services/bible-flow.ts:10`
[^8]: `iphone/MakeReady/State/Models/ActivityDocument.swift:596-600`
[^9]: `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:195-203`
[^10]: `iphone/MakeReadyUI/ActivityCanvas.swift:51-56`
[^11]: `iphone/MakeReadyUI/CanvasTextObject.swift:465-468`; `iphone/MakeReady/UI2/Containers/Bible/BibleScripture.swift:320-355`; `iphone/MakeReady/UI2/Viewer/ActivityViewerMapper.swift:263-271`
