//
//  FieldNode.swift
//  SpriteGraph
//

import SpriteCore
import SpritePhysics

/// A node that applies a force field to physics bodies around it, like SpriteKit's
/// `SKFieldNode`.
///
/// Each frame the scene gives its enabled field nodes to its physics world, placed, turned and
/// scaled as the nodes are. Paused and hidden field nodes still act, as in SpriteKit.
/// ``PhysicsField`` describes what each kind of field does.
@export(interface)
open class FieldNode: Node {

    public var kind: PhysicsField.Kind

    public var isEnabled = true

    public var strength: Float = 1

    /// The power of the distance in meters that divides the field's force.
    public var falloff: Float

    /// Distances closer than this, in points, count as this distance.
    public var minimumRadius: Float = 0.004577637

    /// Where the field acts, in the node's coordinates.
    public var region: PhysicsFieldRegion = .infinite

    /// Whether a body in this field's region is moved by no other field.
    public var isExclusive = false

    /// The field acts on bodies whose field bit mask shares a category with this.
    public var categoryBitMask: PhysicsCategory = .all

    public init(kind: PhysicsField.Kind) {
        self.kind = kind
        falloff = PhysicsField.defaultFalloff(for: kind)
        super.init()
    }

    /// Accelerates bodies like gravity, by `vector` in meters per second squared.
    public static func linearGravity(vector: Vector2) -> FieldNode { FieldNode(kind: .linearGravity(vector)) }

    /// Pulls bodies toward the node, more weakly with distance.
    public static func radialGravity() -> FieldNode { FieldNode(kind: .radialGravity) }

    /// Sets bodies' velocity to `vector` in meters per second.
    public static func velocity(vector: Vector2) -> FieldNode { FieldNode(kind: .velocity(vector)) }

    /// Sets bodies' velocity from the red and green channels of `texture`.
    public static func velocity(texture: PixelBuffer) -> FieldNode { FieldNode(kind: .velocityTexture(texture)) }

    public static func drag() -> FieldNode { FieldNode(kind: .drag) }

    public static func vortex() -> FieldNode { FieldNode(kind: .vortex) }

    public static func noise(smoothness: Float, animationSpeed: Float) -> FieldNode {
        FieldNode(kind: .noise(smoothness: smoothness, animationSpeed: animationSpeed))
    }

    public static func turbulence(smoothness: Float, animationSpeed: Float) -> FieldNode {
        FieldNode(kind: .turbulence(smoothness: smoothness, animationSpeed: animationSpeed))
    }

    public static func spring() -> FieldNode { FieldNode(kind: .spring) }

    public static func electric() -> FieldNode { FieldNode(kind: .electric) }

    public static func magnetic() -> FieldNode { FieldNode(kind: .magnetic) }

    public static func custom(_ evaluate: @escaping @Sendable (PhysicsFieldSample) -> Vector2) -> FieldNode {
        FieldNode(kind: .custom(evaluate))
    }

    /// The field placed with the node's coordinates in the scene's.
    func field(transform: Matrix3x3) -> PhysicsField {
        var field = PhysicsField(kind: kind)
        field.strength = strength
        field.falloff = falloff
        field.minimumRadius = minimumRadius
        field.region = region
        field.isExclusive = isExclusive
        field.categoryBitMask = categoryBitMask
        field.transform = transform
        return field
    }
}
