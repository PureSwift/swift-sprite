import Foundation
import Testing
import SpriteCore
import SpriteGraph
import SpritePhysics
@testable import SpriteFormats

@Suite struct SceneArchiveJointTests {

    @MainActor func load(_ format: String) throws -> Scene {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/archived-physics." + format)))
        return try #require(archive.makeNode() as? Scene)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresJoints(format: String) throws {
        let scene = try load(format)
        let joints = scene.physicsWorld.joints
        #expect(joints.count == 5)
        let pin = try #require(joints.compactMap { $0 as? PinJoint }.first)
        #expect(pin.shouldEnableLimits && pin.lowerAngleLimit == -1 && abs(pin.upperAngleLimit - 0.4) < 1e-6)
        #expect(pin.bodyB === scene.childNode(withName: "pendulum")?.physicsBody)
        let spring = try #require(joints.compactMap { $0 as? SpringJoint }.first)
        #expect(spring.frequency == 1.5 && abs(spring.damping - 0.2) < 1e-6 && abs(spring.restLength - 100) < 1e-3)
        let slider = try #require(joints.compactMap { $0 as? SlidingJoint }.first)
        #expect(slider.shouldEnableLimits && abs(slider.lowerDistanceLimit + 60) < 1e-3 && abs(slider.upperDistanceLimit - 30) < 1e-3)
        let rope = try #require(joints.compactMap { $0 as? DistanceJoint }.first)
        #expect(rope.minLength == 0 && abs(rope.maxLength - 120) < 1e-3)
        #expect(joints.contains { $0 is FixedJoint })
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func scalesBodiesByTheirAncestors(format: String) throws {
        let scene = try load(format)
        // A circle of radius 10 under a parent scaled by 2.
        #expect(scene.childNode(withName: "//scaled-circle")?.physicsBody?.shape == .circle(radius: 20))
        // A 20 by 40 box under a parent scaled by 2 across and a half up.
        #expect(scene.childNode(withName: "//squashed-box")?.physicsBody?.shape == .rectangle(size: [40, 20]))
        // A circle there takes the root mean square of the scales.
        guard case let .circle(radius, _) = scene.childNode(withName: "//squashed-circle")?.physicsBody?.shape else {
            Issue.record("Expected a circle")
            return
        }
        #expect(abs(radius - 10 * (2.125 as Float).squareRoot()) < 1e-4)
    }

    /// Where SpriteKit had each body after ten seconds of 1/60 second frames. SpriteKit keeps a
    /// skin of a point or two around bodies, which this engine doesn't, so resting bodies sit a
    /// little lower; the welded pair lands with a different bounce.
    static let spriteKitPositions: [(String, Vector2, Float)] = [
        ("pendulum", [121.10, 526.02], 3),
        ("weld-a", [266.48, 12.58], 12),
        ("weld-b", [296.45, 22.68], 12),
        ("spring", [400.00, 483.46], 3),
        ("slider", [505.73, 532.87], 3),
        ("rope", [683.75, 485.61], 3),
        ("scaled-circle", [100.00, 20.70], 3),
        ("squashed-box", [220.00, 12.49], 3),
        ("squashed-circle", [140.00, 15.53], 3),
        ("roller", [558.38, 129.22], 3),
        ("notched", [800.00, 22.62], 3),
    ]

    @MainActor @Test func movesBodiesAsSpriteKitDoes() throws {
        let scene = try load("sks")
        for _ in 1 ... 600 { scene.advance(by: .seconds(1.0 / 60)) }
        for (name, expected, tolerance) in Self.spriteKitPositions {
            let position = scene.convert(.zero, from: try #require(scene.childNode(withName: "//" + name)))
            let error = ((position - expected) * (position - expected)).sum().squareRoot()
            #expect(error <= tolerance, "\(name) is at \(position), \(error) points from SpriteKit's \(expected)")
        }
    }
}
