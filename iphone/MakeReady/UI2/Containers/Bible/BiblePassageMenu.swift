import Foundation

/// bible-verse-picker D13/D11: the two confirmations a passage change or delete asks. The overlays are C-066
/// `ActionMenuOverlay`s presented through `actionMenuPresentation`, as `ActivitySlideMenu` does for the program-home rail.
enum BiblePassageMenu {
    /// A C-066 confirmation: its title, message, the one action and the Cancel label.
    struct Confirmation: Equatable {
        let title: String
        let message: String
        let confirm: String
        let cancel: String
        let destructive: Bool

        var action: ActionMenuOverlay.ActionItem {
            .init(glyph: "", label: confirm, tone: destructive ? .destructive : .standard)
        }
    }

    /// What the editor is showing over the page, if anything.
    enum Presentation: Equatable {
        /// D13: a change that removes highlights asks first.
        case change(Confirmation)
        /// D11/D34: deleting the locked scripture asks first (the reference deletes as ordinary text, with no question).
        case delete(Confirmation)
    }

    /// D13: "2 highlights are outside the new passage and will be removed" (singular for one).
    static func changeConfirmation(removed: Int) -> Confirmation {
        let subject = removed == 1 ? "1 highlight is" : "\(removed) highlights are"
        return Confirmation(title: "Change passage?", message: "\(subject) outside the new passage and will be removed",
                            confirm: "Change", cancel: "Cancel", destructive: false)
    }

    /// D11/D34: deleting the scripture deletes the whole passage; the reference text object stays.
    static let deleteConfirmation = Confirmation(
        title: "Delete passage?", message: "The scripture and its highlights are removed. This can't be undone.",
        confirm: "Delete passage", cancel: "Cancel", destructive: true)
}
