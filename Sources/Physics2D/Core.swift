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

// MARK: base.h

/// Prototype for user allocation function
/// @param size the allocation size in bytes
/// @param alignment the required alignment, guaranteed to be a power of 2
public typealias b2AllocCallbackFcn = @convention(c) (_ size: Int, _ alignment: Int32) -> UnsafeMutableRawPointer?

/// Prototype for user free function
/// @param mem the memory previously allocated through `b2AllocCallbackFcn`
/// @param size the allocation size in bytes
public typealias b2FreeCallbackFcn = @convention(c) (_ mem: UnsafeMutableRawPointer?, _ size: Int) -> Void

/// Use this to receive log messages from Box2D, such as invalid input.
public typealias b2LogCallbackFcn = @convention(c) (_ message: UnsafePointer<CChar>?) -> Void

public let B2_VERSION_MAJOR: Int32 = 3
public let B2_VERSION_MINOR: Int32 = 2
public let B2_VERSION_REVISION: Int32 = 0

/// Always false: Box2D's AVX2 path isn't ported, the solver runs Box2D's
/// scalar code.
public func b2IsAVX2Available() -> Bool {
    false
}

// MARK: core.h

/// Box2D's `B2_DEBUG`.
#if DEBUG
let B2_DEBUG = true
#else
let B2_DEBUG = false
#endif

/// Use to validate definitions. Do not take my cookie.
let B2_SECRET_COOKIE: Int32 = 1_152_023

/// Box2D's `B2_CHECK_DEF`: asserts that a definition came from its
/// `b2Default*Def` function.
@inline(__always)
func B2_CHECK_DEF(_ internalValue: Int32, file: StaticString = #file, line: UInt = #line) {
    B2_ASSERT(internalValue == B2_SECRET_COOKIE, file: file, line: line)
}

/// Box2D's `B2_CHECK_INPUT` and `B2_CHECK_INPUT_RETURN`, which return from
/// the calling function, so here they return the condition for a `guard`:
///
///     guard B2_CHECK_INPUT(b2IsValidFloat(timeStep)) else { return }
///     guard B2_CHECK_INPUT(b2IsValidVec2(def.gravity)) else { return b2WorldId() }
///
/// When the condition is false this logs "invalid input" and asserts, as
/// Box2D does.
@inline(__always)
func B2_CHECK_INPUT(
    _ condition: Bool, _ text: StaticString = "", function: StaticString = #function, file: StaticString = #file,
    line: UInt = #line
) -> Bool {
    if condition == false {
        b2Log("invalid input: \(text) in \(function)")
        B2_ASSERT(condition, file: file, line: line)
        return false
    }
    return true
}

/// Box2D's `B2_SWAP`.
@inline(__always)
func B2_SWAP<T>(_ x: inout T, _ y: inout T) {
    let temp = x
    x = y
    y = temp
}

/// Use 64 byte alignment for everything. Needed for tree nodes.
let B2_ALIGNMENT: Int = 64

// MARK: core.c

nonisolated(unsafe) private var b2_allocFcn: b2AllocCallbackFcn? = nil
nonisolated(unsafe) private var b2_freeFcn: b2FreeCallbackFcn? = nil
nonisolated(unsafe) private var b2_byteCount: Int64 = 0

/// This allows the user to override the allocation functions. These should be
/// set during application startup.
public func b2SetAllocator(_ allocFcn: b2AllocCallbackFcn?, _ freeFcn: b2FreeCallbackFcn?) {
    b2_allocFcn = allocFcn
    b2_freeFcn = freeFcn
}

/// @return the total bytes allocated by Box2D
public func b2GetByteCount() -> Int {
    Int(b2_byteCount)
}

/// Box2D's `b2Alloc`: 64 byte aligned, as Box2D's own. Not zeroed. A zero
/// size returns nil.
func b2Alloc(_ size: Int) -> UnsafeMutableRawPointer? {
    if size == 0 {
        return nil
    }

    b2_byteCount += Int64(size)

    // Allocation must be a multiple of alignment or risk a seg fault
    // https://en.cppreference.com/w/c/memory/aligned_alloc
    let alignedSize = ((size - 1) | (B2_ALIGNMENT - 1)) + 1

    if let allocFcn = b2_allocFcn {
        let ptr = allocFcn(alignedSize, Int32(B2_ALIGNMENT))
        B2_ASSERT(ptr != nil)
        B2_ASSERT((UInt(bitPattern: ptr) & UInt(B2_ALIGNMENT - 1)) == 0)
        return ptr
    }

    return UnsafeMutableRawPointer.allocate(byteCount: alignedSize, alignment: B2_ALIGNMENT)
}

