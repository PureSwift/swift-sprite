//
//  ParticleEmitter.swift
//  SpriteGraph
//

import SpriteCore
import SpriteMath
import SpritePhysics

/// Node that emits and renders textured particles (like `SKEmitterNode`).
///
/// Ranges are full widths centered on the base value: `particleSpeed: 100,
/// particleSpeedRange: 20` yields speeds in `90...110`.
@export(interface)
open class ParticleEmitter: Node {

    // MARK: - Emission

    public var particleTexture: Texture?

    /// A custom fragment shader each particle draws with, reading it as a sprite would.
    public var shader: Shader?

    /// This node's values for its ``shader``'s attributes, by name.
    public var attributeValues: [String: ShaderValue] = [:]

    public func setValue(_ value: ShaderValue, forAttribute name: String) {
        attributeValues[name] = value
    }

    public func value(forAttribute name: String) -> ShaderValue? {
        attributeValues[name]
    }

    /// Particle size before scaling; defaults to the texture size (or 8×8 without a texture).
    public var particleSize: Vector2?

    /// Particles emitted per second.
    public var particleBirthRate: Float = 0

    /// Multiplier on the birth rate over emitter time in seconds (an emission ramp).
    public var particleBirthRateSequence: KeyframeSequence<Float>?

    /// Total particles to emit before stopping; `0` emits forever.
    public var numParticlesToEmit = 0

    /// Upper bound on live particles.
    public var maxParticleCount = 10_000

    /// Seconds each particle lives.
    public var particleLifetime: Float = 1
    public var particleLifetimeRange: Float = 0

    /// Center of the spawn area in the emitter's local coordinates.
    public var particlePosition: Vector2 = .zero

    /// Spawn area around ``particlePosition``.
    public var particlePositionRange: Vector2 = .zero

    // MARK: - Motion

    /// Direction of emission in radians (counter-clockwise from +x).
    public var emissionAngle: Float = 0
    public var emissionAngleRange: Float = 0

    public var particleSpeed: Float = 0
    public var particleSpeedRange: Float = 0

    /// Added to every particle's velocity each second. As in SpriteKit, it's ignored while
    /// ``fieldBitMask`` is set: fields move the particles instead.
    public var acceleration: Vector2 = .zero

    public var xAcceleration: Float {
        get { acceleration.x }
        set { acceleration.x = newValue }
    }

    public var yAcceleration: Float {
        get { acceleration.y }
        set { acceleration.y = newValue }
    }

    /// The categories of ``FieldNode``s that push this emitter's particles; none by default, as in
    /// SpriteKit.
    ///
    /// As measured from SpriteKit, a field pushes a particle as it would a body with a mass and
    /// a charge of 1, at the particle's position in the scene. The push is added to the
    /// particle's velocity in the space it lives in (the emitter's, or the ``targetNode``'s)
    /// without turning or scaling it into that space, so a rotated or scaled emitter turns or
    /// scales its particles' pushes. Velocity fields and exclusive fields don't act on
    /// particles. While any category is set, ``acceleration`` is ignored.
    public var fieldBitMask: PhysicsCategory = .none

    public var particleRotation: Float = 0
    public var particleRotationRange: Float = 0
    public var particleRotationSpeed: Float = 0

    // MARK: - Appearance

    public var particleColor: Color = .white

    /// Starting mix of white texture tint with particle color, sampled at birth.
    public var particleColorBlendFactor: Float = 1

    /// Full width of the random starting blend range, centered on the base factor.
    /// Each particle retains its sampled factor, clamped to `0...1`.
    public var particleColorBlendFactorRange: Float = 0

    /// Full widths of the random starting color, channel by channel, centered on
    /// ``particleColor``; each channel is clamped to `0...1` at birth.
    public var particleColorRedRange: Float = 0
    public var particleColorGreenRange: Float = 0
    public var particleColorBlueRange: Float = 0
    public var particleColorAlphaRange: Float = 0

    /// Change in each channel of a particle's color per second.
    ///
    /// As measured from SpriteKit, a color pushed past `0...1` isn't clamped: its red, green and
    /// blue, multiplied by its alpha, are kept as whole 8-bit levels that wrap around, so red
    /// rising from 0.9 at 0.5 a second shows 0.15 after half a second. Alpha stays in `0...1`.
    public var particleColorRedSpeed: Float = 0
    public var particleColorGreenSpeed: Float = 0
    public var particleColorBlueSpeed: Float = 0
    public var particleColorAlphaSpeed: Float = 0

    /// Change in a particle's blend factor per second; the factor stays in `0...1`.
    public var particleColorBlendFactorSpeed: Float = 0

