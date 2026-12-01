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

    @Test func reportsThatShadowsAreNotDrawn() throws {
        let fixture = try Data(contentsOf: Fixtures.url("Lighting/lighting.sks"))
        var plist = try #require(try PropertyListSerialization.propertyList(from: fixture, format: nil) as? [String: Any])
        var objects = try #require(plist["$objects"] as? [Any])
        let index = try #require(objects.firstIndex { ($0 as? [String: Any])?["_lightingBitMask"] as? Int == 2 })
        var sprite = try #require(objects[index] as? [String: Any])
        sprite["_shadowCastBitMask"] = 1
        objects[index] = sprite
        plist["$objects"] = objects
        let shadowed = try SpriteKitSceneArchive.decode(PropertyListSerialization.data(fromPropertyList: plist,
            format: .binary, options: 0))
        #expect(shadowed.diagnostics.contains { $0.hasSuffix("shadows are not drawn.") })
    }
}
