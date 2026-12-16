//
//  ActivitiesEditorScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen activities-editor in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: GET /api/lessons/:id/draft ·
//  PUT /api/activities/:id · POST /api/lesson-versions/:id/activities ·
//  DELETE /api/activities/:id · POST /api/organizations/{organizationId}/media/upload
//  (the new model's routes, specified by the server work — §5).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Activity Editor — "The purpose of this screen is to create new text activity." The leader's
/// edit-in-place canvas over the activity document (§5): a tap anywhere on the canvas starts a
/// text object (§3), the tool row styles the edited object, and every text on the page, a Bible
/// passage included, is a movable C-092 (D55).
///
/// §2 Units (D1): every figure on the page — object transforms, the edit slot, the handles, the
/// guides, the slider's position — is in width units; C-091 scales its page by width ÷ 440. The
/// header, the bottom container, the panels and the chips stay in points.
///
/// Composed only of §4's C-040 PageHeader, C-091 ActivityCanvas (→ C-092 CanvasTextObject, the
/// Selection row's C-102 IconButton + C-105 Button), C-093 TextSizeSlider, and §10's rail stack:
/// C-081 ActivityNavBar (→ C-061, C-021) as the chips rail, the tool row of C-102 IconButtons, and
/// the middle and top rails of C-106 ChipStrip (→ C-035), C-094 TextColorPalette (→ C-095, C-096,
/// C-097), C-102, C-105 and C-045 TextInput. No tool presents a sheet (§10.1). Standalone:
/// `identifiedFrom` is null, so no D7 template applies.
struct ActivitiesEditorScreen: View {

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State: Equatable {
        /// §36.5: which of the attached video's overlays is up.
        enum VideoOverlaySeed: String {
            case none, menu, confirm
        }

        /// §3 Modes: `idle` · `editing` · `highlighting` · `manipulating`.
        var editorMode: String
        /// The tool open at first (§3 Tools): a panel — `color` · `font` · `animation` — a sheet —
        /// `background` · `actions` — or `highlight` · "" (none).
        var openTool: String
        /// §2 item 5 (first slice): tools 5 and 6 and the eyedropper are hidden unless set.
        var showsHighlightTool: Bool
        var showsEffectsTool: Bool
        var showsEyedropper: Bool
        /// C-081 `slides` ids, in lesson order (Idle).
        var slideIDs: [String]
        /// C-081 `slides` VoiceOver labels, parallel to `slideIDs` (never rendered).
        var slideLabels: [String]
        /// C-081 `slides` screenshots, parallel to `slideIDs`: each chip's image URL, resolved from
        /// `Ui2ImageCache` like `lessonSlideImages` ("" or not yet cached = none → the empty C-061
        /// chip; OQ-C-081-6). A short array leaves the rest empty.
        var slideImages: [String] = []
        /// C-081 `activeID` — this activity's slide.
        var activeID: String
        /// `State.objects` (§9.1): the C-092 objects the container passes in and the screen
        /// displays, as parallel arrays: text, font key, colour `#RRGGBB` (§9.2; "" = the §3
        /// default), weight (`regular` · `medium` · `bold`), size in wu, alignment, list style,
        /// first list number, centre in wu, scale, rotation in degrees and layout width in wu
        /// (0 = the 392 wu edit slot). A short array takes the §3 default. The edited object is
        /// one of them (`editingIndex`).
        var objectTexts: [String]
        var objectFonts: [String]
        var objectColors: [String]
        var objectWeights: [String]
        var objectSizes: [Double]
        var objectAlignments: [String]
        var objectListStyles: [String]
        var objectStartNumbers: [Int]
        var objectXs: [Double]
        var objectYs: [Double]
        var objectScales: [Double]
        var objectRotations: [Double]
        var objectWidths: [Double]
        /// Each object's measured height in wu, seeding `contentExtent`: a capture renders in one
        /// layout pass, before the screen's own measurement can land. Live, the measurement wins.
        var objectHeights: [Double]
        /// §3 Editing (§9.1): the index in `objects` of the edited object, drawn alone at the edit
        /// slot (text "" shows the placeholder, OQ-014); −1 = none.
        var editingIndex: Int
        /// `background` (§2 item 3, D4): page colour #rrggbb ("" = `color-background-alt`), image
        /// URL ("" = none), its `focal` 0–1, and the wash colour #rrggbb and opacity.
        var pageColorHex: String
        var pageImageURL: String
        var pageImageFocalX: Double
        var pageImageFocalY: Double
        var pageWashHex: String
        var pageWashOpacity: Double
        /// A Bible passage added as one block (D55): one C-092 with `listStyle=bibleVerse`, one
        /// item per verse, numbered from `firstVerse`. Empty = none.
        var verseTexts: [String]
        var firstVerse: Int
        /// Highlights as parallel arrays: id, the object index (the passage object follows the
        /// objects above), and the UTF-16 range in that object's text (D7).
        var highlightIDs: [String]
        var highlightObjects: [Int]
        var highlightStarts: [Int]
        var highlightEnds: [Int]
        /// The selected highlight (OQ-012: the Selection row shows only while one is); "" = none.
        var selectedHighlightID: String
        /// `actions[]` (D8) as parallel arrays: id, kind, label, placement (`inline` · `pinned`)
        /// and the payload prefill — the kind's first field (title, prompt or URL) and the body.
        var actionIDs: [String]
        var actionKinds: [String]
        var actionLabels: [String]
        var actionPlacements: [String]
        var actionValues: [String]
        var actionBodies: [String]
        /// §3 Manipulating: the 1 px centre guide and the "Drag to delete" target.
        var centerGuide: Bool
        var deleteTargetShown: Bool
        /// §31.7 (D48): previews only — the target drawn armed (1.15×) with `deleteTargetShown`.
        var deleteTargetArmed: Bool = false
        /// §3 Saving: the commit's background write is in flight (D39) — no visual change.
        var saving: Bool
        /// §3 Error: the save failed and the "Couldn't save activity" alert is up.
        var saveFailed: Bool
        /// §9.4 Load-failed: the container could not load the activity — the Idle header (back
        /// only), no canvas, no bottom container; the banner, then back after 2 s.
        var loadFailed: Bool
        /// §9.3 (owner ruling 2026-11-08): the Idle header's Done — `false` muted and not
        /// tappable, `true` enabled and calling `onDone`. The container sets it on unsaved changes.
        var canSave: Bool = false
        /// §10.3 / §10.8: the Background rail's selected option, derived by the container —
        /// `gradient` · `colour` · `image`.
        var backgroundOption: String = "colour"
        /// §10.8 `gradient` (`02` §5, D1/D17): drawn through C-091 in every mode; nil = none.
        var gradient: Gradient?
        /// §10.3 / D13: the 12 palettes, each a list of `#RRGGBB` (base first, then blob colours).
        var palettes: [[String]] = []
        /// §10.9 (OQ-activities-editor-43): the Actions top rail's field drawn focused —
        /// `label` · `value` · `body` · "" (none). A preview seed; live, focus is the field's own.
        var focusedActionField: String = ""
        /// §14.1 (owner ruling 2026-11-09, D26–D28): what the area between the header and the
        /// chips rail shows — `activity` (the editable canvas) · `typeGrid` (C-086 in place of the
        /// canvas) · `readOnly` (a kind the editor can't edit, drawn as a member sees it).
        /// §35.1 (video-recorder D18): `videoRecorder` (the container's inline recorder in the
        /// `videoRecorder` slot) · `videoPending` (the local poster frame, "Uploading…").
        /// §37.1 (poll-activity D18): `poll` (the container's poll page in the `pollPage` slot).
        /// §38.1 (write-activity D15): `write` (the container's write page in the `writePage` slot) —
        /// never routed through `poll`.
        /// §39.1 (youtube-activity D17): `youtube` (the container's YouTube page in the
        /// `youtubePage` slot, between the editor's header and chips rail, which both stay).
        var canvasContent: String = "activity"
        /// §14.3 `typeGrid`: C-086 `unavailableTypes` as raw case names — the dimmed, inert tiles.
        var unavailableTypes: [String] = []
        /// §14.3 `typeGrid`: C-086 `pendingType` as its raw case name — the create in flight;
        /// "" = nil (interactive).
        var pendingType: String = ""
        /// §14.3 `readOnly`: the activity's kind — `video` · `youtube` · `write` · `poll`.
        var readOnlyKind: String = "video"
        /// §14.3 `readOnly`: the activity's title; "" = the kind's C-086 title.
        var readOnlyTitle: String = ""
        /// §14.3 `readOnly`: the poster drawn as the page's image; "" = none.
        var readOnlyPosterURL: String = ""
        /// §35.2 `videoPending`: the pending video's poster frame (a local file URL the container
        /// seeds into `Ui2ImageCache`); nil = a neutral ground.
        var videoPendingPosterURL: URL? = nil
        /// §35.3: a preview seed — the attached video's menu drawn open (as `videoOverlaySeed` `.menu`).
        var replaceVideoMenuOpen: Bool = false
        /// §36.5: a preview seed — the attached video's hold menu or delete confirm drawn open.
        /// Live, both are the screen's own.
        var videoOverlaySeed: VideoOverlaySeed = .none
        /// §36.5: the "Delete video everywhere" toggle is enabled; read live while the confirm is open.
        var deleteEverywhereEnabled: Bool = false
        /// §36.5: the line under the confirm's title; "" = none. Read live.
        var deleteEverywhereNote: String = ""
        /// Owner walk 2026-11-25: the toggle's value; drawn off while not enabled.
        var deleteEverywhereOn: Bool = false
        /// Owner walk 2026-11-25: the attached video is playing — the play glyph hides.
        var videoPlaying: Bool = false
        /// Owner walk 2026-11-25: the attached video's scrubber, above the activity nav.
        var videoElapsed: TimeInterval = 0
        var videoDuration: TimeInterval = 0
        var videoScrubberVisible: Bool = false
        /// §36.6 (D14): Review offers Save — the header's trailing control is the C-159 check.
        var reviewSaving: Bool = false
        /// §50.1: a cover text is being edited in the cover's slot (the `poll` hosted page, §37) —
        /// the header shows Cancel and the C-159 check. `false` is the header as before.
        var coverTextEditing: Bool = false
        /// §51.1: the page hosted in the poll slot (the container's cover Preview) follows a sideways
        /// swipe exactly as §47 moves the canvas page. `false` is the poll slot as before (no swipe).
        var coverPreview: Bool = false
        /// §51.2: the previous page is the cover — the incoming page on that side is the container's
        /// `coverNeighbour` view, not the blank ground of §47.6.
        var previousIsCover: Bool = false
        /// §47.6 (Every activity behaves the same outside Edit, rule 2): the previous / next activity is a
        /// kind the container hosts (poll, write, YouTube) — the incoming page on that side is the
        /// container's `hostedNeighbour(side)` view in the page area, not the blank ground.
        var previousHosted: Bool = false
        var nextHosted: Bool = false
        /// §53.1: the hosted YouTube page (`canvasContent == "youtube"`, §39) follows a sideways swipe
        /// exactly as §47.1 / §51.1 move a page. `false` is the YouTube slot as before (no swipe).
        var youtubePreview: Bool = false
        /// §37 / §38 + §47 (Every activity behaves the same outside Edit, rule 1): the hosted poll /
        /// write page follows a sideways swipe exactly as §53 moves the YouTube page, its neighbours
        /// drawn beside it. `false` is the slot as before (no swipe).
        var pollPreview: Bool = false
        var writePreview: Bool = false
        /// §51.3: the cover is being edited — the Idle `backAndLink` header's Done is enabled whatever
        /// `canSave` says and fires `onDone`. `coverTextEditing` (§50) still wins while a text is typed.
        var coverEditing: Bool = false
        /// Owner 2026-12-14 (editor-cancel-save): the page differs from how it was when Edit began — the header's
        /// trailing action reads "Save" instead of "Done". The container sets it; `false` outside Edit.
        var editChanged: Bool = false
        /// §35.1 `videoRecorder` (video-recorder P3): the header and the chips fade out while the
        /// inline recorder records; the layout keeps its place.
        var videoRecorderHidesChrome: Bool = false
        /// §18.8 (D32, D33): in Manipulating, the object drawn as the one being dragged — its
        /// active guides are `snapPosition`'s at its seeded position, and C-091's reserved zones
        /// draw only while its box enters one. −1 = none (the snap-centre / -edge / -gap previews).
        var snapIndex: Int = -1
        /// §20.1: each object's id, parallel to `objectTexts` — what `highlightingObjectID` names.
        var objectIDs: [String] = []
        /// §20.1 / §20.2: the object in highlighting mode — drawn at full size with its spans;
        /// nil = none (the text activity's Highlighting, unchanged).
        var highlightingObjectID: String?
        /// §21.1 (D26): the page's height in wu. Above 956 the page scrolls vertically inside the
        /// canvas (header and tool stack fixed) and the background fills the whole height; at or
        /// below 956 nothing changes (§11).
        var pageHeight: CGFloat = 956
        /// §25 (D35): the tone of every tool bar icon, Idle and editing — `.light` today's colours,
        /// `.dark` `color-black`. The container computes it from the page background (WCAG
        /// relative luminance ≥ 0.5 → `.dark`); the screen only takes it. §27.1 (D38): `ToolbarTone`
        /// is the top-level type the components share.
        var toolbarTone: ToolbarTone = .light
        /// §41.1 (activity-preview-edit): `""` today's behaviour · `preview` the page as members see
        /// it · `edit` in-place editing. Text and Bible pages only; every other `canvasContent`
        /// ignores it.
        var pageMode: String = ""
        /// §43 (activity-preview-edit D5): the page is a stack of blocks. In `preview` / `edit` it tells
        /// an empty Bible page (no blocks yet) from a text page.
        var blockPage: Bool = false
        /// §41.1: a Bible page's stack, in page order, each block at the frame the container laid out.
        var blocks: [Block] = []
        /// §41.1: the selected and the typed block's id; "" = none.
        var selectedBlockID: String = ""
        var typingBlockID: String = ""
        /// §41.1: the values the page control bar shows — padding in wu, `top` · `center` · `bottom`.
        var pagePadding: CGFloat = 32
        var pageVerticalAlignment: String = "top"
        /// §41.5 (D20): Add verse, and Add text · Add spacer · tap-to-insert, are within the limits.
        var canAddVerse: Bool = true
        var canAddBlock: Bool = true
        /// §41.7: a text page's object extent in wu, WITHOUT inline action rows; nil = measured here.
        var textContentExtent: ClosedRange<CGFloat>?
        /// §41.3: what Preview draws of a text object beyond today's inputs, parallel to
        /// `objectTexts` (a short array = none): the label box (`none` · `solidDark` · `solidLight`),
        /// the effect (`none` · `sparkle` · `neon` · `shimmer` · `pixel`) and the inline marks.
        var objectLabels: [String] = []
        var objectEffects: [String] = []
        var objectMarks: [[CanvasTextObject.Mark]] = []
        /// §47.6: the neighbouring activities' own pages, drawn read-only while a Preview swipe shows
        /// them — zero or one element each, only the first is used; empty = a blank page.
        var previousPage: [State] = []
        var nextPage: [State] = []
        /// §47.7: previews only — a swipe frozen part-way, wu; negative = towards the next page.
        var previewSwipeOffset: CGFloat = 0
        /// Owner 2026-12-10: the page control bar's Actions tool shows only when set. The container
        /// clears it where page actions are not supported yet (Bible pages); the feature stays.
        var showsActionsTool: Bool = true
        /// §55.3 (kept from §54.4): a photo is uploading — the Image option's chip (Choose image or
        /// Change image) reads "Uploading…", reports no taps and carries the disabled trait.
        var photoUploading: Bool = false
        /// §59.1 (text-themes D18): the page control bar's Theme tool, first — shown only when set.
        /// The container sets it on canvas `text` pages; off (the default) the bar is unchanged.
        var showsThemeTool: Bool = false
        /// §59.2 (D10): the page's theme id; nil = none. An unknown id draws no decorations.
        var themeId: String?
        /// §59.2 (D4, D17): the tier the app chose from the page's characters; nil = none.
        var themeTier: TextTheme.Tier?
        /// §59.2 (D4, D20): where C-091 anchors the page — short and medium centred, long at the top.
        var verticalAnchor: ActivityCanvas<AnyView>.VerticalAnchor = .center
        /// §59.3 (D19): the page places its objects — no move, rotate, scale or drag-to-delete;
        /// an empty-canvas tap still reports. The container sets it while a theme is set.
        var placementLocked: Bool = false
        /// §62.6 (text-edit-in-place D5, D6): the page's placeholder, passed to every C-092 in editor mode; nil =
        /// C-092's own "Type something…". The container sets the page theme's demo line.
        var placeholder: String?
        /// §60.1 (bible-themes): the Bible page's theme, render-only — decorations, panel, split,
        /// band, citation styling and scroll-on-overflow here; verse styles, quotes, drop cap and
        /// italic by C-092. Each neighbour page carries its own. nil draws today's page exactly.
        var flowTheme: FlowThemeStyle?
        /// §60.2 (D10): a Bible theme is set — the Bible bars hide verse numbers, line height,
        /// padding and vertical alignment.
        var bibleThemed: Bool = false
        /// §64.1 (line-art-editing D7): a text page's placed drawings, drawn by C-091 with C-179
        /// between the theme's decorations and the texts, in array order (later on top). The app
        /// owns them; the screen draws what it is given and reports edits. Empty = none.
        var lineArt: [LineArtLayer.Item] = []
        /// §64.1 (§47.6): the drawings of the neighbour pages drawn beside this one in Preview, for
        /// a neighbour whose own `lineArt` is empty.
        var neighbourLineArt = NeighbourLineArt()
        /// §64.1 (D5): the selected drawing, or nil. In Edit it draws the box and its 8 handles and
        /// the Color · Artwork bar.
        var selectedLineArtID: String?
        /// §64.1 (D24): false draws the Line art tool disabled (the page holds 12).
        var lineArtToolEnabled: Bool = true
        /// §64.1 (D10): the first page of a drawing's Color palette, `#RRGGBB`; empty = no such page.
        var designSwatches: [String] = []

        /// §64.1: the neighbour pages' drawings, by side.
        struct NeighbourLineArt: Equatable {
            var previous: [LineArtLayer.Item] = []
            var next: [LineArtLayer.Item] = []
        }

        /// §60.4: the Bible page control bar's tools, in order — Theme first when `showsThemeTool`,
        /// then the bar's own; `bibleThemed` removes Padding and Vertical alignment (and the
        /// scripture bar's Line height and Verse numbers, §60.2).
        var bibleTools: [Tool] {
            var tools: [Tool] = showsThemeTool ? [.theme] : []
            // §65.8 (D8): Line art right after Background.
            tools += [.background, .lineArt, .add]
            if !bibleThemed { tools.append(.padding) }
            if showsActionsTool { tools.append(.actions) }
            if !bibleThemed { tools.append(.verticalAlignment) }
            return tools
        }

        /// §41.1: one block of a Bible page. `frame` is in wu, page coordinates.
        struct Block: Equatable {
            var id: String
            /// `text` · `scripture` · `spacer`.
            var kind: String
            /// §61.1 (D9): the block's stored `role` — `citation` marks a citation; nil = none.
            var role: String?
            var text: String = ""
            /// The C-092 key: `display` · `sans` · `serif` · `mono` · `classic`.
            var font: String = "sans"
            /// 400 · 500 · 700.
            var weight: Int = 400
            var size: CGFloat = 18
            /// × `size`; nil = the face's natural leading.
            var lineHeight: CGFloat?
            /// `#RRGGBB`.
            var color: String = "#FFFFFF"
            /// `left` · `center` · `right`.
            var alignment: String = "left"
            var startNumber: Int = 1
            /// `gutter` · `hidden` · `inline`.
            var verseNumbers: String = "inline"
            var marks: [CanvasTextObject.Mark] = []
            var highlights: [CanvasTextObject.TextRange] = []
            var frame: CGRect
        }

        /// §10.8 `gradient`: `base` `#RRGGBB`, `blobs`, `hidden`.
        struct Gradient: Equatable {
            /// One radial blob — `x`, `y`, `r` fractions of the page width, `color` `#RRGGBB`.
            struct Blob: Equatable {
                var x: Double
                var y: Double
                var r: Double
                var color: String
            }

            var base: String
            var hidden: Bool
            var blobs: [Blob]
        }
    }

    /// §10.8 `BackgroundCommand` — every choice the Background rail reports; the container owns
    /// what each does to the document (D14, D17, D18).
    enum BackgroundCommand: Equatable {
        /// The Gradient option.
        case gradient
        /// The Colour option (nil) or a swatch (`#RRGGBB`).
        case colour(String?)
        /// ↻ Shuffle — a new blob layout from the current palette (D13).
        case shuffle
        /// A palette chip, by its index in `State.palettes` (D13).
        case palette(Int)
        /// §55.4: no longer sent by the Image option — kept in the enum, unsent.
        case image(String)
        /// §55.1 / §55.2: Image chosen with no image, or Choose image / Change image — the container
        /// pushes the image chooser (sent with `onPickImage()`).
        case moreImages
        /// §55.4: no longer sent by the Image option — kept in the enum, unsent.
        case photoLibrary
        /// §55.4: no longer sent by the Image option — kept in the enum, unsent.
        case loadMoreImages
        /// A canvas drag while Image is open — the focal point, 0–1 (proposed payload).
        case focal(x: Double, y: Double)
        /// The wash colour `#RRGGBB` and opacity 0–1 (proposed payload).
        case wash(color: String, opacity: Double)
    }

    /// §9.1 (D33): one user action's edit of one object — only the fields that changed are
    /// non-nil. Adding and deleting an object are not edits (§8, OQ-activities-editor-031).
    struct ObjectEdit: Equatable {
        /// The object's centre, scale and rotation — wu, wu, unitless, degrees.
        struct Transform: Equatable {
            var x: CGFloat
            var y: CGFloat
            var scale: CGFloat
            var rotation: CGFloat
        }

        /// The object's position in `State.objects`.
        var index: Int
        var text: String?
        /// The C-092 key: `display` · `sans` · `serif` · `mono`.
        var font: String?
        /// 400 · 500 · 700.
        var weight: Int?
        /// wu.
        var size: CGFloat?
        /// `#RRGGBB`.
        var color: String?
        /// `center` · `left` · `right`.
        var alignment: String?
        /// wu, `transform.width`.
        var width: CGFloat?
        var transform: Transform?

        init(index: Int, text: String? = nil, font: String? = nil, weight: Int? = nil,
             size: CGFloat? = nil, color: String? = nil, alignment: String? = nil,
             width: CGFloat? = nil, transform: Transform? = nil) {
            self.index = index
            self.text = text
            self.font = font
            self.weight = weight
            self.size = size
            self.color = color
            self.alignment = alignment
            self.width = width
            self.transform = transform
        }
    }

    /// §41.2: what the page control bar reports; the container owns the document.
    enum PageCommand: Equatable {
        case addVerse, addText, addSpacer
        /// wu, all four edges, 16–64 — once, when the slider lifts.
        case padding(CGFloat)
        /// `top` · `center` · `bottom`.
        case verticalAlignment(String)
    }

    /// §41.2: what a block's edit bar (and typing in it) reports, with the block's id.
    enum BlockCommand: Equatable {
        case text(String), face(String), weight(Int), size(CGFloat), lineHeight(CGFloat), color(String)
        case alignment(String), verseNumbers(String), spacerHeight(CGFloat)
        case moveUp, moveDown, delete, highlight, changePassage
        /// UTF-16 offsets into the block's text, `end` exclusive.
        case highlightRange(start: Int, end: Int)
    }

    /// §3 Tools — the tool row, order 1–7. §41: `size`, `lineHeight` and `padding` are the block
    /// page's bars' own tools — never in the tool row.
    enum Tool: String, CaseIterable {
        case color, background, alignment, font, highlight, animation, actions
        case size, lineHeight, padding
        /// §41.5 / §41.9: the page control bar's and the scripture edit bar's own rails.
        case verticalAlignment, verseNumbers
        /// §45: the Bible page control bar's + Add — its panel lists what can be added.
        case add
        /// §59.1 (D18): the text page control bar's Theme — reports `onTheme`; the sheet is the
        /// container's.
        case theme
        /// §64.1 (D12): the text page control bar's Line art — reports `onLineArt`; the picker is the
        /// app's. `artwork` (D4) is a selected drawing's swap tool — reports `onArtwork`.
        case lineArt, artwork
    }

    /// `actions[]` element (D8; 02 §7).
    struct PageAction: Equatable {
        enum Kind: String, CaseIterable {
            case addToPrayerList, write, openUrl, nextLesson
        }

        enum Placement: String {
            case inline, pinned
        }

        var id: String
        var kind: Kind
        var label: String
        var placement: Placement
        /// The kind's first prefill field: `addToPrayerList` title · `write` prompt · `openUrl` URL.
        var value: String
        /// `addToPrayerList` body.
        var body: String
    }

    let state: State
    /// member-preview D11: the design catalogue the page's text theme is read from — the served one the app holds,
    /// `DesignCatalogue.builtIn` by default. The theme pickers are the container's, which list
    /// `drawableTextThemes` and `drawableBibleThemes`; this screen lists none.
    let catalogue: DesignCatalogue
    var onBack: () -> Void = {}
    var onCancel: () -> Void = {}
    var onDone: () -> Void = {}
    var onSelectSlide: (String) -> Void = { _ in }
    var onAdd: () -> Void = {}
    /// §14.1 `typeGrid`: a C-086 tile was tapped — its raw case name. The container creates the
    /// activity and swaps the canvas to it; the screen only reports.
    var onPickType: (String) -> Void = { _ in }
    var onTapEmpty: (CGPoint) -> Void = { _ in }
    var onTapObject: (Int) -> Void = { _ in }
    /// §9.1: one callback per user action that edits an object.
    var onEditObject: (ObjectEdit) -> Void = { _ in }
    /// §9.4: Load-failed raises the top error banner with this message; the error channel is the
    /// app's, so the container routes it there.
    var onLoadFailed: (String) -> Void = { _ in }
    /// §10.5: a tap on the empty canvas while Editing — the container commits the edit (D10).
    var onTapOff: () -> Void = {}
    /// §10.3: every Background rail choice.
    var onBackground: (BackgroundCommand) -> Void = { _ in }
    /// §10.4: the page's whole action list, on every live edit.
    var onActionsChange: ([PageAction]) -> Void = { _ in }
    /// §10.6: a Background or Actions rail closed — the container's save moment in Idle (D19).
    var onPageRailsClosed: () -> Void = {}
    /// Superseded by §10 (no sheet, no pick push): kept so the app container compiles until
    /// text-activity-v2 rewires it. `onPickImage` fires with Choose image / Change image (§55) and `onChangeActions`
    /// when the Actions rail closes, as the sheet's Done did; `onChangeBackground` is not called.
    var onPickImage: () -> Void = {}
    var onChangeBackground: (ActivityCanvas<AnyView>.Background) -> Void = { _ in }
    var onChangeActions: ([PageAction]) -> Void = { _ in }
    var onToggleHighlight: () -> Void = {}
    var onEyedropper: () -> Void = {}
    var onDeleteHighlight: () -> Void = {}
    var onAddNote: () -> Void = {}
    var onRetry: () -> Void = {}
    var onDiscard: () -> Void = {}
    /// §20.1: a selected range in the highlighting object — UTF-16 offsets into its text, `end`
    /// exclusive, reported by C-092's highlighting mode on lift.
    var onHighlightRange: (_ objectIndex: Int, _ start: Int, _ end: Int) -> Void = { _, _, _ in }
    /// §20.2: tool 5 again, or Done, while `highlightingObjectID` is set.
    var onEndHighlighting: () -> Void = {}
    /// §31.4 (D48): a movable object was dropped on the delete target — its index into
    /// `State.objects`. The container removes it and re-supplies `State.objects`.
    var onDeleteObject: (Int) -> Void = { _ in }
    /// §36.4: "Replace" chosen on the attached video's C-066 menu. The container sets
    /// `canvasContent = .videoRecorder`; the screen reports nothing further.
    var onReplaceVideo: () -> Void = {}
    /// §36.3: a tap on the attached video's page; its hold menu opening.
    var onVideoTap: () -> Void = {}
    var onVideoMenu: () -> Void = {}
    /// §36.4: "Delete" chosen on the menu — the confirm opens.
    var onDelete: () -> Void = {}
    /// §36.5: the confirm's toggle, and its Delete (the container decides which delete runs).
    var onDeleteEverywhereToggle: (Bool) -> Void = { _ in }
    var onDeleteConfirmed: () -> Void = {}
    /// The attached video's scrubber.
    var onVideoSeek: (TimeInterval) -> Void = { _ in }
    var onVideoScrubbingChange: (Bool) -> Void = { _ in }
    /// §36.6: the header's check, in place of Done.
    var onReviewSave: () -> Void = {}
    /// §41.3: a tap in Preview — the tapped page point, wu (as `onTapEmpty`'s).
    var onEnterEdit: (CGPoint) -> Void = { _ in }
    /// §41.5: ✓ on the page control bar.
    var onExitEdit: () -> Void = {}
    /// §41.8: a block was tapped; "" deselects.
    var onSelectBlock: (String) -> Void = { _ in }
    /// §41.8: a second tap on the selected text block.
    var onTypeBlock: (String) -> Void = { _ in }
    /// §41.8: an empty-page tap — the gap index, 0 before the first block, `blocks.count` after the last.
    var onInsertBlock: (Int) -> Void = { _ in }
    var onPageCommand: (PageCommand) -> Void = { _ in }
    /// §59.1 (D18): the page control bar's Theme tool was tapped; the container opens its sheet.
    var onTheme: () -> Void = {}
    /// §64.8 (D12): the page control bar's Line art tool was tapped; the app presents the picker.
    var onLineArt: () -> Void = {}
    /// §64.8 (D4): Artwork, the selected drawing's swap tool, was tapped; the app presents the picker.
    var onArtwork: () -> Void = {}
    /// §64.2: a tap on a drawing's box selects it (its id); a tap off it deselects (nil).
    var onLineArtSelect: (String?) -> Void = { _ in }
    /// §64.2: what a gesture changed on a drawing — once, when the gesture ends.
    var onLineArtEdit: (LineArtEdit) -> Void = { _ in }
    /// §64.2 (D7): a drawing dropped on the delete target — its id.
    var onLineArtDelete: (String) -> Void = { _ in }
    /// §64.2 (D9): the selected drawing's new colour, `#RRGGBB`.
    var onLineArtColor: (String) -> Void = { _ in }
    /// theme-artwork D8: C-091's page scroll (wu) whenever it changes — report-only, so the app can centre a drawing
    /// added from the picker on the visible part of a scrolled Bible page.
    var onPageScroll: (CGFloat) -> Void = { _ in }
    /// §41.9: the block's id, and its command.
    var onBlockCommand: (String, BlockCommand) -> Void = { _, _ in }
    /// §36.2: the container's live player layer, over the still; nil draws nothing.
    private let videoLayer: CALayer?
    /// §35.1 `videoRecorder`: the inline recorder the container supplies (the `video-recorder`
    /// screen, `.lessonInline`) — this screen never draws it.
    private let videoRecorder: AnyView
    /// §37.2 `poll`: the poll page the container supplies (the `poll-activity` screen, with its own
    /// `onEdit`) — this screen never draws it and reads nothing from it.
    private let pollPage: AnyView
    /// §38.2 `write`: the write page the container supplies (the `write-activity` screen) — this
    /// screen never draws it and reads nothing from it.
    private let writePage: AnyView
    /// §39.2 `youtube`: the YouTube page the container supplies (the `youtube-activity` editor
    /// screen's page, with its own Done check and focus) — this screen never draws it and reads
    /// nothing from it; the editor's header and chips rail stay around it.
    private let youtubePage: AnyView
    /// §51.2: the cover drawn as the incoming page when `previousIsCover` — the container's view;
    /// this screen reads nothing from it.
    private let coverNeighbour: AnyView
    /// §47.6: a hosted neighbour (`previousHosted` / `nextHosted`) as the container draws it, by side
    /// (-1 previous, +1 next) — the container's view; this screen reads nothing from it.
    private let hostedNeighbour: (Int) -> AnyView
    /// §52.1: the cover drawn full screen in the canvas layer, in Preview and Edit — the container's
    /// view; this screen reads nothing from it. Default `EmptyView()`: the cover stays in the poll slot.
    private let coverPage: AnyView
    /// §52: whether the caller supplied a `coverPage`; without one nothing changes.
    private let hasCoverPage: Bool
    /// §39.4: whether the caller supplied a `youtubePage`; without one, `youtube` keeps the §14
    /// read-only page.
    private let hasYoutubePage: Bool

    // §36.4 / §36.5: the attached video's menu or confirm, seeded from `State`.
    @SwiftUI.State private var videoOverlay: State.VideoOverlaySeed
    /// A finger is on the attached video's scrubber (C-004 `dragging`).
    @SwiftUI.State private var videoScrubbing = false
    // §36.4: Delete was chosen; the confirm opens once the menu has slid out.
    @SwiftUI.State private var confirmFollowsMenu = false
    // §35.3: C-066's presentation slides in after the first frame, so beneath the capture element
    // map the screen draws it at rest (the MemoDetailScreen stand-in).
    @Environment(\.ui2ElementCollecting) private var captureStandIn

    // §9.1: the screen's display state of `State.objects` — an edit applies here and is reported
    // through `onEditObject`, without waiting for the container's echo; a new `State` re-seeds it.
    @SwiftUI.State private var shownObjects: [CommittedObject]
    // §41.2: the stack and the page settings as shown — a bar's change applies here at once (a
    // slider per frame) and is reported through `onBlockCommand` / `onPageCommand`; a new `State`
    // re-seeds them, except while a slider is under the finger.
    @SwiftUI.State private var shownBlocks: [State.Block]
    @SwiftUI.State private var shownPadding: CGFloat
    @SwiftUI.State private var shownVerticalAlignment: String
    @SwiftUI.State private var stackSliding = false
    // §41.8: each block's text height as laid out (wu), for the stack's reflow under a live slider.
    @SwiftUI.State private var measuredBlockHeights: [String: CGFloat] = [:]
    @SwiftUI.State private var draftAnimation: CanvasTextObject.Animation = .none
    @SwiftUI.State private var draftEffect: CanvasTextObject.Effect = .none
    @SwiftUI.State private var draftAnimationStart: Date?
    // §10.4: the page's actions, edited live and reported through `onActionsChange` (R-31).
    @SwiftUI.State private var actions: [PageAction]
    // §10.4: the action the top rail shows, and the ones added in this rail (no Remove).
    @SwiftUI.State private var selectedActionID: String?
    @SwiftUI.State private var newActionIDs: Set<String> = []
    // §10.1: the open tool — its rails show; ephemeral UI (R-31).
    @SwiftUI.State private var openTool: Tool?
    // §10.3: the Background option chosen in the rail before the document follows (Image with no
    // image yet shows the Image rail); nil = `State.backgroundOption`.
    @SwiftUI.State private var pickedBackgroundOption: String?
    // §10.4 / D8: the rail field that has focus — `label` · `value` · `body`.
    @SwiftUI.State private var focusedField: String?
    // §10.3: where a focal drag on the canvas started, held only while the finger is down (R-02).
    @SwiftUI.State private var focalDragBase: CGPoint?
    // C-094 `page` — the swatch page shown.
    @SwiftUI.State private var palettePage = 0
    // §19.3 (D34.3): the gradient rail's width, so a rail that fits centres (layout only).
    @SwiftUI.State private var gradientRailWidth: CGFloat = 0
    // §3 Error: the alert's presented flag, seeded from `State`.
    @SwiftUI.State private var alertPresented: Bool
    // §4 C-091 `contentExtent`: "the screen measures the objects' rotated, scaled box in wu".
    @SwiftUI.State private var measuredHeights: [Int: CGFloat] = [:]
    /// §29.1 (D43): each object's measured glyph rect (C-092 `onTextBounds`), kept like
    /// `measuredHeights` — wu, unscaled and unrotated, origin at the layout box's top-left.
    @SwiftUI.State private var measuredGlyphRects: [Int: CGRect] = [:]
    /// Every object's height as drawn now, the edited one's included: opening an edit that keeps the height reports none.
    @SwiftUI.State private var drawnHeights: [Int: CGFloat] = [:]
    /// `measuredGlyphRects`, the edited object's included.
    @SwiftUI.State private var drawnGlyphRects: [Int: CGRect] = [:]
    // §2 item 6: the container rides the keyboard's top edge; the canvas does not resize.
    @SwiftUI.State private var keyboardTop = CGFloat.infinity
    @SwiftUI.State private var containerBottom: CGFloat = 0
    // §2: the bottom container's height, held while Manipulating hides it so the slider's clamp
    // does not change when the bars hide.
    @SwiftUI.State private var containerHeight: CGFloat = 0
    // §19.1 (D34.1): the bottom safe area the tool row clears when no keyboard is up — the chrome
    // ignores it, so it is read from the screen and kept here (layout only).
    @SwiftUI.State private var safeBottom: CGFloat = 0
    // §11 Fixed canvas (D24, held only while the finger is down): the content extent fixed at drag
    // start so placement never re-runs under the finger, and the object's last transform.
    @SwiftUI.State private var dragExtent: ClosedRange<CGFloat>??
    /// §41.7: page y 0's screen position (wu) as last laid out — a scrolled text page's
    /// grab areas follow it. nil until the canvas first lays out.
    @SwiftUI.State private var canvasContentTop: CGFloat?
    /// §33.1 (D51): C-091's current page scroll (wu), from its `onPageScrollChange`.
    @SwiftUI.State private var canvasPageScroll: CGFloat = 0
    @SwiftUI.State private var dragged: (index: Int, transform: CanvasTextObject.Transform)?
    // §9.1a: the object's transform when the in-flight gesture began — a gesture that ends where
    // it started reports nothing.
    @SwiftUI.State private var gestureStart: ObjectEdit.Transform?
    // §10.10 (R-02, held only while fingers are down): the object the first touch grabbed (D25 —
    // picked by the bridge by geometry, never by C-092 `onTouchDown`), the recognizers in flight,
    // and each one's starting value.
    @SwiftUI.State private var touchedIndex: Int?
    // D25: the object the last finger-down grabbed, kept past the lift so the tap that follows uses
    // it; replaced at the next finger-down.
    @SwiftUI.State private var tapTarget: Int?
    // §13.1: the bridge marked the current (or last) touch sequence a manipulation — a move, pinch
    // or rotate began, or the first finger travelled 10pt. Kept past the lift so the SwiftUI tap
    // that fires on lift-off is ignored; cleared at the next finger-down.
    @SwiftUI.State private var touchWasManipulation = false
    @SwiftUI.State private var activeManipulations: Set<CanvasManipulation.Kind> = []
    // §31.1 (D48, held only while fingers are down): the live "Drag to delete" target, and whether
    // a second finger, pinch or rotate has ruled it out for the rest of this gesture (§31.2).
    @SwiftUI.State private var liveDeleteTarget: ActivityCanvas<AnyView>.DeleteTarget?
    @SwiftUI.State private var deleteRuledOut = false
    // §32.1 (D50): C-091's target zone — label + ring, rest size — in the canvas's points, as
    // `onDeleteTargetFrame` reports it.
    @SwiftUI.State private var deleteZone: CGRect?
    /// D50 fix: each object's drawn frame in global points (where the finger and the zone live), and
    /// the page point the dragged object docks at — fixed when it arms, so it lands on the ring
    /// whatever offset the canvas placed the page at.
    @SwiftUI.State private var drawnFrames: [Int: CGRect] = [:]
    @SwiftUI.State private var dockPoint: CGPoint?
    // §32.2 (D50): the finger left the zone and disarmed it; no re-arming on the object's frame
    // until that frame has left the zone (or the finger comes back in), so the dock cannot flicker.
    @SwiftUI.State private var deleteRearmHeld = false
    // §32.3 (D50): the object released on the target — hidden at once (no fade) until the
    // container re-supplies `State.objects`.
    @SwiftUI.State private var deletedIndex: Int?
    @SwiftUI.State private var moveBase: CGPoint = .zero
    @SwiftUI.State private var scaleBase: CGFloat = 1
    @SwiftUI.State private var rotationBase: Double = 0
    // §18 (D32, D33): the move's and the rotation's engaged snap targets (hysteresis) and the
    // guides the move draws — set per gesture frame, cleared when the gesture ends.
    @SwiftUI.State private var snapEngaged = SnapEngaged()
    @SwiftUI.State private var rotationEngaged: Double?
    @SwiftUI.State private var liveGuides: [ActivityCanvasGuideSegment] = []
    // §64 (R-02, held only while fingers are down): the drawing under a gesture as the gesture has
    // it now, what the first finger landed on (kept until the next finger-down, so the tap that
    // follows reads it), and the width a pinch or a handle started from.
    @SwiftUI.State private var liveDrawing: LiveDrawing?
    @SwiftUI.State private var lineArtGrab: LineArtGrab?
    @SwiftUI.State private var lineArtWidthBase: CGFloat = 0
    // §65.4 (D21): what the last finger-down on a Bible page lands on, by the tap ladder.
    @SwiftUI.State private var bibleTapHit: BibleTap?
    // §15.2 (round 8): the size before the slider drag in flight; nil while none is.
    @SwiftUI.State private var sizeBeforeDrag: CGFloat?
    // §47: how far the page is swiped sideways (wu, negative = towards the next), which side's page
    // is drawn beside it (−1 previous · 1 next · 0 none), and the activity a committed swipe goes to.
    @SwiftUI.State private var swipeOffset: CGFloat
    @SwiftUI.State private var swipeSide: Int
    @SwiftUI.State private var swipeTarget: String?
    /// §47.6: set on a neighbour drawn beside the page — the screen draws its page alone, below this
    /// top safe area. nil = the whole screen.
    private var neighbourSafeTop: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    init<Recorder: View, PollPage: View, WritePage: View, YoutubePage: View, CoverNeighbour: View, CoverPageView: View,
         HostedNeighbour: View>(
        state: State,
        catalogue: DesignCatalogue = .builtIn,
        onBack: @escaping () -> Void = {},
        onCancel: @escaping () -> Void = {},
        onDone: @escaping () -> Void = {},
        onSelectSlide: @escaping (String) -> Void = { _ in },
        onAdd: @escaping () -> Void = {},
        onPickType: @escaping (String) -> Void = { _ in },
        onTapEmpty: @escaping (CGPoint) -> Void = { _ in },
        onTapObject: @escaping (Int) -> Void = { _ in },
        onEditObject: @escaping (ObjectEdit) -> Void = { _ in },
        onLoadFailed: @escaping (String) -> Void = { _ in },
        onTapOff: @escaping () -> Void = {},
        onBackground: @escaping (BackgroundCommand) -> Void = { _ in },
        onActionsChange: @escaping ([PageAction]) -> Void = { _ in },
        onPageRailsClosed: @escaping () -> Void = {},
        onPickImage: @escaping () -> Void = {},
        onChangeBackground: @escaping (ActivityCanvas<AnyView>.Background) -> Void = { _ in },
        onChangeActions: @escaping ([PageAction]) -> Void = { _ in },
        onToggleHighlight: @escaping () -> Void = {},
        onEyedropper: @escaping () -> Void = {},
        onDeleteHighlight: @escaping () -> Void = {},
        onAddNote: @escaping () -> Void = {},
        onRetry: @escaping () -> Void = {},
        onDiscard: @escaping () -> Void = {},
        onHighlightRange: @escaping (_ objectIndex: Int, _ start: Int, _ end: Int) -> Void = { _, _, _ in },
        onEndHighlighting: @escaping () -> Void = {},
        onDeleteObject: @escaping (Int) -> Void = { _ in },
        onReplaceVideo: @escaping () -> Void = {},
        onVideoTap: @escaping () -> Void = {},
        onVideoMenu: @escaping () -> Void = {},
        onDelete: @escaping () -> Void = {},
        onDeleteEverywhereToggle: @escaping (Bool) -> Void = { _ in },
        onDeleteConfirmed: @escaping () -> Void = {},
        onVideoSeek: @escaping (TimeInterval) -> Void = { _ in },
        onVideoScrubbingChange: @escaping (Bool) -> Void = { _ in },
        onReviewSave: @escaping () -> Void = {},
        onEnterEdit: @escaping (CGPoint) -> Void = { _ in },
        onExitEdit: @escaping () -> Void = {},
        onSelectBlock: @escaping (String) -> Void = { _ in },
        onTypeBlock: @escaping (String) -> Void = { _ in },
        onInsertBlock: @escaping (Int) -> Void = { _ in },
        onPageCommand: @escaping (PageCommand) -> Void = { _ in },
        onBlockCommand: @escaping (String, BlockCommand) -> Void = { _, _ in },
        videoLayer: CALayer? = nil,
        @ViewBuilder videoRecorder: () -> Recorder = { EmptyView() },
        @ViewBuilder pollPage: () -> PollPage = { EmptyView() },
        @ViewBuilder writePage: () -> WritePage = { EmptyView() },
        @ViewBuilder youtubePage: () -> YoutubePage = { EmptyView() },
        @ViewBuilder coverNeighbour: () -> CoverNeighbour = { EmptyView() },
        @ViewBuilder coverPage: () -> CoverPageView = { EmptyView() },
        @ViewBuilder hostedNeighbour: @escaping (_ side: Int) -> HostedNeighbour = { _ in EmptyView() }
    ) {
        self.state = state
        self.catalogue = catalogue
        self.onBack = onBack
        self.onCancel = onCancel
        self.onDone = onDone
        self.onSelectSlide = onSelectSlide
        self.onAdd = onAdd
        self.onPickType = onPickType
        self.onTapEmpty = onTapEmpty
        self.onTapObject = onTapObject
        self.onEditObject = onEditObject
        self.onLoadFailed = onLoadFailed
        self.onTapOff = onTapOff
        self.onBackground = onBackground
        self.onActionsChange = onActionsChange
        self.onPageRailsClosed = onPageRailsClosed
        self.onPickImage = onPickImage
        self.onChangeBackground = onChangeBackground
        self.onChangeActions = onChangeActions
        self.onToggleHighlight = onToggleHighlight
        self.onEyedropper = onEyedropper
        self.onDeleteHighlight = onDeleteHighlight
        self.onAddNote = onAddNote
        self.onRetry = onRetry
        self.onDiscard = onDiscard
        self.onHighlightRange = onHighlightRange
        self.onEndHighlighting = onEndHighlighting
        self.onDeleteObject = onDeleteObject
        self.onReplaceVideo = onReplaceVideo
        self.onVideoTap = onVideoTap
        self.onVideoMenu = onVideoMenu
        self.onDelete = onDelete
        self.onDeleteEverywhereToggle = onDeleteEverywhereToggle
        self.onDeleteConfirmed = onDeleteConfirmed
        self.onVideoSeek = onVideoSeek
        self.onVideoScrubbingChange = onVideoScrubbingChange
        self.onReviewSave = onReviewSave
        self.onEnterEdit = onEnterEdit
        self.onExitEdit = onExitEdit
        self.onSelectBlock = onSelectBlock
        self.onTypeBlock = onTypeBlock
        self.onInsertBlock = onInsertBlock
        self.onPageCommand = onPageCommand
        self.onBlockCommand = onBlockCommand
        self.videoLayer = videoLayer
        self.videoRecorder = AnyView(videoRecorder())
        self.pollPage = AnyView(pollPage())
        self.writePage = AnyView(writePage())
        self.youtubePage = AnyView(youtubePage())
        self.coverNeighbour = AnyView(coverNeighbour())
        self.hostedNeighbour = { AnyView(hostedNeighbour($0)) }
        self.coverPage = AnyView(coverPage())
        self.hasCoverPage = CoverPageView.self != EmptyView.self
        self.hasYoutubePage = YoutubePage.self != EmptyView.self
        _videoOverlay = SwiftUI.State(initialValue: state.replaceVideoMenuOpen ? .menu : state.videoOverlaySeed)
        _shownObjects = SwiftUI.State(initialValue: Self.committedObjects(state))
        _shownBlocks = SwiftUI.State(initialValue: state.blocks)
        _shownPadding = SwiftUI.State(initialValue: state.pagePadding)
        _shownVerticalAlignment = SwiftUI.State(initialValue: state.pageVerticalAlignment)
        let actions = Self.pageActions(state)
        _actions = SwiftUI.State(initialValue: actions)
        _selectedActionID = SwiftUI.State(initialValue: actions.first?.id)
        _openTool = SwiftUI.State(initialValue: Tool(rawValue: state.openTool))
        _focusedField = SwiftUI.State(initialValue: state.focusedActionField.isEmpty ? nil : state.focusedActionField)
        _alertPresented = SwiftUI.State(initialValue: state.saveFailed)
        _swipeOffset = SwiftUI.State(initialValue: state.previewSwipeOffset)
        _swipeSide = SwiftUI.State(initialValue: Self.swipeSide(of: state.previewSwipeOffset))
    }

    /// §47.6: a neighbour's page alone. It has no rail to measure, so it takes the chips rail's height.
    private init(neighbour: State, safeTop: CGFloat, catalogue: DesignCatalogue) {
        self.init(state: neighbour, catalogue: catalogue)
        neighbourSafeTop = safeTop
        _containerHeight = SwiftUI.State(initialValue: Self.chipsRailHeight)
    }

    /// §14.1: the editable canvas shows — `typeGrid` and `readOnly` have no edit mode and no
    /// tool stack; nor have §35.1's `videoRecorder` and `videoPending`, nor §37's `poll` (§37.3),
    /// nor §38's `write` (§38.2), nor §39's `youtube` (§39.2).
    private var showsActivity: Bool {
        !["typeGrid", "readOnly", "videoRecorder", "videoPending", "poll", "write", "youtube"].contains(state.canvasContent)
    }

    /// §39.2–3: the container's YouTube page shows — the hosted screen keeps its own header.
    private var showsYoutubePage: Bool { state.canvasContent == "youtube" && hasYoutubePage }

    /// §39.4: `youtube` with no `youtubePage` supplied keeps the §14 read-only page.
    private var youtubeFallsBackToReadOnly: Bool { state.canvasContent == "youtube" && !hasYoutubePage }

    /// §35.1 (P3): the inline recorder is recording.
    private var recorderHidesChrome: Bool {
        state.canvasContent == "videoRecorder" && state.videoRecorderHidesChrome
    }

    /// §35: the attached video page — tappable, and no "can't be edited yet" note.
    private var isAttachedVideo: Bool { state.canvasContent == "readOnly" && state.readOnlyKind == "video" }

    private var mode: ActivityCanvas<AnyView>.Mode {
        // §14.1: no edit mode outside the editable canvas — the Idle header and the chips rail.
        guard showsActivity else { return .idle }
        // §41.3 / §41.8: Preview is never an edit mode; a block page edits in place, so only its
        // highlighting is one.
        if isPreview { return .idle }
        if isBlockPage {
            // §65.5 (D9): a drawing's one-finger move puts a Bible page in its manipulating mode.
            if liveDeleteTarget != nil || state.editorMode == "manipulating" { return .manipulating }
            return state.editorMode == "highlighting" ? .highlighting : .idle
        }
        // D48 fix: a live one-finger drag IS Manipulating on screen — the container never sets
        // "manipulating", so without this the header and the opaque bottom bar stayed up and hid
        // the trash circle drawn under them.
        if liveDeleteTarget != nil { return .manipulating }
        switch state.editorMode {
        case "editing": return .editing
        case "highlighting": return .highlighting
        case "manipulating": return .manipulating
        default: return .idle
        }
    }

    /// §41.7 (D29): the mode C-091 is handed. It scrolls in `idle` only, so an open text or a
    /// highlighting on a text page in Preview or Edit is `idle` to it; everything those modes draw is
    /// the screen's own. A moving object keeps `manipulating`, which locks the page. With VoiceOver the
    /// mode goes through: C-091's idle ground is a button that adds a text, wrong while one is open.
    static func canvasMode(_ mode: ActivityCanvas<AnyView>.Mode, textPage: Bool,
                           voiceOver: Bool) -> ActivityCanvas<AnyView>.Mode {
        textPage && !voiceOver && (mode == .editing || mode == .highlighting) ? .idle : mode
    }

    /// Editing and Highlighting swap the header to Cancel · Done and the container to the tool
    /// row (§2 items 2 + 4).
    private var isToolMode: Bool {
        // §41.6 (D32): on a block page only typing and highlighting are.
        if isBlockPage && !isPreview && !state.typingBlockID.isEmpty { return true }
        return !state.loadFailed && (mode == .editing || mode == .highlighting)
    }

    /// §41: a text or Bible page in Preview or Edit. False keeps every rule before §41.
    private var isPaged: Bool {
        showsActivity && !state.loadFailed && ["preview", "edit"].contains(state.pageMode)
    }

    private var isPreview: Bool { isPaged && state.pageMode == "preview" }

    /// §51.1: the cover hosted in the poll slot swipes like a Preview page.
    private var isCoverPreview: Bool { state.coverPreview && state.canvasContent == "poll" && !state.loadFailed }

    /// §52.1: the cover (Preview or Edit, through the same cover state that used the poll slot) is
    /// drawn full screen in the canvas layer, not in the poll slot.
    private var drawsCoverPage: Bool {
        hasCoverPage && state.canvasContent == "poll" && !state.loadFailed
            && (state.coverPreview || state.coverEditing || state.coverTextEditing)
    }

    /// §53.1: the hosted YouTube page swipes like a Preview page.
    private var isYoutubePreview: Bool { state.youtubePreview && showsYoutubePage && !state.loadFailed }

    /// §47 / §51.1 / §53.1: the page shown follows a sideways swipe.
    /// §37 / §38 + §47: the hosted poll / write page swipes (a real poll, never the cover in the poll slot).
    private var isPollPreview: Bool {
        state.pollPreview && state.canvasContent == "poll" && !state.coverPreview && !state.loadFailed
    }
    private var isWritePreview: Bool { state.writePreview && state.canvasContent == "write" && !state.loadFailed }

    /// The poll slot follows the swipe — the cover hosted there (§51.1) or the poll itself.
    private var isPollSlotSwiping: Bool { isCoverPreview || isPollPreview }

    private var swipes: Bool { isPreview || isCoverPreview || isYoutubePreview || isPollPreview || isWritePreview }

    /// §41.8: a Bible page drawn from `State.blocks` — the objects and the canvas-wide
    /// recognizers take no part in it.
    private var isBlockPage: Bool { isPaged && state.blockPage }

    /// §41.7: a text page in Preview or Edit.
    private var isPagedText: Bool { isPaged && !state.blockPage }

    /// §59.2: C-091 `textTheme` — both the id and the tier, or none.
    private var themeForCanvas: (id: String, tier: TextTheme.Tier)? {
        guard let id = state.themeId, let tier = state.themeTier else { return nil }
        return (id, tier)
    }

    var body: some View {
        Group {
            if let neighbourSafeTop {
                neighbourPage(safeTop: neighbourSafeTop)
            } else if state.loadFailed {
                loadFailedPage
            } else {
                editorPage
            }
        }
        // §26.3 (D38): every `floatingControlMaterial` backing reads the tone from here.
        .environment(\.editorToolbarTone, state.toolbarTone)
    }

    /// §26.2 (D38): the ink of every control the screen draws over the page — `color-black` when
    /// `toolbarTone` is `.dark`; nil keeps each control's own paint (`.light`, today's).
    private var toneInk: Color? { state.toolbarTone == .dark ? Token.black : nil }

    /// §27.3 (D38): C-045 TextInput and C-105 Button take no tone input; with `.dark` the screen
    /// multiplies their paint to `color-black` (each part keeps its own opacity). White is a no-op.
    private var toneMultiply: Color { state.toolbarTone == .dark ? Token.black : Token.white100 }

    /// §9.4 Load-failed: the ground under the Idle header (back only), no canvas, no bottom
    /// container. The banner is raised through `onLoadFailed`; 2 s later the back closure pops.
    private var loadFailedPage: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: 0)
        }
        .background(Token.layoutBackground)                 // §9.4: `color-layout-background`
        .task {
            onLoadFailed(Self.loadFailedMessage)
            try? await Task.sleep(for: Self.loadFailedDelay)
            guard !Task.isCancelled else { return }
            onBack()
        }
    }

    private var editorPage: some View {
        // §2: back to front — the page, then fixed furniture, then the header and the bottom
        // container, opaque on top of it. The system status bar (deviation 1) is the harness's.
        GeometryReader { screen in
            ZStack(alignment: .top) {
                // §2: the canvas is the whole screen on any phone — canvas y 0 = screen y 0.
                if showsActivity {
                    GeometryReader { proxy in
                        let unit = proxy.size.width / Self.referenceWidth
                        canvas(unit: unit,
                               viewport: proxy.size.height * Self.referenceWidth / proxy.size.width,
                               safeTop: screen.safeAreaInsets.top)
                            // §47.1: in Preview the page alone follows a sideways swipe.
                            .offset(x: swipeOffset * unit)
                            .background(manipulationBridge(size: proxy.size, safeTop: screen.safeAreaInsets.top))
                            .overlay { swipedInPage(unit: unit, safeTop: screen.safeAreaInsets.top) }
                            .horizontalPan(isEnabled: isPreview && swipeTarget == nil, dominance: Self.swipeDominance,
                                           onChanged: { swipe($0, width: proxy.size.width) },
                                           onEnded: { endSwipe($0, width: proxy.size.width) })
                    }
                    .ignoresSafeArea(.container)
                } else if state.canvasContent == "readOnly" || youtubeFallsBackToReadOnly {
                    readOnlyPage
                        .ignoresSafeArea(.container)
                } else if state.canvasContent == "videoPending" {
                    videoPendingPage
                        .ignoresSafeArea(.container)
                } else if drawsCoverPage {
                    // §52.1: the cover fills the screen as a text page's canvas does — page y 0 =
                    // screen y 0 — under the header and the rail (Preview) or cover-editor's bar (Edit).
                    // §52.2: it follows a sideways swipe as §47.1 moves the canvas page, the neighbour
                    // drawn full screen beside it. §52.4: the rail's transition never resizes it.
                    GeometryReader { proxy in
                        let unit = proxy.size.width / Self.referenceWidth
                        coverPage
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .ui2Element("Cover page")
                            .offset(x: isCoverPreview ? swipeOffset * unit : 0)
                            .overlay { swipedInPage(unit: unit, safeTop: screen.safeAreaInsets.top) }
                            .horizontalPan(isEnabled: isCoverPreview && swipeTarget == nil, dominance: Self.swipeDominance,
                                           onChanged: { swipe($0, width: proxy.size.width) },
                                           onEnded: { endSwipe($0, width: proxy.size.width) })
                    }
                    .ignoresSafeArea(.container)
                } else if isCoverPreview || isYoutubePreview || isPollPreview || isWritePreview {
                    // §51.1 / §53.2: the next page slides in beside the hosted cover or YouTube page,
                    // under the header and rail.
                    GeometryReader { proxy in
                        swipedInPage(unit: proxy.size.width / Self.referenceWidth, safeTop: screen.safeAreaInsets.top)
                    }
                    .ignoresSafeArea(.container)
                }
                if showsActivity && isImageRailOpen {
                    focalDragLayer
                        .ignoresSafeArea(.container)
                }
                chrome(unit: screen.size.width / Self.referenceWidth)
                    .onChange(of: screen.safeAreaInsets.bottom, initial: true) { _, inset in safeBottom = inset }
            }
        }
        .background(Token.layoutBackground)                 // §2: page ground
        // §2 item 6: the keyboard never resizes the page; the stack follows it by offset (§10.1).
        .ignoresSafeArea(.keyboard)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let duration = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0
            withAnimation(.easeOut(duration: duration)) { keyboardTop = frame.minY }
        }
        // §3 Error (proposed, undesigned): "Couldn't save activity" with Retry / Discard changes.
        .alert(Self.errorTitle, isPresented: $alertPresented) {
            SwiftUI.Button(Self.retryLabel, action: onRetry)
            SwiftUI.Button(Self.discardLabel, role: .destructive, action: onDiscard)
        }
        // §9.1: `State.objects` is the source — a new State from the container re-seeds the display.
        // §9.1a: never while a gesture is in flight, so a late echo cannot snap the object back.
        .onChange(of: state) { previous, next in
            // §41.2: the stack re-seeds too, but a state that leaves the stack alone never moves it under a
            // slider. A changed stack is always taken: iOS 26's slider sends one more value after the lift, which
            // SwiftUI reports as a new edit that never ends, so `stackSliding` alone can't be trusted to clear.
            if next.pageMode != previous.pageMode || next.selectedBlockID != previous.selectedBlockID {
                stackSliding = false
            }
            if !stackSliding || next.blocks != previous.blocks || next.pagePadding != previous.pagePadding
                || next.pageVerticalAlignment != previous.pageVerticalAlignment {
                shownBlocks = next.blocks
                shownPadding = next.pagePadding
                shownVerticalAlignment = next.pageVerticalAlignment
            }
            guard dragged == nil, sizeBeforeDrag == nil else { return }
            shownObjects = Self.committedObjects(next)
            deletedIndex = nil
        }
        // §10.6 (round 2): a text edit opens with no rail open, and ending it closes every rail —
        // a page rail closing through `setOpenTool`, so `onPageRailsClosed` fires (D19).
        .onChange(of: mode) { previous, next in
            if next == .editing && previous != .editing { sizeBeforeDrag = nil }
            let wasEditing = previous == .editing || previous == .highlighting
            let isEditing = next == .editing || next == .highlighting
            guard wasEditing != isEditing, openTool != nil else { return }
            endField()
            closeRails()
        }
        // §41.4 / §41.6: one bottom bar at a time — leaving Edit, and selecting another block or
        // none, closes the rails the previous bar opened.
        .onChange(of: state.pageMode) { _, _ in closePagedRails() }
        .onChange(of: state.selectedBlockID) { _, _ in closePagedRails() }
        // §64.8: the Color rail is the selected drawing's — another selection, or none, closes it.
        .onChange(of: state.selectedLineArtID) { _, _ in
            if openTool == .color, editedIndex == nil { closePagedRails() }
        }
        // §47.3: the container took the swipe (or left Preview) — the new page is the screen's own again.
        .onChange(of: state.activeID) { _, _ in resetSwipe() }
        .onChange(of: state.pageMode) { _, _ in resetSwipe() }
        .task(id: swipeTarget) { await returnRefusedSwipe() }
        // §10.3: once the document follows the rail's pick, the derived option rules again.
        .onChange(of: state.backgroundOption) { _, _ in pickedBackgroundOption = nil }
        // §36.4: the attached video's hold menu — Replace, Delete, plus C-066's own Done.
        .actionMenuPresentation(isPresented: videoOverlay == .menu && isAttachedVideo && !captureStandIn,
                                onDismiss: { videoOverlay = .none },
                                onHidden: videoMenuHidden) {
            videoMenu
        }
        // §36.5: the delete confirm.
        .actionMenuPresentation(isPresented: videoOverlay == .confirm && isAttachedVideo && !captureStandIn,
                                onDismiss: { videoOverlay = .none }) {
            videoDeleteConfirm
        }
        .overlay {
            if captureStandIn && videoOverlay != .none && isAttachedVideo {
                captureVideoOverlay
            }
        }
    }

    /// §10.3: while Image is open, a drag on the canvas moves the focal point and the canvas does
    /// not scroll; a tap still only closes the rails (§10.5).
    private var focalDragLayer: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    // pan-ok: moves the focal point on both axes, so a vertical drag must not scroll
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let base = focalDragBase ?? CGPoint(x: state.pageImageFocalX, y: state.pageImageFocalY)
                            focalDragBase = base
                            guard abs(drag.translation.width) + abs(drag.translation.height) > 0 else { return }
                            onBackground(.focal(
                                x: min(max(base.x - drag.translation.width / max(proxy.size.width, 1), 0), 1),
                                y: min(max(base.y - drag.translation.height / max(proxy.size.height, 1), 0), 1)
                            ))
                        }
                        .onEnded { drag in
                            focalDragBase = nil
                            if abs(drag.translation.width) + abs(drag.translation.height) < Self.tapSlop {
                                tapCanvas()
                            }
                        }
                )
                .accessibilityHidden(true)
        }
    }

    // MARK: - §2 z-order: fixed furniture and the bars

    /// The header at the top and, at the bottom, the fixed furniture standing on the container.
    /// In Manipulating the container leaves the layout, so a pinned pill falls to the screen's foot.
    private func chrome(unit: CGFloat) -> some View {
        VStack(spacing: 0) {
            header
            if state.canvasContent == "typeGrid" {
                typeGrid
            } else if state.canvasContent == "videoRecorder" {
                // §35.1: the container's inline recorder fills the page area between the header
                // and the rails; the chips stay visible.
                videoRecorder
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ui2Element("Video recorder")
            } else if drawsCoverPage {
                // §52.1: the cover is the canvas layer's; the page area lets its taps through.
                Spacer(minLength: 0)
            } else if state.canvasContent == "poll" {
                // §37.2: the container's poll page fills the page area between the header and the
                // chips rail, which both stay (§37.3); its taps and scrolling are its own (§37.4).
                hostedPageArea(pollPage)
                    .ui2Element("Poll page")
                    // §51.1: the hosted cover follows a sideways swipe as §47 moves the canvas page;
                    // its taps still reach it and a vertical drag never swipes (§47.2).
                    // §37 + §47 (rule 1): a poll in Preview follows the swipe the same way.
                    .offset(x: isPollSlotSwiping ? swipeOffset * unit : 0)
                    .horizontalPan(isEnabled: isPollSlotSwiping && swipeTarget == nil, dominance: Self.swipeDominance,
                                   onChanged: { swipe($0, width: unit * Self.referenceWidth) },
                                   onEnded: { endSwipe($0, width: unit * Self.referenceWidth) })
            } else if state.canvasContent == "write" {
                // §38.2: the container's write page fills the page area between the header and the
                // chips rail, which both stay; its taps and scrolling are its own (§38.3).
                hostedPageArea(writePage)
                    .ui2Element("Write page")
                    // §38 + §47 (rule 1): the write page follows a sideways swipe as §53 moves the YouTube
                    // page; its taps still reach it and a vertical drag never swipes (§47.2).
                    .offset(x: isWritePreview ? swipeOffset * unit : 0)
                    .horizontalPan(isEnabled: isWritePreview && swipeTarget == nil, dominance: Self.swipeDominance,
                                   onChanged: { swipe($0, width: unit * Self.referenceWidth) },
                                   onEnded: { endSwipe($0, width: unit * Self.referenceWidth) })
            } else if showsYoutubePage {
                // §39.2–3: the container's YouTube page fills the page area between the header and
                // the chips rail, which both stay (as for poll §37.3 and write §38.2); its Done
                // check and focus handling are its own; this screen reports nothing.
                hostedPageArea(youtubePage)
                    .ui2Element("YouTube page")
                    // §53.1 / §53.3: the hosted YouTube page follows a sideways swipe as §47 moves the
                    // canvas page; its taps still reach it and a vertical drag never swipes (§47.2).
                    .offset(x: isYoutubePreview ? swipeOffset * unit : 0)
                    .horizontalPan(isEnabled: isYoutubePreview && swipeTarget == nil, dominance: Self.swipeDominance,
                                   onChanged: { swipe($0, width: unit * Self.referenceWidth) },
                                   onEnded: { endSwipe($0, width: unit * Self.referenceWidth) })
            } else {
                Spacer(minLength: 0)
            }
            if showsActivity {
                furniture(unit: unit)
                    // §47.1: the pinned pill is the page's, so it slides with it.
                    .offset(x: swipeOffset * unit, y: -keyboardOverlap)
                    // §28 (D39): the pinned pill is a page object too — dimmed while editing.
                    .opacity(dimsFurniture ? Self.editDimOpacity : 1)
                    .animation(Self.editTransition, value: dimsFurniture)
            }
            if state.videoScrubberVisible && isAttachedVideo {
                ScrubTrack(
                    elapsed: state.videoElapsed,
                    duration: state.videoDuration,
                    dragging: videoScrubbing,
                    onSeek: onVideoSeek,
                    onDraggingChange: {
                        videoScrubbing = $0
                        onVideoScrubbingChange($0)
                    }
                )
                .ui2Element("C-004 ScrubTrack")
                .padding(.horizontal, Token.Space.pageMargin)
                .padding(.vertical, Token.Space.step8)
                // Reads over any picture ("fully visible", owner walk 2026-11-25).
                .background(Token.black50)
            }
            // §50 / §51 (cover-editor-polish, owner walk 2026-12-12): for the whole of cover Edit the
            // chips rail is off screen — it slides down as Edit opens and back up from below as the
            // cover returns to Preview, as a text page's chips trade places with its Edit bar (§41.4).
            // It never comes back while a cover text's keyboard is up, so it never shows above it.
            if mode != .manipulating && !hidesRailForCover {
                railStack
                    .transition(.move(edge: .bottom))
            }
        }
        .animation(reduceMotion ? nil : Token.Motion.sheetPresent, value: hidesRailForCover)
        // §2 item 5: the stack runs to the bottom; C-081's 16pt inset clears the corners (§10.1).
        .ignoresSafeArea(.container, edges: .bottom)
        // §2 item 6: the container's resting bottom is this column's bottom. Measured here, outside the
        // container's keyboard offset — measured inside it, the offset fed back and cancelled itself.
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { containerBottom = $0 }
    }

    /// editor-thumb-and-bar (owner video 2026-12-12): the page area between the header and the chips rail. It is
    /// sized by the column — whatever room the header and the rail leave — never by the hosted page: a page taller
    /// than the area (the YouTube zero state's fixed 775 page, hosted without a scroll view) is laid out in that
    /// room, top-aligned and clipped, so it can never push the chips rail below the screen. The page is still
    /// offered exactly the area's size, as before.
    private func hostedPageArea(_ page: some View) -> some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                page.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .clipped()
    }

    /// §51: the cover is in Edit — nothing typed (`coverEditing`) or a text typed (`coverTextEditing`).
    private var hidesRailForCover: Bool { state.coverEditing || state.coverTextEditing }

    /// §28 (D39): the pinned pill dims with the page while a text is edited or a block typed.
    private var dimsFurniture: Bool { editedIndex != nil || (isBlockPage && isToolMode) }

    /// §2 item 3: page furniture drawn in points from wu, fixed to the screen: the Selection row
    /// and the pinned pill.
    @ViewBuilder
    private func furniture(unit: CGFloat) -> some View {
        if mode == .highlighting && !state.selectedHighlightID.isEmpty {
            selectionRow(unit: unit)
        } else if isPaged, let pinned = actions.first(where: { $0.placement == .pinned }) {
            // §41.3: the player's own pill (C-139), standing above the bottom bar; inert here.
            PinnedActionPill(label: pinned.label, unit: unit)
                .ui2Element("C-139 PinnedActionPill")
                .padding(.horizontal, Self.pinnedInset * unit)
                .padding(.bottom, Self.pinnedInset * unit)
                .allowsHitTesting(false)
        } else if let pinned = actions.first(where: { $0.placement == .pinned }) {
            // FLAGGED LITERAL — activities-editor §2: the pinned pill, a screen-drawn preview with
            // no registry row, 46 wu tall, 16 wu inset.
            SwiftUI.Text(verbatim: pinned.label)
                .designTextStyle(Token.TypeStyle.calloutBold)
                .foregroundStyle(Token.black)
                .frame(width: Self.referenceWidth - 2 * Self.pinnedInset, height: Self.pinnedHeight)
                .background(Token.white100, in: Capsule())
                .ui2Element("Pinned action preview")
                .scaleEffect(unit)
                .frame(width: (Self.referenceWidth - 2 * Self.pinnedInset) * unit, height: Self.pinnedHeight * unit)
                .padding(.bottom, Self.pinnedInset * unit)
                .allowsHitTesting(false)
        }
    }

    // MARK: - §14: the type grid and the read-only page

    /// §14.1 `typeGrid`: C-086 in place of the canvas, between the header and the chips rail —
    /// laid out as ActivityNewScreen lays it (page-margin inset, scrolls when it overflows).
    private var typeGrid: some View {
        ScrollView(.vertical) {
            ActivityTypeGrid(
                pendingType: ActivityTypeGrid.ActivityType(rawValue: state.pendingType),
                unavailableTypes: Set(state.unavailableTypes.compactMap(ActivityTypeGrid.ActivityType.init(rawValue:))),
                onSelect: { onPickType($0.rawValue) }
            )
            .ui2Element("C-086 ActivityTypeGrid")
            .padding(Token.Space.pageMargin)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .frame(maxHeight: .infinity)
    }

    /// §14.1 `readOnly`: the activity drawn as a member sees a page the player can't play here —
    /// C-091 in viewer mode with the poster as the page image, the title and the note as C-092,
    /// centred (the player's fallback page). Not interactive; no edit mode, no tool stack.
    private var readOnlyPage: some View {
        var page = ActivityCanvas<AnyView>.Background(color: pageColor)
        if let url = URL(string: state.readOnlyPosterURL), !state.readOnlyPosterURL.isEmpty {
            page.image = .init(imageURL: url, focal: CGPoint(x: 0.5, y: 0.5))
        }
        // §39.4: `youtube` without a supplied page is drawn as the read-only YouTube page.
        let kind = youtubeFallsBackToReadOnly ? "youtube" : state.readOnlyKind
        let title = state.readOnlyTitle.isEmpty
            ? (ActivityTypeGrid.ActivityType(rawValue: kind)?.title ?? "")
            : state.readOnlyTitle
        return ActivityCanvas<AnyView>(
            background: page,
            mode: .viewer,
            content: {
                AnyView(
                    VStack(spacing: Self.readOnlyGap) {
                        // §36.1: a video page draws neither title nor note.
                        if !isAttachedVideo {
                            // FLAGGED LITERAL — activities-player §2 fallback page: title 700, 24.
                            CanvasTextObject(text: title, mode: .viewer, font: .sans, weight: .bold,
                                             size: Self.readOnlyTitleSize, alignment: .center, editing: false)
                                .ui2Element("C-092 CanvasTextObject")
                            // FLAGGED LITERAL — activities-player §2 fallback page: body 400, 16.
                            CanvasTextObject(text: Self.readOnlyNote, mode: .viewer, font: .sans, weight: .regular,
                                             size: Self.readOnlyNoteSize, alignment: .center, editing: false)
                                .ui2Element("C-092 CanvasTextObject 2")
                        }
                    }
                    .frame(width: Self.editSlotWidth)
                    .position(x: Self.referenceWidth / 2, y: Self.referenceHeight / 2)
                )
            },
            verticalAnchor: .center
        )
        .ui2Element("C-091 ActivityCanvas")
        .allowsHitTesting(false)
        .overlay {
            if isAttachedVideo { attachedVideo(named: title) }
        }
    }

    /// §36.1–36.3: over the attached video's page — "Processing…" while there is no still, the
    /// container's player layer, and the tap (play) and 0.5 s hold (menu).
    private func attachedVideo(named name: String) -> some View {
        ZStack {
            if state.readOnlyPosterURL.isEmpty {
                SwiftUI.Text(verbatim: Self.processingLabel)
                    .designTextStyle(Token.TypeStyle.bodySm)
                    .foregroundStyle(Token.textSecondary)
                    .ui2Element("Processing label")
            }
            if let videoLayer {
                VideoLayerHost(layer: videoLayer)
                    .id(ObjectIdentifier(videoLayer))
                    .clipped()
                    .allowsHitTesting(false)
            }
            if !state.readOnlyPosterURL.isEmpty && !state.videoPlaying {
                Glyph(.playFilledAltCarbon, size: .lg, tint: Token.white100)
                    .frame(width: Self.playDisc, height: Self.playDisc)
                    .background(Token.black50, in: Circle())
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .ui2Element("Play glyph")
            }
            Color.clear
                .contentShape(Rectangle())
                // The hold goes first: once it succeeds, the lift is not a tap.
                .gesture(
                    LongPressGesture(minimumDuration: Self.videoHold)
                        .onEnded { _ in openVideoMenu() }
                        .exclusively(before: TapGesture().onEnded { onVideoTap() })
                )
                .accessibilityElement()
                .accessibilityLabel(name)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onVideoTap() }
                .accessibilityAction(named: Self.videoMenuAction) { openVideoMenu() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func openVideoMenu() {
        videoOverlay = .menu
        onVideoMenu()
    }

    /// The menu slid out: the confirm takes its place when Delete closed it (one hosted overlay at
    /// a time).
    private func videoMenuHidden() {
        guard confirmFollowsMenu else { return }
        confirmFollowsMenu = false
        if isAttachedVideo { videoOverlay = .confirm }
    }

    /// §35.1 `videoPending`: the local poster frame full-bleed under §14's page rules, with
    /// "Uploading…" and a C-076 ActivitySpinner centred over it. Not interactive.
    private var videoPendingPage: some View {
        var page = ActivityCanvas<AnyView>.Background(color: pageColor)
        if let url = state.videoPendingPosterURL {
            page.image = .init(imageURL: url, focal: CGPoint(x: 0.5, y: 0.5))
        }
        return ActivityCanvas<AnyView>(
            background: page,
            mode: .viewer,
            content: { AnyView(EmptyView()) },
            verticalAnchor: .center
        )
        .ui2Element("C-091 ActivityCanvas")
        .overlay {
            HStack(spacing: Token.Space.elementGap) {
                ActivitySpinner(size: Self.uploadingSpinnerSize, color: Token.white100)
                    .ui2Element("C-076 ActivitySpinner")
                SwiftUI.Text(verbatim: Self.uploadingLabel)
                    .designTextStyle(Token.TypeStyle.calloutBold)
                    .foregroundStyle(Token.white100)
                    .ui2Element("Uploading label")
            }
            // FLAGGED — §35.1: the "Uploading…" pill is undrawn; white on `color-black` 50%.
            .padding(.horizontal, Token.Space.cardPadding)
            .padding(.vertical, Token.Space.elementGap)
            .background(Token.black50, in: Capsule())
            .ui2Element("Uploading pill")
        }
        .allowsHitTesting(false)
    }

    /// §36.4: C-066 with Replace and Delete, and the menu's own Done.
    private var videoMenu: some View {
        ActionMenuOverlay(
            actions: [Self.replaceVideoAction, Self.deleteVideoAction],
            onSelect: { action in
                videoOverlay = .none
                if action.id == Self.replaceVideoAction.id {
                    onReplaceVideo()
                } else {
                    confirmFollowsMenu = true
                    onDelete()
                }
            },
            onDone: { videoOverlay = .none }
        )
        .ui2Element("C-066 ActionMenuOverlay")
    }

    /// §36.5: C-066's Confirmation form.
    private var videoDeleteConfirm: some View {
        ActionMenuOverlay(
            title: Self.deleteVideoTitle,
            actions: [Self.deleteVideoAction],
            doneLabel: Self.cancelLabel,
            onSelect: { _ in
                videoOverlay = .none
                onDeleteConfirmed()
            },
            onDone: { videoOverlay = .none },
            note: state.deleteEverywhereNote,
            toggleLabel: Self.deleteEverywhereLabel,
            toggleOn: state.deleteEverywhereOn,
            toggleEnabled: state.deleteEverywhereEnabled,
            onToggleChange: onDeleteEverywhereToggle
        )
        .ui2Element("C-066 ActionMenuOverlay")
    }

    /// The capture stand-in: the presented layer at rest, as `actionMenuPresentation` lays it out.
    private var captureVideoOverlay: some View {
        ZStack(alignment: .bottom) {
            Token.black80
                .ignoresSafeArea()
                .ui2Element("Dim")
            Group {
                if videoOverlay == .confirm { videoDeleteConfirm } else { videoMenu }
            }
                .padding(.horizontal, ActionMenuMotion.edgeInset)
                .padding(.bottom, ActionMenuMotion.edgeInset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    // MARK: - §2 item 2: the header

    private var header: some View {
        // §2 item 2 / §9.3 (owner ruling 2026-11-08): Idle is `backAndLink` — back leading and a
        // trailing Done enabled by `canSave`; Load-failed is back only (§9.4); Editing /
        // Highlighting is `textButtons` Cancel · Done.
        PageHeader(
            // §50.2: while a cover text is edited, Cancel at the left and the C-159 check at the right.
            // Owner 2026-12-14 (editor-cancel-save): the whole of Edit is `textButtons` — Cancel leaves Edit for this
            // activity (`onCancel`); the back glyph is Preview's alone.
            style: isToolMode || state.coverTextEditing
                ? .textButtons
                : (state.loadFailed || showsReviewSave ? .default : (isInEdit ? .textButtons : .backAndLink)),
            title: Self.title,
            showTitle: true,
            showIcons: false,
            showsDone: showsReviewSave || state.coverTextEditing,
            leadingGlyph: .back,
            rightButtons: [],
            // §50.2: the check is the trailing control — no text action beside it.
            // editor-cancel-save: "Done" until the page differs from how Edit found it, then "Save".
            trailingLabel: state.coverTextEditing ? "" : (state.editChanged ? Self.saveLabel : Self.doneLabel),
            // Owner 2026-12-10: in page Edit mode Done is always live (it leaves the editor), even
            // with nothing to save — the bar's ✓ only returns to Preview.
            // §51.3: while the cover is edited, Done is live whatever `canSave` says.
            trailingEnabled: isToolMode || state.canSave || (isPaged && state.pageMode == "edit") || state.coverEditing,
            onLeading: onBack,
            onCancel: onCancel,
            // §20.2: Done ends the highlighting mode of an object.
            onDone: showsReviewSave ? onReviewSave : (endsHighlighting ? onEndHighlighting : onDone)
        )
        .modifier(ReviewSaveAccessibility(active: showsReviewSave, title: Self.title,
                                          onBack: onBack, onSave: onReviewSave))
        .modifier(CoverTextAccessibility(active: state.coverTextEditing, title: Self.title,
                                         onCancel: onCancel, onDone: onDone))
        // OQ-activities-editor-49 (owner, 2026-11-12): the header keeps C-040's `.light`
        // `toolbarTone` default whatever the page tone — its band is opaque, not over the page.
        // §2 deviation 7: the 1px hairline under C-040 is the screen's, not the component's.
        .overlay(alignment: .bottom) {
            Token.layoutBorder
                // GAP — activities-editor §2 item 2: 1px hairline, no stroke token.
                .frame(height: Self.hairline)
        }
        // §2: opaque over the page, up through the status bar.
        .background(Token.layoutBackground.ignoresSafeArea(.container, edges: .top))
        .ui2Element("C-040 PageHeader")
        // §3 Manipulating: chrome hidden (fades out); the layout keeps its place.
        .opacity(mode == .manipulating ? 0 : 1)
        .modifier(recorderChromeFade)
    }

    /// §20.2 / §41.9: Done ends the highlighting of an object, or of a block.
    private var endsHighlighting: Bool { highlightingIndex != nil || (isBlockPage && mode == .highlighting) }

    /// §36.6: the header's trailing control is C-040's check, in place of the Done text.
    /// §50.4: `coverTextEditing` wins over `reviewSaving`.
    private var showsReviewSave: Bool {
        state.reviewSaving && !isToolMode && !state.loadFailed && !state.coverTextEditing
    }

    /// §50.2: VoiceOver reads "Cancel", the title and "Done" — the header's empty text action is not read.
    private struct CoverTextAccessibility: ViewModifier {
        let active: Bool
        let title: String
        let onCancel: () -> Void
        let onDone: () -> Void

        func body(content: Content) -> some View {
            if active {
                content.accessibilityRepresentation {
                    HStack {
                        SwiftUI.Button(ActivitiesEditorScreen.cancelLabel, action: onCancel)
                        SwiftUI.Text(title)
                            .accessibilityAddTraits(.isHeader)
                            .frame(maxWidth: .infinity)
                        SwiftUI.Button(ActivitiesEditorScreen.doneLabel, action: onDone)
                    }
                }
            } else {
                content
            }
        }
    }

    /// §36.6: C-040 reads its check as "Done"; here VoiceOver reads back, title and "Save".
    private struct ReviewSaveAccessibility: ViewModifier {
        let active: Bool
        let title: String
        let onBack: () -> Void
        let onSave: () -> Void

        func body(content: Content) -> some View {
            if active {
                content.accessibilityRepresentation {
                    HStack {
                        SwiftUI.Button(GlyphButton.Glyph.back.accessibilityLabel, action: onBack)
                        SwiftUI.Text(title)
                            .accessibilityAddTraits(.isHeader)
                            .frame(maxWidth: .infinity)
                        SwiftUI.Button(ActivitiesEditorScreen.saveLabel, action: onSave)
                    }
                }
            } else {
                content
            }
        }
    }

    /// P3: hidden in place, so the recorder's preview never moves.
    private var recorderChromeFade: RecorderChromeFade { RecorderChromeFade(hidden: recorderHidesChrome) }

    private struct RecorderChromeFade: ViewModifier {
        let hidden: Bool

        func body(content: Content) -> some View {
            content
                .opacity(hidden ? 0 : 1)
                .animation(hidden ? Token.Motion.menuFadeOut : Token.Motion.menuFadeIn, value: hidden)
                .allowsHitTesting(!hidden)
                .accessibilityHidden(hidden)
        }
    }

    // MARK: - §2 item 3: the canvas

    private func canvas(unit: CGFloat, viewport: CGFloat, safeTop: CGFloat) -> some View {
        let objects = shownObjects
        let headerBottom = (safeTop + Self.headerHeight) / unit
        let pinned = actions.contains { $0.placement == .pinned }
        // §21.1 (D26): a tall page states its own height — C-091 sizes the page from it — else
        // §2: fixed at drag start, so neither the page nor any object re-places under the finger.
        // §41.7 / §41.8: in Preview and Edit the extent is the player's, so the page is as tall as
        // a member's, and every page scrolls within its insets.
        let extent = isPaged ? pagedExtent(unit: unit)
            : isTallPage ? tallPageExtent(pinned: pinned)
            : (dragExtent ?? measuredExtent(objects))
        let offset = pageOffset(viewport: viewport, unit: unit)
        let insets = isPaged ? pagedInsets(viewport: viewport, unit: unit, headerBottom: headerBottom) : .init()
        return ActivityCanvas<AnyView>(
            background: background,
            // §31.1 (D48): C-091 draws the target in `manipulating` only, so a live one-finger drag
            // shows the canvas that mode while the target is up.
            // §41.9 (D32): a block page stays `idle` to C-091, which scrolls in that mode only.
            // §41.7 (D29): a text page scrolls while a text is open, too.
            // §65.5 (D9): a drawing under a gesture locks a Bible page's scroll; its move shows the target.
            mode: isBlockPage ? (mode == .manipulating || liveDrawing != nil ? .manipulating : .idle)
                : Self.canvasMode(liveDeleteTarget != nil ? .manipulating : mode, textPage: isPagedText, voiceOver: voiceOver),
            content: { AnyView(canvasContent(objects, unit: unit, viewport: viewport, topInset: insets.top)) },
            onTapEmpty: { point in
                if isPreview {
                    tapPreview(at: point)
                } else if isBlockPage {
                    tapStack(at: point.y - offset)
                } else {
                    tapCanvas(at: point)
                }
            },
            // §18.7 (D33): the guides active now — the centre guide is one of them.
            activeGuides: canvasGuides(viewport: viewport, unit: unit),
            // §31.1 (D48): the live target is the screen's; `State.deleteTargetShown` is previews only.
            deleteTarget: liveDeleteTarget
                ?? (state.deleteTargetShown ? (state.deleteTargetArmed ? .armed : .visible) : nil),
            // §32.1 (D50): the zone the dragged object's frame is tested against.
            onDeleteTargetFrame: { zone in if zone != deleteZone { deleteZone = zone } },
            bottomSafeArea: safeBottom,
            // §59.2 (D20): the page's anchor, no longer a hardcoded `.center`.
            verticalAnchor: state.verticalAnchor,
            contentExtent: extent,
            // §2 (D3): the screen only turns the guides on — §18.7 (D33): only while the
            // dragged layer enters a zone.
            reservedZones: draggedEntersZone(viewport: viewport, unit: unit),
            pinnedAction: pinned,
            // §62.4 (text-edit-in-place D13): on a text page the handles sit on the open text's drawn frame.
            widthHandles: mode == .editing
                ? isPagedText ? inPlaceWidthHandles(pageOffset: offset)
                : widthHandles(pageOffset: offset, slotShift: editSlotShift(viewport: viewport, unit: unit)) : nil,
            onResizeWidth: resizeDraft,
            // §21.1 (D26): a page taller than 956 scrolls inside the canvas and §2's scroll insets
            // apply again, so the first and last content clear the bars; autoscroll stays off.
            scrollInsets: isPaged ? insets
                : isTallPage
                ? .init(top: headerBottom, bottom: (containerHeight + keyboardOverlap) / unit)
                : .init(),
            // §33.1 (D51): the page scroll, so the edit slot stays on the slider's screen point.
            onPageScrollChange: { scroll in
                if scroll != canvasPageScroll { canvasPageScroll = scroll; onPageScroll(scroll) }
            },
            // §11 (D24): otherwise (`text` pages) the canvas is fixed to the screen in every mode —
            // no scroll range, no scroll insets, no autoscroll. The header and bottom area stay
            // opaque over it.
            // §61.4 (house rule 4, D3): Edit keeps the pre-theme rule, so the open block still
            // scrolls above the keyboard (§41.7); in Preview a themed Bible page scrolls only when
            // its content overflows, on any tier (as the player).
            scrolls: state.flowTheme != nil && isBlockPage && isPreview ? themedOverflows : isPaged || isTallPage,
            // §41: a page in Preview or Edit opens resting below the header — page y 0 just under it.
            restAtInsetTop: isPaged,
            // §59.2 (D8, D13): the theme's decorations, italic, case and line height.
            textTheme: themeForCanvas,
            // member-preview D11: the theme is read from the catalogue the app passes.
            catalogue: catalogue,
            // §59.3 (D19): nothing on the page moves, scales or is dragged to delete.
            placementLocked: state.placementLocked,
            // §64.3 (D7, D20): a text page's drawings, under its texts — as the live gesture has them.
            lineArt: isBlockPage ? [] : shownLineArt,
            // §64.4 (D5): the box and its 8 handles, around the drawing under a gesture or the selected one.
            selectedLineArtID: liveDrawing?.id ?? state.selectedLineArtID,
            // §64.10 (D30): in Edit a drawing is one accessibility element; outside it, hidden.
            lineArtEditable: lineArtInEdit,
            onLineArtSelect: { onLineArtSelect($0) },
            // §64.7 (D23): a moved drawing shows its guides and the delete target on a locked page too.
            lineArtMoving: liveDrawing != nil
        )
        // §41.7: scrolling the page with a text or a block open never takes its keyboard away.
        .scrollDismissesKeyboard(isPaged ? .never : .automatic)
        // §41.10 (D36): Preview's one action, on every element of the page.
        .accessibilityActions {
            if isPreview {
                SwiftUI.Button(Self.editPageLabel) {
                    onEnterEdit(CGPoint(x: Self.referenceWidth / 2, y: Self.referenceHeight / 2))
                }
            }
        }
        .coordinateSpace(.named(Self.screenSpace))
        .overlay(alignment: .topLeading) {
            if mode == .editing {
                // §2 item 3 handle / thumb separation (1): C-091 draws its handles above its slot,
                // so the slider sits over the canvas — above them in hit order, and fixed to the
                // viewport.
                sizeLine(viewport: viewport * unit, top: safeTop + Self.headerHeight)
            }
        }
    }

    // MARK: - The size line

    /// C-093 §2: placed by layout — trailing edge, centred in the free space between the header's
    /// bottom and the top of the rail stack (above the keyboard). Its gesture is its own; each
    /// frame is display-only (§9.1a), with one ObjectEdit from `onEnded`. All lengths are pt.
    private func sizeLine(viewport: CGFloat, top: CGFloat) -> some View {
        let free = max(viewport - top - containerHeight - keyboardOverlap, 0)
        return TextSizeSlider(value: sliderValue,
                              length: max(min(Self.sliderLength, free - Self.sliderClearance), 0),
                              onChange: changeSize, onEnded: commitSize)
            .ui2Element("C-093 TextSizeSlider")
            // Fixed at the trailing edge (owner 2026-11-24, video-polish D11; retires D30).
            .padding(.trailing, Self.sliderInset)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .frame(height: free)
            .padding(.top, top)
    }

    /// §9.1a: one slider frame — display only, no report.
    private func changeSize(_ value: CGFloat) {
        guard let editedIndex else { return }
        if sizeBeforeDrag == nil { sizeBeforeDrag = draftSize }
        apply(.init(index: editedIndex, size: CGFloat(Self.size(forSlider: value))), report: false)
    }

    /// §9.1a parity: the lift reports the size once.
    private func commitSize() {
        if let before = sizeBeforeDrag, let editedIndex, draftSize != before {
            apply(.init(index: editedIndex, size: draftSize))
        }
        sizeBeforeDrag = nil
    }

    /// C-091's `content` slot, laid out in wu: the committed objects at their transforms, the
    /// edited object at the edit slot and the inline action previews.
    private func canvasContent(_ objects: [CommittedObject], unit: CGFloat, viewport: CGFloat,
                               topInset: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if isBlockPage {
                if let flow = state.flowTheme {
                    // §60.1: the theme's layers under the blocks.
                    FlowThemeLayers(style: flow, pageHeight: max(viewport, Self.referenceHeight,
                                                                   stackFrames.last?.maxY ?? 0),
                                    content: flow.panel == nil ? nil : themedContentRect,
                                    bandCitation: bandCitationIndex.map { shownBlocks[$0].text })
                }
                // §65.2 (D8): the drawings inside the content — over the theme's layers, under the
                // blocks, clipped to the page's height. In Preview they take no touch (D15).
                if !state.lineArt.isEmpty {
                    LineArtLayer(items: shownLineArt)
                        .frame(width: Self.referenceWidth, height: bibleContentHeight, alignment: .topLeading)
                        .clipped()
                        .ui2Element("C-179 LineArtLayer")
                }
                blockStack
                    // §60.1: verse styles, quotes, drop cap and italic are C-092's.
                    .environment(\.flowThemeStyle, state.flowTheme)
                    // §61.4 (D3): the fade only on the passage tier (`scrolls`), only while it overflows.
                    .modifier(FlowThemeFadeMask(active: state.flowTheme?.scrolls == true && themedOverflows,
                                                viewport: viewport))
                if lineArtInEdit && !state.lineArt.isEmpty {
                    bibleLineArtFurniture
                        .zIndex(1)
                }
            } else {
                ForEach(objects.indices, id: \.self) { index in
                    canvasObject(objects[index], index: index, unit: unit, viewport: viewport)
                }
            }
            if isPaged {
                pagedActionRows(unit: unit)
                    .zIndex(2)
            } else {
                actionPreviews(objects)
                    // The edited object renders above the others (OQ-010), still under the previews.
                    .zIndex(2)
            }
        }
        // §41.3: Preview takes no touch on the page's objects — every tap is the page's.
        .allowsHitTesting(!isPreview)
        .background(alignment: .topLeading) {
            if isPaged { scrollDriver(unit: unit, viewport: viewport, topInset: topInset) }
        }
        // §41.7: where page y 0 sits on screen now (wu), so the bridge's grab areas follow a
        // scrolled text page — the touch that starts on an editable object acts on it.
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.screenSpace)).minY } action: { top in
            canvasContentTop = top / unit
        }
    }

    /// One C-092 per object, the same view whether committed or edited (§13.2): entering or
    /// leaving Editing changes its placement, so the object animates between its committed
    /// transform and the edit slot — position, scale and rotation in one curve — and never jumps.
    private func canvasObject(_ object: CommittedObject, index: Int, unit: CGFloat, viewport: CGFloat) -> some View {
        let isEdited = index == editedIndex
        // §62.1 (text-edit-in-place D1, D2): on a text page the edited and the highlighting object stay at
        // their stored transform — centre, width, scale and rotation; there is no edit slot.
        let inPlace = isPagedText
        // §20.2: the highlighting object takes the edit slot at full size, with its spans.
        let isSlotted = !inPlace && (isEdited || index == highlightingIndex)
        // §32.2 (D50): armed, the dragged object docks — 20 % on the ring's top edge.
        let dock = dockPosition(index, unit: unit, viewport: viewport)
        return CanvasTextObject(
            text: object.text,
            onChange: { if isEdited { apply(.init(index: index, text: $0)) } },
            font: object.font,
            weight: object.weight,
            size: object.size,
            color: object.color,
            alignment: object.alignment,
            label: object.label,
            listStyle: isEdited ? .none : object.listStyle,
            startNumber: isEdited ? 1 : object.startNumber,
            marks: isEdited ? [] : object.marks,
            animation: isEdited ? draftAnimation : .none,
            animationStart: isEdited ? draftAnimationStart : nil,
            effect: isEdited && draftEffect != .none ? draftEffect : object.effect,
            // At the edit slot the object is drawn unscaled and unrotated (§3: re-opening shows it at `size`);
            // its committed transform returns on Done. §62.1: on a text page it keeps its stored transform.
            transform: isSlotted ? .identity : dock != nil ? dockedTransform(object.transform) : object.transform,
            // §10.10: drag, pinch and rotate are the canvas-wide recognizers' (`CanvasManipulation`);
            // the object only says it is under the first touch.
            manipulation: .host,
            // #12: a page rail (Background, tool 2 · Actions, tool 7) open over the edit drops the
            // keyboard — C-092 resigns its input while `editing` is false. The mode stays Editing
            // and every keystroke is already applied, so nothing is committed or discarded; the
            // caret returns when the rail closes (§10.6: ending the edit would close the rail).
            editing: isEdited && !isPageRailOpen,
            // §20.2 (D21): the highlighting object takes C-092's hold-drag selection.
            isHighlighting: index == highlightingIndex,
            highlights: isEdited ? [] : object.highlights,
            onHighlightRange: { start, end in onHighlightRange(index, start, end) },
            // D25: the object the finger-down grabbed — the topmost grab area may not be this box.
            onTap: {
                // D42: while the text editor is active the canvas owns every tap (tap-off).
                guard !isEditingText || index == highlightingIndex else { return }
                let target = tapTarget ?? index
                if target != editedIndex { tapObject(target) }
            },
            // §29.1 (D43): updated on every report; the edited object's draft layout is held until it closes.
            onTextBounds: { rect in
                drawnGlyphRects[index] = rect
                if index != editedIndex { measuredGlyphRects[index] = rect }
            },
            // §62.6 (text-edit-in-place D5): the page's placeholder; nil = C-092's own.
            placeholder: state.placeholder
        )
        // D42: while the text editor is active only the edited object takes touches; a tap on any
        // other falls through to the canvas, which ends the edit.
        .allowsHitTesting(!isEditingText || isEdited || index == highlightingIndex)
        // §2 item 3 + §3 Editing: the edited object alone at the edit slot, centred on 478 wu
        // before C-091's offset; alignment anchors a narrower block 24 wu from the canvas edge
        // (tool 3). C-092 never offsets itself (its §2): the screen places a committed object at
        // `transform.position`.
        .frame(width: isEdited ? draftLayoutWidth : object.transform.width ?? Self.editSlotWidth)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            drawnHeights[index] = height
            if index != editedIndex { measuredHeights[index] = height }
        }
        // Closing an edit that resized the object changes no layout, so neither report above comes again: take
        // what is drawn, or drags and snapping go on using the box from before the edit.
        .onChange(of: isEdited) { _, edited in
            guard !edited else { return }
            if let height = drawnHeights[index] { measuredHeights[index] = height }
            if let rect = drawnGlyphRects[index] { measuredGlyphRects[index] = rect }
        }
        // D50 fix: the object's real on-screen frame — the dock and the arming read it, never a
        // page-offset estimate.
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            drawnFrames[index] = frame
        }
        .ui2Element(index == 0 ? "C-092 CanvasTextObject" : "C-092 CanvasTextObject \(index + 1)")
        // §33.2 (D51): the slot is the slider's screen point in page space — 0 on a text page.
        // §62.1 (text-edit-in-place D1): on a text page the edited object stays where it is drawn.
        .position(inPlace ? dock ?? object.transform.position
                  : isEdited ? CGPoint(x: draftCentreX, y: Self.editSlotY + editSlotShift(viewport: viewport, unit: unit))
                  : isSlotted ? CGPoint(x: Self.referenceWidth / 2, y: Self.editSlotY + editSlotShift(viewport: viewport, unit: unit))
                  : dock ?? object.transform.position)
        .zIndex(isSlotted || (inPlace && (isEdited || index == highlightingIndex)) ? 1 : 0)
        // §28 (D39): while one object is edited, every other object fades to 10 % so the edited
        // text reads over any page; it rides the same edit transition in and out.
        .opacity(editedIndex != nil && !isEdited ? Self.editDimOpacity : 1)
        // §13.2: Idle ↔ Editing is one animation — one ease-out for position, scale and rotation,
        // no delayed dispatch. A gesture frame never changes `editedIndex`, so it stays 1:1.
        .animation(Self.editTransition, value: editedIndex)
        .animation(Self.editTransition, value: highlightingIndex)
        // §32.2 (D50): into the dock and back out — display only, scoped to the dock flag; a finger
        // frame never flips it, so the tracking path stays unanimated.
        .animation(reduceMotion ? nil : Self.dockAnimation, value: dock != nil)
        // §32.3 (D50): released on the target — gone at once, outside every animation above.
        // §41.3: an empty object draws nothing in Preview, as in the player (no placeholder).
        .opacity(index == deletedIndex || (isPreview && object.text.isEmpty) ? 0 : 1)
        .accessibilityRemoveTraits(isPreview ? .isButton : [])
    }

    /// §32.2 (D50): where a docked object is drawn (page wu) — its glyph rect's centre on the top
    /// edge of C-091's ring — or nil when it is not docked. Live: the dragged object while armed
    /// (and the one just released there). Previews: `deleteTargetArmed` docks the snap layer, else
    /// the first object.
    private func dockPosition(_ index: Int, unit: CGFloat, viewport: CGFloat) -> CGPoint? {
        guard shownObjects.indices.contains(index) else { return nil }
        let docked: Bool
        if index == deletedIndex {
            docked = true
        } else if liveDeleteTarget != nil {
            docked = liveDeleteTarget == .armed && index == (dragged?.index ?? manipulationTarget)
        } else {
            let seeded = shownObjects.indices.contains(state.snapIndex) ? state.snapIndex : 0
            docked = state.deleteTargetShown && state.deleteTargetArmed && index == seeded
        }
        guard docked else { return nil }
        // D50 fix: live, the point fixed at arming (measured on screen); previews keep the formula.
        if let dockPoint { return dockPoint }
        // C-091 places the ring (D48), so its top edge is known without waiting for a measure.
        let ringTop = ActivityCanvas<AnyView>.deleteRingTop(viewport: viewport, bottomSafeArea: safeBottom, unit: unit)
        let shift = glyphShift(index)
        return CGPoint(x: Self.referenceWidth / 2 - shift.dx * Self.dockScale,
                       y: ringTop - viewportOffset(viewport: viewport, unit: unit) - shift.dy * Self.dockScale)
    }

    /// §32.2 (D50): the docked object's transform — its scale at 20 %, rotation kept.
    private func dockedTransform(_ transform: CanvasTextObject.Transform) -> CanvasTextObject.Transform {
        var docked = transform
        docked.scale = transform.scale * Self.dockScale
        return docked
    }

    // MARK: - §10.10: pinch and rotate anywhere on the canvas

    /// §10.10: the canvas-wide drag / pinch / rotate recognizers. They take touches only between
    /// the header and the stack (the canvas a leader sees), in points from the screen's top.
    private func manipulationBridge(size: CGSize, safeTop: CGFloat) -> some View {
        let unit = size.width / Self.referenceWidth
        let top = safeTop + Self.headerHeight
        let bottom = size.height - containerHeight - keyboardOverlap
        return CanvasManipulation(
            accepts: { point in point.y > top && point.y < bottom },
            canBegin: { kind in
                // §64.5 / §64.7 (D23): a drawing moves, scales and rotates on every text page in Edit,
                // placement-locked or not.
                if lineArtTarget(for: kind) != nil { return true }
                // §41.3 / §41.8 (D5): nothing moves in Preview, and no block ever does.
                // §59.3 (D19): nor anything on a placement-locked page.
                guard !isPreview, !isBlockPage, !state.placementLocked else { return false }
                guard manipulationTarget != nil, !isImageRailOpen else { return false }
                // §10.10: while editing, two fingers pinch and rotate the edited object; it never moves.
                return kind != .move || editedIndex == nil
            },
            onUpdate: { manipulate($0, unit: unit, viewport: size.height / unit) },
            onTouchDown: { point in
                if isBlockPage {
                    // §65.4 / §65.5 (D9, D21): a Bible page's drawings — the tap ladder, and the
                    // selected drawing or a handle of it for a drag.
                    let place = point.map { bibleContentPoint($0, unit: unit, viewport: size.height / unit) }
                    bibleTapHit = place.flatMap { lineArtTakesTouches ? Self.bibleTap(at: $0, lineArt: bibleVisibleLineArt,
                                                                                         blockFrames: stackFrames) : nil }
                    lineArtGrab = place.flatMap { bibleLineArtGrab(at: $0, unit: unit) }
                    touchedIndex = nil
                    tapTarget = nil
                    touchWasManipulation = false
                    return
                }
                // D25: the canvas picks the object at the first finger-down, by geometry.
                var target = point.flatMap {
                    Self.grabTarget(at: $0, objects: grabAreas(unit: unit, viewport: size.height / unit),
                                    editedIndex: editedIndex)
                }
                // §64.4 (D26): then the drawing — a handle of the selected one, else nothing where a
                // text is (text wins), else the topmost drawing.
                let drawing = point.flatMap {
                    lineArtHit(at: $0, textHit: target != nil, unit: unit, viewport: size.height / unit)
                }
                if case .handle = drawing { target = nil }
                lineArtGrab = drawing
                touchedIndex = target
                tapTarget = target
                touchWasManipulation = false
            },
            onManipulation: { touchWasManipulation = true },
            onAllUp: { touchedIndex = nil }
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// §10.10: the object two fingers act on — while editing the edited object, otherwise the
    /// committed object under the first touch; none when that touch landed on no object.
    private var manipulationTarget: Int? {
        if let editedIndex { return editedIndex }
        guard mode == .idle || mode == .manipulating, let touchedIndex,
              shownObjects.indices.contains(touchedIndex) else { return nil }
        return touchedIndex
    }

    /// D25: one object's rendered box in the bridge's points — centre, layout width × measured
    /// height, scale and rotation as drawn.
    struct GrabArea: Equatable {
        var center: CGPoint
        var size: CGSize
        var scale: CGFloat = 1
        var rotation: Angle = .zero
    }

    /// D25: every shown object's box, by index, in points from the screen's top (the canvas is the
    /// whole screen; content y is page y less C-091's fixed offset, §11). The edited object sits
    /// at the edit slot, unscaled and unrotated, as `editedObject` draws it.
    private func grabAreas(unit: CGFloat, viewport: CGFloat) -> [GrabArea] {
        if isPreview || isBlockPage { return [] }
        // §41.7: on a text page that scrolls in Edit the boxes follow the page under the bars — the
        // content's measured top is the page's offset less the scroll.
        let placed = pageOffset(viewport: viewport, unit: unit)
        let offset = isPagedText ? (canvasContentTop ?? placed) : placed
        return shownObjects.indices.map { index in
            if index == editedIndex && isPagedText {
                // §62.4 (text-edit-in-place D13): the open text's grab area is its drawn frame — stored centre,
                // the draft width and height, scale and rotation.
                let object = shownObjects[index]
                return GrabArea(
                    center: CGPoint(x: object.transform.position.x * unit,
                                    y: (object.transform.position.y + offset) * unit),
                    size: CGSize(width: draftLayoutWidth * unit, height: draftHeight * unit),
                    scale: object.transform.scale,
                    rotation: object.transform.rotation
                )
            }
            if index == editedIndex {
                // §33.2 (D51): the grab area follows the slotted object.
                return GrabArea(center: CGPoint(x: draftCentreX * unit,
                                                y: (Self.editSlotY + editSlotShift(viewport: viewport, unit: unit) + offset) * unit),
                                size: CGSize(width: draftLayoutWidth * unit, height: draftHeight * unit))
            }
            let object = shownObjects[index]
            return GrabArea(
                center: CGPoint(x: object.transform.position.x * unit,
                                y: (object.transform.position.y + offset) * unit),
                size: CGSize(width: (object.transform.width ?? Self.editSlotWidth) * unit,
                             height: objectHeight(object, index: index) * unit),
                scale: object.transform.scale,
                rotation: object.transform.rotation
            )
        }
    }

    /// D25: the object a touch at `point` grabs. Each grab area is the box scaled, padded by
    /// `grabPadding` on every side and at least `grabMinimum` square, tested in the object's
    /// rotated frame; nil when none holds the touch. Owner walk 2026-12-13: a touch on an object's
    /// own (unpadded) box grabs that object — the edited one first, else the topmost — so a
    /// neighbour's padding never steals a tap on the text itself; only a touch in the padding alone
    /// goes to the object whose box is nearest (ties: the edited one, then the topmost).
    static func grabTarget(at point: CGPoint, objects: [GrabArea], editedIndex: Int?) -> Int? {
        func local(_ area: GrabArea) -> CGPoint {
            let dx = point.x - area.center.x
            let dy = point.y - area.center.y
            let radians = -area.rotation.radians
            return CGPoint(x: dx * cos(radians) - dy * sin(radians), y: dx * sin(radians) + dy * cos(radians))
        }
        func box(_ area: GrabArea) -> CGSize {
            CGSize(width: area.size.width * area.scale, height: area.size.height * area.scale)
        }
        func holds(_ area: GrabArea) -> Bool {
            let p = local(area), b = box(area)
            let width = max(b.width + 2 * grabPadding, grabMinimum)
            let height = max(b.height + 2 * grabPadding, grabMinimum)
            return abs(p.x) <= width / 2 && abs(p.y) <= height / 2
        }
        /// How far the touch is from the object's own box (0 inside it).
        func distance(_ area: GrabArea) -> CGFloat {
            let p = local(area), b = box(area)
            let dx = max(abs(p.x) - b.width / 2, 0)
            let dy = max(abs(p.y) - b.height / 2, 0)
            return (dx * dx + dy * dy).squareRoot()
        }
        // The edited object first, then topmost (last drawn) to bottom.
        var order = Array(objects.indices.reversed())
        if let editedIndex, let at = order.firstIndex(of: editedIndex) { order.insert(order.remove(at: at), at: 0) }
        let candidates = order.filter { holds(objects[$0]) }
        return candidates.min { distance(objects[$0]) < distance(objects[$1]) }
    }

    /// §10.10: the move follows the touches' centroid (1:1 in wu), pinch writes `scale` and rotate
    /// `rotation`, simultaneously, about the object's centre. §9.1a: each frame goes to the display
    /// only; when the last recognizer ends, `endGesture` reports the final transform once.
    private func manipulate(_ update: CanvasManipulation.Update, unit: CGFloat, viewport: CGFloat) {
        // §64.5: a drawing's gesture is its own — a text's never starts while one is in flight.
        if liveDrawing != nil || (update.phase == .began && lineArtTarget(for: update.kind) != nil) {
            manipulateLineArt(update, unit: unit, viewport: viewport)
            return
        }
        if update.phase == .ended {
            activeManipulations.remove(update.kind)
            // §31.2: a second finger lifting first still leaves this gesture ruled out.
            if update.kind != .move { setDeleteTarget(nil) }
            guard activeManipulations.isEmpty else { return }
            // §31.4: all fingers up while armed deletes; a cancelled gesture never does.
            let drop = liveDeleteTarget == .armed && !update.cancelled
            setDeleteTarget(nil)
            deleteRuledOut = false
            dragExtent = nil
            // §18.7: guides draw only while active.
            snapEngaged = SnapEngaged()
            rotationEngaged = nil
            liveGuides = []
            if drop { deleteDragged() } else { endGesture() }
            return
        }
        guard let index = dragged?.index ?? manipulationTarget, shownObjects.indices.contains(index) else { return }
        let shown = shownObjects[index].transform
        switch update.phase {
        case .began:
            if activeManipulations.isEmpty, dragExtent == nil {
                // §41.7: the page height is frozen while an object moves.
                dragExtent = .some(isPagedText ? textObjectExtent : measuredExtent(shownObjects))
            }
            activeManipulations.insert(update.kind)
            trackDeleteTarget(update, index: index, unit: unit, viewport: viewport)
            // Each recognizer starts from the object as it is now, so one restarting mid-gesture
            // (a finger lifted and put back) never snaps the object back.
            switch update.kind {
            case .move: moveBase = shown.position
            case .pinch: scaleBase = shown.scale
            case .rotate: rotationBase = shown.rotation.degrees
            }
        case .changed:
            guard activeManipulations.contains(update.kind) else { return }
            trackDeleteTarget(update, index: index, unit: unit, viewport: viewport)
            var next = shown
            switch update.kind {
            case .move:
                let raw = CGPoint(x: moveBase.x + update.translation.width / unit,
                                  y: moveBase.y + update.translation.height / unit)
                if liveDeleteTarget == .armed {
                    // §31.5: while armed the object does not snap.
                    snapEngaged = SnapEngaged()
                    liveGuides = []
                    next.position = raw
                } else {
                    // §18.2: the position snaps per axis; the snapped value is what the frame shows.
                    next.position = snappedMove(raw, index: index, unit: unit, viewport: viewport)
                }
            case .pinch:
                // §18.3: pinch never snaps.
                next.scale = scaleBase * update.scale
            case .rotate:
                // §18.3: the angle snaps to every 45° within 4°.
                let snapped = Self.snapRotation(rotationBase + update.rotation * 180 / .pi, engaged: rotationEngaged)
                if let angle = snapped.engaged, angle != rotationEngaged { Self.snapHaptic() }
                rotationEngaged = snapped.engaged
                next.rotation = .degrees(snapped.angle)
            }
            var transaction = Transaction()
            transaction.animation = nil
            withTransaction(transaction) { emit(next, index: index) }
        case .ended:
            break
        }
    }

    // MARK: - §64: line art on text pages

    /// §64 (R-02): a drawing's placement while a gesture has it — centre and width in wu, degrees.
    private struct LiveDrawing: Equatable {
        var id: String
        var center: CGPoint
        var width: CGFloat
        var rotation: Double
    }

    /// §64.4: what the first finger of a touch landed on.
    private enum LineArtGrab: Equatable {
        case drawing(String)
        /// A handle of the selected drawing; `direction` is its place on the box, −1…1 per axis.
        case handle(String, direction: CGPoint)

        var id: String {
            switch self {
            case .drawing(let id), .handle(let id, _): return id
            }
        }
    }

    /// §64.3: the page is a text page in Edit — its drawings are selectable there, and only there.
    /// §65.2 (D8): and a Bible page in Edit, the same way.
    private var lineArtInEdit: Bool { isPaged && !isPreview && neighbourSafeTop == nil }

    /// §64.4 (D26): one object is selected at a time — a drawing takes a touch only in Edit while no
    /// text is open or highlighting.
    /// §65.4 (D9): on a Bible page, also while no block is typed in.
    private var lineArtTakesTouches: Bool {
        lineArtInEdit && !isEditingText && !(isBlockPage && !state.typingBlockID.isEmpty)
    }

    /// §64.3: the drawings as drawn now — the live gesture's placement over the app's.
    private var shownLineArt: [LineArtLayer.Item] {
        guard let liveDrawing else { return state.lineArt }
        return state.lineArt.map { item in
            item.id == liveDrawing.id
                ? item.lineArtPlaced(center: liveDrawing.center, width: liveDrawing.width, rotation: liveDrawing.rotation)
                : item
        }
    }

    /// §64.8: the selected drawing, while the bar is its own (Color · Artwork).
    private var selectedLineArt: LineArtLayer.Item? {
        guard lineArtTakesTouches, let id = state.selectedLineArtID else { return nil }
        return state.lineArt.first { $0.id == id }
    }

    /// §64.4 (D26): what a finger at `point` (the bridge's points) lands on — a handle of the
    /// selected drawing; else nothing where a text is (`textHit`: text wins); else the drawing drawn
    /// last (topmost) whose box holds it.
    private func lineArtHit(at point: CGPoint, textHit: Bool, unit: CGFloat, viewport: CGFloat) -> LineArtGrab? {
        guard lineArtTakesTouches, !state.lineArt.isEmpty else { return nil }
        // §41.7: the drawings follow a scrolled page, as the texts' grab areas do.
        let offset = canvasContentTop ?? pageOffset(viewport: viewport, unit: unit)
        let place = CGPoint(x: point.x / unit, y: point.y / unit - offset)
        let reach = Self.lineArtHandleHit / 2 / unit
        if let selected = state.lineArt.first(where: { $0.id == state.selectedLineArtID }) {
            let local = selected.lineArtLocal(place)
            let half = selected.lineArtBoxSize
            for direction in LineArtLayer.Item.lineArtHandleDirections
            where abs(local.x - direction.x * half.width / 2) <= reach
                && abs(local.y - direction.y * half.height / 2) <= reach {
                return .handle(selected.id, direction: direction)
            }
        }
        if textHit { return nil }
        // A thin drawing still has a 44 pt reach.
        return state.lineArt.last { item in
            let local = item.lineArtLocal(place)
            let box = item.lineArtBoxSize
            return abs(local.x) <= max(box.width / 2, reach) && abs(local.y) <= max(box.height / 2, reach)
        }.map { LineArtGrab.drawing($0.id) }
    }

    /// §64.5: the drawing a recogniser acts on — the one already under the gesture; else the one
    /// under the first finger; else, for two fingers that started off every text, the selected one.
    /// nil while a text's gesture is in flight, the Image rail is open, or a rail other than the
    /// drawing's Color is open.
    private func lineArtTarget(for kind: CanvasManipulation.Kind) -> String? {
        guard lineArtTakesTouches, dragged == nil, !isImageRailOpen, openTool == nil || openTool == .color else {
            return nil
        }
        if let liveDrawing { return liveDrawing.id }
        if let lineArtGrab { return lineArtGrab.id }
        guard kind != .move, touchedIndex == nil, let id = state.selectedLineArtID,
              state.lineArt.contains(where: { $0.id == id }) else { return nil }
        return id
    }

    // MARK: - §65: line art on Bible pages

    /// §65.10 `bibleTap`: what a tap on a Bible page in Edit selects.
    enum BibleTap: Equatable {
        case drawing(String)
        case block(Int)
        case empty
    }

    /// §65.4 (D21): the tap ladder — (1) within 16 wu of a drawing's stroke, or inside one of its
    /// filled shapes, topmost first, also over a block; (2) a block; (3) inside a drawing's box,
    /// topmost first; (4) empty. `point`, `lineArt` (drawing order) and `blockFrames` are in content
    /// space, wu.
    static func bibleTap(at point: CGPoint, lineArt: [LineArtLayer.Item], blockFrames: [CGRect]) -> BibleTap {
        if let item = lineArt.last(where: { LineArtEditing.strokeHit(point, item: $0, tolerance: bibleStrokeReach) }) {
            return .drawing(item.id)
        }
        if let index = blockFrames.firstIndex(where: { $0.contains(point) }) { return .block(index) }
        if let item = lineArt.last(where: { item in
            let local = item.lineArtLocal(point)
            let box = item.lineArtBoxSize
            return abs(local.x) <= box.width / 2 && abs(local.y) <= box.height / 2
        }) {
            return .drawing(item.id)
        }
        return .empty
    }

    /// FLAGGED LITERAL — activities-editor §65.4 (D21): a tap within 16 wu of a stroke hits it.
    private static let bibleStrokeReach: CGFloat = 16

    /// §65.7 (D10): the Bible page's height — its blocks', at least 956 wu. A drawing never changes it.
    private var bibleContentHeight: CGFloat {
        max(Self.referenceHeight, state.pageHeight, stackFrames.last?.maxY ?? 0)
    }

    /// §65.7 (D10): a drawing wholly below the page's bottom is kept but not drawn, and takes no touch.
    private var bibleVisibleLineArt: [LineArtLayer.Item] {
        shownLineArt.filter { $0.lineArtBounds.minY < bibleContentHeight }
    }

    /// A bridge point (pt from the screen's top) in the Bible page's content space (wu).
    private func bibleContentPoint(_ point: CGPoint, unit: CGFloat, viewport: CGFloat) -> CGPoint {
        CGPoint(x: point.x / unit, y: point.y / unit - (canvasContentTop ?? pageOffset(viewport: viewport, unit: unit)))
    }

    /// §65.5 (D9): what a drag on a Bible page takes — a handle of the selected drawing, else the
    /// selected drawing's box; an unselected drawing is never dragged (the page scrolls).
    private func bibleLineArtGrab(at place: CGPoint, unit: CGFloat) -> LineArtGrab? {
        guard lineArtTakesTouches, let id = state.selectedLineArtID,
              let selected = bibleVisibleLineArt.first(where: { $0.id == id }) else { return nil }
        let local = selected.lineArtLocal(place)
        let box = selected.lineArtBoxSize
        let reach = Self.lineArtHandleHit / 2 / unit
        for direction in LineArtLayer.Item.lineArtHandleDirections
        where abs(local.x - direction.x * box.width / 2) <= reach && abs(local.y - direction.y * box.height / 2) <= reach {
            return .handle(id, direction: direction)
        }
        guard abs(local.x) <= max(box.width / 2, reach), abs(local.y) <= max(box.height / 2, reach) else { return nil }
        return .drawing(id)
    }

    /// §65.4 (D9): selecting a drawing ends a block's typing, highlighting and any open bar panel.
    private func selectBibleLineArt(_ id: String) {
        endField()
        setOpenTool(nil)
        if mode == .highlighting { onEndHighlighting() }
        if !state.selectedBlockID.isEmpty || !state.typingBlockID.isEmpty { onSelectBlock("") }
        if id != state.selectedLineArtID { onLineArtSelect(id) }
    }

    /// §65.7 (D10): a dragged drawing's centre stays inside 0…440 and 0…the page's height.
    private func bibleHeld(_ center: CGPoint) -> CGPoint {
        CGPoint(x: min(max(center.x, 0), LineArt.pageWidth), y: min(max(center.y, 0), bibleContentHeight))
    }

    /// §65.6 (D9): one move frame on a Bible page, snapped in content space to the page's centre
    /// line, its side margins, every block's frame and every other drawing's box; the guides are
    /// drawn where the content sits on screen now.
    private func snappedBibleLineArtMove(_ raw: CGPoint, drawing: LiveDrawing, item: LineArtLayer.Item,
                                         unit: CGFloat, viewport: CGFloat) -> CGPoint {
        let drawings = state.lineArt.filter { $0.id != drawing.id }.map(\.lineArtBounds)
        let result = Self.lineArtSnap(
            raw,
            size: CGSize(width: drawing.width, height: item.w > 0 ? drawing.width * CGFloat(item.h / item.w) : 0),
            rotation: drawing.rotation,
            others: stackFrames + drawings,
            page: .bible(height: bibleContentHeight, padding: shownPadding),
            unit: unit,
            engaged: snapEngaged
        )
        let gainedX = result.engaged.x != nil && result.engaged.x != snapEngaged.x
        let gainedY = result.engaged.y != nil && result.engaged.y != snapEngaged.y
        if gainedX || gainedY { Self.snapHaptic() }
        snapEngaged = result.engaged
        let top = canvasContentTop ?? pageOffset(viewport: viewport, unit: unit)
        liveGuides = result.guides.map {
            ActivityCanvasGuideSegment(from: CGPoint(x: $0.from.x, y: $0.from.y + top),
                                       to: CGPoint(x: $0.to.x, y: $0.to.y + top))
        }
        return bibleHeld(result.position)
    }

    /// §65.2 / §65.3 (D8, F12): above the blocks, in content space — each drawing's accessibility
    /// element (§64.10) and the selected drawing's box with its 8 handles. Over a block the
    /// selected drawing is traced above it as a faint, fill-less outline, so the handles read as its.
    /// Takes no touch: a tap and every drag are the bridge's.
    private var bibleLineArtFurniture: some View {
        let boxedID = liveDrawing?.id ?? state.selectedLineArtID
        let boxed = bibleVisibleLineArt.first { $0.id == boxedID }
        let blocks = zip(shownBlocks, stackFrames).filter { $0.0.kind != "spacer" }.map(\.1)
        return ZStack(alignment: .topLeading) {
            ForEach(bibleVisibleLineArt) { item in
                Color.clear
                    .frame(width: item.width, height: item.lineArtBoxSize.height)
                    .rotationEffect(.degrees(item.rotation))
                    .position(x: item.center.x, y: item.center.y)
                    .accessibilityElement()
                    .accessibilityLabel("\(item.name), line art")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { selectBibleLineArt(item.id) }
            }
            if let boxed {
                if blocks.contains(where: { $0.intersects(boxed.lineArtBounds) }) {
                    LineArtLayer(items: [Self.outline(of: boxed)])
                        .opacity(Self.lineArtOverBlockOpacity)
                        .ui2Element("C-179 LineArtLayer 2")
                }
                lineArtSelectionBox(boxed)
            }
        }
        .frame(width: Self.referenceWidth, height: bibleContentHeight, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
    }

    /// §65.3 (F12): the drawing's strokes alone — its fills left out.
    private static func outline(of item: LineArtLayer.Item) -> LineArtLayer.Item {
        LineArtLayer.Item(id: item.id, name: item.name, w: item.w, h: item.h,
                          strokes: item.strokes.filter { $0.fill != true }, color: item.color, tones: item.tones,
                          center: item.center, width: item.width, rotation: item.rotation)
    }

    /// §65.3: the box text pages have (§64.4) — a rectangle around the drawing's box, rotated with
    /// it, 4 corner discs and 4 side capsules in the width handles' colour.
    private func lineArtSelectionBox(_ item: LineArtLayer.Item) -> some View {
        let size = item.lineArtBoxSize
        return ZStack {
            Rectangle()
                .strokeBorder(Token.white100, lineWidth: Self.lineArtBoxLine)
            ForEach(Array(LineArtLayer.Item.lineArtHandleDirections.enumerated()), id: \.offset) { index, direction in
                lineArtSelectionHandle(direction, box: size)
                    .ui2Element("Handle \(index + 1)")
                    .position(x: size.width / 2 * (1 + direction.x), y: size.height / 2 * (1 + direction.y))
            }
        }
        .frame(width: size.width, height: size.height)
        .ui2Element("Drawing selection")
        .rotationEffect(.degrees(item.rotation))
        .position(x: item.center.x, y: item.center.y)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func lineArtSelectionHandle(_ direction: CGPoint, box: CGSize) -> some View {
        if direction.x != 0 && direction.y != 0 {
            Circle()
                .fill(Token.white100)
                .frame(width: Self.lineArtCornerHandle, height: Self.lineArtCornerHandle)
        } else if direction.x != 0 {
            Capsule()
                .fill(Token.white100)
                .frame(width: Self.lineArtSideHandle.width,
                       height: min(Self.lineArtSideHandle.height, box.height / Self.lineArtSideHandleShare))
        } else {
            Capsule()
                .fill(Token.white100)
                .frame(width: min(Self.lineArtSideHandle.height, box.width / Self.lineArtSideHandleShare),
                       height: Self.lineArtSideHandle.width)
        }
    }

    /// FLAGGED LITERALS — C-091 §4 `selectedLineArtID` (§64.4): the box's 1 pt line, the 12 pt corner
    /// disc, the text handle's 6 × 28 capsule along a side, at most a third of a short side.
    private static let lineArtBoxLine: CGFloat = 1
    private static let lineArtCornerHandle: CGFloat = 12
    private static let lineArtSideHandle = CGSize(width: 6, height: 28)
    private static let lineArtSideHandleShare: CGFloat = 3
    /// FLAGGED LITERAL — activities-editor §65.3 (F12, new-design default): the faint outline over a block.
    private static let lineArtOverBlockOpacity: Double = 0.4

    /// §64.5 Move / Resize / Rotate: each frame goes to the display only; when the last recogniser
    /// ends, the gesture is reported once — `onLineArtDelete` when dropped on the armed target,
    /// else `onLineArtEdit` with only what changed.
    private func manipulateLineArt(_ update: CanvasManipulation.Update, unit: CGFloat, viewport: CGFloat) {
        if update.phase == .ended {
            activeManipulations.remove(update.kind)
            if update.kind != .move { setDeleteTarget(nil) }
            guard activeManipulations.isEmpty else { return }
            let drop = liveDeleteTarget == .armed && !update.cancelled
            let ended = liveDrawing
            setDeleteTarget(nil)
            deleteRuledOut = false
            snapEngaged = SnapEngaged()
            rotationEngaged = nil
            liveGuides = []
            liveDrawing = nil
            guard let ended, let stored = state.lineArt.first(where: { $0.id == ended.id }) else { return }
            if drop {
                onLineArtDelete(ended.id)
            } else if !update.cancelled, let edit = Self.lineArtEdit(from: stored, to: ended) {
                onLineArtEdit(edit)
            }
            return
        }
        if update.phase == .began, liveDrawing == nil {
            guard let id = lineArtTarget(for: update.kind),
                  let item = state.lineArt.first(where: { $0.id == id }) else { return }
            liveDrawing = LiveDrawing(id: id, center: item.center, width: item.width, rotation: item.rotation)
            // §64.4 (D26): a drag that starts on an unselected drawing selects it and moves it.
            if state.selectedLineArtID != id { onLineArtSelect(id) }
        }
        guard var next = liveDrawing, let item = state.lineArt.first(where: { $0.id == next.id }) else { return }
        if update.phase == .began {
            activeManipulations.insert(update.kind)
            // Each recogniser starts from the drawing as it is now.
            switch update.kind {
            case .move: moveBase = next.center
            case .pinch: lineArtWidthBase = next.width
            case .rotate: rotationBase = next.rotation
            }
            if update.kind == .move, case .handle = lineArtGrab { lineArtWidthBase = next.width }
            trackLineArtDeleteTarget(update)
            return
        }
        guard activeManipulations.contains(update.kind) else { return }
        trackLineArtDeleteTarget(update)
        switch update.kind {
        case .move:
            let moved = CGSize(width: update.translation.width / unit, height: update.translation.height / unit)
            if case .handle(_, let direction) = lineArtGrab {
                // §64.5: a handle scales uniformly about the centre — the finger's travel read along
                // the handle's own arm, as a share of that arm.
                next.width = Self.lineArtWidth(
                    from: lineArtWidthBase,
                    scale: Self.lineArtHandleScale(direction, moved: moved, item: item, width: lineArtWidthBase))
            } else {
                let raw = CGPoint(x: moveBase.x + moved.width, y: moveBase.y + moved.height)
                if liveDeleteTarget == .armed {
                    // §31.5: while armed the object does not snap.
                    snapEngaged = SnapEngaged()
                    liveGuides = []
                    next.center = isBlockPage ? bibleHeld(raw) : raw
                } else {
                    next.center = snappedLineArtMove(raw, drawing: next, item: item, unit: unit, viewport: viewport)
                }
            }
        case .pinch:
            // §64.5: pinch scales uniformly, clamped 40–880 wu; it never snaps.
            next.width = Self.lineArtWidth(from: lineArtWidthBase, scale: update.scale)
        case .rotate:
            // §64.5: text's rotation snapping — every 45°, engaging within 4°, releasing at 6°.
            let snapped = Self.snapRotation(rotationBase + update.rotation * 180 / .pi, engaged: rotationEngaged)
            if let angle = snapped.engaged, angle != rotationEngaged { Self.snapHaptic() }
            rotationEngaged = snapped.engaged
            next.rotation = snapped.angle
        }
        var transaction = Transaction()
        transaction.animation = nil
        withTransaction(transaction) { liveDrawing = next }
    }

    /// §64.6 (D8): one move frame snapped with the §18 engine to the closed list — the page's centre
    /// lines and margins, every text's glyph box (§29) and every other drawing's box — in viewport
    /// wu, as text snaps. Keeps the guides and the engaged targets; a haptic on a new engage (§18.4).
    private func snappedLineArtMove(_ raw: CGPoint, drawing: LiveDrawing, item: LineArtLayer.Item, unit: CGFloat,
                                    viewport: CGFloat) -> CGPoint {
        if isBlockPage { return snappedBibleLineArtMove(raw, drawing: drawing, item: item, unit: unit, viewport: viewport) }
        let offset = viewportOffset(viewport: viewport, unit: unit)
        let texts = snapBoxes(excluding: -1, offset: offset)
        let drawings = state.lineArt.filter { $0.id != drawing.id }.map { $0.lineArtBounds.offsetBy(dx: 0, dy: offset) }
        let result = Self.lineArtSnap(
            CGPoint(x: raw.x, y: raw.y + offset),
            size: CGSize(width: drawing.width, height: item.w > 0 ? drawing.width * CGFloat(item.h / item.w) : 0),
            rotation: drawing.rotation,
            others: texts + drawings,
            page: .text(height: viewport),
            unit: unit,
            engaged: snapEngaged
        )
        let gainedX = result.engaged.x != nil && result.engaged.x != snapEngaged.x
        let gainedY = result.engaged.y != nil && result.engaged.y != snapEngaged.y
        if gainedX || gainedY { Self.snapHaptic() }
        snapEngaged = result.engaged
        liveGuides = result.guides
        return CGPoint(x: result.position.x, y: result.position.y - offset)
    }

    /// §64.7 (D7): text's delete target, for a drawing — shown during a one-finger move; a second
    /// finger, a pinch, a rotate or a handle hides it for the rest of the gesture (§31.2). It arms
    /// while the finger is in C-091's zone, and until the finger is 12 pt past it (§32.2).
    private func trackLineArtDeleteTarget(_ update: CanvasManipulation.Update) {
        var isHandle = false
        if case .handle = lineArtGrab { isHandle = true }
        if update.kind != .move || update.touches > 1 || activeManipulations != [.move] || isHandle {
            deleteRuledOut = true
        }
        guard !deleteRuledOut else {
            setDeleteTarget(nil)
            return
        }
        guard let zone = deleteZone else {
            setDeleteTarget(.visible)
            return
        }
        let reach = liveDeleteTarget == .armed ? Self.deleteHysteresis : 0
        let armed = zone.insetBy(dx: -reach, dy: -reach).contains(update.location)
        if armed && liveDeleteTarget != .armed { Self.snapHaptic() }
        setDeleteTarget(armed ? .armed : .visible)
    }

    /// §64.5: the uniform scale a handle drag asks for — the handle's arm from the box centre (page
    /// wu, rotated with the box), and the finger's travel along it.
    private static func lineArtHandleScale(_ direction: CGPoint, moved: CGSize, item: LineArtLayer.Item,
                                           width: CGFloat) -> CGFloat {
        let half = CGSize(width: width / 2, height: item.w > 0 ? width * CGFloat(item.h / item.w) / 2 : 0)
        let radians = item.rotation * .pi / 180
        let local = CGPoint(x: direction.x * half.width, y: direction.y * half.height)
        let arm = CGPoint(x: local.x * cos(radians) - local.y * sin(radians),
                          y: local.x * sin(radians) + local.y * cos(radians))
        let length = arm.x * arm.x + arm.y * arm.y
        guard length > 0 else { return 1 }
        return max(((arm.x + moved.width) * arm.x + (arm.y + moved.height) * arm.y) / length, 0)
    }

    /// §64.2 `LineArtEdit`: only what the gesture changed; nil when it changed nothing.
    private static func lineArtEdit(from stored: LineArtLayer.Item, to ended: LiveDrawing) -> LineArtEdit? {
        var edit = LineArtEdit(id: stored.id)
        if ended.center.x != stored.center.x { edit.x = ended.center.x }
        if ended.center.y != stored.center.y { edit.y = ended.center.y }
        if ended.width != stored.width { edit.width = ended.width }
        if ended.rotation != stored.rotation { edit.rotation = ended.rotation }
        return edit == LineArtEdit(id: stored.id) ? nil : edit
    }

    /// §64.9 (D9, D10): C-094 for the selected drawing — `designSwatches` as page one (when not
    /// empty), then `palettePages`. A tap resolves to the swatch's own hex and is reported; the
    /// drawing's colour is the app's.
    private func lineArtPalette(_ item: LineArtLayer.Item) -> some View {
        TextColorPalette(
            currentColor: Self.hexColor(item.color) ?? Token.textPrimary,
            swatches: lineArtPalettePages,
            page: palettePage,
            onSelect: { picked in
                if let hex = lineArtHex(picked) { onLineArtColor(hex) }
            },
            onPageChange: { palettePage = $0 },
            onWellTap: onEyedropper,
            showsWell: state.showsEyedropper,
            swatchMaterial: true,
            toolbarTone: state.toolbarTone
        )
        .ui2Element("C-094 TextColorPalette")
    }

    /// §64.9 (D10): the design's own colours, in the order given; a value that is not `#RRGGBB` is
    /// left out. GAP — activities-editor §64.9: a design swatch's VoiceOver name is not stated.
    private var designSwatchPage: [TextColorPalette.NamedColor] {
        state.designSwatches.enumerated().compactMap { index, hex in
            Self.hexColor(hex).map { TextColorPalette.NamedColor(name: "Design color \(index + 1)", color: $0) }
        }
    }

    private var lineArtPalettePages: [[TextColorPalette.NamedColor]] {
        designSwatchPage.isEmpty ? Self.palettePages : [designSwatchPage] + Self.palettePages
    }

    /// §64.9: a design swatch resolves to that swatch's own hex; any other to its preset's (§9.2).
    private func lineArtHex(_ picked: Color) -> String? {
        state.designSwatches.first { Self.hexColor($0) == picked } ?? Self.presetHex(picked)
    }

    // MARK: - §31 (D48): drag to delete

    /// §31.2: the target shows during a ONE-finger move of an object; a second finger, a pinch or a
    /// rotate hides it for the rest of the gesture.
    /// §32.1 (D50): it arms when the dragged object's displayed frame meets C-091's zone (label +
    /// ring); §32.2: once docked the frame ignores the finger, so the finger leaving the zone (grown
    /// by the hysteresis) disarms. A light selection haptic on each arming.
    private func trackDeleteTarget(_ update: CanvasManipulation.Update, index: Int, unit: CGFloat, viewport: CGFloat) {
        if update.kind != .move || update.touches > 1 || activeManipulations != [.move] { deleteRuledOut = true }
        guard !deleteRuledOut, update.kind == .move, editedIndex == nil else {
            setDeleteTarget(nil)
            return
        }
        guard let zone = deleteZone else {
            setDeleteTarget(.visible)
            return
        }
        let fingerIn = zone.contains(update.location)
        let armed: Bool
        if liveDeleteTarget == .armed {
            armed = zone.insetBy(dx: -Self.deleteHysteresis, dy: -Self.deleteHysteresis).contains(update.location)
            if !armed { deleteRearmHeld = true }
        } else {
            let zoneWU = CGRect(x: zone.minX / unit, y: zone.minY / unit,
                                width: zone.width / unit, height: zone.height / unit)
            // D50 fix: the drawn frame (global points, like the zone), not the computed box.
            let meets = drawnFrames[index].map { $0.intersects(zone) }
                ?? snapBox(index, offset: viewportOffset(viewport: viewport, unit: unit)).intersects(zoneWU)
            if !meets || fingerIn { deleteRearmHeld = false }
            // D50 fix (on-device log 2026-11-12): the finger and the zone share the viewport's point
            // space, while the computed box sat ~115 pt above the drawn text, so a finger on the ring
            // never armed. The finger inside the zone arms on its own; the box still arms early.
            armed = fingerIn || (meets && !deleteRearmHeld)
        }
        let next: ActivityCanvas<AnyView>.DeleteTarget = armed ? .armed : .visible
        if next == .armed && liveDeleteTarget != .armed {
            Self.snapHaptic()
            // D50 fix: dock the object's centre on the ring's centre — the gap between its drawn
            // centre and the ring's centre (both global points), moved in page wu from where it is.
            if let drawn = drawnFrames[index] {
                let ring = CGPoint(x: zone.midX, y: zone.maxY - Self.deleteRingPoints * unit / 2)
                let here = shownObjects[index].transform.position
                dockPoint = CGPoint(x: here.x + (ring.x - drawn.midX) / unit,
                                    y: here.y + (ring.y - drawn.midY) / unit)
            }
        }
        if next != .armed { dockPoint = nil }
        setDeleteTarget(next)
    }

    /// D48 / D50: the target fades in as the drag starts and out on release, with the bars
    /// (Manipulating) — one transaction. Arming and disarming are C-091's and the dock's own
    /// value-scoped animations, so they change without one here.
    private func setDeleteTarget(_ next: ActivityCanvas<AnyView>.DeleteTarget?) {
        guard next != liveDeleteTarget else { return }
        if next == nil { deleteRearmHeld = false }
        if (next == nil) != (liveDeleteTarget == nil) {
            withAnimation(reduceMotion ? nil : Self.deleteTargetAnimation) { liveDeleteTarget = next }
        } else {
            liveDeleteTarget = next
        }
    }

    /// §31.4 / §32.3 (D50): dropped while armed — no `ObjectEdit` for the drag; the object
    /// disappears at once (no fade), the display goes back to where it started and
    /// `onDeleteObject` reports it. The container removes it and re-supplies `State.objects`.
    private func deleteDragged() {
        guard let index = dragged?.index else { return }
        deletedIndex = index
        let start = gestureStart
        dragged = nil
        gestureStart = nil
        guard shownObjects.indices.contains(index) else { return }
        if let start { apply(.init(index: index, transform: start), report: false) }
        onDeleteObject(index)
    }

    // MARK: - §18 (D32, D33): snapping, wired

    /// §18.2: one move frame — the raw page position snapped in viewport wu, the guides and the
    /// engaged targets kept, the haptic fired on a new engage (§18.4). Returns page wu.
    private func snappedMove(_ raw: CGPoint, index: Int, unit: CGFloat, viewport: CGFloat) -> CGPoint {
        let offset = viewportOffset(viewport: viewport, unit: unit)
        // §29.2: the dragged object's own extent is its glyph rect, whose centre sits `shift` from
        // the object's centre; snap that centre, then move the object by the same amount.
        let shift = glyphShift(index)
        let result = Self.snapPosition(
            CGPoint(x: raw.x + shift.dx, y: raw.y + offset + shift.dy),
            size: snapSize(index),
            rotation: shownObjects[index].transform.rotation,
            others: snapBoxes(excluding: index, offset: offset),
            viewport: viewport,
            pinnedAction: hasPinnedAction,
            unit: unit,
            engaged: snapEngaged
        )
        let gainedX = result.engaged.x != nil && result.engaged.x != snapEngaged.x
        let gainedY = result.engaged.y != nil && result.engaged.y != snapEngaged.y
        if gainedX || gainedY { Self.snapHaptic() }
        snapEngaged = result.engaged
        liveGuides = result.guides
        return CGPoint(x: result.position.x - shift.dx, y: result.position.y - offset - shift.dy)
    }

    /// §18.7: the guides C-091 draws — the live move's, else (a Manipulating preview) the seeded
    /// `snapIndex` object's at its position, plus the centre guide when `centerGuide` asks for it.
    private func canvasGuides(viewport: CGFloat, unit: CGFloat) -> [ActivityCanvasGuideSegment] {
        var guides = liveGuides
        if dragged == nil, mode == .manipulating, shownObjects.indices.contains(state.snapIndex) {
            let offset = viewportOffset(viewport: viewport, unit: unit)
            let index = state.snapIndex
            let box = snapBox(index, offset: offset)
            guides = Self.snapPosition(
                CGPoint(x: box.midX, y: box.midY),
                size: snapSize(index),
                rotation: shownObjects[index].transform.rotation,
                others: snapBoxes(excluding: index, offset: offset),
                viewport: viewport,
                pinnedAction: hasPinnedAction,
                unit: unit,
                engaged: SnapEngaged()
            ).guides
        }
        if state.centerGuide, mode == .manipulating {
            let centre = Self.pageGuide(x: Snap.pageCentre, viewport: viewport)
            if !guides.contains(centre) { guides.append(centre) }
        }
        return guides
    }

    /// §18.7: C-091's reserved zones draw only while the dragged layer's box enters one.
    private func draggedEntersZone(viewport: CGFloat, unit: CGFloat) -> Bool {
        let seeded = mode == .manipulating && shownObjects.indices.contains(state.snapIndex) ? state.snapIndex : nil
        guard let index = dragged?.index ?? seeded, shownObjects.indices.contains(index) else { return false }
        return Self.entersReservedZone(snapBox(index, offset: viewportOffset(viewport: viewport, unit: unit)),
                                       viewport: viewport, pinnedAction: hasPinnedAction)
    }

    private var hasPinnedAction: Bool { actions.contains { $0.placement == .pinned } }

    /// An object's layout box as drawn, unscaled (wu).
    private func layoutSize(_ index: Int) -> CGSize {
        let object = shownObjects[index]
        return CGSize(width: object.transform.width ?? Self.editSlotWidth, height: objectHeight(object, index: index))
    }

    /// §29.1 + §29.3: the glyph rect in the layout box's space; the layout box itself while the
    /// object is not yet measured or its text is empty.
    private func glyphRect(_ index: Int) -> CGRect {
        let layout = CGRect(origin: .zero, size: layoutSize(index))
        guard !shownObjects[index].text.isEmpty, let rect = measuredGlyphRects[index],
              rect.width > 0, rect.height > 0 else { return layout }
        return rect
    }

    /// §29.2: the snap rectangle's size — the glyph rect scaled (wu), before rotation.
    private func snapSize(_ index: Int) -> CGSize {
        let scale = shownObjects[index].transform.scale
        let rect = glyphRect(index)
        return CGSize(width: rect.width * scale, height: rect.height * scale)
    }

    /// §29.2: where the snap rectangle's centre sits from the object's centre (the layout box's
    /// centre, which the object is drawn about), scaled and rotated (wu).
    private func glyphShift(_ index: Int) -> CGVector {
        let transform = shownObjects[index].transform
        let layout = layoutSize(index)
        let rect = glyphRect(index)
        let dx = (rect.midX - layout.width / 2) * transform.scale
        let dy = (rect.midY - layout.height / 2) * transform.scale
        let radians = transform.rotation.radians
        return CGVector(dx: dx * cos(radians) - dy * sin(radians), dy: dx * sin(radians) + dy * cos(radians))
    }

    /// §29.2: an object's snap rectangle — its glyph rect placed in its layout box, scaled and
    /// rotated about the object's centre — as a rotated bounding box in viewport wu.
    private func snapBox(_ index: Int, offset: CGFloat) -> CGRect {
        let position = shownObjects[index].transform.position
        let shift = glyphShift(index)
        return Self.rotatedBounds(center: CGPoint(x: position.x + shift.dx, y: position.y + offset + shift.dy),
                                  size: snapSize(index), rotation: shownObjects[index].transform.rotation)
    }

    /// §18.2: every other layer's box — the edited object (drawn at the edit slot) excluded.
    private func snapBoxes(excluding index: Int, offset: CGFloat) -> [CGRect] {
        shownObjects.indices.filter { $0 != index && $0 != editedIndex }.map { snapBox($0, offset: offset) }
    }

    /// §18.4: a light selection haptic on each engage.
    private static func snapHaptic() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// §9.1a: each frame goes to the display only; `endGesture` reports the final transform once.
    private func emit(_ transform: CanvasTextObject.Transform, index: Int) {
        if dragged == nil, shownObjects.indices.contains(index) {
            let start = shownObjects[index].transform
            gestureStart = .init(x: start.position.x, y: start.position.y,
                                 scale: start.scale, rotation: start.rotation.degrees)
        }
        dragged = (index, transform)
        apply(.init(index: index, transform: .init(x: transform.position.x, y: transform.position.y,
                                                   scale: transform.scale, rotation: transform.rotation.degrees)),
              report: false)
    }

    /// §9.1a: the gesture ended — one `ObjectEdit` with the final transform (none when nothing
    /// moved); the container's next `State` re-seeds the display as usual.
    private func endGesture() {
        guard let index = dragged?.index else { return }
        dragged = nil
        let start = gestureStart
        gestureStart = nil
        if shownObjects.indices.contains(index) {
            let shown = shownObjects[index].transform
            let final = ObjectEdit.Transform(x: shown.position.x, y: shown.position.y,
                                             scale: shown.scale, rotation: shown.rotation.degrees)
            if final != start { onEditObject(.init(index: index, transform: final)) }
        }
    }

    /// §9.1: applies one edit to the display state, then reports it — no wait for the echo.
    /// §9.1a: a gesture frame passes `report: false` (display only).
    private func apply(_ edit: ObjectEdit, report: Bool = true) {
        guard shownObjects.indices.contains(edit.index) else { return }
        var object = shownObjects[edit.index]
        if let text = edit.text { object.text = text }
        if let font = edit.font { object.font = Self.font(font) }
        if let weight = edit.weight { object.weight = Self.weight(code: weight) }
        if let size = edit.size { object.size = size }
        if let color = edit.color { object.colorHex = color }
        if let alignment = edit.alignment { object.alignment = Self.alignment(alignment) }
        if let width = edit.width { object.transform.width = width }
        if let transform = edit.transform {
            object.transform.position = CGPoint(x: transform.x, y: transform.y)
            object.transform.scale = transform.scale
            object.transform.rotation = .degrees(transform.rotation)
        }
        shownObjects[edit.index] = object
        if report { onEditObject(edit) }
    }

    /// §3 Editing: the edited object's index in `State.objects`, while Editing.
    private var editedIndex: Int? {
        guard mode == .editing, shownObjects.indices.contains(state.editingIndex) else { return nil }
        return state.editingIndex
    }

    private var edited: CommittedObject? { editedIndex.map { shownObjects[$0] } }

    /// §20.2: the index of the object `highlightingObjectID` names, while Highlighting; nil
    /// otherwise (a text activity never sets it).
    private var highlightingIndex: Int? {
        guard mode == .highlighting, let id = state.highlightingObjectID,
              let index = state.objectIDs.firstIndex(of: id), shownObjects.indices.contains(index) else { return nil }
        return index
    }

    /// §2 item 3 (D8): an inline action previews as C-105, 24 wu below the last object.
    @ViewBuilder
    private func actionPreviews(_ objects: [CommittedObject]) -> some View {
        let inline = actions.filter { $0.placement == .inline }
        ForEach(Array(inline.enumerated()), id: \.element.id) { index, action in
            // §10.4: a tap on an inline action preview opens the Actions rail on that action.
            Button(label: action.label, onTap: { openActions(on: action.id) })
                .ui2Element(index == 0 ? "C-105 Button" : "C-105 Button \(index + 1)")
                .position(x: Self.referenceWidth / 2,
                          y: objectsBottom(objects) + Self.inlineActionGap + Self.actionButtonHeight / 2
                              + CGFloat(index) * (Self.actionButtonHeight + Self.inlineActionGap))
        }
    }

    /// §2 item 4 `edit-highlights`: the highlight actions — C-102 outlined destructive trash at
    /// the leading margin, C-105 "Add note" at the trailing one — shown only while a highlight
    /// is selected (OQ-012).
    private func selectionRow(unit: CGFloat) -> some View {
        HStack(spacing: 0) {
            IconButton(
                glyph: .trash2,
                tone: .destructive,
                style: .outlined,
                selected: false,
                accessibilityLabel: Self.deleteHighlightLabel,
                toolbarTone: state.toolbarTone,                         // §27.2 (D38)
                onTap: onDeleteHighlight
            )
            .ui2Element("C-102 IconButton \(visibleTools.count + 1)")
            Spacer(minLength: 0)
            Button(label: Self.addNoteLabel, leadingGlyph: .addLargeCarbon, onTap: onAddNote)
                .colorMultiply(toneMultiply)                            // §27.3 (D38)
                .ui2Element("C-105 Button")
        }
        .frame(width: Self.referenceWidth - 2 * Token.Space.pageMargin, height: Self.actionButtonHeight)
        .scaleEffect(unit)
        .frame(width: (Self.referenceWidth - 2 * Token.Space.pageMargin) * unit, height: Self.actionButtonHeight * unit)
        // FLAGGED LITERAL — activities-editor §2: the Selection row's bottom edge 8 wu above the
        // container (y 837 above a container at 879 on the 956 sample).
        .padding(.bottom, Self.selectionRowGap * unit)
    }

    // MARK: - §41: Preview and Edit

    /// §41.3 (D23): a tap anywhere in Preview enters Edit and selects nothing; a scroll is no tap.
    private func tapPreview(at point: CGPoint) {
        guard !touchWasManipulation else { return }
        onEnterEdit(point)
    }

    // MARK: §47: swiping between activities in Preview

    /// −1 the previous page, 1 the next, 0 neither.
    private static func swipeSide(of offset: CGFloat) -> Int { offset < 0 ? 1 : offset > 0 ? -1 : 0 }

    /// The activity before (−1) or after (1) this one in the rail's order; nil at the ends.
    private func neighbourID(_ side: Int) -> String? {
        guard side != 0, let index = state.slideIDs.firstIndex(of: state.activeID),
              state.slideIDs.indices.contains(index + side) else { return nil }
        return state.slideIDs[index + side]
    }

    /// §47.1: the chip drawn active — the activity letting go here would land on.
    private var shownActiveID: String {
        guard swipes else { return state.activeID }
        if let swipeTarget { return swipeTarget }
        guard abs(swipeOffset) > Self.referenceWidth * Self.swipeCommitFraction else { return state.activeID }
        return neighbourID(Self.swipeSide(of: swipeOffset)) ?? state.activeID
    }

    /// §47.1: the page under the finger, 1:1 — with resistance past the first and the last (§47.4).
    private func swipe(_ pan: HorizontalPanValue, width: CGFloat) {
        guard swipes, swipeTarget == nil, width > 0 else { return }
        let travel = pan.translation * Self.referenceWidth / width
        let side = Self.swipeSide(of: travel)
        if side != 0 { swipeSide = side }
        swipeOffset = neighbourID(side) == nil
            ? Self.rubberBand(travel)
            : min(max(travel, -Self.referenceWidth), Self.referenceWidth)
    }

    /// §47.3: lands on the neighbour and reports it once the page has arrived, or springs back.
    private func endSwipe(_ pan: HorizontalPanValue, width: CGFloat) {
        guard swipeTarget == nil else { return }
        let side = Self.swipeSide(of: pan.translation)
        guard swipes, let target = neighbourID(side),
              Self.swipeCommits(translation: pan.translation, velocity: pan.velocity, width: width) else {
            return springBack()
        }
        swipeTarget = target
        withAnimation(swipeSettle) {
            swipeOffset = CGFloat(-side) * Self.referenceWidth
        } completion: {
            if swipeTarget == target { onSelectSlide(target) }
        }
    }

    private func springBack() {
        withAnimation(swipeSettle) {
            swipeOffset = 0
        } completion: {
            // A new swipe may already have the page.
            if swipeOffset == 0 { swipeSide = 0 }
        }
    }

    private func resetSwipe() {
        swipeOffset = 0
        swipeSide = 0
        swipeTarget = nil
    }

    /// The container kept its activity (its save failed): the page comes back rather than staying on
    /// a neighbour that is not open.
    private func returnRefusedSwipe() async {
        guard let target = swipeTarget else { return }
        try? await Task.sleep(for: Self.swipeRefusedDelay)
        guard !Task.isCancelled, swipeTarget == target else { return }
        swipeTarget = nil
        springBack()
    }

    /// §47.3: Reduce Motion moves the page without the spring.
    private var swipeSettle: Animation { reduceMotion ? Token.Motion.sheetPresent : Token.Motion.swipeSettle }

    /// §47.3: fast enough in the swipe's own direction, or far enough.
    static func swipeCommits(translation: CGFloat, velocity: CGFloat, width: CGFloat) -> Bool {
        let speed = translation < 0 ? -velocity : velocity
        return speed >= swipeCommitVelocity || abs(translation) > width * swipeCommitFraction
    }

    /// §47.4: how far the page follows when there is nothing to swipe to (wu).
    static func rubberBand(_ travel: CGFloat) -> CGFloat {
        let pulled = (1 - 1 / (abs(travel) * swipeResistance / referenceWidth + 1)) * referenceWidth
        return travel < 0 ? -pulled : pulled
    }

    /// §47.6: the neighbour coming in, one page width beside the page. Nothing past the ends.
    @ViewBuilder
    private func swipedInPage(unit: CGFloat, safeTop: CGFloat) -> some View {
        if swipes, neighbourID(swipeSide) != nil {
            let page = (swipeSide > 0 ? state.nextPage : state.previousPage).first
                .map { neighbour -> ActivitiesEditorScreen in
                    // §64.1: the neighbour's drawings — its own, else `neighbourLineArt`'s for its side.
                    var neighbour = neighbour
                    if neighbour.lineArt.isEmpty {
                        neighbour.lineArt = swipeSide > 0 ? state.neighbourLineArt.next : state.neighbourLineArt.previous
                    }
                    return ActivitiesEditorScreen(neighbour: neighbour, safeTop: safeTop, catalogue: catalogue)
                }
            Group {
                if swipeSide < 0 && state.previousIsCover && hasCoverPage {
                    // §52.3: the cover comes in full screen, as the outgoing cover is drawn.
                    coverNeighbour
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Token.layoutBackground)
                } else if swipeSide < 0 && state.previousIsCover {
                    // §51.2: the cover comes in as the container draws it, in the page area between
                    // the header and the chips rail, as it sits when hosted.
                    coverNeighbour
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.top, safeTop + Self.headerHeight)
                        .padding(.bottom, containerHeight)
                        .background(Token.layoutBackground)
                } else if swipeSide < 0 ? state.previousHosted : state.nextHosted {
                    // §47.6 (rule 2): a poll, write or YouTube page comes in as the container hosts it,
                    // in the page area between the header and the chips rail — exactly where it sits
                    // once it snaps in — never the blank ground.
                    hostedPageArea(hostedNeighbour(swipeSide))
                        .padding(.top, safeTop + Self.headerHeight)
                        .padding(.bottom, containerHeight)
                        .background(Token.layoutBackground)
                } else if let page, page.isPreview {
                    // A kind the container hosts is drawn by the branch above, never twice.
                    page
                } else {
                    Token.backgroundAlt                     // §2 item 3: an empty page's ground
                }
            }
            .ui2Element(swipeSide > 0 ? "Next page" : "Previous page")
            .offset(x: (swipeOffset + CGFloat(swipeSide) * Self.referenceWidth) * unit)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// §47.6: this state's page alone, as Preview draws it: the canvas and its pinned pill.
    private func neighbourPage(safeTop: CGFloat) -> some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / Self.referenceWidth
            canvas(unit: unit, viewport: proxy.size.height / unit, safeTop: safeTop)
                .overlay(alignment: .bottom) {
                    furniture(unit: unit)
                        .padding(.bottom, Self.chipsRailHeight)
                }
        }
        // Refreshed under the finger: the display state follows, as `editorPage`'s does.
        .onChange(of: state) { _, next in
            shownObjects = Self.committedObjects(next)
            shownBlocks = next.blocks
            shownPadding = next.pagePadding
            actions = Self.pageActions(next)
        }
    }

    /// §41.8 (D11, D20): a tap that hit no block, at content y (wu). A focused field or an open page
    /// rail closes first (§10.5); highlighting ends like Done; a selection is dropped; otherwise the
    /// gap nearest the tap takes a new block.
    private func tapStack(at y: CGFloat) {
        guard !touchWasManipulation else { return }
        if focusedField != nil {
            endField()
        } else if mode == .highlighting {
            onEndHighlighting()
        } else if !state.typingBlockID.isEmpty {
            onSelectBlock("")
        } else if lineArtTakesTouches, case .drawing(let id)? = bibleTapHit {
            // §65.4 (D21): a tap inside a drawing's box, with no block under it, selects it.
            selectBibleLineArt(id)
        } else if lineArtTakesTouches, state.selectedLineArtID != nil {
            // §65.4 (D9): with a drawing selected an empty tap only deselects — no block is added.
            onLineArtSelect(nil)
        } else if !state.selectedBlockID.isEmpty {
            onSelectBlock("")
        } else if openTool != nil {
            setOpenTool(nil)
        } else if state.canAddBlock {
            onInsertBlock(Self.insertionGap(at: y, frames: stackFrames))
        }
    }

    /// §41.8 (D30): what the stack draws, top…bottom in wu — from the first drawn block to the LAST
    /// block's bottom, a closing spacer included, so the inline rows follow it. nil = nothing drawn.
    static func stackExtent(blocks: [State.Block], frames: [CGRect]) -> ClosedRange<CGFloat>? {
        guard let first = zip(blocks, frames).first(where: { $0.0.kind != "spacer" })?.1,
              let last = frames.last else { return nil }
        return first.minY...max(last.maxY, first.minY)
    }

    /// §60.1: how a citation block draws on a themed page — the band's (the first pair under
    /// `.band`) or styled in place. nil = not a citation.
    private enum CitationRole { case band, styled }

    private func citationRole(_ block: State.Block) -> CitationRole? {
        guard let index = shownBlocks.firstIndex(where: { $0.id == block.id }),
              themedCitationIndexes.contains(index) else { return nil }
        return index == bandCitationIndex ? .band : .styled
    }

    /// §61.1 (D9): every citation of the page's citation / scripture pairs, by kind and role,
    /// spacers included.
    private var themedCitationIndexes: [Int] {
        FlowThemeStyle.citationIndexes(blocks: shownBlocks.map { (kind: $0.kind, role: $0.role) })
    }

    /// §60.1 (D4, D9): under `.band`, only the first pair's citation draws in the band.
    private var bandCitationIndex: Int? {
        guard state.flowTheme?.citePlacement == .band else { return nil }
        return themedCitationIndexes.first
    }

    /// §60.1 panel: what the stack draws, across the blocks' width.
    private var themedContentRect: CGRect? {
        let frames = stackFrames
        let drawn = zip(shownBlocks, frames).filter { $0.0.kind != "spacer" }.map(\.1)
        guard let first = drawn.first else { return nil }
        return drawn.dropFirst().reduce(first) { $0.union($1) }
    }

    /// §61.4 (D3): a themed page's content overflows — past the zone's bottom, or (no zone) past
    /// the page's padding — on any tier.
    private var themedOverflows: Bool {
        guard let flow = state.flowTheme else { return false }
        let bottom = Self.referenceHeight - (flow.zone?.bottom ?? shownPadding)
        return (stackFrames.last?.maxY ?? 0) > bottom
    }

    /// §41.8 (D11): the gap nearest `y` — how many blocks have their middle above it.
    static func insertionGap(at y: CGFloat, frames: [CGRect]) -> Int {
        frames.prefix { $0.midY < y }.count
    }

    /// §41.8: the first tap selects a block; a second on a selected TEXT block types in it (D8: a
    /// scripture's words never are).
    private func tapBlock(_ block: State.Block) {
        guard !touchWasManipulation else { return }
        // §65.4 (D21): a tap near a drawing's stroke, or in its filled shape, selects the drawing
        // even over a block.
        if lineArtTakesTouches, case .drawing(let id)? = bibleTapHit {
            selectBibleLineArt(id)
            return
        }
        // §65.4: selecting a block deselects the drawing.
        if lineArtInEdit, state.selectedLineArtID != nil { onLineArtSelect(nil) }
        endField()
        if block.id != state.selectedBlockID {
            onSelectBlock(block.id)
        } else if block.kind == "text", block.id != state.typingBlockID {
            onTypeBlock(block.id)
        }
    }

    private func closePagedRails() {
        guard openTool != nil else { return }
        endField()
        closeRails()
    }

    // MARK: §41.8: the block stack

    private var blockStack: some View {
        let frames = stackFrames
        return ForEach(Array(shownBlocks.enumerated()), id: \.element.id) { index, block in
            blockView(block, frame: frames[index])
                .ui2Element("Block \(index + 1)")
                .position(x: frames[index].midX, y: frames[index].midY)
        }
    }

    /// One block at its frame. Its touches are the wrapper's — C-092 takes them only while it is
    /// typed in or highlighted — so a drag that starts on a block scrolls the page.
    private func blockView(_ block: State.Block, frame: CGRect) -> some View {
        let typing = isTyping(block)
        let highlighting = isHighlighting(block)
        let interactive = typing || highlighting
        return Group {
            if block.kind == "spacer" {
                spacerBand
            } else if let flow = state.flowTheme, !typing, let role = citationRole(block) {
                // §60.1: a themed citation — in the band it draws there instead (first pair only).
                if role == .band {
                    Color.clear
                } else {
                    // §61.2 (D10): the block's stored font, size and colour.
                    FlowThemeCitation(text: block.text, style: flow, alignment: block.alignment,
                                      font: Self.font(block.font), size: block.size,
                                      color: Self.hexColor(block.color) ?? Token.textPrimary)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measuredBlockHeights[block.id] = $0 }
                        .ui2Element("Themed citation")
                }
            } else {
                blockText(block, typing: typing, highlighting: highlighting)
                    .fixedSize(horizontal: false, vertical: true)
                    .allowsHitTesting(interactive)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measuredBlockHeights[block.id] = $0 }
                    // §41.3: Preview draws no placeholder, as the player.
                    .opacity(isPreview && block.text.isEmpty ? 0 : 1)
            }
        }
        .frame(width: frame.width, height: frame.height)
        .overlay {
            if !isPreview && block.id == state.selectedBlockID { selectionOutline }
        }
        .contentShape(Rectangle())
        .gesture(TapGesture().onEnded { tapBlock(block) }, isEnabled: !interactive)
        // §41.10 (D36): a block reads its kind and its text.
        .accessibilityElement(children: typing ? .contain : .ignore)
        .accessibilityLabel(typing ? "" : Self.spokenBlock(block))
        .accessibilityAddTraits(isPreview || typing ? [] : .isButton)
        .accessibilityAddTraits(!isPreview && block.id == state.selectedBlockID ? .isSelected : [])
        .accessibilityAction { if !isPreview { tapBlock(block) } }
        // §41.3 (D9): a spacer is nothing in Preview.
        .accessibilityHidden(isPreview && block.kind == "spacer")
    }

    private func blockText(_ block: State.Block, typing: Bool, highlighting: Bool) -> some View {
        CanvasTextObject(
            text: block.text,
            onChange: { report(.text($0), for: block.id) },
            font: Self.font(block.font),
            weight: Self.weight(code: block.weight),
            size: block.size,
            lineHeight: block.lineHeight,
            color: Self.hexColor(block.color) ?? Token.textPrimary,
            alignment: Self.alignment(block.alignment),
            listStyle: block.kind == "scripture" ? .bibleVerse : .none,
            startNumber: block.startNumber,
            verseNumbers: Self.verseNumbers(block.verseNumbers),
            marks: block.marks,
            // §41.8 (D5): the page places it — no drag, pinch, rotate or handle.
            pageLaidOut: true,
            manipulation: .host,
            editing: typing && !isPageRailOpen,
            isLocked: block.kind == "scripture",
            isHighlighting: highlighting,
            highlights: block.highlights,
            onHighlightRange: { start, end in onBlockCommand(block.id, .highlightRange(start: start, end: end)) },
            // §62.6 (text-edit-in-place D5): every C-092 in editor mode takes the page's placeholder.
            placeholder: state.placeholder
        )
        .ui2Element("C-092 CanvasTextObject")
    }

    /// §41.8: the selected block's outline, in the page's ink.
    private var selectionOutline: some View {
        RoundedRectangle(cornerRadius: Token.Radius.card)
            .strokeBorder(toneInk ?? Token.white100, lineWidth: Self.selectionStroke)
            .padding(-Self.selectionOutset)
            .allowsHitTesting(false)
            .ui2Element("Selection outline")
    }

    /// §41.8 (D9): a spacer — a faint dashed band in Edit, nothing in Preview.
    @ViewBuilder private var spacerBand: some View {
        if isPreview {
            Color.clear
        } else {
            Rectangle()
                .strokeBorder(state.toolbarTone == .dark ? Token.black40 : Token.white40, style: Self.spacerEdge)
                .ui2Element("Spacer band")
        }
    }

    private func isTyping(_ block: State.Block) -> Bool {
        !isPreview && block.kind == "text" && block.id == state.typingBlockID
    }

    private func isHighlighting(_ block: State.Block) -> Bool {
        mode == .highlighting && block.id == state.highlightingObjectID
    }

    private static func spokenBlock(_ block: State.Block) -> String {
        switch block.kind {
        case "scripture": return "Scripture, \(block.text)"
        case "spacer": return "Spacer, \(Int(block.frame.height.rounded()))"
        default: return block.text.isEmpty ? "Text, empty" : "Text, \(block.text)"
        }
    }

    // MARK: §41: the page's size and scroll

    /// The stack as shown: the container's frames, or — while a change here is ahead of `State`
    /// (a slider under the finger) — the same stack reflowed: the gaps kept, each changed block at
    /// its measured height, the padding and the vertical alignment's slack applied.
    private var stackFrames: [CGRect] {
        let frames = unzonedStackFrames
        // §61.3 (D1): a themed page with a zone lays its stack out inside it — each block across
        // the zone at its measured height, the band's citation taking no room; short and medium
        // (vertical alignment `center`) centred, long and passage from the zone's top.
        guard isBlockPage, let zone = state.flowTheme?.zone, frames.count == shownBlocks.count else { return frames }
        let band = bandCitationIndex
        let heights = shownBlocks.indices.map { index -> CGFloat in
            if index == band { return 0 }
            if shownBlocks[index].kind == "spacer" { return frames[index].height }
            return measuredBlockHeights[shownBlocks[index].id] ?? frames[index].height
        }
        return FlowThemeStyle.zoned(frames, heights: heights, zone: zone,
                                    centred: Self.verticalAlignmentCode(state.pageVerticalAlignment) == "center")
    }

    /// The stack before §61.3's zone.
    private var unzonedStackFrames: [CGRect] {
        let settled = state.blocks
        guard isStackAhead, let first = settled.first else { return shownBlocks.map(\.frame) }
        let padded = shownPadding - state.pagePadding
        let heights = zip(shownBlocks, settled).map { shown, old -> CGFloat in
            if shown.kind == "spacer" { return shown.frame.height }
            if shown == old && padded == 0 { return old.frame.height }
            return measuredBlockHeights[shown.id] ?? old.frame.height
        }
        let grown = zip(heights, settled).reduce(0) { $0 + $1.0 - $1.1.frame.height }
        let fraction: CGFloat
        switch Self.verticalAlignmentCode(state.pageVerticalAlignment) {
        case "center": fraction = 0.5
        case "bottom": fraction = 1
        default: fraction = 0
        }
        // A page taller than 956 has no slack to take from.
        let taken = isTallPage ? 0 : fraction * (grown + 2 * padded)
        var top = max(first.frame.minY + padded - taken, Self.canvasTopInset + shownPadding)
        return settled.indices.map { index in
            if index > 0 { top += settled[index].frame.minY - settled[index - 1].frame.maxY }
            let frame = CGRect(x: shownPadding, y: top,
                               width: Self.referenceWidth - 2 * shownPadding, height: heights[index])
            top = frame.maxY
            return frame
        }
    }

    /// A style, spacer or padding change is shown here before the container's `State` carries it.
    private var isStackAhead: Bool {
        shownBlocks.count == state.blocks.count
            && (shownPadding != state.pagePadding || shownBlocks != state.blocks)
    }

    /// The Bible page's height, wu: the container's, or the reflowed stack's while it is ahead.
    private func stackHeight(rowsBottom: CGFloat) -> CGFloat {
        let height = isStackAhead
            ? max(Self.referenceHeight,
                  rowsBottom + Self.canvasEndSpace + shownPadding + (hasPinnedAction ? Self.pinnedHeight : 0))
            : state.pageHeight
        // §61.3: a zoned stack that runs past the zone grows the page to hold it.
        guard isBlockPage, let zone = state.flowTheme?.zone else { return height }
        return max(height, rowsBottom + zone.bottom + (hasPinnedAction ? Self.pinnedHeight : 0))
    }

    /// What the page draws, top…bottom in wu, before the inline rows: the objects' rotated, scaled
    /// boxes, or the stack's. nil = nothing on the page.
    private var drawnExtent: ClosedRange<CGFloat>? {
        guard isBlockPage else { return dragExtent ?? textObjectExtent }
        return Self.stackExtent(blocks: shownBlocks, frames: stackFrames)
    }

    /// Where the inline rows start from: the drawn extent's bottom. A page that draws nothing has no
    /// rows in Preview (the player's rule); in Edit they follow its spacers, or stand under the edit slot.
    private var inlineRowsStart: CGFloat? {
        if let drawn = drawnExtent { return drawn.upperBound }
        return isPreview ? nil : stackFrames.last?.maxY ?? Self.editSlotY
    }

    /// §41.7: the container's extent, else the objects measured here at their own transforms — the
    /// edited one too, so opening an edit never moves the page.
    private var textObjectExtent: ClosedRange<CGFloat>? {
        if let extent = state.textContentExtent { return extent }
        let boxes = shownObjects.indices.map { index -> CGRect in
            let transform = shownObjects[index].transform
            let size = layoutSize(index)
            return Self.rotatedBounds(center: transform.position,
                                      size: CGSize(width: size.width * transform.scale, height: size.height * transform.scale),
                                      rotation: transform.rotation)
        }
        guard let top = boxes.map(\.minY).min(), let bottom = boxes.map(\.maxY).max() else { return nil }
        return top...bottom
    }

    /// Each inline row's top (wu) and the last one's bottom, under `bottom` — the player's own
    /// spacing: 58 wu to the first glyph, then 24 wu from row to row, each row 44 pt.
    private func inlineRows(below bottom: CGFloat, unit: CGFloat) -> (tops: [CGFloat], bottom: CGFloat) {
        var tops: [CGFloat] = []
        var end = bottom
        var top = bottom + Self.inlineRowGap - Self.inlineRowGlyphInset / unit
        for _ in actions where tops.count < inlineCount {
            tops.append(top)
            end = top + Self.inlineRowHeight / unit
            top = end + Self.inlineRowPitch
        }
        return (tops, end)
    }

    private var inlineCount: Int { actions.filter { $0.placement == .inline }.count }

    /// C-091 `contentExtent` in Preview and Edit: the player's. A Bible page taller than 956 takes
    /// its stated height (§21.1's rule); any other page its drawn extent plus the inline rows.
    private func pagedExtent(unit: CGFloat) -> ClosedRange<CGFloat>? {
        if isBlockPage {
            let height = stackHeight(rowsBottom: stackFrames.last.map { inlineRows(below: $0.maxY, unit: unit).bottom } ?? 0)
            if height > Self.referenceHeight { return tallPageExtent(height: height, pinned: hasPinnedAction) }
        }
        return drawnExtent.map { $0.lowerBound...inlineRows(below: $0.upperBound, unit: unit).bottom }
    }

    private func pagedPlacement(viewport: CGFloat, unit: CGFloat) -> (offset: CGFloat, pageHeight: CGFloat) {
        ActivityCanvas<AnyView>.placement(viewportHeight: viewport, contentExtent: pagedExtent(unit: unit),
                                          verticalAnchor: state.verticalAnchor, pinnedAction: hasPinnedAction, unit: 1)
    }

    /// The scroll range past the page's ends. Top: only what the header covers of the clear band
    /// every page keeps at its top (107 wu), so the first line rests below the header and the page
    /// otherwise opens where a member's does. Bottom: the bars and the keyboard. A text page the
    /// viewport holds whole has neither — it does not scroll — unless Preview's chips cover its end.
    private func pagedInsets(viewport: CGFloat, unit: CGFloat, headerBottom: CGFloat) -> ActivityCanvas<AnyView>.ScrollInsets {
        let insets = ActivityCanvas<AnyView>.ScrollInsets(
            top: max(headerBottom - Self.canvasTopInset, 0),
            bottom: (containerHeight + keyboardOverlap) / unit
        )
        guard !isBlockPage else { return insets }
        let placed = pagedPlacement(viewport: viewport, unit: unit)
        let end = (pagedExtent(unit: unit)?.upperBound ?? 0) + placed.offset
        let covered = isPreview && end > viewport - Self.chipsRailHeight / unit
        if placed.pageHeight > viewport || covered { return insets }
        // §62.2 (text-edit-in-place D3): with a text open or highlighting, the page takes the bottom inset (bars +
        // keyboard) as a block page does, so the typed line can scroll above the keyboard.
        return editedIndex != nil || highlightingIndex != nil ? .init(top: 0, bottom: insets.bottom) : .init()
    }

    /// §41.3: the page's inline actions as the player draws them (C-138), inert here. An empty page
    /// has none in Preview (`inlineRowsStart`).
    @ViewBuilder
    private func pagedActionRows(unit: CGFloat) -> some View {
        let inline = actions.filter { $0.placement == .inline }
        if let bottom = inlineRowsStart {
            ForEach(Array(zip(inline, inlineRows(below: bottom, unit: unit).tops).enumerated()), id: \.element.0.id) { index, row in
                InlineActionRow(label: row.0.label)
                    .ui2Element(index == 0 ? "C-138 InlineActionRow" : "C-138 InlineActionRow \(index + 1)")
                    .frame(width: Self.referenceWidth * unit, height: Self.inlineRowHeight)
                    .scaleEffect(1 / unit, anchor: .topLeading)
                    .frame(width: Self.referenceWidth, height: Self.inlineRowHeight / unit, alignment: .topLeading)
                    .offset(y: row.1)
            }
            .allowsHitTesting(false)
            .opacity(dimsFurniture && !isBlockPage ? Self.editDimOpacity : 1)
        }
    }

    /// §41.7 / §41.9: one finger scrolls a text page in Edit — never one that lands on the open text
    /// or its handles — a hold in highlighting stops the page so the selection can be dragged, and
    /// the block being typed stays above the keyboard.
    private func scrollDriver(unit: CGFloat, viewport: CGFloat, topInset: CGFloat) -> some View {
        CanvasScrollDriver(
            oneFingerOnly: isPagedText && !isPreview,
            holdStopsScroll: mode == .highlighting,
            stopsScroll: { openTextHolds($0, unit: unit, viewport: viewport) },
            revealOffset: typingOffset(unit: unit, viewport: viewport, topInset: topInset)
        )
        .frame(width: 1, height: 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// §41.7 (D29): whether a touch at `point` (the bridge's points) is the open text's — its grab
    /// area, where the caret and the selection are dragged, or a width handle — not the page's.
    private func openTextHolds(_ point: CGPoint, unit: CGFloat, viewport: CGFloat) -> Bool {
        guard isPagedText, let editedIndex else { return false }
        let area = grabAreas(unit: unit, viewport: viewport)[editedIndex]
        if Self.grabTarget(at: point, objects: [area], editedIndex: nil) != nil { return true }
        // The handles' centres sit on this frame's sides, page-local wu; §62.4: the frame is rotated with the
        // object, so the touch is turned back into it about its centre.
        let handles = inPlaceWidthHandles(pageOffset: pageOffset(viewport: viewport, unit: unit))
        let frame = handles.frame
            .offsetBy(dx: 0, dy: -canvasPageScroll)
            .insetBy(dx: -Self.handleReach, dy: -Self.handleReach)
        let dx = point.x / unit - frame.midX
        let dy = point.y / unit - frame.midY
        let radians = -handles.rotation.radians
        let local = CGPoint(x: frame.midX + dx * cos(radians) - dy * sin(radians),
                            y: frame.midY + dx * sin(radians) + dy * cos(radians))
        return frame.contains(local)
    }

    /// The least content offset (points) that shows the typed block's last line — where the caret is — above
    /// the bar and the keyboard; nil while nothing is typed.
    private func typingOffset(unit: CGFloat, viewport: CGFloat, topInset: CGFloat) -> CGFloat? {
        if isPagedText { return openTextRevealOffset(unit: unit, viewport: viewport, topInset: topInset) }
        guard isBlockPage, let index = shownBlocks.firstIndex(where: isTyping) else { return nil }
        let end = stackFrames[index].maxY + pageOffset(viewport: viewport, unit: unit)
        let visible = viewport * unit - containerHeight - keyboardOverlap - Self.typingClearance
        return (end + topInset) * unit - visible
    }

    /// §62.2 (text-edit-in-place D3): the open or highlighting text's drawn bottom — after scale and rotation —
    /// `typingClearance` above the bar and the keyboard; nil when it already shows, or when none is open.
    private func openTextRevealOffset(unit: CGFloat, viewport: CGFloat, topInset: CGFloat) -> CGFloat? {
        guard let index = editedIndex ?? highlightingIndex, shownObjects.indices.contains(index) else { return nil }
        let transform = shownObjects[index].transform
        let width = (index == editedIndex ? draftLayoutWidth : transform.width ?? Self.editSlotWidth) * transform.scale
        let height = (index == editedIndex ? draftHeight : drawnHeights[index] ?? draftHeight) * transform.scale
        let radians = transform.rotation.radians
        let halfExtent = (abs(width * sin(radians)) + abs(height * cos(radians))) / 2
        let bottom = transform.position.y + halfExtent + pageOffset(viewport: viewport, unit: unit)
        return Self.revealOffset(objectBottom: bottom, viewport: viewport, containerHeight: containerHeight,
                                 keyboardOverlap: keyboardOverlap, unit: unit, topInset: topInset)
    }

    /// §62.3 (text-edit-in-place D3): the least content offset (points) that shows `objectBottom` (wu, viewport
    /// space at rest) `typingClearance` above the bar (`containerHeight`, pt) and the keyboard (pt); nil when it
    /// already shows. Exposed, like `canvasMode`, for the contract tests.
    static func revealOffset(objectBottom: CGFloat, viewport: CGFloat, containerHeight: CGFloat,
                             keyboardOverlap: CGFloat, unit: CGFloat, topInset: CGFloat) -> CGFloat? {
        let visible = viewport * unit - containerHeight - keyboardOverlap - typingClearance
        let bottom = (objectBottom + topInset) * unit
        return bottom > visible ? bottom - visible : nil
    }

    // MARK: §41.4–6, §41.9: the bottom bar

    /// §41.4 (D2, D13): the chips strip and the Edit bar trade places in one slide; §41.6 (D32):
    /// exactly one bar shows.
    private var pagedStack: some View {
        ZStack(alignment: .bottom) {
            if isPreview {
                chipsRail
                    .transition(.move(edge: .bottom))
            } else {
                VStack(spacing: 0) {
                    if let block = selectedBlock {
                        blockRails(block)
                        blockBar(block)
                    } else if isToolMode && !isBlockPage {
                        topRail
                        middleRail
                        toolRow()
                    } else {
                        pageRails
                        pageControlBar
                    }
                }
                .transition(.move(edge: .bottom))
            }
        }
        .animation(reduceMotion ? nil : Token.Motion.sheetPresent, value: isPreview)
    }

    private var selectedBlock: State.Block? {
        guard isBlockPage, !isPreview else { return nil }
        let id = state.selectedBlockID.isEmpty ? state.typingBlockID : state.selectedBlockID
        return shownBlocks.first { $0.id == id }
    }

    /// §41.5: the page control bar — text (D3) Background · Line art (§64.8) · Actions, or Color ·
    /// Artwork while a drawing is selected; Bible (§45.1, order §46) Background ·
    /// + Add · Padding · Actions · Vertical alignment; then ✓, fixed at the right while the rest scrolls
    /// when it does not fit.
    private var pageControlBar: some View {
        HStack(spacing: Token.Space.elementGap) {
            fittingBar {
                // §59.1 (D18): Theme first, when the host passes it — reported, never a rail.
                if selectedLineArt != nil {
                    // §64.8 (D4): a selected drawing shows exactly two tools, Color then Artwork —
                    // §65.8 (F12): on a Bible page too, in place of the Bible tools.
                    ForEach(Self.lineArtSelectedTools, id: \.self) { tool in
                        barButton(Self.glyph(for: tool), tool == .color ? Self.lineArtColorLabel : Self.toolLabel(tool),
                                  selected: openTool == tool) { tap(tool) }
                    }
                } else if isBlockPage {
                    // §60.3 / §60.4: the Bible bar is `bibleTools`, Theme first when shown.
                    ForEach(state.bibleTools, id: \.self) { tool in
                        // §45.3: + Add is disabled only when every row of its panel is.
                        // §65.8 (D8): Line art is disabled while the page holds 12.
                        barTool(tool, disabled: tool == .add ? !state.canAddVerse && !state.canAddBlock
                                    : tool == .lineArt && !state.lineArtToolEnabled)
                    }
                } else {
                    if state.showsThemeTool { barTool(.theme) }
                    barTool(.background)
                    // §64.8 (D12, D24): Line art — disabled while the page holds 12.
                    barTool(.lineArt, disabled: !state.lineArtToolEnabled)
                    if state.showsActionsTool { barTool(.actions) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            barContainer {
                barButton(.checkmarkCarbon, Self.doneEditingLabel) {
                    endField()
                    setOpenTool(nil)
                    onExitEdit()
                }
            }
            .ui2Element("Done editing")
        }
        .padding(.horizontal, Token.Space.pageMargin)
        .padding(.bottom, barBottomPadding)
        .ui2Element("Page control bar")
    }

    /// §41.9: the selected block's edit bar. The first block has no Move up, the last no Move down.
    private func blockBar(_ block: State.Block) -> some View {
        let index = shownBlocks.firstIndex { $0.id == block.id } ?? 0
        return fittingBar {
            if block.kind != "spacer" {
                barTool(.font)
                barTool(.size)
                barTool(.color)
                barTool(.alignment)
            }
            if block.kind == "scripture" {
                // §60.2 (D10): a themed page's theme owns line height and verse numbers.
                if !state.bibleThemed {
                    barTool(.lineHeight)
                    barTool(.verseNumbers)
                }
                barButton(.textHighlight, "Highlight", selected: mode == .highlighting) {
                    endField()
                    setOpenTool(nil)
                    if mode == .highlighting { onEndHighlighting() } else { onBlockCommand(block.id, .highlight) }
                }
                barButton(.bookOpen, "Change passage") { blockCommand(.changePassage, block.id) }
            }
            if index > 0 {
                barButton(.arrowUp, "Move up") { onBlockCommand(block.id, .moveUp) }
            }
            if index < shownBlocks.count - 1 {
                barButton(.arrowDown, "Move down") { onBlockCommand(block.id, .moveDown) }
            }
            barButton(.trash2, "Delete", tone: .destructive) { blockCommand(.delete, block.id) }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, barBottomPadding)
        .ui2Element("Block edit bar")
    }

    /// The tool row's own clearance (§19.1): 16 pt above the keyboard or the bottom safe area.
    private var barBottomPadding: CGFloat { Token.Space.pageMargin + max(safeBottom - keyboardOverlap, 0) }

    /// A bar's controls in the tool row's container, or scrolling sideways when they do not fit.
    private func fittingBar<Controls: View>(@ViewBuilder _ controls: () -> Controls) -> some View {
        let bar = barContainer(controls)
        return ViewThatFits(in: .horizontal) {
            bar
            HorizontalRail(showsIndicators: false) { bar }
                .contentMargins(.horizontal, selectedBlock == nil ? 0 : Token.Space.pageMargin, for: .scrollContent)
        }
    }

    /// §15.1: the tool row's floating container — 4 pt padding, 8 pt radius, 16 pt gaps.
    private func barContainer<Controls: View>(@ViewBuilder _ controls: () -> Controls) -> some View {
        HStack(spacing: Self.toolRowGap) { controls() }
            .padding(Self.toolRowPadding)
            .floatingControlMaterial(cornerRadius: Self.toolRowRadius)
    }

    private func barButton(_ glyph: GlyphName, _ label: String, tone: IconButton.Tone = .default,
                           selected: Bool = false, disabled: Bool = false,
                           onTap: @escaping () -> Void) -> some View {
        IconButton(glyph: glyph, tone: tone, style: .plain, selected: selected, accessibilityLabel: label,
                   isDisabled: disabled, toolbarTone: state.toolbarTone, onTap: onTap)
            .frame(width: Self.toolSize, height: Self.toolSize)
            .ui2Element("C-102 IconButton \(label)")
    }

    /// A control that opens its rail (§10.1: tapping it again closes it).
    private func barTool(_ tool: Tool, disabled: Bool = false) -> some View {
        barButton(Self.glyph(for: tool), Self.toolLabel(tool), selected: openTool == tool,
                  disabled: disabled) { tap(tool) }
    }

    private func pageCommand(_ command: PageCommand) {
        endField()
        setOpenTool(nil)
        onPageCommand(command)
    }

    private func blockCommand(_ command: BlockCommand, _ id: String) {
        endField()
        setOpenTool(nil)
        onBlockCommand(id, command)
    }

    // MARK: §41.5, §41.9: the rails

    /// Nothing selected: today's Background and Actions rails, the Add panel (§45), the padding
    /// slider, and the vertical alignment's three buttons.
    @ViewBuilder private var pageRails: some View {
        switch openTool {
        case .background, .actions:
            topRail
            middleRail
        case .color where selectedLineArt != nil:
            // §64.9: the selected drawing's Color.
            if let item = selectedLineArt { lineArtPalette(item) }
        case .add where isBlockPage:
            addPanel
        case .padding where isBlockPage:
            stackSlider(label: "Padding", value: shownPadding, range: Self.bibleInsetRange, step: Self.bibleInsetStep,
                        format: Self.points, onChange: { shownPadding = $0 },
                        onLift: { onPageCommand(.padding(shownPadding)) })
        case .verticalAlignment where isBlockPage:
            buttonRail(options: Self.verticalAlignmentOptions,
                       selectedCode: Self.verticalAlignmentCode(shownVerticalAlignment),
                       element: "C-102 IconButton Vertical") { code in
                shownVerticalAlignment = code
                onPageCommand(.verticalAlignment(code))
            }
        default:
            EmptyView()
        }
    }

    /// §45.3: what the + adds, one row each, on the rails' floating blur (§15). A row runs its page
    /// command, which closes the panel.
    private var addPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            addRow(.bookOpen, "Bible verse", disabled: !state.canAddVerse, command: .addVerse)
            addRow(.textContent, "Text", disabled: !state.canAddBlock, command: .addText)
            addRow(.arrowUpDown, "Spacer", disabled: !state.canAddBlock, command: .addSpacer)
        }
        // The panel hugs its widest row; every row is tappable across the panel.
        .fixedSize(horizontal: true, vertical: false)
        .floatingControlMaterial(cornerRadius: Token.Radius.card)
        .ui2Element("Add panel")
        // Owner 2026-12-10: the panel's left edge lines up with the + it opens from, not centred.
        .padding(.leading, Self.addPanelLeading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, Token.Space.elementGap)
    }

    /// The + bar button's left edge (§46: it follows Background): the bar's page margin and inner
    /// padding, then one tool and one gap.
    private static var addPanelLeading: CGFloat {
        Token.Space.pageMargin + toolRowPadding + toolSize + toolRowGap
    }

    /// §45.3: glyph + label, in C-102's paints: `color-nav-text`, or `color-black` on a light page
    /// (§26.2); disabled dims as C-102 does.
    private func addRow(_ glyph: GlyphName, _ label: String, disabled: Bool,
                        command: PageCommand) -> some View {
        let isDark = state.toolbarTone == .dark
        let ink = disabled ? (isDark ? Token.black30 : Token.white50) : (toneInk ?? Token.navText)
        return SwiftUI.Button(action: { pageCommand(command) }) {
            HStack(spacing: Token.Space.elementGap) {
                Image(glyph.rawValue, bundle: .ui2Preview)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    // FLAGGED LITERAL — the 18pt glyph C-102 draws.
                    .frame(width: Self.addRowGlyph, height: Self.addRowGlyph)
                    .accessibilityHidden(true)
                SwiftUI.Text(verbatim: label)
                    .designTextStyle(Token.TypeStyle.buttonLabelLg)
                    .lineLimit(1)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, Token.Space.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: Self.addRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(AddRowStyle())
        .disabled(disabled)
        .accessibilityLabel(label)
        .ui2Element("Add row \(label)")
    }

    /// §45.3: a disabled row draws exactly its dimmed paint — the plain style would dim it a second
    /// time (C-102's own rule).
    private struct AddRowStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            // FLAGGED LITERAL — C-105 §2's 0.6 pressed opacity.
            configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
        }
    }

    /// The selected block's open tool; a spacer's height slider is always up.
    @ViewBuilder
    private func blockRails(_ block: State.Block) -> some View {
        if block.kind == "spacer" {
            stackSlider(label: "Height", value: block.frame.height, range: Self.spacerRange, step: Self.spacerStep,
                        format: Self.points, onChange: { show(.spacerHeight($0), for: block.id) },
                        onLift: { if let height = shownBlock(block.id)?.frame.height { onBlockCommand(block.id, .spacerHeight(height)) } })
        } else {
            switch openTool {
            case .font:
                ChipStrip(items: Self.weightItems, selectedID: Self.weightID(Self.weight(code: block.weight)),
                          onSelect: { report(.weight(Self.weightCode(Self.weight($0))), for: block.id) },
                          chipMaterial: true, toolbarTone: state.toolbarTone)
                    .ui2Element("C-106 ChipStrip")
                    .padding(.bottom, -Token.Space.elementGap)
                ChipStrip(items: Self.fontItems, selectedID: block.font,
                          onSelect: { report(.face($0), for: block.id) },
                          chipMaterial: true, toolbarTone: state.toolbarTone)
                    .ui2Element("C-106 ChipStrip 2")
            case .size:
                stackSlider(label: "Size", value: block.size, range: Self.bibleSizeRange, step: Self.bibleSizeStep,
                            format: Self.points, onChange: { show(.size($0), for: block.id) },
                            onLift: { if let size = shownBlock(block.id)?.size { onBlockCommand(block.id, .size(size)) } })
            case .color:
                TextColorPalette(
                    currentColor: Self.hexColor(block.color) ?? Token.textPrimary,
                    swatches: Self.palettePages,
                    page: palettePage,
                    onSelect: { picked in
                        guard let hex = Self.presetHex(picked) else { return }
                        report(.color(hex), for: block.id)
                    },
                    onPageChange: { palettePage = $0 },
                    showsWell: false,
                    swatchMaterial: true,
                    toolbarTone: state.toolbarTone
                )
                .ui2Element("C-094 TextColorPalette")
            case .alignment:
                alignmentRail(selected: Self.alignment(block.alignment), onSelect: { report(.alignment($0), for: block.id) })
            case .lineHeight where block.kind == "scripture":
                stackSlider(label: "Line height", value: block.lineHeight ?? Self.bibleLineHeightRange.lowerBound,
                            range: Self.bibleLineHeightRange, step: Self.bibleLineHeightStep,
                            format: { String(format: "%.1f×", $0) },
                            onChange: { show(.lineHeight($0), for: block.id) },
                            onLift: { if let ratio = shownBlock(block.id)?.lineHeight { onBlockCommand(block.id, .lineHeight(ratio)) } })
            case .verseNumbers where block.kind == "scripture":
                ChipStrip(items: Self.verseNumberItems, selectedID: block.verseNumbers,
                          onSelect: { report(.verseNumbers($0), for: block.id) },
                          chipMaterial: true, toolbarTone: state.toolbarTone)
                    .ui2Element("C-106 ChipStrip 3")
            default:
                EmptyView()
            }
        }
    }

    private static func points(_ value: CGFloat) -> String { "\(Int(value.rounded())) pt" }

    /// §41.2: the docked slider — the page follows every frame, the value is reported once, on lift.
    private func stackSlider(label: String, value: CGFloat, range: ClosedRange<CGFloat>, step: CGFloat,
                             format: (CGFloat) -> String, onChange: @escaping (CGFloat) -> Void,
                             onLift: @escaping () -> Void) -> some View {
        sliderRow(label: label, value: format(value)) {
            SwiftUI.Slider(
                value: Binding(get: { min(max(value, range.lowerBound), range.upperBound) },
                               set: { if $0 != value { onChange($0) } }),
                in: range, step: step,
                onEditingChanged: { editing in
                    stackSliding = editing
                    if !editing { onLift() }
                }
            )
            .tint(toneInk ?? Token.white100)
            .accessibilityLabel(label)
            .accessibilityValue(format(value))
        }
        .ui2Element("\(label) slider")
    }

    private func shownBlock(_ id: String) -> State.Block? { shownBlocks.first { $0.id == id } }

    /// A change shown on the page at once and reported.
    private func report(_ command: BlockCommand, for id: String) {
        show(command, for: id)
        onBlockCommand(id, command)
    }

    /// A change shown on the page only — a slider's frame.
    private func show(_ command: BlockCommand, for id: String) {
        guard let index = shownBlocks.firstIndex(where: { $0.id == id }) else { return }
        switch command {
        case .text(let text): shownBlocks[index].text = text
        case .face(let face): shownBlocks[index].font = face
        case .weight(let weight): shownBlocks[index].weight = weight
        case .size(let size): shownBlocks[index].size = size
        case .lineHeight(let ratio): shownBlocks[index].lineHeight = ratio
        case .color(let hex): shownBlocks[index].color = hex
        case .alignment(let code): shownBlocks[index].alignment = code
        case .verseNumbers(let mode): shownBlocks[index].verseNumbers = mode
        case .spacerHeight(let height): shownBlocks[index].frame.size.height = height
        // The container's alone: it owns the order, the passages and the highlights.
        case .moveUp, .moveDown, .delete, .highlight, .changePassage, .highlightRange: break
        }
    }

    // MARK: - §10: the rail stack

    /// §10.1 (round 2): two forms swapped by mode. Idle is the chips rail (C-081) alone; editing
    /// is the tool stack covering it — bottom → top the tool row, the middle rail (the open tool's
    /// choices) and the top rail (the pick's details). §15.1 (D29): the editing stack has no
    /// surface — the canvas shows through between controls, each of which carries its own blur;
    /// the Idle chips rail keeps `color-layout-background`. No hairlines; it rides the keyboard as
    /// one unit, so the tool row stays visible.
    private var railStack: some View {
        VStack(spacing: 0) {
            if isPaged {
                pagedStack
            } else if isToolMode {
                topRail
                middleRail
                toolRow()
            } else {
                // C-081 §5: the editor passes `bottomInset: 16`, measured from the bar's position
                // before the inset (the chrome ignores the bottom safe area) — SPEC D11, D23.
                // §14.2: chips and ＋ only report; ＋ is disabled while the type grid shows.
                chipsRail
            }
        }
        // The stack states its own height; the canvas takes what is left (§2).
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { containerHeight = $0 }
        .offset(y: -keyboardOverlap)
        .modifier(recorderChromeFade)
    }

    private var chipsRail: some View {
        ActivityNavBar(slides: slides, activeID: shownActiveID, bottomInset: Token.Space.pageMargin,
                       onSelectSlide: onSelectSlide,
                       addEnabled: state.canvasContent != "typeGrid", onAdd: onAdd)
            .ui2Element("C-081 ActivityNavBar")
            // §15.1 (D29): nothing opaque spans the width while editing; the chips rail is
            // unchanged.
            .background(Token.layoutBackground)
    }

    /// §35.1: the chips stay under the keyboard while the recorder's own Teleprompter sheet types.
    private var keyboardOverlap: CGFloat {
        state.canvasContent == "videoRecorder" ? 0 : max(containerBottom - keyboardTop, 0)
    }

    /// §10.1 middle rail — the open tool's choices.
    @ViewBuilder private var middleRail: some View {
        switch openTool {
        case .color where mode == .editing:
            // §3 tool 1: C-094 — the well shows the object's colour, the equal swatch is
            // outlined (OQ-011); pages 2–3 are undesigned (04-color.md OQ-04-1) and empty.
            // §9.2: a tap resolves to its preset's hex; a colour no preset holds outlines none.
            TextColorPalette(
                currentColor: edited?.color ?? Token.textPrimary,
                swatches: Self.palettePages,
                page: palettePage,
                onSelect: { picked in
                    guard let editedIndex, let hex = Self.presetHex(picked) else { return }
                    apply(.init(index: editedIndex, color: hex))
                },
                onPageChange: { palettePage = $0 },
                onWellTap: onEyedropper,
                // §2 item 5: hidden, not disabled — no well unless the eyedropper is shown.
                showsWell: state.showsEyedropper,
                // §15.1 (OQ-activities-editor-46): the blur behind each swatch.
                swatchMaterial: true,
                toolbarTone: state.toolbarTone
            )
            .ui2Element("C-094 TextColorPalette")
        case .font where mode == .editing:
            // §3 tool 4: the font strip; its weight row is the top rail.
            ChipStrip(items: Self.fontItems, selectedID: Self.fontID(edited?.font ?? .sans),
                      onSelect: { id in
                          if let editedIndex { apply(.init(index: editedIndex, font: id)) }
                      }, chipMaterial: true, toolbarTone: state.toolbarTone)
                .ui2Element("C-106 ChipStrip 2")
        case .animation where mode == .editing && state.showsEffectsTool:
            // §3 tool 6 (OQ-007): one combined strip — none, the animations, the effects.
            // C-106 has one `selectedID`, so it shows the animation when one is set, else the
            // effect (gap: two independent selections, one selected chip).
            ChipStrip(items: Self.animationItems, selectedID: animationSelectedID,
                      onSelect: selectAnimation, chipMaterial: true, toolbarTone: state.toolbarTone)
                .ui2Element("C-106 ChipStrip")
        case .background:
            backgroundOptionRow
        case .actions:
            // §10.4: the page's actions, then + Add.
            ChipStrip(items: actionItems, selectedID: selectedActionID ?? "", onSelect: selectAction, chipMaterial: true, toolbarTone: state.toolbarTone)
                .ui2Element("C-106 ChipStrip 3")
        case .alignment where mode == .editing:
            alignmentRail(selected: draftAlignment, onSelect: selectAlignment)
        default:
            // Tool 5 has no rail.
            EmptyView()
        }
    }

    /// §3 tool 3 (D36): three C-102 IconButtons — align left, centre, right — centred (D34) 8pt
    /// above the tool row, each on the rail controls' blur (§15.1). The one matching
    /// `draftAlignment` is `selected`; a tap applies it at once and the rail stays open.
    private func alignmentRail(selected: CanvasTextObject.Alignment,
                               onSelect: @escaping (String) -> Void) -> some View {
        buttonRail(options: Self.alignmentOptions.map { ($0.code, $0.glyph, $0.label) },
                   selectedCode: Self.alignmentOptions.first { $0.alignment == selected }?.code ?? "",
                   element: "C-102 IconButton Align", onSelect: onSelect)
    }

    /// §3 tool 3 / §23.2: a centred row of C-102 IconButtons on the rail controls' blur; the one
    /// whose code is `selectedCode` is `selected`.
    private func buttonRail(options: [(code: String, glyph: GlyphName, label: String)],
                            selectedCode: String, element: String,
                            onSelect: @escaping (String) -> Void) -> some View {
        buttonTriple(options: options, selectedCode: selectedCode, element: element, onSelect: onSelect)
            .frame(maxWidth: .infinity)
            .padding(.bottom, Token.Space.elementGap)
    }

    /// §3 tool 3 / §23.2 / §30.3: the C-102 buttons of one rail, 8 pt apart.
    private func buttonTriple(options: [(code: String, glyph: GlyphName, label: String)],
                              selectedCode: String, element: String,
                              onSelect: @escaping (String) -> Void) -> some View {
        HStack(spacing: Token.Space.elementGap) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                IconButton(
                    glyph: option.glyph,
                    tone: .default,
                    style: .plain,
                    selected: selectedCode == option.code,
                    accessibilityLabel: option.label,
                    // §27.2 (D38): the rail's C-102s take the tone (selected: black fill in `.dark`).
                    toolbarTone: state.toolbarTone,
                    onTap: { onSelect(option.code) }
                )
                // FLAGGED LITERAL — activities-editor §2: 32pt tools, the tool row's tile.
                .frame(width: Self.toolSize, height: Self.toolSize)
                .padding(Self.toolRowPadding)
                .floatingControlMaterial(cornerRadius: Self.toolRowRadius)
                .ui2Element(index == 0 ? element : "\(element) \(index + 1)")
            }
        }
    }

    /// §3 tool 3 (D36): one `ObjectEdit` with `alignment`, as the cycle did.
    private func selectAlignment(_ code: String) {
        guard let editedIndex else { return }
        apply(.init(index: editedIndex, alignment: code))
    }

    /// §10.1 top rail — the picked choice's details, only when it has some. Its height is pinned
    /// (§10.1): taller content scrolls inside it.
    @ViewBuilder private var topRail: some View {
        switch openTool {
        case .font where mode == .editing:
            // §3 tool 4: the weight row above the font strip. C-106 is 8 + 36 + 8 tall, so the
            // two share one 8pt inset and the pair stays §2's 96.
            ChipStrip(items: Self.weightItems, selectedID: Self.weightID(edited?.weight ?? .bold),
                      onSelect: { id in
                          if let editedIndex { apply(.init(index: editedIndex, weight: Self.weightCode(Self.weight(id)))) }
                      }, chipMaterial: true, toolbarTone: state.toolbarTone)
                .ui2Element("C-106 ChipStrip")
                .padding(.bottom, -Token.Space.elementGap)
        case .background:
            pinnedTopRail { backgroundDetails }
        case .actions:
            if let index = actions.firstIndex(where: { $0.id == selectedActionID }) {
                pinnedTopRail { actionDetails(actions[index]) }
            }
        default:
            EmptyView()
        }
    }

    /// §10.1: the top rail's pinned height — content that fits sits at its own height, taller
    /// content scrolls, and a focused field scrolls into view (D8).
    private func pinnedTopRail<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let body = content()
        return ScrollViewReader { proxy in
            ViewThatFits(in: .vertical) {
                body
                ScrollView(.vertical) { body }
                    .scrollIndicators(.hidden)
            }
            .frame(maxHeight: Self.topRailMaxHeight)
            .onChange(of: focusedField) { _, field in
                if let field { withAnimation { proxy.scrollTo(field) } }
            }
        }
    }

    /// The docked row every one of these sliders sits in: label, slider, value, on the rails' blur.
    private func sliderRow<Track: View>(label: String, value: String,
                                        @ViewBuilder track: () -> Track) -> some View {
        HStack(spacing: Token.Space.elementGap) {
            SwiftUI.Text(verbatim: label)
                .designTextStyle(Token.TypeStyle.footnote)
                .foregroundStyle(toneInk ?? Token.textPrimary)          // §26.2 (D38)
            track()
            SwiftUI.Text(verbatim: value)
                .designTextStyle(Token.TypeStyle.footnote)
                .foregroundStyle(toneInk ?? Token.textPrimary)          // §26.2 (D38)
                .monospacedDigit()
        }
        .padding(.horizontal, Token.Space.elementGap)
        .frame(height: Self.bibleSliderRowHeight)
        .floatingControlMaterial(cornerRadius: Token.Radius.card)
        .padding(.horizontal, Token.Space.pageMargin)
        .padding(.vertical, Token.Space.elementGap / 2)
    }

    // MARK: §10.3 Background

    /// §10.3: Gradient — ↻ Shuffle then one chip per palette; Colour — C-094 swatches; Image —
    /// §55: one Choose image / Change image chip, and once an image is set the wash.
    @ViewBuilder private var backgroundDetails: some View {
        switch backgroundOption {
        case "gradient":
            HorizontalRail(showsIndicators: false) {
                HStack(spacing: Token.Space.elementGap) {
                    shuffleTile
                    ForEach(Array(state.palettes.enumerated()), id: \.offset) { index, palette in
                        paletteTile(palette, index: index)
                    }
                }
                .padding(.horizontal, Token.Space.pageMargin)
                .padding(.vertical, Token.Space.elementGap)
                // §19.3 (D34.3): centred when it fits the width; leading-aligned and scrolling
                // when it overflows (C-106's rule).
                .frame(minWidth: gradientRailWidth, alignment: .center)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gradientRailWidth = $0 }
        case "image":
            VStack(alignment: .leading, spacing: 0) {
                // §55.1: "Choose image" with no image set; it reports `.moreImages` and asks the
                // container for the chooser. §55.3: it reads "Uploading…" and is inert while a photo
                // uploads. §56: once an image is set the thumbnail beside the Image option replaces
                // the old "Change image" chip, so this chip is drawn only with no image.
                if state.pageImageURL.isEmpty {
                    FilterChip(type: .button, active: false, label: imageChipLabel, onSelect: {
                        guard !state.photoUploading else { return }
                        onBackground(.moreImages)
                        onPickImage()
                    }, toolbarTone: state.toolbarTone)                     // §55.5 / §27.2 (D38)
                    // §55.5 / §15.1: the blur behind the chip (C-035's `radius-card`).
                    .floatingControlMaterial(cornerRadius: Token.Radius.card)
                    // §55.3: `.disabled` carries the disabled accessibility trait.
                    .disabled(state.photoUploading)
                    .ui2Element("C-035 FilterChip")
                    .padding(.horizontal, Token.Space.pageMargin)
                    .padding(.vertical, Token.Space.elementGap)
                }
                if !state.pageImageURL.isEmpty {
                    // §10.3: the wash colour (C-094, swatches only) and opacity (system Slider).
                    // The page is the caller's to write (C-094 R-01): without `page` and
                    // `onPageChange` a swipe tracks the finger and snaps back to page one.
                    TextColorPalette(currentColor: washColor, swatches: Self.palettePages,
                                     page: palettePage,
                                     onSelect: { picked in
                                         guard let hex = Self.presetHex(picked) else { return }
                                         onBackground(.wash(color: hex, opacity: state.pageWashOpacity))
                                     },
                                     onPageChange: { palettePage = $0 },
                                     showsWell: false,
                                     swatchMaterial: true,
                                     toolbarTone: state.toolbarTone)
                        .ui2Element("C-094 TextColorPalette 2")
                    // activities-editor §3 tool 2: undrawn default, the system slider (no registry row).
                    SwiftUI.Slider(value: Binding(get: { state.pageWashOpacity },
                                                  set: { onBackground(.wash(color: washHex, opacity: $0)) }),
                                   in: 0...1)
                        .tint(toneInk ?? Token.white100)                // §26.2 (D38)
                        .padding(.horizontal, Token.Space.pageMargin)
                        .padding(.vertical, Token.Space.elementGap)
                        .accessibilityLabel("Wash opacity")
                        .ui2Element("Wash opacity")
                }
            }
        default:
            // §10.3 Colour: C-094, swatches only — no well (§2 item 4).
            TextColorPalette(
                currentColor: pageColor,
                swatches: Self.palettePages,
                page: palettePage,
                onSelect: { picked in
                    guard let hex = Self.presetHex(picked) else { return }
                    onBackground(.colour(hex))
                },
                onPageChange: { palettePage = $0 },
                showsWell: false,
                // §15.1 (OQ-activities-editor-46): the blur behind each swatch.
                swatchMaterial: true,
                toolbarTone: state.toolbarTone
            )
            .ui2Element("C-094 TextColorPalette")
        }
    }

    /// §19.5 (D34.5): ↻ Shuffle as a 33×44 `radius-card` tile with the palette tiles' dark blur,
    /// its glyph centred — the palette tile's size, not C-102's 34×34 (a flagged literal tile; C-102
    /// is not used for it).
    private var shuffleTile: some View {
        SwiftUI.Button(action: { onBackground(.shuffle) }) {
            Image(GlyphName.refreshCw.rawValue, bundle: .ui2Preview)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                // FLAGGED LITERAL — the 18pt glyph C-102 draws, in its default tone.
                .frame(width: Self.shuffleGlyph, height: Self.shuffleGlyph)
                .foregroundStyle(toneInk ?? Token.navText)              // §26.2 (D38)
                .accessibilityHidden(true)
                .frame(width: Self.paletteTileWidth, height: Self.paletteTileHeight)
                .contentShape(RoundedRectangle(cornerRadius: Token.Radius.card))
        }
        .buttonStyle(.plain)
        // §19.5: the same dark blur material as the palette tiles (§15.1).
        .floatingControlMaterial(cornerRadius: Token.Radius.card)
        .accessibilityLabel(Self.shuffleLabel)
        .ui2Element("Shuffle")
    }

    /// GAP — OQ-activities-editor-41: the palette chip, screen-drawn until a registry row exists —
    /// a 33×44 `radius-card` tile of the palette's base under C-091's own blob gradient, outlined
    /// 1pt `color-white-100` when it is the page's palette.
    private func paletteTile(_ palette: [String], index: Int) -> some View {
        let tile = CGSize(width: Self.paletteTileWidth, height: Self.paletteTileHeight)
        return SwiftUI.Button(action: { onBackground(.palette(index)) }) {
            ZStack(alignment: .topLeading) {
                Self.hexColor(palette.first ?? "") ?? Token.activitySlidePlaceholder
                ActivityBlobGradient(gradient: Self.tileGradient(palette), pageSize: tile)
            }
            .frame(width: tile.width, height: tile.height)
            .clipShape(RoundedRectangle(cornerRadius: Token.Radius.card))
            .overlay {
                if index == selectedPaletteIndex {
                    RoundedRectangle(cornerRadius: Token.Radius.card)
                        // §26.2 (D38): the selected outline keeps contrast on a light page.
                        .strokeBorder(toneInk ?? Token.white100, lineWidth: Self.hairline)
                }
            }
        }
        .buttonStyle(.plain)
        // §15.1: the blur behind each palette tile.
        .floatingControlMaterial(cornerRadius: Token.Radius.card)
        .accessibilityLabel("Palette \(index + 1)")
        .accessibilityAddTraits(index == selectedPaletteIndex ? [.isButton, .isSelected] : .isButton)
        .ui2Element("Palette chip \(index + 1)")
    }

    /// §55.1 / §55.3: the "Choose image" chip's label (§56: drawn only with no image set).
    private var imageChipLabel: String {
        state.photoUploading ? Self.photoUploadingLabel : Self.chooseImageLabel
    }

    /// §10.3: Gradient · Colour · Image; the selected option is derived. §56.1: with Image selected
    /// and an image set, the image thumbnail sits immediately right of the Image chip, and the
    /// row (strip + thumbnail) stays centred as C-106 centres a fitting row.
    @ViewBuilder private var backgroundOptionRow: some View {
        let strip = ChipStrip(items: Self.backgroundItems, selectedID: backgroundOption,
                              onSelect: selectBackgroundOption,
                              chipMaterial: true, toolbarTone: state.toolbarTone)
            .ui2Element("C-106 ChipStrip")
        if isImageRailOpen {
            // The strip hugs its chips (its 16pt content margins included), so the thumbnail
            // lands `space-element-gap` after the Image chip; the trailing margin balances the
            // strip's leading one.
            HStack(spacing: Token.Space.elementGap - Token.Space.pageMargin) {
                strip.fixedSize(horizontal: true, vertical: false)
                imageThumbnail
            }
            .padding(.trailing, Token.Space.pageMargin)
            .frame(maxWidth: .infinity)
        } else {
            strip
        }
    }

    /// §56.1–§56.4: a square thumbnail of the set image, the Image chip's height, 2pt
    /// `color-white-100` border (`color-black` in `.dark`, §56.5). Tap = what Change image did
    /// (§56.2). While a photo uploads it is disabled, dimmed, with a C-076 spinner over it (§56.4).
    private var imageThumbnail: some View {
        let shape = RoundedRectangle(cornerRadius: Token.Radius.card)
        return SwiftUI.Button(action: {
            guard !state.photoUploading else { return }
            onBackground(.moreImages)
            onPickImage()
        }) {
            ZStack {
                if let url = URL(string: state.pageImageURL),
                   let picture = Ui2ImageCache.shared.image(for: url) {
                    Image(uiImage: picture)
                        .resizable()
                        .scaledToFill()
                        .frame(width: Self.imageThumbnailSide, height: Self.imageThumbnailSide)
                }
                if state.photoUploading {
                    // §56.4: dimmed so the spinner reads; the dim is the tone's opposite.
                    (toneInk == nil ? Token.black50 : Token.white50)
                    ActivitySpinner(size: Self.imageThumbnailSpinnerSize, color: toneInk ?? Token.white100)
                        .ui2Element("C-076 ActivitySpinner")
                }
            }
            .frame(width: Self.imageThumbnailSide, height: Self.imageThumbnailSide)
            .clipShape(shape)
            .overlay { shape.strokeBorder(toneInk ?? Token.white100, lineWidth: Self.imageThumbnailBorder) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        // §56.4: `.disabled` carries the disabled accessibility trait.
        .disabled(state.photoUploading)
        .accessibilityLabel(Self.changeImageLabel)
        .ui2Element("Image thumbnail")
    }

    /// §10.3: the option the rail shows — the rail's own pick until the document follows it.
    private var backgroundOption: String { pickedBackgroundOption ?? state.backgroundOption }

    private var isImageRailOpen: Bool {
        openTool == .background && backgroundOption == "image" && !state.pageImageURL.isEmpty
    }

    private func selectBackgroundOption(_ id: String) {
        endField()
        pickedBackgroundOption = id
        guard id != state.backgroundOption else { return }
        switch id {
        case "gradient": onBackground(.gradient)
        case "colour": onBackground(.colour(nil))
        default:
            // §55.1: Image with no image set opens the chooser at once (no wash, no slider).
            guard state.pageImageURL.isEmpty, !state.photoUploading else { return }
            onBackground(.moreImages)
            onPickImage()
        }
    }

    /// D13: the palette whose colours are the page gradient's (base + blob colours), if any.
    private var selectedPaletteIndex: Int? {
        guard let gradient = state.gradient else { return nil }
        let colours = Set(([gradient.base] + gradient.blobs.map(\.color)).map { $0.uppercased() })
        return state.palettes.firstIndex { Set($0.map { $0.uppercased() }) == colours }
    }

    // MARK: §10.4 Actions

    /// §10.4: the page's actions by label ("Action" when empty), then + Add.
    private var actionItems: [ChipStrip.Item] {
        actions.map { ChipStrip.Item(id: $0.id, label: $0.label.isEmpty ? "Action" : $0.label) }
            + [ChipStrip.Item(id: Self.addActionID, label: "+ Add")]
    }

    /// §10.4: Kind, the label, Placement, the kind's fields, then Remove (hidden on a just-added
    /// action). Edits are live; there is no Done.
    private func actionDetails(_ action: PageAction) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ChipStrip(items: Self.kindItems, selectedID: action.kind.rawValue, onSelect: { id in
                endField()
                updateAction(action.id) { $0.kind = PageAction.Kind(rawValue: id) ?? $0.kind }
            }, chipMaterial: true, toolbarTone: state.toolbarTone)
            .ui2Element("C-106 ChipStrip")
            field("label", placeholder: "Label", text: action.label, kind: .single) { text in
                updateAction(action.id) { $0.label = text }
            }
            ChipStrip(items: Self.placementItems, selectedID: action.placement.rawValue, onSelect: { id in
                endField()
                setPlacement(PageAction.Placement(rawValue: id) ?? action.placement, of: action.id)
            }, chipMaterial: true, toolbarTone: state.toolbarTone)
            .ui2Element("C-106 ChipStrip 2")
            prefill(action)
            if !newActionIDs.contains(action.id) {
                Button(label: "Remove action", onTap: { remove(action.id) })
                    .colorMultiply(toneMultiply)                        // §27.3 (D38)
                    .ui2Element("C-105 Button")
                    .padding(.horizontal, Token.Space.pageMargin)
                    .padding(.vertical, Token.Space.elementGap)
            }
        }
    }

    /// §10.4: the fields depend on the kind — title + multiline body, write prompt multiline,
    /// URL single-line.
    @ViewBuilder
    private func prefill(_ action: PageAction) -> some View {
        switch action.kind {
        case .addToPrayerList:
            VStack(spacing: Token.Space.elementGap) {
                field("value", placeholder: "Title", text: action.value, kind: .single) { text in
                    updateAction(action.id) { $0.value = text }
                }
                field("body", placeholder: "Body", text: action.body, kind: .multi) { text in
                    updateAction(action.id) { $0.body = text }
                }
            }
            .padding(.vertical, Token.Space.elementGap)
        case .write:
            field("value", placeholder: "Write your thoughts", text: action.value, kind: .multi) { text in
                updateAction(action.id) { $0.value = text }
            }
            .padding(.vertical, Token.Space.elementGap)
        case .openUrl:
            field("value", placeholder: "https://…", text: action.value, kind: .single) { text in
                updateAction(action.id) { $0.value = text }
            }
            .padding(.vertical, Token.Space.elementGap)
        case .nextLesson:
            EmptyView()
        }
    }

    /// D8: a C-045 in the top rail. A single-line field ends on Return; any field ends on a
    /// canvas tap or a tool tap, keeping its value.
    private func field(_ key: String, placeholder: String, text: String, kind: TextInput.Kind,
                       onChange: @escaping (String) -> Void) -> some View {
        let submit: (() -> Void)? = kind == .single ? { endField() } : nil
        return TextInput(
            text: text,
            placeholder: placeholder,
            kind: kind,
            focused: focusedField == key,
            onChange: onChange,
            onFocusChange: { focused in
                if focused {
                    focusedField = key
                } else if focusedField == key {
                    focusedField = nil
                }
            },
            editing: .init(onSubmit: submit)
        )
        // §27.3 (D38): C-045 takes no tone input — `.dark` multiplies its paint to `color-black`.
        .colorMultiply(toneMultiply)
        // §15.1: the blur behind each C-045 field (its box is `radius-card-sm`).
        .floatingControlMaterial(cornerRadius: Token.Radius.cardSm)
        .padding(.horizontal, Token.Space.pageMargin)
        .id(key)
        .ui2Element("C-045 TextInput \(placeholder)")
    }

    private func selectAction(_ id: String) {
        endField()
        guard id == Self.addActionID else {
            selectedActionID = id
            return
        }
        // §10.4: a new action is Add to Prayer List, Inline, empty label.
        let action = PageAction(id: UUID().uuidString, kind: .addToPrayerList, label: "",
                                placement: .inline, value: "", body: "")
        newActionIDs.insert(action.id)
        actions.append(action)
        selectedActionID = action.id
        onActionsChange(actions)
    }

    private func updateAction(_ id: String, _ change: (inout PageAction) -> Void) {
        guard let index = actions.firstIndex(where: { $0.id == id }) else { return }
        change(&actions[index])
        onActionsChange(actions)
    }

    /// §10.4: Pinned demotes the page's other pinned action to Inline.
    private func setPlacement(_ placement: PageAction.Placement, of id: String) {
        if placement == .pinned {
            for other in actions.indices where actions[other].id != id && actions[other].placement == .pinned {
                actions[other].placement = .inline
            }
        }
        updateAction(id) { $0.placement = placement }
    }

    private func remove(_ id: String) {
        endField()
        actions.removeAll { $0.id == id }
        selectedActionID = actions.first?.id
        onActionsChange(actions)
    }

    private func openActions(on id: String) {
        // §10.4 (round 2, OQ-activities-editor-44): in Idle the tap does nothing — Actions are
        // reached only through the Actions tool while editing.
        guard isToolMode else { return }
        endField()
        selectedActionID = id
        setOpenTool(.actions)
    }

    // MARK: - §2 item 5 / §10.2: the tool row

    /// §2 item 5: hidden tools are not in the layout, the accessibility tree or the focus order.
    private var visibleTools: [Tool] {
        Tool.allCases.filter { tool in
            switch tool {
            case .highlight: return state.showsHighlightTool
            case .animation: return state.showsEffectsTool
            // §41.7 (D3): both are on the page control bar instead.
            case .background, .actions: return !isPaged
            // §59.1: Theme is the page control bar's alone.
            // §64.8: Line art and Artwork are the page control bar's alone.
            case .size, .lineHeight, .padding, .verticalAlignment, .verseNumbers, .add, .theme, .lineArt, .artwork:
                return false
            default: return true
            }
        }
    }

    /// §2 item 5: plain C-102 IconButtons the screen lays out itself (owner ruling 2026-10-10),
    /// 32pt, left to right. §15.1 (D29, supersedes the pitch layout): the visible tools sit in ONE
    /// container centred horizontally — 4pt padding, 8pt radius, 16pt gap, the dark blur material —
    /// hugging its contents; §19.1 (D34.1): the band hugs it too (40pt, 16pt above the keyboard).
    private func toolRow() -> some View {
        // A row wider than the screen scrolls horizontally under the rails — it never wraps.
        ViewThatFits(in: .horizontal) {
            toolRowContainer
            HorizontalRail(showsIndicators: false) { toolRowContainer }
        }
        .frame(maxWidth: .infinity)
        // §19.1 (D34.1): the row hugs its own 40pt band (4 + 32 + 4) — no longer C-081's bar
        // height; its bottom edge sits 16pt above the keyboard or the bottom safe area.
        .padding(.bottom, Token.Space.pageMargin + max(safeBottom - keyboardOverlap, 0))
    }

    private var toolRowContainer: some View {
        HStack(spacing: Self.toolRowGap) {
            ForEach(Array(visibleTools.enumerated()), id: \.element) { index, tool in
                IconButton(
                    glyph: Self.glyph(for: tool),
                    tone: .default,
                    style: .plain,
                    selected: isSelected(tool),
                    accessibilityLabel: Self.toolLabel(tool),
                    // §27.2 (D38): C-102 paints the tone — `.dark` a `color-black` glyph, selected a
                    // black fill with a white glyph; `.light` is today's paint.
                    toolbarTone: state.toolbarTone,
                    onTap: { tap(tool) }
                )
                // FLAGGED LITERAL — activities-editor §2: 32pt tools.
                .frame(width: Self.toolSize, height: Self.toolSize)
                .ui2Element(index == 0 ? "C-102 IconButton" : "C-102 IconButton \(index + 1)")
            }
        }
        .padding(Self.toolRowPadding)
        .floatingControlMaterial(cornerRadius: Self.toolRowRadius)
        .ui2Element("Tool row")
    }

    /// §3 Tools: category tools (1, 2, 3, 4, 6, 7) take `selected` while their rails are open
    /// (D36: 3 is a category tool); 5 is selected while Highlighting is on.
    private func isSelected(_ tool: Tool) -> Bool {
        switch tool {
        case .highlight: return mode == .highlighting
        default: return openTool == tool
        }
    }

    private func tap(_ tool: Tool) {
        // D8: a tool tap ends a rail field, keeping its value.
        endField()
        switch tool {
        case .highlight:
            // §20.2: tool 5 again ends an object's highlighting mode.
            if highlightingIndex != nil { onEndHighlighting() } else { onToggleHighlight() }
        case .theme:
            // §59.1 (D18): reported, as the cover's Design is; any open rail closes first.
            setOpenTool(nil)
            onTheme()
        case .lineArt:
            // §64.8 (D12): reported, as Theme is — the picker is the app's.
            setOpenTool(nil)
            onLineArt()
        case .artwork:
            // §64.8 (D4): reported — the picker is the app's.
            setOpenTool(nil)
            onArtwork()
        default:
            // §64.9: a drawing's Color opens on the design page.
            if tool == .color, selectedLineArt != nil, openTool != .color { palettePage = 0 }
            // §10.1: tapping the open tool again closes its rails.
            setOpenTool(openTool == tool ? nil : tool)
        }
    }

    // MARK: - §10.5 / §10.6: taps and closing rails

    /// §11.2 (D10, D21): exactly one per empty-canvas tap, which C-091 reports in Idle and while
    /// editing — a focused rail field → end it; a Background or Actions rail open → close it;
    /// editing (Highlighting is part of the edit) → tap-off, which ends the edit exactly like Done;
    /// Idle → add a text object.
    private func tapCanvas(at point: CGPoint? = nil) {
        // §13.1: a touch the bridge marked as a manipulation is never a tap.
        guard !touchWasManipulation else { return }
        if focusedField != nil {
            endField()
        } else if openTool == .background || openTool == .actions {
            setOpenTool(nil)
        } else if point != nil, lineArtTakesTouches, let lineArtGrab {
            // §64.4 (D5, D26): a tap on a drawing's box selects it (text, above it, took its own tap).
            if case .drawing(let id) = lineArtGrab, id != state.selectedLineArtID { onLineArtSelect(id) }
        } else if point != nil, lineArtTakesTouches, tapTarget == nil, state.selectedLineArtID != nil {
            // §64.4: a tap off the selected drawing deselects it, and does nothing else.
            onLineArtSelect(nil)
        } else if point != nil, let tapTarget, tapTarget == editedIndex {
            // D25: a tap inside the edited object's grab area stays in the edit.
        } else if point != nil, let tapTarget, !isEditingText || tapTarget == highlightingIndex {
            // D25: in Idle a tap inside a grab area opens that object (D20); the object being
            // highlighted keeps its own taps.
            tapObject(tapTarget)
        } else if isEditingText {
            // D42: while the text editor is active nothing else on the canvas is tappable — a tap
            // on another object is a tap-off, never that object's tap.
            onTapOff()
        } else if mode == .idle, let point {
            onTapEmpty(point)
        }
    }

    /// §10.5: a tap on an object — the container commits any current edit, then edits it (D20).
    private func tapObject(_ index: Int) {
        // §13.1: a touch the bridge marked as a manipulation is never a tap.
        guard !touchWasManipulation else { return }
        endField()
        onTapObject(index)
    }

    private func closeRails() { setOpenTool(nil) }

    /// §10.6: when a Background or Actions rail closes, an action still empty is dropped (D19) and
    /// `onPageRailsClosed` fires — the container's save moment in Idle.
    private func setOpenTool(_ tool: Tool?) {
        let closing = openTool
        openTool = tool
        pickedBackgroundOption = nil
        guard let closing, closing == .background || closing == .actions, closing != tool else { return }
        if closing == .actions {
            let kept = actions.filter { !$0.label.isEmpty }
            if kept.count != actions.count {
                actions = kept
                onActionsChange(kept)
            }
            newActionIDs = []
            if !kept.contains(where: { $0.id == selectedActionID }) { selectedActionID = kept.first?.id }
            onChangeActions(actions)
        }
        onPageRailsClosed()
    }

    /// D8: ends the focused rail field; its value is already reported.
    private func endField() {
        guard focusedField != nil else { return }
        focusedField = nil
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// Superseded by §10 (there is no sheet to lift): kept, unused by the view, for the existing
    /// screen contract tests until text-activity-v2 rewrites them. A sheet stood on the keyboard's
    /// top edge — lifted once, by the overlap — and its cap shrank by that overlap.
    static func sheetLayout(available: CGFloat, keyboardOverlap: CGFloat) -> (maxHeight: CGFloat, lift: CGFloat) {
        let room = max(available - sheetTopGap, 0)
        let lift = min(max(keyboardOverlap, 0), room)
        return (room - lift, lift)
    }

    // MARK: - Derived values

    /// §2 item 3 (D4; 02 §5) + §10.8: the document's background layer, from `State` — colour,
    /// gradient, image, wash. `motion` keeps C-091's default here and is never drawn or exposed.
    private var background: ActivityCanvas<AnyView>.Background {
        var result = ActivityCanvas<AnyView>.Background(color: pageColor)
        if let gradient = state.gradient {
            result.gradient = .init(
                base: Self.hexColor(gradient.base) ?? pageColor,
                hidden: gradient.hidden,
                blobs: gradient.blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: Self.hexColor($0.color) ?? pageColor) }
            )
        }
        if !state.pageImageURL.isEmpty, let url = URL(string: state.pageImageURL) {
            result.image = .init(imageURL: url, focal: CGPoint(x: state.pageImageFocalX, y: state.pageImageFocalY))
            if state.pageWashOpacity > 0 {
                result.wash = .init(color: washColor, opacity: state.pageWashOpacity)
            }
        }
        return result
    }

    private var pageColor: Color { Self.hexColor(state.pageColorHex) ?? Token.backgroundAlt }
    private var washHex: String { state.pageWashHex.isEmpty ? Self.defaultWashHex : state.pageWashHex }
    private var washColor: Color { Self.hexColor(washHex) ?? Token.black }

    /// One committed C-092, resolved from `State` with §3's defaults. Lengths are wu.
    private struct CommittedObject {
        var text: String
        var font: CanvasTextObject.Font
        var weight: CanvasTextObject.Weight
        var size: CGFloat
        /// §9.2: `#RRGGBB`; "" = the §3 default `color-text-primary`.
        var colorHex: String
        var alignment: CanvasTextObject.Alignment
        var listStyle: CanvasTextObject.ListStyle
        var startNumber: Int
        var transform: CanvasTextObject.Transform
        var highlights: [CanvasTextObject.TextRange]
        /// §41.3: the label box, the effect and the inline marks.
        var label: CanvasTextObject.Label = .none
        var effect: CanvasTextObject.Effect = .none
        var marks: [CanvasTextObject.Mark] = []

        var color: Color { ActivitiesEditorScreen.hexColor(colorHex) ?? Token.textPrimary }
    }

    private static func verseNumbers(_ name: String) -> CanvasTextObject.VerseNumbers {
        switch name {
        case "hidden": return .hidden
        case "inline": return .inline
        default: return .gutter
        }
    }

    /// `State.objects`, resolved with §3's defaults — the seed of the display state (§9.1).
    private static func committedObjects(_ state: State) -> [CommittedObject] {
        var result = state.objectTexts.indices.map { index in
            CommittedObject(
                text: state.objectTexts[index],
                font: font(element(state.objectFonts, index, "")),
                weight: weight(element(state.objectWeights, index, "")),
                size: CGFloat(element(state.objectSizes, index, defaultSize)),
                colorHex: element(state.objectColors, index, ""),
                alignment: alignment(element(state.objectAlignments, index, "")),
                listStyle: listStyle(element(state.objectListStyles, index, "")),
                startNumber: element(state.objectStartNumbers, index, 1),
                transform: .init(
                    position: CGPoint(x: element(state.objectXs, index, Double(referenceWidth / 2)),
                                      y: element(state.objectYs, index, Double(editSlotY))),
                    scale: CGFloat(element(state.objectScales, index, 1)),
                    rotation: .degrees(element(state.objectRotations, index, 0)),
                    width: objectWidth(state, index)
                ),
                highlights: highlights(state, forObject: index),
                label: label(element(state.objectLabels, index, "")),
                effect: effects.first { "\($0)" == element(state.objectEffects, index, "") } ?? .none,
                marks: element(state.objectMarks, index, [])
            )
        }
        if !state.verseTexts.isEmpty {
            // §3 (D55): a passage added as a single block is one C-092 whose items are the verses.
            result.append(CommittedObject(
                text: state.verseTexts.joined(separator: "\n"),
                font: .sans,
                weight: .regular,
                size: passageSize,
                colorHex: "",
                alignment: .left,
                listStyle: .bibleVerse,
                startNumber: state.firstVerse,
                transform: .init(position: CGPoint(x: referenceWidth / 2, y: editSlotY),
                                 scale: 1, rotation: .zero, width: nil),
                highlights: highlights(state, forObject: state.objectTexts.count)
            ))
        }
        return result
    }

    private static func objectWidth(_ state: State, _ index: Int) -> CGFloat? {
        let width = element(state.objectWidths, index, 0)
        return width > 0 ? CGFloat(width) : nil
    }

    private static func highlights(_ state: State, forObject index: Int) -> [CanvasTextObject.TextRange] {
        let count = [state.highlightObjects.count, state.highlightStarts.count, state.highlightEnds.count].min() ?? 0
        return (0..<count).compactMap { i in
            guard state.highlightObjects[i] == index, state.highlightStarts[i] <= state.highlightEnds[i] else { return nil }
            return .init(start: state.highlightStarts[i], end: state.highlightEnds[i], note: nil)
        }
    }

    /// An object's height in wu: measured live, else the capture's seed, else one line per item.
    private func objectHeight(_ object: CommittedObject, index: Int) -> CGFloat {
        if let measured = measuredHeights[index] { return measured }
        if index < state.objectHeights.count { return CGFloat(state.objectHeights[index]) }
        let lines = object.text.split(separator: "\n", omittingEmptySubsequences: false).count
        return object.size * Self.lineHeightFactor * CGFloat(lines)
    }

    /// §4 C-091 `contentExtent`: top…bottom of every object's rotated, scaled box (wu), the edited
    /// object and the inline action previews included. nil = nothing on the page.
    private func measuredExtent(_ objects: [CommittedObject]) -> ClosedRange<CGFloat>? {
        var top = CGFloat.infinity
        var bottom = -CGFloat.infinity
        for (index, object) in objects.enumerated() where index != editedIndex {
            let radians = object.transform.rotation.radians
            let width = (object.transform.width ?? Self.editSlotWidth) * object.transform.scale
            let height = objectHeight(object, index: index) * object.transform.scale
            let half = (abs(width * sin(radians)) + abs(height * cos(radians))) / 2
            top = min(top, object.transform.position.y - half)
            bottom = max(bottom, object.transform.position.y + half)
        }
        if mode == .editing {
            top = min(top, Self.editSlotY - draftHeight / 2)
            bottom = max(bottom, Self.editSlotY + draftHeight / 2)
        }
        guard top <= bottom else { return nil }
        let inlineCount = actions.filter { $0.placement == .inline }.count
        return top...(bottom + CGFloat(inlineCount) * (Self.inlineActionGap + Self.actionButtonHeight))
    }

    private func objectsBottom(_ objects: [CommittedObject]) -> CGFloat {
        guard !objects.isEmpty || mode == .editing else { return Self.editSlotY }
        var bottom = mode == .editing ? Self.editSlotY + draftHeight / 2 : -CGFloat.infinity
        for (index, object) in objects.enumerated() where index != editedIndex {
            let radians = object.transform.rotation.radians
            let width = (object.transform.width ?? Self.editSlotWidth) * object.transform.scale
            let height = objectHeight(object, index: index) * object.transform.scale
            bottom = max(bottom, object.transform.position.y + (abs(width * sin(radians)) + abs(height * cos(radians))) / 2)
        }
        return bottom
    }

    /// C-091 §2 Sizing, for the one place the screen needs it: `widthHandles.frame` is page-local
    /// and the slider follows the edit slot, while C-091 keeps the slot's offset to itself.
    /// §11 (D24): on the fixed canvas (`scrolls: false`) the offset is 02 §4 step 1 only — no nudge
    /// and no growth — so objects stay where the author put them, past an edge if need be.
    private func pageOffset(viewport: CGFloat, unit: CGFloat) -> CGFloat {
        // §41.7: in Preview and Edit the offset is C-091's own placement, as in the player.
        if isPaged { return pagedPlacement(viewport: viewport, unit: unit).offset }
        // §21.1 (D26): a tall page sits at page y 0 = viewport y 0 at rest (`tallPageExtent`).
        return isTallPage ? 0 : (viewport - Self.referenceHeight) / 2
    }

    /// §41.7: page y 0's place in the VIEWPORT — the offset less the scroll of a text page in Edit,
    /// so snapping, the zones and the dock keep working in viewport wu on a scrolled page.
    private func viewportOffset(viewport: CGFloat, unit: CGFloat) -> CGFloat {
        pageOffset(viewport: viewport, unit: unit) - (isPagedText ? canvasPageScroll : 0)
    }

    /// §21.1 (D26): the page is taller than the 956 reference — it scrolls inside the canvas.
    private var isTallPage: Bool { state.pageHeight > Self.referenceHeight }

    /// §21.1: the `contentExtent` that makes C-091's placement give exactly `pageHeight` with
    /// offset 0 — top at C-091's T, bottom `pageHeight` less its B (and the pinned band).
    private func tallPageExtent(height: CGFloat? = nil, pinned: Bool) -> ClosedRange<CGFloat> {
        let bottom = (height ?? state.pageHeight) - Self.canvasEndSpace - (pinned ? Self.pinnedHeight : 0)
        return Self.canvasTopInset...max(bottom, Self.canvasTopInset)
    }

    /// D42: the text editor is active (Editing, or Highlighting within an edit).
    private var isEditingText: Bool { mode == .editing || mode == .highlighting }

    /// §10.6: a page rail — Background (tool 2) or Actions (tool 7) — is open.
    private var isPageRailOpen: Bool { openTool == .background || openTool == .actions }

    private var draftHeight: CGFloat {
        editedIndex.flatMap { drawnHeights[$0] } ?? draftSize * Self.lineHeightFactor
    }

    // The edited object's style and width (§3 Editing), or the §3 defaults while none is.
    private var draftSize: CGFloat { edited?.size ?? CGFloat(Self.defaultSize) }
    private var draftAlignment: CanvasTextObject.Alignment { edited?.alignment ?? .center }
    private var draftLayoutWidth: CGFloat { edited?.transform.width ?? Self.editSlotWidth }

    /// §3 tool 3: the edit slot re-anchors 24 wu from the canvas edge.
    private var slotCentreX: CGFloat {
        switch draftAlignment {
        case .center: return Self.referenceWidth / 2
        case .left: return Self.editSlotInset + draftLayoutWidth / 2
        case .right: return Self.referenceWidth - Self.editSlotInset - draftLayoutWidth / 2
        }
    }

    /// §2 item 3 (D40, owner 2026-11-11): the width handles sit OUTSIDE the text box — the bar's
    /// inner edge `handleGap` from the text, never on a glyph. While the box's right handle would
    /// fall in the size-slider column, the edited block is nudged in just far enough to clear it
    /// (it returns to its own place on Done); when the block is too wide for both handles at the
    /// full gap, the gap shrinks (to 0 at the widest) instead of the handles touching the text.
    private var draftHandleLayout: (centreX: CGFloat, gap: CGFloat) {
        let width = draftLayoutWidth
        // Where the box edge may sit with a zero gap: the right bar (its full width) clears the
        // slider column, the left bar stays wholly on the canvas (D11: the line is trailing).
        let leftLimit = Self.handleBarWidth
        let rightLimit = Self.referenceWidth - Self.sliderColumn - Self.handleBarWidth
        let fullGap = Self.handleGap
        // The largest gap both handles can have with the block anywhere between the limits.
        let room = (rightLimit - leftLimit - width) / 2
        let gap = min(fullGap, max(room, 0))
        let minLeft = leftLimit + gap                     // the box's left edge may not go further left
        let maxLeft = rightLimit - gap - width            // nor its right edge further right
        let left = max(min(slotCentreX - width / 2, maxLeft), min(minLeft, maxLeft))
        return (left + width / 2, gap)
    }

    /// The edited block's centre while editing — the slot, nudged per D40.
    private var draftCentreX: CGFloat { draftHandleLayout.centreX }

    /// §33.2 (D51): how far the edit slot moves in content space so the edited object sits at the
    /// slider's screen point (`editSlotY + pageOffset` on screen) on any page height and scroll:
    /// `pageScroll + pageOffset − C-091's layout offset`. §33.5: a text page never scrolls and its
    /// layout offset is `pageOffset`, so the shift is 0 there — pixel-identical. Before §41, D49 locks
    /// the scroll while editing, so it is constant for the whole edit. Display only (§33.4).
    private func editSlotShift(viewport: CGFloat, unit: CGFloat) -> CGFloat {
        // §62.1 (text-edit-in-place D1): a text page in Preview or Edit has no edit slot — its open text stays at
        // its stored transform (`canvasObject`), so no shift and no lift apply there.
        guard isTallPage else { return 0 }
        let pinned = actions.contains { $0.placement == .pinned }
        let layoutOffset = ActivityCanvas<AnyView>.placement(
            viewportHeight: viewport, contentExtent: tallPageExtent(pinned: pinned),
            verticalAnchor: state.verticalAnchor, pinnedAction: pinned, unit: 1).offset
        return canvasPageScroll + pageOffset(viewport: viewport, unit: unit) - layoutOffset
    }

    /// The width handles at the edit slot (pages before §41, and tall pages).
    private func widthHandles(pageOffset: CGFloat, slotShift: CGFloat) -> ActivityCanvas<AnyView>.WidthHandles {
        let layout = draftHandleLayout
        let outset = layout.gap + Self.handleBarWidth / 2
        let middle = Self.editSlotY + slotShift + pageOffset
        return .init(
            frame: CGRect(x: layout.centreX - draftLayoutWidth / 2 - outset,
                          // §33.2 (D51): page-local — the slot's content y plus C-091's offset.
                          y: middle - draftHeight / 2,
                          width: draftLayoutWidth + 2 * outset,
                          height: draftHeight),
            rotation: .zero
        )
    }

    /// §62.4 (text-edit-in-place D13, F3): on a text page the handles sit on the open text's DRAWN frame — width
    /// × scale, height × scale, at its stored centre — and turn with its rotation; page-local wu.
    private func inPlaceWidthHandles(pageOffset: CGFloat) -> ActivityCanvas<AnyView>.WidthHandles {
        guard let editedIndex, shownObjects.indices.contains(editedIndex) else {
            return .init(frame: .zero, rotation: .zero)
        }
        let transform = shownObjects[editedIndex].transform
        let outset = Self.handleGap + Self.handleBarWidth / 2
        let width = draftLayoutWidth * transform.scale
        let height = draftHeight * transform.scale
        return .init(
            frame: CGRect(x: transform.position.x - width / 2 - outset,
                          y: transform.position.y + pageOffset - height / 2,
                          width: width + 2 * outset,
                          height: height),
            rotation: transform.rotation
        )
    }

    /// §2 item 3: `onResizeWidth` reports the handles' span; the outset comes off, then clamps.
    private func resizeDraft(_ handleWidth: CGFloat) {
        guard let editedIndex else { return }
        // §62.4 (text-edit-in-place F3): on a text page the span is the drawn (scaled) frame — the outset comes
        // off, then the scale, so the stored width stays in unscaled units.
        if isPagedText, shownObjects.indices.contains(editedIndex) {
            let scale = max(shownObjects[editedIndex].transform.scale, .ulpOfOne)
            let width = (handleWidth - 2 * (Self.handleGap + Self.handleBarWidth / 2)) / scale
            apply(.init(index: editedIndex, width: min(max(width, Self.minObjectWidth), Self.editSlotWidth)))
            return
        }
        let width = handleWidth - 2 * (draftHandleLayout.gap + Self.handleBarWidth / 2)
        apply(.init(index: editedIndex, width: min(max(width, Self.minObjectWidth), Self.editSlotWidth)))
    }

    /// C-081 `slides`: each chip's screenshot resolved from the image cache — a cached image
    /// renders C-081's filled chip, none the empty C-061 chip (OQ-C-081-6, restored 2026-11-09).
    private var slides: [ActivityNavBar.Slide] {
        zip(state.slideIDs, state.slideLabels).enumerated().map { index, slide in
            ActivityNavBar.Slide(id: slide.0, image: Self.cachedSlideImage(state.slideImages.indices.contains(index) ? state.slideImages[index] : nil),
                                 label: slide.1)
        }
    }

    /// C-081 slide `image` is `Image?`, resolved by the caller (R-19 / R-32): read from the
    /// preview module's image cache — which the container and the capture case seed — never loaded.
    private static func cachedSlideImage(_ raw: String?) -> Image? {
        guard let raw, !raw.isEmpty, let url = URL(string: raw),
              let image = Ui2ImageCache.shared.image(for: url) else { return nil }
        return Image(uiImage: image)
    }

    /// C-093 `value`: the object's `size` along the track (OQ-015: 12–64 wu, linear, top = 64).
    private var sliderValue: CGFloat {
        (draftSize - CGFloat(Self.minSize)) / CGFloat(Self.maxSize - Self.minSize)
    }

    private var animationSelectedID: String {
        if draftAnimation.kind != .none { return "\(draftAnimation.kind)" }
        if draftEffect != .none { return "\(draftEffect)" }
        return Self.noneID
    }

    private func selectAnimation(_ id: String) {
        if id == Self.noneID {
            draftAnimation = .none
            draftEffect = .none
        } else if let kind = Self.animations.first(where: { "\($0)" == id }) {
            draftAnimation = .init(kind: kind, loop: true)
        } else if let effect = Self.effects.first(where: { "\($0)" == id }) {
            draftEffect = effect
        }
        // C-092 §2 Animation: the host owns the clock; the editor runs it while one is chosen.
        draftAnimationStart = draftAnimation.kind == .none && draftEffect == .none ? nil : .now
    }

    /// One element of a parallel array, or `fallback` when the array is short.
    private static func element<Value>(_ values: [Value], _ index: Int, _ fallback: Value) -> Value {
        index < values.count ? values[index] : fallback
    }

    // MARK: - Mappings

    private static func pageActions(_ state: State) -> [PageAction] {
        state.actionIDs.indices.map { index in
            func value(_ values: [String]) -> String { index < values.count ? values[index] : "" }
            return PageAction(
                id: state.actionIDs[index],
                kind: PageAction.Kind(rawValue: value(state.actionKinds)) ?? .addToPrayerList,
                label: value(state.actionLabels),
                placement: PageAction.Placement(rawValue: value(state.actionPlacements)) ?? .inline,
                value: value(state.actionValues),
                body: value(state.actionBodies)
            )
        }
    }

    private static func font(_ name: String) -> CanvasTextObject.Font {
        switch name {
        case "display": return .display
        case "serif": return .serif
        case "mono": return .mono
        case "classic": return .classic
        default: return .sans                               // C-092 §2: an unknown key is `sans`
        }
    }

    private static func fontID(_ font: CanvasTextObject.Font) -> String {
        switch font {
        case .display: return "display"
        case .sans: return "sans"
        case .serif: return "serif"
        case .mono: return "mono"
        case .classic: return "classic"
        }
    }

    private static func weight(_ name: String) -> CanvasTextObject.Weight {
        switch name {
        case "regular": return .regular
        case "medium": return .medium
        default: return .bold                               // §3: default 700
        }
    }

    /// §9.1 `ObjectEdit.weight`: 400 · 500 · 700.
    private static func weightCode(_ weight: CanvasTextObject.Weight) -> Int {
        switch weight {
        case .regular: return 400
        case .medium: return 500
        case .bold: return 700
        }
    }

    private static func weight(code: Int) -> CanvasTextObject.Weight {
        switch code {
        case 400: return .regular
        case 500: return .medium
        default: return .bold
        }
    }

    private static func weightID(_ weight: CanvasTextObject.Weight) -> String {
        switch weight {
        case .regular: return "regular"
        case .medium: return "medium"
        case .bold: return "bold"
        }
    }

    private static func alignment(_ name: String) -> CanvasTextObject.Alignment {
        switch name {
        case "left": return .left
        case "right": return .right
        default: return .center                             // §3: default center
        }
    }

    /// §41.3: C-092 `label`.
    private static func label(_ name: String) -> CanvasTextObject.Label {
        switch name {
        case "solidDark": return .solidDark
        case "solidLight": return .solidLight
        default: return .none
        }
    }

    private static func listStyle(_ name: String) -> CanvasTextObject.ListStyle {
        switch name {
        case "bullet": return .bullet
        case "numbered": return .numbered
        case "bibleVerse": return .bibleVerse
        default: return .none
        }
    }

    /// §19.6 (D35): six pages of nine C-094 presets, each page light → dark, as (name, hex)
    /// pairs — the name is for accessibility only; a tap resolves to the hex, which is what
    /// `State` and `ObjectEdit` carry. Shared by the text colour, page colour and wash colour.
    /// Page 1 is today's nine in today's order (§1 deviation 5).
    // FLAGGED LITERAL — activities-editor §1 deviation 5 / §19.6: swatch hues, no colour token
    // (White and Black are `color-white-100` and `color-black`'s values).
    private static let swatchPresetPages: [[(name: String, hex: String)]] = [
        // 1 General
        [("White", "#FFFFFF"), ("Black", "#000000"), ("Blue", "#509CEF"), ("Green", "#76C257"),
         ("Yellow", "#F6CB61"), ("Orange", "#EF8F3B"), ("Red", "#EA4F5E"), ("Pink", "#D43570"),
         ("Purple", "#A92BBD")],
        // 2 Blues & teals
        [("Mist", "#E0F4FA"), ("Sky", "#B3E5F2"), ("Aqua", "#7DD3E8"), ("Cyan", "#3FBFD6"),
         ("Teal", "#1FA3B8"), ("Azure", "#2B8CD6"), ("Cobalt", "#1F6FB8"), ("Navy", "#1B4F8C"),
         ("Midnight", "#0F2F5C")],
        // 3 Greens
        [("Frost", "#E4F5DA"), ("Pistachio", "#C3E6AC"), ("Spring", "#9FD683"), ("Leaf", "#78C25A"),
         ("Grass", "#4FAE45"), ("Emerald", "#2E9A44"), ("Forest", "#1F7A3A"), ("Pine", "#165A2E"),
         ("Evergreen", "#0D3B1F")],
        // 4 Yellows, oranges & reds
        [("Butter", "#FFF1A8"), ("Lemon", "#FBE16B"), ("Sunflower", "#F7C948"), ("Amber", "#F5A83A"),
         ("Tangerine", "#F27A2E"), ("Vermilion", "#E8552F"), ("Red", "#D92B3A"), ("Crimson", "#B3202D"),
         ("Burgundy", "#7F1520")],
        // 5 Purples & pinks
        [("Blush", "#FBE0EC"), ("Lilac", "#E1CCF5"), ("Rose", "#F2A3C6"), ("Orchid", "#C98BE0"),
         ("Magenta", "#D13F94"), ("Violet", "#9B4FD0"), ("Plum", "#7B2FA8"), ("Grape", "#55207A"),
         ("Aubergine", "#35124D")],
        // 6 Neutrals
        [("White", "#FFFFFF"), ("Cool 100", "#E8ECF0"), ("Warm 100", "#EFEBE5"), ("Cool 300", "#C5CCD3"),
         ("Warm 300", "#CCC6BC"), ("Cool 500", "#8F99A3"), ("Warm 500", "#968F84"), ("Charcoal", "#3A3F45"),
         ("Black", "#000000")]
    ]

    /// Every preset, in page order — a tap resolves against these (§9.2).
    private static let swatchPresets: [(name: String, hex: String)] = swatchPresetPages.flatMap { $0 }

    /// C-094 `swatches` (§19.6, D35; supersedes §17's one page): six pages, so C-097 draws six
    /// dots and the row pages. The outlined swatch is the one whose hex equals the current colour
    /// (§9.2); a colour not on the shown page outlines none there.
    /// §51.4: internal, so the container offers a cover text the same colour options.
    static let palettePages: [[TextColorPalette.NamedColor]] = swatchPresetPages.map { page in
        page.map { TextColorPalette.NamedColor(name: $0.name, color: hexColor($0.hex) ?? Token.textPrimary) }
    }

    /// A colour is the leader's data, decoded from its #rrggbb (data, not style; §9.2).
    private static func hexColor(_ hex: String) -> Color? {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let rgb = UInt32(digits, radix: 16) else { return nil }
        return Color(red: Double((rgb >> 16) & 0xFF) / 255,
                     green: Double((rgb >> 8) & 0xFF) / 255,
                     blue: Double(rgb & 0xFF) / 255)
    }

    /// §2 item 4: the five font keys, labelled with their bundled families (D6; `classic`
    /// bible-activity-defaults D5).
    private static let fontItems: [ChipStrip.Item] = [
        .init(id: "display", label: "Poppins", font: .display),
        .init(id: "sans", label: "Inter", font: .sans),
        .init(id: "serif", label: "Source Serif 4", font: .serif),
        .init(id: "mono", label: "Courier Prime", font: .mono),
        .init(id: "classic", label: "Playfair Display", font: .classic)
    ]

    /// §3 tool 4 (D5): 400 · 500 · 700.
    private static let weightItems: [ChipStrip.Item] = [
        .init(id: "regular", label: "Regular"),
        .init(id: "medium", label: "Medium"),
        .init(id: "bold", label: "Bold")
    ]

    private static let noneID = "none"
    private static let animations: [CanvasTextObject.Animation.Kind] = [.typewriter, .pop, .jump]
    private static let effects: [CanvasTextObject.Effect] = [.sparkle, .neon, .shimmer, .pixel]

    /// §3 tool 6 (OQ-007): ⊗ none first, the three animations, then the four effects.
    private static let animationItems: [ChipStrip.Item] =
        [.init(id: noneID, label: "None")]
        + animations.map { .init(id: "\($0)", label: "\($0)".capitalized) }
        + effects.map { .init(id: "\($0)", label: "\($0)".capitalized) }

    /// §2 item 5: tool 7 is the library's `zap`. The others are interim glyphs (OQ-017 — the
    /// designed glyphs are not minted yet); tool 1's gradient sphere is artwork C-102 cannot
    /// carry, so `palette` stands in. §26.1 (D37): the Font tool draws the
    /// library's `text-font` (Figma 4800:11365).
    private static func glyph(for tool: Tool) -> GlyphName {
        switch tool {
        case .color: return .palette
        case .background: return .file
        case .alignment: return .menu
        case .font: return .textFont
        case .highlight: return .edit
        case .animation: return .sparkles
        case .actions: return .zap
        // §23.1 (D33): Figma 4800:11364's `text--scale`, `pan--vertical`, `pan--horizontal`.
        case .size: return .textScale
        case .lineHeight: return .panVertical
        case .padding: return .panHorizontal
        // §41.5 / §41.9.
        case .verticalAlignment: return .alignVerticalCenter
        case .verseNumbers: return .listOrdered
        // §45.2.
        case .add: return .plus
        // §59.1 (D3): the cover's Design glyph — "the same theme control icon button".
        case .theme: return .layoutDashboard
        // §64.8: the cover editor's Artwork glyph — the same control. §65.1 (D1): Line art draws `blend`.
        case .lineArt: return .blend
        // Change artwork draws the same two circles: both tools open the line-art picker (owner 2026-12-15).
        case .artwork: return .blend
        }
    }

    /// §3 tool 3 (D36): the alignment rail's buttons, left to right.
    private static let alignmentOptions: [(alignment: CanvasTextObject.Alignment, code: String,
                                           glyph: GlyphName, label: String)] = [
        (.left, "left", .textAlignStart, "Align left"),
        (.center, "center", .textAlignCenter, "Align centre"),
        (.right, "right", .textAlignEnd, "Align right")
    ]

    /// §23.2 (D32): the vertical alignment rail, left to right — Figma 4800:11364's
    /// `align--vertical-top` · `-center` · `-bottom`.
    private static let verticalAlignmentOptions: [(code: String, glyph: GlyphName, label: String)] = [
        ("top", .alignVerticalTop, "Align top"),
        ("center", .alignVerticalCenter, "Align middle"),
        ("bottom", .alignVerticalBottom, "Align bottom")
    ]

    /// §23.5: a value other than the three reads as `top`.
    private static func verticalAlignmentCode(_ value: String) -> String {
        verticalAlignmentOptions.contains { $0.code == value } ? value : "top"
    }

    /// R-17: each tool's accessibility label, from §3 Tools. §65.1: `static` so a test can pin it.
    static func toolLabel(_ tool: Tool) -> String {
        switch tool {
        case .color: return "Colour"
        case .background: return "Background"
        case .alignment: return "Alignment"
        case .font: return "Font and weight"
        case .highlight: return "Highlight"
        case .animation: return "Animation and effects"
        case .actions: return "Actions"
        case .size: return "Size"
        case .lineHeight: return "Line height"
        case .padding: return "Padding"
        case .verticalAlignment: return "Vertical alignment"
        case .verseNumbers: return "Verse numbers"
        case .add: return "Add"
        case .theme: return "Theme"
        case .lineArt: return "Line art"
        // §65.1 (D2): the swap tool reads "Change artwork".
        case .artwork: return "Change artwork"
        }
    }

    /// §64.8: a selected drawing's Color tool ("Colour" is a text's).
    private static let lineArtColorLabel = "Color"

    /// §10.2 / §10.6: the tools that act on a selected text object.
    private static let textTools: Set<Tool> = [.color, .alignment, .font, .animation]

    /// §9.2: a C-094 tap resolves to its preset's hex; a colour no preset holds resolves to none.
    private static func presetHex(_ picked: Color) -> String? {
        swatchPresets.first { hexColor($0.hex) == picked }?.hex
    }

    /// §10.3: the Background rail's three options.
    private static let backgroundItems: [ChipStrip.Item] = [
        .init(id: "gradient", label: "Gradient"),
        .init(id: "colour", label: "Colour"),
        .init(id: "image", label: "Image")
    ]

    /// §10.4: the Actions rail's trailing chip.
    private static let addActionID = "add"

    private static let kindItems: [ChipStrip.Item] = [
        .init(id: PageAction.Kind.addToPrayerList.rawValue, label: "Add to Prayer List"),
        .init(id: PageAction.Kind.write.rawValue, label: "Write"),
        .init(id: PageAction.Kind.openUrl.rawValue, label: "Open link"),
        .init(id: PageAction.Kind.nextLesson.rawValue, label: "Next lesson")
    ]

    private static let placementItems: [ChipStrip.Item] = [
        .init(id: PageAction.Placement.inline.rawValue, label: "Inline"),
        .init(id: PageAction.Placement.pinned.rawValue, label: "Pinned")
    ]

    /// GAP — OQ-activities-editor-41: the palette chip's blob layout, `x`, `y`, `r` as fractions
    /// of the tile width (C-091's D2 units), screen-drawn until a registry row exists. The
    /// palette's base is the tile's fill; its other colours take these blobs in turn.
    private static let tileBlobs: [(x: Double, y: Double, r: Double)] = [
        (0.15, 0.25, 0.95), (0.9, 0.55, 0.9), (0.25, 1.1, 0.9), (0.85, 1.3, 0.85), (0.5, 0.7, 0.6)
    ]

    private static func tileGradient(_ palette: [String]) -> ActivityCanvasGradient {
        let colours = palette.dropFirst().compactMap(hexColor)
        let blobs = tileBlobs.indices.compactMap { index -> ActivityCanvasGradient.Blob? in
            guard !colours.isEmpty else { return nil }
            let place = tileBlobs[index]
            return .init(x: place.x, y: place.y, r: place.r, color: colours[index % colours.count])
        }
        return .init(base: hexColor(palette.first ?? "") ?? Token.activitySlidePlaceholder, hidden: false, blobs: blobs)
    }

    /// OQ-015: the slider's wu range and its 50 % default.
    private static func size(forSlider value: CGFloat) -> Double {
        minSize + Double(value) * (maxSize - minSize)
    }

    // §2 copy.
    private static let title = "Edit lesson"
    private static let deleteHighlightLabel = "Delete highlight"
    private static let addNoteLabel = "Add note"
    /// §14.1 `readOnly`: the note under the read-only page's title.
    private static let readOnlyNote = "This activity can't be edited yet."
    /// FLAGGED LITERAL — activities-player §2 fallback page: title 24, body 16, 16 wu apart.
    private static let readOnlyTitleSize: CGFloat = 24
    private static let readOnlyNoteSize: CGFloat = 16
    private static let readOnlyGap: CGFloat = 16
    /// §35.1 / §36 copy.
    private static let uploadingLabel = "Uploading…"
    private static let processingLabel = "Processing…"
    private static let saveLabel = "Save"
    private static let doneLabel = "Done"
    /// editor-cancel-save: a text or Bible page in Edit, or the cover in Edit with no text being typed.
    private var isInEdit: Bool { (isPaged && state.pageMode == "edit") || state.coverEditing }
    private static let videoMenuAction = "More actions"
    private static let deleteVideoTitle = "Delete this video?"
    private static let deleteEverywhereLabel = "Delete video everywhere"
    private static let cancelLabel = "Cancel"
    /// §41 copy.
    private static let editPageLabel = "Edit page"
    private static let doneEditingLabel = "Done editing"
    /// FLAGGED LITERAL — §36.3: the 0.5 s hold.
    private static let videoHold = 0.5
    /// FLAGGED LITERAL — owner walk 2026-11-25: the play glyph's ~64 pt disc.
    private static let playDisc: CGFloat = 64
    /// C-076's own default size.
    private static let uploadingSpinnerSize: CGFloat = 24
    // FLAGGED LITERAL — §56.1: the thumbnail is the Image chip's height — C-035 `Font`'s
    // 8 + 18 + 8 = 34 (C-035 keeps its geometry private).
    private static let imageThumbnailSide: CGFloat = 34
    // FLAGGED LITERAL — §56.1 (owner ruling 2026-12-12, editor-thumb-and-bar): the thumbnail's white
    // border is ~2pt, so it reads as a framed swatch beside the chips' 1pt outlines.
    private static let imageThumbnailBorder: CGFloat = 2
    // FLAGGED LITERAL — §56.4: no size is drawn for the thumbnail's spinner; C-076 at 16 fits
    // inside the 34pt square.
    private static let imageThumbnailSpinnerSize: CGFloat = 16
    /// §35.3: FLAGGED — the row's glyph is undrawn; `film` until the container's d2m request picks one.
    private static let replaceVideoAction = ActionMenuOverlay.ActionItem(
        glyph: GlyphName.film.rawValue, label: "Replace")
    private static let deleteVideoAction = ActionMenuOverlay.ActionItem(
        glyph: GlyphName.trash2.rawValue, label: "Delete", tone: .destructive)
    private static let shuffleLabel = "Shuffle"
    /// §55.6.
    private static let chooseImageLabel = "Choose image"
    private static let changeImageLabel = "Change image"
    private static let photoUploadingLabel = "Uploading…"
    // §9.4 Load-failed copy and the banner's 2 s before the pop.
    private static let loadFailedMessage = "Couldn't load this activity."
    private static let loadFailedDelay = Duration.seconds(2)
    // §3 Error copy (proposed).
    private static let errorTitle = "Couldn't save activity"
    private static let retryLabel = "Retry"
    private static let discardLabel = "Discard changes"

    /// §2 Units (D1; 02 §4): the reference space.
    private static let referenceWidth: CGFloat = 440
    private static let referenceHeight: CGFloat = 956
    /// FLAGGED LITERAL — activities-editor D25: a grab area is the rendered box padded by 24 pt on
    /// every side and at least 88 × 88 pt.
    static let grabPadding: CGFloat = 24
    static let grabMinimum: CGFloat = 88
    /// GAP — activities-editor §3 / OQ-015: 12–64 wu, linear; the 50 % thumb is 38 wu.
    private static let minSize: Double = 12
    private static let maxSize: Double = 64
    private static let defaultSize: Double = 38
    /// GAP — activities-editor §2 item 3 `edit-highlights`: the passage's 17 wu verse text.
    private static let passageSize: CGFloat = 17
    /// FLAGGED LITERAL — activities-editor §2 item 2: C-040's height under the safe top.
    private static let headerHeight: CGFloat = 56
    /// FLAGGED LITERAL — activities-editor §2 item 4: the sheet cap's 16pt gap under the safe top.
    private static let sheetTopGap: CGFloat = 16
    /// The canvas's own space: the whole screen, in points (§2 Autoscroll's touch).
    private static let screenSpace = "ActivitiesEditorScreen.canvas"
    /// FLAGGED LITERAL — activities-editor §15.1 (D29; no `material` token family): the tool-row
    /// container's 4pt padding, 8pt radius and 16pt gap.
    private static let toolRowPadding: CGFloat = 4
    private static let toolRowRadius: CGFloat = 8
    private static let toolRowGap: CGFloat = 16
    /// FLAGGED LITERAL — activities-editor §2: 32pt tools.
    private static let toolSize: CGFloat = 32
    /// GAP — activities-editor §2 item 2: the 1px hairline (also the palette chip's outline).
    private static let hairline: CGFloat = 1
    /// GAP — OQ-activities-editor-41 / 42: the palette chip 33×44 and the thumbnail 44×44.
    private static let paletteTileWidth: CGFloat = 33
    private static let paletteTileHeight: CGFloat = 44
    /// FLAGGED LITERAL — activities-editor §19.5: the Shuffle tile's 18pt glyph (C-102's size).
    private static let shuffleGlyph: CGFloat = 18
    /// FLAGGED LITERAL — activities-editor §10.1: the top rail's pinned height — two C-106 rows
    /// (52 each) and a single-line C-045 (44), whole rows; the rest scrolls inside the rail.
    /// Raised from 148 (#12): the Background rail's Image tab stands ~180pt (the 44pt thumbnail
    /// rail plus its rows), and at 148 its thumbnails were cut in half; 190 shows it whole.
    private static let topRailMaxHeight: CGFloat = 190
    /// §10.3: a canvas touch that moves less than this is a tap, not a focal drag.
    private static let tapSlop: CGFloat = 10
    /// §13.2 FLAGGED LITERAL — activities-editor §3 Transitions (no `motion-*` token holds it):
    /// the object between its transform and the edit slot, ease-out 150 ms, both directions.
    private static let editTransition = Animation.easeOut(duration: 0.15)
    /// FLAGGED LITERAL — D48: the bars' fade as the target shows and hides (C-091 fades the target
    /// itself, D50).
    private static let deleteTargetAnimation = Animation.easeOut(duration: 0.15)
    /// FLAGGED LITERAL — §32.2 (D50): the docked object's scale and its ≈ 100 ms ease-out dock.
    private static let dockScale: CGFloat = 0.2
    private static let dockAnimation = Animation.easeOut(duration: 0.1)
    /// FLAGGED LITERAL — C-091 D50: the ring's diameter (wu), mirrored to find its centre in the zone.
    private static let deleteRingPoints: CGFloat = 44
    /// FLAGGED LITERAL — §32.2 (D50): the zone grows by this (pt) before the finger disarms it —
    /// an undrawn default.
    private static let deleteHysteresis: CGFloat = 12
    /// FLAGGED LITERAL — C-091 §2 layer 4 (E4): a handle's 44 pt hit area — a drawing's handles too.
    private static let lineArtHandleHit: CGFloat = 44
    /// FLAGGED LITERAL — §28 (D39, owner 2026-11-11): the other objects' opacity while one is edited.
    private static let editDimOpacity: Double = 0.1
    /// §10.3: the wash colour before one is chosen — `color-black`'s value.
    private static let defaultWashHex = "#000000"
    /// activities-editor §2 item 3: the edit slot — 392 wu wide (440 − 2 × 24), centred on 478 wu.
    private static let editSlotInset: CGFloat = 24
    private static let editSlotWidth: CGFloat = 392
    private static let editSlotY: CGFloat = 478
    /// FLAGGED LITERAL — C-092 §2: the 80 wu minimum layout width.
    private static let minObjectWidth: CGFloat = 80
    /// FLAGGED LITERAL — activities-editor §2 item 3: the slider up to 263.5 tall; its column is the
    /// trailing 38 wu. video-polish D11: C-093's 20 wu frame sits 11 from the trailing edge.
    private static let sliderInset: CGFloat = 11
    private static let sliderLength: CGFloat = 263.5
    /// FLAGGED LITERAL — C-093 §4: `min(263.5, freeHeight − 32)`.
    private static let sliderClearance: CGFloat = 32
    private static let sliderColumn: CGFloat = 38
    /// FLAGGED LITERAL — D40 (owner 2026-11-11): the gap between a width handle's bar and the text.
    private static let handleGap: CGFloat = 6
    /// C-091's width-handle bar width (`ActivityCanvas.handleSize.width`), mirrored for placement.
    private static let handleBarWidth: CGFloat = 6
    /// Half of C-091's 44 wu handle hit area.
    private static let handleReach: CGFloat = 22
    /// FLAGGED LITERAL — activities-editor §2: Selection row 8 wu above the container.
    private static let selectionRowGap: CGFloat = 8
    /// FLAGGED LITERAL — activities-editor §2: inline action 24 wu below; C-105 is 36 tall;
    /// pinned pill 46 wu tall, 16 wu inset.
    private static let inlineActionGap: CGFloat = 24
    private static let actionButtonHeight: CGFloat = 36
    private static let pinnedHeight: CGFloat = 46
    private static let pinnedInset: CGFloat = 16
    /// GAP — C-091 §4 `contentExtent`: an object not yet measured counts one line per item at
    /// this multiple of its size; the live measurement replaces it on the next pass.
    private static let lineHeightFactor: CGFloat = 1.25
    /// C-091 §2 Sizing T / B (§18.2's padding lines), which the tall page's extent is set from
    /// (§21.1) so C-091's placement yields `pageHeight`.
    private static var canvasTopInset: CGFloat { Snap.top }
    private static var canvasEndSpace: CGFloat { Snap.bottom }
    /// §21.3 (D29): the block page's sliders — size 14–40 pt step 1, line height 1.0–2.0×
    /// step 0.1, inset 16–64 pt step 4 (on the 440 reference).
    private static let bibleSizeRange: ClosedRange<CGFloat> = 14...40
    private static let bibleSizeStep: CGFloat = 1
    private static let bibleLineHeightRange: ClosedRange<CGFloat> = 1.0...2.0
    private static let bibleLineHeightStep: CGFloat = 0.1
    private static let bibleInsetRange: ClosedRange<CGFloat> = 16...64
    private static let bibleInsetStep: CGFloat = 4
    /// FLAGGED LITERAL — activities-editor §21.3: a slider row's 44pt height (undrawn default).
    private static let bibleSliderRowHeight: CGFloat = 44
    /// FLAGGED LITERAL — §45.3 (undrawn defaults): an Add panel row is 44pt tall, its glyph 18pt.
    private static let addRowHeight: CGFloat = 44
    private static let addRowGlyph: CGFloat = 18
    /// §41.9 (D9): a spacer's height, 8–240 wu (undrawn default: step 4).
    private static let spacerRange: ClosedRange<CGFloat> = 8...240
    private static let spacerStep: CGFloat = 4
    /// FLAGGED LITERAL — §41.8 (undrawn defaults): the selection outline stands 6 wu off the block,
    /// 2 wu thick; a spacer's band is a 1 wu dashed edge.
    private static let selectionOutset: CGFloat = 6
    private static let selectionStroke: CGFloat = 2
    private static let spacerEdge = StrokeStyle(lineWidth: 1, dash: [4, 4])
    /// FLAGGED LITERAL — activities-player §2 (C-138): the player's inline rows — 58 wu to the glyph,
    /// whose top is 10 pt inside the 44 pt row, 24 wu between rows.
    private static let inlineRowGap: CGFloat = 58
    private static let inlineRowGlyphInset: CGFloat = 10
    private static let inlineRowHeight: CGFloat = 44
    private static let inlineRowPitch: CGFloat = 24
    /// C-081's 104 pt plus the editor's 16 pt inset — Preview's bottom bar before it is measured.
    private static let chipsRailHeight: CGFloat = 120
    /// FLAGGED LITERAL — §41.9 (undrawn default): the typed line stays 16 pt clear of the bar.
    static let typingClearance: CGFloat = 16
    /// FLAGGED LITERAL — §47.2–4 (undrawn defaults): a swipe runs at least 1.5× as far sideways as
    /// up or down (its 10 pt of travel is UIKit's own pan slop); it commits at 500 pt/s or past a
    /// third of the page; past the ends the page follows with the system's 0.55 resistance.
    private static let swipeDominance: CGFloat = 1.5
    private static let swipeCommitVelocity: CGFloat = 500
    private static let swipeCommitFraction: CGFloat = 1 / 3
    private static let swipeResistance: CGFloat = 0.55
    /// GAP — §47.3: no time stated for a container that does not change the activity.
    private static let swipeRefusedDelay: Duration = .seconds(2)
    /// §21.3: the verse-number options, in order.
    private static let verseNumberItems: [ChipStrip.Item] = [
        .init(id: "gutter", label: "Gutter"),
        .init(id: "hidden", label: "Hidden"),
        .init(id: "inline", label: "Inline")
    ]
}

// MARK: - Sample data (the previews' props, single-sourced for the #Preview blocks and the
// capture case)

extension ActivitiesEditorScreen.State {
    /// §2 item 5 `blank-canvas`: two C-061 chips, the second (this activity) active. Labels are
    /// VoiceOver-only.
    private static let frameSlideIDs = ["activity-1", "activity-2"]
    private static let frameSlideLabels = ["Activity 1", "Activity 2"]
    /// §1 deviation 10: "Text I just added" is the frames' sample copy.
    private static let sampleText = "Text I just added"
    /// §9.2: colours are hex — the White and Blue presets.
    private static let white = "#FFFFFF"
    private static let blue = "#509CEF"
    /// §1 deviation 10: the frame's Genesis 1 sample text.
    private static let genesisVerses = [
        "In the beginning God created the heavens and the earth.",
        "Now the earth was formless and empty, darkness was over the surface of the deep, and the Spirit of God was hovering over the waters.",
        "And God said, “Let there be light,” and there was light. 4 God saw that the light was good, and he separated the light from the darkness. 5 God called the light “day,” and the darkness he called “night.” And there was evening, and there was morning—the first day.",
        "And God said, “Let there be a vault between the waters to separate water from water.”",
        "God called the light “day,” and the darkness he called “night.” And there was evening, and there was morning—the first day.",
        "And God said, “Let there be a vault between the waters to separate water from water.”",
        "So God made the vault and separated the water under the vault from the water above it. And it was so.",
        "God called the vault “sky.” And there was evening, and there was morning—the second day."
    ]

    /// The Idle base every other sample varies from.
    private static let base = Self(
        editorMode: "idle", openTool: "",
        showsHighlightTool: false, showsEffectsTool: false, showsEyedropper: false,
        slideIDs: frameSlideIDs, slideLabels: frameSlideLabels, activeID: "activity-2",
        objectTexts: [], objectFonts: [], objectColors: [], objectWeights: [], objectSizes: [],
        objectAlignments: [], objectListStyles: [], objectStartNumbers: [],
        objectXs: [], objectYs: [], objectScales: [], objectRotations: [], objectWidths: [], objectHeights: [],
        editingIndex: -1,
        pageColorHex: "", pageImageURL: "", pageImageFocalX: 0.5, pageImageFocalY: 0.5,
        pageWashHex: "", pageWashOpacity: 0,
        verseTexts: [], firstVerse: 1,
        highlightIDs: [], highlightObjects: [], highlightStarts: [], highlightEnds: [],
        selectedHighlightID: "",
        actionIDs: [], actionKinds: [], actionLabels: [], actionPlacements: [], actionValues: [], actionBodies: [],
        centerGuide: false, deleteTargetShown: false, saving: false, saveFailed: false,
        loadFailed: false
    )

    /// One committed object centred on the edit slot's 478 wu, scale 1 (§2 item 3).
    private static func committed(scale: Double = 1, x: Double = 220, y: Double = 478,
                                  rotation: Double = 0) -> Self {
        var s = base
        s.objectTexts = [sampleText]
        s.objectFonts = ["sans"]
        s.objectColors = [white]
        s.objectWeights = ["bold"]
        s.objectSizes = [38]
        s.objectXs = [x]
        s.objectYs = [y]
        s.objectScales = [scale]
        s.objectRotations = [rotation]
        return s
    }

    /// §3 Idle-empty — the frozen frame `blank-canvas`.
    static let idleEmpty = base
    /// §3 Idle-populated — one committed object; Done enabled (§9.3, `canSave` true).
    static let idlePopulated: Self = {
        var s = committed()
        s.canSave = true
        return s
    }()
    /// §3 Idle-long — content taller than the viewport: the page grows and the canvas scrolls.
    static let idleLong: Self = {
        var s = committed()
        s.canSave = true
        s.objectTexts = [genesisVerses.joined(separator: "\n")]
        s.objectHeights = [1600]
        return s
    }()
    /// The object the edit slot shows (§9.1: one of `objects`, at `editingIndex`).
    private static func editing(_ text: String, color: String = white, tool: String) -> Self {
        var s = committed()
        s.objectTexts = [text]
        s.objectColors = [color]
        s.editorMode = "editing"
        s.openTool = tool
        s.editingIndex = 0
        return s
    }

    /// §3 Editing-new — a canvas tap: placeholder, the font panel on Inter (OQ-014).
    static let editingNew = editing("", tool: "font")
    /// §3 Editing-existing — the frozen frame `edit-text`: the object re-opened, the colour
    /// panel open with blue picked (the well and the outlined swatch, OQ-011).
    static let editingExisting = editing(sampleText, color: blue, tool: "color")
    /// §3 Highlighting — the frozen frame `edit-highlights`: a passage C-092 over an image with a
    /// #141F6B wash at 0.80 (§4 C-091), a highlight selected so the actions show (OQ-012).
    static let highlighting: Self = {
        var s = base
        s.editorMode = "highlighting"
        s.openTool = "highlight"
        s.showsHighlightTool = true
        s.pageImageURL = "http://localhost:5961/api/projects/makeready/images/genesis-creation-animals"
        s.pageWashHex = "#141F6B"
        s.pageWashOpacity = 0.8
        s.objectTexts = [genesisVerses.joined(separator: "\n")]
        s.objectFonts = ["sans"]
        s.objectColors = [white]
        s.objectWeights = ["regular"]
        s.objectSizes = [17]
        s.objectAlignments = ["left"]
        s.objectListStyles = ["bibleVerse"]
        s.objectStartNumbers = [1]
        s.objectHeights = [516]
        s.highlightIDs = ["h1", "h2"]
        s.highlightObjects = [0, 0]
        s.highlightStarts = [229, 317]
        s.highlightEnds = [264, 376]
        s.selectedHighlightID = "h1"
        return s
    }()
    /// §3 Manipulating — a one-finger drag: chrome hidden, centre guide, delete target and the
    /// reserved-zone guides shown (C-091's own Manipulating sample: 1.2×, −8°).
    static let manipulating: Self = {
        var s = committed(scale: 1.2, x: 220, y: 390, rotation: -8)
        s.editorMode = "manipulating"
        s.centerGuide = true
        s.deleteTargetShown = true
        return s
    }()
    /// §18.8 snap-centre — a drag snapped to the page centre (x 220): its page guide.
    static let snapCentre: Self = {
        var s = committed(x: 220, y: 390)
        s.objectTexts = [snapSampleText]
        s.objectWidths = [280]
        s.objectHeights = [snapSampleHeight]
        s.editorMode = "manipulating"
        s.deleteTargetShown = true
        s.snapIndex = 0
        return s
    }()
    /// §18.8 snap-edge — the dragged layer (2) snapped to the other layer's left edge (x 60):
    /// the layer guide runs between the two.
    static let snapEdge: Self = {
        var s = twoLayers(first: (x: 180, y: 300, width: 240), second: (x: 160, y: 560, width: 200))
        // Left-aligned, so the text's left edge is the box's and the guide reads at the glyphs.
        s.objectAlignments = ["left", "left"]
        s.snapIndex = 1
        return s
    }()
    /// §18.8 snap-gap — the dragged layer (2) 24 wu below the other: the short gap guide.
    static let snapGap: Self = {
        let top: Double = 360
        var s = twoLayers(first: (x: 220, y: top, width: 240),
                          second: (x: 250, y: top + snapSampleHeight + 24, width: 200))
        s.snapIndex = 1
        return s
    }()

    /// §18.8: two committed one-line layers in Manipulating, for the edge and gap previews.
    private static func twoLayers(first: (x: Double, y: Double, width: Double),
                                  second: (x: Double, y: Double, width: Double)) -> Self {
        var s = base
        s.editorMode = "manipulating"
        s.deleteTargetShown = true
        s.objectTexts = [snapSampleText, snapSampleText]
        s.objectFonts = ["sans", "sans"]
        s.objectColors = [white, white]
        s.objectWeights = ["bold", "bold"]
        s.objectSizes = [38, 38]
        s.objectXs = [first.x, second.x]
        s.objectYs = [first.y, second.y]
        s.objectScales = [1, 1]
        s.objectRotations = [0, 0]
        s.objectWidths = [first.width, second.width]
        s.objectHeights = [snapSampleHeight, snapSampleHeight]
        return s
    }

    /// §18.8: a one-line sample, 38 × 1.25 = 47.5 wu tall.
    private static let snapSampleText = "Be still"
    private static let snapSampleHeight: Double = 47.5

    /// §3 Saving — after Done the object is committed optimistically; the write runs behind.
    static let saving: Self = {
        var s = committed()
        s.saving = true
        return s
    }()
    /// §3 Error — the save failed; the alert is up over the committed canvas.
    static let error: Self = {
        var s = committed()
        s.saveFailed = true
        return s
    }()
    /// §25.4 toolbar-dark-on-light — a white solid page: the tool bar takes `.dark`.
    static let toolbarDarkOnLight: Self = {
        var s = editing(sampleText, color: "#000000", tool: "")
        s.backgroundOption = "colour"
        s.gradient = nil
        s.pageColorHex = "#FFFFFF"
        s.toolbarTone = .dark
        return s
    }()
    /// §25.4 toolbar-light-on-dark — a dark solid page: the tool bar keeps `.light`.
    static let toolbarLightOnDark: Self = {
        var s = editing(sampleText, tool: "")
        s.backgroundOption = "colour"
        s.gradient = nil
        s.pageColorHex = "#141F6B"
        s.toolbarTone = .light
        return s
    }()
    /// §6 Background sheet (D4) over an image, its focal point and wash set.
    static let backgroundSheet: Self = {
        var s = editing(sampleText, tool: "background")
        s.pageColorHex = "#141F6B"
        s.pageImageURL = "http://localhost:5961/api/projects/makeready/images/genesis-abram-stars"
        s.pageImageFocalX = 0.7
        s.pageImageFocalY = 0.3
        s.pageWashHex = "#141F6B"
        s.pageWashOpacity = 0.5
        return s
    }()
    /// §3 Actions / §6 Actions sheet (D8): one inline and one pinned action.
    static let actionsSheet: Self = {
        var s = editing(sampleText, tool: "actions")
        s.actionIDs = ["action-1", "action-2"]
        s.actionKinds = ["addToPrayerList", "nextLesson"]
        s.actionLabels = ["Add to Prayer List", "Next lesson"]
        s.actionPlacements = ["inline", "pinned"]
        s.actionValues = ["", ""]
        s.actionBodies = ["", ""]
        return s
    }()
    /// §2 item 3 (D8): the page's action previews, an inline C-105 and the pinned pill.
    static let actionsOnPage: Self = {
        var s = committed()
        s.canSave = true
        s.actionIDs = ["action-1", "action-2"]
        s.actionKinds = ["addToPrayerList", "nextLesson"]
        s.actionLabels = ["Add to Prayer List", "Next lesson"]
        s.actionPlacements = ["inline", "pinned"]
        s.actionValues = ["", ""]
        s.actionBodies = ["", ""]
        return s
    }()
    /// §3 tool 6 — the effects strip, shown by `showsEffectsTool` (§2 item 5).
    static let effectsStrip: Self = {
        var s = editing(sampleText, tool: "animation")
        s.showsEffectsTool = true
        return s
    }()
    /// D4 / D13: the 12 palettes (base first) — text-activity-v2's curated set.
    private static let samplePalettes: [[String]] = [
        ["#1B1F4A", "#3B3F9E", "#5B3E96", "#2E5C8A", "#7A2E8E"],
        ["#0B3440", "#0F6B6E", "#1F5F8B", "#13807A", "#2A4E7A"],
        ["#3A0F1A", "#A3262E", "#B4442A", "#8C1F4F", "#9A3B12"],
        ["#0F2E1F", "#1E6B3A", "#2F7A55", "#4A6B1E", "#14625E"],
        ["#2A0F33", "#6B2380", "#8E2C6E", "#4B2A8C", "#A0285A"],
        ["#0A1F3D", "#1A4C8C", "#2563A8", "#0F6E8C", "#3A3F9E"],
        ["#3A1030", "#B03A4A", "#A8462E", "#7A2F7A", "#C0392B"],
        ["#0D2233", "#14736B", "#3A4FA0", "#6A2E8C", "#1C6B8C"],
        ["#33071F", "#9C1F55", "#7A1F7A", "#B0284A", "#5A2A9C"],
        ["#1A2410", "#4F6B1A", "#2E6B3F", "#6B5A12", "#1F5E4A"],
        ["#1F1433", "#4A3A8C", "#7A3A7A", "#2E4A8C", "#8C3A5A"],
        ["#2E1408", "#8C3A12", "#A0461F", "#7A2E1F", "#6B4A12"]
    ]
    /// D3: a generated gradient from the first palette — base its darkest colour, four blobs.
    private static let sampleGradient = Gradient(
        base: "#1B1F4A",
        hidden: false,
        blobs: [
            .init(x: 0.2, y: 0.3, r: 0.7, color: "#3B3F9E"),
            .init(x: 0.85, y: 0.65, r: 0.65, color: "#5B3E96"),
            .init(x: 0.3, y: 1.2, r: 0.75, color: "#2E5C8A"),
            .init(x: 0.75, y: 1.55, r: 0.6, color: "#7A2E8E")
        ]
    )
    /// §10.9 (round 2) — a page rail open in the editing form: the object being edited, the tool
    /// stack covering the chips rail, all five tools enabled.
    private static func pageRail(_ tool: String, option: String) -> Self {
        var s = committed()
        s.canSave = true
        s.editorMode = "editing"
        s.editingIndex = 0
        s.openTool = tool
        s.backgroundOption = option
        s.gradient = sampleGradient
        s.pageColorHex = sampleGradient.base
        s.palettes = samplePalettes
        return s
    }

    /// §10.9 background-gradient — ↻ Shuffle and the 12 palette chips, the page's palette outlined.
    static let backgroundGradient = pageRail("background", option: "gradient")
    /// §10.9 background-colour — C-094 swatches; the gradient kept but hidden (D14).
    static let backgroundColour: Self = {
        var s = pageRail("background", option: "colour")
        s.gradient?.hidden = true
        s.pageColorHex = "#509CEF"
        return s
    }()
    /// §10.9 background-image — the image thumbnail beside Image (§56), then the wash (C-094 + opacity) (§55.2).
    static let backgroundImage: Self = {
        var s = pageRail("background", option: "image")
        s.pageImageURL = "http://localhost:5961/api/projects/makeready/images/genesis-abram-stars"
        s.pageImageFocalX = 0.7
        s.pageImageFocalY = 0.3
        s.pageWashHex = "#141F6B"
        s.pageWashOpacity = 0.5
        return s
    }()
    /// §10.9 actions-rail — the page's actions in the middle rail, the first in the top rail.
    static let actionsRail: Self = {
        var s = pageRail("actions", option: "gradient")
        s.actionIDs = ["action-1", "action-2"]
        s.actionKinds = ["addToPrayerList", "nextLesson"]
        s.actionLabels = ["Add to Prayer List", "Next lesson"]
        s.actionPlacements = ["inline", "pinned"]
        s.actionValues = ["", ""]
        s.actionBodies = ["", ""]
        return s
    }()
    /// §10.9 rails-375 (OQ-activities-editor-43) — the Actions rail with its label field focused;
    /// the keyboard check at 375×667 is a device-walk item.
    static let rails375: Self = {
        var s = actionsRail
        s.focusedActionField = "label"
        return s
    }()
    /// §15.3 editing-rails-gradient (D29) — editing over a gradient page with the font tool open:
    /// the weight and font rails and the tool-row container float with no rail background.
    static let editingRailsGradient: Self = {
        var s = pageRail("font", option: "gradient")
        s.objectTexts = [sampleText]
        return s
    }()
    /// §9.4 Load-failed — the container could not load the activity.
    static let loadFailed: Self = {
        var s = base
        s.loadFailed = true
        return s
    }()

    // MARK: §41.12 — Preview and Edit (activity-preview-edit)

    /// text-preview-tall — a text page taller than the screen, as members see it, with an inline action.
    static let textPreviewTall: Self = {
        var s = base
        s.canSave = true
        s.pageMode = "preview"
        s.pageColorHex = "#141F6B"
        s.objectTexts = [
            "Grace for today",
            "Start where you are. Bring the week you actually had, not the one you planned.",
            "Paul was in prison when he wrote that he had learned to be content. He did not say it came easily. He said he learned it, one day and one need at a time, and that the strength for it was never his own.",
            "Think of one thing you have been carrying by yourself. Name it. It does not have to be large, and it does not have to be new. It only has to be true.",
            "Grace is not a reward for handling it well. It is what meets you before you have handled anything at all, and it is still there on the days when you go back and pick the same thing up again.",
            "Before you close this page, tell one person in your group what you named. You do not have to explain it. Ask them to pray, and ask what they are carrying too."
        ]
        s.objectFonts = ["display", "sans", "sans", "sans", "sans", "sans"]
        s.objectWeights = ["bold", "regular", "regular", "regular", "regular", "regular"]
        s.objectSizes = [38, 22, 22, 22, 22, 22]
        s.objectAlignments = Array(repeating: "left", count: 6)
        s.objectColors = Array(repeating: white, count: 6)
        s.objectXs = Array(repeating: 220, count: 6)
        s.objectYs = [173.0, 267.9, 427.8, 600.8, 773.9, 960.3]
        s.objectWidths = Array(repeating: 392, count: 6)
        s.objectHeights = [46.0, 79.9, 159.7, 106.5, 159.7, 133.1]
        s.textContentExtent = 150...1026.9
        s.actionIDs = ["action-1"]
        s.actionKinds = ["openUrl"]
        s.actionLabels = ["Read Philippians 4"]
        s.actionPlacements = ["inline"]
        s.actionValues = ["https://www.bible.com/bible/1/PHP.4.KJV"]
        s.actionBodies = [""]
        return s
    }()
    /// text-edit-control-bar — the same page in Edit, nothing selected: Background · Actions · ✓.
    static let textEditControlBar: Self = {
        var s = textPreviewTall
        s.pageMode = "edit"
        return s
    }()
    /// bible-preview — two passages with a citation each, a note and a spacer (which draws nothing).
    static let biblePreview: Self = {
        var s = base
        s.canSave = true
        s.blockPage = true
        s.pageMode = "preview"
        s.pageColorHex = "#141F6B"
        s.blocks = [
            citation("citation-1", "John 3:16-17 KJV", CGRect(x: 32, y: 139, width: 376, height: 24)),
            scripture("scripture-1", [
                "For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life.",
                "For God sent not his Son into the world to condemn the world; but that the world through him might be saved."
            ], from: 16, numbers: "gutter", CGRect(x: 32, y: 179, width: 376, height: 244.9)),
            Block(id: "note", kind: "text", text: "Read it twice. Who is the “whosoever” in your own week?",
                  frame: CGRect(x: 32, y: 439.9, width: 376, height: 43.6)),
            Block(id: "spacer", kind: "spacer", frame: CGRect(x: 32, y: 499.5, width: 376, height: 48)),
            citation("citation-2", "John 1:3 KJV", CGRect(x: 32, y: 563.5, width: 376, height: 24)),
            scripture("scripture-2", [johnOneThree], from: 3, numbers: "hidden", CGRect(x: 32, y: 603.5, width: 376, height: 90.9))
        ]
        return s
    }()
    /// preview-swipe-mid — half-way to the next activity: its page entering from the right, the
    /// header and the rail in place, the next chip active (§47).
    static let previewSwipeMid: Self = {
        var s = textPreviewTall
        s.slideIDs = swipeSlideIDs
        s.slideLabels = swipeSlideLabels
        s.activeID = "activity-2"
        var next = biblePreview
        next.pageColorHex = "#0D3B1F"
        s.nextPage = [next]
        s.previewSwipeOffset = -220
        return s
    }()
    /// preview-swipe-edge — the last activity pulled past the end: the page follows with resistance.
    static let previewSwipeEdge: Self = {
        var s = biblePreview
        s.slideIDs = swipeSlideIDs
        s.slideLabels = swipeSlideLabels
        s.activeID = "activity-3"
        s.previewSwipeOffset = -80
        return s
    }()
    private static let swipeSlideIDs = ["activity-1", "activity-2", "activity-3"]
    private static let swipeSlideLabels = ["Activity 1", "Activity 2", "Activity 3"]
    /// bible-edit-empty — the same page in Edit, nothing selected: the page control bar.
    static let bibleEditEmpty: Self = {
        var s = biblePreview
        s.pageMode = "edit"
        return s
    }()
    static let bibleEditScriptureSelected = bibleEdit(selecting: "scripture-1")
    static let bibleEditTextSelected = bibleEdit(selecting: "note")
    static let bibleEditSpacerSelected = bibleEdit(selecting: "spacer")
    /// bible-edit-add-panel — + Add open on the page control bar, its three rows showing (§45).
    static let bibleEditAddPanel: Self = {
        var s = bibleEditEmpty
        s.openTool = "add"
        return s
    }()
    /// bible-edit-padding — Padding open on the page control bar.
    static let bibleEditPadding: Self = {
        var s = bibleEditEmpty
        s.openTool = "padding"
        return s
    }()
    /// bible-center-short — a short page on white, its stack centred, the vertical alignment rail open.
    static let bibleCenterShort: Self = {
        var s = bibleEditEmpty
        s.pageColorHex = "#FFFFFF"
        s.toolbarTone = .dark
        s.pageVerticalAlignment = "center"
        s.openTool = "verticalAlignment"
        s.blocks = [
            citation("citation-2", "John 1:3 KJV", CGRect(x: 32, y: 423.6, width: 376, height: 24)),
            scripture("scripture-2", [johnOneThree], from: 3, numbers: "hidden", CGRect(x: 32, y: 463.6, width: 376, height: 90.9))
        ]
        for index in s.blocks.indices {
            s.blocks[index].color = "#000000"
            s.blocks[index].alignment = "center"
        }
        return s
    }()

    // MARK: §64.13 — line art on text pages

    /// A bundled library drawing (C-173's `CoverDesign` copy, from the built-in catalogue) placed on the page.
    private static func drawing(_ theme: CoverTheme, id: String, x: CGFloat, y: CGFloat, width: CGFloat,
                                color: String) -> [LineArtLayer.Item] {
        guard let item = CoverDesign.resolve(id: theme.rawValue, in: .builtIn).lineArt?.item else { return [] }
        return [LineArtLayer.Item(id: id, name: item.name, w: item.w, h: item.h, strokes: item.strokes, color: color,
                                  tones: [], center: CGPoint(x: x, y: y), width: width, rotation: 0)]
    }

    /// lineart-idle — an unthemed text page in Edit with one drawing above its text; the bar shows
    /// Background · Line art · Actions.
    static let lineartIdle: Self = {
        var s = base
        s.canSave = true
        s.pageMode = "edit"
        s.pageColorHex = "#141F6B"
        s.objectTexts = ["Be still, and know that I am God."]
        s.objectFonts = ["serif"]
        s.objectWeights = ["bold"]
        s.objectSizes = [35.8]
        s.objectAlignments = ["center"]
        s.objectColors = [white]
        s.objectXs = [220]
        s.objectYs = [600]
        s.objectWidths = [377.3]
        s.objectHeights = [84.6]
        s.textContentExtent = 557.7...642.3
        s.lineArt = drawing(.summit, id: "art-1", x: 220, y: 360, width: 280, color: "#E8D9A8")
        return s
    }()
    /// lineart-selected — the drawing selected: the box, its 8 handles, Color · Artwork on the bar.
    static let lineartSelected: Self = {
        var s = lineartIdle
        s.selectedLineArtID = "art-1"
        return s
    }()
    /// lineart-drag-guide — mid-drag: the drawing on the page's vertical centre line, its guide
    /// drawn, the delete target up and the bars gone.
    static let lineartDragGuide: Self = {
        var s = lineartSelected
        s.editorMode = "manipulating"
        s.centerGuide = true
        s.deleteTargetShown = true
        return s
    }()
    /// lineart-tool-disabled — the page holds 12 drawings: the Line art tool draws disabled.
    static let lineartToolDisabled: Self = {
        var s = lineartIdle
        let rows: [CGFloat] = [170, 280, 390, 780]
        var drawings: [LineArtLayer.Item] = []
        for index in 0..<12 {
            let x = CGFloat(100 + 120 * (index % 3))
            let id = "art-\(index + 1)"
            drawings += drawing(.summit, id: id, x: x, y: rows[index / 3], width: 80, color: "#E8D9A8")
        }
        s.lineArt = drawings
        s.lineArtToolEnabled = false
        return s
    }()
    /// lineart-themed-selected — a themed, placement-locked page with a drawing selected: the
    /// lock is the texts' alone.
    static let lineartThemedSelected: Self = {
        var s = base
        s.canSave = true
        s.pageMode = "edit"
        s.showsThemeTool = true
        s.themeId = "sunday"
        s.themeTier = .short
        s.placementLocked = true
        s.pageColorHex = "#1D2A6B"
        s.objectTexts = ["This is the day."]
        s.objectFonts = ["display"]
        s.objectWeights = ["bold"]
        s.objectSizes = [38.1]
        s.objectAlignments = ["left"]
        s.objectColors = [white]
        s.objectXs = [220]
        s.objectYs = [493.7]
        s.objectWidths = [377.3]
        s.objectHeights = [45]
        s.textContentExtent = 471.2...516.2
        s.lineArt = drawing(.northstar, id: "art-1", x: 220, y: 300, width: 200, color: "#FFD23F")
        s.selectedLineArtID = "art-1"
        return s
    }()
    /// lineart-color-design — Color open on the selected drawing, the design's page first.
    static let lineartColorDesign: Self = {
        var s = lineartThemedSelected
        s.openTool = "color"
        s.designSwatches = ["#FFFFFF", "#FFD23F", "#1D2A6B", "#000000"]
        return s
    }()
    /// lineart-preview-neighbour — Preview, half-way to the next page, which carries a drawing.
    static let lineartPreviewNeighbour: Self = {
        var s = lineartIdle
        s.pageMode = "preview"
        s.slideIDs = swipeSlideIDs
        s.slideLabels = swipeSlideLabels
        s.activeID = "activity-2"
        var next = lineartIdle
        next.pageMode = "preview"
        next.pageColorHex = "#0D3B1F"
        next.objectTexts = ["Give thanks in all circumstances."]
        next.lineArt = drawing(.stillwaters, id: "art-1", x: 220, y: 760, width: 440, color: "#BFE6E0")
        s.nextPage = [next]
        s.previewSwipeOffset = -220
        return s
    }()

    /// §60.4: a Bible flow page in Edit with the Theme tool, for tests and previews.
    static func biblePageFixture() -> Self {
        var s = bibleEditEmpty
        s.showsThemeTool = true
        return s
    }

    private static let johnOneThree = "All things were made by him; and without him was not any thing made that was made."

    private static func bibleEdit(selecting id: String) -> Self {
        var s = bibleEditEmpty
        s.selectedBlockID = id
        return s
    }

    private static func citation(_ id: String, _ text: String, _ frame: CGRect) -> Block {
        Block(id: id, kind: "text", text: text, font: "classic", size: 18, lineHeight: 1.4, frame: frame)
    }

    private static func scripture(_ id: String, _ verses: [String], from first: Int, numbers: String,
                                  _ frame: CGRect) -> Block {
        Block(id: id, kind: "scripture", text: verses.joined(separator: "\n"), font: "classic", size: 22,
              lineHeight: 1.4, startNumber: first, verseNumbers: numbers, frame: frame)
    }
}

#Preview("Idle-empty") {
    ActivitiesEditorScreen(state: .idleEmpty)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Idle-populated") {
    ActivitiesEditorScreen(state: .idlePopulated)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Editing-new") {
    ActivitiesEditorScreen(state: .editingNew)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Editing-existing") {
    ActivitiesEditorScreen(state: .editingExisting)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Highlighting") {
    ActivitiesEditorScreen(state: .highlighting)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Manipulating") {
    ActivitiesEditorScreen(state: .manipulating)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Snap centre") {
    ActivitiesEditorScreen(state: .snapCentre)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Snap edge") {
    ActivitiesEditorScreen(state: .snapEdge)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Snap gap") {
    ActivitiesEditorScreen(state: .snapGap)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Saving") {
    ActivitiesEditorScreen(state: .saving)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Error") {
    ActivitiesEditorScreen(state: .error)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Toolbar dark on light") {
    ActivitiesEditorScreen(state: .toolbarDarkOnLight)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Toolbar light on dark") {
    ActivitiesEditorScreen(state: .toolbarLightOnDark)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Idle-long") {
    ActivitiesEditorScreen(state: .idleLong)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Background sheet") {
    ActivitiesEditorScreen(state: .backgroundSheet)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Actions sheet") {
    ActivitiesEditorScreen(state: .actionsSheet)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Effects strip") {
    ActivitiesEditorScreen(state: .effectsStrip)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Actions on page") {
    ActivitiesEditorScreen(state: .actionsOnPage)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Load-failed") {
    ActivitiesEditorScreen(state: .loadFailed)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Background gradient") {
    ActivitiesEditorScreen(state: .backgroundGradient)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Background colour") {
    ActivitiesEditorScreen(state: .backgroundColour)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Background image") {
    ActivitiesEditorScreen(state: .backgroundImage)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Actions rail") {
    ActivitiesEditorScreen(state: .actionsRail)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Rails 375") {
    ActivitiesEditorScreen(state: .rails375)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Editing rails gradient") {
    ActivitiesEditorScreen(state: .editingRailsGradient)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Text preview tall") {
    ActivitiesEditorScreen(state: .textPreviewTall)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Text edit control bar") {
    ActivitiesEditorScreen(state: .textEditControlBar)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Bible preview") {
    ActivitiesEditorScreen(state: .biblePreview)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Bible edit empty") {
    ActivitiesEditorScreen(state: .bibleEditEmpty)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Bible edit scripture selected") {
    ActivitiesEditorScreen(state: .bibleEditScriptureSelected)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Bible edit text selected") {
    ActivitiesEditorScreen(state: .bibleEditTextSelected)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Bible edit spacer selected") {
    ActivitiesEditorScreen(state: .bibleEditSpacerSelected)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Bible edit padding") {
    ActivitiesEditorScreen(state: .bibleEditPadding)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Bible center short") {
    ActivitiesEditorScreen(state: .bibleCenterShort)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Bible edit add panel") {
    ActivitiesEditorScreen(state: .bibleEditAddPanel)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Preview swipe mid") {
    ActivitiesEditorScreen(state: .previewSwipeMid)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Preview swipe edge") {
    ActivitiesEditorScreen(state: .previewSwipeEdge)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Lineart idle") {
    ActivitiesEditorScreen(state: .lineartIdle)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Lineart selected") {
    ActivitiesEditorScreen(state: .lineartSelected)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Lineart drag guide") {
    ActivitiesEditorScreen(state: .lineartDragGuide)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Lineart tool disabled") {
    ActivitiesEditorScreen(state: .lineartToolDisabled)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Lineart themed selected") {
    ActivitiesEditorScreen(state: .lineartThemedSelected)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Lineart color design") {
    ActivitiesEditorScreen(state: .lineartColorDesign)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

#Preview("Lineart preview neighbour") {
    ActivitiesEditorScreen(state: .lineartPreviewNeighbour)
        .safeAreaPadding(.top, 59)
        .frame(width: 440, height: 956, alignment: .top)
}

// MARK: - §15.1 (D29): the floating controls' material

private extension View {
    /// §15.1: the blur material behind one floating control (or the tool-row container),
    /// blurring the canvas behind it. FLAGGED LITERAL — the system ultra-thin material; no
    /// `material` token family exists. §26.3 (D38): tone `.dark` → the LIGHT material (dark glyphs
    /// on a light blur); `.light` → today's dark one. The scheme is scoped to the material only.
    func floatingControlMaterial(cornerRadius: CGFloat) -> some View {
        modifier(FloatingControlMaterial(cornerRadius: cornerRadius))
    }
}

private struct FloatingControlMaterial: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.editorToolbarTone) private var tone

    func body(content: Content) -> some View {
        content.background {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, tone == .dark ? .light : .dark)
        }
    }
}

private extension EnvironmentValues {
    /// §26.3 (D38): the screen's `toolbarTone`, for the floating controls' backing.
    @Entry var editorToolbarTone: ToolbarTone = .light
}

// MARK: - §18 (D32, D33): snapping — pure static functions

extension ActivitiesEditorScreen {
    /// §18.1: the constants, in one place. The pure functions and the guides read these only.
    enum Snap {
        /// FLAGGED LITERAL — §18.1: the standard padding and gap, wu.
        static let padding: CGFloat = 24
        static let gap: CGFloat = 24
        /// FLAGGED LITERAL — §18.1: engage within 8 pt on screen, release 12 pt past (hysteresis).
        static let engage: CGFloat = 8
        static let release: CGFloat = 12
        /// FLAGGED LITERAL — §18.3: every multiple of 45°, within 4°.
        static let rotationStep: Double = 45
        static let rotationWindow: Double = 4
        /// GAP — §18.3: "the window plus hysteresis", no value stated; position's 8 → 12 ratio.
        static let rotationRelease: Double = 6
        /// FLAGGED LITERAL — §18.2: the padding lines T 107 and viewport − B, B 85 (110 pinned).
        static let top: CGFloat = 107
        static let bottom: CGFloat = 85
        static let bottomPinned: CGFloat = 110
        /// §18.2: the page vertical centre, x 220 wu.
        static let pageCentre: CGFloat = 220
        /// FLAGGED LITERAL — C-091 §2 layer 6 (01 §8): the rail zone, 23 × 88, right edge 28 from
        /// the screen's right, centred at 81 % of the viewport — for the §18.7 zone test only.
        static let railSize = CGSize(width: 23, height: 88)
        static let railRightInset: CGFloat = 28
        static let railHeightFraction: CGFloat = 0.81
    }

    /// §18.2: what a target is — the page centre, a padding line, another layer's edge or centre
    /// line, or the standard gap to another layer (by its index in `others`).
    enum SnapSource: Hashable {
        case pageCentre
        case padding
        case layer(Int)
        case gap(Int)
    }

    /// §18.2: the dragged layer's line tested — left/top, centre, right/bottom.
    enum SnapAnchor: Hashable {
        case leading
        case centre
        case trailing
    }

    /// One engaged target on one axis: its source, the dragged anchor and the value (viewport wu).
    struct SnapTarget: Hashable {
        var source: SnapSource
        var anchor: SnapAnchor
        var value: CGFloat
    }

    /// §18.6: the engaged target per axis, carried frame to frame for hysteresis.
    struct SnapEngaged: Hashable {
        var x: SnapTarget?
        var y: SnapTarget?
    }

    /// §18.6: `snapPosition`'s answer — the snapped centre (viewport wu), the active guide
    /// segments and the new `engaged`.
    struct SnapResult: Equatable {
        var position: CGPoint
        var guides: [ActivityCanvasGuideSegment]
        var engaged: SnapEngaged
    }

    /// The axis-aligned box of a `size` box rotated by `rotation` about `center`.
    static func rotatedBounds(center: CGPoint, size: CGSize, rotation: Angle) -> CGRect {
        let radians = rotation.radians
        let width = abs(size.width * cos(radians)) + abs(size.height * sin(radians))
        let height = abs(size.width * sin(radians)) + abs(size.height * cos(radians))
        return CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
    }

    /// §18.2 + §18.6: snaps a moved layer's centre per axis, independently, to the nearest target
    /// within `Snap.engage` pt; an engaged target holds until the touch is `Snap.release` pt past
    /// it. All lengths are viewport wu; `unit` is points per wu (for the on-screen distances);
    /// `size` is the layer's scaled box before `rotation`; `others` the other layers' rotated
    /// boxes. No UIKit, no haptic, no state: the caller fires the haptic when `engaged` gains one.
    static func snapPosition(
        _ position: CGPoint,
        size: CGSize,
        rotation: Angle,
        others: [CGRect],
        viewport: CGFloat,
        pinnedAction: Bool,
        unit: CGFloat,
        engaged: SnapEngaged
    ) -> SnapResult {
        let extent = rotatedBounds(center: .zero, size: size, rotation: rotation).size
        let bottom = viewport - (pinnedAction ? Snap.bottomPinned : Snap.bottom)
        let anchors: [SnapAnchor] = [.leading, .centre, .trailing]
        func every(_ source: SnapSource, _ value: CGFloat) -> [SnapTarget] {
            anchors.map { SnapTarget(source: source, anchor: $0, value: value) }
        }
        var xTargets = every(.pageCentre, Snap.pageCentre)
            + every(.padding, Snap.padding) + every(.padding, referenceWidth - Snap.padding)
        var yTargets = every(.padding, Snap.top) + every(.padding, bottom)
        for (index, box) in others.enumerated() {
            xTargets += every(.layer(index), box.minX) + every(.layer(index), box.midX) + every(.layer(index), box.maxX)
            yTargets += every(.layer(index), box.minY) + every(.layer(index), box.midY) + every(.layer(index), box.maxY)
            // §18.2: the standard gap — 24 wu below or above the other layer.
            yTargets.append(SnapTarget(source: .gap(index), anchor: .leading, value: box.maxY + Snap.gap))
            yTargets.append(SnapTarget(source: .gap(index), anchor: .trailing, value: box.minY - Snap.gap))
        }
        let engageDistance = Snap.engage / unit
        let releaseDistance = Snap.release / unit
        func snapAxis(_ centre: CGFloat, extent: CGFloat, targets: [SnapTarget],
                      engaged: SnapTarget?) -> (value: CGFloat, engaged: SnapTarget?) {
            func shift(_ anchor: SnapAnchor) -> CGFloat {
                switch anchor {
                case .leading: return -extent / 2
                case .centre: return 0
                case .trailing: return extent / 2
                }
            }
            if let engaged, targets.contains(engaged),
               abs(centre + shift(engaged.anchor) - engaged.value) <= releaseDistance {
                return (engaged.value - shift(engaged.anchor), engaged)
            }
            var best: (distance: CGFloat, target: SnapTarget)?
            for target in targets {
                let distance = abs(centre + shift(target.anchor) - target.value)
                if distance <= engageDistance, distance < (best?.distance ?? .infinity) {
                    best = (distance, target)
                }
            }
            guard let target = best?.target else { return (centre, nil) }
            return (target.value - shift(target.anchor), target)
        }
        let x = snapAxis(position.x, extent: extent.width, targets: xTargets, engaged: engaged.x)
        let y = snapAxis(position.y, extent: extent.height, targets: yTargets, engaged: engaged.y)
        let snapped = CGPoint(x: x.value, y: y.value)
        let box = CGRect(x: snapped.x - extent.width / 2, y: snapped.y - extent.height / 2,
                         width: extent.width, height: extent.height)
        var guides: [ActivityCanvasGuideSegment] = []
        if let target = x.engaged {
            switch target.source {
            case .layer(let index):
                // §18.7: a layer guide runs between the two layers.
                let other = others[index]
                guides.append(.init(from: CGPoint(x: target.value, y: min(box.minY, other.minY)),
                                    to: CGPoint(x: target.value, y: max(box.maxY, other.maxY))))
            default:
                guides.append(pageGuide(x: target.value, viewport: viewport))
            }
        }
        if let target = y.engaged {
            switch target.source {
            case .layer(let index):
                let other = others[index]
                guides.append(.init(from: CGPoint(x: min(box.minX, other.minX), y: target.value),
                                    to: CGPoint(x: max(box.maxX, other.maxX), y: target.value)))
            case .gap(let index):
                // §18.7: a gap guide is a short segment across the gap, where the boxes overlap.
                let other = others[index]
                let low = max(box.minX, other.minX)
                let high = min(box.maxX, other.maxX)
                let lineX = low <= high ? (low + high) / 2 : box.midX
                let from = target.anchor == .leading ? other.maxY : box.maxY
                let to = target.anchor == .leading ? box.minY : other.minY
                guides.append(.init(from: CGPoint(x: lineX, y: from), to: CGPoint(x: lineX, y: to)))
            default:
                guides.append(.init(from: CGPoint(x: 0, y: target.value),
                                    to: CGPoint(x: referenceWidth, y: target.value)))
            }
        }
        return SnapResult(position: snapped, guides: guides, engaged: SnapEngaged(x: x.engaged, y: y.engaged))
    }

    /// §18.3 + §18.6: snaps a raw angle (degrees) to the nearest multiple of 45° within 4°; the
    /// engaged multiple holds until the raw angle leaves it by more than `Snap.rotationRelease`.
    /// Returns the angle to draw and the new engaged multiple (nil = none).
    static func snapRotation(_ degrees: Double, engaged: Double?) -> (angle: Double, engaged: Double?) {
        if let engaged, abs(degrees - engaged) <= Snap.rotationRelease { return (engaged, engaged) }
        let nearest = (degrees / Snap.rotationStep).rounded() * Snap.rotationStep
        if abs(degrees - nearest) <= Snap.rotationWindow { return (nearest, nearest) }
        return (degrees, nil)
    }

    /// §18.7: a page guide spans the canvas — a vertical line at `x`, viewport wu.
    static func pageGuide(x: CGFloat, viewport: CGFloat) -> ActivityCanvasGuideSegment {
        .init(from: CGPoint(x: x, y: 0), to: CGPoint(x: x, y: viewport))
    }

    /// §18.7: does a box (viewport wu) enter C-091's reserved zones — the top chrome, the rail,
    /// the end space or the pinned band?
    static func entersReservedZone(_ box: CGRect, viewport: CGFloat, pinnedAction: Bool) -> Bool {
        let bottom = viewport - (pinnedAction ? Snap.bottomPinned : Snap.bottom)
        let zones = [
            CGRect(x: 0, y: 0, width: referenceWidth, height: Snap.top),
            CGRect(x: referenceWidth - Snap.railRightInset - Snap.railSize.width,
                   y: viewport * Snap.railHeightFraction - Snap.railSize.height / 2,
                   width: Snap.railSize.width, height: Snap.railSize.height),
            CGRect(x: 0, y: bottom, width: referenceWidth, height: viewport - bottom)
        ]
        return zones.contains { $0.intersects(box) }
    }
}

// MARK: - §10.10: the canvas-wide manipulation recognizers (UIKit bridge)

/// §10.10: UIPan, UIPinch and UIRotation recognizing simultaneously, attached to the window so a
/// pinch or rotate works wherever on the canvas the fingers are. UIPan's translation is already the
/// centroid of the touches. §11 (D24): they act on the manipulated object only and never pan the
/// canvas, which is fixed. `cancelsTouchesInView = false` on every one, so a single tap is never
/// swallowed and always reaches `tapCanvas` (taps, C-092's touch-down). Draws nothing.
struct CanvasManipulation: UIViewRepresentable {
    enum Kind: Hashable { case move, pinch, rotate }
    enum Phase { case began, changed, ended }

    struct Update {
        var phase: Phase
        var kind: Kind
        /// `move`: the centroid's translation and location, in points in this view.
        var translation: CGSize = .zero
        var location: CGPoint = .zero
        /// `pinch`: the magnification since the pinch began.
        var scale: CGFloat = 1
        /// `rotate`: radians since the rotation began.
        var rotation: Double = 0
        /// `move`: how many fingers the pan is tracking (§31.2: a second finger rules out delete).
        var touches: Int = 1
        /// The recognizer was cancelled or failed rather than ending with the fingers up (§31.4).
        var cancelled = false
    }

    /// Whether a touch at this point (in this view) is on the canvas.
    let accepts: (CGPoint) -> Bool
    let canBegin: (Kind) -> Bool
    let onUpdate: (Update) -> Void
    /// D25: the first finger is down — its point in this view, or nil when it is off the canvas.
    let onTouchDown: (CGPoint?) -> Void
    /// §13.1: the touch sequence is a manipulation, not a tap — a move, pinch or rotate began, or
    /// the first finger travelled `TouchTracker.tapTravel` from finger-down. Once per sequence.
    let onManipulation: () -> Void
    /// Every finger is up — the touch sequence is over.
    let onAllUp: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> HostView {
        let view = HostView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.coordinator = context.coordinator
        context.coordinator.view = view
        context.coordinator.source = self
        return view
    }

    func updateUIView(_ view: HostView, context: Context) {
        context.coordinator.source = self
    }

    final class HostView: UIView {
        weak var coordinator: Coordinator?

        override func willMove(toWindow newWindow: UIWindow?) {
            super.willMove(toWindow: newWindow)
            coordinator?.detach()
            if let newWindow { coordinator?.attach(to: newWindow) }
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var view: UIView?
        var source: CanvasManipulation?
        private lazy var pan: UIPanGestureRecognizer = {
            let recognizer = UIPanGestureRecognizer(target: self, action: #selector(handlePan))
            recognizer.maximumNumberOfTouches = 2
            return recognizer
        }()
        private lazy var pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch))
        private lazy var rotation = UIRotationGestureRecognizer(target: self, action: #selector(handleRotation))
        private lazy var tracker = TouchTracker(
            onFirstDown: { [weak self] touch in self?.firstDown(touch) },
            onTravelled: { [weak self] in self?.markManipulation() },
            onAllUp: { [weak self] in self?.source?.onAllUp() }
        )
        /// §13.1: the current sequence is already marked.
        private var marked = false

        private func markManipulation() {
            guard !marked else { return }
            marked = true
            source?.onManipulation()
        }

        /// D25: reports the first finger-down before any recognizer begins.
        private func firstDown(_ touch: UITouch) {
            marked = false
            guard let view, let source else { return }
            let point = touch.location(in: view)
            source.onTouchDown(source.accepts(point) ? point : nil)
        }

        private var recognizers: [UIGestureRecognizer] { [pan, pinch, rotation, tracker] }

        func attach(to window: UIWindow) {
            for recognizer in recognizers {
                recognizer.cancelsTouchesInView = false
                recognizer.delaysTouchesEnded = false
                recognizer.delegate = self
                window.addGestureRecognizer(recognizer)
            }
        }

        func detach() {
            for recognizer in recognizers { recognizer.view?.removeGestureRecognizer(recognizer) }
        }

        private func kind(of recognizer: UIGestureRecognizer) -> Kind? {
            if recognizer === pan { return .move }
            if recognizer === pinch { return .pinch }
            if recognizer === rotation { return .rotate }
            return nil
        }

        private func phase(_ state: UIGestureRecognizer.State) -> Phase? {
            switch state {
            case .began: return .began
            case .changed: return .changed
            case .ended, .cancelled, .failed: return .ended
            default: return nil
            }
        }

        @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let phase = phase(recognizer.state) else { return }
            if phase == .began { markManipulation() }
            let moved = recognizer.translation(in: view)
            source?.onUpdate(.init(phase: phase, kind: .move,
                                   translation: CGSize(width: moved.x, height: moved.y),
                                   location: recognizer.location(in: view),
                                   touches: recognizer.numberOfTouches,
                                   cancelled: recognizer.state == .cancelled || recognizer.state == .failed))
        }

        @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            guard let phase = phase(recognizer.state) else { return }
            if phase == .began { markManipulation() }
            source?.onUpdate(.init(phase: phase, kind: .pinch, scale: recognizer.scale))
        }

        @objc private func handleRotation(_ recognizer: UIRotationGestureRecognizer) {
            guard let phase = phase(recognizer.state) else { return }
            if phase == .began { markManipulation() }
            source?.onUpdate(.init(phase: phase, kind: .rotate, rotation: Double(recognizer.rotation)))
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            if recognizer === tracker { return true }
            guard let view, let source else { return false }
            return source.accepts(touch.location(in: view))
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let kind = kind(of: recognizer) else { return true }
            return source?.canBegin(kind) ?? false
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            !(recognizer === pan && Self.isScrollPan(other))
        }

        /// A scroll view's pan (the rails') waits for the move to fail, so a drag that moves an object
        /// never scrolls anything; the canvas itself has no scroll (§11, D24).
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            recognizer === pan && Self.isScrollPan(other)
        }

        private static func isScrollPan(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let scroll = recognizer.view as? UIScrollView else { return false }
            return recognizer === scroll.panGestureRecognizer
        }
    }

    /// Recognizes nothing: it watches every touch so the bridge knows when the first finger lands
    /// (D25) and when the last finger lifts.
    final class TouchTracker: UIGestureRecognizer {
        /// §13.1 FLAGGED LITERAL — activities-editor §13: a first finger that travels this far from
        /// finger-down makes the sequence a manipulation, never a tap.
        static let tapTravel: CGFloat = 10

        private let onFirstDown: (UITouch) -> Void
        private let onTravelled: () -> Void
        private let onAllUp: () -> Void
        private var touching = 0
        /// §13.1: the first finger of the sequence and where it landed (window points).
        private weak var firstTouch: UITouch?
        private var firstPoint: CGPoint = .zero

        init(onFirstDown: @escaping (UITouch) -> Void, onTravelled: @escaping () -> Void,
             onAllUp: @escaping () -> Void) {
            self.onFirstDown = onFirstDown
            self.onTravelled = onTravelled
            self.onAllUp = onAllUp
            super.init(target: nil, action: nil)
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if touching == 0, let first = touches.first {
                firstTouch = first
                firstPoint = first.location(in: nil)
                onFirstDown(first)
            }
            touching += touches.count
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let firstTouch, touches.contains(firstTouch) else { return }
            let point = firstTouch.location(in: nil)
            if hypot(point.x - firstPoint.x, point.y - firstPoint.y) >= Self.tapTravel { onTravelled() }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { lift(touches) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { lift(touches) }

        private func lift(_ touches: Set<UITouch>) {
            touching = max(touching - touches.count, 0)
            guard touching == 0 else { return }
            onAllUp()
            state = .failed
        }

        override func reset() {
            super.reset()
            touching = 0
            firstTouch = nil
        }

        override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    }
}

// MARK: - §41.7 / §41.9: the canvas's scroll view (UIKit bridge)

/// Sits in C-091's content and steers the scroll view around it: one-finger scrolling, the touches
/// and the hold that stop the page, and the scroll that keeps the typed block above the keyboard. Draws nothing.
private struct CanvasScrollDriver: UIViewRepresentable {
    /// §41.7 (D29): two fingers never scroll the page.
    let oneFingerOnly: Bool
    /// §41.9: in highlighting, a hold starts a selection, so the page stops under that finger.
    let holdStopsScroll: Bool
    /// §41.7 (D29): whether a first finger landing here (points in the scroll view's window onto the
    /// page) belongs to something on the page, so the page stays still until every finger is up.
    let stopsScroll: (CGPoint) -> Bool
    /// The least content offset (points) that shows the typed line; nil = nothing to reveal.
    let revealOffset: CGFloat?

    func makeUIView(context: Context) -> DriverView { DriverView() }

    func updateUIView(_ view: DriverView, context: Context) {
        view.apply(oneFingerOnly: oneFingerOnly, holdStopsScroll: holdStopsScroll, stopsScroll: stopsScroll,
                   revealOffset: revealOffset)
    }

    static func dismantleUIView(_ view: DriverView, coordinator: ()) { view.release() }

    final class DriverView: UIView, UIGestureRecognizerDelegate {
        /// GAP — §41.9: no duration stated for the reveal; the keyboard's own 0.25 s.
        private static let revealDuration: TimeInterval = 0.25
        private weak var scroll: UIScrollView?
        private var oneFingerOnly = false
        private var holdStopsScroll = false
        private var stopsScroll: (CGPoint) -> Bool = { _ in false }
        private var revealOffset: CGFloat?
        /// The column was still too short to reach `revealOffset`: it grows with the keyboard's animation, so
        /// the reveal goes on as it does.
        private var isShortOfReveal = false
        private var contentGrowth: NSKeyValueObservation?
        /// `landed` stopped the page for the touches now down.
        private var stopped = false
        private lazy var hold: UILongPressGestureRecognizer = {
            let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(held))
            // Just before C-092's own 0.5 s hold, so the page is still when its selection starts.
            recognizer.minimumPressDuration = 0.45
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesEnded = false
            recognizer.delegate = self
            return recognizer
        }()
        private lazy var touches: CanvasManipulation.TouchTracker = {
            let recognizer = CanvasManipulation.TouchTracker(
                onFirstDown: { [weak self] touch in self?.landed(touch) },
                onTravelled: {},
                onAllUp: { [weak self] in self?.lifted() }
            )
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesEnded = false
            return recognizer
        }()

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return release() }
            var view = superview
            while let current = view, !(current is UIScrollView) { view = current.superview }
            guard let found = view as? UIScrollView, found !== scroll else { return }
            release()
            scroll = found
            found.addGestureRecognizer(hold)
            found.addGestureRecognizer(touches)
            contentGrowth = found.observe(\.contentSize) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    guard let self, self.isShortOfReveal else { return }
                    self.reveal()
                }
            }
            configure()
            reveal()
        }

        func apply(oneFingerOnly: Bool, holdStopsScroll: Bool, stopsScroll: @escaping (CGPoint) -> Bool,
                   revealOffset: CGFloat?) {
            self.oneFingerOnly = oneFingerOnly
            self.holdStopsScroll = holdStopsScroll
            self.stopsScroll = stopsScroll
            configure()
            guard revealOffset != self.revealOffset else { return }
            self.revealOffset = revealOffset
            if revealOffset == nil { isShortOfReveal = false }
            reveal()
        }

        func release() {
            scroll?.removeGestureRecognizer(hold)
            scroll?.removeGestureRecognizer(touches)
            scroll?.panGestureRecognizer.isEnabled = true
            contentGrowth = nil
            isShortOfReveal = false
            scroll = nil
            stopped = false
        }

        private func configure() {
            scroll?.panGestureRecognizer.maximumNumberOfTouches = oneFingerOnly ? 1 : Int.max
            hold.isEnabled = holdStopsScroll
        }

        /// Only ever scrolls further down, and never against a finger. Two turns after this pass: a bar, a
        /// keyboard or a new line also resizes the canvas's column, and C-091 answers by queueing a scroll back
        /// to where the page was — written before that one, this offset is undone. Set once inside a view
        /// animation, because the scroll view keeps a plain offset but not UIKit's animated one.
        private func reveal() {
            guard revealOffset != nil else { return }
            DispatchQueue.main.async {
                DispatchQueue.main.async { [weak self] in self?.scrollToReveal() }
            }
        }

        private func scrollToReveal() {
            guard let scroll, let least = revealOffset, !scroll.isTracking else { return }
            let limit = max(scroll.contentSize.height - scroll.bounds.height, 0)
            let target = min(least, limit)
            isShortOfReveal = limit < least
            guard target > scroll.contentOffset.y else { return }
            UIView.animate(withDuration: Self.revealDuration, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
                scroll.contentOffset.y = target
            }
        }

        private func landed(_ touch: UITouch) {
            guard let scroll else { return }
            let point = touch.location(in: scroll)
            let origin = scroll.bounds.origin
            if stopsScroll(CGPoint(x: point.x - origin.x, y: point.y - origin.y)) {
                scroll.panGestureRecognizer.isEnabled = false
                stopped = true
            }
        }

        /// Only what `landed` stopped, and never a page the canvas itself has locked.
        private func lifted() {
            guard stopped else { return }
            stopped = false
            scroll?.panGestureRecognizer.isEnabled = scroll?.isScrollEnabled ?? true
        }

        @objc private func held(_ recognizer: UILongPressGestureRecognizer) {
            switch recognizer.state {
            case .began: scroll?.panGestureRecognizer.isEnabled = false
            case .ended, .cancelled, .failed: scroll?.panGestureRecognizer.isEnabled = true
            default: break
            }
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// §36.2: hosts the container's player layer, filling its bounds (VideoDetailScreen's pattern).
private struct VideoLayerHost: UIViewRepresentable {
    let layer: CALayer

    func makeUIView(context: Context) -> LayerView { LayerView(layer: layer) }
    func updateUIView(_ uiView: LayerView, context: Context) {}

    final class LayerView: UIView {
        private let hosted: CALayer

        init(layer: CALayer) {
            hosted = layer
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            self.layer.addSublayer(layer)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            hosted.frame = bounds
            CATransaction.commit()
        }
    }
}
