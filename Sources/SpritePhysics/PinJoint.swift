//
//  PinJoint.swift
//  SpritePhysics
//

import Physics2D
import SpriteCore

/// Pins two bodies together at an anchor point, allowing free rotation about it (Box2D revolute joint).
@export(interface)
public final class PinJoint: PhysicsJoint {

    private let localAnchorA: Vector2
    private let localAnchorB: Vector2

    /// Resists relative rotation with up to this much torque.
    public var frictionTorque: Float = 0 {
        didSet {
            guard let jointID else { return }
            b2RevoluteJoint_EnableMotor(jointID, frictionTorque > 0)
            b2RevoluteJoint_SetMaxMotorTorque(jointID, frictionTorque)
        }
    }

    /// Turns body B against body A at this speed in radians per second, with up to
    /// ``frictionTorque``. As in SpriteKit, it does nothing without any.
    public var rotationSpeed: Float = 0 {
        didSet { jointID.map { b2RevoluteJoint_SetTargetMotorSpeed($0, rotationSpeed) } }
    }

    /// Whether the bodies' turn against each other is kept between the limits.
    public var shouldEnableLimits = false {
        didSet { jointID.map { b2RevoluteJoint_EnableLimit($0, shouldEnableLimits) } }
    }

    /// The farthest, in radians, body B may turn clockwise against body A from where it started.
    public var lowerAngleLimit: Float = 0 {
        didSet { updateLimits() }
    }

    /// The farthest, in radians, body B may turn counterclockwise against body A from where it
    /// started.
    public var upperAngleLimit: Float = 0 {
        didSet { updateLimits() }
    }

    /// - Parameter anchor: Shared pivot in world coordinates.
    public init(bodyA: PhysicsBody, bodyB: PhysicsBody, anchor: Vector2, collideConnected: Bool = false) {
        localAnchorA = PhysicsJoint.localPoint(anchor, on: bodyA)
        localAnchorB = PhysicsJoint.localPoint(anchor, on: bodyB)
        super.init(bodyA: bodyA, bodyB: bodyB, collideConnected: collideConnected)
    }

    override func makeJoint(in world: b2WorldId) -> b2JointId {
        var definition = b2DefaultRevoluteJointDef()
        configure(&definition.base, localAnchorA: localAnchorA, localAnchorB: localAnchorB, alignRotation: true)
        // Friction is a motor holding relative rotation to a speed, zero by default, with limited
        // torque.
        definition.enableMotor = frictionTorque > 0
        definition.maxMotorTorque = frictionTorque
        definition.motorSpeed = rotationSpeed
        definition.enableLimit = shouldEnableLimits
        definition.lowerAngle = min(lowerAngleLimit, upperAngleLimit)
        definition.upperAngle = max(lowerAngleLimit, upperAngleLimit)
        return b2CreateRevoluteJoint(world, definition)
    }

    private func updateLimits() {
        guard let jointID else { return }
        b2RevoluteJoint_SetLimits(jointID, min(lowerAngleLimit, upperAngleLimit), max(lowerAngleLimit, upperAngleLimit))
    }
}
