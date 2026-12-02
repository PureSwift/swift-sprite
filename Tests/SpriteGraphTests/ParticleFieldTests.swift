//
//  ParticleFieldTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
import SpritePhysics
@testable import SpriteGraph

/// Expectations measured from SpriteKit: one particle born at rest at (400, 400) in an 800-point
/// scene, its displacement after a second. SpriteKit's samples landed a few milliseconds late, so
/// they're scaled back to a second.
@MainActor @Suite struct ParticleFieldTests {

    func makeScene(_ configure: (Scene, ParticleEmitter) -> Void) -> (Scene, ParticleEmitter) {
        let scene = Scene(size: [800, 800])
        let emitter = ParticleEmitter()
        emitter.particleBirthRate = 10_000
        emitter.numParticlesToEmit = 1
        emitter.particleLifetime = 100
        emitter.position = [400, 400]
        emitter.fieldBitMask = .all
        scene.addChild(emitter)
        configure(scene, emitter)
        return (scene, emitter)
    }

    func field(_ field: FieldNode, at position: Vector2 = [400, 400], in scene: Scene) {
        field.position = position
        scene.addChild(field)
    }

    /// The particle's displacement in the scene after `seconds` at 120 frames a second.
    func displacement(after seconds: Double = 1, _ configure: (Scene, ParticleEmitter) -> Void) -> Vector2 {
        let (scene, emitter) = makeScene(configure)
        scene.advance(by: .seconds(0.0001))
        let space = (emitter.targetNode ?? emitter).worldMatrix
        let start = space.transform(point: emitter.particles.position[0])
        for _ in 0 ..< Int((seconds * 120).rounded()) { scene.advance(by: .seconds(1.0 / 120)) }
        let space2 = (emitter.targetNode ?? emitter).worldMatrix
        return space2.transform(point: emitter.particles.position[0]) - start
    }

    func near(_ a: Vector2, _ b: Vector2, _ tolerance: Float = 2) -> Bool {
        abs(a.x - b.x) <= tolerance && abs(a.y - b.y) <= tolerance
    }

