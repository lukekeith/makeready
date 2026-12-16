//
//  LineArtEditing.swift
//  MakeReadyUI — the UI 2.0 module
//
//  Built from screen cover-editor in d2m (§3 `LineArtEdit`, `LineArtGesture`, Pure entry points).
//  The value types and pure functions the editor screens share for placed line art.
//  PREVIEW ONLY: referenced by no app screen, route, tab, flag or navigation case.
//

import SwiftUI

/// §3 `LineArtEdit` — what one finished gesture changed on a placed drawing: its `id` plus only
/// the values that moved. `x`, `y` (the box centre) and `width` are in wu; `rotation` in degrees,
/// clockwise.
struct LineArtEdit: Equatable {
    var id: String
    var x: CGFloat?
    var y: CGFloat?
    var width: CGFloat?
    var rotation: Double?
}

/// §3 `lineArtGesture` — capture-only: a live gesture pinned so a render can show it. The drag
/// offset of the drawing `id` (wu, from where it is stored), the engaged guides (page wu) and
/// whether the delete target shows. Production passes nil.
struct LineArtGesture: Equatable {
    var id: String
    var offset: CGSize = .zero
    var guides: [ActivityCanvasGuideSegment] = []
    var deleteTargetShown = false
}

/// §3 Pure entry points — the page a drawing is snapped on, by its drawn height in wu.
enum LineArtPage: Equatable {
    case text(height: CGFloat)
    case cover(height: CGFloat)
    /// activities-editor §65.6 (D9): a Bible block page — `height` its content's (wu), `padding` its
    /// side margins. No horizontal page-centre line and no top or bottom margin: the page scrolls.
    case bible(height: CGFloat, padding: CGFloat)
}

/// activities-editor §65.10: the pure hit test a Bible page's tap ladder (D21) runs.
enum LineArtEditing {
    /// True when `point` (the drawing's own page space, wu) lies within `tolerance` wu of any of
    /// `item`'s strokes as drawn — its box, width and rotation applied — or inside one of its filled
    /// shapes; a filled shape's outline is a stroke too, so the tolerance reaches past its edge. A
    /// stroke whose path does not parse is never hit.
    ///
    /// The reach is measured as the distance to the flattened outline, never as a stroked path's
    /// `contains`: the outline of a stroked closed shape fills its whole inside under the non-zero
    /// rule, so a ring's empty centre would take a tap meant for the verse under it (D21).
    static func strokeHit(_ point: CGPoint, item: LineArtLayer.Item, tolerance: CGFloat) -> Bool {
        guard item.w > 0, item.h > 0, item.width > 0 else { return false }
        let box = item.lineArtBoxSize
        let scale = box.width / CGFloat(item.w)
        let local = item.lineArtLocal(point)
        // The point in the drawing's own viewBox units.
        let inBox = CGPoint(x: (local.x + box.width / 2) / scale, y: (local.y + box.height / 2) / scale)
        let reach = tolerance / scale
        return item.strokes.contains { stroke in
            guard let path = SVGPathData.path(stroke.d) else { return false }
            if stroke.fill == true, path.contains(inBox) { return true }
            return distance(from: inBox, to: path) <= reach
        }
    }

    /// The shortest distance from `point` to `path`'s outline, its curves flattened to segments
    /// (within a quarter of a unit), each closed subpath including its closing segment.
    static func distance(from point: CGPoint, to path: Path) -> CGFloat {
        var best = CGFloat.infinity
        var start = CGPoint.zero
        var last = CGPoint.zero
        func segment(_ a: CGPoint, _ b: CGPoint) {
            let dx = b.x - a.x
            let dy = b.y - a.y
            let length2 = dx * dx + dy * dy
            let t = length2 == 0 ? 0 : max(0, min(1, ((point.x - a.x) * dx + (point.y - a.y) * dy) / length2))
            best = min(best, hypot(point.x - (a.x + t * dx), point.y - (a.y + t * dy)))
        }
        path.cgPath.flattened(threshold: 0.25).applyWithBlock { element in
            let element = element.pointee
            switch element.type {
            case .moveToPoint:
                start = element.points[0]
                last = start
            case .addLineToPoint:
                segment(last, element.points[0])
                last = element.points[0]
            case .closeSubpath:
                segment(last, start)
                last = start
            default:
                break   // a flattened path holds only moves, lines and closes
            }
        }
        return best
    }
}

