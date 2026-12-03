//
//  BitSet.swift
//  Physics2D
//
//  Box2D's bitset.h and bitset.c, and `b2CountSetBits` of table.c.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Bit set provides fast operations on large arrays of bits.
///
/// A bit index or count is C's `uint32_t`; the functions take any integer
/// and convert it as C does an `int` argument, so `b2SetBit(&set, contactId)`
/// reads as C's.
struct b2BitSet {
    var bits: UnsafeMutablePointer<UInt64>? = nil
    var blockCapacity: UInt32 = 0
    var blockCount: UInt32 = 0
}

func b2CreateBitSet<I: BinaryInteger>(_ capacity: I) -> b2BitSet {
    let bitCapacity = UInt32(truncatingIfNeeded: capacity)
    var bitSet = b2BitSet()

    bitSet.blockCapacity = (bitCapacity + UInt32(MemoryLayout<UInt64>.size) * 8 - 1) / (UInt32(MemoryLayout<UInt64>.size) * 8)
    bitSet.blockCount = 0
    bitSet.bits = b2Alloc(Int(bitSet.blockCapacity) * MemoryLayout<UInt64>.size)?.bindMemory(to: UInt64.self, capacity: Int(bitSet.blockCapacity))
    if let bits = bitSet.bits {
        bits.initialize(repeating: 0, count: Int(bitSet.blockCapacity))
    }
    return bitSet
}

func b2DestroyBitSet(_ bitSet: inout b2BitSet) {
    b2Free(UnsafeMutableRawPointer(bitSet.bits), Int(bitSet.blockCapacity) * MemoryLayout<UInt64>.size)
    bitSet.blockCapacity = 0
    bitSet.blockCount = 0
    bitSet.bits = nil
}

func b2SetBitCountAndClear<I: BinaryInteger>(_ bitSet: inout b2BitSet, _ count: I) {
    let bitCount = UInt32(truncatingIfNeeded: count)
    let blockCount = (bitCount + UInt32(MemoryLayout<UInt64>.size) * 8 - 1) / (UInt32(MemoryLayout<UInt64>.size) * 8)
    if bitSet.blockCapacity < blockCount {
        b2DestroyBitSet(&bitSet)
        let newBitCapacity = bitCount + (bitCount >> 1)
        bitSet = b2CreateBitSet(newBitCapacity)
    }

    bitSet.blockCount = blockCount
    if blockCount > 0 {
        bitSet.bits!.update(repeating: 0, count: Int(bitSet.blockCount))
    }
}

func b2GrowBitSet(_ bitSet: inout b2BitSet, _ blockCount: UInt32) {
    B2_ASSERT(blockCount > bitSet.blockCount)
    if blockCount > bitSet.blockCapacity {
        let oldCapacity = bitSet.blockCapacity
        bitSet.blockCapacity = blockCount + blockCount / 2
        let newBits = b2Alloc(Int(bitSet.blockCapacity) * MemoryLayout<UInt64>.size)!.bindMemory(to: UInt64.self, capacity: Int(bitSet.blockCapacity))
        newBits.initialize(repeating: 0, count: Int(bitSet.blockCapacity))
        B2_ASSERT(bitSet.bits != nil)
        newBits.update(from: bitSet.bits!, count: Int(oldCapacity))
        b2Free(UnsafeMutableRawPointer(bitSet.bits), Int(oldCapacity) * MemoryLayout<UInt64>.size)
        bitSet.bits = newBits
    }

    bitSet.blockCount = blockCount
}

func b2InPlaceUnion(_ setA: inout b2BitSet, _ setB: b2BitSet) {
    B2_ASSERT(setA.blockCount == setB.blockCount)
    let blockCount = setA.blockCount
    for i in 0 ..< Int(blockCount) {
        setA.bits![i] |= setB.bits![i]
    }
}

func b2CountSetBits(_ bitSet: b2BitSet) -> Int32 {
    var popCount: Int32 = 0
    let blockCount = bitSet.blockCount
    for i in 0 ..< Int(blockCount) {
        popCount += b2PopCount64(bitSet.bits![i])
    }

    return popCount
}

@inline(__always)
func b2SetBit<I: BinaryInteger>(_ bitSet: inout b2BitSet, _ index: I) {
    let bitIndex = UInt32(truncatingIfNeeded: index)
    let blockIndex = bitIndex / 64
    B2_ASSERT(blockIndex < bitSet.blockCount)
    bitSet.bits![Int(blockIndex)] |= (UInt64(1) << (bitIndex % 64))
}

@inline(__always)
func b2SetBitGrow<I: BinaryInteger>(_ bitSet: inout b2BitSet, _ index: I) {
    let bitIndex = UInt32(truncatingIfNeeded: index)
    let blockIndex = bitIndex / 64
    if blockIndex >= bitSet.blockCount {
        b2GrowBitSet(&bitSet, blockIndex + 1)
    }
    bitSet.bits![Int(blockIndex)] |= (UInt64(1) << (bitIndex % 64))
}

@inline(__always)
func b2ClearBit<I: BinaryInteger>(_ bitSet: inout b2BitSet, _ index: I) {
    let bitIndex = UInt32(truncatingIfNeeded: index)
    let blockIndex = bitIndex / 64
    if blockIndex >= bitSet.blockCount {
        return
    }
    bitSet.bits![Int(blockIndex)] &= ~(UInt64(1) << (bitIndex % 64))
}

@inline(__always)
func b2GetBit<I: BinaryInteger>(_ bitSet: b2BitSet, _ index: I) -> Bool {
    let bitIndex = UInt32(truncatingIfNeeded: index)
    let blockIndex = bitIndex / 64
    if blockIndex >= bitSet.blockCount {
        return false
    }
    return (bitSet.bits![Int(blockIndex)] & (UInt64(1) << (bitIndex % 64))) != 0
}

@inline(__always)
func b2GetBitSetBytes(_ bitSet: b2BitSet) -> Int32 {
    Int32(bitSet.blockCapacity) * Int32(MemoryLayout<UInt64>.size)
}
