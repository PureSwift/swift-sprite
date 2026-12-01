//
//  SpriteBatcher.swift
//  SpriteCore
//

/// Color blending used when compositing a quad.
public enum BlendMode: Hashable, Comparable, Sendable {
    /// Standard alpha blending.
    case alpha
    /// Additive blending, useful for glows and particles.
    case add
    /// Multiplies source and destination colors.
    case multiply
    /// No blending; source replaces destination.
    case replace
    /// Screen composite: source plus destination times inverse source, weighted by source alpha.
    case screen
}

/// Fragment shading applied to a quad's texture.
public enum SpriteShader: Hashable, Sendable {
    /// Texture color multiplied by vertex color.
    case standard
    /// Texture alpha holds a signed distance field; the edge is reconstructed at
    /// `0.5` with the given smoothing width (in distance units).
    ///
    /// Backends without programmable shading may fall back to ``standard``.
    case distanceField(smoothing: Float)
    /// Texture color lit by point lights, as SpriteKit lights sprites with a `lightingBitMask`.
    ///
    /// Backends without programmable shading fall back to ``standard``.
    case lit(Lighting)
    /// A custom fragment shader, as SpriteKit draws a sprite with an `SKShader`.
    ///
    /// Backends that can't run it fall back to ``standard``.
    case custom(CustomShading)
    /// Shades the pixels a light can't reach for the casters in the batch's texture, an
    /// offscreen layer whose alpha marks them, as SpriteKit draws a light's shadows.
    ///
    /// Backends without programmable shading draw nothing.
    case shadow(ShadowCasting)
    /// Filters an offscreen layer as it is drawn, as SpriteKit draws an effect node with a Core
    /// Image filter.
    ///
    /// Backends without programmable shading draw the layer unfiltered.
    case filter(ImageFilter)
}

/// A light's shadows, as ``SpriteShader/shadow(_:)`` draws them: a pixel is in shadow when an
/// opaque pixel of a caster lies between it and the light, and it is mixed with the shadow
/// color by that color's alpha.
public struct ShadowCasting: Hashable, Sendable {

    /// Render target pixels, y down.
    public var lightPosition: Vector2

    public var color: Color

    /// The render target pixels the casters cover; rays are tested only within them.
    public var casterBounds: Rect

    public init(lightPosition: Vector2, color: Color, casterBounds: Rect) {
        self.lightPosition = lightPosition
        self.color = color
        self.casterBounds = casterBounds
    }
}

/// Point lights shining on a lit sprite, in render target pixels, as ``SpriteShader/lit(_:)``
/// draws them.
///
/// Each light sits ``height`` pixels above the sprite. A pixel's color is its texture color
/// times the ambient light plus each light's color scaled by how squarely the light faces the
/// surface, with a white highlight where the light reflects toward the viewer. Past a light's
/// falloff radius, its contribution fades with the square of the distance.
public struct Lighting: Hashable, Sendable {

    /// How far above the sprites lights shine from, as a fraction of the render target's
    /// shorter side, as measured from SpriteKit.
    public static let heightFraction: Float = 0.255

    /// How far above the sprite the lights shine from, in pixels.
    public var height: Float

    /// The most lights that reach one sprite; further lights are left out.
    public static let maximumLights = 8

    public struct Light: Hashable, Sendable {
        /// Render target pixels, y down.
        public var position: Vector2
        public var color: Color
        /// The distance in pixels within which the light is at full strength, or `nil` for no
        /// falloff.
        public var falloffRadius: Float?

        public init(position: Vector2, color: Color, falloffRadius: Float? = nil) {
            self.position = position
            self.color = color
            self.falloffRadius = falloffRadius
        }
    }

    /// Light reaching the sprite from every direction.
    public var ambient: Color

    public var lights: [Light]

    /// A normal map: red, green and blue hold the surface direction's x, y and z, from -1 at
    /// 0 to 1 at 255. Without one the sprite faces straight out of the screen.
    public var normalTexture: Texture?

    /// The sprite's texture region as unit coordinates, so the whole normal map covers it.
    public var textureRect: Rect

    /// The sprite's rotation on screen, counterclockwise in radians, which turns its normals.
    public var rotation: Float

