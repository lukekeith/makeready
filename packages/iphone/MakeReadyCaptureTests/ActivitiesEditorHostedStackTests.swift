//
//  ActivitiesEditorHostedStackTests.swift
//  MakeReadyCaptureTests
//
//  The editor's Bible page in a real window (activity-preview-edit, agent walk round 1): what only shows once UIKit
//  lays out, scrolls and tracks a finger.
//

import XCTest
import SwiftUI
@testable import MakeReadyUI

// MARK: - activity-preview-edit: the hosted Bible page (agent walk round 1)

/// The editor in a real window over a model that answers as the container does: a command first, the new `State` a
/// turn later.
@MainActor
final class ActivitiesEditorHostedStackTests: XCTestCase {
    private typealias Screen = ActivitiesEditorScreen

    @Observable
    final class Model {
        var state: ActivitiesEditorScreen.State
        var commands: [ActivitiesEditorScreen.BlockCommand] = []
        var edits: [ActivitiesEditorScreen.ObjectEdit] = []
        init(_ state: ActivitiesEditorScreen.State) { self.state = state }
    }

    private struct Page: View {
        let model: Model
        let map: UI2ElementMap
        var body: some View {
            ActivitiesEditorScreen(state: model.state, onEditObject: { model.edits.append($0) }, onBlockCommand: { id, command in
                Task { @MainActor in
                    model.commands.append(command)
                    guard case .spacerHeight(let height) = command,
                          let index = model.state.blocks.firstIndex(where: { $0.id == id }) else { return }
                    model.state.blocks[index].frame.size.height = height
                }
            })
            .ui2ElementMap(map)
        }
    }

    private func block(_ id: String, _ kind: String, y: CGFloat, height: CGFloat, text: String = "") -> Screen.State.Block {
        .init(id: id, kind: kind, text: text, frame: CGRect(x: 32, y: y, width: 376, height: height))
    }

    private func editing(_ blocks: [Screen.State.Block]) -> Screen.State {
        var state = Screen.State.idleEmpty
        state.canvasContent = "activity"
        state.pageMode = "edit"
        state.blockPage = true
        state.blocks = blocks
        return state
    }

    private func show(_ model: Model) -> (window: UIWindow, map: UI2ElementMap) {
        let map = UI2ElementMap()
        let window = hostedWindow(Page(model: model, map: map))
        addTeardownBlock { @MainActor in window.isHidden = true }
        return (window, map)
    }

    private func rect(_ name: String, in map: UI2ElementMap) throws -> CGRect {
        try XCTUnwrap(map.elements.first { $0.name == name }?.rect, "no \(name) in \(map.elements.map(\.name))")
    }

    /// I6 / E1: after a slider drag the page still takes the container's order, deletes and all.
    func testThePageFollowsTheContainerAfterASliderDrag() throws {
        let model = Model(editing([block("gap", "spacer", y: 139, height: 48),
                                   block("note", "text", y: 203, height: 30, text: "Read it twice")]))
        model.state.selectedBlockID = "gap"
        let (window, map) = show(model)
        let slider = try XCTUnwrap(descendant(UISlider.self, of: window))
        drag(slider, to: 0.5)
        settle(window)
        XCTAssertEqual(model.commands.count, 1, "\(model.commands)")

        let gap = model.state.blocks[0].frame.height
        XCTAssertNotEqual(gap, 48)
        model.state.blocks = [block("note", "text", y: 139, height: 30, text: "Read it twice"),
                              block("gap", "spacer", y: 185, height: gap)]
        settle(window)
        XCTAssertEqual(try rect("Block 1", in: map).height, 30, accuracy: 1, "the moved note is not drawn first")
        XCTAssertEqual(try rect("Block 2", in: map).height, gap, accuracy: 1)

        model.state.blocks.removeLast()
        settle(window)
        XCTAssertNil(map.elements.first { $0.name == "Block 2" }, "the deleted spacer is still drawn")
    }

