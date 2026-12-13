import Foundation

/// image-source-picker D2, D4, D11: where the "Choose image" page (an activity's background) looks for the
/// photo — the phone's Photos, the Media library or MakeReady's Backgrounds (theme-backgrounds D3, D18). The last choice is kept per phone.
enum ImageChooserSource: String, CaseIterable {
    case photos
    case library
    case backgrounds

    static let defaultsKey = "imageChooser.source"

    /// Photos when nothing is stored, or the stored value is not a source.
    static func stored(in defaults: UserDefaults) -> ImageChooserSource {
        defaults.string(forKey: defaultsKey).flatMap(ImageChooserSource.init(rawValue:)) ?? .photos
    }

    func store(in defaults: UserDefaults) {
        defaults.set(rawValue, forKey: Self.defaultsKey)
    }

    /// The header tab and its title (D11, D18).
    var title: String {
        switch self {
        case .photos: return "Photos"
        case .library: return "Media"
        case .backgrounds: return "Backgrounds"
        }
    }

    var accessibilityLabel: String { "Image source, \(title)" }
}
