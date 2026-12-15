//
//  PhysicsWorld.swift
//  Physics2D
//
//  Box2D's physics_world.c. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Left out, as Pending/BOUNDARY.md says: the step (`b2World_Step`,
//  `b2Collide` and its helpers, phase 3), drawing (`b2World_Draw`,
//  `b2DrawShape`, `DrawQueryCallback`, phase 4), recording
//  (`b2World_StartRecording`, `b2World_StopRecording` and every
//  `world->recording` branch), `b2World_DumpMemoryStats`, the built-in
//  scheduler and timers.
//
//  A `const T*` argument is a `T`. A tree query's C callback and its
//  `void* context` are a function of the same name taking the context as
//  an `UnsafeMutableRawPointer`, called from the tree's closure.
//

// `static b2World b2_worlds[B2_MAX_WORLDS]` is in PhysicsWorldTypes.swift.

private func b2GetUnlockedWorldFromId(_ id: b2WorldId) -> UnsafeMutablePointer<b2World>? {
    B2_ASSERT(1 <= id.index1 && Int32(id.index1) <= B2_MAX_WORLDS)
    let world = b2_worlds + (Int32(id.index1) - 1)
    B2_ASSERT(Int32(id.index1) == Int32(world.pointee.worldId) + 1)
    B2_ASSERT(id.generation == world.pointee.generation)

    // A world accessed from an id should not be locked
    if world.pointee.locked {
        B2_ASSERT(false)
        return nil
    }
    return world
}

func b2GetWorldFromId(_ id: b2WorldId) -> UnsafeMutablePointer<b2World> {
    B2_ASSERT(1 <= id.index1 && Int32(id.index1) <= B2_MAX_WORLDS)
    let world = b2_worlds + (Int32(id.index1) - 1)
    B2_ASSERT(Int32(id.index1) == Int32(world.pointee.worldId) + 1)
    B2_ASSERT(id.generation == world.pointee.generation)
    return world
}

func b2GetWorld(_ index: Int32) -> UnsafeMutablePointer<b2World> {
    B2_ASSERT(0 <= index && index < B2_MAX_WORLDS)
    let world = b2_worlds + index
    B2_ASSERT(Int32(world.pointee.worldId) == index)
    return world
}

/// nil if the world is locked, as C's NULL.
func b2GetWorldLocked(_ index: Int32) -> UnsafeMutablePointer<b2World>? {
    B2_ASSERT(0 <= index && index < B2_MAX_WORLDS)
    let world = b2_worlds + index
    B2_ASSERT(Int32(world.pointee.worldId) == index)
    if world.pointee.locked {
        B2_ASSERT(false)
        return nil
    }

    return world
}

private func b2DefaultAddTaskFcn(
    _ task: b2TaskCallbackFcn?, _ taskContext: UnsafeMutableRawPointer?, _ userContext: UnsafeMutableRawPointer?
) -> UnsafeMutableRawPointer? {
    task!(taskContext)
    return nil
}

private func b2DefaultFinishTaskFcn(_ userTask: UnsafeMutableRawPointer?, _ userContext: UnsafeMutableRawPointer?) {
}

private func b2CreateWorkerContexts(_ world: UnsafeMutablePointer<b2World>) {
    b2Array_Create(&world.pointee.taskContexts)
    b2Array_ResizeAndSetZero(&world.pointee.taskContexts, world.pointee.workerCount)

    b2Array_Create(&world.pointee.sensorTaskContexts)
    b2Array_ResizeAndSetZero(&world.pointee.sensorTaskContexts, world.pointee.workerCount)

    var i: Int32 = 0
    while i < world.pointee.workerCount {
        b2Array_CreateN(&world.pointee.taskContexts[i].sensorHits, 8)
        b2Array_Create(&world.pointee.taskContexts[i].pairKeys)
        world.pointee.taskContexts[i].contactStateBitSet = b2CreateBitSet(1024)
        world.pointee.taskContexts[i].hitEventBitSet = b2CreateBitSet(1024)
        world.pointee.taskContexts[i].hasHitEvents = false
        world.pointee.taskContexts[i].jointStateBitSet = b2CreateBitSet(1024)
        world.pointee.taskContexts[i].enlargedSimBitSet = b2CreateBitSet(256)
        world.pointee.taskContexts[i].awakeIslandBitSet = b2CreateBitSet(256)
        world.pointee.taskContexts[i].splitIslandId = B2_NULL_INDEX

        world.pointee.sensorTaskContexts[i].eventBits = b2CreateBitSet(128)
        i += 1
    }
}

private func b2DestroyWorkerContexts(_ world: UnsafeMutablePointer<b2World>) {
    var i: Int32 = 0
    while i < world.pointee.workerCount {
        b2Array_Destroy(&world.pointee.taskContexts[i].sensorHits)
        b2Array_Destroy(&world.pointee.taskContexts[i].pairKeys)
        b2DestroyBitSet(&world.pointee.taskContexts[i].contactStateBitSet)
        b2DestroyBitSet(&world.pointee.taskContexts[i].hitEventBitSet)
        b2DestroyBitSet(&world.pointee.taskContexts[i].jointStateBitSet)
        b2DestroyBitSet(&world.pointee.taskContexts[i].enlargedSimBitSet)
        b2DestroyBitSet(&world.pointee.taskContexts[i].awakeIslandBitSet)

        b2DestroyBitSet(&world.pointee.sensorTaskContexts[i].eventBits)
        i += 1
    }

    b2Array_Destroy(&world.pointee.taskContexts)
    b2Array_Destroy(&world.pointee.sensorTaskContexts)
}

/// Create a world for rigid body simulation. A world contains bodies, shapes, and constraints. You
/// make create up to 128 worlds. Each world is completely independent and may be simulated in
/// parallel.
/// @return the world id.
///
/// The task system isn't ported: the world always runs serially, with one
/// worker, whatever `workerCount`, `enqueueTask` and `finishTask` say.
public func b2CreateWorld(_ def: b2WorldDef) -> b2WorldId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidVec2(def.gravity)) else { return b2WorldId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.restitutionThreshold)) else { return b2WorldId() }
    guard B2_CHECK_INPUT(def.restitutionIterations >= 0) else { return b2WorldId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.hitEventThreshold)) else { return b2WorldId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.contactHertz)) else { return b2WorldId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.contactDampingRatio)) else { return b2WorldId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.contactSpeed)) else { return b2WorldId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maximumLinearSpeed) && def.maximumLinearSpeed > 0.0) else { return b2WorldId() }

    if b2IsDenormalFlushEnabled() {
        b2Log("Denormal flushing is enabled, determinism not supported")
    }

    var worldId = B2_NULL_INDEX
    var i: Int32 = 0
    while i < B2_MAX_WORLDS {
        if b2_worlds[i].inUse == false {
            worldId = i
            break
        }
        i += 1
    }

    if worldId == B2_NULL_INDEX {
        return b2WorldId()
    }

    let world = b2_worlds + worldId
    let generation = world.pointee.generation

    world.pointee = b2World()

    world.pointee.worldId = UInt16(truncatingIfNeeded: worldId)
    world.pointee.generation = generation
    world.pointee.inUse = true

    world.pointee.stack = b2CreateStack(b2MaxInt(2048, def.capacity.arenaByteCount))
    b2CreateBroadPhase(&world.pointee.broadPhase, def.capacity)
    b2CreateGraph(&world.pointee.constraintGraph, def.capacity)

    // pools
    world.pointee.bodyIdPool = b2CreateIdPool()

    let bodyCapacity = b2MaxInt(16, def.capacity.staticBodyCount + def.capacity.dynamicBodyCount)
    b2Array_CreateN(&world.pointee.bodies, bodyCapacity)
    b2Array_CreateN(&world.pointee.solverSets, 8)

    // add empty static, active, and disabled body sets
    world.pointee.solverSetIdPool = b2CreateIdPool()
    var set = b2SolverSet()

    // static set
    set.setIndex = b2AllocId(&world.pointee.solverSetIdPool)
    b2Array_Push(&world.pointee.solverSets, set)
    b2Array_Reserve(&world.pointee.solverSets[b2_staticSet].bodySims, b2MaxInt(16, def.capacity.staticBodyCount))
    B2_ASSERT(world.pointee.solverSets[b2_staticSet].setIndex == b2_staticSet)

    // disabled set
    set.setIndex = b2AllocId(&world.pointee.solverSetIdPool)
    b2Array_Push(&world.pointee.solverSets, set)
    B2_ASSERT(world.pointee.solverSets[b2_disabledSet].setIndex == b2_disabledSet)

    // awake set
    set.setIndex = b2AllocId(&world.pointee.solverSetIdPool)
    b2Array_Push(&world.pointee.solverSets, set)
    b2Array_Reserve(&world.pointee.solverSets[b2_awakeSet].bodySims, b2MaxInt(16, def.capacity.dynamicBodyCount))
    b2Array_Reserve(&world.pointee.solverSets[b2_awakeSet].bodyStates, b2MaxInt(16, def.capacity.dynamicBodyCount))
    b2Array_Reserve(&world.pointee.solverSets[b2_awakeSet].contactSims, b2MaxInt(16, def.capacity.contactCount))
    B2_ASSERT(world.pointee.solverSets[b2_awakeSet].setIndex == b2_awakeSet)

    world.pointee.shapeIdPool = b2CreateIdPool()

    let shapeCapacity = b2MaxInt(16, def.capacity.staticShapeCount + def.capacity.dynamicShapeCount)
    b2Array_CreateN(&world.pointee.shapes, shapeCapacity)
    b2Array_CreateN(&world.pointee.fatAABBs, shapeCapacity)

    world.pointee.chainIdPool = b2CreateIdPool()
    b2Array_CreateN(&world.pointee.chainShapes, 4)

    world.pointee.contactIdPool = b2CreateIdPool()
    b2Array_CreateN(&world.pointee.contacts, b2MaxInt(16, def.capacity.contactCount))

    world.pointee.jointIdPool = b2CreateIdPool()
    b2Array_CreateN(&world.pointee.joints, 16)

    world.pointee.islandIdPool = b2CreateIdPool()
    b2Array_CreateN(&world.pointee.islands, b2MaxInt(16, def.capacity.dynamicBodyCount))

    b2Array_CreateN(&world.pointee.sensors, 4)

    b2Array_CreateN(&world.pointee.bodyMoveEvents, 4)
    b2Array_CreateN(&world.pointee.sensorBeginEvents, 4)
    b2Array_CreateN(&world.pointee.sensorEndEvents[0], 4)
    b2Array_CreateN(&world.pointee.sensorEndEvents[1], 4)
    b2Array_CreateN(&world.pointee.contactBeginEvents, 4)
    b2Array_CreateN(&world.pointee.contactEndEvents[0], 4)
    b2Array_CreateN(&world.pointee.contactEndEvents[1], 4)
    b2Array_CreateN(&world.pointee.contactHitEvents, 4)
    b2Array_CreateN(&world.pointee.jointEvents, 4)
    world.pointee.endEventArrayIndex = 0

    world.pointee.stepIndex = 0
    world.pointee.splitIslandId = B2_NULL_INDEX
    world.pointee.activeTaskCount = 0
    world.pointee.taskCount = 0
    world.pointee.gravity = def.gravity
    world.pointee.hitEventThreshold = b2ClampFloat(def.hitEventThreshold, 0.0, FLT_MAX)
    world.pointee.restitutionThreshold = b2ClampFloat(def.restitutionThreshold, 0.0, FLT_MAX)
    // Clamp this to avoid overflowing the solver sync flags.
    world.pointee.restitutionIterations = b2ClampInt(def.restitutionIterations, 0, B2_MAX_RESTITUTION_ITERATIONS)
    world.pointee.enableRestitutionPropagation = def.enableRestitutionPropagation
    world.pointee.maxLinearSpeed = def.maximumLinearSpeed
    world.pointee.contactSpeed = b2ClampFloat(def.contactSpeed, 0.0, FLT_MAX)
    world.pointee.contactHertz = b2ClampFloat(def.contactHertz, 0.0, FLT_MAX)
    world.pointee.contactDampingRatio = b2ClampFloat(def.contactDampingRatio, 0.0, FLT_MAX)
    world.pointee.contactRecycleDistance = B2_CONTACT_RECYCLE_DISTANCE

    if def.frictionCallback != nil {
        world.pointee.frictionCallback = def.frictionCallback
    }

    if def.restitutionCallback != nil {
        world.pointee.restitutionCallback = def.restitutionCallback
    }

    world.pointee.enableSleep = def.enableSleep
    world.pointee.locked = false
    world.pointee.enableWarmStarting = true
    world.pointee.enableContinuous = def.enableContinuous
    world.pointee.simdWidth = b2GetSIMDWidth()
    world.pointee.userTreeTask = nil
    world.pointee.userData = def.userData

    // C takes an external task system when the def supplies one, and its
    // built-in scheduler for a worker count above one. Neither is ported:
    // the world always takes C's serial fallback.

    // Serial fallback
    world.pointee.workerCount = 1
    world.pointee.enqueueTaskFcn = b2DefaultAddTaskFcn
    world.pointee.finishTaskFcn = b2DefaultFinishTaskFcn
    world.pointee.userTaskContext = nil

    b2CreateWorkerContexts(world)

    world.pointee.debugBodySet = b2CreateBitSet(256)
    world.pointee.debugJointSet = b2CreateBitSet(256)
    world.pointee.debugContactSet = b2CreateBitSet(256)
    world.pointee.debugIslandSet = b2CreateBitSet(256)

    // add one to worldId so that 0 represents a null b2WorldId
    return b2WorldId(index1: UInt16(truncatingIfNeeded: worldId + 1), generation: world.pointee.generation)
}

