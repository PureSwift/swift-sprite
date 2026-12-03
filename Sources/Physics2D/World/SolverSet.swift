//
//  SolverSet.swift
//  Physics2D
//
//  Box2D's solver_set.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

func b2DestroySolverSet(_ world: UnsafeMutablePointer<b2World>, _ setIndex: Int32) {
    let set = b2Array_Get(world.pointee.solverSets, setIndex)
    b2Array_Destroy(&set.pointee.bodySims)
    b2Array_Destroy(&set.pointee.bodyStates)
    b2Array_Destroy(&set.pointee.contactSims)
    b2Array_Destroy(&set.pointee.jointSims)
    b2Array_Destroy(&set.pointee.islandSims)
    b2FreeId(&world.pointee.solverSetIdPool, setIndex)
    set.pointee = b2SolverSet()
    set.pointee.setIndex = B2_NULL_INDEX
}

/// Wake a solver set. Does not merge islands.
/// Contacts can be in several places:
/// 1. non-touching contacts in the disabled set
/// 2. non-touching contacts already in the awake set
/// 3. touching contacts in the sleeping set
/// This handles contact types 1 and 3. Type 2 doesn't need any action.
func b2WakeSolverSet(_ world: UnsafeMutablePointer<b2World>, _ setIndex: Int32) {
    B2_ASSERT(setIndex >= b2_firstSleepingSet)
    let set = b2Array_Get(world.pointee.solverSets, setIndex)
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let disabledSet = b2Array_Get(world.pointee.solverSets, b2_disabledSet)

    let bodies = world.pointee.bodies.data!

    let bodyCount = set.pointee.bodySims.count
    for i in 0 ..< bodyCount {
        let simSrc = set.pointee.bodySims.data! + i

        let body = bodies + simSrc.pointee.bodyId
        B2_ASSERT(body.pointee.setIndex == setIndex)
        body.pointee.setIndex = b2_awakeSet
        body.pointee.localIndex = awakeSet.pointee.bodySims.count

        // Reset sleep timer
        body.pointee.sleepTime = 0.0

        let simDst = b2Array_Emplace(&awakeSet.pointee.bodySims)
        simDst.pointee = simSrc.pointee

        let state = b2Array_Emplace(&awakeSet.pointee.bodyStates)
        state.pointee = b2_identityBodyState
        state.pointee.flags = body.pointee.flags

        // Move non-touching contacts from disabled set to awake set.
        let encodedBodySimIndex = body.pointee.localIndex
        var contactKey = body.pointee.headContactKey
        while contactKey != B2_NULL_INDEX {
            let edgeIndex = contactKey & 1
            let contactId = contactKey >> 1

            let contact = b2Array_Get(world.pointee.contacts, contactId)

            contactKey = contact.pointee.edges[edgeIndex].nextKey

            if contact.pointee.setIndex != b2_disabledSet {
                B2_ASSERT(contact.pointee.setIndex == b2_awakeSet || contact.pointee.setIndex == setIndex)

                // If this contact is awake but not touching I need to fixup the body sim index here.
                if contact.pointee.setIndex == b2_awakeSet {
                    B2_ASSERT(contact.pointee.colorIndex == B2_NULL_INDEX)
                    let awakeContactSim = b2Array_Get(awakeSet.pointee.contactSims, contact.pointee.localIndex)
                    if edgeIndex == 0 {
                        awakeContactSim.pointee.encodedBodySimA = encodedBodySimIndex
                    } else {
                        awakeContactSim.pointee.encodedBodySimB = encodedBodySimIndex
                    }
                }

                continue
            }

            let localIndex = contact.pointee.localIndex
            let contactSim = b2Array_Get(disabledSet.pointee.contactSims, localIndex)

            B2_ASSERT((contact.pointee.flags & b2_contactTouchingFlag) == 0 && contactSim.pointee.manifold.pointCount == 0)

            contact.pointee.setIndex = b2_awakeSet
            contact.pointee.localIndex = awakeSet.pointee.contactSims.count
            let awakeContactSim = b2Array_Emplace(&awakeSet.pointee.contactSims)
            awakeContactSim.pointee = contactSim.pointee

            if edgeIndex == 0 {
                awakeContactSim.pointee.encodedBodySimA = encodedBodySimIndex
            } else {
                awakeContactSim.pointee.encodedBodySimB = encodedBodySimIndex
            }

            let movedLocalIndex = b2Array_RemoveSwap(&disabledSet.pointee.contactSims, localIndex)
            if movedLocalIndex != B2_NULL_INDEX {
                // fix moved element
                let movedContactSim = disabledSet.pointee.contactSims.data! + localIndex
                let movedContact = b2Array_Get(world.pointee.contacts, movedContactSim.pointee.contactId)
                B2_ASSERT(movedContact.pointee.localIndex == movedLocalIndex)
                movedContact.pointee.localIndex = localIndex
            }
        }
    }

    // transfer touching contacts from sleeping set to contact graph
    do {
        let contactCount = set.pointee.contactSims.count
        for i in 0 ..< contactCount {
            let contactSim = set.pointee.contactSims.data! + i
            let contact = b2Array_Get(world.pointee.contacts, contactSim.pointee.contactId)
            B2_ASSERT(contact.pointee.flags & b2_contactTouchingFlag != 0)
            B2_ASSERT(contactSim.pointee.simFlags & b2_simTouchingFlag != 0)
            B2_ASSERT(contactSim.pointee.manifold.pointCount > 0)
            B2_ASSERT(contact.pointee.setIndex == setIndex)
            b2AddContactToGraph(world, contactSim, contact)
            contact.pointee.setIndex = b2_awakeSet
        }
    }

    // transfer joints from sleeping set to awake set
    do {
        let jointCount = set.pointee.jointSims.count
        for i in 0 ..< jointCount {
            let jointSim = set.pointee.jointSims.data! + i
            let joint = b2Array_Get(world.pointee.joints, jointSim.pointee.jointId)
            B2_ASSERT(joint.pointee.setIndex == setIndex)
            b2AddJointToGraph(world, jointSim, joint)
            joint.pointee.setIndex = b2_awakeSet
        }
    }

    // transfer island from sleeping set to awake set
    // Usually a sleeping set has only one island, but it is possible
    // that joints are created between sleeping islands and they
    // are moved to the same sleeping set.
    do {
        let islandCount = set.pointee.islandSims.count
        for i in 0 ..< islandCount {
            let islandSrc = set.pointee.islandSims.data! + i
            let island = b2Array_Get(world.pointee.islands, islandSrc.pointee.islandId)
            island.pointee.setIndex = b2_awakeSet
            island.pointee.localIndex = awakeSet.pointee.islandSims.count
            let islandDst = b2Array_Emplace(&awakeSet.pointee.islandSims)
            islandDst.pointee = islandSrc.pointee
        }
    }

    // destroy the sleeping set
    b2DestroySolverSet(world, setIndex)
}

