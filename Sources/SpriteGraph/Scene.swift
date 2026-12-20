//
//  Scene.swift
//  SpriteGraph
//

import SpriteCore
import SpritePhysics

/// Root node of a scene tree that advances actions and produces frames for a viewport.
@export(interface)
open class Scene: Node {

    /// How the scene's ``size`` is mapped onto the viewport.
    nonisolated public enum ScaleMode: Hashable, Sendable {
        /// Stretches each axis independently to fill the viewport.
        case fill
        /// Uniformly scales to fill the viewport, cropping overflow.
        case aspectFill
        /// Uniformly scales to fit inside the viewport, letterboxing the rest.
        case aspectFit
        /// Resizes the scene to match the viewport at 1:1 scale.
        case resizeFill
    }

    /// Size of the scene's coordinate space.
    public var size: Vector2 {
        didSet {
            if size != oldValue { didChangeSize(oldValue) }
        }
    }

    public var scaleMode: ScaleMode = .aspectFill

    public var backgroundColor = Color(red: 0.15, green: 0.15, blue: 0.15)

    /// Point of the viewport, in unit coordinates, where the scene origin is placed.
    /// Ignored when a ``camera`` is set.
    public var anchorPoint: Vector2 = .zero

    /// The scene's rectangle, placed by its ``anchorPoint`` as SpriteKit places a scene's
    /// frame.
    open override var localBounds: Rect? {
        Rect(origin: -anchorPoint * size, size: size)
    }

    /// Camera defining the visible region; typically also a child of the scene.
    public var camera: Camera?

    /// Sorts siblings with equal z by texture for fewer draw calls.
    public var ignoresSiblingOrder = false

    /// Whether a ``shader`` draws the whole scene; SpriteKit scenes don't by default.
    public var shouldEnableEffects = false

    /// With ``shouldEnableEffects``, a custom fragment shader that draws the rendered scene,
    /// background included, as SpriteKit's scene shaders do: `u_texture` is the image,
    /// premultiplied, and `v_tex_coord` runs from 0 to 1 across the screen with y up.
    public var shader: Shader?

    /// The scene's values for its ``shader``'s attributes, by name.
    public var attributeValues: [String: ShaderValue] = [:]

    public func setValue(_ value: ShaderValue, forAttribute name: String) {
        attributeValues[name] = value
    }

    public func value(forAttribute name: String) -> ShaderValue? {
        attributeValues[name]
    }

    /// Seconds the scene has advanced while running, which custom shaders read as `u_time`.
    public private(set) var elapsedTime: Double = 0

    /// Viewport size in pixels used for the most recent frame.
    public private(set) var viewportSize: Vector2 = .zero

    private var context = RenderContext()

    /// Physics simulation for bodies attached to nodes in this scene.
    public let physicsWorld = PhysicsWorld()

    /// The fields acting on particles, gathered for the frame at the scene time it holds.
    var particleFieldCache: (time: Double, fields: ParticleFields)?

    public init(size: Vector2) {
        self.size = size
        super.init()
        // A scene takes input that no node above it does, as SpriteKit's does.
        isUserInteractionEnabled = true
    }

    // MARK: - Overridable hooks

    /// Called once per frame before actions are evaluated.
    @export(interface)
    open func update(_ deltaTime: Duration) { }

    /// Called after actions are evaluated each frame.
    @export(interface)
    open func didEvaluateActions() { }

    /// Called after physics is simulated each frame.
    @export(interface)
    open func didSimulatePhysics() { }

    /// Called after node constraints are applied each frame.
    @export(interface)
    open func didApplyConstraints() { }

    #if $Embedded
    /// The node positional audio is heard from; without one, audio nodes aren't positional.
    public var listener: Node? {
        get { _listener.node }
        set { _listener = NodeLink(newValue) }
    }

    private var _listener = NodeLink<Node>()
    #else
    /// The node positional audio is heard from; without one, audio nodes aren't positional.
    public weak var listener: Node?
    #endif

