import CSDL3
import SDL3Swift
import SpriteCore

/// SDL3 window and renderer managed by PureSwift/SDL.
/// Video and rendering operations must run on the main thread.
public final class SDLWindow {
    private var ownedWindow: SDL3Swift.SDLWindow?
    private var ownedRenderer: SDLRenderer?

    var renderer: SDLRenderer {
        guard let ownedRenderer else { preconditionFailure("Renderer has been released") }
        return ownedRenderer
    }

    /// - Parameters:
    ///   - highPixelDensity: Renders at the display's full pixel density (2x on Retina displays);
    ///     otherwise the drawable matches the window size in points.
    ///   - hidden: Creates the window without showing it, for offscreen rendering and screenshots.
    ///   - preferredRenderDriver: SDL's render driver to try first. `gpu`, the default, lights
    ///     sprites with Metal or Vulkan; `opengl` runs custom shaders and lights sprites. Without
    ///     the driver, or when `SDL_RENDER_DRIVER` names one, SDL picks as usual.
    public init(title: String, width: Int, height: Int, resizable: Bool = true, vsync: Bool = true,
                highPixelDensity: Bool = true, hidden: Bool = false, preferredRenderDriver: String = "gpu") throws {
        guard width > 0, height > 0, Int32(exactly: width) != nil, Int32(exactly: height) != nil else {
            throw SDLError("SDLWindow", message: "Invalid window dimensions")
        }
        try SDL.initialize(subSystem: .video)
        do {
            var options: BitMaskOptionSet<SDL3Swift.SDLWindow.Option> = []
            if highPixelDensity { options.insert(.highPixelDensity) }
            if resizable { options.insert(.resizable) }
            if hidden { options.insert(.hidden) }
            let window = try SDL3Swift.SDLWindow(title: title, width: width, height: height, options: options)
            ownedWindow = window
            ownedRenderer = try Self.driver(named: preferredRenderDriver).flatMap { try? SDLRenderer(window: window, driver: $0) }
                ?? SDLRenderer(window: window)
            // VSync is best-effort, as in the original backend.
            try? renderer.setVSync(vsync ? .every(1) : .disabled)
        } catch {
            ownedRenderer = nil
            ownedWindow = nil
            SDL.quit(subSystems: [.video])
            throw error
        }
    }

    deinit {
        // The wrappers own their handles; release them before quitting the video subsystem.
        ownedRenderer = nil
        ownedWindow = nil
        SDL.quit(subSystems: [.video])
    }

    /// The `SDL_Renderer`, found through the window, for SDL calls the wrapper doesn't cover.
    var rawRenderer: OpaquePointer? {
        guard let ownedWindow, let window = SDL_GetWindowFromID(SDL_WindowID(ownedWindow.id)) else { return nil }
        return SDL_GetRenderer(window)
    }

    /// The name of SDL's driver for the renderer, such as `gpu`, `metal` or `software`.
    public var rendererName: String {
        renderer.name
    }

    /// The named render driver, unless SDL_RENDER_DRIVER chooses a driver or SDL lacks it.
    private static func driver(named name: String) -> SDLRenderer.Driver? {
        guard SDL_getenv("SDL_RENDER_DRIVER") == nil else { return nil }
        return (0 ..< Int(SDL_GetNumRenderDrivers())).lazy.map { SDLRenderer.Driver(rawValue: $0) }
            .first { $0.name == name }
    }

    public var title: String {
        get { ownedWindow?.title ?? "" }
        set { ownedWindow?.title = newValue }
    }

    public var drawableSize: Vector2 {
        guard let size = renderer.currentOutputSize else { return .zero }
        return Vector2(Float(size.width), Float(size.height))
    }

    public func pollEvents() -> [InputEvent] {
        var events: [InputEvent] = []
        while let event = SDL.pollEvent() {
            if let input = InputEvent(event, drawableSize: drawableSize, windowToRender: { point in
                let converted = renderer.renderCoordinates(fromWindow: (point.x, point.y))
                return Vector2(converted.x, converted.y)
            }) {
                events.append(input)
            }
        }
        return events
    }
}

extension InputEvent {
    init?(_ event: SDLEvent, drawableSize: Vector2, windowToRender: (Vector2) -> Vector2) {
        switch event {
        case .quit, .window(_, .closeRequested):
            self = .quit
        case .window(_, .pixelSizeChanged):
            self = .resized(drawableSize)
        case let .keyDown(_, _, key, _, isRepeat):
            self = .keyDown(KeyCode(rawValue: key.rawValue), isRepeat: isRepeat)
        case let .keyUp(_, _, key, _, _):
            self = .keyUp(KeyCode(rawValue: key.rawValue))
        case let .mouseMotion(_, _, _, x, y, _, _):
            self = .mouseMoved(windowToRender([x, y]))
        case let .mouseButtonDown(_, _, button, _, x, y):
            self = .mouseDown(MouseButton(rawValue: button.rawValue), windowToRender([x, y]))
        case let .mouseButtonUp(_, _, button, _, x, y):
            self = .mouseUp(MouseButton(rawValue: button.rawValue), windowToRender([x, y]))
        case let .mouseWheel(_, _, x, y, _, _, _):
            self = .mouseWheel([x, y])
        case let .fingerDown(_, _, finger, x, y):
            self = .touchDown(finger: finger.rawValue, Vector2(x, y) * drawableSize)
        case let .fingerMotion(_, _, finger, x, y):
            self = .touchMoved(finger: finger.rawValue, Vector2(x, y) * drawableSize)
        case let .fingerUp(_, _, finger, x, y), let .fingerCanceled(_, _, finger, x, y):
            self = .touchUp(finger: finger.rawValue, Vector2(x, y) * drawableSize)
        default:
            return nil
        }
    }
}