/// Destroy a world
public func b2DestroyWorld(_ worldId: b2WorldId) {
    let world = b2GetWorldFromId(worldId)

    b2DestroyBitSet(&world.pointee.debugBodySet)
    b2DestroyBitSet(&world.pointee.debugJointSet)
    b2DestroyBitSet(&world.pointee.debugContactSet)
    b2DestroyBitSet(&world.pointee.debugIslandSet)

    b2DestroyWorkerContexts(world)

    b2Array_Destroy(&world.pointee.bodyMoveEvents)
    b2Array_Destroy(&world.pointee.sensorBeginEvents)
    b2Array_Destroy(&world.pointee.sensorEndEvents[0])
    b2Array_Destroy(&world.pointee.sensorEndEvents[1])
    b2Array_Destroy(&world.pointee.contactBeginEvents)
    b2Array_Destroy(&world.pointee.contactEndEvents[0])
    b2Array_Destroy(&world.pointee.contactEndEvents[1])
    b2Array_Destroy(&world.pointee.contactHitEvents)
    b2Array_Destroy(&world.pointee.jointEvents)

    let chainCapacity = world.pointee.chainShapes.count
    var i: Int32 = 0
    while i < chainCapacity {
        let chain = world.pointee.chainShapes.data! + i
        if chain.pointee.id != B2_NULL_INDEX {
            b2FreeChainData(chain)
        } else {
            B2_ASSERT(chain.pointee.shapeIndices == nil)
        }
        i += 1
    }

    let sensorCount = world.pointee.sensors.count
    i = 0
    while i < sensorCount {
        b2Array_Destroy(&world.pointee.sensors[i].hits)
        b2Array_Destroy(&world.pointee.sensors[i].overlaps1)
        b2Array_Destroy(&world.pointee.sensors[i].overlaps2)
        i += 1
    }

    b2Array_Destroy(&world.pointee.sensors)

    b2Array_Destroy(&world.pointee.bodies)
    b2Array_Destroy(&world.pointee.shapes)
    b2Array_Destroy(&world.pointee.fatAABBs)
    b2Array_Destroy(&world.pointee.chainShapes)
    b2Array_Destroy(&world.pointee.contacts)
    b2Array_Destroy(&world.pointee.joints)

    i = 0
    while i < world.pointee.islands.count {
        b2Array_Destroy(&world.pointee.islands[i].bodies)
        b2Array_Destroy(&world.pointee.islands[i].contacts)
        b2Array_Destroy(&world.pointee.islands[i].joints)
        i += 1
    }
    b2Array_Destroy(&world.pointee.islands)

    // Destroy solver sets
    let setCapacity = world.pointee.solverSets.count
    i = 0
    while i < setCapacity {
        let set = world.pointee.solverSets.data! + i
        if set.pointee.setIndex != B2_NULL_INDEX {
            b2DestroySolverSet(world, i)
        }
        i += 1
    }

    b2Array_Destroy(&world.pointee.solverSets)

    b2DestroyGraph(&world.pointee.constraintGraph)
    b2DestroyBroadPhase(&world.pointee.broadPhase)

    b2DestroyIdPool(&world.pointee.bodyIdPool)
    b2DestroyIdPool(&world.pointee.shapeIdPool)
    b2DestroyIdPool(&world.pointee.chainIdPool)
    b2DestroyIdPool(&world.pointee.contactIdPool)
    b2DestroyIdPool(&world.pointee.jointIdPool)
    b2DestroyIdPool(&world.pointee.islandIdPool)
    b2DestroyIdPool(&world.pointee.solverSetIdPool)

    b2DestroyStack(&world.pointee.stack)

    // Wipe world but preserve generation
    let generation = world.pointee.generation
    world.pointee = b2World()
    world.pointee.worldId = 0
    world.pointee.generation = generation &+ 1
}

func b2ComputeWorldBounds(_ world: UnsafeMutablePointer<b2World>, _ bounds: inout b2AABB) -> Bool {
    var worldBounds = b2AABB()
    var haveBounds = false

    var i: Int32 = 0
    while i < Int32(b2_bodyTypeCount.rawValue) {
        let tree = b2Address(of: &world.pointee.broadPhase.trees).base + i
        if b2DynamicTree_GetProxyCount(tree.pointee) == 0 {
            i += 1
            continue
        }

        let treeBounds = b2DynamicTree_GetRootBounds(tree.pointee)
        worldBounds = haveBounds ? b2AABB_Union(worldBounds, treeBounds) : treeBounds
        haveBounds = true
        i += 1
    }

    bounds = worldBounds
    return haveBounds
}

/// Get the world bounding box. This is the union of the root bounds of the broad-phase trees.
/// Returns an empty AABB if the world is locked or has no proxies.
public func b2World_GetBounds(_ worldId: b2WorldId) -> b2AABB {
    guard let world = b2GetUnlockedWorldFromId(worldId) else {
        return b2AABB()
    }

    var bounds = b2AABB()
    _ = b2ComputeWorldBounds(world, &bounds)
    return bounds
}

/// Get the body events for the current time step. The event data is transient. Do not store a
/// reference to this data.
public func b2World_GetBodyEvents(_ worldId: b2WorldId) -> b2BodyEvents {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return b2BodyEvents()
    }

    let count = world.pointee.bodyMoveEvents.count
    let events = b2BodyEvents(moveEvents: world.pointee.bodyMoveEvents.data, moveCount: count)
    return events
}

/// Get sensor events for the current time step. The event data is transient. Do not store a
/// reference to this data.
public func b2World_GetSensorEvents(_ worldId: b2WorldId) -> b2SensorEvents {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return b2SensorEvents()
    }

    // Careful to use previous buffer
    let endEventArrayIndex = 1 - world.pointee.endEventArrayIndex

    let beginCount = world.pointee.sensorBeginEvents.count
    let endCount = world.pointee.sensorEndEvents[endEventArrayIndex].count

    let events = b2SensorEvents(
        beginEvents: world.pointee.sensorBeginEvents.data,
        endEvents: world.pointee.sensorEndEvents[endEventArrayIndex].data,
        beginCount: beginCount,
        endCount: endCount
    )
    return events
}

/// Get contact events for this current time step. The event data is transient. Do not store a
/// reference to this data.
public func b2World_GetContactEvents(_ worldId: b2WorldId) -> b2ContactEvents {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return b2ContactEvents()
    }

    // Careful to use previous buffer
    let endEventArrayIndex = 1 - world.pointee.endEventArrayIndex

    let beginCount = world.pointee.contactBeginEvents.count
    let endCount = world.pointee.contactEndEvents[endEventArrayIndex].count
    let hitCount = world.pointee.contactHitEvents.count

    let events = b2ContactEvents(
        beginEvents: world.pointee.contactBeginEvents.data,
        endEvents: world.pointee.contactEndEvents[endEventArrayIndex].data,
        hitEvents: world.pointee.contactHitEvents.data,
        beginCount: beginCount,
        endCount: endCount,
        hitCount: hitCount
    )

    return events
}

/// Get the joint events for the current time step. The event data is transient. Do not store a
/// reference to this data.
public func b2World_GetJointEvents(_ worldId: b2WorldId) -> b2JointEvents {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return b2JointEvents()
    }

    let count = world.pointee.jointEvents.count
    let events = b2JointEvents(jointEvents: world.pointee.jointEvents.data, count: count)
    return events
}

/// World id validation. Provides validation for up to 64K allocations.
public func b2World_IsValid(_ id: b2WorldId) -> Bool {
    if id.index1 < 1 || B2_MAX_WORLDS < Int32(id.index1) {
        return false
    }

    let world = b2_worlds + (Int32(id.index1) - 1)

    if Int32(world.pointee.worldId) != Int32(id.index1) - 1 {
        // world is not allocated
        return false
    }

    return id.generation == world.pointee.generation
}

