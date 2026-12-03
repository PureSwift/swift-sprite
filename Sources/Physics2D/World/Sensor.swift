//
//  Sensor.swift
//  Physics2D
//
//  Box2D's sensor.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  C sorts a sensor's overlaps with `qsort` and `b2CompareVisitors`. Here
//  `b2SortVisitors` sorts in place by the same comparison, with a heap sort.
//  Neither sort is stable, but the order of visitors with equal shape ids
//  can't be seen: the sort is followed by removing duplicates, which keeps
//  one of each shape id, and the visitors of one shape id are copies of the
//  same shape in the same step (its id and generation, from the overlap
//  query or from a continuous hit of this step), so any one of them is the
//  same value.
//

private struct b2SensorQueryContext {
    var world: UnsafeMutablePointer<b2World>
    var taskContext: UnsafeMutablePointer<b2SensorTaskContext>
    var sensor: UnsafeMutablePointer<b2Sensor>
    var sensorShape: UnsafeMutablePointer<b2Shape>
    var transform: b2WorldTransform
}

// Sensor shapes need to
// - detect begin and end overlap events
// - events must be reported in deterministic order
// - maintain an active list of overlaps for query

// Assumption
// - sensors don't detect shapes on the same body

// Algorithm
// Query all sensors for overlaps
// Check against previous overlaps

// Data structures
// Each sensor has an double buffered array of overlaps
// These overlaps use a shape reference with index and generation

private func b2SensorQueryCallback(_ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?) -> Bool {
    let shapeId = Int32(truncatingIfNeeded: userData)

    let queryContext = context!.assumingMemoryBound(to: b2SensorQueryContext.self)
    let sensorShape = queryContext.pointee.sensorShape
    let sensorShapeId = sensorShape.pointee.id

    if shapeId == sensorShapeId {
        return true
    }

    let world = queryContext.pointee.world
    let otherShape = b2Array_Get(world.pointee.shapes, shapeId)

    // Are sensor events enabled on the other shape?
    if otherShape.pointee.enableSensorEvents == false {
        return true
    }

    // Skip shapes on the same body
    if otherShape.pointee.bodyId == sensorShape.pointee.bodyId {
        return true
    }

    // Check filter
    if b2ShouldShapesCollide(sensorShape.pointee.filter, otherShape.pointee.filter) == false {
        return true
    }

    // Custom user filter
    if sensorShape.pointee.enableCustomFiltering || otherShape.pointee.enableCustomFiltering {
        if let customFilterFcn = queryContext.pointee.world.pointee.customFilterFcn {
            let idA = b2ShapeId(index1: sensorShapeId + 1, world0: world.pointee.worldId, generation: sensorShape.pointee.generation)
            let idB = b2ShapeId(index1: shapeId + 1, world0: world.pointee.worldId, generation: otherShape.pointee.generation)
            let shouldCollide = customFilterFcn(idA, idB, queryContext.pointee.world.pointee.customFilterContext)
            if shouldCollide == false {
                return true
            }
        }
    }

    // The relative pose is differenced in double so sensor overlap stays exact far from the origin
    let otherTransform = b2GetBodyTransform(world, otherShape.pointee.bodyId)

    var input = b2DistanceInput()
    input.proxyA = b2MakeShapeDistanceProxy(sensorShape)
    input.proxyB = b2MakeShapeDistanceProxy(otherShape)
    input.transform = b2InvMulWorldTransforms(queryContext.pointee.transform, otherTransform)
    input.useRadii = true
    var cache = b2SimplexCache()
    let output = b2ComputeShapeDistance(input, &cache, nil, 0)

    let overlaps = output.distance < 10.0 * FLT_EPSILON
    if overlaps == false {
        return true
    }

    // Record the overlap
    let sensor = queryContext.pointee.sensor
    let shapeRef = b2Array_Emplace(&sensor.pointee.overlaps2)
    shapeRef.initialize(to: b2Visitor())
    shapeRef.pointee.shapeId = shapeId
    shapeRef.pointee.generation = otherShape.pointee.generation

    return true
}

