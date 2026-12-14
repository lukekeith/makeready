//
//  WriteEditorScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen write-editor in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: the lesson-activity create / update / read
//  routes activities-editor §5 lists (§5 API-GAP: no Write activity type or response store on
//  the server yet).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI
import UIKit

/// Write editor — the single-screen New / Edit write form pushed from the write activity on the
/// lesson canvas (`write-activity`, §6). Composed only of §4's C-040, C-165, C-046 and C-164.
/// Standalone: the screen is not minted from a collection (`identifiedFrom` is null), so no D7
/// template applies. Its header, label hints, focus / done-check wiring and locked handling follow
/// poll-editor (§7).
///
/// Every §3 state is reachable through `State` alone; the §3 interactions (type into a field,
/// flip the toggle, the Done rule) are screen-local UI state seeded from it. Back and Done leave
/// the screen through `onBack` / `onSave`.
struct WriteEditorScreen: View {

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State {
        /// §5 `title` as the form opens; "" shows C-046's placeholder (§3 `empty`).
        var title: String
        /// §5 `description` (optional) as the form opens; "" shows C-046's placeholder.
        var description: String
        /// §5 `required` — the "Response required" ToggleField.
        var required: Bool
        /// §5 read-only `responseCount`; §3 `locked` is `responseCount > 0`.
        var responseCount: Int
        /// §3 `typing`: the Title field has the keyboard (C-046 `Focus`, C-040 `showsDone`).
        var focused: Bool
        /// The saved write's `title` — §3: Done is lit only when "the form differs from the saved write".
        var savedTitle: String
        /// The saved write's `description`.
        var savedDescription: String
        /// The saved write's `required`.
        var savedRequired: Bool
    }

    /// What Done hands back (§5's writable fields).
    struct Write: Equatable {
        var title: String
        var description: String
        var required: Bool
    }

    let state: State
    /// The poll-editor precedent: false when the host pins C-040 above its own ScrollView; true
    /// (the default) draws it in place, as every preview and capture does.
    var showsHeader: Bool = true
    /// §3: "Back (C-040 leading) pops to `write-activity` without saving."
    var onBack: () -> Void = {}
    /// §3: "A tap writes the write activity and returns to `write-activity`."
    var onSave: (Write) -> Void = { _ in }
    /// §3: "The screen reports the flag through `onFocusChange(Bool)` (a defaulted no-op) so a host
    /// that pins the header shows the check too, as poll-editor does."
    var onFocusChange: (Bool) -> Void = { _ in }
    /// The poll-editor precedent: the form as it changes, with whether Done may save it — so a host
    /// that pins C-040 (`showsHeader: false`) can light and fire its Done. Defaulted no-op.
    var onFormChange: (Write, Bool) -> Void = { _, _ in }

    // §3 UI-only rules — the form's local values, seeded from `State`.
    @SwiftUI.State private var title: String
    @SwiftUI.State private var description: String
    @SwiftUI.State private var required: Bool
    // C-046 `Focus` look while its input is being edited (§3 `typing`).
    @SwiftUI.State private var titleFocused: Bool
    @SwiftUI.State private var descriptionFocused = false

    init(
        state: State,
        showsHeader: Bool = true,
        onBack: @escaping () -> Void = {},
        onSave: @escaping (Write) -> Void = { _ in },
        onFocusChange: @escaping (Bool) -> Void = { _ in },
        onFormChange: @escaping (Write, Bool) -> Void = { _, _ in }
    ) {
        self.state = state
        self.showsHeader = showsHeader
        self.onBack = onBack
        self.onSave = onSave
        self.onFocusChange = onFocusChange
        self.onFormChange = onFormChange
        _title = SwiftUI.State(initialValue: state.title)
        _description = SwiftUI.State(initialValue: state.description)
        _required = SwiftUI.State(initialValue: state.required)
        _titleFocused = SwiftUI.State(initialValue: state.focused && state.responseCount == 0)
    }

    /// §5: "`locked` is `responseCount > 0`."
    private var locked: Bool { state.responseCount > 0 }

    /// §3: "While Title or Description has the keyboard, C-040 shows its done check."
    private var anyFocused: Bool { titleFocused || descriptionFocused }