/// Islands need to have a deterministic order because data is moved to a sleeping set according
/// to island order.
func b2TrySleepIsland(_ world: UnsafeMutablePointer<b2World>, _ islandId: Int32) {
    let island = b2Array_Get(world.pointee.islands, islandId)
    B2_ASSERT(island.pointee.setIndex == b2_awakeSet)

    // Cannot put an island to sleep while it has a pending split and more than one body.
    if island.pointee.constraintRemoveCount > 0 && island.pointee.bodies.count > 1 {
        return
    }

    // island is sleeping
    // - create new sleeping solver set
    // - move island to sleeping solver set
    // - identify non-touching contacts that should move to sleeping solver set or disabled set
    // - remove old island
    // - fix island
    let sleepSetId = b2AllocId(&world.pointee.solverSetIdPool)
    if sleepSetId == world.pointee.solverSets.count {
        var set = b2SolverSet()
        set.setIndex = B2_NULL_INDEX
        b2Array_Push(&world.pointee.solverSets, set)
    }

    let sleepSet = b2Array_Get(world.pointee.solverSets, sleepSetId)
    sleepSet.pointee = b2SolverSet()

    // grab awake set after creating the sleep set because the solver set array may have been resized
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    B2_ASSERT(0 <= island.pointee.localIndex && island.pointee.localIndex < awakeSet.pointee.islandSims.count)

    sleepSet.pointee.setIndex = sleepSetId
    b2Array_CreateN(&sleepSet.pointee.bodySims, island.pointee.bodies.count)
    b2Array_CreateN(&sleepSet.pointee.contactSims, island.pointee.contacts.count)
    b2Array_CreateN(&sleepSet.pointee.jointSims, island.pointee.joints.count)

    // move awake bodies to sleeping set
    // this shuffles around bodies in the awake set
    do {
        let disabledSet = b2Array_Get(world.pointee.solverSets, b2_disabledSet)
        var i: Int32 = 0
        while i < island.pointee.bodies.count {
            defer { i += 1 }
            let bodyId = island.pointee.bodies[i]
            let body = b2Array_Get(world.pointee.bodies, bodyId)
            B2_ASSERT(body.pointee.setIndex == b2_awakeSet)
            B2_ASSERT(body.pointee.islandId == islandId)
            B2_ASSERT(body.pointee.islandIndex == i)

            body.pointee.flags &= ~b2_bodyTransientFlags

            // Update the body move event to indicate this body fell asleep
            // It could happen the body is forced asleep before it ever moves.
            if body.pointee.bodyMoveIndex != B2_NULL_INDEX {
                let moveEvent = b2Array_Get(world.pointee.bodyMoveEvents, body.pointee.bodyMoveIndex)
                B2_ASSERT(moveEvent.pointee.bodyId.index1 - 1 == bodyId)
                B2_ASSERT(moveEvent.pointee.bodyId.generation == body.pointee.generation)
                moveEvent.pointee.fellAsleep = true
                body.pointee.bodyMoveIndex = B2_NULL_INDEX
            }

            let awakeBodyIndex = body.pointee.localIndex
            let awakeSim = b2Array_Get(awakeSet.pointee.bodySims, awakeBodyIndex)
            awakeSim.pointee.flags &= ~b2_bodyTransientFlags

            // move body sim to sleep set
            let sleepBodyIndex = sleepSet.pointee.bodySims.count
            let sleepBodySim = b2Array_Emplace(&sleepSet.pointee.bodySims)
            sleepBodySim.pointee = awakeSim.pointee

            let movedBody = b2RemoveBodySim(world, awakeSet, awakeBodyIndex)
            if let movedBody, movedBody.pointee.islandId != islandId {
                // Update the contact sims for the moved body.
                b2RefreshBodyContactIndices(world, movedBody)
            }

            // Destroy state, no need to clone.
            _ = b2Array_RemoveSwap(&awakeSet.pointee.bodyStates, awakeBodyIndex)

            body.pointee.setIndex = sleepSetId
            body.pointee.localIndex = sleepBodyIndex

            // Move non-touching contacts to the disabled set.
            // Non-touching contacts may exist between sleeping islands and there is no clear ownership.
            var contactKey = body.pointee.headContactKey
            while contactKey != B2_NULL_INDEX {
                let contactId = contactKey >> 1
                let edgeIndex = contactKey & 1

                let contact = b2Array_Get(world.pointee.contacts, contactId)

                B2_ASSERT(contact.pointee.setIndex == b2_awakeSet)

                contactKey = contact.pointee.edges[edgeIndex].nextKey

                if contact.pointee.colorIndex != B2_NULL_INDEX {
                    // contact is touching and will be moved separately
                    B2_ASSERT((contact.pointee.flags & b2_contactTouchingFlag) != 0)
                    continue
                }

                let localIndex = contact.pointee.localIndex
                let contactSim = b2Array_Get(awakeSet.pointee.contactSims, localIndex)

                if edgeIndex == 0 {
                    contactSim.pointee.encodedBodySimA = B2_NULL_INDEX
                } else {
                    contactSim.pointee.encodedBodySimB = B2_NULL_INDEX
                }

                // the other body may still be awake, it still may go to sleep and then it will be responsible
                // for moving this contact to the disabled set.
                let otherEdgeIndex = edgeIndex ^ 1
                let otherBodyId = contact.pointee.edges[otherEdgeIndex].bodyId
                let otherBody = b2Array_Get(world.pointee.bodies, otherBodyId)
                if otherBody.pointee.setIndex == b2_awakeSet {
                    continue
                }

                B2_ASSERT(contactSim.pointee.manifold.pointCount == 0)
                B2_ASSERT((contact.pointee.flags & b2_contactTouchingFlag) == 0)

                // move the non-touching contact to the disabled set
                contact.pointee.setIndex = b2_disabledSet
                contact.pointee.localIndex = disabledSet.pointee.contactSims.count
                let disabledContactSim = b2Array_Emplace(&disabledSet.pointee.contactSims)
                disabledContactSim.pointee = contactSim.pointee

                let movedLocalIndex = b2Array_RemoveSwap(&awakeSet.pointee.contactSims, localIndex)
                if movedLocalIndex != B2_NULL_INDEX {
                    // fix moved element
                    let movedContactSim = awakeSet.pointee.contactSims.data! + localIndex
                    let movedContact = b2Array_Get(world.pointee.contacts, movedContactSim.pointee.contactId)
                    B2_ASSERT(movedContact.pointee.localIndex == movedLocalIndex)
                    movedContact.pointee.localIndex = localIndex
                }
            }
        }
    }

    let colors = b2Address(of: &world.pointee.constraintGraph.colors).base

    // move touching contacts
    // this shuffles contacts in the awake set
    do {
        var i: Int32 = 0
        while i < island.pointee.contacts.count {
            defer { i += 1 }
            let link = island.pointee.contacts.data! + i
            let contact = b2Array_Get(world.pointee.contacts, link.pointee.contactId)
            B2_ASSERT(contact.pointee.setIndex == b2_awakeSet)
            B2_ASSERT(contact.pointee.islandId == islandId)
            let colorIndex = contact.pointee.colorIndex
            B2_ASSERT(0 <= colorIndex && colorIndex < B2_GRAPH_COLOR_COUNT)

            let color = colors + colorIndex

            // Remove bodies from graph coloring associated with this constraint
            if colorIndex != B2_OVERFLOW_INDEX {
                // might clear a bit for a static body, but this has no effect
                b2ClearBit(&color.pointee.bodySet, contact.pointee.edges[0].bodyId)
                b2ClearBit(&color.pointee.bodySet, contact.pointee.edges[1].bodyId)
            }

            let localIndex = contact.pointee.localIndex
            let awakeContactSim = b2Array_Get(color.pointee.contactSims, localIndex)

            let sleepContactIndex = sleepSet.pointee.contactSims.count
            let sleepContactSim = b2Array_Emplace(&sleepSet.pointee.contactSims)
            sleepContactSim.pointee = awakeContactSim.pointee

            sleepContactSim.pointee.encodedBodySimA = b2SleepBodySimIndex(sleepContactSim.pointee.encodedBodySimA)
            sleepContactSim.pointee.encodedBodySimB = b2SleepBodySimIndex(sleepContactSim.pointee.encodedBodySimB)

            let movedLocalIndex = b2Array_RemoveSwap(&color.pointee.contactSims, localIndex)
            if movedLocalIndex != B2_NULL_INDEX {
                // fix moved element
                let movedContactSim = color.pointee.contactSims.data! + localIndex
                let movedContact = b2Array_Get(world.pointee.contacts, movedContactSim.pointee.contactId)
                B2_ASSERT(movedContact.pointee.localIndex == movedLocalIndex)
                movedContact.pointee.localIndex = localIndex
            }

            contact.pointee.setIndex = sleepSetId
            contact.pointee.colorIndex = B2_NULL_INDEX
            contact.pointee.localIndex = sleepContactIndex
        }
    }

    // move joints
    // this shuffles joints in the awake set
    do {
        var i: Int32 = 0
        while i < island.pointee.joints.count {
            defer { i += 1 }
            let link = island.pointee.joints.data! + i
            let joint = b2Array_Get(world.pointee.joints, link.pointee.jointId)
            B2_ASSERT(joint.pointee.setIndex == b2_awakeSet)
            B2_ASSERT(joint.pointee.islandId == islandId)
            let colorIndex = joint.pointee.colorIndex
            let localIndex = joint.pointee.localIndex

            B2_ASSERT(0 <= colorIndex && colorIndex < B2_GRAPH_COLOR_COUNT)

            let color = colors + colorIndex

            let awakeJointSim = b2Array_Get(color.pointee.jointSims, localIndex)

            if colorIndex != B2_OVERFLOW_INDEX {
                // might clear a bit for a static body, but this has no effect
                b2ClearBit(&color.pointee.bodySet, joint.pointee.edges[0].bodyId)
                b2ClearBit(&color.pointee.bodySet, joint.pointee.edges[1].bodyId)
            }

            let sleepJointIndex = sleepSet.pointee.jointSims.count
            let sleepJointSim = b2Array_Emplace(&sleepSet.pointee.jointSims)
            sleepJointSim.pointee = awakeJointSim.pointee

            let movedIndex = b2Array_RemoveSwap(&color.pointee.jointSims, localIndex)
            if movedIndex != B2_NULL_INDEX {
                // fix moved element
                let movedJointSim = color.pointee.jointSims.data! + localIndex
                let movedId = movedJointSim.pointee.jointId
                let movedJoint = b2Array_Get(world.pointee.joints, movedId)
                B2_ASSERT(movedJoint.pointee.localIndex == movedIndex)
                movedJoint.pointee.localIndex = localIndex
            }

            joint.pointee.setIndex = sleepSetId
            joint.pointee.colorIndex = B2_NULL_INDEX
            joint.pointee.localIndex = sleepJointIndex
        }
    }

    // move island struct
    do {
        B2_ASSERT(island.pointee.setIndex == b2_awakeSet)

        let islandIndex = island.pointee.localIndex
        let sleepIsland = b2Array_Emplace(&sleepSet.pointee.islandSims)
        sleepIsland.pointee.islandId = islandId

        let movedIslandIndex = b2Array_RemoveSwap(&awakeSet.pointee.islandSims, islandIndex)
        if movedIslandIndex != B2_NULL_INDEX {
            // fix index on moved element
            let movedIslandSim = awakeSet.pointee.islandSims.data! + islandIndex
            let movedIslandId = movedIslandSim.pointee.islandId
            let movedIsland = b2Array_Get(world.pointee.islands, movedIslandId)
            B2_ASSERT(movedIsland.pointee.localIndex == movedIslandIndex)
            movedIsland.pointee.localIndex = islandIndex
        }

        island.pointee.setIndex = sleepSetId
        island.pointee.localIndex = 0
    }

    if world.pointee.splitIslandId == islandId {
        world.pointee.splitIslandId = B2_NULL_INDEX
    }

    b2ValidateSolverSets(world)
}

