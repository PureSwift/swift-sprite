//
//  DynamicTree.swift
//  Physics2D
//
//  Box2D's dynamic_tree.h and dynamic_tree.c, with the scalar (B2_SIMD_NONE)
//  path of simd.h that the tree uses. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  The tree keeps C's memory: its node, parent and proxy arrays, and the
//  rebuild's scratch arrays, are allocated, grown and freed as Box2D does
//  (`b2Alloc` is `allocate`, `b2Free` is `deallocate`), so node indices,
//  free lists and proxy ids are C's. The median split heuristic is
//  Box2D's build setting (`B2_TREE_HEURISTIC 0`); the SAH partition isn't
//  compiled in Box2D and isn't ported.
//

// MARK: dynamic_tree.h

let B2_TREE_STACK_SIZE: Int32 = 512

// Used to mark a node as being moved such that pairs need to be generated and the tree
// may need to be rebuilt. This mark comes from a few sources:
// - updating the transform and AABB in the solver from movement
// - a joint disabling collision
// - creating a proxy
// - setting the transform on a body
let B2_MOVED_NODE: UInt32 = 1 << 30

let B2_LEAF_NODE: UInt32 = 1 << 31
let B2_NODE_INDEX_MASK: UInt32 = 0xFFFF_FFFF & ~(B2_MOVED_NODE | B2_LEAF_NODE)

// Used to indicate empty nodes. It also passes as a leaf so that internal node
// processing will naturally skip it.
let B2_EMPTY_NODE: UInt32 = B2_NODE_INDEX_MASK | B2_LEAF_NODE

let B2_ROOT_NODE: Int32 = 0

/// Box2D's `B2_ENABLE_VALIDATION`: `BOX2D_VALIDATE` is on in Box2D's build,
/// so validation runs where asserts do, in debug builds.
#if DEBUG
let B2_ENABLE_VALIDATION = true
#else
let B2_ENABLE_VALIDATION = false
#endif

/// A node in the dynamic tree. Siblings sit together at an even index so two nodes fit in a 64 byte
/// cache line. The root is at index zero and index one is always empty.
struct b2TreeNode {
    /// The node bounding box
    var aabb: b2AABB

    /// In 3D this space is used by the AABB z components.
    var padding: UInt64

    /// - bit 31 : 1 for leaf node
    /// - bit 30 : 1 for moved flag
    /// - bits 0-29 : index of the sibling pair node or the proxy id for a leaf
    var flagIndex: UInt32

    /// The height of an internal node. A leaf has zero height.
    /// (C's union of `height` and `shapeIndex`.)
    var height: Int32

    /// The shape index for a leaf. Truncated from proxy user data.
    var shapeIndex: Int32 {
        @inline(__always) get { height }
        @inline(__always) set { height = newValue }
    }

    @inline(__always)
    init(aabb: b2AABB = b2AABB(), padding: UInt64 = 0, flagIndex: UInt32 = 0, height: Int32 = 0) {
        self.aabb = aabb
        self.padding = padding
        self.flagIndex = flagIndex
        self.height = height
    }
}

/// Separate storage for tree leaves.
struct b2TreeProxy {
    /// User data is an index instead of void* because it is used internally as a shape index.
    var userData: UInt64

    /// Category bits for collision filtering.
    var categoryBits: UInt64

    /// The leaf node. B2_NULL_INDEX for a free proxy.
    var node: Int32

    /// Next free proxy.
    var next: Int32

    @inline(__always)
    init(userData: UInt64 = 0, categoryBits: UInt64 = 0, node: Int32 = 0, next: Int32 = 0) {
        self.userData = userData
        self.categoryBits = categoryBits
        self.node = node
        self.next = next
    }
}

/// The dynamic tree. Opaque in Box2D's API; its fields are internal here.
///
/// A struct that holds its arrays by pointer, as C's struct does: copying it
/// shares the arrays, and `b2DestroyDynamicTree` frees them.
public struct b2DynamicTree {
    /// Array of nodes. The root is at index zero and index 1 is empty. Otherwise siblings are
    /// paired at even indices. Has holes for free node pairs.
    var nodes: UnsafeMutablePointer<b2TreeNode>!

    /// Parent index per node. The free list is interwoven.
    var parents: UnsafeMutablePointer<Int32>!

    /// Proxy data split from node array as cold data.
    var proxies: UnsafeMutablePointer<b2TreeProxy>!

    /// Every allocated node has a lower index than this.
    var nodeEnd: Int32 = 0

    /// The allocated node space
    var nodeCapacity: Int32 = 0

    /// Free pairs below nodeEnd
    var pairFreeList: Int32 = 0

    /// Number of proxies created
    var proxyCount: Int32 = 0

    /// The allocated proxy space
    var proxyCapacity: Int32 = 0

    /// Proxy free list
    var proxyFreeList: Int32 = 0

    /// Array of nodes for rebuild.
    var swapNodes: UnsafeMutablePointer<b2TreeNode>?

    /// Leaf indices for rebuild
    var leafIndices: UnsafeMutablePointer<Int32>?

    /// Leaves for the rebuild. May represent a proxy or a retained subtree.
    var leafNodes: UnsafeMutablePointer<b2TreeNode>?

    /// Leaf bounding boxes for rebuild
    var leafBoxes: UnsafeMutablePointer<b2AABB>?

    /// Leaf bounding box centers for rebuild
    var leafCenters: UnsafeMutablePointer<b2Vec2>?

    /// Bins for sorting during rebuild
    var binIndices: UnsafeMutablePointer<Int32>?

    /// Allocated space for rebuilding
    var rebuildCapacity: Int32 = 0

    /// Rebuild orders the nodes so the children follow parents. Cache friendly for queries and
    /// refitting. The order can be disrupted by proxy creation.
    var dfsOrdered: Bool = false

    /// All zero, as C's `memset( tree, 0, sizeof( b2DynamicTree ) )`.
    init() {}
}

/// Indexing by C's `int`, so the port reads as the C does.
extension UnsafeMutablePointer {
    @inline(__always)
    fileprivate subscript(i: Int32) -> Pointee {
        unsafeAddress { UnsafePointer(self + Int(i)) }
        nonmutating unsafeMutableAddress { self + Int(i) }
    }
}

@inline(__always)
func b2IsLeaf(_ node: b2TreeNode) -> Bool {
    (node.flagIndex & B2_LEAF_NODE) == B2_LEAF_NODE
}

@inline(__always)
func b2IsNodeMoved(_ node: b2TreeNode) -> Bool {
    (node.flagIndex & B2_MOVED_NODE) == B2_MOVED_NODE
}

@inline(__always)
func b2IsEmptyNode(_ node: b2TreeNode) -> Bool {
    node.flagIndex == B2_EMPTY_NODE
}

@inline(__always)
func b2GetLeftChild(_ node: b2TreeNode) -> Int32 {
    Int32(bitPattern: node.flagIndex & B2_NODE_INDEX_MASK)
}

@inline(__always)
func b2GetProxyId(_ node: b2TreeNode) -> Int32 {
    Int32(bitPattern: node.flagIndex & B2_NODE_INDEX_MASK)
}

@inline(__always)
func b2GetRootPair(_ nodes: UnsafeMutablePointer<b2TreeNode>) -> Int32 {
    let root = nodes[B2_ROOT_NODE]
    return b2IsLeaf(root) ? B2_ROOT_NODE : b2GetLeftChild(root)
}

@inline(__always)
func b2MakeEmptyNode() -> b2TreeNode {
    b2TreeNode(
        aabb: b2AABB(
            lowerBound: b2Vec2(x: .infinity, y: .infinity),
            upperBound: b2Vec2(x: -.infinity, y: -.infinity)
        ),
        flagIndex: B2_EMPTY_NODE,
        height: 0
    )
}

@inline(__always)
func b2HasTreeMoved(_ tree: b2DynamicTree) -> Bool {
    b2IsNodeMoved(tree.nodes[B2_ROOT_NODE])
}

@inline(__always)
func b2NeedsRebuild(_ tree: b2DynamicTree) -> Bool {
    b2IsNodeMoved(tree.nodes[B2_ROOT_NODE]) || tree.dfsOrdered == false
}

// MARK: simd.h, B2_SIMD_NONE

typealias b2AABBV = b2AABB

@inline(__always)
func b2LoadAABBV(_ aabb: b2AABB) -> b2AABBV {
    aabb
}

@inline(__always)
func b2OverlapNode(_ av: b2AABBV, _ node: UnsafeMutablePointer<b2TreeNode>) -> Bool {
    let bv = node.pointee.aabb
    return av.lowerBound.x <= bv.upperBound.x && av.lowerBound.y <= bv.upperBound.y && bv.lowerBound.x <= av.upperBound.x
        && bv.lowerBound.y <= av.upperBound.y
}

@inline(__always)
func b2OverlapV(_ a: b2AABB, _ b: b2AABB) -> Bool {
    a.lowerBound.x <= b.upperBound.x && a.lowerBound.y <= b.upperBound.y && b.lowerBound.x <= a.upperBound.x
        && b.lowerBound.y <= a.upperBound.y
}

@inline(__always)
func b2UnionV(_ a: b2AABB, _ b: b2AABB) -> b2AABB {
    b2AABB_Union(a, b)
}

@inline(__always)
func b2UnionPairV(_ pair: UnsafeMutablePointer<b2TreeNode>) -> b2AABBV {
    b2AABB_Union(pair[0].aabb, pair[1].aabb)
}

@inline(__always)
func b2StoreAABBV(_ aabb: inout b2AABB, _ value: b2AABBV, _ condition: Bool) {
    if condition {
        aabb = value
    }
}

