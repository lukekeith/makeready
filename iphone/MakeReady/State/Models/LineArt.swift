//
//  LineArt.swift
//  line-art-editing D3, D14, D22 — the line-art library's drawings and a page's own copies of them.
//
//  `GET /api/line-art` returns `LineArtDrawing`s; a page stores `LineArtPlacement`s in `content.lineArt[]`
//  (a copy of the drawing, never a reference — D3). `ActivityDocument.lineArt` reads and writes them over the raw JSON.
//

import Foundation

/// One stroke of a drawing, in the drawing's own `w` × `h` box.
struct LineArtStroke: Codable, Hashable {
    var d: String
    /// 1, 2 or 3 — which of the page's line tones the stroke takes; nil = the line colour itself.
    var tone: Int?
    var opacity: Double?
    var dash: [Double]?
    var fill: Bool?
}

/// A library row, as the server serves it.
struct LineArtDrawing: Codable, Hashable, Identifiable {
    var key: String
    var name: String
    /// `object` or `edge`.
    var kind: String
    var w: Double
    var h: Double
    var tags: [String]
    var strokes: [LineArtStroke]

    var id: String { key }
}

/// `GET /api/line-art`.
struct LineArtResponse: Codable {
    let success: Bool
    let art: [LineArtDrawing]?
    let error: String?
}

/// One entry of a page's `content.lineArt[]`: the drawing's copy plus where the page puts it.
/// `x`, `y` are the box centre in wu (D22), `width` is in wu, `rotation` in degrees.
struct LineArtPlacement: Hashable, Identifiable {
    var id: String
    var artKey: String
    var name: String
    var kind: String
    var w: Double
    var h: Double
    var strokes: [LineArtStroke]
    /// `#RRGGBB`.
    var color: String
    var tones: [String]?
    var x: Double
    var y: Double
    var width: Double
    var rotation: Double
    /// theme-artwork D11: the design or theme id this entry is the untouched default of; nil once it is edited, and on
    /// every entry a leader placed. Written explicitly — nil removes the key.
    var fromTheme: String?

    init(id: String, artKey: String, name: String, kind: String, w: Double, h: Double, strokes: [LineArtStroke],
         color: String, tones: [String]?, x: Double, y: Double, width: Double, rotation: Double, fromTheme: String? = nil) {
        self.id = id
        self.artKey = artKey
        self.name = name
        self.kind = kind
        self.w = w
        self.h = h
        self.strokes = strokes
        self.color = color
        self.tones = tones
        self.x = x
        self.y = y
        self.width = width
        self.rotation = rotation
        self.fromTheme = fromTheme
    }

    /// nil when a field the contract requires is missing or the wrong type. An optional field of the wrong type reads as nil.
    init?(json: JSONValue) {
        guard case .object = json,
              case .string(let id)? = json[path: ["id"]], case .string(let artKey)? = json[path: ["artKey"]],
              case .string(let name)? = json[path: ["name"]], case .string(let kind)? = json[path: ["kind"]],
              case .number(let w)? = json[path: ["w"]], case .number(let h)? = json[path: ["h"]],
              let strokesJSON = json[path: ["strokes"]], let strokes = Self.decode([LineArtStroke].self, strokesJSON),
              case .string(let color)? = json[path: ["color"]],
              case .number(let x)? = json[path: ["transform", "x"]], case .number(let y)? = json[path: ["transform", "y"]],
              case .number(let width)? = json[path: ["transform", "width"]],
              case .number(let rotation)? = json[path: ["transform", "rotation"]] else { return nil }
        var fromTheme: String?
        if case .string(let mark)? = json[path: ["fromTheme"]] { fromTheme = mark }
        self.init(id: id, artKey: artKey, name: name, kind: kind, w: w, h: h, strokes: strokes, color: color,
                  tones: json[path: ["tones"]].flatMap { Self.decode([String].self, $0) },
                  x: x, y: y, width: width, rotation: rotation, fromTheme: fromTheme)
    }

    /// The entry as the contract stores it. A nil `tones` or `fromTheme` is left out, never written as null.
    var json: JSONValue { written(over: nil) }

    /// The entry written over `base`: only the contract's keys are set, so any other key `base` carries survives (D3).
    func written(over base: JSONValue?) -> JSONValue {
        var entry = base ?? .object([:])
        if case .object = entry {} else { entry = .object([:]) }
        entry[path: ["id"]] = .string(id)
        entry[path: ["artKey"]] = .string(artKey)
        entry[path: ["name"]] = .string(name)
        entry[path: ["kind"]] = .string(kind)
        entry[path: ["w"]] = .number(w)
        entry[path: ["h"]] = .number(h)
        entry[path: ["strokes"]] = Self.encode(strokes) ?? .array([])
        entry[path: ["color"]] = .string(color)
        entry[path: ["tones"]] = tones.map { .array($0.map(JSONValue.string)) }
        entry[path: ["fromTheme"]] = fromTheme.map(JSONValue.string)
        if case .object(_)? = entry[path: ["transform"]] {} else { entry[path: ["transform"]] = .object([:]) }
        entry[path: ["transform", "x"]] = .number(x)
        entry[path: ["transform", "y"]] = .number(y)
        entry[path: ["transform", "width"]] = .number(width)
        entry[path: ["transform", "rotation"]] = .number(rotation)
        return entry
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ value: JSONValue) -> T? {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func encode<T: Encodable>(_ value: T) -> JSONValue? {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        return try? JSONDecoder().decode(JSONValue.self, from: data)
    }
}
