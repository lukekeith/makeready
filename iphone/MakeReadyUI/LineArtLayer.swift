//
//  LineArtLayer.swift
//  MakeReadyUI
//
//  Built from C-179-line-art-layer in d2m (§2 geometry, §3 states, §4 props).
//  PREVIEW ONLY: referenced by no screen, route, tab or flag.
//

import SwiftUI

/// C-179 LineArtLayer — the one drawing view for placed line art. Draws `items` in array order
/// (later on top) in a 440-wu-wide, top-anchored space: each drawing's strokes scale into its box
/// while the line weight stays constant (§2, D6, D7). Paints no background, adds no padding, does
/// not clip, takes no touch and is hidden from accessibility (§2, D20, D30).
struct LineArtLayer: View {

    /// One placed drawing (§4). Field names are the reference's and the document contract's.
    struct Item: Identifiable, Equatable {
        let id: String
        /// Not drawn; the host uses it for the Edit-mode accessibility label (D30).
        let name: String
        /// The drawing's own viewBox.
        let w: Double
        let h: Double
        let strokes: [Stroke]
        /// `#RRGGBB` — tone 1, and the colour of any tone with no entry in `tones`.
        let color: String
        /// 0–2 `#RRGGBB` colours: `[0]` for tone 2, `[1]` for tone 3.
        let tones: [String]
        /// The box centre, in wu, from the view's top-left corner.
        let center: CGPoint
        /// The box width, in wu; height = `width × h / w`.
        let width: CGFloat
        /// Degrees, clockwise, about `center`.
        let rotation: Double
    }

    /// One path of a drawing (§4). The optionals keep the stored entry's shape.
    struct Stroke: Equatable {
        /// SVG path data in the drawing's `w × h` space.
        let d: String
        /// 1, 2 or 3; absent = 1.
        var tone: Int?
        /// 0–1; absent = 1.
        var opacity: Double?
        /// Dash lengths in the drawing's units; absent = solid.
        var dash: [Double]?
        /// `true` = filled in the stroke's colour and not stroked.
        var fill: Bool?
    }

    let items: [Item]

    // FLAGGED LITERAL — C-179 §2: 440, the page width in wu (artwork constant, no spacing token).
    private static let pageWidth: CGFloat = 440
    // FLAGGED LITERAL — C-179 §2 / §1 deviation 1: line weight 2 × 440/393 = 2.2392 wu, no token.
    private static let lineWeight: CGFloat = 2.2392

