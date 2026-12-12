//
//  EditLessonScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen edit-lesson in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: GET /api/lessons/:id/draft ·
//  PATCH /api/programs/:id/lessons/:lessonId · POST /api/lesson-versions/:id/activities ·
//  PUT /api/content-activities/:id · DELETE /api/content-activities/:id
//  (the `cover` activity kind is an API-GAP in §5).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// Edit lesson — a pushed page that edits a lesson's title and whether it opens with a cover
/// sheet, and in which theme (§1). Composed only of §4's C-040, C-046 (→ C-045), C-164, C-172
/// and C-048. Pure and prop-driven (§3): it holds only the live field's focus and typed text,
/// and reports every action; the container owns the draft, the Save rule, the confirm and the
/// save.
struct EditLessonScreen: View {

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State {
        /// §2.1: C-040's centred title.
        var title: String
        /// §2.2.1: C-046's label.
        var label: String
        /// §2.2.1: C-046's placeholder — empty on this page.
        var placeholder: String
        /// The input's current text.
        var text: String
        /// §3 Save enablement: the value the page was loaded with — the single-field default
        /// rule compares against it when no `canSave` is given.
        var loadedValue: String
        /// §3 input sub-state: focused → C-046 `style=Focus`.
        var focused: Bool
        /// §3 `saving`: the input is read-only, Save is disabled, the toggle and the picker
        /// render `enabled: false`. No spinner.
        var saving: Bool
        /// §3 `cover-off` / `cover-on`: C-164's `on`; the picker is drawn only while true.
        var coverOn: Bool
        /// §3: the thumbnail C-172 outlines.
        var coverTheme: CoverTheme
        /// §3 `toggle-locked`: false disables the toggle and the picker together
        /// (OQ-edit-lesson-002).
        var coverToggleEnabled: Bool = true
        /// §3: typed text beyond it is dropped silently.
        var maxLength: Int = 200
        /// §3 `save-failed`: the inline error line above Save; "" renders none.
        var errorMessage: String = ""
        /// true → a live text field; false → the static render previews and captures use.
        var editable: Bool = false
        /// The live field's focus on appear, keyboard, content type, caps and correction.
        var focusOnAppear: Bool = false
        var keyboard: UIKeyboardType = .default
        var textContentType: UITextContentType? = nil
        var autocapitalization: TextInputAutocapitalization = .sentences
        var autocorrect: Bool = true
    }

    let state: State
    var onBack: () -> Void = {}
    var onSave: (String) -> Void = { _ in }
    /// §3 Save enablement: the container's rule (lesson-cover D11), given the trimmed text.
    /// `saving` still disables Save. nil → the single-field default.
    let canSave: ((String) -> Bool)?
    var onTextChange: (String) -> Void = { _ in }
    /// §3: C-164's `onChange`, forwarded. The screen never flips the switch itself.
    var onCoverToggle: (Bool) -> Void = { _ in }
    /// §3: C-172's `onSelect`, forwarded. The outline moves when a new `coverTheme` arrives.
    var onCoverTheme: (CoverTheme) -> Void = { _ in }

    // §3: "it holds only the live text field's focus and typed text" — seeded from `State`.
    @SwiftUI.State private var text: String
    @SwiftUI.State private var inputFocused = false

    init(
        state: State,
        onBack: @escaping () -> Void = {},
        onSave: @escaping (String) -> Void = { _ in },
        canSave: ((String) -> Bool)? = nil,
        onTextChange: @escaping (String) -> Void = { _ in },
        onCoverToggle: @escaping (Bool) -> Void = { _ in },
        onCoverTheme: @escaping (CoverTheme) -> Void = { _ in }
    ) {
        self.state = state
        self.onBack = onBack
        self.onSave = onSave
        self.canSave = canSave
        self.onTextChange = onTextChange
        self.onCoverToggle = onCoverToggle
        self.onCoverTheme = onCoverTheme
        _text = SwiftUI.State(initialValue: state.text)
    }

    var body: some View {
        // §2: top → bottom. The system status bar (§1 deviation 5) is not drawn here.
        VStack(spacing: 0) {
            // §2.1: C-040 `twoIcons`, `showIcons=false`, `leadingGlyph=back`, centred title.
            PageHeader(
                style: .twoIcons,
                title: state.title,
                showTitle: true,
                showIcons: false,
                leadingGlyph: .back,
                rightButtons: [],
                onLeading: onBack
            )
            .ui2Element("C-040 PageHeader")

            // §2.2: content column — padding `space-page-margin`, gap `space-section-gap`.
            VStack(alignment: .leading, spacing: Token.Space.sectionGap) {
                titleField
                coverBlock
                actionBlock
            }
            .padding(Token.Space.pageMargin)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Token.layoutBackground)                 // §2: `color-layout-background`
    }

