//
//  FieldNodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
import SpritePhysics
@testable import SpriteGraph

/// Each expectation is the change in velocity SpriteKit gave a circle of radius 10 with its
/// default density of 1 kilogram per square meter, after one 1/60 second frame, with a field at
/// the scene's center and no gravity.
@MainActor @Suite struct FieldNodeTests {

    /// SpriteKit's default density in this engine's kilograms per square point.
    static let density: Float = 1 / (150 * 150)

    /// The body's velocity after one frame, starting at `offset` from the field.
    func velocityChange(_ field: FieldNode, offset: Vector2, velocity: Vector2 = .zero, charge: Float = 0,
                        densityScale: Float = 1, configure: (Scene, PhysicsBody) -> Void = { _, _ in }) -> Vector2 {
        let scene = Scene(size: [1000, 1000])
        scene.physicsWorld.gravity = .zero
        field.position = [500, 500]
        scene.addChild(field)
        let node = Node()
        node.position = [500, 500] + offset
        let body = PhysicsBody(circleOfRadius: 10)
        body.density = Self.density * densityScale
        body.linearDamping = 0
        body.angularDamping = 0
        body.charge = charge
        node.physicsBody = body
        scene.addChild(node)
        configure(scene, body)
        body.velocity = velocity
        scene.advance(by: .seconds(1.0 / 60))
        return body.velocity - velocity
    }

    func near(_ value: Vector2, _ expected: Vector2, tolerance: Float = 0.01) -> Bool {
        let error = value - expected
        let scale = max((expected * expected).sum().squareRoot(), 1e-3)
        return (error * error).sum().squareRoot() <= scale * tolerance
    }

    @Test func linearGravityAcceleratesEveryMass() {
        #expect(near(velocityChange(.linearGravity(vector: [0, -1]), offset: [100, 0]), [0, -2.5]))
        #expect(near(velocityChange(.linearGravity(vector: [0, -1]), offset: [100, 0], densityScale: 4), [0, -2.5]))
        let strong = FieldNode.linearGravity(vector: [0, -1])
        strong.strength = 2
        #expect(near(velocityChange(strong, offset: [100, 0]), [0, -5]))
        let fading = FieldNode.linearGravity(vector: [0, -1])
        fading.falloff = 1
        #expect(near(velocityChange(fading, offset: [400, 0]), [0, -0.9375]))
    }

    @Test func radialGravityFallsOffWithDistance() {
        #expect(near(velocityChange(.radialGravity(), offset: [100, 0]), [-5.6263, 0]))
        #expect(near(velocityChange(.radialGravity(), offset: [200, 0]), [-1.4063, 0]))
        #expect(near(velocityChange(.radialGravity(), offset: [200, 0], densityScale: 4), [-1.4063, 0]))
        let gentle = FieldNode.radialGravity()
        gentle.falloff = 0.5
        #expect(near(velocityChange(gentle, offset: [200, 0]), [-2.1651, 0]))
        let clamped = FieldNode.radialGravity()
        clamped.minimumRadius = 100
        #expect(near(velocityChange(clamped, offset: [50, 0]), [-5.625, 0]))
    }

    @Test func velocityFieldsSetVelocity() {
        let field = FieldNode.velocity(vector: [1, 0])
        field.strength = 2
        let change = velocityChange(field, offset: [100, 0], velocity: [0, 30])
        #expect(near(change + [0, 30], [150, 0]))
    }

    @Test func velocityFieldsIgnoreTheirTransform() {
        // SpriteKit sets the same velocity whatever the field node's turn or scale.
        for configure in [{ (field: FieldNode) in field.zRotation = .pi / 2 },
                          { field in field.scale = [2, 2] },
                          { field in field.scale = [-1, 1] }] {
            let field = FieldNode.velocity(vector: [1, 0])
            configure(field)
            let change = velocityChange(field, offset: [10, 0])
            #expect(near(change, [150, 0]), "\(change)")
        }
    }