/// C's `qsort` comparison: -1 when `a` sorts first, otherwise 1 (never 0).
private func b2CompareVisitors(_ a: UnsafePointer<b2Visitor>, _ b: UnsafePointer<b2Visitor>) -> Int32 {
    let sa = a
    let sb = b

    if sa.pointee.shapeId < sb.pointee.shapeId {
        return -1
    }

    return 1
}

/// C's `qsort( visitors, count, sizeof( b2Visitor ), b2CompareVisitors )`:
/// sorts in place by `b2CompareVisitors`, ascending shape id. A heap sort, so
/// no recursion and no allocation. Not stable, as qsort isn't: visitors of
/// equal shape id may come out in any order (see the note at the top).
func b2SortVisitors(_ visitors: UnsafeMutablePointer<b2Visitor>?, _ count: Int32) {
    guard let visitors, count > 1 else {
        return
    }

    // "a sorts before b", by C's comparison.
    @inline(__always)
    func less(_ a: Int32, _ b: Int32) -> Bool {
        b2CompareVisitors(visitors + a, visitors + b) < 0
    }

    @inline(__always)
    func siftDown(_ start: Int32, _ end: Int32) {
        var root = start
        while true {
            var child = 2 * root + 1
            if child >= end {
                return
            }
            if child + 1 < end && less(child, child + 1) {
                child += 1
            }
            if less(root, child) {
                let swap = visitors[root]
                visitors[root] = visitors[child]
                visitors[child] = swap
                root = child
            } else {
                return
            }
        }
    }

    var start = count / 2
    while start > 0 {
        start -= 1
        siftDown(start, count)
    }

    var end = count
    while end > 1 {
        end -= 1
        let swap = visitors[0]
        visitors[0] = visitors[end]
        visitors[end] = swap
        siftDown(0, end)
    }
}

private func b2SensorTask(_ startIndex: Int32, _ endIndex: Int32, _ threadIndex: Int32, _ context: UnsafeMutableRawPointer?) {
    let world = context!.assumingMemoryBound(to: b2World.self)
    let taskContext = world.pointee.sensorTaskContexts.data! + threadIndex

    B2_ASSERT(startIndex < endIndex)

    let trees = b2Address(of: &world.pointee.broadPhase.trees).base
    for sensorIndex in startIndex ..< endIndex {
        let sensor = b2Array_Get(world.pointee.sensors, sensorIndex)
        let sensorShape = b2Array_Get(world.pointee.shapes, sensor.pointee.shapeId)

        // Swap overlap arrays
        let temp = sensor.pointee.overlaps1
        sensor.pointee.overlaps1 = sensor.pointee.overlaps2
        sensor.pointee.overlaps2 = temp
        b2Array_Clear(&sensor.pointee.overlaps2)

        // Append sensor hits
        let hitCount = sensor.pointee.hits.count
        for i in 0 ..< hitCount {
            b2Array_Push(&sensor.pointee.overlaps2, sensor.pointee.hits.data![Int(i)])
        }

        // Clear the hits
        b2Array_Clear(&sensor.pointee.hits)

        let body = b2Array_Get(world.pointee.bodies, sensorShape.pointee.bodyId)
        if body.pointee.setIndex == b2_disabledSet || sensorShape.pointee.enableSensorEvents == false {
            if sensor.pointee.overlaps1.count != 0 {
                // This sensor is dropping all overlaps because it has been disabled.
                b2SetBit(&taskContext.pointee.eventBits, sensorIndex)
            }
            continue
        }

        let transform = b2GetBodyTransformQuick(world, body)

        var queryContext = b2SensorQueryContext(
            world: world,
            taskContext: taskContext,
            sensor: sensor,
            sensorShape: sensorShape,
            transform: transform
        )

        B2_ASSERT(sensorShape.pointee.sensorIndex == sensorIndex)
        let queryBounds = sensorShape.pointee.aabb

        // Query all trees
        withUnsafeMutablePointer(to: &queryContext) { queryContext in
            let context = UnsafeMutableRawPointer(queryContext)
            let maskBits = sensorShape.pointee.filter.maskBits
            _ = b2DynamicTree_OverlapAABB(trees[0], queryBounds, maskBits) { b2SensorQueryCallback($0, $1, context) }
            _ = b2DynamicTree_OverlapAABB(trees[1], queryBounds, maskBits) { b2SensorQueryCallback($0, $1, context) }
            _ = b2DynamicTree_OverlapAABB(trees[2], queryBounds, maskBits) { b2SensorQueryCallback($0, $1, context) }
        }

        // Sort the overlaps to enable finding begin and end events.
        b2SortVisitors(sensor.pointee.overlaps2.data, sensor.pointee.overlaps2.count)

        // Remove duplicates from overlaps2 (sorted). Duplicates are possible due to the hit events appended earlier.
        var uniqueCount: Int32 = 0
        let overlapCount = sensor.pointee.overlaps2.count
        let overlapData = sensor.pointee.overlaps2.data
        for i in 0 ..< overlapCount {
            if uniqueCount == 0 || overlapData![i].shapeId != overlapData![uniqueCount - 1].shapeId {
                overlapData![uniqueCount] = overlapData![i]
                uniqueCount += 1
            }
        }
        sensor.pointee.overlaps2.count = uniqueCount

        let count1 = sensor.pointee.overlaps1.count
        let count2 = sensor.pointee.overlaps2.count
        if count1 != count2 {
            // something changed
            b2SetBit(&taskContext.pointee.eventBits, sensorIndex)
        } else {
            for i in 0 ..< count1 {
                let s1 = sensor.pointee.overlaps1.data! + i
                let s2 = sensor.pointee.overlaps2.data! + i

                if s1.pointee.shapeId != s2.pointee.shapeId || s1.pointee.generation != s2.pointee.generation {
                    // something changed
                    b2SetBit(&taskContext.pointee.eventBits, sensorIndex)
                    break
                }
            }
        }
    }
}

