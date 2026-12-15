//
//  Solver.swift
//  Physics2D
//
//  Box2D's solver.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  The solver runs on one worker, as Box2D's does with its serial task
//  fallback: `b2SolverTask` is enqueued through the world's task function,
//  which runs it inline, and worker 0 executes every stage itself, in the
//  order Box2D's orchestrator does. A stage's blocks are claimed in order
//  from block 0, as worker 0's ring sweep does when it is the only worker.
//  The spin loops that wait for other workers, and the loop a worker above
//  0 runs, are left out: with one worker there is nothing to wait for.
//  Timers, profiling and Tracy markers are left out too.
//
//  The arena allocations keep Box2D's sizes, padding included, so the
//  world's arena accounting (`b2World_GetMaxCapacity`) is Box2D's.
//

// these are useful for solver testing
private let ITERATIONS: Int32 = 1
private let RELAX_ITERATIONS: Int32 = 1

/// C's `sizeof( b2SyncBlock )`: the block and its atomic, padded to a
/// cache line.
private let b2_syncBlockByteCount: Int32 = 64

/// C's `sizeof( b2SolverStage )`, with its two 64 byte paddings.
private let b2_solverStageByteCount: Int32 = MemoryLayout<UnsafeRawPointer>.size == 8 ? 152 : 148

private struct b2WorkerContext {
    var context: UnsafeMutablePointer<b2StepContext>? = nil
    var workerIndex: Int32 = 0
    var userTask: UnsafeMutableRawPointer? = nil
}

// Integrate velocities and apply damping
private func b2IntegrateVelocitiesTask(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    let states = context.pointee.states!
    let sims = context.pointee.sims!

    B2_VALIDATE(block.startIndex + Int32(block.count) <= context.pointee.world!.pointee.solverSets[b2_awakeSet].bodyStates.count)

    let gravity = context.pointee.world!.pointee.gravity
    let h = context.pointee.h

    for i in block.startIndex ..< block.startIndex + Int32(block.count) {
        let sim = sims + i
        let state = states + i

        var v = state.pointee.linearVelocity
        var w = state.pointee.angularVelocity

        // Apply forces, torque, gravity, and damping
        // Apply damping.
        // Differential equation: dv/dt + c * v = 0
        // Solution: v(t) = v0 * exp(-c * t)
        // Time step: v(t + dt) = v0 * exp(-c * (t + dt)) = v0 * exp(-c * t) * exp(-c * dt) = v(t) * exp(-c * dt)
        // v2 = exp(-c * dt) * v1
        // Pade approximation:
        // v2 = v1 * 1 / (1 + c * dt)
        let linearDamping: Float = 1.0 / (1.0 + h * sim.pointee.linearDamping)
        let angularDamping: Float = 1.0 / (1.0 + h * sim.pointee.angularDamping)

        // Gravity scale will be zero for kinematic bodies
        let gravityScale: Float = sim.pointee.invMass > 0.0 ? sim.pointee.gravityScale : 0.0

        // lvd = h * im * f + h * g
        let linearVelocityDelta = b2Add(b2MulSV(h * sim.pointee.invMass, sim.pointee.force), b2MulSV(h * gravityScale, gravity))
        let angularVelocityDelta = h * sim.pointee.invInertia * sim.pointee.torque

        v = b2MulAdd(linearVelocityDelta, linearDamping, v)
        w = angularVelocityDelta + angularDamping * w

        state.pointee.linearVelocity = v
        state.pointee.angularVelocity = w
    }
}

private func b2IntegratePositionsTask(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_VALIDATE(block.startIndex + Int32(block.count) <= context.pointee.world!.pointee.solverSets[b2_awakeSet].bodyStates.count)

    let states = context.pointee.states!
    let h = context.pointee.h
    let maxLinearSpeed = context.pointee.maxLinearVelocity
    let maxAngularSpeed = B2_MAX_ROTATION * context.pointee.inv_dt
    let maxLinearSpeedSquared = maxLinearSpeed * maxLinearSpeed
    let maxAngularSpeedSquared = maxAngularSpeed * maxAngularSpeed

    for i in block.startIndex ..< block.startIndex + Int32(block.count) {
        let state = states + i

        var v = state.pointee.linearVelocity
        var w = state.pointee.angularVelocity

        // Motion locks - these can be viewed as a constraint that comes last
        v.x = (state.pointee.flags & b2_lockLinearX) != 0 ? 0.0 : v.x
        v.y = (state.pointee.flags & b2_lockLinearY) != 0 ? 0.0 : v.y
        w = (state.pointee.flags & b2_lockAngularZ) != 0 ? 0.0 : w

        // Clamp to max linear speed
        if b2Dot(v, v) > maxLinearSpeedSquared {
            let ratio = maxLinearSpeed / b2Length(v)
            v = b2MulSV(ratio, v)
            state.pointee.flags |= b2_isSpeedCapped
        }

        // Clamp to max angular speed
        if w * w > maxAngularSpeedSquared && (state.pointee.flags & b2_allowFastRotation) == 0 {
            let ratio = maxAngularSpeed / b2AbsFloat(w)
            w *= ratio
            state.pointee.flags |= b2_isSpeedCapped
        }

        state.pointee.linearVelocity = v
        state.pointee.angularVelocity = w
        state.pointee.deltaPosition = b2MulAdd(state.pointee.deltaPosition, h, state.pointee.linearVelocity)
        state.pointee.deltaRotation = b2IntegrateRotation(state.pointee.deltaRotation, h * state.pointee.angularVelocity)
    }
}

private let B2_MAX_CONTINUOUS_SENSOR_HITS: Int32 = 8

private struct b2ContinuousContext {
    var world: UnsafeMutablePointer<b2World>? = nil
    var fastBodySim: UnsafeMutablePointer<b2BodySim>? = nil
    var fastShape: UnsafeMutablePointer<b2Shape>? = nil
    var centroid1 = b2Vec2(), centroid2 = b2Vec2()
    var sweep = b2Sweep()
    var base = b2Pos()
    var fraction: Float = 0
    var sensorHits = FixedArray8(repeating: b2SensorHit())
    var sensorFractions = FixedArray8<Float>(repeating: 0)
    var sensorCount: Int32 = 0
}

private let B2_CORE_FRACTION: Float = 0.25

// This is called from b2DynamicTree_OverlapAABB for continuous collision
private func b2ContinuousQueryCallback(_ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?) -> Bool {
    let shapeId = Int32(truncatingIfNeeded: userData)
    let continuousContext = context!.assumingMemoryBound(to: b2ContinuousContext.self)
    let fastShape = continuousContext.pointee.fastShape!
    let fastBodySim = continuousContext.pointee.fastBodySim!

    B2_ASSERT(fastShape.pointee.sensorIndex == B2_NULL_INDEX)

    // Skip same shape
    if shapeId == fastShape.pointee.id {
        return true
    }

    let world = continuousContext.pointee.world!
    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    // Skip same body
    if shape.pointee.bodyId == fastShape.pointee.bodyId {
        return true
    }

    // Skip sensors unless the shapes want sensor events
    let isSensor = shape.pointee.sensorIndex != B2_NULL_INDEX
    if isSensor && (shape.pointee.enableSensorEvents == false || fastShape.pointee.enableSensorEvents == false) {
        return true
    }

    // Skip filtered shapes
    var canCollide = b2ShouldShapesCollide(fastShape.pointee.filter, shape.pointee.filter)
    if canCollide == false {
        return true
    }

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)

    let bodySim = b2GetBodySim(world, body)
    B2_ASSERT(body.pointee.type == b2_staticBody || (fastBodySim.pointee.flags & b2_isBullet) != 0)

    // Skip bullets
    // Warning: it is only safe to read flags from other bodies, not body sims because there are
    // body sim flag writes in the continuous solver.
    if (body.pointee.flags & b2_isBullet) != 0 {
        return true
    }

    // Skip filtered bodies
    let fastBody = b2Array_Get(world.pointee.bodies, fastBodySim.pointee.bodyId)
    canCollide = b2ShouldBodiesCollide(world, fastBody, body)
    if canCollide == false {
        return true
    }

    // Custom user filtering
    if shape.pointee.enableCustomFiltering || fastShape.pointee.enableCustomFiltering {
        if let customFilterFcn = world.pointee.customFilterFcn {
            let idA = b2ShapeId(index1: shape.pointee.id + 1, world0: world.pointee.worldId, generation: shape.pointee.generation)
            let idB = b2ShapeId(index1: fastShape.pointee.id + 1, world0: world.pointee.worldId, generation: fastShape.pointee.generation)
            canCollide = customFilterFcn(idA, idB, world.pointee.customFilterContext)
            if canCollide == false {
                return true
            }
        }
    }

    // Not in C: a body the contact wouldn't move isn't stopped by it.
    if isSensor == false && b2ContactMovesBody(world, fastShape, shape) == false {
        return true
    }

    // Early out on fast parallel movement over a chain shape.
    if shape.pointee.type == b2_chainSegmentShape {
        let transform = b2ToRelativeTransform(bodySim.pointee.transform, continuousContext.pointee.base)
        let p1 = b2TransformPoint(transform, shape.pointee.chainSegment.segment.point1)
        let p2 = b2TransformPoint(transform, shape.pointee.chainSegment.segment.point2)
        var e = b2Sub(p2, p1)
        var length: Float = 0
        e = b2GetLengthAndNormalize(&length, e)
        if length > B2_LINEAR_SLOP {
            let c1 = continuousContext.pointee.centroid1
            let separation1 = b2Cross(b2Sub(c1, p1), e)
            let c2 = continuousContext.pointee.centroid2
            let separation2 = b2Cross(b2Sub(c2, p1), e)

            let coreDistance = B2_CORE_FRACTION * fastBodySim.pointee.minExtent

            if separation1 < 0.0 || (separation1 - separation2 < coreDistance && separation2 > coreDistance) {
                // Minimal clipping
                return true
            }
        }
    }

    // todo_erin testing early out for segments (C's `#if 0` block, not ported)

    var input = b2TOIInput()
    input.proxyA = b2MakeShapeDistanceProxy(shape)
    input.proxyB = b2MakeShapeDistanceProxy(fastShape)
    input.sweepA = b2MakeRelativeSweep(bodySim, continuousContext.pointee.base)
    input.sweepB = continuousContext.pointee.sweep
    input.maxFraction = continuousContext.pointee.fraction

    var output = b2ComputeTimeOfImpact(input)
    if isSensor {
        // Only accept a sensor hit that is sooner than the current solid hit.
        if output.fraction <= continuousContext.pointee.fraction && continuousContext.pointee.sensorCount < B2_MAX_CONTINUOUS_SENSOR_HITS {
            let index = continuousContext.pointee.sensorCount

            // The hit shape is a sensor
            let sensorHit = b2SensorHit(sensorId: shape.pointee.id, visitorId: fastShape.pointee.id)

            continuousContext.pointee.sensorHits[index] = sensorHit
            continuousContext.pointee.sensorFractions[index] = output.fraction
            continuousContext.pointee.sensorCount += 1
        }
    } else {
        var hitFraction = continuousContext.pointee.fraction
        var didHit = false

        if 0.0 < output.fraction && output.fraction < continuousContext.pointee.fraction {
            hitFraction = output.fraction
            didHit = true
        } else if 0.0 == output.fraction {
            // fallback to TOI of a small circle around the fast shape centroid
            let centroid = b2GetShapeCentroid(fastShape)
            let extent = b2ComputeShapeExtent(fastShape, centroid)
            let radius = B2_CORE_FRACTION * extent.minExtent
            input.proxyB = withUnsafePointer(to: centroid) { b2MakeProxy($0, 1, radius) }
            output = b2ComputeTimeOfImpact(input)
            if 0.0 < output.fraction && output.fraction < continuousContext.pointee.fraction {
                hitFraction = output.fraction
                didHit = true
            }
        }

        if didHit && (shape.pointee.enablePreSolveEvents || fastShape.pointee.enablePreSolveEvents),
           let preContinuousFcn = world.pointee.preContinuousFcn {
            let shapeIdA = b2ShapeId(index1: shape.pointee.id + 1, world0: world.pointee.worldId, generation: shape.pointee.generation)
            let shapeIdB = b2ShapeId(index1: fastShape.pointee.id + 1, world0: world.pointee.worldId, generation: fastShape.pointee.generation)

            // TOI runs in the base frame, lift the hit point back to world for the callback
            let worldPoint = b2OffsetPos(continuousContext.pointee.base, output.point)
            didHit = preContinuousFcn(shapeIdA, shapeIdB, worldPoint, output.normal, world.pointee.preSolveContext)
        }

        if didHit {
            continuousContext.pointee.fraction = hitFraction
        }
    }

    // Continue query
    return true
}

