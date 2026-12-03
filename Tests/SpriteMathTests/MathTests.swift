//
//  MathTests.swift
//  SpriteMathTests
//

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif
import Testing
@testable import SpriteMath

/// Each function against libm's double precision, rounded to `Float`: as
/// close to the exact result as a test can cheaply get. musl's bound is
/// under 1 ulp of the exact result.
@Suite struct MathTests {

    /// Distance in units in the last place; nan and nan are 0 apart.
    func ulps(_ a: Float, _ b: Float) -> UInt32 {
        if a.isNaN && b.isNaN {
            return 0
        }
        if a.isNaN || b.isNaN {
            return .max
        }
        func ordered(_ x: Float) -> Int64 {
            let bits = Int64(x.bitPattern)
            return x.sign == .minus ? -(bits & 0x7fff_ffff) : bits
        }
        return UInt32(clamping: (ordered(a) - ordered(b)).magnitude)
    }

    /// Every finite `Float` of both signs, `stride` apart, with infinities.
    func floats(stride: UInt32) -> [Float] {
        var values: [Float] = []
        var bits: UInt32 = 0
        while bits < 0x7f80_0000 {
            values.append(Float(bitPattern: bits))
            values.append(Float(bitPattern: bits | 0x8000_0000))
            bits += stride
        }
        values += [.infinity, -.infinity, .nan, 0, -0.0, .pi, -.pi, .ulpOfOne, .leastNonzeroMagnitude]
        return values
    }

    /// The largest error, and the argument it's at.
    func worst(_ values: [Float], _ ours: (Float) -> Float, _ reference: (Float) -> Float) -> (ulps: UInt32, at: Float) {
        var worst: (ulps: UInt32, at: Float) = (0, 0)
        for x in values {
            let error = ulps(ours(x), reference(x))
            if error > worst.ulps {
                worst = (error, x)
            }
        }
        return worst
    }

    // MARK: Sine and cosine

    @Test func sine() {
        let result = worst(floats(stride: 997), Math.sin) { Float(LibM.sin(Double($0))) }
        #expect(result.ulps <= 1, "\(result.ulps) ulps at \(result.at)")
    }

    @Test func cosine() {
        let result = worst(floats(stride: 997), Math.cos) { Float(LibM.cos(Double($0))) }
        #expect(result.ulps <= 1, "\(result.ulps) ulps at \(result.at)")
    }

    @Test func sineAndCosineOfLargeArguments() {
        // Past 2^28·π/2, the reduction uses 2/π's bits.
        var values: [Float] = []
        var bits: UInt32 = 0x4dc9_0fdb
        while bits < 0x7f80_0000 {
            values.append(Float(bitPattern: bits))
            bits += 1_009
        }
        let sine = worst(values, Math.sin) { Float(LibM.sin(Double($0))) }
        let cosine = worst(values, Math.cos) { Float(LibM.cos(Double($0))) }
        #expect(sine.ulps <= 1, "\(sine.ulps) ulps at \(sine.at)")
        #expect(cosine.ulps <= 1, "\(cosine.ulps) ulps at \(cosine.at)")
    }

    @Test func sineAndCosineSpecialValues() {
        #expect(Math.sin(0).bitPattern == Float(0).bitPattern)
        #expect(Math.sin(-0.0).bitPattern == Float(-0.0).bitPattern)
        #expect(Math.cos(0) == 1)
        #expect(Math.sin(.infinity).isNaN && Math.cos(-.infinity).isNaN && Math.sin(.nan).isNaN)
        #expect(Math.sin(.leastNonzeroMagnitude) == .leastNonzeroMagnitude)
    }

    // MARK: Arctangents and arccosine

    @Test func arctangent() {
        let result = worst(floats(stride: 997), Math.atan) { Float(LibM.atan(Double($0))) }
        #expect(result.ulps <= 1, "\(result.ulps) ulps at \(result.at)")
    }

    @Test func arctangentOfAPoint() {
        let values = floats(stride: 4_194_301)
        var worst: (ulps: UInt32, y: Float, x: Float) = (0, 0, 0)
        for y in values {
            for x in values {
                let error = ulps(Math.atan2(y, x), Float(LibM.atan2(Double(y), Double(x))))
                if error > worst.ulps {
                    worst = (error, y, x)
                }
            }
        }
        #expect(worst.ulps <= 1, "\(worst.ulps) ulps at (\(worst.y), \(worst.x))")
    }

    @Test func arctangentOfAPointSpecialValues() {
        // π to nearest, as libm has it: Swift's `Float.pi` is rounded down.
        let pi = Float(Double.pi)
        #expect(Math.atan2(0, -1) == pi)
        #expect(Math.atan2(-0.0, -1) == -pi)
        #expect(Math.atan2(-0.0, 1).bitPattern == Float(-0.0).bitPattern)
        #expect(Math.atan2(1, 0) == pi / 2)
        #expect(Math.atan2(.infinity, .infinity) == pi / 4)
        #expect(Math.atan2(.infinity, -.infinity) == 3 * pi / 4)
        #expect(Math.atan2(1, -.infinity) == pi)
        #expect(Math.atan2(.nan, 1).isNaN)
    }

    @Test func arccosine() {
        var values: [Float] = []
        var bits: UInt32 = 0
        while bits <= 0x3f80_0000 { // 0 to 1
            values.append(Float(bitPattern: bits))
            values.append(Float(bitPattern: bits | 0x8000_0000))
            bits += 97
        }
        values += [1, -1, 1.5, -2, .infinity, .nan]
        let result = worst(values, Math.acos) { Float(LibM.acos(Double($0))) }
        #expect(result.ulps <= 1, "\(result.ulps) ulps at \(result.at)")
        #expect(Math.acos(1) == 0)
        #expect(Math.acos(2).isNaN)
    }

