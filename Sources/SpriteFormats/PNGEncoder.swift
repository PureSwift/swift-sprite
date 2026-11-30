//
//  PNGEncoder.swift
//  SpriteFormats
//

import SpriteCore

/// Writes ``PixelBuffer``s as 8-bit RGBA PNG files.
///
/// Image data is stored in uncompressed DEFLATE blocks: files are larger than
/// compressed output but valid for any PNG reader. Intended for screenshots and tests.
public enum PNGEncoder {

    public static func encode(_ image: PixelBuffer) -> [UInt8] {
        var output: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        var header: [UInt8] = []
        header.appendBigEndian(UInt32(image.width))
        header.appendBigEndian(UInt32(image.height))
        // Bit depth 8, color type 6 (RGBA), deflate, adaptive filtering, no interlace.
        header += [8, 6, 0, 0, 0]
        appendChunk("IHDR", header, to: &output)

        // Each scanline is prefixed with filter type 0 (none).
        let rowBytes = image.width * 4
        var scanlines: [UInt8] = []
        scanlines.reserveCapacity((rowBytes + 1) * image.height)
        for row in 0 ..< image.height {
            scanlines.append(0)
            scanlines += image.pixels[row * rowBytes ..< (row + 1) * rowBytes]
        }
        appendChunk("IDAT", zlibStored(scanlines), to: &output)
        appendChunk("IEND", [], to: &output)
        return output
    }

    private static func appendChunk(_ type: String, _ data: [UInt8], to output: inout [UInt8]) {
        output.appendBigEndian(UInt32(data.count))
        let body = Array(type.utf8) + data
        output += body
        output.appendBigEndian(crc32(body))
    }

    /// A zlib stream of stored (uncompressed) DEFLATE blocks.
    private static func zlibStored(_ data: [UInt8]) -> [UInt8] {
        var output: [UInt8] = [0x78, 0x01]
        var offset = 0
        repeat {
            let count = min(65_535, data.count - offset)
            let isFinal = offset + count == data.count
            output.append(isFinal ? 1 : 0)
            output.append(UInt8(count & 0xFF)); output.append(UInt8(count >> 8))
            output.append(UInt8(~count & 0xFF)); output.append(UInt8((~count >> 8) & 0xFF))
            output += data[offset ..< offset + count]
            offset += count
        } while offset < data.count
        output.appendBigEndian(adler32(data))
        return output
    }

    private static let crcTable: [UInt32] = (0 ..< 256).map { index in
        var value = UInt32(index)
        for _ in 0 ..< 8 { value = value & 1 == 1 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1 }
        return value
    }

    private static func crc32(_ bytes: [UInt8]) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in bytes { crc = crcTable[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8) }
        return ~crc
    }

    private static func adler32(_ bytes: [UInt8]) -> UInt32 {
        var a: UInt32 = 1, b: UInt32 = 0
        // 5552 is the largest block length before the sums can overflow 32 bits.
        var index = 0
        while index < bytes.count {
            let end = min(index + 5552, bytes.count)
            for byte in bytes[index ..< end] { a += UInt32(byte); b += a }
            a %= 65_521; b %= 65_521
            index = end
        }
        return b << 16 | a
    }
}

public extension PixelBuffer {

    /// Encodes the image as an RGBA PNG.
    func pngData() -> [UInt8] {
        PNGEncoder.encode(self)
    }
}

private extension Array where Element == UInt8 {

    mutating func appendBigEndian(_ value: UInt32) {
        append(contentsOf: [UInt8(value >> 24), UInt8((value >> 16) & 0xFF), UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF)])
    }
}