// Continuous collision of dynamic versus static
private func b2SolveContinuous(
    _ world: UnsafeMutablePointer<b2World>, _ bodySimIndex: Int32, _ taskContext: UnsafeMutablePointer<b2TaskContext>, _ dt: Float
) {
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let fastBodySim = b2Array_Get(awakeSet.pointee.bodySims, bodySimIndex)
    B2_VALIDATE((fastBodySim.pointee.flags & b2_isFast) != 0)

    // Re-center the sweep on the fast body so the TOI and the swept query stay in float precision
    let base = fastBodySim.pointee.center0
    let sweep = b2MakeRelativeSweep(fastBodySim, base)

    var xf1 = b2Transform()
    xf1.q = sweep.q1
    xf1.p = b2Sub(sweep.c1, b2RotateVector(sweep.q1, sweep.localCenter))

    var xf2 = b2Transform()
    xf2.q = sweep.q2
    xf2.p = b2Sub(sweep.c2, b2RotateVector(sweep.q2, sweep.localCenter))

    let trees = b2Address(of: &world.pointee.broadPhase.trees).base
    let staticTree = trees + Int(b2_staticBody.rawValue)
    let kinematicTree = trees + Int(b2_kinematicBody.rawValue)
    let dynamicTree = trees + Int(b2_dynamicBody.rawValue)
    let fastBody = b2Array_Get(world.pointee.bodies, fastBodySim.pointee.bodyId)

    var context = b2ContinuousContext()
    context.world = world
    context.sweep = sweep
    context.base = base
    context.fastBodySim = fastBodySim
    context.fraction = 1.0

    let isBullet = (fastBodySim.pointee.flags & b2_isBullet) != 0

    withUnsafeMutablePointer(to: &context) { contextPointer in
        let rawContext = UnsafeMutableRawPointer(contextPointer)

        var shapeId = fastBody.pointee.headShapeId
        while shapeId != B2_NULL_INDEX {
            let fastShape = b2Array_Get(world.pointee.shapes, shapeId)
            shapeId = fastShape.pointee.nextShapeId

            contextPointer.pointee.fastShape = fastShape
            contextPointer.pointee.centroid1 = b2TransformPoint(xf1, fastShape.pointee.localCentroid)
            contextPointer.pointee.centroid2 = b2TransformPoint(xf2, fastShape.pointee.localCentroid)

            let box1 = fastShape.pointee.aabb

            // xf2 is in the base frame, compute the tight box near the origin then lift to world
            let box2 = b2OffsetAABB(b2ComputeShapeAABB(fastShape, b2MakeWorldTransform(xf2)), base)

            // Store this to avoid double computation in the case there is no impact event
            fastShape.pointee.aabb = box2

            // No continuous collision for sensors (but still need the updated bounds)
            if fastShape.pointee.sensorIndex != B2_NULL_INDEX {
                continue
            }

            let sweptBox = b2AABB_Union(box1, box2)

            _ = b2DynamicTree_OverlapAABB(staticTree.pointee, sweptBox, B2_DEFAULT_MASK_BITS) {
                b2ContinuousQueryCallback($0, $1, rawContext)
            }

            if isBullet {
                _ = b2DynamicTree_OverlapAABB(kinematicTree.pointee, sweptBox, B2_DEFAULT_MASK_BITS) {
                    b2ContinuousQueryCallback($0, $1, rawContext)
                }
                _ = b2DynamicTree_OverlapAABB(dynamicTree.pointee, sweptBox, B2_DEFAULT_MASK_BITS) {
                    b2ContinuousQueryCallback($0, $1, rawContext)
                }
            }
        }
    }

    let speculativeDistance = B2_SPECULATIVE_DISTANCE

    if context.fraction < 1.0 {
        // Handle time of impact event
        let q = b2NLerp(sweep.q1, sweep.q2, context.fraction)
        let c = b2Lerp(sweep.c1, sweep.c2, context.fraction)
        let origin = b2Sub(c, b2RotateVector(q, sweep.localCenter))

        // Advance body, lifting the base frame result back to world
        fastBodySim.pointee.transform.q = q
        fastBodySim.pointee.transform.p = b2OffsetPos(base, origin)
        fastBodySim.pointee.center = b2OffsetPos(base, c)
        fastBodySim.pointee.rotation0 = q
        fastBodySim.pointee.center0 = fastBodySim.pointee.center

        // Warning: writing to the body sim flags means we should not read from other body sim flags in this function.
        fastBodySim.pointee.flags |= b2_hadTimeOfImpact

        // Timeloss means there is a lost gravity contribution. Other forces and torques are ignored for now.
        let fastBodyState = b2Array_Get(awakeSet.pointee.bodyStates, bodySimIndex)
        let v = fastBodyState.pointee.linearVelocity
        let timeLoss = (1.0 - context.fraction) * dt
        var dv = b2MulSV(-timeLoss * fastBodySim.pointee.gravityScale, world.pointee.gravity)
        dv.x = (fastBodyState.pointee.flags & b2_lockLinearX) != 0 ? 0.0 : dv.x
        dv.y = (fastBodyState.pointee.flags & b2_lockLinearY) != 0 ? 0.0 : dv.y
        fastBodyState.pointee.linearVelocity = b2Add(v, dv)

        // Update body move event
        let event = b2Array_Get(world.pointee.bodyMoveEvents, bodySimIndex)
        event.pointee.transform = fastBodySim.pointee.transform

        // Prepare AABBs for broad-phase.
        // Even though a body is fast, it may not move much. So the AABB may not need enlargement.

        var shapeId = fastBody.pointee.headShapeId
        while shapeId != B2_NULL_INDEX {
            let shape = b2Array_Get(world.pointee.shapes, shapeId)

            // Must recompute aabb at the interpolated transform
            let aabb = b2ComputeFatShapeAABB(shape, fastBodySim.pointee.transform, speculativeDistance)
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

                // Regular bodies mark the hierarchy as enlarged using atomic operations.
                // Bullets are handled separately at a later stage.
                if isBullet == false {
                    b2BroadPhase_MarkProxyMoved(&world.pointee.broadPhase, shape.pointee.proxyKey, fatAABB)
                } else {
                    fastBodySim.pointee.flags |= b2_enlargeBulletBounds
                }
            }

            shapeId = shape.pointee.nextShapeId
        }
    } else {
        // No time of impact event

        // Advance body
        fastBodySim.pointee.rotation0 = fastBodySim.pointee.transform.q
        fastBodySim.pointee.center0 = fastBodySim.pointee.center

        // Prepare AABBs for broad-phase
        var shapeId = fastBody.pointee.headShapeId
        while shapeId != B2_NULL_INDEX {
            let shape = b2Array_Get(world.pointee.shapes, shapeId)

            // shape->aabb is still valid from above

            let shapeFatAABB = world.pointee.fatAABBs.data! + shapeId
            if b2AABB_Contains(shapeFatAABB.pointee, shape.pointee.aabb) == false {
                let margin = shape.pointee.aabbMargin

                // Note: far from the origin the margin can be snapped to the nearest ULP.
                // This relevant for DP mode. So we lose the broad-phase hysteresis.
                var fatAABB = b2AABB()
                fatAABB.lowerBound.x = shape.pointee.aabb.lowerBound.x - margin
                fatAABB.lowerBound.y = shape.pointee.aabb.lowerBound.y - margin
                fatAABB.upperBound.x = shape.pointee.aabb.upperBound.x + margin
                fatAABB.upperBound.y = shape.pointee.aabb.upperBound.y + margin
                shapeFatAABB.pointee = fatAABB

                if isBullet == false {
                    b2BroadPhase_MarkProxyMoved(&world.pointee.broadPhase, shape.pointee.proxyKey, fatAABB)
                } else {
                    fastBodySim.pointee.flags |= b2_enlargeBulletBounds
                }
            }

            shapeId = shape.pointee.nextShapeId
        }
    }

    // Push sensor hits on the the task context for serial processing.
    for i in 0 ..< context.sensorCount {
        // Skip any sensor hits that occurred after a solid hit
        if context.sensorFractions[i] < context.fraction {
            b2Array_Push(&taskContext.pointee.sensorHits, context.sensorHits[i])
        }
    }
}

