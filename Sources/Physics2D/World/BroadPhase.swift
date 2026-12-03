//
//  BroadPhase.swift
//  Physics2D
//
//  Box2D's broad_phase.c. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  C's fixed local arrays (the traversal stacks, the candidate batch, the
//  seed queue and the radix sort's digit counts) are temporary allocations
//  of the same size. Prefetching is a hint with no effect on results, and
//  `b2PrefetchHash` is a no-op. The tasks run inline: `b2ParallelFor` is
//  serial and the world's task function runs the tree update at once.
//

func b2CreateBroadPhase(_ bp: inout b2BroadPhase, _ capacity: b2Capacity) {
    // _Static_assert( b2_bodyTypeCount == 3, "must be three body types" )

    bp.pairSet = b2CreateSet(b2MaxInt(32, 2 * capacity.contactCount))

    let staticCapacity = b2MaxInt(16, capacity.staticShapeCount)
    b2CreateDynamicTreeInternal(&bp.trees[Int(b2_staticBody.rawValue)], staticCapacity)

    let kinematicCapacity: Int32 = 16
    b2CreateDynamicTreeInternal(&bp.trees[Int(b2_kinematicBody.rawValue)], kinematicCapacity)

    let dynamicCapacity = b2MaxInt(16, capacity.dynamicShapeCount)
    b2CreateDynamicTreeInternal(&bp.trees[Int(b2_dynamicBody.rawValue)], dynamicCapacity)

    bp.movedSiblings = nil
}

func b2DestroyBroadPhase(_ bp: inout b2BroadPhase) {
    for i in 0 ..< Int(b2_bodyTypeCount.rawValue) {
        b2DestroyDynamicTreeInternal(&bp.trees[i])
    }

    b2DestroySet(&bp.pairSet)

    bp = b2BroadPhase()
}

func b2BroadPhase_CreateProxy(
    _ bp: inout b2BroadPhase, _ proxyType: b2BodyType, _ aabb: b2AABB, _ categoryBits: UInt64, _ shapeIndex: Int32,
    _ forcePairCreation: Bool
) -> Int32 {
    B2_ASSERT(proxyType.rawValue < b2_bodyTypeCount.rawValue)

    let mark = (proxyType != b2_staticBody || forcePairCreation)

    let proxyId = b2CreateTreeProxyInternal(
        &bp.trees[Int(proxyType.rawValue)], aabb, categoryBits, UInt64(bitPattern: Int64(shapeIndex)), mark
    )
    let proxyKey = B2_PROXY_KEY(proxyId, proxyType)
    return proxyKey
}

func b2BroadPhase_DestroyProxy(_ bp: inout b2BroadPhase, _ proxyKey: Int32) {
    let proxyType = B2_PROXY_TYPE(proxyKey)
    let proxyId = B2_PROXY_ID(proxyKey)

    B2_ASSERT(proxyType.rawValue < b2_bodyTypeCount.rawValue)
    b2DestroyTreeProxy(&bp.trees[Int(proxyType.rawValue)], proxyId)
}

func b2BroadPhase_MoveProxy(_ bp: inout b2BroadPhase, _ proxyKey: Int32, _ aabb: b2AABB) {
    let proxyType = B2_PROXY_TYPE(proxyKey)
    let proxyId = B2_PROXY_ID(proxyKey)

    let mark = true
    b2DynamicTree_MoveProxyInternal(&bp.trees[Int(proxyType.rawValue)], proxyId, aabb, mark)
}

// Gather the sibling pairs with a moved node. This is done serially it is cache friendly.
private func b2GatherMovedSiblings(_ tree: b2DynamicTree, _ pairIndices: UnsafeMutablePointer<Int32>?) -> Int32 {
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let nodeEnd = tree.nodeEnd

    var count: Int32 = 0

    // Skip the root.
    var pair: Int32 = 2
    while pair < nodeEnd {
        // Push when either sibling moved.
        if ((nodes[pair].flagIndex | nodes[pair + 1].flagIndex) & B2_MOVED_NODE) != 0 {
            pairIndices![count] = pair
            count += 1
        }
        pair += 2
    }

    return count
}

private let B2_CANDIDATE_BATCH: Int32 = 32

private struct b2CandidatePair {
    var shapeIdA: Int32 = 0
    var shapeIdB: Int32 = 0
}

