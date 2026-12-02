//
//  NodeMoveTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
import SpritePhysics
@testable import SpriteGraph

/// Moving nodes to new parents, against the positions SpriteKit's `move(toParent:)` gave.
@MainActor @Suite struct NodeMoveTests {

    private func node(_ position: Vector2 = .zero, rotation: Float = 0, scale: Vector2 = .one) -> Node {
        let node = Node()
        node.position = position
        node.zRotation = rotation
        node.scale = scale
        return node
    }

    /// Moves a node from under `from` to under `to`, both children of a scene, and returns it.
    private func moved(_ moving: Node, from: Node, to: Node, inScene: Bool = true) -> Node {
        let root: Node = inScene ? Scene(size: [400, 400]) : Node()
        root.addChild(from)
        root.addChild(to)
        from.addChild(moving)
        to.addChild(Node())
        moving.move(toParent: to)
        #expect(moving.parent === to && to.children.last === moving && !from.children.contains { $0 === moving })
        return moving
    }

    private func near(_ value: Vector2, _ expected: Vector2) -> Bool {
        let error = value - expected
        return abs(error.x) < 1e-3 && abs(error.y) < 1e-3
    }

    @Test func positionsStayWhereTheyAre() {
        let translated = moved(node([5, 7]), from: node([100, 50]), to: node([-20, 30]))
        #expect(near(translated.position, [125, 27]))
        let turned = moved(node([5, 7], rotation: 0.3), from: node([100, 50], rotation: 0.5),
                           to: node([-20, 30], rotation: -1.2))
        #expect(near(turned.position, [17.2563, 123.1483]))
        let scaled = moved(node([5, 7], scale: [3, 1.5]), from: node(rotation: 0.5, scale: [2, 2]),
                           to: node([10, 0], scale: [0.5, 0.5]))
        #expect(near(scaled.position, [-15.8723, 34.1608]))
        #expect(near(moved(node([5, 7]), from: node(rotation: 0.5, scale: [2, 1]), to: node()).position,
                     [5.4198, 10.9373]))
        #expect(near(moved(node([5, 7]), from: node(rotation: 0.5), to: node(scale: [2, 1])).position, [0.5160, 8.5402]))
        #expect(near(moved(node([5, 7]), from: node(scale: [-1, 1]), to: node()).position, [-5, 7]))
        #expect(near(moved(node([5, 7]), from: node(), to: node(scale: [1, -2])).position, [5, -3.5]))
    }

    @Test func rotationScaleAndDepthAreKept() {
        let moving = node([5, 7], rotation: 0.3, scale: [3, 1.5])
        moving.zPosition = 3
        _ = moved(moving, from: node([100, 50], rotation: 0.5, scale: [2, 2]), to: node(rotation: -1.2))
        #expect(moving.zRotation == 0.3 && moving.scale == [3, 1.5] && moving.zPosition == 3)
    }

    @Test func treesConvertThroughTheirRoots() {
        let loose = moved(node([5, 7]), from: node([100, 50], rotation: 0.5), to: node([-20, 30]), inScene: false)
        #expect(near(loose.position, [121.0319, 28.5402]))
        // Between scenes, and to and from nodes outside any tree.
        let first = Scene(size: [1, 1]), second = Scene(size: [1, 1])
        let from = node([100, 0]), to = node([7, 0])
        first.addChild(from)
        second.addChild(to)
        let moving = node([5, 0])
        from.addChild(moving)
        moving.move(toParent: to)
        #expect(moving.position == [98, 0])
        let orphan = node([5, 0])
        orphan.move(toParent: to)
        #expect(orphan.position == [-2, 0])
        let leaving = node([5, 0])
        from.addChild(leaving)
        leaving.move(toParent: node([9, 0]))
        #expect(leaving.position == [96, 0])
    }

    @Test func movingToTheSameParentDoesNothing() {
        let parent = node([100, 0]), moving = node([1, 2])
        parent.addChild(moving)
        parent.addChild(Node())
        moving.move(toParent: parent)
        #expect(parent.children.first === moving && moving.position == [1, 2])
    }

    @Test func aParentScaledToZeroLeavesNoPosition() {
        let moving = node([5, 3])
        _ = moved(moving, from: node([100, 0]), to: node([7, 0], scale: .zero))
        #expect(moving.position.x.isNaN && moving.position.y.isNaN)
        let flat = node([2, 0], scale: [0, 1])
        let inner = node([4, 5])
        _ = moved(inner, from: flat, to: node([100, 0]))
        #expect(inner.position == [-98, 5])
    }

    @Test func bodiesStayPutInTheScene() {
        let scene = Scene(size: [400, 400])
        scene.physicsWorld.gravity = .zero
        let from = node([100, 0]), to = node([30, 0], rotation: .pi / 2)
        scene.addChild(from)
        scene.addChild(to)
        let moving = node([5, 3])
        moving.physicsBody = PhysicsBody(circleOfRadius: 1)
        from.addChild(moving)
        scene.advance(by: .seconds(1.0 / 60))
        moving.move(toParent: to)
        scene.advance(by: .seconds(1.0 / 60))
        #expect(near(moving.physicsBody!.position, [105, 3]))
        #expect(near(moving.convert(.zero, to: scene), [105, 3]))
    }
}
