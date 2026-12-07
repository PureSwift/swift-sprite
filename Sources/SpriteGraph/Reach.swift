//
//  Reach.swift
//  SpriteGraph
//

import SpriteCore
import SpriteMath

/// The rotations a node may take as a joint of a reach, like `SKReachConstraints`.
nonisolated public struct ReachConstraints: Hashable, Sendable {

    /// The smallest rotation, in radians.
    public var lowerAngleLimit: Float

    /// The largest rotation, in radians.
    public var upperAngleLimit: Float

    /// SpriteKit's defaults allow a full turn from zero.
    public init(lowerAngleLimit: Float = 0, upperAngleLimit: Float = 2 * .pi) {
        self.lowerAngleLimit = lowerAngleLimit
        self.upperAngleLimit = upperAngleLimit
    }
}

/// A node an action refers to without keeping it.
@export(interface)
final class NodeReference {

    #if $Embedded
    var node: Node? {
        get { _node.node }
        set { _node = NodeLink(newValue) }
    }

    private var _node = NodeLink<Node>()
    #else
    weak var node: Node?
    #endif

    nonisolated init(_ node: Node?) {
        self.node = node
    }
}

#if $Embedded
// Embedded builds have no main actor, so the reference isn't isolated to it, but a scene is
// still used from one thread there.
extension NodeReference: @unchecked Sendable { }
#endif

/// Where a reach action stretches to.
nonisolated enum ReachTarget: Sendable {

    /// A point in the scene's coordinates.
    case point(Vector2)

    /// A node's position, as it is when the action starts.
    case node(NodeReference)
}

/// Bends a chain of nodes so an end node touches a target, as SpriteKit's reach actions do.
///
/// SpriteKit solves by cyclic coordinate descent: from the end node's parent up to the root, each
/// joint turns to point the end node at the target. A turn too small to matter is skipped, and the
/// solve stops once every joint of a pass skips its turn, or once the end node is within a point
/// of the target. Each joint is kept within its ``Node/reachConstraints``. All of this, the
/// thresholds included, was measured from SpriteKit.
struct ReachSolver {

    /// SpriteKit stops once the end node is closer than this, in points.
    static let closeEnough: Float = 1

    /// SpriteKit skips a turn smaller than this, in radians.
    static let smallestTurn: Float = 0.0045

    /// A bound on passes over the chain, which SpriteKit's solves never come near.
    static let maximumPasses = 1000

    /// From the root down, the nodes that turn.
    let joints: [Node]

    /// The joints' rotations when the solve starts.
    let start: [Float]

    private let end: Node

    /// The root's parent in the top node's space.
    private let base: Matrix3x3

    /// The top of the end node's tree, whose space is the scene's when it's a scene.
    let top: Node

    /// The chain from `end`'s parent up to `root`, or to the top of the tree without a root. With
    /// a root that isn't an ancestor of `end`, nothing turns.
    init(end: Node, root: Node?) {
        self.end = end
        var joints: [Node] = []
        var ancestor = end.parent
        var found = root == nil
        while let node = ancestor {
            joints.append(node)
            if node === root {
                found = true
                break
            }
            ancestor = node.parent
        }
        self.joints = found ? joints.reversed() : []
        start = self.joints.map { $0.zRotation }
        var top = end
        while let parent = top.parent { top = parent }
        let toTop = top.localMatrix.inverse ?? .identity
        base = self.joints.first?.parent.map { toTop * $0.worldMatrix } ?? toTop
        self.top = top
    }

    /// The end node's position in the top node's space with the joints at `rotations`.
    func endPoint(_ rotations: [Float]) -> Vector2 {
        positions(rotations).end
    }

    /// The joints' positions, and the end node's, in the top node's space.
    private func positions(_ rotations: [Float]) -> (joints: [Vector2], end: Vector2, flipped: [Bool]) {
        var matrix = base
        var points: [Vector2] = []
        var flipped: [Bool] = []
        points.reserveCapacity(joints.count)
        for (joint, rotation) in zip(joints, rotations) {
            flipped.append(matrix.columns.0.x * matrix.columns.1.y - matrix.columns.0.y * matrix.columns.1.x < 0)
            matrix = matrix * Transform2D(position: joint.position, rotation: rotation, scale: joint.scale).matrix
            points.append(matrix.transform(point: .zero))
        }
        return (points, (matrix * end.localMatrix).transform(point: .zero), flipped)
    }

