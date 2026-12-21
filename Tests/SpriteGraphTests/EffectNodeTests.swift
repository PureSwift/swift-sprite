//
//  EffectNodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct EffectNodeTests {

    func square(_ color: Color, at position: Vector2) -> Sprite {
        let sprite = Sprite(color: color, size: [60, 40])
        sprite.position = position
        return sprite
    }

    func makeScene() -> (Scene, EffectNode) {
        let scene = Scene(size: [200, 100])
        scene.anchorPoint = .zero
        let effect = EffectNode()
        effect.position = [100, 50]
        effect.alpha = 0.5
        effect.addChild(square(.red, at: [-15, 0]))
        effect.addChild(square(Color(red: 0, green: 0, blue: 1, alpha: 0.5), at: [15, 0]))
        scene.addChild(effect)
        return (scene, effect)
    }

    @Test func childrenDrawIntoALayerShownWithTheGroupsAlpha() throws {
        let (scene, effect) = makeScene()
        effect.blendMode = .add
        let frame = scene.makeFrame(viewportSize: [200, 100])
        #expect(frame.layers.count == 1)
        // The children draw at full group opacity in the layer, keeping their own alpha.
        let layer = try #require(frame.layers.first).frame
        #expect(layer.vertices.count == 8 && layer.vertices.map(\.color.alpha).max() == 1)
        #expect(layer.vertices.contains { $0.color.alpha == 0.5 })
        // The main frame shows the layer once, over the children's pixels, premultiplied.
        let composite = try #require(frame.batches.first)
        #expect(frame.batches.count == 1 && composite.texture == .layer(0) && composite.blendMode == .add)
        let corners = frame.vertices
        #expect(corners.allSatisfy { $0.color == Color(red: 0.5, green: 0.5, blue: 0.5, alpha: 0.5) })
        let xs = corners.map(\.position.x), ys = corners.map(\.position.y)
        #expect(xs.min() == 55 && xs.max() == 145 && ys.min() == 30 && ys.max() == 70)
        func near(_ a: Float?, _ b: Float) -> Bool { a.map { abs($0 - b) < 1e-5 } ?? false }
        let us = corners.map(\.texCoord.x), vs = corners.map(\.texCoord.y)
        #expect(near(us.min(), 55.0 / 200) && near(us.max(), 145.0 / 200) && near(vs.min(), 0.3) && near(vs.max(), 0.7))
        // Pixel y runs down: the bottom-left corner on screen samples the bottom of the layer.
        let bottomLeft = try #require(corners.first { $0.position == [55, 70] })
        #expect(near(bottomLeft.texCoord.x, 55.0 / 200) && near(bottomLeft.texCoord.y, 0.7))
    }

    @Test func theFilterIsCenteredByDefaultAndDrawsTheSameEitherWay() throws {
        let (scene, effect) = makeScene()
        effect.filter = .gaussianBlur(radius: 4)
        #expect(effect.shouldCenterFilter)
        let centered = scene.makeFrame(viewportSize: [200, 100])
        effect.shouldCenterFilter = false
        let uncentered = scene.makeFrame(viewportSize: [200, 100])
        #expect(!effect.shouldCenterFilter)
        #expect(centered.vertices == uncentered.vertices && centered.batches == uncentered.batches)
    }

    @Test func disabledOrEmptyEffectsAddNoLayer() {
        let (scene, effect) = makeScene()
        effect.shouldEnableEffects = false
        var frame = scene.makeFrame(viewportSize: [200, 100])
        #expect(frame.layers.isEmpty && frame.vertices.count == 8)
        // Children then carry the node's alpha themselves.
        #expect(frame.vertices.map(\.color.alpha).max() == 0.5)
        effect.shouldEnableEffects = true
        effect.removeAllChildren()
        frame = scene.makeFrame(viewportSize: [200, 100])
        #expect(frame.layers.isEmpty && frame.batches.isEmpty)
    }

    @Test func nestedEffectsDrawInnerLayersFirst() throws {
        let (scene, outer) = makeScene()
        let inner = EffectNode()
        inner.addChild(square(.white, at: [0, -20]))
        outer.addChild(inner)
        let frame = scene.makeFrame(viewportSize: [200, 100])
        #expect(frame.layers.count == 2)
        // The outer layer shows the inner one; the main frame shows only the outer one.
        #expect(try #require(frame.layers.last).frame.batches.contains { $0.texture == .layer(0) })
        #expect(frame.batches.map(\.texture) == [.layer(1)])
        // Layers start over each frame.
        #expect(scene.makeFrame(viewportSize: [200, 100]).layers.count == 2)
    }
}
