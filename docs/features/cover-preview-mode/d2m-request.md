# cover-preview-mode — d2m request

Owner ruling, 2026-12-12 (Luke, lesson editor walk of lesson-cover):

> "in the edit lesson UI, the cover page should not be editable until tapped, just like every other activity"
>
> "editing the text on the cover should work exactly like editing text on the text activity, the only difference is that it can't be repositioned. Just make sure that the stacked text stays stacked, that way if the title is three lines, the subtitle stays below. So the title and subtitle exist in their own flow."

Ruled with the owner the same day:

- **Styling stays lesson-cover D6.** A cover text offers font face and colour only. The theme alone sets each text's position, size, weight and alignment. Nothing on a cover moves, resizes or rotates. No size, weight, alignment, line height, highlight, animation or effect tool.
- **The ✓ returns to Preview**, as the ✓ at the right of a text page's control bar does (`activities-editor` §41.5, `ActivitiesEditorScreen.pageControlBar`).

The container (`ActivitiesEditorContainer`, app code, not d2m) owns Preview: in Preview it draws C-173 in `player` mode with no strip, and a tap anywhere enters Edit. This request covers only what Edit draws.

## C-173 CoverPage — in-place editing in `editor` mode

Today, in `editor` mode, a tap on a text fires `onTapText(slot)` and the container opens a separate Text panel with its own field. Instead, the text being edited is edited **in place on the page**, the way C-092 CanvasTextObject edits a text-activity object: the text stays where the theme draws it, shows the caret, takes the keyboard, and wraps as it is typed.

- One text at most is being edited at a time. Which one is a prop (R-01, R-02): `editingSlot: CoverPage.Slot?`, default `nil` (nothing being edited; today's look).
- The typed value goes out through a change callback beside it (R-01): `onChangeText: (CoverPage.Slot, String) -> Void`, no-op default. The texts stay controlled by `eyebrow`, `title`, `subtitle`.
- `onTapText(slot)` keeps firing on a tap on a text that is not being edited; the container then sets `editingSlot`.
- A text being edited that is empty shows its placeholder as C-092 does while editing (title "Title", subtitle "Subtitle"; the eyebrow's automatic "DAY n" is resolved by the caller, lesson-cover D7).
- **Stacking holds.** Title and subtitle stay one stacked block in every theme (the existing `titleBlock`): as the title grows to more lines while typing, the subtitle moves down beneath it. The eyebrow keeps its theme position.
- Size, weight, alignment and position are still never props (§4).
- `player` and `thumbnail` modes are unchanged: no caret, no taps, and `editingSlot` is ignored.
- Use C-092's own editing state for the text being edited rather than a new text-input view, so editing looks and behaves exactly as it does on a text page.

## cover-editor screen — the strip's two states and the ✓

Today the strip holds five tools: Text, Font, Colour, Background, Theme. Change it to two states, chosen by the screen's input:

| Nothing being edited (`editingSlot == nil`) | A text being edited |
|---|---|
| Background · Theme · ✓ | Font · Colour · ✓ |

- Remove the **Text** tool and `onText`.
- The ✓ is the same control the text page's control bar uses at its right end: `checkmarkCarbon`, labelled as `ActivitiesEditorScreen.doneEditingLabel`. It fires a new `onDone` closure (no-op default). The container decides what it means: with a text being edited it ends that edit; with nothing being edited it returns to Preview.
- Font and Colour act on the text being edited (the container presents their panels, as today).
- The screen forwards `editingSlot` and `onChangeText` to C-173.
- The strip keeps its geometry and position (§2); only its contents change.
- The keyboard: while a text is edited, the container lifts the page so the text stays above the keyboard. Nothing in the screen is needed for that unless d2m finds the strip must ride the keyboard, in which case follow what `activities-editor` does for its control bar.

## activities-editor — the header while a cover text is edited (owner walk, 2026-12-12)

> "The pageHeader should change to have a "cancel" top left and the purple circle with the checkmark on the right to save and dismiss the keyboard."

The cover rides the poll slot (§37), so today the header stays the Idle `backAndLink` header while a cover text is typed. While a cover text is being edited in place, the header shows **exactly what it shows while a text-activity text is being typed**: **Cancel** at the left and the purple **C-159 DoneCheck** at the right.

- A new `State` input, `coverTextEditing: Bool = false`, turns it on. It is only ever true while `canvasContent` is the cover's slot.
- Cancel fires the existing `onCancel`; the DoneCheck fires the existing `onDone`. The container decides what each means: Cancel reverts the text being edited to what it was when editing started and ends the edit; the check keeps what was typed, saves, ends the edit and dismisses the keyboard.
- Nothing else on the screen changes. With `coverTextEditing` false the header is as today.
