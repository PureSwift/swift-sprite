//
//  Remainder.swift
//  SpriteMath
//
//  musl's fmodf: Copyright © 2005-2020 Rich Felker, et al. MIT licensed.
//

extension Math {

    /// The remainder of `x / y`, with `x`'s sign: `x - n·y`, `n` the
    /// quotient truncated toward zero. Exact.
    ///
    /// Swift's `truncatingRemainder(dividingBy:)` is the same operation, but
    /// most targets carry it out by calling libm's `fmodf`.
    public static func fmod(_ x: Float, _ y: Float) -> Float {
        var ux = bits(x)
        var uy = bits(y)
        var ex = Int(ux >> 23 & 0xff)
        var ey = Int(uy >> 23 & 0xff)
        let sx = ux & 0x8000_0000

        if uy << 1 == 0 || y.isNaN || ex == 0xff {
            return (x * y) / (x * y)
        }
        if ux << 1 <= uy << 1 {
            if ux << 1 == uy << 1 {
                return 0 * x
            }
            return x
        }

        // Normalize x and y.
        if ex == 0 {
            var i = ux << 9
            while i >> 31 == 0 {
                ex -= 1
                i <<= 1
            }
            ux <<= UInt32(-ex + 1)
        } else {
            ux &= UInt32.max >> 9
            ux |= 1 << 23
        }
        if ey == 0 {
            var i = uy << 9
            while i >> 31 == 0 {
                ey -= 1
                i <<= 1
            }
            uy <<= UInt32(-ey + 1)
        } else {
            uy &= UInt32.max >> 9
            uy |= 1 << 23
        }

        // x mod y
        while ex > ey {
            let i = ux &- uy
            if i >> 31 == 0 {
                if i == 0 {
                    return 0 * x
                }
                ux = i
            }
            ux <<= 1
            ex -= 1
        }
        let i = ux &- uy
        if i >> 31 == 0 {
            if i == 0 {
                return 0 * x
            }
            ux = i
        }
        while ux >> 23 == 0 {
            ux <<= 1
            ex -= 1
        }

        // Scale the result up.
        if ex > 0 {
            ux &-= 1 << 23
            ux |= UInt32(ex) << 23
        } else {
            ux >>= UInt32(-ex + 1)
        }
        ux |= sx
        return float(ux)
    }
}