private struct b2PairContext {
    var world: UnsafeMutablePointer<b2World>
    var pairKeys: UnsafeMutablePointer<b2Array<UInt64>>
    /// C's `b2CandidatePair batch[B2_CANDIDATE_BATCH]`.
    var batch: UnsafeMutablePointer<b2CandidatePair>
    var batchCount: Int32 = 0
}

private struct b2NodePair {
    var a = b2TreeNode()
    var b = b2TreeNode()
}

private struct b2IndexPair {
    var a: Int32 = 0
    var b: Int32 = 0
}

/// Runs `body` with a pair context for a worker, its batch on the stack.
private func b2WithPairContext(
    _ world: UnsafeMutablePointer<b2World>, _ workerIndex: Int32, _ body: (inout b2PairContext) -> Void
) {
    withUnsafeTemporaryAllocation(of: b2CandidatePair.self, capacity: Int(B2_CANDIDATE_BATCH)) { batch in
        var pairContext = b2PairContext(
            world: world,
            pairKeys: b2Address(of: &world.pointee.taskContexts[workerIndex].pairKeys),
            batch: batch.baseAddress!
        )
        body(&pairContext)
    }
}

/// A prefetch only warms the cache, so it's a no-op here.
@inline(__always)
private func b2PrefetchHash(_ set: b2HashSet, _ hash: UInt64) {}

private func b2FlushCandidatePairs(_ context: inout b2PairContext) {
    let world = context.world
    let bp = b2Address(of: &world.pointee.broadPhase)

    let count1 = context.batchCount
    context.batchCount = 0

    withUnsafeTemporaryAllocation(of: UInt64.self, capacity: 2 * Int(B2_CANDIDATE_BATCH)) { scratch in
        withUnsafeTemporaryAllocation(of: b2CandidatePair.self, capacity: Int(B2_CANDIDATE_BATCH)) { candidateBuffer in
            // Prefetch hash set entries. Less than 1% gain from this but it might
            // matter more for Box3D. Also, if I switch to verstable then this might
            // not be possible.
            let keys = scratch.baseAddress!
            let hashes = scratch.baseAddress! + Int(B2_CANDIDATE_BATCH)
            for i in 0 ..< count1 {
                let candidate = context.batch + i
                keys[i] = B2_SHAPE_PAIR_KEY(candidate.pointee.shapeIdA, candidate.pointee.shapeIdB)
                hashes[i] = b2KeyHash(keys[i])
                b2PrefetchHash(bp.pointee.pairSet, hashes[i])
            }

            // Cull existing pairs.
            let candidates = candidateBuffer.baseAddress!
            var count2: Int32 = 0
            for i in 0 ..< count1 {
                let pairExists = b2ContainsHashedKey(bp.pointee.pairSet, keys[i], hashes[i])
                if pairExists == false {
                    candidates[count2] = context.batch[i]
                    count2 += 1
                }
            }

            // Prefetch shapes. Again, less than a 1% gain from this. Might matter more for Box3D.
            // (A no-op here.)

            // Filter candidates.
            let pairKeys = context.pairKeys
            for i in 0 ..< count2 {
                let shapeIdA = candidates[i].shapeIdA
                let shapeIdB = candidates[i].shapeIdB

                let shapeA = b2Array_Get(world.pointee.shapes, shapeIdA)
                let shapeB = b2Array_Get(world.pointee.shapes, shapeIdB)

                let bodyIdA = shapeA.pointee.bodyId
                let bodyIdB = shapeB.pointee.bodyId

                // Are the shapes on the same body?
                if bodyIdA == bodyIdB {
                    continue
                }

                // Sensors are handled elsewhere
                if shapeA.pointee.sensorIndex != B2_NULL_INDEX || shapeB.pointee.sensorIndex != B2_NULL_INDEX {
                    continue
                }

                if b2ShouldShapesCollide(shapeA.pointee.filter, shapeB.pointee.filter) == false {
                    continue
                }

                if b2CanCollide(shapeA.pointee.type, shapeB.pointee.type) == false {
                    // For example, no segment vs segment collision
                    continue
                }

                // Does a joint override collision?
                let bodyA = b2Array_Get(world.pointee.bodies, bodyIdA)
                let bodyB = b2Array_Get(world.pointee.bodies, bodyIdB)
                if b2ShouldBodiesCollide(world, bodyA, bodyB) == false {
                    continue
                }

                // Custom user filter
                if shapeA.pointee.enableCustomFiltering || shapeB.pointee.enableCustomFiltering {
                    if let customFilterFcn = world.pointee.customFilterFcn {
                        let idA = b2ShapeId(index1: shapeIdA + 1, world0: world.pointee.worldId, generation: shapeA.pointee.generation)
                        let idB = b2ShapeId(index1: shapeIdB + 1, world0: world.pointee.worldId, generation: shapeB.pointee.generation)
                        let shouldCollide = customFilterFcn(idA, idB, world.pointee.customFilterContext)
                        if shouldCollide == false {
                            continue
                        }
                    }
                }

                // The pair passed the gauntlet. A new contact will be created.
                b2Array_Push(&pairKeys.pointee, B2_SHAPE_PAIR_KEY(shapeIdA, shapeIdB))
            }
        }
    }
}

