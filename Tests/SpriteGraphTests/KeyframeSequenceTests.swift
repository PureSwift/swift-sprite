//
//  KeyframeSequenceTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Keyframe sequences, against values measured from SpriteKit's `SKKeyframeSequence.sample(atTime:)`.
@Suite struct KeyframeSequenceTests {

    private static let times: [Float] = [-0.5, -0.1, 0, 0.1, 0.2, 0.25, 0.3, 0.4, 0.5, 0.6, 0.7, 0.75, 0.8, 0.9, 1,
                                         1.1, 1.25, 1.5, 1.75, 2, 2.3, 3.1]

    private func sequence(_ values: [Float], _ times: [Float], _ interpolation: KeyframeSequence<Float>.InterpolationMode,
                          _ repeating: KeyframeSequence<Float>.RepeatMode) -> KeyframeSequence<Float> {
        KeyframeSequence(zip(times, values).map { (time: $0, value: $1) }, interpolationMode: interpolation,
                         repeatMode: repeating)
    }

    private func expect(_ sequence: KeyframeSequence<Float>, _ expected: [Float],
                        sourceLocation: SourceLocation = #_sourceLocation) {
        for (time, value) in zip(Self.times, expected) {
            #expect(abs(sequence.value(at: time) - value) < 1e-3, "at \(time)", sourceLocation: sourceLocation)
        }
    }

    private let uneven: ([Float], [Float]) = ([0, 1, 0, 4], [0, 0.25, 0.5, 1])
    private let inset: ([Float], [Float]) = ([2, 6, 3], [0.2, 0.5, 0.8])

    @Test func splinesAreFlatAtTheEndsAndWeightSlopesByInterval() {
        expect(sequence(uneven.0, uneven.1, .spline, .clamp), [
            0, 0, 0, 0.352, 0.896, 1, 0.8747, 0.256, 0, 0.5013, 1.504, 2.0833, 2.656, 3.6053, 4,
            4, 4, 4, 4, 4, 4, 4,
        ])
        expect(sequence([1, 3], [0, 1], .spline, .clamp), [
            1, 1, 1, 1.056, 1.208, 1.3125, 1.432, 1.704, 2, 2.296, 2.568, 2.6875, 2.792, 2.944, 3,
            3, 3, 3, 3, 3, 3, 3,
        ])
    }

    @Test func stepsHoldTheLatestKeyframe() {
        expect(sequence(uneven.0, uneven.1, .step, .clamp), [
            0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4,
        ])
        expect(sequence(inset.0, inset.1, .step, .loop), [
            2, 6, 2, 2, 2, 2, 2, 2, 6, 6, 6, 6, 2, 2, 2, 2, 2, 6, 2, 2, 6, 6,
        ])
    }

    @Test func loopsWrapAtTheLastKeyframe() {
        expect(sequence(inset.0, inset.1, .linear, .loop), [
            3.3333, 4, 2, 2, 2, 2.6667, 3.3333, 4.6667, 6, 5, 4, 3.5, 2, 2, 2, 3.3333, 5.3333, 4, 2, 4.6667, 4, 4,
        ])
        expect(sequence(inset.0, inset.1, .spline, .loop), [
            3, 3.8148, 2, 2, 2, 2.2847, 3, 4.8889, 6, 5.2963, 3.8148, 3.2338, 2, 2, 2, 3, 5.6458, 3.8148, 2, 4.8889,
            3.8148, 3.8148,
        ])
        expect(sequence(uneven.0, uneven.1, .spline, .loop), [
            0, 3.6053, 0, 0.352, 0.896, 1, 0.8747, 0.256, 0, 0.5013, 1.504, 2.0833, 2.656, 3.6053, 0, 0.352, 1, 0,
            2.0833, 0, 0.8747, 0.352,
        ])
        expect(sequence([5], [0.4], .spline, .loop), Array(repeating: 5, count: Self.times.count))
    }

    @Test func linearClampingIsTheDefault() {
        let sequence = KeyframeSequence<Float>([(0.2, 2), (0.5, 6), (0.8, 3)])
        #expect(sequence.interpolationMode == .linear && sequence.repeatMode == .clamp)
        expect(sequence, [2, 2, 2, 2, 2, 2.6667, 3.3333, 4.6667, 6, 5, 4, 3.5, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3])
    }

    @Test func colorsInterpolateEachChannelWithoutClamping() {
        let sequence = KeyframeSequence<Color>([
            (0, Color(red: 0, green: 1, blue: 0.5)), (0.5, Color(red: 0.9, green: 0.05, blue: 0.5)),
            (1, Color(red: 1, green: 0, blue: 0.5)),
        ], interpolationMode: .spline)
        // SpriteKit's samples, which overshoot past 1 and below 0 and draw wrapped.
        let expected: [(Float, SIMD3<Float>)] = [
            (0.25, [0.3875, 0.5875, 0.5]), (0.6, [0.9744, -0.0192, 0.5]), (0.75, [1.0125, -0.0375, 0.5]),
            (0.9, [1.0056, -0.0108, 0.5]),
        ]
        for (time, channels) in expected {
            let color = sequence.value(at: time)
            let difference = SIMD3(color.red, color.green, color.blue) - channels
            #expect(max(abs(difference.min()), abs(difference.max())) < 1e-3, "at \(time): \(color)")
            #expect(color.alpha == 1)
        }
    }
}
