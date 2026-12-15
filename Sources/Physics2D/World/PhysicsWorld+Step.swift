//
//  PhysicsWorld+Step.swift
//  Physics2D
//
//  The step of Box2D's physics_world.c: `b2World_Step`, the narrow phase
//  (`b2Collide`, `b2CollideTask` and their helpers). SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Left out: timers and Tracy markers (the profile stays zero), the
//  built-in scheduler's reset (the scheduler isn't ported) and recording
//  (`B2_REC` and the per-step state hash).
//

@inline(__always)
private func b2RelativeCos(_ a: b2Rot, _ b: b2Rot) -> Float {
    a.c * b.c + a.s * b.s
}

@inline(__always)
private func b2ResolveContactBodySim(
    _ world: UnsafeMutablePointer<b2World>, _ awakeSims: UnsafeMutablePointer<b2BodySim>?, _ staticSims: UnsafeMutablePointer<b2BodySim>?,
    _ encodedIndex: Int32, _ bodyId: Int32
) -> UnsafeMutablePointer<b2BodySim> {
    if encodedIndex >= 0 {
        return awakeSims! + encodedIndex
    }

    if b2IsStaticSimIndex(encodedIndex) {
        return staticSims! - encodedIndex - 2
    }

    return b2GetBodySim(world, b2Array_Get(world.pointee.bodies, bodyId))
}