/// Body identifier validation. A valid body exists in a world and is non-null.
/// This can be used to detect orphaned ids. Provides validation for up to 64K allocations.
public func b2Body_IsValid(_ id: b2BodyId) -> Bool {
    if B2_MAX_WORLDS <= Int32(id.world0) {
        // invalid world
        return false
    }

    let world = b2_worlds + Int32(id.world0)
    if world.pointee.worldId != id.world0 {
        // world is free
        return false
    }

    if id.index1 < 1 || world.pointee.bodies.count < id.index1 {
        // invalid index
        return false
    }

    let body = world.pointee.bodies.data! + (id.index1 - 1)
    if body.pointee.setIndex == B2_NULL_INDEX {
        // this was freed
        return false
    }

    B2_ASSERT(body.pointee.localIndex != B2_NULL_INDEX)

    if body.pointee.generation != id.generation {
        // this id is orphaned
        return false
    }

    return true
}

/// Shape identifier validation. Provides validation for up to 64K allocations.
public func b2Shape_IsValid(_ id: b2ShapeId) -> Bool {
    if B2_MAX_WORLDS <= Int32(id.world0) {
        return false
    }

    let world = b2_worlds + Int32(id.world0)
    if world.pointee.worldId != id.world0 {
        // world is free
        return false
    }

    let shapeId = id.index1 - 1
    if shapeId < 0 || world.pointee.shapes.count <= shapeId {
        return false
    }

    let shape = world.pointee.shapes.data! + shapeId
    if shape.pointee.id == B2_NULL_INDEX {
        // shape is free
        return false
    }

    B2_ASSERT(shape.pointee.id == shapeId)

    return id.generation == shape.pointee.generation
}

/// Chain identifier validation. Provides validation for up to 64K allocations.
public func b2Chain_IsValid(_ id: b2ChainId) -> Bool {
    if B2_MAX_WORLDS <= Int32(id.world0) {
        return false
    }

    let world = b2_worlds + Int32(id.world0)
    if world.pointee.worldId != id.world0 {
        // world is free
        return false
    }

    let chainId = id.index1 - 1
    if chainId < 0 || world.pointee.chainShapes.count <= chainId {
        return false
    }

    let chain = world.pointee.chainShapes.data! + chainId
    if chain.pointee.id == B2_NULL_INDEX {
        // chain is free
        return false
    }

    B2_ASSERT(chain.pointee.id == chainId)

    return id.generation == chain.pointee.generation
}

/// Joint identifier validation. Provides validation for up to 64K allocations.
public func b2Joint_IsValid(_ id: b2JointId) -> Bool {
    if B2_MAX_WORLDS <= Int32(id.world0) {
        return false
    }

    let world = b2_worlds + Int32(id.world0)
    if world.pointee.worldId != id.world0 {
        // world is free
        return false
    }

    let jointId = id.index1 - 1
    if jointId < 0 || world.pointee.joints.count <= jointId {
        return false
    }

    let joint = world.pointee.joints.data! + jointId
    if joint.pointee.jointId == B2_NULL_INDEX {
        // joint is free
        return false
    }

    B2_ASSERT(joint.pointee.jointId == jointId)

    return id.generation == joint.pointee.generation
}

/// Contact identifier validation. Provides validation for up to 2^32 allocations.
public func b2Contact_IsValid(_ id: b2ContactId) -> Bool {
    if B2_MAX_WORLDS <= Int32(id.world0) {
        return false
    }

    let world = b2_worlds + Int32(id.world0)
    if world.pointee.worldId != id.world0 {
        // world is free
        return false
    }

    let contactId = id.index1 - 1
    if contactId < 0 || world.pointee.contacts.count <= contactId {
        return false
    }

    let contact = world.pointee.contacts.data! + contactId
    if contact.pointee.contactId == B2_NULL_INDEX {
        // contact is free
        return false
    }

    B2_ASSERT(contact.pointee.contactId == contactId)

    return id.generation == contact.pointee.generation
}

/// Enable/disable sleep. If your application does not need sleeping, you can gain some performance
/// by disabling sleep completely at the world level.
/// @see b2WorldDef
public func b2World_EnableSleeping(_ worldId: b2WorldId, _ flag: Bool) {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    if flag == world.pointee.enableSleep {
        return
    }

    world.pointee.enableSleep = flag

    if flag == false {
        let setCount = world.pointee.solverSets.count
        var i = b2_firstSleepingSet
        while i < setCount {
            let set = b2Array_Get(world.pointee.solverSets, i)
            if set.pointee.bodySims.count > 0 {
                b2WakeSolverSet(world, i)
            }
            i += 1
        }
    }
}

/// Is body sleeping enabled?
public func b2World_IsSleepingEnabled(_ worldId: b2WorldId) -> Bool {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.enableSleep
}

/// Enable/disable constraint warm starting. Advanced feature for testing. Disabling warm starting
/// greatly reduces stability and provides no performance gain.
public func b2World_EnableWarmStarting(_ worldId: b2WorldId, _ flag: Bool) {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.enableWarmStarting = flag
}

/// Is constraint warm starting enabled?
public func b2World_IsWarmStartingEnabled(_ worldId: b2WorldId) -> Bool {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.enableWarmStarting
}

/// Force the solver to use the SSE2 width (4) on AVX2 hardware, for cross-platform determinism.
public func b2World_EnableSSE2Fallback(_ worldId: b2WorldId, _ flag: Bool) {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.simdWidth = flag ? 4 : b2GetSIMDWidth()
}

/// Get the number of awake bodies.
public func b2World_GetAwakeBodyCount(_ worldId: b2WorldId) -> Int32 {
    let world = b2GetWorldFromId(worldId)
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    return awakeSet.pointee.bodySims.count
}

/// Enable/disable continuous collision between dynamic and static bodies. Generally you should keep
/// continuous collision enabled to prevent fast moving objects from going through static objects.
/// The performance gain from disabling continuous collision is minor.
/// @see b2WorldDef
public func b2World_EnableContinuous(_ worldId: b2WorldId, _ flag: Bool) {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.enableContinuous = flag
}

/// Is continuous collision enabled?
public func b2World_IsContinuousEnabled(_ worldId: b2WorldId) -> Bool {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.enableContinuous
}

/// Adjust the restitution threshold. It is recommended not to make this value very small because
/// it will prevent bodies from sleeping. Usually in meters per second.
/// @see b2WorldDef
public func b2World_SetRestitutionThreshold(_ worldId: b2WorldId, _ value: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(value)) else { return }

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.restitutionThreshold = b2ClampFloat(value, 0.0, FLT_MAX)
}

/// Get the the restitution speed threshold. Usually in meters per second.
public func b2World_GetRestitutionThreshold(_ worldId: b2WorldId) -> Float {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.restitutionThreshold
}

/// Set the number of restitution solver iterations.
/// @see B2_MAX_RESTITUTION_ITERATIONS
public func b2World_SetRestitutionIterations(_ worldId: b2WorldId, _ iterations: Int32) {
    guard B2_CHECK_INPUT(iterations >= 0) else { return }

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.restitutionIterations = b2ClampInt(iterations, 0, B2_MAX_RESTITUTION_ITERATIONS)
}

/// Get the number of restitution solver iterations.
public func b2World_GetRestitutionIterations(_ worldId: b2WorldId) -> Int32 {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.restitutionIterations
}

/// Enable full contact propagation in the restitution solver. Expensive. (Experimental)
public func b2World_EnableRestitutionPropagation(_ worldId: b2WorldId, _ flag: Bool) {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.enableRestitutionPropagation = flag
}

/// Is restitution propagation enabled?
public func b2World_IsRestitutionPropagationEnabled(_ worldId: b2WorldId) -> Bool {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.enableRestitutionPropagation
}

/// Adjust the hit event threshold. This controls the collision speed needed to generate a
/// b2ContactHitEvent. Usually in meters per second.
/// @see b2WorldDef::hitEventThreshold
public func b2World_SetHitEventThreshold(_ worldId: b2WorldId, _ value: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(value)) else { return }

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.hitEventThreshold = b2ClampFloat(value, 0.0, FLT_MAX)
}

/// Get the the hit event speed threshold. Usually in meters per second.
public func b2World_GetHitEventThreshold(_ worldId: b2WorldId) -> Float {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.hitEventThreshold
}

/// Adjust contact tuning parameters
/// @param worldId The world id
/// @param hertz The contact stiffness (cycles per second)
/// @param dampingRatio The contact bounciness with 1 being critical damping (non-dimensional)
/// @param pushSpeed The maximum contact constraint push out speed (meters per second)
/// @note Advanced feature
public func b2World_SetContactTuning(_ worldId: b2WorldId, _ hertz: Float, _ dampingRatio: Float, _ pushSpeed: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(pushSpeed)) else { return }

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.contactHertz = b2ClampFloat(hertz, 0.0, FLT_MAX)
    world.pointee.contactDampingRatio = b2ClampFloat(dampingRatio, 0.0, FLT_MAX)
    world.pointee.contactSpeed = b2ClampFloat(pushSpeed, 0.0, FLT_MAX)
}

/// Get contact tuning parameters
public func b2World_GetContactTuning(_ worldId: b2WorldId, _ hertz: inout Float, _ dampingRatio: inout Float, _ pushSpeed: inout Float) {
    let world = b2GetWorldFromId(worldId)
    hertz = world.pointee.contactHertz
    dampingRatio = world.pointee.contactDampingRatio
    pushSpeed = world.pointee.contactSpeed
}

/// Set the contact recycle distance. Contacts within this distance keep their manifold between
/// steps. Zero disables recycling. Usually in meters.
public func b2World_SetContactRecycleDistance(_ worldId: b2WorldId, _ recycleDistance: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(recycleDistance)) else { return }

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.contactRecycleDistance = b2ClampFloat(recycleDistance, 0.0, FLT_MAX)
}

/// Get the contact recycle distance.
public func b2World_GetContactRecycleDistance(_ worldId: b2WorldId) -> Float {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.contactRecycleDistance
}

/// Set the maximum linear speed. Usually in m/s.
public func b2World_SetMaxLinearSpeed(_ worldId: b2WorldId, _ maximumLinearSpeed: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(maximumLinearSpeed) && maximumLinearSpeed > 0.0) else { return }

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    world.pointee.maxLinearSpeed = maximumLinearSpeed
}

/// Get the maximum linear speed. Usually in m/s.
public func b2World_GetMaxLinearSpeed(_ worldId: b2WorldId) -> Float {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.maxLinearSpeed
}

/// Get the current world performance profile. Timers aren't ported: every
/// time is zero.
public func b2World_GetProfile(_ worldId: b2WorldId) -> b2Profile {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.profile
}

