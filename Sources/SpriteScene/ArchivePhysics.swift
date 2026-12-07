//
//  ArchivePhysics.swift
//  SpriteScene
//

import SpriteCore
import SpritePhysics

/// An archived scene's physics world: gravity in points, and its joints.
nonisolated package struct ArchivePhysicsWorld: Equatable, Sendable {
    package var gravity: Vector2
    package var speed: Float
    package var joints: [ArchiveJoint]

    package init(gravity: Vector2, speed: Float, joints: [ArchiveJoint]) {
        self.gravity = gravity
        self.speed = speed
        self.joints = joints
    }
}

/// An archived physics body, its density per square point.
nonisolated package struct ArchivePhysicsBody: Equatable, Sendable {
    package var shape: PhysicsShape
    package var density: Float
    package var friction: Float
    package var restitution: Float
    package var linearDamping: Float
    package var angularDamping: Float
    package var velocity: Vector2
    package var angularVelocity: Float
    package var dynamic: Bool
    package var pinned: Bool
    package var affectedByGravity: Bool
    package var allowsRotation: Bool
    package var usesContinuousCollisionDetection: Bool
    package var category: UInt32
    package var collision: UInt32
    package var contact: UInt32
    package var charge: Float
    package var fieldBitMask: UInt32

    package init(shape: PhysicsShape, density: Float, friction: Float, restitution: Float, linearDamping: Float,
                 angularDamping: Float, velocity: Vector2, angularVelocity: Float, dynamic: Bool, pinned: Bool,
                 affectedByGravity: Bool, allowsRotation: Bool, usesContinuousCollisionDetection: Bool,
                 category: UInt32, collision: UInt32, contact: UInt32, charge: Float, fieldBitMask: UInt32) {
        self.shape = shape
        self.density = density
        self.friction = friction
        self.restitution = restitution
        self.linearDamping = linearDamping
        self.angularDamping = angularDamping
        self.velocity = velocity
        self.angularVelocity = angularVelocity
        self.dynamic = dynamic
        self.pinned = pinned
        self.affectedByGravity = affectedByGravity
        self.allowsRotation = allowsRotation
        self.usesContinuousCollisionDetection = usesContinuousCollisionDetection
        self.category = category
        self.collision = collision
        self.contact = contact
        self.charge = charge
        self.fieldBitMask = fieldBitMask
    }

    /// The body, its shape scaled as SpriteKit scales it by the node's ancestors.
    package func makeBody(scale: Vector2 = .one) -> PhysicsBody {
        let body = PhysicsBody(shape: scale == .one ? shape : shape.scaled(by: scale))
        body.density = density
        body.friction = friction
        body.restitution = restitution
        body.linearDamping = linearDamping
        body.angularDamping = angularDamping
        body.velocity = velocity
        body.angularVelocity = angularVelocity
        // SpriteKit ignores the archived dynamic flag for bodies without volume.
        body.isDynamic = dynamic && body.area > 0
        body.isPinned = pinned
        body.affectedByGravity = affectedByGravity
        body.allowsRotation = allowsRotation
        body.usesContinuousCollisionDetection = usesContinuousCollisionDetection
        body.categoryBitMask = PhysicsCategory(rawValue: category)
        body.collisionBitMask = PhysicsCategory(rawValue: collision)
        body.contactTestBitMask = PhysicsCategory(rawValue: contact)
        body.charge = charge
        body.fieldBitMask = PhysicsCategory(rawValue: fieldBitMask)
        return body
    }
}

/// An archived joint between two bodies, which it names by their archive references. Anchors
/// are in scene coordinates.
nonisolated package struct ArchiveJoint: Equatable, Sendable {

    nonisolated package enum Kind: Equatable, Sendable {
        case pin(anchor: Vector2, limits: ClosedRange<Float>?, frictionTorque: Float)
        case fixed(anchor: Vector2)
        case spring(anchorA: Vector2, anchorB: Vector2, frequency: Float, damping: Float)
        case sliding(anchor: Vector2, axis: Vector2, limits: ClosedRange<Float>?)
        case limit(anchorA: Vector2, anchorB: Vector2, maxLength: Float)
    }

    package var bodyA: Int
    package var bodyB: Int
    package var kind: Kind

    package init(bodyA: Int, bodyB: Int, kind: Kind) {
        self.bodyA = bodyA
        self.bodyB = bodyB
        self.kind = kind
    }

    /// The joint between the bodies, which must already be where the archive placed them.
    package func makeJoint(bodyA a: PhysicsBody, bodyB b: PhysicsBody) -> PhysicsJoint {
        switch kind {
        case let .pin(anchor, limits, frictionTorque):
            let joint = PinJoint(bodyA: a, bodyB: b, anchor: anchor)
            joint.frictionTorque = frictionTorque
            if let limits {
                joint.shouldEnableLimits = true
                joint.lowerAngleLimit = limits.lowerBound
                joint.upperAngleLimit = limits.upperBound
            }
            return joint
        case let .fixed(anchor):
            return FixedJoint(bodyA: a, bodyB: b, anchor: anchor)
        case let .spring(anchorA, anchorB, frequency, damping):
            let joint = SpringJoint(bodyA: a, bodyB: b, anchorA: anchorA, anchorB: anchorB)
            joint.frequency = frequency
            joint.damping = damping
            return joint
        case let .sliding(anchor, axis, limits):
            let joint = SlidingJoint(bodyA: a, bodyB: b, anchor: anchor, axis: axis)
            if let limits {
                joint.shouldEnableLimits = true
                joint.lowerDistanceLimit = limits.lowerBound
                joint.upperDistanceLimit = limits.upperBound
            }
            return joint
        case let .limit(anchorA, anchorB, maxLength):
            return DistanceJoint.rope(bodyA: a, bodyB: b, anchorA: anchorA, anchorB: anchorB, maxLength: maxLength)
        }
    }
}
