# editor-thumb-and-bar — d2m request (activities-editor §55)

The reference for one `request_project_change` on `activities-editor`. It amends §55 (image-source-picker
D5 / D12, archived at `docs/features/_archive/image-source-picker/`). Owner-approved in chat 2026-12-12.

## Owner's words

> the "change image" should be a small thumbnail size of the selected image with a white border, same height as
> the "Image" button and to the right of the "Image" button if it's selected, if "Colour" or "Gradient" are
> selected then this thumbnail swatch goes away.

## What changes — the Background tool on text and Bible pages

Today (§55.2): with an image set and Image selected, the details rail shows a **Change image** C-035 FilterChip
(button type) above the wash swatches (C-094) and the opacity slider.

1. **The thumbnail replaces Change image.** When the selected background option is **Image** AND
   `State.pageImageURL` is not empty, a thumbnail of that image sits **in the option row itself**, immediately
   to the right of the **Image** option chip (the Gradient · Colour · Image C-106 ChipStrip, §10.3), with the
   strip's own chip gap between them. The Change image chip is removed.
   - **Size:** the same height as the Image option chip (the C-035 chip height in that strip); square.
   - **Look:** the image aspect-filled and clipped to the chips' corner radius (`radius-card`), with a
     **white border** (`color-white-100`, ~2 pt, drawn inside). The image comes from the preview module's image
     cache by `pageImageURL` (as the canvas background does); while unresolved, the chip ground
     (`color-activity-slide-placeholder` or the strip's blur) shows inside the border.
   - **Tap:** reports `onBackground(.moreImages)` then `onPickImage()` — exactly what Change image did.
   - **Accessibility:** a button labelled "Change image".
2. **Colour or Gradient selected → no thumbnail.** The row is just the three options, as today.
3. **Image selected with no image set** (the leader backed out of the chooser): unchanged — §55.1's
   **Choose image** chip under the row, no thumbnail, no wash, no slider.
4. **While `State.photoUploading`:** the thumbnail (or the Choose image chip, when no image is set yet) is
   disabled, carries the disabled trait, and shows a small spinner (C-076 ActivitySpinner) centred over it in
   place of the "Uploading…" label. With no image set yet the Choose image chip keeps reading "Uploading…".
5. **Unchanged:** the wash swatches (C-094) and the opacity slider stay where they are, under the row, shown
   only with an image set. Gradient and Colour details unchanged. Upload failure behaviour unchanged.
6. **Fixtures/samples:** image-set state now shows the thumbnail beside Image (no Change image chip);
   uploading-with-image shows the spinner over the thumbnail; no-image state unchanged.

## Out of scope for d2m

The cover page's Background panel is container-drawn (`CoverToolPanel`, ActivitiesEditorContainer.swift) and
gets the same treatment in the container; nothing in `CoverEditorScreen` changes.

## Strings

"Change image" (thumbnail's accessibility label), "Choose image", "Uploading…".