    @Test func dragGrowsWithTheSquareOfSpeed() {
        let field = FieldNode.drag()
        field.strength = 0.001
        #expect(near(velocityChange(field, offset: [100, 0], velocity: [300, 0]), [-0.7153, 0]))
        #expect(near(velocityChange(field, offset: [100, 0], velocity: [300, 0], densityScale: 4), [-0.1790, 0]))
        #expect(near(velocityChange(field, offset: [100, 0], velocity: [30, 0]), [-0.0072, 0], tolerance: 0.02))
    }

    @Test func vortexForceShrinksWithMass() {
        let field = FieldNode.vortex()
        field.strength = 0.01
        #expect(near(velocityChange(field, offset: [200, 0]), [0, 128.2344], tolerance: 0.02))
        #expect(near(velocityChange(field, offset: [200, 0], densityScale: 4), [0, 8.0147], tolerance: 0.02))
        #expect(near(velocityChange(field, offset: [0, 200], densityScale: 4), [-8.0147, 0], tolerance: 0.02))
    }

    @Test func springsPullHarderFartherOut() {
        #expect(near(velocityChange(.spring(), offset: [100, 0]), [-119.0693, 0]))
        #expect(near(velocityChange(.spring(), offset: [200, 0]), [-238.1387, 0]))
        #expect(near(velocityChange(.spring(), offset: [200, 0], densityScale: 4), [-59.6460, 0]))
    }

    @Test func electricFieldsPushCharges() {
        #expect(near(velocityChange(.electric(), offset: [200, 0], charge: 1), [134.0996, 0]))
        #expect(near(velocityChange(.electric(), offset: [200, 0], charge: -1), [-134.4753, 0]))
        #expect(velocityChange(.electric(), offset: [200, 0]) == .zero)
    }

    @Test func magneticFieldsTurnMovingCharges() {
        let field = FieldNode.magnetic()
        field.strength = 0.01
        #expect(near(velocityChange(field, offset: [200, 0], velocity: [0, 50], charge: 1), [0.4476, 0], tolerance: 0.02))
        #expect(near(velocityChange(field, offset: [100, 0], velocity: [0, 50], charge: 1), [0.8952, 0], tolerance: 0.02))
        #expect(velocityChange(field, offset: [200, 0], charge: 1) == .zero)
    }

    @Test func noiseIsSmoothAndAtTheMeasuredScale() {
        var total: Float = 0
        var largest: Float = 0
        for index in 0 ..< 40 {
            let offset = Vector2(-200 + Float(index % 8) * 53.7, -200 + Float(index / 8) * 61.3)
            let change = velocityChange(.noise(smoothness: 1, animationSpeed: 1), offset: offset)
            let size = (change * change).sum().squareRoot()
            total += size
            largest = max(largest, size)
        }
        // SpriteKit's mean was 118 and its largest 182.
        #expect(total / 40 > 50 && total / 40 < 200)
        #expect(largest < 400)
        // Nearby points get nearly the same push.
        let a = velocityChange(.noise(smoothness: 1, animationSpeed: 1), offset: [100, 100])
        let b = velocityChange(.noise(smoothness: 1, animationSpeed: 1), offset: [101, 100])
        #expect(((a - b) * (a - b)).sum().squareRoot() < 5)
    }

    @Test func turbulenceNeedsSpeed() {
        #expect(velocityChange(.turbulence(smoothness: 1, animationSpeed: 1), offset: [100, 50]) == .zero)
        let moving = velocityChange(.turbulence(smoothness: 1, animationSpeed: 1), offset: [100, 50], velocity: [300, 0])
        #expect((moving * moving).sum() > 0)
    }

    @Test func turningAndScalingTheNodeTurnsAndScalesTheField() {
        let turned = FieldNode.linearGravity(vector: [0, -1])
        turned.zRotation = .pi / 2
        #expect(near(velocityChange(turned, offset: [100, 0]), [2.5, 0]))
        let scaled = FieldNode.radialGravity()
        scaled.scale = [2, 2]
        #expect(near(velocityChange(scaled, offset: [200, 0]), [-11.2526, 0]))
    }

