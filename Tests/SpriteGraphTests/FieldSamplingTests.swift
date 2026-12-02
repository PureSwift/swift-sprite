//
//  FieldSamplingTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
import SpritePhysics
@testable import SpriteGraph

/// Sampled fields, against SpriteKit's `physicsWorld.sampleFields(at:)` after a frame.
@MainActor @Suite struct FieldSamplingTests {

    private static let points: [Vector2] = [[150, 0], [0, 300], [75, 75], [1, 0]]

    private func samples(_ fields: FieldNode..., parent: Node? = nil) -> [Vector2] {
        let scene = Scene(size: [400, 400])
        for field in fields { (parent ?? scene).addChild(field) }
        if let parent { scene.addChild(parent) }
        scene.advance(by: .seconds(1.0 / 60))
        return Self.points.map { scene.physicsWorld.sampleFields(at: $0) }
    }

    private func expect(_ values: [Vector2], _ expected: [Vector2], sourceLocation: SourceLocation = #_sourceLocation) {
        for (point, (value, wanted)) in zip(Self.points, zip(values, expected)) {
            let error = value - wanted
            let scale = max((wanted * wanted).sum().squareRoot(), 1)
            #expect((error * error).sum().squareRoot() <= scale * 1e-3, "at \(point): \(value)",
                    sourceLocation: sourceLocation)
        }
    }

    @Test func eachKindPushesAStillUnitBody() {
        expect(samples(.linearGravity(vector: [0, -9.8])), Array(repeating: [0, -9.8], count: 4))
        expect(samples(.radialGravity()), [[-1, 0], [0, -0.25], [-1.4142, -1.4142], [-22500, 0]])
        expect(samples(.vortex()), [[0, 1], [-1, 0], [-0.70711, 0.70711], [0, 1]])
        expect(samples(.spring()), [[-1, 0], [0, -2], [-0.5, -0.5], [-0.0066667, 0]])
        expect(samples(.electric()), [[1, 0], [0, 0.5], [1, 1], [150, 0]])
        // These push only moving bodies, or set velocities.
        for field in [FieldNode.drag(), .magnetic(), .turbulence(smoothness: 0.5, animationSpeed: 1),
                      .velocity(vector: [2, 1])] {
            expect(samples(field), Array(repeating: .zero, count: 4))
        }
    }

    @Test func customFieldsSeeAStillUnitBody() {
        // The field returns its position, so the sample is the point in meters.
        expect(samples(.custom { sample in
            #expect(sample.velocity == .zero && sample.mass == 1 && sample.charge == 1 && sample.deltaTime == 0)
            return sample.position
        }), [[1, 0], [0, 2], [0.5, 0.5], [0.0066667, 0]])
    }

    @Test func fieldsAddUpWhereTheyReach() {
        expect(samples(.radialGravity(), .linearGravity(vector: [1, 0])), [[0, 0], [1, -0.25], [-0.41421, -1.4142], [-22499, 0]])
        let disabled = FieldNode.radialGravity()
        disabled.isEnabled = false
        let uncategorized = FieldNode.radialGravity()
        uncategorized.categoryBitMask = []
        expect(samples(disabled, uncategorized), Array(repeating: .zero, count: 4))
        let regional = FieldNode.radialGravity()
        regional.region = .circle(radius: 200)
        expect(samples(regional), [[-1, 0], [0, 0], [-1.4142, -1.4142], [-22500, 0]])
        let tuned = FieldNode.radialGravity()
        tuned.strength = 3
        tuned.falloff = 1
        tuned.minimumRadius = 200
        expect(samples(tuned), [[-2.25, 0], [0, -1.5], [-1.591, -1.591], [-2.25, 0]])
    }

    @Test func theFirstExclusiveFieldActsAlone() {
        let exclusive = FieldNode.radialGravity()
        exclusive.isExclusive = true
        exclusive.region = .circle(radius: 200)
        expect(samples(exclusive, .linearGravity(vector: [1, 0])), [[-1, 0], [1, 0], [-1.4142, -1.4142], [-22500, 0]])
        let first = FieldNode.linearGravity(vector: [0, 1])
        first.isExclusive = true
        first.region = .circle(radius: 200)
        let second = FieldNode.linearGravity(vector: [0, 10])
        second.isExclusive = true
        expect(samples(first, second), [[0, 1], [0, 10], [0, 1], [0, 1]])
        // An exclusive velocity field keeps no other field out.
        let velocity = FieldNode.velocity(vector: [5, 0])
        velocity.isExclusive = true
        expect(samples(velocity, .linearGravity(vector: [1, 0])), Array(repeating: [1, 0], count: 4))
    }

    @Test func fieldsAreWhereTheSceneLastSteppedThem() {
        let field = FieldNode.radialGravity()
        field.position = [300, 0]
        let scene = Scene(size: [400, 400])
        scene.addChild(field)
        #expect(scene.physicsWorld.sampleFields(at: .zero) == .zero)
        scene.advance(by: .seconds(1.0 / 60))
        expect([scene.physicsWorld.sampleFields(at: [0, 0]), scene.physicsWorld.sampleFields(at: [0, 300]),
                scene.physicsWorld.sampleFields(at: [450, 0])], [[0.25, 0], [0.088388, -0.088388], [-1, 0]])
        // A turned parent turns the field, and scaling it by 2 doubles the push.
        let parent = Node()
        parent.position = [150, 0]
        parent.zRotation = .pi / 2
        parent.scale = [2, 2]
        let turned = samples(.linearGravity(vector: [1, 0]), parent: parent)
        expect(turned, Array(repeating: [0, 2], count: 4))
    }
}
