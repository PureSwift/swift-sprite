//
//  ConstraintTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
import SpritePhysics
@testable import SpriteGraph

/// Expected values were measured with SpriteKit's `SKConstraint`s on the same scenes.
@MainActor @Suite struct ConstraintTests {

    func step(_ scene: Scene, frames: Int = 1) {
        for _ in 0 ..< frames { scene.advance(by: .seconds(1.0 / 60)) }
    }

    func near(_ a: Vector2, _ b: Vector2) -> Bool { abs(a.x - b.x) < 0.001 && abs(a.y - b.y) < 0.001 }
    func near(_ a: Float, _ b: Float) -> Bool { abs(a - b) < 0.0001 }

    @Test func rangesClampAndMayBeOpen() {
        #expect(ConstraintRange(value: 10, variance: 3) == ConstraintRange(lowerLimit: 7, upperLimit: 13))
        #expect(ConstraintRange(lowerLimit: 5).clamp(-100) == 5 && ConstraintRange(lowerLimit: 5).clamp(1e9) == 1e9)
        #expect(ConstraintRange(constantValue: 2).clamp(9) == 2)
        #expect(ConstraintRange.unlimited.clamp(-3) == -3)
    }

    @Test func positionLimitsUseTheParentsCoordinates() {
        let scene = Scene(size: [400, 400])
        let node = Node()
        node.position = [150, -20]
        node.constraints = [.positionX(ConstraintRange(lowerLimit: 0, upperLimit: 100)), .positionY(ConstraintRange(lowerLimit: 0))]
        scene.addChild(node)
        let parent = Node()
        parent.position = [100, 100]
        parent.scale = [2, 2]
        let child = Node()
        child.position = [80, 0]
        child.constraints = [.positionX(ConstraintRange(upperLimit: 10))]
        parent.addChild(child)
        scene.addChild(parent)
        // With a rotated reference node, the limits apply along its axes.
        let reference = Node()
        reference.position = [50, 0]
        reference.zRotation = .pi / 2
        scene.addChild(reference)
        let referenced = Node()
        referenced.position = [200, 0]
        let limit = Constraint.positionX(ConstraintRange(lowerLimit: -10, upperLimit: 10))
        limit.referenceNode = reference
        referenced.constraints = [limit]
        scene.addChild(referenced)
        let tooFar = Node()
        tooFar.position = [20, 60]
        let along = Constraint.positionY(ConstraintRange(upperLimit: 0))
        along.referenceNode = reference
        tooFar.constraints = [along]
        scene.addChild(tooFar)
        step(scene)
        #expect(node.position == [100, 0])
        #expect(child.position == [10, 0])
        #expect(near(referenced.position, [200, 0]))
        // (20, 60) is (60, 30) in the reference's frame; limiting y to 0 there gives (50, 60).
        #expect(near(tooFar.position, [50, 60]))
    }

    @Test func distanceMovesAlongTheLineToTheTarget() {
        let scene = Scene(size: [400, 400])
        let target = Node()
        target.position = [10, 10]
        scene.addChild(target)
        func constrained(at position: Vector2, _ constraint: Constraint, in parent: Node? = nil) -> Node {
            let node = Node()
            node.position = position
            node.constraints = [constraint]
            (parent ?? scene).addChild(node)
            return node
        }
        let far = constrained(at: [110, 10], .distance(ConstraintRange(upperLimit: 50), to: target))
        let close = constrained(at: [20, 10], .distance(ConstraintRange(lowerLimit: 80), to: target))
        let onTarget = constrained(at: [10, 10], .distance(ConstraintRange(lowerLimit: 30), to: target))
        let toPoint = constrained(at: [0, 0], .distance(ConstraintRange(upperLimit: 5), to: Vector2(100, 0)))
        // Measured in the parent's coordinates: a scaled parent halves the scene distance.
        let parent = Node()
        parent.position = [100, 100]
        parent.scale = [2, 2]
        scene.addChild(parent)
        let origin = Node()
        scene.addChild(origin)
        let child = constrained(at: [80, 0], .distance(ConstraintRange(upperLimit: 50), to: origin), in: parent)
        step(scene)
        #expect(near(far.position, [60, 10]))
        #expect(near(close.position, [90, 10]))
        #expect(near(onTarget.position, [10, 10]))
        #expect(near(toPoint.position, [95, 0]))
        #expect(near(child.position, [-3.333, -32.051]))
    }