/// A body's name for a log message: C's `%s` of `body->name`.
private func b2BodyNameForLog(_ body: UnsafeMutablePointer<b2Body>) -> String {
    let name = UnsafeRawPointer(b2Address(of: &body.pointee.name).base).assumingMemoryBound(to: UInt8.self)
    var length = 0
    while length < body.pointee.name.count && name[length] != 0 {
        length += 1
    }
    return String(decoding: UnsafeBufferPointer(start: name, count: length), as: UTF8.self)
}

// Implements b2ParallelForCallback
private func b2FinalizeBodiesTask(_ startIndex: Int32, _ endIndex: Int32, _ workerIndex: Int32, _ context: UnsafeMutableRawPointer?) {
    let stepContext = context!.assumingMemoryBound(to: b2StepContext.self)
    let world = stepContext.pointee.world!
    let bodies = world.pointee.bodies.data!
    let states = stepContext.pointee.states!
    let sims = stepContext.pointee.sims!

    B2_ASSERT(endIndex <= world.pointee.bodyMoveEvents.count)

    let enableSleep = world.pointee.enableSleep
    let enableContinuous = world.pointee.enableContinuous
    let timeStep = stepContext.pointee.dt
    let invTimeStep = stepContext.pointee.inv_dt
    let worldId = world.pointee.worldId

    // The body move event array should already have the correct size
    let moveEvents = world.pointee.bodyMoveEvents.data!

    let taskContext = world.pointee.taskContexts.data! + workerIndex
    let enlargedSimBitSet = b2Address(of: &taskContext.pointee.enlargedSimBitSet)
    let awakeIslandBitSet = b2Address(of: &taskContext.pointee.awakeIslandBitSet)

    let speculativeDistance = B2_SPECULATIVE_DISTANCE

    for simIndex in startIndex ..< endIndex {
        let state = states + simIndex
        let sim = sims + simIndex

        let v = state.pointee.linearVelocity
        let w = state.pointee.angularVelocity

        if b2IsValidVec2(v) == false || b2IsValidFloat(w) == false {
            let debugBody = bodies + sim.pointee.bodyId
            b2Log("unstable: \(b2BodyNameForLog(debugBody))\n")
        }

        B2_ASSERT(b2IsValidVec2(v))
        B2_ASSERT(b2IsValidFloat(w))

        sim.pointee.center = b2OffsetPos(sim.pointee.center, state.pointee.deltaPosition)
        sim.pointee.transform.q = b2NormalizeRot(b2MulRot(state.pointee.deltaRotation, sim.pointee.transform.q))

        // Use the velocity of the farthest point on the body to account for rotation.
        let maxVelocity = b2Length(v) + b2AbsFloat(w) * sim.pointee.maxExtent

        // Sleep needs to observe position correction as well as true velocity.
        let maxDeltaPosition = b2Length(state.pointee.deltaPosition) + b2AbsFloat(state.pointee.deltaRotation.s) * sim.pointee.maxExtent

        // Position correction is not as important for sleep as true velocity.
        let positionSleepFactor: Float = 0.5
        let sleepVelocity = b2MaxFloat(maxVelocity, positionSleepFactor * invTimeStep * maxDeltaPosition)

        // reset state deltas
        state.pointee.deltaPosition = b2Vec2_zero
        state.pointee.deltaRotation = b2Rot_identity

        sim.pointee.transform.p = b2OffsetPos(sim.pointee.center, b2Neg(b2RotateVector(sim.pointee.transform.q, sim.pointee.localCenter)))

        // cache miss here, however I need the shape list below
        let body = bodies + sim.pointee.bodyId
        body.pointee.bodyMoveIndex = simIndex
        moveEvents[simIndex].transform = sim.pointee.transform
        moveEvents[simIndex].bodyId = b2BodyId(index1: sim.pointee.bodyId + 1, world0: worldId, generation: body.pointee.generation)
        moveEvents[simIndex].userData = body.pointee.userData
        moveEvents[simIndex].fellAsleep = false

        // reset applied force and torque
        sim.pointee.force = b2Vec2_zero
        sim.pointee.torque = 0.0

        // If you hit this then it means you deferred mass computation but never called b2Body_UpdateMassFromShapes
        B2_ASSERT((body.pointee.flags & b2_dirtyMass) == 0)

        // Clear the transient flags (fast, speed capped, had TOI). These flags are conditionally set
        // as part of the code below.
        body.pointee.flags &= ~b2_bodyTransientFlags
        sim.pointee.flags &= ~(b2_isFast | b2_bodyTransientFlags)

        // The body state flag knows about speed capping (used for debug draw).
        body.pointee.flags |= (state.pointee.flags & b2_isSpeedCapped)
        state.pointee.flags &= ~b2_bodyTransientFlags

        if enableSleep == false || (body.pointee.flags & b2_enableSleep) == 0 || sleepVelocity > body.pointee.sleepThreshold {
            // Body is not sleepy
            body.pointee.sleepTime = 0.0

            let safetyFactor = body.pointee.safetyFactor
            let maxMotion = b2MaxFloat(maxDeltaPosition, maxVelocity * timeStep)
            if body.pointee.type == b2_dynamicBody && enableContinuous && maxMotion > safetyFactor * sim.pointee.minExtent {
                // This flag is used for debug draw and contact recycling.
                sim.pointee.flags |= b2_isFast

                // Store fast bullets for processing later.
                // This is deterministic because the order of TOI sweeps doesn't matter.
                if (sim.pointee.flags & b2_isBullet) != 0 {
                    let bulletIndex = b2AtomicFetchAddInt(&stepContext.pointee.bulletBodyCount, 1)
                    stepContext.pointee.bulletBodies![bulletIndex] = simIndex
                } else {
                    b2SolveContinuous(world, simIndex, taskContext, stepContext.pointee.dt)
                }
            } else {
                // Body is safe to advance
                sim.pointee.center0 = sim.pointee.center
                sim.pointee.rotation0 = sim.pointee.transform.q
            }
        } else {
            // Body is safe to advance and is falling asleep
            sim.pointee.center0 = sim.pointee.center
            sim.pointee.rotation0 = sim.pointee.transform.q
            body.pointee.sleepTime += timeStep
        }

        // Any single body in an island can keep it awake
        let island = b2Array_Get(world.pointee.islands, body.pointee.islandId)
        if body.pointee.sleepTime < B2_TIME_TO_SLEEP {
            // keep island awake
            let islandIndex = island.pointee.localIndex
            b2SetBit(&awakeIslandBitSet.pointee, islandIndex)
        } else if island.pointee.constraintRemoveCount > 0 {
            // Body wants to sleep but its island needs splitting first. Track the sleepiest candidate.
            // Break sleep time ties using the island id to ensure determinism. The cross worker reduction
            // breaks ties the same way.
            if body.pointee.sleepTime > taskContext.pointee.splitSleepTime
                || (body.pointee.sleepTime == taskContext.pointee.splitSleepTime && body.pointee.islandId > taskContext.pointee.splitIslandId) {
                taskContext.pointee.splitIslandId = body.pointee.islandId
                taskContext.pointee.splitSleepTime = body.pointee.sleepTime
            }
        }

        // Update shapes AABBs
        let transform = sim.pointee.transform
        let isFast = (sim.pointee.flags & b2_isFast) != 0
        var shapeId = body.pointee.headShapeId
        while shapeId != B2_NULL_INDEX {
            let shape = b2Array_Get(world.pointee.shapes, shapeId)

            if isFast {
                // For fast non-bullet bodies the AABB has already been updated in b2SolveContinuous
                // For fast bullet bodies the AABB will be updated at a later stage

                // Add to enlarged shapes regardless of AABB changes.
                // Bit-set to keep the move array sorted
                b2SetBit(&enlargedSimBitSet.pointee, simIndex)
            } else {
                // Update bounds for slow bodies, including slow bullets.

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

                    // Mark the hierarchy as enlarged using atomic operations.
                    b2BroadPhase_MarkProxyMoved(&world.pointee.broadPhase, shape.pointee.proxyKey, fatAABB)

                    // Bit-set to keep the move array sorted
                    b2SetBit(&enlargedSimBitSet.pointee, simIndex)
                }
            }

            shapeId = shape.pointee.nextShapeId
        }
    }
}

private struct b2BlockDim {
    /// number of items per block (except last block)
    var size: Int32 = 0

    /// total number of blocks
    var count: Int32 = 0
}