/// Get world counters and sizes
public func b2World_GetCounters(_ worldId: b2WorldId) -> b2Counters {
    let world = b2GetWorldFromId(worldId)
    var s = b2Counters()
    s.bodyCount = b2GetIdCount(world.pointee.bodyIdPool)
    s.shapeCount = b2GetIdCount(world.pointee.shapeIdPool)
    s.contactCount = b2GetIdCount(world.pointee.contactIdPool)
    s.jointCount = b2GetIdCount(world.pointee.jointIdPool)
    s.islandCount = b2GetIdCount(world.pointee.islandIdPool)

    let trees = b2Address(of: &world.pointee.broadPhase.trees).base
    let staticTree = trees + Int32(b2_staticBody.rawValue)
    s.staticTreeHeight = b2DynamicTree_GetHeight(staticTree.pointee)

    let dynamicTree = trees + Int32(b2_dynamicBody.rawValue)
    let kinematicTree = trees + Int32(b2_kinematicBody.rawValue)
    s.treeHeight = b2MaxInt(b2DynamicTree_GetHeight(dynamicTree.pointee), b2DynamicTree_GetHeight(kinematicTree.pointee))

    s.stackUsed = b2GetMaxStackAllocation(world.pointee.stack)
    s.byteCount = b2GetByteCount()
    s.taskCount = world.pointee.taskCount

    s.recycledContactCount = 0
    var i: Int32 = 0
    while i < world.pointee.workerCount {
        s.recycledContactCount += world.pointee.taskContexts[i].recycledContactCount
        i += 1
    }

    s.awakeContactCount = 0
    let colors = b2Address(of: &world.pointee.constraintGraph.colors).base
    i = 0
    while i < B2_GRAPH_COLOR_COUNT {
        let color = colors + i
        s.colorCounts[i] = color.pointee.contactSims.count + color.pointee.jointSims.count
        s.awakeContactCount += color.pointee.contactSims.count
        i += 1
    }
    s.awakeContactCount += world.pointee.solverSets[b2_awakeSet].contactSims.count

    return s
}

/// Get the maximum capacity the world has needed, for b2WorldDef::capacity.
public func b2World_GetMaxCapacity(_ worldId: b2WorldId) -> b2Capacity {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.maxCapacity
}

/// Set the user data pointer.
public func b2World_SetUserData(_ worldId: b2WorldId, _ userData: UnsafeMutableRawPointer?) {
    let world = b2GetWorldFromId(worldId)
    world.pointee.userData = userData
}

/// Get the user data pointer.
public func b2World_GetUserData(_ worldId: b2WorldId) -> UnsafeMutableRawPointer? {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.userData
}

/// Set the friction callback. Passing NULL resets to default.
public func b2World_SetFrictionCallback(_ worldId: b2WorldId, _ callback: b2FrictionCallbackFcn?) {
    let world = b2GetWorldFromId(worldId)
    if world.pointee.locked {
        return
    }

    world.pointee.frictionCallback = callback
}

/// Set the restitution callback. Passing NULL resets to default.
public func b2World_SetRestitutionCallback(_ worldId: b2WorldId, _ callback: b2RestitutionCallbackFcn?) {
    let world = b2GetWorldFromId(worldId)
    if world.pointee.locked {
        return
    }

    world.pointee.restitutionCallback = callback
}

/// Set the number of workers, clamped to [1, B2_MAX_WORKERS]. The world's
/// tasks run inline, so the workers run one after another.
public func b2World_SetWorkerCount(_ worldId: b2WorldId, _ count: Int32) {
    guard let world = b2GetUnlockedWorldFromId(worldId) else {
        return
    }

    if count == world.pointee.workerCount {
        return
    }

    b2DestroyWorkerContexts(world)
    world.pointee.workerCount = b2ClampInt(count, 1, B2_MAX_WORKERS)
    b2CreateWorkerContexts(world)
}

/// Get the number of workers.
public func b2World_GetWorkerCount(_ worldId: b2WorldId) -> Int32 {
    guard let world = b2GetUnlockedWorldFromId(worldId) else {
        return 0
    }

    return world.pointee.workerCount
}

// MARK: Queries

private struct WorldQueryContext {
    var world: UnsafeMutablePointer<b2World>
    var fcn: b2OverlapResultCallbackFcn
    var filter: b2QueryFilter
    var userContext: UnsafeMutableRawPointer?
}

private func TreeQueryCallback(_ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?) -> Bool {
    let shapeId = Int32(truncatingIfNeeded: userData)

    let worldContext = context!.assumingMemoryBound(to: WorldQueryContext.self)
    let world = worldContext.pointee.world

    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    if b2ShouldQueryCollide(shape.pointee.filter, worldContext.pointee.filter) == false {
        return true
    }

    let id = b2ShapeId(index1: shapeId + 1, world0: world.pointee.worldId, generation: shape.pointee.generation)
    let result = worldContext.pointee.fcn(id, worldContext.pointee.userContext)
    return result
}

/// Overlap test for all shapes that *potentially* overlap the provided AABB. The AABB is relative
/// to the origin.
public func b2World_OverlapAABB(
    _ worldId: b2WorldId, _ origin: b2Pos, _ aabb: b2AABB, _ filter: b2QueryFilter, _ fcn: b2OverlapResultCallbackFcn,
    _ context: UnsafeMutableRawPointer?
) -> b2TreeStats {
    var treeStats = b2TreeStats()

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return treeStats
    }

    B2_ASSERT(b2IsValidPos(origin))
    B2_ASSERT(b2IsValidAABB(aabb))

    // Lift to a world float box with outward rounding so the conservative tree test never misses
    let worldBox = b2OffsetAABB(aabb, origin)

    var worldContext = WorldQueryContext(world: world, fcn: fcn, filter: filter, userContext: context)

    withUnsafeMutablePointer(to: &worldContext) { worldContext in
        var i: Int32 = 0
        while i < Int32(b2_bodyTypeCount.rawValue) {
            let treeResult = b2DynamicTree_OverlapAABB(world.pointee.broadPhase.trees[i], worldBox, filter.maskBits) {
                TreeQueryCallback($0, $1, UnsafeMutableRawPointer(worldContext))
            }

            treeStats.nodeVisits += treeResult.nodeVisits
            treeStats.leafVisits += treeResult.leafVisits
            i += 1
        }
    }

    return treeStats
}

private struct WorldOverlapContext {
    var world: UnsafeMutablePointer<b2World>
    var fcn: b2OverlapResultCallbackFcn
    var filter: b2QueryFilter
    var proxy: UnsafePointer<b2ShapeProxy>
    var origin: b2Pos
    var userContext: UnsafeMutableRawPointer?
}

private func TreeOverlapCallback(_ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?) -> Bool {
    let shapeId = Int32(truncatingIfNeeded: userData)

    let worldContext = context!.assumingMemoryBound(to: WorldOverlapContext.self)
    let world = worldContext.pointee.world

    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    if b2ShouldQueryCollide(shape.pointee.filter, worldContext.pointee.filter) == false {
        return true
    }

    // Re-center on the query origin so the distance test stays in float precision far from the world origin
    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    let transform = b2ToRelativeTransform(b2GetBodyTransformQuick(world, body), worldContext.pointee.origin)

    var input = b2DistanceInput()
    input.proxyA = worldContext.pointee.proxy.pointee
    input.proxyB = b2MakeShapeDistanceProxy(shape)
    input.transform = transform
    input.useRadii = true

    var cache = b2SimplexCache()
    let output = b2ComputeShapeDistance(input, &cache, nil, 0)

    let tolerance: Float = 0.1 * B2_LINEAR_SLOP
    if output.distance > tolerance {
        return true
    }

    let id = b2ShapeId(index1: shape.pointee.id + 1, world0: world.pointee.worldId, generation: shape.pointee.generation)
    let result = worldContext.pointee.fcn(id, worldContext.pointee.userContext)
    return result
}

/// Overlap test for all shapes that overlap the provided shape proxy. The proxy is relative to the
/// origin.
public func b2World_OverlapShape(
    _ worldId: b2WorldId, _ origin: b2Pos, _ proxy: b2ShapeProxy, _ filter: b2QueryFilter, _ fcn: b2OverlapResultCallbackFcn,
    _ context: UnsafeMutableRawPointer?
) -> b2TreeStats {
    var treeStats = b2TreeStats()

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return treeStats
    }

    B2_ASSERT(b2IsValidPos(origin))

    var proxy = proxy

    // Relative box lifted to world float with outward rounding, conservative for the tree
    let aabb = proxy.points.withUnsafeBufferPointer {
        b2OffsetAABB(b2MakeAABB($0.baseAddress!, proxy.count, proxy.radius), origin)
    }

    withUnsafePointer(to: &proxy) { proxy in
        var worldContext = WorldOverlapContext(
            world: world, fcn: fcn, filter: filter, proxy: proxy, origin: origin, userContext: context
        )

        withUnsafeMutablePointer(to: &worldContext) { worldContext in
            var i: Int32 = 0
            while i < Int32(b2_bodyTypeCount.rawValue) {
                let treeResult = b2DynamicTree_OverlapAABB(world.pointee.broadPhase.trees[i], aabb, filter.maskBits) {
                    TreeOverlapCallback($0, $1, UnsafeMutableRawPointer(worldContext))
                }

                treeStats.nodeVisits += treeResult.nodeVisits
                treeStats.leafVisits += treeResult.leafVisits
                i += 1
            }
        }
    }

    return treeStats
}

private struct WorldRayCastContext {
    var world: UnsafeMutablePointer<b2World>
    var fcn: b2CastResultCallbackFcn
    var filter: b2QueryFilter
    var fraction: Float
    var origin: b2Pos
    var userContext: UnsafeMutableRawPointer?
}

private func RayCastCallback(
    _ input: b2RayCastInput, _ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?
) -> Float {
    let shapeId = Int32(truncatingIfNeeded: userData)

    let worldContext = context!.assumingMemoryBound(to: WorldRayCastContext.self)
    let world = worldContext.pointee.world

    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    if b2ShouldQueryCollide(shape.pointee.filter, worldContext.pointee.filter) == false {
        return input.maxFraction
    }

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    let bodyTransform = b2GetBodyTransformQuick(world, body)
    let transform = b2ToRelativeTransform(bodyTransform, worldContext.pointee.origin)

    var localInput = input
    localInput.origin = b2Vec2_zero
    let output = b2RayCastShape(localInput, shape, transform)

    if output.hit {
        let id = b2ShapeId(index1: shapeId + 1, world0: world.pointee.worldId, generation: shape.pointee.generation)
        let point = b2OffsetPos(worldContext.pointee.origin, output.point)
        let fraction = worldContext.pointee.fcn(id, point, output.normal, output.fraction, worldContext.pointee.userContext)

        // The user may return -1 to skip this shape
        if 0.0 <= fraction && fraction <= 1.0 {
            worldContext.pointee.fraction = fraction
        }

        return fraction
    }

    return input.maxFraction
}

