//
//  PhysicsActionTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
import SpritePhysics
@testable import SpriteGraph

/// Expectations measured from SpriteKit's physics actions on a body with no damping or gravity.
@MainActor @Suite struct PhysicsActionTests {

    /// A scene without gravity holding a ten-point circle at (400, 400), whose mass is its area.
    func makeScene(body: PhysicsBody? = PhysicsBody(circleOfRadius: 10)) -> (Scene, Node) {
        let scene = Scene(size: [800, 800])
        scene.physicsWorld.gravity = .zero
        let node = Node()
        node.position = [400, 400]
        body?.linearDamping = 0
        body?.angularDamping = 0
        node.physicsBody = body
        scene.addChild(node)
        return (scene, node)
    }

    func advance(_ scene: Scene, seconds: Double) {
        for _ in 0 ..< Int((seconds * 120).rounded()) { scene.advance(by: .seconds(1.0 / 120)) }
    }

    /// The body's velocity at each time, stepping at 120 Hz.
    func velocities(_ action: Action, at times: [Double]) -> [Vector2] {
        let (scene, node) = makeScene()
        node.run(action)
        var elapsed = 0.0
        return times.map { time in
            advance(scene, seconds: time - elapsed)
            elapsed = time
            return node.physicsBody!.velocity
        }
    }

    func near(_ a: Float, _ b: Float, _ tolerance: Float = 0.01) -> Bool { abs(a - b) <= tolerance }

    var mass: Float { PhysicsBody(circleOfRadius: 10).mass }

    @Test func forcesPushForTheirDuration() {
        // A force of 100 times the mass for a second adds 100 points a second, evenly.
        let force = Action.applyForce([100 * mass, 0], duration: .seconds(1))
        let pushed = velocities(force, at: [0.25, 0.5, 1, 1.5]).map(\.x)
        #expect(zip(pushed, [25, 50, 100, 100] as [Float]).allSatisfy { near($0, $1) })
        // An impulse spread over its duration is the same as its force.
        let impulse = Action.applyImpulse([100 * mass, 0], duration: .seconds(2))
        #expect(zip(velocities(impulse, at: [0.5, 1, 2]).map(\.x), [25, 50, 100] as [Float]).allSatisfy { near($0, $1) })
        // Over no time, SpriteKit pushes with neither.
        #expect(velocities(.applyImpulse([100 * mass, 0], duration: .zero), at: [0.5]) == [.zero])
        #expect(velocities(.applyForce([100 * mass, 0], duration: .zero), at: [0.5]) == [.zero])
        #expect(force.description == "impulse 1.0s")
    }

    @Test func timingMovesThePushButKeepsItsTotal() {
        let eased = Action.applyForce([100 * mass, 0], duration: .seconds(1)).timingMode(.easeIn)
        // Ease in: t²(2 − t) of the push by half way.
        #expect(zip(velocities(eased, at: [0.5, 1]).map(\.x), [37.5, 100] as [Float]).allSatisfy { near($0, $1) })
        let fast = Action.applyForce([100 * mass, 0], duration: .seconds(1)).speed(2)
        #expect(zip(velocities(fast, at: [0.25, 0.5, 1]).map(\.x), [50, 100, 100] as [Float]).allSatisfy { near($0, $1) })
    }

    @Test func torquesTurnTheBody() {
        let inertia = PhysicsBody(circleOfRadius: 10).inertia
        let torque = Action.applyTorque(2 * inertia, duration: .seconds(1))
        let (scene, node) = makeScene()
        node.run(torque)
        advance(scene, seconds: 0.5)
        #expect(near(node.physicsBody!.angularVelocity, 1))
        advance(scene, seconds: 1)
        #expect(near(node.physicsBody!.angularVelocity, 2))

        let (scene2, node2) = makeScene()
        node2.run(.applyAngularImpulse(3 * inertia, duration: .seconds(1)))
        advance(scene2, seconds: 2)
        #expect(near(node2.physicsBody!.angularVelocity, 3))
        node2.run(.applyAngularImpulse(3 * inertia, duration: .zero))
        advance(scene2, seconds: 0.5)
        #expect(near(node2.physicsBody!.angularVelocity, 3))
    }

