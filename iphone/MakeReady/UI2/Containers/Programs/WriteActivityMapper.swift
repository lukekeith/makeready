import Foundation

/// write-activity D3: a write's content as the write page's state — C-162 when the title is empty, C-166 otherwise.
/// Title and description are trimmed, because the screen tests `isEmpty` for its zero state.
enum WriteActivityMapper {
    static func state(_ content: WriteContent) -> WriteActivityScreen.State {
        WriteActivityScreen.State(title: content.title.trimmingCharacters(in: .whitespacesAndNewlines),
                                  description: content.description.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
