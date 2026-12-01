//
//  EffectFilter.swift
//  SpriteGraph
//

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif
import SpriteCore

/// A filter an ``EffectNode`` draws its children's image through, standing in for the Core
/// Image filter of the same name on an `SKEffectNode`.
///
/// Each was measured from SpriteKit, which runs Core Image on the image's sRGB values without
/// color management: color filters work on unpremultiplied color and clamp the result.
public enum EffectFilter: Hashable, Sendable {
    /// `CIGaussianBlur`: a Gaussian blur whose standard deviation is half the radius, in pixels.
    /// The image grows by three standard deviations each way.
    case gaussianBlur(radius: Float)
    /// `CIColorControls`: mixes each color with its Rec. 709 luma by the saturation, scales the
    /// distance from one half by the contrast, then adds the brightness.
    case colorControls(saturation: Float = 1, brightness: Float = 0, contrast: Float = 1)
    /// `CIColorInvert`: each color component taken from one.
    case colorInvert
    /// `CIExposureAdjust`: colors multiplied by 2 to the power `ev`.
    case exposureAdjust(ev: Float)
    /// `CIGammaAdjust`: colors raised to a power.
    case gammaAdjust(power: Float)
    /// `CIColorMatrix`: each output component is its vector's dot product with the color, plus
    /// the bias.
    case colorMatrix(red: SIMD4<Float> = [1, 0, 0, 0], green: SIMD4<Float> = [0, 1, 0, 0],
                     blue: SIMD4<Float> = [0, 0, 1, 0], alpha: SIMD4<Float> = [0, 0, 0, 1], bias: SIMD4<Float> = .zero)

    /// How the frame describes the filter.
    public var imageFilter: ImageFilter {
        switch self {
        case let .gaussianBlur(radius):
            return .gaussianBlur(sigma: max(0, radius) / 2)
        case let .colorControls(saturation, brightness, contrast):
            // Saturation, then contrast, then brightness, as one matrix and bias.
            let luma = SIMD4<Float>(0.2126, 0.7152, 0.0722, 0)
            var rows: [SIMD4<Float>] = []
            for channel in 0 ..< 3 {
                var row = luma * (1 - saturation)
                row[channel] += saturation
                rows.append(row * contrast)
            }
            let offset = 0.5 * (1 - contrast) + brightness
            return .color(ColorTransform(rows: rows + [[0, 0, 0, 1]], bias: [offset, offset, offset, 0]))
        case .colorInvert:
            return .color(ColorTransform(rows: [[-1, 0, 0, 0], [0, -1, 0, 0], [0, 0, -1, 0], [0, 0, 0, 1]],
                bias: [1, 1, 1, 0]))
        case let .exposureAdjust(ev):
            let scale = powf(2, ev)
            return .color(ColorTransform(rows: [[scale, 0, 0, 0], [0, scale, 0, 0], [0, 0, scale, 0], [0, 0, 0, 1]]))
        case let .gammaAdjust(power):
            return .color(ColorTransform(power: power))
        case let .colorMatrix(red, green, blue, alpha, bias):
            return .color(ColorTransform(rows: [red, green, blue, alpha], bias: bias))
        }
    }

    /// How far the filter spreads the image, in pixels each way.
    public var reach: Float {
        if case let .gaussianBlur(radius) = self { return (max(0, radius) / 2 * 3).rounded(.up) }
        return 0
    }
}
