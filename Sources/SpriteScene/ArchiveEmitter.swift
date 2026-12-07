//
//  ArchiveEmitter.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph
import SpritePhysics

/// An archived `SKEmitterNode`'s settings, its numbers by their archive keys.
nonisolated package struct ArchiveEmitter: Equatable, Sendable {
    package var values: [String: Float]
    package var count: Int
    package var fieldBitMask: UInt32
    package var position: Vector2
    package var range: Vector2
    package var size: Vector2
    package var acceleration: Vector2
    package var color: Color
    package var blend: BlendMode
    package var colorSequence: KeyframeSequence<Color>?
    package var alphaSequence: KeyframeSequence<Float>?
    package var scaleSequence: KeyframeSequence<Float>?
    package var blendSequence: KeyframeSequence<Float>?

    package init(values: [String: Float], count: Int, fieldBitMask: UInt32, position: Vector2, range: Vector2,
                 size: Vector2, acceleration: Vector2, color: Color, blend: BlendMode,
                 colorSequence: KeyframeSequence<Color>?, alphaSequence: KeyframeSequence<Float>?,
                 scaleSequence: KeyframeSequence<Float>?, blendSequence: KeyframeSequence<Float>?) {
        self.values = values
        self.count = count
        self.fieldBitMask = fieldBitMask
        self.position = position
        self.range = range
        self.size = size
        self.acceleration = acceleration
        self.color = color
        self.blend = blend
        self.colorSequence = colorSequence
        self.alphaSequence = alphaSequence
        self.scaleSequence = scaleSequence
        self.blendSequence = blendSequence
    }
}

extension ArchiveEmitter {

    package func makeEmitter(texture: Texture?) -> ParticleEmitter {
        let emitter = ParticleEmitter()
        emitter.particleTexture = texture
        // SpriteKit's zero-size sentinel follows the assigned texture's dimensions.
        // Preserve zero without a texture, where no visible size has been specified.
        emitter.particleSize = size == .zero && texture != nil ? nil : size
        emitter.particlePosition = position
        emitter.particlePositionRange = range
        emitter.acceleration = acceleration
        emitter.particleColor = color
        emitter.particleBlendMode = blend
        emitter.numParticlesToEmit = count
        emitter.fieldBitMask = PhysicsCategory(rawValue: fieldBitMask)
        emitter.particleColorSequence = colorSequence
        emitter.particleAlphaSequence = alphaSequence
        emitter.particleScaleSequence = scaleSequence
        emitter.particleColorBlendFactorSequence = blendSequence
        // Each assigned directly: Embedded Swift has no key paths.
        func set(_ key: String, _ assign: (Float) -> Void) {
            if let value = values[key] { assign(value) }
        }
        set("_birthrate") { emitter.particleBirthRate = $0 }
        set("_lifetime") { emitter.particleLifetime = $0 }
        set("_lifetimeVariance") { emitter.particleLifetimeRange = $0 }
        set("_emissionAngle") { emitter.emissionAngle = $0 }
        set("_emissionAngleVariance") { emitter.emissionAngleRange = $0 }
        set("_startSpeed") { emitter.particleSpeed = $0 }
        set("_startSpeedVariance") { emitter.particleSpeedRange = $0 }
        set("_startRotation") { emitter.particleRotation = $0 }
        set("_startRotationVariance") { emitter.particleRotationRange = $0 }
        set("_rotationSpeed") { emitter.particleRotationSpeed = $0 }
        set("_startOpacity") { emitter.particleAlpha = $0 }
        set("_startOpacityVariance") { emitter.particleAlphaRange = $0 }
        set("_opacitySpeed") { emitter.particleAlphaSpeed = $0 }
        set("_startScale") { emitter.particleScale = $0 }
        set("_startScaleVariance") { emitter.particleScaleRange = $0 }
        set("_scaleSpeed") { emitter.particleScaleSpeed = $0 }
        set("_startColorBlendVariance") { emitter.particleColorBlendFactorRange = $0 }
        set("_startZPosition") { emitter.particleZPosition = $0 }
        set("_startColorMix") { emitter.particleColorBlendFactor = $0 }
        set("_colorBlendSpeed") { emitter.particleColorBlendFactorSpeed = $0 }
        set("_startColorVarianceR") { emitter.particleColorRedRange = $0 }
        set("_startColorVarianceG") { emitter.particleColorGreenRange = $0 }
        set("_startColorVarianceB") { emitter.particleColorBlueRange = $0 }
        set("_startColorVarianceA") { emitter.particleColorAlphaRange = $0 }
        set("_colorSpeedR") { emitter.particleColorRedSpeed = $0 }
        set("_colorSpeedG") { emitter.particleColorGreenSpeed = $0 }
        set("_colorSpeedB") { emitter.particleColorBlueSpeed = $0 }
        set("_colorSpeedA") { emitter.particleColorAlphaSpeed = $0 }
        return emitter
    }
}