@inline(__always)
func b2OverlapPairMask(_ pairA: UnsafeMutablePointer<b2TreeNode>, _ pairB: UnsafeMutablePointer<b2TreeNode>) -> Int32 {
    var mask: Int32 = 0
    mask |= b2OverlapV(pairA[0].aabb, pairB[0].aabb) ? 1 : 0
    mask |= b2OverlapV(pairA[0].aabb, pairB[1].aabb) ? 2 : 0
    mask |= b2OverlapV(pairA[1].aabb, pairB[0].aabb) ? 4 : 0
    mask |= b2OverlapV(pairA[1].aabb, pairB[1].aabb) ? 8 : 0
    return mask
}

@inline(__always)
func b2OverlapNodePairMask(_ av: b2AABBV, _ pair: UnsafeMutablePointer<b2TreeNode>) -> Int32 {
    var mask: Int32 = 0
    mask |= b2OverlapNode(av, pair + 0) ? 1 : 0
    mask |= b2OverlapNode(av, pair + 1) ? 2 : 0
    return mask
}

// MARK: Memory, as core.c's

/// `b2Alloc`: uninitialized in C; zeroed here, as nothing reads it before
/// writing.
@inline(__always)
private func b2Alloc<T>(_ count: Int32, _ zero: T) -> UnsafeMutablePointer<T> {
    let memory = UnsafeMutablePointer<T>.allocate(capacity: Int(count))
    memory.initialize(repeating: zero, count: Int(count))
    return memory
}

/// `b2Free`: `NULL` is fine.
@inline(__always)
private func b2Free<T>(_ memory: UnsafeMutablePointer<T>?) {
    memory?.deallocate()
}

/// `B2_GROW_ZERO`: a new array holding the old elements, the rest zero.
private func b2GrowZero<T>(_ oldMem: UnsafeMutablePointer<T>?, _ oldCount: Int32, _ newCount: Int32, _ zero: T) -> UnsafeMutablePointer<T> {
    B2_ASSERT(newCount > oldCount)
    let newMem = UnsafeMutablePointer<T>.allocate(capacity: Int(newCount))
    if oldCount > 0, let oldMem {
        newMem.initialize(from: oldMem, count: Int(oldCount))
        oldMem.deallocate()
    }
    (newMem + Int(oldCount)).initialize(repeating: zero, count: Int(newCount - oldCount))
    return newMem
}

// MARK: dynamic_tree.c

// The free sibling pair list is chained through the parent index of their first node. A pair comes from the
// free list when there is one and from the bump pointer otherwise. A rebuild empties the free list, so
// allocations can just bump.
private func b2AllocateSiblingPair(_ tree: inout b2DynamicTree) -> Int32 {
    // Allocate from free list.
    if tree.pairFreeList != B2_NULL_INDEX {
        let pair = tree.pairFreeList
        tree.pairFreeList = tree.parents[pair]
        return pair
    }

    // Extend the bump allocator if needed.
    if tree.nodeEnd + 2 > tree.nodeCapacity {
        let oldCapacity = tree.nodeCapacity
        var newCapacity = oldCapacity + (oldCapacity >> 1)
        newCapacity += newCapacity & 1
        tree.nodes = b2GrowZero(tree.nodes, oldCapacity, newCapacity, b2TreeNode())
        tree.parents = b2GrowZero(tree.parents, oldCapacity, newCapacity, 0)
        tree.nodeCapacity = newCapacity

        // The spare has to match, the rebuild allocates it again.
        b2Free(tree.swapNodes)
        tree.swapNodes = nil
    }

    let pair = tree.nodeEnd
    tree.nodeEnd += 2
    return pair
}

private func b2FreePair(_ tree: inout b2DynamicTree, _ pair: Int32) {
    B2_ASSERT((pair & 1) == 0 && 2 <= pair && pair < tree.nodeEnd)
    tree.nodes[pair] = b2MakeEmptyNode()
    tree.nodes[pair + 1] = b2MakeEmptyNode()
    tree.parents[pair] = tree.pairFreeList
    tree.parents[pair + 1] = B2_NULL_INDEX
    tree.pairFreeList = pair
}

func b2CreateDynamicTreeInternal(_ tree: inout b2DynamicTree, _ proxyCapacity: Int32) {
    let capacity = b2MaxInt(proxyCapacity, 16)

    // memset needed for deterministic serialization.
    tree = b2DynamicTree()

    // A tree of n proxies has 2n - 1 nodes plus the empty node beside the root
    tree.nodeCapacity = 2 * capacity
    tree.nodes = b2Alloc(tree.nodeCapacity, b2TreeNode())
    tree.parents = b2Alloc(tree.nodeCapacity, 0)
    tree.pairFreeList = B2_NULL_INDEX

    // The root and the empty node always exist
    tree.nodes[B2_ROOT_NODE] = b2MakeEmptyNode()
    tree.nodes[B2_ROOT_NODE + 1] = b2MakeEmptyNode()
    tree.parents[B2_ROOT_NODE] = B2_NULL_INDEX
    tree.parents[B2_ROOT_NODE + 1] = B2_NULL_INDEX

    // This is the bump index.
    tree.nodeEnd = 2
    tree.dfsOrdered = true

    tree.proxyCapacity = capacity
    tree.proxyCount = 0
    tree.proxies = b2Alloc(tree.proxyCapacity, b2TreeProxy())

    // Build a linked list for the free list.
    var i: Int32 = 0
    while i < tree.proxyCapacity - 1 {
        tree.proxies[i].node = B2_NULL_INDEX
        tree.proxies[i].next = i + 1
        i += 1
    }

    tree.proxies[tree.proxyCapacity - 1].node = B2_NULL_INDEX
    tree.proxies[tree.proxyCapacity - 1].next = B2_NULL_INDEX
    tree.proxyFreeList = 0

    tree.leafIndices = nil
    tree.leafNodes = nil
    tree.leafBoxes = nil
    tree.leafCenters = nil
    tree.binIndices = nil
    tree.rebuildCapacity = 0
}

func b2DestroyDynamicTreeInternal(_ tree: inout b2DynamicTree) {
    b2Free(tree.nodes)
    b2Free(tree.parents)
    b2Free(tree.proxies)
    b2Free(tree.swapNodes)
    b2Free(tree.leafIndices)
    b2Free(tree.leafNodes)
    b2Free(tree.leafBoxes)
    b2Free(tree.leafCenters)
    b2Free(tree.binIndices)

    tree = b2DynamicTree()
}

/// Constructing the tree initializes the node pool.
public func b2CreateDynamicTree(_ proxyCapacity: Int32) -> b2DynamicTree {
    var tree = b2DynamicTree()
    b2CreateDynamicTreeInternal(&tree, proxyCapacity)
    return tree
}

/// Destroy the tree, freeing the node pool.
public func b2DestroyDynamicTree(_ tree: inout b2DynamicTree) {
    if tree.nodes == nil {
        return
    }

    b2DestroyDynamicTreeInternal(&tree)
}

// Allocate a proxy from the pool. Grow the pool if necessary.
private func b2AllocateProxy(_ tree: inout b2DynamicTree) -> Int32 {
    // Expand the pool as needed.
    if tree.proxyFreeList == B2_NULL_INDEX {
        B2_ASSERT(tree.proxyCount == tree.proxyCapacity)

        // The free list is empty. Rebuild a bigger pool.
        // A restored pool can have capacity 1, so guarantee strict growth.
        let oldCapacity = tree.proxyCapacity
        tree.proxyCapacity += b2MaxInt(oldCapacity >> 1, 1)
        tree.proxies = b2GrowZero(tree.proxies, oldCapacity, tree.proxyCapacity, b2TreeProxy())

        // Build a linked list for the free list.
        var i = oldCapacity
        while i < tree.proxyCapacity - 1 {
            tree.proxies[i].node = B2_NULL_INDEX
            tree.proxies[i].next = i + 1
            i += 1
        }

        tree.proxies[tree.proxyCapacity - 1].node = B2_NULL_INDEX
        tree.proxies[tree.proxyCapacity - 1].next = B2_NULL_INDEX
        tree.proxyFreeList = oldCapacity
    }

    // Peel a proxy off the free list.
    let proxyIndex = tree.proxyFreeList
    tree.proxyFreeList = tree.proxies[proxyIndex].next
    tree.proxies[proxyIndex] = b2TreeProxy()
    tree.proxies[proxyIndex].node = B2_NULL_INDEX
    tree.proxies[proxyIndex].next = B2_NULL_INDEX
    tree.proxyCount += 1
    return proxyIndex
}

// Return a proxy to the pool.
private func b2FreeProxy(_ tree: inout b2DynamicTree, _ proxyId: Int32) {
    B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)
    B2_ASSERT(0 < tree.proxyCount)
    tree.proxies[proxyId].node = B2_NULL_INDEX
    tree.proxies[proxyId].next = tree.proxyFreeList
    tree.proxyFreeList = proxyId
    tree.proxyCount -= 1
}

@inline(__always)
private func b2GetNodeHeight(_ node: b2TreeNode) -> Int32 {
    b2IsLeaf(node) ? 0 : node.height
}

// The internal node above a children pair
@inline(__always)
private func b2MakeInternalNode(_ nodes: UnsafeMutablePointer<b2TreeNode>, _ pair: Int32) -> b2TreeNode {
    let c1 = nodes[pair]
    let c2 = nodes[pair + 1]

    var node = b2TreeNode()
    node.aabb = b2AABB_Union(c1.aabb, c2.aabb)
    node.flagIndex = UInt32(bitPattern: pair) | ((c1.flagIndex | c2.flagIndex) & B2_MOVED_NODE)
    node.height = 1 + b2MaxInt(b2GetNodeHeight(c1), b2GetNodeHeight(c2))
    return node
}

@inline(__always)
private func b2MakeLeafNode(_ aabb: b2AABB, _ proxyId: Int32, _ userData: UInt64, _ moved: Bool) -> b2TreeNode {
    var node = b2TreeNode()
    node.aabb = aabb
    node.flagIndex = UInt32(bitPattern: proxyId) | B2_LEAF_NODE | (moved ? B2_MOVED_NODE : 0)
    node.shapeIndex = Int32(truncatingIfNeeded: userData)
    return node
}

