//
//  PollEditorScreen.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen poll-editor in d2m (§2 layout, §3 states, §4 components).
//  §5 endpoints, cited only — this view calls none: the lesson-activity create / update / read
//  routes activities-editor §5 lists (§5 API-GAP: no Poll activity type or responses table on
//  the server yet).
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI
import UIKit

/// Poll editor — the single-screen New / Edit poll form pushed from the poll on the lesson
/// canvas (`poll-activity`, §6). Composed only of §4's C-040, C-164, C-165, C-046, C-021, C-161,
/// C-047 and C-048. Standalone: the screen is not minted from a collection (`identifiedFrom` is
/// null), so no D7 template applies.
///
/// Every §3 state is reachable through `State` alone; the §3 interactions (edit a row, add,
/// swipe-delete, drag-reorder, pick a choice, flip a toggle, the Save rule) are screen-local
/// UI state seeded from it. Back and Save leave the screen through `onBack` / `onSave`.
struct PollEditorScreen: View {

    /// One §3 state's inputs. Every §3 state is reachable by these alone.
    struct State {
        /// §5 `question`; "" shows C-046's placeholder (§3 `empty`).
        var question: String
        /// §5 `description` (optional); "" shows C-046's placeholder.
        var description: String
        /// §5 `answers`, 2–6 ordered strings; "" shows the row's "Answer N" placeholder.
        var answers: [String]
        /// §5 `choice`: "one" | "several".
        var choice: String
        /// §5 `required` — the "Response required" ToggleField.
        var required: Bool
        /// §5 `showResults` — the "Show results" ToggleField.
        var showResults: Bool
        /// §3 `writing`: the answer row in `editing` (-1 = none). Only one row edits at a time.
        var editingIndex: Int
        /// §3 `ready`: the answer row in `swiped`, Delete revealed (-1 = none).
        var swipedIndex: Int
        /// §3 `reordering`: the answer lifted (`dragging`) over its `dropSlot` (-1 = none).
        var draggingIndex: Int
        /// §5 read-only `responseCount`; §3 `locked` is `responseCount > 0`.
        var responseCount: Int
    }

    /// What Save hands back (§5's writable fields).
    struct Poll: Equatable {
        var question: String
        var description: String
        var answers: [String]
        var choice: String
        var required: Bool
        var showResults: Bool
    }

    /// One answer row with a stable identity, so a reorder or a delete moves the right view.
    private struct Answer: Identifiable, Equatable {
        let id: Int
        var text: String
    }

    let state: State
    /// poll-activity walk fix (the GroupsDetailScreen D27 precedent): false when the host pins
    /// C-040 above its own ScrollView; true (the default) draws it in place, as every preview
    /// and capture does.
    var showsHeader: Bool = true
    /// §3: "Back (C-040 leading) → pops to `poll-activity` without saving."
    var onBack: () -> Void = {}
    /// §3: "Save → … writes the poll and returns to `poll-activity`."
    var onSave: (Poll) -> Void = { _ in }
    /// Owner 2026-12-03: true while the question, the description or an answer row is editing, so a host
    /// that pins C-040 shows its `showsDone` check (C-159) as the note editor does.
    var onFocusChange: (Bool) -> Void = { _ in }
    /// Owner 2026-12-03: the form as it changes, with whether the header's Done may save it — so a host that
    /// pins C-040 (`showsHeader: false`) can light and fire its Done. Defaulted no-op.
    var onFormChange: (Poll, Bool) -> Void = { _, _ in }

    // §3 UI-only rules — the form's local values, seeded from `State`.
    @SwiftUI.State private var question: String
    @SwiftUI.State private var description: String
    @SwiftUI.State private var answers: [Answer]
    @SwiftUI.State private var nextAnswerID: Int
    @SwiftUI.State private var choice: String
    @SwiftUI.State private var required: Bool
    @SwiftUI.State private var showResults: Bool
    // §3: "Only one row edits at a time." / "Opening one swipe closes any other."
    @SwiftUI.State private var editingID: Int?
    @SwiftUI.State private var swipedID: Int?
    // §3: "Drag a row's handle → `dragging`; the other rows move to open a `dropSlot`."
    @SwiftUI.State private var draggingID: Int?
    @SwiftUI.State private var dragTranslation: CGFloat = 0
    // C-046 `Focus` look while its input is being edited.
    @SwiftUI.State private var questionFocused = false
    @SwiftUI.State private var descriptionFocused = false

