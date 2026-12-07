//
//  Constraint.swift
//  SpriteGraph
//

import SpriteCore
import SpriteMath

/// Lower and upper limits for a constraint, like SpriteKit's `SKRange`. Either side may be
/// unlimited.
nonisolated public struct ConstraintRange: Hashable, Sendable {

    public var lowerLimit: Float
    public var upperLimit: Float

    public init(lowerLimit: Float = -.infinity, upperLimit: Float = .infinity) {
        self.lowerLimit = lowerLimit
        self.upperLimit = upperLimit
    }

    /// Exactly `value`.
    public init(constantValue value: Float) {
        self.init(lowerLimit: value, upperLimit: value)
    }

    /// From `value - variance` to `value + variance`.
    public init(value: Float, variance: Float) {
        self.init(lowerLimit: value - variance, upperLimit: value + variance)
    }

    public static let unlimited = ConstraintRange()

    /// The value moved within the limits; with crossed limits, the lower one wins.
    public func clamp(_ value: Float) -> Float {
        max(lowerLimit, min(upperLimit, value))
    }
}

/// Limits a node's position or rotation each frame after actions and physics, like
/// SpriteKit's `SKConstraint`. Constraints work in the node's parent's coordinates, or for
/// position and rotation limits in ``referenceNode``'s, and apply in the order a node lists them.
@export(interface)
public final class Constraint {

    /// What a distance or orientation constraint measures from.
    nonisolated public enum Target {
        case node(Node)
        /// A point in the constrained node's parent's coordinates.
        case point(Vector2)
        /// A point in another node's coordinates.
        case pointInNode(Vector2, Node)
    }

    nonisolated public enum Kind {
        /// Keeps the position within ranges on each axis.
        case position(x: ConstraintRange, y: ConstraintRange)
        /// Keeps the distance to a target within a range, moving along the line to it.
        case distance(ConstraintRange, to: Target)
        /// Turns the node toward a target; the range limits how far its rotation may differ
        /// from facing it straight on (`zRotation` zero faces +x).
        case orientation(to: Target, offset: ConstraintRange)
        /// Keeps `zRotation` within a range.
        case rotation(ConstraintRange)
    }

    public var kind: Kind

    /// Disabled constraints are skipped.
    public var isEnabled = true

    #if $Embedded
    /// For position and rotation limits, the node whose coordinates they are measured in,
    /// instead of the constrained node's parent.
    public var referenceNode: Node? {
        get { _referenceNode.node }
        set { _referenceNode = NodeLink(newValue) }
    }

    private var _referenceNode = NodeLink<Node>()
    #else
    /// For position and rotation limits, the node whose coordinates they are measured in,
    /// instead of the constrained node's parent.
    public weak var referenceNode: Node?
    #endif

    public init(_ kind: Kind) {
        self.kind = kind
    }

    public static func positionX(_ range: ConstraintRange) -> Constraint {
        Constraint(.position(x: range, y: .unlimited))
    }

    public static func positionY(_ range: ConstraintRange) -> Constraint {
        Constraint(.position(x: .unlimited, y: range))
    }

    public static func position(x: ConstraintRange, y: ConstraintRange) -> Constraint {
        Constraint(.position(x: x, y: y))
    }

    public static func distance(_ range: ConstraintRange, to node: Node) -> Constraint {
        Constraint(.distance(range, to: .node(node)))
    }

    public static func distance(_ range: ConstraintRange, to point: Vector2) -> Constraint {
        Constraint(.distance(range, to: .point(point)))
    }

    public static func distance(_ range: ConstraintRange, to point: Vector2, in node: Node) -> Constraint {
        Constraint(.distance(range, to: .pointInNode(point, node)))
    }

    public static func orient(to node: Node, offset: ConstraintRange = ConstraintRange(constantValue: 0)) -> Constraint {
        Constraint(.orientation(to: .node(node), offset: offset))
    }

    public static func orient(to point: Vector2, offset: ConstraintRange = ConstraintRange(constantValue: 0)) -> Constraint {
        Constraint(.orientation(to: .point(point), offset: offset))
    }

    public static func orient(to point: Vector2, in node: Node,
                              offset: ConstraintRange = ConstraintRange(constantValue: 0)) -> Constraint {
        Constraint(.orientation(to: .pointInNode(point, node), offset: offset))
    }

    public static func zRotation(_ range: ConstraintRange) -> Constraint {
        Constraint(.rotation(range))
    }

    /// Moves or turns `node` to satisfy the constraint.
    func apply(to node: Node) {
        guard isEnabled, let parent = node.parent else { return }
        switch kind {
        case let .position(xRange, yRange):
            if let reference = referenceNode, reference !== parent {
                let point = parent.convert(node.position, to: reference)
                let clamped = Vector2(xRange.clamp(point.x), yRange.clamp(point.y))
                if clamped != point { node.position = reference.convert(clamped, to: parent) }
            } else {
                node.position = Vector2(xRange.clamp(node.position.x), yRange.clamp(node.position.y))
            }
        case let .distance(range, target):
            guard let center = Self.point(of: target, in: parent) else { return }
            let offset = node.position - center
            let distance = (offset.x * offset.x + offset.y * offset.y).squareRoot()
            // A node on the target has no direction to move in.
            guard distance > 0 else { return }
            let clamped = range.clamp(distance)
            if clamped != distance { node.position = center + offset * (clamped / distance) }
        case let .orientation(target, offsetRange):
            guard let point = Self.point(of: target, in: parent) else { return }
            let delta = point - node.position
            guard delta.x != 0 || delta.y != 0 else { return }
            // SpriteKit reports the facing angle within [0, 2π) and clamps the raw difference.
            var facing = Math.atan2(delta.y, delta.x)
            if facing < 0 { facing += 2 * .pi }
            node.zRotation = facing + offsetRange.clamp(node.zRotation - facing)
        case let .rotation(range):
            if let reference = referenceNode, reference !== parent {
                let base = Self.worldRotation(of: reference) - Self.worldRotation(of: parent)
                node.zRotation = base + range.clamp(node.zRotation - base)
            } else {
                node.zRotation = range.clamp(node.zRotation)
            }
        }
    }

    private static func point(of target: Target, in parent: Node) -> Vector2? {
        switch target {
        case let .node(node):
            guard let targetParent = node.parent else { return node === parent ? .zero : nil }
            return targetParent.convert(node.position, to: parent)
        case let .point(point):
            return point
        case let .pointInNode(point, node):
            return node.convert(point, to: parent)
        }
    }

    private static func worldRotation(of node: Node) -> Float {
        var rotation: Float = 0
        var current: Node? = node
        while let node = current {
            rotation += node.zRotation
            current = node.parent
        }
        return rotation
    }
}
