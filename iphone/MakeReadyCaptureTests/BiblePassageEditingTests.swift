import XCTest
@testable import MakeReady

/// A scripture block's passage read back as a pick: the book name must come back, or an unedited reference stops
/// following Change passage (D34).
final class BiblePassageEditingTests: XCTestCase {
    private func pick(book: Int, name: String, to end: Int = 3) -> BiblePick {
        let passage = BiblePassage(bookNumber: book, chapterStart: 2, verseStart: 1, chapterEnd: 2, verseEnd: end,
                                   startOffset: nil, endOffset: nil, translation: "ENGKJV")
        return BiblePick(passage: passage, verses: (1...end).map { BibleVerse(verse: $0, text: "Verse \($0) text.") }, bookName: name)
    }

    private func assertRecovered(book: Int, name: String, file: StaticString = #filePath, line: UInt = #line) {
        let doc = BibleScripture.document(for: pick(book: book, name: name), background: nil)
        let id = doc.flow!.blocks.first { $0.kind == .scripture }!.id
        XCTAssertEqual(BibleFlowEditing.pick(ofBlock: id, in: doc)?.bookName, name, file: file, line: line)
    }

    func testAMultiWordBookNameIsRecovered() { assertRecovered(book: 22, name: "Song of Solomon") }

    func testANumberedBookNameIsRecovered() { assertRecovered(book: 62, name: "1 John") }

    func testAnUneditedReferenceFollowsAChangeInAMultiWordBook() {
        let doc = BibleScripture.document(for: pick(book: 22, name: "Song of Solomon"), background: nil)
        let id = doc.flow!.blocks[1].id
        let changed = BibleFlowEditing.replacePassage(ofBlock: id, with: pick(book: 22, name: "Song of Solomon", to: 5), highlights: [], in: doc)
        XCTAssertEqual(changed.flow!.blocks[0].text, "Song of Solomon 2:1-5")
    }

    /// D5: the freeform Bible layout is gone from the app — no source file names what only it used.
    func testNoRetiredBibleNameRemainsInTheApp() throws {
        XCTAssertFalse(try Self.appFiles(containing: "BibleFlowEditing").isEmpty, "the sweep reads the app's files")
        for name in ["BiblePassageEditing", "isLockedScripture", "applyBibleLayout", "setBibleStyle", "lockedObjectMenuRows", "onBibleStyleChange", "isBible"] {
            XCTAssertEqual(try Self.appFiles(containing: name), [], name)
        }
    }

    /// The Swift files under `iphone/MakeReady` whose text holds `name`.
    private static func appFiles(containing name: String, file: String = #filePath) throws -> [String] {
        let root = URL(fileURLWithPath: file).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("MakeReady")
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return ["missing \(root.path)"] }
        var found: [String] = []
        for case let url as URL in walker where url.pathExtension == "swift" {
            if try String(contentsOf: url, encoding: .utf8).contains(name) { found.append(url.lastPathComponent) }
        }
        return found.sorted()
    }
}
