//
//  ParticleTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct ParticleTests {

    func makeEmitter() -> ParticleEmitter {
        let emitter = ParticleEmitter()
        emitter.particleBirthRate = 10
        emitter.particleLifetime = 100
        return emitter
    }

    func step(_ emitter: ParticleEmitter, seconds: Double, steps: Int = 60) {
        for _ in 0 ..< steps {
            emitter.evaluateActions(seconds: seconds / Double(steps))
        }
    }

    @Test func birthRateControlsEmission() {
        let emitter = makeEmitter()
        step(emitter, seconds: 1)
        #expect(emitter.particleCount == 10)
        #expect(emitter.emittedCount == 10)
    }

    @Test func finiteEmittersStop() {
        let emitter = makeEmitter()
        emitter.particleBirthRate = 100
        emitter.numParticlesToEmit = 25
        step(emitter, seconds: 1)
        #expect(emitter.particleCount == 25)
        #expect(emitter.isEmissionFinished)
    }

    @Test func particlesExpire() {
        let emitter = makeEmitter()
        emitter.particleLifetime = 0.5
        step(emitter, seconds: 2)
        // At steady state about birthRate × lifetime particles are alive.
        #expect((4 ... 6).contains(emitter.particleCount))
        emitter.particleBirthRate = 0
        step(emitter, seconds: 1)
        #expect(emitter.particleCount == 0)
    }

    @Test func motionIntegratesVelocityAndAcceleration() {
        let emitter = ParticleEmitter()
        emitter.particleBirthRate = 1000
        emitter.numParticlesToEmit = 1
        emitter.particleLifetime = 10
        emitter.particleSpeed = 100
        emitter.emissionAngle = .pi / 2
        emitter.acceleration = [10, 0]
        emitter.particleAlphaSpeed = -0.5
        step(emitter, seconds: 1.0 / 60.0, steps: 1)
        #expect(emitter.particleCount == 1)
        step(emitter, seconds: 1, steps: 100)
        let position = emitter.particles.position[0]
        // Born during the first step, then integrated for one second.
        #expect(approx(position.y, 100, tolerance: 0.5))
        #expect(approx(position.x, 5, tolerance: 0.5))
        #expect(approx(emitter.particles.alpha[0], 0.5, tolerance: 0.02))
    }

    @Test func rangesStayWithinBounds() {
        let emitter = makeEmitter()
        emitter.particleBirthRate = 1000
        emitter.particleSpeed = 100
        emitter.particleSpeedRange = 20
        emitter.particlePositionRange = [10, 0]
        step(emitter, seconds: 1.0 / 60.0, steps: 1)
        #expect(emitter.particleCount > 10)
        for velocity in emitter.particles.velocity {
            #expect((90 - 1e-3 ... 110 + 1e-3).contains(velocity.x))
        }
    }

    @Test func birthRateSequenceRampsEmission() {
        let emitter = makeEmitter()
        emitter.particleBirthRate = 100
        emitter.particleBirthRateSequence = KeyframeSequence([(0, 0), (0.5, 0), (0.5001, 1)])
        step(emitter, seconds: 0.5, steps: 30)
        #expect(emitter.particleCount == 0)
        step(emitter, seconds: 0.5, steps: 30)
        #expect((45 ... 50).contains(emitter.particleCount))
    }

    @Test func keyframeSequencesInterpolate() {
        let sequence = KeyframeSequence<Float>([(1, 10), (0, 0)])
        #expect(sequence.value(at: -1) == 0)
        #expect(sequence.value(at: 0.25) == 2.5)
        #expect(sequence.value(at: 2) == 10)
        let colors = KeyframeSequence<Color>([(0, .black), (1, .white)])
        #expect(colors.value(at: 0.5) == Color(white: 0.5))
        let points = KeyframeSequence<Vector2>([(0, [0, 0]), (1, [10, 20])])
        #expect(points.value(at: 0.5) == [5, 10])
    }

    @Test func renderingAppliesSequences() {
        let scene = Scene(size: [100, 100])
        let emitter = makeEmitter()
        emitter.particleBirthRate = 600
        emitter.numParticlesToEmit = 4
        emitter.particleSize = [2, 2]
        emitter.particleColorSequence = KeyframeSequence([(0, .red), (1, .blue)])
        emitter.particleAlphaSequence = KeyframeSequence([(0, 0.5), (1, 0.5)])
        emitter.particleBlendMode = .add
        scene.addChild(emitter)
        scene.advance(by: .milliseconds(10))
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.count == 16)
        #expect(frame.batches.map(\.blendMode) == [.add])
        #expect(frame.vertices.allSatisfy { $0.color.alpha == 0.5 && $0.color.red > 0.9 })
    }

    @Test func targetNodeKeepsParticlesBehind() {
        let scene = Scene(size: [400, 400])
        let emitter = makeEmitter()
        emitter.particleBirthRate = 1000
        emitter.numParticlesToEmit = 1
        emitter.targetNode = scene
        emitter.position = [100, 100]
        scene.addChild(emitter)
        scene.advance(by: .milliseconds(16))
        // The particle spawned in scene space and stays put while the emitter moves.
        #expect(approx(emitter.particles.position[0], [100, 100]))
        emitter.position = [300, 100]
        scene.advance(by: .milliseconds(16))
        #expect(approx(emitter.particles.position[0], [100, 100]))
        let frame = scene.makeFrame(viewportSize: [400, 400])
        let center = frame.vertices.prefix(4).reduce(Vector2.zero) { $0 + $1.position } / 4
        // Viewport flips Y: scene (100, 100) is pixel (100, 300).
        #expect(approx(center, [100, 300]))
    }

    @Test func resetAndPrewarm() {
        let emitter = makeEmitter()
        emitter.advanceSimulationTime(.seconds(1))
        #expect((9 ... 11).contains(emitter.particleCount))
        emitter.resetSimulation()
        #expect(emitter.particleCount == 0 && emitter.elapsedTime == 0 && emitter.emittedCount == 0)
    }

    @Test func pausedEmittersFreeze() {
        let emitter = makeEmitter()
        emitter.isPaused = true
        step(emitter, seconds: 1)
        #expect(emitter.particleCount == 0)
    }

    @Test func spawnOffsetAndColorBlending() {
        let scene = Scene(size: [100, 100])
        let emitter = makeEmitter()
        emitter.numParticlesToEmit = 1
        emitter.particlePosition = [3, 4]
        emitter.position = [10, 20]
        emitter.targetNode = scene
        emitter.particleColor = .red
        emitter.particleColorBlendFactor = 0.5
        emitter.particleSize = [2, 2]
        scene.addChild(emitter)
        scene.advance(by: .seconds(0.1))
        #expect(emitter.particles.position[0] == [13, 24])
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.count == 4)
        #expect(frame.vertices.allSatisfy { $0.color == ParticleEmitter.vertexColor(Color(red: 1, green: 0.5, blue: 0.5)) })
        emitter.particleColorBlendFactor = 0
        // Changing the emitter only affects newly born particles.
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices == frame.vertices)
        emitter.resetSimulation()
        scene.advance(by: .seconds(0.1))
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices.allSatisfy { $0.color == .white })
        emitter.particleColorBlendFactor = 1
        emitter.resetSimulation()
        scene.advance(by: .seconds(0.1))
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices.allSatisfy { $0.color == .red })
    }

    @Test func blendVariancePersistsThroughRenderingAndRemoval() {
        let emitter = makeEmitter()
        emitter.particleBirthRate = 100
        emitter.numParticlesToEmit = 10
        emitter.particleColor = .red
        emitter.particleColorBlendFactor = 0.5
        emitter.particleColorBlendFactorRange = 0.5
        emitter.evaluateActions(seconds: 0.1)
        let factors = emitter.particles.colorBlendFactor
        #expect(factors.count == 10)
        #expect(factors.allSatisfy { (0.25 ... 0.75).contains($0) })
        func frame() -> SpriteFrame {
            var context = RenderContext()
            emitter.draw(in: &context)
            return context.batcher.makeFrame()
        }
        let first = frame()
        #expect(frame().vertices == first.vertices)
        for i in factors.indices {
            #expect(first.vertices[i * 4].color
                == ParticleEmitter.vertexColor(Color(red: 1, green: 1 - factors[i], blue: 1 - factors[i])))
        }
        emitter.particles.lifetime[0] = 0.01
        emitter.evaluateActions(seconds: 0.02)
        #expect(emitter.particles.colorBlendFactor == [factors[9]] + Array(factors[1..<9]))
        #expect(frame().vertices.count == 36)
        emitter.resetSimulation()
        #expect(emitter.particles.colorBlendFactor.isEmpty)
    }

    @Test(arguments: [-2 as Float, 3 as Float])
    func blendVarianceClampsAtBirth(base: Float) {
        let emitter = makeEmitter()
        emitter.particleColorBlendFactor = base
        emitter.particleColorBlendFactorRange = 1
        emitter.evaluateActions(seconds: 0.1)
        #expect(emitter.particles.colorBlendFactor == [base < 0 ? 0 : 1])
    }

    /// Draws the emitter's particles alone and returns the first vertex color of each.
    func colors(_ emitter: ParticleEmitter) -> [Color] {
        var context = RenderContext()
        emitter.draw(in: &context)
        let vertices = context.batcher.makeFrame().vertices
        return stride(from: 0, to: vertices.count, by: 4).map { vertices[$0].color }
    }

    @Test func vertexColorsTruncateAndWrapBytes() {
        // Premultiplied channels are truncated to a byte, so 0.3 draws as 76/255.
        #expect(ParticleEmitter.vertexColor(Color(red: 0.3, green: 1, blue: 0)) == Color(red: 76 / 255, green: 1, blue: 0))
        // Channels past 1 wrap around: 1.5 is 382 → 126.
        let wrapped = ParticleEmitter.vertexColor(Color(red: 1.5, green: -0.5, blue: 0.5, alpha: 1))
        #expect(wrapped.red == 126 / 255 && wrapped.green == 129 / 255 && wrapped.blue == 127 / 255)
        // Alpha scales the stored bytes, and the color comes back unpremultiplied.
        let half = ParticleEmitter.vertexColor(Color(red: 1, green: 0.5, blue: 0, alpha: 0.5))
        #expect(half.alpha == 0.5 && half.red == 127 / 255 / 0.5 && half.green == 63 / 255 / 0.5)
        #expect(ParticleEmitter.vertexColor(Color(red: 1, green: 1, blue: 1, alpha: 0)) == .clear)
    }

    @Test func colorRangesStayWithinBoundsAndClamp() {
        let emitter = makeEmitter()
        emitter.particleBirthRate = 1000
        emitter.numParticlesToEmit = 200
        emitter.particleColor = Color(red: 0.5, green: 0.9, blue: 0.1, alpha: 0.75)
        emitter.particleColorRedRange = 0.5
        emitter.particleColorGreenRange = 1
        emitter.particleColorBlueRange = 1
        emitter.particleColorAlphaRange = 0.2
        emitter.evaluateActions(seconds: 1)
        let colors = emitter.particles.color
        #expect(colors.count == 200)
        #expect(colors.allSatisfy { (0.25 ... 0.75).contains($0.red) && (0.4 ... 1).contains($0.green)
            && (0 ... 0.6).contains($0.blue) && (0.65 ... 0.85).contains($0.alpha) })
        // Channels pushed past 0 or 1 clamp there, so some sit exactly at the bounds.
        #expect(colors.contains { $0.green == 1 } && colors.contains { $0.blue == 0 })
        #expect(Set(colors.map(\.red)).count > 100)
    }

    @Test func colorAndBlendSpeedsChangeParticles() {
        let emitter = makeEmitter()
        emitter.numParticlesToEmit = 1
        emitter.particleColor = Color(red: 0.25, green: 1, blue: 0.5, alpha: 1)
        emitter.particleColorRedSpeed = 0.5
        emitter.particleColorGreenSpeed = -0.25
        emitter.particleColorAlphaSpeed = -0.5
        emitter.particleColorBlendFactor = 0.25
        emitter.particleColorBlendFactorSpeed = 0.5
        emitter.evaluateActions(seconds: 0.1)
        emitter.evaluateActions(seconds: 1)
        let color = emitter.particles.color[0], age = 1 as Float
        #expect(abs(color.red - (0.25 + 0.5 * age)) < 1e-4 && abs(color.green - (1 - 0.25 * age)) < 1e-4)
        #expect(abs(color.alpha - (1 - 0.5 * age)) < 1e-4 && color.blue == 0.5)
        #expect(abs(emitter.particles.colorBlendFactor[0] - (0.25 + 0.5 * age)) < 1e-4)
        // Speeds run past the bounds; drawing clamps them, and a particle faded out draws nothing.
        emitter.evaluateActions(seconds: 3)
        #expect(emitter.particles.colorBlendFactor[0] > 1 && emitter.particles.color[0].alpha < 0)
        #expect(colors(emitter).isEmpty)
    }

    @Test func blendAndColorSequencesOverrideSpeeds() {
        let emitter = makeEmitter()
        emitter.numParticlesToEmit = 1
        emitter.particleLifetime = 2
        emitter.particleColor = .red
        emitter.particleColorBlendFactor = 1
        emitter.particleColorBlendFactorSpeed = -10
        emitter.particleColorRedSpeed = -10
        emitter.particleColorBlendFactorSequence = KeyframeSequence([(time: 0, value: 0), (time: 1, value: 1)])
        emitter.evaluateActions(seconds: 0.001)
        emitter.evaluateActions(seconds: 0.999)
        // Half way through its life the sequence's 0.5 holds, whatever the speeds did.
        let age = emitter.particles.age[0] / emitter.particles.lifetime[0]
        let blended = colors(emitter)[0]
        #expect(abs(blended.green - (1 - age)) < 2 / 255)
        emitter.particleColorSequence = KeyframeSequence([(time: 0, value: Color.blue)])
        let blue = colors(emitter)[0]
        #expect(abs(blue.red - (1 - age)) < 2 / 255 && blue.blue == 1)
    }
}
