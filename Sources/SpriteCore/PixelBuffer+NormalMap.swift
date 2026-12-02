//
//  PixelBuffer+NormalMap.swift
//  SpriteCore
//

public extension PixelBuffer {

    /// A normal map for lighting, made from this image as `SKTexture.generatingNormalMap()`
    /// makes one: ``generatingNormalMap(smoothness:contrast:)`` with a 3×3 Sobel kernel and
    /// a contrast of 1.5.
    func generatingNormalMap() -> PixelBuffer {
        normalMap(level: 1, contrast: 1.5)
    }

    /// A normal map for lighting, made from this image as
    /// `SKTexture.generatingNormalMap(withSmoothness:contrast:)` makes one.
    ///
    /// Each pixel's height is its luma, `0.3 r + 0.59 g + 0.11 b` of its unpremultiplied color,
    /// and pixels past the edges repeat the edge. Its slopes, times `contrast`, tilt the normal,
    /// so that light falls on the slopes facing it. `smoothness` chooses how far the slopes reach,
    /// in five steps of 0.2: a difference of the pixels either side, the 3×3 and 5×5 Sobel
    /// kernels, and, from 0.6 and from 0.8, averages over 7×7 and 9×9 pixels, as SpriteKit's do.
    /// Each normal is stored as `0.5 + n * alpha / 2` with the pixel's alpha, shortened by its
    /// alpha as SpriteKit stores it; lighting normalizes it again.
    func generatingNormalMap(smoothness: Float, contrast: Float) -> PixelBuffer {
        let level = smoothness >= 0.8 ? 4 : smoothness >= 0.6 ? 3 : smoothness >= 0.4 ? 2 : smoothness >= 0.2 ? 1 : 0
        return normalMap(level: level, contrast: contrast)
    }

    private func normalMap(level: Int, contrast: Float) -> PixelBuffer {
        guard width > 0, height > 0 else { return self }
        let rows = height, columns = width
        var heights = [Float](repeating: 0, count: rows * columns)
        for index in heights.indices {
            let i = index * 4
            guard pixels[i + 3] > 0 else { continue }
            let red: Float = 0.3 * Float(pixels[i]), green: Float = 0.59 * Float(pixels[i + 1])
            let blue: Float = 0.11 * Float(pixels[i + 2])
            heights[index] = (red + green + blue) / 255
        }
        func heightAt(_ x: Int, _ y: Int) -> Float {
            heights[min(max(y, 0), rows - 1) * columns + min(max(x, 0), columns - 1)]
        }
        let weights = Self.slopeWeights(level: level)
        let reach = weights.count - 1
        var output = pixels
        for y in 0 ..< rows {
            for x in 0 ..< width {
                // Slopes rightward and down the rows, each a weighted sum of differences
                // across the pixel.
                var right: Float = 0, down: Float = 0
                for across in 1 ... reach {
                    for along in -reach ... reach {
                        let weight = weights[across][abs(along)]
                        guard weight != 0 else { continue }
                        right += weight * (heightAt(x + across, y + along) - heightAt(x - across, y + along))
                        down += weight * (heightAt(x + along, y + across) - heightAt(x + along, y - across))
                    }
                }
                var normal = SIMD3<Float>(-right * contrast, down * contrast, 1)
                normal /= (normal * normal).sum().squareRoot()
                let i = (y * width + x) * 4
                let encoded = (0.5 + normal * (Float(pixels[i + 3]) / 255) / 2) * 255
                output[i] = UInt8(min(max(encoded.x, 0), 255))
                output[i + 1] = UInt8(min(max(encoded.y, 0), 255))
                output[i + 2] = UInt8(min(max(encoded.z, 0), 255))
            }
        }
        return PixelBuffer(width: width, height: height, pixels: output)
    }

    /// The weight of the difference between the pixels `across` either side, `along` the other
    /// way, indexed `[across][along]`.
    private static func slopeWeights(level: Int) -> [[Float]] {
        switch level {
        case 0:
            return [[0, 0], [0.5, 0]]
        case 1:
            return [[0, 0], [2, 1]]
        case 2:
            // The 5×5 Sobel kernel: a derivative of 2 and 1 times a smoothing of 6, 4 and 1.
            return [[0, 0, 0], [12, 8, 2], [6, 4, 1]]
        default:
            // Weights falling by one each pixel further out, normalized by their total.
            let reach = level
            var weights = [[Float]](repeating: [Float](repeating: 0, count: reach + 1), count: reach + 1)
            var total: Float = 0
            for across in 1 ... reach {
                for along in -reach ... reach {
                    let weight = Float(2 * reach + 1 - across - abs(along))
                    weights[across][abs(along)] = weight
                    total += 2 * weight
                }
            }
            return weights.map { $0.map { $0 / total } }
        }
    }
}
