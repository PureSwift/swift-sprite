//
//  ShapeNode.swift
//  SpriteGraph
//

import SpriteCore

/// Node that draws a filled and stroked vector ``Path``, like SpriteKit's `SKShapeNode`.
///
/// Fills follow the even-odd rule, as SpriteKit's do, so subpaths can cut holes. Strokes take
/// ``lineCap``, ``lineJoin`` and ``miterLimit`` as SpriteKit does; a ``glowWidth`` draws the
/// stroke as a glow. A fill texture stretches across the path's bounds, and a stroke texture
/// repeats along the path. As in SpriteKit, an antialiased stroke's sides fade out, while fills are never
/// antialiased.
@export(interface)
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

    /// A texture the stroke shows, tinted by ``strokeColor``, repeating along the path in tiles
    /// the line width high, as SpriteKit lays it.
    public var strokeTexture: Texture?

    /// A shader drawing the fill in place of its default shading, like SpriteKit's `fillShader`.
    /// It reads ``fillColor`` in `v_color_mix`, ``fillTexture`` (or white) in `u_texture`, and the
    /// path's bounds in `v_tex_coord`, as SpriteKit gives them; `v_path_distance` is one and
    /// `u_path_length` zero.
    public var fillShader: Shader?

    /// A shader drawing the stroke in place of its default shading, like SpriteKit's
    /// `strokeShader`. As measured from SpriteKit, `v_tex_coord` runs along the stroke a line
    /// width (or a ``strokeTexture`` tile) at a time, without repeating, and across it from 0
    /// on its right to 1 on its left; `v_path_distance` is the distance along the path and
    /// `u_path_length` its length; and `v_color_mix` is ``strokeColor`` faded at an antialiased
    /// stroke's sides.
    public var strokeShader: Shader?

    /// This node's values for its shaders' attributes, by name.
    public var attributeValues: [String: ShaderValue] = [:]

    public func setValue(_ value: ShaderValue, forAttribute name: String) {
        attributeValues[name] = value
    }

    public func value(forAttribute name: String) -> ShaderValue? {
        attributeValues[name]
    }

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

    @export(interface)
    open override func draw(in context: inout RenderContext) {
        let bounds = path.isEmpty ? Rect(x: 0, y: 0, width: 1, height: 1) : path.boundingBox
        if fillColor.alpha > 0 {
            let triangles = path.fillTriangles()
            if fillTexture != nil || fillShader != nil {
                let texture = fillTexture ?? .none
                let corners = triangles.flatMap { $0 }
                var shading = fillShader?.shading(attributeValues: attributeValues, time: context.time)
                shading?.pathDistance = (0, 1)
                context.submit(texture: texture, triangles: corners,
                    texCoords: corners.map { Self.texCoord($0, bounds: bounds, texture: texture) },
                    color: fillColor, blendMode: blendMode, shader: shading.map(SpriteShader.custom) ?? .standard)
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
        if isAntialiased || strokeTexture != nil || strokeShader != nil {
            drawStrokeTriangles(in: &context)
            return
        }
        for piece in path.strokePolygons(lineWidth: lineWidth, cap: lineCap, join: lineJoin, miterLimit: miterLimit) {
            context.submit(polygon: piece, color: strokeColor, blendMode: blendMode)
        }
    }

    /// How far along a stroke one tile of `texture` reaches: the line width high across the
    /// stroke, and as long as the texture's shape makes it.
    static func tileLength(lineWidth: Float, texture: Texture?) -> Float {
        guard let size = texture?.size, size.y > 0 else { return lineWidth }
        return lineWidth * size.x / size.y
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

    /// Draws the stroke as triangles: fading at its sides over SpriteKit's ramp when antialiased,
    /// and showing ``strokeTexture`` as SpriteKit lays it along the path.
    private func drawStrokeTriangles(in context: inout RenderContext) {
        let ramp = isAntialiased ? Self.antialiasingRamp(lineWidth: lineWidth) : (inner: lineWidth / 2, outer: lineWidth / 2)
        var (positions, coverage, coordinates) = path.fadingStrokeTriangles(lineWidth: lineWidth, inner: ramp.inner,
            outer: ramp.outer, cap: lineCap, join: lineJoin, miterLimit: miterLimit)
        var texCoords = Array(repeating: Vector2.zero, count: positions.count)
        var shader = SpriteShader.standard
        if var shading = strokeShader?.shading(attributeValues: attributeValues, time: context.time) {
            // A shader reads the stroke's coordinates as they are, without repeating; texture
            // coordinates run down.
            let tileLength = Self.tileLength(lineWidth: lineWidth, texture: strokeTexture)
            texCoords = coordinates.map { Vector2(tileLength > 0 ? $0.x / tileLength : 0, 1 - $0.y) }
            shading.pathLength = path.length()
            shading.pathDistance = (tileLength, 0)
            shader = .custom(shading)
        } else if let strokeTexture {
            (positions, coverage, texCoords) = Self.strokeTexCoords(positions: positions, coverage: coverage,
                coordinates: coordinates, lineWidth: lineWidth, texture: strokeTexture)
        }
        context.submit(texture: strokeTexture ?? .none, triangles: positions, texCoords: texCoords, color: strokeColor,
            colors: coverage.map { Color(red: 1, green: 1, blue: 1, alpha: $0) }, blendMode: blendMode, shader: shader)
    }

    /// Lays `texture` along a stroke as SpriteKit does, measured from it: each tile is the line
    /// width high across the stroke, and as long along it as the texture's shape makes it, repeating
    /// from the path's start. Textures don't repeat when drawn, so triangles are split where one
    /// tile meets the next.
    static func strokeTexCoords(positions: [Vector2], coverage: [Float], coordinates: [Vector2], lineWidth: Float,
                                texture: Texture) -> ([Vector2], [Float], [Vector2]) {
        let tileLength = tileLength(lineWidth: lineWidth, texture: texture)
        let uv = texture.uvRect
        var outPositions: [Vector2] = [], outCoverage: [Float] = [], outTexCoords: [Vector2] = []
        outPositions.reserveCapacity(positions.count)
        typealias Corner = (position: Vector2, coverage: Float, tile: Vector2)
        func lerp(_ a: Corner, _ b: Corner, _ t: Float) -> Corner {
            (a.position + (b.position - a.position) * t, a.coverage + (b.coverage - a.coverage) * t,
             a.tile + (b.tile - a.tile) * t)
        }
        for start in stride(from: 0, to: positions.count - 2, by: 3) {
            // The fading parts show the texture's corner, as SpriteKit's do.
            let fading = coverage[start ..< start + 3].contains { $0 < 1 }
            let corners: [Corner] = (start ..< start + 3).map { index in
                (positions[index], coverage[index],
                 fading ? .zero : Vector2(tileLength > 0 ? coordinates[index].x / tileLength : 0, coordinates[index].y))
            }
            let us = corners.map { $0.tile.x }
            // A triangle at one distance, as a join is, lies in a single tile.
            let first = (us.min()! + 1e-5).rounded(.down), last = max(first, (us.max()! - 1e-5).rounded(.down))
            var tile = first
            while tile <= last {
                // The part of the triangle within this tile.
                var polygon = corners
                for (bound, keepAbove) in [(tile, true), (tile + 1, false)] {
                    var clipped: [Corner] = []
                    for index in polygon.indices {
                        let a = polygon[index], b = polygon[(index + 1) % polygon.count]
                        let aInside = keepAbove ? a.tile.x >= bound : a.tile.x <= bound
                        let bInside = keepAbove ? b.tile.x >= bound : b.tile.x <= bound
                        if aInside { clipped.append(a) }
                        if aInside != bInside {
                            clipped.append(lerp(a, b, (bound - a.tile.x) / (b.tile.x - a.tile.x)))
                        }
                    }
                    polygon = clipped
                    if polygon.count < 3 { break }
                }
                if polygon.count >= 3 {
                    for index in 1 ..< polygon.count - 1 {
                        for corner in [polygon[0], polygon[index], polygon[index + 1]] {
                            outPositions.append(corner.position)
                            outCoverage.append(corner.coverage)
                            // Stroke coordinates run up the texture; texture coordinates run down.
                            let u = min(max(corner.tile.x - tile, 0), 1), v = min(max(corner.tile.y, 0), 1)
                            outTexCoords.append(Vector2(uv.minX + u * uv.width, uv.maxY - v * uv.height))
                        }
                    }
                }
                tile += 1
            }
        }
        return (outPositions, outCoverage, outTexCoords)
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