/// Merge set 2 into set 1 then destroy set 2.
/// Warning: any pointers into these sets will be orphaned.
/// This is called when joints are created between sets. I want to allow the sets
/// to continue sleeping if both are asleep. Otherwise one set is waked.
/// Islands will get merge when the set is waked.
func b2MergeSolverSets(_ world: UnsafeMutablePointer<b2World>, _ setIndex1: Int32, _ setIndex2: Int32) {
    var setId1 = setIndex1
    var setId2 = setIndex2
    B2_ASSERT(setId1 >= b2_firstSleepingSet)
    B2_ASSERT(setId2 >= b2_firstSleepingSet)
    var set1 = b2Array_Get(world.pointee.solverSets, setId1)
    var set2 = b2Array_Get(world.pointee.solverSets, setId2)

    // Move the fewest number of bodies
    if set1.pointee.bodySims.count < set2.pointee.bodySims.count {
        let tempSet = set1
        set1 = set2
        set2 = tempSet

        let tempId = setId1
        setId1 = setId2
        setId2 = tempId
    }

    // transfer bodies
    do {
        let bodies = world.pointee.bodies.data!
        let bodyCount = set2.pointee.bodySims.count
        for i in 0 ..< bodyCount {
            let simSrc = set2.pointee.bodySims.data! + i

            let body = bodies + simSrc.pointee.bodyId
            B2_ASSERT(body.pointee.setIndex == setId2)
            body.pointee.setIndex = setId1
            body.pointee.localIndex = set1.pointee.bodySims.count

            let simDst = b2Array_Emplace(&set1.pointee.bodySims)
            simDst.pointee = simSrc.pointee
        }
    }

    // transfer contacts
    do {
        let contactCount = set2.pointee.contactSims.count
        for i in 0 ..< contactCount {
            let contactSrc = set2.pointee.contactSims.data! + i

            let contact = b2Array_Get(world.pointee.contacts, contactSrc.pointee.contactId)
            B2_ASSERT(contact.pointee.setIndex == setId2)
            contact.pointee.setIndex = setId1
            contact.pointee.localIndex = set1.pointee.contactSims.count

            let contactDst = b2Array_Emplace(&set1.pointee.contactSims)
            contactDst.pointee = contactSrc.pointee
        }
    }

    // transfer joints
    do {
        let jointCount = set2.pointee.jointSims.count
        for i in 0 ..< jointCount {
            let jointSrc = set2.pointee.jointSims.data! + i

            let joint = b2Array_Get(world.pointee.joints, jointSrc.pointee.jointId)
            B2_ASSERT(joint.pointee.setIndex == setId2)
            joint.pointee.setIndex = setId1
            joint.pointee.localIndex = set1.pointee.jointSims.count

            let jointDst = b2Array_Emplace(&set1.pointee.jointSims)
            jointDst.pointee = jointSrc.pointee
        }
    }

    // transfer islands
    do {
        let islandCount = set2.pointee.islandSims.count
        for i in 0 ..< islandCount {
            let islandSrc = set2.pointee.islandSims.data! + i
            let islandId = islandSrc.pointee.islandId

            let island = b2Array_Get(world.pointee.islands, islandId)
            island.pointee.setIndex = setId1
            island.pointee.localIndex = set1.pointee.islandSims.count

            let islandDst = b2Array_Emplace(&set1.pointee.islandSims)
            islandDst.pointee = islandSrc.pointee
        }
    }

    // destroy the merged set
    b2DestroySolverSet(world, setId2)

    b2ValidateSolverSets(world)
}

