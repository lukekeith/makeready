# Edit lesson: Cover sheet toggle and theme picker (d2m request)

Reference: `docs/features/lesson-cover/SPEC.md` (§Decisions D1, D5, D9, D10, D13). Figma 4938:45185 for the thumbnails.

## Requests (picker first, then the screen)

1. **New component `CoverThemePicker`** (new C-### row)
2. **Edit lesson screen** (`new:edit-lesson`, or a variant of `iphone/MakeReadyUI/Screens/Fields/EditTextSingleFieldScreen.swift`; d2m's call)

## Interfaces

- `CoverTheme`: a String-raw enum in MakeReadyUI, cases `middle`, `top`, `center`, `bottom` in that order (the wire values, D5).
- `CoverThemePicker`: takes `selected` (a `CoverTheme`), `enabled` (flag, default true) and `onSelect` (callback taking a `CoverTheme`).
- Edit lesson screen `State` gains `coverOn` (flag), `coverTheme` (`CoverTheme`), `coverToggleEnabled` (flag); callbacks `onCoverToggle` (takes a flag) and `onCoverTheme` (takes a `CoverTheme`). Title field, Save, Back and the inline error stay as `EditTextSingleFieldScreen` draws them.
- The D10 confirm is a typed `Route` overlay the container presents; the screen exposes no confirm of its own.
- `EditLessonFixture.state()`: the capture fixture for the screen's default state, returning its `State` (coverOn false, coverTheme `.middle`).

## Behaviour

- Under the title field: C-164 ToggleField, title "Cover sheet", helper "Adds a cover sheet at the start of this lesson. It always comes first." (D1)
- While `coverOn`, four 60x95 thumbnails from Figma 4938:45185 sit beneath it, left to right `middle`, `top`, `center`, `bottom`, the selected one outlined white; when off, they are not drawn (D1, D5).
- The picker shows `middle` selected for a new cover (D13).

## Rulings quoted

- D1: Edit lesson shows, under the title field, a C-164 ToggleField titled "Cover sheet" with the helper text above. While on, the four themes show beneath it with the current one outlined.
- D5: `middle` (left-aligned, vertically centred, small line above the title), `top` (title and subtitle top-left, small line bottom-left), `center` (title and subtitle centred, small line bottom-centre), `bottom` (small line top-left, title and subtitle bottom-left).
- D9: theme changes in the picker (saved with Save) and in the editor's Theme tool.
- D10: the off-confirm is "Remove the cover sheet? Its subtitle and background will be lost." (Remove / Keep), presented by the container.
- D13: new cover defaults: theme `middle`, background solid #1C1C1E.
