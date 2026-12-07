//
//  ArchiveField.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph
import SpritePhysics

/// An archived `SKFieldNode`'s settings.
nonisolated package struct ArchiveField: Equatable, Sendable {

    /// The archived classes of field nodes, one for each kind.
    package static let classNames: Set<String> = [
        "SKLinearGravityFieldNode", "SKRadialGravityFieldNode", "SKVelocityFieldNode", "SKDragFieldNode",
        "SKVortexFieldNode", "SKNoiseFieldNode", "SKTurbulenceFieldNode", "SKSpringFieldNode",
        "SKElectricFieldNode", "SKMagneticFieldNode",
    ]

    nonisolated package enum Kind: Equatable, Sendable, CaseIterable {
        case linearGravity, radialGravity, velocity, drag, vortex, noise, turbulence, spring, electric, magnetic
    }

    package var kind: Kind
    package var isEnabled: Bool
    package var strength: Float
    package var falloff: Float
    package var minimumRadius: Float
    package var isExclusive: Bool
    package var categoryBitMask: UInt32
    package var direction: Vector2
    package var smoothness: Float
    package var animationSpeed: Float
    package var region: PhysicsFieldRegion

    package init(kind: Kind, isEnabled: Bool, strength: Float, falloff: Float, minimumRadius: Float,
                 isExclusive: Bool, categoryBitMask: UInt32, direction: Vector2, smoothness: Float,
                 animationSpeed: Float, region: PhysicsFieldRegion) {
        self.kind = kind
        self.isEnabled = isEnabled
        self.strength = strength
        self.falloff = falloff
        self.minimumRadius = minimumRadius
        self.isExclusive = isExclusive
        self.categoryBitMask = categoryBitMask
        self.direction = direction
        self.smoothness = smoothness
        self.animationSpeed = animationSpeed
        self.region = region
    }
}

extension ArchiveField {

    package func makeNode() -> FieldNode {
        let node: FieldNode
        switch kind {
        case .linearGravity: node = .linearGravity(vector: direction)
        case .radialGravity: node = .radialGravity()
        case .velocity: node = .velocity(vector: direction)
        case .drag: node = .drag()
        case .vortex: node = .vortex()
        case .noise: node = .noise(smoothness: smoothness, animationSpeed: animationSpeed)
        case .turbulence: node = .turbulence(smoothness: smoothness, animationSpeed: animationSpeed)
        case .spring: node = .spring()
        case .electric: node = .electric()
        case .magnetic: node = .magnetic()
        }
        node.isEnabled = isEnabled
        node.strength = strength
        node.falloff = falloff
        node.minimumRadius = minimumRadius
        node.isExclusive = isExclusive
        node.categoryBitMask = PhysicsCategory(rawValue: categoryBitMask)
        node.region = region
        return node
    }
}