func b2OverlapSensors(_ world: UnsafeMutablePointer<b2World>) {
    let sensorCount = world.pointee.sensors.count
    if sensorCount == 0 {
        return
    }

    B2_ASSERT(world.pointee.workerCount > 0)

    for i in 0 ..< world.pointee.workerCount {
        b2SetBitCountAndClear(&world.pointee.sensorTaskContexts[i].eventBits, sensorCount)
    }

    // Parallel-for sensors overlaps
    let minRange: Int32 = 16
    b2ParallelFor(world, b2SensorTask, sensorCount, minRange, UnsafeMutableRawPointer(world))

    let bitSet = b2Address(of: &world.pointee.sensorTaskContexts[0].eventBits)
    for i in 1 ..< world.pointee.workerCount {
        b2InPlaceUnion(&bitSet.pointee, world.pointee.sensorTaskContexts[i].eventBits)
    }

    // Iterate sensors bits and publish events
    // Process sensor state changes. Iterate over set bits
    let bits = bitSet.pointee.bits
    let blockCount = bitSet.pointee.blockCount

    let endEvents = b2Address(of: &world.pointee.sensorEndEvents).base + world.pointee.endEventArrayIndex

    for k in 0 ..< blockCount {
        var word = bits![Int(k)]
        while word != 0 {
            let ctz = b2CTZ64(word)
            let sensorIndex = Int32(64 * k + ctz)

            let sensor = b2Array_Get(world.pointee.sensors, sensorIndex)
            let sensorShape = b2Array_Get(world.pointee.shapes, sensor.pointee.shapeId)
            let sensorId = b2ShapeId(index1: sensor.pointee.shapeId + 1, world0: world.pointee.worldId, generation: sensorShape.pointee.generation)

            let count1 = sensor.pointee.overlaps1.count
            let count2 = sensor.pointee.overlaps2.count
            let refs1 = sensor.pointee.overlaps1.data
            let refs2 = sensor.pointee.overlaps2.data

            // overlaps1 can have overlaps that end
            // overlaps2 can have overlaps that begin
            var index1: Int32 = 0
            var index2: Int32 = 0
            while index1 < count1 && index2 < count2 {
                let r1 = refs1! + index1
                let r2 = refs2! + index2
                if r1.pointee.shapeId == r2.pointee.shapeId {
                    if r1.pointee.generation < r2.pointee.generation {
                        // end
                        let visitorId = b2ShapeId(index1: r1.pointee.shapeId + 1, world0: world.pointee.worldId, generation: r1.pointee.generation)
                        let event = b2SensorEndTouchEvent(
                            sensorShapeId: sensorId,
                            visitorShapeId: visitorId
                        )
                        b2Array_Push(&endEvents.pointee, event)
                        index1 += 1
                    } else if r1.pointee.generation > r2.pointee.generation {
                        // begin
                        let visitorId = b2ShapeId(index1: r2.pointee.shapeId + 1, world0: world.pointee.worldId, generation: r2.pointee.generation)
                        let event = b2SensorBeginTouchEvent(sensorShapeId: sensorId, visitorShapeId: visitorId)
                        b2Array_Push(&world.pointee.sensorBeginEvents, event)
                        index2 += 1
                    } else {
                        // persisted
                        index1 += 1
                        index2 += 1
                    }
                } else if r1.pointee.shapeId < r2.pointee.shapeId {
                    // end
                    let visitorId = b2ShapeId(index1: r1.pointee.shapeId + 1, world0: world.pointee.worldId, generation: r1.pointee.generation)
                    let event = b2SensorEndTouchEvent(sensorShapeId: sensorId, visitorShapeId: visitorId)
                    b2Array_Push(&endEvents.pointee, event)
                    index1 += 1
                } else {
                    // begin
                    let visitorId = b2ShapeId(index1: r2.pointee.shapeId + 1, world0: world.pointee.worldId, generation: r2.pointee.generation)
                    let event = b2SensorBeginTouchEvent(sensorShapeId: sensorId, visitorShapeId: visitorId)
                    b2Array_Push(&world.pointee.sensorBeginEvents, event)
                    index2 += 1
                }
            }

            while index1 < count1 {
                // end
                let r1 = refs1! + index1
                let visitorId = b2ShapeId(index1: r1.pointee.shapeId + 1, world0: world.pointee.worldId, generation: r1.pointee.generation)
                let event = b2SensorEndTouchEvent(sensorShapeId: sensorId, visitorShapeId: visitorId)
                b2Array_Push(&endEvents.pointee, event)
                index1 += 1
            }

            while index2 < count2 {
                // begin
                let r2 = refs2! + index2
                let visitorId = b2ShapeId(index1: r2.pointee.shapeId + 1, world0: world.pointee.worldId, generation: r2.pointee.generation)
                let event = b2SensorBeginTouchEvent(sensorShapeId: sensorId, visitorShapeId: visitorId)
                b2Array_Push(&world.pointee.sensorBeginEvents, event)
                index2 += 1
            }

            // Clear the smallest set bit
            word = word & (word - 1)
        }
    }
}

