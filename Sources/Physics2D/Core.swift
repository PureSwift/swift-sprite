//
//  Core.swift
//  Physics2D
//
//  Box2D's base.h, core.h and core.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Used to indicate an unset or invalid index value.
public let B2_NULL_INDEX: Int32 = -1

/// Box2D's `B2_ASSERT`: checked in debug builds only, as Box2D's release
/// build defines `NDEBUG`.
@inline(__always)
func B2_ASSERT(_ condition: @autoclosure () -> Bool, file: StaticString = #file, line: UInt = #line) {
    assert(condition(), "Box2D assertion failed", file: file, line: line)
}

/// Box2D's `B2_VALIDATE`: off, as in Box2D's default build.
@inline(__always)
func B2_VALIDATE(_ condition: @autoclosure () -> Bool) {}

/// Starting hash value.
public let B2_HASH_INIT: UInt32 = 5381

/// Simple djb2 hash function for determinism testing
public func b2Hash(_ hash: UInt32, _ data: UnsafeRawBufferPointer) -> UInt32 {
    var result = hash
    for byte in data {
        result = (result << 5) &+ result &+ UInt32(byte)
    }
    return result
}

/// Simple djb2 hash function for determinism testing
public func b2Hash(_ hash: UInt32, _ data: UnsafePointer<UInt8>, _ count: Int32) -> UInt32 {
    b2Hash(hash, UnsafeRawBufferPointer(start: data, count: Int(count)))
}
