//
//  ParticleSystem.swift
//  SpriteCore
//

import SwiftMath

/// What an emitter's particles are like, as `SKEmitterNode`'s properties say it.
///
/// Ranges are full widths centered on the base value: a `speed` of 100 with a `speedRange` of 20
/// yields speeds in `90...110`. Where a particle has both a value and a keyframe sequence over its
/// life, the sequence is used.
public struct ParticleSettings: Sendable {

    /// Particles born per second.
    public var birthRate: Float = 0
    /// Multiplier on the birth rate over emitter time in seconds.
    public var birthRateSequence: KeyframeSequence<Float>?
    /// Particles to emit before stopping; `0` emits forever.
    public var emissionLimit = 0
    /// Upper bound on live particles.
    public var maximumCount = 10_000
    /// Seconds each particle lives.
    public var lifetime: Float = 1
    public var lifetimeRange: Float = 0

    /// Center and size of the area particles are born in, in the emitter's coordinates.
    public var position: Vector2 = .zero
    public var positionRange: Vector2 = .zero
    /// Direction particles leave in, in radians counter-clockwise from +x.
    public var emissionAngle: Float = 0
    public var emissionAngleRange: Float = 0
    public var speed: Float = 0
    public var speedRange: Float = 0

    public var rotation: Float = 0
    public var rotationRange: Float = 0
    public var rotationSpeed: Float = 0

    public var scale: Float = 1
    public var scaleRange: Float = 0
    public var scaleSpeed: Float = 0
    public var scaleSequence: KeyframeSequence<Float>?

    public var alpha: Float = 1
    public var alphaRange: Float = 0
    public var alphaSpeed: Float = 0
    public var alphaSequence: KeyframeSequence<Float>?

    /// The color, its channels' random widths at birth and their changes per second.
    public var color: Color = .white
    public var colorRange = Color(red: 0, green: 0, blue: 0, alpha: 0)
    public var colorSpeed = Color(red: 0, green: 0, blue: 0, alpha: 0)
    public var colorSequence: KeyframeSequence<Color>?

    /// How much of the color is mixed into the texture, from none at 0 to all at 1.
    public var colorBlendFactor: Float = 1
    public var colorBlendFactorRange: Float = 0
    public var colorBlendFactorSpeed: Float = 0
    public var colorBlendFactorSequence: KeyframeSequence<Float>?

    /// Full width of the random depth offset a particle starts with, centered on zero, and its
    /// change per second.
    public var zPositionRange: Float = 0
    public var zPositionSpeed: Float = 0

    public init() {}
}

/// An emitter's particles: births, movement and changes over their lives, without a node or anything
/// that draws them.
public struct ParticleSystem: Sendable {

    public var particles = ParticleBuffer()

    /// Seconds since emission started.
    public private(set) var elapsedTime: Float = 0

    /// Particles born since emission started.
    public private(set) var emittedCount = 0

    private var pendingBirths: Float = 0

    public init() {}

    /// Number of live particles.
    public var count: Int { particles.count }

    /// Moves the live particles on by `dt` seconds, then adds those born in that time.
    ///
    /// - Parameters:
    ///   - space: The emitter's coordinates in those the particles live in, asked for only when
    ///     particles are born.
    ///   - acceleration: A particle's acceleration from its position and velocity.
    public mutating func advance(by dt: Float, settings: ParticleSettings, space: () -> Matrix3x3 = { .identity },
                                 acceleration: (_ position: Vector2, _ velocity: Vector2) -> Vector2) {
        guard dt > 0 else { return }
        elapsedTime += dt
        particles.update(dt: dt, acceleration: acceleration)
        emit(dt, settings, space)
    }