    @Test func regionsLimitWhereFieldsAct() {
        func field(_ region: PhysicsFieldRegion) -> FieldNode {
            let field = FieldNode.linearGravity(vector: [0, -1])
            field.region = region
            return field
        }
        #expect(velocityChange(field(.circle(radius: 50)), offset: [40, 0]).y < 0)
        #expect(velocityChange(field(.circle(radius: 50)), offset: [60, 0]) == .zero)
        #expect(velocityChange(field(.rectangle(size: [100, 20])), offset: [40, 5]).y < 0)
        #expect(velocityChange(field(.rectangle(size: [100, 20])), offset: [40, 15]) == .zero)
        #expect(velocityChange(field(.inverse(.circle(radius: 50))), offset: [40, 0]) == .zero)
        #expect(velocityChange(field(.inverse(.circle(radius: 50))), offset: [100, 0]).y < 0)
        var triangle = Path()
        triangle.move(to: [0, 0])
        triangle.addLine(to: [100, 0])
        triangle.addLine(to: [0, 100])
        triangle.closeSubpath()
        #expect(velocityChange(field(.path(triangle)), offset: [20, 20]).y < 0)
        #expect(velocityChange(field(.path(triangle)), offset: [60, 60]) == .zero)
        let both = PhysicsFieldRegion.difference(.circle(radius: 50), .rectangle(size: [20, 20]))
        #expect(velocityChange(field(both), offset: [30, 0]).y < 0)
        #expect(velocityChange(field(both), offset: [5, 0]) == .zero)
    }

    @Test func masksDisabledFieldsAndStaticBodies() {
        let field = FieldNode.linearGravity(vector: [0, -1])
        field.categoryBitMask = PhysicsCategory(rawValue: 2)
        #expect(velocityChange(field, offset: [100, 0]).y < 0)
        let other = FieldNode.linearGravity(vector: [0, -1])
        other.categoryBitMask = PhysicsCategory(rawValue: 2)
        #expect(velocityChange(other, offset: [100, 0]) { _, body in body.fieldBitMask = PhysicsCategory(rawValue: 1) } == .zero)
        let disabled = FieldNode.linearGravity(vector: [0, -1])
        disabled.isEnabled = false
        #expect(velocityChange(disabled, offset: [100, 0]) == .zero)
        let paused = FieldNode.linearGravity(vector: [0, -1])
        paused.isPaused = true
        paused.isHidden = true
        #expect(velocityChange(paused, offset: [100, 0]).y < 0)
        #expect(velocityChange(.linearGravity(vector: [0, -1]), offset: [100, 0]) { _, body in body.isDynamic = false } == .zero)
    }

    @Test func exclusiveFieldsActAlone() {
        func second(_ exclusive: Bool) -> (Scene, PhysicsBody) -> Void {
            { scene, _ in
                let field = FieldNode.linearGravity(vector: [0, -1])
                field.strength = 2
                field.isExclusive = exclusive
                field.position = [500, 500]
                scene.addChild(field)
            }
        }
        #expect(near(velocityChange(.linearGravity(vector: [0, -1]), offset: [100, 0], configure: second(false)), [0, -7.5]))
        let exclusive = FieldNode.linearGravity(vector: [0, -1])
        exclusive.isExclusive = true
        #expect(near(velocityChange(exclusive, offset: [100, 0], configure: second(false)), [0, -2.5]))
        let first = FieldNode.linearGravity(vector: [0, -1])
        first.isExclusive = true
        #expect(near(velocityChange(first, offset: [100, 0], configure: second(true)), [0, -2.5]))
    }

    @Test func customFieldsGiveTheirForce() {
        let field = FieldNode.custom { sample in
            // Twice the body's weight under SpriteKit's gravity of 1 meter per second squared.
            [0, -2 * sample.mass * 150]
        }
        #expect(near(velocityChange(field, offset: [100, 0]), [0, -5]))
    }
}
