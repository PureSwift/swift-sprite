//
//  LightNodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Distances scale with the render target's shorter side, as measured from SpriteKit.
@MainActor @Suite struct LightNodeTests {

    func makeScene() -> (Scene, Sprite) {
        let scene = Scene(size: [960, 640])
        scene.anchorPoint = .zero
        let sprite = Sprite(texture: Texture(id: TextureID(rawValue: 1), textureSize: [64, 64]), size: [200, 100])
        sprite.position = [480, 320]
        scene.addChild(sprite)
        return (scene, sprite)
    }

    func lighting(_ frame: SpriteFrame) -> Lighting? {
        frame.batches.compactMap { if case let .lit(lighting) = $0.shader { lighting } else { nil } }.first
    }

    @Test func spritesDrawUnlitUntilALightReachesThem() {
        let (scene, sprite) = makeScene()
        #expect(lighting(scene.makeFrame(viewportSize: [960, 640])) == nil)
        sprite.lightingBitMask = 1
        // No light, a light in another category, or a disabled one: still unlit, as in SpriteKit.
        #expect(lighting(scene.makeFrame(viewportSize: [960, 640])) == nil)
        let light = LightNode()
        light.categoryBitMask = 2
        scene.addChild(light)
        #expect(lighting(scene.makeFrame(viewportSize: [960, 640])) == nil)
        light.categoryBitMask = 3
        light.isEnabled = false
        #expect(lighting(scene.makeFrame(viewportSize: [960, 640])) == nil)
        light.isEnabled = true
        #expect(lighting(scene.makeFrame(viewportSize: [960, 640]))?.lights.count == 1)
    }

    @Test func lightsArePlacedInRenderTargetPixels() throws {
        let (scene, sprite) = makeScene()
        sprite.lightingBitMask = 1
        sprite.zRotation = 0.5
        let normal = Texture(id: TextureID(rawValue: 2), textureSize: [32, 32])
        sprite.normalTexture = normal
        let parent = Node()
        parent.position = [100, 100]
        parent.scale = [2, 2]
        let light = LightNode()
        light.position = [50, 100]
        light.falloff = 2
        light.lightColor = .red
        light.ambientColor = Color(red: 0.1, green: 0.2, blue: 0.3, alpha: 1)
        parent.addChild(light)
        let fill = LightNode()
        fill.falloff = 0
        fill.ambientColor = Color(red: 0.1, green: 0.1, blue: 0.1, alpha: 1)
        scene.addChild(parent)
        scene.addChild(fill)

        let lit = try #require(lighting(scene.makeFrame(viewportSize: [960, 640])))
        // The light is at (200, 300) in the scene: 340 pixels down from the top of the target.
        #expect(lit.lights.count == 2 && lit.lights[0].position == [200, 340] && lit.lights[0].color == .red)
        #expect(abs(lit.lights[0].falloffRadius! - 0.495 * 640 / 2) < 0.001 && lit.lights[1].falloffRadius == nil)
        #expect(abs(lit.height - 0.255 * 640) < 0.001)
        #expect(abs(lit.ambient.red - 0.2) < 0.0001 && abs(lit.ambient.blue - 0.4) < 0.0001)
        #expect(abs(lit.rotation - 0.5) < 0.0001 && lit.normalTexture == normal && lit.textureRect == .unit)

        // Twice the target, twice the distances: lighting follows the target, not the scene.
        let larger = try #require(lighting(scene.makeFrame(viewportSize: [1920, 1280])))
        #expect(larger.lights[0].position == [400, 680] && abs(larger.height - 2 * lit.height) < 0.001)
    }

    func litBatches(_ frame: SpriteFrame) -> [Lighting] {
        frame.batches.compactMap { if case let .lit(lighting) = $0.shader { lighting } else { nil } }
    }

    /// A scene with a lit sprite on screen and one in an effect node, of the given size, centered
    /// at (200, 100), and a light in the middle of the screen.
    func effectScene(innerSize: Vector2) -> (Scene, EffectNode) {
        let (scene, sprite) = makeScene()
        sprite.lightingBitMask = 1
        let effect = EffectNode()
        let inner = Sprite(texture: Texture(id: TextureID(rawValue: 1), textureSize: [64, 64]), size: innerSize)
        inner.position = [200, 100]
        inner.lightingBitMask = 1
        effect.addChild(inner)
        scene.addChild(effect)
        let light = LightNode()
        light.position = [480, 320]
        light.falloff = 2
        scene.addChild(light)
        return (scene, effect)
    }

    @Test func effectNodesLightTheirChildrenInTheirImage() throws {
        let (scene, _) = effectScene(innerSize: [300, 200])
        let frame = scene.makeFrame(viewportSize: [960, 640])
        let screen = try #require(litBatches(frame).first)
        #expect(screen.lights[0].position == [480, 320] && screen.distanceScale == .one)
        // The image covers pixels 50...350 across and 440...640 down; the light keeps its place
        // as a fraction of the screen, and heights and falloff follow the image's shorter side.
        let image = try #require(frame.layers.first.flatMap { litBatches($0.frame).first })
        #expect(image.lights[0].position == [200, 540])
        #expect(abs(image.height - 0.255 * 200) < 0.001)
        #expect(abs(image.lights[0].falloffRadius! - 0.495 * 200 / 2) < 0.001)
        // The image has the screen's shape, so distances aren't stretched.
        #expect(image.distanceScale == .one)
    }

    @Test func theLastEffectNodesShapeStretchesLightDistances() throws {
        let (scene, effect) = effectScene(innerSize: [200, 200])
        var frame = scene.makeFrame(viewportSize: [960, 640])
        // Measured by a square image, a pixel across the wider screen counts two thirds.
        let screen = try #require(litBatches(frame).first)
        #expect(abs(screen.distanceScale.x - 2.0 / 3) < 0.0001 && screen.distanceScale.y == 1)
        #expect(frame.layers.first.flatMap { litBatches($0.frame).first }?.distanceScale == .one)

        // A tall effect node after it, even with nothing lit, stretches distances down instead.
        let tall = EffectNode()
        tall.addChild(Sprite(color: .black, size: [10, 40]))
        scene.addChild(tall)
        frame = scene.makeFrame(viewportSize: [960, 640])
        let stretched = try #require(litBatches(frame).first)
        #expect(abs(stretched.distanceScale.x - 2.0 / 3) < 0.0001 && abs(stretched.distanceScale.y - 4) < 0.0001)
        let inner = try #require(frame.layers.first.flatMap { litBatches($0.frame).first })
        #expect(inner.distanceScale == Vector2(1, 4))

        // Hidden effect nodes don't count; a nested one counts after its parent.
        tall.isHidden = true
        #expect(litBatches(scene.makeFrame(viewportSize: [960, 640])).first?.distanceScale == Vector2(2.0 / 3, 1))
        tall.isHidden = false
        tall.removeFromParent()
        effect.addChild(tall)
        frame = scene.makeFrame(viewportSize: [960, 640])
        #expect(litBatches(frame).first.map { abs($0.distanceScale.y - 4) < 0.0001 } == true)
    }
}
