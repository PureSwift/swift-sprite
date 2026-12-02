import Foundation
import SpriteCore
import SpriteGraph
import SpritePhysics

struct ArchiveEmitter: Sendable {
    let values: [String: Float]
    let count: Int
    let fieldBitMask: UInt32
    let position: Vector2
    let range: Vector2
    let size: Vector2
    let acceleration: Vector2
    let color: Color
    let blend: BlendMode
    let colorSequence: KeyframeSequence<Color>?
    let alphaSequence: KeyframeSequence<Float>?
    let scaleSequence: KeyframeSequence<Float>?
    let blendSequence: KeyframeSequence<Float>?

    init(_ fields: [String: PropertyValue], graph: KeyedArchive) throws {
        // SpriteKit doesn't run particle actions (_particleAction), so they're left out and noted.
        for key in ["_particleRotationSequence", "_particleSpeedSequence", "_fieldInfluenceSequence"] {
            guard try graph.isNull(fields[key]) else { throw SceneArchiveError.unsupported("Emitter \(key)") }
        }
        // As measured, SpriteKit draws every particle at the emitter's particle Z, so Z ranges
        // and speeds (_startZPositionVariance, _zPositionSpeed) change nothing and are ignored.
        for key in ["_emissionDistance", "_emissionDistanceRange"] {
            guard try graph.number(fields[key], default: 0) == 0 else {
                throw SceneArchiveError.unsupported("Emitter \(key)")
            }
        }
        let defaults: [String: Float] = ["_birthrate": 0, "_lifetime": 1, "_lifetimeVariance": 0,
            "_emissionAngle": 0, "_emissionAngleVariance": 0, "_startSpeed": 0, "_startSpeedVariance": 0,
            "_startRotation": 0, "_startRotationVariance": 0, "_rotationSpeed": 0,
            "_startOpacity": 1, "_startOpacityVariance": 0, "_opacitySpeed": 0,
            "_startScale": 1, "_startScaleVariance": 0, "_scaleSpeed": 0,
            "_startZPosition": 0, "_startColorMix": 0, "_startColorBlendVariance": 0, "_colorBlendSpeed": 0,
            "_startColorVarianceR": 0, "_startColorVarianceG": 0, "_startColorVarianceB": 0, "_startColorVarianceA": 0,
            "_colorSpeedR": 0, "_colorSpeedG": 0, "_colorSpeedB": 0, "_colorSpeedA": 0]
        var numbers: [String: Float] = [:]
        for (key, fallback) in defaults {
            let value = try graph.number(fields[key], default: fallback)
            guard abs(value) <= 1_000_000 else { throw SceneArchiveError.invalid("Emitter value out of range: \(key)") }
            if key.hasSuffix("Variance") || ["_birthrate", "_lifetime", "_startScale"].contains(key), value < 0 {
                throw SceneArchiveError.invalid("Negative emitter range or rate: \(key)")
            }
            numbers[key] = value
        }
        values = numbers
        let rawCount = try graph.resolve(fields["_numParticlesToEmit"])
        if case .null = rawCount { count = 0 }
        else {
            guard case let .number(value) = rawCount, value.isFinite, value >= 0,
                  value <= 1_000_000, value.rounded() == value else {
                throw SceneArchiveError.invalid("Invalid particle emission count")
            }
            count = Int(value)
        }
        // SpriteKit's emitters feel no fields until given categories.
        fieldBitMask = try graph.bitMask(fields["_fieldBitMask"], default: 0)
        position = try graph.vector(fields["_startPosition"], default: .zero)
        range = try graph.vector(fields["_startPositionVariance"], default: .zero)
        size = try graph.vector(fields["_startSize"], default: .zero)
        acceleration = try graph.vector(fields["_acceleration"], default: .zero)
        guard range.x >= 0, range.y >= 0, size.x >= 0, size.y >= 0 else {
            throw SceneArchiveError.invalid("Invalid emitter size or position range")
        }
        color = try graph.color(fields, prefix: "_startColor")
        blend = try graph.blend(fields["_particleBlendMode"])
        colorSequence = try Self.sequence(fields["_particleColorSequence"], graph: graph) { try Self.archivedColor($0, graph: graph) }
        alphaSequence = try Self.sequence(fields["_particleAlphaSequence"], graph: graph)
        scaleSequence = try Self.sequence(fields["_particleScaleSequence"], graph: graph)
        blendSequence = try Self.sequence(fields["_particleColorBlendFactorSequence"], graph: graph)
    }

