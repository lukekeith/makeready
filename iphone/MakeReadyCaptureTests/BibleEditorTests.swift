import XCTest
@testable import MakeReady

/// activity-preview-edit Task 12: a Bible page is a stack of blocks — Preview and Edit, selection, typing, block and page
/// commands, deleting and highlighting by block. Decision numbers are activity-preview-edit's.
@MainActor
final class BibleEditorTests: XCTestCase {

    private static let v16 = "For God so loved the world, that he gave his only begotten Son, that whosoever believeth in him should not perish, but have eternal life."
    private static let v17 = "For God sent not his Son into the world to condemn the world; but that the world through him might be saved."
    private static let v18 = "He that believeth on him is not condemned."
    private static let chapter: [BibleVerse] = [(1, "In the beginning was the Word."), (2, "The same was in the beginning with God."),
                                               (16, v16), (17, v17), (18, v18), (19, "And this is the condemnation."),
                                               (20, "For every one that doeth evil."), (21, "But he that doeth truth.")]
        .map { BibleVerse(verse: $0.0, text: $0.1) }

    private static func pick(_ from: Int, _ to: Int, translation: String = "ENGKJV") -> BiblePick {
        BiblePick(passage: BiblePassage(bookNumber: 43, chapterStart: 3, verseStart: from, chapterEnd: 3, verseEnd: to,
                                        startOffset: nil, endOffset: nil, translation: translation),
                  verses: chapter.filter { $0.verse >= from && $0.verse <= to }, bookName: "John")
    }
    static let pick16to21 = pick(16, 21)

    /// John 3:16-18 as the picker writes it, with "eternal life" highlighted in verse 16.
    static var bibleDoc: ActivityDocument {
        let start = (v16 as NSString).range(of: "eternal life")
        return BibleScripture.document(for: pick(16, 18), background: nil).updating { raw in
            raw[path: ["content", "blocks", .index(1), "highlights"]] = .array([
                .object(["id": .string("h1"), "start": .number(Double(start.location)),
                         "end": .number(Double(start.location + start.length))])
            ])
        }
    }

    static var textDoc: ActivityDocument { ActivityNewContainer.textDocument(title: "Text") }

    /// A chapter-length passage: 36 long verses, John 3:1-36 shaped.
    static var john3AllDoc: ActivityDocument {
        let verses = (1...36).map { BibleVerse(verse: $0, text: String(repeating: "For God so loved the world, that he gave his only begotten Son. ", count: 2)) }
        return BibleScripture.document(for: BiblePick(
            passage: BiblePassage(bookNumber: 43, chapterStart: 3, verseStart: 1, chapterEnd: 3, verseEnd: 36,
                                  startOffset: nil, endOffset: nil, translation: "ENGKJV"),
            verses: verses, bookName: "John"), background: nil)
    }

    /// A citation `c1`, the scripture `s1` (John 3:16-18, no highlights) and a note `n1`.
    static var blockDoc: ActivityDocument {
        BibleScripture.document(for: pick(16, 18), background: nil).updating { raw in
            raw[path: ["content", "blocks", .index(0), "id"]] = .string("c1")
            raw[path: ["content", "blocks", .index(1), "id"]] = .string("s1")
            guard case .array(let blocks)? = raw[path: ["content", "blocks"]] else { return }
            raw[path: ["content", "blocks"]] = .array(blocks + [.object([
                "id": .string("n1"), "kind": .string("text"), "role": .string("body"), "text": .string("A thought"),
                "font": .string("sans"), "weight": .number(400), "size": .number(18), "color": .string("#000000"),
                "alignment": .string("left"), "marks": .array([]), "highlights": .array([])
            ])])
        }
    }