@inline(__always)
private func b2AddCandidatePair(_ shapeIdA: Int32, _ shapeIdB: Int32, _ context: inout b2PairContext) {
    // Follow shape index order.
    let candidate = context.batch + context.batchCount
    candidate.pointee.shapeIdA = b2MinInt(shapeIdA, shapeIdB)
    candidate.pointee.shapeIdB = b2MaxInt(shapeIdA, shapeIdB)
    context.batchCount += 1
    if context.batchCount == B2_CANDIDATE_BATCH {
        b2FlushCandidatePairs(&context)
    }
}

// Did either move and if so do they overlap?
@inline(__always)
private func b2TestPair(_ a: UnsafeMutablePointer<b2TreeNode>, _ b: UnsafeMutablePointer<b2TreeNode>) -> Bool {
    if ((a.pointee.flagIndex | b.pointee.flagIndex) & B2_MOVED_NODE) == 0 {
        return false
    }

    return b2AABB_Overlaps(a.pointee.aabb, b.pointee.aabb)
}

private func b2CollideProxyAndSubtree(
    _ proxy: UnsafeMutablePointer<b2TreeNode>, _ nodes: UnsafeMutablePointer<b2TreeNode>, _ pair: Int32,
    _ context: inout b2PairContext
) {
    let proxyMark = proxy.pointee.flagIndex & B2_MOVED_NODE
    let boxv = b2LoadAABBV(proxy.pointee.aabb)
    let shapeId = proxy.pointee.shapeIndex

    withUnsafeTemporaryAllocation(of: Int32.self, capacity: Int(B2_TREE_STACK_SIZE)) { stackBuffer in
        let stack = stackBuffer.baseAddress!
        var stackCount: Int32 = 0
        stack[stackCount] = pair
        stackCount += 1

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            let children = nodes + pair

            var movedMask: Int32 = 3
            if proxyMark == 0 {
                movedMask = (b2IsNodeMoved(children[0]) ? 1 : 0) | (b2IsNodeMoved(children[1]) ? 2 : 0)
            }

            var mask = b2OverlapNodePairMask(boxv, children) & movedMask
            while mask != 0 {
                let i = Int32(b2CTZ32(UInt32(bitPattern: mask)))
                mask &= mask - 1

                let node = children + i
                if b2IsLeaf(node.pointee) {
                    b2AddCandidatePair(shapeId, node.pointee.shapeIndex, &context)
                } else {
                    if stackCount < B2_TREE_STACK_SIZE {
                        stack[stackCount] = b2GetLeftChild(node.pointee)
                        stackCount += 1
                    } else {
                        B2_ASSERT(stackCount < B2_TREE_STACK_SIZE)
                    }
                }
            }
        }
    }
}

