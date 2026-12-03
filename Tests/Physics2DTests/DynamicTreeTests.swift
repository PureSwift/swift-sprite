//
//  DynamicTreeTests.swift
//  Physics2DTests
//
//  The dynamic tree, built the same in Physics2D and in Box2D's C library
//  from seeded operations, and compared: proxy ids, the tree's measures,
//  and every query's visits, in order.
//

import Testing
@testable import Physics2D

/// One tree in Physics2D and the same tree in Box2D's C library, with the
/// proxies alive in both.
private struct TreePair {

    var ours: b2DynamicTree
    let theirs: OpaquePointer
    var live: [Int32] = []
    var mismatches: [String] = []

    init(capacity: Int32) {
        ours = b2CreateDynamicTree(capacity)
        theirs = C.b2CreateDynamicTree(capacity)
    }

    mutating func destroy() {
        b2DestroyDynamicTree(&ours)
        C.b2DestroyDynamicTree(theirs)
    }

    mutating func fail(_ message: String) {
        if mismatches.count < 20 {
            mismatches.append(message)
        } else if mismatches.count == 20 {
            mismatches.append("...")
        }
    }

    mutating func create(_ aabb: b2AABB, _ categoryBits: UInt64, _ userData: UInt64) {
        let a = b2CreateTreeProxy(&ours, aabb, categoryBits, userData)
        let b = C.b2CreateTreeProxy(theirs, aabb, categoryBits, userData)
        if a != b {
            fail("create: proxy \(a), C's \(b)")
        }
        live.append(b)
    }

    mutating func destroy(at index: Int) {
        let proxyId = live.remove(at: index)
        b2DestroyTreeProxy(&ours, proxyId)
        C.b2DestroyTreeProxy(theirs, proxyId)
    }

    mutating func move(_ proxyId: Int32, _ aabb: b2AABB) {
        b2DynamicTree_MoveProxy(&ours, proxyId, aabb)
        C.b2DynamicTree_MoveProxy(theirs, proxyId, aabb)
    }

    mutating func setCategoryBits(_ proxyId: Int32, _ categoryBits: UInt64) {
        b2DynamicTree_SetCategoryBits(&ours, proxyId, categoryBits)
        C.b2DynamicTree_SetCategoryBits(theirs, proxyId, categoryBits)
    }
}

// MARK: Random input

extension Random {

    mutating func box(center range: ClosedRange<Float> = -200 ... 200) -> b2AABB {
        let c = vec2(range)
        let large = int(0 ... 49) == 0
        let hx = large ? float(5 ... 60) : float(0.05 ... 4)
        let hy = large ? float(5 ... 60) : float(0.05 ... 4)
        return b2AABB(lowerBound: b2Vec2(x: c.x - hx, y: c.y - hy), upperBound: b2Vec2(x: c.x + hx, y: c.y + hy))
    }

    mutating func categoryBits() -> UInt64 {
        switch int(0 ... 3) {
        case 0: return 1
        case 1: return 1 << UInt64(int(0 ... 63))
        case 2: return next()
        default: return UInt64.max
        }
    }

    mutating func maskBits() -> UInt64 {
        switch int(0 ... 3) {
        case 0: return UInt64.max
        case 1: return 1
        case 2: return next() | next()
        default: return 1 << UInt64(int(0 ... 63)) | 1
        }
    }
}

/// A fraction a cast callback returns, from what it was given: skip (-1),
/// continue, clip or, rarely, terminate. A function of its input alone, so
/// both trees get the same answer for the same visit.
private func castAnswer(_ maxFraction: Float, _ proxyId: Int32, _ userData: UInt64, _ salt: UInt64) -> Float {
    var h = (UInt64(UInt32(bitPattern: proxyId)) &* 0x9e37_79b9_7f4a_7c15) ^ userData ^ salt
    h ^= h >> 29
    h = h &* 0xbf58_476d_1ce4_e5b9
    h ^= h >> 32
    switch h % 32 {
    case 0: return 0
    case 1 ... 6: return -1
    case 7 ... 12: return maxFraction * 0.75
    case 13 ... 15: return maxFraction * 0.25
    case 16: return maxFraction * 2
    default: return maxFraction
    }
}

private struct Visit: Equatable {
    var proxyId: Int32
    var userData: UInt64
    var maxFraction: UInt32 = 0
}

private func same(_ a: b2TreeStats, _ b: b2TreeStats) -> Bool {
    a.nodeVisits == b.nodeVisits && a.leafVisits == b.leafVisits
}

// MARK: Comparison

extension TreePair {

