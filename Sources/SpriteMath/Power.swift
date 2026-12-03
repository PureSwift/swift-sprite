//
//  Power.swift
//  SpriteMath
//
//  musl's powf, with its log2 and exp2 tables, from Arm's
//  optimized-routines: Copyright (c) 2017-2018, Arm Limited.
//  SPDX-License-Identifier: MIT
//
//  Without toint intrinsics (POWF_SCALE 1), as musl builds it on every
//  architecture but those that define TOINT_INTRINSICS.
//

extension Math {

    /// `x` raised to the power `y`. Within 0.82 ulp.
    public static func pow(_ x: Float, _ y: Float) -> Float {
        var signBias: UInt32 = 0
        var ix = bits(x)
        let iy = bits(y)
        if ix &- 0x0080_0000 >= 0x7f80_0000 - 0x0080_0000 || zeroInfinityOrNaN(iy) {
            // x < 2^-126, inf or nan, or y is 0, inf or nan.
            if zeroInfinityOrNaN(iy) {
                if iy << 1 == 0 {
                    return 1
                }
                if ix == 0x3f80_0000 {
                    return 1
                }
                if ix << 1 > 0xff00_0000 || iy << 1 > 0xff00_0000 {
                    return x + y
                }
                if ix << 1 == 0x7f00_0000 {
                    return 1
                }
                if (ix << 1 < 0x7f00_0000) == (iy & 0x8000_0000 == 0) {
                    return 0 // |x| < 1 && y == inf, or |x| > 1 && y == -inf
                }
                return y * y
            }
            if zeroInfinityOrNaN(ix) {
                var x2 = x * x
                if ix & 0x8000_0000 != 0 && integerKind(iy) == 1 {
                    x2 = -x2
                }
                return iy & 0x8000_0000 != 0 ? 1 / x2 : x2
            }
            // x and y are finite and not zero.
            if ix & 0x8000_0000 != 0 { // x < 0
                switch integerKind(iy) {
                case 0: return (x - x) / (x - x)
                case 1: signBias = 1 << (exp2TableBits + 11)
                default: break
                }
                ix &= 0x7fff_ffff
            }
            if ix < 0x0080_0000 {
                // Normalize a subnormal x, so its exponent is negative.
                ix = bits(x * 0x1p23)
                ix &= 0x7fff_ffff
                ix &-= 23 << 23
            }
        }
        let logx = log2Inline(ix)
        let ylogx = Double(y) * logx // can't overflow: y is single precision
        if (ylogx.bitPattern >> 47) & 0xffff >= (126.0).bitPattern >> 47 { // |y·log(x)| >= 126
            if ylogx > 0x1.fffffffd1d571p+6 {
                return overflow(signBias)
            }
            if ylogx <= -150.0 {
                return underflow(signBias)
            }
        }
        return exp2Inline(ylogx, signBias)
    }

    // MARK: Helpers

    static let exp2TableBits = 5

    /// Whether `2·ix - 1` wraps: 0, inf or nan.
    @inline(__always)
    static func zeroInfinityOrNaN(_ ix: UInt32) -> Bool {
        (ix &* 2) &- 1 >= 2 * 0x7f80_0000 - 1
    }

    /// 0 if not an integer, 1 if an odd one, 2 if an even one: the bits of
    /// a finite `Float` that isn't zero.
    @inline(__always)
    static func integerKind(_ iy: UInt32) -> Int {
        let e = Int(iy >> 23 & 0xff)
        if e < 0x7f {
            return 0
        }
        if e > 0x7f + 23 {
            return 2
        }
        if iy & ((1 << (0x7f + 23 - e)) - 1) != 0 {
            return 0
        }
        if iy & (1 << (0x7f + 23 - e)) != 0 {
            return 1
        }
        return 2
    }

    /// log2 of the `Float` with bits `ix`, whose exponent may be negative
    /// (a normalized subnormal).
    @inline(__always)
    static func log2Inline(_ ix: UInt32) -> Double {
        let off: UInt32 = 0x3f33_0000
        let tableBits = 4
        // x = 2^k·z, z in [off, 2·off] and exact, in one of 16 subintervals
        // with c near its middle.
        let tmp = ix &- off
        let i = Int((tmp >> UInt32(23 - tableBits)) % (1 << tableBits))
        let top = tmp & 0xff80_0000
        let iz = ix &- top
        let k = Int32(bitPattern: top) >> 23 // arithmetic shift
        let invc = log2Table[2 * i]
        let logc = log2Table[2 * i + 1]
        let z = Double(float(iz))

        // log2(x) = log1p(z/c - 1)/ln2 + log2(c) + k
        let r = z * invc - 1
        let y0 = logc + Double(k)

        // log1p(r)/ln2, evaluated pipelined.
        let a = log2Polynomial
        let r2 = r * r
        var y = a[0] * r + a[1]
        let p = a[2] * r + a[3]
        let r4 = r2 * r2
        var q = a[4] * r + y0
        q = p * r2 + q
        y = y * r4 + q
        return y
    }

