import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveAudioTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresAudioNodes(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/audio-nodes." + format)))
        let scene = try #require(archive.makeNode() as? Scene)
        let music = try #require(scene.childNode(withName: "music") as? AudioNode)
        let chime = try #require(scene.childNode(withName: "chime") as? AudioNode)
        #expect(music.fileName == "beep" && music.autoplayLooped)
        #expect(chime.fileName == "beep.wav" && !chime.autoplayLooped && chime.position == [100, 0])
        #expect(music.state == .stopped && chime.state == .stopped)
    }
}
