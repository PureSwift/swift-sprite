//
//  ParticleSystemTests.swift
//  SpriteCoreTests
//

import Testing
import SpriteCore

/// The particle simulation and its keyframes and timing curves on their own, as used without nodes.
@Suite struct ParticleSystemTests {

    @Test func particlesAreBornMovedAndExpire() throws {
        var settings = ParticleSettings()
        settings.birthRate = 10
        settings.emissionLimit = 1
        settings.lifetime = 1
        settings.position = [1, 2]
        settings.speed = 100
        settings.scale = 2
        var system = ParticleSystem()
        // Born where the emitter is in the particles' space.
        system.advance(by: 0.1, settings: settings, space: { Transform2D(position: [10, 20]).matrix }) { _, _ in .zero }
        #expect(system.count == 1 && system.emittedCount == 1)
        #expect(system.particles.position == [[11, 22]])
        system.advance(by: 0.5, settings: settings) { _, _ in [0, 10] }
        let look = try #require(system.appearance(at: 0, settings: settings))
        #expect(abs(look.position.x - 61) < 1e-3 && abs(look.position.y - 24.5) < 1e-3)
        #expect(look.scale == 2 && look.color == .white)
        system.advance(by: 0.6, settings: settings) { _, _ in .zero }
        #expect(system.count == 0)
    }

    @Test func appearanceTakesSequencesAndTheGivenBlend() throws {
        var settings = ParticleSettings()
        settings.birthRate = 1
        settings.lifetime = 2
        settings.color = .red
        settings.colorBlendFactor = 0
        settings.scaleSequence = KeyframeSequence([(time: 0, value: 1), (time: 1, value: 3)])
        var system = ParticleSystem()
        system.advance(by: 1, settings: settings) { _, _ in .zero }
        system.advance(by: 1, settings: settings) { _, _ in .zero }
        let look = try #require(system.appearance(at: 0, settings: settings))
        #expect(look.scale == 2 && look.color == .white)
        #expect(system.appearance(at: 0, settings: settings, colorBlendFactor: 1)?.color == .red)
        settings.alphaSequence = KeyframeSequence([(time: 0, value: 0)])
        #expect(system.appearance(at: 0, settings: settings) == nil)
    }

    /// Positions of a node SpriteKit moved 1000 points in a second, at each quarter of it.
    @Test(arguments: [
        (ActionTimingMode.linear, [0, 250, 500, 750, 1000]),
        (.easeIn, [0, 109.38, 375, 703.12, 1000]),
        (.easeOut, [0, 296.88, 625, 890.62, 1000]),
        (.easeInEaseOut, [0, 156.25, 500, 843.75, 1000]),
    ] as [(ActionTimingMode, [Double])])
    func timingCurvesMatchSpriteKit(mode: ActionTimingMode, expected: [Double]) {
        for (index, value) in expected.enumerated() {
            #expect(abs(mode.apply(Double(index) / 4) * 1000 - value) < 0.01)
        }
    }
}
