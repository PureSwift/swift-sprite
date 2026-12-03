//
//  Island.swift
//  Physics2D
//
//  Box2D's island.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

func b2CreateIsland(_ world: UnsafeMutablePointer<b2World>, _ setIndex: Int32) -> UnsafeMutablePointer<b2Island> {
    B2_ASSERT(setIndex == b2_awakeSet || setIndex >= b2_firstSleepingSet)

    let islandId = b2AllocId(&world.pointee.islandIdPool)

    if islandId == world.pointee.islands.count {
        let emptyIsland = b2Island()
        b2Array_Push(&world.pointee.islands, emptyIsland)
    } else {
        B2_ASSERT(world.pointee.islands[islandId].setIndex == B2_NULL_INDEX)
    }

    let set = b2Array_Get(world.pointee.solverSets, setIndex)

    let island = b2Array_Get(world.pointee.islands, islandId)
    island.pointee.setIndex = setIndex
    island.pointee.localIndex = set.pointee.islandSims.count
    island.pointee.islandId = islandId
    b2Array_Create(&island.pointee.bodies)
    b2Array_Create(&island.pointee.contacts)
    b2Array_Create(&island.pointee.joints)
    island.pointee.constraintRemoveCount = 0

    let islandSim = b2Array_Emplace(&set.pointee.islandSims)
    islandSim.pointee.islandId = islandId

    return island
}

func b2DestroyIsland(_ world: UnsafeMutablePointer<b2World>, _ islandId: Int32) {
    if world.pointee.splitIslandId == islandId {
        world.pointee.splitIslandId = B2_NULL_INDEX
    }

    // assume island is empty
    let island = b2Array_Get(world.pointee.islands, islandId)
    let set = b2Array_Get(world.pointee.solverSets, island.pointee.setIndex)
    do {
        let localIndex = island.pointee.localIndex
        let lastIndex = set.pointee.islandSims.count - 1
        B2_ASSERT(0 <= localIndex && localIndex <= lastIndex)
        let moveIslandId = set.pointee.islandSims[lastIndex].islandId
        set.pointee.islandSims[localIndex] = set.pointee.islandSims[lastIndex]
        world.pointee.islands[moveIslandId].localIndex = localIndex
        set.pointee.islandSims.count -= 1
    }

    // Free island and id (preserve island revision)
    b2Array_Destroy(&island.pointee.bodies)
    b2Array_Destroy(&island.pointee.contacts)
    b2Array_Destroy(&island.pointee.joints)
    island.pointee.constraintRemoveCount = 0
    island.pointee.localIndex = B2_NULL_INDEX
    island.pointee.islandId = B2_NULL_INDEX
    island.pointee.setIndex = B2_NULL_INDEX

    B2_VALIDATE(island.pointee.localIndex == B2_NULL_INDEX)

    b2FreeId(&world.pointee.islandIdPool, islandId)
}

