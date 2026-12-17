import SwiftUI
import WebKit

/// member-preview D23, D34, D44: the web viewer's `WKWebView`. Inline media playback on, media needs a tap, no
/// bounce and no inset adjustment; the page talks back through `window.webkit.messageHandlers.lessonPreview`.
struct LessonPreviewWebView: UIViewRepresentable {
    let url: URL
    let onMessage: ([String: Any]) -> Void
    let onLoadFailed: () -> Void
    let onProcessTerminated: () -> Void

    /// The name the page posts to (D23).
    static let messageHandlerName = "lessonPreview"

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        // web-video-page (owner 2026-12-17): a video page autoplays as it arrives (C-135, 01 §9), so no tap is required.
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.userContentController.add(WeakScriptHandler(context.coordinator), name: Self.messageHandlerName)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        #if DEBUG
        webView.isInspectable = true
        #endif
        context.coordinator.parent = self
        context.coordinator.loadedURL = url
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        guard context.coordinator.loadedURL != url else { return }
        context.coordinator.loadedURL = url
        webView.load(URLRequest(url: url))
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: messageHandlerName)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        var parent: LessonPreviewWebView
        var loadedURL: URL?

        init(_ parent: LessonPreviewWebView) { self.parent = parent }

        func receive(_ body: Any) {
            guard let message = body as? [String: Any] else { return }
            parent.onMessage(message)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            loadFailed(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            loadFailed(error)
        }

        /// D5, D33: an HTTP error from the member app's origin must show Retry and Close, not draw as a page.
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            guard navigationResponse.isForMainFrame,
                  LessonPreviewHostModel.isFailedPageResponse(navigationResponse.response) else {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
            Log.ui.debug("lesson preview page answered with an HTTP error")
            parent.onLoadFailed()
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            parent.onProcessTerminated()
        }

        private func loadFailed(_ error: Error) {
            // A load the page itself superseded (a redirect, a new navigation) is not a failure.
            if (error as? URLError)?.code == .cancelled { return }
            Log.ui.debug("lesson preview load failed: \(error.localizedDescription, privacy: .public)")
            parent.onLoadFailed()
        }
    }

    /// `WKUserContentController` retains its handler; this keeps the coordinator from being held by it.
    private final class WeakScriptHandler: NSObject, WKScriptMessageHandler {
        weak var target: Coordinator?
        init(_ target: Coordinator) { self.target = target }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            let body = message.body
            Task { @MainActor [weak target] in target?.receive(body) }
        }
    }
}