    /// 2^xd, xd in [-1021, 1023], with `signBias` setting the result's
    /// sign.
    @inline(__always)
    static func exp2Inline(_ xd: Double, _ signBias: UInt32) -> Float {
        let n = 1 << exp2TableBits
        let shift = 0x1.8p+52 / Double(n)
        // x = k/N + r, r in [-1/(2N), 1/(2N)]
        var kd = xd + shift
        let ki = kd.bitPattern
        kd -= shift // k/N
        let r = xd - kd

        // exp2(x) = 2^(k/N)·2^r ~= s·(C0·r^3 + C1·r^2 + C2·r + 1)
        var t = exp2Table[Int(ki % UInt64(n))]
        let ski = ki &+ UInt64(signBias)
        t &+= ski << UInt64(52 - exp2TableBits)
        let s = Double(bitPattern: t)
        let c = exp2Polynomial
        let z = c[0] * r + c[1]
        let r2 = r * r
        var y = c[2] * r + 1
        y = z * r2 + y
        y = y * s
        return Float(y)
    }

    static func overflow(_ sign: UInt32) -> Float {
        let y: Float = 0x1p97
        return (sign != 0 ? -y : y) * y
    }

    static func underflow(_ sign: UInt32) -> Float {
        let y: Float = 0x1p-95
        return (sign != 0 ? -y : y) * y
    }

    // MARK: Tables

    /// `__powf_log2_data.tab`: invc and logc for each of 16 subintervals.
    static let log2Table: [Double] = [
        0x1.661ec79f8f3bep+0, -0x1.efec65b963019p-2,
        0x1.571ed4aaf883dp+0, -0x1.b0b6832d4fca4p-2,
        0x1.49539f0f010bp+0, -0x1.7418b0a1fb77bp-2,
        0x1.3c995b0b80385p+0, -0x1.39de91a6dcf7bp-2,
        0x1.30d190c8864a5p+0, -0x1.01d9bf3f2b631p-2,
        0x1.25e227b0b8eap+0, -0x1.97c1d1b3b7afp-3,
        0x1.1bb4a4a1a343fp+0, -0x1.2f9e393af3c9fp-3,
        0x1.12358f08ae5bap+0, -0x1.960cbbf788d5cp-4,
        0x1.0953f419900a7p+0, -0x1.a6f9db6475fcep-5,
        0x1p+0, 0x0p+0,
        0x1.e608cfd9a47acp-1, 0x1.338ca9f24f53dp-4,
        0x1.ca4b31f026aap-1, 0x1.476a9543891bap-3,
        0x1.b2036576afce6p-1, 0x1.e840b4ac4e4d2p-3,
        0x1.9c2d163a1aa2dp-1, 0x1.40645f0c6651cp-2,
        0x1.886e6037841edp-1, 0x1.88e9c2c1b9ff8p-2,
        0x1.767dcf5534862p-1, 0x1.ce0a44eb17bccp-2,
    ]

    /// `__powf_log2_data.poly`.
    static let log2Polynomial: [Double] = [
        0x1.27616c9496e0bp-2, -0x1.71969a075c67ap-2,
        0x1.ec70a6ca7baddp-2, -0x1.7154748bef6c8p-1,
        0x1.71547652ab82bp0,
    ]

    /// `__exp2f_data.tab`: tab[i] = uint(2^(i/N)) - (i << 52 - BITS).
    static let exp2Table: [UInt64] = [
        0x3ff0000000000000, 0x3fefd9b0d3158574, 0x3fefb5586cf9890f, 0x3fef9301d0125b51,
        0x3fef72b83c7d517b, 0x3fef54873168b9aa, 0x3fef387a6e756238, 0x3fef1e9df51fdee1,
        0x3fef06fe0a31b715, 0x3feef1a7373aa9cb, 0x3feedea64c123422, 0x3feece086061892d,
        0x3feebfdad5362a27, 0x3feeb42b569d4f82, 0x3feeab07dd485429, 0x3feea47eb03a5585,
        0x3feea09e667f3bcd, 0x3fee9f75e8ec5f74, 0x3feea11473eb0187, 0x3feea589994cce13,
        0x3feeace5422aa0db, 0x3feeb737b0cdc5e5, 0x3feec49182a3f090, 0x3feed503b23e255d,
        0x3feee89f995ad3ad, 0x3feeff76f2fb5e47, 0x3fef199bdd85529c, 0x3fef3720dcef9069,
        0x3fef5818dcfba487, 0x3fef7c97337b9b5f, 0x3fefa4afa2a490da, 0x3fefd0765b6e4540,
    ]

    /// `__exp2f_data.poly`.
    static let exp2Polynomial: [Double] = [
        0x1.c6af84b912394p-5, 0x1.ebfce50fac4f3p-3, 0x1.62e42ff0c52d6p-1,
    ]
}