    var body: some View {
        GeometryReader { proxy in
            // §2 Space: `u` turns one wu into points; the height is never used for placement.
            let u = proxy.size.width / Self.pageWidth
            ZStack(alignment: .topLeading) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if item.w > 0, item.h > 0, item.width > 0 {
                        drawing(item, u: u)
                            .ui2Element("Drawing \(index + 1)")
                            .rotationEffect(.degrees(item.rotation))
                            .position(x: item.center.x * u, y: item.center.y * u)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .ui2Element("LineArtLayer")
    }

    /// One item's box (§2): `width` wu wide, `width × h / w` wu tall, its strokes in array order.
    private func drawing(_ item: Item, u: CGFloat) -> some View {
        let boxWidth = item.width * u
        let scale = boxWidth / CGFloat(item.w)
        return ZStack {
            ForEach(Array(item.strokes.enumerated()), id: \.offset) { _, stroke in
                let shape = StrokeShape(d: stroke.d, viewBoxWidth: CGFloat(item.w))
                let color = Self.color(of: stroke, in: item)
                if stroke.fill == true {
                    // §2 Fill: filled (non-zero winding), not stroked.
                    shape.fill(color)
                } else {
                    // §2 Line weight: stroked after scaling, round caps and joins; dash × `s`.
                    shape.stroke(color, style: StrokeStyle(
                        lineWidth: Self.lineWeight * u,
                        lineCap: .round,
                        lineJoin: .round,
                        dash: Self.dash(stroke.dash, scale: scale)
                    ))
                }
            }
        }
        .frame(width: boxWidth, height: boxWidth * CGFloat(item.h / item.w))
    }

    /// §2 Dash: lengths are in the drawing's units and scale with it. Absent, or lengths that
    /// cannot dash a line (none above zero, any below), = solid.
    private static func dash(_ lengths: [Double]?, scale: CGFloat) -> [CGFloat] {
        guard let lengths, lengths.contains(where: { $0 > 0 }), !lengths.contains(where: { $0 < 0 }) else {
            return []
        }
        return lengths.map { CGFloat($0) * scale }
    }

    /// §2 Colour and tone (D9): tone 1 → `color`; tone 2 → `tones[0]`; tone 3 → `tones[1]`; a tone
    /// with no (parseable) entry draws in `color`. The stroke's opacity multiplies the result.
    private static func color(of stroke: Stroke, in item: Item) -> Color {
        let toneIndex = (stroke.tone ?? 1) - 2
        let toned = item.tones.indices.contains(toneIndex) ? hex(item.tones[toneIndex]) : nil
        // FLAGGED LITERAL — C-179 §2 Out-of-contract input: an unparseable `color` draws white.
        let base = toned ?? hex(item.color) ?? .white
        return base.opacity(min(max(stroke.opacity ?? 1, 0), 1))
    }

    /// `#RRGGBB` → a colour; anything else is nil. Page data, not a token (§2).
    private static func hex(_ raw: String) -> Color? {
        guard raw.hasPrefix("#") else { return nil }
        let digits = raw.dropFirst()
        guard digits.count == 6, digits.allSatisfy(\.isHexDigit), let rgb = UInt32(digits, radix: 16) else {
            return nil
        }
        return Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        )
    }
}

/// One stroke's path, scaled uniformly so the drawing's viewBox exactly fills the item's box (§2).
/// A `d` that does not parse draws nothing.
private struct StrokeShape: Shape {
    let d: String
    let viewBoxWidth: CGFloat

    func path(in rect: CGRect) -> Path {
        guard viewBoxWidth > 0, let path = SVGPathData.path(d) else { return Path() }
        let scale = rect.width / viewBoxWidth
        return path.applying(
            CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale)
        )
    }
}

/// SVG path data → `Path` (§2): the full grammar, `M L H V C S Q T A Z`, absolute and relative.
/// Any malformed input yields nil — the stroke then draws nothing.
private struct SVGPathData {
    private let bytes: [UInt8]
    private var index = 0
    private var path = Path()
    private var current = CGPoint.zero
    private var subpathStart = CGPoint.zero
    /// The previous segment's last control point, for `S` (cubic) and `T` (quadratic).
    private var lastCubicControl: CGPoint?
    private var lastQuadControl: CGPoint?

    static func path(_ d: String) -> Path? {
        var parser = SVGPathData(bytes: Array(d.utf8))
        return parser.parse() ? parser.path : nil
    }

    private init(bytes: [UInt8]) {
        self.bytes = bytes
    }

    private mutating func parse() -> Bool {
        skipSeparators()
        guard index < bytes.count else { return false }
        var first = true
        while index < bytes.count {
            let command = Character(UnicodeScalar(bytes[index]))
            guard command.isLetter else { return false }
            index += 1
            // A path starts with a moveto.
            if first, command != "M", command != "m" { return false }
            first = false
            guard run(command) else { return false }
            skipSeparators()
        }
        return true
    }

