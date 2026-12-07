//
//  SceneArchiveConstraints.swift
//  SpriteFormats
//

import SpriteCore
import SpriteGraph

extension ArchiveConstraint {

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        let fields = try graph.dictionary(value)
        func node(_ key: String) throws -> Int? {
            try graph.isNull(fields[key]) ? nil : graph.reference(fields[key], field: key)
        }
        let kind: Kind
        switch try graph.className(fields) {
        case "SKPositionConstraint":
            kind = .position(x: try Self.range(fields["_xRange"], graph: graph),
                             y: try Self.range(fields["_yRange"], graph: graph))
        case "SKDistanceConstraint":
            kind = .distance(try Self.range(fields["_distanceRange"], graph: graph), node: try node("_node"),
                             point: try graph.vector(fields["_point"], default: .zero))
        case "SKOrientationConstraint":
            kind = .orientation(node: try node("_node"), point: try graph.vector(fields["_point"], default: .zero),
                                offset: try Self.range(fields["_offset"], graph: graph))
        case "SKRotationConstraint":
            kind = .rotation(try Self.range(fields["_zRotationRange"], graph: graph))
        default:
            throw SceneArchiveError.unsupported("Constraint class")
        }
        try self.init(kind: kind, isEnabled: graph.boolean(fields["_enabled"], default: true),
                      referenceNode: node("_referenceNode"))
    }

    /// An archived `SKRange`; SpriteKit stores open limits as the largest finite double.
    private static func range(_ value: PropertyValue?, graph: KeyedArchive) throws -> ConstraintRange {
        let value = try graph.resolve(value)
        if case .null = value { return .unlimited }
        let fields = try graph.dictionary(value)
        guard try graph.className(fields) == "SKRange" else { throw SceneArchiveError.unsupported("Range class") }
        func limit(_ key: String, open: Float) throws -> Float {
            switch try graph.resolve(fields[key]) {
            case .null: return open
            case let .number(number) where !number.isNaN:
                return abs(number) >= Double(Float.greatestFiniteMagnitude) ? (number < 0 ? -.infinity : .infinity) : Float(number)
            default: throw SceneArchiveError.invalid("Invalid constraint range")
            }
        }
        return ConstraintRange(lowerLimit: try limit("_lowerLimit", open: -.infinity),
                               upperLimit: try limit("_upperLimit", open: .infinity))
    }
}
