//
//  ArenaAllocator.swift
//  Physics2D
//
//  Box2D's arena_allocator.h and arena_allocator.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

struct b2StackEntry {
    var data: UnsafeMutableRawPointer? = nil
    var name: StaticString = ""
    var size: Int32 = 0
    var usedMalloc: Bool = false
}

/// This is a stack-like arena allocator used for fast per step allocations.
/// You must nest allocate/free pairs. The code will B2_ASSERT
/// if you try to interleave multiple allocate/free pairs.
/// This allocator uses the heap if space is insufficient.
/// I could remove the need to free entries individually.
struct b2Stack {
    var data: UnsafeMutableRawPointer? = nil
    var capacity: Int32 = 0
    var index: Int32 = 0

    var allocation: Int32 = 0
    var maxAllocation: Int32 = 0

    var entries = b2Array<b2StackEntry>()
}

func b2CreateStack(_ capacity: Int32) -> b2Stack {
    B2_ASSERT(capacity >= 0)
    var allocator = b2Stack()
    allocator.capacity = capacity
    allocator.data = b2Alloc(Int(capacity))
    allocator.allocation = 0
    allocator.maxAllocation = 0
    allocator.index = 0
    b2Array_CreateN(&allocator.entries, 32)
    return allocator
}

func b2DestroyStack(_ allocator: inout b2Stack) {
    b2Array_Destroy(&allocator.entries)
    b2Free(allocator.data, Int(allocator.capacity))
}

/// Box2D's `b2StackAlloc`: `size` bytes, 64 byte aligned. Bind or assume
/// the type you store there, as C casts the `void*`:
///
///     let ids = b2StackAlloc(&world.pointee.stack, count * Int32(MemoryLayout<Int32>.stride), "ids")!
///         .bindMemory(to: Int32.self, capacity: Int(count))
func b2StackAlloc(_ alloc: inout b2Stack, _ size: Int32, _ name: StaticString) -> UnsafeMutableRawPointer? {
    let alignedSize = ((size - 1) | (Int32(B2_ALIGNMENT) - 1)) + 1

    var entry = b2StackEntry()
    entry.size = alignedSize
    entry.name = name
    if alloc.index + alignedSize > alloc.capacity {
        // fall back to the heap (undesirable)
        entry.data = b2Alloc(Int(alignedSize))
        entry.usedMalloc = true

        B2_ASSERT((UInt(bitPattern: entry.data) & UInt(B2_ALIGNMENT - 1)) == 0)
    } else {
        entry.data = alloc.data.map { $0 + Int(alloc.index) }
        entry.usedMalloc = false
        alloc.index += alignedSize

        B2_ASSERT((UInt(bitPattern: entry.data) & UInt(B2_ALIGNMENT - 1)) == 0)
    }

    alloc.allocation += alignedSize
    if alloc.allocation > alloc.maxAllocation {
        alloc.maxAllocation = alloc.allocation
    }

    b2Array_Push(&alloc.entries, entry)
    return entry.data
}

func b2StackFree(_ alloc: inout b2Stack, _ mem: UnsafeMutableRawPointer?) {
    let entryCount = alloc.entries.count
    B2_ASSERT(entryCount > 0)
    let entry = alloc.entries.data! + Int(entryCount - 1)
    B2_ASSERT(mem == entry.pointee.data)
    if entry.pointee.usedMalloc {
        b2Free(mem, Int(entry.pointee.size))
    } else {
        alloc.index -= entry.pointee.size
    }
    alloc.allocation -= entry.pointee.size
    _ = b2Array_Pop(&alloc.entries)
}

/// Box2D's `b2StackFree` for a typed pointer from `b2StackAlloc`.
@inline(__always)
func b2StackFree<T>(_ alloc: inout b2Stack, _ mem: UnsafeMutablePointer<T>?) {
    b2StackFree(&alloc, UnsafeMutableRawPointer(mem))
}

/// Grow the stack based on usage
func b2GrowStack(_ alloc: inout b2Stack) {
    // Stack must not be in use
    B2_ASSERT(alloc.allocation == 0)

    if alloc.maxAllocation > alloc.capacity {
        b2Free(alloc.data, Int(alloc.capacity))
        alloc.capacity = alloc.maxAllocation + alloc.maxAllocation / 2
        alloc.data = b2Alloc(Int(alloc.capacity))
    }
}

func b2GetStackCapacity(_ alloc: b2Stack) -> Int32 {
    alloc.capacity
}

func b2GetStackAllocation(_ alloc: b2Stack) -> Int32 {
    alloc.allocation
}

func b2GetMaxStackAllocation(_ alloc: b2Stack) -> Int32 {
    alloc.maxAllocation
}