/// Cast a ray into the world to collect shapes in the path of the ray. Your callback function
/// controls whether you get the closest point, any point, or n-points.
/// @note The callback function may receive shapes in any order
/// @param worldId The world to cast the ray against
/// @param origin The start point of the ray
/// @param translation The translation of the ray from the start point to the end point
/// @param filter Contains bit flags to filter unwanted shapes from the results
/// @param fcn A user implemented callback function
/// @param context A user context that is passed along to the callback function
/// @return traversal performance counters
public func b2World_CastRay(
    _ worldId: b2WorldId, _ origin: b2Pos, _ translation: b2Vec2, _ filter: b2QueryFilter, _ fcn: b2CastResultCallbackFcn,
    _ context: UnsafeMutableRawPointer?
) -> b2TreeStats {
    var treeStats = b2TreeStats()

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return treeStats
    }

    B2_ASSERT(b2IsValidPos(origin))
    B2_ASSERT(b2IsValidVec2(translation))

    // Tree traversal sees the origin truncated to float, displacing the ray by up to one
    // coordinate ULP, a graze sized miss tolerance at extreme range. Per-shape casts
    // re-difference against the full precision origin carried on the context.
    var input = b2RayCastInput(origin: b2ToVec2(origin), translation: translation, maxFraction: 1.0)

    var worldContext = WorldRayCastContext(world: world, fcn: fcn, filter: filter, fraction: 1.0, origin: origin, userContext: context)

    withUnsafeMutablePointer(to: &worldContext) { worldContext in
        var i: Int32 = 0
        while i < Int32(b2_bodyTypeCount.rawValue) {
            let treeResult = b2DynamicTree_CastRay(world.pointee.broadPhase.trees[i], input, filter.maskBits) {
                RayCastCallback($0, $1, $2, UnsafeMutableRawPointer(worldContext))
            }
            treeStats.nodeVisits += treeResult.nodeVisits
            treeStats.leafVisits += treeResult.leafVisits

            if worldContext.pointee.fraction == 0.0 {
                break
            }

            input.maxFraction = worldContext.pointee.fraction
            i += 1
        }
    }

    return treeStats
}

// This callback finds the closest hit. This is the most common callback used in games.
private func b2RayCastClosestFcn(
    _ shapeId: b2ShapeId, _ point: b2Pos, _ normal: b2Vec2, _ fraction: Float, _ context: UnsafeMutableRawPointer?
) -> Float {
    // Ignore initial overlap
    if fraction == 0.0 {
        return -1.0
    }

    let rayResult = context!.assumingMemoryBound(to: b2RayResult.self)
    rayResult.pointee.shapeId = shapeId
    rayResult.pointee.point = point
    rayResult.pointee.normal = normal
    rayResult.pointee.fraction = fraction
    rayResult.pointee.hit = true
    return fraction
}

/// Cast a ray into the world to collect the closest hit. This is a convenience function. Ignores
/// initial overlap. This is less general than b2World_CastRay() and does not allow for custom
/// filtering.
public func b2World_CastRayClosest(_ worldId: b2WorldId, _ origin: b2Pos, _ translation: b2Vec2, _ filter: b2QueryFilter) -> b2RayResult {
    var result = b2RayResult()

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return result
    }

    B2_ASSERT(b2IsValidPos(origin))
    B2_ASSERT(b2IsValidVec2(translation))

    var input = b2RayCastInput(origin: b2ToVec2(origin), translation: translation, maxFraction: 1.0)

    withUnsafeMutablePointer(to: &result) { result in
        var worldContext = WorldRayCastContext(
            world: world, fcn: { a, b, c, d, e in b2RayCastClosestFcn(a, b, c, d, e) }, filter: filter, fraction: 1.0, origin: origin,
            userContext: UnsafeMutableRawPointer(result)
        )

        withUnsafeMutablePointer(to: &worldContext) { worldContext in
            var i: Int32 = 0
            while i < Int32(b2_bodyTypeCount.rawValue) {
                let treeResult = b2DynamicTree_CastRay(world.pointee.broadPhase.trees[i], input, filter.maskBits) {
                    RayCastCallback($0, $1, $2, UnsafeMutableRawPointer(worldContext))
                }
                result.pointee.nodeVisits += treeResult.nodeVisits
                result.pointee.leafVisits += treeResult.leafVisits

                if worldContext.pointee.fraction == 0.0 {
                    break
                }

                input.maxFraction = worldContext.pointee.fraction
                i += 1
            }
        }
    }

    return result
}

private struct WorldShapeCastContext {
    var world: UnsafeMutablePointer<b2World>
    var fcn: b2CastResultCallbackFcn
    var filter: b2QueryFilter
    var fraction: Float
    var origin: b2Pos
    // origin relative input
    var input: b2ShapeCastInput
    var userContext: UnsafeMutableRawPointer?
}

private func ShapeCastCallback(
    _ input: b2BoxCastInput, _ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?
) -> Float {
    let shapeId = Int32(truncatingIfNeeded: userData)

    let worldContext = context!.assumingMemoryBound(to: WorldShapeCastContext.self)
    let world = worldContext.pointee.world

    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    if b2ShouldQueryCollide(shape.pointee.filter, worldContext.pointee.filter) == false {
        return input.maxFraction
    }

    // Rebuild from the origin relative input, taking only the advancing fraction from the tree.
    // The tree input is world float and would lose the cast far from the origin.
    var localInput = worldContext.pointee.input
    localInput.maxFraction = input.maxFraction

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    let transform = b2GetBodyTransformQuick(world, body)
    let localTransform = b2ToRelativeTransform(transform, worldContext.pointee.origin)

    let output = b2ShapeCastShape(localInput, shape, localTransform)

    if output.hit {
        let id = b2ShapeId(index1: shapeId + 1, world0: world.pointee.worldId, generation: shape.pointee.generation)

        let point = b2OffsetPos(worldContext.pointee.origin, output.point)
        let fraction = worldContext.pointee.fcn(id, point, output.normal, output.fraction, worldContext.pointee.userContext)

        // The user may return -1 to skip this shape
        if 0.0 <= fraction && fraction <= 1.0 {
            worldContext.pointee.fraction = fraction
        }

        return fraction
    }

    return input.maxFraction
}

/// Cast a shape through the world. Similar to a cast ray except that a shape is cast instead of a
/// point. The proxy is relative to the origin.
/// @see b2World_CastRay
public func b2World_CastShape(
    _ worldId: b2WorldId, _ origin: b2Pos, _ proxy: b2ShapeProxy, _ translation: b2Vec2, _ filter: b2QueryFilter,
    _ fcn: b2CastResultCallbackFcn, _ context: UnsafeMutableRawPointer?
) -> b2TreeStats {
    var treeStats = b2TreeStats()

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return treeStats
    }

    B2_ASSERT(b2IsValidPos(origin))
    B2_ASSERT(b2IsValidVec2(translation))

    var worldContext = WorldShapeCastContext(
        world: world, fcn: fcn, filter: b2QueryFilter(), fraction: 0, origin: b2Pos(), input: b2ShapeCastInput(),
        userContext: nil
    )
    worldContext.world = world
    worldContext.fcn = fcn
    worldContext.filter = filter
    worldContext.fraction = 1.0
    worldContext.origin = origin
    worldContext.input.proxy = proxy
    worldContext.input.translation = translation
    worldContext.input.maxFraction = 1.0
    worldContext.userContext = context

    // Create a conservative world space box from the proxy and origin.
    let localBox = proxy.points.withUnsafeBufferPointer { b2MakeAABB($0.baseAddress!, proxy.count, proxy.radius) }
    let box = b2OffsetAABB(localBox, origin)
    var treeInput = b2BoxCastInput(box: box, translation: translation, maxFraction: 1.0)

    withUnsafeMutablePointer(to: &worldContext) { worldContext in
        var i: Int32 = 0
        while i < Int32(b2_bodyTypeCount.rawValue) {
            let treeResult = b2DynamicTree_CastBox(world.pointee.broadPhase.trees[i], treeInput, filter.maskBits) {
                ShapeCastCallback($0, $1, $2, UnsafeMutableRawPointer(worldContext))
            }
            treeStats.nodeVisits += treeResult.nodeVisits
            treeStats.leafVisits += treeResult.leafVisits

            if worldContext.pointee.fraction == 0.0 {
                break
            }

            treeInput.maxFraction = worldContext.pointee.fraction
            i += 1
        }
    }

    return treeStats
}

private struct WorldMoverCastContext {
    var world: UnsafeMutablePointer<b2World>
    var filter: b2QueryFilter
    var fraction: Float
    var origin: b2Pos
    // origin relative input
    var input: b2ShapeCastInput
}

private func MoverCastCallback(
    _ input: b2BoxCastInput, _ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?
) -> Float {
    let shapeId = Int32(truncatingIfNeeded: userData)
    let worldContext = context!.assumingMemoryBound(to: WorldMoverCastContext.self)
    let world = worldContext.pointee.world

    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    if b2ShouldQueryCollide(shape.pointee.filter, worldContext.pointee.filter) == false {
        return worldContext.pointee.fraction
    }

    // Rebuild from the origin relative input, taking only the advancing fraction from the tree
    var localInput = worldContext.pointee.input
    localInput.maxFraction = input.maxFraction

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    let bodyTransform = b2GetBodyTransformQuick(world, body)
    let transform = b2ToRelativeTransform(bodyTransform, worldContext.pointee.origin)

    let output = b2ShapeCastShape(localInput, shape, transform)
    if output.fraction == 0.0 {
        // Ignore overlapping shapes
        return worldContext.pointee.fraction
    }

    worldContext.pointee.fraction = output.fraction
    return output.fraction
}

/// Cast a capsule mover through the world. This is a special shape cast that handles sliding along
/// other shapes while reducing clipping. The mover is relative to the origin.
public func b2World_CastMover(
    _ worldId: b2WorldId, _ origin: b2Pos, _ mover: b2Capsule, _ translation: b2Vec2, _ filter: b2QueryFilter
) -> Float {
    B2_ASSERT(b2IsValidPos(origin))
    B2_ASSERT(b2IsValidVec2(translation))
    B2_ASSERT(mover.radius > 2.0 * B2_LINEAR_SLOP)

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return 1.0
    }

    var worldContext = WorldMoverCastContext(
        world: world, filter: b2QueryFilter(), fraction: 0, origin: b2Pos(), input: b2ShapeCastInput()
    )
    worldContext.world = world
    worldContext.filter = filter
    worldContext.fraction = 1.0
    worldContext.origin = origin
    worldContext.input.proxy.points[0] = mover.center1
    worldContext.input.proxy.points[1] = mover.center2
    worldContext.input.proxy.count = 2
    worldContext.input.proxy.radius = mover.radius
    worldContext.input.translation = translation
    worldContext.input.maxFraction = 1.0
    worldContext.input.canEncroach = true

    // Bound the capsule in origin relative space then lift to a conservative world float box
    var centers = FixedArray2(mover.center1, mover.center2)
    let box = withUnsafePointer(to: &centers.storage) {
        b2OffsetAABB(b2MakeAABB(UnsafeRawPointer($0).assumingMemoryBound(to: b2Vec2.self), 2, mover.radius), origin)
    }
    var treeInput = b2BoxCastInput(box: box, translation: translation, maxFraction: 1.0)

    withUnsafeMutablePointer(to: &worldContext) { worldContext in
        var i: Int32 = 0
        while i < Int32(b2_bodyTypeCount.rawValue) {
            _ = b2DynamicTree_CastBox(world.pointee.broadPhase.trees[i], treeInput, filter.maskBits) {
                MoverCastCallback($0, $1, $2, UnsafeMutableRawPointer(worldContext))
            }

            if worldContext.pointee.fraction == 0.0 {
                break
            }

            treeInput.maxFraction = worldContext.pointee.fraction
            i += 1
        }
    }

    return worldContext.fraction
}