private func b2MergeIslands(_ world: UnsafeMutablePointer<b2World>, _ islandIdA: Int32, _ islandIdB: Int32) -> Int32 {
    if islandIdA == islandIdB {
        return islandIdA
    }

    if islandIdA == B2_NULL_INDEX {
        B2_ASSERT(islandIdB != B2_NULL_INDEX)
        return islandIdB
    }

    if islandIdB == B2_NULL_INDEX {
        B2_ASSERT(islandIdA != B2_NULL_INDEX)
        return islandIdA
    }

    let smallIsland: UnsafeMutablePointer<b2Island>
    let bigIsland: UnsafeMutablePointer<b2Island>
    do {
        let islandA = b2Array_Get(world.pointee.islands, islandIdA)
        let islandB = b2Array_Get(world.pointee.islands, islandIdB)

        // Keep the biggest island to reduce cache misses
        if islandA.pointee.bodies.count >= islandB.pointee.bodies.count {
            bigIsland = islandA
            smallIsland = islandB
        } else {
            bigIsland = islandB
            smallIsland = islandA
        }
    }

    let bigIslandId = bigIsland.pointee.islandId
    b2Array_Grow(&bigIsland.pointee.bodies, bigIsland.pointee.bodies.count + smallIsland.pointee.bodies.count)

    // Move bodies from smaller island to larger island
    var i: Int32 = 0
    while i < smallIsland.pointee.bodies.count {
        let bodyId = smallIsland.pointee.bodies[i]
        let body = b2Array_Get(world.pointee.bodies, bodyId)
        B2_VALIDATE(body.pointee.islandId == smallIsland.pointee.islandId)
        body.pointee.islandId = bigIslandId
        body.pointee.islandIndex = bigIsland.pointee.bodies.count
        b2Array_Push(&bigIsland.pointee.bodies, bodyId)
        i += 1
    }

    // Migrate contacts from smaller island to larger island
    if smallIsland.pointee.contacts.count > 0 {
        b2Array_Grow(&bigIsland.pointee.contacts, bigIsland.pointee.contacts.count + smallIsland.pointee.contacts.count)

        var i: Int32 = 0
        while i < smallIsland.pointee.contacts.count {
            let link = smallIsland.pointee.contacts.data! + i
            let contact = b2Array_Get(world.pointee.contacts, link.pointee.contactId)
            contact.pointee.islandId = bigIslandId
            contact.pointee.islandIndex = bigIsland.pointee.contacts.count
            b2Array_Push(&bigIsland.pointee.contacts, link.pointee)
            i += 1
        }
    }

    // Migrate joints from smaller island to larger island
    if smallIsland.pointee.joints.count > 0 {
        b2Array_Grow(&bigIsland.pointee.joints, bigIsland.pointee.joints.count + smallIsland.pointee.joints.count)

        var i: Int32 = 0
        while i < smallIsland.pointee.joints.count {
            let link = smallIsland.pointee.joints.data! + i
            let joint = b2Array_Get(world.pointee.joints, link.pointee.jointId)
            joint.pointee.islandId = bigIslandId
            joint.pointee.islandIndex = bigIsland.pointee.joints.count
            b2Array_Push(&bigIsland.pointee.joints, link.pointee)
            i += 1
        }
    }

    // Track removed constraints
    bigIsland.pointee.constraintRemoveCount += smallIsland.pointee.constraintRemoveCount

    b2DestroyIsland(world, smallIsland.pointee.islandId)

    b2ValidateIsland(world, bigIslandId)

    return bigIslandId
}

private func b2AddContactToIsland(_ world: UnsafeMutablePointer<b2World>, _ islandId: Int32, _ contact: UnsafeMutablePointer<b2Contact>) {
    B2_ASSERT(contact.pointee.islandId == B2_NULL_INDEX)
    B2_ASSERT(contact.pointee.islandIndex == B2_NULL_INDEX)

    let island = b2Array_Get(world.pointee.islands, islandId)

    contact.pointee.islandId = islandId
    contact.pointee.islandIndex = island.pointee.contacts.count

    var link = b2ContactLink()
    link.contactId = contact.pointee.contactId
    link.bodyIdA = contact.pointee.edges[0].bodyId
    link.bodyIdB = contact.pointee.edges[1].bodyId
    b2Array_Push(&island.pointee.contacts, link)

    b2ValidateIsland(world, islandId)
}

