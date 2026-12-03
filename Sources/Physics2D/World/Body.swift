//
//  Body.swift
//  Physics2D
//
//  Box2D's body.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Recording (`B2_REC*`) is left out, as everywhere in the port.
//

/// C's `strncpy( dst, src, B2_NAME_LENGTH ); dst[B2_NAME_LENGTH] = 0;` into
/// a body's name, or `memset` to zero when `src` is NULL.
@inline(__always)
private func b2CopyName(_ name: inout FixedArray11<CChar>, _ src: UnsafePointer<CChar>?) {
    guard let src else {
        name = FixedArray11(repeating: 0)
        return
    }

    // strncpy copies up to the terminator, then pads with zeros
    var ended = false
    for i in 0 ..< Int(B2_NAME_LENGTH) {
        if ended {
            name[i] = 0
        } else {
            let c = src[i]
            name[i] = c
            if c == 0 {
                ended = true
            }
        }
    }
    name[Int(B2_NAME_LENGTH)] = 0
}

private func b2LimitVelocity(_ state: UnsafeMutablePointer<b2BodyState>, _ maxLinearSpeed: Float) {
    let v2 = b2LengthSquared(state.pointee.linearVelocity)
    if v2 > maxLinearSpeed * maxLinearSpeed {
        state.pointee.linearVelocity = b2MulSV(maxLinearSpeed / v2.squareRoot(), state.pointee.linearVelocity)
    }
}

/// Refresh the body sim index on associated contact sims.
func b2RefreshBodyContactIndices(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) {
    let encodedIndex = b2EncodeBodySimIndex(body)

    var contactKey = body.pointee.headContactKey
    while contactKey != B2_NULL_INDEX {
        let contactId = contactKey >> 1
        let edgeIndex = contactKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)
        let contactSim = b2GetContactSim(world, contact)

        if edgeIndex == 0 {
            contactSim.pointee.encodedBodySimA = encodedIndex
        } else {
            contactSim.pointee.encodedBodySimB = encodedIndex
        }

        contactKey = contact.pointee.edges[edgeIndex].nextKey
    }
}

/// Get a validated body from a world using an id.
func b2GetBodyFullId(_ world: UnsafeMutablePointer<b2World>, _ bodyId: b2BodyId) -> UnsafeMutablePointer<b2Body> {
    B2_ASSERT(b2Body_IsValid(bodyId))

    // id index starts at one so that zero can represent null
    return b2Array_Get(world.pointee.bodies, bodyId.index1 - 1)
}

func b2GetBodyTransformQuick(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) -> b2WorldTransform {
    let set = b2Array_Get(world.pointee.solverSets, body.pointee.setIndex)
    let bodySim = b2Array_Get(set.pointee.bodySims, body.pointee.localIndex)
    return bodySim.pointee.transform
}

func b2GetBodyTransform(_ world: UnsafeMutablePointer<b2World>, _ bodyId: Int32) -> b2WorldTransform {
    let body = b2Array_Get(world.pointee.bodies, bodyId)
    return b2GetBodyTransformQuick(world, body)
}

/// Create a b2BodyId from a raw id.
func b2MakeBodyId(_ world: UnsafeMutablePointer<b2World>, _ bodyId: Int32) -> b2BodyId {
    let body = b2Array_Get(world.pointee.bodies, bodyId)
    return b2BodyId(index1: bodyId + 1, world0: world.pointee.worldId, generation: body.pointee.generation)
}

/// Sync the body flags when something external changes them,
/// such as the user changing the motion locks.
func b2SyncBodyFlags(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) {
    let bodySim = b2GetBodySim(world, body)

    // Preserve the sim only flags: fast for contact recycling, time of impact for debug draw.
    bodySim.pointee.flags = (bodySim.pointee.flags & (b2_isFast | b2_hadTimeOfImpact)) | (body.pointee.flags & ~b2_bodyTransientFlags)

    if let bodyState = b2GetBodyState(world, body) {
        bodyState.pointee.flags = body.pointee.flags & ~b2_bodyTransientFlags
    }
}

private func b2CreateIslandForBody(_ world: UnsafeMutablePointer<b2World>, _ setIndex: Int32, _ body: UnsafeMutablePointer<b2Body>) {
    B2_ASSERT(body.pointee.islandId == B2_NULL_INDEX)
    B2_ASSERT(setIndex != b2_disabledSet)

    let island = b2CreateIsland(world, setIndex)
    b2Array_Push(&island.pointee.bodies, body.pointee.id)
    body.pointee.islandId = island.pointee.islandId
    body.pointee.islandIndex = 0

    b2ValidateIsland(world, island.pointee.islandId)
}

private func b2RemoveBodyFromIsland(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) {
    if body.pointee.islandId == B2_NULL_INDEX {
        B2_ASSERT(body.pointee.islandIndex == B2_NULL_INDEX)
        return
    }

    let islandId = body.pointee.islandId
    let island = b2Array_Get(world.pointee.islands, islandId)
    do {
        let localIndex = body.pointee.islandIndex
        let movedBodyId = island.pointee.bodies[island.pointee.bodies.count - 1]
        island.pointee.bodies[localIndex] = movedBodyId
        B2_VALIDATE(world.pointee.bodies[movedBodyId].islandIndex == island.pointee.bodies.count - 1)
        world.pointee.bodies[movedBodyId].islandIndex = localIndex
        island.pointee.bodies.count -= 1
    }

    if island.pointee.bodies.count == 0 {
        // Destroy empty island
        B2_ASSERT(island.pointee.contacts.count == 0)
        B2_ASSERT(island.pointee.joints.count == 0)

        // Free the island
        b2DestroyIsland(world, island.pointee.islandId)
    } else {
        b2ValidateIsland(world, islandId)
    }

    body.pointee.islandId = B2_NULL_INDEX
    body.pointee.islandIndex = B2_NULL_INDEX
}

private func b2DestroyBodyContacts(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) {
    // Destroy the attached contacts
    var edgeKey = body.pointee.headContactKey
    while edgeKey != B2_NULL_INDEX {
        let contactId = edgeKey >> 1
        let edgeIndex = edgeKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)
        edgeKey = contact.pointee.edges[edgeIndex].nextKey
        b2DestroyContact(world, contact)
    }

    b2ValidateSolverSets(world)
}