    /// Compares the trees' measures, every live proxy, and runs queries on
    /// both.
    mutating func compare(_ random: inout Random, queries: Int, _ phase: String) {
        b2DynamicTree_Validate(ours)
        C.b2DynamicTree_Validate(theirs)

        if b2DynamicTree_GetProxyCount(ours) != C.b2DynamicTree_GetProxyCount(theirs) {
            fail("\(phase): proxy count \(b2DynamicTree_GetProxyCount(ours)), C's \(C.b2DynamicTree_GetProxyCount(theirs))")
        }
        if b2DynamicTree_GetHeight(ours) != C.b2DynamicTree_GetHeight(theirs) {
            fail("\(phase): height \(b2DynamicTree_GetHeight(ours)), C's \(C.b2DynamicTree_GetHeight(theirs))")
        }
        if !same(b2DynamicTree_GetAreaRatio(ours), C.b2DynamicTree_GetAreaRatio(theirs)) {
            fail("\(phase): area ratio \(b2DynamicTree_GetAreaRatio(ours)), C's \(C.b2DynamicTree_GetAreaRatio(theirs))")
        }
        if !same(b2DynamicTree_GetRootBounds(ours), C.b2DynamicTree_GetRootBounds(theirs)) {
            fail("\(phase): root bounds \(b2DynamicTree_GetRootBounds(ours)), C's \(C.b2DynamicTree_GetRootBounds(theirs))")
        }
        if b2DynamicTree_GetByteCount(ours) != C.b2DynamicTree_GetByteCount(theirs) {
            fail("\(phase): byte count \(b2DynamicTree_GetByteCount(ours)), C's \(C.b2DynamicTree_GetByteCount(theirs))")
        }
        for proxyId in live {
            if !same(b2DynamicTree_GetProxyBounds(ours, proxyId), C.b2DynamicTree_GetProxyBounds(theirs, proxyId)) {
                fail("\(phase): proxy \(proxyId) bounds")
            }
            if b2DynamicTree_GetUserData(ours, proxyId) != C.b2DynamicTree_GetUserData(theirs, proxyId) {
                fail("\(phase): proxy \(proxyId) user data")
            }
            if b2DynamicTree_GetCategoryBits(ours, proxyId) != C.b2DynamicTree_GetCategoryBits(theirs, proxyId) {
                fail("\(phase): proxy \(proxyId) category bits")
            }
        }

        for q in 0 ..< queries {
            overlap(&random, "\(phase) query \(q)")
            castRay(&random, UInt64(q), "\(phase) ray \(q)")
            castBox(&random, UInt64(q), "\(phase) box \(q)")
        }
    }

    mutating func overlap(_ random: inout Random, _ label: String) {
        var box = random.box()
        if random.int(0 ... 3) == 0 {
            // Larger regions visit more of the tree.
            box.lowerBound = b2Sub(box.lowerBound, b2Vec2(x: 40, y: 40))
            box.upperBound = b2Add(box.upperBound, b2Vec2(x: 40, y: 40))
        }
        let mask = random.maskBits()
        // Stop after this many visits, sometimes never.
        let stopAfter = random.int(0 ... 2) == 0 ? random.int(1 ... 20) : Int.max

        var oursVisits: [Visit] = []
        var theirsVisits: [Visit] = []
        let oursStats = b2DynamicTree_OverlapAABB(ours, box, mask) { proxyId, userData in
            oursVisits.append(Visit(proxyId: proxyId, userData: userData))
            return oursVisits.count < stopAfter
        }
        let theirsStats = C.b2DynamicTree_OverlapAABB(theirs, box, mask) { proxyId, userData in
            theirsVisits.append(Visit(proxyId: proxyId, userData: userData))
            return theirsVisits.count < stopAfter
        }
        if oursVisits != theirsVisits || !same(oursStats, theirsStats) {
            fail("\(label): overlap visits \(oursVisits.count) \(oursStats), C's \(theirsVisits.count) \(theirsStats)")
        }

        oursVisits = []
        theirsVisits = []
        let oursAll = b2DynamicTree_OverlapAABBAll(ours, box) { proxyId, userData in
            oursVisits.append(Visit(proxyId: proxyId, userData: userData))
            return oursVisits.count < stopAfter
        }
        let theirsAll = C.b2DynamicTree_OverlapAABBAll(theirs, box) { proxyId, userData in
            theirsVisits.append(Visit(proxyId: proxyId, userData: userData))
            return theirsVisits.count < stopAfter
        }
        if oursVisits != theirsVisits || !same(oursAll, theirsAll) {
            fail("\(label): overlap-all visits \(oursVisits.count) \(oursAll), C's \(theirsVisits.count) \(theirsAll)")
        }
    }

