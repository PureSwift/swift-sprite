import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveConstraintTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func appliesArchivedConstraintsLikeSpriteKit(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/constraints." + format)))
        let scene = try #require(archive.makeNode() as? Scene)
        let target = try #require(scene.childNode(withName: "target"))
        let reference = try #require(scene.childNode(withName: "reference"))
        let distance = try #require(scene.childNode(withName: "distance"))
        guard case let .distance(range, .pointInNode(point, node)) = try #require(distance.constraints.first).kind else {
            Issue.record("Expected a distance constraint to a node")
            return
        }
        #expect(range == ConstraintRange(upperLimit: 50) && point == .zero && node === target)
        #expect(scene.childNode(withName: "referencePosition")?.constraints.first?.referenceNode === reference)
        #expect(scene.childNode(withName: "disabled")?.constraints.first?.isEnabled == false)

        scene.advance(by: .seconds(1.0 / 60))
        // Positions and rotations SpriteKit gave the same archive after one frame.
        let expected: [(String, Vector2, Float)] = [
            ("position", [100, 0], 0), ("referencePosition", [50, 60], 0), ("distance", [60, 10], 0),
            ("distancePoint", [95, 0], 0), ("distanceInNode", [-15.777, -7.889], 0), ("orient", [0, 0], 1.2854),
            ("orientPoint", [0, 0], 3.3916), ("rotation", [0, 0], 0.5), ("disabled", [30, 0], 0),
        ]
        for (name, position, rotation) in expected {
            let node = try #require(scene.childNode(withName: name))
            #expect(abs(node.position.x - position.x) < 0.001 && abs(node.position.y - position.y) < 0.001, "\(name)")
            #expect(abs(node.zRotation - rotation) < 0.0001, "\(name)")
        }
    }
}
