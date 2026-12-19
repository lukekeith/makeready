import SwiftUI

/// youtube-activity D3/D4/D7/D8/D11/D17/D18/D24: the `.youtubeEditor` destination — `youtube-editor` over one YouTube
/// activity. It checks the pasted link with the server (debounced), shows the preview, saves the video as the
/// activity's whole document and pops back to the YouTube page. The built screen is hosted whole: its header, Done
/// check and focus handling stay inside it.
struct YoutubeEditorContainer: View {
    /// D4: the notice when a lookup could not be completed (network, 5xx, 429) — not the video's fault.
    static let lookupFailedTitle = "Couldn't check the video"
    static let lookupFailedMessage = "Check your connection and try again."

    /// The destination this page is, so Back and Save pop this page and no other.
    private let route: UI2Destination

    @Environment(\.ui2Navigator) private var navigator
    @Environment(\.openURL) private var openURL
    @State private var model: Model
    /// Pure UI: whether the link field has the keyboard — the pinned header's done check.
    @State private var linkFocused = false

    init(activityId: String) {
        route = .youtubeEditor(activityId: activityId)
        _model = State(initialValue: Model(activityId: activityId))
    }

    var body: some View {
        // youtube-editor §2: the header is pinned under the status bar and the form scrolls beneath it, as the write and
        // poll editors do. Monday 13549079680: hosted unscrolled, a found video with the keyboard up overflowed the page
        // and slid Cancel / Save / the done check under the status bar, where no tap lands.
        VStack(spacing: 0) {
            YoutubeEditorScreen.header(state: model.state, linkFocused: linkFocused,
                                       onBack: { model.pop() }, onDone: { Task { await model.save() } })
                .animation(.default, value: linkFocused)
            ScrollView(.vertical) {
                YoutubeEditorScreen(
                    state: model.state,
                    showsHeader: false,
                    onBack: { model.pop() },
                    onDone: { Task { await model.save() } },
                    onLinkChange: { model.linkChanged($0) },
                    onRemove: { model.remove() },
                    // Owner 2026-12-06: tapping the found video opens it in YouTube (the app when
                    // installed — iOS hands youtu.be links to it — otherwise Safari).
                    onPreviewTap: { if let url = model.watchURL { openURL(url) } },
                    onFocusChange: { linkFocused = $0 }
                )
                // The screen seeds its field from `State` once, at init; Remove video re-seeds it (D24).
                .id(model.screenGeneration)
                // A re-seeded screen starts unfocused, so the pinned check goes with it.
                .onChange(of: model.screenGeneration) { _, _ in linkFocused = false }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .ui2PushedPageFill()
        .onAppear { model.pop = { [navigator, route] in navigator.popIfTop(route) } }
    }

    @MainActor
    @Observable
    final class Model {
        typealias Lookup = (_ url: String, _ activityId: String) async throws -> YouTubeLookupOutcome

        /// D3: a lookup starts this long after the last edit.
        static let defaultDebounce: Duration = .milliseconds(400)

        let activityId: String
        private(set) var state: YoutubeEditorScreen.State
        /// Bumped when the screen must re-seed from `state` (see the container's `.id`).
        private(set) var screenGeneration = 0
        private(set) var isSaving = false
        /// Leaves the page: the YouTube page is underneath. The container wires the live navigator.
        var pop: () -> Void = {}

        private let actions: ActivityActionsProtocol
        private let lookup: Lookup
        private let report: (Error) -> Void
        private let debounce: Duration
        /// The activity's document as stored: the base a Save keeps the end time from.
        private let previous: ActivityDocument?
        private let background: String
        /// What Done saves: the last lookup's answer, or the stored video on reopen.
        private var pending: (videoId: String, startSeconds: Int?, title: String)?
        private var current: Task<Void, Never>?

        /// The found video's YouTube link, at its start time — what tapping the preview opens.
        var watchURL: URL? {
            guard let pending else { return nil }
            return URL(string: YouTubeFormat.link(videoId: pending.videoId, startSeconds: pending.startSeconds.map(Double.init)))
        }
        private var all: [Task<Void, Never>] = []

        init(activityId: String, app: AppState? = nil, actions: ActivityActionsProtocol? = nil, lookup: Lookup? = nil,
             report: ((Error) -> Void)? = nil, debounce: Duration = Model.defaultDebounce) {
            let app = app ?? .shared
            let activity = app.activities[activityId]
            self.activityId = activityId
            previous = activity?.document
            background = activity?.document.background.color ?? ActivityBackground.default.color
            // Resolved here, not as default arguments: those are evaluated off the main actor.
            self.actions = actions ?? ActivityActions()
            self.lookup = lookup ?? { url, activityId in try await YouTubeActions().lookup(url: url, activityId: activityId) }
            self.report = report ?? Model.banner
            self.debounce = debounce
            state = Self.state(.empty, link: "")
            seed(from: activity)
        }

        /// A failed Save is user-initiated, so it surfaces the banner (/ios-error-surface). Done again is the retry.
        private static func banner(_ error: Error) {
            AppState.shared.recordError(error, context: "YoutubeEditorContainer.save", surface: true,
                                        friendlyMessage: "Couldn't save video")
        }

        // MARK: Opening (D24)

        private func seed(from activity: ContentActivity?) {
            guard case .youtube(let clip)? = activity?.document.renderable, !clip.youtubeVideoId.isEmpty else { return }
            let link = YouTubeFormat.link(videoId: clip.youtubeVideoId, startSeconds: clip.startSeconds)
            if let summary = activity?.youtube {
                show(videoId: clip.youtubeVideoId, startSeconds: clip.startSeconds, summary: summary, link: link)
            } else {
                state = Self.state(.checking, link: link)
                startLookup(link, delay: .zero)
            }
        }

        // MARK: Status machine (D3, D4)

        func linkChanged(_ text: String) {
            current?.cancel()
            pending = nil
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                state = Self.state(.empty, link: text)
            } else if YouTubeLink.videoId(from: text) == nil {
                state = Self.state(.unusable, link: text)
            } else {
                state = Self.state(.checking, link: text)
                startLookup(text, delay: debounce)
            }
        }

        /// D8: clears the link and the preview; nothing is saved, so leaving keeps the saved video.
        func remove() {
            current?.cancel()
            pending = nil
            state = Self.state(.empty, link: "")
            screenGeneration += 1
        }

        private func startLookup(_ text: String, delay: Duration) {
            current?.cancel()
            let task = Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    if delay > .zero { try await Task.sleep(for: delay) }
                    let outcome = try await lookup(text, activityId)
                    // A superseded lookup shows nothing (D4).
                    guard !Task.isCancelled else { return }
                    apply(outcome, link: text)
                } catch {
                    // Silent: only a cancellation lands here (a superseded lookup); failures arrive as `.failed`.
                }
            }
            current = task
            all.append(task)
        }