    /// I8: the block being typed stays clear of its edit bar and the keyboard, from the first key and as it grows.
    func testTheTypedBlockStaysAboveItsBar() throws {
        let words = "Read it twice and then let it rest for a while before you go on."
        var blocks = (0..<9).map { block("b\($0)", "text", y: 139 + CGFloat($0) * 76, height: 60, text: words) }
        blocks.append(block("last", "text", y: 139 + 9 * 76, height: 22, text: "One"))
        let model = Model(editing(blocks))
        model.state.pageHeight = 139 + 9 * 76 + 22 + 85 + 32
        model.state.selectedBlockID = "last"
        let (window, map) = show(model)
        model.state.typingBlockID = "last"
        settle(window, seconds: 0.2)
        keyboard(top: 611)
        settle(window, seconds: 1.5)
        var bar = try rect("Block edit bar", in: map)
        XCTAssertLessThanOrEqual(try rect("Block 10", in: map).maxY, bar.minY, "typed block behind its bar")

        for lines in 2...4 {
            model.state.blocks[9].text = Array(repeating: "One", count: lines).joined(separator: "\n")
            model.state.blocks[9].frame.size.height = 22 * CGFloat(lines)
            model.state.pageHeight += 22
            settle(window, seconds: 0.8)
            bar = try rect("Block edit bar", in: map)
            XCTAssertLessThanOrEqual(try rect("Block 10", in: map).maxY, bar.minY, "line \(lines) behind the bar")
        }
    }

    /// I9: opening and typing in a text taller than the screen keeps its last line above the tool row and the
    /// keyboard, its handles on the screen, and the page under it.
    func testTypingInATallTextKeepsItsEndInViewAndThePageUnderIt() throws {
        let words = String(repeating: "Grace is not a reward for the finished and the faithful. ", count: 45)
        var state = Screen.State.idleEmpty
        state.canvasContent = "activity"
        state.pageMode = "edit"
        state.objectTexts = [words]
        state.objectSizes = [20]
        state.objectYs = [869]
        state.textContentExtent = 107...1632
        let model = Model(state)
        let (window, map) = show(model)
        model.state.editorMode = "editing"
        model.state.editingIndex = 0
        settle(window, seconds: 1)
        keyboard(top: 611)
        settle(window, seconds: 1)
        let input = try XCTUnwrap(descendant(UITextView.self, of: window))
        let scroll = try XCTUnwrap(descendant(UIScrollView.self, of: window))

        for step in ["open", "a", "more words than the last line has room for", "\nOne"] {
            if step != "open" { input.insertText(step) }
            settle(window, seconds: 0.8)
            let caret = input.convert(input.caretRect(for: input.endOfDocument), to: scroll)
            // What the system does after each key.
            scroll.scrollRectToVisible(caret, animated: false)
            settle(window, seconds: 0.3)
            let end = try rect("C-092 CanvasTextObject", in: map).maxY
            let row = try rect("Tool row", in: map)
            XCTAssertLessThanOrEqual(end, row.minY, "\(step): the end is behind the tool row")
            XCTAssertGreaterThan(end, row.minY - 60, "\(step): the end is far above the tool row")
            XCTAssertGreaterThanOrEqual(try rect("Ground", in: map).maxY, row.minY, "\(step): the page ended above the keyboard")
            let handle = try rect("Left width handle", in: map)
            XCTAssertTrue(handle.minY > 56 && handle.maxY < row.minY, "\(step): handle at \(handle)")
        }
    }

    /// I9: a text resized while open answers a drag over all of it once closed, its first and last lines included.
    func testAResizedTallTextIsGrabbedFromItsFirstToItsLastLine() throws {
        let words = String(repeating: "Grace is not a reward for the finished and the faithful. ", count: 45)
        let (model, window, map) = textPage(words, y: 869)
        let before = try rect("C-092 CanvasTextObject", in: map).height
        resizeWhileOpen(model, window) { $0.objectSizes = [32] }
        let height = try rect("C-092 CanvasTextObject", in: map).height
        XCTAssertGreaterThan(height, before * 1.8)
        model.state.objectYs = [107 + Double(height) / 2]
        model.state.textContentExtent = 107...(107 + height)
        settle(window)
        let scroll = try XCTUnwrap(descendant(UIScrollView.self, of: window))

        scroll.contentOffset.y = -scroll.adjustedContentInset.top
        settle(window)
        let first = try rect("C-092 CanvasTextObject", in: map).minY + 60
        XCTAssertTrue(try grabs(CGPoint(x: 220, y: first), in: window), "the first lines, at \(first)")

        scroll.contentOffset.y = scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height
        settle(window)
        let last = try rect("C-092 CanvasTextObject", in: map).maxY - 60
        XCTAssertTrue(try grabs(CGPoint(x: 220, y: last), in: window), "the last lines, at \(last)")
    }

