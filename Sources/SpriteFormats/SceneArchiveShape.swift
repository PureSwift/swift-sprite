//
//  SceneArchiveShape.swift
//  SpriteFormats
//

import Foundation
import SpriteCore
import SpriteGraph

extension ArchiveShape {

    init(_ fields: [String: PropertyValue], graph: KeyedArchive) throws {
        let path = try graph.isNull(fields["_cgPath"]) ? Path() : try graph.archivedPath(fields["_cgPath"])
        func color(_ prefix: String, _ fallback: Color) throws -> Color {
            try Color(red: graph.number(fields[prefix + "R"], default: fallback.red),
                      green: graph.number(fields[prefix + "G"], default: fallback.green),
                      blue: graph.number(fields[prefix + "B"], default: fallback.blue),
                      alpha: graph.number(fields[prefix + "A"], default: fallback.alpha))
        }
        let lineWidth = try graph.number(fields["_lineWidth"], default: 1)
        let glowWidth = try graph.number(fields["_smoothWidth"], default: 0)
        let miterLimit = try graph.number(fields["_miterLimit"], default: 0.5)
        guard lineWidth >= 0, glowWidth >= 0, miterLimit >= 0, lineWidth.isFinite, glowWidth.isFinite, miterLimit.isFinite else {
            throw SceneArchiveError.invalid("Invalid shape line settings")
        }
        let lineCap: ShapeNode.LineCap
        switch try graph.number(fields["_lineCap"], default: 0) {
        case 0: lineCap = .butt
        case 1: lineCap = .round
        case 2: lineCap = .square
        default: throw SceneArchiveError.invalid("Invalid shape line cap")
        }
        let lineJoin: ShapeNode.LineJoin
        switch try graph.number(fields["_lineJoin"], default: 2) {
        case 0: lineJoin = .miter
        case 1: lineJoin = .round
        case 2: lineJoin = .bevel
        default: throw SceneArchiveError.invalid("Invalid shape line join")
        }
        try self.init(path: path, fillColor: color("_fillColor", .clear), strokeColor: color("_strokeColor", .white),
            lineWidth: lineWidth, glowWidth: glowWidth, lineCap: lineCap, lineJoin: lineJoin, miterLimit: miterLimit,
            isAntialiased: graph.boolean(fields["_smoothStroke"], default: true),
            fillTexture: graph.isNull(fields["_fillTexture"]) ? nil : ArchiveTexture(fields["_fillTexture"]!, graph: graph),
            strokeTexture: graph.isNull(fields["_strokeTexture"]) ? nil : ArchiveTexture(fields["_strokeTexture"]!, graph: graph))
    }
}

extension KeyedArchive {

    /// An archived `CGPath`: dictionaries of an element type and its points, scaled by `scale`.
    func archivedPath(_ value: PropertyValue?, scale: Float = 1) throws -> Path {
        let elements = try array(value)
        guard elements.count <= 65536 else { throw SceneArchiveError.invalid("Path has too many elements") }
        var path = Path()
        for element in elements {
            let fields = try dictionary(element)
            let keys = try array(fields["NS.keys"])
            let values = try array(fields["NS.objects"])
            guard keys.count == values.count else { throw SceneArchiveError.invalid("Invalid path element") }
            var entry: [String: PropertyValue] = [:]
            for (key, value) in zip(keys, values) {
                guard let name = try string(key) else { throw SceneArchiveError.invalid("Invalid path element") }
                entry[name] = value
            }
            let points = try array(entry["points"]).map { point -> Vector2 in
                let value = try vector(point, default: .zero) * scale
                guard value.x.isFinite, value.y.isFinite, abs(value.x) <= 1_000_000, abs(value.y) <= 1_000_000 else {
                    throw SceneArchiveError.invalid("Invalid path point")
                }
                return value
            }
            switch (try number(entry["type"], default: -1), points.count) {
            case (0, 1): path.move(to: points[0])
            case (1, 1): path.addLine(to: points[0])
            case (2, 2): path.addQuadCurve(to: points[1], control: points[0])
            case (3, 3): path.addCurve(to: points[2], control1: points[0], control2: points[1])
            case (4, _): path.closeSubpath()
            default: throw SceneArchiveError.invalid("Invalid path element")
            }
        }
        return path
    }
}