public func b2CreateBody(_ worldId: b2WorldId, _ def: b2BodyDef) -> b2BodyId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidPos(def.position)) else { return b2_nullBodyId }
    guard B2_CHECK_INPUT(b2IsValidRot(def.rotation)) else { return b2_nullBodyId }
    guard B2_CHECK_INPUT(b2IsValidVec2(def.linearVelocity)) else { return b2_nullBodyId }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.angularVelocity)) else { return b2_nullBodyId }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.linearDamping) && def.linearDamping >= 0.0) else { return b2_nullBodyId }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.angularDamping) && def.angularDamping >= 0.0) else { return b2_nullBodyId }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.sleepThreshold) && def.sleepThreshold >= 0.0) else { return b2_nullBodyId }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.safetyFactor) && def.safetyFactor >= 0.0) else { return b2_nullBodyId }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.gravityScale)) else { return b2_nullBodyId }

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2_nullBodyId
    }

    let isAwake = (def.isAwake || def.enableSleep == false) && def.isEnabled

    // determine the solver set
    let setId: Int32
    if def.isEnabled == false {
        // any body type can be disabled
        setId = b2_disabledSet
    } else if def.type == b2_staticBody {
        setId = b2_staticSet
    } else if isAwake == true {
        setId = b2_awakeSet
    } else {
        // new set for a sleeping body in its own island
        setId = b2AllocId(&world.pointee.solverSetIdPool)
        if setId == world.pointee.solverSets.count {
            // Create a zero initialized solver set. All sub-arrays are also zero initialized.
            b2Array_Push(&world.pointee.solverSets, b2SolverSet())
        } else {
            B2_ASSERT(world.pointee.solverSets[setId].setIndex == B2_NULL_INDEX)
        }

        world.pointee.solverSets[setId].setIndex = setId
    }

    B2_ASSERT(0 <= setId && setId < world.pointee.solverSets.count)

    let bodyId = b2AllocId(&world.pointee.bodyIdPool)

    var lockFlags: UInt32 = 0
    lockFlags |= def.motionLocks.linearX ? b2_lockLinearX : 0
    lockFlags |= def.motionLocks.linearY ? b2_lockLinearY : 0
    lockFlags |= def.motionLocks.angularZ ? b2_lockAngularZ : 0

    let set = b2Array_Get(world.pointee.solverSets, setId)
    let bodySim = b2Array_Emplace(&set.pointee.bodySims)
    bodySim.initialize(to: b2BodySim())
    bodySim.pointee.transform.p = def.position
    bodySim.pointee.transform.q = def.rotation
    bodySim.pointee.center = def.position
    bodySim.pointee.rotation0 = bodySim.pointee.transform.q
    bodySim.pointee.center0 = bodySim.pointee.center
    bodySim.pointee.minExtent = B2_HUGE
    bodySim.pointee.maxExtent = 0.0
    bodySim.pointee.linearDamping = def.linearDamping
    bodySim.pointee.angularDamping = def.angularDamping
    bodySim.pointee.gravityScale = def.gravityScale
    bodySim.pointee.bodyId = bodyId
    bodySim.pointee.flags = lockFlags
    bodySim.pointee.flags |= def.isBullet ? b2_isBullet : 0
    bodySim.pointee.flags |= def.allowFastRotation ? b2_allowFastRotation : 0
    bodySim.pointee.flags |= def.type == b2_dynamicBody ? b2_dynamicFlag : 0
    bodySim.pointee.flags |= def.enableSleep ? b2_enableSleep : 0
    bodySim.pointee.flags |= def.enableContactRecycling ? b2_bodyEnableContactRecycling : 0

    if setId == b2_awakeSet {
        let bodyState = b2Array_Emplace(&set.pointee.bodyStates)
        B2_ASSERT((UInt(bitPattern: bodyState) & 0x1F) == 0)

        bodyState.initialize(to: b2BodyState())
        bodyState.pointee.linearVelocity = def.linearVelocity
        bodyState.pointee.angularVelocity = def.angularVelocity
        bodyState.pointee.deltaRotation = b2Rot_identity
        bodyState.pointee.flags = bodySim.pointee.flags
    }

    if bodyId == world.pointee.bodies.count {
        b2Array_Push(&world.pointee.bodies, b2Body())
    } else {
        B2_ASSERT(world.pointee.bodies[bodyId].id == B2_NULL_INDEX)
    }

    let body = b2Array_Get(world.pointee.bodies, bodyId)

    b2CopyName(&body.pointee.name, def.name)

    body.pointee.userData = def.userData
    body.pointee.setIndex = setId
    body.pointee.localIndex = set.pointee.bodySims.count - 1
    body.pointee.generation &+= 1
    body.pointee.headShapeId = B2_NULL_INDEX
    body.pointee.shapeCount = 0
    body.pointee.headChainId = B2_NULL_INDEX
    body.pointee.headContactKey = B2_NULL_INDEX
    body.pointee.contactCount = 0
    body.pointee.headJointKey = B2_NULL_INDEX
    body.pointee.jointCount = 0
    body.pointee.islandId = B2_NULL_INDEX
    body.pointee.islandIndex = B2_NULL_INDEX
    body.pointee.bodyMoveIndex = B2_NULL_INDEX
    body.pointee.id = bodyId
    body.pointee.mass = 0.0
    body.pointee.inertia = 0.0
    body.pointee.sleepThreshold = def.sleepThreshold
    body.pointee.sleepTime = 0.0
    body.pointee.safetyFactor = def.safetyFactor
    body.pointee.type = def.type
    body.pointee.flags = bodySim.pointee.flags

    // dynamic and kinematic bodies that are enabled need a island
    if setId >= b2_awakeSet {
        b2CreateIslandForBody(world, setId, body)
    }

    b2ValidateSolverSets(world)

    let id = b2BodyId(index1: bodyId + 1, world0: world.pointee.worldId, generation: body.pointee.generation)

    return id
}

/// Careful calling this because it can invalidate body, state, joint, and contact pointers.
@discardableResult
func b2WakeBody(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) -> Bool {
    if body.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeSolverSet(world, body.pointee.setIndex)
        b2ValidateSolverSets(world)
        return true
    }

    return false
}

public func b2DestroyBody(_ bodyId: b2BodyId) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)

    // Destroy the attached joints
    var edgeKey = body.pointee.headJointKey
    while edgeKey != B2_NULL_INDEX {
        let jointId = edgeKey >> 1
        let edgeIndex = edgeKey & 1

        let joint = b2Array_Get(world.pointee.joints, jointId)
        edgeKey = joint.pointee.edges[edgeIndex].nextKey

        // Careful because this modifies the list being traversed
        b2DestroyJointInternal(world, joint)
    }

    // Destroy all contacts attached to this body.
    b2DestroyBodyContacts(world, body)

    // Destroy the attached shapes and their broad-phase proxies.
    var shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let shape = b2Array_Get(world.pointee.shapes, shapeId)

        if shape.pointee.sensorIndex != B2_NULL_INDEX {
            b2DestroySensor(world, shape)
        }

        b2DestroyShapeProxy(shape, &world.pointee.broadPhase)

        // Return shape to free list.
        b2FreeId(&world.pointee.shapeIdPool, shapeId)
        shape.pointee.id = B2_NULL_INDEX

        shapeId = shape.pointee.nextShapeId
    }

    // Destroy the attached chains. The associated shapes have already been destroyed above.
    var chainId = body.pointee.headChainId
    while chainId != B2_NULL_INDEX {
        let chain = b2Array_Get(world.pointee.chainShapes, chainId)

        b2FreeChainData(chain)

        // Return chain to free list.
        b2FreeId(&world.pointee.chainIdPool, chainId)
        chain.pointee.id = B2_NULL_INDEX

        chainId = chain.pointee.nextChainId
    }

    b2RemoveBodyFromIsland(world, body)

    // Remove body sim from solver set that owns it
    let set = b2Array_Get(world.pointee.solverSets, body.pointee.setIndex)
    if let movedBody = b2RemoveBodySim(world, set, body.pointee.localIndex) {
        b2RefreshBodyContactIndices(world, movedBody)
    }

    // Remove body state from awake set
    if body.pointee.setIndex == b2_awakeSet {
        _ = b2Array_RemoveSwap(&set.pointee.bodyStates, body.pointee.localIndex)
    } else if set.pointee.setIndex >= b2_firstSleepingSet && set.pointee.bodySims.count == 0 {
        // Remove solver set if it is empty
        b2DestroySolverSet(world, set.pointee.setIndex)
    }

    // Free body and id (preserve body generation)
    b2FreeId(&world.pointee.bodyIdPool, body.pointee.id)

    body.pointee.setIndex = B2_NULL_INDEX
    body.pointee.localIndex = B2_NULL_INDEX
    body.pointee.id = B2_NULL_INDEX

    b2ValidateSolverSets(world)
}

public func b2Body_GetContactCapacity(_ bodyId: b2BodyId) -> Int32 {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return 0
    }

    let body = b2GetBodyFullId(world, bodyId)

    // Conservative and fast
    return body.pointee.contactCount
}