    /// How much a pixel across and a pixel down count toward a light's distance, compared to
    /// a light's height: `(1, 1)` unless SpriteKit's lighting would stretch distances, as it
    /// does when an effect node of another shape drew last.
    public var distanceScale: Vector2 = .one

    public init(ambient: Color, lights: [Light], height: Float, normalTexture: Texture? = nil,
                textureRect: Rect = .unit, rotation: Float = 0) {
        self.ambient = ambient
        self.height = height
        self.lights = Array(lights.prefix(Self.maximumLights))
        self.normalTexture = normalTexture
        self.textureRect = textureRect
        self.rotation = rotation
    }
}

/// Single textured quad submitted to a ``SpriteBatcher``.
public struct SpriteQuad: Sendable {

    public var texture: Texture

    /// Local-to-world transform of the quad.
    public var transform: Matrix3x3

    /// Size of the quad in local units.
    public var size: Vector2

    /// Normalized point of the quad placed at the transform's origin.
    public var anchorPoint: Vector2

    public var color: Color

    public var zPosition: Float

    public var blendMode: BlendMode

    public var shader: SpriteShader

    /// World-space area the quad is limited to, or `nil` for no clipping.
    public var clip: ClipRegion?

    public init(
        texture: Texture = .none,
        transform: Matrix3x3 = .identity,
        size: Vector2? = nil,
        anchorPoint: Vector2 = Vector2(0.5, 0.5),
        color: Color = .white,
        zPosition: Float = 0,
        blendMode: BlendMode = .alpha,
        shader: SpriteShader = .standard,
        clip: ClipRegion? = nil
    ) {
        self.texture = texture
        self.transform = transform
        self.size = size ?? texture.size
        self.anchorPoint = anchorPoint
        self.color = color
        self.zPosition = zPosition
        self.blendMode = blendMode
        self.shader = shader
        self.clip = clip
    }
}

/// Untextured convex polygon submitted to a ``SpriteBatcher``.
public struct SpritePolygon: Sendable {

    /// Corners in world space, in either winding.
    public var points: [Vector2]

    public var color: Color

    public var zPosition: Float

    public var blendMode: BlendMode

    /// World-space area the polygon is limited to, or `nil` for no clipping.
    public var clip: ClipRegion?

    public init(
        points: [Vector2],
        color: Color = .white,
        zPosition: Float = 0,
        blendMode: BlendMode = .alpha,
        clip: ClipRegion? = nil
    ) {
        self.points = points
        self.color = color
        self.zPosition = zPosition
        self.blendMode = blendMode
        self.clip = clip
    }
}

/// Textured triangles submitted to a ``SpriteBatcher``, such as a warped sprite.
public struct SpriteMesh: Sendable {

    public var texture: Texture

    /// Corners in world space, three per triangle.
    public var positions: [Vector2]

    /// Texture coordinates of the corners, with v = 0 at the top of the image.
    public var texCoords: [Vector2]

    public var color: Color

    /// Each corner's color, in place of ``color``, for a mesh that shades from one to another.
    /// A clipped mesh uses ``color``.
    public var colors: [Color]?

    public var zPosition: Float

    public var blendMode: BlendMode

    public var shader: SpriteShader

    /// World-space area the mesh is limited to, or `nil` for no clipping.
    public var clip: ClipRegion?

    public init(
        texture: Texture = .none,
        positions: [Vector2],
        texCoords: [Vector2],
        color: Color = .white,
        colors: [Color]? = nil,
        zPosition: Float = 0,
        blendMode: BlendMode = .alpha,
        shader: SpriteShader = .standard,
        clip: ClipRegion? = nil
    ) {
        self.texture = texture
        self.positions = positions
        self.texCoords = texCoords
        self.color = color
        self.colors = colors
        self.zPosition = zPosition
        self.blendMode = blendMode
        self.shader = shader
        self.clip = clip
    }
}

/// Vertex emitted by the batcher, in render target pixel space.
public struct SpriteVertex: Equatable, Sendable {

    public var position: Vector2

    public var color: Color

    /// Texture coordinate with v = 0 at the top of the image.
    public var texCoord: Vector2

