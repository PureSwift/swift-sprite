import Foundation
import Testing
import SpriteCore
import SpriteGraph
import SpriteFormats

@Suite struct MissingResourceTests {

    @Test func missingImageLooksLikeSpriteKits() {
        let image = SpriteKitSceneArchive.missingImage
        #expect(image.width == 128 && image.height == 128)
        // Pixels sampled from SpriteKit's placeholder: a clear margin, a black frame, white
        // inside and a red cross through the middle.
        func rgba(_ x: Int, _ y: Int) -> [UInt8] { Array(image.pixels[(y * 128 + x) * 4 ..< (y * 128 + x) * 4 + 4]) }
        #expect(rgba(0, 0)[3] == 0 && rgba(127, 127)[3] == 0)
        #expect(rgba(2, 2) == [0, 0, 0, 255] && rgba(125, 64) == [0, 0, 0, 255])
        for point in [(5, 5), (20, 20), (10, 64), (64, 10), (64, 120)] {
            #expect(rgba(point.0, point.1) == [255, 255, 255, 255])
        }
        for point in [(64, 64), (30, 30), (97, 30), (30, 100), (97, 100)] {
            #expect(rgba(point.0, point.1) == [228, 32, 0, 255])
        }
    }

    @MainActor @Test func missingReferenceLeavesItsNodeEmpty() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/references.sks")))
        let scene = try archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 1), textureSize: [80, 40])
        }, referenceResolver: { _ in .missingReference })
        let reference = try #require(scene.children.first)
        let stand = try #require(reference.children.first)
        #expect(stand.children.isEmpty && stand.localBounds == nil)
    }
}