func b2DestroySensor(_ world: UnsafeMutablePointer<b2World>, _ sensorShape: UnsafeMutablePointer<b2Shape>) {
    let sensor = b2Array_Get(world.pointee.sensors, sensorShape.pointee.sensorIndex)
    let endEvents = b2Address(of: &world.pointee.sensorEndEvents).base + world.pointee.endEventArrayIndex
    for i in 0 ..< sensor.pointee.overlaps2.count {
        let ref = sensor.pointee.overlaps2.data! + i
        let event = b2SensorEndTouchEvent(
            sensorShapeId: b2ShapeId(
                index1: sensorShape.pointee.id + 1,
                world0: world.pointee.worldId,
                generation: sensorShape.pointee.generation
            ),
            visitorShapeId: b2ShapeId(
                index1: ref.pointee.shapeId + 1,
                world0: world.pointee.worldId,
                generation: ref.pointee.generation
            )
        )

        b2Array_Push(&endEvents.pointee, event)
    }

    // Destroy sensor
    b2Array_Destroy(&sensor.pointee.hits)
    b2Array_Destroy(&sensor.pointee.overlaps1)
    b2Array_Destroy(&sensor.pointee.overlaps2)

    let movedIndex = b2Array_RemoveSwap(&world.pointee.sensors, sensorShape.pointee.sensorIndex)
    if movedIndex != B2_NULL_INDEX {
        // Fixup moved sensor
        let movedSensor = b2Array_Get(world.pointee.sensors, sensorShape.pointee.sensorIndex)
        let otherSensorShape = b2Array_Get(world.pointee.shapes, movedSensor.pointee.shapeId)
        otherSensorShape.pointee.sensorIndex = sensorShape.pointee.sensorIndex
    }
}