    @Test func pointsAreInTheScene() {
        // The node sits in a parent moved 100 points right; the point is 10 above it in the scene.
        let (scene, _) = makeScene(body: nil)
        let parent = Node()
        parent.position = [100, 0]
        scene.addChild(parent)
        let node = Node()
        node.position = [300, 400]
        let body = PhysicsBody(circleOfRadius: 10)
        body.linearDamping = 0
        body.angularDamping = 0
        node.physicsBody = body
        parent.addChild(node)
        node.run(.applyImpulse([10 * mass, 0], at: [400, 410], duration: .seconds(0.5)))
        advance(scene, seconds: 0.5)
        #expect(near(body.velocity.x, 10))
        // Pushed right above its center, it turns clockwise: 10 × 10 points of moment.
        #expect(near(body.angularVelocity, -100 * mass / body.inertia, 0.001))
    }

    @Test func bodiesThatCannotMoveAreLeftAlone() {
        let (scene, node) = makeScene(body: nil)
        node.run(.applyForce([100, 0], duration: .seconds(1)))
        node.run(.changeMass(to: 5, duration: .seconds(1)))
        advance(scene, seconds: 1.5)
        #expect(node.position == [400, 400] && !node.hasActions)

        let still = PhysicsBody(circleOfRadius: 10)
        still.isDynamic = false
        let (scene2, node2) = makeScene(body: still)
        node2.run(.applyImpulse([100, 0], duration: .seconds(1)))
        advance(scene2, seconds: 1.5)
        #expect(still.velocity == .zero && node2.position == [400, 400])
    }

    @Test func massAndChargeChangeAStepAtATime() {
        let (scene, node) = makeScene()
        let body = node.physicsBody!
        let start = body.mass
        node.run(.changeMass(to: 1000, duration: .seconds(1)))
        advance(scene, seconds: 0.5)
        #expect(near(body.mass, (start + 1000) / 2, 0.01))
        // SpriteKit adds the rest of the change to a mass set meanwhile.
        body.mass = 5000
        advance(scene, seconds: 1)
        #expect(near(body.mass, 5000 + (1000 - start) / 2, 0.1))
        #expect(near(body.density * body.area, body.mass, 0.01))

        node.run(.changeMass(by: -10_000, duration: .seconds(1)))
        advance(scene, seconds: 1.5)
        #expect(body.mass > 0 && body.mass < 0.001)

        node.run(.changeCharge(to: 3, duration: .seconds(1)))
        advance(scene, seconds: 0.5)
        #expect(near(body.charge, 1.5, 1e-4))
        body.charge = 10
        advance(scene, seconds: 1)
        #expect(near(body.charge, 11.5, 1e-4))
        node.run(.changeCharge(by: -2, duration: .seconds(1)))
        advance(scene, seconds: 1.5)
        #expect(near(body.charge, 9.5, 1e-4))
    }

    @Test func fieldStrengthsChange() {
        let scene = Scene(size: [800, 800])
        let field = FieldNode.radialGravity()
        field.strength = 2
        scene.addChild(field)
        field.run(.strength(to: 3, duration: .seconds(1)))
        advance(scene, seconds: 0.5)
        #expect(near(field.strength, 2.5, 1e-4))
        // A strength set meanwhile is where the rest starts from.
        field.strength = 10
        advance(scene, seconds: 1)
        #expect(field.strength == 3)

        // By a factor, the strength is scaled by each step's ratio, so one set meanwhile is too.
        field.run(.strength(by: 3, duration: .seconds(1)))
        advance(scene, seconds: 0.5)
        #expect(near(field.strength, 6, 1e-4))
        field.strength = 10
        advance(scene, seconds: 1)
        #expect(near(field.strength, 15, 1e-3))
        field.run(.strength(by: 0, duration: .seconds(1)))
        advance(scene, seconds: 1.5)
        #expect(field.strength == 0)

        field.falloff = 1
        field.run(.falloff(to: 2, duration: .seconds(1)))
        advance(scene, seconds: 1)
        #expect(field.falloff == 2)
        field.run(.falloff(by: 2, duration: .seconds(1)))
        advance(scene, seconds: 1)
        #expect(near(field.falloff, 4, 1e-4))
        // Other nodes have no strength to change.
        let node = Node()
        scene.addChild(node)
        node.run(.strength(to: 3, duration: .seconds(1)))
        advance(scene, seconds: 1.5)
        #expect(!node.hasActions)
    }
}
