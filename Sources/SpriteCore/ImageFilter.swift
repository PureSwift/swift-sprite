//
//  ImageFilter.swift
//  SpriteCore
//

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif

/// A filter applied to an offscreen image as it is drawn, as ``SpriteShader/filter(_:)``
/// draws it.
public enum ImageFilter: Hashable, Sendable {
    /// Blurs the image's premultiplied color with a Gaussian of this standard deviation, in
    /// pixels.
    case gaussianBlur(sigma: Float)
    /// Changes each pixel's color.
    case color(ColorTransform)
}

/// A change of each pixel's unpremultiplied color, clamped: the matrix times the color, plus the
/// bias, raised to the power.
public struct ColorTransform: Hashable, Sendable {

    /// Rows of the matrix, which multiplies red, green, blue and alpha.
    public var rows: [SIMD4<Float>]

    public var bias: SIMD4<Float>

    /// Raises red, green and blue to this power, after the matrix and the bias.
    public var power: Float

    public init(rows: [SIMD4<Float>] = ColorTransform.identityRows, bias: SIMD4<Float> = .zero, power: Float = 1) {
        self.rows = (0 ..< 4).map { $0 < rows.count ? rows[$0] : ColorTransform.identityRows[$0] }
        self.bias = bias
        self.power = power
    }

    public static let identityRows: [SIMD4<Float>] = [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]

    /// The color transformed, unpremultiplied.
    public func apply(to color: Color) -> Color {
        let input = SIMD4<Float>(color.red, color.green, color.blue, color.alpha)
        var output = SIMD4<Float>((rows[0] * input).sum(), (rows[1] * input).sum(), (rows[2] * input).sum(),
                                  (rows[3] * input).sum()) + bias
        output = output.clamped(lowerBound: .zero, upperBound: .one)
        func raise(_ value: Float) -> Float { power == 1 ? value : powf(value, power) }
        return Color(red: raise(output.x), green: raise(output.y), blue: raise(output.z), alpha: output.w)
    }
}
