//
//  IdPool.swift
//  Physics2D
//
//  Box2D's id_pool.h and id_pool.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

struct b2IdPool {
    var freeArray = b2Array<Int32>()
    var nextIndex: Int32 = 0
}

func b2CreateIdPool() -> b2IdPool {
    var pool = b2IdPool()
    b2Array_CreateN(&pool.freeArray, 32)
    return pool
}

func b2DestroyIdPool(_ pool: inout b2IdPool) {
    b2Array_Destroy(&pool.freeArray)
    pool = b2IdPool()
}

func b2AllocId(_ pool: inout b2IdPool) -> Int32 {
    let count = pool.freeArray.count
    if count > 0 {
        let id = b2Array_Pop(&pool.freeArray)
        return id
    }

    let id = pool.nextIndex
    pool.nextIndex += 1
    return id
}

func b2FreeId(_ pool: inout b2IdPool, _ id: Int32) {
    B2_ASSERT(pool.nextIndex > 0)
    B2_ASSERT(0 <= id && id < pool.nextIndex)
    b2Array_Push(&pool.freeArray, id)
}

func b2ValidateFreeId(_ pool: b2IdPool, _ id: Int32) {
    if B2_ENABLE_VALIDATION {
        let freeCount = pool.freeArray.count
        for i in 0 ..< freeCount {
            if pool.freeArray[i] == id {
                return
            }
        }

        B2_ASSERT(false)
    }
}

func b2ValidateUsedId(_ pool: b2IdPool, _ id: Int32) {
    if B2_ENABLE_VALIDATION {
        let freeCount = pool.freeArray.count
        for i in 0 ..< freeCount {
            if pool.freeArray[i] == id {
                B2_ASSERT(false)
            }
        }
    }
}

@inline(__always)
func b2GetIdCount(_ pool: b2IdPool) -> Int32 {
    pool.nextIndex - pool.freeArray.count
}

@inline(__always)
func b2GetIdCapacity(_ pool: b2IdPool) -> Int32 {
    pool.nextIndex
}

@inline(__always)
func b2GetIdBytes(_ pool: b2IdPool) -> Int32 {
    b2Array_ByteCount(pool.freeArray)
}