/// Link contacts into the island graph when it starts having contact points
func b2LinkContact(_ world: UnsafeMutablePointer<b2World>, _ contact: UnsafeMutablePointer<b2Contact>) {
    B2_ASSERT((contact.pointee.flags & b2_contactTouchingFlag) != 0)

    let bodyIdA = contact.pointee.edges[0].bodyId
    let bodyIdB = contact.pointee.edges[1].bodyId

    let bodyA = b2Array_Get(world.pointee.bodies, bodyIdA)
    let bodyB = b2Array_Get(world.pointee.bodies, bodyIdB)

    B2_ASSERT(bodyA.pointee.setIndex != b2_disabledSet && bodyB.pointee.setIndex != b2_disabledSet)
    B2_ASSERT(bodyA.pointee.setIndex != b2_staticSet || bodyB.pointee.setIndex != b2_staticSet)

    // Wake bodyB if bodyA is awake and bodyB is sleeping
    if bodyA.pointee.setIndex == b2_awakeSet && bodyB.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeSolverSet(world, bodyB.pointee.setIndex)
    }

    // Wake bodyA if bodyB is awake and bodyA is sleeping
    if bodyB.pointee.setIndex == b2_awakeSet && bodyA.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeSolverSet(world, bodyA.pointee.setIndex)
    }

    let islandIdA = bodyA.pointee.islandId
    let islandIdB = bodyB.pointee.islandId

    // Static bodies have null island indices.
    B2_ASSERT(bodyA.pointee.setIndex != b2_staticSet || islandIdA == B2_NULL_INDEX)
    B2_ASSERT(bodyB.pointee.setIndex != b2_staticSet || islandIdB == B2_NULL_INDEX)
    B2_ASSERT(islandIdA != B2_NULL_INDEX || islandIdB != B2_NULL_INDEX)

    // Merge islands. This will destroy one of the islands.
    let finalIslandId = b2MergeIslands(world, islandIdA, islandIdB)

    // Add contact to the island that survived
    b2AddContactToIsland(world, finalIslandId, contact)
}

/// Unlink contact from the island graph when it stops having contact points
/// This is called when a contact no longer has contact points or when a contact is destroyed.
func b2UnlinkContact(_ world: UnsafeMutablePointer<b2World>, _ contact: UnsafeMutablePointer<b2Contact>) {
    B2_ASSERT(contact.pointee.islandId != B2_NULL_INDEX)

    // remove from island
    let islandId = contact.pointee.islandId
    let island = b2Array_Get(world.pointee.islands, islandId)

    let removeIndex = contact.pointee.islandIndex
    B2_ASSERT(0 <= removeIndex && removeIndex < island.pointee.contacts.count)
    B2_ASSERT(island.pointee.contacts[removeIndex].contactId == contact.pointee.contactId)

    let movedIndex = b2Array_RemoveSwap(&island.pointee.contacts, removeIndex)
    if movedIndex != B2_NULL_INDEX {
        // Fix islandIndex on the contact that was swapped into removeIndex
        let movedLink = island.pointee.contacts.data! + removeIndex
        let movedContact = b2Array_Get(world.pointee.contacts, movedLink.pointee.contactId)
        B2_ASSERT(movedContact.pointee.islandIndex == movedIndex)
        movedContact.pointee.islandIndex = removeIndex
    }

    contact.pointee.islandId = B2_NULL_INDEX
    contact.pointee.islandIndex = B2_NULL_INDEX
    island.pointee.constraintRemoveCount += 1

    b2ValidateIsland(world, islandId)
}

private func b2AddJointToIsland(_ world: UnsafeMutablePointer<b2World>, _ islandId: Int32, _ joint: UnsafeMutablePointer<b2Joint>) {
    B2_ASSERT(joint.pointee.islandId == B2_NULL_INDEX)
    B2_ASSERT(joint.pointee.islandIndex == B2_NULL_INDEX)

    let island = b2Array_Get(world.pointee.islands, islandId)

    joint.pointee.islandId = islandId
    joint.pointee.islandIndex = island.pointee.joints.count

    var link = b2JointLink()
    link.jointId = joint.pointee.jointId
    link.bodyIdA = joint.pointee.edges[0].bodyId
    link.bodyIdB = joint.pointee.edges[1].bodyId
    b2Array_Push(&island.pointee.joints, link)

    b2ValidateIsland(world, islandId)
}

