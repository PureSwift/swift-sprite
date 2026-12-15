//
//  CollisionRuleTests.swift
//  SpritePhysicsTests
//

import Testing
import SpriteCore
@testable import SpritePhysics

/// SpriteKit's collision rule. The expected velocities and contacts were measured from SpriteKit with
/// the same bodies: a ball moving at 100 points a second into another at rest.
@Suite struct CollisionRuleTests {

    static let a = PhysicsCategory(bit: 0), b = PhysicsCategory(bit: 1), neither = PhysicsCategory(bit: 2)

    final class Log { var begins = 0, ends = 0 }

    func collide(maskA: PhysicsCategory, maskB: PhysicsCategory, testA: PhysicsCategory = b, testB: PhysicsCategory = .none,
                 isStatic: Bool = false, isFast: Bool = false) -> (a: PhysicsBody, b: PhysicsBody, log: Log, world: PhysicsWorld) {
        let world = PhysicsWorld(), log = Log()
        world.collisionRule = .oneSided
        world.gravity = .zero
        world.restitutionThreshold = 0
        world.onContactBegin = { _ in log.begins += 1 }
        world.onContactEnd = { _ in log.ends += 1 }
        func ball(_ x: Float, _ speed: Float, _ category: PhysicsCategory, _ mask: PhysicsCategory, _ test: PhysicsCategory) -> PhysicsBody {
            let body = PhysicsBody(circleOfRadius: 20)
            body.position = [x, 0]
            body.velocity = [speed, 0]
            body.categoryBitMask = category
            body.collisionBitMask = mask
            body.contactTestBitMask = test
            body.linearDamping = 0
            body.friction = 0
            body.restitution = 1
            return body
        }
        let first = ball(100, isFast ? 12_000 : 100, Self.a, maskA, testA), second = ball(200, 0, Self.b, maskB, testB)
        second.isDynamic = !isStatic
        first.usesContinuousCollisionDetection = isFast
        world.add(first)
        world.add(second)
        for _ in 0 ..< 180 { world.step(1.0 / 60) }
        return (first, second, log, world)
    }

    @Test func bothMasksPushBoth() {
        let result = collide(maskA: Self.b, maskB: Self.a)
        #expect(abs(result.a.velocity.x) < 2 && abs(result.b.velocity.x - 100) < 2)
        #expect(result.log.begins == 1 && result.log.ends == 1)
    }

    @Test func oneMaskPushesOnlyItsBody() {
        let first = collide(maskA: Self.b, maskB: .none)
        #expect(abs(first.a.velocity.x + 100) < 2)
        #expect(first.b.velocity == .zero && first.b.position == [200, 0])
        #expect(first.log.begins == 1 && first.log.ends == 1)

        let second = collide(maskA: .none, maskB: Self.a)
        #expect(second.a.velocity == [100, 0])
        #expect(abs(second.b.velocity.x - 200) < 3)
        #expect(second.log.begins == 1 && second.log.ends == 1)
    }

    @Test(arguments: [PhysicsCategory.none, neither]) func bodiesPassingThroughReportContacts(mask: PhysicsCategory) {
        let result = collide(maskA: mask, maskB: mask)
        #expect(result.a.velocity == [100, 0] && result.b.velocity == .zero)
        #expect(result.log.begins == 1 && result.log.ends == 1)
        #expect(collide(maskA: mask, maskB: mask, testA: .none).log.begins == 0)
    }

    @Test func staticBodiesStopOnlyBodiesWhoseMaskHasThem() {
        let stopped = collide(maskA: Self.b, maskB: .none, isStatic: true)
        #expect(abs(stopped.a.velocity.x + 100) < 2)
        #expect(stopped.log.begins == 1 && stopped.log.ends == 1)
        let through = collide(maskA: .none, maskB: Self.a, isStatic: true)
        #expect(through.a.velocity == [100, 0])
        #expect(through.log.begins == 1 && through.log.ends == 1)
        // A static body tests for contacts too.
        let tested = collide(maskA: .none, maskB: .none, testA: .none, testB: Self.a, isStatic: true)
        #expect(tested.log.begins == 1 && tested.log.ends == 1)
    }