public func b2Body_GetContactData(_ bodyId: b2BodyId, _ contactData: UnsafeMutablePointer<b2ContactData>, _ capacity: Int32) -> Int32 {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return 0
    }

    let body = b2GetBodyFullId(world, bodyId)

    var contactKey = body.pointee.headContactKey
    var index: Int32 = 0
    while contactKey != B2_NULL_INDEX && index < capacity {
        let contactId = contactKey >> 1
        let edgeIndex = contactKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)

        // Is contact touching?
        if (contact.pointee.flags & b2_contactTouchingFlag) != 0 {
            let shapeA = b2Array_Get(world.pointee.shapes, contact.pointee.shapeIdA)
            let shapeB = b2Array_Get(world.pointee.shapes, contact.pointee.shapeIdB)

            contactData[index].contactId = b2ContactId(
                index1: contact.pointee.contactId + 1, world0: bodyId.world0, padding: 0, generation: contact.pointee.generation
            )
            contactData[index].shapeIdA = b2ShapeId(index1: shapeA.pointee.id + 1, world0: bodyId.world0, generation: shapeA.pointee.generation)
            contactData[index].shapeIdB = b2ShapeId(index1: shapeB.pointee.id + 1, world0: bodyId.world0, generation: shapeB.pointee.generation)

            let contactSim = b2GetContactSim(world, contact)
            contactData[index].manifold = contactSim.pointee.manifold

            index += 1
        }

        contactKey = contact.pointee.edges[edgeIndex].nextKey
    }

    B2_ASSERT(index <= capacity)

    return index
}

public func b2Body_ComputeBounds(_ bodyId: b2BodyId) -> b2AABB {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return b2AABB()
    }

    let body = b2GetBodyFullId(world, bodyId)
    if body.pointee.headShapeId == B2_NULL_INDEX {
        // No shapes, bracket the body origin so the box still contains the true position far away
        let transform = b2GetBodyTransform(world, body.pointee.id)
        let lower = b2Vec2(x: b2RoundDownFloat(Double(transform.p.x)), y: b2RoundDownFloat(Double(transform.p.y)))
        let upper = b2Vec2(x: b2RoundUpFloat(Double(transform.p.x)), y: b2RoundUpFloat(Double(transform.p.y)))
        return b2AABB(lowerBound: lower, upperBound: upper)
    }

    var shape = b2Array_Get(world.pointee.shapes, body.pointee.headShapeId)
    var aabb = shape.pointee.aabb
    while shape.pointee.nextShapeId != B2_NULL_INDEX {
        shape = b2Array_Get(world.pointee.shapes, shape.pointee.nextShapeId)
        aabb = b2AABB_Union(aabb, shape.pointee.aabb)
    }

    return aabb
}

func b2UpdateBodyMassData(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) {
    let bodySim = b2GetBodySim(world, body)

    // Mass is no longer dirty
    body.pointee.flags &= ~b2_dirtyMass

    // Compute mass data from shapes. Each shape has its own density.
    body.pointee.mass = 0.0
    body.pointee.inertia = 0.0

    bodySim.pointee.invMass = 0.0
    bodySim.pointee.invInertia = 0.0
    bodySim.pointee.localCenter = b2Vec2_zero
    bodySim.pointee.minExtent = B2_HUGE
    bodySim.pointee.maxExtent = 0.0

    // Static and kinematic sims have zero mass.
    if body.pointee.type != b2_dynamicBody {
        bodySim.pointee.center = bodySim.pointee.transform.p
        bodySim.pointee.center0 = bodySim.pointee.center

        // Need extents for kinematic bodies for sleeping to work correctly.
        if body.pointee.type == b2_kinematicBody {
            var shapeId = body.pointee.headShapeId
            while shapeId != B2_NULL_INDEX {
                let s = b2Array_Get(world.pointee.shapes, shapeId)

                let extent = b2ComputeShapeExtent(s, b2Vec2_zero)
                bodySim.pointee.minExtent = b2MinFloat(bodySim.pointee.minExtent, extent.minExtent)
                bodySim.pointee.maxExtent = b2MaxFloat(bodySim.pointee.maxExtent, extent.maxExtent)

                shapeId = s.pointee.nextShapeId
            }
        }

        return
    }

    let shapeCount = body.pointee.shapeCount
    var masses = b2StackAlloc(&world.pointee.stack, shapeCount * Int32(MemoryLayout<b2MassData>.stride), "mass data")?
        .bindMemory(to: b2MassData.self, capacity: Int(shapeCount))

    // Accumulate mass over all shapes.
    var localCenter = b2Vec2_zero
    var shapeId = body.pointee.headShapeId
    var shapeIndex: Int32 = 0
    while shapeId != B2_NULL_INDEX {
        let s = b2Array_Get(world.pointee.shapes, shapeId)
        shapeId = s.pointee.nextShapeId

        if s.pointee.density == 0.0 {
            masses![shapeIndex] = b2MassData()
            shapeIndex += 1
            continue
        }

        let massData = b2ComputeShapeMass(s)
        body.pointee.mass += massData.mass
        localCenter = b2MulAdd(localCenter, massData.mass, massData.center)

        masses![shapeIndex] = massData
        shapeIndex += 1
    }

    // Compute center of mass.
    if body.pointee.mass > 0.0 {
        bodySim.pointee.invMass = 1.0 / body.pointee.mass
        localCenter = b2MulSV(bodySim.pointee.invMass, localCenter)
    }

    // Second loop to accumulate the rotational inertia about the center of mass
    shapeIndex = 0
    while shapeIndex < shapeCount {
        defer { shapeIndex += 1 }

        let massData = masses![shapeIndex]
        if massData.mass == 0.0 {
            continue
        }

        // Shift to center of mass. This is safe because it can only increase.
        let offset = b2Sub(localCenter, massData.center)
        let inertia = massData.rotationalInertia + massData.mass * b2Dot(offset, offset)
        body.pointee.inertia += inertia
    }

    b2StackFree(&world.pointee.stack, UnsafeMutableRawPointer(masses))
    masses = nil

    B2_ASSERT(body.pointee.inertia >= 0.0)

    if body.pointee.inertia > 0.0 && (body.pointee.flags & b2_fixedRotation) == 0 {
        bodySim.pointee.invInertia = 1.0 / body.pointee.inertia
    } else {
        body.pointee.inertia = 0.0
        bodySim.pointee.invInertia = 0.0
    }

    // Move center of mass.
    let oldCenter = bodySim.pointee.center
    bodySim.pointee.localCenter = localCenter
    bodySim.pointee.center = b2TransformWorldPoint(bodySim.pointee.transform, bodySim.pointee.localCenter)
    bodySim.pointee.center0 = bodySim.pointee.center

    // Update center of mass velocity
    if let state = b2GetBodyState(world, body) {
        let deltaLinear = b2CrossSV(state.pointee.angularVelocity, b2SubPos(bodySim.pointee.center, oldCenter))
        state.pointee.linearVelocity = b2Add(state.pointee.linearVelocity, deltaLinear)
    }

    // Compute body extents relative to center of mass
    shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let s = b2Array_Get(world.pointee.shapes, shapeId)

        let extent = b2ComputeShapeExtent(s, localCenter)
        bodySim.pointee.minExtent = b2MinFloat(bodySim.pointee.minExtent, extent.minExtent)
        bodySim.pointee.maxExtent = b2MaxFloat(bodySim.pointee.maxExtent, extent.maxExtent)

        shapeId = s.pointee.nextShapeId
    }

    // When the center of mass changes, any cached contact manifold becomes invalid.
    var edgeKey = body.pointee.headContactKey
    while edgeKey != B2_NULL_INDEX {
        let contactId = edgeKey >> 1
        let edgeIndex = edgeKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)
        let contactSim = b2GetContactSim(world, contact)
        contactSim.pointee.simFlags &= ~b2_simRelativeTransformValid

        edgeKey = contact.pointee.edges[edgeIndex].nextKey
    }
}

public func b2Body_GetPosition(_ bodyId: b2BodyId) -> b2Pos {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let transform = b2GetBodyTransformQuick(world, body)
    return transform.p
}

public func b2Body_GetRotation(_ bodyId: b2BodyId) -> b2Rot {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let transform = b2GetBodyTransformQuick(world, body)
    return transform.q
}