    /// Plays the scene's ``AudioNode``s; updated at the end of each frame.
    public var audioOutput: (any SceneAudioOutput)?

    /// Shows the scene's ``VideoNode``s; updated at the end of each frame.
    public var videoOutput: (any SceneVideoOutput)?

    /// Called at the end of each ``advance(by:)``.
    @export(interface)
    open func didFinishUpdate() { }

    /// Called when ``size`` changes.
    @export(interface)
    open func didChangeSize(_ oldSize: Vector2) { }

    /// Called when something starts showing the scene, with the size in pixels it's shown at,
    /// like `SKScene.didMove(to:)`. A ``ScaleMode/resizeFill`` scene already has that size.
    @export(interface)
    open func didMove(toViewOfSize size: Vector2) { }

    /// Called when what shows the scene is about to stop, like `SKScene.willMove(from:)`.
    @export(interface)
    open func willMoveFromView() { }

    // MARK: - Being shown

    /// Whether something is showing the scene: between ``moveToView(ofSize:)`` and
    /// ``moveFromView()``.
    public private(set) var isInView = false

    /// For whatever shows the scene (an SDL window, a view in an app) to call when it starts:
    /// a ``ScaleMode/resizeFill`` scene takes `size`, then ``didMove(toViewOfSize:)`` is
    /// called. Showing a scene that's already shown moves it from its view first. It names no
    /// view type, so SpriteGraph stays free of any toolkit.
    public final func moveToView(ofSize size: Vector2) {
        if isInView { moveFromView() }
        isInView = true
        if scaleMode == .resizeFill, self.size != size {
            self.size = size
        }
        didMove(toViewOfSize: size)
    }

    /// For whatever shows the scene to call when it stops: ``willMoveFromView()`` is called,
    /// once, if the scene was shown.
    public final func moveFromView() {
        guard isInView else { return }
        willMoveFromView()
        isInView = false
    }

    // MARK: - Update loop

    /// Advances the scene by one frame: `update`, actions, physics, constraints, then
    /// `didFinishUpdate`.
    public func advance(by deltaTime: Duration) {
        guard !isPaused else { return }
        update(deltaTime)
        let seconds = max(deltaTime.seconds, 0)
        elapsedTime += seconds
        evaluateActions(seconds: seconds)
        didEvaluateActions()
        simulatePhysics(seconds: seconds)
        didSimulatePhysics()
        applyConstraints()
        didApplyConstraints()
        didFinishUpdate()
        updateAudio()
        updateVideo()
    }

    // MARK: - Rendering

    /// Scene-to-pixel transform for a viewport (Y-down, origin at top-left).
    public func viewTransform(viewportSize viewport: Vector2) -> Matrix3x3 {
        guard size.x > 0, size.y > 0, viewport.x > 0, viewport.y > 0 else {
            return .viewport(size: viewport)
        }
        let ratio = viewport / size
        let scale: Vector2
        switch scaleMode {
        case .fill: scale = ratio
        case .aspectFill: scale = Vector2(repeating: max(ratio.x, ratio.y))
        case .aspectFit: scale = Vector2(repeating: min(ratio.x, ratio.y))
        case .resizeFill: scale = .one
        }
        let offset = (viewport - size * scale) * 0.5
        let sceneToRect: Matrix3x3
        if let camera, let inverse = camera.worldMatrix.inverse {
            sceneToRect = .translation(size * 0.5) * inverse
        } else {
            sceneToRect = .translation(anchorPoint * size)
        }
        return .viewport(size: viewport) * .translation(offset) * .scale(scale) * sceneToRect
    }

    /// Converts a viewport point in pixels (Y-down) to scene coordinates.
    public func convertPoint(fromView point: Vector2) -> Vector2 {
        viewTransform(viewportSize: viewportSize).inverse?.transform(point: point) ?? point
    }

    /// Converts a scene point to viewport pixels (Y-down).
    public func convertPoint(toView point: Vector2) -> Vector2 {
        viewTransform(viewportSize: viewportSize).transform(point: point)
    }

