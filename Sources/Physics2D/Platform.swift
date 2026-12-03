//
//  Platform.swift
//  Physics2D
//
//  Box2D's atomics (core.h, platform.h), bit operations (platform.h) and
//  SIMD width (simd.c). SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  The port runs single-threaded, so an atomic is a plain value and its
//  operations are plain loads and stores, in the same order as Box2D's.
//

// MARK: Atomics

struct b2AtomicInt {
    var value: Int32 = 0
}

struct b2AtomicU32 {
    var value: UInt32 = 0
}

struct b2AtomicI64 {
    var value: Int64 = 0
}

@inline(__always)
func b2AtomicStoreInt(_ a: inout b2AtomicInt, _ value: Int32) {
    a.value = value
}

@inline(__always)
func b2AtomicLoadInt(_ a: b2AtomicInt) -> Int32 {
    a.value
}

@inline(__always)
@discardableResult
func b2AtomicFetchAddInt(_ a: inout b2AtomicInt, _ increment: Int32) -> Int32 {
    let old = a.value
    a.value = old &+ increment
    return old
}

@inline(__always)
@discardableResult
func b2AtomicFetchOrU16(_ a: inout UInt16, _ mask: UInt16) -> UInt16 {
    let old = a
    a = old | mask
    return old
}

@inline(__always)
func b2AtomicCompareExchangeInt(_ a: inout b2AtomicInt, _ expected: Int32, _ desired: Int32) -> Bool {
    if a.value == expected {
        a.value = desired
        return true
    }
    return false
}

@inline(__always)
func b2AtomicStoreU32(_ a: inout b2AtomicU32, _ value: UInt32) {
    a.value = value
}

@inline(__always)
func b2AtomicLoadU16(_ a: UInt16) -> UInt16 {
    a
}

@inline(__always)
func b2AtomicLoadU32(_ a: b2AtomicU32) -> UInt32 {
    a.value
}

@inline(__always)
func b2AtomicLoadU32Raw(_ a: UInt32) -> UInt32 {
    a
}

@inline(__always)
@discardableResult
func b2AtomicFetchOrU32(_ a: inout UInt32, _ mask: UInt32) -> UInt32 {
    let old = a
    a = old | mask
    return old
}

@inline(__always)
@discardableResult
func b2AtomicFetchAddI64(_ a: inout b2AtomicI64, _ increment: Int64) -> Int64 {
    let old = a.value
    a.value = old &+ increment
    return old
}

@inline(__always)
func b2AtomicLoadI64(_ a: b2AtomicI64) -> Int64 {
    a.value
}

/// Box2D logs when the CPU flushes denormals, as results then differ. Swift
/// can't read the floating point control register without assembly; the
/// port never enables flushing, so this is false, as it is on wasm.
@inline(__always)
func b2IsDenormalFlushEnabled() -> Bool {
    false
}

// MARK: Bits

@inline(__always)
func b2CTZ32(_ block: UInt32) -> UInt32 {
    UInt32(block.trailingZeroBitCount)
}

@inline(__always)
func b2CLZ32(_ value: UInt32) -> UInt32 {
    UInt32(value.leadingZeroBitCount)
}

@inline(__always)
func b2CTZ64(_ block: UInt64) -> UInt32 {
    UInt32(block.trailingZeroBitCount)
}

@inline(__always)
func b2PopCount64(_ block: UInt64) -> Int32 {
    Int32(block.nonzeroBitCount)
}

@inline(__always)
func b2IsPowerOf2(_ x: Int32) -> Bool {
    (x & (x &- 1)) == 0
}

@inline(__always)
func b2BoundingPowerOf2(_ x: Int32) -> Int32 {
    if x <= 1 {
        return 1
    }

    return 32 - Int32(b2CLZ32(UInt32(bitPattern: x) - 1))
}

@inline(__always)
func b2RoundUpPowerOf2(_ x: Int32) -> Int32 {
    if x <= 1 {
        return 1
    }

    return 1 << (32 - Int32(b2CLZ32(UInt32(bitPattern: x) - 1)))
}

// MARK: simd.c

/// The SIMD width of the contact solver's wide constraints. Box2D's scalar
/// build (`B2_SIMD_NONE`) packs four lanes, as SSE2 and Neon do.
@inline(__always)
func b2GetSIMDWidth() -> Int32 {
    4
}
