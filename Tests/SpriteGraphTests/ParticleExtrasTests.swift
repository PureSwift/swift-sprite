//
//  ParticleExtrasTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Depth offsets, draw order and per-particle actions of a particle emitter.
@MainActor @Suite struct ParticleExtrasTests {

    func makeScene(_ configure: (ParticleEmitter) -> Void) -> (Scene, ParticleEmitter) {
        let scene = Scene(size: [100, 100])
        let emitter = ParticleEmitter()
        emitter.particleBirthRate = 10_000
        emitter.numParticlesToEmit = 3
        emitter.particleLifetime = 100
        scene.addChild(emitter)
        configure(emitter)
        return (scene, emitter)
    }

    @Test func depthOffsetChangesWithSpeed() {
        let (scene, emitter) = makeScene { $0.particleZPositionSpeed = 10 }
        scene.advance(by: .seconds(0.001))
        for _ in 0 ..< 10 { scene.advance(by: .seconds(0.1)) }
        for z in emitter.particles.z { #expect(abs(z - 10) < 0.2) }
    }

    @Test func depthRangeSpreadsStartingOffsets() {
        let (scene, emitter) = makeScene { $0.particleZPositionRange = 10; $0.numParticlesToEmit = 50 }
        scene.advance(by: .seconds(0.001))
        let zs = emitter.particles.z
        #expect(zs.allSatisfy { abs($0) <= 5 })
        #expect(Set(zs).count > 1)
    }

    @Test func actionMovesEachParticle() {
        let (scene, emitter) = makeScene { $0.particleAction = .move(by: [50, 0], duration: .seconds(1)) }
        scene.advance(by: .seconds(0.001))
        #expect(emitter.particleCount == 3)
        for _ in 0 ..< 10 { scene.advance(by: .seconds(0.1)) }
        let actors = emitter.particleActorPositions
        #expect(actors.count == 3)
        for position in actors { #expect(abs(position.x - 50) < 0.5) }
    }

    @Test func actionsStopWhenRemoved() {
        let (scene, emitter) = makeScene { $0.particleAction = .move(by: [50, 0], duration: .seconds(1)) }
        scene.advance(by: .seconds(0.001))
        emitter.particleAction = nil
        scene.advance(by: .seconds(0.1))
        #expect(emitter.particleActorPositions.isEmpty)
    }
}
