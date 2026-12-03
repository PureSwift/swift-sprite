//
//  Support.swift
//  Physics2DTests
//

import Physics2D

/// A seeded generator, so a failure names the case that failed and runs
/// the same again. xorshift64*.
struct Random {

    var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9e37_79b9_7f4a_7c15 : seed
    }

    mutating func next() -> UInt64 {
        state ^= state >> 12
        state ^= state << 25
        state ^= state >> 27
        return state &* 0x2545_f491_4f6c_dd1d
    }

    /// A float in `range`.
    mutating func float(_ range: ClosedRange<Float>) -> Float {
        let unit = Float(next() >> 40) / Float(1 << 24)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }

    mutating func int(_ range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(next() % UInt64(range.count))
    }

    mutating func vec2(_ range: ClosedRange<Float>) -> b2Vec2 {
        b2Vec2(x: float(range), y: float(range))
    }

    mutating func rot() -> b2Rot {
        b2MakeRot(float(-3.2 ... 3.2))
    }

    mutating func transform(_ range: ClosedRange<Float>) -> b2Transform {
        b2Transform(p: vec2(range), q: rot())
    }
}

/// The bytes of a value, for comparing a Physics2D result with Box2D's bit
/// for bit. Padding is zero in both: values are built from zeroed memory.
func bytes<T>(_ value: T) -> [UInt8] {
    withUnsafeBytes(of: value) { Array($0) }
}

/// Whether two values are the same bits, with a nan equal to any nan.
func same(_ a: Float, _ b: Float) -> Bool {
    a.bitPattern == b.bitPattern || (a.isNaN && b.isNaN)
}

func same(_ a: b2Vec2, _ b: b2Vec2) -> Bool {
    same(a.x, b.x) && same(a.y, b.y)
}
