import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveLightingTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresLightsAndLitSprites(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Lighting/lighting." + format)))
        var requested: [String] = []
        let scene = try #require(archive.makeNode(textureResolver: { reference in
            requested.append(reference.imageName)
            return Texture(id: TextureID(rawValue: UInt32(requested.count)), textureSize: [64, 64])
        }) as? Scene)
        let lamp = try #require(scene.childNode(withName: "lamp") as? LightNode)
        #expect(lamp.isEnabled && lamp.falloff == 1 && lamp.categoryBitMask == 1 && lamp.lightColor == .white)
        #expect(abs(lamp.ambientColor.red - 0.15) < 0.001)
        let red = try #require(scene.childNode(withName: "red") as? LightNode)
        #expect(red.falloff == 0 && red.categoryBitMask == 2 && abs(red.lightColor.green - 0.3) < 0.001)
        let ridges = try #require(scene.childNode(withName: "ridges") as? Sprite)
        #expect(ridges.lightingBitMask == 2 && ridges.normalTexture != nil)
        #expect((scene.childNode(withName: "white") as? Sprite)?.normalTexture == nil)
        #expect((scene.childNode(withName: "unlit") as? Sprite)?.lightingBitMask == 0)
        #expect(Set(requested) == ["white", "orange", "ridges"])
        // Each lit sprite draws with the lights in its categories.
        let frame = scene.makeFrame(viewportSize: [960, 640])
        let counts = frame.batches.compactMap { batch -> Int? in
            if case let .lit(lighting) = batch.shader { lighting.lights.count } else { nil }
        }
        #expect(counts.sorted() == [1, 1, 2, 2])
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func lightsSpritesInsideEffectNodes(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Lighting/lit-effects." + format)))
        let scene = try #require(archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 1), textureSize: [64, 64])
        }) as? Scene)
        #expect(scene.children.compactMap { $0 as? EffectNode }.map(\.name) == ["single", "widened", "moved"])
        let frame = scene.makeFrame(viewportSize: [960, 640])
        func lit(_ frame: SpriteFrame) -> [Lighting] {
            frame.batches.compactMap { if case let .lit(lighting) = $0.shader { lighting } else { nil } }
        }
        // One lit sprite on screen and one in each effect node's image, all reached by both lights.
        #expect(lit(frame).map(\.lights.count) == [2])
        #expect(frame.layers.map { lit($0.frame).count } == [1, 1, 1])
        #expect(lit(frame.layers[2].frame).first?.normalTexture != nil)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresShadows(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Lighting/shadows." + format)))
        #expect(!archive.diagnostics.contains { $0.contains("shadow") })
        let scene = try #require(archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 1), textureSize: [64, 64])
        }) as? Scene)
        let lamp = try #require(scene.childNode(withName: "lamp") as? LightNode)
        #expect(lamp.shadowColor == Color(red: 0, green: 0, blue: 0, alpha: 0.5))
        let red = try #require(scene.childNode(withName: "red") as? LightNode)
        #expect(abs(red.shadowColor.red - 0.8) < 0.001 && red.shadowColor.green == 0 && abs(red.shadowColor.alpha - 0.6) < 0.001)
        func casts(_ name: String) -> UInt32? { (scene.childNode(withName: name) as? Sprite)?.shadowCastBitMask }
        #expect(casts("block") == 1 && casts("corner") == 3 && casts("post") == 2 && casts("ground") == 0)
        // Each light draws its casters into a layer and shades the frame once.
        let frame = scene.makeFrame(viewportSize: [960, 640])
        let shadows = frame.batches.filter { if case .shadow = $0.shader { true } else { false } }
        #expect(shadows.count == 2 && frame.layers.count == 2)
    }
}