public func b2Body_GetTransform(_ bodyId: b2BodyId) -> b2WorldTransform {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return b2GetBodyTransformQuick(world, body)
}

public func b2Body_GetLocalPoint(_ bodyId: b2BodyId, _ worldPoint: b2Pos) -> b2Vec2 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let transform = b2GetBodyTransformQuick(world, body)
    return b2InvTransformWorldPoint(transform, worldPoint)
}

public func b2Body_GetWorldPoint(_ bodyId: b2BodyId, _ localPoint: b2Vec2) -> b2Pos {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let transform = b2GetBodyTransformQuick(world, body)
    return b2TransformWorldPoint(transform, localPoint)
}

public func b2Body_GetLocalVector(_ bodyId: b2BodyId, _ worldVector: b2Vec2) -> b2Vec2 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let transform = b2GetBodyTransformQuick(world, body)
    return b2InvRotateVector(transform.q, worldVector)
}

public func b2Body_GetWorldVector(_ bodyId: b2BodyId, _ localVector: b2Vec2) -> b2Vec2 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let transform = b2GetBodyTransformQuick(world, body)
    return b2RotateVector(transform.q, localVector)
}

public func b2Body_SetTransform(_ bodyId: b2BodyId, _ position: b2Pos, _ rotation: b2Rot) {
    guard B2_CHECK_INPUT(b2IsValidPos(position)) else { return }
    guard B2_CHECK_INPUT(b2IsValidRot(rotation)) else { return }
    B2_ASSERT(b2Body_IsValid(bodyId))
    let world = b2GetWorld(Int32(bodyId.world0))
    B2_ASSERT(world.pointee.locked == false)

    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)

    bodySim.pointee.transform.p = position
    bodySim.pointee.transform.q = rotation
    bodySim.pointee.center = b2TransformWorldPoint(bodySim.pointee.transform, bodySim.pointee.localCenter)

    bodySim.pointee.rotation0 = bodySim.pointee.transform.q
    bodySim.pointee.center0 = bodySim.pointee.center

    let broadPhase = b2Address(of: &world.pointee.broadPhase)

    let transform = bodySim.pointee.transform
    let speculativeDistance = B2_SPECULATIVE_DISTANCE

    var shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        let aabb = b2ComputeFatShapeAABB(shape, transform, speculativeDistance)
        shape.pointee.aabb = aabb

        let shapeFatAABB = world.pointee.fatAABBs.data! + shapeId
        if b2AABB_Contains(shapeFatAABB.pointee, aabb) == false {
            let margin = shape.pointee.aabbMargin
            var fatAABB = b2AABB()
            fatAABB.lowerBound.x = aabb.lowerBound.x - margin
            fatAABB.lowerBound.y = aabb.lowerBound.y - margin
            fatAABB.upperBound.x = aabb.upperBound.x + margin
            fatAABB.upperBound.y = aabb.upperBound.y + margin
            shapeFatAABB.pointee = fatAABB

            // They body could be disabled
            if shape.pointee.proxyKey != B2_NULL_INDEX {
                b2BroadPhase_MoveProxy(&broadPhase.pointee, shape.pointee.proxyKey, fatAABB)
            }
        }

        shapeId = shape.pointee.nextShapeId
    }
}

public func b2Body_GetLinearVelocity(_ bodyId: b2BodyId) -> b2Vec2 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    if let state = b2GetBodyState(world, body) {
        return state.pointee.linearVelocity
    }
    return b2Vec2_zero
}

public func b2Body_GetAngularVelocity(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    if let state = b2GetBodyState(world, body) {
        return state.pointee.angularVelocity
    }
    return 0.0
}

public func b2Body_SetLinearVelocity(_ bodyId: b2BodyId, _ linearVelocity: b2Vec2) {
    guard B2_CHECK_INPUT(b2IsValidVec2(linearVelocity)) else { return }

    let world = b2GetWorld(Int32(bodyId.world0))

    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.type == b2_staticBody {
        return
    }

    if b2LengthSquared(linearVelocity) > 0.0 {
        b2WakeBody(world, body)
    }

    guard let state = b2GetBodyState(world, body) else {
        return
    }

    state.pointee.linearVelocity = linearVelocity
}

public func b2Body_SetAngularVelocity(_ bodyId: b2BodyId, _ angularVelocity: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(angularVelocity)) else { return }

    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.type == b2_staticBody || (body.pointee.flags & b2_lockAngularZ) != 0 {
        return
    }

    if angularVelocity != 0.0 {
        b2WakeBody(world, body)
    }

    guard let state = b2GetBodyState(world, body) else {
        return
    }

    state.pointee.angularVelocity = angularVelocity
}

public func b2Body_SetTargetTransform(_ bodyId: b2BodyId, _ target: b2WorldTransform, _ timeStep: Float, _ wake: Bool) {
    guard B2_CHECK_INPUT(b2IsValidWorldTransform(target)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(timeStep)) else { return }

    let world = b2GetWorld(Int32(bodyId.world0))

    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.setIndex == b2_disabledSet {
        return
    }

    if body.pointee.type == b2_staticBody || timeStep <= 0.0 {
        return
    }

    if body.pointee.setIndex != b2_awakeSet && wake == false {
        return
    }

    let sim = b2GetBodySim(world, body)

    // Compute linear velocity. The center difference is taken in world precision then demoted
    let delta = b2SubPos(b2TransformWorldPoint(target, sim.pointee.localCenter), sim.pointee.center)
    let invTimeStep = 1.0 / timeStep
    let linearVelocity = b2MulSV(invTimeStep, delta)

    // Compute angular velocity
    let q1 = sim.pointee.transform.q
    let q2 = target.q
    let deltaAngle = b2RelativeAngle(q1, q2)
    let angularVelocity = invTimeStep * deltaAngle

    // Early out if the body is asleep already and the desired movement is small
    if body.pointee.setIndex != b2_awakeSet {
        let maxVelocity = b2Length(linearVelocity) + b2AbsFloat(angularVelocity) * sim.pointee.maxExtent

        // Return if velocity would be sleepy
        if maxVelocity < body.pointee.sleepThreshold {
            return
        }

        // Must wake for state to exist
        b2WakeBody(world, body)
    }

    B2_ASSERT(body.pointee.setIndex == b2_awakeSet)

    let state = b2GetBodyState(world, body)!
    state.pointee.linearVelocity = linearVelocity
    state.pointee.angularVelocity = angularVelocity
}

public func b2Body_GetLocalPointVelocity(_ bodyId: b2BodyId, _ localPoint: b2Vec2) -> b2Vec2 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    guard let state = b2GetBodyState(world, body) else {
        return b2Vec2_zero
    }

    let set = b2Array_Get(world.pointee.solverSets, body.pointee.setIndex)
    let bodySim = b2Array_Get(set.pointee.bodySims, body.pointee.localIndex)

    let r = b2RotateVector(bodySim.pointee.transform.q, b2Sub(localPoint, bodySim.pointee.localCenter))
    let v = b2Add(state.pointee.linearVelocity, b2CrossSV(state.pointee.angularVelocity, r))
    return v
}

public func b2Body_GetWorldPointVelocity(_ bodyId: b2BodyId, _ worldPoint: b2Pos) -> b2Vec2 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    guard let state = b2GetBodyState(world, body) else {
        return b2Vec2_zero
    }

    let set = b2Array_Get(world.pointee.solverSets, body.pointee.setIndex)
    let bodySim = b2Array_Get(set.pointee.bodySims, body.pointee.localIndex)

    let r = b2SubPos(worldPoint, bodySim.pointee.center)
    let v = b2Add(state.pointee.linearVelocity, b2CrossSV(state.pointee.angularVelocity, r))
    return v
}