    private mutating func emit(_ dt: Float, _ settings: ParticleSettings, _ space: () -> Matrix3x3) {
        guard settings.birthRate > 0, settings.emissionLimit <= 0 || emittedCount < settings.emissionLimit else { return }
        let rate = settings.birthRate * (settings.birthRateSequence?.value(at: elapsedTime) ?? 1)
        pendingBirths += max(rate, 0) * dt
        var births = Int(pendingBirths)
        pendingBirths -= Float(births)
        if settings.emissionLimit > 0 {
            births = min(births, settings.emissionLimit - emittedCount)
        }
        births = min(births, settings.maximumCount - particles.count)
        guard births > 0 else { return }

        let space = space()
        particles.reserveCapacity(particles.count + births)
        for k in 0 ..< births {
            let local = Vector2(
                Self.spread(settings.position.x, settings.positionRange.x),
                Self.spread(settings.position.y, settings.positionRange.y)
            )
            let angle = Self.spread(settings.emissionAngle, settings.emissionAngleRange)
            let speed = Self.spread(settings.speed, settings.speedRange)
            let velocity = space.transform(vector: Vector2(Math.cos(angle), Math.sin(angle)) * speed)
            // Stagger births across the frame so bursts do not clump.
            let age = dt * Float(k) / Float(births)
            particles.append(
                position: space.transform(point: local) + velocity * age,
                velocity: velocity,
                age: age,
                lifetime: max(Self.spread(settings.lifetime, settings.lifetimeRange), .ulpOfOne),
                rotation: Self.spread(settings.rotation, settings.rotationRange),
                rotationSpeed: settings.rotationSpeed,
                scale: Self.spread(settings.scale, settings.scaleRange),
                scaleSpeed: settings.scaleSpeed,
                alpha: Self.spread(settings.alpha, settings.alphaRange),
                alphaSpeed: settings.alphaSpeed,
                colorBlendFactor: min(max(Self.spread(settings.colorBlendFactor, settings.colorBlendFactorRange), 0), 1),
                colorBlendFactorSpeed: settings.colorBlendFactorSpeed,
                color: Color(
                    red: min(max(Self.spread(settings.color.red, settings.colorRange.red), 0), 1),
                    green: min(max(Self.spread(settings.color.green, settings.colorRange.green), 0), 1),
                    blue: min(max(Self.spread(settings.color.blue, settings.colorRange.blue), 0), 1),
                    alpha: min(max(Self.spread(settings.color.alpha, settings.colorRange.alpha), 0), 1)),
                colorSpeed: settings.colorSpeed,
                z: Self.spread(0, settings.zPositionRange),
                zSpeed: settings.zPositionSpeed,
                serial: emittedCount
            )
            emittedCount += 1
        }
    }

    /// `base` plus a uniform random offset within `±range / 2`.
    static func spread(_ base: Float, _ range: Float) -> Float {
        range > 0 ? base + Float.random(in: -range / 2 ... range / 2) : base
    }

    // MARK: - Appearance

    /// How a particle is drawn now.
    public struct Appearance: Sendable {
        public var position: Vector2
        public var rotation: Float
        public var scale: Float
        /// The depth offset from the emitter.
        public var z: Float
        /// The color the particle's texture is multiplied by, from its color, blend factor and alpha
        /// as ``ParticleSystem/vertexColor(_:)`` makes it.
        public var color: Color
    }

    /// How a particle is drawn now, with the settings' keyframe sequences over its life in place of
    /// its own values; `nil` for one that can't be seen.
    ///
    /// - Parameter colorBlendFactor: Used in place of the particle's and its sequence's.
    public func appearance(at index: Int, settings: ParticleSettings, colorBlendFactor: Float? = nil) -> Appearance? {
        let t = particles.age[index] / particles.lifetime[index]
        let blend = min(max(colorBlendFactor ?? settings.colorBlendFactorSequence?.value(at: t) ?? particles.colorBlendFactor[index], 0), 1)
        var color = Color.white.mix(with: settings.colorSequence?.value(at: t) ?? particles.color[index], fraction: blend)
        color.alpha = min(max(color.alpha * (settings.alphaSequence?.value(at: t) ?? particles.alpha[index]), 0), 1)
        color = Self.vertexColor(color)
        let scale = settings.scaleSequence?.value(at: t) ?? particles.scale[index]
        guard color.alpha > 0, scale > 0 else { return nil }
        return Appearance(position: particles.position[index], rotation: particles.rotation[index], scale: scale, z: particles.z[index], color: color)
    }

    /// A particle's color as SpriteKit's vertices hold it: alpha in `0...1`, and red, green and
    /// blue multiplied by alpha as 8-bit levels, cut to a whole level and wrapping around.
    public static func vertexColor(_ color: Color) -> Color {
        guard color.alpha > 0 else { return Color(red: 0, green: 0, blue: 0, alpha: 0) }
        func level(_ value: Float) -> Float {
            let scaled = (value * color.alpha * 255).rounded(.towardZero)
            guard scaled.isFinite, abs(scaled) < 1e9 else { return 0 }
            let wrapped = Int(scaled) % 256
            return Float(wrapped < 0 ? wrapped + 256 : wrapped) / 255 / color.alpha
        }
        return Color(red: level(color.red), green: level(color.green), blue: level(color.blue), alpha: color.alpha)
    }
}
