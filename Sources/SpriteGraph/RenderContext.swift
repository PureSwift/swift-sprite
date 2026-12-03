//
//  RenderContext.swift
//  SpriteGraph
//

import SpriteCore

/// Accumulated render state passed to ``Node/draw(in:)`` during scene traversal.
nonisolated public struct RenderContext {

    /// Quads collected for the current frame.
    public var batcher: SpriteBatcher

    /// Node-to-scene transform of the node currently drawing.
    public internal(set) var transform: Matrix3x3 = .identity

    /// Accumulated alpha of the node currently drawing.
    public internal(set) var alpha: Float = 1

    /// Accumulated z position of the node currently drawing.
    public internal(set) var zPosition: Float = 0

    /// World-space area geometry is limited to by enclosing ``CropNode``s, or `nil` for none.
    public internal(set) var clip: ClipRegion?

    /// Scene-to-pixel transform of the frame being built.
    public internal(set) var viewTransform: Matrix3x3 = .identity

    /// Size in pixels of the render target.
    public internal(set) var viewportSize: Vector2 = .zero

    /// Offscreen layers drawn by ``EffectNode``s so far this frame.
    var layers: [RenderLayer] = []

    /// The scene's lights this frame, for lit sprites.
    var lights: [SceneLight] = []

    /// The images effect nodes drew this frame: the layer, the size of the pixels it covers,
    /// and the effect node's place in the tree, counting parents before their children.
    var effectImages: [(layer: Int, size: Vector2, order: Int)] = []

    /// Effect nodes visited so far this frame.
    var effectCount = 0

    /// Lights' shadows this frame.
    var shadows: [SceneShadow] = []

    /// The scene's ``Scene/elapsedTime`` this frame, which custom shaders read as `u_time`.
    public internal(set) var time: Double = 0

    public init(batcher: SpriteBatcher = SpriteBatcher()) {
        self.batcher = batcher
    }

    /// Submits a quad positioned by `offset` in the current node's coordinate space.
    public mutating func submit(
        texture: Texture = .none,
        size: Vector2,
        offset: Matrix3x3 = .identity,
        anchorPoint: Vector2 = Vector2(0.5, 0.5),
        color: Color = .white,
        blendMode: BlendMode = .alpha,
        shader: SpriteShader = .standard
    ) {
        var tint = color
        tint.alpha *= alpha
        guard tint.alpha > 0, size.x != 0, size.y != 0 else { return }
        batcher.submit(SpriteQuad(
            texture: texture,
            transform: transform * offset,
            size: size,
            anchorPoint: anchorPoint,
            color: tint,
            zPosition: zPosition,
            blendMode: blendMode,
            shader: shader,
            clip: clip
        ))
    }

    /// Submits a warped image: `grid`'s destinations span `rect` in the current node's
    /// coordinate space, and its sources span `texture`.
    public mutating func submit(
        texture: Texture = .none,
        warp grid: WarpGeometryGrid,
        subdivisionLevels: Int,
        rect: Rect,
        color: Color = .white,
        blendMode: BlendMode = .alpha,
        shader: SpriteShader = .standard
    ) {
        var tint = color
        tint.alpha *= alpha
        guard tint.alpha > 0, rect.width != 0, rect.height != 0 else { return }
        let uv = texture.uvRect
        let triangles = grid.triangles(subdivisionLevels: subdivisionLevels)
        batcher.submit(SpriteMesh(
            texture: texture,
            positions: triangles.map { transform.transform(point: rect.origin + $0.destination * rect.size) },
            // Grid positions run up; texture coordinates run down.
            texCoords: triangles.map { Vector2(uv.minX + $0.source.x * uv.width, uv.maxY - $0.source.y * uv.height) },
            color: tint,
            zPosition: zPosition,
            blendMode: blendMode,
            shader: shader,
            clip: clip
        ))
    }

    /// Submits triangles, three corners each, in the current node's coordinate space, with
    /// texture coordinates and, optionally, a color for each corner multiplying `color`.
    public mutating func submit(
        texture: Texture = .none,
        triangles positions: [Vector2],
        texCoords: [Vector2],
        color: Color = .white,
        colors: [Color]? = nil,
        blendMode: BlendMode = .alpha,
        shader: SpriteShader = .standard
    ) {
        var tint = color
        tint.alpha *= alpha
        guard tint.alpha > 0, positions.count >= 3 else { return }
        batcher.submit(SpriteMesh(
            texture: texture,
            positions: positions.map { transform.transform(point: $0) },
            texCoords: texCoords,
            color: tint,
            colors: colors.map { colors in
                colors.map { Color(red: $0.red * tint.red, green: $0.green * tint.green, blue: $0.blue * tint.blue,
                                   alpha: $0.alpha * tint.alpha) }
            },
            zPosition: zPosition,
            blendMode: blendMode,
            shader: shader,
            clip: clip
        ))
    }

    /// Submits a convex polygon whose `points` are in the current node's coordinate space.
    public mutating func submit(polygon points: [Vector2], color: Color, blendMode: BlendMode = .alpha) {
        var tint = color
        tint.alpha *= alpha
        guard tint.alpha > 0, points.count >= 3 else { return }
        batcher.submit(SpritePolygon(
            points: points.map { transform.transform(point: $0) },
            color: tint,
            zPosition: zPosition,
            blendMode: blendMode,
            clip: clip
        ))
    }
}
