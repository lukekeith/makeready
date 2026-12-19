//
//  YoutubeEditorScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen youtube-editor in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: POST /api/youtube/metadata · the
//  lesson-activity create / update / read routes activities-editor §5 lists (§5 API-GAPs: a
//  YouTube Data API check that refuses unusable videos; no YouTube activity type yet).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI
import UIKit

/// YouTube editor — the Edit YouTube form pushed from `youtube-activity` (§6). Composed only of
/// §4's C-040, C-046, C-076, C-165, C-169 (with its C-168 cover) and C-170, plus the screen-local
/// texts §4 names (the "required" hint, the helper, the checking label, the Video found row).
/// Standalone: the screen is not minted from a collection (`identifiedFrom` is null), so no D7
/// template applies. Its header, label hint and focus / done-check wiring follow write-editor (§7).
///
/// §3: "The screen takes the state as a value … and never derives it: the container runs the
/// check." Every §3 state is reachable through `State` alone. Back, Done, the link edits and
/// Remove video leave the screen through `onBack` / `onDone` / `onLinkChange` / `onRemove`.
struct YoutubeEditorScreen: View {

    /// §3 `status: .empty | .checking | .unusable | .found(VideoPreview)` — decoded from its raw
    /// string; `.found`'s video is the `title` / `channel` / `duration` / `coverURL` fields.
    enum Status: String {
        case empty, checking, unusable, found
    }

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State {
        /// §3: which of the four states the container has put the screen in.
        var status: Status
        /// §5 `url` — the YouTube link in the field; "" shows C-046's placeholder (§3 `empty`).
        var link: String
        /// §5 `title` of the found video (`found` only). Wraps with no line limit (§3 content rules).
        var title: String
        /// §5 the channel (`found` only).
        var channel: String
        /// §5 `duration`, preformatted; "" drops " · duration" and the badge (§3 content rules).
        var duration: String
        /// §5 `coverImage`, by URL; "" or a URL the media cache has not resolved draws C-168's
        /// unresolved frame.
        var coverURL: String
        /// youtube-activity D7: the preformatted start-time line ("Starts at 1:30") under the
        /// channel line (`found` only); nil draws none.
        var startsAt: String? = nil
        /// youtube-activity D4: the can't-use notice's title (`unusable` only).
        var noticeTitle: String = "We couldn’t find that video"
        /// youtube-activity D4: the can't-use notice's message (`unusable` only).
        var noticeMessage: String = "Check the link is complete. Private videos, and videos whose owner has turned off embedding, can’t be used in a lesson."
        /// Owner 2026-12-14 (editor-cancel-save): the found video differs from the saved one — the header's
        /// trailing action reads "Save" instead of "Done" (`found` only).
        var changed: Bool = false
    }

    let state: State
    /// §2 "C-040 … pinned (it does not scroll)": false when the host pins `header(…)` above its own
    /// ScrollView (the write-editor / poll-editor precedent); true (the default) draws it in place, as every
    /// preview and capture does. Monday 13549079680: hosted unscrolled, a found video with the keyboard up
    /// overflowed the page and slid the header under the status bar.
    var showsHeader: Bool = true
    /// §3: "Back (C-040 leading) pops to `youtube-activity` without saving."
    var onBack: () -> Void = {}
    /// §3: "Done fires `onDone` only in ready; it saves the activity and returns to
    /// `youtube-activity`."
    var onDone: () -> Void = {}
    /// §3: "Typing or pasting in the field reports the text through `onLinkChange(String)`."
    var onLinkChange: (String) -> Void = { _ in }
    /// §3: "Remove video fires `onRemove`; the container clears the link and preview."
    var onRemove: () -> Void = {}
    /// Owner 2026-12-06: tapping the ready-state preview card fires `onPreviewTap`; the container
    /// opens the video in YouTube (the editor itself plays nothing).
    var onPreviewTap: () -> Void = {}
    /// Reports whether the link field has the keyboard, so a host that pins the header
    /// (`showsHeader: false`) shows the done check too, as write-editor does. Defaulted no-op.
    var onFocusChange: (Bool) -> Void = { _ in }