    mutating func castRay(_ random: inout Random, _ salt: UInt64, _ label: String) {
        var input = b2RayCastInput()
        input.origin = random.vec2(-220 ... 220)
        switch random.int(0 ... 4) {
        case 0: input.translation = b2Vec2(x: random.float(-400 ... 400), y: 0)
        case 1: input.translation = b2Vec2(x: 0, y: random.float(-400 ... 400))
        default: input.translation = random.vec2(-400 ... 400)
        }
        input.maxFraction = random.int(0 ... 1) == 0 ? 1 : random.float(0.1 ... 1)
        let mask = random.maskBits()

        var oursVisits: [Visit] = []
        var theirsVisits: [Visit] = []
        let oursStats = b2DynamicTree_CastRay(ours, input, mask) { sub, proxyId, userData in
            oursVisits.append(Visit(proxyId: proxyId, userData: userData, maxFraction: sub.maxFraction.bitPattern))
            return castAnswer(sub.maxFraction, proxyId, userData, salt)
        }
        let theirsStats = C.b2DynamicTree_CastRay(theirs, input, mask) { sub, proxyId, userData in
            theirsVisits.append(Visit(proxyId: proxyId, userData: userData, maxFraction: sub.maxFraction.bitPattern))
            return castAnswer(sub.maxFraction, proxyId, userData, salt)
        }
        if oursVisits != theirsVisits || !same(oursStats, theirsStats) {
            fail("\(label): ray visits \(oursVisits.count) \(oursStats), C's \(theirsVisits.count) \(theirsStats)")
        }
    }

    mutating func castBox(_ random: inout Random, _ salt: UInt64, _ label: String) {
        var input = b2BoxCastInput()
        input.box = random.box(center: -220 ... 220)
        input.translation = random.vec2(-400 ... 400)
        input.maxFraction = random.int(0 ... 1) == 0 ? 1 : random.float(0.1 ... 1)
        let mask = random.maskBits()

        var oursVisits: [Visit] = []
        var theirsVisits: [Visit] = []
        let oursStats = b2DynamicTree_CastBox(ours, input, mask) { sub, proxyId, userData in
            oursVisits.append(Visit(proxyId: proxyId, userData: userData, maxFraction: sub.maxFraction.bitPattern))
            return castAnswer(sub.maxFraction, proxyId, userData, salt)
        }
        let theirsStats = C.b2DynamicTree_CastBox(theirs, input, mask) { sub, proxyId, userData in
            theirsVisits.append(Visit(proxyId: proxyId, userData: userData, maxFraction: sub.maxFraction.bitPattern))
            return castAnswer(sub.maxFraction, proxyId, userData, salt)
        }
        if oursVisits != theirsVisits || !same(oursStats, theirsStats) {
            fail("\(label): box visits \(oursVisits.count) \(oursStats), C's \(theirsVisits.count) \(theirsStats)")
        }
    }
}

// MARK: Tests

/// Box2D's dynamic tree against its C library.
@Suite struct DynamicTreeTests {

    /// Thousands of proxies created, moved, destroyed and created again,
    /// in both trees, compared after each phase.
    @Test(arguments: [UInt64(11), 12, 13])
    func treeIsBox2Ds(seed: UInt64) {
        var random = Random(seed: seed)
        // A small capacity, so the node and proxy pools grow.
        var pair = TreePair(capacity: Int32(random.int(0 ... 20)))
        defer { pair.destroy() }

        pair.compare(&random, queries: 5, "empty")

        // Create
        for _ in 0 ..< 3000 {
            pair.create(random.box(), random.categoryBits(), random.next())
        }
        pair.compare(&random, queries: 150, "created")

        // Move: small steps, as bodies do, and jumps.
        for _ in 0 ..< 2500 {
            let proxyId = pair.live[random.int(0 ... pair.live.count - 1)]
            var box = b2DynamicTree_GetProxyBounds(pair.ours, proxyId)
            if random.int(0 ... 3) == 0 {
                box = random.box()
            } else {
                let step = random.vec2(-3 ... 3)
                box.lowerBound = b2Add(box.lowerBound, step)
                box.upperBound = b2Add(box.upperBound, step)
            }
            pair.move(proxyId, box)
            if random.int(0 ... 9) == 0 {
                pair.setCategoryBits(proxyId, random.categoryBits())
            }
        }
        pair.compare(&random, queries: 150, "moved")

        // Destroy
        for _ in 0 ..< 1200 {
            pair.destroy(at: random.int(0 ... pair.live.count - 1))
        }
        pair.compare(&random, queries: 100, "destroyed")

        // Create again, from the free lists, and past them.
        for _ in 0 ..< 2000 {
            pair.create(random.box(), random.categoryBits(), random.next())
        }
        pair.compare(&random, queries: 150, "recreated")

        // Down to a few, then one, then none, then up again.
        while pair.live.count > 3 {
            pair.destroy(at: random.int(0 ... pair.live.count - 1))
        }
        pair.compare(&random, queries: 30, "few")
        while pair.live.count > 1 {
            pair.destroy(at: 0)
        }
        pair.compare(&random, queries: 30, "one")
        pair.destroy(at: 0)
        pair.compare(&random, queries: 10, "none")
        for _ in 0 ..< 500 {
            pair.create(random.box(), random.categoryBits(), random.next())
        }
        pair.compare(&random, queries: 50, "refilled")

        #expect(pair.mismatches.isEmpty, "\(pair.mismatches)")
    }