/// Link a joint into the island graph when it is created
func b2LinkJoint(_ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>) {
    let bodyA = b2Array_Get(world.pointee.bodies, joint.pointee.edges[0].bodyId)
    let bodyB = b2Array_Get(world.pointee.bodies, joint.pointee.edges[1].bodyId)

    B2_ASSERT(bodyA.pointee.type == b2_dynamicBody || bodyB.pointee.type == b2_dynamicBody)

    if bodyA.pointee.setIndex == b2_awakeSet && bodyB.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeSolverSet(world, bodyB.pointee.setIndex)
    } else if bodyB.pointee.setIndex == b2_awakeSet && bodyA.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeSolverSet(world, bodyA.pointee.setIndex)
    }

    let islandIdA = bodyA.pointee.islandId
    let islandIdB = bodyB.pointee.islandId

    B2_ASSERT(islandIdA != B2_NULL_INDEX || islandIdB != B2_NULL_INDEX)

    // Merge islands. This will destroy one of the islands.
    let finalIslandId = b2MergeIslands(world, islandIdA, islandIdB)

    // Add joint the island that survived
    b2AddJointToIsland(world, finalIslandId, joint)
}

/// Unlink a joint from the island graph when it is destroyed
func b2UnlinkJoint(_ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>) {
    if joint.pointee.islandId == B2_NULL_INDEX {
        return
    }

    // remove from island
    let islandId = joint.pointee.islandId
    let island = b2Array_Get(world.pointee.islands, islandId)

    let removeIndex = joint.pointee.islandIndex
    B2_ASSERT(0 <= removeIndex && removeIndex < island.pointee.joints.count)
    B2_ASSERT(island.pointee.joints[removeIndex].jointId == joint.pointee.jointId)

    let movedIndex = b2Array_RemoveSwap(&island.pointee.joints, removeIndex)
    if movedIndex != B2_NULL_INDEX {
        // Fix islandIndex on the joint that was swapped into removeIndex
        let movedLink = island.pointee.joints.data! + removeIndex
        let movedJoint = b2Array_Get(world.pointee.joints, movedLink.pointee.jointId)
        B2_ASSERT(movedJoint.pointee.islandIndex == movedIndex)
        movedJoint.pointee.islandIndex = removeIndex
    }

    joint.pointee.islandId = B2_NULL_INDEX
    joint.pointee.islandIndex = B2_NULL_INDEX
    island.pointee.constraintRemoveCount += 1

    b2ValidateIsland(world, islandId)
}

/// Find parent of a node. Use path halving to speed up further queries.
@inline(__always)
private func b2IslandFindParent(_ parents: UnsafeMutablePointer<Int32>, _ node: Int32) -> Int32 {
    var node = node
    // Walk the chain of parents to find the node that is its own parent (the root)
    while parents[node] != node {
        let grandParent = parents[parents[node]]
        parents[node] = grandParent
        node = grandParent
    }

    return node
}

/// Connect the components containing node1 and node2.
/// Uses rank to keep tree balanced. Tracks per-component contact and joint counts.
@inline(__always)
private func b2IslandUnion(
    _ parents: UnsafeMutablePointer<Int32>, _ ranks: UnsafeMutablePointer<Int32>, _ node1: Int32, _ node2: Int32,
    _ contactCounts: UnsafeMutablePointer<Int32>, _ jointCounts: UnsafeMutablePointer<Int32>
) {
    let root1 = b2IslandFindParent(parents, node1)
    let root2 = b2IslandFindParent(parents, node2)
    if root1 != root2 {
        if ranks[root1] < ranks[root2] {
            parents[root1] = root2
            contactCounts[root2] += contactCounts[root1]
            jointCounts[root2] += jointCounts[root1]
        } else if ranks[root1] > ranks[root2] {
            parents[root2] = root1
            contactCounts[root1] += contactCounts[root2]
            jointCounts[root1] += jointCounts[root2]
        } else {
            parents[root2] = root1
            ranks[root1] += 1
            contactCounts[root1] += contactCounts[root2]
            jointCounts[root1] += jointCounts[root2]
        }
    }
}