@inline(__always)
private func b2ExpandPair(
    _ arrayA: UnsafeMutablePointer<b2TreeNode>, _ arrayB: UnsafeMutablePointer<b2TreeNode>, _ nodeA: UnsafeMutablePointer<b2TreeNode>,
    _ nodeB: UnsafeMutablePointer<b2TreeNode>, _ stack: UnsafeMutablePointer<b2IndexPair>, _ stackCount: inout Int32,
    _ context: inout b2PairContext
) {
    let leafA = b2IsLeaf(nodeA.pointee)
    let leafB = b2IsLeaf(nodeB.pointee)
    if leafA && leafB {
        b2AddCandidatePair(nodeA.pointee.shapeIndex, nodeB.pointee.shapeIndex, &context)
    } else if leafA {
        b2CollideProxyAndSubtree(nodeA, arrayB, b2GetLeftChild(nodeB.pointee), &context)
    } else if leafB {
        b2CollideProxyAndSubtree(nodeB, arrayA, b2GetLeftChild(nodeA.pointee), &context)
    } else {
        if stackCount < B2_TREE_STACK_SIZE {
            stack[stackCount] = b2IndexPair(a: b2GetLeftChild(nodeA.pointee), b: b2GetLeftChild(nodeB.pointee))
            stackCount += 1
        } else {
            B2_ASSERT(stackCount < B2_TREE_STACK_SIZE)
        }
    }
}

// This collides two sub-trees against each other. They can live in the same dynamic tree.
// This can only generate pairs cross sub-tree, but not within a sub-tree. This fact means
// this does not generate duplicate pairs.
// For example consider the full binary tree A (B (D  E) C (F G))
// Colliding children of A (B and C) can give pairs (D,F) (D,G) (E,F) and (E,G).
// Then colliding children of B can give the pair (D,E) and for C (F,G).
// So no duplicates even when used for self-collision.
// Whenever a proxy is moved, the flag is propagated up the hierarchy to the root. So
// self collision gathers all those moved internal nodes and collides their subtrees together.
// See Real-time collision detection section 6.3.2. This is faster than querying every moved
// proxy against the whole tree. Scaling is linear instead of linear * log.
// Many other physics engines do this (Bepu, Rapier, etc). So nothing new here.
private func b2CollideCrossPairs(
    _ arrayA: UnsafeMutablePointer<b2TreeNode>, _ arrayB: UnsafeMutablePointer<b2TreeNode>, _ subtreeA: UnsafeMutablePointer<b2TreeNode>,
    _ subtreeB: UnsafeMutablePointer<b2TreeNode>, _ context: inout b2PairContext
) {
    withUnsafeTemporaryAllocation(of: b2IndexPair.self, capacity: Int(B2_TREE_STACK_SIZE)) { stackBuffer in
        let stack = stackBuffer.baseAddress!
        var stackCount: Int32 = 0

        // Seed the stack.
        if b2TestPair(subtreeA, subtreeB) {
            b2ExpandPair(arrayA, arrayB, subtreeA, subtreeB, stack, &stackCount, &context)
        }

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            let pairA = arrayA + pair.a
            let pairB = arrayB + pair.b

            let movedA: Int32 = (b2IsNodeMoved(pairA[0]) ? 0x3 : 0) | (b2IsNodeMoved(pairA[1]) ? 0xC : 0)
            let movedB: Int32 = (b2IsNodeMoved(pairB[0]) ? 0x5 : 0) | (b2IsNodeMoved(pairB[1]) ? 0xA : 0)

            var mask = b2OverlapPairMask(pairA, pairB) & (movedA | movedB)
            while mask != 0 {
                let lane = Int32(b2CTZ32(UInt32(bitPattern: mask)))
                mask &= mask - 1
                b2ExpandPair(arrayA, arrayB, pairA + (lane >> 1), pairB + (lane & 1), stack, &stackCount, &context)
            }
        }
    }
}

// This takes moved internal nodes and collides their sub-trees against each other.
private func b2SelfPairsTask(_ startIndex: Int32, _ endIndex: Int32, _ workerIndex: Int32, _ context: UnsafeMutableRawPointer?) {
    let world = context!.assumingMemoryBound(to: b2World.self)
    let bp = b2Address(of: &world.pointee.broadPhase)
    let tree = b2Address(of: &bp.pointee.trees).base + Int(b2_dynamicBody.rawValue)
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.pointee.nodes
    let siblingIndices = bp.pointee.movedSiblings!

    b2WithPairContext(world, workerIndex) { pairContext in
        for i in startIndex ..< endIndex {
            let nodeIndex = siblingIndices[i]
            b2CollideCrossPairs(nodes, nodes, nodes + nodeIndex, nodes + nodeIndex + 1, &pairContext)
        }

        b2FlushCandidatePairs(&pairContext)
    }
}