    @Test func orientationFacesTheTargetWithinTheOffset() {
        let scene = Scene(size: [400, 400])
        let target = Node()
        target.position = [100, 100]
        scene.addChild(target)
        func oriented(_ rotation: Float, _ constraint: Constraint, in parent: Node? = nil) -> Node {
            let node = Node()
            node.zRotation = rotation
            node.constraints = [constraint]
            (parent ?? scene).addChild(node)
            return node
        }
        let facing = oriented(0, .orient(to: target))
        let quarter = oriented(0, .orient(to: target, offset: ConstraintRange(constantValue: .pi / 2)))
        let within = oriented(0.2, .orient(to: target, offset: ConstraintRange(lowerLimit: -0.5, upperLimit: 0.5)))
        let beyond = oriented(2, .orient(to: target, offset: ConstraintRange(lowerLimit: -0.5, upperLimit: 0.5)))
        let behind = oriented(0, .orient(to: Vector2(-100, 0)))
        // Angles run from 0 to 2π, and the offset isn't wrapped before it is limited.
        let low = Node()
        low.position = [-100, -100]
        scene.addChild(low)
        let unwrapped = oriented(0, .orient(to: low, offset: ConstraintRange(lowerLimit: -0.5, upperLimit: 0.5)))
        let turned = oriented(7, .orient(to: Vector2(100, 0), offset: ConstraintRange(lowerLimit: -0.5, upperLimit: 0.5)))
        let parent = Node()
        parent.zRotation = 1
        scene.addChild(parent)
        let inParent = oriented(0, .orient(to: Vector2(100, 0)), in: parent)
        step(scene)
        #expect(near(facing.zRotation, 0.7854))
        #expect(near(quarter.zRotation, 2.3562))
        #expect(near(within.zRotation, 0.2854))
        #expect(near(beyond.zRotation, 1.2854))
        #expect(near(behind.zRotation, 3.1416))
        #expect(near(unwrapped.zRotation, 3.4270))
        #expect(near(turned.zRotation, 0.5))
        #expect(near(inParent.zRotation, 0))
    }

    @Test func rotationLimitsDoNotWrap() {
        let scene = Scene(size: [400, 400])
        let range = ConstraintRange(lowerLimit: -0.5, upperLimit: 0.5)
        let nodes = [1, 3, -3, 6, 0.3].map { (rotation: Float) -> Node in
            let node = Node()
            node.zRotation = rotation
            node.constraints = [.zRotation(range)]
            scene.addChild(node)
            return node
        }
        // Relative to a reference node's rotation.
        let reference = Node()
        reference.zRotation = 1
        scene.addChild(reference)
        let relative = Node()
        relative.zRotation = 1.5
        let limit = Constraint.zRotation(ConstraintRange(lowerLimit: -0.2, upperLimit: 0.2))
        limit.referenceNode = reference
        relative.constraints = [limit]
        scene.addChild(relative)
        step(scene)
        #expect(nodes.map(\.zRotation) == [0.5, 0.5, -0.5, 0.5, 0.3])
        #expect(near(relative.zRotation, 1.2))
    }

    @Test func constraintsApplyInOrderAfterActionsAndPhysics() {
        let scene = Scene(size: [400, 400])
        let disabled = Node()
        disabled.position = [150, 0]
        let off = Constraint.positionX(ConstraintRange(upperLimit: 100))
        off.isEnabled = false
        disabled.constraints = [off]
        let first = Node()
        first.position = [150, 0]
        first.constraints = [.positionX(ConstraintRange(upperLimit: 100)), .distance(ConstraintRange(upperLimit: 20), to: Vector2.zero)]
        let second = Node()
        second.position = [150, 0]
        second.constraints = [.distance(ConstraintRange(upperLimit: 20), to: Vector2.zero), .positionX(ConstraintRange(lowerLimit: 50))]
        let moved = Node()
        moved.position = [100, 0]
        moved.constraints = [.distance(ConstraintRange(upperLimit: 50), to: Vector2.zero)]
        moved.run(.move(by: [30, 0], duration: .zero))
        for node in [disabled, first, second, moved] { scene.addChild(node) }
        step(scene)
        #expect(disabled.position == [150, 0])
        #expect(first.position == [20, 0])
        #expect(second.position == [50, 0])
        #expect(near(moved.position, [50, 0]))
    }

    @Test func constrainedBodiesKeepTheirVelocity() throws {
        let scene = Scene(size: [400, 400])
        let node = Node()
        node.position = [0, 100]
        node.physicsBody = PhysicsBody(circleOfRadius: 5)
        node.constraints = [.positionY(ConstraintRange(lowerLimit: 90))]
        scene.addChild(node)
        step(scene, frames: 30)
        #expect(node.position == [0, 90])
        // SpriteKit's body kept falling: -740 points per second after half a second.
        #expect(try #require(node.physicsBody).velocity.y < -400)
    }
}