/// Remove a body from a solver set and return the body swapped into the slot.
/// The body moved into `localIndex`, or nil if none moved, as C's NULL.
func b2RemoveBodySim(_ world: UnsafeMutablePointer<b2World>, _ set: UnsafeMutablePointer<b2SolverSet>, _ localIndex: Int32) -> UnsafeMutablePointer<b2Body>? {
    let bodySims = b2Address(of: &set.pointee.bodySims)
    B2_ASSERT(0 <= localIndex && localIndex < bodySims.pointee.count)
    let lastIndex = bodySims.pointee.count - 1
    bodySims.pointee.count -= 1

    if localIndex == lastIndex {
        return nil
    }

    bodySims.pointee.data![localIndex] = bodySims.pointee.data![lastIndex]
    let movedBody = b2Array_Get(world.pointee.bodies, bodySims.pointee.data![localIndex].bodyId)
    B2_ASSERT(movedBody.pointee.localIndex == lastIndex)
    movedBody.pointee.localIndex = localIndex

    return movedBody
}

func b2TransferBody(
    _ world: UnsafeMutablePointer<b2World>, _ targetSet: UnsafeMutablePointer<b2SolverSet>, _ sourceSet: UnsafeMutablePointer<b2SolverSet>,
    _ body: UnsafeMutablePointer<b2Body>
) {
    B2_ASSERT(body.pointee.headContactKey == B2_NULL_INDEX)

    if targetSet == sourceSet {
        return
    }

    // The use cases for transfer body (set body type, disable, etc) destroy all the contacts
    // first. Double check here because this function wouldn't work correctly otherwise.
    B2_ASSERT(body.pointee.headContactKey == B2_NULL_INDEX)

    let sourceIndex = body.pointee.localIndex
    let sourceSim = b2Array_Get(sourceSet.pointee.bodySims, sourceIndex)

    let targetIndex = targetSet.pointee.bodySims.count
    let targetSim = b2Array_Emplace(&targetSet.pointee.bodySims)
    targetSim.pointee = sourceSim.pointee

    // Clear transient body flags
    body.pointee.flags &= ~b2_bodyTransientFlags
    targetSim.pointee.flags &= ~(b2_isFast | b2_bodyTransientFlags)

    // Remove body sim from solver set that owns it
    let movedBody = b2RemoveBodySim(world, sourceSet, sourceIndex)
    if let movedBody {
        // Fixup the moved body's contact sims.
        b2RefreshBodyContactIndices(world, movedBody)
    }

    if sourceSet.pointee.setIndex == b2_awakeSet {
        _ = b2Array_RemoveSwap(&sourceSet.pointee.bodyStates, sourceIndex)
    } else if targetSet.pointee.setIndex == b2_awakeSet {
        let state = b2Array_Emplace(&targetSet.pointee.bodyStates)
        state.pointee = b2_identityBodyState
        state.pointee.flags = body.pointee.flags
    }

    body.pointee.setIndex = targetSet.pointee.setIndex
    body.pointee.localIndex = targetIndex
}