private let B2_CROSS_SEED_COUNT: Int32 = 64
// _Static_assert( ( B2_CROSS_SEED_COUNT & ( B2_CROSS_SEED_COUNT - 1 ) ) == 0, "must be power of 2" )

// This does a serial cross-tree breadth first search until the queue is full. Then it returns
// the queue pairs as seeds for a parallel search.
private func b2GatherCrossSeeds(_ treeA: b2DynamicTree, _ treeB: b2DynamicTree, _ seeds: UnsafeMutablePointer<b2NodePair>) -> Int32 {
    let nodesA: UnsafeMutablePointer<b2TreeNode> = treeA.nodes
    let nodesB: UnsafeMutablePointer<b2TreeNode> = treeB.nodes

    // Breadth-first search from the two roots as one pair. An empty tree has a sentinel root that
    // survives nothing.
    return withUnsafeTemporaryAllocation(of: b2NodePair.self, capacity: 2 * Int(B2_CROSS_SEED_COUNT)) { queueBuffer in
        let queue = queueBuffer.baseAddress!
        let mask = 2 * B2_CROSS_SEED_COUNT - 1
        var head: Int32 = 0
        var tail: Int32 = 0

        let rootA = nodesA + B2_ROOT_NODE
        let rootB = nodesB + B2_ROOT_NODE
        if b2TestPair(rootA, rootB) {
            queue[tail & mask] = b2NodePair(a: rootA.pointee, b: rootB.pointee)
            tail += 1
        }

        var seedCount: Int32 = 0
        while head < tail && seedCount + (tail - head) + 3 < B2_CROSS_SEED_COUNT {
            let pair = queue[head & mask]
            head += 1

            if b2IsLeaf(pair.a) || b2IsLeaf(pair.b) {
                seeds[seedCount] = pair
                seedCount += 1
                continue
            }

            let a = nodesA + b2GetLeftChild(pair.a)
            let b = nodesB + b2GetLeftChild(pair.b)

            // Nodes have two children each, so four combinations.
            for i: Int32 in 0 ..< 2 {
                for j: Int32 in 0 ..< 2 {
                    if b2TestPair(a + i, b + j) {
                        queue[tail & mask] = b2NodePair(a: a[i], b: b[j])
                        tail += 1
                    }
                }
            }
        }

        while head < tail {
            seeds[seedCount] = queue[head & mask]
            seedCount += 1
            head += 1
        }

        return seedCount
    }
}

private struct b2CrossContext {
    var world: UnsafeMutablePointer<b2World>
    var seeds: UnsafeMutablePointer<b2NodePair>
    var staticSeedCount: Int32
}

private func b2CrossPairsTask(_ startIndex: Int32, _ endIndex: Int32, _ workerIndex: Int32, _ context: UnsafeMutableRawPointer?) {
    let crossContext = context!.assumingMemoryBound(to: b2CrossContext.self)
    let world = crossContext.pointee.world
    let bp = b2Address(of: &world.pointee.broadPhase)
    let trees = b2Address(of: &bp.pointee.trees).base
    let staticNodes: UnsafeMutablePointer<b2TreeNode> = trees[Int(b2_staticBody.rawValue)].nodes
    let kinematicNodes: UnsafeMutablePointer<b2TreeNode> = trees[Int(b2_kinematicBody.rawValue)].nodes
    let dynamicNodes: UnsafeMutablePointer<b2TreeNode> = trees[Int(b2_dynamicBody.rawValue)].nodes

    b2WithPairContext(world, workerIndex) { pairContext in
        for i in startIndex ..< endIndex {
            let nodesB = i < crossContext.pointee.staticSeedCount ? staticNodes : kinematicNodes
            var seed = crossContext.pointee.seeds[i]
            b2CollideCrossPairs(dynamicNodes, nodesB, b2Address(of: &seed.a), b2Address(of: &seed.b), &pairContext)
        }

        b2FlushCandidatePairs(&pairContext)
    }
}