    /// The joints' rotations that reach for `target`, a point in the top node's space. Each joint
    /// turns the shorter way from where it started, as SpriteKit's do.
    func solve(toward target: Vector2) -> [Float] {
        zip(start, solved(toward: target)).map { start, end in start + Self.wrap(end - start) }
    }

    private func solved(toward target: Vector2) -> [Float] {
        var rotations = start
        guard !joints.isEmpty else { return rotations }
        if magnitude(endPoint(rotations) - target) < Self.closeEnough { return rotations }
        for _ in 0 ..< Self.maximumPasses {
            var skipped = 0
            for index in joints.indices.reversed() {
                let (points, end, flipped) = positions(rotations)
                let turn = Self.turn(from: end - points[index], to: target - points[index])
                guard abs(turn) >= Self.smallestTurn else {
                    skipped += 1
                    continue
                }
                var rotation = rotations[index] + (flipped[index] ? -turn : turn)
                // Limits a full turn or more apart, such as SpriteKit's defaults, leave a joint free.
                if let limits = joints[index].reachConstraints, limits.upperAngleLimit - limits.lowerAngleLimit < 2 * .pi {
                    rotation = min(max(rotation, limits.lowerAngleLimit), limits.upperAngleLimit)
                }
                rotations[index] = rotation
                if magnitude(endPoint(rotations) - target) < Self.closeEnough { return rotations }
            }
            if skipped == joints.count { break }
        }
        return rotations
    }

    /// The angle from one direction to another; none when they point straight apart, as in SpriteKit.
    static func turn(from a: Vector2, to b: Vector2) -> Float {
        let lengths = magnitude(a) * magnitude(b)
        guard lengths > 0 else { return 0 }
        let cosine = min(max((a * b).sum() / lengths, -1), 1)
        let cross = a.x * b.y - a.y * b.x
        return cross > 0 ? Math.acos(cosine) : cross < 0 ? -Math.acos(cosine) : 0
    }

    /// An angle in `[-π, π)`.
    static func wrap(_ angle: Float) -> Float {
        var wrapped = Math.fmod(angle + .pi, 2 * .pi)
        if wrapped < 0 { wrapped += 2 * .pi }
        return wrapped - .pi
    }

    /// How far SpriteKit counts the end node as moving from `start` to `rotations`: the lengths
    /// between eight even steps of the way, leaving out the last.
    func distance(to rotations: [Float]) -> Float {
        var total: Float = 0
        var previous = endPoint(start)
        for step in 1 ..< 8 {
            let t = Float(step) / 8
            let point = endPoint(zip(start, rotations).map { $0 + ($1 - $0) * t })
            total += magnitude(point - previous)
            previous = point
        }
        return total
    }

    /// Turns the joints `t` of the way from where they started to `rotations`. A scene doesn't
    /// turn, as SpriteKit's can't.
    func apply(_ rotations: [Float], at t: Float) {
        for (index, joint) in joints.enumerated() where !(joint is Scene) {
            joint.zRotation = start[index] + (rotations[index] - start[index]) * t
        }
    }
}

extension ReachTarget {

    /// The target in the space of `top`, the top of the reaching node's tree: a scene's
    /// coordinates when it's a scene. A node in another tree is taken at its position.
    func point(in top: Node) -> Vector2? {
        switch self {
        case let .point(point):
            return point
        case let .node(reference):
            guard let node = reference.node else { return nil }
            var root = node
            while let parent = root.parent { root = parent }
            guard root === top else { return node.position }
            return (top.localMatrix.inverse ?? .identity).transform(point: node.worldMatrix.transform(point: .zero))
        }
    }
}

/// A vector's length.
nonisolated private func magnitude(_ vector: Vector2) -> Float {
    (vector * vector).sum().squareRoot()
}

extension Node {

    /// The last node down the first children from this one, which SpriteKit takes as a reach's
    /// end when working out how long it takes at a speed.
    var firstDescendantLeaf: Node {
        var node = self
        while let child = node.children.first { node = child }
        return node
    }
}
