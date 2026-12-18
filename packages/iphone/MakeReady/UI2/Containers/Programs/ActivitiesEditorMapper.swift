import SwiftUI
import UIKit

/// text-activity D17/D18/D33: the editor's pure mapping. A document and its media map become
/// `ActivitiesEditorScreen.State`; each screen edit becomes a patch on the document's raw JSON that
/// touches only the edited fields, so every field this build doesn't edit (or doesn't know) is saved
/// back unchanged (D11, D33).
enum ActivitiesEditorMapper {

    /// A new object's size in wu — the screen's §3 default.
    static let newObjectSize = 38.0
    /// The edit slot's width and centre x, in wu.
    static let slotWidth = 392.0
    static let slotCenterX = 220.0

    // MARK: - Document → State

    /// The screen's Idle state for `document`. The container sets the mode, the edited index and the
    /// save/load flags on top. D17: the highlight tool, the effects tool and the eyedropper are off.
    static func state(document: ActivityDocument, media: [String: MediaMapEntry], slides: [ContentActivity],
                      activeID: String, kind: String = "text",
                      lessonTitle: String? = nil, day: Int? = nil, date: Date? = nil,
                      catalogue: DesignCatalogue) -> ActivitiesEditorScreen.State {
        let objects = document.textObjects
        let raw = rawObjects(document)
        let background = document.background
        let image = background.image
        let actions = document.actions
        var highlights: [(id: String, object: Int, start: Int, end: Int)] = []
        for (index, object) in objects.enumerated() {
            for highlight in object.highlights {
                highlights.append((highlight.id, index, highlight.start, highlight.end))
            }
        }
        let ordered = slides.sorted { $0.position < $1.position }
        // bible-verse-picker D21: only a `bible` activity shows the highlight tool; its referenced scripture is locked (D11), its
        // reference is ordinary text (D34), and a legacy scripture without `reference` is ordinary text too (D23).
        var state = ActivitiesEditorScreen.State(
            editorMode: "idle",
            openTool: "",
            showsHighlightTool: kind == "bible",
            showsEffectsTool: false,
            showsEyedropper: false,
            slideIDs: ordered.map(\.id),
            slideLabels: ordered.map(\.title),
            slideImages: slideImages(slides, media: media, lessonTitle: lessonTitle, day: day, date: date, in: catalogue),
            activeID: activeID,
            objectTexts: objects.map(\.text),
            objectFonts: objects.map { fontKey($0.font) },
            objectColors: objects.map(\.color),
            objectWeights: objects.map { weightName($0.weight) },
            objectSizes: objects.map(\.size),
            objectAlignments: objects.map(\.alignment),
            objectListStyles: raw.indices.map { string(raw[$0], "listStyle") ?? "none" },
            objectStartNumbers: raw.indices.map { number(raw[$0], "startNumber").map { Int($0) } ?? 1 },
            objectXs: objects.map(\.transform.x),
            objectYs: objects.map(\.transform.y),
            objectScales: objects.map(\.transform.scale),
            objectRotations: objects.map(\.transform.rotation),
            objectWidths: objects.map(\.transform.width),
            objectHeights: [],
            editingIndex: -1,
            pageColorHex: background.color,
            pageImageURL: image.flatMap { media[$0.mediaId]?.url } ?? "",
            pageImageFocalX: image?.focal?.x ?? 0.5,
            pageImageFocalY: image?.focal?.y ?? 0.5,
            pageWashHex: background.wash?.color ?? "",
            pageWashOpacity: background.wash?.opacity ?? 0,
            verseTexts: [],
            firstVerse: 1,
            highlightIDs: highlights.map(\.id),
            highlightObjects: highlights.map(\.object),
            highlightStarts: highlights.map(\.start),
            highlightEnds: highlights.map(\.end),
            selectedHighlightID: "",
            actionIDs: actions.map(\.id),
            actionKinds: actions.map(\.kind.rawValue),
            actionLabels: actions.map(\.label),
            actionPlacements: actions.map(\.placement.rawValue),
            actionValues: actions.map { prefill($0).value },
            actionBodies: actions.map { prefill($0).body },
            centerGuide: false,
            deleteTargetShown: false,
            saving: false,
            saveFailed: false,
            loadFailed: false
        )
        state.objectIDs = objects.map(\.id)
        // line-art-editing D7, D20: the page's own drawings (a text page's entries; none on any other kind, D28).
        state.lineArt = LineArtMapper.items(for: document, in: catalogue)
        // text-themes D18: Theme leads the page bar on a canvas text page only.
        state.showsThemeTool = pageBarTools(kind: kind, isFlow: document.flow != nil).contains(.theme)
        // text-themes D19: a theme id, known or not, owns the placement — nothing moves, scales or is dragged to delete.
        state.placementLocked = kind == "text" && isThemedTextPage(document)
        // text-themes D20, D10: the page's theme id and the tier it is drawn at (none for an unknown id), never re-resolved;
        // the canvas draws the decorations and the tier's italic, case and line height (D13) from them.
        if kind == "text" && isThemedTextPage(document) {
            state.themeId = document.themeId
            state.themeTier = TextThemeEngine.drawTier(document, in: catalogue)
            // text-edit-in-place D5, D6: an empty box shows the theme's demo line; unthemed or unknown keeps C-092's own.
            state.placeholder = document.themeId.flatMap { TextTheme.named($0, in: catalogue)?.placeholder }
        }
        // D20: a canvas page sits at its stored anchor, as the player places it — no longer a hardcoded `.center`.
        if case .canvas(let canvas) = document.renderable { state.verticalAnchor = canvas.verticalAnchor == "top" ? .top : .center }
        // D35: text and bible activities pick the tool bar tone from the page background; recomputed on every state build.
        if kind == "poll" || kind == "write" || kind == "youtube" {
            state.toolbarTone = toolbarTone(forKind: kind, background: background, in: catalogue)
        }
        if kind == "text" || kind == "bible" {
            let themeId = kind == "text" && isThemedTextPage(document) ? document.themeId : nil
            state.toolbarTone = toolbarTone(for: background, themeId: themeId, in: catalogue)
        }
        if let flow = document.flow, let stack = BibleScripture.stack(of: document) {
            applyBlockStack(flow, stack: stack, limits: BibleFlowEditing.limits(of: document), to: &state)
        }
        // bible-themes D7, D10: the Bible page's resolved theme, and the bars narrow while any theme id is set.
        if kind == "bible" && document.flow != nil {
            state.showsThemeTool = true
            state.flowTheme = flowTheme(for: document, in: catalogue)
            state.bibleThemed = document.themeId != nil
        }
        // poll-activity D18: a poll is no canvas — the page area hosts the container's poll page.
        if kind == "poll" { state.canvasContent = "poll" }
        // write-activity D3/D15: a write is its own hosted page, never "poll" and never read-only.
        if kind == "write" { state.canvasContent = "write" }
        return state
    }

