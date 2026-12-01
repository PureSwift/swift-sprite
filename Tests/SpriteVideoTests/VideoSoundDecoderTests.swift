//
//  VideoSoundDecoderTests.swift
//  SpriteVideoTests
//

import Testing
@testable import SpriteVideo

/// The fixture `tone.mp4` has a second of a 441 Hz tone at an eighth of full scale, mono AAC at 44.1 kHz.
@Suite struct VideoSoundDecoderTests {

    func decodeAll(_ decoder: VideoSoundDecoder) throws -> (start: Double, samples: [Float]) {
        var start: Double?
        var samples: [Float] = []
        while let (time, chunk) = try decoder.next() {
            if start == nil { start = time }
            samples += chunk
        }
        return (start ?? -1, samples)
    }

    @Test func returnsNilForSilentVideos() throws {
        #expect(try VideoSoundDecoder(path: VideoDecoderTests.fixture("counter.mp4"), sampleRate: 48000, channels: 2) == nil)
    }

    @Test func resamplesTheSound() throws {
        let decoder = try #require(try VideoSoundDecoder(path: VideoDecoderTests.fixture("tone.mp4"),
            sampleRate: 48000, channels: 2))
        let (start, samples) = try decodeAll(decoder)
        #expect(abs(start) < 0.001)
        let frames = samples.count / 2
        #expect(abs(frames - 48000) < 200)
        // Mono plays in both channels.
        let left = stride(from: 0, to: samples.count, by: 2).map { samples[$0] }
        #expect(stride(from: 0, to: samples.count, by: 2).allSatisfy { samples[$0] == samples[$0 + 1] })
        #expect((left.max() ?? 0) > 0.1)
        // A 441 Hz tone crosses zero upward 441 times a second.
        let middle = Array(left[4800 ..< 43200])
        let crossings = zip(middle, middle.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        #expect(abs(Double(crossings) / 0.8 - 441) < 3)
    }

    @Test func seeksToATime() throws {
        let decoder = try #require(try VideoSoundDecoder(path: VideoDecoderTests.fixture("tone.mp4"),
            sampleRate: 48000, channels: 2))
        _ = try decoder.next()
        try decoder.seek(to: 0.5)
        let (start, samples) = try decodeAll(decoder)
        #expect(abs(start - 0.5) < 0.001)
        #expect(abs(samples.count / 2 - 24000) < 200)
    }
}
