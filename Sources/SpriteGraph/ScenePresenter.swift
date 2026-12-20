//
//  ScenePresenter.swift
//  SpriteGraph
//

import SpriteCore

/// Runs one scene at a time for a host, in the order SpriteKit's view runs it, and draws it
/// through a render backend.
///
/// Each frame the presenter advances the scene (``Scene/advance(by:)``: `update`, actions then
/// `didEvaluateActions`, physics then `didSimulatePhysics`, constraints then
/// `didApplyConstraints`, then `didFinishUpdate`) and then renders. It also holds what a view
/// holds: pausing, a preferred frame rate, presenting a scene with or without a ``Transition``,
/// and the scene's `didMove` and `willMove` calls. The host calls ``renderFrame(atTime:)`` from
/// its display loop, so the presenter names no windowing toolkit.
public final class ScenePresenter {

    /// What draws the frames and makes the images transitions blend.
    public let backend: any SpriteRenderBackend

    /// The scene being shown. While a transition runs it is still the outgoing one.
    public private(set) var scene: Scene?

    /// Whether the scenes stop advancing. Frames are still drawn, and the last state stays on
    /// screen.
    public var isPaused = false

    /// How many frames a second the host is asked for. ``renderFrame(atTime:)`` skips calls that
    /// come sooner than one frame's time since the last frame it made.
    public var preferredFramesPerSecond = 60

    /// Time given to the last frame made, in seconds.
    public private(set) var currentTime: Double = 0

    /// A scene and transition waiting to take over.
    private var pending: (scene: Scene, transition: Transition, elapsed: Double)?

    /// Whether a transition is running.
    public var isTransitioning: Bool { pending != nil }

    private var lastFrameTime: Double?

    public init(backend: any SpriteRenderBackend) {
        self.backend = backend
    }

    // MARK: - Presenting

    /// Shows `scene`, or nothing for `nil`.
    ///
    /// Without a transition the shown scene gets `willMoveFromView()`, then the new one is
    /// resized if it fills the view and gets `didMove(toViewOfSize:)`; presenting the scene
    /// that is already shown moves it out and in again. With one, the new scene gets its
    /// `didMove` at once but takes over when the transition ends, and the outgoing scene's
    /// `willMove` waits for that. Presenting over a running transition drops the one waiting
    /// without a `willMove`, as SpriteKit does, and a plain presentation moves the shown scene
    /// out as usual.
    public func presentScene(_ scene: Scene?, transition: Transition? = nil) {
        let viewport = backend.drawableSize
        if let transition, let scene {
            pending = (scene, transition, 0)
            scene.moveToView(ofSize: viewport)
            return
        }
        pending = nil
        let previous = self.scene
        previous?.moveFromView()
        self.scene = scene
        scene?.moveToView(ofSize: viewport)
    }

    // MARK: - Frames

    /// Makes one frame at `time`, in seconds on any clock that only increases: advances the
    /// scene (or scenes, in a transition) by the time since the last frame and draws it.
    /// Returns `false`, doing nothing, when less than a frame's time has passed since the last
    /// frame. The first frame advances by nothing.
    @discardableResult
    public func renderFrame(atTime time: Double) throws -> Bool {
        if let last = lastFrameTime, preferredFramesPerSecond > 0,
           time - last < 1 / Double(preferredFramesPerSecond) - 1e-4 {
            return false
        }
        let delta = max(time - (lastFrameTime ?? time), 0)
        lastFrameTime = time
        currentTime = time
        let seconds = isPaused ? 0 : delta
        let duration = Duration.seconds(seconds)
        if var running = pending {
            running.elapsed += seconds
            if !running.transition.pausesOutgoingScene { scene?.advance(by: duration) }
            if !running.transition.pausesIncomingScene { running.scene.advance(by: duration) }
            if running.elapsed >= running.transition.duration {
                pending = nil
                scene?.moveFromView()
                scene = running.scene
                try draw(scene)
            } else {
                pending = running
                try drawTransition(running)
            }
        } else {
            if !isPaused { scene?.advance(by: duration) }
            try draw(scene)
        }
        return true
    }

    private func draw(_ scene: Scene?) throws {
        guard let scene else {
            try backend.render(SpriteFrame(), clearColor: .black)
            return
        }
        try backend.render(scene.makeFrame(viewportSize: backend.drawableSize), clearColor: scene.backgroundColor)
    }

    private func drawTransition(_ running: (scene: Scene, transition: Transition, elapsed: Double)) throws {
        let viewport = backend.drawableSize
        var made: [Texture] = []
        defer { for texture in made { backend.destroyTexture(texture) } }
        func image(of scene: Scene) throws -> Texture {
            let texture = try backend.makeTexture(rendering: scene.makeFrame(viewportSize: viewport), size: viewport,
                                                  clearColor: scene.backgroundColor)
            made.append(texture)
            return texture
        }
        let outgoing = try scene.map(image(of:))
        let incoming = try image(of: running.scene)
        let progress = running.transition.duration > 0 ? running.elapsed / running.transition.duration : 1
        let (frame, clearColor) = running.transition.frame(progress: progress, outgoing: outgoing, incoming: incoming,
                                                          viewport: viewport)
        try backend.render(frame, clearColor: clearColor)
    }

    // MARK: - Input

    /// The node that gets a touch or mouse event at `point`, a position in the view in pixels
    /// (Y down), in the shown scene; see ``Node/hitTest(_:)``. While a transition runs, input
    /// goes to the scene still shown.
    public func hitTest(atViewPoint point: Vector2) -> Node? {
        guard let scene,
              let inverse = scene.viewTransform(viewportSize: backend.drawableSize).inverse else { return nil }
        return scene.hitTest(inverse.transform(point: point))
    }
}