    /// I9, same cause: a text narrowed while open snaps by the glyphs it shows once closed.
    func testANarrowedTextSnapsByItsOwnGlyphs() throws {
        let (model, window, map) = textPage("Read it twice", y: 400)
        resizeWhileOpen(model, window) { $0.objectWidths = [160] }
        model.state.objectXs = [150]
        settle(window)
        let text = try rect("C-092 CanvasTextObject", in: map)
        XCTAssertTrue(try grabs(CGPoint(x: text.midX, y: text.midY), in: window))
        let touches = try manipulation(in: window)
        touches.onUpdate(.init(phase: .began, kind: .move))
        touches.onUpdate(.init(phase: .changed, kind: .move, translation: CGSize(width: 67, height: 0)))
        settle(window, seconds: 0.2)
        try manipulation(in: window).onUpdate(.init(phase: .ended, kind: .move, translation: CGSize(width: 67, height: 0)))
        settle(window, seconds: 0.2)
        let x = try XCTUnwrap(model.edits.last?.transform?.x)
        XCTAssertEqual(x, 220, accuracy: 0.5, "dropped 3 wu from the page's centre, it did not snap to it")
    }

    /// A text page in Edit with one text on it.
    private func textPage(_ text: String, y: Double) -> (model: Model, window: UIWindow, map: UI2ElementMap) {
        var state = Screen.State.idleEmpty
        state.canvasContent = "activity"
        state.pageMode = "edit"
        state.objectTexts = [text]
        state.objectSizes = [20]
        state.objectYs = [y]
        let model = Model(state)
        let (window, map) = show(model)
        settle(window)
        return (model, window, map)
    }

    /// Opens the only text, changes it, and closes it as Done does.
    private func resizeWhileOpen(_ model: Model, _ window: UIWindow, _ change: (inout Screen.State) -> Void) {
        let idle = model.state.editorMode
        model.state.editorMode = "editing"
        model.state.editingIndex = 0
        settle(window, seconds: 0.8)
        change(&model.state)
        settle(window, seconds: 0.8)
        model.state.editorMode = idle
        settle(window, seconds: 0.8)
    }

    private func manipulation(in window: UIWindow) throws -> CanvasManipulation {
        try XCTUnwrap(descendant(CanvasManipulation.HostView.self, of: window)?.coordinator?.source)
    }

    /// Whether a finger put down at `point` (the element map's, which starts below the safe area) can move an object.
    private func grabs(_ point: CGPoint, in window: UIWindow) throws -> Bool {
        let touches = try manipulation(in: window)
        let point = CGPoint(x: point.x, y: point.y + window.safeAreaInsets.top)
        XCTAssertTrue(touches.accepts(point), "\(point) is not on the canvas")
        touches.onTouchDown(point)
        settle(window, seconds: 0.2)
        return try manipulation(in: window).canBegin(.move)
    }

    /// I9: a text taller than one render layer can hold (8,192 px here) is drawn, at its top and at its end.
    func testATextTallerThanOneRenderLayerIsDrawn() {
        let words = String(repeating: "Grace is not a reward for the finished and the faithful. ", count: 140)
        func pixels(_ text: String, _ alignment: Alignment) -> (lit: Int, height: CGFloat) {
            var height: CGFloat = 0
            let window = hostedWindow(
                CanvasTextObject(text: text, mode: .viewer, font: .serif, size: 20, editing: false)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    .frame(height: 894, alignment: alignment)
            )
            defer { window.isHidden = true }
            return (lit(window), height)
        }
        let short = pixels(String(words.prefix(2400)), .top)
        XCTAssertLessThan(short.height, 2048)
        for alignment in [Alignment.top, .bottom] {
            let tall = pixels(words, alignment)
            XCTAssertGreaterThan(tall.height, 2 * 2048)
            XCTAssertEqual(Double(tall.lit), Double(short.lit), accuracy: Double(short.lit) * 0.15, "\(alignment)")
        }
    }

