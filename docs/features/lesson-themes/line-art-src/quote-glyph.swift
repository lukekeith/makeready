// The outline of the opening double quotation mark (U+201C) in Playfair Display Bold — the face
// the text and Bible themes draw their quote mark in — as line-art paths, one per contour.
// gen4.mjs holds the output as the `quote` drawing (theme-artwork D6, D7).
//
//   swift quote-glyph.swift ../../../../iphone/MakeReadyUI/Resources/Fonts/PlayfairDisplay/PlayfairDisplay-Bold.ttf
//
// Prints a JSON array of path strings: M / L / Q / C / Z with "x,y" pairs, y pointing down, on a
// 1000-unit em. gen4.mjs's normaliser rescales them to the library's canvas.
import CoreGraphics
import CoreText
import Foundation

let fontPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "iphone/MakeReadyUI/Resources/Fonts/PlayfairDisplay/PlayfairDisplay-Bold.ttf"
guard let provider = CGDataProvider(url: URL(fileURLWithPath: fontPath) as CFURL), let graphicsFont = CGFont(provider) else {
    FileHandle.standardError.write(Data("cannot read the font at \(fontPath)\n".utf8))
    exit(1)
}
let font = CTFontCreateWithGraphicsFont(graphicsFont, 1000, nil, nil)
var character: UniChar = 0x201C
var glyph = CGGlyph()
guard CTFontGetGlyphsForCharacters(font, &character, &glyph, 1), let outline = CTFontCreatePathForGlyph(font, glyph, nil) else {
    FileHandle.standardError.write(Data("the font has no glyph for U+201C\n".utf8))
    exit(1)
}

func number(_ value: CGFloat) -> String {
    let rounded = (value * 10).rounded() / 10
    return rounded == rounded.rounded() ? String(Int(rounded)) : String(format: "%.1f", rounded)
}
/// One point as "x,y" with y pointing down (a font's y points up).
func point(_ p: CGPoint) -> String { "\(number(p.x)),\(number(-p.y))" }

var contours: [String] = []
var current = ""
outline.applyWithBlock { element in
    let points = element.pointee.points
    switch element.pointee.type {
    case .moveToPoint:
        if !current.isEmpty { contours.append(current) }
        current = "M\(point(points[0]))"
    case .addLineToPoint:
        current += " L\(point(points[0]))"
    case .addQuadCurveToPoint:
        current += " Q\(point(points[0])) \(point(points[1]))"
    case .addCurveToPoint:
        current += " C\(point(points[0])) \(point(points[1])) \(point(points[2]))"
    case .closeSubpath:
        current += " Z"
    @unknown default:
        break
    }
}
if !current.isEmpty { contours.append(current) }

let json = try JSONSerialization.data(withJSONObject: contours, options: [.prettyPrinted])
print(String(decoding: json, as: UTF8.self))
