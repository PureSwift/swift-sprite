//
//  Math.swift
//  SpriteMath
//

/// Elementary functions in Swift, ported from musl's libm, for code that
/// can't call the platform's libm (an Embedded Swift guest) and for
/// results that are the same on every platform.
///
/// Each function is musl's, with its constants, its order of operations
/// and its special cases. Swift doesn't fuse a multiply and an add unless
/// asked to, so the results are the same bits wherever IEEE 754 single and
/// double precision are; the platform's libm, which differs between
/// platforms in the last bit, isn't called. Only a nan's sign and payload
/// are the processor's own.
///
/// `acos` takes a square root with `squareRoot()`, which IEEE 754 rounds
/// correctly everywhere; in an Embedded build it's a call to `sqrtf`.
///
/// Error bounds are musl's: within 1 ulp of the exact result, and `fmod`
/// exact.
///
/// Origins and their notices:
///
/// - `sin`, `cos`, `atan`, `atan2` and `acos` are FreeBSD's msun, from
///   Sun Microsystems: "Copyright (C) 1993 by Sun Microsystems, Inc. All
///   rights reserved. Developed at SunPro, a Sun Microsystems, Inc.
///   business. Permission to use, copy, modify, and distribute this
///   software is freely granted, provided that this notice is preserved."
/// - `pow` is Arm's optimized-routines: "Copyright (c) 2017-2018, Arm
///   Limited. SPDX-License-Identifier: MIT".
/// - `fmod` is musl's own: "Copyright © 2005-2020 Rich Felker, et al.",
///   MIT licensed.
public enum Math {}

extension Math {

    /// The bits of a `Float`.
    @inline(__always)
    static func bits(_ x: Float) -> UInt32 {
        x.bitPattern
    }

    /// A `Float` of the given bits.
    @inline(__always)
    static func float(_ bits: UInt32) -> Float {
        Float(bitPattern: bits)
    }
}
