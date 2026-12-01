import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveWarpTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresWarpedSprites(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Warp/warp." + format)))
        let scene = try #require(archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 1), textureSize: [64, 64])
        }) as? Scene)
        let bent = try #require(scene.childNode(withName: "bent") as? Sprite)
        let grid = try #require(bent.warpGeometry)
        #expect(grid.columns == 2 && grid.rows == 2 && bent.subdivisionLevels == 2)
        #expect(grid.destinationPositions[4] == [0.7, 0.6] && grid.sourcePositions[4] == [0.5, 0.5])
        let twisted = try #require(scene.childNode(withName: "twisted") as? Sprite)
        #expect(twisted.warpGeometry?.columns == 3 && twisted.subdivisionLevels == 0)
        #expect(try #require(scene.childNode(withName: "plain") as? Sprite).warpGeometry != nil)
        // The archived warp action bends the last sprite over a tenth of a second.
        let moving = try #require(scene.childNode(withName: "moving") as? Sprite)
        #expect(moving.action(forKey: "bend") != nil)
        #expect(moving.warpGeometry?.destinationPositions[4] == [0.5, 1])
        for _ in 0 ..< 7 { scene.advance(by: .seconds(1.0 / 60)) }
        #expect(moving.warpGeometry?.destinationPositions[4] == [0.5, 1.3])
        #expect(moving.warpGeometry?.destinationPositions[1] == [0.5, 0.4])
    }
}