    init(
        state: State,
        showsHeader: Bool = true,
        onBack: @escaping () -> Void = {},
        onSave: @escaping (Poll) -> Void = { _ in },
        onFocusChange: @escaping (Bool) -> Void = { _ in },
        onFormChange: @escaping (Poll, Bool) -> Void = { _, _ in }
    ) {
        self.state = state
        self.showsHeader = showsHeader
        self.onBack = onBack
        self.onSave = onSave
        self.onFocusChange = onFocusChange
        self.onFormChange = onFormChange
        let seeded = state.answers.enumerated().map { Answer(id: $0.offset, text: $0.element) }
        func id(at index: Int) -> Int? { seeded.indices.contains(index) ? seeded[index].id : nil }
        _question = SwiftUI.State(initialValue: state.question)
        _description = SwiftUI.State(initialValue: state.description)
        _answers = SwiftUI.State(initialValue: seeded)
        _nextAnswerID = SwiftUI.State(initialValue: seeded.count)
        _choice = SwiftUI.State(initialValue: state.choice)
        _required = SwiftUI.State(initialValue: state.required)
        _showResults = SwiftUI.State(initialValue: state.showResults)
        _editingID = SwiftUI.State(initialValue: id(at: state.editingIndex))
        _swipedID = SwiftUI.State(initialValue: id(at: state.swipedIndex))
        _draggingID = SwiftUI.State(initialValue: id(at: state.draggingIndex))
    }

    /// §3 `locked`: "any member has answered" (§5 `locked` is `responseCount > 0`).
    private var locked: Bool { state.responseCount > 0 }

    /// Owner 2026-12-03: an input has the keyboard — the question, the description or an answer row.
    private var anyFocused: Bool { questionFocused || descriptionFocused || editingID != nil }