    /// line-art-editing D20: the drawings of the pages either side, for the swipe's incoming page.
    static func neighbourLineArt(previous: ActivityDocument?, next: ActivityDocument?,
                                 catalogue: DesignCatalogue) -> ActivitiesEditorScreen.State.NeighbourLineArt {
        .init(previous: previous.map { LineArtMapper.items(for: $0, in: catalogue) } ?? [],
              next: next.map { LineArtMapper.items(for: $0, in: catalogue) } ?? [])
    }

    /// bible-themes D7: the style the page draws at its verse count's tier — nil when unthemed or the id is not in this
    /// build's catalogue (the page then draws from its saved styles, without decorations).
    static func flowTheme(for document: ActivityDocument, in catalogue: DesignCatalogue) -> FlowThemeStyle? {
        guard let theme = BibleTheming.theme(of: document, in: catalogue), let flow = document.flow else { return nil }
        return BibleTier.style(theme, tier: BibleTier.of(verseCount: BibleTier.verseCount(in: flow)))
    }

    /// The page control bar's tools in order, before the container narrows them (the Actions tool is hidden today).
    /// text-themes D18: Theme comes first, and only on a `text` page drawn as a canvas — never on a flow page or
    /// another kind.
    static func pageBarTools(kind: String, isFlow: Bool) -> [ActivitiesEditorScreen.Tool] {
        // theme-artwork D8: Line art follows Background on a Bible page too (the screen puts Theme in front).
        if isFlow { return [.background, .lineArt, .add, .padding, .actions, .verticalAlignment] }
        // line-art-editing D12: Line art follows Background on a canvas text page.
        return kind == "text" ? [.theme, .background, .lineArt, .actions] : [.background, .actions]
    }