    /// §2.2.1: C-046 `field=Text`, `layout=default`, `style` per focus (§3).
    private var titleField: some View {
        FieldGroup(
            label: state.label,
            field: .text,
            style: (state.editable ? inputFocused : state.focused) ? .focus : .default,
            layout: .default,
            text: text,
            placeholder: state.placeholder,
            editing: state.editable ? liveEditing : nil,
            // The state takes the raw keystroke; the cap runs in `.onChange(of: text)` below,
            // as on the single-field screen.
            onChange: { text = $0 },
            onFocusChange: { inputFocused = $0 }
        )
        .ui2Element("C-046 FieldGroup")
        .onChange(of: text) { _, new in
            // §3: "text beyond `maxLength` is dropped silently".
            if let clipped = SharedEditFieldTemplate.overflowReplacement(for: new, maxLength: state.maxLength) {
                text = clipped
            } else {
                onTextChange(new)
            }
        }
    }

    /// §2.2.2: the cover block — gap 0 (OQ-edit-lesson-001): the toggle's own bottom padding is
    /// the space between the helper text and the thumbnails.
    private var coverBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            ToggleField(
                title: Self.coverTitle,
                helper: Self.coverHelper,
                on: state.coverOn,
                enabled: coverEnabled,
                onChange: onCoverToggle
            )
            .ui2Element("C-164 ToggleField")

            // §2: drawn only while `coverOn`; off, it is not in the layout and takes no height.
            if state.coverOn {
                CoverThemePicker(
                    selected: state.coverTheme,
                    enabled: coverEnabled,
                    onSelect: onCoverTheme
                )
                .ui2Element("C-172 CoverThemePicker")
            }
        }
    }

    /// §2.2.3: the action block — gap `space-element-gap`.
    private var actionBlock: some View {
        VStack(alignment: .leading, spacing: Token.Space.elementGap) {
            // §2: only while `errorMessage` is not empty — `type-page-title`, `color-error`,
            // leading-aligned, wraps, minimum height one line.
            if !state.errorMessage.isEmpty {
                Text(state.errorMessage)
                    .designTextStyle(Token.TypeStyle.pageTitle)
                    .foregroundStyle(Token.error)
                    .frame(maxWidth: .infinity, minHeight: Self.lineBox, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // §2: C-048 "Save", `role=affirmative`, `enabled` per §3.
            PageActionButton(
                label: Self.saveLabel,
                role: .affirmative,
                enabled: saveEnabled,
                onTap: { onSave(trimmed) }
            )
            .ui2Element("C-048 PageActionButton")
        }
    }

    private var liveEditing: TextInput.Editing {
        TextInput.Editing(
            keyboard: state.keyboard,
            textContentType: state.textContentType,
            autocapitalization: state.autocapitalization,
            autocorrect: state.autocorrect,
            focusOnAppear: state.focusOnAppear,
            isEnabled: !state.saving,                        // §3 `saving`: the input is read-only
            accessibilityName: state.label
        )
    }

    /// §3 Cover controls enablement (OQ-edit-lesson-002): the toggle and the picker are
    /// disabled together.
    private var coverEnabled: Bool { state.coverToggleEnabled && !state.saving }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// §3 Save enablement: `saving` false and `canSave(trimmed text)`; with no `canSave`, the
    /// single-field default (trimmed text not empty and different from `loadedValue`).
    private var saveEnabled: Bool {
        SharedEditFieldTemplate.saveEnabled(
            text: text, loaded: state.loadedValue, allowsEmpty: false, saving: state.saving,
            canSave: canSave
        )
    }

    // §2 / §4: the page's fixed copy.
    private static let coverTitle = "Cover sheet"
    private static let coverHelper = "Adds a cover sheet at the start of this lesson. It always comes first."
    private static let saveLabel = "Save"

    /// The designed line box of `type-page-title`.
    private static let lineBox: CGFloat = Token.TypeStyle.pageTitle.lineHeight ?? Token.TypeStyle.pageTitle.size
}

/// The capture fixture for the screen's default state (d2m-edit-lesson.md, §3 `cover-off`).
enum EditLessonFixture {
    /// §3 `cover-off`: `coverOn` false, `coverTheme` `.middle`. The lesson title is
    /// study-program-home's first sample lesson (§6: the screen this page is pushed from).
    static func state() -> EditLessonScreen.State {
        .init(
            title: "Edit lesson",
            label: "Title",
            placeholder: "",
            text: "It is evident",
            loadedValue: "It is evident",
            focused: false,
            saving: false,
            coverOn: false,
            coverTheme: .middle
        )
    }
}

private extension EditLessonScreen.State {
    /// `EditLessonFixture.state()` with one §3 state's differences applied.
    static func sample(_ change: (inout Self) -> Void) -> Self {
        var state = EditLessonFixture.state()
        change(&state)
        return state
    }
}

#Preview("cover-off") {
    EditLessonScreen(state: EditLessonFixture.state())
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("cover-on") {
    EditLessonScreen(state: .sample { $0.coverOn = true })
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("saving") {
    EditLessonScreen(state: .sample {
        $0.coverOn = true
        $0.saving = true
    })
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("save-failed") {
    EditLessonScreen(state: .sample {
        $0.text = "In the beginning"
        $0.coverOn = true
        $0.coverTheme = .center
        $0.errorMessage = "Couldn't save the title"
    })
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("toggle-locked") {
    EditLessonScreen(state: .sample {
        $0.coverOn = true
        $0.coverToggleEnabled = false
    })
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
