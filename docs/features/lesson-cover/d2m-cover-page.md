# CoverPage and the editor's cover tool strip (d2m request)

Reference: `docs/features/lesson-cover/SPEC.md` (§Decisions D4, D5, D6, D7, D8, D9, D13). Figma 4938:45185 for the four layouts. `CoverTheme` and `CoverThemePicker` already exist (the Edit lesson request).

## Requests (page first, then the strip)

1. **New component `CoverPage`** (new C-### row), `iphone/MakeReadyUI/CoverPage.swift`
2. **The editor's tool strip for a cover** (where d2m places it): the tools below, no others

## Interfaces

- `CoverPage` takes a `State`: `theme` (`CoverTheme`), `eyebrow`, `title`, `subtitle` (strings, already resolved by the caller), `eyebrowStyle`, `titleStyle`, `subtitleStyle` (each a `CoverPage.TextStyle`: `font`, a font-key string or nil, and `color`, a hex string or nil), `background` (`ActivityCanvas.Background`, the ground: `iphone/MakeReadyUI/ActivityCanvas.swift:31-95`), `mode` (`CoverPage.Mode`: `player`, `editor`, `thumbnail`).
- Callback `onTapText` takes a `CoverPage.Slot` (`eyebrow`, `title`, `subtitle`); default no-op.
- `CoverPage.titlePlaceholder` = "Title", `CoverPage.subtitlePlaceholder` = "Subtitle".
- The cover tool strip: tools `text`, `font`, `colour`, `background`, `theme`, in that order, each a callback. No drag, resize, rotate, size, weight, effect, animation or add-object tool (D6).
- `CoverToolStripFixture.toolIds()`: d2m's capture fixture; returns the strip's tool ids in order, as strings: `["text", "font", "colour", "background", "theme"]`.
- Capture cases for `CoverPage`: all four themes x three modes (twelve captures), in `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift`.

## Behaviour

- The theme alone sets each text's position, alignment, size and weight, per Figma 4938:45185 (D5):
  - `middle`: left-aligned, vertically centred, eyebrow above the title.
  - `top`: title and subtitle top-left, eyebrow bottom-left.
  - `center`: title and subtitle centred, eyebrow bottom-centre.
  - `bottom`: eyebrow top-left, title and subtitle bottom-left.
- An empty `title` shows "Title" in `editor` and `thumbnail`, and no title line in `player`. An empty `subtitle` shows "Subtitle" in `editor`, and nothing in `player` and `thumbnail` (D8).
- Nothing on a cover can be dragged in any mode (D6).
- Unset font and colour draw the default face in `#FFFFFF` (D13).

## Rulings quoted

- D4: a cover's background is the ordinary envelope `background`: colour, blob gradient, image with focal point, wash overlay, edited with the existing Background tool.
- D5: four themes; the theme alone sets each text's position, alignment, size and weight.
- D6: on a cover the editor edits the three texts, each text's font face and colour, the background, and the theme. No drag, resize, rotate, size, weight, effect, animation or add-object tool.
- D7: `eyebrow` null means automatic "DAY n"; the caller resolves it before it reaches `State`.
- D8: the title is the lesson title; blank or "Day n" shows the placeholder "Title" in the editor and leader screenshots, no title line in the player. Subtitle starts empty, placeholder "Subtitle", hidden in the player while empty.
- D9: the editor's Theme tool re-lays the cover out; texts, fonts, colours and background are kept.
- D13: defaults: background solid `#1C1C1E`; all three texts in the default face, colour `#FFFFFF`.