// A node landed at a new index, so tell what hangs below it
@inline(__always)
private func b2LinkChildren(_ tree: inout b2DynamicTree, _ nodeIndex: Int32) {
    let node = tree.nodes[nodeIndex]
    if b2IsLeaf(node) {
        tree.proxies[b2GetProxyId(node)].node = nodeIndex
    } else {
        let pair = b2GetLeftChild(node)
        tree.parents[pair] = nodeIndex
        tree.parents[pair + 1] = nodeIndex
    }
}

// The sweep refit visits indices from high to low, so it needs every child above its parent
@inline(__always)
private func b2IsNodeOrdered(_ nodes: UnsafeMutablePointer<b2TreeNode>, _ nodeIndex: Int32) -> Bool {
    let node = nodes[nodeIndex]
    return b2IsLeaf(node) || nodeIndex < b2GetLeftChild(node)
}

// Greedy algorithm for sibling selection using the SAH
// We have three nodes A-(B,C) and want to add a leaf D, there are three choices.
// 1: make a new parent for A and D : E-(A-(B,C), D)
// 2: associate D with B
//   a: B is a leaf : A-(E-(B,D), C)
//   b: B is an internal node: A-(B{D},C)
// 3: associate D with C
//   a: C is a leaf : A-(B, E-(C,D))
//   b: C is an internal node: A-(B, C{D})
// All of these have a clear cost except when B or C is an internal node. Hence we need to be greedy.

// The cost for cases 1, 2a, and 3a can be computed using the sibling cost formula.
// cost of sibling H = area(union(H, D)) + increased area of ancestors

// Suppose B (or C) is an internal node, then the lowest cost would be one of two cases:
// case1: D becomes a sibling of B
// case2: D becomes a descendant of B along with a new internal node of area(D).
private func b2FindBestSibling(_ tree: b2DynamicTree, _ boxD: b2AABB) -> Int32 {
    let centerD = b2AABB_Center(boxD)
    let areaD = b2Perimeter(boxD)

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    var nodeIndex = B2_ROOT_NODE

    if b2IsLeaf(nodes[nodeIndex]) {
        return nodeIndex
    }

    let rootBox = nodes[nodeIndex].aabb

    // Area of current node
    var areaBase = b2Perimeter(rootBox)

    // Area of inflated node
    var directCost = b2Perimeter(b2AABB_Union(rootBox, boxD))
    var inheritedCost: Float = 0.0

    var bestSibling = nodeIndex
    var bestCost = directCost

    // Descend the tree, following a single greedy path.
    while true {
        let child1 = b2GetLeftChild(nodes[nodeIndex])
        let child2 = child1 + 1

        // Cost of creating a new parent for this node and the new leaf
        let cost = directCost + inheritedCost

        // Sometimes there are multiple identical costs within tolerance.
        // This breaks the ties using the centroid distance.
        if cost < bestCost {
            bestSibling = nodeIndex
            bestCost = cost
        }

        // Inheritance cost seen by children
        inheritedCost += directCost - areaBase

        let leaf1 = b2IsLeaf(nodes[child1])
        let leaf2 = b2IsLeaf(nodes[child2])

        // Cost of descending into child 1
        var lowerCost1 = FLT_MAX
        let box1 = nodes[child1].aabb
        let directCost1 = b2Perimeter(b2AABB_Union(box1, boxD))
        var area1: Float = 0.0
        if leaf1 {
            // Child 1 is a leaf
            // Cost of creating new node and increasing area of node P
            let cost1 = directCost1 + inheritedCost
            if cost1 < bestCost {
                bestSibling = child1
                bestCost = cost1
            }
        } else {
            // Child 1 is an internal node
            area1 = b2Perimeter(box1)

            // Lower bound cost of inserting under child 1. The minimum accounts for two possibilities:
            // 1. Child1 could be the sibling with cost1 = inheritedCost + directCost1
            // 2. A descendant of child1 could be the sibling with the lower bound cost of
            //       cost1 = inheritedCost + (directCost1 - area1) + areaD
            // This minimum here leads to the minimum of these two costs.
            lowerCost1 = inheritedCost + directCost1 + b2MinFloat(areaD - area1, 0.0)
        }

        // Cost of descending into child 2
        var lowerCost2 = FLT_MAX
        let box2 = nodes[child2].aabb
        let directCost2 = b2Perimeter(b2AABB_Union(box2, boxD))
        var area2: Float = 0.0
        if leaf2 {
            let cost2 = directCost2 + inheritedCost
            if cost2 < bestCost {
                bestSibling = child2
                bestCost = cost2
            }
        } else {
            area2 = b2Perimeter(box2)
            lowerCost2 = inheritedCost + directCost2 + b2MinFloat(areaD - area2, 0.0)
        }

        if leaf1 && leaf2 {
            break
        }

        // Can the cost possibly be decreased?
        if bestCost <= lowerCost1 && bestCost <= lowerCost2 {
            break
        }

        if lowerCost1 == lowerCost2 && leaf1 == false {
            B2_ASSERT(lowerCost1 < FLT_MAX)
            B2_ASSERT(lowerCost2 < FLT_MAX)

            // No clear choice based on lower bound surface area. This can happen when both
            // children fully contain D. Fall back to node distance.
            let d1 = b2Sub(b2AABB_Center(box1), centerD)
            let d2 = b2Sub(b2AABB_Center(box2), centerD)
            lowerCost1 = b2LengthSquared(d1)
            lowerCost2 = b2LengthSquared(d2)
        }

        // Descend
        if lowerCost1 < lowerCost2 && leaf1 == false {
            nodeIndex = child1
            areaBase = area1
            directCost = directCost1
        } else {
            nodeIndex = child2
            areaBase = area2
            directCost = directCost2
        }
    }

    return bestSibling
}

// Swap a child of A with a grandchild under the other child.
// Example swapping B with G:
// (A (B (D E) C (F G)) -> (A (G) C (F B (D E))
private func b2SwapNodes(_ tree: inout b2DynamicTree, _ iDown: Int32, _ iUp: Int32) {
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let temp = nodes[iDown]
    nodes[iDown] = nodes[iUp]
    nodes[iUp] = temp
    b2LinkChildren(&tree, iDown)
    b2LinkChildren(&tree, iUp)

    if b2IsNodeOrdered(nodes, iDown) == false || b2IsNodeOrdered(nodes, iUp) == false {
        tree.dfsOrdered = false
    }

    // The sibling of the node that went down holds a different subtree now
    let iC = iDown ^ 1
    nodes[iC] = b2MakeInternalNode(nodes, b2GetLeftChild(nodes[iC]))
}

// Perform a left or right rotation if node A is imbalanced.
// Tree: (A (B (D E) C (F G))
private func b2RotateNodes(_ tree: inout b2DynamicTree, _ iA: Int32) {
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let A = nodes[iA]
    B2_ASSERT(b2IsLeaf(A) == false)

    let iB = b2GetLeftChild(A)
    let iC = iB + 1
    let B = nodes[iB]
    let C = nodes[iC]

    let leafB = b2IsLeaf(B)
    let leafC = b2IsLeaf(C)
    if leafB && leafC {
        return
    }

    var bestDown = B2_NULL_INDEX
    var bestUp = B2_NULL_INDEX
    var bestDelta: Float = 0.0

    if leafC == false {
        // Swap B with F or G
        let iF = b2GetLeftChild(C)
        let iG = iF + 1
        let areaC = b2Perimeter(C.aabb)

        // B <-> F then C (B G)
        let deltaBF = b2Perimeter(b2UnionV(B.aabb, nodes[iG].aabb)) - areaC
        if deltaBF < bestDelta {
            bestDown = iB
            bestUp = iF
            bestDelta = deltaBF
        }

        // B <-> G then C (F B)
        let deltaBG = b2Perimeter(b2UnionV(B.aabb, nodes[iF].aabb)) - areaC
        if deltaBG < bestDelta {
            bestDown = iB
            bestUp = iG
            bestDelta = deltaBG
        }
    }

    if leafB == false {
        // Swap C with D or E
        let iD = b2GetLeftChild(B)
        let iE = iD + 1
        let areaB = b2Perimeter(B.aabb)

        // C <-> D then B (C E)
        let deltaCD = b2Perimeter(b2UnionV(C.aabb, nodes[iE].aabb)) - areaB
        if deltaCD < bestDelta {
            bestDown = iC
            bestUp = iD
            bestDelta = deltaCD
        }

        // C <-> E then B (D C)
        let deltaCE = b2Perimeter(b2UnionV(C.aabb, nodes[iD].aabb)) - areaB
        if deltaCE < bestDelta {
            bestDown = iC
            bestUp = iE
            bestDelta = deltaCE
        }
    }

    if bestDown != B2_NULL_INDEX {
        b2SwapNodes(&tree, bestDown, bestUp)
    }
}

private func b2InsertLeaf(_ tree: inout b2DynamicTree, _ aabb: b2AABB, _ proxyId: Int32, _ moved: Bool, _ shouldRotate: Bool) {
    let proxy = tree.proxies + Int(proxyId)
    let leaf = b2MakeLeafNode(aabb, proxyId, proxy.pointee.userData, moved)

    if b2IsEmptyNode(tree.nodes[B2_ROOT_NODE]) {
        tree.nodes[B2_ROOT_NODE] = leaf
        proxy.pointee.node = B2_ROOT_NODE
        return
    }

    let sibling = b2FindBestSibling(tree, aabb)

    // The sibling's position becomes the new parent. The sibling moves down into a new pair
    // beside the leaf, which puts it below its own children when it is internal.
    let pair = b2AllocateSiblingPair(&tree)
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let parents: UnsafeMutablePointer<Int32> = tree.parents

    nodes[pair] = nodes[sibling]
    nodes[pair + 1] = leaf
    parents[pair] = sibling
    parents[pair + 1] = sibling
    b2LinkChildren(&tree, pair)
    proxy.pointee.node = pair + 1

    nodes[sibling] = b2MakeInternalNode(nodes, pair)

    if b2IsNodeOrdered(nodes, sibling) == false || b2IsNodeOrdered(nodes, pair) == false {
        tree.dfsOrdered = false
    }

    // Walk back up the tree refitting ancestors, the root included.
    var index = sibling
    while index != B2_NULL_INDEX {
        if shouldRotate {
            b2RotateNodes(&tree, index)
        }

        nodes[index] = b2MakeInternalNode(nodes, b2GetLeftChild(nodes[index]))
        index = parents[index]
    }
}

