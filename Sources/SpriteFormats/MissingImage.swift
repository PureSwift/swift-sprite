//
//  MissingImage.swift
//  SpriteFormats
//

import SpriteCore

public extension SpriteKitSceneArchive {

    /// The image SpriteKit draws in place of one it can't find: a red cross on white inside a
    /// black frame, 128 pixels square, stretched to the node like any texture.
    static let missingImage: PixelBuffer = {
        let size = 128
        var image = PixelBuffer(width: size, height: size)
        let red: [UInt8] = [228, 32, 0]
        // Each stroke is a band about 29 pixels wide whose left edge runs from `start` at the
        // top to `end` at the bottom, measured from SpriteKit's image.
        let top: Float = 13.5, bottom: Float = 114.75
        let strokes: [(start: Float, end: Float, width: Float)] = [(16.95, 82.8, 29.6), (83.45, 15.7, 28.4)]
        let samples = 4
        for y in 0 ..< size {
            for x in 0 ..< size {
                let index = (y * size + x) * 4
                if x < 2 || y < 2 || x >= size - 2 || y >= size - 2 {
                    continue
                }
                if x < 4 || y < 4 || x >= size - 4 || y >= size - 4 {
                    image.pixels.replaceSubrange(index ..< index + 4, with: [0, 0, 0, 255])
                    continue
                }
                // Coverage of the cross from a grid of samples within the pixel.
                var covered = 0
                for sy in 0 ..< samples {
                    let py = Float(y) + (Float(sy) + 0.5) / Float(samples)
                    guard py >= top, py < bottom else { continue }
                    let t = (py - top) / (bottom - top)
                    for sx in 0 ..< samples {
                        let px = Float(x) + (Float(sx) + 0.5) / Float(samples)
                        let inside = strokes.contains { stroke in
                            (0 ..< stroke.width).contains(px - (stroke.start + (stroke.end - stroke.start) * t))
                        }
                        if inside {
                            covered += 1
                        }
                    }
                }
                let coverage = Float(covered) / Float(samples * samples)
                let blend = red.map { UInt8((Float($0) * coverage + 255 * (1 - coverage)).rounded()) }
                image.pixels.replaceSubrange(index ..< index + 4, with: blend + [255])
            }
        }
        return image
    }()
}
