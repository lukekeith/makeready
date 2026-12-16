# d2m request: the six views read the served design catalogue (member-preview D11)

Handover request. The editor's pickers and renderers and the native viewer move from the id-keyed Swift
catalogues to the served catalogue (C5). Nothing here is a contract change: the app side is already at HEAD.

## The six files (all under `packages/iphone/MakeReadyUI/`)

1. `packages/iphone/MakeReadyUI/TextTheme.swift` (C-175)
2. `packages/iphone/MakeReadyUI/CoverPage.swift` (C-173)
3. `packages/iphone/MakeReadyUI/ActivityCanvas.swift`
4. `packages/iphone/MakeReadyUI/Screens/Activities/CoverEditorScreen.swift`
5. `packages/iphone/MakeReadyUI/Screens/Activities/ActivitiesEditorScreen.swift`
6. `packages/iphone/MakeReadyUI/FlowThemeStyle.swift`

## Target shape

- `TextTheme` is `Decodable` (decodes a `DesignCatalogue.TextThemeEntry`-shaped object). Its `textCase`,
  `lineHeight` and default `lineArt` are data held per tier (short, medium, long), not id-keyed switches.
  Test the app will run: decoding `{"id":"x","textCase":"upper","lineHeight":1.4,"decorations":[]}` gives
  `textCase == .upper` and `lineHeight == 1.4`.
- `CoverPage` takes the `CoverDesign` passed in, instead of reading `CoverDesign.of(theme)`.
  `CoverDesign.resolve(id:in:)` returns the design for an id in a catalogue; an unknown id returns `middle`.
- `ActivityCanvas`, `CoverEditorScreen`, `ActivitiesEditorScreen` and `FlowThemeStyle` read text themes,
  Bible themes and cover designs from a passed-in catalogue.
- A view receives the catalogue as a parameter (a `DesignCatalogue` value passed in), defaulting to
  `.builtIn`. Views never read `AppState`; the containers under `packages/iphone/MakeReady/UI2/` pass
  `AppState.shared.designCatalogue`. Pickers list `drawableTextThemes`, `drawableBibleThemes` and
  `drawableCoverDesigns`.

## D11's unknown-value rule (verbatim)

A served entry carrying a value this build cannot draw — a decoration kind, verse style, cite placement,
background kind or line-art key it doesn't know — is left out of its pickers; a page already carrying it
draws its stored styles without that element; an unknown cover id draws as `middle` (today's behaviour).

## What exists at HEAD (Task 14), to consume

File: `packages/iphone/MakeReady/State/Models/DesignCatalogue.swift`

- `struct DesignCatalogue: Codable, Equatable` { `version: String`, `textThemes: [TextThemeEntry]`,
  `bibleThemes: [BibleThemeEntry]`, `coverDesigns: [CoverDesignEntry]` }; `static let builtIn`;
  `static let builtInVersion = "built-in"`; `drawableTextThemes`, `drawableBibleThemes`,
  `drawableCoverDesigns` (entries with `drawable == true`, served order).
- `DesignCatalogue.Known`: the sets of values this build draws (`textDecorations`, `textBackgrounds`,
  `bibleBackgrounds`, `bibleDecorations`, `verseStyles`, `citePlacements`, `coverFamilies`,
  `drawable(_ drawing:)`).
- `TextThemeEntry` (Identifiable): `id, name, font, weight, italic, ink, accent, sizes: [Double]`
  (short, medium, long), `alignments: [String]`, `zone: Zone`, `panelInset`, `background: TextBackground`,
  `decorations: [Decoration]`, `textCase: [String]` (`none`/`upper`/`lower` per tier), `lineHeight: [Double]`,
  `needsPhoto`, `lineArt: Drawing?`, `drawable`.
- `BibleThemeEntry` (Identifiable): `id, name, family, font, weight, italic, ink, accent, sizes, alignments,
  verse, cite, citeFont, citeSmallCaps, dropCap, padding, lineHeight, background: BibleBackground,
  decorations: [String], badgeInk, panel, split, band, needsPhoto, lineArt: Drawing?`, `drawable`.
- `CoverDesignEntry` (Identifiable): `id, family, solidColor, wash: CoverWash?, starterStockId, baseColor,
  eyebrow/title/subtitle: CoverSlot, lineArt: Drawing?`, `drawable`.
- Supporting: `Drawing` (`artKey, kind, w, h, strokes: [LineArtStroke], color, tones, x, y, width, rotation`),
  `Zone`, `GradientBlob`, `Decoration` (`kind, color, opacity, topBorder`), `TextBackground`,
  `BibleBackground`, `CoverSlot` (`font, weight, italic, size, color, uppercase, anchor, lineHeight`),
  `CoverWash`.
- The loaded catalogue lives in `AppState.designCatalogue` (`packages/iphone/MakeReady/State/AppState.swift`),
  loaded by `packages/iphone/MakeReady/State/Actions/DesignCatalogueActions.swift`.