    private func keyboard(top: CGFloat) {
        NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification, object: nil, userInfo: [
            UIResponder.keyboardFrameEndUserInfoKey: CGRect(x: 0, y: top, width: 440, height: 956 - top),
            UIResponder.keyboardAnimationDurationUserInfoKey: 0.25
        ])
    }
}

// MARK: - editor-thumb-and-bar: the chips rail is anchored to the screen bottom for every hosted page

/// Owner video 2026-12-12: the new YouTube page (C-162 zero state, a fixed 775-tall page hosted without a scroll view)
/// pushed the chips rail ~45 pt below the screen's bottom. A hosted page now takes the page area the column leaves; it
/// never sizes the column, so the rail sits at the same place for every activity kind, whatever its page asks for.
/// (An extension of the file's class: the verifier selects tests by the file's class name.)
extension ActivitiesEditorHostedStackTests {

    private func railRect(_ canvasContent: String, page: some View) throws -> CGRect {
        var state = ActivitiesEditorScreen.State.idleEmpty
        state.canvasContent = canvasContent
        let map = UI2ElementMap()
        let window = hostedWindow(
            ActivitiesEditorScreen(state: state, pollPage: { page }, writePage: { page }, youtubePage: { page })
                .ui2ElementMap(map))
        addTeardownBlock { @MainActor in window.isHidden = true }
        return try XCTUnwrap(map.elements.first { $0.name == "C-081 ActivityNavBar" }?.rect,
                             "no rail in \(map.elements.map(\.name))")
    }

    /// The reference: a text page (the canvas layer, not the column) never touches the rail.
    private func textPageRail() throws -> CGRect {
        try railRect("activity", page: EmptyView())
    }

    func testATallYouTubePageDoesNotPushTheRailDown() throws {
        let reference = try textPageRail()
        let zero = YoutubeActivityScreen(state: .init(title: "", channel: "", duration: "", coverURL: ""))
        XCTAssertEqual(try railRect("youtube", page: zero).maxY, reference.maxY, accuracy: 0.5)
        XCTAssertEqual(try railRect("youtube", page: Color.gray.frame(height: 2000)).maxY, reference.maxY, accuracy: 0.5)
    }

    /// Owner 2026-12-12 (rule 2): a poll, write or YouTube page sliding in is drawn as the container hosts it, exactly
    /// where it sits once it snaps in, and it butts the outgoing page — no blank ground, no seam.
    func testAHostedNeighbourSlidesInWhereItsPageSitsAndButtsTheOutgoingPage() throws {
        var hosted = ActivitiesEditorScreen.State.idleEmpty
        hosted.canvasContent = "youtube"
        let pageMap = UI2ElementMap()
        let pageWindow = hostedWindow(
            ActivitiesEditorScreen(state: hosted, youtubePage: { Color.gray.ui2Element("Hosted page") }).ui2ElementMap(pageMap))
        addTeardownBlock { @MainActor in pageWindow.isHidden = true }
        let page = try XCTUnwrap(pageMap.elements.first { $0.name == "Hosted page" }?.rect)

        var swiping = ActivitiesEditorScreen.State.previewSwipeMid     // half-way to the next activity (-220 wu)
        swiping.nextPage = []
        swiping.nextHosted = true
        let map = UI2ElementMap()
        let window = hostedWindow(
            ActivitiesEditorScreen(state: swiping, hostedNeighbour: { side in
                Color.gray.ui2Element(side > 0 ? "Hosted next" : "Hosted previous")
            }).ui2ElementMap(map))
        addTeardownBlock { @MainActor in window.isHidden = true }
        let incoming = try XCTUnwrap(map.elements.first { $0.name == "Hosted next" }?.rect,
                                     "the hosted neighbour is not drawn: \(map.elements.map(\.name))")
        // The outgoing page ends at 440 − 220 = 220; the incoming one starts there, one page width wide.
        XCTAssertEqual(incoming.minX, 220, accuracy: 0.5)
        XCTAssertEqual(incoming.width, 440, accuracy: 0.5)
        XCTAssertEqual(incoming.minY, page.minY, accuracy: 0.5)
        XCTAssertEqual(incoming.height, page.height, accuracy: 0.5)
        XCTAssertNil(map.elements.first { $0.name == "Hosted previous" })
    }