/// `b2StackAlloc` of `count` `int`s.
@inline(__always)
private func b2StackAllocInts(_ alloc: UnsafeMutablePointer<b2Stack>, _ count: Int32, _ name: StaticString) -> UnsafeMutablePointer<Int32> {
    b2StackAlloc(&alloc.pointee, count * Int32(MemoryLayout<Int32>.size), name)!.bindMemory(to: Int32.self, capacity: Int(count))
}

/// This uses union-find.
/// https://en.wikipedia.org/wiki/Disjoint-set_data_structure
func b2SplitIsland(_ world: UnsafeMutablePointer<b2World>, _ baseId: Int32) {
    var baseIsland: UnsafeMutablePointer<b2Island>? = b2Array_Get(world.pointee.islands, baseId)
    B2_ASSERT(baseIsland!.pointee.constraintRemoveCount > 0)
    B2_ASSERT(baseIsland!.pointee.setIndex == b2_awakeSet)

    b2ValidateIsland(world, baseId)

    // Cache base island fields before b2CreateIsland, which may reallocate
    // world->islands and invalidate the baseIsland pointer.
    let baseBodyCount = baseIsland!.pointee.bodies.count
    let baseBodyIds = baseIsland!.pointee.bodies.data
    let baseBodyCapacity = baseIsland!.pointee.bodies.capacity

    let baseContactCount = baseIsland!.pointee.contacts.count
    let baseContacts = baseIsland!.pointee.contacts.data
    let baseContactCapacity = baseIsland!.pointee.contacts.capacity

    let baseJointCount = baseIsland!.pointee.joints.count
    let baseJoints = baseIsland!.pointee.joints.data
    let baseJointCapacity = baseIsland!.pointee.joints.capacity

    let alloc = b2Address(of: &world.pointee.stack)

    // No lock is needed because I ensure the allocator is not used while this task is active.
    // Allocate contactCounts and jointCounts before ranks so ranks can be freed first (LIFO arena).
    let parents = b2StackAllocInts(alloc, baseBodyCount, "parents")
    let contactCounts = b2StackAllocInts(alloc, baseBodyCount, "contact counts")
    let jointCounts = b2StackAllocInts(alloc, baseBodyCount, "joint counts")
    var ranks: UnsafeMutablePointer<Int32>? = b2StackAllocInts(alloc, baseBodyCount, "ranks")
    var i: Int32 = 0
    while i < baseBodyCount {
        parents[i] = i
        ranks![i] = 0
        contactCounts[i] = 0
        jointCounts[i] = 0
        i += 1
    }

    let bodies = world.pointee.bodies.data!

    // Union over contacts, tracking per-component contact counts
    i = 0
    while i < baseContactCount {
        let bodyIdA = baseContacts![i].bodyIdA
        let bodyIdB = baseContacts![i].bodyIdB
        B2_VALIDATE(0 <= bodyIdA && bodyIdA < world.pointee.bodies.count)
        B2_VALIDATE(0 <= bodyIdB && bodyIdB < world.pointee.bodies.count)
        let bodyA = bodies + bodyIdA
        let bodyB = bodies + bodyIdB
        let islandIndexA = bodyA.pointee.islandIndex
        let islandIndexB = bodyB.pointee.islandIndex

        // Only connect non-static bodies
        if islandIndexA != B2_NULL_INDEX && islandIndexB != B2_NULL_INDEX {
            B2_VALIDATE(0 <= islandIndexA && islandIndexA < baseBodyCount)
            B2_VALIDATE(0 <= islandIndexB && islandIndexB < baseBodyCount)
            b2IslandUnion(parents, ranks!, islandIndexA, islandIndexB, contactCounts, jointCounts)
            let root = b2IslandFindParent(parents, islandIndexA)
            contactCounts[root] += 1
        } else {
            let islandIndex = islandIndexA != B2_NULL_INDEX ? islandIndexA : islandIndexB
            let root = b2IslandFindParent(parents, islandIndex)
            contactCounts[root] += 1
        }
        i += 1
    }

    // Union over joints, tracking per-component joint counts
    i = 0
    while i < baseJointCount {
        let bodyIdA = baseJoints![i].bodyIdA
        let bodyIdB = baseJoints![i].bodyIdB
        B2_VALIDATE(0 <= bodyIdA && bodyIdA < world.pointee.bodies.count)
        B2_VALIDATE(0 <= bodyIdB && bodyIdB < world.pointee.bodies.count)
        let bodyA = bodies + bodyIdA
        let bodyB = bodies + bodyIdB
        let islandIndexA = bodyA.pointee.islandIndex
        let islandIndexB = bodyB.pointee.islandIndex

        // Only connect non-static bodies
        if islandIndexA != B2_NULL_INDEX && islandIndexB != B2_NULL_INDEX {
            B2_VALIDATE(0 <= islandIndexA && islandIndexA < baseBodyCount)
            B2_VALIDATE(0 <= islandIndexB && islandIndexB < baseBodyCount)
            b2IslandUnion(parents, ranks!, islandIndexA, islandIndexB, contactCounts, jointCounts)
            let root = b2IslandFindParent(parents, islandIndexA)
            jointCounts[root] += 1
        } else {
            let islandIndex = islandIndexA != B2_NULL_INDEX ? islandIndexA : islandIndexB
            let root = b2IslandFindParent(parents, islandIndex)
            jointCounts[root] += 1
        }
        i += 1
    }

    // Done with ranks
    b2StackFree(&alloc.pointee, ranks)
    ranks = nil

    // Flatten all parent indices and count connected components.
    var componentCount: Int32 = 0
    i = 0
    while i < baseBodyCount {
        parents[i] = b2IslandFindParent(parents, i)
        if parents[i] == i {
            componentCount += 1
        }
        i += 1
    }

    // Early return — island is still fully connected, no split needed.
    if componentCount == 1 {
        baseIsland!.pointee.constraintRemoveCount = 0
        b2StackFree(&alloc.pointee, jointCounts)
        b2StackFree(&alloc.pointee, contactCounts)
        b2StackFree(&alloc.pointee, parents)
        return
    }

    // Detach body/contact/joint arrays from base island so b2DestroyIsland won't free them
    baseIsland!.pointee.bodies.data = nil
    baseIsland!.pointee.bodies.count = 0
    baseIsland!.pointee.bodies.capacity = 0

    baseIsland!.pointee.contacts.data = nil
    baseIsland!.pointee.contacts.count = 0
    baseIsland!.pointee.contacts.capacity = 0

    baseIsland!.pointee.joints.data = nil
    baseIsland!.pointee.joints.count = 0
    baseIsland!.pointee.joints.capacity = 0

    // Null so code below doesn't accidentally use this.
    baseIsland = nil
    _ = baseIsland

    // Map from body index to new island index. Only set for root bodies.
    let rootMap = b2StackAllocInts(alloc, baseBodyCount, "root map")
    i = 0
    while i < baseBodyCount {
        rootMap[i] = B2_NULL_INDEX
        i += 1
    }

    let componentBodyCounts = b2StackAllocInts(alloc, componentCount, "component body counts")
    let componentContactCounts = b2StackAllocInts(alloc, componentCount, "component contact counts")
    let componentJointCounts = b2StackAllocInts(alloc, componentCount, "component joint counts")
    var islandCount: Int32 = 0

    // Find the root body for each body and create islands as needed.
    // Extract per-component counts from the root nodes' accumulated counts.
    i = 0
    while i < baseBodyCount {
        let rootIndex = parents[i]
        if rootMap[rootIndex] == B2_NULL_INDEX {
            rootMap[rootIndex] = islandCount
            componentBodyCounts[islandCount] = 0
            componentContactCounts[islandCount] = contactCounts[rootIndex]
            componentJointCounts[islandCount] = jointCounts[rootIndex]
            islandCount += 1
        }

        componentBodyCounts[rootMap[rootIndex]] += 1
        i += 1
    }

    B2_ASSERT(islandCount == componentCount)

    // Map from new island index to island id
    let islandIds = b2StackAllocInts(alloc, islandCount, "island ids")

    // Create new islands and reserve body/contact/joint arrays
    i = 0
    while i < islandCount {
        // WARNING: this invalidates baseIsland pointer
        let newIsland = b2CreateIsland(world, b2_awakeSet)
        islandIds[i] = newIsland.pointee.islandId

        // Reserve arrays to avoid wasteful growth and memcpy.
        b2Array_Reserve(&newIsland.pointee.bodies, componentBodyCounts[i])
        b2Array_Reserve(&newIsland.pointee.contacts, componentContactCounts[i])
        b2Array_Reserve(&newIsland.pointee.joints, componentJointCounts[i])
        i += 1
    }

    // Assign bodies to new islands
    i = 0
    while i < baseBodyCount {
        let bodyId = baseBodyIds![i]
        let root = b2IslandFindParent(parents, i)
        let newIslandId = islandIds[rootMap[root]]

        let body = b2Array_Get(world.pointee.bodies, bodyId)
        let newIsland = b2Array_Get(world.pointee.islands, newIslandId)

        body.pointee.islandId = newIslandId
        body.pointee.islandIndex = newIsland.pointee.bodies.count

        // Ensure the array has the correct capacity
        B2_VALIDATE(newIsland.pointee.bodies.count < newIsland.pointee.bodies.capacity)
        b2Array_Push(&newIsland.pointee.bodies, bodyId)
        i += 1
    }

    // Assign contacts to the island of their bodies
    i = 0
    while i < baseContactCount {
        let link = baseContacts! + i
        let contact = b2Array_Get(world.pointee.contacts, link.pointee.contactId)

        // Static bodies don't have an island id.
        let bodyA = b2Array_Get(world.pointee.bodies, link.pointee.bodyIdA)
        let bodyB = b2Array_Get(world.pointee.bodies, link.pointee.bodyIdB)
        let targetIslandId = bodyA.pointee.islandId != B2_NULL_INDEX ? bodyA.pointee.islandId : bodyB.pointee.islandId

        let targetIsland = b2Array_Get(world.pointee.islands, targetIslandId)
        contact.pointee.islandId = targetIslandId
        contact.pointee.islandIndex = targetIsland.pointee.contacts.count

        // Ensure the array has the correct capacity
        B2_VALIDATE(targetIsland.pointee.contacts.count < targetIsland.pointee.contacts.capacity)
        b2Array_Push(&targetIsland.pointee.contacts, link.pointee)
        i += 1
    }

    // Assign joints to the island of their bodies
    i = 0
    while i < baseJointCount {
        let link = baseJoints! + i
        let joint = b2Array_Get(world.pointee.joints, link.pointee.jointId)

        // Static bodies don't have an island id.
        let bodyA = b2Array_Get(world.pointee.bodies, link.pointee.bodyIdA)
        let bodyB = b2Array_Get(world.pointee.bodies, link.pointee.bodyIdB)
        let targetIslandId = bodyA.pointee.islandId != B2_NULL_INDEX ? bodyA.pointee.islandId : bodyB.pointee.islandId

        let targetIsland = b2Array_Get(world.pointee.islands, targetIslandId)
        joint.pointee.islandId = targetIslandId
        joint.pointee.islandIndex = targetIsland.pointee.joints.count

        // Ensure the array has the correct capacity
        B2_VALIDATE(targetIsland.pointee.joints.count < targetIsland.pointee.joints.capacity)
        b2Array_Push(&targetIsland.pointee.joints, link.pointee)
        i += 1
    }

    // Destroy the base island
    b2DestroyIsland(world, baseId)

    // Free the detached arrays manually
    b2Free(UnsafeMutableRawPointer(baseBodyIds), Int(baseBodyCapacity) * MemoryLayout<Int32>.stride)
    b2Free(UnsafeMutableRawPointer(baseContacts), Int(baseContactCapacity) * MemoryLayout<b2ContactLink>.stride)
    b2Free(UnsafeMutableRawPointer(baseJoints), Int(baseJointCapacity) * MemoryLayout<b2JointLink>.stride)

    // Free arena items in LIFO order
    b2StackFree(&alloc.pointee, islandIds)
    b2StackFree(&alloc.pointee, componentJointCounts)
    b2StackFree(&alloc.pointee, componentContactCounts)
    b2StackFree(&alloc.pointee, componentBodyCounts)
    b2StackFree(&alloc.pointee, rootMap)
    b2StackFree(&alloc.pointee, jointCounts)
    b2StackFree(&alloc.pointee, contactCounts)
    b2StackFree(&alloc.pointee, parents)
}

