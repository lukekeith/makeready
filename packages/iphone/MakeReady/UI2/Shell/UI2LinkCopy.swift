import UIKit
import UniformTypeIdentifiers

/// desktop-preview D10, D21: the copy flow both lesson menus run once the menu has slid away — ask C15 for the
/// link, put it on the pasteboard, confirm with the shell toast. The pasteboard write and every outcome sit
/// behind closures so the flow is testable without a pasteboard or a server.
enum UI2LinkCopy {
    static let copiedMessage = "Link copied"
    static let failedMessage = "Couldn't copy the link"

    /// One pasteboard item carrying the link as a URL and as text, so a paste field and the address bar both take it.
    static func pasteboardItem(for url: URL) -> [String: Any] {
        [UTType.url.identifier: url, UTType.plainText.identifier: url.absoluteString]
    }

    static let write: (URL) -> Void = { url in
        UIPasteboard.general.setItems([pasteboardItem(for: url)])
    }

    /// `fetch` → `write` → toast. A `CancellationError` (the 401 path, already signed out) does nothing; any other
    /// error goes to `report` and nothing is written.
    @MainActor
    static func run(fetch: () async throws -> URL,
                    write: (URL) -> Void,
                    showToast: (String) -> Void,
                    report: (Error) -> Void) async {
        do {
            let url = try await fetch()
            write(url)
            showToast(copiedMessage)
        } catch is CancellationError {
            return
        } catch {
            report(error)
        }
    }
}
