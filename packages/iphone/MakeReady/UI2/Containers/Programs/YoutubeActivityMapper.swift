import Foundation

/// youtube-activity D10, D19, F6: a YouTube activity as the lesson page's `YoutubeActivityScreen` state — the C-162
/// zero state while no video is chosen, else C-167 from the cached summary (or, for a row the server has no summary
/// for, the activity's own title and the video's hqdefault still).
enum YoutubeActivityMapper {
    static let untitled = "YouTube video"

    /// `ground` is the page's stored ground (D44); nil draws today's page.
    static func state(videoId: String, summary: YouTubeSummary?, activityTitle: String,
                      ground: String? = nil) -> YoutubeActivityScreen.State {
        guard !videoId.isEmpty else { return .init(title: "", channel: "", duration: "", coverURL: "", ground: ground) }
        if let summary {
            return .init(title: summary.title, channel: summary.channelTitle,
                         duration: YouTubeFormat.duration(summary.durationSeconds),
                         coverURL: coverURL(videoId: videoId, summary: summary), ground: ground)
        }
        let named = !activityTitle.isEmpty && activityTitle != "YouTube"
        return .init(title: named ? activityTitle : untitled, channel: "", duration: "",
                     coverURL: coverURL(videoId: videoId, summary: nil), ground: ground)
    }

    /// The stored cover, else the video's hqdefault still; "" for no video.
    static func coverURL(videoId: String, summary: YouTubeSummary?) -> String {
        guard !videoId.isEmpty else { return "" }
        if let cover = summary?.coverUrl, !cover.isEmpty { return cover }
        return "https://img.youtube.com/vi/\(videoId)/hqdefault.jpg"
    }
}
