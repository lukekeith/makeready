import Foundation
import Observation

/// activity-preview-edit D26: a one-shot note that a text activity was just created. A destination is
/// `Hashable` and cannot say "open in Edit", so `ActivityNewContainer` notes the id here before it opens the
/// editor, and the editor's model takes it when it opens that activity, which clears it.
@Observable
@MainActor
final class NewTextActivity {
    static let shared = NewTextActivity()

    /// The ids of the text activities created and not yet opened.
    private var noted: Set<String> = []

    func note(_ activityId: String) {
        noted.insert(activityId)
    }

    /// Whether `activityId` was noted, once.
    func take(_ activityId: String) -> Bool {
        noted.remove(activityId) != nil
    }
}