// LSD radix sort. Faster than qsort when count is large and fast enough otherwise.
// https://en.wikipedia.org/wiki/Radix_sort
func b2RadixSortKeys(_ keys: UnsafeMutablePointer<UInt64>, _ tempKeys: UnsafeMutablePointer<UInt64>, _ count: Int32) {
    // int digitCounts[8][256] = { 0 };
    withUnsafeTemporaryAllocation(of: Int32.self, capacity: 8 * 256) { countsBuffer in
        let digitCounts = countsBuffer.baseAddress!
        digitCounts.initialize(repeating: 0, count: 8 * 256)

        for i in 0 ..< count {
            let key = keys[i]
            for digit in 0 ..< 8 {
                digitCounts[256 * digit + Int((key >> (8 * UInt64(digit))) & 0xFF)] += 1
            }
        }

        var source = keys
        var target = tempKeys

        for digit in 0 ..< 8 {
            let shift = UInt64(8 * digit)
            let offsets = digitCounts + 256 * digit

            if offsets[Int((source[0] >> shift) & 0xFF)] == count {
                // All keys have the same value for this digit. Common for shape pair keys.
                continue
            }

            var sum: Int32 = 0
            for i in 0 ..< 256 {
                let digitCount = offsets[i]
                offsets[i] = sum
                sum += digitCount
            }

            for i in 0 ..< count {
                let key = source[i]
                let slot = Int((key >> shift) & 0xFF)
                target[offsets[slot]] = key
                offsets[slot] += 1
            }

            // Swap for the next pass
            let swap = source
            source = target
            target = swap
        }

        if source != keys {
            keys.update(from: source, count: Int(count))
        }
    }
}

private func b2UpdateTreesTask(_ context: UnsafeMutableRawPointer?) {
    let world = context!.assumingMemoryBound(to: b2World.self)
    let trees = b2Address(of: &world.pointee.broadPhase.trees).base
    b2DynamicTree_Rebuild(&trees[Int(b2_dynamicBody.rawValue)], false)
    b2DynamicTree_Rebuild(&trees[Int(b2_kinematicBody.rawValue)], false)
}

// Task that can be done in parallel with the narrow-phase
// - rebuild the collision tree for dynamic and kinematic bodies to keep their query performance good
private func b2EnqueueTreeUpdate(_ world: UnsafeMutablePointer<b2World>) {
    if world.pointee.taskCount < B2_MAX_TASKS {
        world.pointee.userTreeTask = world.pointee.enqueueTaskFcn!(b2UpdateTreesTask, UnsafeMutableRawPointer(world), world.pointee.userTaskContext)
        world.pointee.taskCount += 1
        world.pointee.activeTaskCount += world.pointee.userTreeTask == nil ? 0 : 1
    } else {
        world.pointee.userTreeTask = nil
        b2UpdateTreesTask(UnsafeMutableRawPointer(world))
    }
}