// Implements b2ParallelForCallback
private func b2CollideTask(_ startIndex: Int32, _ endIndex: Int32, _ workerIndex: Int32, _ context: UnsafeMutableRawPointer?) {
    let stepContext = context!.assumingMemoryBound(to: b2StepContext.self)
    let world = stepContext.pointee.world!
    let taskContext = world.pointee.taskContexts.data! + workerIndex
    let spans = stepContext.pointee.collideSpans!
    let shapes = world.pointee.shapes.data!
    let fatAABBs = world.pointee.fatAABBs.data!
    let solverSets = world.pointee.solverSets.data!
    let awakeSims = solverSets[b2_awakeSet].bodySims.data
    let staticSims = solverSets[b2_staticSet].bodySims.data

    B2_ASSERT(startIndex < endIndex)

    var spanIndex: Int32 = 0
    while spans[spanIndex + 1].start <= startIndex {
        spanIndex += 1
    }

    var spanStart = spans[spanIndex].start
    var spanEnd = spans[spanIndex + 1].start
    var spanBase = spans[spanIndex].contacts

    let recycleDistance = world.pointee.contactRecycleDistance
    let speculativeDistance = B2_SPECULATIVE_DISTANCE
    let recycleDistanceNonTouching = b2MinFloat(recycleDistance, speculativeDistance)

    for contactIndex in startIndex ..< endIndex {
        if contactIndex == spanEnd {
            spanIndex += 1
            spanStart = spans[spanIndex].start
            spanEnd = spans[spanIndex + 1].start
            spanBase = spans[spanIndex].contacts
        }

        let contactSim = spanBase! + (contactIndex - spanStart)

        let contactId = contactSim.pointee.contactId
        let shapeIdA = contactSim.pointee.shapeIdA
        let shapeIdB = contactSim.pointee.shapeIdB

        // Do proxies still overlap?
        let overlap = b2OverlapV(fatAABBs[shapeIdA], fatAABBs[shapeIdB])
        if overlap == false {
            contactSim.pointee.simFlags |= b2_simDisjoint
            contactSim.pointee.simFlags &= ~b2_simTouchingFlag
            b2SetBit(&taskContext.pointee.contactStateBitSet, contactId)
        } else {
            let shapeA = shapes + shapeIdA
            let shapeB = shapes + shapeIdB

            let wasTouching = (contactSim.pointee.simFlags & b2_simTouchingFlag) != 0

            // Update contact respecting shape/body order (A,B)
            let encodedA = contactSim.pointee.encodedBodySimA
            let encodedB = contactSim.pointee.encodedBodySimB
            let bodySimA = b2ResolveContactBodySim(world, awakeSims, staticSims, encodedA, shapeA.pointee.bodyId)
            let bodySimB = b2ResolveContactBodySim(world, awakeSims, staticSims, encodedB, shapeB.pointee.bodyId)
            let transformA = bodySimA.pointee.transform
            let transformB = bodySimB.pointee.transform

            // These may not be skipped by relative transform check below
            contactSim.pointee.invMassA = bodySimA.pointee.invMass
            contactSim.pointee.invIA = bodySimA.pointee.invInertia
            contactSim.pointee.invMassB = bodySimB.pointee.invMass
            contactSim.pointee.invIB = bodySimB.pointee.invInertia
            b2ApplyContactResponse(world, contactSim)

            // Contact recycling optimization. Please cite this code if you use this optimization.
            // This is inspired by persistent contact manifolds used in some physics engines, such as PhysX.
            // However, this allows larger relative motion and has fewer tuning parameters (just one).
            if recycleDistance > 0.0 && (contactSim.pointee.simFlags & b2_simRelativeTransformValid) != 0
                && (contactSim.pointee.simFlags & b2_contactRecycleFlag) != 0 {
                let cachedQA = contactSim.pointee.cachedRotationA
                let cachedQB = contactSim.pointee.cachedRotationB
                let xfc = contactSim.pointee.cachedRelativePose
                let xf = b2InvMulWorldTransforms(transformA, transformB)

                let cosA = b2RelativeCos(transformA.q, cachedQA)
                let cosB = b2RelativeCos(transformB.q, cachedQB)
                let minCos = b2MinFloat(cosA, cosB)

                let maxExtentA: Float = b2IsStaticSimIndex(encodedA) ? 0.0 : bodySimA.pointee.maxExtent
                let maxExtentB: Float = b2IsStaticSimIndex(encodedB) ? 0.0 : bodySimB.pointee.maxExtent
                let maxExtent = b2MaxFloat(maxExtentA, maxExtentB)
                let distance = b2Distance(xf.p, xfc.p)
                let qr = b2InvMulRot(xf.q, xfc.q)

                // This metric is used for fast bodies and sleeping. It comes from conservative advancement.
                // Note that qr.s == sin(theta) ~= theta for small angles.
                // Need a tighter tolerance for non-touching shapes so that contacts are not missed.
                let tolerance = wasTouching ? recycleDistance : recycleDistanceNonTouching

                if minCos > B2_CONTACT_RECYCLE_COS_ANGLE && distance + maxExtent * b2AbsFloat(qr.s) < tolerance {
                    let dqA = b2MulRot(transformA.q, b2InvertRot(cachedQA))
                    let dqB = b2MulRot(transformB.q, b2InvertRot(cachedQB))
                    let normal = contactSim.pointee.manifold.normal

                    // Minimize round-off
                    let dc = b2SubPos(bodySimB.pointee.center, bodySimA.pointee.center)

                    let points = b2Address(of: &contactSim.pointee.manifold.points).base
                    for i in 0 ..< contactSim.pointee.manifold.pointCount {
                        // Keep anchors but update separation, same as sub-stepping. This eliminates jitter.
                        let mp = points + i
                        let rA = b2RotateVector(dqA, mp.pointee.anchorA)
                        let rB = b2RotateVector(dqB, mp.pointee.anchorB)
                        let dp = b2Add(dc, b2Sub(rB, rA))

                        mp.pointee.separation = mp.pointee.baseSeparation + b2Dot(dp, normal)
                        mp.pointee.normalVelocity = 0.0
                        mp.pointee.persisted = true
                    }

                    taskContext.pointee.recycledContactCount += 1

                    // Contact is recycled. This also skips updating other aspects of the contact
                    // such as material parameters.
                    continue
                }
            }

            // Caching for contact recycling.
            contactSim.pointee.cachedRotationA = transformA.q
            contactSim.pointee.cachedRotationB = transformB.q
            contactSim.pointee.cachedRelativePose = b2InvMulWorldTransforms(transformA, transformB)
            contactSim.pointee.simFlags |= b2_simRelativeTransformValid

            let centerOffsetA = b2RotateVector(transformA.q, bodySimA.pointee.localCenter)
            let centerOffsetB = b2RotateVector(transformB.q, bodySimB.pointee.localCenter)

            // This updates solid contacts
            let touching = b2UpdateContact(world, contactSim, shapeA, transformA, centerOffsetA, shapeB, transformB, centerOffsetB)

            // State changes that affect island connectivity. Also affects contact events.
            if touching == true && wasTouching == false {
                contactSim.pointee.simFlags |= b2_simStartedTouching
                b2SetBit(&taskContext.pointee.contactStateBitSet, contactId)
            } else if touching == false && wasTouching == true {
                contactSim.pointee.simFlags |= b2_simStoppedTouching
                b2SetBit(&taskContext.pointee.contactStateBitSet, contactId)
            }

            if touching {
                let points = b2Address(of: &contactSim.pointee.manifold.points).base
                for i in 0 ..< contactSim.pointee.manifold.pointCount {
                    // Cache separation
                    let mp = points + i
                    mp.pointee.baseSeparation = mp.pointee.separation
                }
            }

            // To make this work, the time of impact code needs to adjust the target
            // distance based on the number of TOI events for a body.
            // if (touching && bodySimB->isFast)
            //{
            //	b2Manifold* manifold = &contactSim->manifold;
            //	int pointCount = manifold->pointCount;
            //	for (int i = 0; i < pointCount; ++i)
            //	{
            //		// trick the solver into pushing the fast shapes apart
            //		manifold->points[i].separation -= 0.25f * B2_SPECULATIVE_DISTANCE;
            //	}
            //}
        }
    }
}

