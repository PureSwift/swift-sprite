//
//  EffectNode.swift
//  SpriteGraph
//

import SpriteCore

/// Draws its children into an offscreen image, then draws that image with its own opacity and
/// blend mode, like SpriteKit's `SKEffectNode` without a filter. Overlapping children fade as
/// one picture instead of each showing through the others, and a blend mode applies to the
/// group as a whole.
@export(interface)
open class EffectNode: Node {

    /// Whether the children are flattened; otherwise the node draws like a plain node.
    public var shouldEnableEffects = true

    /// A filter the image of the children is drawn through, like an `SKEffectNode`'s Core
    /// Image filter. A blur spreads the image past the pixels the children cover. With a
    /// ``shader`` too, the node draws with its shader.
    public var filter: EffectFilter?

    /// SpriteKit's `shouldCenterFilter`: whether the filter is centered on the node's contents.
    /// Observed from SpriteKit with Gaussian blur, bump, vortex, pinch and zoom distortion and
    /// vignette filters, over contents on and off the node's origin and under a scaled and
    /// rotated node, a node draws the same either way. Every filter here also works on each
    /// pixel without regard to the image's position, so the value is only kept.
    public var shouldCenterFilter = true

    /// The grid distorting the image of the children, across the pixels they cover.
    public var warpGeometry: WarpGeometryGrid?

    public var subdivisionLevels = 2

    /// How the flattened image combines with what is behind it.
    public var blendMode: BlendMode = .alpha

    /// SpriteKit's hint to reuse the image while nothing changes. The image is redrawn every
    /// frame, so this has no effect.
    public var shouldRasterize = false

    /// A custom fragment shader that draws the flattened image, as SpriteKit's effect node
    /// shaders do: `u_texture` is the image, premultiplied, `v_tex_coord` runs from 0 to 1
    /// across it with y up, and `v_color_mix` is the node's alpha in every channel.
    public var shader: Shader?

    /// This node's values for its ``shader``'s attributes, by name.
    public var attributeValues: [String: ShaderValue] = [:]

    public func setValue(_ value: ShaderValue, forAttribute name: String) {
        attributeValues[name] = value
    }

    public func value(forAttribute name: String) -> ShaderValue? {
        attributeValues[name]
    }

    public override init() {
        super.init()
    }

    @export(interface)
    override func render(into context: inout RenderContext, parentTransform: Matrix3x3, parentAlpha: Float, parentZ: Float) {
        guard shouldEnableEffects, context.viewportSize.x > 0, context.viewportSize.y > 0,
              let toScene = context.viewTransform.inverse else {
            super.render(into: &context, parentTransform: parentTransform, parentAlpha: parentAlpha, parentZ: parentZ)
            return
        }
        guard !isHidden else { return }
        let order = context.effectCount
        context.effectCount += 1
        let world = parentTransform * localMatrix
        let groupAlpha = parentAlpha * alpha

        // The children draw at full opacity and their own depth into the layer.
        var inner = RenderContext(batcher: SpriteBatcher(sortMode: context.batcher.sortMode))
        inner.viewTransform = context.viewTransform
        inner.viewportSize = context.viewportSize
        inner.clip = context.clip
        inner.layers = context.layers
        inner.effectImages = context.effectImages
        inner.effectCount = context.effectCount
        inner.lights = context.lights
        inner.time = context.time
        inner.transform = world
        inner.alpha = 1
        inner.zPosition = 0
        draw(in: &inner)
        for child in children {
            child.render(into: &inner, parentTransform: world, parentAlpha: 1, parentZ: 0)
        }
        var layer = RenderLayer(frame: inner.batcher.makeFrame(viewTransform: context.viewTransform))
        context.layers = inner.layers
        context.effectImages = inner.effectImages
        context.effectCount = inner.effectCount
        // The image covers the children's pixels, so that a replace blend leaves the rest alone.
        let size = context.viewportSize
        guard let first = layer.frame.vertices.first?.position else { return }
        var low = first, high = first
        for vertex in layer.frame.vertices {
            low = Vector2(min(low.x, vertex.position.x), min(low.y, vertex.position.y))
            high = Vector2(max(high.x, vertex.position.x), max(high.y, vertex.position.y))
        }
        let contents = Rect(origin: low, size: high - low)
        Self.lightAsSpriteKit(&layer.frame, contents: contents, viewport: context.viewportSize)
        let reach = shader == nil ? filter?.reach ?? 0 : 0
        low = Vector2(max(0, low.x.rounded(.down) - reach), max(0, low.y.rounded(.down) - reach))
        high = Vector2(min(size.x, high.x.rounded(.up) + reach), min(size.y, high.y.rounded(.up) + reach))
        guard high.x > low.x, high.y > low.y else { return }
        let index = context.layers.count
        context.layers.append(layer)
        context.effectImages.append((index, contents.size, order))

        // A quad over those pixels shows the layer. Pixels run down from the top, so local y up
        // maps to pixel y down; the color carries the premultiplied group alpha.
        let bounds = Rect(x: low.x, y: low.y, width: high.x - low.x, height: high.y - low.y)
        context.transform = toScene * .translation(Vector2(bounds.minX, bounds.maxY)) * .scale(Vector2(1, -1))
        context.alpha = 1
        context.zPosition = parentZ + zPosition
        let enclosingClip = context.clip
        context.clip = nil
        let image = Texture(id: .layer(index), textureSize: size, region: bounds)
        let tint = Color(red: groupAlpha, green: groupAlpha, blue: groupAlpha, alpha: groupAlpha)
        let shading = shader.map { SpriteShader.custom($0.shading(attributeValues: attributeValues, time: context.time)) }
            ?? filter.map { SpriteShader.filter($0.imageFilter) }
        if let warpGeometry {
            // As in SpriteKit, the grid spans the image of the children, wherever the node is.
            context.submit(texture: image, warp: warpGeometry, subdivisionLevels: subdivisionLevels,
                rect: Rect(origin: .zero, size: bounds.size), color: tint, blendMode: blendMode,
                shader: shading ?? .standard)
        } else {
            context.submit(texture: image, size: bounds.size, anchorPoint: .zero, color: tint, blendMode: blendMode,
                shader: shading ?? .standard)
        }
        context.clip = enclosingClip
    }

