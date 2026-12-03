//
//  Shape.swift
//  Physics2D
//
//  Box2D's shape.c: creating and destroying shapes and chains, their
//  broad-phase proxies, the per-type dispatch of bounds, mass, casts and
//  distance proxies, and the public `b2Shape_*` and `b2Chain_*` functions.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Recording (`B2_REC*`) is left out. `b2GetWorld` returns a world that is
//  never NULL, so C's NULL checks after it are left out too.
//

private func b2GetShape(_ world: UnsafeMutablePointer<b2World>, _ shapeId: b2ShapeId) -> UnsafeMutablePointer<b2Shape> {
    let id = shapeId.index1 - 1
    let shape = b2Array_Get(world.pointee.shapes, id)
    B2_ASSERT(shape.pointee.id == id && shape.pointee.generation == shapeId.generation)
    return shape
}

private func b2GetChainShape(_ world: UnsafeMutablePointer<b2World>, _ chainId: b2ChainId) -> UnsafeMutablePointer<b2ChainShape> {
    let id = chainId.index1 - 1
    let chain = b2Array_Get(world.pointee.chainShapes, id)
    B2_ASSERT(chain.pointee.id == id && chain.pointee.generation == chainId.generation)
    return chain
}

private func b2ComputeShapeMargin(_ shape: UnsafeMutablePointer<b2Shape>) -> Float {
    var margin: Float = 0.0

    switch shape.pointee.type {
    case b2_capsuleShape:
        margin = 0.5 * b2Distance(shape.capsule.pointee.center2, shape.capsule.pointee.center1) + shape.capsule.pointee.radius

    case b2_circleShape:
        margin = shape.circle.pointee.radius

    case b2_polygonShape:
        let poly = shape.polygon
        var maxExtentSqr: Float = 0.0
        let count = poly.pointee.count
        for i in 0 ..< count {
            let distanceSqr = b2DistanceSquared(poly.pointee.vertices[i], poly.pointee.centroid)
            maxExtentSqr = b2MaxFloat(maxExtentSqr, distanceSqr)
        }

        margin = maxExtentSqr.squareRoot()

    case b2_segmentShape:
        margin = 0.5 * b2Distance(shape.segment.pointee.point1, shape.segment.pointee.point2)

    case b2_chainSegmentShape:
        margin = 0.5 * b2Distance(shape.chainSegment.pointee.segment.point1, shape.chainSegment.pointee.segment.point2)

    default:
        B2_VALIDATE(false)
        return B2_MAX_AABB_MARGIN
    }

    return b2MinFloat(B2_MAX_AABB_MARGIN, B2_AABB_MARGIN_FRACTION * margin)
}

private func b2UpdateShapeAABBs(
    _ shape: UnsafeMutablePointer<b2Shape>, _ fatAABB: UnsafeMutablePointer<b2AABB>, _ transform: b2WorldTransform,
    _ proxyType: b2BodyType
) {
    // Compute a bounding box with a speculative margin
    let speculativeDistance = B2_SPECULATIVE_DISTANCE
    let aabbMargin = shape.pointee.aabbMargin

    let aabb = b2ComputeFatShapeAABB(shape, transform, speculativeDistance)
    shape.pointee.aabb = aabb

    // Smaller margin for static bodies. Cannot be zero due to TOI tolerance.
    let margin = proxyType == b2_staticBody ? speculativeDistance : aabbMargin
    fatAABB.pointee.lowerBound.x = aabb.lowerBound.x - margin
    fatAABB.pointee.lowerBound.y = aabb.lowerBound.y - margin
    fatAABB.pointee.upperBound.x = aabb.upperBound.x + margin
    fatAABB.pointee.upperBound.y = aabb.upperBound.y + margin
}

private func b2CreateShapeInternal(
    _ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>, _ transform: b2WorldTransform,
    _ def: b2ShapeDef, _ geometry: UnsafeRawPointer, _ shapeType: b2ShapeType
) -> UnsafeMutablePointer<b2Shape> {
    let shapeId = b2AllocId(&world.pointee.shapeIdPool)

    if shapeId == world.pointee.shapes.count {
        b2Array_Push(&world.pointee.shapes, b2Shape())
        b2Array_Push(&world.pointee.fatAABBs, b2AABB())
    } else {
        B2_ASSERT(world.pointee.shapes[shapeId].id == B2_NULL_INDEX)
    }

    B2_ASSERT(world.pointee.fatAABBs.count == world.pointee.shapes.count)

    let shape = b2Array_Get(world.pointee.shapes, shapeId)

    switch shapeType {
    case b2_capsuleShape:
        shape.capsule.pointee = geometry.assumingMemoryBound(to: b2Capsule.self).pointee

    case b2_circleShape:
        shape.circle.pointee = geometry.assumingMemoryBound(to: b2Circle.self).pointee

    case b2_polygonShape:
        shape.polygon.pointee = geometry.assumingMemoryBound(to: b2Polygon.self).pointee

    case b2_segmentShape:
        shape.segment.pointee = geometry.assumingMemoryBound(to: b2Segment.self).pointee

    case b2_chainSegmentShape:
        shape.chainSegment.pointee = geometry.assumingMemoryBound(to: b2ChainSegment.self).pointee

    default:
        B2_ASSERT(false)
    }

    shape.pointee.id = shapeId
    shape.pointee.bodyId = body.pointee.id
    shape.pointee.type = shapeType
    shape.pointee.density = def.density
    shape.pointee.material = def.material
    shape.pointee.filter = def.filter
    shape.pointee.userData = def.userData
    shape.pointee.enableSensorEvents = def.enableSensorEvents
    shape.pointee.enableContactEvents = def.enableContactEvents
    shape.pointee.enableCustomFiltering = def.enableCustomFiltering
    shape.pointee.enableHitEvents = def.enableHitEvents
    shape.pointee.enablePreSolveEvents = def.enablePreSolveEvents
    shape.pointee.proxyKey = B2_NULL_INDEX
    shape.pointee.localCentroid = b2GetShapeCentroid(shape)
    shape.pointee.aabbMargin = b2ComputeShapeMargin(shape)
    shape.pointee.aabb = b2AABB(lowerBound: b2Vec2_zero, upperBound: b2Vec2_zero)
    world.pointee.fatAABBs[shapeId] = b2AABB(lowerBound: b2Vec2_zero, upperBound: b2Vec2_zero)
    shape.pointee.generation &+= 1

    if body.pointee.setIndex != b2_disabledSet {
        let proxyType = body.pointee.type
        b2CreateShapeProxy(world, shape, proxyType, transform, def.invokeContactCreation || def.isSensor)
    }

    // Add to shape doubly linked list
    if body.pointee.headShapeId != B2_NULL_INDEX {
        let headShape = b2Array_Get(world.pointee.shapes, body.pointee.headShapeId)
        headShape.pointee.prevShapeId = shapeId
    }

    shape.pointee.prevShapeId = B2_NULL_INDEX
    shape.pointee.nextShapeId = body.pointee.headShapeId
    body.pointee.headShapeId = shapeId
    body.pointee.shapeCount += 1

    if def.isSensor {
        shape.pointee.sensorIndex = world.pointee.sensors.count
        var sensor = b2Sensor()
        sensor.shapeId = shapeId
        b2Array_CreateN(&sensor.hits, 4)
        b2Array_CreateN(&sensor.overlaps1, 16)
        b2Array_CreateN(&sensor.overlaps2, 16)
        b2Array_Push(&world.pointee.sensors, sensor)
    } else {
        shape.pointee.sensorIndex = B2_NULL_INDEX
    }

    b2ValidateSolverSets(world)

    return shape
}

private func b2IsValidMaterial(_ material: b2SurfaceMaterial) -> Bool {
    b2IsValidFloat(material.friction) && material.friction >= 0.0 && b2IsValidFloat(material.restitution)
        && material.restitution >= 0.0 && b2IsValidFloat(material.rollingResistance)
        && material.rollingResistance >= 0.0 && b2IsValidFloat(material.tangentSpeed)
}

private func b2IsValidCircle(_ circle: b2Circle) -> Bool {
    b2IsValidVec2(circle.center) && b2IsValidFloat(circle.radius) && circle.radius >= 0.0
}

private func b2IsValidCapsule(_ capsule: b2Capsule) -> Bool {
    b2IsValidVec2(capsule.center1) && b2IsValidVec2(capsule.center2) && b2IsValidFloat(capsule.radius)
        && capsule.radius >= 0.0
}

private func b2IsValidSegment(_ segment: b2Segment) -> Bool {
    b2IsValidVec2(segment.point1) && b2IsValidVec2(segment.point2)
}

private func b2IsValidChainSegment(_ chainSegment: b2ChainSegment) -> Bool {
    b2IsValidVec2(chainSegment.ghost1) && b2IsValidSegment(chainSegment.segment) && b2IsValidVec2(chainSegment.ghost2)
}

