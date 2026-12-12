# image-source-picker — d2m request

The reference for one `request_project_change` covering two subjects. Binding rulings are in
`SPEC.md` §Decisions on this branch (D5, D8, D9, D11, D12, D13); this file restates what d2m
must land so the request carries no pasted spec text.

## Subject 1 — C-040 `PageHeader`: a title-menu variant (D8, D11)

A **general** variant (not named or styled for media): a header whose title is a dropdown.

- **Layout:** the back glyph leading (as `default` today, same `onLeading`), then the title text
  **left-aligned** beside it, followed by a `chevron.down` glyph. No trailing controls required.
- **Tap on the title** opens a dropdown anchored under the title listing the menu items in order,
  with a check on the currently selected item. Picking an item reports its id and closes the menu.
- **Inputs:**
  - `menuItems` — an ordered list, each an `id` and a `label`
  - `selectedMenuID` — the id of the current item; the title text is that item's label
  - `onMenuSelect` — reports the picked item's id
  - an accessibility label for the title control (the consumer passes e.g. "Image source, Photos")
  - the existing `onLeading`
- Every existing style and consumer renders unchanged.
- Fixture / preview: two items "Photos" · "Media library", "Photos" selected; and the menu-open state.

## Subject 2 — `activities-editor` §54: the Background panel's Image option (D5, D9, D12, D13)

Text and Bible pages' Background → Image. Replace the sideways rail with:

1. **No background image set, Image chosen:** the screen reports `onBackground(.moreImages)` **once**
   and calls `onPickImage()` (the container pushes the chooser). Under the selected Image option
   the panel shows one **Choose image** chip (C-035 FilterChip, button type) that reports
   `.moreImages` + `onPickImage()` again — no wash swatches, no opacity slider.
2. **Image set:** a **Change image** chip (C-035 FilterChip, button type) that reports `.moreImages`
   + `onPickImage()`, then under it the wash swatches and opacity slider exactly as today.
3. **While `State.photoUploading`:** whichever chip shows (Choose image or Change image) reads
   **Uploading…** and is disabled.
4. **Removed:** the Photos chip, the library thumbnails, the Media library chip,
   `State.libraryImages`, `State.hasMoreImages` (and the `LibraryImage` element type if nothing else
   uses it). `BackgroundCommand.image(_)`, `.photoLibrary` and `.loadMoreImages` are no longer sent
   by the Image option — remove the cases or leave them unsent, d2m's call; the container treats any
   unsent case as a no-op.
5. Choosing Gradient or Colour behaves as today.
6. Sample/fixture updated: a no-image Image-selected state (Choose image), an image-set state
   (Change image + wash), and an uploading state.

## Strings

"Photos", "Media library", "Choose image", "Change image", "Uploading…", "Image source, <name>".
