//
//  FilterShading.swift
//  SpriteGLSL
//

import SpriteCore

/// Filters an effect node's image, as ``SpriteShader/filter(_:)`` does: a Gaussian blur along
/// one axis at a time, or a color transform.
public enum FilterShading {

    /// Where ``uniforms(for:alongY:textureSize:)``'s values go.
    public static let slots = [
        UniformSlot(name: "filter_parameters", offset: 0),
        UniformSlot(name: "filter_rows", offset: 4, count: 4),
        UniformSlot(name: "filter_bias", offset: 20),
        UniformSlot(name: "filter_power", offset: 24),
    ]

    /// The shader's uniforms for a pass over a texture `textureSize` pixels, as floats in the
    /// order of ``slots``, which is also the uniform block of `Shaders/filter.frag`: for a blur,
    /// along x or y.
    public static func uniforms(for filter: ImageFilter, alongY: Bool, textureSize: Vector2) -> [Float] {
        switch filter {
        case let .gaussianBlur(sigma):
            let step = alongY ? Vector2(0, 1 / max(textureSize.y, 1)) : Vector2(1 / max(textureSize.x, 1), 0)
            return [1, sigma, step.x, step.y] + floats(ColorTransform())
        case let .color(transform):
            return [0, 0, 0, 0] + floats(transform)
        }
    }

    /// The rows, bias and power, as the filter shaders' uniforms hold them.
    public static func floats(_ transform: ColorTransform) -> [Float] {
        var values: [Float] = []
        for row in transform.rows { values += [row.x, row.y, row.z, row.w] }
        let bias = transform.bias
        return values + [bias.x, bias.y, bias.z, bias.w, transform.power, 0, 0, 0]
    }
}
