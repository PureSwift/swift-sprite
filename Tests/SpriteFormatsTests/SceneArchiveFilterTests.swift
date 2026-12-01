import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveFilterTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresEffectNodeFilters(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Filters/filters." + format)))
        let scene = try #require(archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 1), textureSize: [32, 32])
        }) as? Scene)
        func filter(_ name: String) throws -> EffectFilter? {
            try #require(scene.childNode(withName: name) as? EffectNode).filter
        }
        #expect(try filter("blur") == .gaussianBlur(radius: 6))
        #expect(try filter("wide-blur") == .gaussianBlur(radius: 20))
        guard case let .colorControls(saturation, brightness, contrast) = try filter("controls") else {
            Issue.record("Expected color controls")
            return
        }
        #expect(abs(saturation - 0.3) < 1e-6 && abs(brightness - 0.1) < 1e-6 && abs(contrast - 1.3) < 1e-6)
        #expect(try filter("invert") == .colorInvert)
        #expect(try filter("exposure") == .exposureAdjust(ev: 0.7))
        #expect(try filter("gamma") == .gammaAdjust(power: 1.8))
        guard case let .colorMatrix(red, green, blue, alpha, bias) = try filter("matrix") else {
            Issue.record("Expected a color matrix")
            return
        }
        #expect(red == [0.2, 0.8, 0, 0] && green == [0, 0.5, 0.5, 0] && blue == [0, 0, 1, 0] && alpha == [0, 0, 0, 1])
        #expect(bias == [0.1, 0, 0.05, 0])
    }
}