private struct WorldMoverContext {
    var world: UnsafeMutablePointer<b2World>
    var fcn: b2PlaneResultCallbackFcn
    var filter: b2QueryFilter
    var mover: b2Capsule
    var origin: b2Pos
    var userContext: UnsafeMutableRawPointer?
}

private func TreeCollideCallback(_ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?) -> Bool {
    let shapeId = Int32(truncatingIfNeeded: userData)
    let worldContext = context!.assumingMemoryBound(to: WorldMoverContext.self)
    let world = worldContext.pointee.world

    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    if b2ShouldQueryCollide(shape.pointee.filter, worldContext.pointee.filter) == false {
        return true
    }

    // Re-center on the query origin, the mover and the resulting planes are origin relative
    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    let transform = b2ToRelativeTransform(b2GetBodyTransformQuick(world, body), worldContext.pointee.origin)

    var result = b2CollideMover(worldContext.pointee.mover, shape, transform)

    // todo handle deep overlap
    if result.hit && b2IsNormalized(result.plane.normal) {
        let id = b2ShapeId(index1: shape.pointee.id + 1, world0: world.pointee.worldId, generation: shape.pointee.generation)
        return withUnsafePointer(to: &result) { worldContext.pointee.fcn(id, $0, worldContext.pointee.userContext) }
    }

    return true
}

// It is tempting to use a shape proxy for the mover, but this makes handling deep overlap difficult and the generality may
// not be worth it.
/// Collide a capsule mover with the world, gathering collision planes that can be fed to
/// b2SolvePlanes. Useful for kinematic character movement. The mover is relative to the origin.
public func b2World_CollideMover(
    _ worldId: b2WorldId, _ origin: b2Pos, _ mover: b2Capsule, _ filter: b2QueryFilter, _ fcn: b2PlaneResultCallbackFcn,
    _ context: UnsafeMutableRawPointer?
) {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    B2_ASSERT(b2IsValidPos(origin))

    let r = b2Vec2(x: mover.radius, y: mover.radius)

    // Relative box lifted to world float with outward rounding, conservative for the tree
    var relBox = b2AABB()
    relBox.lowerBound = b2Sub(b2Min(mover.center1, mover.center2), r)
    relBox.upperBound = b2Add(b2Max(mover.center1, mover.center2), r)
    let aabb = b2OffsetAABB(relBox, origin)

    var worldContext = WorldMoverContext(world: world, fcn: fcn, filter: filter, mover: mover, origin: origin, userContext: context)

    withUnsafeMutablePointer(to: &worldContext) { worldContext in
        var i: Int32 = 0
        while i < Int32(b2_bodyTypeCount.rawValue) {
            _ = b2DynamicTree_OverlapAABB(world.pointee.broadPhase.trees[i], aabb, filter.maskBits) {
                TreeCollideCallback($0, $1, UnsafeMutableRawPointer(worldContext))
            }
            i += 1
        }
    }
}

/// Register the custom filter callback. This is optional.
public func b2World_SetCustomFilterCallback(_ worldId: b2WorldId, _ fcn: b2CustomFilterCallbackFcn?, _ context: UnsafeMutableRawPointer?) {
    let world = b2GetWorldFromId(worldId)
    world.pointee.customFilterFcn = fcn
    world.pointee.customFilterContext = context
}

/// Register the contact response callback, which Box2D's C library doesn't have. This is optional;
/// without it contacts move both bodies, as in C.
public func b2World_SetContactResponseCallback(
    _ worldId: b2WorldId, _ fcn: b2ContactResponseCallbackFcn?, _ context: UnsafeMutableRawPointer?
) {
    let world = b2GetWorldFromId(worldId)
    world.pointee.contactResponseFcn = fcn
    world.pointee.contactResponseContext = context
}

/// Whether a contact moves the body of `shape`.
func b2ContactMovesBody(_ world: UnsafeMutablePointer<b2World>, _ shape: UnsafeMutablePointer<b2Shape>, _ other: UnsafeMutablePointer<b2Shape>) -> Bool {
    guard let contactResponseFcn = world.pointee.contactResponseFcn else { return true }
    let id = b2ShapeId(index1: shape.pointee.id + 1, world0: world.pointee.worldId, generation: shape.pointee.generation)
    let otherId = b2ShapeId(index1: other.pointee.id + 1, world0: world.pointee.worldId, generation: other.pointee.generation)
    return contactResponseFcn(id, otherId, world.pointee.contactResponseContext)
}

/// Gives a body that a contact doesn't move infinite mass in it. Not in C.
func b2ApplyContactResponse(_ world: UnsafeMutablePointer<b2World>, _ contactSim: UnsafeMutablePointer<b2ContactSim>) {
    guard world.pointee.contactResponseFcn != nil else { return }
    let shapeA = b2Array_Get(world.pointee.shapes, contactSim.pointee.shapeIdA)
    let shapeB = b2Array_Get(world.pointee.shapes, contactSim.pointee.shapeIdB)
    if b2ContactMovesBody(world, shapeA, shapeB) == false {
        contactSim.pointee.invMassA = 0.0
        contactSim.pointee.invIA = 0.0
    }
    if b2ContactMovesBody(world, shapeB, shapeA) == false {
        contactSim.pointee.invMassB = 0.0
        contactSim.pointee.invIB = 0.0
    }
}

/// Register the pre-solve callback. This is optional.
public func b2World_SetPreSolveCallback(
    _ worldId: b2WorldId, _ preSolveFcn: b2PreSolveCallbackFcn?, _ preContinuousFcn: b2PreContinuousCallbackFcn?,
    _ context: UnsafeMutableRawPointer?
) {
    let world = b2GetWorldFromId(worldId)
    world.pointee.preSolveFcn = preSolveFcn
    world.pointee.preContinuousFcn = preContinuousFcn
    world.pointee.preSolveContext = context
}

/// Set the gravity vector for the entire world. Box2D has no concept of an up direction and this
/// is left as a decision for the application. Usually in m/s^2.
/// @see b2WorldDef
public func b2World_SetGravity(_ worldId: b2WorldId, _ gravity: b2Vec2) {
    guard B2_CHECK_INPUT(b2IsValidVec2(gravity)) else { return }

    let world = b2GetWorldFromId(worldId)
    world.pointee.gravity = gravity
}

/// Get the gravity vector
public func b2World_GetGravity(_ worldId: b2WorldId) -> b2Vec2 {
    let world = b2GetWorldFromId(worldId)
    return world.pointee.gravity
}

// MARK: Explosion

private struct ExplosionContext {
    var world: UnsafeMutablePointer<b2World>
    var position: b2Pos
    var radius: Float
    var falloff: Float
    var impulsePerLength: Float
}

private func ExplosionCallback(_ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?) -> Bool {
    let shapeId = Int32(truncatingIfNeeded: userData)
    let explosionContext = context!.assumingMemoryBound(to: ExplosionContext.self)
    let world = explosionContext.pointee.world

    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    B2_ASSERT(body.pointee.type == b2_dynamicBody)

    let xf = b2GetBodyTransformQuick(world, body)

    // Re-center the explosion into the shape local frame so distance and direction stay precise
    // far from the origin. Everything below runs in that near-origin frame.
    var localPosition = b2InvTransformWorldPoint(xf, explosionContext.pointee.position)

    var input = b2DistanceInput()
    input.proxyA = b2MakeShapeDistanceProxy(shape)
    input.proxyB = b2MakeProxy(&localPosition, 1, 0.0)
    input.transform = b2Transform_identity
    input.useRadii = true

    var cache = b2SimplexCache()
    let output = b2ComputeShapeDistance(input, &cache, nil, 0)

    let radius = explosionContext.pointee.radius
    let falloff = explosionContext.pointee.falloff
    if output.distance > radius + falloff {
        return true
    }

    b2WakeBody(world, body)

    if body.pointee.setIndex != b2_awakeSet {
        return true
    }

    var closestPoint = output.pointA
    if output.distance == 0.0 {
        closestPoint = b2GetShapeCentroid(shape)
    }

    var direction = b2Sub(closestPoint, localPosition)
    if b2LengthSquared(direction) > 100.0 * FLT_EPSILON * FLT_EPSILON {
        direction = b2Normalize(direction)
    } else {
        direction = b2Vec2(x: 1.0, y: 0.0)
    }

    let localLine = b2LeftPerp(direction)
    let perimeter = b2GetShapeProjectedPerimeter(shape, localLine)
    var scale: Float = 1.0
    if output.distance > radius && falloff > 0.0 {
        scale = b2ClampFloat((radius + falloff - output.distance) / falloff, 0.0, 1.0)
    }

    let magnitude = explosionContext.pointee.impulsePerLength * perimeter * scale
    let impulse = b2MulSV(magnitude, b2RotateVector(xf.q, direction))

    let localIndex = body.pointee.localIndex
    let set = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let state = b2Array_Get(set.pointee.bodyStates, localIndex)
    let bodySim = b2Array_Get(set.pointee.bodySims, localIndex)
    state.pointee.linearVelocity = b2MulAdd(state.pointee.linearVelocity, bodySim.pointee.invMass, impulse)

    // Lever arm from the center of mass to the closest point, rotated to world
    let r = b2RotateVector(xf.q, b2Sub(closestPoint, bodySim.pointee.localCenter))
    state.pointee.angularVelocity += bodySim.pointee.invInertia * b2Cross(r, impulse)

    return true
}