private func b2IsValidPolygon(_ polygon: b2Polygon) -> Bool {
    if polygon.count < 1 || polygon.count > B2_MAX_POLYGON_VERTICES {
        return false
    }

    if b2IsValidFloat(polygon.radius) == false || polygon.radius < 0.0 {
        return false
    }

    if b2IsValidVec2(polygon.centroid) == false {
        return false
    }

    for i in 0 ..< polygon.count {
        if b2IsValidVec2(polygon.vertices[i]) == false || b2IsValidVec2(polygon.normals[i]) == false {
            return false
        }
    }

    return true
}

private func b2CreateShape(
    _ bodyId: b2BodyId, _ def: b2ShapeDef, _ geometry: UnsafeRawPointer, _ shapeType: b2ShapeType
) -> b2ShapeId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidFloat(def.density) && def.density >= 0.0) else { return b2ShapeId() }
    guard B2_CHECK_INPUT(b2IsValidMaterial(def.material)) else { return b2ShapeId() }

    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return b2ShapeId()
    }

    let body = b2GetBodyFullId(world, bodyId)
    let transform = b2GetBodyTransformQuick(world, body)

    let shape = b2CreateShapeInternal(world, body, transform, def, geometry, shapeType)

    if def.updateBodyMass == true {
        b2UpdateBodyMassData(world, body)
    } else if (body.pointee.flags & b2_dirtyMass) == 0 {
        body.pointee.flags |= b2_dirtyMass
        b2SyncBodyFlags(world, body)
    }

    b2ValidateSolverSets(world)

    let id = b2ShapeId(index1: shape.pointee.id + 1, world0: bodyId.world0, generation: shape.pointee.generation)
    return id
}

/// Create a circle shape and attach it to a body. The shape definition and geometry are fully cloned.
/// Contacts are not created until the next time step.
/// @return the shape id for accessing the shape
public func b2CreateCircleShape(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ circle: b2Circle) -> b2ShapeId {
    guard B2_CHECK_INPUT(b2IsValidCircle(circle)) else { return b2_nullShapeId }

    let id = withUnsafePointer(to: circle) { b2CreateShape(bodyId, def, $0, b2_circleShape) }

    return id
}

/// Create a capsule shape and attach it to a body. The shape definition and geometry are fully cloned.
/// Contacts are not created until the next time step.
/// @return the shape id for accessing the shape, this will be b2_nullShapeId if the length is too small.
public func b2CreateCapsuleShape(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ capsule: b2Capsule) -> b2ShapeId {
    guard B2_CHECK_INPUT(b2IsValidCapsule(capsule)) else { return b2_nullShapeId }

    let lengthSqr = b2DistanceSquared(capsule.center1, capsule.center2)
    if lengthSqr <= B2_LINEAR_SLOP * B2_LINEAR_SLOP {
        return b2_nullShapeId
    }

    let id = withUnsafePointer(to: capsule) { b2CreateShape(bodyId, def, $0, b2_capsuleShape) }

    return id
}

/// Create a polygon shape and attach it to a body. The shape definition and geometry are fully cloned.
/// Contacts are not created until the next time step.
/// @return the shape id for accessing the shape
public func b2CreatePolygonShape(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ polygon: b2Polygon) -> b2ShapeId {
    guard B2_CHECK_INPUT(b2IsValidPolygon(polygon)) else { return b2_nullShapeId }

    let id = withUnsafePointer(to: polygon) { b2CreateShape(bodyId, def, $0, b2_polygonShape) }

    return id
}

/// Create a line segment shape and attach it to a body. The shape definition and geometry are fully cloned.
/// Contacts are not created until the next time step.
/// @return the shape id for accessing the shape
public func b2CreateSegmentShape(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ segment: b2Segment) -> b2ShapeId {
    guard B2_CHECK_INPUT(b2IsValidSegment(segment)) else { return b2_nullShapeId }

    let lengthSqr = b2DistanceSquared(segment.point1, segment.point2)
    if lengthSqr <= B2_LINEAR_SLOP * B2_LINEAR_SLOP {
        B2_ASSERT(false)
        return b2_nullShapeId
    }

    let id = withUnsafePointer(to: segment) { b2CreateShape(bodyId, def, $0, b2_segmentShape) }

    return id
}

/// Create a standalone chain segment shape and attach it to a body. The shape definition and geometry are
/// fully cloned. The segment is not owned by any chain shape (b2Shape_GetParentChain returns
/// b2_nullChainId) and can be modified or destroyed directly.
/// @return the shape id for accessing the shape
public func b2CreateChainSegmentShape(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ chainSegment: b2ChainSegment) -> b2ShapeId {
    guard B2_CHECK_INPUT(b2IsValidChainSegment(chainSegment)) else { return b2_nullShapeId }

    let lengthSqr = b2DistanceSquared(chainSegment.segment.point1, chainSegment.segment.point2)
    if lengthSqr <= B2_LINEAR_SLOP * B2_LINEAR_SLOP {
        B2_ASSERT(false)
        return b2_nullShapeId
    }

    // No parent chain shape
    var local = chainSegment
    local.chainId = B2_NULL_INDEX

    let id = withUnsafePointer(to: local) { b2CreateShape(bodyId, def, $0, b2_chainSegmentShape) }

    return id
}

// Destroy a shape on a body. This doesn't need to be called when destroying a body.
private func b2DestroyShapeInternal(
    _ world: UnsafeMutablePointer<b2World>, _ shape: UnsafeMutablePointer<b2Shape>, _ body: UnsafeMutablePointer<b2Body>
) {
    let shapeId = shape.pointee.id

    // Remove the shape from the body's doubly linked list.
    if shape.pointee.prevShapeId != B2_NULL_INDEX {
        let prevShape = b2Array_Get(world.pointee.shapes, shape.pointee.prevShapeId)
        prevShape.pointee.nextShapeId = shape.pointee.nextShapeId
    }

    if shape.pointee.nextShapeId != B2_NULL_INDEX {
        let nextShape = b2Array_Get(world.pointee.shapes, shape.pointee.nextShapeId)
        nextShape.pointee.prevShapeId = shape.pointee.prevShapeId
    }

    if shapeId == body.pointee.headShapeId {
        body.pointee.headShapeId = shape.pointee.nextShapeId
    }

    body.pointee.shapeCount -= 1

    // Remove from broad-phase.
    b2DestroyShapeProxy(shape, &world.pointee.broadPhase)

    // Destroy any contacts associated with the shape.
    var contactKey = body.pointee.headContactKey
    while contactKey != B2_NULL_INDEX {
        let contactId = contactKey >> 1
        let edgeIndex = contactKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)
        contactKey = contact.pointee.edges[edgeIndex].nextKey

        if contact.pointee.shapeIdA == shapeId || contact.pointee.shapeIdB == shapeId {
            b2DestroyContact(world, contact)
        }
    }

    if shape.pointee.sensorIndex != B2_NULL_INDEX {
        let sensor = b2Array_Get(world.pointee.sensors, shape.pointee.sensorIndex)
        for i in 0 ..< sensor.pointee.overlaps2.count {
            let ref = sensor.pointee.overlaps2.data! + i
            let event = b2SensorEndTouchEvent(
                sensorShapeId: b2ShapeId(
                    index1: shapeId + 1,
                    world0: world.pointee.worldId,
                    generation: shape.pointee.generation
                ),
                visitorShapeId: b2ShapeId(
                    index1: ref.pointee.shapeId + 1,
                    world0: world.pointee.worldId,
                    generation: ref.pointee.generation
                )
            )

            let endEventArrayIndex = world.pointee.endEventArrayIndex
            b2Array_Push(&world.pointee.sensorEndEvents[endEventArrayIndex], event)
        }

        // Destroy sensor
        b2Array_Destroy(&sensor.pointee.hits)
        b2Array_Destroy(&sensor.pointee.overlaps1)
        b2Array_Destroy(&sensor.pointee.overlaps2)

        let movedIndex = b2Array_RemoveSwap(&world.pointee.sensors, shape.pointee.sensorIndex)
        if movedIndex != B2_NULL_INDEX {
            // Fixup moved sensor
            let movedSensor = b2Array_Get(world.pointee.sensors, shape.pointee.sensorIndex)
            let otherSensorShape = b2Array_Get(world.pointee.shapes, movedSensor.pointee.shapeId)
            otherSensorShape.pointee.sensorIndex = shape.pointee.sensorIndex
        }
    }

    // Return shape to free list.
    b2FreeId(&world.pointee.shapeIdPool, shapeId)
    shape.pointee.id = B2_NULL_INDEX

    b2ValidateSolverSets(world)
}