    @Test func fastBodiesAreStoppedOnlyByTheirMask() {
        #expect(collide(maskA: Self.b, maskB: .none, isStatic: true, isFast: true).a.position.x < 200)
        #expect(collide(maskA: .none, maskB: Self.a, isStatic: true, isFast: true).a.position.x > 30_000)
        // Neither is it held up by a dynamic body that only it pushes.
        #expect(abs(collide(maskA: .none, maskB: Self.a, isFast: true).a.position.x - 36_100) < 10)
    }

    @Test func overlappedBodiesAreContacted() {
        let world = PhysicsWorld()
        world.collisionRule = .oneSided
        world.gravity = .zero
        let first = PhysicsBody(circleOfRadius: 20), second = PhysicsBody(circleOfRadius: 20)
        second.position = [10, 0]
        for body in [first, second] {
            body.collisionBitMask = .none
            world.add(body)
        }
        world.step(1.0 / 60)
        #expect(first.allContactedBodies().isEmpty)
        second.contactTestBitMask = .all
        world.step(1.0 / 60)
        #expect(first.allContactedBodies().first === second)
        #expect(second.allContactedBodies().first === first)
    }

    /// Changing a mask makes the shapes again, which isn't a new contact.
    @Test func masksChangedWhileTouchingKeepTheContact() {
        let world = PhysicsWorld(), log = Log()
        world.collisionRule = .oneSided
        world.onContactBegin = { _ in log.begins += 1 }
        world.onContactEnd = { _ in log.ends += 1 }
        let ground = PhysicsBody(rectangleOf: [400, 20]), box = PhysicsBody(rectangleOf: [20, 20])
        ground.isDynamic = false
        box.position = [0, 20]
        box.restitution = 0
        ground.restitution = 0
        box.contactTestBitMask = .all
        world.add(ground)
        world.add(box)
        for _ in 0 ..< 60 { world.step(1.0 / 60) }
        #expect(log.begins == 1 && log.ends == 0)
        box.collisionBitMask = Self.a
        for _ in 0 ..< 60 { world.step(1.0 / 60) }
        #expect(log.begins == 1 && log.ends == 0)
        #expect(abs(box.position.y - 20) < 1)
        box.collisionBitMask = .none
        for _ in 0 ..< 60 { world.step(1.0 / 60) }
        #expect(box.position.y < -100)
        // Passing through is another contact when the bodies rested a hair apart.
        #expect(log.begins == log.ends)
    }

    /// A lasting contact doesn't push the body its mask spares either.
    @Test func restingContactsPushOneSide() {
        let world = PhysicsWorld()
        world.collisionRule = .oneSided
        world.gravity = .zero
        let pusher = PhysicsBody(rectangleOf: [20, 20]), wall = PhysicsBody(rectangleOf: [20, 20])
        pusher.restitution = 0
        wall.restitution = 0
        wall.position = [30, 0]
        wall.collisionBitMask = .none
        world.add(pusher)
        world.add(wall)
        for _ in 0 ..< 120 {
            pusher.applyForce([pusher.mass * 100, 0])
            world.step(1.0 / 60)
        }
        #expect(wall.position == [30, 0] && wall.velocity == .zero)
        #expect(abs(pusher.position.x - 10) < 1)
    }

    @Test func rulesChangeInPlace() {
        let world = PhysicsWorld()
        world.gravity = .zero
        let first = PhysicsBody(circleOfRadius: 20), second = PhysicsBody(circleOfRadius: 20)
        first.velocity = [100, 0]
        second.position = [100, 0]
        second.collisionBitMask = .none
        let mass = first.mass
        world.add(first)
        world.add(second)
        world.collisionRule = .oneSided
        for _ in 0 ..< 60 { world.step(1.0 / 60) }
        #expect(first.position.x < 100 && second.position == [100, 0])
        #expect(first.mass == mass)
    }

    @Test func bodiesRest() {
        let world = PhysicsWorld()
        world.gravity = .zero
        let body = PhysicsBody(circleOfRadius: 5)
        #expect(!body.isResting)
        world.add(body)
        body.velocity = [100, 0]
        #expect(!body.isResting)
        body.isResting = true
        #expect(body.isResting && body.velocity == .zero)
        body.applyImpulse([10, 0])
        #expect(!body.isResting)
    }
}