func b2UpdateBroadPhasePairs(_ world: UnsafeMutablePointer<b2World>) {
    let bp = b2Address(of: &world.pointee.broadPhase)
    let trees = b2Address(of: &bp.pointee.trees).base

    var needUpdate = b2HasTreeMoved(trees[Int(b2_staticBody.rawValue)])
    needUpdate = needUpdate || b2NeedsRebuild(trees[Int(b2_kinematicBody.rawValue)])
    needUpdate = needUpdate || b2NeedsRebuild(trees[Int(b2_dynamicBody.rawValue)])

    if needUpdate == false {
        return
    }

    let alloc = b2Address(of: &world.pointee.stack)

    for i in 0 ..< world.pointee.workerCount {
        b2Array_Clear(&world.pointee.taskContexts[i].pairKeys)
    }

    // Generate pairs by querying the dynamic body tree against itself and against
    // the kinematic and static trees.
    do {
        // Get the sibling pairs of the dynamic body tree that have moved.
        let dynamicTree = trees + Int(b2_dynamicBody.rawValue)
        let pairCapacity = dynamicTree.pointee.nodeEnd / 2
        bp.pointee.movedSiblings = b2StackAlloc(&alloc.pointee, pairCapacity * Int32(MemoryLayout<Int32>.stride), "moved pairs")?
            .bindMemory(to: Int32.self, capacity: Int(pairCapacity))
        let dynamicMoveCount = b2GatherMovedSiblings(dynamicTree.pointee, bp.pointee.movedSiblings)

        // Get seeds for colliding against the static and kinematic trees.
        withUnsafeTemporaryAllocation(of: b2NodePair.self, capacity: 2 * Int(B2_CROSS_SEED_COUNT)) { seedBuffer in
            let crossSeeds = seedBuffer.baseAddress!
            let staticSeedCount = b2GatherCrossSeeds(dynamicTree.pointee, trees[Int(b2_staticBody.rawValue)], crossSeeds)
            B2_ASSERT(staticSeedCount <= B2_CROSS_SEED_COUNT)
            let kinematicSeedCount = b2GatherCrossSeeds(
                dynamicTree.pointee, trees[Int(b2_kinematicBody.rawValue)], crossSeeds + staticSeedCount
            )
            B2_ASSERT(kinematicSeedCount <= B2_CROSS_SEED_COUNT)
            let crossMoveCount = staticSeedCount + kinematicSeedCount

            // Collide the dynamic body tree against the static and kinematic trees.
            var crossContext = b2CrossContext(
                world: world,
                seeds: crossSeeds,
                staticSeedCount: staticSeedCount
            )
            withUnsafeMutablePointer(to: &crossContext) { crossContext in
                b2ParallelFor(world, b2CrossPairsTask, crossMoveCount, 1, UnsafeMutableRawPointer(crossContext))
            }
        }

        // Collide the dynamic body tree against itself.
        b2ParallelFor(world, b2SelfPairsTask, dynamicMoveCount, 64, UnsafeMutableRawPointer(world))
    }

    b2DynamicTree_ClearMoved(&trees[Int(b2_staticBody.rawValue)])

    // Update stale trees.
    b2EnqueueTreeUpdate(world)

    // Pairs arrive in deterministic order but scrambled relative to body and shape order
    // sorting them here improves solver performance.
    var pairCount: Int32 = 0
    for i in 0 ..< world.pointee.workerCount {
        pairCount += world.pointee.taskContexts[i].pairKeys.count
    }

    let pairKeys = b2StackAlloc(&alloc.pointee, b2MaxInt(pairCount, 1) * Int32(MemoryLayout<UInt64>.stride), "pair keys")!
        .bindMemory(to: UInt64.self, capacity: Int(b2MaxInt(pairCount, 1)))
    var keyCount: Int32 = 0
    for i in 0 ..< world.pointee.workerCount {
        let workerKeys = b2Address(of: &world.pointee.taskContexts[i].pairKeys)
        if workerKeys.pointee.count > 0 {
            (pairKeys + keyCount).update(from: workerKeys.pointee.data!, count: Int(workerKeys.pointee.count))
            keyCount += workerKeys.pointee.count
        }
    }

    B2_ASSERT(keyCount == pairCount)

    if pairCount > 1 {
        let tempKeys = b2StackAlloc(&alloc.pointee, pairCount * Int32(MemoryLayout<UInt64>.stride), "temp keys")!
            .bindMemory(to: UInt64.self, capacity: Int(pairCount))
        b2RadixSortKeys(pairKeys, tempKeys, pairCount)
        b2StackFree(&alloc.pointee, tempKeys)
    }

    for i in 0 ..< keyCount {
        let shapeIdA = Int32(truncatingIfNeeded: pairKeys[i] >> 32)
        let shapeIdB = Int32(truncatingIfNeeded: pairKeys[i] & 0xFFFF_FFFF)
        let shapeA = b2Array_Get(world.pointee.shapes, shapeIdA)
        let shapeB = b2Array_Get(world.pointee.shapes, shapeIdB)
        b2CreateContact(world, shapeA, shapeB)
    }

    b2StackFree(&alloc.pointee, pairKeys)

    b2StackFree(&alloc.pointee, bp.pointee.movedSiblings)
    bp.pointee.movedSiblings = nil

    b2ValidateSolverSets(world)
}

func b2ValidateBroadphase(_ bp: b2BroadPhase) {
    b2DynamicTree_Validate(bp.trees[Int(b2_dynamicBody.rawValue)])
    b2DynamicTree_Validate(bp.trees[Int(b2_kinematicBody.rawValue)])

    // TODO_ERIN validate every shape AABB is contained in tree AABB
}

func b2ValidateNoEnlarged(_ bp: b2BroadPhase) {
    if B2_ENABLE_VALIDATION {
        for j in 0 ..< Int(b2_bodyTypeCount.rawValue) {
            let tree = bp.trees[j]
            b2DynamicTree_ValidateNoMoved(tree)
        }
    }
}