private func b2AddNonTouchingContact(
    _ world: UnsafeMutablePointer<b2World>, _ contact: UnsafeMutablePointer<b2Contact>, _ contactSim: UnsafeMutablePointer<b2ContactSim>
) {
    B2_ASSERT(contact.pointee.setIndex == b2_awakeSet)
    let set = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    contact.pointee.colorIndex = B2_NULL_INDEX
    contact.pointee.localIndex = set.pointee.contactSims.count

    let newContactSim = b2Array_Emplace(&set.pointee.contactSims)
    newContactSim.initialize(to: contactSim.pointee)
}

private func b2RemoveNonTouchingContact(_ world: UnsafeMutablePointer<b2World>, _ setIndex: Int32, _ localIndex: Int32) {
    let set = b2Array_Get(world.pointee.solverSets, setIndex)
    let movedIndex = b2Array_RemoveSwap(&set.pointee.contactSims, localIndex)
    if movedIndex != B2_NULL_INDEX {
        let movedContactSim = set.pointee.contactSims.data! + localIndex
        let movedContact = b2Array_Get(world.pointee.contacts, movedContactSim.pointee.contactId)
        B2_ASSERT(movedContact.pointee.setIndex == setIndex)
        B2_ASSERT(movedContact.pointee.localIndex == movedIndex)
        B2_ASSERT(movedContact.pointee.colorIndex == B2_NULL_INDEX)
        movedContact.pointee.localIndex = localIndex
    }
}

