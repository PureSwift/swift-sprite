//
//  Sine.swift
//  SpriteMath
//
//  musl's sinf, cosf, __sindf, __cosdf, __rem_pio2f and __rem_pio2_large,
//  from FreeBSD's msun: Copyright (C) 1993 by Sun Microsystems, Inc. All
//  rights reserved. Developed at SunPro, a Sun Microsystems, Inc. business.
//  Permission to use, copy, modify, and distribute this software is freely
//  granted, provided that this notice is preserved.
//

extension Math {

    /// The sine of `x`, in radians.
    public static func sin(_ x: Float) -> Float {
        var ix = bits(x)
        let negative = ix >> 31 != 0
        ix &= 0x7fff_ffff
        let xd = Double(x)
        if ix <= 0x3f49_0fda { // |x| ~<= π/4
            if ix < 0x3980_0000 { // |x| < 2^-12
                return x
            }
            return sinKernel(xd)
        }
        if ix <= 0x407b_53d1 { // |x| ~<= 5π/4
            if ix <= 0x4016_cbe3 { // |x| ~<= 3π/4
                return negative ? -cosKernel(xd + piOver2) : cosKernel(xd - piOver2)
            }
            return sinKernel(negative ? -(xd + 2 * piOver2) : -(xd - 2 * piOver2))
        }
        if ix <= 0x40e2_31d5 { // |x| ~<= 9π/4
            if ix <= 0x40af_eddf { // |x| ~<= 7π/4
                return negative ? cosKernel(xd + 3 * piOver2) : -cosKernel(xd - 3 * piOver2)
            }
            return sinKernel(negative ? xd + 4 * piOver2 : xd - 4 * piOver2)
        }
        if ix >= 0x7f80_0000 { // sin(inf or nan) is nan
            return x - x
        }
        let (n, y) = remainderOfPiOver2(x)
        switch n & 3 {
        case 0: return sinKernel(y)
        case 1: return cosKernel(y)
        case 2: return sinKernel(-y)
        default: return -cosKernel(y)
        }
    }

    /// The cosine of `x`, in radians.
    public static func cos(_ x: Float) -> Float {
        var ix = bits(x)
        let negative = ix >> 31 != 0
        ix &= 0x7fff_ffff
        let xd = Double(x)
        if ix <= 0x3f49_0fda { // |x| ~<= π/4
            if ix < 0x3980_0000 { // |x| < 2^-12
                return 1
            }
            return cosKernel(xd)
        }
        if ix <= 0x407b_53d1 { // |x| ~<= 5π/4
            if ix > 0x4016_cbe3 { // |x| ~> 3π/4
                return -cosKernel(negative ? xd + 2 * piOver2 : xd - 2 * piOver2)
            }
            return negative ? sinKernel(xd + piOver2) : sinKernel(piOver2 - xd)
        }
        if ix <= 0x40e2_31d5 { // |x| ~<= 9π/4
            if ix > 0x40af_eddf { // |x| ~> 7π/4
                return cosKernel(negative ? xd + 4 * piOver2 : xd - 4 * piOver2)
            }
            return negative ? sinKernel(-xd - 3 * piOver2) : sinKernel(xd - 3 * piOver2)
        }
        if ix >= 0x7f80_0000 { // cos(inf or nan) is nan
            return x - x
        }
        let (n, y) = remainderOfPiOver2(x)
        switch n & 3 {
        case 0: return cosKernel(y)
        case 1: return sinKernel(-y)
        case 2: return -cosKernel(y)
        default: return sinKernel(y)
        }
    }

    // MARK: Kernels

    /// π/2 rounded to double precision. Its small multiples, `2 * piOver2`
    /// and so on, are exact, as musl's `s2pio2` to `s4pio2` are.
    static let piOver2 = 1.57079632679489661923

    /// sin(x) for |x| ~<= π/4: |sin(x)/x - s(x)| < 2^-37.5.
    @inline(__always)
    static func sinKernel(_ x: Double) -> Float {
        let s1 = -0x15555554cbac77.0p-55
        let s2 = 0x111110896efbb2.0p-59
        let s3 = -0x1a00f9e2cae774.0p-65
        let s4 = 0x16cd878c3b46a7.0p-71
        let z = x * x
        let w = z * z
        let r = s3 + z * s4
        let s = z * x
        return Float((x + s * (s1 + z * s2)) + s * w * r)
    }