/// Destroy a shape. You may defer the body mass update which can improve performance if several shapes on a
/// body are destroyed at once.
/// @see b2Body_ApplyMassFromShapes
public func b2DestroyShape(_ shapeId: b2ShapeId, _ updateBodyMass: Bool) {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)

    // Cannot destroy a chain segment that has a parent chain shape
    if shape.pointee.type == b2_chainSegmentShape && shape.chainSegment.pointee.chainId != B2_NULL_INDEX {
        B2_ASSERT(false)
        return
    }

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    b2DestroyShapeInternal(world, shape, body)

    if updateBodyMass == true {
        b2UpdateBodyMassData(world, body)
    }
}

/// Create a chain shape
/// @see b2ChainDef for details
public func b2CreateChain(_ bodyId: b2BodyId, _ def: b2ChainDef) -> b2ChainId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(def.isLoop ? def.pointCount >= 3 : def.pointCount >= 2) else { return b2ChainId() }

    let segmentCount = def.isLoop ? def.pointCount : def.pointCount - 1

    guard B2_CHECK_INPUT(def.materialCount == 1 || def.materialCount == segmentCount) else { return b2ChainId() }

    for i in 0 ..< def.pointCount {
        guard B2_CHECK_INPUT(b2IsValidVec2(def.points![i])) else { return b2ChainId() }
    }

    for i in 0 ..< def.materialCount {
        guard B2_CHECK_INPUT(b2IsValidMaterial((def.materials! + i).pointee)) else { return b2ChainId() }
    }

    if def.isLoop == false {
        // These are set to INFINITY in the default def as a sentinel to ensure they are set.
        guard B2_CHECK_INPUT(b2IsValidVec2(def.ghost1)) else { return b2ChainId() }
        guard B2_CHECK_INPUT(b2IsValidVec2(def.ghost2)) else { return b2ChainId() }
    }

    guard let world = b2GetWorldLocked(Int32(bodyId.world0)) else {
        return b2ChainId()
    }

    let body = b2GetBodyFullId(world, bodyId)
    let transform = b2GetBodyTransformQuick(world, body)

    let chainId = b2AllocId(&world.pointee.chainIdPool)

    if chainId == world.pointee.chainShapes.count {
        b2Array_Push(&world.pointee.chainShapes, b2ChainShape())
    } else {
        B2_ASSERT(world.pointee.chainShapes[chainId].id == B2_NULL_INDEX)
    }

    let chainShape = b2Array_Get(world.pointee.chainShapes, chainId)

    chainShape.pointee.id = chainId
    chainShape.pointee.bodyId = body.pointee.id
    chainShape.pointee.nextChainId = body.pointee.headChainId
    chainShape.pointee.segmentCount = segmentCount
    chainShape.pointee.generation &+= 1

    let materialCount = def.materialCount

    body.pointee.headChainId = chainId

    var shapeDef = b2DefaultShapeDef()
    shapeDef.userData = def.userData
    shapeDef.filter = def.filter
    shapeDef.enableSensorEvents = def.enableSensorEvents
    shapeDef.enableContactEvents = false
    shapeDef.enableHitEvents = false

    let points = def.points!
    let n = segmentCount
    chainShape.pointee.shapeIndices = b2Alloc(Int(n) * MemoryLayout<Int32>.size)!.bindMemory(to: Int32.self, capacity: Int(n))

    let tolSqr = B2_LINEAR_SLOP * B2_LINEAR_SLOP
    _ = tolSqr

    if def.isLoop {
        var chainSegment = b2ChainSegment()

        var prevIndex = n - 1
        for i in 0 ..< n {
            chainSegment.ghost1 = points[prevIndex]
            chainSegment.segment.point1 = points[i]
            chainSegment.segment.point2 = points[(i + 1) % n]
            chainSegment.ghost2 = points[(i + 2) % n]

            B2_ASSERT(b2DistanceSquared(chainSegment.ghost1, chainSegment.segment.point1) > tolSqr)
            B2_ASSERT(b2DistanceSquared(chainSegment.segment.point1, chainSegment.segment.point2) > tolSqr)

            chainSegment.chainId = chainId
            prevIndex = i

            let materialIndex = materialCount == 1 ? 0 : i
            shapeDef.material = def.materials![materialIndex]

            let shape = withUnsafePointer(to: chainSegment) {
                b2CreateShapeInternal(world, body, transform, shapeDef, $0, b2_chainSegmentShape)
            }
            chainShape.pointee.shapeIndices![i] = shape.pointee.id
        }
    } else {
        var chainSegment = b2ChainSegment()

        for i in 0 ..< n {
            B2_ASSERT(i + 1 < def.pointCount)
            chainSegment.ghost1 = i == 0 ? def.ghost1 : points[i - 1]
            chainSegment.segment.point1 = points[i + 0]
            chainSegment.segment.point2 = points[i + 1]
            chainSegment.ghost2 = i == n - 1 ? def.ghost2 : points[i + 2]

            B2_ASSERT(b2DistanceSquared(chainSegment.ghost1, chainSegment.segment.point1) > tolSqr)
            B2_ASSERT(b2DistanceSquared(chainSegment.segment.point1, chainSegment.segment.point2) > tolSqr)
            B2_ASSERT(b2DistanceSquared(chainSegment.segment.point2, chainSegment.ghost2) > tolSqr)

            chainSegment.chainId = chainId

            let materialIndex = materialCount == 1 ? 0 : i
            shapeDef.material = def.materials![materialIndex]

            let shape = withUnsafePointer(to: chainSegment) {
                b2CreateShapeInternal(world, body, transform, shapeDef, $0, b2_chainSegmentShape)
            }
            chainShape.pointee.shapeIndices![i] = shape.pointee.id
        }
    }

    let id = b2ChainId(index1: chainId + 1, world0: world.pointee.worldId, generation: chainShape.pointee.generation)

    return id
}

func b2FreeChainData(_ chain: UnsafeMutablePointer<b2ChainShape>) {
    b2Free(UnsafeMutableRawPointer(chain.pointee.shapeIndices), Int(chain.pointee.segmentCount) * MemoryLayout<Int32>.size)
    chain.pointee.shapeIndices = nil
}

/// Destroy a chain shape
public func b2DestroyChain(_ chainId: b2ChainId) {
    guard let world = b2GetWorldLocked(Int32(chainId.world0)) else {
        return
    }

    let chain = b2GetChainShape(world, chainId)

    let body = b2Array_Get(world.pointee.bodies, chain.pointee.bodyId)

    // Remove the chain from the body's singly linked list.
    var chainIdPtr = b2Address(of: &body.pointee.headChainId)
    var found = false
    while chainIdPtr.pointee != B2_NULL_INDEX {
        if chainIdPtr.pointee == chain.pointee.id {
            chainIdPtr.pointee = chain.pointee.nextChainId
            found = true
            break
        }

        chainIdPtr = b2Address(of: &world.pointee.chainShapes[chainIdPtr.pointee].nextChainId)
    }

    B2_ASSERT(found == true)
    if found == false {
        return
    }

    let count = chain.pointee.segmentCount
    for i in 0 ..< count {
        let shapeId = chain.pointee.shapeIndices![i]
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        b2DestroyShapeInternal(world, shape, body)
    }

    b2FreeChainData(chain)

    // Return chain to free list.
    b2FreeId(&world.pointee.chainIdPool, chain.pointee.id)
    chain.pointee.id = B2_NULL_INDEX

    b2ValidateSolverSets(world)
}

/// Get the world that owns this chain shape
public func b2Chain_GetWorld(_ chainId: b2ChainId) -> b2WorldId {
    let world = b2GetWorld(Int32(chainId.world0))
    return b2WorldId(index1: chainId.world0 + 1, generation: world.pointee.generation)
}

/// Get the number of segments on this chain
public func b2Chain_GetSegmentCount(_ chainId: b2ChainId) -> Int32 {
    guard let world = b2GetWorldLocked(Int32(chainId.world0)) else {
        return 0
    }

    let chain = b2GetChainShape(world, chainId)
    return chain.pointee.segmentCount
}

/// Fill a user array with chain segment shape ids up to the specified capacity. Returns
/// the actual number of segments returned.
public func b2Chain_GetSegments(_ chainId: b2ChainId, _ segmentArray: UnsafeMutablePointer<b2ShapeId>, _ capacity: Int32) -> Int32 {
    guard let world = b2GetWorldLocked(Int32(chainId.world0)) else {
        return 0
    }

    let chain = b2GetChainShape(world, chainId)

    let count = b2MinInt(chain.pointee.segmentCount, capacity)
    for i in 0 ..< count {
        let shapeId = chain.pointee.shapeIndices![i]
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        segmentArray[i] = b2ShapeId(index1: shapeId + 1, world0: chainId.world0, generation: shape.pointee.generation)
    }

    return count
}

