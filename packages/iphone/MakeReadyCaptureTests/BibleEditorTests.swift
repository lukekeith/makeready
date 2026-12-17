import XCTest
@testable import MakeReady

/// activity-preview-edit: a Bible page is a stack of blocks — Preview and Edit, selection, typing, block and page
/// commands, deleting and highlighting by block, adding and changing passages, and the title that follows the first.
/// Decision numbers are activity-preview-edit's.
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
    static let pick1to2 = pick(1, 2)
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

    /// `blockDoc` with "eternal life" highlighted in `s1`.
    static var highlightedDoc: ActivityDocument {
        blockDoc.updating { $0[path: ["content", "blocks", .index(1), "highlights"]] = bibleDoc.raw[path: ["content", "blocks", .index(1), "highlights"]] }
    }

    /// `blockDoc` with a second passage, John 3:1-2, after the note: the citation `c2` and the scripture `s2`.
    static var twoPassageDoc: ActivityDocument {
        BibleFlowEditing.addVerse(pick1to2, in: blockDoc).updating { raw in
            raw[path: ["content", "blocks", .index(3), "id"]] = .string("c2")
            raw[path: ["content", "blocks", .index(4), "id"]] = .string("s2")
        }
    }

    /// Records the changes' PUTs.
    private let stub = BibleSaveTests.Stub()

    private func bibleModel(_ doc: ActivityDocument? = nil, actions: ScriptedActivityActions? = nil) -> ActivitiesEditorContainer.Model {
        ActivitiesEditorContainer.Model(activityId: "a1", activityKey: "k1", document: doc ?? Self.blockDoc, lessonId: "l1",
                                        lessonVersionId: "v", kind: "bible", actions: actions ?? ScriptedActivityActions(),
                                        newActivityActions: stub.actions, log: { _, _ in })
    }

    private func twoPassageModel() -> ActivitiesEditorContainer.Model { editing(Self.twoPassageDoc).0 }

    /// Puts an activity in the app's store until the test ends: the editor reads the open one's title, and the lesson's
    /// other passages, from there.
    private func store(_ id: String, title: String, document: ActivityDocument) {
        AppState.shared.activities.upsert(ContentActivity(id: id, lessonVersionId: "v", activityKey: "k-\(id)", position: 0, kind: "bible",
                                                          title: title, document: document, estimatedSeconds: nil))
        addTeardownBlock { @MainActor in AppState.shared.activities.remove(id) }
    }

    /// `bibleModel` in Edit, with the actions that record its saves.
    private func editing(_ doc: ActivityDocument? = nil,
                         actions: ScriptedActivityActions? = nil) -> (ActivitiesEditorContainer.Model, ScriptedActivityActions) {
        let actions = actions ?? ScriptedActivityActions()
        let model = bibleModel(doc, actions: actions)
        model.enterEdit(at: .zero)
        return (model, actions)
    }

    private func screenState(_ model: ActivitiesEditorContainer.Model) -> ActivitiesEditorScreen.State {
        ActivitiesEditorContainer.screenState(model, app: AppState())
    }

    private func state(_ doc: ActivityDocument, kind: String) -> ActivitiesEditorScreen.State {
        ActivitiesEditorMapper.state(document: doc, media: [:], slides: [], activeID: "a1", kind: kind, catalogue: .builtIn)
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
        XCTAssertTrue(s.blockPage)
        XCTAssertFalse(s.showsEffectsTool)
        XCTAssertTrue(s.objectIDs.isEmpty && s.objectTexts.isEmpty)
        XCTAssertEqual(s.blocks.map(\.kind), ["text", "scripture"])
        XCTAssertFalse(state(Self.textDoc, kind: "text").blockPage)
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

    /// D24, D31: Highlight then Cancel puts back exactly what was stored — no key added, no field this build can't read lost.
    func testCancellingAHighlightLeavesTheStoredHighlightsAsTheyWere() async {
        let path: [JSONPathComponent] = ["content", "blocks", .index(1), "highlights"]
        let absent = Self.blockDoc.updating { $0[path: path] = nil }
        let unknown = Self.blockDoc.updating {
            $0[path: path] = .array([.object(["id": .string("h1"), "start": .number(0), "end": .number(3), "note": .string("kept")])])
        }
        for doc in [absent, unknown] {
            for toggles in [false, true] {
                let (model, _) = editing(doc)
                await model.blockCommand("s1", .highlight)
                if toggles { await model.blockCommand("s1", .highlightRange(start: 4, end: 7)) }
                await model.cancel()
                XCTAssertEqual(model.document, doc)
                XCTAssertFalse(screenState(model).canSave)
            }
        }
    }

    // MARK: Adding a passage (D6, D20, D31)

    func testAddVerseSavesAtOnceAndStaysInEdit() async {
        let (model, actions) = editing()
        await model.addVerse(pick: Self.pick1to2)
        XCTAssertEqual(actions.savedDocuments.count, 1)
        XCTAssertEqual(model.document.passages.count, 2)
        XCTAssertEqual(model.pageMode, .edit)
        XCTAssertEqual(model.selectedBlockID, model.document.flow!.blocks.last!.id)
        XCTAssertEqual(actions.savedTitles, [nil])
    }

    func testAddVerseOpensThePickerForThisPage() async throws {
        let (model, _) = editing()
        let nav = RecordingEditorNavigator(); model.navigator = nav
        await model.pageCommand(.addVerse)
        guard case .bibleBooks(let flowId)? = nav.pushed.first else { return XCTFail("expected Books") }
        let flow = try XCTUnwrap(AppState.shared.biblePickFlows[flowId])
        XCTAssertEqual(flow.caller, .addToPage(activityId: "a1"))
        XCTAssertEqual(flow.used, model.document.passages)
        XCTAssertNil(flow.initial)
        AppState.shared.endBiblePickFlow(flowId)
    }

    /// D20: `used` is the whole lesson's, and a full page opens no picker and takes no passage.
    func testAddVerseMarksTheLessonsPassagesAndStopsAtTheLimit() async throws {
        store("b2", title: "John 3:1-2", document: BibleScripture.document(for: Self.pick1to2, background: nil))
        let (model, _) = editing()
        let nav = RecordingEditorNavigator(); model.navigator = nav
        await model.pageCommand(.addVerse)
        guard case .bibleBooks(let flowId)? = nav.pushed.first else { return XCTFail("expected Books") }
        XCTAssertEqual(AppState.shared.biblePickFlows[flowId]?.used.map(\.verseStart), [1, 16])
        AppState.shared.endBiblePickFlow(flowId)

        let ten = (0..<9).reduce(Self.blockDoc) { doc, _ in BibleFlowEditing.addVerse(Self.pick1to2, in: doc) }
        let (full, actions) = editing(ten)
        let fullNav = RecordingEditorNavigator(); full.navigator = fullNav
        await full.pageCommand(.addVerse)
        await full.addVerse(pick: Self.pick1to2)
        XCTAssertTrue(fullNav.pushed.isEmpty && actions.savedDocuments.isEmpty)
        XCTAssertEqual(full.document, ten)
    }

    /// D26: Select delivers the pick to the page that asked, still in Edit.
    func testADeliveredPickIsAddedToThePage() async throws {
        let (model, actions) = editing()
        let nav = RecordingEditorNavigator(); model.navigator = nav
        await model.pageCommand(.addVerse)
        let flowId = try XCTUnwrap(model.passageRequest?.flowId)
        BiblePassagePick.shared.deliver(Self.pick1to2, for: flowId)
        await model.receivePassagePick()
        XCTAssertEqual(model.document.passages.map(\.verseStart), [16, 1])
        XCTAssertEqual(actions.savedDocuments.count, 1)
        XCTAssertNil(AppState.shared.biblePickFlows[flowId])
        XCTAssertNil(model.passageRequest)
        XCTAssertEqual(model.pageMode, .edit)
    }

    /// D31: a failed save says so and keeps the new blocks; the alert's Retry saves them.
    func testAFailedAddKeepsTheBlocksAndRetrySavesThem() async {
        let (model, actions) = editing(actions: ScriptedActivityActions(save: [.failure(.other)]))
        await model.addVerse(pick: Self.pick1to2)
        XCTAssertEqual(model.saveError, ActivitiesEditorContainer.Model.saveFailed)
        XCTAssertEqual(model.document.passages.count, 2)
        await model.retry()
        XCTAssertEqual(actions.savedDocuments.map(\.passages.count), [2])
        XCTAssertNil(model.saveError)
    }

    // MARK: Changing one passage (D33)

    /// The Reader opens at the block's own passage, over Books, in one path write.
    func testChangePassageOpensTheReaderAtTheSelectedBlocksPassageOverBooks() async throws {
        store("b2", title: "John 3:16-21", document: BibleScripture.document(for: Self.pick16to21, background: nil))
        let model = twoPassageModel()
        let nav = RecordingEditorNavigator(); model.navigator = nav
        await model.selectBlock("s2")
        await model.blockCommand("s2", .changePassage)
        let flowId = try XCTUnwrap(model.passageRequest?.flowId)
        defer { AppState.shared.endBiblePickFlow(flowId) }
        XCTAssertEqual(nav.pushedTogether, [[.bibleBooks(flowId: flowId), .bibleReader(book: 43, chapter: 3, verse: 1, flowId: flowId)]])
        let flow = try XCTUnwrap(AppState.shared.biblePickFlows[flowId])
        XCTAssertEqual(flow.caller, .change(activityId: "a1"))
        XCTAssertEqual(flow.initial, model.document.passages[1])
        XCTAssertEqual(flow.used.map(\.verseEnd), [21, 18], "the lesson's others, then this page's other passage")
    }

    /// D26: the pick changes the block it was opened for, and that block stays selected.
    func testADeliveredPickChangesItsBlock() async throws {
        let model = twoPassageModel()
        let nav = RecordingEditorNavigator(); model.navigator = nav
        await model.selectBlock("s2")
        await model.blockCommand("s2", .changePassage)
        BiblePassagePick.shared.deliver(Self.pick16to21, for: try XCTUnwrap(model.passageRequest?.flowId))
        await model.receivePassagePick()
        XCTAssertEqual(model.document.passages.map(\.verseEnd), [18, 21])
        XCTAssertEqual([model.selectedBlockID, screenState(model).pageMode], ["s2", "edit"])
    }

    func testChangingTheSecondPassageLeavesTheFirstAlone() async {
        let model = twoPassageModel(), first = model.document.flow!.blocks[1]
        await model.changePassage(pick: Self.pick16to21, ofBlock: "s2")
        XCTAssertEqual(model.document.flow!.blocks[1], first)
        XCTAssertEqual(model.document.passages.map(\.verseEnd), [first.reference!.end.verse, 21])
        XCTAssertEqual(stub.log, ["PUT a1"])
        XCTAssertEqual(stub.titles, [nil])
        XCTAssertFalse(screenState(model).canSave)
    }

    func testALostHighlightAsksBeforeChanging() async {
        let (model, _) = editing(Self.highlightedDoc)
        let before = model.document
        await model.changePassage(pick: Self.pick1to2, ofBlock: "s1")
        XCTAssertTrue(model.isChangeConfirmationOpen)
        XCTAssertEqual(model.document, before)
        XCTAssertEqual(model.presentation, .change(BiblePassageMenu.changeConfirmation(removed: 1)))
        XCTAssertEqual(stub.log, [])
    }

    func testCancellingAChangeKeepsTheDocument() async {
        let (model, _) = editing(Self.highlightedDoc)
        await model.changePassage(pick: Self.pick1to2, ofBlock: "s1")
        model.cancelPresentation()
        await model.confirmChange()
        XCTAssertEqual(model.document, Self.highlightedDoc)
        XCTAssertEqual(stub.log, [])
    }

    func testConfirmingALossyChangeAppliesItAndSaves() async {
        let (model, _) = editing(Self.highlightedDoc)
        await model.changePassage(pick: Self.pick1to2, ofBlock: "s1")
        await model.confirmChange()
        XCTAssertNil(model.presentation)
        XCTAssertEqual(stub.log, ["PUT a1"])
        XCTAssertEqual(model.document.flow!.blocks[1].highlights, [])
        XCTAssertEqual(model.document.passages.map(\.verseStart), [1])
        XCTAssertEqual(model.document.flow!.blocks[0].text, "John 3:1-2")
    }

    func testAChangeThatKeepsEveryHighlightSavesWithoutAsking() async {
        let (model, _) = editing(Self.highlightedDoc)
        await model.changePassage(pick: Self.pick16to21, ofBlock: "s1")
        XCTAssertNil(model.presentation)
        XCTAssertEqual(stub.log, ["PUT a1"])
        XCTAssertEqual(model.document.flow!.blocks[1].highlights.map(\.id), ["h1"])
        XCTAssertEqual(model.document.passages.map(\.verseEnd), [21])
    }

    /// A scripture whose words no longer match its verses can't carry its highlights over: they count as lost.
    func testAChangeAsksWhenTheOldWordsCannotBeMatched() async {
        let odd = Self.highlightedDoc.updating { $0[path: ["content", "blocks", .index(1), "text"]] = .string(Self.v16) }
        let (model, _) = editing(odd)
        await model.changePassage(pick: Self.pick16to21, ofBlock: "s1")
        XCTAssertEqual(model.presentation, .change(BiblePassageMenu.changeConfirmation(removed: 1)))
        await model.confirmChange()
        XCTAssertEqual(model.document.passages.map(\.verseEnd), [21])
    }

    /// D33: a failed change keeps the page and raises the banner; its Retry saves, with what was edited meanwhile.
    func testTheBannersRetrySavesTheChange() async throws {
        AppState.shared.clearErrors()
        defer { AppState.shared.clearErrors() }
        let (model, _) = editing(Self.highlightedDoc)
        stub.failAt = 0
        await model.changePassage(pick: Self.pick16to21, ofBlock: "s1")
        XCTAssertEqual(model.document, Self.highlightedDoc)
        let banner = try XCTUnwrap(AppState.shared.activeSurfacedError)
        XCTAssertEqual(banner.message, "Couldn't change the passage")
        await model.pageCommand(.padding(48))
        let retry = try XCTUnwrap(banner.retry)
        retry()
        for _ in 0..<1000 where stub.log.isEmpty || model.document.passages[0].verseEnd != 21 { await Task.yield() }
        XCTAssertEqual(stub.log, ["PUT a1"])
        XCTAssertEqual(model.document.passages.map(\.verseEnd), [21])
        XCTAssertEqual(model.document.flow!.padding, 48)
        XCTAssertEqual(stub.documents.last, model.document)
    }

    /// An edit made while the change is on its way to the server stays in the buffer.
    func testAnEditMadeDuringAChangeIsKept() async {
        let (model, _) = editing()
        stub.onUpdate = { await model.pageCommand(.padding(48)) }
        await model.changePassage(pick: Self.pick16to21, ofBlock: "s1")
        XCTAssertEqual(model.document.passages.map(\.verseEnd), [21])
        XCTAssertEqual(model.document.flow!.padding, 48)
        XCTAssertTrue(screenState(model).canSave, "the padding is still to save")
    }

    /// D33: Retry asks again when a highlight added since the failure would go too, and not for one already agreed to.
    func testRetryAsksBeforeLosingAHighlightNotAgreedTo() async {
        AppState.shared.clearErrors()
        defer { AppState.shared.clearErrors() }
        let (model, _) = editing(Self.highlightedDoc)
        stub.failAt = 0
        await model.changePassage(pick: Self.pick(17, 18), ofBlock: "s1")
        await model.confirmChange()
        XCTAssertEqual(stub.log, [])
        stub.failAt = 1
        await model.retryChange()
        XCTAssertNil(model.presentation, "the loss was agreed to")
        await model.blockCommand("s1", .highlight)
        await model.blockCommand("s1", .highlightRange(start: 0, end: 3))
        await model.endHighlighting()
        await model.retryChange()
        XCTAssertEqual(model.presentation, .change(BiblePassageMenu.changeConfirmation(removed: 2)))
        XCTAssertEqual(stub.log, [])
        await model.confirmChange()
        XCTAssertEqual(stub.log, ["PUT a1"])
        XCTAssertEqual(model.document.passages.map(\.verseStart), [17])
    }

    /// Highlighting begun while a change is in flight: Cancel puts the highlights back where the new words have them.
    func testCancellingAHighlightBegunDuringAChangeFitsTheNewWords() async {
        let doc = BibleFlowEditing.replacePassage(ofBlock: "s1", with: Self.pick(17, 18),
                                                  highlights: [TextObject.Highlight(id: "h1", start: 0, end: 7)], in: Self.blockDoc)
        let (model, _) = editing(doc)
        stub.onUpdate = { await model.blockCommand("s1", .highlight) }
        await model.changePassage(pick: Self.pick(16, 18), ofBlock: "s1")
        XCTAssertEqual(model.highlightingObjectID, "s1")
        await model.cancel()
        let verse17 = Self.v16.utf16.count + 1
        XCTAssertEqual(model.document.flow!.blocks[1].highlights.map { [$0.start, $0.end] }, [[verse17, verse17 + 7]])
    }

    /// A change refused because the draft was published goes to the new draft's copy, as every other save does.
    func testAChangeOnAPublishedDraftGoesToTheNewDraft() async {
        AppState.shared.clearErrors()
        defer { AppState.shared.clearErrors() }
        let (model, _) = editing(actions: ScriptedActivityActions(draft: .withActivity(id: "a2", key: "k1")))
        stub.failAt = 0
        stub.failure = ActivityActionsError.notDraft
        await model.changePassage(pick: Self.pick16to21, ofBlock: "s1")
        XCTAssertEqual(stub.log, ["PUT a2"])
        XCTAssertEqual(model.activityId, "a2")
        XCTAssertEqual(model.document.passages.map(\.verseEnd), [21])
        XCTAssertNil(AppState.shared.activeSurfacedError)
    }

    // MARK: The title (D34)

    func testTheTitleFollowsTheFirstPassageOnSave() async {
        for (stored, expected) in [("John 3:16-18", "John 3:1-2"), ("Grace", nil)] as [(String, String?)] {
            store("a1", title: stored, document: Self.twoPassageDoc)
            let (model, actions) = editing(Self.twoPassageDoc)
            await model.blockCommand("s1", .delete); await model.confirmDelete()
            XCTAssertEqual(actions.savedTitles.last!, expected)
            XCTAssertEqual(actions.savedDocuments.last!.raw[path: ["fallback", "title"]], .string("John 3:1-2"))
            XCTAssertFalse(screenState(model).canSave, "the title written on the way out is in the buffer too")
        }
    }

    /// The change's PUT carries the title too.
    func testAChangedFirstPassageSavesItsTitle() async {
        store("a1", title: "John 3:16-18", document: Self.blockDoc)
        let (model, _) = editing()
        await model.changePassage(pick: Self.pick16to21, ofBlock: "s1")
        XCTAssertEqual(stub.titles, ["John 3:16-21"])
        XCTAssertEqual(model.document.raw[path: ["fallback", "title"]], .string("John 3:16-21"))
    }

    /// A page with no scripture has no previous reference: a stored title that reads as one follows the added passage.
    func testAPassageAddedToAPageWithoutOneReplacesAReferenceTitle() async {
        let bare = BibleFlowEditing.remove("s1", in: Self.blockDoc)
        store("a1", title: "John 3:16-18", document: bare)
        let (model, actions) = editing(bare)
        await model.addVerse(pick: Self.pick1to2)
        XCTAssertEqual(actions.savedTitles, ["John 3:1-2"])
    }

    /// A title that is not a reference stays when a passage is added to a page without one.
    func testAPassageAddedToAPageWithoutOneKeepsATitleThatIsNotAReference() async {
        let bare = BibleFlowEditing.remove("s1", in: Self.blockDoc)
        store("a1", title: "Reading", document: bare)
        let (model, actions) = editing(bare)
        await model.addVerse(pick: Self.pick1to2)
        XCTAssertEqual(actions.savedTitles, [nil])
    }

    /// A save that failed leaves the next one comparing with what the server holds.
    func testTheTitleStillFollowsAfterAFailedSave() async {
        store("a1", title: "John 3:16-18", document: Self.twoPassageDoc)
        let (model, actions) = editing(Self.twoPassageDoc, actions: ScriptedActivityActions(save: [.failure(.other)]))
        await model.blockCommand("s1", .delete); await model.confirmDelete()
        await model.changePassage(pick: Self.pick16to21, ofBlock: "s2")
        XCTAssertEqual(stub.titles, ["John 3:16-21"])
        XCTAssertEqual(stub.documents.last?.raw[path: ["fallback", "title"]], .string("John 3:16-21"))
        XCTAssertEqual(actions.savedTitles, ["John 3:1-2"])
    }

    // MARK: A rail closing (D31)

    /// The save a closing rail starts holds the page as it was then, not the block added right after it — with the
    /// server free, and with another save still on its way.
    func testARailClosingSavesThePageAsItWasThen() async {
        for busy in [false, true] {
            let (model, actions) = editing(actions: ScriptedActivityActions(saveDelayNanoseconds: 50_000_000))
            var earlier: Task<Void, Never>?
            if busy {
                await model.pageCommand(.padding(48))
                earlier = Task { await model.endHighlighting() }
                while actions.savedIds.isEmpty { await Task.yield() }
            }
            model.changeBackground(.colour("#112233"))
            let close = Task { await model.closePageRails() }
            let add = Task { await model.pageCommand(.addText) }
            await earlier?.value; await close.value; await add.value
            XCTAssertEqual(actions.savedDocuments.last!.flow!.blocks.map(\.id), ["c1", "s1", "n1"], "busy: \(busy)")
            XCTAssertEqual(actions.savedDocuments.last!.background.color, "#112233")
            XCTAssertEqual(actions.savedIds.count, busy ? 2 : 1)
            XCTAssertEqual(actions.maxConcurrentSaves, 1)
            XCTAssertEqual(model.document.flow!.blocks.count, 4)
        }
    }

    /// A rail that closes on a page already on its way to the server saves nothing more.
    func testARailClosingDuringTheSameSaveAddsNone() async {
        let (model, actions) = editing(actions: ScriptedActivityActions(saveDelayNanoseconds: 50_000_000))
        await model.pageCommand(.padding(48))
        let earlier = Task { await model.endHighlighting() }
        while actions.savedIds.isEmpty { await Task.yield() }
        await model.closePageRails()
        await earlier.value
        XCTAssertEqual(actions.savedIds.count, 1)
    }

    /// D31, D33: a rail that closes while a passage change is on its way never sends the old passage over it: an
    /// untouched rail saves nothing, a changed one saves the new passage with it.
    func testARailClosingDuringAPassageChangeKeepsTheNewPassage() async {
        for recolours in [false, true] {
            store("a1", title: "John 3:16-18", document: Self.blockDoc)
            let (model, actions) = editing()
            var close: Task<Void, Never>?
            stub.onUpdate = {
                if recolours { model.changeBackground(.colour("#112233")) }
                close = Task { await model.closePageRails() }
                for _ in 0..<20 { await Task.yield() }
            }
            await model.changePassage(pick: Self.pick16to21, ofBlock: "s1")
            await close?.value
            XCTAssertNotNil(close)
            XCTAssertEqual(stub.documents.last!.passages.map(\.verseEnd), [21])
            XCTAssertEqual(actions.savedDocuments.map { $0.passages.map(\.verseEnd) }, recolours ? [[21]] : [])
            XCTAssertEqual(actions.savedDocuments.last ?? stub.documents.last, model.document)
            XCTAssertEqual(model.document.raw[path: ["fallback", "title"]], .string("John 3:16-21"))
            XCTAssertFalse(screenState(model).canSave)
        }
    }

    /// D34: a rail that closes while a delete is saving the next passage's title leaves that title alone.
    func testARailClosingDuringADeleteKeepsTheNewTitle() async {
        let (model, actions) = editing(Self.twoPassageDoc, actions: ScriptedActivityActions(saveDelayNanoseconds: 50_000_000))
        await model.blockCommand("s1", .delete)
        let delete = Task { await model.confirmDelete() }
        while actions.savedIds.isEmpty { await Task.yield() }
        await model.closePageRails()
        await delete.value
        XCTAssertEqual(actions.savedIds.count, 1)
        XCTAssertEqual(actions.savedDocuments.last!.raw[path: ["fallback", "title"]], .string("John 3:1-2"))
        XCTAssertEqual(model.document.raw[path: ["fallback", "title"]], .string("John 3:1-2"))
        XCTAssertFalse(screenState(model).canSave)
    }

    // MARK: The confirmation's words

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

    // MARK: Bible themes (bible-themes D3, D5, D7, D8, D10)

    /// A themeable page: John 3:1-`verses`, as the picker writes it.
    private func themeableDocument(verses: Int) -> ActivityDocument {
        BibleScripture.document(for: Self.pick(1, verses), background: nil)
    }

    private func withThemeId(_ doc: ActivityDocument, _ id: String) -> ActivityDocument {
        doc.updating { $0[path: ["theme", "id"]] = .string(id) }
    }

    /// D7, D10: a known theme resolves its style at the page's tier; an unknown id draws none yet still owns the tools.
    func testMapperThemesAndNarrowsAThemedPage() {
        let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "highlighter")!, to: themeableDocument(verses: 3), in: .builtIn)
        XCTAssertEqual(ActivitiesEditorMapper.flowTheme(for: themed, in: .builtIn)?.verseStyle, .pill)
        XCTAssertEqual(ActivitiesEditorMapper.flowTheme(for: themed, in: .builtIn)?.citePlacement, .badge)
        let future = withThemeId(themeableDocument(verses: 3), "future-theme")
        XCTAssertNil(ActivitiesEditorMapper.flowTheme(for: future, in: .builtIn))
        XCTAssertTrue(state(future, kind: "bible").bibleThemed)
        XCTAssertFalse(state(themeableDocument(verses: 3), kind: "bible").bibleThemed)
        XCTAssertEqual(state(themed, kind: "bible").flowTheme?.verseStyle, .pill)
        XCTAssertNil(state(themeableDocument(verses: 3), kind: "bible").flowTheme)
    }

    /// D3, D7: the player draws the page's theme at its tier; an id this build doesn't know draws saved styles only.
    func testPlayerDrawsTheTheme() {
        let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: themeableDocument(verses: 1), in: .builtIn)
        XCTAssertEqual(ActivityViewerMapper.playerState(themed).pageFlowThemes.first??.quoteMarks, true)
        let future = withThemeId(themeableDocument(verses: 1), "future-theme")
        XCTAssertNil(ActivityViewerMapper.playerState(future).pageFlowThemes.first.flatMap { $0 })
    }

    /// Final review 4 (activities-editor §61.1): the renderers get what the role pairing needs — the editor's blocks
    /// their role, the player each object's role, the spacer before it and the page's vertical alignment — and body
    /// text above a passage is never its citation; a spacer between keeps a citation unpaired.
    func testRenderersGetTheRolesAndSpacersThePairingNeeds() throws {
        let themed = BibleTheming.apply(BibleThemeCatalog.theme(id: "redletter")!, to: themeableDocument(verses: 1), in: .builtIn)
        let inserted = BibleFlowEditing.insertText(atGap: 0, in: themed)
        let bodyAbove = BibleFlowEditing.apply(.text("A thought"), toBlock: inserted.id, in: inserted.document)
        XCTAssertEqual(state(bodyAbove, kind: "bible").blocks.map(\.role), ["body", nil, "citation"])
        let player = ActivityViewerMapper.playerState(bodyAbove)
        XCTAssertEqual(player.objectRoles, ["body", "", "citation"])
        XCTAssertEqual(player.objectSpacersBefore, [false, false, false])
        XCTAssertEqual(player.pageVerticalAlignments.first, "center")
        XCTAssertEqual(ActivityThumbnail.flowCitationPositions(of: bodyAbove), [2])

        let spacer = BibleFlowEditing.appendSpacer(in: themed)
        let spaced = BibleFlowEditing.move(spacer.id, by: -1, in: spacer.document)
        XCTAssertEqual(try XCTUnwrap(spaced.flow).blocks.map(\.kind), [.scripture, .spacer, .text])
        XCTAssertEqual(ActivityViewerMapper.playerState(spaced).objectSpacersBefore, [false, true])
        XCTAssertEqual(ActivityThumbnail.flowCitationPositions(of: spaced), [])
    }

    /// D5: Blank slate, then the 24, each card this page themed.
    func testThemeCardsAreBlankThenTheTwentyFour() async {
        let (model, _) = editing(themeableDocument(verses: 1))
        model.loadStock = {}
        model.seedImages = { _ in }
        await model.openBibleThemeSheet()
        let items = ActivitiesEditorContainer.bibleThemeSheetItems(.builtIn)
        XCTAssertEqual(items.count, 25)
        XCTAssertEqual(items.first?.id, "blank")
        XCTAssertEqual(items.last?.id, "minimal")
        XCTAssertEqual(model.bibleThemeCards.count, 25)
        XCTAssertEqual(model.bibleThemeCards[items[1].id]?.document.themeId, items[1].id)
        XCTAssertNil(model.bibleThemeCards["blank"]?.document.themeId)
    }

    /// The Theme tool shows on a Bible page and the sheet's ring follows the page's own id.
    func testTheThemeToolShowsOnABiblePageAndTheSheetRingsItsTheme() {
        XCTAssertTrue(state(themeableDocument(verses: 1), kind: "bible").showsThemeTool)
        let (model, _) = editing(BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: themeableDocument(verses: 1), in: .builtIn))
        XCTAssertEqual(model.bibleThemeSelectedId, "psalter")
        XCTAssertNil(bibleModel(withThemeId(themeableDocument(verses: 1), "future-theme")).bibleThemeSelectedId)
    }

    /// D3, D8: replacing the passage re-counts the verses, so the tier — size, scroll — follows.
    func testChangingThePassageRetiers() async {
        let (model, _) = editing(BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: themeableDocument(verses: 1), in: .builtIn))
        let block = model.document.flow!.blocks.first { $0.kind == .scripture }!
        await model.changePassage(pick: Self.pick(1, 14), ofBlock: block.id)
        XCTAssertEqual(model.document.flow!.blocks.first { $0.kind == .scripture }!.size, 16)
        XCTAssertEqual(ActivitiesEditorMapper.flowTheme(for: model.document, in: .builtIn)?.scrolls, true)
    }

    /// D3, D8: tapping a theme applies it at once to the working copy; Blank slate removes it. Controller ruling: a tap
    /// does NOT save — closing the sheet does, once, however it closes (Done, dim, grabber, escape all call onDone).
    func testSelectingAThemeAppliesAtOnceAndBlankSlateClearsIt() async {
        let (model, actions) = editing(themeableDocument(verses: 3))
        model.loadStock = {}
        model.seedImages = { _ in }
        await model.openBibleThemeSheet()
        XCTAssertTrue(model.themeSheetOpen)
        await model.selectBibleTheme("psalter")
        XCTAssertEqual(model.document.themeId, "psalter")
        XCTAssertEqual(actions.savedDocuments.count, 0)
        await model.selectBibleTheme("blank")
        XCTAssertNil(model.document.themeId)
        await model.selectBibleTheme("redletter")
        await model.closeThemeSheet()
        XCTAssertEqual(actions.savedDocuments.last?.themeId, "redletter")
    }

    /// Controller ruling: a dismissal other than the Done button (dim, grabber, header Done) still saves the applied theme.
    func testDismissingTheSheetAnyOtherWayStillSavesTheTheme() async {
        let (model, actions) = editing(themeableDocument(verses: 3))
        model.loadStock = {}
        model.seedImages = { _ in }
        await model.openBibleThemeSheet()
        await model.selectBibleTheme("psalter")
        XCTAssertEqual(actions.savedDocuments.count, 0)
        await model.done()
        XCTAssertEqual(actions.savedDocuments.last?.themeId, "psalter")
        XCTAssertFalse(model.themeSheetOpen)
    }

    /// Final review 8: ✓ (leaving Edit) with the Themes sheet open closes it and saves the theme it applied.
    func testLeavingEditWithTheSheetOpenSavesTheTheme() async {
        let (model, actions) = editing(themeableDocument(verses: 3))
        model.loadStock = {}
        model.seedImages = { _ in }
        await model.openBibleThemeSheet()
        await model.selectBibleTheme("psalter")
        XCTAssertEqual(actions.savedDocuments.count, 0)
        await model.exitEdit()
        XCTAssertEqual(actions.savedDocuments.last?.themeId, "psalter")
        XCTAssertFalse(model.themeSheetOpen)
    }

    /// Final review 2 (D9, D33): a passage change rewrites its citation on either side — below it on a `bottom` theme
    /// and after Blank slate.
    func testChangingThePassageRewritesTheCitationBelowIt() async {
        for id in ["redletter", "blank"] {
            let (model, _) = editing(BibleTheming.apply(BibleThemeCatalog.theme(id: id)!, to: themeableDocument(verses: 1), in: .builtIn))
            XCTAssertEqual(model.document.flow!.blocks.map(\.kind), [.scripture, .text], id)
            await model.changePassage(pick: Self.pick(1, 2), ofBlock: model.document.flow!.blocks[0].id)
            XCTAssertEqual(model.document.flow!.blocks[1].text, BibleScripture.title(for: Self.pick(1, 2).passage, bookName: "John"), id)
        }
    }

    /// Final review 3 (D9): a passage added to a themed page takes the theme's citation placement — below it on a
    /// `bottom` theme, above it otherwise — and the new passage is selected.
    func testAddingAPassageOrdersItsCitationByTheTheme() async {
        let (bottom, _) = editing(BibleTheming.apply(BibleThemeCatalog.theme(id: "redletter")!, to: themeableDocument(verses: 1), in: .builtIn))
        await bottom.addVerse(pick: Self.pick(16, 17))
        let blocks = bottom.document.flow!.blocks
        XCTAssertEqual(blocks.map(\.kind), [.scripture, .text, .scripture, .text])
        XCTAssertEqual(blocks[3].role, "citation")
        XCTAssertEqual(bottom.selectedBlockID, blocks[2].id)
        let (top, _) = editing(BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: themeableDocument(verses: 1), in: .builtIn))
        await top.addVerse(pick: Self.pick(16, 17))
        XCTAssertEqual(top.document.flow!.blocks.map(\.kind), [.text, .scripture, .text, .scripture])
    }

    /// Adding a passage re-counts the page (D8).
    func testAddingAPassageRetiersAThemedPage() async {
        let (model, _) = editing(BibleTheming.apply(BibleThemeCatalog.theme(id: "psalter")!, to: themeableDocument(verses: 4), in: .builtIn))
        await model.addVerse(pick: Self.pick1to2)
        XCTAssertEqual(BibleTier.of(verseCount: BibleTier.verseCount(in: model.document.flow!)), .long)
        XCTAssertEqual(model.document.flow!.verticalAlignment.rawValue, "top")
    }

    // MARK: theme-artwork — a Bible page's line art in the editor (D8, D9, D10, D13)

    /// `blockDoc` with the Bible theme `themeId`, in Edit.
    private func themedEditing(_ themeId: String) throws -> ActivitiesEditorContainer.Model {
        editing(BibleTheming.apply(try XCTUnwrap(BibleThemeCatalog.theme(id: themeId)), to: Self.blockDoc, in: .builtIn)).0
    }

    func testABiblePageTakesADrawingMovesItRecoloursItAndDeletesIt() async throws {
        let model = try themedEditing("tintteal")
        var state = screenState(model)
        XCTAssertEqual(state.lineArt.map(\.id), ["design"])                      // Teal tint's ring, its implicit default
        XCTAssertEqual(Array(state.bibleTools.prefix(3)), [.theme, .background, .lineArt])
        XCTAssertTrue(state.lineArtToolEnabled)
        let height = state.pageHeight
        model.selectLineArt("design")
        model.editLineArt(.init(id: "design", x: 100, y: 99_999, width: nil, rotation: nil))
        let ring = try XCTUnwrap(model.document.lineArt?.first)
        XCTAssertNil(ring.fromTheme)                                             // D11: the edit clears the mark
        XCTAssertEqual(ring.x, 100)
        XCTAssertEqual(ring.y, Double(height))                                   // D10: held inside the page
        state = screenState(model)
        XCTAssertEqual(state.selectedLineArtID, ring.id)
        XCTAssertEqual(state.designSwatches, LineArtPalette.biblePage(themeId: "tintteal", in: .builtIn))   // D13
        model.setLineArtColor("#112233")
        XCTAssertEqual(model.document.lineArt?.first?.color, "#112233")
        XCTAssertEqual(screenState(model).pageHeight, height)                    // D10: a drawing never moves the page's end
        await model.deleteLineArt(ring.id)
        XCTAssertEqual(model.document.lineArt, [])
        XCTAssertTrue(screenState(model).lineArt.isEmpty)
    }

    func testOneThingIsSelectedAtATimeOnABiblePageAndTheToolStopsAtTwelve() async throws {
        let model = try themedEditing("tintteal")
        await model.selectBlock("n1")
        model.typeBlock("n1")
        XCTAssertEqual(model.typingBlockID, "n1")
        model.selectLineArt("design")                                            // D9: ends the typing and the block's selection
        XCTAssertEqual(model.selectedBlockID, "")
        XCTAssertEqual(model.typingBlockID, "")
        XCTAssertEqual(model.selectedLineArtID, "design")
        await model.selectBlock("s1")                                            // D9: selecting a block deselects the drawing
        XCTAssertNil(model.selectedLineArtID)
        var doc = model.document
        doc.lineArt = (0..<12).map { ThemeArtworkFixture.own("dove", "a\($0)", x: 220, y: 300, width: 200) }
        XCTAssertFalse(screenState(editing(doc).0).lineArtToolEnabled)            // D8, D24: none past 12
    }

    /// D8, line-art-editing D12: a drawing added from the picker lands at x 220, on the middle of what the scrolled page
    /// shows, and is selected.
    func testADrawingAddedOnAScrolledBiblePageLandsOnWhatIsShown() async throws {
        let app = AppState()
        app.lineArt = [LineArtDrawing(key: "dove", name: "Dove", kind: "object", w: 169.7, h: 212, tags: ["peace"],
                                      strokes: [LineArtStroke(d: "M0,0 L1,1", tone: nil, opacity: nil, dash: nil, fill: nil)])]
        let model = editing(Self.john3AllDoc).0
        model.notePageScroll(1000)
        await model.openLineArtPicker(swap: nil, app: app)
        model.lineArtPicker?.mark("dove")
        await model.confirmLineArtPicker()
        let placed = try XCTUnwrap(model.document.lineArt?.last)
        XCTAssertEqual([placed.x, placed.y], [220, 1478])
        XCTAssertEqual(model.selectedLineArtID, placed.id)
    }
}