    /// cos(x) for |x| ~<= π/4: |cos(x) - c(x)| < 2^-34.1.
    @inline(__always)
    static func cosKernel(_ x: Double) -> Float {
        let c0 = -0x1ffffffd0c5e81.0p-54
        let c1 = 0x155553e1053a42.0p-57
        let c2 = -0x16c087e80f1e27.0p-62
        let c3 = 0x199342e0ee5069.0p-68
        let z = x * x
        let w = z * z
        let r = c2 + z * c3
        return Float(((1.0 + z * c0) + w * c1) + (w * z) * r)
    }

    // MARK: Argument reduction

    /// `x` as `n·π/2 + y`, |y| ~<= π/4: musl's `__rem_pio2f`, in double
    /// precision, with `__rem_pio2_large` for large `x`.
    static func remainderOfPiOver2(_ x: Float) -> (n: Int32, y: Double) {
        let toInteger = 1.5 / Double.ulpOfOne
        let piOver4: Double = 0x1.921fb6p-1
        let twoOverPi = 6.36619772367581382433e-01
        let piOver2High = 1.57079631090164184570e+00 // the first 25 bits of π/2
        let piOver2Low = 1.58932547735281966916e-08 // π/2 - piOver2High
        let ix = bits(x) & 0x7fff_ffff
        if ix < 0x4dc9_0fdb { // |x| ~< 2^28·π/2
            // A specialized rint.
            var fn = (Double(x) * twoOverPi + toInteger) - toInteger
            var n = Int32(fn)
            var y = Double(x) - fn * piOver2High - fn * piOver2Low
            // Matters with directed rounding.
            if y < -piOver4 {
                n -= 1
                fn -= 1
                y = Double(x) - fn * piOver2High - fn * piOver2Low
            } else if y > piOver4 {
                n += 1
                fn += 1
                y = Double(x) - fn * piOver2High - fn * piOver2Low
            }
            return (n, y)
        }
        if ix >= 0x7f80_0000 { // inf or nan
            return (0, Double(x - x))
        }
        // Scale x into [2^23, 2^24 - 1].
        let negative = bits(x) >> 31 != 0
        let e0 = Int(ix >> 23) - (0x7f + 23) // ilogb(|x|) - 23, positive
        let scaled = Double(float(ix &- UInt32(e0 << 23)))
        let (n, y) = largeRemainderOfPiOver2(scaled, e0)
        return negative ? (-n, -y) : (n, y)
    }