    /// Blend factor over normalized particle age, overriding the blend factor properties.
    public var particleColorBlendFactorSequence: KeyframeSequence<Float>?

    /// Color over normalized particle age (`0...1`), overriding ``particleColor``, its ranges
    /// and its speeds.
    public var particleColorSequence: KeyframeSequence<Color>?

    public var particleAlpha: Float = 1
    public var particleAlphaRange: Float = 0
    public var particleAlphaSpeed: Float = 0

    /// Alpha over normalized particle age, overriding the alpha properties.
    public var particleAlphaSequence: KeyframeSequence<Float>?

    public var particleScale: Float = 1
    public var particleScaleRange: Float = 0
    public var particleScaleSpeed: Float = 0

    /// Scale over normalized particle age, overriding the scale properties.
    public var particleScaleSequence: KeyframeSequence<Float>?

    public var particleBlendMode: BlendMode = .alpha

    /// Z offset of particles relative to the emitter.
    public var particleZPosition: Float = 0

    #if $Embedded
    /// Node whose coordinate space particles live in once emitted, so they trail
    /// behind a moving emitter. `nil` keeps particles in the emitter's space.
    public var targetNode: Node? {
        get { _targetNode.node }
        set { _targetNode = NodeLink(newValue) }
    }

    private var _targetNode = NodeLink<Node>()
    #else
    /// Node whose coordinate space particles live in once emitted, so they trail
    /// behind a moving emitter. `nil` keeps particles in the emitter's space.
    public weak var targetNode: Node?
    #endif

    // MARK: - State

    var particles = ParticleBuffer()

    /// Seconds since emission started.
    public private(set) var elapsedTime: Float = 0

    public private(set) var emittedCount = 0

    private var pendingBirths: Float = 0

    public override init() {
        super.init()
    }

    /// Number of live particles.
    public var particleCount: Int {
        particles.count
    }

    /// Whether a finite emitter has emitted all of its particles.
    public var isEmissionFinished: Bool {
        numParticlesToEmit > 0 && emittedCount >= numParticlesToEmit
    }

    /// Removes all particles and restarts emission.
    public func resetSimulation() {
        particles.removeAll()
        elapsedTime = 0
        emittedCount = 0
        pendingBirths = 0
    }

    /// Advances the simulation, e.g. to pre-warm an emitter before it is shown.
    public func advanceSimulationTime(_ duration: Duration, step: Duration = .milliseconds(16)) {
        let (seconds, attoseconds) = duration.components
        var remaining = Double(seconds) + Double(attoseconds) * 1e-18
        let stepSeconds = max(step.seconds, 1e-3)
        while remaining > 0 {
            let dt = min(remaining, stepSeconds)
            simulate(seconds: dt)
            remaining -= dt
        }
    }

    // MARK: - Simulation

    @export(interface)
    override func simulate(seconds: Double) {
        let dt = Float(seconds)
        guard dt > 0 else { return }
        elapsedTime += dt
        if fieldBitMask == .none {
            let acceleration = acceleration
            particles.update(dt: dt) { _, _ in acceleration }
        } else if let scene {
            let fields = scene.particleFields()
            let space = (scene.worldMatrix.inverse ?? .identity) * (targetNode ?? self).worldMatrix
            let mask = fieldBitMask
            particles.update(dt: dt) { position, velocity in
                fields.isEmpty ? .zero : fields.acceleration(at: space.transform(point: position),
                    velocity: space.transform(vector: velocity), fieldBitMask: mask, deltaTime: Double(dt))
            }
        } else {
            particles.update(dt: dt) { _, _ in .zero }
        }
        emit(dt)
    }