// Narrow-phase collision
private func b2Collide(_ context: UnsafeMutablePointer<b2StepContext>) {
    let world = context.pointee.world!

    B2_ASSERT(world.pointee.workerCount > 0)

    // gather contacts into a single array for easier parallel-for
    var contactCount: Int32 = 0
    let graphColors = b2Address(of: &world.pointee.constraintGraph.colors).base
    for i in 0 ..< B2_GRAPH_COLOR_COUNT {
        contactCount += graphColors[i].contactSims.count
    }

    let nonTouchingCount = world.pointee.solverSets[b2_awakeSet].contactSims.count
    contactCount += nonTouchingCount

    if contactCount == 0 {
        return
    }

    withUnsafeTemporaryAllocation(of: b2ContactCollideSpan.self, capacity: Int(B2_GRAPH_COLOR_COUNT + 2)) { spanBuffer in
        let collideSpans = spanBuffer.baseAddress!
        collideSpans.initialize(repeating: b2ContactCollideSpan(), count: spanBuffer.count)

        var spanCount: Int32 = 0
        var contactIndex: Int32 = 0
        for i in 0 ..< B2_GRAPH_COLOR_COUNT {
            let color = graphColors + i
            let count = color.pointee.contactSims.count
            if count > 0 {
                collideSpans[spanCount].start = contactIndex
                collideSpans[spanCount].contacts = color.pointee.contactSims.data
                spanCount += 1
                contactIndex += count
            }
        }

        if nonTouchingCount > 0 {
            collideSpans[spanCount].start = contactIndex
            collideSpans[spanCount].contacts = world.pointee.solverSets[b2_awakeSet].contactSims.data
            spanCount += 1
            contactIndex += nonTouchingCount
        }

        B2_ASSERT(contactIndex == contactCount)
        B2_ASSERT(spanCount <= B2_GRAPH_COLOR_COUNT + 1)

        collideSpans[spanCount].start = contactCount
        collideSpans[spanCount].contacts = nil

        context.pointee.collideSpans = UnsafePointer(collideSpans)

        // Contact bit set on ids because contact pointers are unstable as they move between touching and not touching.
        let contactIdCapacity = b2GetIdCapacity(world.pointee.contactIdPool)
        for i in 0 ..< world.pointee.workerCount {
            b2SetBitCountAndClear(&world.pointee.taskContexts[i].contactStateBitSet, contactIdCapacity)
            world.pointee.taskContexts[i].recycledContactCount = 0
        }

        // Task should take at least 40us on a 4GHz CPU (10K cycles)
        let minRange: Int32 = 64
        b2ParallelFor(world, b2CollideTask, contactCount, minRange, UnsafeMutableRawPointer(context))

        context.pointee.collideSpans = nil
    }

    // Serially update contact state

    // Bitwise OR all contact bits
    let bitSet = b2Address(of: &world.pointee.taskContexts[0].contactStateBitSet)
    for i in 1 ..< world.pointee.workerCount {
        b2InPlaceUnion(&bitSet.pointee, world.pointee.taskContexts[i].contactStateBitSet)
    }

    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)

    let endEventArrayIndex = world.pointee.endEventArrayIndex

    let shapes = world.pointee.shapes.data!
    let worldId = world.pointee.worldId

    // Process contact state changes. Iterate over set bits
    for k in 0 ..< bitSet.pointee.blockCount {
        var bits = bitSet.pointee.bits![Int(k)]
        while bits != 0 {
            let ctz = b2CTZ64(bits)
            let contactId = Int32(64 * k + ctz)

            let contact = b2Array_Get(world.pointee.contacts, contactId)
            B2_ASSERT(contact.pointee.setIndex == b2_awakeSet)

            let colorIndex = contact.pointee.colorIndex
            let localIndex = contact.pointee.localIndex

            var contactSim: UnsafeMutablePointer<b2ContactSim>
            if colorIndex != B2_NULL_INDEX {
                // contact lives in constraint graph
                B2_ASSERT(0 <= colorIndex && colorIndex < B2_GRAPH_COLOR_COUNT)
                let color = graphColors + colorIndex
                contactSim = b2Array_Get(color.pointee.contactSims, localIndex)
            } else {
                contactSim = b2Array_Get(awakeSet.pointee.contactSims, localIndex)
            }

            let flags = contact.pointee.flags
            let simFlags = contactSim.pointee.simFlags

            if (simFlags & b2_simDisjoint) != 0 {
                // Bounding boxes no longer overlap
                b2DestroyContact(world, contact)
            } else if (simFlags & b2_simStartedTouching) != 0 {
                B2_ASSERT(contact.pointee.islandId == B2_NULL_INDEX)

                if (flags & b2_contactEnableContactEvents) != 0 {
                    let shapeA = shapes + contact.pointee.shapeIdA
                    let shapeB = shapes + contact.pointee.shapeIdB
                    let shapeIdA = b2ShapeId(index1: shapeA.pointee.id + 1, world0: worldId, generation: shapeA.pointee.generation)
                    let shapeIdB = b2ShapeId(index1: shapeB.pointee.id + 1, world0: worldId, generation: shapeB.pointee.generation)
                    let contactFullId = b2ContactId(index1: contactId + 1, world0: worldId, padding: 0, generation: contact.pointee.generation)

                    let event = b2ContactBeginTouchEvent(shapeIdA: shapeIdA, shapeIdB: shapeIdB, contactId: contactFullId)
                    b2Array_Push(&world.pointee.contactBeginEvents, event)
                }

                B2_ASSERT(contactSim.pointee.manifold.pointCount > 0)
                B2_ASSERT(contact.pointee.setIndex == b2_awakeSet)

                // Link first because this wakes colliding bodies and ensures the body sims
                // are in the correct place.
                contact.pointee.flags |= b2_contactTouchingFlag
                b2LinkContact(world, contact)

                // Make sure these didn't change
                B2_ASSERT(contact.pointee.colorIndex == B2_NULL_INDEX)
                B2_ASSERT(contact.pointee.localIndex == localIndex)

                // Contact sim pointer may have become orphaned due to awake set growth,
                // so I just need to refresh it.
                contactSim = b2Array_Get(awakeSet.pointee.contactSims, localIndex)

                contactSim.pointee.simFlags &= ~b2_simStartedTouching

                // Add first for memcpy
                b2AddContactToGraph(world, contactSim, contact)

                // This destroys the contact sim
                b2RemoveNonTouchingContact(world, b2_awakeSet, localIndex)
            } else if (simFlags & b2_simStoppedTouching) != 0 {
                contactSim.pointee.simFlags &= ~b2_simStoppedTouching
                contact.pointee.flags &= ~b2_contactTouchingFlag

                if (contact.pointee.flags & b2_contactEnableContactEvents) != 0 {
                    let shapeA = shapes + contact.pointee.shapeIdA
                    let shapeB = shapes + contact.pointee.shapeIdB
                    let shapeIdA = b2ShapeId(index1: shapeA.pointee.id + 1, world0: worldId, generation: shapeA.pointee.generation)
                    let shapeIdB = b2ShapeId(index1: shapeB.pointee.id + 1, world0: worldId, generation: shapeB.pointee.generation)
                    let contactFullId = b2ContactId(index1: contactId + 1, world0: worldId, padding: 0, generation: contact.pointee.generation)

                    let event = b2ContactEndTouchEvent(shapeIdA: shapeIdA, shapeIdB: shapeIdB, contactId: contactFullId)
                    b2Array_Push(&world.pointee.contactEndEvents[endEventArrayIndex], event)
                }

                B2_ASSERT(contactSim.pointee.manifold.pointCount == 0)

                b2UnlinkContact(world, contact)
                let bodyIdA = contact.pointee.edges[0].bodyId
                let bodyIdB = contact.pointee.edges[1].bodyId

                // Add first for memcpy
                b2AddNonTouchingContact(world, contact, contactSim)
                b2RemoveContactFromGraph(world, bodyIdA, bodyIdB, colorIndex, localIndex)
            }

            // Clear the smallest set bit
            bits = bits & (bits - 1)
        }
    }

    b2ValidateSolverSets(world)
    b2ValidateContacts(world)
}