// MARK: - A placed drawing's geometry (page wu) — activities-editor §64, C-091

extension LineArtLayer.Item {
    /// The eight handles' places on the box, −1…1 per axis: four corners, then four sides.
    static let lineArtHandleDirections: [CGPoint] = [
        CGPoint(x: -1, y: -1), CGPoint(x: 1, y: -1), CGPoint(x: 1, y: 1), CGPoint(x: -1, y: 1),
        CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: -1, y: 0)
    ]

    /// The box before rotation: `width` wide, `width × h / w` tall.
    var lineArtBoxSize: CGSize { CGSize(width: width, height: w > 0 ? width * CGFloat(h / w) : 0) }

    /// The box's axis-aligned bounds, rotation included.
    var lineArtBounds: CGRect {
        ActivitiesEditorScreen.rotatedBounds(center: center, size: lineArtBoxSize, rotation: .degrees(rotation))
    }

    /// A page point in the box's own axes, from its centre.
    func lineArtLocal(_ point: CGPoint) -> CGPoint {
        let radians = -rotation * .pi / 180
        let dx = point.x - center.x
        let dy = point.y - center.y
        return CGPoint(x: dx * cos(radians) - dy * sin(radians), y: dx * sin(radians) + dy * cos(radians))
    }

    /// This drawing placed elsewhere.
    func lineArtPlaced(center: CGPoint, width: CGFloat, rotation: Double) -> Self {
        .init(id: id, name: name, w: w, h: h, strokes: strokes, color: color, tones: tones,
              center: center, width: width, rotation: rotation)
    }
}

extension ActivitiesEditorScreen {
    /// activities-editor §64.8 (D4): the two tools of a selected drawing, Color then Artwork.
    static let lineArtSelectedTools: [Tool] = [.color, .artwork]

    /// activities-editor §64.11 (D6): text's rotation snapping as one stateless answer — the nearest
    /// multiple of 45° when the raw angle is within 4° of it, or within 6° while `engaged`; else
    /// the raw angle.
    static func snapRotation(_ degrees: Double, engaged: Bool) -> Double {
        let nearest = (degrees / Snap.rotationStep).rounded() * Snap.rotationStep
        let window = engaged ? Snap.rotationRelease : Snap.rotationWindow
        return abs(degrees - nearest) <= window ? nearest : degrees
    }

    /// §3 Gestures (line-art-editing D6, D8): the figures of a placed drawing.
    enum LineArt {
        /// FLAGGED LITERAL — cover-editor §3 Resize (D6): width clamps 40–880 wu.
        static let widthLimits: ClosedRange<CGFloat> = 40...880
        /// FLAGGED LITERAL — cover-editor §3 Move (D8): the page is 440 wu wide.
        static let pageWidth: CGFloat = 440
    }

    /// §3 Resize (D6): a drawing's width after a uniform scale, clamped 40–880 wu.
    static func lineArtWidth(from width: CGFloat, scale: CGFloat) -> CGFloat {
        min(max(width * scale, LineArt.widthLimits.lowerBound), LineArt.widthLimits.upperBound)
    }

    /// §3 Move (D8): a moved drawing's centre snapped to the closed list of targets, and the
    /// guides to draw. All lengths are page wu; `size` is the drawing's box before `rotation`
    /// (degrees); `others` are the boxes of the page's texts and its other drawings. Stateless:
    /// nothing is engaged going in, and one wu is one point.
    static func lineArtSnap(_ position: CGPoint, size: CGSize, rotation: Double, others: [CGRect],
                            page: LineArtPage) -> (position: CGPoint, guides: [ActivityCanvasGuideSegment]) {
        let result = lineArtSnap(position, size: size, rotation: rotation, others: others, page: page,
                                 unit: 1, engaged: SnapEngaged())
        return (result.position, result.guides)
    }

