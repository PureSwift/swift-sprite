//
//  ArcTangent.swift
//  SpriteMath
//
//  musl's atanf, atan2f and acosf, from FreeBSD's msun: Copyright (C) 1993
//  by Sun Microsystems, Inc. All rights reserved. Developed at SunPro, a
//  Sun Microsystems, Inc. business. Permission to use, copy, modify, and
//  distribute this software is freely granted, provided that this notice
//  is preserved.
//

extension Math {

    /// The arctangent of `x`, in radians, in -π/2…π/2.
    public static func atan(_ x: Float) -> Float {
        var x = x
        var ix = bits(x)
        let negative = ix >> 31 != 0
        ix &= 0x7fff_ffff
        if ix >= 0x4c80_0000 { // |x| >= 2^26
            if x.isNaN {
                return x
            }
            let z = atanHigh[3] + 0x1p-120
            return negative ? -z : z
        }
        let id: Int
        if ix < 0x3ee0_0000 { // |x| < 0.4375
            if ix < 0x3980_0000 { // |x| < 2^-12
                return x
            }
            id = -1
        } else {
            x = x.magnitude
            if ix < 0x3f98_0000 { // |x| < 1.1875
                if ix < 0x3f30_0000 { // 7/16 <= |x| < 11/16
                    id = 0
                    x = (2 * x - 1) / (2 + x)
                } else { // 11/16 <= |x| < 19/16
                    id = 1
                    x = (x - 1) / (x + 1)
                }
            } else {
                if ix < 0x401c_0000 { // |x| < 2.4375
                    id = 2
                    x = (x - 1.5) / (1 + 1.5 * x)
                } else { // 2.4375 <= |x| < 2^26
                    id = 3
                    x = -1 / x
                }
            }
        }
        var z = x * x
        let w = z * z
        // The sum of atanPolynomial[i]·z^(i+1), as odd and even polynomials.
        let s1 = z * (atanPolynomial[0] + w * (atanPolynomial[2] + w * atanPolynomial[4]))
        let s2 = w * (atanPolynomial[1] + w * atanPolynomial[3])
        if id < 0 {
            return x - x * (s1 + s2)
        }
        z = atanHigh[id] - ((x * (s1 + s2) - atanLow[id]) - x)
        return negative ? -z : z
    }

    /// The angle of the point (`x`, `y`) from the positive x axis, in
    /// radians, in -π…π.
    public static func atan2(_ y: Float, _ x: Float) -> Float {
        let pi: Float = 3.1415927410e+00
        let piLow: Float = -8.7422776573e-08
        if x.isNaN || y.isNaN {
            return x + y
        }
        var ix = bits(x)
        var iy = bits(y)
        if ix == 0x3f80_0000 { // x = 1
            return atan(y)
        }
        let m = ((iy >> 31) & 1) | ((ix >> 30) & 2) // 2·sign(x) + sign(y)
        ix &= 0x7fff_ffff
        iy &= 0x7fff_ffff

        if iy == 0 { // y = 0
            switch m {
            case 0, 1: return y // atan(±0, +anything) = ±0
            case 2: return pi // atan(+0, -anything) = π
            default: return -pi // atan(-0, -anything) = -π
            }
        }
        if ix == 0 { // x = 0
            return m & 1 != 0 ? -pi / 2 : pi / 2
        }
        if ix == 0x7f80_0000 { // x is inf
            if iy == 0x7f80_0000 {
                switch m {
                case 0: return pi / 4
                case 1: return -pi / 4
                case 2: return 3 * pi / 4
                default: return -3 * pi / 4
                }
            } else {
                switch m {
                case 0: return 0
                case 1: return -0.0
                case 2: return pi
                default: return -pi
                }
            }
        }
        // |y/x| > 2^26
        if ix &+ (26 << 23) < iy || iy == 0x7f80_0000 {
            return m & 1 != 0 ? -pi / 2 : pi / 2
        }
        // atan(|y/x|), with correct underflow.
        let z: Float
        if m & 2 != 0 && iy &+ (26 << 23) < ix { // |y/x| < 2^-26, x < 0
            z = 0
        } else {
            z = atan((y / x).magnitude)
        }
        switch m {
        case 0: return z // atan(+, +)
        case 1: return -z // atan(-, +)
        case 2: return pi - (z - piLow) // atan(+, -)
        default: return (z - piLow) - pi // atan(-, -)
        }
    }

    /// The arccosine of `x`, in radians, in 0…π; nan outside -1…1.
    public static func acos(_ x: Float) -> Float {
        let piOver2High: Float = 1.5707962513e+00
        let piOver2Low: Float = 7.5497894159e-08
        func r(_ z: Float) -> Float {
            let pS0: Float = 1.6666586697e-01
            let pS1: Float = -4.2743422091e-02
            let pS2: Float = -8.6563630030e-03
            let qS1: Float = -7.0662963390e-01
            let p = z * (pS0 + z * (pS1 + z * pS2))
            let q = 1 + z * qS1
            return p / q
        }
        let hx = bits(x)
        let ix = hx & 0x7fff_ffff
        if ix >= 0x3f80_0000 { // |x| >= 1 or nan
            if ix == 0x3f80_0000 {
                if hx >> 31 != 0 {
                    return 2 * piOver2High + 0x1p-120
                }
                return 0
            }
            return 0 / (x - x)
        }
        if ix < 0x3f00_0000 { // |x| < 0.5
            if ix <= 0x3280_0000 { // |x| < 2^-26
                return piOver2High + 0x1p-120
            }
            return piOver2High - (x - (piOver2Low - x * r(x * x)))
        }
        if hx >> 31 != 0 { // x < -0.5
            let z = (1 + x) * 0.5
            let s = z.squareRoot()
            let w = r(z) * s - piOver2Low
            return 2 * (piOver2High - (s + w))
        }
        // x > 0.5
        let z = (1 - x) * 0.5
        let s = z.squareRoot()
        let df = float(bits(s) & 0xffff_f000)
        let c = (z - df * df) / (s + df)
        let w = r(z) * s + c
        return 2 * (df + w)
    }

    // MARK: Tables

    static let atanHigh: [Float] = [
        4.6364760399e-01, // atan(0.5)
        7.8539812565e-01, // atan(1.0)
        9.8279368877e-01, // atan(1.5)
        1.5707962513e+00, // atan(inf)
    ]
    static let atanLow: [Float] = [
        5.0121582440e-09,
        3.7748947079e-08,
        3.4473217170e-08,
        7.5497894159e-08,
    ]
    static let atanPolynomial: [Float] = [
        3.3333328366e-01,
        -1.9999158382e-01,
        1.4253635705e-01,
        -1.0648017377e-01,
        6.1687607318e-02,
    ]
}