    /// activity-preview-edit D5, D7, D10, D20: a flow page — its blocks at the stack's frames (the vertical alignment already
    /// in them), the page's height, the values the control bar shows and whether the Add controls are open.
    private static func applyBlockStack(_ flow: FlowContent, stack: BibleScripture.StackLayout,
                                        limits: (canAddBlock: Bool, canAddVerse: Bool),
                                        to state: inout ActivitiesEditorScreen.State) {
        state.blockPage = true
        state.pageHeight = CGFloat(stack.height)
        state.pagePadding = CGFloat(flow.padding)
        state.pageVerticalAlignment = flow.verticalAlignment.rawValue
        state.canAddBlock = limits.canAddBlock
        state.canAddVerse = limits.canAddVerse
        state.blocks = zip(flow.blocks, stack.frames).map { block, frame in
            ActivitiesEditorScreen.State.Block(
                id: block.id, kind: block.kind.rawValue, role: block.role, text: block.text, font: fontKey(block.font), weight: block.weight,
                size: CGFloat(block.size), lineHeight: block.lineHeight.map { CGFloat($0) }, color: block.color,
                alignment: block.alignment, startNumber: block.startNumber ?? 1, verseNumbers: block.verseNumbers.rawValue,
                marks: canvasMarks(block.marks),
                highlights: block.highlights.map { .init(start: $0.start, end: $0.end, note: $0.noteMarkdown) },
                frame: CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height))
        }
    }

    /// activity-preview-edit D8, D9: the edit bar's command as a change to one block's keys; nil for a command that is not one
    /// (moving, deleting, highlighting, changing the passage) and for typing, which the model gates on its own.
    static func blockEdit(for command: ActivitiesEditorScreen.BlockCommand) -> BibleFlowEditing.BlockEdit? {
        switch command {
        case .face(let face): return .font(face)
        case .weight(let weight): return .weight(weight)
        case .size(let size): return .size(Double(size))
        case .lineHeight(let lineHeight): return .lineHeight(Double((lineHeight * 10).rounded() / 10))
        case .color(let hex): return .color(hex)
        case .alignment(let code): return .alignment(code)
        case .verseNumbers(let mode): return VerseNumbers(rawValue: mode).map { .verseNumbers($0) }
        case .spacerHeight(let height): return .spacerHeight(Double(height))
        case .text, .moveUp, .moveDown, .delete, .highlight, .changePassage, .highlightRange: return nil
        }
    }

    /// D35: dark icons on a light page. A solid colour's WCAG relative luminance, or a visible gradient's mean over its
    /// stops (the base and each blob colour), at or above 0.5 gives `.dark`; no background or an unreadable colour gives
    /// `.light`. A photo gives `.light` unless the page behind the controls is not the photo: a theme that shows it only
    /// in a window (Window) is toned from the page colour, and a wash at `opaqueWash` or more from the wash colour.
    static func toolbarTone(for background: ActivityBackground?, themeId: String? = nil,
                            in catalogue: DesignCatalogue) -> ToolbarTone {
        guard let background else { return .light }
        var colours = [background.color]
        if background.image != nil {
            if case .window? = themeId.flatMap({ TextTheme.named($0, in: catalogue) })?.background {
                colours = [background.color]
            } else if let wash = background.wash, wash.opacity >= opaqueWash {
                colours = [wash.color]
            } else {
                return .light
            }
        } else if let gradient = background.gradient, !gradient.hidden {
            colours = [gradient.base] + gradient.blobs.map(\.color)
        }
        let luminances = colours.compactMap(relativeLuminance)
        guard !luminances.isEmpty else { return .light }
        return luminances.reduce(0, +) / Double(luminances.count) >= 0.5 ? .dark : .light
    }

    /// D44: a poll, write or YouTube page draws its `background.color` as a flat ground, so the header and chips rail take the
    /// tone that contrasts with it (a page with no background reads as `.light`); every other kind keeps `toolbarTone(for:)`.
    static func toolbarTone(forKind kind: String, background: ActivityBackground?, in catalogue: DesignCatalogue) -> ToolbarTone {
        guard kind == "poll" || kind == "write" || kind == "youtube" else { return toolbarTone(for: background, in: catalogue) }
        guard let background else { return .light }
        return ActivityPageStyle.tone(onGround: background.color) == .dark ? .dark : .light
    }

    /// The wash opacity from which the wash, not the photo under it, is what the controls sit on.
    static let opaqueWash = 0.6

    /// WCAG relative luminance of `#RRGGBB` (an alpha pair after it is ignored); nil when unreadable.
    private static func relativeLuminance(_ hex: String) -> Double? {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6 || digits.count == 8, let value = UInt32(digits.prefix(6), radix: 16) else { return nil }
        func linear(_ shift: UInt32) -> Double {
            let channel = Double((value >> shift) & 0xFF) / 255
            return channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
    }

    /// D18: the document's font keys, passed to the screen as keys — it draws `display`, `sans`,
    /// `serif`, `mono` as Poppins, Inter, Source Serif 4 and Courier Prime. An unknown key is `sans`.
    static let fontKeys = ["display", "sans", "serif", "mono", "classic"]   // classic: bible-activity-defaults D5

    static func fontKey(_ key: String) -> String { fontKeys.contains(key) ? key : "sans" }

    /// 02 §3 weights 400 · 500 · 700 → the screen's `regular` · `medium` · `bold`.
    static func weightName(_ weight: Int) -> String {
        switch weight {
        case ..<450: return "regular"
        case ..<600: return "medium"
        default: return "bold"
        }
    }

    /// Whether the editor can open this document: a canvas or a flow page this build reads. Anything else (a newer
    /// schema, a malformed one) would lose fields it can't show, so the editor reports a load failure.
    static func isEditable(_ document: ActivityDocument) -> Bool {
        switch document.renderable {
        case .canvas, .flow: return true
        default: return false
        }
    }

    /// video-recorder D18: whether the editor shows this document read-only, for Replace video.
    static func isVideo(_ document: ActivityDocument) -> Bool {
        if case .video = document.renderable { return true }
        return false
    }

    /// poll-activity D18: whether the editor hosts this document as the poll page.
    static func isPoll(_ document: ActivityDocument) -> Bool {
        if case .poll = document.renderable { return true }
        return false
    }

    /// write-activity D3: whether the editor hosts this document as the write page.
    static func isWrite(_ document: ActivityDocument) -> Bool {
        if case .write = document.renderable { return true }
        return false
    }

    /// youtube-activity D10: whether the editor hosts this document as the YouTube page.
    static func isYouTube(_ document: ActivityDocument) -> Bool {
        if case .youtube = document.renderable { return true }
        return false
    }

    // MARK: - D16: untouched


    // MARK: - D33: edits → document patches

    /// One object edit, written into that object's raw JSON field by field.
    /// text-themes: on a themed page each style the edit carries is added to the object's `themeOverrides` (D7, D11),
    /// placement edits are ignored (D19), and a text change or a font, weight, size or alignment edit re-resolves the page
    /// (D12; the overrides stay pinned, so only placement moves) — for an unknown id that is a no-op. A colour edit
    /// changes no height and leaves placement as stored.
    static func apply(_ edit: ActivitiesEditorScreen.ObjectEdit, to doc: ActivityDocument,
                      in catalogue: DesignCatalogue) -> ActivityDocument {
        guard rawObjects(doc).indices.contains(edit.index) else { return doc }
        let base: [JSONPathComponent] = ["content", "objects", .index(edit.index)]
        let themed = isThemedTextPage(doc)
        let overrides = themed ? overrideKeys(for: edit) : []
        let updated = doc.updating { raw in
            if let text = edit.text { raw[path: base + ["text"]] = .string(text) }
            if let font = edit.font { raw[path: base + ["font"]] = .string(font) }
            if let weight = edit.weight { raw[path: base + ["weight"]] = .number(Double(weight)) }
            if let size = edit.size { raw[path: base + ["size"]] = .number(Double(size)) }
            if let color = edit.color { raw[path: base + ["color"]] = .string(color) }
            if let alignment = edit.alignment { raw[path: base + ["alignment"]] = .string(alignment) }
            if !overrides.isEmpty {
                let listed = doc.textObjects.indices.contains(edit.index) ? doc.textObjects[edit.index].themeOverrides : []
                raw[path: base + ["themeOverrides"]] = .array(listed.union(overrides).sorted().map { .string($0) })
            }
            guard !themed else { return }
            if let width = edit.width { raw[path: base + ["transform", "width"]] = .number(Double(width)) }
            if let transform = edit.transform {
                raw[path: base + ["transform", "x"]] = .number(Double(transform.x))
                raw[path: base + ["transform", "y"]] = .number(Double(transform.y))
                raw[path: base + ["transform", "scale"]] = .number(Double(transform.scale))
                raw[path: base + ["transform", "rotation"]] = .number(Double(transform.rotation))
            }
        }
        return themed && (edit.text != nil || !overrides.subtracting(["color"]).isEmpty)
            ? TextThemeDocument.reresolve(updated, in: catalogue) : updated
    }

    /// text-themes D11: the `themeOverrides` keys a style edit names — one per style field it carries. Text, width and
    /// transform name none.
    static func overrideKeys(for edit: ActivitiesEditorScreen.ObjectEdit) -> Set<String> {
        var keys: Set<String> = []
        if edit.font != nil { keys.insert("font") }
        if edit.weight != nil { keys.insert("weight") }
        if edit.size != nil { keys.insert("size") }
        if edit.color != nil { keys.insert("color") }
        if edit.alignment != nil { keys.insert("alignment") }
        return keys
    }

    /// text-themes D19: a text page carrying a theme id, known to this build or not — its placement belongs to the theme.
    static func isThemedTextPage(_ doc: ActivityDocument) -> Bool {
        doc.themeId != nil && TextThemeDocument.isTextCanvas(doc)
    }

    /// text-edit-in-place D8: a themed text page's only object is kept when an edit leaves it empty, so the theme's box
    /// keeps its style and placeholder across saves and reloads. An empty object beside another, or on an unthemed page
    /// (text-activity-v2's new-object drop), still goes.
    static func keepsEmptyObject(_ doc: ActivityDocument) -> Bool {
        isThemedTextPage(doc) && rawObjects(doc).count == 1
    }

    /// A tap on the empty canvas: a new, empty object at the tap's height, appended last (on top).
    /// Its colour contrasts with the page so the leader sees what they type.
    /// text-themes D19: on a themed page the new object is re-resolved into the zone's stack instead (an unknown id
    /// leaves it at the tap, as here).
    static func appendObject(to doc: ActivityDocument, centerY: Double,
                             in catalogue: DesignCatalogue) -> (document: ActivityDocument, index: Int) {
        let objects = rawObjects(doc)
        let object: JSONValue = .object([
            "id": .string("o" + UUID().uuidString.prefix(8).lowercased()),
            "role": .string("body"),
            "text": .string(""),
            "font": .string("sans"),
            "weight": .number(700),
            "size": .number(newObjectSize),
            "lineHeight": .number(1.25),
            "color": .string(isLight(doc.background.color) ? "#000000" : "#FFFFFF"),
            "alignment": .string("center"),
            "transform": .object([
                "x": .number(slotCenterX), "y": .number(centerY), "width": .number(slotWidth),
                "scale": .number(1), "rotation": .number(0)
            ]),
            "marks": .array([]),
            "highlights": .array([])
        ])
        let updated = doc.updating { $0[path: ["content", "objects"]] = .array(objects + [object]) }
        return (isThemedTextPage(updated) ? TextThemeDocument.reresolve(updated, in: catalogue) : updated, objects.count)
    }

    /// Removes one object (a new object Done leaves empty).
    static func removeObject(at index: Int, from doc: ActivityDocument) -> ActivityDocument {
        var objects = rawObjects(doc)
        guard objects.indices.contains(index) else { return doc }
        objects.remove(at: index)
        return doc.updating { $0[path: ["content", "objects"]] = .array(objects) }
    }

    /// The text of one object, read from the document.
    static func text(at index: Int, in doc: ActivityDocument) -> String? {
        let objects = rawObjects(doc)
        guard objects.indices.contains(index) else { return nil }
        return string(objects[index], "text")
    }

    // MARK: - text-activity-v2 round 6: the chips' screenshots

    /// The editor's chips, as the program-home rail sees them: each activity in lesson order as a summary.
    static func slideSummaries(_ slides: [ContentActivity]) -> [ActivitySummary] {
        slides.sorted { $0.position < $1.position }.map {
            ActivitySummary(id: $0.id, activityKey: $0.activityKey, position: $0.position, kind: $0.kind,
                            title: $0.title, document: $0.document, responseCount: $0.responseCount,
                            youtube: $0.youtube)
        }
    }

    /// Each chip's screenshot URL, parallel to the chips ("" = none): the rendered thumbnail for a canvas
    /// kind, the poster for a video, the still for YouTube — the program-home rail's own rule.
    static func slideImages(_ slides: [ContentActivity], media: [String: MediaMapEntry],
                            lessonTitle: String? = nil, day: Int? = nil, date: Date? = nil,
                            in catalogue: DesignCatalogue) -> [String] {
        slideSummaries(slides).map {
            StudyProgramHomeMapper.slideImage($0, media: media, lessonTitle: lessonTitle, day: day, date: date, in: catalogue)
        }
    }

    // MARK: - video-recorder D18: videos on their way to the lesson

    /// A new video activity the upload queue has yet to create, as the editor lists it.
    struct PendingVideoActivity: Equatable {
        /// `local:` + the queue item's id.
        let id: String
        let title: String
        let statusText: String
        /// The local poster frame; nil until the export has written one.
        let posterURL: URL?
    }

    /// The videos being attached to `versionId` as new activities: queued ones oldest first, then those still
    /// being saved. One whose activity already exists (`attachedVideoIds`) is not pending.
    static func pendingVideoActivities(queued: [VideoQueueItem], saving: [VideoSavingItem] = [], versionId: String,
                                       attachedVideoIds: Set<String> = []) -> [PendingVideoActivity] {
        pendingAttaches(queued: queued, saving: saving)
            .filter { $0.attach.versionId == versionId && $0.attach.activityId == nil }
            .filter { pending in pending.serverId.map { !attachedVideoIds.contains($0) } ?? true }
            .map(\.row)
    }

    /// The video on its way to replace `activityId`'s; the newest when there are several.
    static func pendingReplacement(queued: [VideoQueueItem], saving: [VideoSavingItem] = [], versionId: String,
                                   activityId: String) -> PendingVideoActivity? {
        pendingAttaches(queued: queued, saving: saving)
            .last { $0.attach.versionId == versionId && $0.attach.activityId == activityId }?.row
    }

    private struct PendingAttach {
        let attach: VideoAttach
        let serverId: String?
        let row: PendingVideoActivity
    }

    /// Every attach job still to run; a video being saved counts until the queue holds it.
    private static func pendingAttaches(queued: [VideoQueueItem], saving: [VideoSavingItem]) -> [PendingAttach] {
        func row(_ localId: String, _ title: String, _ poster: URL?) -> PendingVideoActivity {
            PendingVideoActivity(id: LibraryVideoDeletion.localPrefix + localId, title: title, statusText: "Uploading…", posterURL: poster)
        }
        let queuedIds = Set(queued.map(\.localId))
        return queued.compactMap { item in
            guard let attach = item.attach, [.queued, .uploading, .creating].contains(item.stage) else { return nil }
            return PendingAttach(attach: attach, serverId: item.serverId, row: row(item.localId, item.title, item.posterURL))
        } + saving.compactMap { item in
            guard let attach = item.attach, !queuedIds.contains(item.localId) else { return nil }
            return PendingAttach(attach: attach, serverId: nil, row: row(item.localId, item.title, nil))
        }
    }

    /// `state` with the pending videos' chips after the activities'.
    static func withPendingVideos(_ state: ActivitiesEditorScreen.State, _ pending: [PendingVideoActivity]) -> ActivitiesEditorScreen.State {
        var state = state
        state.slideIDs += pending.map(\.id)
        state.slideLabels += pending.map { "\($0.title), \($0.statusText)" }
        state.slideImages += pending.map { $0.posterURL?.absoluteString ?? "" }
        return state
    }

    /// video-activity-basics D1: a video page's still ("" = none) — the video's own `posterUrl`, else the poster
    /// media's `posterUrl`, else its `url` when that entry is an image. An empty string is missing.
    static func videoStillURL(_ video: VideoContent, media: [String: MediaMapEntry]) -> String {
        func present(_ value: String?) -> String? { value.flatMap { $0.isEmpty ? nil : $0 } }
        if let still = present(media[video.videoId]?.posterUrl) { return still }
        guard let poster = video.posterMediaId.flatMap({ media[$0] }) else { return "" }
        if let still = present(poster.posterUrl) { return still }
        return poster.kind == "image" ? (present(poster.url) ?? "") : ""
    }

    /// A video activity's `content.videoId`.
    static func videoId(of activity: ContentActivity) -> String? {
        if case .video(let video) = activity.document.renderable { return video.videoId }
        return nil
    }

    // MARK: - text-activity-v2: the Background rail's state (D13, D14, D22)

    /// The Background rail's fields on top of `state()`: the selected option, the gradient (hidden
    /// flag included, so the canvas draws exactly the visible one), the 12 palettes (darkest first).
    static func withBackgroundRail(_ state: ActivitiesEditorScreen.State,
                                   document: ActivityDocument) -> ActivitiesEditorScreen.State {
        var state = state
        switch backgroundOption(of: document) {
        case .gradient: state.backgroundOption = "gradient"
        case .colour: state.backgroundOption = "colour"
        case .image: state.backgroundOption = "image"
        }
        state.gradient = document.background.gradient.map { gradient in
            .init(base: gradient.base, hidden: gradient.hidden,
                  blobs: gradient.blobs.map { .init(x: $0.x, y: $0.y, r: $0.r, color: $0.color) })
        }
        state.palettes = ActivityBackgroundPalettes.all.map { palette in
            let base = ActivityBackgroundPalettes.darkest(palette)
            return [base] + palette.filter { $0 != base }
        }
        return state
    }

    /// The Image rail's canvas drag: the focal point, kept only when an image is set (0–1, clamped).
    static func settingFocal(x: Double, y: Double, in doc: ActivityDocument) -> ActivityDocument {
        guard doc.background.image != nil else { return doc }
        return doc.updating {
            $0[path: ["background", "image", "focal"]] = .object(["x": .number(min(max(x, 0), 1)),
                                                                   "y": .number(min(max(y, 0), 1))])
        }
    }

    /// The Image rail's wash: colour + opacity over an image; an empty colour removes it.
    static func settingWash(color: String, opacity: Double, in doc: ActivityDocument) -> ActivityDocument {
        guard doc.background.image != nil else { return doc }
        return doc.updating { raw in
            if color.isEmpty {
                raw[path: ["background", "wash"]] = nil
            } else {
                raw[path: ["background", "wash"]] = .object(["color": .string(color), "opacity": .number(min(max(opacity, 0), 1))])
            }
        }
    }

    // MARK: - text-activity-v2: Cancel and the Actions rail (D19)

    /// The document with object `index` replaced by `object` (raw JSON, unknown fields included).
    static func replacingObject(at index: Int, with object: JSONValue, in doc: ActivityDocument) -> ActivityDocument {
        doc.updating { raw in
            var objects = rawObjects(doc)
            guard objects.indices.contains(index) else { return }
            objects[index] = object
            raw[path: ["content", "objects"]] = .array(objects)
        }
    }

    /// D19: an action still without a label when its rail closes is dropped; every other action stays as it is.
    static func droppingUnlabelledActions(in doc: ActivityDocument) -> ActivityDocument {
        let actions = rawActions(doc)
        let kept = actions.filter { !(string($0, "label") ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard kept.count != actions.count else { return doc }
        return doc.updating { $0[path: ["actions"]] = .array(kept) }
    }

    // MARK: - text-activity-v2: the Background rail's gradient operations (D13, D14, D17, D18)

    /// The Background rail's three options.
    enum BackgroundOption: Equatable {
        case gradient, colour, image
    }

    /// D14: an image → Image; no gradient, or a hidden one → Colour; otherwise Gradient.
    static func backgroundOption(of doc: ActivityDocument) -> BackgroundOption {
        let background = doc.background
        if background.image != nil { return .image }
        guard let gradient = background.gradient, !gradient.hidden else { return .colour }
        return .gradient
    }

    /// D13: the colours a stored gradient was made from — its base, then its distinct blob colours in order.
    static func paletteColours(of gradient: ActivityBackground.Gradient) -> [String] {
        var colours = [gradient.base]
        for blob in gradient.blobs where !colours.contains(blob.color) { colours.append(blob.color) }
        return colours
    }

    /// Gradient: removes the image and wash (D18); shows the stored gradient with `color = base` (D17),
    /// or generates one from a random palette when the document has none (D14).
    static func showingGradient<R: RandomNumberGenerator>(in doc: ActivityDocument, rng: inout R) -> ActivityDocument {
        var gradient = doc.background.gradient
            ?? ActivityBackgroundGenerator.make(palette: ActivityBackgroundGenerator.randomPalette(rng: &rng), rng: &rng)
        gradient.hidden = false
        return writing(gradient, removingImage: true, to: doc)
    }

    /// Colour: `color` = the pick, a stored gradient is kept but hidden (D14), the image and wash go (D18).
    static func choosingColour(_ hex: String, in doc: ActivityDocument) -> ActivityDocument {
        doc.updating { raw in
            raw[path: ["background", "color"]] = .string(hex)
            if raw[path: ["background", "gradient"]] != nil {
                raw[path: ["background", "gradient", "hidden"]] = .bool(true)
            }
            raw[path: ["background", "image"]] = nil
            raw[path: ["background", "wash"]] = nil
        }
    }

    /// Shuffle: a new layout from the stored gradient's own colours (D13); shows it.
    static func shuffling<R: RandomNumberGenerator>(in doc: ActivityDocument, rng: inout R) -> ActivityDocument {
        guard let current = doc.background.gradient else { return showingGradient(in: doc, rng: &rng) }
        let gradient = ActivityBackgroundGenerator.make(palette: paletteColours(of: current), rng: &rng)
        return writing(gradient, removingImage: false, to: doc)
    }

    /// A palette chip: a new gradient from that palette (D13); shows it.
    static func choosingPalette<R: RandomNumberGenerator>(_ palette: [String], in doc: ActivityDocument, rng: inout R) -> ActivityDocument {
        writing(ActivityBackgroundGenerator.make(palette: palette, rng: &rng), removingImage: false, to: doc)
    }

    /// Writes a visible gradient and `color = base`, keeping every unknown key inside the stored gradient.
    private static func writing(_ gradient: ActivityBackground.Gradient, removingImage: Bool, to doc: ActivityDocument) -> ActivityDocument {
        doc.updating { raw in
            raw[path: ["background", "color"]] = .string(gradient.base)
            if case .object(var stored) = raw[path: ["background", "gradient"]] ?? .null,
               case .object(let fresh) = gradient.jsonValue {
                for (key, value) in fresh { stored[key] = value }
                stored["hidden"] = nil
                raw[path: ["background", "gradient"]] = .object(stored)
            } else {
                raw[path: ["background", "gradient"]] = gradient.jsonValue
            }
            if removingImage {
                raw[path: ["background", "image"]] = nil
                raw[path: ["background", "wash"]] = nil
            }
        }
    }

    /// D40: the picked image becomes the page's background image, keeping a focal point already set.
    static func settingBackgroundImage(mediaId: String, in doc: ActivityDocument) -> ActivityDocument {
        doc.updating { raw in
            raw[path: ["background", "image", "mediaId"]] = .string(mediaId)
            if raw[path: ["background", "image", "focal"]] == nil {
                raw[path: ["background", "image", "focal"]] = .object(["x": .number(0.5), "y": .number(0.5)])
            }
        }
    }

    /// The Actions sheet's list replaces the actions this build draws, in the sheet's order, each kept
    /// over its own raw JSON (unknown fields stay); actions of a kind this build can't draw follow.
    static func applyActions(_ actions: [ActivitiesEditorScreen.PageAction], to doc: ActivityDocument) -> ActivityDocument {
        let existing = rawActions(doc)
        let knownKinds = Set(ActivitiesEditorScreen.PageAction.Kind.allCases.map(\.rawValue))
        let unknown = existing.filter { string($0, "kind").map { !knownKinds.contains($0) } ?? true }
        let edited: [JSONValue] = actions.map { action in
            var value = existing.first { string($0, "id") == action.id } ?? .object([:])
            value[path: ["id"]] = .string(action.id)
            value[path: ["kind"]] = .string(action.kind.rawValue)
            value[path: ["label"]] = .string(action.label)
            value[path: ["placement"]] = .string(action.placement.rawValue)
            // The server requires `payload` on every action, Next lesson's included.
            if case .object? = value[path: ["payload"]] {} else { value[path: ["payload"]] = .object([:]) }
            switch action.kind {
            case .addToPrayerList:
                value[path: ["payload", "title"]] = .string(action.value)
                value[path: ["payload", "body"]] = .string(action.body)
            case .write:
                value[path: ["payload", "prompt"]] = .string(action.value)
            case .openUrl:
                value[path: ["payload", "url"]] = .string(action.value)
            case .nextLesson:
                break
            }
            return value
        }
        return doc.updating { $0[path: ["actions"]] = .array(edited + unknown) }
    }

    /// `#RRGGBB` of a colour the screen hands back (the leader's data; its swatches are hex presets).
    static func hex(_ color: Color) -> String {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let channel = { (value: CGFloat) in Int((min(max(value, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", channel(red), channel(green), channel(blue))
    }

    /// D27, D29: what Preview draws for each text object, as the player does — its label, effect and marks.
    static func withTextObjectPresentation(_ state: ActivitiesEditorScreen.State,
                                           document: ActivityDocument) -> ActivitiesEditorScreen.State {
        var state = state
        let raw = rawObjects(document)
        func string(_ index: Int, _ key: String) -> String {
            if raw.indices.contains(index), case .string(let value)? = raw[index][path: [.key(key)]] { return value }
            return "none"
        }
        let objects = document.textObjects
        state.objectLabels = objects.indices.map { string($0, "label") }
        state.objectEffects = objects.indices.map { string($0, "effect") }
        state.objectMarks = objects.map { canvasMarks($0.marks) }
        return state
    }

    /// The marks C-092 draws; one of a kind it doesn't know draws nothing.
    private static func canvasMarks(_ marks: [TextObject.Mark]) -> [CanvasTextObject.Mark] {
        marks.compactMap { mark in
            switch mark.kind {
            case "bold": return .init(start: mark.start, end: mark.end, kind: .bold)
            case "italic": return .init(start: mark.start, end: mark.end, kind: .italic)
            case "link": return .init(start: mark.start, end: mark.end, kind: .link(href: mark.href ?? ""))
            default: return nil
            }
        }
    }

    // MARK: - Internals

    static func rawObjects(_ doc: ActivityDocument) -> [JSONValue] {
        if case .array(let items)? = doc.raw[path: ["content", "objects"]] { return items }
        return []
    }

    private static func rawActions(_ doc: ActivityDocument) -> [JSONValue] {
        if case .array(let items)? = doc.raw[path: ["actions"]] { return items }
        return []
    }

    private static func string(_ value: JSONValue, _ key: String) -> String? {
        if case .string(let text)? = value[path: [.key(key)]] { return text }
        return nil
    }

    private static func number(_ value: JSONValue, _ key: String) -> Double? {
        if case .number(let number)? = value[path: [.key(key)]] { return number }
        return nil
    }

    /// The Actions sheet's prefill: the kind's first field and the prayer body (02 §7).
    private static func prefill(_ action: ActivityAction) -> (value: String, body: String) {
        let payload = action.payload ?? .null
        func field(_ key: String) -> String {
            if case .string(let text)? = payload[path: [.key(key)]] { return text }
            return ""
        }
        switch action.kind {
        case .addToPrayerList: return (field("title"), field("body"))
        case .write: return (field("prompt"), "")
        case .openUrl: return (field("url"), "")
        case .nextLesson: return ("", "")
        }
    }

    /// Whether a `#RRGGBB` page colour is light (relative luminance over one half).
    static func isLight(_ hex: String) -> Bool {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let rgb = UInt32(digits, radix: 16) else { return false }
        let red = Double((rgb >> 16) & 0xFF) / 255, green = Double((rgb >> 8) & 0xFF) / 255, blue = Double(rgb & 0xFF) / 255
        return 0.2126 * red + 0.7152 * green + 0.0722 * blue > 0.5
    }
}
