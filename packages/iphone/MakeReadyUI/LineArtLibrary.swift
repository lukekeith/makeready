//
//  LineArtLibrary.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from C-173-coverpage in d2m (§4 `LineArtLibrary`; theme-artwork D6, D7). Shared with the
//  text and Bible themes; not a registry row.
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI
import UIKit

/// C-173 §4 `LineArtLibrary` — the bundled line-art drawings (line-art-editing D13, D14;
/// theme-artwork D6): copies of the library entries of `server/data/line-art.json` (on main:
/// `docs/features/lesson-themes/line-art.json`) whose `id` is the key, so a cover or theme whose
/// stored document leaves `lineArt` absent still draws what released builds draw. Readable from
/// the app target. FLAGGED LITERALS — every path, stroke opacity and fill is the library's,
/// verbatim.
enum LineArtLibrary {
    struct Drawing {
        let name: String
        let w: Double
        let h: Double
        let strokes: [LineArtLayer.Stroke]
    }

    static let drawings: [String: Drawing] = [
        "mountain": Drawing(name: "Mountain", w: 212, h: 116.3, strokes: [
            .init(d: "M11.8,110.3 L66.3,45.4 L88.3,65.1 L118.5,6 L157.9,76.7 L200.2,110.3"),
            .init(d: "M108,25.7 L118.5,6 L130.1,28"),
            .init(d: "M6,110.3 L206,110.3", opacity: 0.5)
        ]),
        "waves": Drawing(name: "Waves", w: 212, h: 51.7, strokes: [
            .init(d: "M6,10.6 Q30.9,1.4 55.9,10.6 T105.7,10.6 T155.6,10.6 T206,10.6"),
            .init(d: "M6,25.8 Q30.9,16.7 55.9,25.8 T105.7,25.8 T155.6,25.8 T206,25.8", opacity: 0.7),
            .init(d: "M6,41.1 Q30.9,32 55.9,41.1 T105.7,41.1 T155.6,41.1 T206,41.1", opacity: 0.45)
        ]),
        "trail": Drawing(name: "Trail", w: 62.7, h: 212, strokes: [
            .init(d: "M56.7,206 C35.7,178 64.4,157 45.5,126.1 C28.7,97.4 -4.2,107.9 9.1,70.1 C18.2,44.9 30.8,33 22.4,14.1", dash: [0.7, 3.2]),
            .init(d: "M24.9,9.2 A3.2,3.2 0 1 0 18.6,9.2 A3.2,3.2 0 1 0 24.9,9.2 Z")
        ]),
        "doorway": Drawing(name: "Doorway", w: 126.3, h: 212, strokes: [
            .init(d: "M19.7,198 L19.7,49.4 A43.4,43.4 0 0 1 106.6,49.4 L106.6,198"),
            .init(d: "M30,198 L30,52.8 A33.1,33.1 0 0 1 96.3,52.8 L96.3,198", opacity: 0.45),
            .init(d: "M6,198 L120.3,198"),
            .init(d: "M15.1,206 L111.2,206", opacity: 0.5)
        ]),
        "vine": Drawing(name: "Vine", w: 40.6, h: 212, strokes: [
            .init(d: "M17.3,206 C7.8,167.9 30,142.5 18,104.4 C8.4,72.7 28.1,47.3 20.5,6"),
            .init(d: "M16.8,158.3 A5.1,2.2 -40 1 0 9,164.8 A5.1,2.2 -40 1 0 16.8,158.3 Z"),
            .init(d: "M32.3,135.9 A5.1,2.2 35 1 0 24,130.1 A5.1,2.2 35 1 0 32.3,135.9 Z"),
            .init(d: "M14.5,85.6 A5.1,2.2 -35 1 0 6.2,91.5 A5.1,2.2 -35 1 0 14.5,85.6 Z"),
            .init(d: "M34.4,62.5 A5.1,2.2 30 1 0 25.6,57.4 A5.1,2.2 30 1 0 34.4,62.5 Z"),
            .init(d: "M20.5,20 A5.1,2.2 -30 1 0 11.7,25 A5.1,2.2 -30 1 0 20.5,20 Z")
        ]),
        "star": Drawing(name: "Star", w: 212, h: 212, strokes: [
            .init(d: "M102.4,40 L108.8,95.3 L164,101.7 L108.8,108.1 L102.4,163.3 L96,108.1 L40.7,101.7 L96,95.3 Z"),
            .init(d: "M102.4,6 L102.4,27.3", opacity: 0.6),
            .init(d: "M102.4,176.1 L102.4,197.4", opacity: 0.6),
            .init(d: "M6,101.7 L27.3,101.7", opacity: 0.6),
            .init(d: "M177.5,101.7 L198.8,101.7", opacity: 0.6),
            .init(d: "M14.6,27.3 A1.6,1.6 0 1 0 11.5,27.3 A1.6,1.6 0 1 0 14.6,27.3 Z", fill: true),
            .init(d: "M191.8,20.2 A1.6,1.6 0 1 0 188.7,20.2 A1.6,1.6 0 1 0 191.8,20.2 Z", fill: true),
            .init(d: "M177.7,204.4 A1.6,1.6 0 1 0 174.5,204.4 A1.6,1.6 0 1 0 177.7,204.4 Z", fill: true),
            .init(d: "M28.8,190.3 A1.6,1.6 0 1 0 25.7,190.3 A1.6,1.6 0 1 0 28.8,190.3 Z", fill: true),
            .init(d: "M206,133.6 A1.6,1.6 0 1 0 202.9,133.6 A1.6,1.6 0 1 0 206,133.6 Z", fill: true)
        ]),
        "ring": Drawing(name: "Ring", w: 212, h: 212, strokes: [
            .init(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z")
        ]),
        "rings": Drawing(name: "Rings", w: 212, h: 212, strokes: [
            .init(d: "M206,106 A100,100 0 1 0 6,106 A100,100 0 1 0 206,106 Z"),
            .init(d: "M191.5,106 A85.5,85.5 0 1 0 20.5,106 A85.5,85.5 0 1 0 191.5,106 Z", opacity: 0.5)
        ]),
        "horizon": Drawing(name: "Horizon", w: 212, h: 144.2, strokes: [
            .init(d: "M172.1,72.1 A66.1,66.1 0 1 0 39.9,72.1 A66.1,66.1 0 1 0 172.1,72.1 Z"),
            .init(d: "M6,88.5 L206,88.5")
        ]),
        "quote": Drawing(name: "Quote mark", w: 212, h: 158.5, strokes: [
            .init(d: "M54.8,152.5 Q42.2,152.5 32.8,147.5 Q23.3,142.5 17.5,134.1 Q12.3,125.7 9.1,114.1 Q6,102.6 6,90 Q6,64.3 19.4,41.7 Q32.8,19.1 61.1,6 L65.8,15.4 Q51.1,22.3 39.9,35.1 Q28.6,48 26.5,62.2 Q23.3,73.2 25.9,83.7 Q37.5,71.1 56.9,71.1 Q74.8,71.1 86.3,81.9 Q97.9,92.6 97.9,111.5 Q97.9,129.9 85.8,141.2 Q73.7,152.5 54.8,152.5 Z", fill: true),
            .init(d: "M163,152.5 Q150.4,152.5 140.9,147.5 Q131.5,142.5 125.7,134.1 Q120.4,125.7 117.3,114.1 Q114.1,102.6 114.1,90 Q114.1,64.3 127.5,41.7 Q140.9,19.1 169.3,6 L174,15.4 Q159.3,22.3 148,35.1 Q136.7,48 134.6,62.2 Q131.5,73.2 134.1,83.7 Q145.6,71.1 165.1,71.1 Q182.9,71.1 194.5,81.9 Q206,92.6 206,111.5 Q206,129.9 193.9,141.2 Q181.9,152.5 163,152.5 Z", fill: true)
        ]),
        "plaincross": Drawing(name: "Plain cross", w: 212, h: 212, strokes: [
            .init(d: "M106,6 L106,206"),
            .init(d: "M41,69 L171,69")
        ])
    ]

    /// §4: the bundled drawing `key` as an item — `id` = the key, `rotation` 0, its box centred at
    /// `centre` and `width` wide (both wu), in `color` (`#RRGGBB`). A non-nil `strokeOpacity` is
    /// set on every stroke of the copy; nil leaves the library's. Nil for an unknown key.
    static func item(key: String, centre: CGPoint, width: CGFloat, color: String,
                     strokeOpacity: Double? = nil) -> LineArtLayer.Item? {
        guard let drawing = drawings[key] else { return nil }
        var strokes = drawing.strokes
        if let strokeOpacity {
            strokes = strokes.map { stroke in
                var copy = stroke
                copy.opacity = strokeOpacity
                return copy
            }
        }
        return LineArtLayer.Item(
            id: key, name: drawing.name, w: drawing.w, h: drawing.h, strokes: strokes,
            color: color, tones: [], center: centre, width: width, rotation: 0)
    }

    /// §4: in wu, the box that lays the `quote` drawing exactly over the ink of U+201C set in the
    /// classic face at Bold, size `wu(200)`, when that text's top-left corner is at (`wu(18)`,
    /// `textTop`) — the baseline sits one ascender below the top. The drawing is that glyph's
    /// outline normalised so its longer side is 200 units inside a 6-unit margin, so the ink's
    /// longer side maps to 200 library units and the box's origin is the ink's origin less 6 units.
    /// FLAGGED LITERALS — 18 and 200 are the theme proof's quote placement and size (393 wide);
    /// 200 and 6 are the library's normalisation.
    static func quoteBox(textTop: CGFloat) -> (centre: CGPoint, width: CGFloat) {
        let size = wu(200)
        let font = CanvasTextObject.Font.classic.uiFont(weight: .bold, size: size) as CTFont
        var character: UniChar = 0x201C
        var glyph = CGGlyph()
        guard CTFontGetGlyphsForCharacters(font, &character, &glyph, 1),
              let drawing = drawings["quote"] else {
            return (CGPoint(x: wu(18) + size / 2, y: textTop + size / 2), size)
        }
        // Baseline origin, y up.
        let ink = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)
        let ascender = CTFontGetAscent(font)
        let scale = max(ink.width, ink.height) / 200            // wu per library unit
        let width = CGFloat(drawing.w) * scale
        let height = CGFloat(drawing.h) * scale
        let left = wu(18) + ink.minX - 6 * scale
        let top = textTop + ascender - ink.maxY - 6 * scale
        return (CGPoint(x: left + width / 2, y: top + height / 2), width)
    }

    /// A proof value (393 wide) in wu (440 wide).
    private static func wu(_ proof: CGFloat) -> CGFloat { proof * 440 / 393 }
}