/// Set a chain material. If the chain has only one material, this material is applied to all
/// segments. Otherwise it is applied to a single segment.
public func b2Chain_SetSurfaceMaterial(_ chainId: b2ChainId, _ material: b2SurfaceMaterial, _ segmentIndex: Int32) {
    guard B2_CHECK_INPUT(b2IsValidMaterial(material)) else { return }

    guard let world = b2GetWorldLocked(Int32(chainId.world0)) else {
        return
    }

    let chainShape = b2GetChainShape(world, chainId)
    B2_ASSERT(0 <= segmentIndex && segmentIndex < chainShape.pointee.segmentCount)
    let shapeId = chainShape.pointee.shapeIndices![segmentIndex]
    let shape = b2Array_Get(world.pointee.shapes, shapeId)
    shape.pointee.material = material
}

/// Set the surface material on all segments of a chain.
public func b2Chain_SetAllSurfaceMaterials(_ chainId: b2ChainId, _ material: b2SurfaceMaterial) {
    guard B2_CHECK_INPUT(b2IsValidMaterial(material)) else { return }

    guard let world = b2GetWorldLocked(Int32(chainId.world0)) else {
        return
    }

    let chainShape = b2GetChainShape(world, chainId)

    for i in 0 ..< chainShape.pointee.segmentCount {
        let shapeId = chainShape.pointee.shapeIndices![i]
        let shape = b2Array_Get(world.pointee.shapes, shapeId)
        shape.pointee.material = material
    }
}

/// Get a chain material by segment index
public func b2Chain_GetSurfaceMaterial(_ chainId: b2ChainId, _ segmentIndex: Int32) -> b2SurfaceMaterial {
    let world = b2GetWorld(Int32(chainId.world0))
    let chainShape = b2GetChainShape(world, chainId)
    B2_ASSERT(0 <= segmentIndex && segmentIndex < chainShape.pointee.segmentCount)
    let shapeId = chainShape.pointee.shapeIndices![segmentIndex]
    let shape = b2Array_Get(world.pointee.shapes, shapeId)
    return shape.pointee.material
}

func b2ComputeShapeAABB(_ shape: UnsafePointer<b2Shape>, _ xf: b2WorldTransform) -> b2AABB {
    switch shape.pointee.type {
    case b2_capsuleShape:
        return b2ComputeCapsuleBounds(shape.pointee.capsule, xf)
    case b2_circleShape:
        return b2ComputeCircleBounds(shape.pointee.circle, xf)
    case b2_polygonShape:
        return b2ComputePolygonBounds(shape.pointee.polygon, xf)
    case b2_segmentShape:
        return b2ComputeSegmentBounds(shape.pointee.segment, xf)
    case b2_chainSegmentShape:
        return b2ComputeSegmentBounds(shape.pointee.chainSegment.segment, xf)
    default:
        B2_ASSERT(false)
        let empty = b2AABB(lowerBound: b2Vec2(x: 0.0, y: 0.0), upperBound: b2Vec2(x: 0.0, y: 0.0))
        return empty
    }
}

func b2GetShapeCentroid(_ shape: UnsafePointer<b2Shape>) -> b2Vec2 {
    switch shape.pointee.type {
    case b2_capsuleShape:
        return b2Lerp(shape.pointee.capsule.center1, shape.pointee.capsule.center2, 0.5)
    case b2_circleShape:
        return shape.pointee.circle.center
    case b2_polygonShape:
        return shape.pointee.polygon.centroid
    case b2_segmentShape:
        return b2Lerp(shape.pointee.segment.point1, shape.pointee.segment.point2, 0.5)
    case b2_chainSegmentShape:
        return b2Lerp(shape.pointee.chainSegment.segment.point1, shape.pointee.chainSegment.segment.point2, 0.5)
    default:
        return b2Vec2_zero
    }
}

// todo_erin maybe compute this on shape creation
func b2GetShapePerimeter(_ shape: UnsafePointer<b2Shape>) -> Float {
    switch shape.pointee.type {
    case b2_capsuleShape:
        let capsule = shape.pointee.capsule
        return 2.0 * b2Length(b2Sub(capsule.center1, capsule.center2)) + 2.0 * B2_PI * capsule.radius
    case b2_circleShape:
        return 2.0 * B2_PI * shape.pointee.circle.radius
    case b2_polygonShape:
        let points = shape.pointee.polygon.vertices
        let count = shape.pointee.polygon.count
        var perimeter = 2.0 * B2_PI * shape.pointee.polygon.radius
        B2_ASSERT(count > 0)
        var prev = points[count - 1]
        for i in 0 ..< count {
            let next = points[i]
            perimeter += b2Length(b2Sub(next, prev))
            prev = next
        }

        return perimeter
    case b2_segmentShape:
        let segment = shape.pointee.segment
        return 2.0 * b2Length(b2Sub(segment.point1, segment.point2))
    case b2_chainSegmentShape:
        let segment = shape.pointee.chainSegment.segment
        return 2.0 * b2Length(b2Sub(segment.point1, segment.point2))
    default:
        return 0.0
    }
}

// This projects the shape perimeter onto an infinite line
func b2GetShapeProjectedPerimeter(_ shape: UnsafePointer<b2Shape>, _ line: b2Vec2) -> Float {
    switch shape.pointee.type {
    case b2_capsuleShape:
        let capsule = shape.pointee.capsule
        let axis = b2Sub(capsule.center2, capsule.center1)
        let projectedLength = b2AbsFloat(b2Dot(axis, line))
        return projectedLength + 2.0 * capsule.radius

    case b2_circleShape:
        return 2.0 * shape.pointee.circle.radius

    case b2_polygonShape:
        let points = shape.pointee.polygon.vertices
        let count = shape.pointee.polygon.count
        B2_ASSERT(count > 0)
        var value = b2Dot(points[0], line)
        var lower = value
        var upper = value
        for i in 1 ..< max(count, 1) {
            value = b2Dot(points[i], line)
            lower = b2MinFloat(lower, value)
            upper = b2MaxFloat(upper, value)
        }

        return (upper - lower) + 2.0 * shape.pointee.polygon.radius

    case b2_segmentShape:
        let segment = shape.pointee.segment
        let value1 = b2Dot(segment.point1, line)
        let value2 = b2Dot(segment.point2, line)
        return b2AbsFloat(value2 - value1)

    case b2_chainSegmentShape:
        let segment = shape.pointee.chainSegment.segment
        let value1 = b2Dot(segment.point1, line)
        let value2 = b2Dot(segment.point2, line)
        return b2AbsFloat(value2 - value1)

    default:
        return 0.0
    }
}

func b2ComputeShapeMass(_ shape: UnsafePointer<b2Shape>) -> b2MassData {
    switch shape.pointee.type {
    case b2_capsuleShape:
        return b2ComputeCapsuleMass(shape.pointee.capsule, shape.pointee.density)
    case b2_circleShape:
        return b2ComputeCircleMass(shape.pointee.circle, shape.pointee.density)
    case b2_polygonShape:
        return b2ComputePolygonMass(shape.pointee.polygon, shape.pointee.density)
    default:
        return b2MassData()
    }
}

func b2ComputeShapeExtent(_ shape: UnsafePointer<b2Shape>, _ localCenter: b2Vec2) -> b2ShapeExtent {
    var extent = b2ShapeExtent()

    switch shape.pointee.type {
    case b2_capsuleShape:
        let capsule = shape.pointee.capsule
        let radius = capsule.radius
        extent.minExtent = radius
        let c1 = b2Sub(capsule.center1, localCenter)
        let c2 = b2Sub(capsule.center2, localCenter)
        extent.maxExtent = b2MaxFloat(b2LengthSquared(c1), b2LengthSquared(c2)).squareRoot() + radius

    case b2_circleShape:
        let circle = shape.pointee.circle
        let radius = circle.radius
        extent.minExtent = radius
        extent.maxExtent = b2Length(b2Sub(circle.center, localCenter)) + radius

    case b2_polygonShape:
        let poly = shape.pointee.polygon
        var minExtent = B2_HUGE
        var maxExtentSqr: Float = 0.0
        let count = poly.count
        for i in 0 ..< count {
            let v = poly.vertices[i]
            let planeOffset = b2Dot(poly.normals[i], b2Sub(v, poly.centroid))
            minExtent = b2MinFloat(minExtent, planeOffset)

            let distanceSqr = b2LengthSquared(b2Sub(v, localCenter))
            maxExtentSqr = b2MaxFloat(maxExtentSqr, distanceSqr)
        }

        extent.minExtent = minExtent + poly.radius
        extent.maxExtent = maxExtentSqr.squareRoot() + poly.radius

    case b2_segmentShape:
        let segment = shape.pointee.segment
        extent.minExtent = 0.0
        let c1 = b2Sub(segment.point1, localCenter)
        let c2 = b2Sub(segment.point2, localCenter)
        extent.maxExtent = b2MaxFloat(b2LengthSquared(c1), b2LengthSquared(c2)).squareRoot()

    case b2_chainSegmentShape:
        let segment = shape.pointee.chainSegment.segment
        extent.minExtent = 0.0
        let c1 = b2Sub(segment.point1, localCenter)
        let c2 = b2Sub(segment.point2, localCenter)
        extent.maxExtent = b2MaxFloat(b2LengthSquared(c1), b2LengthSquared(c2)).squareRoot()

    default:
        break
    }

    return extent
}

