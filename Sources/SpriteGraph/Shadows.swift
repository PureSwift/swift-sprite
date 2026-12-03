//
//  Shadows.swift
//  SpriteGraph
//

import SpriteCore

/// A light's shadows this frame: the layer holding its casters, and how to shade them.
nonisolated struct SceneShadow {
    var layer: Int
    var casting: ShadowCasting
}

extension Scene {

    /// The shadows of each enabled light with a visible shadow color. Each light's casters are
    /// drawn opaque into a layer appended to `layers`.
    ///
    /// Casters inside effect nodes don't cast shadows.
    func gatherShadows(view: Matrix3x3, viewport: Vector2, layers: inout [RenderLayer]) -> [SceneShadow] {
        nonisolated struct Caster {
            var sprite: Sprite
            var transform: Matrix3x3
        }
        var lights: [(light: LightNode, position: Vector2)] = []
        var casters: [Caster] = []
        func visit(_ node: Node, transform: Matrix3x3) {
            guard !node.isHidden else { return }
            let world = transform * node.localMatrix
            if let light = node as? LightNode, light.isEnabled, light.shadowColor.alpha > 0 {
                lights.append((light, (view * world).transform(point: .zero)))
            }
            if let sprite = node as? Sprite, sprite.shadowCastBitMask != 0 {
                casters.append(Caster(sprite: sprite, transform: world))
            }
            if let effect = node as? EffectNode, effect.shouldEnableEffects { return }
            for child in node.children { visit(child, transform: world) }
        }
        for child in children { visit(child, transform: .identity) }

        var shadows: [SceneShadow] = []
        for (light, position) in lights {
            let casting = casters.filter { $0.sprite.shadowCastBitMask & light.categoryBitMask != 0 }
            guard !casting.isEmpty else { continue }
            var batcher = SpriteBatcher(sortMode: .preserveOrder)
            for caster in casting {
                let sprite = caster.sprite
                batcher.submit(SpriteQuad(texture: sprite.texture ?? .none, transform: caster.transform, size: sprite.size,
                    anchorPoint: sprite.anchorPoint))
            }
            let frame = batcher.makeFrame(viewTransform: view)
            guard let corner = frame.vertices.first?.position else { continue }
            var low = corner, high = corner
            for vertex in frame.vertices {
                low = Vector2(min(low.x, vertex.position.x), min(low.y, vertex.position.y))
                high = Vector2(max(high.x, vertex.position.x), max(high.y, vertex.position.y))
            }
            shadows.append(SceneShadow(layer: layers.count,
                casting: ShadowCasting(lightPosition: position, color: light.shadowColor,
                                       casterBounds: Rect(origin: low, size: high - low))))
            layers.append(RenderLayer(frame: frame))
        }
        return shadows
    }
}

nonisolated extension RenderContext {

    /// Draws the frame's shadows over the render target, after everything at a z position of
    /// `0` or below and before everything above: SpriteKit shades the same, wherever the casters
    /// are.
    mutating func drawShadows() {
        guard !shadows.isEmpty, let toScene = viewTransform.inverse else { return }
        let saved = (transform, alpha, clip, zPosition)
        transform = toScene * .translation(Vector2(0, viewportSize.y)) * .scale(Vector2(1, -1))
        alpha = 1
        clip = nil
        zPosition = .leastNonzeroMagnitude
        for shadow in shadows {
            submit(texture: Texture(id: .layer(shadow.layer), textureSize: viewportSize,
                                    region: Rect(origin: .zero, size: viewportSize)),
                   size: viewportSize, anchorPoint: .zero, shader: .shadow(shadow.casting))
        }
        (transform, alpha, clip, zPosition) = saved
    }
}
