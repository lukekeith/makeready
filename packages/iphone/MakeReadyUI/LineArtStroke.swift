//
//  LineArtStroke.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Moved verbatim from `MakeReady/State/Models/LineArt.swift` (member-preview D11, OQ-C-175-2): C-175's
//  `DesignCatalogue.Drawing` carries it and MakeReadyUI builds on its own. `public` because
//  `DesignCatalogue`'s public API names it; the app compiles this file into its own module, so every
//  call site is unchanged.
//

import Foundation

/// One stroke of a drawing, in the drawing's own `w` × `h` box.
public struct LineArtStroke: Codable, Hashable {
    public var d: String
    /// 1, 2 or 3 — which of the page's line tones the stroke takes; nil = the line colour itself.
    public var tone: Int?
    public var opacity: Double?
    public var dash: [Double]?
    public var fill: Bool?

    public init(d: String, tone: Int? = nil, opacity: Double? = nil, dash: [Double]? = nil, fill: Bool? = nil) {
        self.d = d
        self.tone = tone
        self.opacity = opacity
        self.dash = dash
        self.fill = fill
    }
}