/// Simulate a world for one time step. This performs collision detection, integration, and constraint solution.
/// @param worldId The world to simulate
/// @param timeStep The amount of time to simulate, this should be a fixed number. Usually 1/60.
/// @param subStepCount The number of sub-steps, increasing the sub-step count can increase accuracy. Usually 4.
public func b2World_Step(_ worldId: b2WorldId, _ timeStep: Float, _ subStepCount: Int32) {
    guard B2_CHECK_INPUT(b2IsValidFloat(timeStep)) else { return }
    B2_ASSERT(0 < subStepCount)

    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    // Prepare to capture events
    // Ensure user does not access stale data if there is an early return
    b2Array_Clear(&world.pointee.bodyMoveEvents)
    b2Array_Clear(&world.pointee.sensorBeginEvents)
    b2Array_Clear(&world.pointee.contactBeginEvents)
    b2Array_Clear(&world.pointee.contactHitEvents)
    b2Array_Clear(&world.pointee.jointEvents)

    world.pointee.profile = b2Profile()

    world.pointee.locked = true
    world.pointee.activeTaskCount = 0
    world.pointee.taskCount = 0

    do {
        let c = b2Address(of: &world.pointee.maxCapacity)
        c.pointee.staticShapeCount = b2MaxInt(c.pointee.staticShapeCount, world.pointee.broadPhase.trees[Int(b2_staticBody.rawValue)].proxyCount)
        c.pointee.dynamicShapeCount = b2MaxInt(c.pointee.dynamicShapeCount, world.pointee.broadPhase.trees[Int(b2_dynamicBody.rawValue)].proxyCount)

        let staticBodyCount = world.pointee.solverSets[b2_staticSet].bodySims.count
        c.pointee.staticBodyCount = b2MaxInt(c.pointee.staticBodyCount, staticBodyCount)

        // this includes kinematic bodies
        let totalBodyCount = b2GetIdCount(world.pointee.bodyIdPool)
        c.pointee.dynamicBodyCount = b2MaxInt(c.pointee.dynamicBodyCount, totalBodyCount - staticBodyCount)

        let totalContactCount = b2GetIdCount(world.pointee.contactIdPool)
        c.pointee.contactCount = b2MaxInt(c.pointee.contactCount, totalContactCount)
    }

    // Update collision pairs and create contacts
    do {
        b2UpdateBroadPhasePairs(world)
    }

    var context = b2StepContext()
    context.world = world
    context.dt = timeStep
    context.subStepCount = b2MaxInt(1, subStepCount)

    if timeStep > 0.0 {
        context.inv_dt = 1.0 / timeStep
        context.h = timeStep / Float(context.subStepCount)
        context.inv_h = Float(context.subStepCount) * context.inv_dt
    } else {
        context.inv_dt = 0.0
        context.h = 0.0
        context.inv_h = 0.0
    }

    world.pointee.inv_h = context.inv_h
    world.pointee.inv_dt = context.inv_dt

    // Hertz values get reduced for large time steps
    let contactHertz = b2MinFloat(world.pointee.contactHertz, 0.125 * context.inv_h)
    context.contactSoftness = b2MakeSoft(contactHertz, world.pointee.contactDampingRatio, context.h)
    context.staticSoftness = b2MakeSoft(2.0 * contactHertz, world.pointee.contactDampingRatio, context.h)

    context.restitutionThreshold = world.pointee.restitutionThreshold
    context.maxLinearVelocity = world.pointee.maxLinearSpeed
    context.enableWarmStarting = world.pointee.enableWarmStarting

    withUnsafeMutablePointer(to: &context) { context in
        // Narrow phase : update contacts
        do {
            b2Collide(context)
        }

        // Integrate velocities, solve velocity constraints, and integrate positions.
        if timeStep > 0.0 {
            b2Solve(world, context)
        }
    }

    // Finish the tree task in case b2Solve didn't finish it
    if world.pointee.userTreeTask != nil {
        world.pointee.finishTaskFcn!(world.pointee.userTreeTask, world.pointee.userTaskContext)
        world.pointee.userTreeTask = nil
        world.pointee.activeTaskCount -= 1
        b2ValidateNoEnlarged(world.pointee.broadPhase)
    }

    // Update sensors
    do {
        b2OverlapSensors(world)
    }

    B2_ASSERT(b2GetStackAllocation(world.pointee.stack) == 0)

    world.pointee.maxCapacity.arenaByteCount = b2MaxInt(world.pointee.maxCapacity.arenaByteCount, b2GetMaxStackAllocation(world.pointee.stack))

    // Ensure stack is large enough
    b2GrowStack(&world.pointee.stack)

    // Make sure all tasks that were started were also finished
    B2_ASSERT(world.pointee.activeTaskCount == 0)

    // Swap end event array buffers
    world.pointee.endEventArrayIndex = 1 - world.pointee.endEventArrayIndex
    b2Array_Clear(&world.pointee.sensorEndEvents[world.pointee.endEventArrayIndex])
    b2Array_Clear(&world.pointee.contactEndEvents[world.pointee.endEventArrayIndex])

    world.pointee.locked = false
}
