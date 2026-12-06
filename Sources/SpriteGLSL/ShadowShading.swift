//
//  ShadowShading.swift
//  SpriteGLSL
//

import SpriteCore

/// Draws a light's shadows, as ``SpriteShader/shadow(_:)`` does: ``source`` reads the layer of
/// casters as `u_texture`, stored top row first, sampled with linear filtering, since casters'
/// edges are found between pixels.
public enum ShadowShading {

    /// Where ``uniforms(for:size:)``'s values go.
    public static let slots = [
        UniformSlot(name: "shadow_light", offset: 0),
        UniformSlot(name: "shadow_color", offset: 4),
        UniformSlot(name: "shadow_bounds", offset: 8),
    ]

    /// The shader's uniforms for a target `size` pixels, as floats in the order of ``slots``,
    /// which is also the uniform block of `Shaders/shadow.frag`.
    public static func uniforms(for shadow: ShadowCasting, size: Vector2) -> [Float] {
        let bounds = shadow.casterBounds
        return [shadow.lightPosition.x, shadow.lightPosition.y, size.x, size.y,
                shadow.color.red, shadow.color.green, shadow.color.blue, shadow.color.alpha,
                bounds.origin.x, bounds.origin.y, bounds.origin.x + bounds.size.x, bounds.origin.y + bounds.size.y]
    }
}