func b2RayCastShape(_ input: b2RayCastInput, _ shape: UnsafePointer<b2Shape>, _ transform: b2Transform) -> b2CastOutput {
    var localInput = input
    localInput.origin = b2InvTransformPoint(transform, input.origin)
    localInput.translation = b2InvRotateVector(transform.q, input.translation)

    var output = b2CastOutput()
    switch shape.pointee.type {
    case b2_capsuleShape:
        output = b2CastRayCapsule(shape.pointee.capsule, localInput)
    case b2_circleShape:
        output = b2CastRayCircle(shape.pointee.circle, localInput)
    case b2_polygonShape:
        output = b2CastRayPolygon(shape.pointee.polygon, localInput)
    case b2_segmentShape:
        output = b2CastRaySegment(shape.pointee.segment, localInput, false)
    case b2_chainSegmentShape:
        output = b2CastRaySegment(shape.pointee.chainSegment.segment, localInput, true)
    default:
        return output
    }

    // The output point stays in the frame of the input transform, a caller chosen frame that is
    // typically re-centered near the origin.
    output.point = b2TransformPoint(transform, output.point)
    output.normal = b2RotateVector(transform.q, output.normal)
    return output
}

func b2ShapeCastShape(_ input: b2ShapeCastInput, _ shape: UnsafePointer<b2Shape>, _ transform: b2Transform) -> b2CastOutput {
    var output = b2CastOutput()

    if input.proxy.count == 0 {
        return output
    }

    var localInput = input

    for i in 0 ..< localInput.proxy.count {
        localInput.proxy.points[i] = b2InvTransformPoint(transform, input.proxy.points[i])
    }

    localInput.translation = b2InvRotateVector(transform.q, input.translation)

    switch shape.pointee.type {
    case b2_capsuleShape:
        output = b2CastShapeCapsule(shape.pointee.capsule, localInput)
    case b2_circleShape:
        output = b2CastShapeCircle(shape.pointee.circle, localInput)
    case b2_polygonShape:
        output = b2CastShapePolygon(shape.pointee.polygon, localInput)
    case b2_segmentShape:
        output = b2CastShapeSegment(shape.pointee.segment, localInput)
    case b2_chainSegmentShape:
        // Check for back side collision
        let segment = shape.pointee.chainSegment.segment
        var approximateCentroid = localInput.proxy.points[0]
        for i in 1 ..< max(localInput.proxy.count, 1) {
            approximateCentroid = b2Add(approximateCentroid, localInput.proxy.points[i])
        }

        approximateCentroid = b2MulSV(1.0 / Float(localInput.proxy.count), approximateCentroid)

        let edge = b2Sub(segment.point2, segment.point1)
        let r = b2Sub(approximateCentroid, segment.point1)

        if b2Cross(r, edge) < 0.0 {
            // Shape cast starts behind
            return output
        }

        output = b2CastShapeSegment(segment, localInput)
    default:
        return output
    }

    // Same frame contract as b2RayCastShape, the point stays in the input transform frame
    output.point = b2TransformPoint(transform, output.point)
    output.normal = b2RotateVector(transform.q, output.normal)
    return output
}

func b2CollideMover(_ mover: b2Capsule, _ shape: UnsafePointer<b2Shape>, _ transform: b2Transform) -> b2PlaneResult {
    var localMover = b2Capsule()
    localMover.center1 = b2InvTransformPoint(transform, mover.center1)
    localMover.center2 = b2InvTransformPoint(transform, mover.center2)
    localMover.radius = mover.radius

    var result = b2PlaneResult()
    switch shape.pointee.type {
    case b2_capsuleShape:
        result = b2CollideMoverAndCapsule(localMover, shape.pointee.capsule)
    case b2_circleShape:
        result = b2CollideMoverAndCircle(localMover, shape.pointee.circle)
    case b2_polygonShape:
        result = b2CollideMoverAndPolygon(localMover, shape.pointee.polygon)
    case b2_segmentShape:
        result = b2CollideMoverAndSegment(localMover, shape.pointee.segment)
    case b2_chainSegmentShape:
        result = b2CollideMoverAndSegment(localMover, shape.pointee.chainSegment.segment)
    default:
        return result
    }

    if result.hit == false {
        return result
    }

    result.plane.normal = b2RotateVector(transform.q, result.plane.normal)
    return result
}

func b2CreateShapeProxy(
    _ world: UnsafeMutablePointer<b2World>, _ shape: UnsafeMutablePointer<b2Shape>, _ type: b2BodyType,
    _ transform: b2WorldTransform, _ forcePairCreation: Bool
) {
    B2_ASSERT(shape.pointee.proxyKey == B2_NULL_INDEX)

    let fatAABB = world.pointee.fatAABBs.data! + shape.pointee.id
    b2UpdateShapeAABBs(shape, fatAABB, transform, type)

    // Create proxies in the broad-phase.
    shape.pointee.proxyKey = b2BroadPhase_CreateProxy(
        &world.pointee.broadPhase, type, fatAABB.pointee, shape.pointee.filter.categoryBits, shape.pointee.id,
        forcePairCreation
    )
    B2_ASSERT(B2_PROXY_TYPE(shape.pointee.proxyKey).rawValue < b2_bodyTypeCount.rawValue)
}

func b2DestroyShapeProxy(_ shape: UnsafeMutablePointer<b2Shape>, _ bp: inout b2BroadPhase) {
    if shape.pointee.proxyKey != B2_NULL_INDEX {
        b2BroadPhase_DestroyProxy(&bp, shape.pointee.proxyKey)
        shape.pointee.proxyKey = B2_NULL_INDEX
    }
}

func b2MakeShapeDistanceProxy(_ shape: UnsafePointer<b2Shape>) -> b2ShapeProxy {
    switch shape.pointee.type {
    case b2_capsuleShape:
        let capsule = shape.pointee.capsule
        return b2MakeTwoPointProxy(capsule.center1, capsule.center2, capsule.radius)
    case b2_circleShape:
        let circle = shape.pointee.circle
        return withUnsafePointer(to: circle.center) { b2MakeProxy($0, 1, circle.radius) }
    case b2_polygonShape:
        return b2MakePolygonProxy(shape.pointee.polygon, shape.pointee.polygon.radius)
    case b2_segmentShape:
        let segment = shape.pointee.segment
        return b2MakeTwoPointProxy(segment.point1, segment.point2, 0.0)
    case b2_chainSegmentShape:
        let segment = shape.pointee.chainSegment.segment
        return b2MakeTwoPointProxy(segment.point1, segment.point2, 0.0)
    default:
        B2_ASSERT(false)
        let empty = b2ShapeProxy()
        return empty
    }
}

/// Get the id of the body that a shape is attached to
public func b2Shape_GetBody(_ shapeId: b2ShapeId) -> b2BodyId {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return b2MakeBodyId(world, shape.pointee.bodyId)
}

/// Get the world that owns this shape
public func b2Shape_GetWorld(_ shapeId: b2ShapeId) -> b2WorldId {
    let world = b2GetWorld(Int32(shapeId.world0))
    return b2WorldId(index1: shapeId.world0 + 1, generation: world.pointee.generation)
}

/// Set the user data for a shape
public func b2Shape_SetUserData(_ shapeId: b2ShapeId, _ userData: UnsafeMutableRawPointer?) {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    shape.pointee.userData = userData
}

/// Get the user data for a shape. This is useful when you get a shape id
/// from an event or query.
public func b2Shape_GetUserData(_ shapeId: b2ShapeId) -> UnsafeMutableRawPointer? {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.userData
}

/// Returns true if the shape is a sensor. It is not possible to change a shape
/// from sensor to solid dynamically because this breaks the contract for
/// sensor events.
public func b2Shape_IsSensor(_ shapeId: b2ShapeId) -> Bool {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.sensorIndex != B2_NULL_INDEX
}

/// Test a point for overlap with a shape
public func b2Shape_TestPoint(_ shapeId: b2ShapeId, _ point: b2Pos) -> Bool {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)

    let transform = b2GetBodyTransform(world, shape.pointee.bodyId)
    let localPoint = b2InvTransformWorldPoint(transform, point)

    let result: Bool
    switch shape.pointee.type {
    case b2_capsuleShape:
        result = b2PointInCapsule(shape.pointee.capsule, localPoint)

    case b2_circleShape:
        result = b2PointInCircle(shape.pointee.circle, localPoint)

    case b2_polygonShape:
        result = b2PointInPolygon(shape.pointee.polygon, localPoint)

    default:
        result = false
    }

    return result
}

