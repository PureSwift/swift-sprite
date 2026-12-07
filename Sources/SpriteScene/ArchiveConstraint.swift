//
//  ArchiveConstraint.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph

/// A node's archived `SKConstraint`, with the nodes it refers to as archive object IDs.
nonisolated package struct ArchiveConstraint: Equatable, Sendable {

    nonisolated package enum Kind: Equatable, Sendable {
        case position(x: ConstraintRange, y: ConstraintRange)
        /// A distance or orientation target: a point in a node's coordinates, or with no node
        /// a point in the constrained node's parent's. A node target is its origin.
        case distance(ConstraintRange, node: Int?, point: Vector2)
        case orientation(node: Int?, point: Vector2, offset: ConstraintRange)
        case rotation(ConstraintRange)
    }

    package var kind: Kind
    package var isEnabled: Bool
    package var referenceNode: Int?

    package init(kind: Kind, isEnabled: Bool, referenceNode: Int?) {
        self.kind = kind
        self.isEnabled = isEnabled
        self.referenceNode = referenceNode
    }

    /// Archive object IDs of the nodes the constraint refers to.
    package var nodeIDs: [Int] {
        var ids = referenceNode.map { [$0] } ?? []
        switch kind {
        case let .distance(_, node, _), let .orientation(node, _, _):
            if let node { ids.append(node) }
        case .position, .rotation:
            break
        }
        return ids
    }
}

extension ArchiveConstraint {

    /// The engine constraint, referring to the nodes built for the archive's objects.
    package func makeConstraint(nodes: [Int: Node]) -> Constraint? {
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
}
