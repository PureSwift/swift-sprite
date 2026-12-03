//
//  SlidingJoint.swift
//  SpritePhysics
//

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif
import Physics2D
import SpriteCore

/// Lets two bodies slide along an axis without turning against each other, like SpriteKit's
/// `SKPhysicsJointSliding` (Box2D prismatic joint).
public final class SlidingJoint: PhysicsJoint {

    /// Whether the slide is kept between the limits.
    public var shouldEnableLimits = false {
        didSet { jointID.map { b2PrismaticJoint_EnableLimit($0, shouldEnableLimits) } }
    }

    /// How far, in points, body B may slide back along the axis from where it started.
    public var lowerDistanceLimit: Float = 0 {
        didSet { updateLimits() }
    }

    /// How far, in points, body B may slide along the axis from where it started.
    public var upperDistanceLimit: Float = 0 {
        didSet { updateLimits() }
    }

    private let localAnchorA: Vector2
    private let localAnchorB: Vector2
    // The axis's angle relative to each body.
    private let axisAngleA: Float
    private let axisAngleB: Float

    /// - Parameters:
    ///   - anchor: A point on both bodies, in world coordinates.
    ///   - axis: The direction they slide along, in world coordinates.
    public init(bodyA: PhysicsBody, bodyB: PhysicsBody, anchor: Vector2, axis: Vector2, collideConnected: Bool = false) {
        localAnchorA = PhysicsJoint.localPoint(anchor, on: bodyA)
        localAnchorB = PhysicsJoint.localPoint(anchor, on: bodyB)
        let angle = atan2f(axis.y, axis.x)
        axisAngleA = angle - bodyA.rotation
        axisAngleB = angle - bodyB.rotation
        super.init(bodyA: bodyA, bodyB: bodyB, collideConnected: collideConnected)
    }

    override func makeJoint(in world: b2WorldId) -> b2JointId {
        var definition = b2DefaultPrismaticJointDef()
        configure(&definition.base, localAnchorA: localAnchorA, localAnchorB: localAnchorB)
        // The joint slides along the x axis of body A's frame and keeps the frames aligned.
        definition.base.localFrameA.q = b2Rot(angle: axisAngleA)
        definition.base.localFrameB.q = b2Rot(angle: axisAngleB)
        definition.enableLimit = shouldEnableLimits
        definition.lowerTranslation = min(lowerDistanceLimit, upperDistanceLimit)
        definition.upperTranslation = max(lowerDistanceLimit, upperDistanceLimit)
        return b2CreatePrismaticJoint(world, definition)
    }

    private func updateLimits() {
        guard let jointID else { return }
        b2PrismaticJoint_SetLimits(jointID, min(lowerDistanceLimit, upperDistanceLimit),
            max(lowerDistanceLimit, upperDistanceLimit))
    }
}
