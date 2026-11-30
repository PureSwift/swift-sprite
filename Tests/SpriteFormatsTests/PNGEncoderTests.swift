//
//  PNGEncoderTests.swift
//  SpriteFormatsTests
//

import Testing
import SpriteCore
@testable import SpriteFormats

@Suite struct PNGEncoderTests {

    @Test func roundTripsThroughTheDecoder() throws {
        var image = PixelBuffer(width: 3, height: 2)
        image.pixels = [255, 0, 0, 255,  0, 255, 0, 128,  0, 0, 255, 0,
                        10, 20, 30, 40,  50, 60, 70, 80,  90, 100, 110, 120]
        #expect(try PixelBuffer(png: image.pngData()) == image)
    }

    @Test func splitsLargeImagesIntoStoredBlocks() throws {
        // 200 rows of 401 bytes exceed one 65,535-byte stored block.
        let pixels = (0 ..< 200 * 100 * 4).map { UInt8(truncatingIfNeeded: $0 &* 31) }
        let image = PixelBuffer(width: 100, height: 200, pixels: pixels)
        #expect(try PixelBuffer(png: image.pngData()) == image)
    }

    @Test func decodesFixtureAfterReencoding() throws {
        let image = try PixelBuffer(png: Fixtures.bytes("PNG/rgba8-interlaced.png"))
        #expect(try PixelBuffer(png: image.pngData()) == image)
    }
}