    /// One command and its implicit repetitions.
    private mutating func run(_ command: Character) -> Bool {
        if command == "Z" || command == "z" {
            path.closeSubpath()
            current = subpathStart
            lastCubicControl = nil
            lastQuadControl = nil
            return true
        }
        var step = command
        repeat {
            guard segment(step) else { return false }
            // Further coordinate pairs after a moveto are linetos.
            if step == "M" { step = "L" } else if step == "m" { step = "l" }
        } while startsNumber()
        return true
    }

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    private mutating func segment(_ command: Character) -> Bool {
        let relative = command.isLowercase
        let origin = relative ? current : .zero
        var cubicControl: CGPoint?
        var quadControl: CGPoint?
        switch command.uppercased() {
        case "M":
            guard let point = point(origin) else { return false }
            path.move(to: point)
            current = point
            subpathStart = point
        case "L":
            guard let point = point(origin) else { return false }
            path.addLine(to: point)
            current = point
        case "H":
            guard let x = number() else { return false }
            current = CGPoint(x: origin.x + x, y: current.y)
            path.addLine(to: current)
        case "V":
            guard let y = number() else { return false }
            current = CGPoint(x: current.x, y: origin.y + y)
            path.addLine(to: current)
        case "C":
            guard let c1 = point(origin), let c2 = point(origin), let end = point(origin) else { return false }
            path.addCurve(to: end, control1: c1, control2: c2)
            cubicControl = c2
            current = end
        case "S":
            guard let c2 = point(origin), let end = point(origin) else { return false }
            path.addCurve(to: end, control1: reflected(lastCubicControl), control2: c2)
            cubicControl = c2
            current = end
        case "Q":
            guard let control = point(origin), let end = point(origin) else { return false }
            path.addQuadCurve(to: end, control: control)
            quadControl = control
            current = end
        case "T":
            guard let end = point(origin) else { return false }
            let control = reflected(lastQuadControl)
            path.addQuadCurve(to: end, control: control)
            quadControl = control
            current = end
        case "A":
            guard let rx = number(), let ry = number(), let turn = number(),
                  let large = flag(), let sweep = flag(), let end = point(origin) else { return false }
            arc(to: end, rx: rx, ry: ry, degrees: turn, large: large, sweep: sweep)
            current = end
        default:
            return false
        }
        lastCubicControl = cubicControl
        lastQuadControl = quadControl
        return true
    }

    /// The previous control point mirrored through the current point; the current point when the
    /// previous segment was not the same kind of curve.
    private func reflected(_ control: CGPoint?) -> CGPoint {
        guard let control else { return current }
        return CGPoint(x: 2 * current.x - control.x, y: 2 * current.y - control.y)
    }

    // swiftlint:disable:next function_parameter_count
    private mutating func arc(to end: CGPoint, rx rawRX: CGFloat, ry rawRY: CGFloat, degrees: CGFloat,
                              large: Bool, sweep: Bool) {
        let start = current
        guard start != end else { return }
        var rx = abs(rawRX)
        var ry = abs(rawRY)
        guard rx > 0, ry > 0 else {
            path.addLine(to: end)
            return
        }
        // SVG 1.1 F.6.5 — endpoint to centre parameterisation.
        let phi = degrees * .pi / 180
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)
        let dx = (start.x - end.x) / 2
        let dy = (start.y - end.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy
        let y1 = -sinPhi * dx + cosPhi * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 {
            rx *= sqrt(lambda)
            ry *= sqrt(lambda)
        }
        let denominator = rx * rx * y1 * y1 + ry * ry * x1 * x1
        let numerator = rx * rx * ry * ry - denominator
        let factor = (large != sweep ? 1 : -1) * sqrt(max(0, numerator / denominator))
        let cxp = factor * rx * y1 / ry
        let cyp = -factor * ry * x1 / rx
        let center = CGPoint(
            x: cosPhi * cxp - sinPhi * cyp + (start.x + end.x) / 2,
            y: sinPhi * cxp + cosPhi * cyp + (start.y + end.y) / 2
        )
        let startAngle = atan2((y1 - cyp) / ry, (x1 - cxp) / rx)
        var delta = atan2((-y1 - cyp) / ry, (-x1 - cxp) / rx) - startAngle
        if sweep, delta < 0 { delta += 2 * .pi }
        if !sweep, delta > 0 { delta -= 2 * .pi }

        // One cubic per quarter turn or less.
        let count = max(1, Int(ceil(abs(delta) / (.pi / 2) - 1e-9)))
        let step = delta / CGFloat(count)
        let handle = 4 / 3 * tan(step / 4)
        func point(_ angle: CGFloat) -> CGPoint {
            CGPoint(
                x: center.x + rx * cos(angle) * cosPhi - ry * sin(angle) * sinPhi,
                y: center.y + rx * cos(angle) * sinPhi + ry * sin(angle) * cosPhi
            )
        }
        func tangent(_ angle: CGFloat) -> CGPoint {
            CGPoint(
                x: -rx * sin(angle) * cosPhi - ry * cos(angle) * sinPhi,
                y: -rx * sin(angle) * sinPhi + ry * cos(angle) * cosPhi
            )
        }
        for segment in 0..<count {
            let from = startAngle + CGFloat(segment) * step
            let to = from + step
            let p1 = point(from)
            let p2 = segment == count - 1 ? end : point(to)
            let t1 = tangent(from)
            let t2 = tangent(to)
            path.addCurve(
                to: p2,
                control1: CGPoint(x: p1.x + handle * t1.x, y: p1.y + handle * t1.y),
                control2: CGPoint(x: p2.x - handle * t2.x, y: p2.y - handle * t2.y)
            )
        }
    }