func b2TransferJoint(
    _ world: UnsafeMutablePointer<b2World>, _ targetSet: UnsafeMutablePointer<b2SolverSet>, _ sourceSet: UnsafeMutablePointer<b2SolverSet>,
    _ joint: UnsafeMutablePointer<b2Joint>
) {
    if targetSet == sourceSet {
        return
    }

    let localIndex = joint.pointee.localIndex
    let colorIndex = joint.pointee.colorIndex

    // Retrieve source.
    let sourceSim: UnsafeMutablePointer<b2JointSim>
    if sourceSet.pointee.setIndex == b2_awakeSet {
        B2_ASSERT(0 <= colorIndex && colorIndex < B2_GRAPH_COLOR_COUNT)
        let color = b2Address(of: &world.pointee.constraintGraph.colors).base + colorIndex

        sourceSim = b2Array_Get(color.pointee.jointSims, localIndex)
    } else {
        B2_ASSERT(colorIndex == B2_NULL_INDEX)
        sourceSim = b2Array_Get(sourceSet.pointee.jointSims, localIndex)
    }

    // Create target and copy. Fix joint.
    if targetSet.pointee.setIndex == b2_awakeSet {
        b2AddJointToGraph(world, sourceSim, joint)
        joint.pointee.setIndex = b2_awakeSet
    } else {
        joint.pointee.setIndex = targetSet.pointee.setIndex
        joint.pointee.localIndex = targetSet.pointee.jointSims.count
        joint.pointee.colorIndex = B2_NULL_INDEX

        let targetSim = b2Array_Emplace(&targetSet.pointee.jointSims)
        targetSim.pointee = sourceSim.pointee
    }

    // Destroy source.
    if sourceSet.pointee.setIndex == b2_awakeSet {
        b2RemoveJointFromGraph(world, joint.pointee.edges[0].bodyId, joint.pointee.edges[1].bodyId, colorIndex, localIndex)
    } else {
        let movedIndex = b2Array_RemoveSwap(&sourceSet.pointee.jointSims, localIndex)
        if movedIndex != B2_NULL_INDEX {
            // fix swapped element
            let movedJointSim = sourceSet.pointee.jointSims.data! + localIndex
            let movedId = movedJointSim.pointee.jointId
            let movedJoint = b2Array_Get(world.pointee.joints, movedId)
            movedJoint.pointee.localIndex = localIndex
        }
    }
}