    // §3 UI-only rule: the field's local text, seeded from `State` and reported on every edit.
    @SwiftUI.State private var link: String
    // C-046 `Focus` look while its input is being edited; drives C-040's done check
    // (OQ-youtube-editor-002: follow write-editor).
    @SwiftUI.State private var linkFocused = false

    init(
        state: State,
        showsHeader: Bool = true,
        onBack: @escaping () -> Void = {},
        onDone: @escaping () -> Void = {},
        onLinkChange: @escaping (String) -> Void = { _ in },
        onRemove: @escaping () -> Void = {},
        onPreviewTap: @escaping () -> Void = {},
        onFocusChange: @escaping (Bool) -> Void = { _ in }
    ) {
        self.state = state
        self.showsHeader = showsHeader
        self.onBack = onBack
        self.onDone = onDone
        self.onLinkChange = onLinkChange
        self.onRemove = onRemove
        self.onPreviewTap = onPreviewTap
        self.onFocusChange = onFocusChange
        _link = SwiftUI.State(initialValue: state.link)
    }

    /// §3: Done is lit (`trailingEnabled: true`) only in ready.
    private static func isDoneEnabled(_ state: State) -> Bool { state.status == .found }

    var body: some View {
        // §2: top → bottom. The system status bar (§1 deviation 1) is the harness's, not drawn
        // here. The content lays out at full length (D22); the scroll under the pinned header is
        // the host's at run time.
        VStack(spacing: 0) {
            if showsHeader {
                Self.header(state: state, linkFocused: linkFocused, onBack: onBack, onDone: onDone)
            }

            // §2.3: inset `space-page-margin` left/right, 16 below the header, 24 under the last
            // item. The status area is `space-section-gap` (32) below the field, `space-row-gap`
            // (24) in ready (OQ-youtube-editor-003: follow the design).
            VStack(alignment: .leading,
                   spacing: state.status == .found ? Token.Space.rowGap : Token.Space.sectionGap) {
                linkField
                statusArea
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Token.Space.pageMargin)
            .padding(.top, Token.Space.pageMargin)
            .padding(.bottom, Token.Space.rowGap)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .background(Token.layoutBackground)                    // §2: page ground — color-layout-background
        .onChange(of: linkFocused) { _, focused in onFocusChange(focused) }
    }

    // MARK: - Header

    /// §2.2: C-040 `backAndLink`, "Edit YouTube", leading `back`, `rightButtons: []`, trailing
    /// "Done". While the field has the keyboard the check shows and Done is not tappable
    /// (OQ-youtube-editor-002); C-040's one `onDone` then only drops the keyboard. Shared with a host
    /// that pins it (`showsHeader: false`), which passes the focus `onFocusChange` reported.
    static func header(state: State, linkFocused: Bool, onBack: @escaping () -> Void,
                       onDone: @escaping () -> Void) -> some View {
        let doneEnabled = isDoneEnabled(state)
        // Owner 2026-12-14 (editor-cancel-save): Cancel replaces the back chevron (it leaves without saving, as back
        // did), and the trailing action reads "Done" until a found video differs from the saved one, then "Save".
        return PageHeader(
            style: .textButtons,
            title: headerTitle,
            showTitle: true,
            showsDone: linkFocused,
            rightButtons: [],
            trailingLabel: doneEnabled && state.changed ? saveLabel : doneLabel,
            trailingEnabled: doneEnabled && !linkFocused,
            onCancel: onBack,
            onDone: {
                if linkFocused { dismissKeyboard() } else if doneEnabled { onDone() }
            }
        )
        .ui2Element("C-040 PageHeader")
    }

    /// The done check's action: drops the keyboard; the input's own focus handler ends editing.
    private static func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    // MARK: - Field

    /// §2.3: C-046 `.text`, `layout: .default`, "YouTube link"; `warning: true` in cant-use only.
    /// The "required" hint is screen-local text on the label row, as write-editor draws it.
    private var linkField: some View {
        FieldGroup(
            label: Self.linkLabel,
            field: .text,
            style: linkFocused ? .focus : .default,
            layout: .default,
            text: link,
            placeholder: Self.linkPlaceholder,
            warning: state.status == .unusable,
            editing: TextInput.Editing(
                keyboard: .URL,
                textContentType: .URL,
                autocapitalization: .never,
                autocorrect: false,
                accessibilityName: Self.linkLabel
            ),
            onChange: { text in
                link = text
                onLinkChange(text)
            },
            onFocusChange: { linkFocused = $0 }
        )
        .overlay(alignment: .topTrailing) { labelHint }
        .ui2Element("C-046 FieldGroup")
    }

    /// §2.3 Label hint: "required", right-aligned on the label row, `type-body-sm` in
    /// `color-text-secondary`, in the label's line box so it shares its baseline.
    private var labelHint: some View {
        Text(Self.requiredHint)
            .designTextStyle(Token.TypeStyle.bodySm)
            .foregroundStyle(Token.textSecondary)
            .frame(height: Token.TypeStyle.bodySm.lineHeight ?? Token.TypeStyle.bodySm.size)
            .allowsHitTesting(false)
    }

    // MARK: - Status area (§2.3, one of four)

    @ViewBuilder
    private var statusArea: some View {
        switch state.status {
        case .empty:
            // §2.3 empty — helper: `type-body-sm`, `color-text-secondary`, wraps, full width.
            Text(Self.helperText)
                .designTextStyle(Token.TypeStyle.bodySm)
                .foregroundStyle(Token.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        case .checking:
            // §2.3 checking — row: C-076 `size: 16`, `color: color-text-primary`, then the label,
            // `space-element-gap` apart, vertically centred.
            HStack(spacing: Token.Space.elementGap) {
                ActivitySpinner(size: Self.spinnerSize, color: Token.textPrimary)
                    .ui2Element("C-076 ActivitySpinner")
                Text(Self.checkingText)
                    .designTextStyle(Token.TypeStyle.bodySm)
                    .foregroundStyle(Token.textSecondary)
            }
        case .unusable:
            // §2.3 cant-use — C-165 InlineNotice; its glyph, tone, gap and opacity are its own.
            InlineNotice(title: state.noticeTitle, message: state.noticeMessage)
                .ui2Element("C-165 InlineNotice")
        case .found:
            // §2.3 ready — stack, `space-row-gap` (24) between items.
            VStack(alignment: .leading, spacing: Token.Space.rowGap) {
                videoFoundRow
                // Owner 2026-12-06: the card is one tap target that opens the video in YouTube;
                // it dims to 0.6 while pressed (the C-080 pressed ruling), R-02 ephemeral.
                SwiftUI.Button(action: onPreviewTap) {
                    VideoPreviewCard(
                        cover: Self.cachedImage(state.coverURL),
                        title: state.title,
                        channel: state.channel,
                        duration: state.duration.isEmpty ? nil : state.duration,
                        startsAt: state.startsAt
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(PreviewPressedDim())
                .accessibilityHint(Text(Self.previewHint))
                .ui2Element("C-169 VideoPreviewCard")
                DestructiveOutlineButton(label: Self.removeLabel, glyph: .trash2, onTap: onRemove)
                    .ui2Element("C-170 DestructiveOutlineButton")
            }
        }
    }

    /// Owner 2026-12-06: VoiceOver hint on the tappable preview card.
    private static let previewHint = "Opens the video in YouTube"
    /// The pressed dim for the preview card — a ruling value multiplying the card's paint, not a
    /// colour token (C-080 OQ-C-080-001's 0.6).
    private static let previewPressedOpacity: Double = 0.6

    private struct PreviewPressedDim: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.opacity(configuration.isPressed ? YoutubeEditorScreen.previewPressedOpacity : 1)
        }
    }

    /// §2.3 ready 1: glyph `check-circle` 16 in `color-success`, `space-element-gap`, then
    /// "Video found" `type-body-sm` in `color-success` (§1 deviation 3).
    private var videoFoundRow: some View {
        HStack(spacing: Token.Space.elementGap) {
            Image(GlyphName.checkCircle.rawValue, bundle: .ui2Preview)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: Self.foundGlyphSize, height: Self.foundGlyphSize)
                .foregroundStyle(Token.success)
                .accessibilityHidden(true)
            Text(Self.foundText)
                .designTextStyle(Token.TypeStyle.bodySm)
                .foregroundStyle(Token.success)
        }
    }

    /// C-169 `cover: Image?` is resolved by the caller (R-19 / R-32). The screen reads it from the
    /// preview module's image cache — which the capture case seeds — and loads nothing.
    @MainActor
    private static func cachedImage(_ raw: String) -> Image? {
        guard !raw.isEmpty, let url = URL(string: raw),
              let image = Ui2ImageCache.shared.image(for: url) else { return nil }
        return Image(uiImage: image)
    }

    // MARK: - Sizes

    // §2.3 checking: C-076 `size: 16` — a prop value the spec names, not a token.
    private static let spinnerSize: CGFloat = 16
    // GAP — youtube-editor §2.3 ready 1: "glyph `check-circle` 16", no icon-size token.
    private static let foundGlyphSize: CGFloat = 16

    // MARK: - Copy (§2, §3)

    private static let headerTitle = "Edit YouTube"
    private static let doneLabel = "Done"
    private static let saveLabel = "Save"
    private static let linkLabel = "YouTube link"
    private static let requiredHint = "required"
    private static let linkPlaceholder = "Paste a youtube.com or youtu.be link"
    private static let helperText = "Paste a link to a public YouTube video. We’ll check it works and show a preview here."
    private static let checkingText = "Checking the video…"
    private static let foundText = "Video found"
    private static let removeLabel = "Remove video"
}

// MARK: - Sample data (the previews' props, single-sourced for the #Preview blocks)

extension YoutubeEditorScreen.State {
    // Sample content (§1 deviation 7): the link, title, channel and duration on the frozen frames;
    // the cover from the project's image catalog.
    private static let sampleLink = "https://youtu.be/GQI72THyO5I"
    private static let sampleTitle = "Book of Genesis Summary: A Complete Animated Overview (Part 1)"
    private static let sampleChannel = "BibleProject"
    private static let sampleDuration = "7:43"
    private static let sampleCoverURL = "http://localhost:5961/api/projects/makeready/images/genesis-creation-animals"

    /// §3 `empty` — field empty, helper below, Done dimmed.
    static let empty = Self(status: .empty, link: "", title: "", channel: "", duration: "", coverURL: "")
    /// §3 `checking` — the pasted link, spinner row, Done dimmed.
    static let checking = Self(status: .checking, link: sampleLink, title: "", channel: "", duration: "", coverURL: "")
    /// §3 `cant-use` — the link with the warning border, C-165 notice, Done dimmed.
    static let cantUse = Self(status: .unusable, link: sampleLink, title: "", channel: "", duration: "", coverURL: "")
    /// §3 `ready` — Video found, the preview card and Remove video, Done lit.
    static let ready = Self(
        status: .found, link: sampleLink, title: sampleTitle, channel: sampleChannel,
        duration: sampleDuration, coverURL: sampleCoverURL
    )
}

#Preview("empty") {
    YoutubeEditorScreen(state: .empty)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("checking") {
    YoutubeEditorScreen(state: .checking)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("cant-use") {
    YoutubeEditorScreen(state: .cantUse)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("ready") {
    YoutubeEditorScreen(state: .ready)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