    /// The check's action: drops the keyboard; each input's own focus handler then ends its editing.
    static func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    var body: some View {
        // §2: top → bottom. The system status bar and keyboard (§1 deviation 1) are the harness's /
        // the system's, not drawn here. The content lays out at full length (D22); the scroll and
        // the pinned header are the host's at run time.
        VStack(spacing: 0) {
            if showsHeader {
                Self.header(locked: locked, onBack: onBack, showsDone: anyFocused,
                            onDone: Self.dismissKeyboard, doneEnabled: doneEnabled,
                            onSave: { onSave(write) })
            }

            // §2.3: inset `space-page-margin` left/right and 16 below the header; groups
            // `space-section-gap` apart; `space-row-gap` (24) under the last item.
            VStack(alignment: .leading, spacing: Token.Space.sectionGap) {
                if locked { lockedNotice }
                fields
                // §2.3: C-164 ToggleField "Response required" — its 16pt vertical padding is its own.
                // §8: `space-section-gap` below the fields in every state.
                ToggleField(
                    title: Self.requiredTitle,
                    helper: Self.requiredHelper,
                    on: required,
                    enabled: !locked,
                    onChange: { required = $0 }
                )
                .ui2Element("C-164 ToggleField")
            }
            .padding(.horizontal, Token.Space.pageMargin)
            .padding(.top, Token.Space.pageMargin)
            .padding(.bottom, Token.Space.rowGap)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .background(Token.layoutBackground)                    // §2: page ground — color-layout-background
        .onChange(of: anyFocused) { _, focused in onFocusChange(focused) }
        .onChange(of: write) { _, current in onFormChange(current, doneEnabled) }
    }

    /// §2.2: C-040 `backAndLink`, title "Edit write", leading `back`, `rightButtons: []`, trailing
    /// "Done" — shared with a host that pins it (`showsHeader: false`). While a field has the
    /// keyboard the check shows and pushes Done left, dimmed; C-040's one `onDone` serves both
    /// (owner 2026-11-21), so a tap then only drops the keyboard; with the keyboard down it saves.
    ///
    /// §3 `locked`: "Done is hidden." C-040's `backAndLink` always draws its trailing label, so the
    /// locked header is C-040 `default` with `showIcons: false` — the same bar with no trailing control.
    @ViewBuilder
    static func header(locked: Bool, onBack: @escaping () -> Void, showsDone: Bool = false,
                       onDone: @escaping () -> Void = {}, doneEnabled: Bool = false,
                       onSave: @escaping () -> Void = {}) -> some View {
        if locked {
            PageHeader(
                style: .default,
                title: headerTitle,
                showTitle: true,
                showIcons: false,
                leadingGlyph: .back,
                rightButtons: [],
                onLeading: onBack
            )
            .ui2Element("C-040 PageHeader")
        } else {
            // Owner 2026-12-14 (editor-cancel-save): Cancel replaces the back chevron (it leaves without saving, as
            // back did), and the trailing action reads "Done" until the form has changes it can save, then "Save".
            PageHeader(
                style: .textButtons,
                title: headerTitle,
                showTitle: true,
                showsDone: showsDone,
                rightButtons: [],
                trailingLabel: doneEnabled ? saveLabel : doneLabel,
                trailingEnabled: doneEnabled && !showsDone,
                onCancel: onBack,
                onDone: {
                    if showsDone { onDone() } else if doneEnabled { onSave() }
                }
            )
            .ui2Element("C-040 PageHeader")
        }
    }

    /// C-045's live form at run time (the poll-editor precedent). §3 `locked`: "no focus and no
    /// keyboard" — nil renders the static Default look.
    private func liveEditing(name: String, focusOnAppear: Bool = false) -> TextInput.Editing? {
        guard !locked else { return nil }
        return TextInput.Editing(focusOnAppear: focusOnAppear, accessibilityName: name)
    }

    // MARK: - Groups

    /// §2.3 Locked notice (locked only): C-165 InlineNotice, warning tone, the write copy.
    private var lockedNotice: some View {
        InlineNotice(
            title: state.responseCount == 1
                ? "1 member has written a response"
                : "\(state.responseCount) members have written a response",
            message: Self.lockedMessage
        )
        .ui2Element("C-165 InlineNotice")
    }

    /// §2.3 Fields — `space-stack-gap` between items.
    private var fields: some View {
        VStack(alignment: .leading, spacing: Token.Space.stackGap) {
            // C-046 `.text` — the title. Locked: the Default look, hit testing off (§3).
            FieldGroup(
                label: Self.titleLabel,
                field: .text,
                style: titleFocused && !locked ? .focus : .default,
                layout: .default,
                text: title,
                placeholder: Self.titlePlaceholder,
                editing: liveEditing(name: Self.titleLabel, focusOnAppear: state.focused),
                onChange: { title = $0 },
                onFocusChange: { titleFocused = $0 }
            )
            .overlay(alignment: .topTrailing) { Self.labelHint(Self.titleHint) }
            .allowsHitTesting(!locked)
            .ui2Element("C-046 FieldGroup")

            // C-046 `.multilineText` — the description.
            FieldGroup(
                label: Self.descriptionLabel,
                field: .multilineText,
                style: descriptionFocused && !locked ? .focus : .default,
                layout: .default,
                text: description,
                placeholder: Self.descriptionPlaceholder,
                editing: liveEditing(name: Self.descriptionLabel),
                onChange: { description = $0 },
                onFocusChange: { descriptionFocused = $0 }
            )
            .overlay(alignment: .topTrailing) { Self.labelHint(Self.descriptionHint) }
            .allowsHitTesting(!locked)
            .ui2Element("C-046 FieldGroup 2")
        }
    }

    /// §2.3 Label hints: "required" / "optional" right-aligned on the C-046 label row —
    /// `type-body-sm` in `color-text-secondary`, in the label's line box so it shares its baseline.
    private static func labelHint(_ hint: String) -> some View {
        Text(hint)
            .designTextStyle(Token.TypeStyle.bodySm)
            .foregroundStyle(Token.textSecondary)
            .frame(height: Token.TypeStyle.bodySm.lineHeight ?? Token.TypeStyle.bodySm.size)
            .allowsHitTesting(false)
    }

    // MARK: - Done

    /// §3: "Done is enabled only when the title is non-empty after trimming whitespace and the form
    /// differs from the saved write." Never when locked.
    private var doneEnabled: Bool {
        !locked && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && write != savedWrite
    }

    private var savedWrite: Write {
        Write(title: state.savedTitle, description: state.savedDescription, required: state.savedRequired)
    }

    private var write: Write {
        Write(title: title, description: description, required: required)
    }

    // MARK: - Copy (§2, §3)

    private static let headerTitle = "Edit write"
    private static let doneLabel = "Done"
    private static let saveLabel = "Save"
    private static let lockedMessage = "A write activity can’t be changed once members start writing. To ask something different, add a new write activity to the lesson."
    private static let titleLabel = "Title"
    private static let titleHint = "required"
    private static let titlePlaceholder = "What should members write about?"
    private static let descriptionLabel = "Description"
    private static let descriptionHint = "optional"
    private static let descriptionPlaceholder = "Add details about what to write and why"
    private static let requiredTitle = "Response required"
    private static let requiredHelper = "When this is enabled, members can’t move on until they’ve written a response."
}

// MARK: - Sample data (the previews' props, single-sourced for the #Preview blocks)

extension WriteEditorScreen.State {
    // Sample strings: the title and description drawn on the ready / locked frames (§1 deviation 4).
    private static let sampleTitle = "How has God been at work in your life this week?"
    private static let sampleDescription = "Write about one moment where you noticed Him. It doesn’t need to be long — a few honest sentences is enough."

