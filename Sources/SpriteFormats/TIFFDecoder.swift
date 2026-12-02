//
//  TIFFDecoder.swift
//  SpriteFormats
//

import SpriteCore

/// Decodes the uncompressed TIFF images SpriteKit stores in archived textures to straight-alpha
/// RGBA8 ``PixelBuffer``s.
///
/// SpriteKit writes a texture made from an image or from pixel data as one image of 8-bit RGBA
/// samples with premultiplied alpha, top row first, in strips. Either byte order, gray or RGB,
/// with or without alpha, is read; compressed, tiled, planar and deeper images are not.
public enum TIFFDecoder {

    public enum Error: Swift.Error, Equatable, Sendable {
        case invalidSignature
        case truncated
        /// A layout this decoder doesn't read, such as compression.
        case unsupported(String)
    }

    /// Whether data starts with a TIFF signature, in either byte order.
    public static func isTIFF(_ data: [UInt8]) -> Bool {
        data.starts(with: [0x4D, 0x4D, 0x00, 0x2A]) || data.starts(with: [0x49, 0x49, 0x2A, 0x00])
    }

    /// The largest image decoded, in pixels, so a damaged header can't ask for gigabytes.
    static let maximumPixels = 1 << 26

    public static func decode(_ data: [UInt8]) throws(Error) -> PixelBuffer {
        guard isTIFF(data) else { throw .invalidSignature }
        let bigEndian = data[0] == 0x4D
        func integer(_ offset: Int, _ size: Int) throws(Error) -> Int {
            guard offset >= 0, offset + size <= data.count else { throw .truncated }
            var value = 0
            for index in 0 ..< size {
                value |= Int(data[offset + (bigEndian ? size - 1 - index : index)]) << (8 * index)
            }
            return value
        }
        // The first image's tags, each as its list of values.
        let directory = try integer(4, 4)
        let count = try integer(directory, 2)
        var tags: [Int: [Int]] = [:]
        for index in 0 ..< count {
            let entry = directory + 2 + index * 12
            let tag = try integer(entry, 2), type = try integer(entry + 2, 2), values = try integer(entry + 4, 4)
            let size: Int
            switch type {
            case 1, 2, 6, 7: size = 1
            case 3, 8: size = 2
            case 4, 9: size = 4
            default: continue
            }
            guard values <= 1 << 20 else { throw .unsupported("Tag \(tag) holds too many values") }
            let start = values * size <= 4 ? entry + 8 : try integer(entry + 8, 4)
            var list: [Int] = []
            list.reserveCapacity(values)
            for value in 0 ..< values { list.append(try integer(start + value * size, size)) }
            tags[tag] = list
        }
        func value(_ tag: Int, default fallback: Int? = nil) throws(Error) -> Int {
            if let value = tags[tag]?.first { return value }
            guard let fallback else { throw .unsupported("Missing tag \(tag)") }
            return fallback
        }
        let width = try value(256), height = try value(257)
        guard width > 0, height > 0, width * height <= maximumPixels else { throw .unsupported("Image size") }
        guard try value(259, default: 1) == 1 else { throw .unsupported("Compression") }
        guard try value(284, default: 1) == 1 else { throw .unsupported("Planar samples") }
        guard tags[322] == nil else { throw .unsupported("Tiles") }
        let samples = try value(277, default: 1)
        guard tags[258, default: [1]].allSatisfy({ $0 == 8 }) else { throw .unsupported("Bits per sample") }
        let photometric = try value(262)
        let colors: Int
        switch photometric {
        case 0, 1: colors = 1
        case 2: colors = 3
        default: throw .unsupported("Photometric interpretation \(photometric)")
        }
        guard samples >= colors else { throw .unsupported("Samples per pixel") }
        // The first extra sample is alpha, premultiplied unless marked unassociated.
        let extra = tags[338] ?? []
        let hasAlpha = samples > colors && (extra.first ?? 1) != 0
        let premultiplied = hasAlpha && extra.first != 2
        let offsets = tags[273] ?? [], lengths = tags[279] ?? []
        guard !offsets.isEmpty, offsets.count == lengths.count else { throw .unsupported("Strips") }
        // The strips, in order, hold the rows.
        var stored: [UInt8] = []
        let needed = width * height * samples
        stored.reserveCapacity(needed)
        for (offset, length) in zip(offsets, lengths) where stored.count < needed {
            guard offset >= 0, length >= 0, offset + length <= data.count else { throw .truncated }
            stored += data[offset ..< offset + min(length, needed - stored.count)]
        }
        guard stored.count == needed else { throw .truncated }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for pixel in 0 ..< width * height {
            let source = pixel * samples, target = pixel * 4
            let alpha = hasAlpha ? Int(stored[source + colors]) : 255
            for channel in 0 ..< 3 {
                var level = Int(stored[source + (colors == 1 ? 0 : channel)])
                if photometric == 0 { level = 255 - level }
                if premultiplied { level = alpha == 0 ? 0 : min(255, (level * 255 + alpha / 2) / alpha) }
                pixels[target + channel] = UInt8(level)
            }
            pixels[target + 3] = UInt8(alpha)
        }
        // Rows run top first unless the orientation says otherwise.
        let orientation = try value(274, default: 1)
        guard orientation == 1 || orientation == 4 else { throw .unsupported("Orientation \(orientation)") }
        var image = PixelBuffer(width: width, height: height, pixels: pixels)
        if orientation == 4 {
            let pitch = width * 4
            image.pixels = (0 ..< height).reversed().flatMap { row in pixels[row * pitch ..< (row + 1) * pitch] }
        }
        return image
    }
}