/// Apply a radial explosion
/// @param worldId The world id
/// @param explosionDef The explosion definition
public func b2World_Explode(_ worldId: b2WorldId, _ explosionDef: b2ExplosionDef) {
    let maskBits = explosionDef.maskBits
    let position = explosionDef.position
    let radius = explosionDef.radius
    let falloff = explosionDef.falloff
    let impulsePerLength = explosionDef.impulsePerLength

    guard B2_CHECK_INPUT(b2IsValidPos(position)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(radius) && radius >= 0.0) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(falloff) && falloff >= 0.0) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(impulsePerLength)) else { return }

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    var explosionContext = ExplosionContext(
        world: world, position: position, radius: radius, falloff: falloff, impulsePerLength: impulsePerLength
    )

    // The broad-phase tree is float, so translate a local query box out to world with outward rounding
    let extent = radius + falloff
    let localBox = b2AABB(lowerBound: b2Vec2(x: -extent, y: -extent), upperBound: b2Vec2(x: extent, y: extent))
    let aabb = b2OffsetAABB(localBox, position)

    withUnsafeMutablePointer(to: &explosionContext) { explosionContext in
        _ = b2DynamicTree_OverlapAABB(world.pointee.broadPhase.trees[Int32(b2_dynamicBody.rawValue)], aabb, maskBits) {
            ExplosionCallback($0, $1, UnsafeMutableRawPointer(explosionContext))
        }
    }
}

// This is for internal testing. Not optimized.
/// Rebuild the static tree. This is for testing.
public func b2World_RebuildStaticTree(_ worldId: b2WorldId) {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    let staticTree = b2Address(of: &world.pointee.broadPhase.trees).base + Int32(b2_staticBody.rawValue)

    // Moved proxies must retain the flag in the rebuild.
    var movedCount: Int32 = 0
    var movedProxies: UnsafeMutablePointer<Int32>? = nil
    let proxyCount = b2DynamicTree_GetProxyCount(staticTree.pointee)
    if b2HasTreeMoved(staticTree.pointee) {
        movedProxies = B2_ALLOC_ARRAY(proxyCount, Int32.self)
        movedCount = b2DynamicTree_GatherMovedProxies(staticTree.pointee, movedProxies!)
    }

    _ = b2DynamicTree_Rebuild(&staticTree.pointee, true)

    var i: Int32 = 0
    while i < movedCount {
        b2DynamicTree_MarkProxyMovedSerial(&staticTree.pointee, movedProxies![i])
        i += 1
    }

    if movedProxies != nil {
        B2_FREE_ARRAY(movedProxies, proxyCount, Int32.self)
    }
}

// MARK: Validation

// C's `#if B2_ENABLE_VALIDATION` versions, which return at once when
// validation is off, as C's empty versions.

// This validates island graph connectivity for each body
func b2ValidateConnectivity(_ world: UnsafeMutablePointer<b2World>) {
    if B2_ENABLE_VALIDATION == false {
        return
    }

    let bodyCapacity = world.pointee.bodies.count

    var bodyIndex: Int32 = 0
    while bodyIndex < bodyCapacity {
        defer { bodyIndex += 1 }

        let body = world.pointee.bodies.data! + bodyIndex
        if body.pointee.id == B2_NULL_INDEX {
            b2ValidateFreeId(world.pointee.bodyIdPool, bodyIndex)
            continue
        }

        b2ValidateUsedId(world.pointee.bodyIdPool, bodyIndex)

        B2_ASSERT(bodyIndex == body.pointee.id)

        // Need to get the root island because islands are not merged until the next time step
        let bodyIslandId = body.pointee.islandId
        let bodySetIndex = body.pointee.setIndex

        var contactKey = body.pointee.headContactKey
        while contactKey != B2_NULL_INDEX {
            let contactId = contactKey >> 1
            let edgeIndex = contactKey & 1

            let contact = b2Array_Get(world.pointee.contacts, contactId)

            let touching = (contact.pointee.flags & b2_contactTouchingFlag) != 0
            if touching {
                if bodySetIndex != b2_staticSet {
                    let contactIslandId = contact.pointee.islandId
                    B2_ASSERT(contactIslandId == bodyIslandId)
                }
            } else {
                B2_ASSERT(contact.pointee.islandId == B2_NULL_INDEX)
            }

            contactKey = contact.pointee.edges[edgeIndex].nextKey
        }

        var jointKey = body.pointee.headJointKey
        while jointKey != B2_NULL_INDEX {
            let jointId = jointKey >> 1
            let edgeIndex = jointKey & 1

            let joint = b2Array_Get(world.pointee.joints, jointId)

            let otherEdgeIndex = edgeIndex ^ 1

            let otherBody = b2Array_Get(world.pointee.bodies, joint.pointee.edges[otherEdgeIndex].bodyId)

            if bodySetIndex == b2_disabledSet || otherBody.pointee.setIndex == b2_disabledSet {
                B2_ASSERT(joint.pointee.islandId == B2_NULL_INDEX)
            } else if bodySetIndex == b2_staticSet {
                // Intentional nesting
                if otherBody.pointee.setIndex == b2_staticSet {
                    B2_ASSERT(joint.pointee.islandId == B2_NULL_INDEX)
                }
            } else if body.pointee.type != b2_dynamicBody && otherBody.pointee.type != b2_dynamicBody {
                B2_ASSERT(joint.pointee.islandId == B2_NULL_INDEX)
            } else {
                let jointIslandId = joint.pointee.islandId
                B2_ASSERT(jointIslandId == bodyIslandId)
            }

            jointKey = joint.pointee.edges[edgeIndex].nextKey
        }
    }
}

