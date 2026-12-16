import SwiftUI

/// member-preview D2, D5, D23, D33, D34, D35, D44: the `.lessonPreview` destination. It is pushed first, then mints a
/// preview token (C1 or C2) and loads the web viewer's page for it. Any mint failure or page-load failure shows one
/// message with Retry and Close over the web view; the native viewer is never the fallback. Close is always shown.
struct LessonPreviewHost: View {
    let source: LessonPreviewSource

    @Environment(\.ui2Navigator) private var navigator
    @Environment(AuthManager.self) private var authManager
    @State private var model: LessonPreviewHostModel?

    var body: some View {
        ZStack {
            Token.layoutBackground.ignoresSafeArea()
            if let model {
                content(model)
            }
        }
        .task {
            let model = self.model ?? makeModel()
            self.model = model
            await model.start()
        }
    }

    @ViewBuilder
    private func content(_ model: LessonPreviewHostModel) -> some View {
        ZStack(alignment: .topLeading) {
            switch model.state {
            case .loading:
                ProgressView().tint(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded(let url):
                LessonPreviewWebView(url: url,
                                     onMessage: { model.handle(message: $0) },
                                     onLoadFailed: { model.pageLoadFailed() },
                                     onProcessTerminated: { model.webContentProcessTerminated() })
                    .ignoresSafeArea()
            case .failed:
                failure(model)
            }
            if model.state != .failed {
                closeButton { model.close() }
                    .padding(.leading, 16).padding(.top, 8)
            }
        }
    }

    private func failure(_ model: LessonPreviewHostModel) -> some View {
        VStack(spacing: 16) {
            Text("Couldn't open the preview")
                .font(.headline).foregroundStyle(Token.textPrimary)
            HStack(spacing: 12) {
                SwiftUI.Button("Retry") { Task { await model.retry() } }
                    .buttonStyle(.borderedProminent)
                SwiftUI.Button("Close") { model.close() }
                    .buttonStyle(.bordered).tint(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func closeButton(_ action: @escaping () -> Void) -> some View {
        SwiftUI.Button(action: action) {
            Image(systemName: "xmark")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Token.textPrimary)
                .frame(width: 36, height: 36)
                .background(Circle().fill(.black.opacity(0.5)))
        }
        .accessibilityLabel("Close")
    }

    private func makeModel() -> LessonPreviewHostModel {
        let actions = LessonPreviewActions(onUnauthorized: { [authManager] in
            do { try await authManager.signOut() } catch {
                AppState.shared.recordError(error, context: "LessonPreviewHost.signOut", surface: false)
            }
        })
        let destination = UI2Destination.lessonPreview(source: source)
        let navigator = self.navigator
        return LessonPreviewHostModel(source: source,
                                      mint: { await actions.mintToken(for: $0) },
                                      close: { navigator.popIfTop(destination) })
    }
}

/// The host's state and its answers to the page. No token is kept beyond the URL it built (D33).
@MainActor
@Observable
final class LessonPreviewHostModel {
    enum State: Equatable {
        case loading
        case loaded(URL)
        case failed
    }

    private(set) var state: State = .loading
    /// The re-mint `expired` or a terminated web process started; `nil` when none has.
    private(set) var reloadTask: Task<Void, Never>?

    private let source: LessonPreviewSource
    private let mint: (LessonPreviewSource) async -> Result<LessonPreviewToken, LessonPreviewFailure>
    private let muted: () -> Bool
    private let onClose: () -> Void
    /// Bumped per load, so an answer to an older mint never overwrites a newer one.
    private var attempt = 0

    /// UserDefaults key the `-previewMuted YES` launch argument sets (D34).
    static let mutedKey = "previewMuted"

    init(source: LessonPreviewSource,
         mint: @escaping (LessonPreviewSource) async -> Result<LessonPreviewToken, LessonPreviewFailure>,
         muted: @escaping () -> Bool = { UserDefaults.standard.bool(forKey: LessonPreviewHostModel.mutedKey) },
         close: @escaping () -> Void) {
        self.source = source
        self.mint = mint
        self.muted = muted
        self.onClose = close
    }

    func start() async { await load() }

    func retry() async { await load() }

    func close() { onClose() }

    /// D23: the page posts `{ type: "close" }` or `{ type: "expired" }`; nothing else is acted on.
    func handle(message: [String: Any]) {
        switch message["type"] as? String {
        case "close": onClose()
        case "expired": reload()
        default: break
        }
    }

    /// D35: a killed web content process mints again and reloads.
    func webContentProcessTerminated() { reload() }

    /// D5: a page that would not load shows the same message as a mint failure.
    func pageLoadFailed() { state = .failed }

    /// D5: the member app's origin answered the page request with an HTTP error (a 403 host check, a 404, a 502); that is a
    /// failed load, not content to draw. A response that is not HTTP (a local file, a data URL) never is.
    static func isFailedPageResponse(_ response: URLResponse) -> Bool {
        guard let http = response as? HTTPURLResponse else { return false }
        return http.statusCode >= 400
    }

    private func reload() {
        reloadTask = Task { await load() }
    }

    private func load() async {
        attempt += 1
        let mine = attempt
        state = .loading
        let result = await mint(source)
        guard mine == attempt else { return }
        switch result {
        case .success(let token): state = .loaded(muted() ? Self.appendingMuted(to: token.url) : token.url)
        case .failure: state = .failed
        }
    }

    /// C6's `?muted=1`, kept beside a query the URL already has.
    static func appendingMuted(to url: URL) -> URL {
        let text = url.absoluteString
        return URL(string: text + (text.contains("?") ? "&" : "?") + "muted=1") ?? url
    }
}
