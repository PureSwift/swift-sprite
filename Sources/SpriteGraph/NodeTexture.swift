//
//  NodeTexture.swift
//  SpriteGraph
//

import SpriteCore

@MainActor
public extension SpriteRenderBackend {

    /// Draws a node and its descendants into a new texture, like SpriteKit's
    /// `SKView.texture(from:)`, or returns nil for a node that draws nothing.
    ///
    /// The texture frames the node's accumulated frame, so the node's own rotation, scale and
    /// alpha show, but not its position. A scene is drawn over its background color, framed
    /// by its own rectangle. Hidden nodes leave the texture clear.
    func texture(from node: Node) throws -> Texture? {
        try texture(from: node, crop: nil)
    }

    /// Draws the part of a node inside `crop`, a rectangle in the node's parent's coordinates
    /// (the space of its frame), into a new texture, like SpriteKit's
    /// `SKView.texture(from:crop:)`.
    func texture(from node: Node, crop: Rect?) throws -> Texture? {
        guard let (frame, size, clearColor) = node.textureFrame(crop: crop) else { return nil }
        return try makeTexture(rendering: frame, size: size, clearColor: clearColor)
    }
}

extension Node {

    /// The frame drawing this node into a texture, the texture's size in pixels, one per
    /// point, and the color under it; nil for an area without size.
    func textureFrame(crop: Rect?) -> (frame: SpriteFrame, size: Vector2, clearColor: Color)? {
        let scene = self as? Scene
        let area = crop ?? (scene?.frame ?? calculateAccumulatedFrame())
        guard area.width > 0, area.height > 0 else { return nil }
        // Whole points, as SpriteKit rounds a texture's size up, with the area stretched over them.
        let size = Vector2(area.width.rounded(.up), area.height.rounded(.up))
        // From the parent's coordinates to pixels, with the top row first.
        let view = Matrix3x3.scale(Vector2(size.x / area.width, -size.y / area.height))
            * .translation(Vector2(-area.minX, -area.maxY))
        var context = RenderContext()
        context.batcher.sortMode = (self.scene?.ignoresSiblingOrder ?? false) ? .textureGrouped : .preserveOrder
        context.viewTransform = view
        context.viewportSize = size
        if let root = self.scene {
            // Lights are gathered in the scene's coordinates.
            let parentInverse = parent.flatMap { $0.worldMatrix.inverse } ?? .identity
            let sceneToParent = parentInverse * root.worldMatrix
            context.lights = root.gatherLights(view: view * sceneToParent, viewport: size)
            context.time = root.elapsedTime
        }
        render(into: &context, parentTransform: .identity, parentAlpha: 1, parentZ: 0)
        var frame = context.batcher.makeFrame(viewTransform: view)
        frame.layers = context.layers
        var clearColor = Color(red: 0, green: 0, blue: 0, alpha: 0)
        if let scene {
            clearColor = scene.backgroundColor
            clearColor.alpha = 1
        }
        return (frame, size, clearColor)
    }
}