/// Ray cast a shape directly
public func b2Shape_CastRay(_ shapeId: b2ShapeId, _ origin: b2Pos, _ translation: b2Vec2) -> b2WorldCastOutput {
    B2_ASSERT(b2IsValidPos(origin))
    B2_ASSERT(b2IsValidVec2(translation))

    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)

    // Re-center on the origin so the cast runs in float precision
    let transform = b2ToRelativeTransform(b2GetBodyTransform(world, shape.pointee.bodyId), origin)

    // The ray starts at the origin, so its origin in the re-centered frame is zero
    let input = b2RayCastInput(origin: b2Vec2_zero, translation: translation, maxFraction: 1.0)

    // Lift the re-centered float result back to a world position
    let local = b2RayCastShape(input, shape, transform)
    var output = b2WorldCastOutput()
    output.normal = local.normal
    output.point = b2OffsetPos(origin, local.point)
    output.fraction = local.fraction
    output.iterations = local.iterations
    output.hit = local.hit

    return output
}

/// Set the mass density of a shape, usually in kg/m^2.
/// This will optionally update the mass properties on the parent body.
/// @see b2ShapeDef::density, b2Body_ApplyMassFromShapes
public func b2Shape_SetDensity(_ shapeId: b2ShapeId, _ density: Float, _ updateBodyMass: Bool) {
    guard B2_CHECK_INPUT(b2IsValidFloat(density) && density >= 0.0) else { return }

    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    if density == shape.pointee.density {
        // early return to avoid expensive function
        return
    }

    shape.pointee.density = density

    if updateBodyMass == true {
        let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
        b2UpdateBodyMassData(world, body)
    }
}

/// Get the density of a shape, usually in kg/m^2
public func b2Shape_GetDensity(_ shapeId: b2ShapeId) -> Float {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.density
}

/// Set the friction on a shape
public func b2Shape_SetFriction(_ shapeId: b2ShapeId, _ friction: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(friction) && friction >= 0.0) else { return }

    let world = b2GetWorld(Int32(shapeId.world0))
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.pointee.material.friction = friction
}

/// Get the friction of a shape
public func b2Shape_GetFriction(_ shapeId: b2ShapeId) -> Float {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.material.friction
}

/// Set the shape restitution (bounciness)
public func b2Shape_SetRestitution(_ shapeId: b2ShapeId, _ restitution: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(restitution) && restitution >= 0.0) else { return }

    let world = b2GetWorld(Int32(shapeId.world0))
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.pointee.material.restitution = restitution
}

/// Get the shape restitution
public func b2Shape_GetRestitution(_ shapeId: b2ShapeId) -> Float {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.material.restitution
}

/// Set the user material identifier
public func b2Shape_SetUserMaterial(_ shapeId: b2ShapeId, _ material: UInt64) {
    let world = b2GetWorld(Int32(shapeId.world0))
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.pointee.material.userMaterialId = material
}

/// Get the user material identifier
public func b2Shape_GetUserMaterial(_ shapeId: b2ShapeId) -> UInt64 {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.material.userMaterialId
}

/// Get the shape surface material
public func b2Shape_GetSurfaceMaterial(_ shapeId: b2ShapeId) -> b2SurfaceMaterial {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.material
}

/// Set the shape surface material
public func b2Shape_SetSurfaceMaterial(_ shapeId: b2ShapeId, _ surfaceMaterial: b2SurfaceMaterial) {
    guard B2_CHECK_INPUT(b2IsValidMaterial(surfaceMaterial)) else { return }

    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    shape.pointee.material = surfaceMaterial
}

/// Get the shape filter
public func b2Shape_GetFilter(_ shapeId: b2ShapeId) -> b2Filter {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.filter
}

private func b2ResetProxy(_ world: UnsafeMutablePointer<b2World>, _ shape: UnsafeMutablePointer<b2Shape>, _ destroyProxy: Bool) {
    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)

    let shapeId = shape.pointee.id

    // destroy all contacts associated with this shape
    var contactKey = body.pointee.headContactKey
    while contactKey != B2_NULL_INDEX {
        let contactId = contactKey >> 1
        let edgeIndex = contactKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)
        contactKey = contact.pointee.edges[edgeIndex].nextKey

        if contact.pointee.shapeIdA == shapeId || contact.pointee.shapeIdB == shapeId {
            b2DestroyContact(world, contact)
        }
    }

    let transform = b2GetBodyTransformQuick(world, body)
    if shape.pointee.proxyKey != B2_NULL_INDEX {
        let proxyType = B2_PROXY_TYPE(shape.pointee.proxyKey)
        let fatAABB = world.pointee.fatAABBs.data! + shapeId
        b2UpdateShapeAABBs(shape, fatAABB, transform, proxyType)

        if destroyProxy {
            b2BroadPhase_DestroyProxy(&world.pointee.broadPhase, shape.pointee.proxyKey)

            let forcePairCreation = true
            shape.pointee.proxyKey = b2BroadPhase_CreateProxy(
                &world.pointee.broadPhase, proxyType, fatAABB.pointee, shape.pointee.filter.categoryBits, shapeId,
                forcePairCreation
            )
        } else {
            b2BroadPhase_MoveProxy(&world.pointee.broadPhase, shape.pointee.proxyKey, fatAABB.pointee)
        }
    } else {
        let proxyType = body.pointee.type
        b2UpdateShapeAABBs(shape, world.pointee.fatAABBs.data! + shapeId, transform, proxyType)
    }

    b2ValidateSolverSets(world)
}

/// Set the current filter. This is almost as expensive as recreating the shape. This may cause
/// contacts to be immediately destroyed. However contacts are not created until the next world step.
/// Sensor overlap state is also not updated until the next world step.
/// @see b2ShapeDef::filter
public func b2Shape_SetFilter(_ shapeId: b2ShapeId, _ filter: b2Filter) {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    if filter.maskBits == shape.pointee.filter.maskBits && filter.categoryBits == shape.pointee.filter.categoryBits
        && filter.groupIndex == shape.pointee.filter.groupIndex
    {
        return
    }

    // If the category bits change, I need to destroy the proxy because it affects the tree sorting.
    let destroyProxy = filter.categoryBits != shape.pointee.filter.categoryBits

    shape.pointee.filter = filter

    b2ResetProxy(world, shape, destroyProxy)

    // note: this does not immediately update sensor overlaps. Instead sensor
    // overlaps are updated the next time step
}

/// Enable sensor events for this shape.
/// @see b2ShapeDef::enableSensorEvents
public func b2Shape_EnableSensorEvents(_ shapeId: b2ShapeId, _ flag: Bool) {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.pointee.enableSensorEvents = flag
}

/// Returns true if sensor events are enabled.
public func b2Shape_AreSensorEventsEnabled(_ shapeId: b2ShapeId) -> Bool {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.enableSensorEvents
}

/// Enable contact events for this shape. Only applies to kinematic and dynamic bodies. Ignored for sensors.
/// @see b2ShapeDef::enableContactEvents
/// @warning changing this at run-time may lead to lost begin/end events
public func b2Shape_EnableContactEvents(_ shapeId: b2ShapeId, _ flag: Bool) {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.pointee.enableContactEvents = flag
}

/// Returns true if contact events are enabled
public func b2Shape_AreContactEventsEnabled(_ shapeId: b2ShapeId) -> Bool {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.enableContactEvents
}

/// Enable pre-solve contact events for this shape. Only applies to dynamic bodies. These are expensive
/// and must be carefully handled due to multithreading. Ignored for sensors.
/// @see b2PreSolveFcn
public func b2Shape_EnablePreSolveEvents(_ shapeId: b2ShapeId, _ flag: Bool) {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.pointee.enablePreSolveEvents = flag
}

/// Returns true if pre-solve events are enabled
public func b2Shape_ArePreSolveEventsEnabled(_ shapeId: b2ShapeId) -> Bool {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.enablePreSolveEvents
}

/// Enable contact hit events for this shape. Ignored for sensors.
/// @see b2WorldDef.hitEventThreshold
public func b2Shape_EnableHitEvents(_ shapeId: b2ShapeId, _ flag: Bool) {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.pointee.enableHitEvents = flag
}

/// Returns true if hit events are enabled
public func b2Shape_AreHitEventsEnabled(_ shapeId: b2ShapeId) -> Bool {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.enableHitEvents
}

/// Get the type of a shape
public func b2Shape_GetType(_ shapeId: b2ShapeId) -> b2ShapeType {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    return shape.pointee.type
}

/// Get a copy of the shape's circle. Asserts the type is correct.
public func b2Shape_GetCircle(_ shapeId: b2ShapeId) -> b2Circle {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    B2_ASSERT(shape.pointee.type == b2_circleShape)
    return shape.pointee.circle
}