    private func bibleModel(_ doc: ActivityDocument? = nil, actions: ScriptedActivityActions? = nil) -> ActivitiesEditorContainer.Model {
        ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", document: doc ?? Self.blockDoc, lessonId: "l1",
                                        lessonVersionId: "v", kind: "bible", actions: actions ?? ScriptedActivityActions())
    }

    /// `bibleModel` in Edit, with the actions that record its saves.
    private func editing(_ doc: ActivityDocument? = nil) -> (ActivitiesEditorContainer.Model, ScriptedActivityActions) {
        let actions = ScriptedActivityActions()
        let model = bibleModel(doc, actions: actions)
        model.enterEdit(at: .zero)
        return (model, actions)
    }

    private func screenState(_ model: ActivitiesEditorContainer.Model) -> ActivitiesEditorScreen.State {
        ActivitiesEditorContainer.screenState(model, app: AppState())
    }

    private func state(_ doc: ActivityDocument, kind: String) -> ActivitiesEditorScreen.State {
        ActivitiesEditorMapper.state(document: doc, media: [:], slides: [], activeID: "a1", kind: kind)
    }

    private func ids(_ model: ActivitiesEditorContainer.Model) -> [String] { model.document.flow?.blocks.map(\.id) ?? [] }

    // MARK: Opening a page

    /// D24: a stored canvas page is read as flow, and reading it is no edit.
    func testACanvasBiblePageIsReadAsFlowAndStaysClean() async throws {
        let shared = try XCTUnwrap(FlowContentTests.sharedCases().first { $0.name == "legacy" })
        let doc = ActivityDocument(raw: shared.input)
        XCTAssertEqual(doc.raw, shared.expected)
        let actions = ScriptedActivityActions()
        let model = bibleModel(doc, actions: actions)
        XCTAssertFalse(screenState(model).canSave)
        await model.back()
        XCTAssertEqual(actions.savedDocuments.count, 0)
    }

    /// D5, D7, D10, D20: the state's blocks are the stack's.
    func testTheStateCarriesTheStack() {
        let model = bibleModel(), s = screenState(model), stack = BibleScripture.stack(of: model.document)!
        XCTAssertEqual(s.pageMode, "preview")
        XCTAssertEqual(s.blocks.map(\.id), ["c1", "s1", "n1"])
        XCTAssertEqual(s.blocks.map(\.frame.minY), stack.frames.map { CGFloat($0.y) })
        XCTAssertEqual(s.pageHeight, CGFloat(stack.height))
        XCTAssertEqual([s.pageVerticalAlignment, s.blocks[1].verseNumbers], ["top", "gutter"])
    }

    /// D23: the tap that enters Edit selects nothing, on an empty page too.
    func testEnteringEditSelectsNothing() {
        let (model, _) = editing()
        XCTAssertEqual(screenState(model).pageMode, "edit")
        XCTAssertEqual([model.selectedBlockID, model.typingBlockID], ["", ""])
        let empty = Self.blockDoc.updating { $0[path: ["content", "blocks"]] = .array([]) }
        let (blank, _) = editing(empty)
        XCTAssertEqual(blank.document, empty, "only an empty TEXT page starts a text (D26)")
    }

    func testOnlyBibleShowsTheHighlightTool() {
        XCTAssertTrue(state(Self.bibleDoc, kind: "bible").showsHighlightTool)
        XCTAssertFalse(state(Self.textDoc, kind: "text").showsHighlightTool)
    }

    /// A bible page is drawn from its blocks alone: no freeform object, no effects tool.
    func testABiblePageHasBlocksAndNoObjects() {
        let s = state(Self.bibleDoc, kind: "bible")
        XCTAssertTrue(s.isBible)
        XCTAssertFalse(s.showsEffectsTool)
        XCTAssertTrue(s.objectIDs.isEmpty && s.objectTexts.isEmpty && s.objectLocks.isEmpty)
        XCTAssertEqual(s.blocks.map(\.kind), ["text", "scripture"])
        XCTAssertFalse(state(Self.textDoc, kind: "text").isBible)
        XCTAssertTrue(state(Self.textDoc, kind: "text").blocks.isEmpty)
    }

    func testAWholeChapterGrowsTheEditorPage() {
        let s = state(Self.john3AllDoc, kind: "bible")
        XCTAssertGreaterThan(s.pageHeight, 956)
        let grown = state(Self.john3AllDoc.updating { $0[path: ["content", "blocks", .index(1), "size"]] = .number(40) }, kind: "bible")
        XCTAssertGreaterThan(grown.pageHeight, s.pageHeight)
    }

    /// D7: the frames already carry the vertical alignment's shift.
    func testTheStatesFramesCarryTheVerticalAlignment() {
        let centered = Self.bibleDoc.updating { $0[path: ["content", "verticalAlignment"]] = .string("center") }
        let s = state(centered, kind: "bible")
        XCTAssertEqual(s.pageVerticalAlignment, "center")
        XCTAssertGreaterThan(s.blocks[0].frame.minY, state(Self.bibleDoc, kind: "bible").blocks[0].frame.minY)
    }

    // MARK: Selecting

    /// D8, D32: one block at a time; the selection is in every state build, and "" drops it.
    func testSelectingABlockShowsInTheStateAndAnotherTakesOver() async {
        let (model, actions) = editing()
        await model.selectBlock("c1")
        XCTAssertEqual(screenState(model).selectedBlockID, "c1")
        await model.blockCommand("c1", .size(30))
        XCTAssertEqual(screenState(model).selectedBlockID, "c1", "a document change keeps the selection")
        await model.selectBlock("s1")
        XCTAssertEqual(model.selectedBlockID, "s1")
        await model.selectBlock("gone")
        XCTAssertEqual(model.selectedBlockID, "s1")
        await model.selectBlock("")
        XCTAssertEqual(screenState(model).selectedBlockID, "")
        XCTAssertEqual(actions.savedDocuments.count, 0, "selecting saves nothing (D31)")
    }

    /// D8: only a selected text block is typed; a scripture's words and a spacer never are.
    func testOnlyASelectedTextBlockIsTyped() async {
        let (model, _) = editing()
        model.typeBlock("n1")
        XCTAssertEqual(model.typingBlockID, "", "a second tap types, not a first")
        await model.selectBlock("s1"); model.typeBlock("s1")
        XCTAssertEqual(model.typingBlockID, "")
        let words = model.document.flow!.blocks[1].text
        await model.blockCommand("s1", .text("Changed"))
        XCTAssertEqual(model.document.flow!.blocks[1].text, words)
        await model.selectBlock("n1"); model.typeBlock("n1")
        XCTAssertEqual(screenState(model).typingBlockID, "n1")
    }

    /// D32: selecting another block ends typing as Done does, and saves once.
    func testSelectingAnotherBlockEndsTypingAndSaves() async {
        let (model, actions) = editing()
        await model.selectBlock("n1"); model.typeBlock("n1")
        await model.blockCommand("n1", .text("Changed"))
        XCTAssertEqual(actions.savedDocuments.count, 0, "no save per keystroke")
        await model.selectBlock("c1")
        XCTAssertEqual([model.selectedBlockID, model.typingBlockID], ["c1", ""])
        XCTAssertEqual(actions.savedDocuments.map { $0.flow!.blocks[2].text }, ["Changed"])
    }

    // MARK: Typing

    /// D31: Done saves once; Cancel restores that block's text alone and saves nothing.
    func testTypingCommitsOnceAndCancelRestoresOnlyThatBlock() async {
        let (model, actions) = editing()
        await model.pageCommand(.padding(48))
        await model.selectBlock("n1"); model.typeBlock("n1")
        await model.blockCommand("n1", .text("Changed"))
        await model.cancel()
        XCTAssertEqual(model.document.flow!.blocks[2].text, "A thought")
        XCTAssertEqual(model.document.flow!.padding, 48)
        let before = actions.savedDocuments.count
        model.typeBlock("n1")
        await model.blockCommand("n1", .text("Changed"))
        await model.done()
        XCTAssertEqual(actions.savedDocuments.count, before + 1)
        XCTAssertEqual(actions.savedDocuments.last!.flow!.blocks[2].text, "Changed")
    }

    /// D31: Cancel saves nothing and keeps a restyle made while typing; a report that lands after it changes nothing.
    func testCancelSavesNothingKeepsTheRestyleAndIgnoresALateKeystroke() async {
        let (model, actions) = editing()
        await model.selectBlock("n1"); model.typeBlock("n1")
        await model.blockCommand("n1", .text("Changed"))
        await model.blockCommand("n1", .size(30))
        await model.cancel()
        await model.blockCommand("n1", .text("Changed late"))
        let note = model.document.flow!.blocks[2]
        XCTAssertEqual(note.text, "A thought")
        XCTAssertEqual(note.size, 30)
        XCTAssertEqual(actions.savedDocuments.count, 0)
        XCTAssertEqual([model.selectedBlockID, model.typingBlockID], ["n1", ""])
    }

    /// D31: Done while typing ends the edit; it does not leave the page.
    func testDoneWhileTypingStaysOnThePage() async {
        let (model, _) = editing()
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        await model.selectBlock("n1"); model.typeBlock("n1")
        await model.blockCommand("n1", .text("Changed"))
        await model.done()
        XCTAssertEqual(nav.pops, 0)
        XCTAssertEqual(model.typingBlockID, "")
    }

    // MARK: Adding

    /// D11: a tap in a gap adds a text there, and an untouched one goes when deselected.
    func testAnEmptyInsertedBlockGoesWhenDeselected() async {
        let (model, _) = editing()
        await model.insertBlock(atGap: 1)
        XCTAssertEqual(model.document.flow!.blocks[1].id, model.typingBlockID)
        await model.selectBlock("")
        XCTAssertEqual(model.document.flow!.blocks.map(\.id), ["c1", "s1", "n1"])
    }

    /// D11: ✓, leaving and Done drop an added block holding only spaces; nothing is saved for it.
    func testAnEmptyAddedBlockGoesOnEveryWayOut() async {
        for leave in ["check", "back", "done"] {
            let (model, actions) = editing()
            await model.pageCommand(.addText)
            await model.blockCommand(model.typingBlockID, .text("  \n"))
            switch leave {
            case "check": await model.exitEdit()
            case "back": await model.back()
            default: await model.done()
            }
            XCTAssertEqual(ids(model), ["c1", "s1", "n1"], leave)
            XCTAssertEqual([model.selectedBlockID, model.typingBlockID], ["", ""], leave)
            XCTAssertEqual(actions.savedDocuments.count, 0, leave)
        }
    }

    /// D10, D25: Add text goes last, selected and open for typing; Cancel removes it whatever was typed.
    func testAddTextAppendsSelectsAndTypesAndCancelRemovesIt() async {
        let (model, actions) = editing()
        await model.pageCommand(.addText)
        let added = model.document.flow!.blocks[3]
        XCTAssertEqual([added.kind.rawValue, added.role ?? ""], ["text", "body"])
        XCTAssertEqual([model.selectedBlockID, model.typingBlockID], [added.id, added.id])
        await model.blockCommand(added.id, .text("Typed"))
        await model.cancel()
        XCTAssertEqual(ids(model), ["c1", "s1", "n1"])
        XCTAssertEqual(model.selectedBlockID, "")
        XCTAssertEqual(actions.savedDocuments.count, 0)
    }

    /// D11: a text that was already on the page is the leader's to empty.
    func testAnExistingBlockLeftEmptyStays() async {
        let (model, _) = editing()
        await model.selectBlock("n1"); model.typeBlock("n1")
        await model.blockCommand("n1", .text(""))
        await model.selectBlock("")
        XCTAssertEqual(ids(model), ["c1", "s1", "n1"])
    }

    /// D25: Add spacer goes last at 48, selected, with no keyboard.
    func testAddSpacerAppendsAndSelects() async {
        let (model, _) = editing()
        await model.pageCommand(.addSpacer)
        let added = model.document.flow!.blocks[3]
        XCTAssertEqual(added.kind, .spacer)
        XCTAssertEqual(added.height, 48)
        XCTAssertEqual([model.selectedBlockID, model.typingBlockID], [added.id, ""])
    }

    /// D20: at 40 blocks the Add flags are off and every way of adding does nothing.
    func testAFullPageRefusesEveryAdd() async {
        let full = Self.blockDoc.updating { raw in
            guard case .array(let blocks)? = raw[path: ["content", "blocks"]] else { return }
            raw[path: ["content", "blocks"]] = .array(blocks + (0..<37).map {
                .object(["id": .string("g\($0)"), "kind": .string("spacer"), "height": .number(8)])
            })
        }
        let (model, _) = editing(full)
        XCTAssertFalse(screenState(model).canAddBlock || screenState(model).canAddVerse)
        XCTAssertTrue(screenState(bibleModel()).canAddBlock && screenState(bibleModel()).canAddVerse)
        await model.pageCommand(.addText)
        await model.pageCommand(.addSpacer)
        await model.insertBlock(atGap: 1)
        XCTAssertEqual(model.document, full)
        XCTAssertEqual(model.selectedBlockID, "")
    }

    // MARK: Styling, ordering, deleting

    /// D9, D12, D25, D31: these change the buffer alone; the header's Done saves them together.
    func testStyleAndOrderWaitForDone() async {
        let (model, actions) = editing()
        await model.blockCommand("c1", .alignment("center"))
        await model.blockCommand("n1", .moveUp)
        await model.pageCommand(.addSpacer)
        let spacer = model.selectedBlockID
        await model.blockCommand(spacer, .spacerHeight(96))
        await model.pageCommand(.verticalAlignment("center"))
        await model.exitEdit()
        XCTAssertEqual(actions.savedDocuments.count, 0)
        await model.done()
        let saved = actions.savedDocuments[0].flow!
        XCTAssertEqual(saved.blocks.map(\.id), ["c1", "n1", "s1", spacer])
        XCTAssertEqual(saved.blocks[0].alignment, "center")
        XCTAssertEqual(saved.blocks[3].height, 96)
        XCTAssertEqual(saved.verticalAlignment, .center)
    }

    /// D31: Back saves a waiting restyle.
    func testBackSavesAWaitingRestyle() async {
        let (model, actions) = editing()
        await model.blockCommand("n1", .moveUp)
        await model.back()
        XCTAssertEqual(actions.savedDocuments.map { $0.flow!.blocks.map(\.id) }, [["c1", "n1", "s1"]])
    }

    /// D8: every style of the edit bar is written to the one block; no other block changes.
    func testEveryStyleIsWrittenToItsBlockAlone() async {
        let (model, _) = editing()
        let before = model.document.flow!.blocks
        for command: ActivitiesEditorScreen.BlockCommand in [.face("serif"), .weight(700), .size(30), .lineHeight(1.5499),
                                                             .color("#FFCC00"), .alignment("right"), .verseNumbers("inline")] {
            await model.blockCommand("s1", command)
        }
        let block = model.document.flow!.blocks[1]
        XCTAssertEqual([block.font, block.color, block.alignment, block.verseNumbers.rawValue], ["serif", "#FFCC00", "right", "inline"])
        XCTAssertEqual(block.weight, 700)
        XCTAssertEqual([block.size, block.lineHeight ?? 0], [30, 1.5])
        XCTAssertEqual(model.document.flow!.blocks[0], before[0])
        XCTAssertEqual(model.document.flow!.blocks[2], before[2])
        await model.blockCommand("c1", .moveDown)
        XCTAssertEqual(ids(model), ["s1", "c1", "n1"])
    }

    /// D33: a text goes at once; a scripture asks, then goes with its passage.
    func testDeletingScriptureAsksAndTextDoesNot() async {
        let (model, actions) = editing()
        await model.blockCommand("n1", .delete)
        XCTAssertEqual(actions.savedDocuments.count, 1)
        await model.blockCommand("s1", .delete)
        XCTAssertTrue(model.isDeleteConfirmationOpen)
        XCTAssertEqual(model.document.passages.count, 1)
        await model.confirmDelete()
        XCTAssertEqual(model.document.flow!.blocks.map(\.id), ["c1"])
        XCTAssertTrue(model.document.passages.isEmpty)
    }

    /// D31, D33: the confirmed delete saves once and drops the selection; a cancelled one changes nothing.
    func testAConfirmedDeleteSavesAndACancelledOneDoesNot() async {
        let (model, actions) = editing()
        await model.selectBlock("s1")
        await model.blockCommand("s1", .delete)
        XCTAssertEqual(model.presentation, .delete(BiblePassageMenu.deleteConfirmation))
        model.cancelPresentation()
        await model.confirmDelete()
        XCTAssertEqual(ids(model), ["c1", "s1", "n1"])
        XCTAssertEqual(actions.savedDocuments.count, 0)
        await model.blockCommand("s1", .delete)
        await model.confirmDelete()
        XCTAssertEqual(actions.savedDocuments.count, 1)
        XCTAssertEqual(model.selectedBlockID, "")
    }

    /// Deleting the block being typed ends the typing with it, in one save.
    func testDeletingTheTypedBlockEndsTyping() async {
        let (model, actions) = editing()
        await model.selectBlock("n1"); model.typeBlock("n1")
        await model.blockCommand("n1", .delete)
        XCTAssertEqual([model.selectedBlockID, model.typingBlockID], ["", ""])
        XCTAssertEqual(actions.savedDocuments.count, 1)
    }

    // MARK: Highlighting

    /// D8, D27: Preview takes no command; a highlight saves when the mode ends.
    func testPreviewIgnoresBlockCommandsAndHighlightsSaveOnEnd() async {
        let preview = bibleModel()
        await preview.blockCommand("n1", .delete)
        XCTAssertEqual(preview.document.flow!.blocks.count, 3)
        let (model, actions) = editing()
        await model.selectBlock("s1")
        await model.blockCommand("s1", .highlight)
        await model.blockCommand("s1", .highlightRange(start: 0, end: 7))
        XCTAssertEqual(model.document.flow!.blocks[1].highlights.map(\.end), [7])
        await model.endHighlighting()
        XCTAssertEqual(actions.savedDocuments.count, 1)
    }

    /// D27: every other way in is closed in Preview too.
    func testPreviewIgnoresSelectingAddingAndPageCommands() async {
        let model = bibleModel()
        let before = model.document
        await model.selectBlock("n1")
        model.typeBlock("n1")
        await model.insertBlock(atGap: 0)
        for command: ActivitiesEditorScreen.PageCommand in [.addText, .addSpacer, .padding(48), .verticalAlignment("center")] {
            await model.pageCommand(command)
        }
        model.tapEmpty(at: CGPoint(x: 220, y: 600))
        XCTAssertEqual(model.document, before)
        XCTAssertEqual([model.selectedBlockID, model.typingBlockID], ["", ""])
        XCTAssertEqual(model.editingIndex, -1)
    }

    /// D8: the mode names the scripture block; a text block has none.
    func testHighlightEntersHighlightingOnTheScriptureBlock() async {
        let (model, _) = editing()
        await model.blockCommand("n1", .highlight)
        XCTAssertNil(model.highlightingObjectID)
        await model.selectBlock("s1")
        await model.blockCommand("s1", .highlight)
        let s = screenState(model)
        XCTAssertEqual(s.editorMode, "highlighting")
        XCTAssertEqual(s.highlightingObjectID, "s1")
        XCTAssertEqual(s.typingBlockID, "")
    }

    /// D8: a range inside a highlight removes it; one past the words, or outside the mode, changes nothing.
    func testAHighlightRangeTogglesAHighlight() async {
        let (model, _) = editing()
        func count() -> Int { model.document.flow!.blocks[1].highlights.count }
        await model.blockCommand("s1", .highlightRange(start: 0, end: 7))
        XCTAssertEqual(count(), 0, "not highlighting yet")
        await model.blockCommand("s1", .highlight)
        await model.blockCommand("s1", .highlightRange(start: 0, end: 9999))
        XCTAssertEqual(count(), 0)
        await model.blockCommand("s1", .highlightRange(start: 0, end: 7))
        XCTAssertEqual(count(), 1)
        XCTAssertEqual(screenState(model).selectedHighlightID, model.document.flow!.blocks[1].highlights[0].id)
        await model.blockCommand("s1", .highlightRange(start: 2, end: 5))
        XCTAssertEqual(count(), 0)
    }

    /// The Selection row's trash removes the highlight just added.
    func testTheSelectionRowsTrashRemovesTheBlocksHighlight() async {
        let (model, _) = editing()
        await model.blockCommand("s1", .highlight)
        await model.blockCommand("s1", .highlightRange(start: 0, end: 7))
        await model.deleteSelectedHighlight()
        XCTAssertTrue(model.document.flow!.blocks[1].highlights.isEmpty)
        XCTAssertEqual(model.selectedHighlightID, "")
    }

    /// D31: the header's Cancel puts the block's highlights back and saves nothing; Done saves and stays.
    func testCancelAndDoneWhileHighlighting() async {
        let (model, actions) = editing()
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        await model.blockCommand("s1", .highlight)
        await model.blockCommand("s1", .highlightRange(start: 0, end: 7))
        await model.cancel()
        XCTAssertNil(model.highlightingObjectID)
        XCTAssertTrue(model.document.flow!.blocks[1].highlights.isEmpty)
        XCTAssertEqual(actions.savedDocuments.count, 0)
        await model.blockCommand("s1", .highlight)
        await model.blockCommand("s1", .highlightRange(start: 0, end: 7))
        await model.done()
        XCTAssertNil(model.highlightingObjectID)
        XCTAssertEqual(actions.savedDocuments.count, 1)
        XCTAssertEqual(nav.pops, 0)
    }

    // MARK: Passages (Task 13 gives these their pickers)

    func testAddVerseAndChangePassageDoNothingYet() async {
        let (model, actions) = editing()
        let nav = RecordingEditorNavigator()
        model.navigator = nav
        let before = model.document
        await model.pageCommand(.addVerse)
        await model.blockCommand("s1", .changePassage)
        await model.changePassage(pick: Self.pick16to21)
        XCTAssertEqual(model.document, before)
        XCTAssertTrue(nav.pushed.isEmpty && nav.pushedTogether.isEmpty && actions.savedDocuments.isEmpty)
    }

    func testTheChangeConfirmationCountsTheHighlights() {
        let one = BiblePassageMenu.changeConfirmation(removed: 1)
        XCTAssertEqual([one.title, one.confirm, one.cancel], ["Change passage?", "Change", "Cancel"])
        XCTAssertEqual(one.message, "1 highlight is outside the new passage and will be removed")
        XCTAssertEqual(BiblePassageMenu.changeConfirmation(removed: 2).message, "2 highlights are outside the new passage and will be removed")
    }

    // MARK: Leaving the page

    /// D26, D32: Discard goes back to the saved page with nothing selected; a chip change resets to Preview.
    func testDiscardAndAnotherPageDropTheSelection() async {
        let (model, _) = editing()
        await model.pageCommand(.addSpacer)
        model.discard()
        XCTAssertEqual(ids(model), ["c1", "s1", "n1"])
        XCTAssertEqual(model.selectedBlockID, "")
        await model.selectBlock("n1"); model.typeBlock("n1")
        model.open(ContentActivity(id: "b2", lessonVersionId: "v", activityKey: "k2", position: 1, kind: "bible", title: "John",
                                   document: Self.bibleDoc, estimatedSeconds: nil))
        XCTAssertEqual([model.selectedBlockID, model.typingBlockID], ["", ""])
        XCTAssertEqual(model.pageMode, .preview)
    }
}