    private func emit(_ dt: Float) {
        guard particleBirthRate > 0, !isEmissionFinished else { return }
        let rate = particleBirthRate * (particleBirthRateSequence?.value(at: elapsedTime) ?? 1)
        pendingBirths += max(rate, 0) * dt
        var births = Int(pendingBirths)
        pendingBirths -= Float(births)
        if numParticlesToEmit > 0 {
            births = min(births, numParticlesToEmit - emittedCount)
        }
        births = min(births, maxParticleCount - particles.count)
        guard births > 0 else { return }

        // Emitter-to-target transform for particles living in another node's space.
        let toTarget: Matrix3x3 = targetNode.flatMap { target in
            target.worldMatrix.inverse.map { $0 * worldMatrix }
        } ?? .identity

        particles.reserveCapacity(particles.count + births)
        for k in 0 ..< births {
            let local = Vector2(
                Self.spread(particlePosition.x, particlePositionRange.x),
                Self.spread(particlePosition.y, particlePositionRange.y)
            )
            let angle = Self.spread(emissionAngle, emissionAngleRange)
            let speed = Self.spread(particleSpeed, particleSpeedRange)
            let velocity = toTarget.transform(vector: Vector2(Math.cos(angle), Math.sin(angle)) * speed)
            // Stagger births across the frame so bursts do not clump.
            let age = dt * Float(k) / Float(births)
            particles.append(
                position: toTarget.transform(point: local) + velocity * age,
                velocity: velocity,
                age: age,
                lifetime: max(Self.spread(particleLifetime, particleLifetimeRange), .ulpOfOne),
                rotation: Self.spread(particleRotation, particleRotationRange),
                rotationSpeed: particleRotationSpeed,
                scale: Self.spread(particleScale, particleScaleRange),
                scaleSpeed: particleScaleSpeed,
                alpha: Self.spread(particleAlpha, particleAlphaRange),
                alphaSpeed: particleAlphaSpeed,
                colorBlendFactor: min(max(Self.spread(particleColorBlendFactor, particleColorBlendFactorRange), 0), 1),
                colorBlendFactorSpeed: particleColorBlendFactorSpeed,
                color: Color(
                    red: min(max(Self.spread(particleColor.red, particleColorRedRange), 0), 1),
                    green: min(max(Self.spread(particleColor.green, particleColorGreenRange), 0), 1),
                    blue: min(max(Self.spread(particleColor.blue, particleColorBlueRange), 0), 1),
                    alpha: min(max(Self.spread(particleColor.alpha, particleColorAlphaRange), 0), 1)),
                colorSpeed: Color(red: particleColorRedSpeed, green: particleColorGreenSpeed,
                                  blue: particleColorBlueSpeed, alpha: particleColorAlphaSpeed)
            )
            emittedCount += 1
        }
    }

    /// A particle's color as SpriteKit's vertices hold it: alpha in `0...1`, and red, green and
    /// blue multiplied by alpha as 8-bit levels, cut to a whole level and wrapping around.
    static func vertexColor(_ color: Color) -> Color {
        guard color.alpha > 0 else { return Color(red: 0, green: 0, blue: 0, alpha: 0) }
        func level(_ value: Float) -> Float {
            let scaled = (value * color.alpha * 255).rounded(.towardZero)
            guard scaled.isFinite, abs(scaled) < 1e9 else { return 0 }
            let wrapped = Int(scaled) % 256
            return Float(wrapped < 0 ? wrapped + 256 : wrapped) / 255 / color.alpha
        }
        return Color(red: level(color.red), green: level(color.green), blue: level(color.blue), alpha: color.alpha)
    }

    /// `base` plus a uniform random offset within `±range / 2`.
    static func spread(_ base: Float, _ range: Float) -> Float {
        range > 0 ? base + Float.random(in: -range / 2 ... range / 2) : base
    }

    // MARK: - Rendering

    @export(interface)
    open override func draw(in context: inout RenderContext) {
        guard particles.count > 0 else { return }
        let size = particleSize ?? particleTexture?.size ?? Vector2(8, 8)
        let texture = particleTexture ?? .none
        // Particles in a target's space are drawn relative to that node.
        let base: Matrix3x3 = targetNode.flatMap { target in
            context.transform.inverse.map { $0 * target.worldMatrix }
        } ?? .identity

        let custom = shader.map { SpriteShader.custom($0.shading(attributeValues: attributeValues, time: context.time)) }
        let emitterZ = context.zPosition
        context.zPosition = emitterZ + particleZPosition
        defer { context.zPosition = emitterZ }

        for i in 0 ..< particles.count {
            let t = particles.age[i] / particles.lifetime[i]
            let blend = min(max(particleColorBlendFactorSequence?.value(at: t) ?? particles.colorBlendFactor[i], 0), 1)
            var color = Color.white.mix(with: particleColorSequence?.value(at: t) ?? particles.color[i], fraction: blend)
            color.alpha = min(max(color.alpha * (particleAlphaSequence?.value(at: t) ?? particles.alpha[i]), 0), 1)
            color = Self.vertexColor(color)
            let scale = particleScaleSequence?.value(at: t) ?? particles.scale[i]
            guard color.alpha > 0, scale > 0 else { continue }
            let transform = Transform2D(position: particles.position[i], rotation: particles.rotation[i], scale: Vector2(repeating: scale))
            context.submit(
                texture: texture,
                size: size,
                offset: base * transform.matrix,
                color: color,
                blendMode: particleBlendMode,
                shader: custom ?? .standard
            )
        }
    }
}