    /// Identical boxes, a grid and points: ties in every cost the tree
    /// compares, and in the ray's distance ordering.
    @Test func tiesAreBox2Ds() {
        var random = Random(seed: 21)
        var pair = TreePair(capacity: 16)
        defer { pair.destroy() }

        let box = b2AABB(lowerBound: b2Vec2(x: -1, y: -1), upperBound: b2Vec2(x: 1, y: 1))
        for i in 0 ..< 200 {
            pair.create(box, 1, UInt64(i))
        }
        pair.compare(&random, queries: 30, "identical")

        for y in 0 ..< 40 {
            for x in 0 ..< 40 {
                let lower = b2Vec2(x: Float(x) * 2 - 40, y: Float(y) * 2 - 40)
                pair.create(b2AABB(lowerBound: lower, upperBound: b2Add(lower, b2Vec2(x: 1, y: 1))), 1 << UInt64(x % 64), UInt64(y * 40 + x))
            }
        }
        pair.compare(&random, queries: 60, "grid")

        for i in 0 ..< 300 {
            let p = b2Vec2(x: Float(i % 17) - 8, y: Float(i % 13) - 6)
            pair.create(b2AABB(lowerBound: p, upperBound: p), UInt64.max, UInt64(i) << 40)
        }
        pair.compare(&random, queries: 60, "points")

        // Move grid cells onto each other.
        for _ in 0 ..< 800 {
            let proxyId = pair.live[random.int(0 ... pair.live.count - 1)]
            let lower = b2Vec2(x: Float(random.int(0 ... 9)) * 2, y: Float(random.int(0 ... 9)) * 2)
            pair.move(proxyId, b2AABB(lowerBound: lower, upperBound: b2Add(lower, b2Vec2(x: 1, y: 1))))
        }
        pair.compare(&random, queries: 60, "stacked")

        #expect(pair.mismatches.isEmpty, "\(pair.mismatches)")
    }

    /// The tree's layout is C's: the node and proxy as Box2D's static
    /// asserts have them.
    @Test func nodeLayoutIsBox2Ds() {
        #expect(MemoryLayout<b2TreeNode>.size == 32)
        #expect(MemoryLayout<b2TreeNode>.stride == 32)
        #expect(MemoryLayout<b2TreeProxy>.size == 24)
        #expect(MemoryLayout<b2DynamicTree>.stride == 104)
    }