// A block is a range of tasks, a start index and count as a sub-array. Each worker receives at
// most M blocks of work. The workers may receive less blocks if there is not sufficient work.
// Each block of work has a minimum number of elements (block size). This in turn may limit the
// number of blocks. If there are many elements then the block size is increased so there are
// still at most M blocks of work per worker. M is a tunable number that has two goals:
// 1. keep M small to reduce overhead
// 2. keep M large enough for other workers to be able to steal work
// The block size is a power of two to make math efficient.
@inline(__always)
private func b2ComputeBlockCount(_ itemCount: Int32, _ minSize: Int32, _ maxBlockCount: Int32) -> b2BlockDim {
    var dim = b2BlockDim()
    if itemCount == 0 {
        return dim
    }

    if itemCount <= minSize * maxBlockCount {
        dim.size = minSize
    } else {
        dim.size = (itemCount + maxBlockCount - 1) / maxBlockCount
    }

    dim.count = (itemCount + dim.size - 1) / dim.size

    B2_ASSERT(dim.count >= 1)
    B2_ASSERT(dim.size * dim.count >= itemCount)

    return dim
}

// Initialize solver blocks for a contiguous range of items. Computes block size internally
// from the same parameters used by b2ComputeBlockCount. The atomic claim counter is zeroed
// so workers can CAS (0, 1) on the first stage that owns these blocks.
private func b2InitBlocks(
    _ blocks: UnsafeMutablePointer<b2SyncBlock>?, _ dim: b2BlockDim, _ itemCount: Int32, _ blockType: UInt8, _ colorIndex: UInt8
) {
    if dim.count == 0 {
        return
    }

    let blocks = blocks!

    B2_ASSERT(itemCount >= dim.count)

    // Compute the number of elements per block
    let blockSize = dim.size

    // Simulation too big
    B2_ASSERT(blockSize <= Int32(UInt16.max))

    for i in 0 ..< dim.count {
        blocks[i].block.startIndex = i * blockSize
        blocks[i].block.count = UInt16(truncatingIfNeeded: blockSize)
        blocks[i].block.blockType = blockType
        blocks[i].block.colorIndex = colorIndex
        b2AtomicStoreInt(&blocks[i].syncIndex, 0)
    }

    // The last block may not be full
    blocks[dim.count - 1].block.count = UInt16(truncatingIfNeeded: itemCount - (dim.count - 1) * blockSize)

    B2_VALIDATE(Int32(blocks[dim.count - 1].block.count) <= blockSize)
    B2_VALIDATE((dim.count - 1) * dim.size + Int32(blocks[dim.count - 1].block.count) == itemCount)
}

@inline(__always)
private func b2InitStage(
    _ stage: UnsafeMutablePointer<b2SolverStage>, _ type: b2SolverStageType, _ blocks: UnsafeMutablePointer<b2SyncBlock>?,
    _ blockCount: Int32, _ colorIndex: UInt8
) -> UnsafeMutablePointer<b2SolverStage> {
    stage.pointee.type = type
    stage.pointee.blocks = blocks
    stage.pointee.blockCount = blockCount
    stage.pointee.colorIndex = colorIndex
    b2AtomicStoreInt(&stage.pointee.completionCount, 0)
    return stage + 1
}

// Initialize one stage per color for each iteration. Used for warm start, solve, relax, and restitution.
// All iterations of a given color share the same b2SyncBlock array so the per-block syncIndex
// grows monotonically across stages within that color.
private func b2InitColorStages(
    _ stage: UnsafeMutablePointer<b2SolverStage>, _ type: b2SolverStageType, _ iterations: Int32, _ activeColorCount: Int32,
    _ colorBlocks: FixedArray24<UnsafeMutablePointer<b2SyncBlock>?>, _ colorBlockCounts: FixedArray24<Int32>,
    _ activeColorIndices: FixedArray24<Int32>
) -> UnsafeMutablePointer<b2SolverStage> {
    var stage = stage
    for _ in 0 ..< iterations {
        for i in 0 ..< activeColorCount {
            stage = b2InitStage(stage, type, colorBlocks[i], colorBlockCounts[i], UInt8(truncatingIfNeeded: activeColorIndices[i]))
        }
    }
    return stage
}

private func b2ExecuteBlock(
    _ stage: UnsafeMutablePointer<b2SolverStage>, _ context: UnsafeMutablePointer<b2StepContext>, _ block: b2SolverBlock,
    _ workerIndex: Int32
) {
    let stageType = stage.pointee.type
    let blockType = b2SolverBlockType(rawValue: UInt32(block.blockType))

    switch stageType {
    case b2_stagePrepareJoints:
        b2PrepareJointsTask(block, context)

    case b2_stagePrepareContacts:
        b2PrepareContacts_Wide(block, context)

    case b2_stageIntegrateVelocities:
        b2IntegrateVelocitiesTask(block, context)

    case b2_stageWarmStart:
        if blockType == b2_graphContactBlock {
            b2WarmStartContacts_Wide(block, context)
        } else if blockType == b2_graphJointBlock {
            b2WarmStartJointsTask(block, context)
        }

    case b2_stageSolve:
        if blockType == b2_graphContactBlock {
            b2PushContacts_Wide(block, context)
        } else if blockType == b2_graphJointBlock {
            let useBias = true
            b2SolveJointsTask(block, context, useBias, workerIndex)
        }

    case b2_stageIntegratePositions:
        b2IntegratePositionsTask(block, context)

    case b2_stageRelax:
        if blockType == b2_graphContactBlock {
            b2SolveContacts_Wide(block, context)
        } else if blockType == b2_graphJointBlock {
            let useBias = false
            b2SolveJointsTask(block, context, useBias, workerIndex)
        }

    case b2_stageRestitution:
        if blockType == b2_graphContactBlock {
            b2ApplyRestitution_Wide(block, context)
        }

    case b2_stageStoreImpulses:
        b2StoreImpulses_Wide(block, context, workerIndex)

    default:
        break
    }
}

// This staggers the worker start indices so they avoid touching the same solver blocks
@inline(__always)
private func GetWorkerStartIndex(_ workerIndex: Int32, _ blockCount: Int32, _ workerCount: Int32) -> Int32 {
    if blockCount <= workerCount {
        return workerIndex < blockCount ? workerIndex : B2_NULL_INDEX
    }

    let blocksPerWorker = blockCount / workerCount
    let remainder = blockCount - blocksPerWorker * workerCount
    return blocksPerWorker * workerIndex + b2MinInt(remainder, workerIndex)
}

// Execute a stage, which is an array of solver blocks, each controlled with an atomic sync index.
// Each worker starts at its home index and sweeps the ring, CAS-claiming any unclaimed blocks.
private func b2ExecuteStage(
    _ stage: UnsafeMutablePointer<b2SolverStage>, _ context: UnsafeMutablePointer<b2StepContext>, _ previousSyncIndex: Int32,
    _ syncIndex: Int32, _ workerIndex: Int32
) {
    var completedCount: Int32 = 0
    let blocks = stage.pointee.blocks!
    let blockCount = stage.pointee.blockCount

    let startIndex = GetWorkerStartIndex(workerIndex, blockCount, context.pointee.workerCount)
    if startIndex == B2_NULL_INDEX {
        return
    }

    B2_ASSERT(0 <= startIndex && startIndex < blockCount)

    var blockIndex = startIndex
    for _ in 0 ..< blockCount {
        // Read before attempting the CAS.
        if b2AtomicLoadInt(blocks[blockIndex].syncIndex) == previousSyncIndex
            && b2AtomicCompareExchangeInt(&blocks[blockIndex].syncIndex, previousSyncIndex, syncIndex) {
            B2_ASSERT(stage.pointee.type != b2_stagePrepareContacts || syncIndex < 2)
            B2_ASSERT(completedCount < blockCount)

            // Pass the descriptor by value -- the wrapping b2SyncBlock holds the atomic
            // syncIndex but we only copy .block, so the struct copy never aliases the CAS target.
            b2ExecuteBlock(stage, context, blocks[blockIndex].block, workerIndex)
            completedCount += 1
        }

        blockIndex += 1
        if blockIndex >= blockCount {
            blockIndex = 0
        }
    }

    b2AtomicFetchAddInt(&stage.pointee.completionCount, completedCount)
}

// Execute a stage on worker 0 (main thread).
private func b2ExecuteMainStage(_ stage: UnsafeMutablePointer<b2SolverStage>, _ context: UnsafeMutablePointer<b2StepContext>, _ syncBits: UInt32) {
    let blockCount = stage.pointee.blockCount
    if blockCount == 0 {
        return
    }

    let workerIndex: Int32 = 0

    if blockCount == 1 {
        b2ExecuteBlock(stage, context, stage.pointee.blocks![0].block, workerIndex)
    } else {
        b2AtomicStoreU32(&context.pointee.atomicSyncBits, syncBits)

        let syncIndex = Int32((syncBits >> 16) & 0xFFFF)
        B2_ASSERT(syncIndex > 0)
        let previousSyncIndex = syncIndex - 1

        b2ExecuteStage(stage, context, previousSyncIndex, syncIndex, workerIndex)

        // C spins here waiting for thieves to finish. With one worker,
        // worker 0 has claimed and completed every block.
        B2_ASSERT(b2AtomicLoadInt(stage.pointee.completionCount) == blockCount)

        b2AtomicStoreInt(&stage.pointee.completionCount, 0)
    }
}

