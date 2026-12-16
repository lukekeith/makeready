//
//  YouTubeFormat.swift
//  MakeReady
//
//  youtube-activity D7, D24: the strings a YouTube activity shows and the link the editor reopens with.
//

import Foundation

enum YouTubeFormat {
    /// "7:43", "1:02:03" over an hour; "" when unknown.
    static func duration(_ seconds: Int?) -> String {
        guard let seconds else { return "" }
        return clock(max(0, seconds))
    }

    /// "Starts at 1:30"; nil when there is no start time (nil or 0).
    static func startsAt(_ seconds: Double?) -> String? {
        guard let seconds, seconds > 0 else { return nil }
        return "Starts at \(clock(Int(seconds)))"
    }

    /// `https://youtu.be/<id>`, with `?t=<seconds>` when the start time is above zero.
    static func link(videoId: String, startSeconds: Double?) -> String {
        let base = "https://youtu.be/\(videoId)"
        guard let startSeconds, startSeconds > 0 else { return base }
        return "\(base)?t=\(Int(startSeconds))"
    }

    private static func clock(_ total: Int) -> String {
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