public func b2Body_ApplyForce(_ bodyId: b2BodyId, _ force: b2Vec2, _ point: b2Pos, _ wake: Bool) {
    guard B2_CHECK_INPUT(b2IsValidVec2(force)) else { return }
    guard B2_CHECK_INPUT(b2IsValidPos(point)) else { return }

    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.type != b2_dynamicBody || body.pointee.setIndex == b2_disabledSet {
        return
    }

    if wake && body.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeBody(world, body)
    }

    if body.pointee.setIndex == b2_awakeSet {
        let bodySim = b2GetBodySim(world, body)
        bodySim.pointee.force = b2Add(bodySim.pointee.force, force)
        bodySim.pointee.torque += b2Cross(b2SubPos(point, bodySim.pointee.center), force)
    }
}

public func b2Body_ApplyForceToCenter(_ bodyId: b2BodyId, _ force: b2Vec2, _ wake: Bool) {
    guard B2_CHECK_INPUT(b2IsValidVec2(force)) else { return }

    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.type != b2_dynamicBody || body.pointee.setIndex == b2_disabledSet {
        return
    }

    if wake && body.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeBody(world, body)
    }

    if body.pointee.setIndex == b2_awakeSet {
        let bodySim = b2GetBodySim(world, body)
        bodySim.pointee.force = b2Add(bodySim.pointee.force, force)
    }
}

public func b2Body_ApplyTorque(_ bodyId: b2BodyId, _ torque: Float, _ wake: Bool) {
    guard B2_CHECK_INPUT(b2IsValidFloat(torque)) else { return }

    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.type != b2_dynamicBody || body.pointee.setIndex == b2_disabledSet {
        return
    }

    if wake && body.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeBody(world, body)
    }

    if body.pointee.setIndex == b2_awakeSet {
        let bodySim = b2GetBodySim(world, body)
        bodySim.pointee.torque += torque
    }
}

public func b2Body_ClearForces(_ bodyId: b2BodyId) {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    bodySim.pointee.force = b2Vec2_zero
    bodySim.pointee.torque = 0.0
}

public func b2Body_ApplyLinearImpulse(_ bodyId: b2BodyId, _ impulse: b2Vec2, _ point: b2Pos, _ wake: Bool) {
    guard B2_CHECK_INPUT(b2IsValidVec2(impulse)) else { return }
    guard B2_CHECK_INPUT(b2IsValidPos(point)) else { return }

    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.type != b2_dynamicBody || body.pointee.setIndex == b2_disabledSet {
        return
    }

    if wake && body.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeBody(world, body)
    }

    if body.pointee.setIndex == b2_awakeSet {
        let localIndex = body.pointee.localIndex
        let set = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
        let state = b2Array_Get(set.pointee.bodyStates, localIndex)
        let bodySim = b2Array_Get(set.pointee.bodySims, localIndex)
        state.pointee.linearVelocity = b2MulAdd(state.pointee.linearVelocity, bodySim.pointee.invMass, impulse)
        state.pointee.angularVelocity += bodySim.pointee.invInertia * b2Cross(b2SubPos(point, bodySim.pointee.center), impulse)

        b2LimitVelocity(state, world.pointee.maxLinearSpeed)
    }
}

public func b2Body_ApplyLinearImpulseToCenter(_ bodyId: b2BodyId, _ impulse: b2Vec2, _ wake: Bool) {
    guard B2_CHECK_INPUT(b2IsValidVec2(impulse)) else { return }

    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.type != b2_dynamicBody || body.pointee.setIndex == b2_disabledSet {
        return
    }

    if wake && body.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeBody(world, body)
    }

    if body.pointee.setIndex == b2_awakeSet {
        let localIndex = body.pointee.localIndex
        let set = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
        let state = b2Array_Get(set.pointee.bodyStates, localIndex)
        let bodySim = b2Array_Get(set.pointee.bodySims, localIndex)
        state.pointee.linearVelocity = b2MulAdd(state.pointee.linearVelocity, bodySim.pointee.invMass, impulse)

        b2LimitVelocity(state, world.pointee.maxLinearSpeed)
    }
}

public func b2Body_ApplyAngularImpulse(_ bodyId: b2BodyId, _ impulse: Float, _ wake: Bool) {
    guard B2_CHECK_INPUT(b2IsValidFloat(impulse)) else { return }
    B2_ASSERT(b2Body_IsValid(bodyId))
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    if body.pointee.type != b2_dynamicBody || body.pointee.setIndex == b2_disabledSet {
        return
    }

    if wake && body.pointee.setIndex >= b2_firstSleepingSet {
        // this will not invalidate body pointer
        b2WakeBody(world, body)
    }

    if body.pointee.setIndex == b2_awakeSet {
        let localIndex = body.pointee.localIndex
        let set = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
        let state = b2Array_Get(set.pointee.bodyStates, localIndex)
        let bodySim = b2Array_Get(set.pointee.bodySims, localIndex)
        state.pointee.angularVelocity += bodySim.pointee.invInertia * impulse
    }
}

public func b2Body_GetType(_ bodyId: b2BodyId) -> b2BodyType {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.type
}

