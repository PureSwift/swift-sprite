//
//  KeyframeSequence.swift
//  SpriteGraph
//

import SpriteCore

/// Value that keyframe sequences can interpolate.
nonisolated public protocol Interpolatable: Sendable {
    static func interpolate(_ a: Self, _ b: Self, fraction: Float) -> Self
    /// The sum of four values, each scaled by its weight, for spline interpolation.
    static func combine(_ a: Self, _ b: Self, _ c: Self, _ d: Self, weights: SIMD4<Float>) -> Self
}

nonisolated extension Float: Interpolatable {
    public static func interpolate(_ a: Float, _ b: Float, fraction: Float) -> Float {
        a + (b - a) * fraction
    }

    public static func combine(_ a: Float, _ b: Float, _ c: Float, _ d: Float, weights: SIMD4<Float>) -> Float {
        (SIMD4(a, b, c, d) * weights).sum()
    }
}

nonisolated extension SIMD2: Interpolatable where Scalar == Float {
    public static func interpolate(_ a: SIMD2<Float>, _ b: SIMD2<Float>, fraction: Float) -> SIMD2<Float> {
        a + (b - a) * fraction
    }

    public static func combine(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>, _ d: SIMD2<Float>,
                               weights: SIMD4<Float>) -> SIMD2<Float> {
        a * weights.x + b * weights.y + c * weights.z + d * weights.w
    }
}

nonisolated extension Color: Interpolatable {
    public static func interpolate(_ a: Color, _ b: Color, fraction: Float) -> Color {
        a.mix(with: b, fraction: fraction)
    }

    public static func combine(_ a: Color, _ b: Color, _ c: Color, _ d: Color, weights: SIMD4<Float>) -> Color {
        func channel(_ value: (Color) -> Float) -> Float {
            (SIMD4(value(a), value(b), value(c), value(d)) * weights).sum()
        }
        return Color(red: channel { $0.red }, green: channel { $0.green }, blue: channel { $0.blue }, alpha: channel { $0.alpha })
    }
}

/// Values keyed by time, sampled like `SKKeyframeSequence`.
///
/// ```swift
/// emitter.particleColorSequence = KeyframeSequence([
///     (0, .white), (0.5, .yellow), (1, Color(red: 1, green: 0, blue: 0, alpha: 0)),
/// ])
/// ```
nonisolated public struct KeyframeSequence<Value: Interpolatable>: Sendable {

    /// How values between keyframes are found, as in `SKInterpolationMode`.
    nonisolated public enum InterpolationMode: Sendable {
        /// Straight lines between keyframes.
        case linear
        /// A cubic curve through the keyframes, flat at the first and last. At each other
        /// keyframe its slope, per keyframe interval, is the changes to its neighbors averaged
        /// with each weighted by the other interval's length, as SpriteKit's is.
        case spline
        /// The value of the latest keyframe at or before the time.
        case step
    }

    /// What times past the last keyframe sample, as in `SKRepeatMode`.
    nonisolated public enum RepeatMode: Sendable {
        /// The first keyframe's value before it and the last's after it.
        case clamp
        /// Time wraps to zero at the last keyframe's time, before and after.
        case loop
    }

    nonisolated public struct Keyframe: Sendable {
        public var time: Float
        public var value: Value

        public init(time: Float, value: Value) {
            self.time = time
            self.value = value
        }
    }

    /// Keyframes sorted by time.
    public private(set) var keyframes: [Keyframe]

    public var interpolationMode: InterpolationMode

    public var repeatMode: RepeatMode

    public init(_ keyframes: [Keyframe], interpolationMode: InterpolationMode = .linear, repeatMode: RepeatMode = .clamp) {
        precondition(!keyframes.isEmpty, "A keyframe sequence needs at least one keyframe")
        self.keyframes = keyframes.sorted { $0.time < $1.time }
        self.interpolationMode = interpolationMode
        self.repeatMode = repeatMode
    }

    public init(_ pairs: [(time: Float, value: Value)], interpolationMode: InterpolationMode = .linear,
                repeatMode: RepeatMode = .clamp) {
        self.init(pairs.map { Keyframe(time: $0.time, value: $0.value) }, interpolationMode: interpolationMode,
                  repeatMode: repeatMode)
    }

    /// Value at `time`.
    public func value(at time: Float) -> Value {
        guard let first = keyframes.first, let last = keyframes.last else {
            preconditionFailure("Empty keyframe sequence")
        }
        var time = time
        if repeatMode == .loop, last.time > 0, time.isFinite {
            time -= (time / last.time).rounded(.down) * last.time
        }
        if time < first.time { return first.value }
        if time >= last.time { return last.value }
        // Few keyframes are typical, so a linear scan is fastest.
        var index = 1
        while keyframes[index].time <= time { index += 1 }
        let a = keyframes[index - 1], b = keyframes[index]
        let span = b.time - a.time
        let fraction = span > 0 ? (time - a.time) / span : 1
        switch interpolationMode {
        case .linear:
            return Value.interpolate(a.value, b.value, fraction: fraction)
        case .step:
            return a.value
        case .spline:
            return spline(after: index - 1, fraction: fraction)
        }
    }

    /// The Hermite curve from keyframe `i` to the next, as a weighting of the keyframes
    /// either side of it.
    private func spline(after i: Int, fraction f: Float) -> Value {
        let f2 = f * f, f3 = f2 * f
        let h00 = 2 * f3 - 3 * f2 + 1, h10 = f3 - 2 * f2 + f
        let h01 = -2 * f3 + 3 * f2, h11 = f3 - f2
        /// The weights of a keyframe's slope on the keyframes before and after it, or zero for
        /// the first and last keyframes, whose slopes are flat.
        func slopeWeights(at k: Int) -> (before: Float, after: Float) {
            guard k > 0, k < keyframes.count - 1 else { return (0, 0) }
            let left = keyframes[k].time - keyframes[k - 1].time
            let right = keyframes[k + 1].time - keyframes[k].time
            guard left + right > 0 else { return (0, 0) }
            return (right / (left + right), left / (left + right))
        }
        // A slope is before * (p[k] - p[k-1]) + after * (p[k+1] - p[k]).
        let (aBefore, aAfter) = slopeWeights(at: i)
        let (bBefore, bAfter) = slopeWeights(at: i + 1)
        let previous = keyframes[max(i - 1, 0)].value
        let next = keyframes[min(i + 2, keyframes.count - 1)].value
        let weights = SIMD4<Float>(
            -h10 * aBefore,
            h00 + h10 * (aBefore - aAfter) - h11 * bBefore,
            h01 + h10 * aAfter + h11 * (bBefore - bAfter),
            h11 * bAfter)
        return Value.combine(previous, keyframes[i].value, keyframes[i + 1].value, next, weights: weights)
    }
}

nonisolated extension KeyframeSequence.Keyframe: Equatable where Value: Equatable {}

nonisolated extension KeyframeSequence: Equatable where Value: Equatable {}
