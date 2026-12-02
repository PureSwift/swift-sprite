//
//  ShapeNode.swift
//  SpriteGraph
//

import SpriteCore

/// Node that draws a filled and stroked vector ``Path``, like SpriteKit's `SKShapeNode`.
///
/// Subpaths fill independently, so holes are not supported. Strokes take ``lineCap``,
/// ``lineJoin`` and ``miterLimit`` as SpriteKit does; a ``glowWidth`` draws the stroke as a
/// glow, and textures stretch across the path's bounds. As in SpriteKit, an antialiased stroke's
/// sides fade out, while fills are never antialiased.
open class ShapeNode: Node {

    public var path: Path

    /// Interior color; the default fills nothing.
    public var fillColor: Color = .clear

    public var strokeColor: Color = .white

    /// Stroke width in the node's coordinate space; zero disables the stroke.
    public var lineWidth: Float = 1

    public var blendMode: BlendMode = .alpha

    public typealias LineCap = SpriteCore.LineCap

    public typealias LineJoin = SpriteCore.LineJoin

    public var lineCap: LineCap = .butt

    /// As in SpriteKit, corners are bevelled by default.
    public var lineJoin: LineJoin = .bevel

    /// How far a miter join may reach from the corner, as a multiple of the line width. As in
    /// SpriteKit, a longer miter is cut off flat there, though never short of a bevel.
    public var miterLimit: Float = 0.5

    /// The width of a soft glow around the stroke, in points.
    public var glowWidth: Float = 0

    /// Whether the stroke's sides fade out smoothly, as SpriteKit's do. Fills are never smoothed.
    public var isAntialiased = true

    /// A texture the fill shows, tinted by ``fillColor``, across the path's bounds.
    public var fillTexture: Texture?

    /// A texture the stroke shows, tinted by ``strokeColor``.
    public var strokeTexture: Texture?

    public init(path: Path = Path()) {
        self.path = path
        super.init()
    }

    /// Creates a rectangle centered on the origin.
    public convenience init(rectOf size: Vector2, cornerRadius: Float = 0) {
        var path = Path()
        path.addRoundedRect(Rect(origin: -size / 2, size: size), cornerRadius: cornerRadius)
        self.init(path: path)
    }

    /// Creates a circle centered on the origin.
    public convenience init(circleOfRadius radius: Float) {
        self.init(ellipseOf: Vector2(radius, radius) * 2)
    }

    /// Creates an ellipse of `size` centered on the origin.
    public convenience init(ellipseOf size: Vector2) {
        var path = Path()
        path.addEllipse(in: Rect(origin: -size / 2, size: size))
        self.init(path: path)
    }

    open override var localBounds: Rect? {
        path.isEmpty ? nil : path.boundingBox
    }

    open override func draw(in context: inout RenderContext) {
        let bounds = path.isEmpty ? Rect(x: 0, y: 0, width: 1, height: 1) : path.boundingBox
        if fillColor.alpha > 0 {
            let triangles = path.fillTriangles()
            if let fillTexture {
                let corners = triangles.flatMap { $0 }
                context.submit(texture: fillTexture, triangles: corners,
                    texCoords: corners.map { Self.texCoord($0, bounds: bounds, texture: fillTexture) },
                    color: fillColor, blendMode: blendMode)
            } else {
                for triangle in triangles {
                    context.submit(polygon: triangle, color: fillColor, blendMode: blendMode)
                }
            }
        }
        guard lineWidth > 0 || glowWidth > 0, strokeColor.alpha > 0 else { return }
        if glowWidth > 0 {
            drawGlow(in: &context)
            return
        }
        if isAntialiased {
            drawAntialiasedStroke(in: &context, bounds: bounds)
            return
        }
        let pieces = path.strokePolygons(lineWidth: lineWidth, cap: lineCap, join: lineJoin, miterLimit: miterLimit)
        if let strokeTexture {
            // Each convex piece as a fan of triangles.
            let corners = pieces.flatMap { piece in
                (1 ..< max(piece.count - 1, 1)).flatMap { [piece[0], piece[$0], piece[$0 + 1]] }
            }
            context.submit(texture: strokeTexture, triangles: corners,
                texCoords: corners.map { Self.texCoord($0, bounds: bounds, texture: strokeTexture) },
                color: strokeColor, blendMode: blendMode)
        } else {
            for piece in pieces {
                context.submit(polygon: piece, color: strokeColor, blendMode: blendMode)
            }
        }
    }