private func b2RemoveLeaf(_ tree: inout b2DynamicTree, _ proxyId: Int32) {
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let parents: UnsafeMutablePointer<Int32> = tree.parents

    let leaf = tree.proxies[proxyId].node
    B2_ASSERT(0 <= leaf && leaf < tree.nodeEnd)
    B2_ASSERT(b2IsLeaf(nodes[leaf]) && b2GetProxyId(nodes[leaf]) == proxyId)

    if leaf == B2_ROOT_NODE {
        nodes[B2_ROOT_NODE] = b2MakeEmptyNode()
        return
    }

    // The sibling takes the parent's position and the pair is freed. This keeps the order,
    // the sibling only moves down.
    let parent = parents[leaf]
    nodes[parent] = nodes[leaf ^ 1]
    b2LinkChildren(&tree, parent)
    b2FreePair(&tree, leaf & ~1)

    // Update ancestors.
    var index = parents[parent]
    while index != B2_NULL_INDEX {
        nodes[index] = b2MakeInternalNode(nodes, b2GetLeftChild(nodes[index]))
        index = parents[index]
    }
}

// Create a proxy in the tree as a leaf node. We return the index of the node instead of a pointer so that we can grow
// the node pool.
func b2CreateTreeProxyInternal(_ tree: inout b2DynamicTree, _ aabb: b2AABB, _ categoryBits: UInt64, _ userData: UInt64, _ markMoved: Bool) -> Int32 {
    B2_VALIDATE(b2IsValidAABB(aabb))

    let proxyId = b2AllocateProxy(&tree)

    tree.proxies[proxyId].categoryBits = categoryBits
    tree.proxies[proxyId].userData = userData

    let shouldRotate = true
    b2InsertLeaf(&tree, aabb, proxyId, markMoved, shouldRotate)

    return proxyId
}

/// Create a proxy. Provide an AABB and a userData value.
public func b2CreateTreeProxy(_ tree: inout b2DynamicTree, _ aabb: b2AABB, _ categoryBits: UInt64, _ userData: UInt64) -> Int32 {
    b2CreateTreeProxyInternal(&tree, aabb, categoryBits, userData, false)
}

/// Destroy a proxy. This asserts if the id is invalid.
public func b2DestroyTreeProxy(_ tree: inout b2DynamicTree, _ proxyId: Int32) {
    B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)

    b2RemoveLeaf(&tree, proxyId)
    b2FreeProxy(&tree, proxyId)
}

/// Get the number of proxies created
public func b2DynamicTree_GetProxyCount(_ tree: b2DynamicTree) -> Int32 {
    tree.proxyCount
}

func b2DynamicTree_MoveProxyInternal(_ tree: inout b2DynamicTree, _ proxyId: Int32, _ aabb: b2AABB, _ markMoved: Bool) {
    B2_VALIDATE(b2IsValidAABB(aabb))
    B2_VALIDATE(aabb.upperBound.x - aabb.lowerBound.x < B2_HUGE)
    B2_VALIDATE(aabb.upperBound.y - aabb.lowerBound.y < B2_HUGE)
    B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)

    b2RemoveLeaf(&tree, proxyId)

    let shouldRotate = false
    b2InsertLeaf(&tree, aabb, proxyId, markMoved, shouldRotate)
}

/// Move a proxy to a new AABB by removing and reinserting into the tree.
public func b2DynamicTree_MoveProxy(_ tree: inout b2DynamicTree, _ proxyId: Int32, _ aabb: b2AABB) {
    b2DynamicTree_MoveProxyInternal(&tree, proxyId, aabb, false)
}

func b2DynamicTree_EnlargeProxy(_ tree: inout b2DynamicTree, _ proxyId: Int32, _ aabb: b2AABB) {
    B2_VALIDATE(b2IsValidAABB(aabb))
    B2_VALIDATE(aabb.upperBound.x - aabb.lowerBound.x < B2_HUGE)
    B2_VALIDATE(aabb.upperBound.y - aabb.lowerBound.y < B2_HUGE)
    B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let parents: UnsafeMutablePointer<Int32> = tree.parents

    var index = tree.proxies[proxyId].node
    var node = nodes + Int(index)
    B2_ASSERT(b2IsLeaf(node.pointee))

    // Caller must ensure this
    B2_VALIDATE(b2AABB_Contains(node.pointee.aabb, aabb) == false)

    node.pointee.aabb = aabb
    node.pointee.flagIndex |= B2_MOVED_NODE

    index = parents[index]
    while index != B2_NULL_INDEX {
        node = nodes + Int(index)
        let changed = b2EnlargeAABB(&node.pointee.aabb, aabb)

        // This is marked to ensure the root is marked in this loop or the one below.
        node.pointee.flagIndex |= B2_MOVED_NODE

        index = parents[index]

        if changed == false {
            break
        }
    }

    // Mark all the way up to the root.
    while index != B2_NULL_INDEX {
        node = nodes + Int(index)
        if node.pointee.flagIndex & B2_MOVED_NODE != 0 {
            // Early out because this ancestor was previously ascended and marked as moved.
            break
        }

        node.pointee.flagIndex |= B2_MOVED_NODE
        index = parents[index]
    }
}

/// Modify the category bits on a proxy.
public func b2DynamicTree_SetCategoryBits(_ tree: inout b2DynamicTree, _ proxyId: Int32, _ categoryBits: UInt64) {
    B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)
    tree.proxies[proxyId].categoryBits = categoryBits
}

/// Get the category bits on a proxy.
public func b2DynamicTree_GetCategoryBits(_ tree: b2DynamicTree, _ proxyId: Int32) -> UInt64 {
    B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)
    return tree.proxies[proxyId].categoryBits
}

/// Get the height of the binary tree.
public func b2DynamicTree_GetHeight(_ tree: b2DynamicTree) -> Int32 {
    b2GetNodeHeight(tree.nodes[B2_ROOT_NODE])
}

// The area ratio is the thing that SAH seeks to minimize. SAH
// cannot do anything about leaf boxes or the root box. It seeks
// to minimize the area of all non-root internal nodes. Divide this
// by the root area to make the metric non-dimensional.
// So this becomes a meaningful measure of tree quality.
/// Get the ratio of the sum of the internal node areas to the root area.
public func b2DynamicTree_GetAreaRatio(_ tree: b2DynamicTree) -> Float {
    if tree.proxyCount == 0 {
        return 0.0
    }

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let rootArea = b2Perimeter(nodes[B2_ROOT_NODE].aabb)
    if rootArea <= 0.0 {
        return 0.0
    }

    // Free nodes and the empty node are leaf tagged.
    var internalArea: Float = 0.0
    let nodeEnd = tree.nodeEnd
    var i: Int32 = 2
    while i < nodeEnd {
        if b2IsLeaf(nodes[i]) == false {
            internalArea += b2Perimeter(nodes[i].aabb)
        }
        i += 1
    }

    return internalArea / rootArea
}

/// Get the bounding box that contains the entire tree
public func b2DynamicTree_GetRootBounds(_ tree: b2DynamicTree) -> b2AABB {
    if tree.proxyCount == 0 {
        return b2AABB(lowerBound: b2Vec2_zero, upperBound: b2Vec2_zero)
    }

    return tree.nodes[B2_ROOT_NODE].aabb
}

private func b2ValidateSubtree(_ tree: b2DynamicTree, _ nodeIndex: Int32, _ leafCount: inout Int32) -> Int32 {
    B2_ASSERT(0 <= nodeIndex && nodeIndex < tree.nodeEnd)
    let node = tree.nodes[nodeIndex]
    B2_ASSERT(b2IsEmptyNode(node) == false)

    if b2IsLeaf(node) {
        let proxyId = b2GetProxyId(node)
        B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)
        B2_ASSERT(tree.proxies[proxyId].node == nodeIndex)
        B2_ASSERT(Int32(truncatingIfNeeded: tree.proxies[proxyId].userData) == node.shapeIndex)
        leafCount += 1
        return 0
    }

    let pair = b2GetLeftChild(node)
    B2_ASSERT((pair & 1) == 0 && 2 <= pair && pair < tree.nodeEnd)
    B2_ASSERT(tree.parents[pair] == nodeIndex)
    B2_ASSERT(tree.parents[pair + 1] == nodeIndex)
    B2_ASSERT(tree.dfsOrdered == false || nodeIndex < pair)

    let c1 = tree.nodes[pair]
    let c2 = tree.nodes[pair + 1]
    B2_ASSERT(b2AABB_Contains(node.aabb, c1.aabb))
    B2_ASSERT(b2AABB_Contains(node.aabb, c2.aabb))
    B2_ASSERT(b2IsNodeMoved(node) == (b2IsNodeMoved(c1) || b2IsNodeMoved(c2)))

    // A bad tree can stack overflow, but that is validation on its own.
    let height1 = b2ValidateSubtree(tree, pair, &leafCount)
    let height2 = b2ValidateSubtree(tree, pair + 1, &leafCount)
    let height = 1 + b2MaxInt(height1, height2)
    B2_ASSERT(node.height == height)
    return height
}