        private func apply(_ outcome: YouTubeLookupOutcome, link: String) {
            switch outcome {
            case let .found(videoId, startSeconds, summary):
                show(videoId: videoId, startSeconds: startSeconds, summary: summary, link: link)
            case .invalidLink, .unavailable:
                pending = nil
                state = Self.state(.unusable, link: link)
            case .failed:
                pending = nil
                var failed = Self.state(.unusable, link: link)
                failed.noticeTitle = YoutubeEditorContainer.lookupFailedTitle
                failed.noticeMessage = YoutubeEditorContainer.lookupFailedMessage
                state = failed
            }
        }

        private func show(videoId: String, startSeconds: Double?, summary: YouTubeSummary, link: String) {
            pending = (videoId, startSeconds.flatMap { $0 > 0 ? Int($0) : nil }, summary.title)
            var found = Self.state(.found, link: link)
            found.title = summary.title
            found.channel = summary.channelTitle
            found.duration = YouTubeFormat.duration(summary.durationSeconds)
            found.coverURL = summary.coverUrl ?? "https://img.youtube.com/vi/\(videoId)/hqdefault.jpg"
            found.startsAt = YouTubeFormat.startsAt(startSeconds)
            found.changed = Self.differs(videoId: videoId, startSeconds: pending?.startSeconds, from: previous)
            state = found
        }