    /// SpriteKit measures light distances as fractions of the image being drawn, made even by
    /// the aspect ratio of the last effect node drawn in the frame, counting parents before
    /// children, or of the screen without one. Images of another shape than that stretch
    /// distances across or down; this scales a frame's lighting to match. Measured from
    /// SpriteKit.
    static func stretchLighting(_ frame: inout SpriteFrame, imageSize size: Vector2, aspectRatio: Float) {
        let side = min(size.x, size.y)
        guard size.x > 0, size.y > 0, aspectRatio > 0, aspectRatio.isFinite else { return }
        let scale = Vector2(side / size.x * max(aspectRatio, 1), side / size.y * max(1 / aspectRatio, 1))
        guard scale != .one else { return }
        for index in frame.batches.indices {
            guard case var .lit(lighting) = frame.batches[index].shader else { continue }
            lighting.distanceScale = scale
            frame.batches[index].shader = .lit(lighting)
        }
    }

    /// SpriteKit lights an effect node's children in the image it draws them into, which covers
    /// just their bounds: lights keep their place as a fraction of the screen, put at the same
    /// fraction of that image, and shine from a height, and fall off over distances, scaled to
    /// the image's shorter side rather than the screen's. Measured from SpriteKit.
    static func lightAsSpriteKit(_ frame: inout SpriteFrame, contents: Rect, viewport: Vector2) {
        let screenSide = min(viewport.x, viewport.y)
        let imageSide = min(contents.width, contents.height)
        guard viewport.x > 0, viewport.y > 0, screenSide > 0, imageSide > 0 else { return }
        for index in frame.batches.indices {
            guard case var .lit(lighting) = frame.batches[index].shader else { continue }
            lighting.height *= imageSide / screenSide
            for light in lighting.lights.indices {
                let position = lighting.lights[light].position
                lighting.lights[light].position = contents.origin + position / viewport * contents.size
                lighting.lights[light].falloffRadius = lighting.lights[light].falloffRadius.map { $0 * imageSide / screenSide }
            }
            frame.batches[index].shader = .lit(lighting)
        }
    }
}

// In its own extension, so its witness table isn't `@export(interface)` as the class is: an
// Embedded app that makes a warpable emits a copy of it, which SpriteGraph's would clash with.
extension EffectNode: Warpable { }