/// Validate the tree.
public func b2DynamicTree_Validate(_ tree: b2DynamicTree) {
    if B2_ENABLE_VALIDATION == false {
        return
    }

    B2_ASSERT(2 <= tree.nodeEnd && tree.nodeEnd <= tree.nodeCapacity)
    B2_ASSERT((tree.nodeEnd & 1) == 0)
    B2_ASSERT(tree.parents[B2_ROOT_NODE] == B2_NULL_INDEX)
    B2_ASSERT(b2IsEmptyNode(tree.nodes[B2_ROOT_NODE + 1]))

    var freePairCount: Int32 = 0
    var pair = tree.pairFreeList
    while pair != B2_NULL_INDEX {
        B2_ASSERT((pair & 1) == 0 && 2 <= pair && pair < tree.nodeEnd)
        B2_ASSERT(b2IsEmptyNode(tree.nodes[pair]))
        B2_ASSERT(b2IsEmptyNode(tree.nodes[pair + 1]))
        pair = tree.parents[pair]
        freePairCount += 1
        B2_ASSERT(2 * freePairCount < tree.nodeEnd)
    }

    // Validate proxy free list.
    var freeProxyCount: Int32 = 0
    var freeIndex = tree.proxyFreeList
    while freeIndex != B2_NULL_INDEX {
        B2_ASSERT(0 <= freeIndex && freeIndex < tree.proxyCapacity)
        B2_ASSERT(tree.proxies[freeIndex].node == B2_NULL_INDEX)
        freeIndex = tree.proxies[freeIndex].next
        freeProxyCount += 1
    }
    B2_ASSERT(tree.proxyCount + freeProxyCount == tree.proxyCapacity)

    B2_ASSERT(tree.nodeEnd == 2 * b2MaxInt(tree.proxyCount, 1) + 2 * freePairCount)

    if tree.proxyCount == 0 {
        B2_ASSERT(b2IsEmptyNode(tree.nodes[B2_ROOT_NODE]))
        return
    }

    var leafCount: Int32 = 0
    _ = b2ValidateSubtree(tree, B2_ROOT_NODE, &leafCount)
    B2_ASSERT(leafCount == tree.proxyCount)
}

func b2DynamicTree_ValidateNoMoved(_ tree: b2DynamicTree) {
    if B2_ENABLE_VALIDATION == false {
        return
    }

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let nodeEnd = tree.nodeEnd
    var i: Int32 = 0
    while i < nodeEnd {
        B2_ASSERT(b2IsNodeMoved(nodes[i]) == false)
        i += 1
    }
}

/// Get the number of bytes used by this tree
public func b2DynamicTree_GetByteCount(_ tree: b2DynamicTree) -> Int {
    var size = MemoryLayout<b2DynamicTree>.stride
    size += Int(tree.nodeCapacity) * MemoryLayout<b2TreeNode>.stride
    size += Int(tree.nodeCapacity) * MemoryLayout<Int32>.stride
    size += Int(tree.proxyCapacity) * MemoryLayout<b2TreeProxy>.stride
    size += tree.swapNodes == nil ? 0 : Int(tree.nodeCapacity) * MemoryLayout<b2TreeNode>.stride

    // leafIndices
    size += Int(tree.rebuildCapacity) * MemoryLayout<Int32>.stride
    // leafNodes
    size += Int(tree.rebuildCapacity) * MemoryLayout<b2TreeNode>.stride
    // leafBoxes
    size += Int(tree.rebuildCapacity) * MemoryLayout<b2AABB>.stride
    // leafCenters
    size += Int(tree.rebuildCapacity) * MemoryLayout<b2Vec2>.stride
    // binIndices
    size += Int(tree.rebuildCapacity) * MemoryLayout<Int32>.stride

    return size
}

/// Get proxy user data
public func b2DynamicTree_GetUserData(_ tree: b2DynamicTree, _ proxyId: Int32) -> UInt64 {
    B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)
    return tree.proxies[proxyId].userData
}

/// Get the AABB of a proxy
public func b2DynamicTree_GetProxyBounds(_ tree: b2DynamicTree, _ proxyId: Int32) -> b2AABB {
    B2_ASSERT(0 <= proxyId && proxyId < tree.proxyCapacity)
    let nodeIndex = tree.proxies[proxyId].node
    B2_ASSERT(0 <= nodeIndex && nodeIndex < tree.nodeEnd)
    return tree.nodes[nodeIndex].aabb
}

/// The traversal stack, `int stack[B2_TREE_STACK_SIZE]`, on the stack.
@inline(__always)
private func b2WithTreeStack<T, R>(_ type: T.Type, _ body: (UnsafeMutablePointer<T>) -> R) -> R {
    withUnsafeTemporaryAllocation(of: T.self, capacity: Int(B2_TREE_STACK_SIZE)) { buffer in
        body(buffer.baseAddress!)
    }
}

/// Query an AABB for overlapping proxies. The callback is called for each proxy that overlaps the
/// supplied AABB. The callback receives the proxy id and its user data, and returns true if the
/// query should continue.
/// @return performance data
public func b2DynamicTree_OverlapAABB(
    _ tree: b2DynamicTree, _ aabb: b2AABB, _ maskBits: UInt64, _ callback: (Int32, UInt64) -> Bool
) -> b2TreeStats {
    var result = b2TreeStats()

    if tree.proxyCount == 0 {
        return result
    }

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes

    return b2WithTreeStack(Int32.self) { stack in
        var stackCount: Int32 = 0
        stack[stackCount] = b2GetRootPair(nodes)
        stackCount += 1

        let boxv = b2LoadAABBV(aabb)

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            result.nodeVisits += 1

            for i in 0 ..< 2 {
                let node = nodes + Int(pair) + i
                if b2OverlapNode(boxv, node) {
                    if b2IsLeaf(node.pointee) {
                        // callback to user code with proxy id
                        let proxyId = b2GetProxyId(node.pointee)
                        let proxy = tree.proxies[proxyId]
                        if proxy.categoryBits & maskBits != 0 {
                            let proceed = callback(proxyId, proxy.userData)
                            result.leafVisits += 1

                            if proceed == false {
                                return result
                            }
                        }
                    } else {
                        if stackCount < B2_TREE_STACK_SIZE - 1 {
                            stack[stackCount] = b2GetLeftChild(node.pointee)
                            stackCount += 1
                        } else {
                            B2_ASSERT(stackCount < B2_TREE_STACK_SIZE - 1)
                        }
                    }
                }
            }
        }

        return result
    }
}

// This ignores the category bits. Useful for debug draw.
/// Query an AABB for overlapping proxies. The callback is called for each proxy that overlaps the
/// supplied AABB. No filtering is performed.
/// @return performance data
public func b2DynamicTree_OverlapAABBAll(_ tree: b2DynamicTree, _ aabb: b2AABB, _ callback: (Int32, UInt64) -> Bool) -> b2TreeStats {
    var result = b2TreeStats()

    if tree.proxyCount == 0 {
        return result
    }

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes

    return b2WithTreeStack(Int32.self) { stack in
        var stackCount: Int32 = 0
        stack[stackCount] = b2GetRootPair(nodes)
        stackCount += 1

        let boxv = b2LoadAABBV(aabb)

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            result.nodeVisits += 1

            for i in 0 ..< 2 {
                let node = nodes + Int(pair) + i
                if b2OverlapNode(boxv, node) {
                    if b2IsLeaf(node.pointee) {
                        // callback to user code with proxy id
                        let proxyId = b2GetProxyId(node.pointee)
                        let proxy = tree.proxies[proxyId]
                        let proceed = callback(proxyId, proxy.userData)
                        result.leafVisits += 1

                        if proceed == false {
                            return result
                        }
                    } else {
                        if stackCount < B2_TREE_STACK_SIZE - 1 {
                            stack[stackCount] = b2GetLeftChild(node.pointee)
                            stackCount += 1
                        } else {
                            B2_ASSERT(stackCount < B2_TREE_STACK_SIZE - 1)
                        }
                    }
                }
            }
        }

        return result
    }
}