    /// Owner 2026-12-12 (rule 1): a poll or write page in Preview follows a sideways swipe as a text page does — the page
    /// moves with the finger and the next activity comes in beside it.
    func testThePollAndWritePagesFollowTheSwipeWithTheirNeighbourBeside() throws {
        for kind in ["poll", "write"] {
            var state = ActivitiesEditorScreen.State.previewSwipeMid        // half-way to the next activity (-220 wu)
            state.canvasContent = kind
            state.pollPreview = kind == "poll"
            state.writePreview = kind == "write"
            state.nextPage = []
            state.nextHosted = true
            let map = UI2ElementMap()
            let page = Color.gray.ui2Element("Hosted page")
            let window = hostedWindow(
                ActivitiesEditorScreen(state: state, pollPage: { page }, writePage: { page }, hostedNeighbour: { _ in
                    Color.gray.ui2Element("Hosted next")
                }).ui2ElementMap(map))
            addTeardownBlock { @MainActor in window.isHidden = true }
            let outgoing = try XCTUnwrap(map.elements.first { $0.name == "Hosted page" }?.rect, kind)
            let incoming = try XCTUnwrap(map.elements.first { $0.name == "Hosted next" }?.rect,
                                         "\(kind): no neighbour in \(map.elements.map(\.name))")
            XCTAssertEqual(outgoing.minX, -220, accuracy: 0.5, "\(kind): the page does not follow the swipe")
            XCTAssertEqual(incoming.minX, outgoing.maxX, accuracy: 0.5, kind)
        }
    }

    func testEveryHostedKindKeepsTheRailWhereATextPageHasIt() throws {
        let reference = try textPageRail()
        XCTAssertLessThanOrEqual(reference.maxY, 956.5, "the rail runs off the window")
        for kind in ["poll", "write", "youtube"] {
            for page in [AnyView(Color.gray.frame(height: 40)), AnyView(Color.gray.frame(height: 2000)),
                         AnyView(ScrollView { Color.gray.frame(height: 2000) })] {
                let rail = try railRect(kind, page: page)
                XCTAssertEqual(rail.maxY, reference.maxY, accuracy: 0.5, kind)
                XCTAssertEqual(rail.height, reference.height, accuracy: 0.5, kind)
            }
        }
    }
}

// MARK: - Hosting helpers

@MainActor
private func hostedWindow(_ view: some View) -> UIWindow {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow()
    window.frame = CGRect(x: 0, y: 0, width: 440, height: 956)
    window.rootViewController = UIHostingController(rootView: view.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black))
    window.makeKeyAndVisible()
    settle(window)
    return window
}

@MainActor
private func settle(_ window: UIWindow, seconds: TimeInterval = 0.5) {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end {
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
}

@MainActor
private func descendant<V: UIView>(_ type: V.Type, of view: UIView) -> V? {
    if let found = view as? V { return found }
    return view.subviews.lazy.compactMap { descendant(type, of: $0) }.first
}

/// How many pixels of the window (at 1×) are light.
@MainActor
private func lit(_ window: UIWindow) -> Int {
    let size = window.bounds.size
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
        _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }
    guard let cg = image.cgImage else { return -1 }
    var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
    guard let ctx = CGContext(data: &bytes, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return -1 }
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
    return stride(from: 0, to: bytes.count, by: 4).reduce(0) { $0 + (bytes[$1] > 128 ? 1 : 0) }
}

/// A drag and lift as iOS 26's slider reports them: values, the lift, then the thumb's own value once more as it
/// settles, which SwiftUI takes for a new edit that never ends.
@MainActor
private func drag(_ slider: UISlider, to fraction: Float) {
    for step in 1...5 {
        slider.value += (fraction - slider.value) * Float(step) / 5
        slider.sendActions(for: .valueChanged)
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
    }
    slider.sendActions(for: .touchUpInside)
    RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    slider.value = fraction + 0.001
    slider.sendActions(for: .valueChanged)
}