    /// musl's `__rem_pio2_large` for one double, to double precision
    /// (`nx` 1, `prec` 0): `x·2^e0` as `n·π/2 + y`, with 2/π's bits.
    static func largeRemainderOfPiOver2(_ x: Double, _ e0: Int) -> (n: Int32, y: Double) {
        let jk = 3 // init_jk[prec]
        let jp = jk
        let jx = 0 // nx - 1
        let jv = max((e0 - 3) / 24, 0)
        var q0 = e0 - 24 * (jv + 1)

        var f = [Double](repeating: 0, count: 20)
        var q = [Double](repeating: 0, count: 20)
        var fq = [Double](repeating: 0, count: 20)
        var iq = [Int32](repeating: 0, count: 20)

        // f[0] to f[jx + jk], where f[jx + jk] = ipio2[jv + jk].
        var j = jv - jx
        for i in 0...(jx + jk) {
            f[i] = j < 0 ? 0 : Double(twoOverPiBits[j])
            j += 1
        }
        // q[0] to q[jk].
        for i in 0...jk {
            q[i] = x * f[jx + i]
        }

        var jz = jk
        var n: Int32 = 0
        var ih: Int32 = 0
        var z = 0.0
        while true {
            // Distill q into iq, reversed.
            var i = 0
            j = jz
            z = q[jz]
            while j > 0 {
                let fw = Double(Int32(0x1p-24 * z))
                iq[i] = Int32(z - 0x1p24 * fw)
                z = q[j - 1] + fw
                i += 1
                j -= 1
            }

            z = scale(z, q0)
            z -= 8 * Double(Int64(z * 0.125)) // trim off the integer >= 8; z is positive
            n = Int32(z)
            z -= Double(n)
            ih = 0
            if q0 > 0 { // iq[jz - 1] is needed to determine n
                let k = iq[jz - 1] >> (24 - q0)
                n += k
                iq[jz - 1] -= k << (24 - q0)
                ih = iq[jz - 1] >> (23 - q0)
            } else if q0 == 0 {
                ih = iq[jz - 1] >> 23
            } else if z >= 0.5 {
                ih = 2
            }

            if ih > 0 { // q > 0.5
                n += 1
                var carry: Int32 = 0
                for i in 0..<jz { // 1 - q
                    let k = iq[i]
                    if carry == 0 {
                        if k != 0 {
                            carry = 1
                            iq[i] = 0x100_0000 - k
                        }
                    } else {
                        iq[i] = 0xff_ffff - k
                    }
                }
                if q0 == 1 {
                    iq[jz - 1] &= 0x7f_ffff
                } else if q0 == 2 {
                    iq[jz - 1] &= 0x3f_ffff
                }
                if ih == 2 {
                    z = 1 - z
                    if carry != 0 {
                        z -= scale(1, q0)
                    }
                }
            }

            // Recompute with more terms if every one left is zero.
            guard z == 0 else { break }
            var any: Int32 = 0
            var k = jz - 1
            while k >= jk {
                any |= iq[k]
                k -= 1
            }
            guard any == 0 else { break }
            var terms = 1
            while iq[jk - terms] == 0 {
                terms += 1
            }
            for i in (jz + 1)...(jz + terms) {
                f[jx + i] = Double(twoOverPiBits[jv + i])
                q[i] = x * f[jx + i]
            }
            jz += terms
        }

        // Chop off zero terms.
        if z == 0 {
            jz -= 1
            q0 -= 24
            while iq[jz] == 0 {
                jz -= 1
                q0 -= 24
            }
        } else { // break z into 24 bits if necessary
            z = scale(z, -q0)
            if z >= 0x1p24 {
                let fw = Double(Int32(0x1p-24 * z))
                iq[jz] = Int32(z - 0x1p24 * fw)
                jz += 1
                q0 += 24
                iq[jz] = Int32(fw)
            } else {
                iq[jz] = Int32(z)
            }
        }

        // The integer chunks as floating point.
        var fw = scale(1, q0)
        var i = jz
        while i >= 0 {
            q[i] = fw * Double(iq[i])
            fw *= 0x1p-24
            i -= 1
        }

        // piOver2Parts[0...jp] · q[jz...0].
        i = jz
        while i >= 0 {
            fw = 0
            var k = 0
            while k <= jp && k <= jz - i {
                fw += piOver2Parts[k] * q[i + k]
                k += 1
            }
            fq[jz - i] = fw
            i -= 1
        }

        // Compress fq into y.
        fw = 0
        i = jz
        while i >= 0 {
            fw += fq[i]
            i -= 1
        }
        return (n & 7, ih == 0 ? fw : -fw)
    }

    /// `x·2^n`, without libm's `scalbn`.
    @inline(__always)
    static func scale(_ x: Double, _ n: Int) -> Double {
        Double(sign: .plus, exponent: n, significand: x)
    }

    /// 2/π in 24-bit chunks: as many as a `Float`'s exponent range needs.
    static let twoOverPiBits: [Int32] = [
        0xA2F983, 0x6E4E44, 0x1529FC, 0x2757D1, 0xF534DD, 0xC0DB62,
        0x95993C, 0x439041, 0xFE5163, 0xABDEBB, 0xC561B7, 0x246E3A,
        0x424DD2, 0xE00649, 0x2EEA09, 0xD1921C, 0xFE1DEB, 0x1CB129,
        0xA73EE8, 0x8235F5, 0x2EBB44, 0x84E99C, 0x7026B4, 0x5F7E41,
        0x3991D6, 0x398353, 0x39F49C, 0x845F8B, 0xBDF928, 0x3B1FF8,
        0x97FFDE, 0x05980F, 0xEF2F11, 0x8B5A0A, 0x6D1F6D, 0x367ECF,
        0x27CB09, 0xB74F46, 0x3F669E, 0x5FEA2D, 0x7527BA, 0xC7EBE5,
        0xF17B3D, 0x0739F7, 0x8A5292, 0xEA6BFB, 0x5FB11F, 0x8D5D08,
        0x560330, 0x46FC7B, 0x6BABF0, 0xCFBC20, 0x9AF436, 0x1DA9E3,
        0x91615E, 0xE61B08, 0x659985, 0x5F14A0, 0x68408D, 0xFFD880,
        0x4D7327, 0x310606, 0x1556CA, 0x73A8C9, 0x60E27B, 0xC08C6B,
    ]

    /// π/2 in parts of 24 bits.
    static let piOver2Parts: [Double] = [
        1.57079625129699707031e+00,
        7.54978941586159635335e-08,
        5.39030252995776476554e-15,
        3.28200341580791294123e-22,
        1.27065575308067607349e-29,
        1.22933308981111328932e-36,
        2.73370053816464559624e-44,
        2.16741683877804819444e-51,
    ]
}