    /// Rebuild, enlarge, mark, refit and gather, which Box2D doesn't export:
    /// checked against the tree's own invariants, brute force queries, and
    /// Box2D's tree of the same proxies.
    @Test(arguments: [UInt64(31), 32])
    func rebuildKeepsTheTree(seed: UInt64) {
        var random = Random(seed: seed)
        var pair = TreePair(capacity: 16)
        defer { pair.destroy() }

        for _ in 0 ..< 2000 {
            pair.create(random.box(), random.categoryBits(), random.next())
        }

        var expected: [Int32: b2AABB] = [:]
        for proxyId in pair.live {
            expected[proxyId] = b2DynamicTree_GetProxyBounds(pair.ours, proxyId)
        }

        // Proxies created without a rotation keep the order; check the flag
        // against the tree as it is.
        func isOrdered(_ tree: b2DynamicTree) -> Bool {
            var i: Int32 = 0
            while i < tree.nodeEnd {
                let node = tree.nodes[Int(i)]
                if !b2IsLeaf(node) && b2GetLeftChild(node) <= i {
                    return false
                }
                i += 1
            }
            return true
        }

        func check(_ pair: inout TreePair, _ expected: [Int32: b2AABB], _ label: String) {
            b2DynamicTree_Validate(pair.ours)
            #expect(b2DynamicTree_GetProxyCount(pair.ours) == Int32(expected.count))
            for (proxyId, box) in expected {
                #expect(same(b2DynamicTree_GetProxyBounds(pair.ours, proxyId), box), "\(label): proxy \(proxyId)")
            }
            // Every query finds what brute force finds.
            for _ in 0 ..< 60 {
                let query = random.box()
                var found: [Int32] = []
                _ = b2DynamicTree_OverlapAABBAll(pair.ours, query) { proxyId, _ in
                    found.append(proxyId)
                    return true
                }
                let brute = expected.filter { b2AABB_Overlaps($0.value, query) }.map(\.key)
                #expect(found.sorted() == brute.sorted(), "\(label)")
            }
        }

        // A full rebuild of an unmoved tree.
        let full = b2DynamicTree_Rebuild(&pair.ours, true)
        #expect(full == Int32(pair.live.count))
        #expect(pair.ours.dfsOrdered && isOrdered(pair.ours))
        #expect(pair.ours.pairFreeList == B2_NULL_INDEX)
        #expect(!b2NeedsRebuild(pair.ours))
        check(&pair, expected, "full")

        // Nothing moved and ordered: no rebuild.
        #expect(b2DynamicTree_Rebuild(&pair.ours, false) == 0)

        // Enlarge some proxies, as the solver does, then a partial rebuild.
        for _ in 0 ..< 150 {
            let proxyId = pair.live[random.int(0 ... pair.live.count - 1)]
            var box = expected[proxyId]!
            box.lowerBound = b2Sub(box.lowerBound, random.vec2(0.5 ... 4))
            box.upperBound = b2Add(box.upperBound, random.vec2(0.5 ... 4))
            b2DynamicTree_EnlargeProxy(&pair.ours, proxyId, box)
            expected[proxyId] = box
        }
        #expect(b2HasTreeMoved(pair.ours))

        var moved = [Int32](repeating: -1, count: pair.live.count)
        let movedCount = moved.withUnsafeMutableBufferPointer { b2DynamicTree_GatherMovedProxies(pair.ours, $0.baseAddress!) }
        #expect(movedCount > 0 && movedCount <= 150)

        let partial = b2DynamicTree_Rebuild(&pair.ours, false)
        #expect(partial > 0 && partial <= Int32(pair.live.count))
        #expect(pair.ours.dfsOrdered && isOrdered(pair.ours))
        #expect(!b2HasTreeMoved(pair.ours))
        check(&pair, expected, "partial")

        // Mark moved and refit, in DFS order.
        for _ in 0 ..< 100 {
            let proxyId = pair.live[random.int(0 ... pair.live.count - 1)]
            var box = expected[proxyId]!
            box.upperBound = b2Add(box.upperBound, b2Vec2(x: 2, y: 2))
            b2DynamicTree_MarkProxyMoved(&pair.ours, proxyId, box)
            expected[proxyId] = box
        }
        b2DynamicTree_Refit(&pair.ours)
        b2DynamicTree_ClearMoved(&pair.ours)
        #expect(!b2HasTreeMoved(pair.ours))
        b2DynamicTree_ValidateNoMoved(pair.ours)
        check(&pair, expected, "refit")

        // Moving proxies the public way disorders the tree; a rebuild
        // reorders it even with nothing marked.
        for _ in 0 ..< 300 {
            let proxyId = pair.live[random.int(0 ... pair.live.count - 1)]
            let box = random.box()
            pair.move(proxyId, box)
            expected[proxyId] = box
        }
        b2DynamicTree_MarkProxyMovedSerial(&pair.ours, pair.live[0])
        b2DynamicTree_Refit(&pair.ours)
        check(&pair, expected, "moved")
        b2DynamicTree_Rebuild(&pair.ours, false)
        #expect(pair.ours.dfsOrdered && isOrdered(pair.ours))
        check(&pair, expected, "reordered")

        // The rebuilt tree finds the same proxies as Box2D's own tree, which
        // wasn't rebuilt, once that holds the same boxes.
        for (proxyId, box) in expected {
            C.b2DynamicTree_MoveProxy(pair.theirs, proxyId, box)
        }
        for _ in 0 ..< 60 {
            let query = random.box()
            let mask = random.maskBits()
            var ours: [Int32] = []
            var theirs: [Int32] = []
            _ = b2DynamicTree_OverlapAABB(pair.ours, query, mask) { proxyId, _ in
                ours.append(proxyId)
                return true
            }
            _ = C.b2DynamicTree_OverlapAABB(pair.theirs, query, mask) { proxyId, _ in
                theirs.append(proxyId)
                return true
            }
            #expect(ours.sorted() == theirs.sorted())
        }
    }
}