    @Test func linearGravityAcceleratesAsOneKilogram() {
        // 1 m/s², at 150 points a meter: 75 points in a second.
        #expect(near(displacement { scene, _ in field(.linearGravity(vector: [0, -1]), in: scene) }, [0, -75]))
        let doubled = displacement { scene, _ in
            let gravity = FieldNode.linearGravity(vector: [0, -1])
            gravity.strength = 2
            field(gravity, in: scene)
        }
        #expect(near(doubled, [0, -150]))
        // Particle scale doesn't change the push: every particle weighs a kilogram.
        #expect(near(displacement { scene, emitter in
            emitter.particleScale = 3
            field(.linearGravity(vector: [1, 0]), in: scene)
        }, [75, 0]))
    }

    @Test func fieldsNeedTheEmittersCategories() {
        #expect(ParticleEmitter().fieldBitMask == .none)
        #expect(displacement { scene, emitter in
            emitter.fieldBitMask = .none
            field(.linearGravity(vector: [1, 0]), in: scene)
        } == .zero)
        #expect(displacement { scene, emitter in
            emitter.fieldBitMask = PhysicsCategory(bit: 0)
            let gravity = FieldNode.linearGravity(vector: [1, 0])
            gravity.categoryBitMask = PhysicsCategory(bit: 1)
            field(gravity, in: scene)
        } == .zero)
        // Outside the field's region.
        #expect(displacement { scene, _ in
            let gravity = FieldNode.linearGravity(vector: [0, -1])
            gravity.region = .circle(radius: 50)
            field(gravity, at: [500, 400], in: scene)
        } == .zero)
    }

    @Test func emitterAccelerationGivesWayToFields() {
        // With no categories, acceleration moves the particles: 50 points in a second.
        #expect(near(displacement { scene, emitter in
            emitter.fieldBitMask = .none
            emitter.yAcceleration = 100
            field(.linearGravity(vector: [1, 0]), in: scene)
        }, [0, 50]))
        // With categories, it's ignored, with or without a field.
        #expect(displacement { _, emitter in emitter.yAcceleration = 100 } == .zero)
        #expect(near(displacement { scene, emitter in
            emitter.yAcceleration = 100
            field(.linearGravity(vector: [1, 0]), in: scene)
        }, [75, 0]))
    }

    @Test func fieldsMatchTheirBodyFormulas() {
        // Radial gravity 300 points (2 m) away: a quarter m/s².
        #expect(near(displacement { scene, _ in field(.radialGravity(), at: [700, 400], in: scene) }, [18.75, 0]))
        // Drag from 150 points a second: the distance is ln(2) meters.
        #expect(near(displacement { scene, emitter in
            emitter.emissionAngle = .pi / 2
            emitter.particleSpeed = 150
            field(.drag(), in: scene)
        }, [0, 104]))
        // Vortex 100 points to the right: around counterclockwise, starting down.
        #expect(near(displacement { scene, _ in field(.vortex(), at: [500, 400], in: scene) }, [8.5, -74]))
        // A spring 100 points to the right, a second into its swing: 100(1 - cos 1).
        #expect(near(displacement { scene, _ in field(.spring(), at: [500, 400], in: scene) }, [46, 0]))
        // A charge of 1 pushed away from an electric field.
        #expect(near(displacement { scene, _ in field(.electric(), at: [500, 400], in: scene) }, [-98.5, 0], 3))
        // Moving up past a magnetic field, the charge is pushed right.
        #expect(near(displacement { scene, emitter in
            emitter.emissionAngle = .pi / 2
            emitter.particleSpeed = 150
            field(.magnetic(), at: [500, 400], in: scene)
        }, [96, 101], 4))
    }

    @Test func velocityAndExclusiveFieldsLeaveParticlesAlone() {
        #expect(near(displacement { scene, emitter in
            emitter.emissionAngle = .pi / 2
            emitter.particleSpeed = 150
            field(.velocity(vector: [1, 0]), in: scene)
        }, [0, 150], 0.01))
        #expect(displacement { scene, _ in
            let exclusive = FieldNode.linearGravity(vector: [1, 0])
            exclusive.isExclusive = true
            field(exclusive, in: scene)
        } == .zero)
        // An exclusive field keeps no other from acting, and fields add up.
        #expect(near(displacement { scene, _ in
            let exclusive = FieldNode.linearGravity(vector: [1, 0])
            exclusive.isExclusive = true
            field(exclusive, in: scene)
            field(.linearGravity(vector: [0, 1]), in: scene)
        }, [0, 75]))
        #expect(near(displacement { scene, _ in
            field(.linearGravity(vector: [1, 0]), in: scene)
            field(.linearGravity(vector: [0, 1]), in: scene)
        }, [75, 75]))
    }

    @Test func pushesLandInTheParticlesSpace() {
        // A turned emitter turns its particles' pushes, and a scaled one scales them.
        #expect(near(displacement { scene, emitter in
            emitter.zRotation = .pi / 2
            field(.linearGravity(vector: [1, 0]), in: scene)
        }, [0, 75]))
        #expect(near(displacement { scene, emitter in
            emitter.scale = [2, 2]
            field(.linearGravity(vector: [1, 0]), in: scene)
        }, [150, 0], 3))
        // Positions are still the particle's in the scene: the field is 300 points to the right.
        #expect(near(displacement { scene, emitter in
            emitter.zRotation = .pi / 2
            field(.radialGravity(), at: [700, 400], in: scene)
        }, [0, 18.75]))
        #expect(near(displacement { scene, emitter in
            emitter.position = [300, 400]
            emitter.particlePosition = [100, 0]
            field(.radialGravity(), at: [700, 400], in: scene)
        }, [18.75, 0]))
        // In the scene's space, pushes are as the field gives them.
        #expect(near(displacement { scene, emitter in
            emitter.zRotation = .pi / 2
            emitter.targetNode = scene
            field(.linearGravity(vector: [1, 0]), in: scene)
        }, [75, 0]))
        // A turned field turns its push.
        #expect(near(displacement { scene, _ in
            let gravity = FieldNode.linearGravity(vector: [1, 0])
            gravity.zRotation = .pi / 2
            field(gravity, in: scene)
        }, [0, 75]))
    }

    @Test func emittersOutsideScenesFeelNoFields() {
        let emitter = ParticleEmitter()
        emitter.particleBirthRate = 10_000
        emitter.numParticlesToEmit = 1
        emitter.particleLifetime = 100
        emitter.fieldBitMask = .all
        emitter.yAcceleration = 100
        emitter.advanceSimulationTime(.seconds(1))
        #expect(emitter.particles.position == [.zero])
    }
}
