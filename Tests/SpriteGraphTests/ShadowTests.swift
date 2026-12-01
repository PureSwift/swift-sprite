//
//  ShadowTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Shadows shade what is at a z position of 0 or below, wherever the casters are, as in SpriteKit.
@MainActor @Suite struct ShadowTests {

    func shadows(_ frame: SpriteFrame) -> [(index: Int, casting: ShadowCasting)] {
        frame.batches.enumerated().compactMap { index, batch in
            if case let .shadow(casting) = batch.shader { (index, casting) } else { nil }
        }
    }

    func makeScene() -> (Scene, Sprite, LightNode) {
        let scene = Scene(size: [960, 640])
        scene.anchorPoint = .zero
        let ground = Sprite(color: .white, size: [960, 640])
        ground.position = [480, 320]
        ground.zPosition = -1
        scene.addChild(ground)
        let caster = Sprite(texture: Texture(id: TextureID(rawValue: 1), textureSize: [16, 16]), size: [40, 20])
        caster.position = [200, 100]
        caster.zPosition = 3
        caster.shadowCastBitMask = 1
        scene.addChild(caster)
        let light = LightNode()
        light.position = [100, 300]
        light.shadowColor = Color(red: 0.2, green: 0, blue: 0, alpha: 0.7)
        scene.addChild(light)
        return (scene, caster, light)
    }

    @Test func lightsShadeWhatTheirCastersHide() throws {
        let (scene, _, _) = makeScene()
        let frame = scene.makeFrame(viewportSize: [960, 640])
        let found = shadows(frame)
        let shadow = try #require(found.first)
        #expect(found.count == 1)
        // In render target pixels: the light 340 down, the caster over 180...220 across and 530...550 down.
        #expect(shadow.casting.lightPosition == [100, 340])
        #expect(shadow.casting.color == Color(red: 0.2, green: 0, blue: 0, alpha: 0.7))
        #expect(shadow.casting.casterBounds == Rect(x: 180, y: 530, width: 40, height: 20))
        // The casters are drawn opaque into the layer the shadow reads, which covers the target.
        let batch = frame.batches[shadow.index]
        let layer = try #require(batch.texture.layerIndex)
        #expect(frame.layers[layer].frame.batches.count == 1 && frame.layers[layer].frame.vertices.allSatisfy { $0.color == .white })
        #expect(frame.indices[batch.indexRange].map { frame.vertices[Int($0)].position }.contains([960, 640]))
    }

    @Test func shadowsDrawAfterWhatIsAtZeroOrBelow() throws {
        let (scene, _, _) = makeScene()
        let flat = Sprite(texture: Texture(id: TextureID(rawValue: 7), textureSize: [8, 8]))
        flat.zPosition = 0
        let raised = Sprite(texture: Texture(id: TextureID(rawValue: 8), textureSize: [8, 8]))
        raised.zPosition = 0.5
        scene.addChild(raised)
        scene.addChild(flat)
        let frame = scene.makeFrame(viewportSize: [960, 640])
        let shadow = try #require(shadows(frame).first)
        func batchIndex(of texture: UInt32) -> Int? {
            frame.batches.firstIndex { $0.texture == TextureID(rawValue: texture) }
        }
        // The ground and the sprite at 0 are shaded; the raised sprite and the caster are not.
        #expect(try #require(batchIndex(of: 7)) < shadow.index)
        #expect(try #require(batchIndex(of: 8)) > shadow.index && batchIndex(of: 1)! > shadow.index)
    }

    @Test func onlyMatchingVisibleCastersOutsideEffectNodesCast() {
        let (scene, caster, light) = makeScene()
        light.categoryBitMask = 2
        #expect(shadows(scene.makeFrame(viewportSize: [960, 640])).isEmpty)
        light.categoryBitMask = 3
        light.shadowColor.alpha = 0
        #expect(shadows(scene.makeFrame(viewportSize: [960, 640])).isEmpty)
        light.shadowColor.alpha = 0.5
        caster.isHidden = true
        #expect(shadows(scene.makeFrame(viewportSize: [960, 640])).isEmpty)
        caster.isHidden = false
        light.isEnabled = false
        #expect(shadows(scene.makeFrame(viewportSize: [960, 640])).isEmpty)
        light.isEnabled = true
        let effect = EffectNode()
        caster.removeFromParent()
        effect.addChild(caster)
        scene.addChild(effect)
        #expect(shadows(scene.makeFrame(viewportSize: [960, 640])).isEmpty)
    }
}
