import XCTest
import UniformTypeIdentifiers
@testable import MakeReady

final class UI2LinkCopyTests: XCTestCase {
    /// desktop-preview D21: one pasteboard item carrying the URL and its text.
    func testThePasteboardItemCarriesURLAndText() {
        let url = URL(string: "https://api.makeready.org/preview/lessons/L1")!
        let item = UI2LinkCopy.pasteboardItem(for: url)
        XCTAssertEqual(item[UTType.url.identifier] as? URL, url)
        XCTAssertEqual(item[UTType.plainText.identifier] as? String, url.absoluteString)
    }

    /// desktop-preview D10: fetch, write, toast; a cancellation (the 401 path) is silent; any other error is reported.
    func testRunCopiesThenToastsIsSilentOnCancellationAndReportsOtherErrors() async {
        var reported: [Error] = []; var toasts: [String] = []; var written: URL?
        let url = URL(string: "https://x/preview/lessons/L1")!
        await UI2LinkCopy.run(fetch: { url }, write: { written = $0 }, showToast: { toasts.append($0) }, report: { reported.append($0) })
        XCTAssertEqual(written, url); XCTAssertEqual(toasts, ["Link copied"]); toasts = []
        await UI2LinkCopy.run(fetch: { throw CancellationError() }, write: { _ in XCTFail() }, showToast: { toasts.append($0) }, report: { reported.append($0) })
        XCTAssertTrue(reported.isEmpty)
        await UI2LinkCopy.run(fetch: { throw APIHTTPError(status: 503, message: "x") }, write: { _ in XCTFail() }, showToast: { toasts.append($0) }, report: { reported.append($0) })
        XCTAssertEqual(reported.count, 1); XCTAssertTrue(toasts.isEmpty)
    }
}
