import Foundation
import Observation

/// text-activity D40: how the Media pick mode returns a `mediaId` to the editor that asked. A destination
/// is `Hashable` and cannot hold a closure, so the pick is delivered here, keyed by the activity being
/// edited; the editor reads it with `take(for:)` when its page is back on top, which clears it.
@Observable
@MainActor
final class ActivityBackgroundPick {
    static let shared = ActivityBackgroundPick()

    /// What a chooser hands its editor (D10): a library media id, or the loader of a photo picked from the phone.
    /// The loader is read by the editor, after the chooser has popped, so Uploading… can cover the read.
    enum Pick {
        case media(String)
        case photo(@MainActor () async throws -> Data)
    }

    /// The picks waiting for their editor, by activity id.
    private(set) var pending: [String: Pick] = [:]

    func deliver(mediaId: String, for activityId: String) {
        pending[activityId] = .media(mediaId)
    }

    func deliver(photo load: @escaping @MainActor () async throws -> Data, for activityId: String) {
        pending[activityId] = .photo(load)
    }

    /// The pick for `activityId`, once.
    func take(for activityId: String) -> Pick? {
        pending.removeValue(forKey: activityId)
    }
}