// This should follow similar steps as you would get destroying and recreating the body, shapes, and joints.
// Contacts are difficult to preserve because the broad-phase pairs change, so I just destroy them.
// todo with a bit more effort I could support an option to let the body sleep
//
// Revised steps:
// 1 Skip disabled bodies
// 2 Destroy all contacts on the body
// 3 Wake the body
// 4 For all joints attached to the body
//  - wake attached bodies
//  - remove from island
//  - move to static set temporarily
// 5 Change the body type and transfer the body
// 6 If the body was static
//   - create an island for the body
//   Else if the body is becoming static
//   - remove it from the island
// 7 For all joints
//  - if either body is non-static
//    - link into island
//    - transfer to constraint graph
// 8 For all shapes
//  - Destroy proxy in old tree
//  - Create proxy in new tree
// Notes:
// - the implementation below tries to minimize the number of predicates, so some
//   operations may have no effect, such as transferring a joint to the same set
public func b2Body_SetType(_ bodyId: b2BodyId, _ type: b2BodyType) {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    let originalType = body.pointee.type
    if originalType == type {
        return
    }

    // Stage 1: skip disabled bodies
    if body.pointee.setIndex == b2_disabledSet {
        // Disabled bodies don't change solver sets or islands when they change type.
        body.pointee.type = type

        if type == b2_dynamicBody {
            body.pointee.flags |= b2_dynamicFlag
        } else {
            body.pointee.flags &= ~b2_dynamicFlag
        }

        b2SyncBodyFlags(world, body)

        // Body type affects the mass properties
        b2UpdateBodyMassData(world, body)
        return
    }

    // Stage 2: destroy all contacts
    b2DestroyBodyContacts(world, body)

    // Stage 3: wake this body (does nothing if body is static), otherwise it will also wake
    // all bodies in the same sleeping solver set.
    b2WakeBody(world, body)

    // Stage 4: move joints to temporary storage
    let staticSet = b2Array_Get(world.pointee.solverSets, b2_staticSet)

    var jointKey = body.pointee.headJointKey
    while jointKey != B2_NULL_INDEX {
        let jointId = jointKey >> 1
        let edgeIndex = jointKey & 1

        let joint = b2Array_Get(world.pointee.joints, jointId)
        jointKey = joint.pointee.edges[edgeIndex].nextKey

        // Joint may be disabled by other body
        if joint.pointee.setIndex == b2_disabledSet {
            continue
        }

        // Wake attached bodies. The b2WakeBody call above does not wake bodies
        // attached to a static body. But it is necessary because the body may have
        // no joints.
        let bodyA = b2Array_Get(world.pointee.bodies, joint.pointee.edges[0].bodyId)
        let bodyB = b2Array_Get(world.pointee.bodies, joint.pointee.edges[1].bodyId)
        b2WakeBody(world, bodyA)
        b2WakeBody(world, bodyB)

        // Remove joint from island
        b2UnlinkJoint(world, joint)

        // It is necessary to transfer all joints to the static set
        // so they can be added to the constraint graph below and acquire consistent colors.
        let jointSourceSet = b2Array_Get(world.pointee.solverSets, joint.pointee.setIndex)
        b2TransferJoint(world, staticSet, jointSourceSet, joint)
    }

    // Stage 5: change the body type and transfer body
    body.pointee.type = type

    if type == b2_dynamicBody {
        body.pointee.flags |= b2_dynamicFlag
    } else {
        body.pointee.flags &= ~b2_dynamicFlag
    }

    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let sourceSet = b2Array_Get(world.pointee.solverSets, body.pointee.setIndex)
    let targetSet = type == b2_staticBody ? staticSet : awakeSet

    // Transfer body
    b2TransferBody(world, targetSet, sourceSet, body)

    // Stage 6: update island participation for the body
    if originalType == b2_staticBody {
        // Create island for body
        b2CreateIslandForBody(world, b2_awakeSet, body)
    } else if type == b2_staticBody {
        // Remove body from island.
        b2RemoveBodyFromIsland(world, body)
    }

    // Stage 7: Transfer joints to the target set
    jointKey = body.pointee.headJointKey
    while jointKey != B2_NULL_INDEX {
        let jointId = jointKey >> 1
        let edgeIndex = jointKey & 1

        let joint = b2Array_Get(world.pointee.joints, jointId)

        jointKey = joint.pointee.edges[edgeIndex].nextKey

        // Joint may be disabled by other body
        if joint.pointee.setIndex == b2_disabledSet {
            continue
        }

        // All joints were transferred to the static set in an earlier stage
        B2_ASSERT(joint.pointee.setIndex == b2_staticSet)

        let bodyA = b2Array_Get(world.pointee.bodies, joint.pointee.edges[0].bodyId)
        let bodyB = b2Array_Get(world.pointee.bodies, joint.pointee.edges[1].bodyId)
        B2_ASSERT(bodyA.pointee.setIndex == b2_staticSet || bodyA.pointee.setIndex == b2_awakeSet)
        B2_ASSERT(bodyB.pointee.setIndex == b2_staticSet || bodyB.pointee.setIndex == b2_awakeSet)

        if bodyA.pointee.type == b2_dynamicBody || bodyB.pointee.type == b2_dynamicBody {
            b2TransferJoint(world, awakeSet, staticSet, joint)
        }
    }

    // Recreate shape proxies in broadphase
    let transform = b2GetBodyTransformQuick(world, body)
    var shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        shapeId = shape.pointee.nextShapeId
        b2DestroyShapeProxy(shape, &world.pointee.broadPhase)
        let forcePairCreation = true
        b2CreateShapeProxy(world, shape, type, transform, forcePairCreation)
    }

    // Relink all joints
    jointKey = body.pointee.headJointKey
    while jointKey != B2_NULL_INDEX {
        let jointId = jointKey >> 1
        let edgeIndex = jointKey & 1

        let joint = b2Array_Get(world.pointee.joints, jointId)
        jointKey = joint.pointee.edges[edgeIndex].nextKey

        let otherEdgeIndex = edgeIndex ^ 1
        let otherBodyId = joint.pointee.edges[otherEdgeIndex].bodyId
        let otherBody = b2Array_Get(world.pointee.bodies, otherBodyId)

        if otherBody.pointee.setIndex == b2_disabledSet {
            continue
        }

        if body.pointee.type != b2_dynamicBody && otherBody.pointee.type != b2_dynamicBody {
            continue
        }

        b2LinkJoint(world, joint)
    }

    b2SyncBodyFlags(world, body)

    // Body type affects the mass
    b2UpdateBodyMassData(world, body)

    b2ValidateSolverSets(world)
    b2ValidateIsland(world, body.pointee.islandId)
}

public func b2Body_SetName(_ bodyId: b2BodyId, _ name: UnsafePointer<CChar>?) {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    b2CopyName(&body.pointee.name, name)
}

/// The body's name, nul terminated, in the body's storage: valid while the
/// body is.
public func b2Body_GetName(_ bodyId: b2BodyId) -> UnsafePointer<CChar> {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return UnsafePointer(b2Address(of: &body.pointee.name).base)
}

public func b2Body_SetUserData(_ bodyId: b2BodyId, _ userData: UnsafeMutableRawPointer?) {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    body.pointee.userData = userData
}

public func b2Body_GetUserData(_ bodyId: b2BodyId) -> UnsafeMutableRawPointer? {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.userData
}

public func b2Body_GetMass(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.mass
}

public func b2Body_GetRotationalInertia(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.inertia
}

public func b2Body_GetLocalCenter(_ bodyId: b2BodyId) -> b2Vec2 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return bodySim.pointee.localCenter
}

public func b2Body_GetWorldCenter(_ bodyId: b2BodyId) -> b2Pos {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return bodySim.pointee.center
}

public func b2Body_SetMassData(_ bodyId: b2BodyId, _ massData: b2MassData) {
    guard B2_CHECK_INPUT(b2IsValidFloat(massData.mass) && massData.mass >= 0.0) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(massData.rotationalInertia) && massData.rotationalInertia >= 0.0) else { return }
    guard B2_CHECK_INPUT(b2IsValidVec2(massData.center)) else { return }

    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)

    body.pointee.mass = massData.mass
    body.pointee.inertia = massData.rotationalInertia
    bodySim.pointee.localCenter = massData.center

    let oldCenter = bodySim.pointee.center
    let center = b2TransformWorldPoint(bodySim.pointee.transform, massData.center)
    bodySim.pointee.center = center
    bodySim.pointee.center0 = center

    // Update center of mass velocity
    if let state = b2GetBodyState(world, body) {
        let deltaLinear = b2CrossSV(state.pointee.angularVelocity, b2SubPos(bodySim.pointee.center, oldCenter))
        state.pointee.linearVelocity = b2Add(state.pointee.linearVelocity, deltaLinear)
    }

    bodySim.pointee.invMass = body.pointee.mass > 0.0 ? 1.0 / body.pointee.mass : 0.0
    bodySim.pointee.invInertia = body.pointee.inertia > 0.0 ? 1.0 / body.pointee.inertia : 0.0

    // Update extents using supplied mass center.
    bodySim.pointee.minExtent = B2_HUGE
    bodySim.pointee.maxExtent = 0.0
    var shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let s = b2Array_Get(world.pointee.shapes, shapeId)
        let extent = b2ComputeShapeExtent(s, massData.center)
        bodySim.pointee.minExtent = b2MinFloat(bodySim.pointee.minExtent, extent.minExtent)
        bodySim.pointee.maxExtent = b2MaxFloat(bodySim.pointee.maxExtent, extent.maxExtent)
        shapeId = s.pointee.nextShapeId
    }

    // When the center of mass changes, any cached contact manifold becomes invalid.
    var edgeKey = body.pointee.headContactKey
    while edgeKey != B2_NULL_INDEX {
        let contactId = edgeKey >> 1
        let edgeIndex = edgeKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)
        let contactSim = b2GetContactSim(world, contact)
        contactSim.pointee.simFlags &= ~b2_simRelativeTransformValid

        edgeKey = contact.pointee.edges[edgeIndex].nextKey
    }

    // Motion locks take priority over mass data.
    if (body.pointee.flags & b2_fixedRotation) != 0 {
        body.pointee.inertia = 0.0
        bodySim.pointee.invInertia = 0.0
    }

    body.pointee.flags &= ~b2_dirtyMass
}

public func b2Body_GetMassData(_ bodyId: b2BodyId) -> b2MassData {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    let massData = b2MassData(mass: body.pointee.mass, center: bodySim.pointee.localCenter, rotationalInertia: body.pointee.inertia)
    return massData
}

public func b2Body_UpdateMassFromShapes(_ bodyId: b2BodyId) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    b2UpdateBodyMassData(world, body)
}