// A lot of optimization work went into this. It beats the slab test by a significant margin.
// It is faster than having category bits in the nodes because of the cache line friendly node
// size (64 bytes).
/// Ray cast against the proxies in the tree. This relies on the callback to perform an exact ray
/// cast in the case where the proxy contains a shape. The callback also performs any collision
/// filtering. This has performance roughly equal to k * log(n), where k is the number of collisions
/// and n is the number of proxies in the tree. Bit-wise filtering using mask bits can improve
/// performance in some scenarios. However, this filtering may be approximate, so the user should
/// still apply filtering to results.
///
/// The callback receives clipped ray cast input for a proxy, the proxy id and its user data, and
/// returns the new ray fraction.
/// - return a value of 0 to terminate the ray cast
/// - return a value less than input.maxFraction to clip the ray
/// - return a value of input.maxFraction to continue the ray cast without clipping
/// @param tree the dynamic tree to ray cast
/// @param input the ray cast input data.
/// @param maskBits mask bits used to filter proxies.
/// @param callback a callback that is called for each proxy that is hit by the ray
/// @return performance data
public func b2DynamicTree_CastRay(
    _ tree: b2DynamicTree, _ input: b2RayCastInput, _ maskBits: UInt64, _ callback: (b2RayCastInput, Int32, UInt64) -> Float
) -> b2TreeStats {
    var result = b2TreeStats()

    if tree.proxyCount == 0 {
        return result
    }

    let p1 = input.origin
    let d = input.translation

    let r = b2Normalize(d)

    // v is perpendicular to the segment.
    let v = b2CrossSV(1.0, r)
    let abs_v = b2Abs(v)

    // Separating axis for segment (Gino, p80).
    // |dot(v, p1 - c)| > dot(|v|, h)
    var maxFraction = input.maxFraction

    var p2 = b2MulAdd(p1, maxFraction, d)

    // Build a bounding box for the segment.
    var segmentAABB = b2AABB(lowerBound: b2Min(p1, p2), upperBound: b2Max(p1, p2))

    var boxv = b2LoadAABBV(segmentAABB)

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes

    return b2WithTreeStack(Int32.self) { stack in
        var stackCount: Int32 = 0
        stack[stackCount] = b2GetRootPair(nodes)
        stackCount += 1

        var subInput = input

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            result.nodeVisits += 1

            // const b2TreeNode* hit[2], as node indices
            var hit0: Int32 = 0
            var hit1: Int32 = 0
            var isLeaf0 = false
            var isLeaf1 = false
            var hitCount = 0
            for i: Int32 in 0 ..< 2 {
                let node = nodes + Int(pair + i)

                if b2OverlapNode(boxv, node) == false {
                    continue
                }

                // Separating axis for segment (Gino, p80).
                // |dot(v, p1 - c)| > dot(|v|, h)
                let nodeAABB = node.pointee.aabb
                let c = b2AABB_Center(nodeAABB)
                let h = b2AABB_Extents(nodeAABB)
                let term1 = b2AbsFloat(b2Dot(v, b2Sub(p1, c)))
                let term2 = b2Dot(abs_v, h)
                if term2 < term1 {
                    continue
                }

                if hitCount == 0 {
                    isLeaf0 = b2IsLeaf(node.pointee)
                    hit0 = pair + i
                } else {
                    isLeaf1 = b2IsLeaf(node.pointee)
                    hit1 = pair + i
                }
                hitCount += 1
            }

            if hitCount == 2 && isLeaf0 == false && isLeaf1 == false {
                let center1 = b2AABB_Center(nodes[hit0].aabb)
                let center2 = b2AABB_Center(nodes[hit1].aabb)
                let d1 = b2DistanceSquared(center1, p1)
                let d2 = b2DistanceSquared(center2, p1)

                // Want to push the closest one last. Both have the same isLeaf, so they don't swap.
                if d1 < d2 {
                    let temp = hit0
                    hit0 = hit1
                    hit1 = temp
                }
            }

            for i in 0 ..< hitCount {
                let hit = i == 0 ? hit0 : hit1
                let isLeaf = i == 0 ? isLeaf0 : isLeaf1
                if isLeaf {
                    let proxyId = b2GetProxyId(nodes[hit])
                    let proxy = tree.proxies[proxyId]

                    if (proxy.categoryBits & maskBits) == 0 {
                        continue
                    }

                    subInput.maxFraction = maxFraction

                    let value = callback(subInput, proxyId, proxy.userData)
                    result.leafVisits += 1

                    // The user may return -1 to indicate this shape should be skipped

                    if value == 0.0 {
                        // The client has terminated the ray cast.
                        return result
                    }

                    if 0.0 < value && value <= maxFraction {
                        // Update segment bounding box.
                        maxFraction = value
                        p2 = b2MulAdd(p1, maxFraction, d)
                        segmentAABB.lowerBound = b2Min(p1, p2)
                        segmentAABB.upperBound = b2Max(p1, p2)

                        boxv = b2LoadAABBV(segmentAABB)
                    }
                } else {
                    if stackCount < B2_TREE_STACK_SIZE - 1 {
                        stack[stackCount] = b2GetLeftChild(nodes[hit])
                        stackCount += 1
                    } else {
                        B2_ASSERT(stackCount < B2_TREE_STACK_SIZE - 1)
                    }
                }
            }
        }

        return result
    }
}

// Follows structure of ray cast with small tweaks to handle a swept box.
/// Cast a swept AABB through the tree. This has performance roughly equal to k * log(n), where k is
/// the number of collisions and n is the number of proxies in the tree.
///
/// The callback receives clipped AABB cast input for a proxy, the proxy id and its user data, and
/// returns the new cast fraction.
/// - return a value of 0 to terminate the cast
/// - return a value less than input.maxFraction to clip the cast
/// - return a value of input.maxFraction to continue the cast without clipping
/// @param tree the dynamic tree to cast through
/// @param input the AABB cast input. The box sweeps from its origin to origin + maxFraction *
/// translation.
/// @param maskBits filter bits: `bool accept = (maskBits & proxy->categoryBits) != 0;`
/// @param callback a callback that is called for each proxy the swept box may hit
/// @return performance data
public func b2DynamicTree_CastBox(
    _ tree: b2DynamicTree, _ input: b2BoxCastInput, _ maskBits: UInt64, _ callback: (b2BoxCastInput, Int32, UInt64) -> Float
) -> b2TreeStats {
    var result = b2TreeStats()

    if tree.proxyCount == 0 {
        return result
    }

    let originAABB = input.box

    let p1 = b2AABB_Center(originAABB)
    let extension_ = b2AABB_Extents(originAABB)

    // v is perpendicular to the segment.
    let r = input.translation
    let v = b2CrossSV(1.0, r)
    let abs_v = b2Abs(v)

    // Separating axis for segment (Gino, p80).
    // |dot(v, p1 - c)| > dot(|v|, h)

    var maxFraction = input.maxFraction

    // Build total box for the cast
    var t = b2MulSV(maxFraction, input.translation)
    var totalAABB = b2AABB(
        lowerBound: b2Min(originAABB.lowerBound, b2Add(originAABB.lowerBound, t)),
        upperBound: b2Max(originAABB.upperBound, b2Add(originAABB.upperBound, t))
    )

    var boxv = b2LoadAABBV(totalAABB)

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes

    return b2WithTreeStack(Int32.self) { stack in
        var stackCount: Int32 = 0
        stack[stackCount] = b2GetRootPair(nodes)
        stackCount += 1

        var subInput = input

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            result.nodeVisits += 1

            // const b2TreeNode* hit[2], as node indices
            var hit0: Int32 = 0
            var hit1: Int32 = 0
            var isLeaf0 = false
            var isLeaf1 = false
            var hitCount = 0
            for i: Int32 in 0 ..< 2 {
                let node = nodes + Int(pair + i)

                if b2OverlapNode(boxv, node) == false {
                    continue
                }

                // Separating axis for segment (Gino, p80).
                // |dot(v, p1 - c)| > dot(|v|, h)
                // radius extension is added to the node in this case
                let nodeAABB = node.pointee.aabb
                let c = b2AABB_Center(nodeAABB)
                let h = b2Add(b2AABB_Extents(nodeAABB), extension_)
                let term1 = b2AbsFloat(b2Dot(v, b2Sub(p1, c)))
                let term2 = b2Dot(abs_v, h)
                if term2 < term1 {
                    continue
                }

                if hitCount == 0 {
                    isLeaf0 = b2IsLeaf(node.pointee)
                    hit0 = pair + i
                } else {
                    isLeaf1 = b2IsLeaf(node.pointee)
                    hit1 = pair + i
                }
                hitCount += 1
            }

            if hitCount == 2 && isLeaf0 == false && isLeaf1 == false {
                let center1 = b2AABB_Center(nodes[hit0].aabb)
                let center2 = b2AABB_Center(nodes[hit1].aabb)
                let d1 = b2DistanceSquared(center1, p1)
                let d2 = b2DistanceSquared(center2, p1)

                // Want to push the closest one last. Both have the same isLeaf, so they don't swap.
                if d1 < d2 {
                    let temp = hit0
                    hit0 = hit1
                    hit1 = temp
                }
            }

            for i in 0 ..< hitCount {
                let hit = i == 0 ? hit0 : hit1
                let isLeaf = i == 0 ? isLeaf0 : isLeaf1
                if isLeaf {
                    let proxyId = b2GetProxyId(nodes[hit])
                    let proxy = tree.proxies[proxyId]

                    if (proxy.categoryBits & maskBits) == 0 {
                        continue
                    }

                    subInput.maxFraction = maxFraction

                    let value = callback(subInput, proxyId, proxy.userData)
                    result.leafVisits += 1

                    // The user may return -1 to indicate this shape should be skipped

                    if value == 0.0 {
                        // The client has terminated the ray cast.
                        return result
                    }

                    if 0.0 < value && value < maxFraction {
                        // Update cast bounding box.
                        maxFraction = value
                        t = b2MulSV(maxFraction, input.translation)
                        totalAABB.lowerBound = b2Min(originAABB.lowerBound, b2Add(originAABB.lowerBound, t))
                        totalAABB.upperBound = b2Max(originAABB.upperBound, b2Add(originAABB.upperBound, t))
                        boxv = b2LoadAABBV(totalAABB)
                    }
                } else {
                    if stackCount < B2_TREE_STACK_SIZE - 1 {
                        stack[stackCount] = b2GetLeftChild(nodes[hit])
                        stackCount += 1
                    } else {
                        B2_ASSERT(stackCount < B2_TREE_STACK_SIZE - 1)
                    }
                }
            }
        }

        return result
    }
}

// Median split == 0, Surface area heuristic == 1
// B2_TREE_HEURISTIC 0

