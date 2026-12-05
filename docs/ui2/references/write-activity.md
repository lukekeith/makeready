# Write activity — reference for d2m

Figma: Make-Ready-Mobile, page **UI v2.0**, section **User write activity** (`4880:45031`).
The in-file notes card "Notes — Write proposal" (`4882:11978`) carries the same content.

A write activity is a new lesson activity type: the leader gives members something to write about
(a title and an optional description) and each member writes a response. It is modelled on the poll
(`docs/ui2/references/poll-activity.md`): same lesson-canvas styling and layout, same editor
header and field treatment, same lock once members respond. Two screens:

| Screen | What it is | Frames |
|---|---|---|
| `write-activity` | The write activity on the lesson canvas, drawn exactly as members see it | `4882:11799` zero state (primary) · `4882:11776` filled |
| `write-editor` | The Edit write form that opens when the leader taps the activity | `4882:11845` empty · `4882:11877` typing · `4882:11909` ready to save · `4882:11941` locked |

## Flow

New activity → Write adds a write activity to the lesson and opens **Edit write** straight away (as
Poll does). Done saves and returns to the lesson, which shows the prompt as members see it. Tapping
anywhere on the activity opens Edit write again. Back without changes leaves the activity in its
zero state.

## `write-activity` — the activity on the lesson canvas

- **Zero state** (`4882:11799`): the poll zero state (C-162) with the IBM *Edit* (pencil) icon at
  64pt in white 20% instead of the question mark, "New Write", then "Tap to edit" centred with the
  arrow centred 8pt below it. It is also the activity's **thumbnail** in the lesson's activity rail
  until the leader saves a title.
- **Filled** (`4882:11776`): the title (Bold 26/32, white) and the optional description (Regular
  16/22, text/secondary, omitted when empty) — the poll activity view's (C-163) question and
  description type, spacing and padding — then, 24pt below, the **chrome-less Notes input**: a 3×24
  caret (rounded) and the placeholder "Enter your thoughts" in text/secondary. Nothing else: no
  field box, no label, no format bar, no buttons, no keyboard. It is a picture of where the member
  will write, so the screenshot/thumbnail stays clean.
- A prompt taller than the page scrolls; the header and activity rail stay pinned.
- The thumbnail in the activity rail and on the program home is this page on one solid background,
  like the poll.

## `write-editor` — the Edit write form

One screen. Header style Back and link (back, title "Edit write", trailing **Done** that saves — lit
only when there is a change and the title is filled). While a field has the keyboard the purple done
check shows and pushes a dimmed Done left (`4882:11877`); the check drops the keyboard. Fields, top
to bottom:

1. **Title** — Field group (Text), label "Title", placeholder "What should members write about?",
   with "required" muted (type-body-sm, text/secondary, regular) at the right of the label row.
2. **Description** — Field group (Multiline), label "Description", placeholder "Add details about
   what to write and why", with "optional" muted at the right of the label row.
3. **Response required** — Toggle field. "When this is enabled, members can't move on until
   they've written a response."

That is all — no answers, no "Members can choose", no "Show results". It is the poll editor with
those parts removed; the header, field groups, hints, toggle, spacing and page ground are the
poll-editor's.

### States

- **Empty** (`4882:11845`): placeholders showing, Done dim.
- **Typing** (`4882:11877`): Title field in Text input Focus; done check + dimmed Done; keyboard up.
- **Ready to save** (`4882:11909`): title and description filled; Done lit.
- **Locked** (`4882:11941`): once any member has written a response. Title stays "Edit write",
  Done hidden. A notice at the top — "14 members have written a response" (pluralised: "1 member has
  written a response") / "A write activity can't be changed once members start writing. To ask
  something different, add a new write activity to the lesson." with the warning icon — the same
  notice as poll-editor's locked state. Fields and toggle dimmed and read-only, showing the saved
  values.

## Member writing (not a d2m screen)

Members write their response in the existing Notes editor (`note-editor`: C-001 MarkdownTextEditor,
C-002 FormatStrip, C-009 EditorNavChrome), the same one used for a new note from the tab bar's +
button. The activity title is shown as the note's title and the member writes beneath it. Hosting
that editor for an activity response is app wiring, not a new d2m view.

## Decided (owner, 2026-12-05)

1. Fields are Title, Description and Response required, nothing else.
2. Once members have written a response the activity can't be edited: the edit screen opens locked
   with a note, like the poll.
3. The members' page and the thumbnail use the poll's styling and layout.
4. Members write in the Notes UI used for a new note from the + button.
5. The members' page shows the Notes input in place without its chrome (caret + "Enter your
   thoughts").

## New for d2m

- Write zero state (also the rail thumbnail) — C-162 with a different icon and title; prefer
  parameterising C-162 (icon + title) over a copy.
- Write activity view — title + description (C-163's prompt) + the chrome-less Notes input.
- `write-editor` screen — poll-editor's header, Field groups (with the muted hints), Toggle field and
  locked notice.

Everything else reuses built components: Header (C-040), Field group (C-046), Text input (C-045),
Toggle field, the done check (C-159).

## Out of scope here

- Adding the Write tile to the New Activity picker (`activity-new`) — its own change.
- Where leaders read members' responses; the member's view after writing.
- Server model and endpoints; app wiring (views ship unwired, per ui2-shell D2/D29).