public func b2Body_SetLinearDamping(_ bodyId: b2BodyId, _ linearDamping: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(linearDamping) && linearDamping >= 0.0) else { return }

    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    bodySim.pointee.linearDamping = linearDamping
}

public func b2Body_GetLinearDamping(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return bodySim.pointee.linearDamping
}

public func b2Body_SetAngularDamping(_ bodyId: b2BodyId, _ angularDamping: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(angularDamping) && angularDamping >= 0.0) else { return }

    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    bodySim.pointee.angularDamping = angularDamping
}

public func b2Body_GetAngularDamping(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return bodySim.pointee.angularDamping
}

public func b2Body_SetGravityScale(_ bodyId: b2BodyId, _ gravityScale: Float) {
    B2_ASSERT(b2Body_IsValid(bodyId))
    guard B2_CHECK_INPUT(b2IsValidFloat(gravityScale)) else { return }

    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    bodySim.pointee.gravityScale = gravityScale
}

public func b2Body_GetGravityScale(_ bodyId: b2BodyId) -> Float {
    B2_ASSERT(b2Body_IsValid(bodyId))
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return bodySim.pointee.gravityScale
}

public func b2Body_IsAwake(_ bodyId: b2BodyId) -> Bool {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.setIndex == b2_awakeSet
}

public func b2Body_SetAwake(_ bodyId: b2BodyId, _ awake: Bool) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)

    if awake && body.pointee.setIndex >= b2_firstSleepingSet {
        b2WakeBody(world, body)
    } else if awake == false && body.pointee.setIndex == b2_awakeSet {
        let island = b2Array_Get(world.pointee.islands, body.pointee.islandId)
        if island.pointee.constraintRemoveCount > 0 {
            // Must split the island before sleeping. This is expensive.
            b2SplitIsland(world, body.pointee.islandId)
        }

        b2TrySleepIsland(world, body.pointee.islandId)
    }
}

public func b2Body_WakeTouching(_ bodyId: b2BodyId) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)

    var contactKey = body.pointee.headContactKey
    while contactKey != B2_NULL_INDEX {
        let contactId = contactKey >> 1
        let edgeIndex = contactKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)
        let shapeA = b2Array_Get(world.pointee.shapes, contact.pointee.shapeIdA)
        let shapeB = b2Array_Get(world.pointee.shapes, contact.pointee.shapeIdB)

        if shapeA.pointee.bodyId == bodyId.index1 - 1 {
            let otherBody = b2Array_Get(world.pointee.bodies, shapeB.pointee.bodyId)
            b2WakeBody(world, otherBody)
        } else {
            let otherBody = b2Array_Get(world.pointee.bodies, shapeA.pointee.bodyId)
            b2WakeBody(world, otherBody)
        }

        contactKey = contact.pointee.edges[edgeIndex].nextKey
    }
}

public func b2Body_IsEnabled(_ bodyId: b2BodyId) -> Bool {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.setIndex != b2_disabledSet
}

public func b2Body_IsSleepingEnabled(_ bodyId: b2BodyId) -> Bool {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return (body.pointee.flags & b2_enableSleep) == b2_enableSleep
}

public func b2Body_SetSleepThreshold(_ bodyId: b2BodyId, _ sleepThreshold: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(sleepThreshold) && sleepThreshold >= 0.0) else { return }

    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    body.pointee.sleepThreshold = sleepThreshold
}

public func b2Body_GetSleepThreshold(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.sleepThreshold
}

public func b2Body_SetSafetyFactor(_ bodyId: b2BodyId, _ safetyFactor: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(safetyFactor) && safetyFactor >= 0.0) else { return }
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    body.pointee.safetyFactor = safetyFactor
}

public func b2Body_GetSafetyFactor(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.safetyFactor
}

public func b2Body_EnableSleeping(_ bodyId: b2BodyId, _ enableSleep: Bool) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)

    let flag = (body.pointee.flags & b2_enableSleep) == b2_enableSleep
    if enableSleep == flag {
        return
    }

    body.pointee.flags = enableSleep ? body.pointee.flags | b2_enableSleep : body.pointee.flags & ~b2_enableSleep
    b2SyncBodyFlags(world, body)

    if enableSleep == false {
        b2WakeBody(world, body)
    }
}

// Disabling a body requires a lot of detailed bookkeeping, but it is a valuable feature.
// The most challenging aspect is that joints may connect to bodies that are not disabled.
public func b2Body_Disable(_ bodyId: b2BodyId) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    if body.pointee.setIndex == b2_disabledSet {
        return
    }

    // Destroy contacts and wake bodies touching this body. This avoid floating bodies.
    // This is necessary even for static bodies.
    b2DestroyBodyContacts(world, body)

    // The current solver set of the body
    let set = b2Array_Get(world.pointee.solverSets, body.pointee.setIndex)

    // Disabled bodies and connected joints are moved to the disabled set
    let disabledSet = b2Array_Get(world.pointee.solverSets, b2_disabledSet)

    // Unlink joints and transfer them to the disabled set
    var jointKey = body.pointee.headJointKey
    while jointKey != B2_NULL_INDEX {
        let jointId = jointKey >> 1
        let edgeIndex = jointKey & 1

        let joint = b2Array_Get(world.pointee.joints, jointId)
        jointKey = joint.pointee.edges[edgeIndex].nextKey

        // joint may already be disabled by other body
        if joint.pointee.setIndex == b2_disabledSet {
            continue
        }

        B2_ASSERT(
            joint.pointee.setIndex == set.pointee.setIndex || set.pointee.setIndex == b2_staticSet
                || joint.pointee.setIndex == b2_staticSet
        )

        // Remove joint from island
        b2UnlinkJoint(world, joint)

        // Transfer joint to disabled set
        let jointSet = b2Array_Get(world.pointee.solverSets, joint.pointee.setIndex)
        b2TransferJoint(world, disabledSet, jointSet, joint)
    }

    // Remove shapes from broad-phase
    var shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        shapeId = shape.pointee.nextShapeId
        b2DestroyShapeProxy(shape, &world.pointee.broadPhase)
    }

    // Disabled bodies are not in an island. If the island becomes empty it will be destroyed.
    b2RemoveBodyFromIsland(world, body)

    // Transfer body sim
    b2TransferBody(world, disabledSet, set, body)

    b2ValidateConnectivity(world)
    b2ValidateSolverSets(world)
}

public func b2Body_Enable(_ bodyId: b2BodyId) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let body = b2GetBodyFullId(world, bodyId)
    if body.pointee.setIndex != b2_disabledSet {
        return
    }

    let disabledSet = b2Array_Get(world.pointee.solverSets, b2_disabledSet)
    let setId = body.pointee.type == b2_staticBody ? b2_staticSet : b2_awakeSet
    let targetSet = b2Array_Get(world.pointee.solverSets, setId)

    b2TransferBody(world, targetSet, disabledSet, body)

    let transform = b2GetBodyTransformQuick(world, body)

    // Add shapes to broad-phase
    let proxyType = body.pointee.type
    let forcePairCreation = true
    var shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        shapeId = shape.pointee.nextShapeId

        b2CreateShapeProxy(world, shape, proxyType, transform, forcePairCreation)
    }

    if setId != b2_staticSet {
        b2CreateIslandForBody(world, setId, body)
    }

    // Transfer joints. If the other body is disabled, don't transfer.
    // If the other body is sleeping, wake it.
    var jointKey = body.pointee.headJointKey
    while jointKey != B2_NULL_INDEX {
        let jointId = jointKey >> 1
        let edgeIndex = jointKey & 1

        let joint = b2Array_Get(world.pointee.joints, jointId)
        B2_ASSERT(joint.pointee.setIndex == b2_disabledSet)
        B2_ASSERT(joint.pointee.islandId == B2_NULL_INDEX)

        jointKey = joint.pointee.edges[edgeIndex].nextKey

        let bodyA = b2Array_Get(world.pointee.bodies, joint.pointee.edges[0].bodyId)
        let bodyB = b2Array_Get(world.pointee.bodies, joint.pointee.edges[1].bodyId)

        if bodyA.pointee.setIndex == b2_disabledSet || bodyB.pointee.setIndex == b2_disabledSet {
            // one body is still disabled
            continue
        }

        // Transfer joint first
        let jointSetId: Int32
        if bodyA.pointee.type != b2_dynamicBody && bodyB.pointee.type != b2_dynamicBody {
            jointSetId = b2_staticSet
        } else if bodyA.pointee.setIndex == b2_staticSet {
            jointSetId = bodyB.pointee.setIndex
        } else {
            jointSetId = bodyA.pointee.setIndex
        }

        let jointSet = b2Array_Get(world.pointee.solverSets, jointSetId)
        b2TransferJoint(world, jointSet, disabledSet, joint)

        // Now that the joint is in the correct set, I can link the joint in the island.
        if jointSetId != b2_staticSet {
            b2LinkJoint(world, joint)
        }
    }

    b2ValidateSolverSets(world)
}

