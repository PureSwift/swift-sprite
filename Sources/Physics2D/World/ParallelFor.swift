//
//  ParallelFor.swift
//  Physics2D
//
//  Box2D's parallel_for.h and parallel_for.c, single-threaded.
//  SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  The world's task functions run a task inline and return no handle, as
//  Box2D's serial fallback does, so each task claims its blocks in order on
//  the calling thread. The blocks are Box2D's: the same ranges, in the same
//  order, with the same worker indices.
//

typealias b2ParallelForCallback = (_ startIndex: Int32, _ endIndex: Int32, _ workerIndex: Int32, _ context: UnsafeMutableRawPointer?) -> Void

/// Shared state for one b2ParallelFor invocation. Workers race on nextBlock to
/// claim work, so a slow chunk can't strand the other threads.
private struct b2ParallelForShared {
    var nextBlock = b2AtomicInt()
    var blockCount: Int32 = 0
    var blockSize: Int32 = 0
    var itemCount: Int32 = 0
}

private func b2ParallelForTrampoline(
    _ shared: inout b2ParallelForShared, _ workerIndex: Int32, _ callback: b2ParallelForCallback, _ context: UnsafeMutableRawPointer?
) {
    let blockCount = shared.blockCount
    let blockSize = shared.blockSize
    let itemCount = shared.itemCount

    while true {
        let blockIndex = b2AtomicFetchAddInt(&shared.nextBlock, 1)
        if blockIndex >= blockCount {
            break
        }

        let start = blockIndex * blockSize
        var end = start + blockSize
        if end > itemCount {
            end = itemCount
        }

        callback(start, end, workerIndex, context)
    }
}

func b2ParallelFor(
    _ world: UnsafeMutablePointer<b2World>, _ callback: b2ParallelForCallback, _ itemCount: Int32, _ minRange: Int32,
    _ context: UnsafeMutableRawPointer?
) {
    if itemCount <= 0 {
        return
    }

    B2_ASSERT(minRange > 0)

    let workerCount = world.pointee.workerCount
    B2_ASSERT(0 < workerCount && workerCount <= B2_MAX_WORKERS)

    // Target multiple blocks per worker to reduce thread stalls.
    // block size grows once items exceed maxBlockCount * minRange
    // so the block count stays bounded and per-block sync overhead stays low.
    let blocksPerWorker: Int32 = 8
    let maxBlockCount = blocksPerWorker * workerCount
    let blockSize: Int32
    let blockCount: Int32
    if itemCount <= minRange * maxBlockCount {
        blockSize = minRange
        blockCount = (itemCount + blockSize - 1) / blockSize
    } else {
        blockSize = (itemCount + maxBlockCount - 1) / maxBlockCount
        blockCount = (itemCount + blockSize - 1) / blockSize
    }

    B2_ASSERT(blockCount >= 1)
    B2_ASSERT(blockSize * blockCount >= itemCount)

    // No point enqueueing more tasks than blocks.
    let taskCount = workerCount < blockCount ? workerCount : blockCount

    var shared = b2ParallelForShared()
    shared.blockCount = blockCount
    shared.blockSize = blockSize
    shared.itemCount = itemCount
    b2AtomicStoreInt(&shared.nextBlock, 0)

    // Each task runs inline, as the world's serial task function does.
    for i in 0 ..< taskCount {
        if world.pointee.taskCount < B2_MAX_TASKS {
            world.pointee.taskCount += 1
        }
        b2ParallelForTrampoline(&shared, i, callback, context)
    }
}
