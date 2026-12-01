import Foundation
import Testing
import SpriteCore
import SpriteGraph
import SpritePhysics
@testable import SpriteFormats

@Suite struct SceneArchiveFieldTests {

    @MainActor func load(_ format: String) throws -> Scene {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/fields." + format)))
        return try #require(archive.makeNode() as? Scene)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresFieldNodes(format: String) throws {
        let scene = try load(format)
        let linear = try #require(scene.childNode(withName: "linear") as? FieldNode)
        guard case let .linearGravity(vector) = linear.kind else { Issue.record("Expected linear gravity"); return }
        #expect(vector == [0.5, -1])
        #expect(linear.strength == 2 && linear.falloff == 0 && linear.categoryBitMask.rawValue == 1)
        #expect(linear.region == .rectangle(size: [400, 300]))
        #expect(abs(linear.zRotation - 0.5) < 1e-6)
        let radial = try #require(scene.childNode(withName: "radial") as? FieldNode)
        #expect(radial.falloff == 1 && radial.minimumRadius == 20)
        let spring = try #require(scene.childNode(withName: "spring") as? FieldNode)
        #expect(spring.falloff == -1 && spring.strength == 0.5)
        let velocity = try #require(scene.childNode(withName: "velocity") as? FieldNode)
        #expect(velocity.region == .circle(radius: 80))
        #expect(try #require(scene.childNode(withName: "exclusive") as? FieldNode).isExclusive)
        let noise = try #require(scene.childNode(withName: "noise") as? FieldNode)
        guard case let .noise(smoothness, animationSpeed) = noise.kind else { Issue.record("Expected noise"); return }
        #expect(abs(smoothness - 0.4) < 1e-6 && animationSpeed == 2)
        guard case let .path(ellipse) = noise.region else { Issue.record("Expected a path region"); return }
        #expect(noise.region.contains([35, 0]) && !noise.region.contains([0, 25]) && !ellipse.isEmpty)
        let turbulence = try #require(scene.childNode(withName: "turbulence") as? FieldNode)
        #expect(!turbulence.isEnabled)
        #expect(turbulence.region == .inverse(.difference(.circle(radius: 30), .rectangle(size: [10, 10]))))
        let electricBody = try #require(scene.childNode(withName: "electric-body")?.physicsBody)
        #expect(electricBody.charge == 2 && electricBody.fieldBitMask.rawValue == 8)
    }

    /// Where SpriteKit had each body after a second of 1/60 second frames, and how far this
    /// engine may differ: spring and magnetic fields swing their bodies around, where the
    /// engines' different integrators drift apart most.
    static let spriteKitPositions: [(String, Vector2, Float)] = [
        ("linear-body", [288.880, 723.523], 1.5),
        ("radial-body", [565.699, 800.000], 1.5),
        ("spring-body", [898.157, 819.263], 7),
        ("electric-body", [281.448, 500.000], 1.5),
        ("vortex-body", [553.766, 547.529], 1.5),
        ("drag-body", [882.564, 477.522], 1.5),
        ("magnetic-body", [367.334, 143.318], 7),
        ("velocity-body", [555.000, 230.000], 0.1),
        ("exclusive-body", [850.822, 144.906], 1.5),
    ]

    @MainActor @Test func movesBodiesAsSpriteKitDoes() throws {
        let scene = try load("sks")
        for _ in 1 ... 60 { scene.advance(by: .seconds(1.0 / 60)) }
        for (name, expected, tolerance) in Self.spriteKitPositions {
            let position = try #require(scene.childNode(withName: name)).position
            let error = ((position - expected) * (position - expected)).sum().squareRoot()
            #expect(error <= tolerance, "\(name) is at \(position), \(error) points from SpriteKit's \(expected)")
        }
    }
}
