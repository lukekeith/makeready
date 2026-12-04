# Poll activity — reference for d2m

Figma: Make-Ready-Mobile, page **UI v2.0**, section **Poll activity** (`4826:11362`).
The in-file notes card "Notes — Poll proposal" (`4829:12314`) carries the same content.

A poll is a new lesson activity type: one question, an optional description, and 2–6 answers that
members pick from. Two screens:

| Screen | What it is | Frames |
|---|---|---|
| `poll-activity` | The poll on the lesson canvas, drawn exactly as members see it | `4853:12224` zero state · `4832:11834` filled |
| `poll-editor` | The Edit poll form that opens when the leader taps the poll | `4829:11348` empty · `4829:11659` writing · `4829:11761` ready to save (scrolled, swipe) · `4852:42111` reordering · `4829:11947` locked |

## Flow

New activity → Poll adds a new poll to the lesson in its **zero state**. Tapping the poll opens the
**New poll** form. Save returns to the lesson, which now shows the poll as members see it. Tapping it
again opens **Edit poll**.

## `poll-activity` — the poll on the lesson canvas

- **Zero state** (`4853:12224`): question-mark icon in white 20%, "New Poll", then "Tap to edit" centred with the arrow centred below it (owner 2026-12-03). The same view is the
  poll's **thumbnail** in the lesson's activity rail, including when the leader leaves before adding
  anything.
- **Filled** (`4832:11834`): the question (Bold 26/32), the optional description (Regular 16/22,
  text/secondary, omitted when empty), a "Choose one answer" / "Choose all that apply" hint, then one
  Radio row per answer (16pt title). **Nothing is selected** in the leader's view. No eyebrow and no
  edit hint (removed by the owner).
- A poll taller than the page scrolls; the header and activity rail stay pinned.
- **Results are not shown inside the activity.** They appear on the lesson home or the enrollment home
  (designed separately, later).

## `poll-editor` — the Edit poll form

One screen, no wizard. Header style Back and link (back, title "Edit poll", trailing **Done** that saves —
lit only when there are changes that can be saved; owner 2026-12-03). While a field has the keyboard the
purple done check shows and pushes a dimmed Done left; the check drops the keyboard. Fields, top to bottom:

1. **Question** — Field group (Text), "What would you like to ask?", with "required" muted at the right of the label row.
2. **Description** — Field group (Multiline), with "optional" muted at the right of the label row.
3. **Answers** — 2 to 6, required. See *Answer rows* below. "+ Add answer" link button with the helper
   "2 to 6 answers"; the link is hidden at 6.
4. **Members can choose** — Radio: *One answer* ("Members pick the single answer that fits best.") /
   *Several answers* ("Members can pick every answer that applies.").
5. **Response required** — toggle field. "When this is enabled, members can't move on until they've
   answered the poll." Sits below *Members can choose*, above *Show results* (owner 2026-12-03).
6. **Show results** — toggle field. "After answering, members see how the whole group voted." Results
   are shown on the lesson or enrollment home, not in the activity.
7. **Save** — Page button, Muted until the question and at least two answers are filled.

### Answer rows (new)

- At rest each answer is a **plain row**: Card/Background fill, 8 radius, 44 tall, a drag handle
  (IBM *Draggable*, text/secondary) on the left, the answer text (14/24, white) filling the rest.
- **Tap a row** → only that row becomes the existing Text input (Has value + Focus), full width, no
  handle (`4829:11659`, third answer). Leaving it returns it to a plain row.
- A new poll starts with two placeholder rows, "Answer 1" / "Answer 2", in text/secondary
  (`4829:11348`); tapping one opens it for typing.
- **Drag the handle to reorder** (`4852:42111`): the lifted row gets a drop shadow and floats over a
  dashed slot (layout/border) where it will land.
- **Swipe a row left to delete**: the row is wrapped in **C-142 SwipeActions** with a trailing
  Delete, so it looks and behaves like every other swipe in the app (circle action, rests open on a
  half swipe, full swipe deletes on release). Tapping Delete removes the answer at once — answers are
  draft content until Save. There is no × button. Swipe is off when only two answers remain. (Owner
  ruling 2026-12-02; the red block once drawn in `4829:11761` is superseded.)
- **Editing ends** on focus loss or Return; an emptied answer shows its placeholder again. Resting
  rows have no pressed look.
- **Reorder ownership**: the row reports drags that start on its handle; the poll-editor list moves
  rows, draws the lifted row and the drop slot, and commits the order.

### Locked (`4829:11947`)

Once any member has answered, the poll can't be changed. Title "Poll"; a note "14 members have
answered — A poll can't be changed once members start answering. To ask something different, add a
new poll to the lesson."; every control dimmed and read-only; answer rows have no handles and no
swipe; no Save and no "+ Add answer".

## Decided (owner, 2026-12-02)

1. No editing once members answer (locked state above).
2. Leaders see everything, including who picked each answer; members see totals. Results live on the
   lesson home or enrollment home, not in the activity.
3. Radio dots for both One answer and Several answers.
4. Server: a new Poll activity type plus a responses table that records who picked what — built in
   `/server`, not by d2m.
5. Show results: when on, members see the group's totals on the lesson or enrollment home after
   answering.

## New for d2m

- Poll zero state (also the rail thumbnail).
- Answer row (plain / editing / dragging / swiped).
- Poll activity view (question + description + choose hint + Radio rows).

Everything else reuses built components: Header, Toggle field, Field group (Text, Multiline), Text
input, Link button, Radio, Page button.

## Out of scope here

- Adding the Poll tile to the New Activity picker (`activity-new`) — its own change.
- Results on the lesson / enrollment home.
- Server model and endpoints; app wiring (views ship unwired, per ui2-shell D2/D29).