/// Get a copy of the shape's line segment. Asserts the type is correct.
public func b2Shape_GetSegment(_ shapeId: b2ShapeId) -> b2Segment {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    B2_ASSERT(shape.pointee.type == b2_segmentShape)
    return shape.pointee.segment
}

/// Get a copy of the shape's chain segment. These come from chain shapes.
/// Asserts the type is correct.
public func b2Shape_GetChainSegment(_ shapeId: b2ShapeId) -> b2ChainSegment {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    B2_ASSERT(shape.pointee.type == b2_chainSegmentShape)
    return shape.pointee.chainSegment
}

/// Get a copy of the shape's capsule. Asserts the type is correct.
public func b2Shape_GetCapsule(_ shapeId: b2ShapeId) -> b2Capsule {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    B2_ASSERT(shape.pointee.type == b2_capsuleShape)
    return shape.pointee.capsule
}

/// Get a copy of the shape's convex polygon. Asserts the type is correct.
public func b2Shape_GetPolygon(_ shapeId: b2ShapeId) -> b2Polygon {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    B2_ASSERT(shape.pointee.type == b2_polygonShape)
    return shape.pointee.polygon
}

/// Allows you to change a shape to be a circle or update the current circle.
/// This does not modify the mass properties.
/// @see b2Body_ApplyMassFromShapes
public func b2Shape_SetCircle(_ shapeId: b2ShapeId, _ circle: b2Circle) {
    guard B2_CHECK_INPUT(b2IsValidCircle(circle)) else { return }

    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.circle.pointee = circle
    shape.pointee.type = b2_circleShape
    shape.pointee.aabbMargin = b2ComputeShapeMargin(shape)

    let destroyProxy = true
    b2ResetProxy(world, shape, destroyProxy)
}

/// Allows you to change a shape to be a capsule or update the current capsule.
/// This does not modify the mass properties.
/// @see b2Body_ApplyMassFromShapes
public func b2Shape_SetCapsule(_ shapeId: b2ShapeId, _ capsule: b2Capsule) {
    guard B2_CHECK_INPUT(b2IsValidCapsule(capsule)) else { return }

    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let lengthSqr = b2DistanceSquared(capsule.center1, capsule.center2)
    if lengthSqr <= B2_LINEAR_SLOP * B2_LINEAR_SLOP {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.capsule.pointee = capsule
    shape.pointee.type = b2_capsuleShape
    shape.pointee.aabbMargin = b2ComputeShapeMargin(shape)

    let destroyProxy = true
    b2ResetProxy(world, shape, destroyProxy)
}

/// Allows you to change a shape to be a segment or update the current segment.
public func b2Shape_SetSegment(_ shapeId: b2ShapeId, _ segment: b2Segment) {
    guard B2_CHECK_INPUT(b2IsValidSegment(segment)) else { return }

    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.segment.pointee = segment
    shape.pointee.type = b2_segmentShape
    shape.pointee.aabbMargin = b2ComputeShapeMargin(shape)

    let destroyProxy = true
    b2ResetProxy(world, shape, destroyProxy)
}

/// Allows you to change a shape to be a polygon or update the current polygon.
/// This does not modify the mass properties.
/// @see b2Body_ApplyMassFromShapes
public func b2Shape_SetPolygon(_ shapeId: b2ShapeId, _ polygon: b2Polygon) {
    guard B2_CHECK_INPUT(b2IsValidPolygon(polygon)) else { return }

    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)
    shape.polygon.pointee = polygon
    shape.pointee.type = b2_polygonShape
    shape.pointee.aabbMargin = b2ComputeShapeMargin(shape)

    let destroyProxy = true
    b2ResetProxy(world, shape, destroyProxy)
}

/// Allows you to change a shape to be a standalone chain segment or update the current one.
/// Asserts and does nothing if the shape is a chain segment owned by a chain shape.
public func b2Shape_SetChainSegment(_ shapeId: b2ShapeId, _ chainSegment: b2ChainSegment) {
    guard B2_CHECK_INPUT(b2IsValidChainSegment(chainSegment)) else { return }

    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return
    }

    let shape = b2GetShape(world, shapeId)

    // Cannot modify a chain segment that has a parent chain shape
    if shape.pointee.type == b2_chainSegmentShape && shape.chainSegment.pointee.chainId != B2_NULL_INDEX {
        B2_ASSERT(false)
        return
    }

    let lengthSqr = b2DistanceSquared(chainSegment.segment.point1, chainSegment.segment.point2)
    if lengthSqr <= B2_LINEAR_SLOP * B2_LINEAR_SLOP {
        return
    }

    shape.chainSegment.pointee = chainSegment
    shape.chainSegment.pointee.chainId = B2_NULL_INDEX
    shape.pointee.type = b2_chainSegmentShape
    shape.pointee.aabbMargin = b2ComputeShapeMargin(shape)

    let destroyProxy = true
    b2ResetProxy(world, shape, destroyProxy)
}

/// Get the parent chain id if the shape type is a chain segment, otherwise
/// returns b2_nullChainId.
public func b2Shape_GetParentChain(_ shapeId: b2ShapeId) -> b2ChainId {
    let world = b2GetWorld(Int32(shapeId.world0))
    let shape = b2GetShape(world, shapeId)
    if shape.pointee.type == b2_chainSegmentShape {
        let chainId = shape.chainSegment.pointee.chainId
        if chainId != B2_NULL_INDEX {
            let chain = b2Array_Get(world.pointee.chainShapes, chainId)
            let id = b2ChainId(index1: chainId + 1, world0: shapeId.world0, generation: chain.pointee.generation)
            return id
        }
    }

    return b2ChainId()
}

/// Get the maximum capacity required for retrieving all the touching contacts on a shape
public func b2Shape_GetContactCapacity(_ shapeId: b2ShapeId) -> Int32 {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return 0
    }

    let shape = b2GetShape(world, shapeId)
    if shape.pointee.sensorIndex != B2_NULL_INDEX {
        return 0
    }

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)

    // Conservative and fast
    return body.pointee.contactCount
}

/// Get the touching contact data for a shape. The provided shapeId will be either shapeIdA or shapeIdB on the contact data.
/// @note Box2D uses speculative collision so some contact points may be separated.
/// @returns the number of elements filled in the provided array
/// @warning do not ignore the return value, it specifies the valid number of elements
public func b2Shape_GetContactData(_ shapeId: b2ShapeId, _ contactData: UnsafeMutablePointer<b2ContactData>, _ capacity: Int32) -> Int32 {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return 0
    }

    let shape = b2GetShape(world, shapeId)
    if shape.pointee.sensorIndex != B2_NULL_INDEX {
        return 0
    }

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    var contactKey = body.pointee.headContactKey
    var index: Int32 = 0
    while contactKey != B2_NULL_INDEX && index < capacity {
        let contactId = contactKey >> 1
        let edgeIndex = contactKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)

        // Does contact involve this shape and is it touching?
        if (contact.pointee.shapeIdA == shapeId.index1 - 1 || contact.pointee.shapeIdB == shapeId.index1 - 1)
            && (contact.pointee.flags & b2_contactTouchingFlag) != 0
        {
            let shapeA = world.pointee.shapes.data! + contact.pointee.shapeIdA
            let shapeB = world.pointee.shapes.data! + contact.pointee.shapeIdB

            contactData[index].contactId = b2ContactId(
                index1: contact.pointee.contactId + 1, world0: shapeId.world0, padding: 0, generation: contact.pointee.generation
            )
            contactData[index].shapeIdA = b2ShapeId(index1: shapeA.pointee.id + 1, world0: shapeId.world0, generation: shapeA.pointee.generation)
            contactData[index].shapeIdB = b2ShapeId(index1: shapeB.pointee.id + 1, world0: shapeId.world0, generation: shapeB.pointee.generation)

            let contactSim = b2GetContactSim(world, contact)
            contactData[index].manifold = contactSim.pointee.manifold
            index += 1
        }

        contactKey = contact.pointee.edges[edgeIndex].nextKey
    }

    B2_ASSERT(index <= capacity)

    return index
}

/// Get the maximum capacity required for retrieving all the overlapped shapes on a sensor shape.
/// This returns 0 if the provided shape is not a sensor.
/// @param shapeId the id of a sensor shape
/// @returns the required capacity to get all the overlaps in b2Shape_GetSensorData
public func b2Shape_GetSensorCapacity(_ shapeId: b2ShapeId) -> Int32 {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return 0
    }

    let shape = b2GetShape(world, shapeId)
    if shape.pointee.sensorIndex == B2_NULL_INDEX {
        return 0
    }

    let sensor = b2Array_Get(world.pointee.sensors, shape.pointee.sensorIndex)
    return sensor.pointee.overlaps2.count
}