// Parallel solver task
//
// A task: `taskContext` is a b2WorkerContext. Only worker 0's branch, the
// orchestrator, is ported: the world has one worker, so no task runs with
// a worker index above 0, and C's spinning worker loop never runs.
private func b2SolverTask(_ taskContext: UnsafeMutableRawPointer?) {
    let workerContext = taskContext!.assumingMemoryBound(to: b2WorkerContext.self)
    let workerIndex = workerContext.pointee.workerIndex
    let context = workerContext.pointee.context!
    let activeColorCount = context.pointee.activeColorCount
    let stages = context.pointee.stages!

    B2_ASSERT(workerIndex == 0)

    if workerIndex == 0 {
        // The orchestrator slot is a race. The calling thread of b2World_Step also enters here
        // as worker 0, so progress is guaranteed even if the user's task system schedules tasks
        // out of order, has fewer threads than workerCount, or runs the task synchronously
        // inside enqueueTaskFcn. Whoever wins the CAS becomes the orchestrator; the loser
        // returns and lets the spinner-only path handle workers >0.
        if b2AtomicCompareExchangeInt(&context.pointee.mainClaimed, 0, 1) == false {
            return
        }

        // Main thread synchronizes the workers and does work itself.
        //
        // This single task is able to fully complete all work even if all other workers are
        // blocked, so a fully serial task system still drives the simulation forward.

        // Stages are re-used by loops so that I don't need more stages for large substep counts.
        // The sync indices grow monotonically for the body/graph/constraint groupings because they share solver blocks.
        // The stage index and sync indices are combined in to sync bits for atomic synchronization.
        // The workers need to compute the previous sync index for a given stage so that CAS works correctly. This
        // setup makes this easy to do.

        /*
        Stage sequence
        b2_stagePrepareJoints,
        b2_stagePrepareContacts,
        b2_stageIntegrateVelocities,
        b2_stageWarmStart,
        b2_stageSolve,
        b2_stageIntegratePositions,
        b2_stageRelax,
        b2_stageRestitution,
        b2_stageStoreImpulses
        */

        var bodySyncIndex: UInt32 = 1
        var stageIndex: Int32 = 0

        // Prepare joint constraints
        var jointSyncIndex: UInt32 = 1
        var syncBits: UInt32 = (jointSyncIndex << 16) | UInt32(stageIndex)
        B2_ASSERT(stages[stageIndex].type == b2_stagePrepareJoints)
        b2ExecuteMainStage(stages + stageIndex, context, syncBits)
        stageIndex += 1
        jointSyncIndex += 1

        // Prepare contact constraints
        var contactSyncIndex: UInt32 = 1
        syncBits = (contactSyncIndex << 16) | UInt32(stageIndex)
        B2_ASSERT(stages[stageIndex].type == b2_stagePrepareContacts)
        b2ExecuteMainStage(stages + stageIndex, context, syncBits)
        stageIndex += 1
        contactSyncIndex += 1

        // Single-threaded overflow work. These constraints don't fit in the graph coloring.
        b2PrepareJoints_Overflow(context)
        b2PrepareContacts_Overflow(context)

        var graphSyncIndex: UInt32 = 1
        let subStepCount = context.pointee.subStepCount
        for _ in 0 ..< subStepCount {
            // stage index restarted each iteration
            // syncBits still increases monotonically because the upper bits increase each iteration
            var iterationStageIndex = stageIndex

            // Integrate velocities
            syncBits = (bodySyncIndex << 16) | UInt32(iterationStageIndex)
            B2_ASSERT(stages[iterationStageIndex].type == b2_stageIntegrateVelocities)
            b2ExecuteMainStage(stages + iterationStageIndex, context, syncBits)
            iterationStageIndex += 1
            bodySyncIndex += 1

            // Warm start constraints
            b2WarmStartJoints_Overflow(context)
            b2WarmStartContacts_Overflow(context)

            for _ in 0 ..< activeColorCount {
                syncBits = (graphSyncIndex << 16) | UInt32(iterationStageIndex)
                B2_ASSERT(stages[iterationStageIndex].type == b2_stageWarmStart)
                b2ExecuteMainStage(stages + iterationStageIndex, context, syncBits)
                iterationStageIndex += 1
            }
            graphSyncIndex += 1

            // Solve constraints
            var useBias = true
            for _ in 0 ..< ITERATIONS {
                // Overflow constraints have lower priority. Typically these are dynamic-vs-dynamic.
                b2SolveJoints_Overflow(context, useBias)
                b2PushContacts_Overflow(context)

                for _ in 0 ..< activeColorCount {
                    syncBits = (graphSyncIndex << 16) | UInt32(iterationStageIndex)
                    B2_ASSERT(stages[iterationStageIndex].type == b2_stageSolve)
                    b2ExecuteMainStage(stages + iterationStageIndex, context, syncBits)
                    iterationStageIndex += 1
                }
                graphSyncIndex += 1
            }

            // Integrate positions
            B2_ASSERT(stages[iterationStageIndex].type == b2_stageIntegratePositions)
            syncBits = (bodySyncIndex << 16) | UInt32(iterationStageIndex)
            b2ExecuteMainStage(stages + iterationStageIndex, context, syncBits)
            iterationStageIndex += 1
            bodySyncIndex += 1

            // Relax constraints
            useBias = false
            for _ in 0 ..< RELAX_ITERATIONS {
                b2SolveJoints_Overflow(context, useBias)
                b2SolveContacts_Overflow(context)
                for _ in 0 ..< activeColorCount {
                    syncBits = (graphSyncIndex << 16) | UInt32(iterationStageIndex)
                    B2_ASSERT(stages[iterationStageIndex].type == b2_stageRelax)
                    b2ExecuteMainStage(stages + iterationStageIndex, context, syncBits)
                    iterationStageIndex += 1
                }
                graphSyncIndex += 1
            }
        }

        // Advance the stage according to the sub-stepping tasks just completed
        // integrate velocities / warm start / solve / integrate positions / relax
        stageIndex += 1 + activeColorCount + ITERATIONS * activeColorCount + 1 + RELAX_ITERATIONS * activeColorCount

        let restitutionIterations = context.pointee.world!.pointee.restitutionIterations
        if restitutionIterations > 0 && b2AtomicLoadInt(context.pointee.anyRestitution) != 0 {
            for _ in 0 ..< restitutionIterations {
                b2ApplyRestitution_Overflow(context)

                var iterationStageIndex = stageIndex
                for _ in 0 ..< activeColorCount {
                    syncBits = (graphSyncIndex << 16) | UInt32(iterationStageIndex)
                    B2_ASSERT(stages[iterationStageIndex].type == b2_stageRestitution)
                    b2ExecuteMainStage(stages + iterationStageIndex, context, syncBits)
                    iterationStageIndex += 1
                }
                graphSyncIndex += 1
            }
        }

        stageIndex += activeColorCount

        // Store impulses
        b2StoreImpulses_Overflow(context)

        syncBits = (contactSyncIndex << 16) | UInt32(stageIndex)
        B2_ASSERT(stages[stageIndex].type == b2_stageStoreImpulses)
        b2ExecuteMainStage(stages + stageIndex, context, syncBits)

        // Signal workers to finish
        b2AtomicStoreU32(&context.pointee.atomicSyncBits, UInt32.max)

        B2_ASSERT(stageIndex + 1 == context.pointee.stageCount)
        return
    }

    // C's worker loop, for a worker index above 0, spins on the sync bits
    // and executes each stage the orchestrator publishes. The world has one
    // worker, so it never runs.
}

// Implements b2ParallelForCallback
private func b2BulletBodyTask(_ startIndex: Int32, _ endIndex: Int32, _ workerIndex: Int32, _ context: UnsafeMutableRawPointer?) {
    let stepContext = context!.assumingMemoryBound(to: b2StepContext.self)
    let taskContext = stepContext.pointee.world!.pointee.taskContexts.data! + workerIndex

    B2_ASSERT(startIndex <= endIndex)

    for i in startIndex ..< endIndex {
        let simIndex = stepContext.pointee.bulletBodies![i]
        b2SolveContinuous(stepContext.pointee.world!, simIndex, taskContext, stepContext.pointee.dt)
    }
}

