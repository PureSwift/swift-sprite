//
//  EffectNode.swift
//  SpriteGraph
//

import SpriteCore

/// Draws its children into an offscreen image, then draws that image with its own opacity and
/// blend mode, like SpriteKit's `SKEffectNode` without a filter. Overlapping children fade as
/// one picture instead of each showing through the others, and a blend mode applies to the
/// group as a whole.
open class EffectNode: Node {

    /// Whether the children are flattened; otherwise the node draws like a plain node.
    public var shouldEnableEffects = true

    /// How the flattened image combines with what is behind it.
    public var blendMode: BlendMode = .alpha

    /// SpriteKit's hint to reuse the image while nothing changes. The image is redrawn every
    /// frame, so this has no effect.
    public var shouldRasterize = false

    public override init() {
        super.init()
    }

    override func render(into context: inout RenderContext, parentTransform: Matrix3x3, parentAlpha: Float, parentZ: Float) {
        guard shouldEnableEffects, context.viewportSize.x > 0, context.viewportSize.y > 0,
              let toScene = context.viewTransform.inverse else {
            super.render(into: &context, parentTransform: parentTransform, parentAlpha: parentAlpha, parentZ: parentZ)
            return
        }
        guard !isHidden else { return }
        let world = parentTransform * localMatrix
        let groupAlpha = parentAlpha * alpha

        // The children draw at full opacity and their own depth into the layer.
        var inner = RenderContext(batcher: SpriteBatcher(sortMode: context.batcher.sortMode))
        inner.viewTransform = context.viewTransform
        inner.viewportSize = context.viewportSize
        inner.clip = context.clip
        inner.layers = context.layers
        inner.lights = context.lights
        inner.time = context.time
        inner.transform = world
        inner.alpha = 1
        inner.zPosition = 0
        draw(in: &inner)
        for child in children {
            child.render(into: &inner, parentTransform: world, parentAlpha: 1, parentZ: 0)
        }
        let layer = RenderLayer(frame: inner.batcher.makeFrame(viewTransform: context.viewTransform))
        context.layers = inner.layers
        // The image covers the children's pixels, so that a replace blend leaves the rest alone.
        let size = context.viewportSize
        guard let first = layer.frame.vertices.first?.position else { return }
        var low = first, high = first
        for vertex in layer.frame.vertices {
            low = Vector2(min(low.x, vertex.position.x), min(low.y, vertex.position.y))
            high = Vector2(max(high.x, vertex.position.x), max(high.y, vertex.position.y))
        }
        low = Vector2(max(0, low.x.rounded(.down)), max(0, low.y.rounded(.down)))
        high = Vector2(min(size.x, high.x.rounded(.up)), min(size.y, high.y.rounded(.up)))
        guard high.x > low.x, high.y > low.y else { return }
        let index = context.layers.count
        context.layers.append(layer)

        // A quad over those pixels shows the layer. Pixels run down from the top, so local y up
        // maps to pixel y down; the color carries the premultiplied group alpha.
        let bounds = Rect(x: low.x, y: low.y, width: high.x - low.x, height: high.y - low.y)
        context.transform = toScene * .translation(Vector2(bounds.minX, bounds.maxY)) * .scale(Vector2(1, -1))
        context.alpha = 1
        context.zPosition = parentZ + zPosition
        let enclosingClip = context.clip
        context.clip = nil
        context.submit(texture: Texture(id: .layer(index), textureSize: size, region: bounds), size: bounds.size,
            anchorPoint: .zero, color: Color(red: groupAlpha, green: groupAlpha, blue: groupAlpha, alpha: groupAlpha),
            blendMode: blendMode)
        context.clip = enclosingClip
    }
}