    /// §3 `empty` — a new write: placeholders, Response required on, Done dimmed.
    static let empty = Self(
        title: "", description: "", required: true, responseCount: 0, focused: false,
        savedTitle: "", savedDescription: "", savedRequired: true
    )
    /// §3 `typing` — a new write with the Title field focused: done check, Done dimmed.
    static let typing = Self(
        title: "", description: "", required: true, responseCount: 0, focused: true,
        savedTitle: "", savedDescription: "", savedRequired: true
    )
    /// §3 `ready` — title and description filled, unsaved: Done lit.
    static let ready = Self(
        title: sampleTitle, description: sampleDescription, required: true, responseCount: 0, focused: false,
        savedTitle: "", savedDescription: "", savedRequired: true
    )
    /// §3 `locked` — 14 members have written a response (§2's sample count); the saved values.
    static let locked = Self(
        title: sampleTitle, description: sampleDescription, required: true, responseCount: 14, focused: false,
        savedTitle: sampleTitle, savedDescription: sampleDescription, savedRequired: true
    )
}

#Preview("empty") {
    WriteEditorScreen(state: .empty)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("typing") {
    WriteEditorScreen(state: .typing)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("ready") {
    WriteEditorScreen(state: .ready)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("locked") {
    WriteEditorScreen(state: .locked)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
