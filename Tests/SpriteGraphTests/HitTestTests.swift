//
//  HitTestTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Routing a point to the node that takes input, in the order of `nodes(at:)`.
@MainActor @Suite struct HitTestTests {

    private func button(_ size: Vector2 = [20, 20], at position: Vector2 = .zero, z: Float = 0) -> Sprite {
        let sprite = Sprite(color: .red, size: size)
        sprite.position = position
        sprite.zPosition = z
        sprite.isUserInteractionEnabled = true
        return sprite
    }

    @Test func defaultsMatchSpriteKit() {
        // Measured with SKNode, SKSpriteNode and SKScene on macOS: false, false, true.
        #expect(Node().isUserInteractionEnabled == false)
        #expect(Sprite(color: .red, size: [1, 1]).isUserInteractionEnabled == false)
        #expect(Scene(size: [10, 10]).isUserInteractionEnabled == true)
    }

    @Test func findsTheTopmostByZ() {
        let scene = Scene(size: [100, 100])
        let low = button(at: [50, 50], z: 1), high = button(at: [50, 50], z: 2)
        scene.addChild(high)
        scene.addChild(low)
        #expect(scene.hitTest([50, 50]) === high)
    }

    @Test func laterSiblingWinsAtEqualZ() {
        let scene = Scene(size: [100, 100])
        let first = button(at: [50, 50]), second = button(at: [50, 50])
        scene.addChild(first)
        scene.addChild(second)
        #expect(scene.hitTest([50, 50]) === second)
    }

    @Test func passesOverNodesThatIgnoreInput() {
        let scene = Scene(size: [100, 100])
        let below = button(at: [50, 50])
        let cover = Sprite(color: .blue, size: [40, 40])
        cover.position = [50, 50]
        cover.zPosition = 5
        scene.addChild(below)
        scene.addChild(cover)
        #expect(scene.hitTest([50, 50]) === below)
    }

    @Test func fallsBackToTheSceneAndToNothing() {
        let scene = Scene(size: [100, 100])
        scene.addChild(button(at: [50, 50]))
        #expect(scene.hitTest([5, 90]) === scene)
        scene.isUserInteractionEnabled = false
        #expect(scene.hitTest([5, 90]) == nil)
    }

    @Test func skipsHiddenAndTransparentNodes() {
        let scene = Scene(size: [100, 100])
        let base = button(at: [50, 50])
        let hidden = button(at: [50, 50], z: 1)
        hidden.isHidden = true
        let clear = button(at: [50, 50], z: 2)
        clear.alpha = 0
        for node in [base, hidden, clear] { scene.addChild(node) }
        #expect(scene.hitTest([50, 50]) === base)
    }

    @Test func usesNodeFrames() {
        let scene = Scene(size: [100, 100])
        let node = button([20, 20], at: [50, 50])
        scene.addChild(node)
        #expect(scene.hitTest([60, 60]) === node, "edges count")
        #expect(scene.hitTest([61, 50]) === scene)
        node.xScale = 2
        #expect(scene.hitTest([69, 50]) === node)
    }

    @Test func childOfAnInteractiveParentWins() {
        let scene = Scene(size: [100, 100])
        let parent = button([60, 60], at: [50, 50])
        let child = button([10, 10])
        parent.addChild(child)
        scene.addChild(parent)
        #expect(scene.hitTest([50, 50]) === child)
        #expect(scene.hitTest([70, 70]) === parent)
    }

    @Test func viewPointsAreFlippedAndScaled() {
        let scene = Scene(size: [100, 100])
        scene.scaleMode = .fill
        let node = button([20, 20], at: [10, 10])
        scene.addChild(node)
        _ = scene.makeFrame(viewportSize: [200, 200])
        // The scene's (10, 10) is the viewport's (20, 180), Y down.
        #expect(scene.hitTest(atViewPoint: [20, 180]) === node)
        #expect(scene.hitTest(atViewPoint: [20, 20]) === scene)
    }
}
