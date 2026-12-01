//
//  VideoDecoderTests.swift
//  SpriteVideoTests
//

import Foundation
import Testing
import SpriteCore
@testable import SpriteVideo

/// The fixture `counter.mp4` is 32 × 16 pixels and one second long at 10 frames a second; its
/// top half is blue, and its bottom half is green 128 with red 25 times the frame's number.
@Suite struct VideoDecoderTests {

    static func fixture(_ name: String) throws -> String {
        try #require(Bundle.module.path(forResource: name, ofType: nil, inDirectory: "Fixtures"))
    }

    func frameNumber(_ pixels: PixelBuffer) -> Int {
        let bottom = pixels[16, 12]
        return Int((bottom.red * 255 / 25).rounded())
    }

    @Test func readsTheVideosSizeAndLength() throws {
        let decoder = try VideoDecoder(path: Self.fixture("counter.mp4"))
        #expect(decoder.width == 32)
        #expect(decoder.height == 16)
        #expect(decoder.displaySize == [32, 16])
        #expect(abs(decoder.duration - 1) < 1e-6)
    }

    @Test func widensNonSquarePixels() throws {
        let decoder = try VideoDecoder(path: Self.fixture("wide.mp4"))
        #expect(decoder.width == 16)
        #expect(decoder.displaySize == [32, 16])
    }

    @Test func convertsColorsAsSpriteKitDoes() throws {
        let decoder = try VideoDecoder(path: Self.fixture("counter.mp4"))
        let pixels = try #require(try decoder.frame(at: 0))
        func bytes(_ x: Int, _ y: Int) -> [UInt8] {
            Array(pixels.pixels[(y * pixels.width + x) * 4 ..< (y * pixels.width + x) * 4 + 4])
        }
        // As SpriteKit shows the fixture's first frame.
        #expect(bytes(16, 3) == [0, 0, 255, 255])
        #expect(bytes(16, 12) == [1, 129, 0, 255])
    }

    @Test func showsTheFrameDueAtATime() throws {
        let decoder = try VideoDecoder(path: Self.fixture("counter.mp4"))
        #expect(try decoder.frame(at: 0).map(frameNumber) == 0)
        #expect(try decoder.frame(at: 0.05) == nil)
        #expect(try decoder.frame(at: 0.1).map(frameNumber) == 1)
        #expect(try decoder.frame(at: 0.45).map(frameNumber) == 4)
        #expect(try decoder.frame(at: 0.95).map(frameNumber) == 9)
        // Past the end, the last frame stays.
        #expect(try decoder.frame(at: 3) == nil)
    }

    @Test func seeksBack() throws {
        let decoder = try VideoDecoder(path: Self.fixture("counter.mp4"))
        _ = try decoder.frame(at: 0.85)
        #expect(try decoder.frame(at: 0.25).map(frameNumber) == 2)
        #expect(try decoder.frame(at: 0.7).map(frameNumber) == 7)
    }

    @Test func throwsForMissingFiles() {
        #expect(throws: VideoError.self) { try VideoDecoder(path: "/nonexistent/video.mp4") }
    }
}