/// Get the overlap data for a sensor shape.
/// @param shapeId the id of a sensor shape
/// @param visitorIds a user allocated array that is filled with the overlapping shapes (visitors)
/// @param capacity the capacity of overlappedShapes
/// @returns the number of elements filled in the provided array
/// @warning do not ignore the return value, it specifies the valid number of elements
/// @warning overlaps may contain destroyed shapes so use b2Shape_IsValid to confirm each overlap
public func b2Shape_GetSensorData(_ shapeId: b2ShapeId, _ visitorIds: UnsafeMutablePointer<b2ShapeId>, _ capacity: Int32) -> Int32 {
    guard let world = b2GetWorldLocked(Int32(shapeId.world0)) else {
        return 0
    }

    let shape = b2GetShape(world, shapeId)
    if shape.pointee.sensorIndex == B2_NULL_INDEX {
        return 0
    }

    let sensor = b2Array_Get(world.pointee.sensors, shape.pointee.sensorIndex)

    let count = b2MinInt(sensor.pointee.overlaps2.count, capacity)
    let refs = sensor.pointee.overlaps2.data
    for i in 0 ..< count {
        let visitorId = b2ShapeId(
            index1: refs![i].shapeId + 1,
            world0: shapeId.world0,
            generation: refs![i].generation
        )

        visitorIds[i] = visitorId
    }

    return count
}

/// Get the current world AABB
public func b2Shape_GetBounds(_ shapeId: b2ShapeId) -> b2AABB {
    let world = b2GetWorld(Int32(shapeId.world0))

    let shape = b2GetShape(world, shapeId)
    return shape.pointee.aabb
}

/// Compute the mass data for a shape
public func b2Shape_ComputeMassData(_ shapeId: b2ShapeId) -> b2MassData {
    let world = b2GetWorld(Int32(shapeId.world0))

    let shape = b2GetShape(world, shapeId)
    return b2ComputeShapeMass(shape)
}

/// Get the closest point on a shape to a target point. Target and result are in world space.
/// todo need sample
public func b2Shape_GetClosestPoint(_ shapeId: b2ShapeId, _ target: b2Pos) -> b2Pos {
    let world = b2GetWorld(Int32(shapeId.world0))

    let shape = b2GetShape(world, shapeId)
    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    let transform = b2GetBodyTransformQuick(world, body)

    // The target rides in as the frame of proxy B, so the relative pose is differenced in double
    // and the result stays exact far from the origin
    let zero = b2Vec2_zero
    let targetTransform = b2WorldTransform(p: target, q: b2Rot_identity)

    var input = b2DistanceInput()
    input.proxyA = b2MakeShapeDistanceProxy(shape)
    input.proxyB = withUnsafePointer(to: zero) { b2MakeProxy($0, 1, 0.0) }
    input.transform = b2InvMulWorldTransforms(transform, targetTransform)
    input.useRadii = true

    var cache = b2SimplexCache()
    let output = b2ComputeShapeDistance(input, &cache, nil, 0)

    return b2TransformWorldPoint(transform, output.pointA)
}

// https://en.wikipedia.org/wiki/Density_of_air
// https://www.engineeringtoolbox.com/wind-load-d_1775.html
// force = 0.5 * air_density * velocity^2 * area
// https://en.wikipedia.org/wiki/Lift_(force)
/// Apply a wind force to the body for this shape using the density of air. This considers
/// the projected area of the shape in the wind direction. This also considers
/// the relative velocity of the shape.
/// @param shapeId the shape id
/// @param wind the wind velocity in world space
/// @param drag the drag coefficient, the force that opposes the relative velocity
/// @param lift the lift coefficient, the force that is perpendicular to the relative velocity
/// @param wake should this wake the body
public func b2Shape_ApplyWind(_ shapeId: b2ShapeId, _ wind: b2Vec2, _ drag: Float, _ lift: Float, _ wake: Bool) {
    guard B2_CHECK_INPUT(b2IsValidVec2(wind)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(drag)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(lift)) else { return }

    let world = b2GetWorld(Int32(shapeId.world0))

    let shape = b2GetShape(world, shapeId)

    let shapeType = shape.pointee.type
    if shapeType != b2_circleShape && shapeType != b2_capsuleShape && shapeType != b2_polygonShape {
        return
    }

    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)

    if body.pointee.type != b2_dynamicBody {
        return
    }

    if body.pointee.setIndex >= b2_firstSleepingSet && wake == false {
        return
    }

    let sim = b2GetBodySim(world, body)

    if body.pointee.setIndex != b2_awakeSet {
        // Must wake for state to exist
        _ = b2WakeBody(world, body)
    }

    B2_ASSERT(body.pointee.setIndex == b2_awakeSet)

    let state = b2GetBodyState(world, body)!
    let transform = sim.pointee.transform

    let lengthUnits = b2GetLengthUnitsPerMeter()
    let volumeUnits = lengthUnits * lengthUnits * lengthUnits

    // In 2D I'm assuming unit depth
    let airDensity: Float = 1.2250 / (volumeUnits)

    var force = b2Vec2()
    var torque: Float = 0.0

    switch shape.pointee.type {
    case b2_circleShape:
        let radius = shape.circle.pointee.radius
        let centroid = shape.pointee.localCentroid
        let lever = b2RotateVector(transform.q, b2Sub(centroid, sim.pointee.localCenter))
        let shapeVelocity = b2Add(state.pointee.linearVelocity, b2CrossSV(state.pointee.angularVelocity, lever))
        let relativeVelocity = b2MulSub(wind, drag, shapeVelocity)
        var speed: Float = 0
        let direction = b2GetLengthAndNormalize(&speed, relativeVelocity)
        let projectedArea = 2.0 * radius
        force = b2MulSV(0.5 * airDensity * projectedArea * speed * speed, direction)
        torque = b2Cross(lever, force)

    case b2_capsuleShape:
        let centroid = shape.pointee.localCentroid
        let lever = b2RotateVector(transform.q, b2Sub(centroid, sim.pointee.localCenter))
        let shapeVelocity = b2Add(state.pointee.linearVelocity, b2CrossSV(state.pointee.angularVelocity, lever))
        let relativeVelocity = b2MulSub(wind, drag, shapeVelocity)
        var speed: Float = 0
        let direction = b2GetLengthAndNormalize(&speed, relativeVelocity)

        var d = b2Sub(shape.capsule.pointee.center2, shape.capsule.pointee.center1)
        d = b2RotateVector(transform.q, d)

        let radius = shape.capsule.pointee.radius
        let projectedArea = 2.0 * radius + b2AbsFloat(b2Cross(d, direction))

        // Normal that opposes the wind
        var normal = b2LeftPerp(b2Normalize(d))
        normal = b2Dot(normal, direction) > 0.0 ? b2Neg(normal) : normal

        // portion of wind that is perpendicular to surface
        let liftDirection = b2CrossSV(b2Cross(normal, direction), direction)

        let forceMagnitude = 0.5 * airDensity * projectedArea * speed * speed
        force = b2MulSV(forceMagnitude, b2MulAdd(direction, lift, liftDirection))

        let edgeLever = b2MulAdd(lever, radius, normal)
        torque = b2Cross(edgeLever, force)

    case b2_polygonShape:
        let centroid = shape.pointee.localCentroid
        let lever = b2RotateVector(transform.q, b2Sub(centroid, sim.pointee.localCenter))
        let shapeVelocity = b2Add(state.pointee.linearVelocity, b2CrossSV(state.pointee.angularVelocity, lever))
        let relativeVelocity = b2MulSub(wind, drag, shapeVelocity)
        var speed: Float = 0
        let direction = b2GetLengthAndNormalize(&speed, relativeVelocity)

        // polygon radius is ignored for simplicity
        let count = shape.polygon.pointee.count
        let vertices = shape.polygon.pointee.vertices

        var v1 = vertices[count - 1]
        for i in 0 ..< count {
            let v2 = vertices[i]
            var d = b2Sub(v2, v1)
            let edgeCenter = b2Lerp(v1, v2, 0.5)
            v1 = v2

            d = b2RotateVector(transform.q, d)

            let projectedArea = b2Cross(d, direction)
            if projectedArea <= 0.0 {
                // back facing
                continue
            }

            let normal = b2RightPerp(b2Normalize(d))

            // portion of wind that is perpendicular to surface
            let liftDirection = b2CrossSV(b2Cross(normal, direction), direction)

            let forceMagnitude = 0.5 * airDensity * projectedArea * speed * speed
            let f = b2MulSV(forceMagnitude, b2MulAdd(direction, lift, liftDirection))

            let edgeLever = b2RotateVector(transform.q, b2Sub(edgeCenter, sim.pointee.localCenter))

            force = b2Add(force, f)
            torque += b2Cross(edgeLever, f)
        }

    default:
        break
    }

    sim.pointee.force = b2Add(sim.pointee.force, force)
    sim.pointee.torque += torque
}
