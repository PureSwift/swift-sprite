//
//  ParticleEmitter.swift
//  SpriteGraph
//

import SpriteCore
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

    /// Full width of the random depth offset each particle starts with, centered on zero.
    public var particleZPositionRange: Float = 0

    /// Change in a particle's depth offset per second.
    public var particleZPositionSpeed: Float = 0

    /// Which particles are drawn on top of the others.
    public enum RenderOrder: Int, Sendable {
        /// The oldest particles are drawn last, so on top.
        case oldestLast
        /// The oldest particles are drawn first, so underneath.
        case oldestFirst
        /// No order is kept.
        case dontCare
    }

    public var particleRenderOrder: RenderOrder = .oldestLast

    /// An action every particle runs from its birth, as a node would. The motion, rotation, scale
    /// and fade it makes are added to the particle's own: its position moves from where the
    /// particle is, its rotation turns on top of the particle's, and its scale and alpha multiply
    /// the particle's.
    public var particleAction: Action?

    /// The nodes standing for particles that run ``particleAction``, by birth order.
    private var actors: [Int: Node] = [:]

    /// Where the nodes standing for particles are, for inspecting ``particleAction``.
    var particleActorPositions: [Vector2] { actors.values.map(\.position) }
    var actorAlphas: [Float] { actors.values.map(\.alpha) }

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

    /// The particles and their emission.
    private var system = ParticleSystem()

    var particles: ParticleBuffer {
        get { system.particles }
        set { system.particles = newValue }
    }

    /// Seconds since emission started.
    public var elapsedTime: Float { system.elapsedTime }

    public var emittedCount: Int { system.emittedCount }

    /// The properties as the particle system takes them.
    private var settings: ParticleSettings {
        var settings = ParticleSettings()
        settings.birthRate = particleBirthRate
        settings.birthRateSequence = particleBirthRateSequence
        settings.emissionLimit = numParticlesToEmit
        settings.maximumCount = maxParticleCount
        settings.lifetime = particleLifetime
        settings.lifetimeRange = particleLifetimeRange
        settings.position = particlePosition
        settings.positionRange = particlePositionRange
        settings.emissionAngle = emissionAngle
        settings.emissionAngleRange = emissionAngleRange
        settings.speed = particleSpeed
        settings.speedRange = particleSpeedRange
        settings.rotation = particleRotation
        settings.rotationRange = particleRotationRange
        settings.rotationSpeed = particleRotationSpeed
        settings.scale = particleScale
        settings.scaleRange = particleScaleRange
        settings.scaleSpeed = particleScaleSpeed
        settings.scaleSequence = particleScaleSequence
        settings.alpha = particleAlpha
        settings.alphaRange = particleAlphaRange
        settings.alphaSpeed = particleAlphaSpeed
        settings.alphaSequence = particleAlphaSequence
        settings.color = particleColor
        settings.colorRange = Color(red: particleColorRedRange, green: particleColorGreenRange,
                                    blue: particleColorBlueRange, alpha: particleColorAlphaRange)
        settings.colorSpeed = Color(red: particleColorRedSpeed, green: particleColorGreenSpeed,
                                    blue: particleColorBlueSpeed, alpha: particleColorAlphaSpeed)
        settings.colorSequence = particleColorSequence
        settings.colorBlendFactor = particleColorBlendFactor
        settings.colorBlendFactorRange = particleColorBlendFactorRange
        settings.colorBlendFactorSpeed = particleColorBlendFactorSpeed
        settings.colorBlendFactorSequence = particleColorBlendFactorSequence
        settings.zPositionRange = particleZPositionRange
        settings.zPositionSpeed = particleZPositionSpeed
        return settings
    }

    public override init() {
        super.init()
    }

    /// Number of live particles.
    public var particleCount: Int {
        system.count
    }

    /// Whether a finite emitter has emitted all of its particles.
    public var isEmissionFinished: Bool {
        numParticlesToEmit > 0 && emittedCount >= numParticlesToEmit
    }

    /// Removes all particles and restarts emission.
    public func resetSimulation() {
        system = ParticleSystem()
        actors = [:]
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
        advanceParticles(seconds: seconds)
        runParticleActions(seconds: seconds)
    }

    /// Gives each live particle its node and advances their actions, dropping those of particles that died.
    private func runParticleActions(seconds: Double) {
        guard let action = particleAction else {
            actors.removeAll()
            return
        }
        let live = Set(system.particles.serial)
        for serial in actors.keys where !live.contains(serial) { actors[serial] = nil }
        for serial in live where actors[serial] == nil {
            let actor = Node()
            actor.run(action)
            actors[serial] = actor
        }
        for actor in actors.values { actor.evaluateActions(seconds: seconds) }
    }

    private func advanceParticles(seconds: Double) {
        let dt = Float(seconds)
        // Emitter-to-target transform for particles living in another node's space.
        let space = { [self] in
            targetNode.flatMap { target in target.worldMatrix.inverse.map { $0 * worldMatrix } } ?? Matrix3x3.identity
        }
        if fieldBitMask == .none {
            let acceleration = acceleration
            system.advance(by: dt, settings: settings, space: space) { _, _ in acceleration }
        } else if let scene {
            let fields = scene.particleFields()
            let toScene = (scene.worldMatrix.inverse ?? .identity) * (targetNode ?? self).worldMatrix
            let mask = fieldBitMask
            system.advance(by: dt, settings: settings, space: space) { position, velocity in
                fields.isEmpty ? .zero : fields.acceleration(at: toScene.transform(point: position),
                    velocity: toScene.transform(vector: velocity), fieldBitMask: mask, deltaTime: Double(dt))
            }
        } else {
            system.advance(by: dt, settings: settings, space: space) { _, _ in .zero }
        }
    }

    // MARK: - Rendering

    @export(interface)
    open override func draw(in context: inout RenderContext) {
        guard system.count > 0 else { return }
        let settings = settings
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

        var order = Array(0 ..< system.count)
        switch particleRenderOrder {
        case .oldestLast: order.sort { system.particles.age[$0] < system.particles.age[$1] }
        case .oldestFirst: order.sort { system.particles.age[$0] > system.particles.age[$1] }
        case .dontCare: break
        }
        for i in order {
            guard var look = system.appearance(at: i, settings: settings) else { continue }
            if let actor = actors[system.particles.serial[i]] {
                look.position += actor.position
                look.rotation += actor.zRotation
                look.scale *= actor.scale.x
                let fade = min(max(actor.alpha, 0), 1)
                look.color = Color(red: look.color.red * fade, green: look.color.green * fade,
                                   blue: look.color.blue * fade, alpha: look.color.alpha * fade)
                if look.color.alpha <= 0 || look.scale <= 0 { continue }
            }
            context.zPosition = emitterZ + particleZPosition + look.z
            let transform = Transform2D(position: look.position, rotation: look.rotation, scale: Vector2(repeating: look.scale))
            context.submit(
                texture: texture,
                size: size,
                offset: base * transform.matrix,
                color: look.color,
                blendMode: particleBlendMode,
                shader: custom ?? .standard
            )
        }
    }
}
