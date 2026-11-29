//
//  ShapeNode.swift
//  SpriteGraph
//

import SpriteCore

/// Node that draws a filled and stroked vector ``Path``.
///
/// Subpaths fill independently, so holes are not supported. Strokes have butt caps
/// and bevelled corners.
open class ShapeNode: Node {

    public var path: Path

    /// Interior color; the default fills nothing.
    public var fillColor: Color = .clear

    public var strokeColor: Color = .white

    /// Stroke width in the node's coordinate space; zero disables the stroke.
    public var lineWidth: Float = 1

    public var blendMode: BlendMode = .alpha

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
        if fillColor.alpha > 0 {
            for triangle in path.fillTriangles() {
                context.submit(polygon: triangle, color: fillColor, blendMode: blendMode)
            }
        }
        if lineWidth > 0, strokeColor.alpha > 0 {
            for piece in path.strokePolygons(lineWidth: lineWidth) {
                context.submit(polygon: piece, color: strokeColor, blendMode: blendMode)
            }
        }
    }
}