/// Split an island because some contacts and/or joints have been removed.
/// This is called during the constraint solve while islands are not being touched. This uses union find and
/// touches a lot of memory, so it can be slow.
/// Note: contacts/joints connected to static bodies must belong to an island but don't affect island connectivity
/// Note: static bodies are never in an island
/// Note: this task interacts with some allocators without locks under the assumption that no other tasks
/// are interacting with these data structures.
///
/// A task: `context` is the world. Converts to `b2TaskCallbackFcn`. The
/// timer and Tracy zone are left out.
func b2SplitIslandTask(_ context: UnsafeMutableRawPointer?) {
    let world = context!.assumingMemoryBound(to: b2World.self)

    B2_ASSERT(world.pointee.splitIslandId != B2_NULL_INDEX)

    b2SplitIsland(world, world.pointee.splitIslandId)

    world.pointee.splitIslandId = B2_NULL_INDEX
}

func b2ValidateIsland(_ world: UnsafeMutablePointer<b2World>, _ islandId: Int32) {
    if B2_ENABLE_VALIDATION {
        if islandId == B2_NULL_INDEX {
            return
        }

        let island = b2Array_Get(world.pointee.islands, islandId)
        B2_ASSERT(island.pointee.islandId == islandId)
        B2_ASSERT(island.pointee.setIndex != B2_NULL_INDEX)

        do {
            B2_ASSERT(island.pointee.bodies.count > 0)
            B2_ASSERT(island.pointee.bodies.count <= b2GetIdCount(world.pointee.bodyIdPool))

            var i: Int32 = 0
            while i < island.pointee.bodies.count {
                let body = b2Array_Get(world.pointee.bodies, island.pointee.bodies[i])
                B2_ASSERT(body.pointee.islandId == islandId)
                B2_ASSERT(body.pointee.islandIndex == i)
                B2_ASSERT(body.pointee.setIndex == island.pointee.setIndex)
                i += 1
            }
        }

        if island.pointee.contacts.count > 0 {
            B2_ASSERT(island.pointee.contacts.count <= b2GetIdCount(world.pointee.contactIdPool))

            var i: Int32 = 0
            while i < island.pointee.contacts.count {
                let link = island.pointee.contacts.data! + i
                let contact = b2Array_Get(world.pointee.contacts, link.pointee.contactId)
                B2_ASSERT(contact.pointee.setIndex == island.pointee.setIndex)
                B2_ASSERT(contact.pointee.islandId == islandId)
                B2_ASSERT(contact.pointee.islandIndex == i)
                i += 1
            }
        }

        if island.pointee.joints.count > 0 {
            B2_ASSERT(island.pointee.joints.count <= b2GetIdCount(world.pointee.jointIdPool))

            var i: Int32 = 0
            while i < island.pointee.joints.count {
                let link = island.pointee.joints.data! + i
                let joint = b2Array_Get(world.pointee.joints, link.pointee.jointId)
                B2_ASSERT(joint.pointee.setIndex == island.pointee.setIndex)
                B2_ASSERT(joint.pointee.islandId == islandId)
                B2_ASSERT(joint.pointee.islandIndex == i)
                i += 1
            }
        }
    }
}