// Validates solver sets, but not island connectivity
func b2ValidateSolverSets(_ world: UnsafeMutablePointer<b2World>) {
    if B2_ENABLE_VALIDATION == false {
        return
    }

    B2_ASSERT(b2GetIdCapacity(world.pointee.bodyIdPool) == world.pointee.bodies.count)
    B2_ASSERT(b2GetIdCapacity(world.pointee.contactIdPool) == world.pointee.contacts.count)
    B2_ASSERT(b2GetIdCapacity(world.pointee.jointIdPool) == world.pointee.joints.count)
    B2_ASSERT(b2GetIdCapacity(world.pointee.islandIdPool) == world.pointee.islands.count)
    B2_ASSERT(b2GetIdCapacity(world.pointee.solverSetIdPool) == world.pointee.solverSets.count)

    var activeSetCount: Int32 = 0
    var totalBodyCount: Int32 = 0
    var totalJointCount: Int32 = 0
    var totalContactCount: Int32 = 0
    var totalIslandCount: Int32 = 0

    // Validate all solver sets
    let setCount = world.pointee.solverSets.count
    var setIndex: Int32 = 0
    while setIndex < setCount {
        defer { setIndex += 1 }

        let set = world.pointee.solverSets.data! + setIndex
        if set.pointee.setIndex != B2_NULL_INDEX {
            activeSetCount += 1

            if setIndex == b2_staticSet {
                B2_ASSERT(set.pointee.contactSims.count == 0)
                B2_ASSERT(set.pointee.islandSims.count == 0)
                B2_ASSERT(set.pointee.bodyStates.count == 0)
            } else if setIndex == b2_disabledSet {
                B2_ASSERT(set.pointee.islandSims.count == 0)
                B2_ASSERT(set.pointee.bodyStates.count == 0)
            } else if setIndex == b2_awakeSet {
                B2_ASSERT(set.pointee.bodySims.count == set.pointee.bodyStates.count)
                B2_ASSERT(set.pointee.jointSims.count == 0)
            } else {
                B2_ASSERT(set.pointee.bodyStates.count == 0)
            }

            // Validate bodies
            do {
                B2_ASSERT(set.pointee.bodySims.count >= 0)
                totalBodyCount += set.pointee.bodySims.count
                var i: Int32 = 0
                while i < set.pointee.bodySims.count {
                    let bodySim = set.pointee.bodySims.data! + i

                    let bodyId = bodySim.pointee.bodyId
                    B2_ASSERT(0 <= bodyId && bodyId < world.pointee.bodies.count)
                    let body = world.pointee.bodies.data! + bodyId
                    B2_ASSERT(body.pointee.setIndex == setIndex)
                    B2_ASSERT(body.pointee.localIndex == i)

                    let syncedFlags = body.pointee.flags & ~(b2_isFast | b2_bodyTransientFlags)
                    B2_ASSERT((bodySim.pointee.flags & syncedFlags) == syncedFlags)

                    if let bodyState = b2GetBodyState(world, body) {
                        B2_ASSERT((bodyState.pointee.flags & syncedFlags) == syncedFlags)
                    }

                    if body.pointee.type == b2_dynamicBody {
                        B2_ASSERT((body.pointee.flags & b2_dynamicFlag) != 0)
                    }

                    if setIndex == b2_disabledSet {
                        B2_ASSERT(body.pointee.headContactKey == B2_NULL_INDEX)
                    }

                    // Validate body shapes
                    var prevShapeId = B2_NULL_INDEX
                    var shapeId = body.pointee.headShapeId
                    while shapeId != B2_NULL_INDEX {
                        let shape = b2Array_Get(world.pointee.shapes, shapeId)
                        B2_ASSERT(shape.pointee.id == shapeId)
                        B2_ASSERT(shape.pointee.prevShapeId == prevShapeId)

                        if setIndex == b2_disabledSet {
                            B2_ASSERT(shape.pointee.proxyKey == B2_NULL_INDEX)
                        } else if setIndex == b2_staticSet {
                            B2_ASSERT(B2_PROXY_TYPE(shape.pointee.proxyKey) == b2_staticBody)
                        } else {
                            let proxyType = B2_PROXY_TYPE(shape.pointee.proxyKey)
                            B2_ASSERT(proxyType == b2_kinematicBody || proxyType == b2_dynamicBody)
                        }

                        prevShapeId = shapeId
                        shapeId = shape.pointee.nextShapeId
                    }

                    // Validate body contacts
                    var contactKey = body.pointee.headContactKey
                    while contactKey != B2_NULL_INDEX {
                        let contactId = contactKey >> 1
                        let edgeIndex = contactKey & 1

                        let contact = b2Array_Get(world.pointee.contacts, contactId)
                        B2_ASSERT(contact.pointee.setIndex != b2_staticSet)
                        B2_ASSERT(contact.pointee.edges[0].bodyId == bodyId || contact.pointee.edges[1].bodyId == bodyId)
                        contactKey = contact.pointee.edges[edgeIndex].nextKey
                    }

                    // Validate body joints
                    var jointKey = body.pointee.headJointKey
                    while jointKey != B2_NULL_INDEX {
                        let jointId = jointKey >> 1
                        let edgeIndex = jointKey & 1

                        let joint = b2Array_Get(world.pointee.joints, jointId)

                        let otherEdgeIndex = edgeIndex ^ 1

                        let otherBody = b2Array_Get(world.pointee.bodies, joint.pointee.edges[otherEdgeIndex].bodyId)

                        if setIndex == b2_disabledSet || otherBody.pointee.setIndex == b2_disabledSet {
                            B2_ASSERT(joint.pointee.setIndex == b2_disabledSet)
                        } else if setIndex == b2_staticSet && otherBody.pointee.setIndex == b2_staticSet {
                            B2_ASSERT(joint.pointee.setIndex == b2_staticSet)
                        } else if body.pointee.type != b2_dynamicBody && otherBody.pointee.type != b2_dynamicBody {
                            B2_ASSERT(joint.pointee.setIndex == b2_staticSet)
                        } else if setIndex == b2_awakeSet {
                            B2_ASSERT(joint.pointee.setIndex == b2_awakeSet)
                        } else if setIndex >= b2_firstSleepingSet {
                            B2_ASSERT(joint.pointee.setIndex == setIndex)
                        }

                        let jointSim = b2GetJointSim(world, joint)
                        B2_ASSERT(jointSim.pointee.jointId == jointId)
                        B2_ASSERT(jointSim.pointee.bodyIdA == joint.pointee.edges[0].bodyId)
                        B2_ASSERT(jointSim.pointee.bodyIdB == joint.pointee.edges[1].bodyId)

                        jointKey = joint.pointee.edges[edgeIndex].nextKey
                    }
                    i += 1
                }
            }

            // Validate contacts
            do {
                B2_ASSERT(set.pointee.contactSims.count >= 0)
                totalContactCount += set.pointee.contactSims.count
                var i: Int32 = 0
                while i < set.pointee.contactSims.count {
                    let contactSim = set.pointee.contactSims.data! + i
                    let contact = b2Array_Get(world.pointee.contacts, contactSim.pointee.contactId)
                    if setIndex == b2_awakeSet {
                        // contact should be non-touching if awake
                        // or it could be this contact hasn't been transferred yet
                        B2_ASSERT(
                            contactSim.pointee.manifold.pointCount == 0 || (contactSim.pointee.simFlags & b2_simStartedTouching) != 0
                        )
                    }
                    B2_ASSERT(contact.pointee.setIndex == setIndex)
                    B2_ASSERT(contact.pointee.colorIndex == B2_NULL_INDEX)
                    B2_ASSERT(contact.pointee.localIndex == i)

                    let edgeBodyA = b2Array_Get(world.pointee.bodies, contact.pointee.edges[0].bodyId)
                    let edgeBodyB = b2Array_Get(world.pointee.bodies, contact.pointee.edges[1].bodyId)
                    B2_ASSERT(contactSim.pointee.encodedBodySimA == b2EncodeBodySimIndex(edgeBodyA))
                    B2_ASSERT(contactSim.pointee.encodedBodySimB == b2EncodeBodySimIndex(edgeBodyB))
                    i += 1
                }
            }

            // Validate joints
            do {
                B2_ASSERT(set.pointee.jointSims.count >= 0)
                totalJointCount += set.pointee.jointSims.count
                var i: Int32 = 0
                while i < set.pointee.jointSims.count {
                    let jointSim = set.pointee.jointSims.data! + i
                    let joint = b2Array_Get(world.pointee.joints, jointSim.pointee.jointId)
                    B2_ASSERT(joint.pointee.setIndex == setIndex)
                    B2_ASSERT(joint.pointee.colorIndex == B2_NULL_INDEX)
                    B2_ASSERT(joint.pointee.localIndex == i)
                    i += 1
                }
            }

            // Validate islands
            do {
                B2_ASSERT(set.pointee.islandSims.count >= 0)
                totalIslandCount += set.pointee.islandSims.count
                var i: Int32 = 0
                while i < set.pointee.islandSims.count {
                    let islandSim = set.pointee.islandSims.data! + i
                    let island = b2Array_Get(world.pointee.islands, islandSim.pointee.islandId)
                    B2_ASSERT(island.pointee.setIndex == setIndex)
                    B2_ASSERT(island.pointee.localIndex == i)
                    i += 1
                }
            }
        } else {
            B2_ASSERT(set.pointee.bodySims.count == 0)
            B2_ASSERT(set.pointee.contactSims.count == 0)
            B2_ASSERT(set.pointee.jointSims.count == 0)
            B2_ASSERT(set.pointee.islandSims.count == 0)
            B2_ASSERT(set.pointee.bodyStates.count == 0)
        }
    }

    let setIdCount = b2GetIdCount(world.pointee.solverSetIdPool)
    B2_ASSERT(activeSetCount == setIdCount)

    let bodyIdCount = b2GetIdCount(world.pointee.bodyIdPool)
    B2_ASSERT(totalBodyCount == bodyIdCount)

    let islandIdCount = b2GetIdCount(world.pointee.islandIdPool)
    B2_ASSERT(totalIslandCount == islandIdCount)

    // Validate constraint graph
    let colors = b2Address(of: &world.pointee.constraintGraph.colors).base
    var colorIndex: Int32 = 0
    while colorIndex < B2_GRAPH_COLOR_COUNT {
        let color = colors + colorIndex
        var bitCount: Int32 = 0

        B2_ASSERT(color.pointee.contactSims.count >= 0)

        totalContactCount += color.pointee.contactSims.count
        var i: Int32 = 0
        while i < color.pointee.contactSims.count {
            let contactSim = color.pointee.contactSims.data! + i
            let contact = b2Array_Get(world.pointee.contacts, contactSim.pointee.contactId)
            // contact should be touching in the constraint graph or awaiting transfer to non-touching
            B2_ASSERT(
                contactSim.pointee.manifold.pointCount > 0
                    || (contactSim.pointee.simFlags & (b2_simStoppedTouching | b2_simDisjoint)) != 0
            )
            B2_ASSERT(contact.pointee.setIndex == b2_awakeSet)
            B2_ASSERT(contact.pointee.colorIndex == colorIndex)
            B2_ASSERT(contact.pointee.localIndex == i)

            let bodyIdA = contact.pointee.edges[0].bodyId
            let bodyIdB = contact.pointee.edges[1].bodyId

            let edgeBodyA = b2Array_Get(world.pointee.bodies, bodyIdA)
            let edgeBodyB = b2Array_Get(world.pointee.bodies, bodyIdB)
            B2_ASSERT(contactSim.pointee.encodedBodySimA == b2EncodeBodySimIndex(edgeBodyA))
            B2_ASSERT(contactSim.pointee.encodedBodySimB == b2EncodeBodySimIndex(edgeBodyB))

            if colorIndex < B2_OVERFLOW_INDEX {
                B2_ASSERT(b2GetBit(color.pointee.bodySet, bodyIdA) == (edgeBodyA.pointee.type == b2_dynamicBody))
                B2_ASSERT(b2GetBit(color.pointee.bodySet, bodyIdB) == (edgeBodyB.pointee.type == b2_dynamicBody))

                bitCount += edgeBodyA.pointee.type == b2_dynamicBody ? 1 : 0
                bitCount += edgeBodyB.pointee.type == b2_dynamicBody ? 1 : 0
            }
            i += 1
        }

        B2_ASSERT(color.pointee.jointSims.count >= 0)
        totalJointCount += color.pointee.jointSims.count
        i = 0
        while i < color.pointee.jointSims.count {
            let jointSim = color.pointee.jointSims.data! + i
            let joint = b2Array_Get(world.pointee.joints, jointSim.pointee.jointId)
            B2_ASSERT(joint.pointee.setIndex == b2_awakeSet)
            B2_ASSERT(joint.pointee.colorIndex == colorIndex)
            B2_ASSERT(joint.pointee.localIndex == i)

            let bodyIdA = joint.pointee.edges[0].bodyId
            let bodyIdB = joint.pointee.edges[1].bodyId

            if colorIndex < B2_OVERFLOW_INDEX {
                let bodyA = b2Array_Get(world.pointee.bodies, bodyIdA)
                let bodyB = b2Array_Get(world.pointee.bodies, bodyIdB)
                B2_ASSERT(b2GetBit(color.pointee.bodySet, bodyIdA) == (bodyA.pointee.type == b2_dynamicBody))
                B2_ASSERT(b2GetBit(color.pointee.bodySet, bodyIdB) == (bodyB.pointee.type == b2_dynamicBody))

                bitCount += bodyA.pointee.type == b2_dynamicBody ? 1 : 0
                bitCount += bodyB.pointee.type == b2_dynamicBody ? 1 : 0
            }
            i += 1
        }

        // Validate the bit population for this graph color
        B2_ASSERT(bitCount == b2CountSetBits(color.pointee.bodySet))
        colorIndex += 1
    }

    let contactIdCount = b2GetIdCount(world.pointee.contactIdPool)
    B2_ASSERT(totalContactCount == contactIdCount)
    B2_ASSERT(totalContactCount == Int32(world.pointee.broadPhase.pairSet.count))

    let jointIdCount = b2GetIdCount(world.pointee.jointIdPool)
    B2_ASSERT(totalJointCount == jointIdCount)

    // C validates shapes here under `#if 0`, as it is very slow on compounds.
}

// Validate contact touching status.
func b2ValidateContacts(_ world: UnsafeMutablePointer<b2World>) {
    if B2_ENABLE_VALIDATION == false {
        return
    }

    let contactCount = world.pointee.contacts.count
    B2_ASSERT(contactCount == b2GetIdCapacity(world.pointee.contactIdPool))
    var allocatedContactCount: Int32 = 0

    var contactIndex: Int32 = 0
    while contactIndex < contactCount {
        defer { contactIndex += 1 }

        let contact = b2Array_Get(world.pointee.contacts, contactIndex)
        if contact.pointee.contactId == B2_NULL_INDEX {
            continue
        }

        B2_ASSERT(contact.pointee.contactId == contactIndex)

        allocatedContactCount += 1

        let touching = (contact.pointee.flags & b2_contactTouchingFlag) != 0

        let setId = contact.pointee.setIndex

        if setId == b2_awakeSet {
            if touching {
                B2_ASSERT(0 <= contact.pointee.colorIndex && contact.pointee.colorIndex < B2_GRAPH_COLOR_COUNT)
            } else {
                B2_ASSERT(contact.pointee.colorIndex == B2_NULL_INDEX)
            }
        } else if setId >= b2_firstSleepingSet {
            // Only touching contacts allowed in a sleeping set
            B2_ASSERT(touching == true)
        } else {
            // Sleeping and non-touching contacts belong in the disabled set
            B2_ASSERT(touching == false && setId == b2_disabledSet)
        }

        let contactSim = b2GetContactSim(world, contact)
        B2_ASSERT(contactSim.pointee.contactId == contactIndex)
        #if DEBUG
        // The sim's body ids exist only with validation, as in C
        B2_ASSERT(contactSim.pointee.bodyIdA == contact.pointee.edges[0].bodyId)
        B2_ASSERT(contactSim.pointee.bodyIdB == contact.pointee.edges[1].bodyId)
        #endif

        let simTouching = (contactSim.pointee.simFlags & b2_simTouchingFlag) != 0
        B2_ASSERT(touching == simTouching)

        B2_ASSERT(0 <= contactSim.pointee.manifold.pointCount && contactSim.pointee.manifold.pointCount <= 2)
    }

    let contactIdCount = b2GetIdCount(world.pointee.contactIdPool)
    B2_ASSERT(allocatedContactCount == contactIdCount)
}
