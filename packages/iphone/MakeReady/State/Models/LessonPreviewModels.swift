//
//  LessonPreviewModels.swift
//  member-preview D15, D33 — the preview token C1/C2 mint. Held by the host only, never by `AppState`.
//

import Foundation

/// 201 body of `POST /api/lessons/:id/preview-token` and `POST /api/scheduled-lessons/:id/preview-token`.
struct LessonPreviewToken: Decodable, Equatable {
    let token: String
    /// The web viewer's page for this token (C6).
    let url: URL
    let expiresAt: Date
    let lessonVersionId: String
}

/// What a preview is minted for: a lesson (C1, the chevron row) or a scheduled lesson (C2, the calendar row).
enum LessonPreviewSource: Hashable {
    case lesson(id: String)
    case scheduledLesson(id: String)

    var endpoint: String {
        switch self {
        case .lesson(let id): return "/api/lessons/\(id)/preview-token"
        case .scheduledLesson(let id): return "/api/scheduled-lessons/\(id)/preview-token"
        }
    }

    /// C15: the desktop viewer link for this lesson.
    var desktopLinkEndpoint: String {
        switch self {
        case .lesson(let id): return "/api/lessons/\(id)/desktop-link"
        case .scheduledLesson(let id): return "/api/scheduled-lessons/\(id)/desktop-link"
        }
    }
}

/// C15 response: the desktop viewer's address for a lesson. Never stored in `AppState` (desktop-preview D10).
struct LessonDesktopLink: Decodable, Equatable {
    let url: URL
}

/// Why no token came back; the host shows one message for both, with Retry and Close (D33).
enum LessonPreviewFailure: Error, Equatable {
    /// 403, 404 or 503, or a rejected session.
    case unavailable
    case network
}
