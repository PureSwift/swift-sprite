//
//  SceneArchiveShape.swift
//  SpriteFormats
//

import Foundation
import SpriteCore
import SpriteGraph

/// An archived `SKShapeNode`'s path and drawing. SpriteKit doesn't archive a shape node's blend
/// mode or shaders.
struct ArchiveShape: Sendable {
    var path: Path
    var fillColor: Color
    var strokeColor: Color
    var lineWidth: Float
    var glowWidth: Float
    var lineCap: ShapeNode.LineCap
    var lineJoin: ShapeNode.LineJoin
    var miterLimit: Float
    var isAntialiased: Bool
    var fillTexture: ArchiveTexture?
    var strokeTexture: ArchiveTexture?

    init(_ fields: [String: PropertyValue], graph: KeyedArchive) throws {
        path = try graph.isNull(fields["_cgPath"]) ? Path() : try graph.archivedPath(fields["_cgPath"])
        func color(_ prefix: String, _ fallback: Color) throws -> Color {
            try Color(red: graph.number(fields[prefix + "R"], default: fallback.red),
                      green: graph.number(fields[prefix + "G"], default: fallback.green),
                      blue: graph.number(fields[prefix + "B"], default: fallback.blue),
                      alpha: graph.number(fields[prefix + "A"], default: fallback.alpha))
        }
        fillColor = try color("_fillColor", .clear)
        strokeColor = try color("_strokeColor", .white)
        lineWidth = try graph.number(fields["_lineWidth"], default: 1)
        glowWidth = try graph.number(fields["_smoothWidth"], default: 0)
        miterLimit = try graph.number(fields["_miterLimit"], default: 0.5)
        guard lineWidth >= 0, glowWidth >= 0, miterLimit >= 0, lineWidth.isFinite, glowWidth.isFinite, miterLimit.isFinite else {
            throw SceneArchiveError.invalid("Invalid shape line settings")
        }
        switch try graph.number(fields["_lineCap"], default: 0) {
        case 0: lineCap = .butt
        case 1: lineCap = .round
        case 2: lineCap = .square
        default: throw SceneArchiveError.invalid("Invalid shape line cap")
        }
        switch try graph.number(fields["_lineJoin"], default: 2) {
        case 0: lineJoin = .miter
        case 1: lineJoin = .round
        case 2: lineJoin = .bevel
        default: throw SceneArchiveError.invalid("Invalid shape line join")
        }
        isAntialiased = try graph.boolean(fields["_smoothStroke"], default: true)
        fillTexture = try graph.isNull(fields["_fillTexture"]) ? nil : try ArchiveTexture(fields["_fillTexture"]!, graph: graph)
        strokeTexture = try graph.isNull(fields["_strokeTexture"]) ? nil : try ArchiveTexture(fields["_strokeTexture"]!, graph: graph)
    }

    @MainActor func makeNode(fillTexture: Texture?, strokeTexture: Texture?) -> ShapeNode {
        let shape = ShapeNode(path: path)
        shape.fillColor = fillColor
        shape.strokeColor = strokeColor
        shape.lineWidth = lineWidth
        shape.glowWidth = glowWidth
        shape.lineCap = lineCap
        shape.lineJoin = lineJoin
        shape.miterLimit = miterLimit
        shape.isAntialiased = isAntialiased
        shape.fillTexture = fillTexture
        shape.strokeTexture = strokeTexture
        return shape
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