    /// Where a point of the shape falls in a texture stretched across the path's bounds.
    static func texCoord(_ point: Vector2, bounds: Rect, texture: Texture) -> Vector2 {
        let uv = texture.uvRect
        let fraction = Vector2(bounds.width > 0 ? (point.x - bounds.minX) / bounds.width : 0,
                               bounds.height > 0 ? (point.y - bounds.minY) / bounds.height : 0)
        // Shape coordinates run up; texture coordinates run down.
        return Vector2(uv.minX + fraction.x * uv.width, uv.maxY - fraction.y * uv.height)
    }

    /// How far from the path an antialiased stroke of `lineWidth` is whole, and where it has faded
    /// to nothing, both measured from SpriteKit. A stroke 1.8 points wide or more is whole to 0.8
    /// points inside its edge and gone 0.4 points outside it, as a glow is. Thinner strokes are
    /// whole only within 0.1 points of the path, and spread farther than their edges.
    static func antialiasingRamp(lineWidth: Float) -> (inner: Float, outer: Float) {
        let inner = max(0.1, lineWidth / 2 - 0.8)
        let outer = lineWidth / 2 + 0.4 >= 1.3 ? lineWidth / 2 + 0.4 : max(0.75, min(0.75 * lineWidth + 0.1, 1.3))
        return (inner, outer)
    }

    /// Draws the stroke with sides fading out over SpriteKit's ramp.
    private func drawAntialiasedStroke(in context: inout RenderContext, bounds: Rect) {
        let ramp = Self.antialiasingRamp(lineWidth: lineWidth)
        let (positions, coverage) = path.fadingStrokeTriangles(lineWidth: lineWidth, inner: ramp.inner, outer: ramp.outer,
            cap: lineCap, join: lineJoin, miterLimit: miterLimit)
        let texCoords = strokeTexture.map { texture in positions.map { Self.texCoord($0, bounds: bounds, texture: texture) } }
        context.submit(texture: strokeTexture ?? .none, triangles: positions,
            texCoords: texCoords ?? Array(repeating: .zero, count: positions.count), color: strokeColor,
            colors: coverage.map { Color(red: 1, green: 1, blue: 1, alpha: $0) }, blendMode: blendMode)
    }

    /// As measured from SpriteKit, a glowing stroke is the stroke color out to 0.8 points less
    /// than half the line width from the path, fading linearly to nothing at half the line width
    /// plus the glow width plus 0.4 points.
    private func drawGlow(in context: inout RenderContext) {
        let reach = lineWidth / 2 + glowWidth + 0.4
        let core = max(0, lineWidth / 2 - 0.8)
        let clear = Color(red: strokeColor.red, green: strokeColor.green, blue: strokeColor.blue, alpha: 0)
        var positions: [Vector2] = []
        var colors: [Color] = []
        func triangle(_ a: Vector2, _ b: Vector2, _ c: Vector2, _ colorA: Color, _ colorB: Color, _ colorC: Color) {
            positions += [a, b, c]
            colors += [colorA, colorB, colorC]
        }
        for subpath in path.flattened() {
            var points: [Vector2] = []
            for point in subpath.points where point != points.last { points.append(point) }
            if subpath.isClosed, points.count > 1, points.first == points.last { points.removeLast() }
            guard points.count > 1 else { continue }
            let closed = subpath.isClosed && points.count > 2
            let count = points.count
            let segments = closed ? count : count - 1
            func normal(_ segment: Int) -> Vector2 {
                let delta = points[(segment + 1) % count] - points[segment]
                let length = (delta * delta).sum().squareRoot()
                return Vector2(-delta.y, delta.x) / length
            }
            for segment in 0 ..< segments {
                let a = points[segment], b = points[(segment + 1) % count], n = normal(segment)
                for side in [n, -n] {
                    let inner = side * core, outer = side * reach
                    if core > 0 {
                        triangle(a, b, b + inner, strokeColor, strokeColor, strokeColor)
                        triangle(a, b + inner, a + inner, strokeColor, strokeColor, strokeColor)
                    }
                    triangle(a + inner, b + inner, b + outer, strokeColor, strokeColor, clear)
                    triangle(a + inner, b + outer, a + outer, strokeColor, clear, clear)
                }
            }
            // Fans close the gaps outside corners.
            let corners = closed ? 0 ..< count : 1 ..< max(count - 1, 1)
            for vertex in corners {
                let before = normal((vertex + segments - 1) % segments), after = normal(vertex % segments)
                let p = points[vertex]
                for side: Float in [1, -1] {
                    triangle(p, p + before * side * reach, p + after * side * reach, strokeColor, clear, clear)
                }
            }
        }
        context.submit(triangles: positions, texCoords: Array(repeating: .zero, count: positions.count),
            colors: colors, blendMode: blendMode)
    }
}
