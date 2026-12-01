import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveVideoTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresVideoNodes(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/video-nodes." + format)))
        let scene = try #require(archive.makeNode() as? Scene)
        let intro = try #require(scene.childNode(withName: "intro") as? VideoNode)
        let panel = try #require(scene.childNode(withName: "panel") as? VideoNode)
        #expect(intro.fileName == "counter.mp4" && intro.position == [100, 200])
        #expect(!intro.isPlaying && intro.texture == nil)
        // Without a size, the node takes the video's once it has a frame.
        #expect(intro.size == .zero)
        #expect(panel.size == [20, 30] && panel.position == [300, 100])
        // SpriteKit reads an archived video node's anchor point as zero.
        #expect(intro.anchorPoint == .zero && panel.anchorPoint == .zero)
    }
}
