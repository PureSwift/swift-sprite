//
//  SceneArchiveConstraints.swift
//  SpriteFormats
//

import SpriteCore
import SpriteGraph

/// A node's archived `SKConstraint`, with the nodes it refers to as archive object IDs.
struct ArchiveConstraint: Sendable {

    enum Kind: Sendable {
        case position(x: ConstraintRange, y: ConstraintRange)
        /// A distance or orientation target: a point in a node's coordinates, or with no node
        /// a point in the constrained node's parent's. A node target is its origin.
        case distance(ConstraintRange, node: Int?, point: Vector2)
        case orientation(node: Int?, point: Vector2, offset: ConstraintRange)
        case rotation(ConstraintRange)
    }

    let kind: Kind
    let isEnabled: Bool
    let referenceNode: Int?

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        let fields = try graph.dictionary(value)
        func node(_ key: String) throws -> Int? {
            try graph.isNull(fields[key]) ? nil : graph.reference(fields[key], field: key)
        }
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
        isEnabled = try graph.boolean(fields["_enabled"], default: true)
        referenceNode = try node("_referenceNode")
    }

    /// Archive object IDs of the nodes the constraint refers to.
    var nodeIDs: [Int] {
        var ids = referenceNode.map { [$0] } ?? []
        switch kind {
        case let .distance(_, node, _), let .orientation(node, _, _):
            if let node { ids.append(node) }
        case .position, .rotation:
            break
        }
        return ids
    }

    /// The engine constraint, referring to the nodes built for the archive's objects.
    @MainActor func makeConstraint(nodes: [Int: Node]) -> Constraint? {
        func target(_ node: Int?, _ point: Vector2) -> Constraint.Target? {
            guard let node else { return .point(point) }
            return nodes[node].map { .pointInNode(point, $0) }
        }
        let constraint: Constraint
        switch kind {
        case let .position(x, y):
            constraint = Constraint(.position(x: x, y: y))
        case let .distance(range, node, point):
            guard let target = target(node, point) else { return nil }
            constraint = Constraint(.distance(range, to: target))
        case let .orientation(node, point, offset):
            guard let target = target(node, point) else { return nil }
            constraint = Constraint(.orientation(to: target, offset: offset))
        case let .rotation(range):
            constraint = Constraint(.rotation(range))
        }
        constraint.isEnabled = isEnabled
        if let referenceNode {
            guard let node = nodes[referenceNode] else { return nil }
            constraint.referenceNode = node
        }
        return constraint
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
