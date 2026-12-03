//
//  NodeTextureRenderingTests.swift
//  SpriteSDLTests
//

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteSDL

/// Nodes drawn into textures by SDL's software renderer, against the pixels of SpriteKit's
/// `SKView.texture(from:)`.
@MainActor @Suite(.serialized) struct NodeTextureRenderingTests {

    private static func backend() throws -> SDLRenderBackend {
        setenv("SDL_VIDEODRIVER", "dummy", 1)
        setenv("SDL_RENDER_DRIVER", "software", 1)
        return SDLRenderBackend(window: try SDLWindow(title: "Textures", width: 64, height: 64, vsync: false,
                                                      hidden: true))
    }

    private func sprite(_ size: Vector2, at position: Vector2 = .zero, color: Color = .red) -> Sprite {
        let sprite = Sprite(color: color, size: size)
        sprite.position = position
        return sprite
    }

    struct Missing: Error { }

    /// The pixels a node draws into a texture.
    private func render(_ backend: SDLRenderBackend, _ node: Node, crop: Rect? = nil) throws -> PixelBuffer {
        guard let texture = try backend.texture(from: node, crop: crop), let pixels = backend.pixels(of: texture) else {
            throw Missing()
        }
        return pixels
    }

    /// A pixel, from the top-left, as RGBA bytes.
    private func pixel(_ pixels: PixelBuffer, _ x: Int, _ y: Int) -> [UInt8] {
        let offset = (y * pixels.width + x) * 4
        return Array(pixels.pixels[offset ..< offset + 4])
    }

    @Test func nodesDrawIntoTextures() throws {
        let backend = try Self.backend()
        let red: [UInt8] = [255, 0, 0, 255], blue: [UInt8] = [0, 0, 255, 255], clear: [UInt8] = [0, 0, 0, 0]

        let plainPixels = try render(backend, sprite([20, 10], at: [50, 50]))
        #expect(plainPixels.size == [20, 10])
        #expect(pixel(plainPixels, 0, 0) == red && pixel(plainPixels, 19, 9) == red)

        let parent = sprite([20, 10])
        parent.addChild(sprite([4, 4], at: [20, 0], color: .blue))
        let both = try render(backend, parent)
        #expect(both.size == [32, 10])
        #expect(pixel(both, 0, 0) == red && pixel(both, 30, 5) == blue && pixel(both, 31, 9) == clear)
        #expect(pixel(both, 25, 5) == clear)

        let faded = sprite([20, 10])
        faded.alpha = 0.5
        let fadedPixels = try render(backend, faded)
        let fadedPixel = pixel(fadedPixels, 10, 5)
        #expect(fadedPixel[0] == 255 && fadedPixel[1] == 0 && abs(Int(fadedPixel[3]) - 128) <= 1)

        let hidden = sprite([20, 10])
        hidden.isHidden = true
        let hiddenPixels = try render(backend, hidden)
        #expect(pixel(hiddenPixels, 10, 5) == clear)
    }

    @Test func cropsAndScenes() throws {
        let backend = try Self.backend()
        let parent = sprite([20, 10], at: [50, 50])
        parent.zRotation = .pi / 2
        parent.addChild(sprite([4, 4], at: [20, 0], color: .blue))
        let cropped = try render(backend, parent, crop: Rect(x: 45, y: 50, width: 10, height: 30))
        #expect(cropped.size == [10, 30])
        // The bar's top half at the bottom, the child above it, and clear between.
        #expect(pixel(cropped, 9, 29) == [255, 0, 0, 255] && pixel(cropped, 0, 0) == [0, 0, 0, 0])
        #expect(pixel(cropped, 5, 10) == [0, 0, 255, 255] && pixel(cropped, 5, 15) == [0, 0, 0, 0])

        let scene = Scene(size: [64, 32])
        scene.anchorPoint = [0.5, 0.5]
        scene.backgroundColor = .green
        scene.addChild(sprite([10, 10]))
        let scenePixels = try render(backend, scene)
        #expect(scenePixels.size == [64, 32])
        #expect(pixel(scenePixels, 0, 0) == [0, 255, 0, 255] && pixel(scenePixels, 32, 16) == [255, 0, 0, 255])
    }
}