    // MARK: Power

    @Test func power() {
        var bases: [Float] = []
        var exponents: [Float] = []
        var bits: UInt32 = 0
        while bits < 0x7f80_0000 {
            bases.append(Float(bitPattern: bits))
            bits += 1_048_573
        }
        bases += bases.map { -$0 }
        var y: Float = -40
        while y <= 40 {
            exponents.append(y)
            exponents.append(y.rounded(.towardZero))
            y += 0.37
        }
        exponents += [0, -0.0, 0.5, -0.5, 1, 2, 3, -1, -2, -3, 127, -149, .infinity, -.infinity, .nan]
        var worst: (ulps: UInt32, x: Float, y: Float) = (0, 0, 0)
        for x in bases + [0, -0.0, 1, -1, .infinity, -.infinity, .nan] {
            for y in exponents {
                let error = ulps(Math.pow(x, y), Float(LibM.pow(Double(x), Double(y))))
                if error > worst.ulps {
                    worst = (error, x, y)
                }
            }
        }
        #expect(worst.ulps <= 1, "\(worst.ulps) ulps at pow(\(worst.x), \(worst.y))")
    }

    @Test func powerSpecialValues() {
        #expect(Math.pow(.nan, 0) == 1)
        #expect(Math.pow(1, .nan) == 1)
        #expect(Math.pow(-1, .infinity) == 1)
        #expect(Math.pow(-2, 3) == -8)
        #expect(Math.pow(-2, 0.5).isNaN)
        #expect(Math.pow(-0.0, -1) == -.infinity)
        #expect(Math.pow(2, 128) == .infinity)
        #expect(Math.pow(2, -150) == 0)
        #expect(Math.pow(0.5, .infinity) == 0)
    }

    // MARK: Remainder

    @Test func remainderIsExact() {
        let values = floats(stride: 4_194_301)
        var wrong: [(Float, Float)] = []
        for x in values {
            for y in values {
                let ours = Math.fmod(x, y)
                let reference = Float(LibM.fmod(Double(x), Double(y)))
                if ours.bitPattern != reference.bitPattern && !(ours.isNaN && reference.isNaN) {
                    wrong.append((x, y))
                }
            }
        }
        #expect(wrong.isEmpty, "\(wrong.count) wrong, the first fmod\(wrong.first.map { "(\($0.0), \($0.1))" } ?? "")")
    }

    // MARK: The same bits everywhere

    /// A digest of the functions' results over a sweep of arguments. The
    /// same on every platform: none of it is libm's. Checked on macOS and
    /// Linux, arm64 and x86_64, at -Onone, -O and -Osize.
    ///
    /// A nan counts as one value: its sign is the processor's (x86's
    /// default nan is negative, ARM's positive).
    @Test func resultsAreTheSameEverywhere() {
        var digest: UInt64 = 0xcbf2_9ce4_8422_2325 // FNV-1a
        func mix(_ x: Float) {
            digest = (digest ^ UInt64(x.isNaN ? 0x7fc0_0000 : x.bitPattern)) &* 0x100_0000_01b3
        }
        var bits: UInt32 = 0
        while bits < 0x7f80_0000 {
            let x = Float(bitPattern: bits)
            mix(Math.sin(x))
            mix(Math.cos(-x))
            mix(Math.atan(x))
            mix(Math.atan2(x, 1.5))
            mix(Math.acos(x))
            mix(Math.pow(x, 1.37))
            mix(Math.fmod(x, 0.7))
            bits += 9_973
        }
        #expect(digest == Self.digest, "0x\(String(digest, radix: 16))")
    }

    static let digest: UInt64 = 0xfa09_3379_cb33_7bfb
}

/// The platform's libm, in double precision.
enum LibM {
    static func sin(_ x: Double) -> Double {
        #if canImport(Darwin)
        Darwin.sin(x)
        #elseif canImport(Glibc)
        Glibc.sin(x)
        #else
        Musl.sin(x)
        #endif
    }
    static func cos(_ x: Double) -> Double {
        #if canImport(Darwin)
        Darwin.cos(x)
        #elseif canImport(Glibc)
        Glibc.cos(x)
        #else
        Musl.cos(x)
        #endif
    }
    static func atan(_ x: Double) -> Double {
        #if canImport(Darwin)
        Darwin.atan(x)
        #elseif canImport(Glibc)
        Glibc.atan(x)
        #else
        Musl.atan(x)
        #endif
    }
    static func atan2(_ y: Double, _ x: Double) -> Double {
        #if canImport(Darwin)
        Darwin.atan2(y, x)
        #elseif canImport(Glibc)
        Glibc.atan2(y, x)
        #else
        Musl.atan2(y, x)
        #endif
    }
    static func acos(_ x: Double) -> Double {
        #if canImport(Darwin)
        Darwin.acos(x)
        #elseif canImport(Glibc)
        Glibc.acos(x)
        #else
        Musl.acos(x)
        #endif
    }
    static func pow(_ x: Double, _ y: Double) -> Double {
        #if canImport(Darwin)
        Darwin.pow(x, y)
        #elseif canImport(Glibc)
        Glibc.pow(x, y)
        #else
        Musl.pow(x, y)
        #endif
    }
    static func fmod(_ x: Double, _ y: Double) -> Double {
        #if canImport(Darwin)
        Darwin.fmod(x, y)
        #elseif canImport(Glibc)
        Glibc.fmod(x, y)
        #else
        Musl.fmod(x, y)
        #endif
    }
}
