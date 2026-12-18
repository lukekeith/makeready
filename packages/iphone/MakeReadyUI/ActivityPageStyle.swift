//
//  ActivityPageStyle.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen poll-activity in d2m (§2 Page ground and style; lesson-theme-picker D29,
//  D43, D44). A value, not a view: the look a lesson theme gives a poll or write page.
//

import SwiftUI

/// poll-activity §2 `style: ActivityPageStyle?` — "new public `Equatable` value in `MakeReadyUI`:
/// `ink` and `accent` (hex strings) and `font` (`serif` | `classic` | `display` | `mono` |
/// `sans`)". Resolved values: a page draws them with no catalogue lookup (D24).
public struct ActivityPageStyle: Equatable {

    /// The text tone that reads on a ground (D44).
    public enum Tone: Equatable {
        case light
        case dark
    }

    /// The text colour, a hex.
    public var ink: String
    /// The selected option's dot and the write caret, a hex.
    public var accent: String
    /// A C-092 font key: `serif` | `classic` | `display` | `mono` | `sans`.
    public var font: String

    public init(ink: String, accent: String, font: String) {
        self.ink = ink
        self.accent = accent
        self.font = font
    }

    /// §2 `ActivityPageStyle.tone(onGround:)` — "static, hex → `.light` or `.dark` (the text tone
    /// that contrasts more, by WCAG relative luminance); an unreadable hex is `.light`."
    public static func tone(onGround hex: String) -> Tone {
        guard let rgb = components(hex) else { return .light }
        let luminance = 0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
        // WCAG contrast ratio of the ground with white text, and with black text.
        let withLight = 1.05 / (luminance + 0.05)
        let withDark = (luminance + 0.05) / 0.05
        return withDark > withLight ? .dark : .light
    }
}

extension ActivityPageStyle {
    /// `ink` as a colour; theme data, not a token. An unreadable hex draws `color-text-primary`.
    var inkColor: Color { Self.color(ink) ?? Token.textPrimary }

    /// `accent` as a colour; an unreadable hex draws the ink.
    var accentColor: Color { Self.color(accent) ?? inkColor }

    /// The theme font at a size (C-092 owns the key → face mapping; an unknown key is `sans`).
    func face(weight: CanvasTextObject.Weight, size: CGFloat) -> Font {
        canvasFont.face(weight: weight, size: size)
    }

    /// The face's natural line height at a size, for spending a designed line box.
    func naturalLineHeight(weight: CanvasTextObject.Weight, size: CGFloat) -> CGFloat {
        canvasFont.naturalLineHeight(weight: weight, size: size)
    }

    private var canvasFont: CanvasTextObject.Font {
        switch font {
        case "serif": .serif
        case "classic": .classic
        case "display": .display
        case "mono": .mono
        default: .sans
        }
    }

    /// A `#RRGGBB` hex as a colour (the document's data, not style); nil when unreadable.
    static func color(_ hex: String) -> Color? {
        guard let rgb = components(hex) else { return nil }
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    /// The page ground: `ground` when it is a readable hex, `color-background-alt` otherwise (D44).
    static func groundColor(_ ground: String?) -> Color {
        ground.flatMap(color) ?? Token.backgroundAlt
    }

    private static func components(_ hex: String) -> (red: Double, green: Double, blue: Double)? {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let rgb = UInt32(digits, radix: 16) else { return nil }
        return (Double((rgb >> 16) & 0xFF) / 255, Double((rgb >> 8) & 0xFF) / 255, Double(rgb & 0xFF) / 255)
    }

    /// sRGB channel → linear light (WCAG 2 relative luminance).
    private static func linear(_ channel: Double) -> Double {
        channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }
}
