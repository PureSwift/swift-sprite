//
//  LitSpriteShading.swift
//  SpriteGLSL
//

import SpriteMath
import SpriteCore

/// Lights a sprite with up to ``Lighting/maximumLights`` lights and an optional normal map, as
/// ``SpriteShader/lit(_:)`` draws. ``source`` samples the normal map as `lit_normal`.
public enum LitSpriteShading {

    /// The sampler the normal map is bound to.
    public static let normalSampler = "lit_normal"

    /// Where ``uniforms(for:)``'s values go.
    public static let slots = [
        UniformSlot(name: "lit_ambient", offset: 0),
        UniformSlot(name: "lit_lights", offset: 4, count: 2 * Lighting.maximumLights),
        UniformSlot(name: "lit_normal_mapping", offset: 68),
        UniformSlot(name: "lit_parameters", offset: 72),
        UniformSlot(name: "lit_distance_scale", offset: 76),
    ]

    /// The shader's uniforms, as floats in the order of ``slots``,
    /// which is also the uniform block of `Shaders/lit-sprite.frag`.
    public static func uniforms(for lighting: Lighting) -> [Float] {
        var values = [lighting.ambient.red, lighting.ambient.green, lighting.ambient.blue, lighting.height]
        for index in 0 ..< Lighting.maximumLights {
            if index < lighting.lights.count {
                let light = lighting.lights[index]
                values += [light.position.x, light.position.y, light.falloffRadius ?? 0, 0,
                           light.color.red, light.color.green, light.color.blue, 0]
            } else {
                values += [0, 0, 0, 0, 0, 0, 0, 0]
            }
        }
        // The whole normal map covers the sprite's texture region.
        let sprite = lighting.textureRect
        let normal = lighting.normalTexture?.uvRect ?? .unit
        let scale = Vector2(sprite.size.x > 0 ? normal.size.x / sprite.size.x : 1,
                            sprite.size.y > 0 ? normal.size.y / sprite.size.y : 1)
        values += [scale.x, scale.y, normal.origin.x - sprite.origin.x * scale.x,
                   normal.origin.y - sprite.origin.y * scale.y]
        values += [Math.cos(lighting.rotation), Math.sin(lighting.rotation), Float(lighting.lights.count),
                   lighting.normalTexture == nil ? 0 : 1]
        values += [lighting.distanceScale.x, lighting.distanceScale.y, 0, 0]
        return values
    }
}
