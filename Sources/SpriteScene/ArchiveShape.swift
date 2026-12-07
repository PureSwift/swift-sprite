//
//  ArchiveShape.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph

/// An archived `SKShapeNode`'s path and drawing. SpriteKit doesn't archive a shape node's blend
/// mode or shaders.
nonisolated package struct ArchiveShape: Equatable, Sendable {
    package var path: Path
    package var fillColor: Color
    package var strokeColor: Color
    package var lineWidth: Float
    package var glowWidth: Float
    package var lineCap: ShapeNode.LineCap
    package var lineJoin: ShapeNode.LineJoin
    package var miterLimit: Float
    package var isAntialiased: Bool
    package var fillTexture: ArchiveTexture?
    package var strokeTexture: ArchiveTexture?

    package init(path: Path, fillColor: Color, strokeColor: Color, lineWidth: Float, glowWidth: Float,
                 lineCap: ShapeNode.LineCap, lineJoin: ShapeNode.LineJoin, miterLimit: Float, isAntialiased: Bool,
                 fillTexture: ArchiveTexture?, strokeTexture: ArchiveTexture?) {
        self.path = path
        self.fillColor = fillColor
        self.strokeColor = strokeColor
        self.lineWidth = lineWidth
        self.glowWidth = glowWidth
        self.lineCap = lineCap
        self.lineJoin = lineJoin
        self.miterLimit = miterLimit
        self.isAntialiased = isAntialiased
        self.fillTexture = fillTexture
        self.strokeTexture = strokeTexture
    }
}

extension ArchiveShape {

    package func makeNode(fillTexture: Texture?, strokeTexture: Texture?) -> ShapeNode {
        let shape = ShapeNode(path: path)
        shape.fillColor = fillColor
        shape.strokeColor = strokeColor
        shape.lineWidth = lineWidth
        shape.glowWidth = glowWidth
        shape.lineCap = lineCap
        shape.lineJoin = lineJoin
        shape.miterLimit = miterLimit
        shape.isAntialiased = isAntialiased
        shape.fillTexture = fillTexture
        shape.strokeTexture = strokeTexture
        return shape
    }
}