// Median split heuristic
private func b2PartitionMid(_ indices: UnsafeMutablePointer<Int32>, _ centers: UnsafeMutablePointer<b2Vec2>, _ count: Int32) -> Int32 {
    // Handle trivial case
    if count <= 2 {
        return count / 2
    }

    var lowerBound = centers[0]
    var upperBound = centers[0]

    var i: Int32 = 1
    while i < count {
        lowerBound = b2Min(lowerBound, centers[i])
        upperBound = b2Max(upperBound, centers[i])
        i += 1
    }

    let d = b2Sub(upperBound, lowerBound)
    let c = b2Vec2(x: 0.5 * (lowerBound.x + upperBound.x), y: 0.5 * (lowerBound.y + upperBound.y))

    // Partition longest axis using the Hoare partition scheme
    // https://en.wikipedia.org/wiki/Quicksort
    // https://nicholasvadivelu.com/2021/01/11/array-partition/
    var i1: Int32 = 0
    var i2: Int32 = count
    if d.x > d.y {
        let pivot = c.x

        while i1 < i2 {
            while i1 < i2 && centers[i1].x < pivot {
                i1 += 1
            }

            while i1 < i2 && centers[i2 - 1].x >= pivot {
                i2 -= 1
            }

            if i1 < i2 {
                // Swap indices
                do {
                    let temp = indices[i1]
                    indices[i1] = indices[i2 - 1]
                    indices[i2 - 1] = temp
                }

                // Swap centers
                do {
                    let temp = centers[i1]
                    centers[i1] = centers[i2 - 1]
                    centers[i2 - 1] = temp
                }

                i1 += 1
                i2 -= 1
            }
        }
    } else {
        let pivot = c.y

        while i1 < i2 {
            while i1 < i2 && centers[i1].y < pivot {
                i1 += 1
            }

            while i1 < i2 && centers[i2 - 1].y >= pivot {
                i2 -= 1
            }

            if i1 < i2 {
                // Swap indices
                do {
                    let temp = indices[i1]
                    indices[i1] = indices[i2 - 1]
                    indices[i2 - 1] = temp
                }

                // Swap centers
                do {
                    let temp = centers[i1]
                    centers[i1] = centers[i2 - 1]
                    centers[i2 - 1] = temp
                }

                i1 += 1
                i2 -= 1
            }
        }
    }
    B2_ASSERT(i1 == i2)

    if i1 > 0 && i1 < count {
        return i1
    }

    return count / 2
}

// Temporary data used to track the rebuild of a tree node.
private struct b2RebuildItem {
    // Where this node is written and the pair its children go in.
    var nodeIndex: Int32
    var pair: Int32
    var childCount: Int32

    // Leaf indices
    var startIndex: Int32
    var splitIndex: Int32
    var endIndex: Int32
}

private struct b2CopyItem {
    var oldPair: Int32
    var newIndex: Int32
}

// Bump allocate a pair of sibling nodes. Returns index to the first one.
@inline(__always)
private func b2BumpPair(_ tree: inout b2DynamicTree, _ parent: Int32) -> Int32 {
    let pair = tree.nodeEnd
    B2_ASSERT(pair + 2 <= tree.nodeCapacity)
    tree.nodeEnd += 2
    tree.parents[pair] = parent
    tree.parents[pair + 1] = parent
    return pair
}

@inline(__always)
private func b2SetLeftChild(_ node: inout b2TreeNode, _ pair: Int32) {
    node.flagIndex = (node.flagIndex & ~B2_NODE_INDEX_MASK) | UInt32(bitPattern: pair)
}

// Copy a retained subtree from the old array into the rebuilt DFS array using
// a bump allocator.
private func b2CopySubtree(_ tree: inout b2DynamicTree, _ node: b2TreeNode, _ newIndex: Int32) {
    var node = node
    let oldNodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let newNodes: UnsafeMutablePointer<b2TreeNode> = tree.swapNodes!
    let proxies: UnsafeMutablePointer<b2TreeProxy> = tree.proxies

    if b2IsLeaf(node) {
        newNodes[newIndex] = node
        proxies[b2GetProxyId(node)].node = newIndex
        return
    }

    b2WithTreeStack(b2CopyItem.self) { stack in
        var stackCount: Int32 = 0

        var oldPair = b2GetLeftChild(node)
        var newPair = b2BumpPair(&tree, newIndex)
        b2SetLeftChild(&node, newPair)

        // Copy the subtree root. This can be a left or right sibling (even or odd).
        newNodes[newIndex] = node

        while true {
            let pair = newNodes + Int(newPair)

            // Copy the siblings.
            pair[0] = oldNodes[oldPair]
            pair[1] = oldNodes[oldPair + 1]

            if b2IsLeaf(pair[1]) {
                // Hook up proxy on right sibling.
                let proxyId = b2GetProxyId(pair[1])
                proxies[proxyId].node = newPair + 1
            } else {
                // Push the left child of the right sibling.
                B2_ASSERT(stackCount < B2_TREE_STACK_SIZE)
                let leftChild = b2GetLeftChild(pair[1])
                stack[stackCount] = b2CopyItem(oldPair: leftChild, newIndex: newPair + 1)
                stackCount += 1
            }

            if b2IsLeaf(pair[0]) == false {
                // Descend into left subtree.
                let leftIndex = newPair
                oldPair = b2GetLeftChild(pair[0])
                newPair = b2BumpPair(&tree, leftIndex)
                b2SetLeftChild(&newNodes[leftIndex], newPair)
                continue
            }

            // Hook up proxy on left sibling.
            proxies[b2GetProxyId(pair[0])].node = newPair

            if stackCount == 0 {
                break
            }

            // Descend a right subtree that was previously pushed.
            stackCount -= 1
            let item = stack[stackCount]
            oldPair = item.oldPair
            newPair = b2BumpPair(&tree, item.newIndex)
            b2SetLeftChild(&newNodes[item.newIndex], newPair)
        }
    }
}

private func b2PlaceLeaf(_ tree: inout b2DynamicTree, _ leaf: b2TreeNode, _ newIndex: Int32) {
    if b2IsLeaf(leaf) {
        tree.swapNodes![newIndex] = leaf
        tree.proxies[b2GetProxyId(leaf)].node = newIndex
    } else {
        b2CopySubtree(&tree, leaf, newIndex)
    }
}

private func b2BuildTree(_ tree: inout b2DynamicTree, _ leafCount: Int32) {
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.swapNodes!
    let leaves: UnsafeMutablePointer<b2TreeNode> = tree.leafNodes!
    let leafIndices: UnsafeMutablePointer<Int32> = tree.leafIndices!

    let leafCenters: UnsafeMutablePointer<b2Vec2> = tree.leafCenters!

    // Bump allocation into the swap nodes.
    tree.nodeEnd = 2
    nodes[B2_ROOT_NODE + 1] = b2MakeEmptyNode()
    tree.parents[B2_ROOT_NODE] = B2_NULL_INDEX
    tree.parents[B2_ROOT_NODE + 1] = B2_NULL_INDEX

    if leafCount == 1 {
        b2PlaceLeaf(&tree, leaves[leafIndices[0]], B2_ROOT_NODE)
        return
    }

    b2WithTreeStack(b2RebuildItem.self) { stack in
        var top: Int32 = 0

        stack[0] = b2RebuildItem(
            nodeIndex: B2_ROOT_NODE,
            pair: b2BumpPair(&tree, B2_ROOT_NODE),
            childCount: -1,
            startIndex: 0,
            splitIndex: 0,
            endIndex: leafCount
        )
        stack[0].splitIndex = b2PartitionMid(leafIndices, leafCenters, leafCount)

        while true {
            let item = stack + Int(top)
            item.pointee.childCount += 1

            if item.pointee.childCount == 2 {
                // Both children written, so the parent node can be finalized.
                nodes[item.pointee.nodeIndex] = b2MakeInternalNode(nodes, item.pointee.pair)
                if top == 0 {
                    break
                }

                top -= 1
                continue
            }

            let slot = item.pointee.childCount
            let startIndex = slot == 0 ? item.pointee.startIndex : item.pointee.splitIndex
            let endIndex = slot == 0 ? item.pointee.splitIndex : item.pointee.endIndex
            let count = endIndex - startIndex
            B2_ASSERT(count > 0)

            let nodeIndex = item.pointee.pair + slot
            if count == 1 {
                b2PlaceLeaf(&tree, leaves[leafIndices[startIndex]], nodeIndex)
                continue
            }

            // todo fail gracefully if the stack runs out in release
            B2_ASSERT(top < B2_TREE_STACK_SIZE - 1)

            top += 1
            let newItem = stack + Int(top)
            newItem.pointee.nodeIndex = nodeIndex
            newItem.pointee.pair = b2BumpPair(&tree, nodeIndex)
            newItem.pointee.childCount = -1
            newItem.pointee.startIndex = startIndex
            newItem.pointee.endIndex = endIndex
            newItem.pointee.splitIndex = startIndex
            newItem.pointee.splitIndex += b2PartitionMid(leafIndices + Int(startIndex), leafCenters + Int(startIndex), count)
        }
    }
}