/// Box2D's `b2AllocZero`.
func b2AllocZero(_ size: Int) -> UnsafeMutableRawPointer? {
    let memory = b2Alloc(size)
    memory?.initializeMemory(as: UInt8.self, repeating: 0, count: size)
    return memory
}

/// Box2D's `b2Free`: `size` is the size it was allocated with.
func b2Free(_ mem: UnsafeMutableRawPointer?, _ size: Int) {
    guard let mem else {
        return
    }

    if let freeFcn = b2_freeFcn {
        let alignedSize = size > 0 ? ((size - 1) | (B2_ALIGNMENT - 1)) + 1 : 0
        freeFcn(mem, alignedSize)
    } else {
        mem.deallocate()
    }

    b2_byteCount -= Int64(size)
}

/// Box2D's `b2GrowAlloc`: a new allocation of `newSize` with the first
/// `oldSize` bytes of `oldMem`, which is freed.
func b2GrowAlloc(_ oldMem: UnsafeMutableRawPointer?, _ oldSize: Int, _ newSize: Int) -> UnsafeMutableRawPointer? {
    B2_ASSERT(newSize > oldSize)
    let newMem = b2Alloc(newSize)
    if oldSize > 0 {
        newMem!.copyMemory(from: oldMem!, byteCount: oldSize)
        b2Free(oldMem, oldSize)
    }
    return newMem
}

/// Box2D's `b2GrowAllocZero`: as `b2GrowAlloc`, with the new bytes zeroed.
func b2GrowAllocZero(_ oldMem: UnsafeMutableRawPointer?, _ oldSize: Int, _ newSize: Int) -> UnsafeMutableRawPointer? {
    B2_ASSERT(newSize > oldSize)
    let newMem = b2Alloc(newSize)
    if oldSize > 0 {
        newMem!.copyMemory(from: oldMem!, byteCount: oldSize)
        b2Free(oldMem, oldSize)
    }
    (newMem! + oldSize).initializeMemory(as: UInt8.self, repeating: 0, count: newSize - oldSize)
    return newMem
}

/// Box2D's `B2_ALLOC_ARRAY`: `count` elements of `T`, from `b2Alloc`.
@inline(__always)
func B2_ALLOC_ARRAY<T>(_ count: Int32, _ type: T.Type) -> UnsafeMutablePointer<T>? {
    b2Alloc(Int(count) * MemoryLayout<T>.stride)?.bindMemory(to: T.self, capacity: Int(count))
}

/// Box2D's `B2_FREE_ARRAY`.
@inline(__always)
func B2_FREE_ARRAY<T>(_ mem: UnsafeMutablePointer<T>?, _ count: Int32, _ type: T.Type) {
    b2Free(UnsafeMutableRawPointer(mem), Int(count) * MemoryLayout<T>.stride)
}

/// Box2D's `B2_ALLOC_STRUCT`.
@inline(__always)
func B2_ALLOC_STRUCT<T>(_ type: T.Type) -> UnsafeMutablePointer<T>? {
    b2Alloc(MemoryLayout<T>.stride)?.bindMemory(to: T.self, capacity: 1)
}

/// Box2D's `B2_FREE_STRUCT`.
@inline(__always)
func B2_FREE_STRUCT<T>(_ mem: UnsafeMutablePointer<T>?, _ type: T.Type) {
    b2Free(UnsafeMutableRawPointer(mem), MemoryLayout<T>.stride)
}

private func b2DefaultLogFcn(_ message: String) {
    print("Box2D: \(message)")
}

nonisolated(unsafe) private var b2LogHandler: b2LogCallbackFcn? = nil

/// Override the default logging function, which prints "Box2D: " and the
/// message.
public func b2SetLogCallback(_ logFcn: b2LogCallbackFcn?) {
    B2_ASSERT(logFcn != nil)
    b2LogHandler = logFcn
}

/// Box2D's `b2Log`. Box2D formats with `printf`; here the caller formats
/// with string interpolation.
func b2Log(_ message: String) {
    if let handler = b2LogHandler {
        var message = message
        message.withUTF8 { utf8 in
            // C's 512 byte buffer, as vsnprintf truncates
            let count = min(utf8.count, 511)
            withUnsafeTemporaryAllocation(of: CChar.self, capacity: count + 1) { buffer in
                for i in 0 ..< count {
                    buffer[i] = CChar(truncatingIfNeeded: utf8[i])
                }
                buffer[count] = 0
                handler(UnsafePointer(buffer.baseAddress))
            }
        }
    } else {
        b2DefaultLogFcn(message)
    }
}