    @MainActor func makeEmitter(texture: Texture?) -> ParticleEmitter {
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
        let properties: [(String, ReferenceWritableKeyPath<ParticleEmitter, Float>)] = [
            ("_birthrate", \.particleBirthRate), ("_lifetime", \.particleLifetime),
            ("_lifetimeVariance", \.particleLifetimeRange), ("_emissionAngle", \.emissionAngle),
            ("_emissionAngleVariance", \.emissionAngleRange), ("_startSpeed", \.particleSpeed),
            ("_startSpeedVariance", \.particleSpeedRange), ("_startRotation", \.particleRotation),
            ("_startRotationVariance", \.particleRotationRange), ("_rotationSpeed", \.particleRotationSpeed),
            ("_startOpacity", \.particleAlpha), ("_startOpacityVariance", \.particleAlphaRange),
            ("_opacitySpeed", \.particleAlphaSpeed), ("_startScale", \.particleScale),
            ("_startScaleVariance", \.particleScaleRange), ("_scaleSpeed", \.particleScaleSpeed),
            ("_startColorBlendVariance", \.particleColorBlendFactorRange),
            ("_startZPosition", \.particleZPosition), ("_startColorMix", \.particleColorBlendFactor),
            ("_colorBlendSpeed", \.particleColorBlendFactorSpeed),
            ("_startColorVarianceR", \.particleColorRedRange), ("_startColorVarianceG", \.particleColorGreenRange),
            ("_startColorVarianceB", \.particleColorBlueRange), ("_startColorVarianceA", \.particleColorAlphaRange),
            ("_colorSpeedR", \.particleColorRedSpeed), ("_colorSpeedG", \.particleColorGreenSpeed),
            ("_colorSpeedB", \.particleColorBlueSpeed), ("_colorSpeedA", \.particleColorAlphaSpeed)]
        for (key, path) in properties {
            if let value = values[key] { emitter[keyPath: path] = value }
        }
        return emitter
    }

    private static func sequence(_ value: PropertyValue?, graph: KeyedArchive) throws -> KeyframeSequence<Float>? {
        try sequence(value, graph: graph) { value in
            let number = try graph.number(value, default: 0)
            guard number >= 0, number <= 1_000_000 else {
                throw SceneArchiveError.invalid("Invalid emitter keyframe value")
            }
            return number
        }
    }

    private static func sequence<Value: Interpolatable>(_ value: PropertyValue?, graph: KeyedArchive,
        decode: (PropertyValue) throws -> Value) throws -> KeyframeSequence<Value>? {
        if try graph.isNull(value) { return nil }
        let fields = try graph.dictionary(value)
        guard try graph.className(fields) == "SKKeyframeSequence" else {
            throw SceneArchiveError.unsupported("Emitter keyframes must be an SKKeyframeSequence")
        }
        let interpolationMode: KeyframeSequence<Value>.InterpolationMode
        switch try graph.number(fields["_interpolationMode"], default: 1) {
        case 1: interpolationMode = .linear
        case 2: interpolationMode = .spline
        case 3: interpolationMode = .step
        default: throw SceneArchiveError.unsupported("Unknown emitter keyframe interpolation mode")
        }
        let repeatMode: KeyframeSequence<Value>.RepeatMode
        switch try graph.number(fields["_repeatMode"], default: 1) {
        case 1: repeatMode = .clamp
        case 2: repeatMode = .loop
        default: throw SceneArchiveError.unsupported("Unknown emitter keyframe repeat mode")
        }
        let times = try graph.array(fields["_times"])
        let values = try graph.array(fields["_values"])
        guard !times.isEmpty, times.count <= 1024, times.count == values.count else {
            throw SceneArchiveError.invalid("Invalid emitter keyframe count")
        }
        var frames: [KeyframeSequence<Value>.Keyframe] = []
        for (time, value) in zip(times, values) {
            guard try !graph.isNull(time), try !graph.isNull(value) else {
                throw SceneArchiveError.invalid("Missing emitter keyframe value")
            }
            let t = try graph.number(time, default: 0)
            guard t >= 0, t <= 1, t > (frames.last?.time ?? -1) else {
                throw SceneArchiveError.invalid("Invalid emitter keyframe")
            }
            frames.append(.init(time: t, value: try decode(value)))
        }
        return KeyframeSequence(frames, interpolationMode: interpolationMode, repeatMode: repeatMode)
    }

    /// Uses the archive's RGB/white fallback; does not interpret custom ICC profiles.
    private static func archivedColor(_ value: PropertyValue, graph: KeyedArchive) throws -> Color {
        let fields = try graph.dictionary(value)
        guard try graph.className(fields) == "NSColor" else {
            throw SceneArchiveError.unsupported("Emitter color class")
        }
        let space = try graph.number(fields["NSColorSpace"], default: -1)
        let key: String
        let channelCount: Int
        switch space {
        case 1, 2: key = "NSRGB"; channelCount = 3
        case 3, 4: key = "NSWhite"; channelCount = 1
        default: throw SceneArchiveError.unsupported("Emitter color space")
        }
        guard case let .data(data) = try graph.resolve(fields[key]), data.count <= 256,
              let text = String(data: data, encoding: .utf8) else {
            throw SceneArchiveError.invalid("Invalid emitter color data")
        }
        let parts = text.trimmingCharacters(in: CharacterSet(charactersIn: "\0"))
            .split(whereSeparator: { $0.isWhitespace })
        let numbers = parts.compactMap { Float($0) }
        guard numbers.count == parts.count,
              numbers.count == channelCount || numbers.count == channelCount + 1,
              numbers.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= 1 }) else {
            throw SceneArchiveError.invalid("Invalid emitter color components")
        }
        let alpha = numbers.count > channelCount ? numbers[channelCount] : 1
        if channelCount == 1 {
            return Color(red: numbers[0], green: numbers[0], blue: numbers[0], alpha: alpha)
        }
        return Color(red: numbers[0], green: numbers[1], blue: numbers[2], alpha: alpha)
    }
}