    public init(position: Vector2, color: Color, texCoord: Vector2) {
        self.position = position
        self.color = color
        self.texCoord = texCoord
    }
}

/// Contiguous range of indices drawn with a single texture, blend and shader state.
public struct DrawBatch: Equatable, Sendable {

    public var texture: TextureID

    public var blendMode: BlendMode

    public var shader: SpriteShader = .standard

    /// Range into ``SpriteFrame/indices``.
    public var indexRange: Range<Int>

    public init(texture: TextureID, blendMode: BlendMode, shader: SpriteShader = .standard, indexRange: Range<Int>) {
        self.texture = texture
        self.blendMode = blendMode
        self.shader = shader
        self.indexRange = indexRange
    }
}

/// Geometry for one frame, ready for submission to a ``SpriteRenderBackend``.
public struct SpriteFrame: Sendable {

    public var vertices: [SpriteVertex] = []

    public var indices: [UInt32] = []

    public var batches: [DrawBatch] = []

    /// Offscreen images drawn before the frame's own batches, in order, each the size of the
    /// render target. A batch whose texture is ``TextureID/layer(_:)`` draws layer `index`;
    /// layers hold premultiplied color, and a later layer may draw an earlier one.
    public var layers: [RenderLayer] = []

    public init() { }
}

/// Geometry drawn into a transparent offscreen image, as an effect node flattens its children.
public struct RenderLayer: Sendable {

    /// Vertices are in render target pixels, as in the main frame. Nested layers are listed in
    /// the enclosing ``SpriteFrame/layers``, not here.
    public var frame: SpriteFrame

    public init(frame: SpriteFrame) {
        self.frame = frame
    }
}

/// Collects quads, sorts them by `zPosition` (and texture), and merges them into draw batches.
public struct SpriteBatcher: Sendable {

    public enum SortMode: Sendable {
        /// Sort by `zPosition`, preserving submission order for equal values.
        case preserveOrder
        /// Sort by `zPosition`, then group equal-z quads by texture and blend mode
        /// to minimize draw calls (equivalent to `ignoresSiblingOrder`).
        case textureGrouped
    }

    public var sortMode: SortMode

    private enum Item: Sendable {
        case quad(SpriteQuad)
        case polygon(SpritePolygon)
        case mesh(SpriteMesh)

        var zPosition: Float {
            switch self {
            case .quad(let quad): quad.zPosition
            case .polygon(let polygon): polygon.zPosition
            case .mesh(let mesh): mesh.zPosition
            }
        }

        var textureID: TextureID {
            switch self {
            case .quad(let quad): quad.texture.id
            case .polygon: Texture.none.id
            case .mesh(let mesh): mesh.texture.id
            }
        }

        var blendMode: BlendMode {
            switch self {
            case .quad(let quad): quad.blendMode
            case .polygon(let polygon): polygon.blendMode
            case .mesh(let mesh): mesh.blendMode
            }
        }
    }

    private var items: [Item] = []

    public init(sortMode: SortMode = .preserveOrder) {
        self.sortMode = sortMode
    }

    public var count: Int {
        items.count
    }

    public mutating func submit(_ quad: SpriteQuad) {
        items.append(.quad(quad))
    }

    /// Submits a convex polygon, drawn untextured as a triangle fan.
    public mutating func submit(_ polygon: SpritePolygon) {
        items.append(.polygon(polygon))
    }

    /// Submits textured triangles, drawn with one batch where the state allows.
    public mutating func submit(_ mesh: SpriteMesh) {
        items.append(.mesh(mesh))
    }

    public mutating func removeAll() {
        items.removeAll(keepingCapacity: true)
    }

