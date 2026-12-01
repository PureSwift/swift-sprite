import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveEffectTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresEffectNodes(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/effect-nodes." + format)))
        let scene = try #require(archive.makeNode() as? Scene)
        let group = try #require(scene.childNode(withName: "groupAlpha") as? EffectNode)
        #expect(group.shouldEnableEffects && group.blendMode == .alpha && group.alpha == 0.5 && group.children.count == 2)
        #expect((scene.childNode(withName: "groupAdd") as? EffectNode)?.blendMode == .add)
        #expect((scene.childNode(withName: "groupReplace") as? EffectNode)?.blendMode == .replace)
        #expect((scene.childNode(withName: "disabled") as? EffectNode)?.shouldEnableEffects == false)
        #expect(!(scene.childNode(withName: "plainAlpha") is EffectNode))
        #expect(scene.childNode(withName: "nested")?.children.last is EffectNode)
        // Every effect node that draws gets a layer: nine groups and the nested one.
        #expect(scene.makeFrame(viewportSize: [960, 640]).layers.count == 10)
    }
}