// Rebuild the stale parts of the tree. The entire tree is put into DFS order. This makes
// refitting much faster. This is done async with threading, so the cost is hidden.
// Not safe to access tree during this operation.
/// Rebuild the tree while retaining subtrees that haven't changed. Returns the number of boxes sorted.
@discardableResult
func b2DynamicTree_Rebuild(_ tree: inout b2DynamicTree, _ fullBuild: Bool) -> Int32 {
    let proxyCount = tree.proxyCount
    if proxyCount == 0 {
        return 0
    }

    // An unordered tree is rebuilt even when nothing moved, the sweep refit needs the order
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let root = nodes[B2_ROOT_NODE]
    if fullBuild == false && b2IsNodeMoved(root) == false && tree.dfsOrdered {
        return 0
    }

    if tree.swapNodes == nil {
        tree.swapNodes = b2Alloc(tree.nodeCapacity, b2TreeNode())
    }

    if proxyCount > tree.rebuildCapacity {
        let newCapacity = proxyCount + proxyCount / 2

        b2Free(tree.leafIndices)
        tree.leafIndices = b2Alloc(newCapacity, 0)

        b2Free(tree.leafNodes)
        tree.leafNodes = b2Alloc(newCapacity, b2TreeNode())

        b2Free(tree.leafCenters)
        tree.leafCenters = b2Alloc(newCapacity, b2Vec2())
        tree.rebuildCapacity = newCapacity
    }
    let leafIndices: UnsafeMutablePointer<Int32> = tree.leafIndices!
    let leaves: UnsafeMutablePointer<b2TreeNode> = tree.leafNodes!
    let leafCenters: UnsafeMutablePointer<b2Vec2> = tree.leafCenters!

    // Gather build leaves. A marked internal node is descended and abandoned in the old array.
    // Everything else is a build leaf, kept subtrees included. A leaf root, or an unmarked root
    // on an unordered array, is the one build leaf.
    var leafCount: Int32 = 0
    b2WithTreeStack(Int32.self) { stack in
        var stackCount: Int32 = 0
        if b2IsLeaf(root) == false && (fullBuild || b2IsNodeMoved(root)) {
            stack[stackCount] = b2GetLeftChild(root)
            stackCount += 1
        } else {
            var node = root
            node.flagIndex &= ~B2_MOVED_NODE
            leafIndices[0] = 0
            leaves[0] = node
            leafCenters[0] = b2AABB_Center(node.aabb)
            leafCount = 1
        }

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            for i: Int32 in 0 ..< 2 {
                var node = nodes[pair + i]
                if b2IsLeaf(node) == false && (fullBuild || b2IsNodeMoved(node)) {
                    // todo fail gracefully if the stack runs out in release
                    B2_ASSERT(stackCount < B2_TREE_STACK_SIZE)
                    stack[stackCount] = b2GetLeftChild(node)
                    stackCount += 1
                    continue
                }

                node.flagIndex &= ~B2_MOVED_NODE
                leafIndices[leafCount] = leafCount
                leaves[leafCount] = node
                leafCenters[leafCount] = b2AABB_Center(node.aabb)
                leafCount += 1
            }
        }
    }

    B2_ASSERT(0 < leafCount && leafCount <= proxyCount)

    b2BuildTree(&tree, leafCount)

    // The spare is now the tree and the old array is the spare. The build is dense, so the
    // stale tail of the old array sits above the end and is never read.
    let temp = tree.nodes
    tree.nodes = tree.swapNodes
    tree.swapNodes = temp
    tree.pairFreeList = B2_NULL_INDEX
    tree.dfsOrdered = true

    b2DynamicTree_Validate(tree)
    b2DynamicTree_ValidateNoMoved(tree)

    return leafCount
}

// Set the moved flag on the ancestors of the proxy. Serial use case.
func b2DynamicTree_MarkProxyMovedSerial(_ tree: inout b2DynamicTree, _ proxyId: Int32) {
    B2_VALIDATE(0 <= proxyId && proxyId < tree.proxyCapacity)

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let parents: UnsafeMutablePointer<Int32> = tree.parents

    var index = tree.proxies[proxyId].node
    B2_VALIDATE(0 <= index && index < tree.nodeEnd)
    B2_VALIDATE(b2IsLeaf(nodes[index]))

    while index != B2_NULL_INDEX {
        nodes[index].flagIndex |= B2_MOVED_NODE
        index = parents[index]
    }
}

// Update a proxy AABB and flag the ancestors as moved. Thread-safe using atomics.
// (Box2D's atomic load and fetch-or are a plain load and or here: the port
// runs the solver on one thread.)
func b2DynamicTree_MarkProxyMoved(_ tree: inout b2DynamicTree, _ proxyId: Int32, _ aabb: b2AABB) {
    B2_VALIDATE(0 <= proxyId && proxyId < tree.proxyCapacity)

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let parents: UnsafeMutablePointer<Int32> = tree.parents

    var index = tree.proxies[proxyId].node
    B2_VALIDATE(0 <= index && index < tree.nodeEnd)

    var node = nodes + Int(index)
    B2_VALIDATE(b2IsLeaf(node.pointee))
    B2_VALIDATE(b2AABB_Contains(node.pointee.aabb, aabb) == false)

    // This is not raced since it is the leaf.
    node.pointee.aabb = aabb
    node.pointee.flagIndex |= B2_MOVED_NODE

    index = parents[index]
    while index != B2_NULL_INDEX {
        node = nodes + Int(index)

        // Read first to avoid the FetchOr if possible.
        if node.pointee.flagIndex & B2_MOVED_NODE != 0 {
            break
        }

        let previousFlags = node.pointee.flagIndex
        node.pointee.flagIndex |= B2_MOVED_NODE
        if previousFlags & B2_MOVED_NODE != 0 {
            // Ancestor already visited.
            break
        }

        index = parents[index]
    }
}

// Clear the moved flags from the entire tree.
func b2DynamicTree_ClearMoved(_ tree: inout b2DynamicTree) {
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes

    let root = nodes + Int(B2_ROOT_NODE)
    if b2IsNodeMoved(root.pointee) == false {
        return
    }

    root.pointee.flagIndex &= ~B2_MOVED_NODE
    if b2IsLeaf(root.pointee) {
        return
    }

    b2WithTreeStack(Int32.self) { stack in
        var stackCount: Int32 = 0
        stack[stackCount] = b2GetLeftChild(root.pointee)
        stackCount += 1

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            for i: Int32 in 0 ..< 2 {
                let node = nodes + Int(pair + i)
                if node.pointee.flagIndex & B2_MOVED_NODE != 0 {
                    node.pointee.flagIndex &= ~B2_MOVED_NODE
                    if b2IsLeaf(node.pointee) == false {
                        if stackCount < B2_TREE_STACK_SIZE {
                            stack[stackCount] = b2GetLeftChild(node.pointee)
                            stackCount += 1
                        } else {
                            // Bad stuff will happen if the moved flags don't get cleared.
                            B2_ASSERT(stackCount < B2_TREE_STACK_SIZE)
                        }
                    }
                }
            }
        }
    }
}

func b2DynamicTree_GatherMovedProxies(_ tree: b2DynamicTree, _ proxyIds: UnsafeMutablePointer<Int32>) -> Int32 {
    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes
    let root = nodes[B2_ROOT_NODE]
    if b2IsNodeMoved(root) == false {
        return 0
    }

    if b2IsLeaf(root) {
        proxyIds[0] = b2GetProxyId(root)
        return 1
    }

    var count: Int32 = 0
    b2WithTreeStack(Int32.self) { stack in
        var stackCount: Int32 = 0
        stack[stackCount] = b2GetLeftChild(root)
        stackCount += 1

        while stackCount > 0 {
            stackCount -= 1
            let pair = stack[stackCount]
            for i: Int32 in 0 ..< 2 {
                let node = nodes[pair + i]
                if b2IsNodeMoved(node) == false {
                    continue
                }

                if b2IsLeaf(node) {
                    proxyIds[count] = b2GetProxyId(node)
                    count += 1
                } else {
                    if stackCount < B2_TREE_STACK_SIZE {
                        stack[stackCount] = b2GetLeftChild(node)
                        stackCount += 1
                    } else {
                        B2_ASSERT(stackCount < B2_TREE_STACK_SIZE)
                    }
                }
            }
        }
    }

    return count
}

// Slow refit for unit tests.
private func b2RefitSubtree(_ nodes: UnsafeMutablePointer<b2TreeNode>, _ rootIndex: Int32) {
    let root = nodes[rootIndex]
    if b2IsLeaf(root) || b2IsNodeMoved(root) == false {
        return
    }

    // Negative entries indicate deferred unions. A parent is pushed before its children so the
    // LIFO order guarantees both children are finished when the union runs.
    b2WithTreeStack(Int32.self) { stack in
        var stackCount: Int32 = 0
        // ~0 == -1
        stack[stackCount] = ~rootIndex
        stackCount += 1
        stack[stackCount] = b2GetLeftChild(root)
        stackCount += 1
        stack[stackCount] = b2GetLeftChild(root) + 1
        stackCount += 1

        while stackCount > 0 {
            stackCount -= 1
            let item = stack[stackCount]
            if item < 0 {
                let pair = b2GetLeftChild(nodes[~item])
                nodes[~item].aabb = b2UnionV(nodes[pair].aabb, nodes[pair + 1].aabb)
                continue
            }

            let node = nodes[item]
            if b2IsLeaf(node) || b2IsNodeMoved(node) == false {
                continue
            }

            if stackCount + 3 <= B2_TREE_STACK_SIZE {
                let pair = b2GetLeftChild(node)
                stack[stackCount] = ~item
                stackCount += 1
                stack[stackCount] = pair
                stackCount += 1
                stack[stackCount] = pair + 1
                stackCount += 1
            } else {
                B2_ASSERT(stackCount + 3 <= B2_TREE_STACK_SIZE)
            }
        }
    }
}

func b2DynamicTree_Refit(_ tree: inout b2DynamicTree) {
    if b2HasTreeMoved(tree) == false {
        return
    }

    let nodes: UnsafeMutablePointer<b2TreeNode> = tree.nodes

    if tree.dfsOrdered == false {
        // This only happens in unit tests.
        b2RefitSubtree(nodes, B2_ROOT_NODE)
        return
    }

    var pair = tree.nodeEnd - 2
    while pair >= 0 {
        let node = nodes + Int(pair)
        let flags1 = node[0].flagIndex
        let flags2 = node[1].flagIndex

        // Did either move?
        if ((flags1 | flags2) & B2_MOVED_NODE) == 0 {
            pair -= 2
            continue
        }

        // Is the node internal and moved?
        let refit1 = (flags1 & (B2_LEAF_NODE | B2_MOVED_NODE)) == B2_MOVED_NODE
        let refit2 = (flags2 & (B2_LEAF_NODE | B2_MOVED_NODE)) == B2_MOVED_NODE

        // If the node needs a refit then get the child index. Otherwise use a valid dummy index.
        // The store function won't actually modify the node at the dummy index. This
        // avoids an unpredictable branch. SIMD FTW.
        let children1 = refit1 ? Int32(bitPattern: flags1 & B2_NODE_INDEX_MASK) : pair
        let children2 = refit2 ? Int32(bitPattern: flags2 & B2_NODE_INDEX_MASK) : pair

        // Conditionally store the union.
        b2StoreAABBV(&node[0].aabb, b2UnionPairV(nodes + Int(children1)), refit1)
        b2StoreAABBV(&node[1].aabb, b2UnionPairV(nodes + Int(children2)), refit2)

        pair -= 2
    }
}