    // MARK: Tokens

    private mutating func skipSeparators() {
        while index < bytes.count, Self.separators.contains(bytes[index]) { index += 1 }
    }

    private mutating func startsNumber() -> Bool {
        skipSeparators()
        guard index < bytes.count else { return false }
        let byte = bytes[index]
        return Self.digits.contains(byte) || byte == Self.plus || byte == Self.minus || byte == Self.dot
    }

    private mutating func point(_ origin: CGPoint) -> CGPoint? {
        guard let x = number(), let y = number() else { return nil }
        return CGPoint(x: origin.x + x, y: origin.y + y)
    }

    /// An arc flag: a single `0` or `1`, which may run straight into the next number.
    private mutating func flag() -> Bool? {
        skipSeparators()
        guard index < bytes.count, bytes[index] == 0x30 || bytes[index] == 0x31 else { return nil }
        defer { index += 1 }
        return bytes[index] == 0x31
    }

    private mutating func number() -> CGFloat? {
        skipSeparators()
        let start = index
        if index < bytes.count, bytes[index] == Self.plus || bytes[index] == Self.minus { index += 1 }
        var digitCount = takeDigits()
        if index < bytes.count, bytes[index] == Self.dot {
            index += 1
            digitCount += takeDigits()
        }
        guard digitCount > 0 else { return nil }
        // An exponent only when digits follow it — `e` is otherwise not part of the number.
        if index < bytes.count, bytes[index] == 0x65 || bytes[index] == 0x45 {
            let mark = index
            index += 1
            if index < bytes.count, bytes[index] == Self.plus || bytes[index] == Self.minus { index += 1 }
            if takeDigits() == 0 { index = mark }
        }
        guard let value = Double(String(decoding: bytes[start..<index], as: UTF8.self)), value.isFinite else {
            return nil
        }
        return CGFloat(value)
    }

    private mutating func takeDigits() -> Int {
        let start = index
        while index < bytes.count, Self.digits.contains(bytes[index]) { index += 1 }
        return index - start
    }

    private static let separators: Set<UInt8> = [0x20, 0x09, 0x0a, 0x0c, 0x0d, 0x2c]
    private static let digits: ClosedRange<UInt8> = 0x30...0x39
    private static let plus: UInt8 = 0x2b
    private static let minus: UInt8 = 0x2d
    private static let dot: UInt8 = 0x2e
}