    /// §3 Move (D8) with the §18 engine's thresholds and hysteresis: engage within `Snap.engage`
    /// pt, hold until `Snap.release` pt past. `unit` is points per wu; `engaged` is the last
    /// frame's answer. The targets, per axis: the page's vertical centre line (x 220) and its
    /// horizontal centre line (half the drawn height); the margins (x 24 and 416; on a cover 24
    /// from the top and bottom edges, on a text page the engine's top and bottom paddings); the
    /// edges and centres of every box in `others`.
    // swiftlint:disable:next function_parameter_count function_body_length
    static func lineArtSnap(_ position: CGPoint, size: CGSize, rotation: Double, others: [CGRect],
                            page: LineArtPage, unit: CGFloat, engaged: SnapEngaged) -> SnapResult {
        let extent = rotatedBounds(center: .zero, size: size, rotation: .degrees(rotation)).size
        let height: CGFloat
        let top: CGFloat
        let bottom: CGFloat
        switch page {
        case .text(let drawn):
            height = drawn
            top = Snap.top
            bottom = drawn - Snap.bottom
        case .cover(let drawn):
            height = drawn
            top = Snap.padding
            bottom = drawn - Snap.padding
        case .bible(let drawn, _):
            height = drawn
            top = 0
            bottom = drawn
        }
        // §65.6: a Bible page's side margins are its own padding, and it has no vertical page targets.
        var margin = Snap.padding
        var pageRows = true
        if case .bible(_, let padding) = page {
            margin = padding
            pageRows = false
        }
        let anchors: [SnapAnchor] = [.leading, .centre, .trailing]
        func every(_ source: SnapSource, _ value: CGFloat) -> [SnapTarget] {
            anchors.map { SnapTarget(source: source, anchor: $0, value: value) }
        }
        var xTargets = every(.pageCentre, Snap.pageCentre)
            + every(.padding, margin) + every(.padding, LineArt.pageWidth - margin)
        var yTargets = pageRows ? every(.pageCentre, height / 2) + every(.padding, top) + every(.padding, bottom) : []
        for (index, box) in others.enumerated() {
            xTargets += every(.layer(index), box.minX) + every(.layer(index), box.midX) + every(.layer(index), box.maxX)
            yTargets += every(.layer(index), box.minY) + every(.layer(index), box.midY) + every(.layer(index), box.maxY)
        }
        let engageDistance = Snap.engage / unit
        let releaseDistance = Snap.release / unit
        func snapAxis(_ centre: CGFloat, extent: CGFloat, targets: [SnapTarget],
                      engaged: SnapTarget?) -> (value: CGFloat, engaged: SnapTarget?) {
            func shift(_ anchor: SnapAnchor) -> CGFloat {
                switch anchor {
                case .leading: return -extent / 2
                case .centre: return 0
                case .trailing: return extent / 2
                }
            }
            if let engaged, targets.contains(engaged),
               abs(centre + shift(engaged.anchor) - engaged.value) <= releaseDistance {
                return (engaged.value - shift(engaged.anchor), engaged)
            }
            var best: (distance: CGFloat, target: SnapTarget)?
            for target in targets {
                let distance = abs(centre + shift(target.anchor) - target.value)
                if distance <= engageDistance, distance < (best?.distance ?? .infinity) {
                    best = (distance, target)
                }
            }
            guard let target = best?.target else { return (centre, nil) }
            return (target.value - shift(target.anchor), target)
        }
        let x = snapAxis(position.x, extent: extent.width, targets: xTargets, engaged: engaged.x)
        let y = snapAxis(position.y, extent: extent.height, targets: yTargets, engaged: engaged.y)
        let snapped = CGPoint(x: x.value, y: y.value)
        let box = CGRect(x: snapped.x - extent.width / 2, y: snapped.y - extent.height / 2,
                         width: extent.width, height: extent.height)
        var guides: [ActivityCanvasGuideSegment] = []
        if let target = x.engaged {
            if case .layer(let index) = target.source {
                // A guide to another box runs between the two.
                let other = others[index]
                guides.append(.init(from: CGPoint(x: target.value, y: min(box.minY, other.minY)),
                                    to: CGPoint(x: target.value, y: max(box.maxY, other.maxY))))
            } else {
                guides.append(.init(from: CGPoint(x: target.value, y: 0), to: CGPoint(x: target.value, y: height)))
            }
        }
        if let target = y.engaged {
            if case .layer(let index) = target.source {
                let other = others[index]
                guides.append(.init(from: CGPoint(x: min(box.minX, other.minX), y: target.value),
                                    to: CGPoint(x: max(box.maxX, other.maxX), y: target.value)))
            } else {
                guides.append(.init(from: CGPoint(x: 0, y: target.value),
                                    to: CGPoint(x: LineArt.pageWidth, y: target.value)))
            }
        }
        return SnapResult(position: snapped, guides: guides, engaged: SnapEngaged(x: x.engaged, y: y.engaged))
    }
}
