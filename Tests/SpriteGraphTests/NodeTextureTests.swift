//
//  NodeTextureTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// The frames drawn into textures, against the sizes of SpriteKit's `SKView.texture(from:)`.
@MainActor @Suite struct NodeTextureTests {

    /// Records what it's asked to draw.
    final class Recorder: SpriteRenderBackend {
        var drawableSize: Vector2 { [100, 100] }
        var rendered: [(frame: SpriteFrame, size: Vector2, clearColor: Color)] = []
        func makeTexture(_ pixels: PixelBuffer, filtering: TextureFiltering) throws -> Texture {
            Texture(id: TextureID(rawValue: 1), textureSize: pixels.size)
        }
        func updateTexture(_ texture: Texture, with pixels: PixelBuffer) throws { }
        func destroyTexture(_ texture: Texture) { }
        func render(_ frame: SpriteFrame, clearColor: Color) throws { }
        func makeTexture(rendering frame: SpriteFrame, size: Vector2, clearColor: Color) throws -> Texture {
            rendered.append((frame, size, clearColor))
            return Texture(id: TextureID(rawValue: UInt32(rendered.count)), textureSize: size)
        }
    }

    private func sprite(_ size: Vector2, at position: Vector2 = .zero, color: Color = .red) -> Sprite {
        let sprite = Sprite(color: color, size: size)
        sprite.position = position
        return sprite
    }

    /// The bounds of a frame's vertices, in pixels.
    private func bounds(_ frame: SpriteFrame) -> Rect? {
        guard let first = frame.vertices.first?.position else { return nil }
        var low = first, high = first
        for vertex in frame.vertices {
            low = pointwiseMin(low, vertex.position)
            high = pointwiseMax(high, vertex.position)
        }
        return Rect(origin: low, size: high - low)
    }

    private func near(_ a: Rect?, _ b: Rect) -> Bool {
        guard let a else { return false }
        return abs(a.minX - b.minX) < 1e-3 && abs(a.minY - b.minY) < 1e-3 && abs(a.width - b.width) < 1e-3
            && abs(a.height - b.height) < 1e-3
    }

    @Test func texturesFrameTheAccumulatedFrame() throws {
        let backend = Recorder()
        let plain = sprite([20, 10], at: [50, 50])
        #expect(try backend.texture(from: plain)?.size == [20, 10])
        #expect(near(bounds(backend.rendered[0].frame), Rect(x: 0, y: 0, width: 20, height: 10)))
        #expect(backend.rendered[0].clearColor.alpha == 0)
        let turned = sprite([20, 10], at: [50, 50])
        turned.zRotation = .pi / 2
        turned.scale = [2, 2]
        #expect(try backend.texture(from: turned)?.size == [20, 40])
        #expect(near(bounds(backend.rendered[1].frame), Rect(x: 0, y: 0, width: 20, height: 40)))
        let parent = sprite([20, 10])
        parent.addChild(sprite([4, 4], at: [20, 0], color: .blue))
        #expect(try backend.texture(from: parent)?.size == [32, 10])
        // The child, drawn last, at the right edge, with rows counted from the top.
        let child = backend.rendered[2].frame.vertices.suffix(4).map(\.position)
        #expect(near(Rect(origin: pointwiseMin(pointwiseMin(child[0], child[1]), pointwiseMin(child[2], child[3])),
                          size: [4, 4]), Rect(x: 28, y: 3, width: 4, height: 4)))
        #expect(try backend.texture(from: sprite([20.5, 10.2]))?.size == [21, 11])
        #expect(near(bounds(backend.rendered[3].frame), Rect(x: 0, y: 0, width: 21, height: 11)))
    }

    @Test func cropsAreInTheParentsCoordinates() throws {
        let backend = Recorder()
        let parent = sprite([20, 10], at: [50, 50])
        parent.addChild(sprite([4, 4], at: [20, 0], color: .blue))
        #expect(try backend.texture(from: parent, crop: Rect(x: 50, y: 45, width: 30, height: 10))?.size == [30, 10])
        // The parent's right half and the child.
        #expect(near(bounds(backend.rendered[0].frame), Rect(x: -10, y: 0, width: 32, height: 10)))
        #expect(try backend.texture(from: parent, crop: Rect(x: 0, y: -5, width: 30, height: 10))?.size == [30, 10])
    }

    @Test func emptyHiddenAndTransparentNodes() throws {
        let backend = Recorder()
        #expect(try backend.texture(from: Node()) == nil)
        #expect(backend.rendered.isEmpty)
        let hidden = sprite([20, 10])
        hidden.isHidden = true
        #expect(try backend.texture(from: hidden)?.size == [20, 10])
        #expect(backend.rendered[0].frame.vertices.isEmpty)
        let faded = sprite([20, 10])
        faded.alpha = 0.5
        _ = try backend.texture(from: faded)
        #expect(backend.rendered[1].frame.vertices.allSatisfy { abs($0.color.alpha - 0.5) < 1e-6 })
    }

    @Test func scenesDrawTheirRectangleOverTheirBackground() throws {
        let backend = Recorder()
        let scene = Scene(size: [64, 32])
        scene.backgroundColor = .green
        scene.addChild(sprite([10, 10], at: [100, 16]))
        #expect(try backend.texture(from: scene)?.size == [64, 32])
        #expect(backend.rendered[0].clearColor == .green)
        let anchored = Scene(size: [64, 32])
        anchored.anchorPoint = [0.5, 0.5]
        anchored.addChild(sprite([10, 10]))
        #expect(try backend.texture(from: anchored)?.size == [64, 32])
        #expect(near(bounds(backend.rendered[1].frame), Rect(x: 27, y: 11, width: 10, height: 10)))
    }

    @Test func backendsWithoutTexturesThrow() {
        final class Plain: SpriteRenderBackend {
            var drawableSize: Vector2 { [1, 1] }
            func makeTexture(_ pixels: PixelBuffer, filtering: TextureFiltering) throws -> Texture {
                Texture(id: TextureID(rawValue: 1), textureSize: pixels.size)
            }
            func updateTexture(_ texture: Texture, with pixels: PixelBuffer) throws { }
            func destroyTexture(_ texture: Texture) { }
            func render(_ frame: SpriteFrame, clearColor: Color) throws { }
        }
        #expect(throws: RenderToTextureUnsupported.self) { try Plain().texture(from: Sprite(color: .red, size: [2, 2])) }
    }
}
