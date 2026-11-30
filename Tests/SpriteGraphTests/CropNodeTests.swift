//
//  CropNodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct CropNodeTests {

    /// Bounding extent of every vertex in the frame, as (minX, minY, maxX, maxY).
    private func extent(of frame: SpriteFrame) -> (Float, Float, Float, Float)? {
        guard let first = frame.vertices.first?.position else { return nil }
        var low = first, high = first
        for vertex in frame.vertices {
            low = pointwiseMin(low, vertex.position)
            high = pointwiseMax(high, vertex.position)
        }
        return (low.x, low.y, high.x, high.y)
    }

    private func makeScene(mask: Node?) -> Scene {
        let scene = Scene(size: [100, 100])
        let crop = CropNode()
        crop.position = [50, 50]
        crop.maskNode = mask
        crop.addChild(Sprite(color: .red, size: [80, 80]))
        scene.addChild(crop)
        return scene
    }

    @Test func withoutMaskDrawsEverything() throws {
        let frame = makeScene(mask: nil).makeFrame(viewportSize: [100, 100])
        let box = try #require(extent(of: frame))
        #expect(approx(Vector2(box.2 - box.0, box.3 - box.1), [80, 80]))
    }

    @Test func maskLimitsContentToItsGeometry() throws {
        let frame = makeScene(mask: Sprite(color: .white, size: [20, 40])).makeFrame(viewportSize: [100, 100])
        let box = try #require(extent(of: frame))
        #expect(approx(Vector2(box.2 - box.0, box.3 - box.1), [20, 40]))
    }

    @Test func maskIsPositionedInTheCropNodeSpace() throws {
        let mask = Sprite(color: .white, size: [20, 20])
        mask.position = [30, 0]
        let frame = makeScene(mask: mask).makeFrame(viewportSize: [100, 100])
        let box = try #require(extent(of: frame))
        // The sprite spans -40...40 locally; the mask covers 20...40.
        #expect(approx(Vector2(box.0, box.2), [70, 90]))
    }

    @Test func rotatedMaskClipsDiagonally() throws {
        let mask = Sprite(color: .white, size: [40, 40])
        mask.zRotation = .pi / 4
        let frame = makeScene(mask: mask).makeFrame(viewportSize: [100, 100])
        let box = try #require(extent(of: frame))
        let diagonal = 40 * 2.0.squareRoot()
        #expect(abs((box.2 - box.0) - Float(diagonal)) < 0.01)
    }

    @Test func maskOutsideContentDrawsNothing() {
        let mask = Sprite(color: .white, size: [10, 10])
        mask.position = [500, 500]
        let frame = makeScene(mask: mask).makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.isEmpty)
    }

    @Test func hiddenMaskDrawsNothing() {
        let mask = Sprite(color: .white, size: [50, 50])
        mask.isHidden = true
        #expect(makeScene(mask: mask).makeFrame(viewportSize: [100, 100]).vertices.isEmpty)
    }

    @Test func nestedCropsIntersect() throws {
        let scene = Scene(size: [100, 100])
        let outer = CropNode()
        outer.position = [50, 50]
        outer.maskNode = Sprite(color: .white, size: [40, 40])
        let inner = CropNode()
        let innerMask = Sprite(color: .white, size: [40, 40])
        innerMask.position = [20, 0]
        inner.maskNode = innerMask
        inner.addChild(Sprite(color: .red, size: [80, 80]))
        outer.addChild(inner)
        scene.addChild(outer)
        let box = try #require(extent(of: scene.makeFrame(viewportSize: [100, 100])))
        // Outer covers -20...20, inner covers 0...40: the overlap is 0...20.
        #expect(approx(Vector2(box.0, box.2), [50, 70]))
    }

    @Test func clippingDoesNotLeakToSiblings() throws {
        let scene = makeScene(mask: Sprite(color: .white, size: [10, 10]))
        let sibling = Sprite(color: .green, size: [60, 60])
        sibling.position = [50, 50]
        scene.addChild(sibling)
        let frame = scene.makeFrame(viewportSize: [100, 100])
        let box = try #require(extent(of: frame))
        #expect(approx(Vector2(box.2 - box.0, box.3 - box.1), [60, 60]))
    }

    @Test func clippingInterpolatesTextureCoordinates() throws {
        let texture = Texture(id: TextureID(rawValue: 1), textureSize: [80, 80])
        let scene = Scene(size: [100, 100])
        let crop = CropNode()
        crop.position = [50, 50]
        crop.maskNode = Sprite(color: .white, size: [40, 80])
        crop.addChild(Sprite(texture: texture))
        scene.addChild(crop)
        let frame = scene.makeFrame(viewportSize: [100, 100])
        let u = frame.vertices.map(\.texCoord.x)
        #expect(abs((u.min() ?? 0) - 0.25) < 0.001)
        #expect(abs((u.max() ?? 0) - 0.75) < 0.001)
    }
}
