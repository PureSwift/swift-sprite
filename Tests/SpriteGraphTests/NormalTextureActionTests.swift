//
//  NormalTextureActionTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Normal texture actions, against values measured from SpriteKit.
@MainActor @Suite struct NormalTextureActionTests {

    private let texture = Texture(id: TextureID(rawValue: 301), textureSize: [12, 8])
    private let a = Texture(id: TextureID(rawValue: 302), textureSize: [20, 30])
    private let b = Texture(id: TextureID(rawValue: 303), textureSize: [40, 10])
    private let c = Texture(id: TextureID(rawValue: 304), textureSize: [6, 6])

    private func sprite(normal: Texture?) -> (Scene, Sprite) {
        let scene = Scene(size: [10, 10])
        let sprite = Sprite(texture: texture, size: [50, 50])
        sprite.normalTexture = normal
        scene.addChild(sprite)
        return (scene, sprite)
    }

    /// The sprite's texture, normal texture and size after each step, in milliseconds.
    private func play(_ action: Action, normal: Texture? = nil, steps: [Int]) -> [(TextureID?, TextureID?, Vector2)] {
        let (scene, sprite) = sprite(normal: normal ?? c)
        if normal == nil { sprite.normalTexture = nil }
        sprite.run(action)
        return steps.map { step in
            scene.advance(by: .milliseconds(step))
            return (sprite.texture?.id, sprite.normalTexture?.id, sprite.size)
        }
    }

    @Test func settingANormalTextureLeavesTheTexture() {
        let set = play(.setNormalTexture(a), normal: c, steps: [1])
        #expect(set[0].0 == texture.id && set[0].1 == a.id && set[0].2 == [50, 50])
        let resized = play(.setNormalTexture(a, resize: true), normal: c, steps: [1])
        #expect(resized[0].1 == a.id && resized[0].2 == [20, 30])
    }

    @Test func normalAnimationsPlayAsTextureAnimationsDo() {
        let frames = play(.animate(withNormalTextures: [a, b], timePerFrame: .milliseconds(300)), normal: c,
            steps: [100, 250, 300, 300])
        #expect(frames.map(\.1) == [a.id, b.id, b.id, b.id])
        #expect(frames.allSatisfy { $0.0 == texture.id && $0.2 == [50, 50] })
    }

    @Test func restoringPutsBackTheNormalTextureAndSize() {
        let frames = play(.animate(withNormalTextures: [a, b], timePerFrame: .milliseconds(300), resize: true, restore: true),
            normal: c, steps: [100, 250, 300])
        #expect(frames.map(\.1) == [a.id, b.id, c.id])
        #expect(frames.map(\.2) == [[20, 30], [40, 10], [50, 50]])
        let fromNone = play(.animate(withNormalTextures: [a, b], timePerFrame: .milliseconds(300), restore: true),
            steps: [100, 250, 300])
        #expect(fromNone.map(\.1) == [a.id, b.id, nil])
    }

    @Test func textureAnimationsRestoreTheSpritesSize() {
        let frames = play(.animate(with: [a, b], timePerFrame: .milliseconds(300), resize: true, restore: true),
            normal: c, steps: [100, 250, 300])
        #expect(frames.map(\.0) == [a.id, b.id, texture.id])
        #expect(frames.map(\.2) == [[20, 30], [40, 10], [50, 50]])
        #expect(frames.allSatisfy { $0.1 == c.id })
    }

    @Test func cancellingRestoresTheNormalTextureButNotTheSize() {
        let (scene, sprite) = sprite(normal: c)
        sprite.run(.animate(withNormalTextures: [a], timePerFrame: .seconds(1), resize: true, restore: true), withKey: "bumps")
        scene.advance(by: .milliseconds(100))
        #expect(sprite.normalTexture == a && sprite.size == [20, 30])
        sprite.removeAction(forKey: "bumps")
        #expect(sprite.normalTexture == c && sprite.size == [20, 30] && sprite.texture == texture)
    }

    @Test func reversedNormalAnimationsPlayBackwards() {
        let frames = play(Action.animate(withNormalTextures: [a, b, c], timePerFrame: .milliseconds(300)).reversed(),
            steps: [100, 250, 300, 300])
        #expect(frames.map(\.1) == [c.id, b.id, a.id, a.id])
        #expect(Action.setNormalTexture(a).reversed().description == "setNormalTexture")
        #expect(Action.animate(withNormalTextures: [a], timePerFrame: .seconds(1)).description == "animateNormals 1.0s")
    }
}