    /// Builds frame geometry and clears submitted quads.
    ///
    /// - Parameter viewTransform: Applied to every vertex, e.g. camera * viewport.
    public mutating func makeFrame(viewTransform: Matrix3x3 = .identity) -> SpriteFrame {
        defer { removeAll() }
        var frame = SpriteFrame()
        frame.vertices.reserveCapacity(items.count * 4)
        frame.indices.reserveCapacity(items.count * 6)

        func emit(_ points: [ClipPoint], color: Color, colors: [Color]? = nil, texture: TextureID, blendMode: BlendMode,
                  shader: SpriteShader) {
            guard points.count >= 3 else { return }
            let base = UInt32(frame.vertices.count)
            for (index, point) in points.enumerated() {
                frame.vertices.append(SpriteVertex(position: viewTransform.transform(point: point.position),
                    color: colors.map { $0[index] } ?? color, texCoord: point.texCoord))
            }
            let start = frame.indices.count
            for corner in 1 ..< points.count - 1 {
                frame.indices.append(contentsOf: [base, base + UInt32(corner), base + UInt32(corner) + 1])
            }
            if let last = frame.batches.indices.last,
               frame.batches[last].texture == texture,
               frame.batches[last].blendMode == blendMode,
               frame.batches[last].shader == shader {
                frame.batches[last].indexRange = frame.batches[last].indexRange.lowerBound ..< frame.indices.count
            } else {
                frame.batches.append(DrawBatch(texture: texture, blendMode: blendMode, shader: shader, indexRange: start ..< frame.indices.count))
            }
        }

        for index in sortedIndices() {
            switch items[index] {
            case .quad(let quad):
                let lo = -quad.anchorPoint * quad.size
                let hi = lo + quad.size
                let uv = quad.texture.uvRect
                // Corners in counter-clockwise order: bottom-left, bottom-right, top-right, top-left.
                // Local space is Y-up while UVs are Y-down, so the bottom edge samples maxY.
                let corners = [
                    ClipPoint(position: quad.transform.transform(point: Vector2(lo.x, lo.y)), texCoord: Vector2(uv.minX, uv.maxY)),
                    ClipPoint(position: quad.transform.transform(point: Vector2(hi.x, lo.y)), texCoord: Vector2(uv.maxX, uv.maxY)),
                    ClipPoint(position: quad.transform.transform(point: Vector2(hi.x, hi.y)), texCoord: Vector2(uv.maxX, uv.minY)),
                    ClipPoint(position: quad.transform.transform(point: Vector2(lo.x, hi.y)), texCoord: Vector2(uv.minX, uv.minY)),
                ]
                let pieces = quad.clip.map { $0.clip(corners) } ?? [corners]
                for piece in pieces {
                    emit(piece, color: quad.color, texture: quad.texture.id, blendMode: quad.blendMode, shader: quad.shader)
                }
            case .polygon(let polygon):
                let corners = polygon.points.map { ClipPoint(position: $0, texCoord: .zero) }
                let pieces = polygon.clip.map { $0.clip(corners) } ?? [corners]
                for piece in pieces {
                    emit(piece, color: polygon.color, texture: Texture.none.id, blendMode: polygon.blendMode, shader: .standard)
                }
            case .mesh(let mesh):
                for start in stride(from: 0, to: min(mesh.positions.count, mesh.texCoords.count) - 2, by: 3) {
                    let corners = (start ..< start + 3).map {
                        ClipPoint(position: mesh.positions[$0], texCoord: mesh.texCoords[$0])
                    }
                    if let colors = mesh.colors, mesh.clip == nil, start + 2 < colors.count {
                        emit(corners, color: mesh.color, colors: Array(colors[start ..< start + 3]), texture: mesh.texture.id,
                             blendMode: mesh.blendMode, shader: mesh.shader)
                        continue
                    }
                    let pieces = mesh.clip.map { $0.clip(corners) } ?? [corners]
                    for piece in pieces {
                        emit(piece, color: mesh.color, texture: mesh.texture.id, blendMode: mesh.blendMode, shader: mesh.shader)
                    }
                }
            }
        }
        return frame
    }

    private func sortedIndices() -> [Int] {
        // Sorting by an explicit index tiebreaker keeps the sort stable.
        switch sortMode {
        case .preserveOrder:
            return items.indices.sorted {
                (items[$0].zPosition, $0) < (items[$1].zPosition, $1)
            }
        case .textureGrouped:
            return items.indices.sorted {
                let a = items[$0], b = items[$1]
                if a.zPosition != b.zPosition { return a.zPosition < b.zPosition }
                if a.textureID != b.textureID { return a.textureID < b.textureID }
                if a.blendMode != b.blendMode { return a.blendMode < b.blendMode }
                return $0 < $1
            }
        }
    }
}