// Solve with graph coloring
func b2Solve(_ world: UnsafeMutablePointer<b2World>, _ stepContext: UnsafeMutablePointer<b2StepContext>) {
    let simdShift: Int32 = world.pointee.simdWidth == 8 ? 3 : 2

    // Only count steps that advance the simulation
    world.pointee.stepIndex += 1

    // Are there any awake bodies? This scenario should not be important for profiling.
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let awakeBodyCount = awakeSet.pointee.bodySims.count
    if awakeBodyCount == 0 {
        return
    }

    // Solve constraints using graph coloring
    do {
        // Prepare buffers for bullets
        b2AtomicStoreInt(&stepContext.pointee.bulletBodyCount, 0)
        stepContext.pointee.bulletBodies = b2StackAlloc(
            &world.pointee.stack, awakeBodyCount * Int32(MemoryLayout<Int32>.stride), "bullet bodies"
        )?.bindMemory(to: Int32.self, capacity: Int(awakeBodyCount))

        let graph = b2Address(of: &world.pointee.constraintGraph)
        let colors = b2Address(of: &graph.pointee.colors).base

        stepContext.pointee.sims = awakeSet.pointee.bodySims.data
        stepContext.pointee.states = awakeSet.pointee.bodyStates.data

        // count contacts, joints, and colors
        var activeColorCount: Int32 = 0
        for i in 0 ..< B2_GRAPH_COLOR_COUNT - 1 {
            let perColorContactCount = colors[i].contactSims.count
            let perColorJointCount = colors[i].jointSims.count
            let occupancyCount = perColorContactCount + perColorJointCount
            activeColorCount += occupancyCount > 0 ? 1 : 0
        }

        // prepare for move events
        b2Array_Resize(&world.pointee.bodyMoveEvents, awakeBodyCount)

        let workerCount = world.pointee.workerCount

        // Target 4 blocks per worker to allow work stealing
        let maxBlockCount: Int32 = 4 * workerCount

        // Body blocks are for parallel iteration over bodies directly (integration, update transforms)
        let minBodiesPerBlock: Int32 = 32
        let bodyDim = b2ComputeBlockCount(awakeBodyCount, minBodiesPerBlock, maxBlockCount)

        let minContactsPerBlock: Int32 = 4
        let minJointsPerBlock: Int32 = 4

        // Configure blocks for tasks parallel-for each active graph color
        // The blocks are a mix of wide contact blocks and joint blocks
        var activeColorIndices = FixedArray24<Int32>(repeating: 0)
        var colorContactCounts = FixedArray24<Int32>(repeating: 0)
        var colorJointCounts = FixedArray24<Int32>(repeating: 0)
        var graphContactDims = FixedArray24(repeating: b2BlockDim())
        var graphJointDims = FixedArray24(repeating: b2BlockDim())
        var graphBlockCount: Int32 = 0

        // c is the active color index
        var wideContactCount: Int32 = 0
        var jointCount: Int32 = 0
        var c: Int32 = 0
        for i in 0 ..< B2_GRAPH_COLOR_COUNT - 1 {
            let colorContactCount = colors[i].contactSims.count
            let colorJointCount = colors[i].jointSims.count

            if colorContactCount + colorJointCount == 0 {
                continue
            }

            activeColorIndices[c] = i

            // Ceiling for wide constraint count
            let colorContactCountW: Int32 = colorContactCount > 0 ? ((colorContactCount - 1) >> simdShift) + 1 : 0
            wideContactCount += colorContactCountW
            colorContactCounts[c] = colorContactCountW

            colorJointCounts[c] = colorJointCount
            jointCount += colorJointCount

            // Graph solver block dimensions
            graphContactDims[c] = b2ComputeBlockCount(colorContactCountW, minContactsPerBlock, maxBlockCount)
            graphJointDims[c] = b2ComputeBlockCount(colorJointCount, minJointsPerBlock, maxBlockCount)
            graphBlockCount += graphContactDims[c].count + graphJointDims[c].count

            c += 1
        }
        activeColorCount = c

        // Prepare and store run as one flat parallel-for over the entire wide constraint range,
        // partitioned into uniformly sized blocks. Color info is consulted inside the task via
        // a small span array, so blocks do not need to honor color boundaries here.
        let contactPrepareDim = b2ComputeBlockCount(wideContactCount, minContactsPerBlock, maxBlockCount)
        let jointPrepareDim = b2ComputeBlockCount(jointCount, minJointsPerBlock, maxBlockCount)

        let wideContactConstraintByteCount = b2GetWideContactConstraintByteCount(world.pointee.simdWidth)
        let wideContactConstraints = b2StackAlloc(
            &world.pointee.stack, wideContactCount * wideContactConstraintByteCount, "contact constraint"
        )

        let overflow = colors + B2_OVERFLOW_INDEX
        let overflowCount = overflow.pointee.contactSims.count
        let overflowContacts = b2StackAlloc(
            &world.pointee.stack, overflowCount * Int32(MemoryLayout<b2ContactConstraint>.stride), "overflow contact constraint"
        )?.bindMemory(to: b2ContactConstraint.self, capacity: Int(overflowCount))
        overflow.pointee.overflowConstraints = overflowContacts

        // Build the span table for the flat prepare/store parallel-for while I slice the
        // wide constraint buffer across colors. One entry per active color plus a sentinel
        // at wideContactCount.
        withUnsafeTemporaryAllocation(of: b2ContactPrepareSpan.self, capacity: Int(B2_GRAPH_COLOR_COUNT + 1)) { contactSpanBuffer in
        withUnsafeTemporaryAllocation(of: b2JointPrepareSpan.self, capacity: Int(B2_GRAPH_COLOR_COUNT + 1)) { jointSpanBuffer in
        withUnsafeTemporaryAllocation(of: b2WorkerContext.self, capacity: Int(B2_MAX_WORKERS)) { workerContextBuffer in
            let contactPrepareSpans = contactSpanBuffer.baseAddress!
            let jointPrepareSpans = jointSpanBuffer.baseAddress!
            contactPrepareSpans.initialize(repeating: b2ContactPrepareSpan(), count: contactSpanBuffer.count)
            jointPrepareSpans.initialize(repeating: b2JointPrepareSpan(), count: jointSpanBuffer.count)

            // Distribute transient constraints to each graph color and prepare spans
            do {
                var wideBase: Int32 = 0
                var jointBase: Int32 = 0
                for i in 0 ..< activeColorCount {
                    let j = activeColorIndices[i]
                    let color = colors + j

                    let colorContactCount = color.pointee.contactSims.count
                    contactPrepareSpans[i].start = wideBase
                    contactPrepareSpans[i].count = colorContactCount
                    contactPrepareSpans[i].contacts = color.pointee.contactSims.data

                    if colorContactCount == 0 {
                        color.pointee.wideConstraints = nil
                        color.pointee.wideConstraintCount = 0
                    } else {
                        color.pointee.wideConstraints = wideContactConstraints! + Int(wideBase * wideContactConstraintByteCount)

                        let colorContactCountW = ((colorContactCount - 1) >> simdShift) + 1
                        color.pointee.wideConstraintCount = colorContactCountW

                        // Zero remainder lanes in the tail wide slot so prepare workers don't need to
                        // initialize them.
                        if (colorContactCount & (world.pointee.simdWidth - 1)) != 0 {
                            (color.pointee.wideConstraints! + Int((colorContactCountW - 1) * wideContactConstraintByteCount))
                                .initializeMemory(as: UInt8.self, repeating: 0, count: Int(wideContactConstraintByteCount))
                        }

                        wideBase += colorContactCountW
                    }

                    jointPrepareSpans[i].start = jointBase
                    jointPrepareSpans[i].count = color.pointee.jointSims.count
                    jointPrepareSpans[i].joints = color.pointee.jointSims.data
                    jointBase += color.pointee.jointSims.count
                }

                // Sentinel
                contactPrepareSpans[activeColorCount].start = wideContactCount
                contactPrepareSpans[activeColorCount].count = 0
                contactPrepareSpans[activeColorCount].contacts = nil
                B2_ASSERT(wideBase == wideContactCount)

                jointPrepareSpans[activeColorCount].start = jointCount
                jointPrepareSpans[activeColorCount].count = 0
                jointPrepareSpans[activeColorCount].joints = nil
                B2_ASSERT(jointBase == jointCount)
            }

            var stageCount: Int32 = 0

            // b2_stagePrepareJoints
            stageCount += 1
            // b2_stagePrepareContacts
            stageCount += 1
            // b2_stageIntegrateVelocities
            stageCount += 1
            // b2_stageWarmStart
            stageCount += activeColorCount
            // b2_stageSolve
            stageCount += ITERATIONS * activeColorCount
            // b2_stageIntegratePositions
            stageCount += 1
            // b2_stageRelax
            stageCount += RELAX_ITERATIONS * activeColorCount
            // b2_stageRestitution
            stageCount += activeColorCount
            // b2_stageStoreImpulses
            stageCount += 1

            let stages = b2StackAlloc(&world.pointee.stack, stageCount * b2_solverStageByteCount, "stages")!
                .bindMemory(to: b2SolverStage.self, capacity: Int(stageCount))
            let bodyBlocks = b2StackAlloc(&world.pointee.stack, bodyDim.count * b2_syncBlockByteCount, "body blocks")?
                .bindMemory(to: b2SyncBlock.self, capacity: Int(bodyDim.count))
            let contactBlocks = b2StackAlloc(&world.pointee.stack, contactPrepareDim.count * b2_syncBlockByteCount, "contact blocks")?
                .bindMemory(to: b2SyncBlock.self, capacity: Int(contactPrepareDim.count))
            let jointBlocks = b2StackAlloc(&world.pointee.stack, jointPrepareDim.count * b2_syncBlockByteCount, "joint blocks")?
                .bindMemory(to: b2SyncBlock.self, capacity: Int(jointPrepareDim.count))
            let graphBlocks = b2StackAlloc(&world.pointee.stack, graphBlockCount * b2_syncBlockByteCount, "graph blocks")?
                .bindMemory(to: b2SyncBlock.self, capacity: Int(graphBlockCount))

            // Split an awake island. This modifies:
            // - stack allocator
            // - world island array and solver set
            // - island indices on bodies, contacts, and joints
            // I'm squeezing this task in here because it may be expensive and this is a safe place to put it.
            // Note: cannot split islands in parallel with FinalizeBodies
            var splitIslandTask: UnsafeMutableRawPointer? = nil
            if world.pointee.splitIslandId != B2_NULL_INDEX {
                if world.pointee.taskCount < B2_MAX_TASKS {
                    splitIslandTask = world.pointee.enqueueTaskFcn!(b2SplitIslandTask, UnsafeMutableRawPointer(world), world.pointee.userTaskContext)
                    world.pointee.taskCount += 1
                    world.pointee.activeTaskCount += splitIslandTask == nil ? 0 : 1
                } else {
                    b2SplitIslandTask(UnsafeMutableRawPointer(world))
                }
            }

            // Prepare body blocks
            b2InitBlocks(bodyBlocks, bodyDim, awakeBodyCount, UInt8(b2_bodyBlock.rawValue), UInt8.max)

            // Prepare blocks as a single flat parallel-for over the whole constraint range.
            // The task walks spans to decode flat slot indices back to per-color arrays.
            b2InitBlocks(contactBlocks, contactPrepareDim, wideContactCount, UInt8(b2_contactBlock.rawValue), UInt8.max)
            b2InitBlocks(jointBlocks, jointPrepareDim, jointCount, UInt8(b2_jointBlock.rawValue), UInt8.max)

            // Prepare graph work blocks. Each color gets joint blocks followed by contact blocks.
            var graphColorBlocks = FixedArray24<UnsafeMutablePointer<b2SyncBlock>?>(repeating: nil)
            var baseGraphBlock = graphBlocks
            var graphBlockCounts = FixedArray24<Int32>(repeating: 0)
            for i in 0 ..< activeColorCount {
                graphColorBlocks[i] = baseGraphBlock

                let colorIndex = UInt8(truncatingIfNeeded: activeColorIndices[i])
                b2InitBlocks(baseGraphBlock, graphJointDims[i], colorJointCounts[i], UInt8(b2_graphJointBlock.rawValue), colorIndex)
                baseGraphBlock = baseGraphBlock.map { $0 + graphJointDims[i].count }

                b2InitBlocks(baseGraphBlock, graphContactDims[i], colorContactCounts[i], UInt8(b2_graphContactBlock.rawValue), colorIndex)
                baseGraphBlock = baseGraphBlock.map { $0 + graphContactDims[i].count }

                graphBlockCounts[i] = graphJointDims[i].count + graphContactDims[i].count
            }

            B2_ASSERT(graphBlocks == nil || baseGraphBlock! - graphBlocks! == Int(graphBlockCount))

            var stage = stages
            stage = b2InitStage(stage, b2_stagePrepareJoints, jointBlocks, jointPrepareDim.count, UInt8.max)
            stage = b2InitStage(stage, b2_stagePrepareContacts, contactBlocks, contactPrepareDim.count, UInt8.max)
            stage = b2InitStage(stage, b2_stageIntegrateVelocities, bodyBlocks, bodyDim.count, UInt8.max)
            stage = b2InitColorStages(stage, b2_stageWarmStart, 1, activeColorCount, graphColorBlocks, graphBlockCounts, activeColorIndices)
            stage = b2InitColorStages(stage, b2_stageSolve, ITERATIONS, activeColorCount, graphColorBlocks, graphBlockCounts, activeColorIndices)
            stage = b2InitStage(stage, b2_stageIntegratePositions, bodyBlocks, bodyDim.count, UInt8.max)
            stage = b2InitColorStages(
                stage, b2_stageRelax, RELAX_ITERATIONS, activeColorCount, graphColorBlocks, graphBlockCounts, activeColorIndices
            )
            stage = b2InitColorStages(stage, b2_stageRestitution, 1, activeColorCount, graphColorBlocks, graphBlockCounts, activeColorIndices)
            stage = b2InitStage(stage, b2_stageStoreImpulses, contactBlocks, contactPrepareDim.count, UInt8.max)

            B2_ASSERT(Int32(stage - stages) == stageCount)

            B2_ASSERT(workerCount <= B2_MAX_WORKERS)
            let workerContext = workerContextBuffer.baseAddress!
            workerContext.initialize(repeating: b2WorkerContext(), count: workerContextBuffer.count)

            stepContext.pointee.graph = graph
            stepContext.pointee.activeColorCount = activeColorCount
            stepContext.pointee.workerCount = workerCount
            stepContext.pointee.stageCount = stageCount
            stepContext.pointee.stages = stages
            stepContext.pointee.wideContactConstraints = wideContactConstraints
            stepContext.pointee.contactPrepareSpans = contactPrepareSpans
            stepContext.pointee.wideContactCount = wideContactCount
            stepContext.pointee.jointPrepareSpans = jointPrepareSpans
            b2AtomicStoreU32(&stepContext.pointee.atomicSyncBits, 0)
            b2AtomicStoreInt(&stepContext.pointee.mainClaimed, 0)

            let jointIdCapacity = b2GetIdCapacity(world.pointee.jointIdPool)
            let contactIdCapacity = b2GetIdCapacity(world.pointee.contactIdPool)
            for i in 0 ..< workerCount {
                let taskContext = b2Array_Get(world.pointee.taskContexts, i)
                b2SetBitCountAndClear(&taskContext.pointee.jointStateBitSet, jointIdCapacity)
                b2SetBitCountAndClear(&taskContext.pointee.hitEventBitSet, contactIdCapacity)
                taskContext.pointee.hasHitEvents = false

                workerContext[i].context = stepContext
                workerContext[i].workerIndex = i

                if world.pointee.taskCount < B2_MAX_TASKS {
                    workerContext[i].userTask = world.pointee.enqueueTaskFcn!(
                        b2SolverTask, UnsafeMutableRawPointer(workerContext + i), world.pointee.userTaskContext
                    )
                    world.pointee.taskCount += 1
                    world.pointee.activeTaskCount += workerContext[i].userTask == nil ? 0 : 1
                } else {
                    workerContext[i].userTask = nil
                    b2SolverTask(UnsafeMutableRawPointer(workerContext + i))
                }
            }

            // The calling thread of b2World_Step also enters b2SolverTask as worker 0 and races for the
            // orchestrator slot via the CAS inside. This guarantees progress even when the user's task
            // system can't run the queued worker 0 promptly: it might schedule out of order, have fewer
            // threads than workerCount, or invert priority by parking the calling thread in finishTaskFcn.
            // Whoever wins the CAS becomes the orchestrator; the loser returns and lets the spinner-only
            // path handle workers >0.
            var callerContext = b2WorkerContext(context: stepContext, workerIndex: 0, userTask: nil)
            withUnsafeMutablePointer(to: &callerContext) { b2SolverTask(UnsafeMutableRawPointer($0)) }

            // Finish constraint solve
            for i in 0 ..< workerCount {
                if workerContext[i].userTask != nil {
                    world.pointee.finishTaskFcn!(workerContext[i].userTask, world.pointee.userTaskContext)
                    world.pointee.activeTaskCount -= 1
                }
            }

            // Finish island split
            if splitIslandTask != nil {
                world.pointee.finishTaskFcn!(splitIslandTask, world.pointee.userTaskContext)
                world.pointee.activeTaskCount -= 1
            }
            world.pointee.splitIslandId = B2_NULL_INDEX

            // Prepare contact, enlarged body, and island bit sets used in body finalization.
            let awakeIslandCount = awakeSet.pointee.islandSims.count
            for i in 0 ..< world.pointee.workerCount {
                let taskContext = world.pointee.taskContexts.data! + i
                taskContext.pointee.sensorHits.count = 0
                b2SetBitCountAndClear(&taskContext.pointee.enlargedSimBitSet, awakeBodyCount)
                b2SetBitCountAndClear(&taskContext.pointee.awakeIslandBitSet, awakeIslandCount)
                taskContext.pointee.splitIslandId = B2_NULL_INDEX
                taskContext.pointee.splitSleepTime = 0.0
            }

            // Finish the user tree task that was queued earlier in the time step. This must be complete before touching the
            // broad-phase.
            if world.pointee.userTreeTask != nil {
                world.pointee.finishTaskFcn!(world.pointee.userTreeTask, world.pointee.userTaskContext)
                world.pointee.userTreeTask = nil
                world.pointee.activeTaskCount -= 1
            }

            b2ValidateNoEnlarged(world.pointee.broadPhase)

            // Finalize bodies. Must happen after the constraint solver and after island splitting.
            b2ParallelFor(world, b2FinalizeBodiesTask, awakeBodyCount, 64, UnsafeMutableRawPointer(stepContext))

            b2StackFree(&world.pointee.stack, graphBlocks)
            b2StackFree(&world.pointee.stack, jointBlocks)
            b2StackFree(&world.pointee.stack, contactBlocks)
            b2StackFree(&world.pointee.stack, bodyBlocks)
            b2StackFree(&world.pointee.stack, stages)
            b2StackFree(&world.pointee.stack, overflowContacts)
            b2StackFree(&world.pointee.stack, wideContactConstraints)

            // The spans and worker contexts were C's stack arrays: they end here.
            stepContext.pointee.contactPrepareSpans = nil
            stepContext.pointee.jointPrepareSpans = nil
        }
        }
        }
    }

    // Report joint events
    do {
        // Gather bits for all joints that have force/torque events
        let jointStateBitSet = b2Address(of: &world.pointee.taskContexts[0].jointStateBitSet)
        for i in 1 ..< world.pointee.workerCount {
            b2InPlaceUnion(&jointStateBitSet.pointee, world.pointee.taskContexts[i].jointStateBitSet)
        }

        do {
            let wordCount = jointStateBitSet.pointee.blockCount
            let bits = jointStateBitSet.pointee.bits

            let jointArray = world.pointee.joints.data
            let worldIndex0 = world.pointee.worldId

            for k in 0 ..< wordCount {
                var word = bits![Int(k)]
                while word != 0 {
                    let ctz = b2CTZ64(word)
                    let jointId = Int32(64 * k + ctz)

                    B2_ASSERT(jointId < world.pointee.joints.capacity)

                    let joint = jointArray! + jointId

                    B2_ASSERT(joint.pointee.setIndex == b2_awakeSet)

                    let event = b2JointEvent(
                        jointId: b2JointId(index1: jointId + 1, world0: worldIndex0, generation: joint.pointee.generation),
                        userData: joint.pointee.userData
                    )

                    b2Array_Push(&world.pointee.jointEvents, event)

                    // Clear the smallest set bit
                    word = word & (word - 1)
                }
            }
        }
    }

    // Report hit events
    do {
        B2_ASSERT(world.pointee.contactHitEvents.count == 0)

        // Fast path: skip if no worker flagged any hit-event candidates during impulse storing.
        var anyHitEvents = false
        for i in 0 ..< world.pointee.workerCount {
            if world.pointee.taskContexts[i].hasHitEvents {
                anyHitEvents = true
                break
            }
        }

        if anyHitEvents {
            // Union per-worker bits into worker 0's bit set.
            let hitEventBitSet = b2Address(of: &world.pointee.taskContexts[0].hitEventBitSet)
            for i in 1 ..< world.pointee.workerCount {
                if world.pointee.taskContexts[i].hasHitEvents {
                    b2InPlaceUnion(&hitEventBitSet.pointee, world.pointee.taskContexts[i].hitEventBitSet)
                }
            }

            let threshold = world.pointee.hitEventThreshold
            let colors = b2Address(of: &world.pointee.constraintGraph.colors).base
            let contactArray = world.pointee.contacts.data!
            let shapeArray = world.pointee.shapes.data!
            let worldId = world.pointee.worldId

            let wordCount = hitEventBitSet.pointee.blockCount
            let bits = hitEventBitSet.pointee.bits
            for k in 0 ..< wordCount {
                var word = bits![Int(k)]
                while word != 0 {
                    let ctz = b2CTZ64(word)
                    let contactId = Int32(64 * k + ctz)

                    let contact = contactArray + contactId
                    B2_ASSERT(contact.pointee.setIndex == b2_awakeSet && contact.pointee.colorIndex != B2_NULL_INDEX)

                    let color = colors + contact.pointee.colorIndex
                    let contactSim = color.pointee.contactSims.data! + contact.pointee.localIndex

                    var event = b2ContactHitEvent()
                    event.approachSpeed = threshold

                    var bestPoint: UnsafeMutablePointer<b2ManifoldPoint>? = nil
                    let pointCount = contactSim.pointee.manifold.pointCount
                    let points = b2Address(of: &contactSim.pointee.manifold.points).base
                    for p in 0 ..< pointCount {
                        let mp = points + p
                        let approachSpeed = -mp.pointee.normalVelocity

                        // Need to check total impulse because the point may be speculative and not colliding
                        if approachSpeed > event.approachSpeed && mp.pointee.totalNormalImpulse > 0.0 {
                            event.approachSpeed = approachSpeed
                            bestPoint = mp
                        }
                    }

                    B2_VALIDATE(bestPoint != nil)

                    if let bestPoint {
                        event.normal = contactSim.pointee.manifold.normal

                        let shapeA = shapeArray + contactSim.pointee.shapeIdA
                        let shapeB = shapeArray + contactSim.pointee.shapeIdB

                        // World contact point reconstructed from a body center of mass and the matching
                        // anchor. The anchors were built with the manifold, so a body that has moved since
                        // drags the point with it. A static body has not moved, prefer one so the common
                        // case of a fast body striking the world stays exact.
                        let bodyA = b2Array_Get(world.pointee.bodies, shapeA.pointee.bodyId)
                        let bodyB = b2Array_Get(world.pointee.bodies, shapeB.pointee.bodyId)
                        if bodyA.pointee.type != b2_staticBody && bodyB.pointee.type == b2_staticBody {
                            let bodySimB = b2GetBodySim(world, bodyB)
                            event.point = b2OffsetPos(bodySimB.pointee.center, bestPoint.pointee.anchorB)
                        } else {
                            let bodySimA = b2GetBodySim(world, bodyA)
                            event.point = b2OffsetPos(bodySimA.pointee.center, bestPoint.pointee.anchorA)
                        }

                        event.shapeIdA = b2ShapeId(index1: shapeA.pointee.id + 1, world0: worldId, generation: shapeA.pointee.generation)
                        event.shapeIdB = b2ShapeId(index1: shapeB.pointee.id + 1, world0: worldId, generation: shapeB.pointee.generation)

                        event.contactId = b2ContactId(
                            index1: contact.pointee.contactId + 1, world0: worldId, padding: 0, generation: contact.pointee.generation
                        )

                        b2Array_Push(&world.pointee.contactHitEvents, event)
                    }

                    // Clear the smallest set bit
                    word = word & (word - 1)
                }
            }
        }
    }

    do {
        let bp = b2Address(of: &world.pointee.broadPhase)
        let trees = b2Address(of: &bp.pointee.trees).base
        b2DynamicTree_Refit(&trees[Int(b2_kinematicBody.rawValue)])
        b2DynamicTree_Refit(&trees[Int(b2_dynamicBody.rawValue)])

        b2ValidateBroadphase(world.pointee.broadPhase)
    }

    // Bullets are processed after the broad-phase refit so they can query the
    // final non-bullet world.
    let bulletBodyCount = b2AtomicLoadInt(stepContext.pointee.bulletBodyCount)
    if bulletBodyCount > 0 {
        // Fast bullet bodies
        // Note: a bullet body may be moving slow
        let minRange: Int32 = 8
        b2ParallelFor(world, b2BulletBodyTask, bulletBodyCount, minRange, UnsafeMutableRawPointer(stepContext))

        let broadPhase = b2Address(of: &world.pointee.broadPhase)
        let dynamicTree = b2Address(of: &broadPhase.pointee.trees).base + Int(b2_dynamicBody.rawValue)

        // Fast array access is important here
        let bodyArray = world.pointee.bodies.data!
        let bodySimArray = awakeSet.pointee.bodySims.data!
        let shapeArray = world.pointee.shapes.data!
        let bulletBodySimIndices = stepContext.pointee.bulletBodies!

        // Serially enlarge broad-phase proxies for bullet shapes.
        // This loop has non-deterministic order but it shouldn't affect the result.
        for i in 0 ..< bulletBodyCount {
            let bulletBodySim = bodySimArray + bulletBodySimIndices[i]

            // It is worth tracking this flag because bullets may be moving slowly.
            if (bulletBodySim.pointee.flags & b2_enlargeBulletBounds) == 0 {
                continue
            }

            // Clear flag
            bulletBodySim.pointee.flags &= ~b2_enlargeBulletBounds

            let bodyId = bulletBodySim.pointee.bodyId
            B2_ASSERT(0 <= bodyId && bodyId < world.pointee.bodies.count)
            let bulletBody = bodyArray + bodyId

            var shapeId = bulletBody.pointee.headShapeId
            while shapeId != B2_NULL_INDEX {
                let shape = shapeArray + shapeId
                let proxyKey = shape.pointee.proxyKey
                let proxyId = B2_PROXY_ID(proxyKey)
                B2_VALIDATE(B2_PROXY_TYPE(proxyKey) == b2_dynamicBody)

                let treeAABB = b2DynamicTree_GetProxyBounds(dynamicTree.pointee, proxyId)
                let shapeFatAABB = world.pointee.fatAABBs[shapeId]

                // Double check containment because a bullet can have multiple
                // shapes and maybe just one needs an update.
                if b2AABB_Contains(treeAABB, shapeFatAABB) == false {
                    b2DynamicTree_EnlargeProxy(&dynamicTree.pointee, proxyId, shapeFatAABB)
                }

                shapeId = shape.pointee.nextShapeId
            }
        }
    }

    // Need to free this even if no bullets got processed.
    b2StackFree(&world.pointee.stack, stepContext.pointee.bulletBodies)
    stepContext.pointee.bulletBodies = nil
    b2AtomicStoreInt(&stepContext.pointee.bulletBodyCount, 0)

    // Report sensor hits. This may include bullets sensor hits.
    do {
        let workerCount = world.pointee.workerCount
        B2_ASSERT(workerCount == world.pointee.taskContexts.count)

        for i in 0 ..< workerCount {
            let taskContext = world.pointee.taskContexts.data! + i
            let hitCount = taskContext.pointee.sensorHits.count
            let hits = taskContext.pointee.sensorHits.data

            for j in 0 ..< hitCount {
                let hit = hits![j]
                let sensorShape = b2Array_Get(world.pointee.shapes, hit.sensorId)
                let visitor = b2Array_Get(world.pointee.shapes, hit.visitorId)

                let sensor = b2Array_Get(world.pointee.sensors, sensorShape.pointee.sensorIndex)
                let shapeRef = b2Visitor(shapeId: hit.visitorId, generation: visitor.pointee.generation)
                b2Array_Push(&sensor.pointee.hits, shapeRef)
            }
        }
    }

    // Island sleeping
    // This must be done last because putting islands to sleep invalidates the enlarged body bits.
    // todo_erin figure out how to do this in parallel with tree refit
    if world.pointee.enableSleep == true {
        // Collect split island candidate for the next time step. No need to split if sleeping is disabled.
        B2_ASSERT(world.pointee.splitIslandId == B2_NULL_INDEX)
        var splitSleepTimer: Float = 0.0
        for i in 0 ..< world.pointee.workerCount {
            let taskContext = world.pointee.taskContexts.data! + i
            if taskContext.pointee.splitIslandId != B2_NULL_INDEX && taskContext.pointee.splitSleepTime >= splitSleepTimer {
                B2_ASSERT(taskContext.pointee.splitSleepTime > 0.0)

                // Tie breaking for determinism. Largest island id wins. Needed due to work stealing.
                if taskContext.pointee.splitSleepTime == splitSleepTimer && taskContext.pointee.splitIslandId < world.pointee.splitIslandId {
                    continue
                }

                world.pointee.splitIslandId = taskContext.pointee.splitIslandId
                splitSleepTimer = taskContext.pointee.splitSleepTime
            }
        }

        let awakeIslandBitSet = b2Address(of: &world.pointee.taskContexts[0].awakeIslandBitSet)
        for i in 1 ..< world.pointee.workerCount {
            b2InPlaceUnion(&awakeIslandBitSet.pointee, world.pointee.taskContexts[i].awakeIslandBitSet)
        }

        // Need to process in reverse because this moves islands to sleeping solver sets.
        let islands = awakeSet.pointee.islandSims.data
        let count = awakeSet.pointee.islandSims.count
        var islandIndex = count - 1
        while islandIndex >= 0 {
            if b2GetBit(awakeIslandBitSet.pointee, islandIndex) == true {
                // this island is still awake
                islandIndex -= 1
                continue
            }

            let island = islands! + islandIndex
            let islandId = island.pointee.islandId

            b2TrySleepIsland(world, islandId)
            islandIndex -= 1
        }

        b2ValidateSolverSets(world)
    }
}