    /// The check's action: drops the keyboard; each input's own focus handler then ends its editing.
    static func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    var body: some View {
        // §2: top → bottom. The system status bar (§1 deviation 1) is the harness's, not drawn
        // here. The content lays out at full length (D22); the scroll and the pinned header are
        // the host's at run time.
        VStack(spacing: 0) {
            // §2.2: C-040 `twoIcons`, `showIcons: false`, `rightButtons: []`, title "Edit poll"
            // in every mode (§1 deviation 6, OQ-003).
            if showsHeader {
                Self.header(onBack: onBack, showsDone: anyFocused, onDone: Self.dismissKeyboard,
                            doneEnabled: doneEnabled, onSave: { onSave(poll) })
            }

            // §2.3: inset `space-page-margin` left/right and 16 from the header; groups
            // `space-section-gap` apart; `space-row-gap` (24) under the last item.
            VStack(alignment: .leading, spacing: Token.Space.sectionGap) {
                if locked { lockedNotice }
                fields
                answersGroup
                settingsGroup
                // §2.3 / §3: Save — absent when locked.
                if !locked {
                    PageActionButton(
                        label: Self.saveLabel,
                        role: .affirmative,
                        enabled: saveEnabled,
                        onTap: { onSave(poll) }
                    )
                    .ui2Element("C-048 PageActionButton")
                }
            }
            .padding(.horizontal, Token.Space.pageMargin)
            .padding(.top, Token.Space.pageMargin)
            .padding(.bottom, Token.Space.rowGap)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .background(Token.layoutBackground)                    // §2: page ground — color-layout-background, as every edit screen (owner 2026-12-03)
        .onChange(of: anyFocused) { _, focused in onFocusChange(focused) }
        // Owner 2026-12-03: a host that pins the header learns the form as it changes, so its Done can save it.
        .onChange(of: poll) { _, current in onFormChange(current, doneEnabled) }
    }

    /// §2.2: C-040 `twoIcons`, `showIcons: false`, `rightButtons: []`, title "Edit poll" in
    /// every mode — shared with a host that pins it (`showsHeader: false`). `showsDone` (owner 2026-12-03):
    /// C-040's existing done check (C-159) while an input has the keyboard; `onDone` drops it, as the note editor.
    ///
    /// Owner 2026-12-03: C-040 `backAndLink` with a trailing "Done" text action that saves, lit only when the form
    /// has changes it can save (`doneEnabled`). While an input has the keyboard the check shows and pushes Done left
    /// (as memo-detail's check pushes ⋯); C-040's one `onDone` serves both (owner 2026-11-21), so Done dims while
    /// the check shows and a tap then only drops the keyboard (`onDone`); with the keyboard down it saves (`onSave`).
    static func header(onBack: @escaping () -> Void, showsDone: Bool = false,
                       onDone: @escaping () -> Void = {}, doneEnabled: Bool = false,
                       onSave: @escaping () -> Void = {}) -> some View {
        // Owner 2026-12-14 (editor-cancel-save): Cancel replaces the back chevron (it leaves without saving, as back
        // did), and the trailing action reads "Done" until the form has changes it can save, then "Save".
        PageHeader(
            style: .textButtons,
            title: title,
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

    /// C-045's live form at run time (the CreateGroupScreen precedent). §3 `locked`: "no
    /// `editing`, no keyboard" — nil renders the static Default look.
    private func liveEditing(name: String, focusOnAppear: Bool = false,
                             onSubmit: (() -> Void)? = nil) -> TextInput.Editing? {
        guard !locked else { return nil }
        return TextInput.Editing(focusOnAppear: focusOnAppear, accessibilityName: name, onSubmit: onSubmit)
    }

    // MARK: - Groups

    /// §2.3 Locked notice (locked only): C-165 InlineNotice, warning tone.
    private var lockedNotice: some View {
        InlineNotice(
            title: state.responseCount == 1 ? "1 member has answered" : "\(state.responseCount) members have answered",
            message: Self.lockedMessage
        )
        .ui2Element("C-165 InlineNotice")
    }

    /// The three settings — Members can choose, Response required, Show results (owner 2026-12-03) — 32pt of
    /// visible space apart. C-047 RadioOptionRow and C-164 ToggleField each carry 16pt vertical padding, so they
    /// stack with no extra gap (16 + 16 = 32 between each).
    private var settingsGroup: some View {
        VStack(alignment: .leading, spacing: 0) {
            choiceGroup
            // ToggleField "Response required" — below "Members can choose", above "Show results"
            // (owner 2026-12-03; supersedes §1 deviation 4 / OQ-001's "first in every state").
            ToggleField(
                title: Self.requiredTitle,
                helper: Self.requiredHelper,
                on: required,
                enabled: !locked,
                onChange: { required = $0 }
            )
            .ui2Element("C-164 ToggleField")
            // §2.3: ToggleField "Show results".
            ToggleField(
                title: Self.showResultsTitle,
                helper: Self.showResultsHelper,
                on: showResults,
                enabled: !locked,
                onChange: { showResults = $0 }
            )
            .ui2Element("C-164 ToggleField 2")
        }
    }

    /// §2.3 Fields — `space-stack-gap` between items.
    private var fields: some View {
        VStack(alignment: .leading, spacing: Token.Space.stackGap) {
            // C-046 `.text` — the question. Locked: the Default look, hit testing off (§3).
            FieldGroup(
                label: Self.questionLabel,
                field: .text,
                style: questionFocused && !locked ? .focus : .default,
                layout: .default,
                text: question,
                placeholder: Self.questionPlaceholder,
                editing: liveEditing(name: Self.questionLabel),
                onChange: { question = $0 },
                onFocusChange: { questionFocused = $0 }
            )
            .overlay(alignment: .topTrailing) { Self.labelHint(Self.questionHint) }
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

    /// Owner 2026-12-03: "required" / "optional" sits muted at the trailing end of the C-046 label row —
    /// `type-body-sm` (Regular 14/20) in `color-text-secondary`, in the label's 20pt line box so it shares
    /// its baseline.
    private static func labelHint(_ hint: String) -> some View {
        Text(hint)
            .designTextStyle(Token.TypeStyle.bodySm)
            .foregroundStyle(Token.textSecondary)
            .frame(height: Token.TypeStyle.bodySm.lineHeight ?? Token.TypeStyle.bodySm.size)
            .allowsHitTesting(false)
    }

    /// §2.3 Answers — header row, `space-field-gap`, then the rows `space-element-gap` apart.
    private var answersGroup: some View {
        VStack(alignment: .leading, spacing: Token.Space.fieldGap) {
            HStack(spacing: 0) {
                Text(Self.answersLabel)
                    .designTextStyle(Token.TypeStyle.titleCard)
                    .foregroundStyle(Token.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // §3: "At 6 answers the `add` glyph is hidden"; locked → dimmed, not tappable
                // (§1 deviation 8, D78 — C-021 draws its own dim).
                if answers.count < Self.maxAnswers {
                    GlyphButton(glyph: .add, enabled: !locked, onTap: addAnswer)
                        .ui2Element("C-021 GlyphButton")
                }
            }
            // GAP — poll-editor §2: "Header row 408×24", no size token.
            .frame(height: 24)

            VStack(spacing: Token.Space.elementGap) {
                ForEach(displayedAnswers) { answer in
                    answerRow(answer)
                }
            }
            // GAP — C-161 §5 composition: the container "dims the whole list to 0.5 when
            // locked", no opacity token.
            .opacity(locked ? 0.5 : 1)
        }
    }

    /// §2.3 Members can choose — label, `space-meta-gap`, two C-047 rows with no gap.
    private var choiceGroup: some View {
        VStack(alignment: .leading, spacing: Token.Space.metaGap) {
            Text(Self.choiceLabel)
                .designTextStyle(Token.TypeStyle.titleCard)
                .foregroundStyle(Token.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 0) {
                // §3: "Tap a RadioOptionRow → selects it, deselects the other."
                RadioOptionRow(
                    title: Self.oneTitle,
                    description: Self.oneDescription,
                    selected: choice == Self.choiceOne,
                    disabled: locked,
                    onSelect: { choice = Self.choiceOne }
                )
                .ui2Element("C-047 RadioOptionRow")
                RadioOptionRow(
                    title: Self.severalTitle,
                    description: Self.severalDescription,
                    selected: choice == Self.choiceSeveral,
                    disabled: locked,
                    onSelect: { choice = Self.choiceSeveral }
                )
                .ui2Element("C-047 RadioOptionRow 2")
            }
        }
    }

    // MARK: - Answer rows

    /// One C-161 row. The lifted row (`dragging`) floats over its `dropSlot` (§3 `reordering`):
    /// "416×48 at −4" — the row widened 4 on each side and raised 4.
    private func answerRow(_ answer: Answer) -> some View {
        let index = displayedAnswers.firstIndex(of: answer) ?? 0
        let isDragging = answer.id == draggingID
        return ZStack(alignment: .top) {
            if isDragging {
                AnswerRow(text: "", placeholder: "", mode: .dropSlot, deletable: deletable)
            }
            AnswerRow(
                text: answer.text,
                placeholder: "Answer \(index + 1)",
                mode: mode(of: answer),
                deletable: deletable,
                onTap: { startEditing(answer.id) },
                onChange: { text in update(answer.id, text: text) },
                onEditingEnd: { if editingID == answer.id { editingID = nil } },
                onSwipeChange: { open in if open { endDrag() }; swipedID = open ? answer.id : (swipedID == answer.id ? nil : swipedID) },
                onDelete: { delete(answer.id) },
                onReorderChange: { translation in drag(answer.id, by: translation) },
                onReorderEnd: endDrag,
                onMoveUp: { move(answer.id, by: -1) },
                onMoveDown: { move(answer.id, by: 1) },
                // §3: "Editing ends on Return or loss of focus." The tapped row takes the keyboard.
                editing: liveEditing(name: "Answer \(index + 1)", focusOnAppear: true,
                                     onSubmit: { if editingID == answer.id { editingID = nil } })
            )
            // GAP — poll-editor §3 `reordering`: the lifted row is "416×48 at −4", no token.
            .padding(.horizontal, isDragging ? -4 : 0)
            .offset(y: isDragging ? dragResidual - 4 : 0)
            .zIndex(isDragging ? 1 : 0)
        }
        .ui2Element(index == 0 ? "C-161 AnswerRow" : "C-161 AnswerRow \(index + 1)")
    }

    private func mode(of answer: Answer) -> AnswerRow.Mode {
        if locked { return .locked }                    // §3: no handle, no swipe
        if answer.id == draggingID { return .dragging }
        if answer.id == editingID { return .editing }
        if answer.id == swipedID && deletable { return .swiped }
        return .resting
    }

    /// §3: "Swipe is off (`deletable: false`) when only two answers remain."
    private var deletable: Bool { !locked && answers.count > Self.minAnswers }

    // MARK: - Reorder

    /// One row plus its gap — how far a drag must travel to pass a neighbour.
    private var rowPitch: CGFloat { Self.rowHeight + Token.Space.elementGap }

    /// The rows in display order: while dragging, the lifted row sits at its drop target.
    private var displayedAnswers: [Answer] {
        guard let id = draggingID, let source = answers.firstIndex(where: { $0.id == id }) else {
            return answers
        }
        var rows = answers
        let row = rows.remove(at: source)
        rows.insert(row, at: dropTarget(from: source))
        return rows
    }

    private func dropTarget(from source: Int) -> Int {
        let steps = Int((dragTranslation / rowPitch).rounded())
        return min(max(source + steps, 0), answers.count - 1)
    }

    /// The finger's offset from the drop slot the lifted row floats over.
    private var dragResidual: CGFloat {
        guard let id = draggingID, let source = answers.firstIndex(where: { $0.id == id }) else { return 0 }
        return dragTranslation - CGFloat(dropTarget(from: source) - source) * rowPitch
    }

    private func drag(_ id: Int, by translation: CGFloat) {
        editingID = nil
        swipedID = nil
        draggingID = id
        dragTranslation = translation
    }

    /// §3: "releasing drops the row there".
    private func endDrag() {
        answers = displayedAnswers
        draggingID = nil
        dragTranslation = 0
    }

    private func move(_ id: Int, by step: Int) {
        guard let from = answers.firstIndex(where: { $0.id == id }) else { return }
        let to = from + step
        guard answers.indices.contains(to) else { return }
        withAnimation { answers.swapAt(from, to) }
    }

    // MARK: - Edit, add, delete

    /// §3: "Tap a resting AnswerRow → that row `editing`; any other editing row returns to
    /// `resting`."
    private func startEditing(_ id: Int) {
        swipedID = nil
        editingID = id
    }

    private func update(_ id: Int, text: String) {
        guard let index = answers.firstIndex(where: { $0.id == id }) else { return }
        answers[index].text = text
    }

    /// §3: "Tap `add` → appends a resting row with placeholder "Answer N" and puts it in
    /// `editing`." Inserting animates its height with the platform default.
    private func addAnswer() {
        guard !locked, answers.count < Self.maxAnswers else { return }
        let answer = Answer(id: nextAnswerID, text: "")
        nextAnswerID += 1
        swipedID = nil
        withAnimation { answers.append(answer) }
        editingID = answer.id
    }

    /// §3: "tap Delete → the answer is removed."
    private func delete(_ id: Int) {
        guard deletable else { return }
        endDrag()                                       // a swipe never leaves a row lifted
        if editingID == id { editingID = nil }
        if swipedID == id { swipedID = nil }
        withAnimation { answers.removeAll { $0.id == id } }
    }

    // MARK: - Save

    /// §3: "Save → enabled only when the question is non-empty and at least two answers are
    /// non-empty (blank answers are not counted)".
    /// Owner 2026-12-03: the header's Done is lit when the form differs from what it opened with and could be
    /// saved (Save's own rule), never when locked.
    private var doneEnabled: Bool { !locked && saveEnabled && poll != openedPoll }

    /// The form as it opened, in `poll`'s shape (blank answers dropped), for `doneEnabled`.
    private var openedPoll: Poll {
        Poll(question: state.question, description: state.description,
             answers: state.answers.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty },
             choice: state.choice, required: state.required, showResults: state.showResults)
    }

    private var saveEnabled: Bool {
        !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && filledAnswers.count >= Self.minAnswers
    }

    private var filledAnswers: [String] {
        answers.map(\.text).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var poll: Poll {
        Poll(
            question: question,
            description: description,
            answers: filledAnswers,
            choice: choice,
            required: required,
            showResults: showResults
        )
    }

    // MARK: - Copy and limits (§2, §3)

    private static let title = "Edit poll"
    private static let lockedMessage = "A poll can’t be changed once members start answering. To ask something different, add a new poll to the lesson."
    private static let requiredTitle = "Response required"
    private static let requiredHelper = "When this is enabled, members can’t move on until they’ve answered the poll."
    private static let questionLabel = "What would you like to ask?"
    private static let questionHint = "required"
    private static let questionPlaceholder = "Which passage spoke to you most this week?"
    private static let descriptionLabel = "Description"
    private static let descriptionHint = "optional"
    private static let descriptionPlaceholder = "Add context to help your group answer"
    private static let answersLabel = "Answers"
    private static let choiceLabel = "Members can choose"
    private static let oneTitle = "One answer"
    private static let oneDescription = "Members pick the single answer that fits best."
    // §1 deviation 7, OQ-004: "Several answers" in every state.
    private static let severalTitle = "Several answers"
    private static let severalDescription = "Members can pick every answer that applies."
    private static let showResultsTitle = "Show results"
    private static let showResultsHelper = "After answering, members see how the whole group voted."
    private static let saveLabel = "Save"
    private static let doneLabel = "Done"
    private static let saveLabel = "Save"
    private static let choiceOne = "one"
    private static let choiceSeveral = "several"
    // §5: "`answers` (2–6 ordered strings)".
    private static let minAnswers = 2
    private static let maxAnswers = 6
    // FLAGGED LITERAL — C-161 §2: row height 48 (the drag pitch is a row plus its gap).
    private static let rowHeight: CGFloat = 48
}

// MARK: - Sample data (the previews' props, single-sourced for the #Preview blocks)

extension PollEditorScreen.State {
    // Sample strings: the question placeholder and the description drawn on the frames
    // (§1 deviation 2), and the answers C-161's / C-163's contracts use as samples.
    private static let sampleQuestion = "Which passage spoke to you most this week?"
    private static let sampleDescription = "Think back over this week’s readings. Pick the one you keep coming back to."
    private static let sampleAnswers = [
        "Genesis 1 — creation", "Psalm 23 — the shepherd", "John 1 — the Word", "Romans 8 — no condemnation",
    ]

    /// §3 `empty` — a new poll: defaults on, two placeholder rows, Save muted.
    static let empty = Self(
        question: "", description: "", answers: ["", ""], choice: "one",
        required: true, showResults: true,
        editingIndex: -1, swipedIndex: -1, draggingIndex: -1, responseCount: 0
    )
    /// §3 `writing` — the third answer in `editing`.
    static let writing = Self(
        question: sampleQuestion, description: sampleDescription, answers: Array(sampleAnswers.prefix(3)),
        choice: "one", required: true, showResults: true,
        editingIndex: 2, swipedIndex: -1, draggingIndex: -1, responseCount: 0
    )
    /// §3 `ready` — four answers, the last one swiped; "Several answers" as the frame draws.
    static let ready = Self(
        question: sampleQuestion, description: sampleDescription, answers: sampleAnswers,
        choice: "several", required: true, showResults: true,
        editingIndex: -1, swipedIndex: 3, draggingIndex: -1, responseCount: 0
    )
    /// §3 `reordering` — the third answer lifted over its drop slot.
    static let reordering = Self(
        question: sampleQuestion, description: sampleDescription, answers: sampleAnswers,
        choice: "several", required: true, showResults: true,
        editingIndex: -1, swipedIndex: -1, draggingIndex: 2, responseCount: 0
    )
    /// §3 `locked` — 14 members have answered (poll-activity.md's sample count).
    static let locked = Self(
        question: sampleQuestion, description: sampleDescription, answers: Array(sampleAnswers.prefix(3)),
        choice: "one", required: true, showResults: true,
        editingIndex: -1, swipedIndex: -1, draggingIndex: -1, responseCount: 14
    )
}

#Preview("empty") {
    PollEditorScreen(state: .empty)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("writing") {
    PollEditorScreen(state: .writing)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("ready") {
    PollEditorScreen(state: .ready)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("reordering") {
    PollEditorScreen(state: .reordering)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}

#Preview("locked") {
    PollEditorScreen(state: .locked)
        .padding(.top, 59)
        .frame(width: 440, alignment: .top)
        .frame(minHeight: 956, alignment: .top)
}
