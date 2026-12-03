//
//  Table.swift
//  Physics2D
//
//  Box2D's table.h and table.c: the hash set of shape pair keys.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Box2D's table counters (`B2_SNOOP_TABLE_COUNTERS`) are off outside its
//  own shared library build, and aren't ported.
//

/// C's `B2_SHAPE_PAIR_KEY`: the key of a pair of shape ids, the smaller
/// first.
@inline(__always)
func B2_SHAPE_PAIR_KEY(_ K1: Int32, _ K2: Int32) -> UInt64 {
    K1 < K2
        ? UInt64(UInt32(bitPattern: K1)) << 32 | UInt64(UInt32(bitPattern: K2))
        : UInt64(UInt32(bitPattern: K2)) << 32 | UInt64(UInt32(bitPattern: K1))
}

// I need a good hash because the keys are built from pairs of increasing integers.
// A simple hash like hash = (integer1 XOR integer2) has many collisions.
// https://lemire.me/blog/2018/08/15/fast-strongly-universal-64-bit-hashing-everywhere/
// https://preshing.com/20130107/this-hash-set-is-faster-than-a-judy-array/
@inline(__always)
func b2KeyHash(_ key: UInt64) -> UInt64 {
    // Murmur hash
    var h = key
    h ^= h >> 33
    h = h &* 0xff51_afd7_ed55_8ccd
    h ^= h >> 33
    h = h &* 0xc4ce_b9fe_1a85_ec53
    h ^= h >> 33

    return h
}

struct b2SetItem {
    var key: UInt64 = 0
}

struct b2HashSet {
    var items: UnsafeMutablePointer<b2SetItem>? = nil
    var capacity: UInt32 = 0
    var count: UInt32 = 0
}

func b2CreateSet(_ capacity: Int32) -> b2HashSet {
    var set = b2HashSet()

    // Capacity must be a power of 2
    if capacity > 16 {
        set.capacity = UInt32(b2RoundUpPowerOf2(capacity))
    } else {
        set.capacity = 16
    }

    set.count = 0
    set.items = b2Alloc(Int(set.capacity) * MemoryLayout<b2SetItem>.stride)!.bindMemory(to: b2SetItem.self, capacity: Int(set.capacity))
    set.items!.initialize(repeating: b2SetItem(), count: Int(set.capacity))

    return set
}

func b2DestroySet(_ set: inout b2HashSet) {
    b2Free(UnsafeMutableRawPointer(set.items), Int(set.capacity) * MemoryLayout<b2SetItem>.stride)
    set.items = nil
    set.count = 0
    set.capacity = 0
}

func b2ClearSet(_ set: inout b2HashSet) {
    set.count = 0
    set.items!.update(repeating: b2SetItem(), count: Int(set.capacity))
}

private func b2FindSlot(_ set: b2HashSet, _ key: UInt64, _ hash: UInt64) -> Int32 {
    let capacity = set.capacity
    var index = UInt32(truncatingIfNeeded: hash) & (capacity - 1)
    let items = set.items!
    while items[Int(index)].key != 0 && items[Int(index)].key != key {
        index = (index + 1) & (capacity - 1)
    }

    return Int32(bitPattern: index)
}

private func b2AddKeyHaveCapacity(_ set: inout b2HashSet, _ key: UInt64, _ hash: UInt64) {
    let index = b2FindSlot(set, key, hash)
    let items = set.items!
    B2_ASSERT(items[index].key == 0)

    items[index].key = key
    set.count += 1
}

private func b2GrowTable(_ set: inout b2HashSet) {
    let oldCount = set.count
    let oldCapacity = set.capacity
    let oldItems = set.items!

    set.count = 0
    // Capacity must be a power of 2
    set.capacity = 2 * oldCapacity
    set.items = b2Alloc(Int(set.capacity) * MemoryLayout<b2SetItem>.stride)!.bindMemory(to: b2SetItem.self, capacity: Int(set.capacity))
    set.items!.initialize(repeating: b2SetItem(), count: Int(set.capacity))

    // Transfer items into new array
    for i in 0 ..< Int(oldCapacity) {
        let item = oldItems + i
        if item.pointee.key == 0 {
            // this item was empty
            continue
        }

        let hash = b2KeyHash(item.pointee.key)
        b2AddKeyHaveCapacity(&set, item.pointee.key, hash)
    }

    B2_ASSERT(set.count == oldCount)

    b2Free(UnsafeMutableRawPointer(oldItems), Int(oldCapacity) * MemoryLayout<b2SetItem>.stride)
}

func b2ContainsKey(_ set: b2HashSet, _ key: UInt64) -> Bool {
    // key of zero is a sentinel
    B2_VALIDATE(key != 0)

    let hash = b2KeyHash(key)
    let index = b2FindSlot(set, key, hash)
    return set.items![index].key == key
}

func b2ContainsHashedKey(_ set: b2HashSet, _ key: UInt64, _ hash: UInt64) -> Bool {
    // key of zero is a sentinel
    B2_VALIDATE(key != 0)

    let index = b2FindSlot(set, key, hash)
    return set.items![index].key == key
}

func b2GetHashSetBytes(_ set: b2HashSet) -> Int32 {
    Int32(set.capacity) * Int32(MemoryLayout<b2SetItem>.stride)
}

/// Returns true if key was already in set
@discardableResult
func b2AddKey(_ set: inout b2HashSet, _ key: UInt64) -> Bool {
    // key of zero is a sentinel
    B2_ASSERT(key != 0)

    let hash = b2KeyHash(key)
    B2_ASSERT(hash != 0)

    let index = b2FindSlot(set, key, hash)
    if set.items![index].key != 0 {
        // Already in set
        B2_ASSERT(set.items![index].key == key)
        return true
    }

    if 2 * set.count >= set.capacity {
        b2GrowTable(&set)
    }

    b2AddKeyHaveCapacity(&set, key, hash)
    return false
}

/// Returns true if the key was found
/// See https://en.wikipedia.org/wiki/Open_addressing
@discardableResult
func b2RemoveKey(_ set: inout b2HashSet, _ key: UInt64) -> Bool {
    let hash = b2KeyHash(key)
    var i = b2FindSlot(set, key, hash)
    let items = set.items!
    if items[i].key == 0 {
        // Not in set
        return false
    }

    // Mark item i as unoccupied
    items[i].key = 0

    B2_ASSERT(set.count > 0)
    set.count -= 1

    // Attempt to fill item i
    var j = i
    let capacity = set.capacity
    while true {
        j = (j + 1) & Int32(bitPattern: capacity - 1)
        if items[j].key == 0 {
            break
        }

        // k is the first item for the hash of j
        let hash_j = b2KeyHash(items[j].key)
        let k = Int32(truncatingIfNeeded: hash_j & UInt64(capacity - 1))

        // determine if k lies cyclically in (i,j]
        // i <= j: | i..k..j |
        // i > j: |.k..j  i....| or |....j     i..k.|
        if i <= j {
            if i < k && k <= j {
                continue
            }
        } else {
            if i < k || k <= j {
                continue
            }
        }

        // Move j into i
        items[i] = items[j]

        // Mark item j as unoccupied
        items[j].key = 0

        i = j
    }

    return true
}

@inline(__always)
func b2GetSetCount(_ set: b2HashSet) -> Int32 {
    Int32(bitPattern: set.count)
}

@inline(__always)
func b2GetSetCapacity(_ set: b2HashSet) -> Int32 {
    Int32(bitPattern: set.capacity)
}