        /// editor-cancel-save: a found video is a change when it is not the stored one at the stored start time.
        static func differs(videoId: String, startSeconds: Int?, from stored: ActivityDocument?) -> Bool {
            guard case .youtube(let clip)? = stored?.renderable, !clip.youtubeVideoId.isEmpty else { return true }
            let storedStart = clip.startSeconds.flatMap { $0 > 0 ? Int($0) : nil }
            return clip.youtubeVideoId != videoId || storedStart != startSeconds
        }

        private static func state(_ status: YoutubeEditorScreen.Status, link: String) -> YoutubeEditorScreen.State {
            YoutubeEditorScreen.State(status: status, link: link, title: "", channel: "", duration: "", coverURL: "")
        }

        // MARK: Save (D11, D18)

        /// Saves the video as the activity's whole document, titled by the video, then pops to the YouTube page.
        func save() async {
            guard state.status == .found, let pending, !isSaving else { return }
            isSaving = true
            defer { isSaving = false }
            let title = String(pending.title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
            let document = ActivityDocument.youtube(videoId: pending.videoId, startSeconds: pending.startSeconds,
                                                    previous: previous, background: background, videoTitle: title)
            do {
                try await actions.save(activityId: activityId, title: title.isEmpty ? nil : title, document: document)
                pop()
            } catch {
                report(error)
            }
        }

        // MARK: Tests

        /// Awaits the current lookup.
        func settle() async { await current?.value }

        /// Awaits every lookup started, superseded ones included.
        func settleAll() async { for task in all { await task.value } }
    }
}

/// D3, D7: the device-side read of a pasted link — the server's five patterns and its start-time forms. The
/// server's answer is authoritative for what is saved; this only decides whether to ask.
enum YouTubeLink {
    private static let idPatterns = [
        #"youtube\.com/watch\?.*v=([a-zA-Z0-9_-]{11})"#,
        #"youtu\.be/([a-zA-Z0-9_-]{11})"#,
        #"youtube\.com/embed/([a-zA-Z0-9_-]{11})"#,
        #"youtube\.com/v/([a-zA-Z0-9_-]{11})"#,
        #"youtube\.com/shorts/([a-zA-Z0-9_-]{11})"#
    ]
    private static let startPattern = #"[?&](?:t|start)=(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s?)?(?=[&#]|$)"#

    static func videoId(from text: String) -> String? {
        for pattern in idPatterns {
            if let match = firstMatch(pattern, in: text), let id = group(1, of: match, in: text) { return id }
        }
        return nil
    }

    /// Seconds from `t=`/`start=` (`90`, `1m30s`, `1h2m3s`); nil when absent.
    static func startSeconds(from text: String) -> Int? {
        guard let match = firstMatch(startPattern, in: text) else { return nil }
        let parts = (1...3).map { group($0, of: match, in: text).flatMap(Int.init) }
        guard parts.contains(where: { $0 != nil }) else { return nil }
        return (parts[0] ?? 0) * 3600 + (parts[1] ?? 0) * 60 + (parts[2] ?? 0)
    }

    private static func firstMatch(_ pattern: String, in text: String) -> NSTextCheckingResult? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
    }

    private static func group(_ index: Int, of match: NSTextCheckingResult, in text: String) -> String? {
        guard let range = Range(match.range(at: index), in: text) else { return nil }
        return String(text[range])
    }
}
