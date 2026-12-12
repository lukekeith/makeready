import Foundation

/// image-source-picker D2, D4, D11: where the "Choose image" page (an activity's background) looks for the
/// photo — the phone's Photos or MakeReady's Media library. The last choice is kept per phone.
enum ImageChooserSource: String, CaseIterable {
    case photos
    case library

    static let defaultsKey = "imageChooser.source"

    /// Photos when nothing is stored, or the stored value is not a source.
    static func stored(in defaults: UserDefaults) -> ImageChooserSource {
        defaults.string(forKey: defaultsKey).flatMap(ImageChooserSource.init(rawValue:)) ?? .photos
    }

    func store(in defaults: UserDefaults) {
        defaults.set(rawValue, forKey: Self.defaultsKey)
    }

    /// The dropdown item and the header's title (D11).
    var title: String {
        switch self {
        case .photos: return "Photos"
        case .library: return "Media library"
        }
    }

    var accessibilityLabel: String { "Image source, \(title)" }
}