public func b2Body_SetMotionLocks(_ bodyId: b2BodyId, _ locks: b2MotionLocks) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    var newFlags: UInt32 = 0
    newFlags |= locks.linearX ? b2_lockLinearX : 0
    newFlags |= locks.linearY ? b2_lockLinearY : 0
    newFlags |= locks.angularZ ? b2_lockAngularZ : 0

    let body = b2GetBodyFullId(world, bodyId)
    if (body.pointee.flags & b2_allLocks) != newFlags {
        body.pointee.flags &= ~b2_allLocks
        body.pointee.flags |= newFlags

        b2SyncBodyFlags(world, body)

        if let state = b2GetBodyState(world, body) {
            if locks.linearX {
                state.pointee.linearVelocity.x = 0.0
            }

            if locks.linearY {
                state.pointee.linearVelocity.y = 0.0
            }

            if locks.angularZ {
                state.pointee.angularVelocity = 0.0
            }
        }

        // Motion locks can affect mass properties.
        b2UpdateBodyMassData(world, body)
    }
}

public func b2Body_GetMotionLocks(_ bodyId: b2BodyId) -> b2MotionLocks {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)

    var locks = b2MotionLocks()
    locks.linearX = (body.pointee.flags & b2_lockLinearX) != 0
    locks.linearY = (body.pointee.flags & b2_lockLinearY) != 0
    locks.angularZ = (body.pointee.flags & b2_lockAngularZ) != 0
    return locks
}

public func b2Body_SetBullet(_ bodyId: b2BodyId, _ flag: Bool) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let newFlag = flag ? b2_isBullet : 0

    let body = b2GetBodyFullId(world, bodyId)
    if (body.pointee.flags & b2_isBullet) == newFlag {
        return
    }

    body.pointee.flags &= ~b2_isBullet
    body.pointee.flags |= newFlag

    b2SyncBodyFlags(world, body)
}

public func b2Body_IsBullet(_ bodyId: b2BodyId) -> Bool {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return (bodySim.pointee.flags & b2_isBullet) != 0
}

public func b2Body_EnableContactRecycling(_ bodyId: b2BodyId, _ flag: Bool) {
    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return
    }

    let newFlag = flag ? b2_bodyEnableContactRecycling : 0

    let body = b2GetBodyFullId(world, bodyId)
    if (body.pointee.flags & b2_bodyEnableContactRecycling) == newFlag {
        return
    }

    body.pointee.flags &= ~b2_bodyEnableContactRecycling
    body.pointee.flags |= newFlag

    b2SyncBodyFlags(world, body)
}

public func b2Body_IsContactRecyclingEnabled(_ bodyId: b2BodyId) -> Bool {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return (body.pointee.flags & b2_bodyEnableContactRecycling) != 0
}

public func b2Body_EnableContactEvents(_ bodyId: b2BodyId, _ flag: Bool) {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    var shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        shape.pointee.enableContactEvents = flag
        shapeId = shape.pointee.nextShapeId
    }
}

public func b2Body_EnableHitEvents(_ bodyId: b2BodyId, _ flag: Bool) {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    var shapeId = body.pointee.headShapeId
    while shapeId != B2_NULL_INDEX {
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        shape.pointee.enableHitEvents = flag
        shapeId = shape.pointee.nextShapeId
    }
}

public func b2Body_GetWorld(_ bodyId: b2BodyId) -> b2WorldId {
    let world = b2GetWorld(Int32(bodyId.world0))
    return b2WorldId(index1: bodyId.world0 + 1, generation: world.pointee.generation)
}

public func b2Body_GetShapeCount(_ bodyId: b2BodyId) -> Int32 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.shapeCount
}

public func b2Body_GetShapes(_ bodyId: b2BodyId, _ shapeArray: UnsafeMutablePointer<b2ShapeId>, _ capacity: Int32) -> Int32 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    var shapeId = body.pointee.headShapeId
    var shapeCount: Int32 = 0
    while shapeId != B2_NULL_INDEX && shapeCount < capacity {
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        let id = b2ShapeId(index1: shape.pointee.id + 1, world0: bodyId.world0, generation: shape.pointee.generation)
        shapeArray[shapeCount] = id
        shapeCount += 1

        shapeId = shape.pointee.nextShapeId
    }

    return shapeCount
}

public func b2Body_GetJointCount(_ bodyId: b2BodyId) -> Int32 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    return body.pointee.jointCount
}

public func b2Body_GetJoints(_ bodyId: b2BodyId, _ jointArray: UnsafeMutablePointer<b2JointId>, _ capacity: Int32) -> Int32 {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    var jointKey = body.pointee.headJointKey

    var jointCount: Int32 = 0
    while jointKey != B2_NULL_INDEX && jointCount < capacity {
        let jointId = jointKey >> 1
        let edgeIndex = jointKey & 1

        let joint = b2Array_Get(world.pointee.joints, jointId)

        let id = b2JointId(index1: jointId + 1, world0: bodyId.world0, generation: joint.pointee.generation)
        jointArray[jointCount] = id
        jointCount += 1

        jointKey = joint.pointee.edges[edgeIndex].nextKey
    }

    return jointCount
}

func b2ShouldBodiesCollide(
    _ world: UnsafeMutablePointer<b2World>, _ bodyA: UnsafeMutablePointer<b2Body>, _ bodyB: UnsafeMutablePointer<b2Body>
) -> Bool {
    if bodyA.pointee.type != b2_dynamicBody && bodyB.pointee.type != b2_dynamicBody {
        return false
    }

    var jointKey: Int32
    let otherBodyId: Int32
    if bodyA.pointee.jointCount < bodyB.pointee.jointCount {
        jointKey = bodyA.pointee.headJointKey
        otherBodyId = bodyB.pointee.id
    } else {
        jointKey = bodyB.pointee.headJointKey
        otherBodyId = bodyA.pointee.id
    }

    while jointKey != B2_NULL_INDEX {
        let jointId = jointKey >> 1
        let edgeIndex = jointKey & 1
        let otherEdgeIndex = edgeIndex ^ 1

        let joint = b2Array_Get(world.pointee.joints, jointId)
        if joint.pointee.collideConnected == false && joint.pointee.edges[otherEdgeIndex].bodyId == otherBodyId {
            return false
        }

        jointKey = joint.pointee.edges[edgeIndex].nextKey
    }

    return true
}

public func b2Body_GetMinExtent(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return bodySim.pointee.minExtent
}

public func b2Body_GetMaxExtent(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return bodySim.pointee.maxExtent
}

public func b2Body_GetMaxExtentFromOrigin(_ bodyId: b2BodyId) -> Float {
    let world = b2GetWorld(Int32(bodyId.world0))
    let body = b2GetBodyFullId(world, bodyId)
    let bodySim = b2GetBodySim(world, body)
    return bodySim.pointee.maxExtent + b2Length(bodySim.pointee.localCenter)
}