    /// Builds the frame geometry for the given viewport size in pixels.
    public final func makeFrame(viewportSize viewport: Vector2) -> SpriteFrame {
        viewportSize = viewport
        if scaleMode == .resizeFill, size != viewport {
            size = viewport
        }
        context.batcher.sortMode = ignoresSiblingOrder ? .textureGrouped : .preserveOrder
        let view = viewTransform(viewportSize: viewport)
        context.viewTransform = view
        context.viewportSize = viewport
        context.layers = []
        context.effectImages = []
        context.effectCount = 0
        context.lights = gatherLights(view: view, viewport: viewport)
        context.shadows = gatherShadows(view: view, viewport: viewport, layers: &context.layers)
        context.time = elapsedTime
        let shading = shouldEnableEffects ? shader?.shading(attributeValues: attributeValues, time: elapsedTime) : nil
        // A shaded scene draws into an image that includes its background.
        if shading != nil, let toScene = view.inverse {
            var background = backgroundColor
            background.alpha = 1
            context.batcher.submit(SpritePolygon(
                points: [Vector2.zero, Vector2(viewport.x, 0), viewport, Vector2(0, viewport.y)].map { toScene.transform(point: $0) },
                color: background, zPosition: -.greatestFiniteMagnitude))
        }
        // The scene's own transform is the root; children are drawn relative to it.
        render(into: &context, parentTransform: .identity, parentAlpha: 1, parentZ: 0)
        context.drawShadows()
        var frame = context.batcher.makeFrame(viewTransform: view)
        frame.layers = context.layers
        context.layers = []
        // Every lit image this frame is measured by the shape of the last effect node's image.
        if let last = context.effectImages.max(by: { $0.order < $1.order }), last.size.y > 0 {
            let aspectRatio = last.size.x / last.size.y
            EffectNode.stretchLighting(&frame, imageSize: viewport, aspectRatio: aspectRatio)
            for image in context.effectImages {
                EffectNode.stretchLighting(&frame.layers[image.layer].frame, imageSize: image.size,
                    aspectRatio: aspectRatio)
            }
        }
        context.effectImages = []
        if let shading {
            frame = Self.shaded(frame, shading: shading, viewport: viewport)
        }
        return frame
    }

    /// A frame drawing `frame` as a layer covering the screen, with the scene's shader.
    static func shaded(_ frame: SpriteFrame, shading: CustomShading, viewport: Vector2) -> SpriteFrame {
        var image = frame
        image.layers = []
        var result = SpriteFrame()
        result.layers = frame.layers + [RenderLayer(frame: image)]
        let corners: [(Vector2, Vector2)] = [(.zero, .zero), (Vector2(viewport.x, 0), Vector2(1, 0)),
                                             (viewport, .one), (Vector2(0, viewport.y), Vector2(0, 1))]
        result.vertices = corners.map { SpriteVertex(position: $0.0, color: .white, texCoord: $0.1) }
        result.indices = [0, 1, 2, 0, 2, 3]
        result.batches = [DrawBatch(texture: .layer(frame.layers.count), blendMode: .alpha, shader: .custom(shading),
                                    indexRange: 0 ..< 6)]
        return result
    }

    /// Advances the scene, then renders and presents it through `backend`.
    public final func present(on backend: some SpriteRenderBackend, deltaTime: Duration) throws {
        advance(by: deltaTime)
        try backend.render(makeFrame(viewportSize: backend.drawableSize), clearColor: backgroundColor)
    }
}

nonisolated extension Duration {

    /// Duration in seconds as a floating point value.
    var seconds: Double {
        let (seconds, attoseconds) = components
        return Double(seconds) + Double(attoseconds) * 1e-18
    }
}

extension Node {

    /// Applies each node's constraints, parents before their children.
    func applyConstraints() {
        for constraint in constraints { constraint.apply(to: self) }
        for child in children { child.applyConstraints() }
    }
}
