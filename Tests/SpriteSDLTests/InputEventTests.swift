import Testing
import SpriteCore
import SDL3Swift
@testable import SpriteSDL

@Suite struct InputEventTests {
    @Test func screenTexturePremultiplicationPreservesTransparency() {
        let pixels = PixelBuffer(width: 3, height: 1,
            pixels: [255, 128, 64, 0, 255, 128, 64, 128, 255, 128, 64, 255])
        let result = SDLRenderBackend.premultiplied(pixels)
        #expect(result.pixels == [0, 0, 0, 0, 128, 64, 32, 128, 255, 128, 64, 255])
        #expect(result.size == pixels.size)
        #expect(pixels.pixels[0] == 255)
    }

    @Test func screenChannelTexturesInvertOneChannel() {
        // Opaque (200, 100, 50), half-transparent white, and clear.
        let pixels = PixelBuffer(width: 3, height: 1,
            pixels: [200, 100, 50, 255, 255, 255, 255, 128, 10, 20, 30, 0])
        #expect(SDLRenderBackend.screenChannel(0, of: pixels).pixels ==
            [55, 255, 255, 255, 0, 128, 128, 128, 0, 0, 0, 0])
        #expect(SDLRenderBackend.screenChannel(1, of: pixels).pixels ==
            [255, 155, 255, 255, 128, 0, 128, 128, 0, 0, 0, 0])
        #expect(SDLRenderBackend.screenChannel(2, of: pixels).pixels ==
            [255, 255, 205, 255, 128, 128, 0, 128, 0, 0, 0, 0])
    }

    @Test func shadowUniformsMatchTheShadersLayout() {
        let shadow = ShadowCasting(lightPosition: [10, 20], color: Color(red: 0.5, green: 0, blue: 0, alpha: 0.25),
            casterBounds: Rect(x: 1, y: 2, width: 3, height: 4))
        // Light and target size, color, caster bounds as minimum and maximum.
        #expect(ShadowShader.uniforms(for: shadow, size: [960, 640]) == [10, 20, 960, 640, 0.5, 0, 0, 0.25, 1, 2, 4, 6])
    }

    @Test func litSpriteUniformsMatchTheShadersLayout() {
        let normal = Texture(id: TextureID(rawValue: 2), textureSize: [64, 64], region: Rect(x: 32, y: 0, width: 32, height: 64))
        let lighting = Lighting(ambient: Color(red: 0.1, green: 0.2, blue: 0.3, alpha: 1),
            lights: [Lighting.Light(position: [10, 20], color: .red, falloffRadius: 50),
                     Lighting.Light(position: [30, 40], color: .white)],
            height: 163, normalTexture: normal, textureRect: Rect(x: 0, y: 0, width: 0.5, height: 1), rotation: .pi / 2)
        let values = LitSpriteShader.uniforms(for: lighting)
        // ambient and height, 8 lights of two vectors, normal mapping, parameters, distance scale.
        #expect(values.count == 4 + 64 + 4 + 4 + 4)
        #expect(Array(values[0 ..< 4]) == [0.1, 0.2, 0.3, 163])
        #expect(Array(values[4 ..< 12]) == [10, 20, 50, 0, 1, 0, 0, 0])
        #expect(Array(values[12 ..< 20]) == [30, 40, 0, 0, 1, 1, 1, 0])
        #expect(values[20 ..< 68].allSatisfy { $0 == 0 })
        // The sprite's half of its texture maps onto the normal map's right half.
        #expect(Array(values[68 ..< 72]) == [1, 1, 0.5, 0])
        #expect(abs(values[72]) < 1e-6 && values[73] == 1 && values[74] == 2 && values[75] == 1)
        #expect(Array(values[76 ..< 80]) == [1, 1, 0, 0])
    }

    private func convert(_ event: SDLEvent) -> InputEvent? {
        InputEvent(event, drawableSize: [800, 600], windowToRender: { $0 * 2 })
    }

    @Test func mouseCoordinatesUseRendererConversion() {
        let motion = SDLEvent.mouseMotion(windowID: 1, which: .init(rawValue: 0), buttons: [],
            x: 10, y: 20, relativeX: 1, relativeY: 2)
        #expect(convert(motion) == .mouseMoved([20, 40]))
        let button = SDLEvent.mouseButtonDown(windowID: 1, which: .init(rawValue: 0),
            button: .right, clicks: 1, x: 10, y: 20)
        #expect(convert(button) == .mouseDown(.right, [20, 40]))
    }

    @Test func touchCoordinatesStayNormalizedUntilConversion() {
        let touch = SDLEvent.fingerDown(windowID: 1, touchID: .init(rawValue: 2),
            fingerID: .init(rawValue: 3), x: 0.25, y: 0.5)
        #expect(convert(touch) == .touchDown(finger: 3, [200, 300]))
        let cancelled = SDLEvent.fingerCanceled(windowID: 1, touchID: .init(rawValue: 2),
            fingerID: .init(rawValue: 3), x: 0.25, y: 0.5)
        #expect(convert(cancelled) == .touchUp(finger: 3, [200, 300]))
    }

    @Test func keyboardAndWindowEvents() {
        let key = SDLEvent.keyDown(windowID: 1, scancode: .init(rawValue: 0),
            keycode: .init(rawValue: 27), modifiers: [], isRepeat: true)
        #expect(convert(key) == .keyDown(.escape, isRepeat: true))
        #expect(convert(.window(windowID: 1, event: .pixelSizeChanged(width: 800, height: 600))) == .resized([800, 600]))
        #expect(convert(.window(windowID: 1, event: .closeRequested)) == .quit)
        #expect(convert(.unknown(123)) == nil)
    }

    @MainActor @Test func softwareRendererLifecycle() throws {
        SDL.setHint("SDL_VIDEO_DRIVER", "dummy")
        SDL.setHint("SDL_RENDER_DRIVER", "software")
        // Reopening exercises teardown order as well as initialization.
        for _ in 0..<2 {
            let window = try SpriteSDL.SDLWindow(title: "Test", width: 32, height: 32, vsync: false)
            let backend = SDLRenderBackend(window: window)
            var pixels = PixelBuffer(width: 2, height: 2, fill: .red)
            let texture = try backend.makeTexture(pixels, filtering: .nearest)
            pixels[0, 0] = .blue
            try backend.updateTexture(texture, with: pixels)
            var batcher = SpriteBatcher()
            batcher.submit(SpriteQuad(texture: texture, size: [16, 16]))
            batcher.submit(SpriteQuad(size: [4, 4], color: .green))
            try backend.render(batcher.makeFrame(), clearColor: .black)
            #expect(backend.drawableSize == [32, 32])
            backend.destroyTexture(texture)
        }
    }
}
