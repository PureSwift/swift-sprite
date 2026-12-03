//
//  ShapeTests.swift
//  Physics2DTests
//
//  shape.c's API against Box2D's C library: the same calls on a world of
//  each, compared bit for bit.
//

import Testing
import Physics2D

// MARK: Comparisons

private func same(_ a: b2ShapeId, _ b: b2ShapeId) -> Bool {
    a.index1 == b.index1 && a.generation == b.generation
}

private func same(_ a: b2ChainId, _ b: b2ChainId) -> Bool {
    a.index1 == b.index1 && a.generation == b.generation
}

private func same(_ a: b2Circle, _ b: b2Circle) -> Bool {
    same(a.center, b.center) && same(a.radius, b.radius)
}

private func same(_ a: b2Capsule, _ b: b2Capsule) -> Bool {
    same(a.center1, b.center1) && same(a.center2, b.center2) && same(a.radius, b.radius)
}

private func same(_ a: b2Segment, _ b: b2Segment) -> Bool {
    same(a.point1, b.point1) && same(a.point2, b.point2)
}

private func same(_ a: b2ChainSegment, _ b: b2ChainSegment) -> Bool {
    same(a.ghost1, b.ghost1) && same(a.segment, b.segment) && same(a.ghost2, b.ghost2) && a.chainId == b.chainId
}

private func same(_ a: b2SurfaceMaterial, _ b: b2SurfaceMaterial) -> Bool {
    same(a.friction, b.friction) && same(a.restitution, b.restitution) && same(a.rollingResistance, b.rollingResistance)
        && same(a.tangentSpeed, b.tangentSpeed) && a.userMaterialId == b.userMaterialId && a.customColor == b.customColor
}

private func same(_ a: b2Filter, _ b: b2Filter) -> Bool {
    a.categoryBits == b.categoryBits && a.maskBits == b.maskBits && a.groupIndex == b.groupIndex
}

// MARK: Worlds

/// A world and a body in Physics2D and the same in Box2D.
private struct Pair {

    let world: b2WorldId
    let body: b2BodyId
    let cWorld: b2WorldId
    let cBody: b2BodyId

    init(type: b2BodyType = b2_dynamicBody, position: b2Vec2 = b2Vec2(x: 1.5, y: -2.25), angle: Float = 0.7) {
        let worldDef = b2DefaultWorldDef()
        world = b2CreateWorld(worldDef)
        cWorld = C.b2CreateWorld(worldDef)

        var bodyDef = b2DefaultBodyDef()
        bodyDef.type = type
        bodyDef.position = position
        bodyDef.rotation = b2MakeRot(angle)
        body = b2CreateBody(world, bodyDef)
        cBody = C.b2CreateBody(cWorld, bodyDef)
    }

    func destroy() {
        b2DestroyWorld(world)
        C.b2DestroyWorld(cWorld)
    }

    func expectSameMass() {
        #expect(same(b2Body_GetMassData(body), C.b2Body_GetMassData(cBody)))
    }
}

private func shapeDef(_ random: inout Random) -> b2ShapeDef {
    var def = b2DefaultShapeDef()
    def.density = random.float(0.1 ... 5)
    def.material.friction = random.float(0 ... 1)
    def.material.restitution = random.float(0 ... 1)
    def.material.userMaterialId = random.next()
    def.filter.categoryBits = 1 << UInt64(random.int(0 ... 63))
    return def
}

/// Shapes, chains and their API against Box2D's.
extension WorldSuites {

@Suite struct ShapeTests {

    @Test()
    func createAndDestroyEachKind() {
        var random = Random(seed: 31)
        let pair = Pair()
        defer { pair.destroy() }

        var ids: [(b2ShapeId, b2ShapeId)] = []
        for _ in 0 ..< 40 {
            let def = shapeDef(&random)
            let ids2: (b2ShapeId, b2ShapeId)
            switch random.int(0 ... 4) {
            case 0:
                let circle = random.circle()
                ids2 = (b2CreateCircleShape(pair.body, def, circle), C.b2CreateCircleShape(pair.cBody, def, circle))
            case 1:
                let capsule = random.capsule()
                ids2 = (b2CreateCapsuleShape(pair.body, def, capsule), C.b2CreateCapsuleShape(pair.cBody, def, capsule))
            case 2:
                guard let polygon = random.polygon() else { continue }
                ids2 = (b2CreatePolygonShape(pair.body, def, polygon), C.b2CreatePolygonShape(pair.cBody, def, polygon))
            case 3:
                let segment = random.segment()
                ids2 = (b2CreateSegmentShape(pair.body, def, segment), C.b2CreateSegmentShape(pair.cBody, def, segment))
            default:
                let chainSegment = random.chainSegment()
                ids2 = (
                    b2CreateChainSegmentShape(pair.body, def, chainSegment), C.b2CreateChainSegmentShape(pair.cBody, def, chainSegment)
                )
            }
            #expect(same(ids2.0, ids2.1))
            #expect(b2Shape_GetType(ids2.0) == C.b2Shape_GetType(ids2.1))
            #expect(b2Shape_GetBody(ids2.0).index1 == C.b2Shape_GetBody(ids2.1).index1)
            #expect(b2Shape_GetWorld(ids2.0).index1 == pair.world.index1)
            #expect(same(b2Shape_GetBounds(ids2.0), C.b2Shape_GetBounds(ids2.1)))
            pair.expectSameMass()
            ids.append(ids2)

            // Destroy one now and then, so ids are recycled with a new generation.
            if random.int(0 ... 3) == 0, !ids.isEmpty {
                let (id, cId) = ids.remove(at: random.int(0 ... ids.count - 1))
                let update = random.int(0 ... 1) == 0
                b2DestroyShape(id, update)
                C.b2DestroyShape(cId, update)
                #expect(b2Shape_IsValid(id) == C.b2Shape_IsValid(cId))
                pair.expectSameMass()
            }
        }
    }

    @Test()
    func geometryGettersAndSetters() {
        var random = Random(seed: 32)
        let pair = Pair()
        defer { pair.destroy() }

        let def = shapeDef(&random)
        let circle = random.circle()
        let id = b2CreateCircleShape(pair.body, def, circle)
        let cId = C.b2CreateCircleShape(pair.cBody, def, circle)
        #expect(same(b2Shape_GetCircle(id), C.b2Shape_GetCircle(cId)))

        for _ in 0 ..< 40 {
            switch random.int(0 ... 4) {
            case 0:
                let circle = random.circle()
                b2Shape_SetCircle(id, circle)
                C.b2Shape_SetCircle(cId, circle)
                #expect(same(b2Shape_GetCircle(id), C.b2Shape_GetCircle(cId)))
            case 1:
                let capsule = random.capsule()
                b2Shape_SetCapsule(id, capsule)
                C.b2Shape_SetCapsule(cId, capsule)
                #expect(same(b2Shape_GetCapsule(id), C.b2Shape_GetCapsule(cId)))
            case 2:
                guard let polygon = random.polygon() else { continue }
                b2Shape_SetPolygon(id, polygon)
                C.b2Shape_SetPolygon(cId, polygon)
                #expect(same(b2Shape_GetPolygon(id), C.b2Shape_GetPolygon(cId)))
            case 3:
                let segment = random.segment()
                b2Shape_SetSegment(id, segment)
                C.b2Shape_SetSegment(cId, segment)
                #expect(same(b2Shape_GetSegment(id), C.b2Shape_GetSegment(cId)))
            default:
                let chainSegment = random.chainSegment()
                b2Shape_SetChainSegment(id, chainSegment)
                C.b2Shape_SetChainSegment(cId, chainSegment)
                #expect(same(b2Shape_GetChainSegment(id), C.b2Shape_GetChainSegment(cId)))
                #expect(same(b2Shape_GetParentChain(id), C.b2Shape_GetParentChain(cId)))
            }
            #expect(b2Shape_GetType(id) == C.b2Shape_GetType(cId))
            #expect(same(b2Shape_GetBounds(id), C.b2Shape_GetBounds(cId)))
            #expect(same(b2Shape_ComputeMassData(id), C.b2Shape_ComputeMassData(cId)))
        }
    }

    @Test()
    func densityUpdatesBodyMass() {
        var random = Random(seed: 33)
        let pair = Pair()
        defer { pair.destroy() }

        var ids: [(b2ShapeId, b2ShapeId)] = []
        for _ in 0 ..< 6 {
            guard let polygon = random.polygon() else { continue }
            let def = shapeDef(&random)
            ids.append((b2CreatePolygonShape(pair.body, def, polygon), C.b2CreatePolygonShape(pair.cBody, def, polygon)))
        }
        pair.expectSameMass()

        for _ in 0 ..< 30 {
            let (id, cId) = ids[random.int(0 ... ids.count - 1)]
            let density = random.float(0 ... 10)
            let update = random.int(0 ... 2) != 0
            b2Shape_SetDensity(id, density, update)
            C.b2Shape_SetDensity(cId, density, update)
            #expect(same(b2Shape_GetDensity(id), C.b2Shape_GetDensity(cId)))
            pair.expectSameMass()
        }
    }

    @Test()
    func materialFilterAndFlags() {
        var random = Random(seed: 34)
        let pair = Pair()
        defer { pair.destroy() }

        var def = shapeDef(&random)
        let capsule = random.capsule()
        let id = b2CreateCapsuleShape(pair.body, def, capsule)
        let cId = C.b2CreateCapsuleShape(pair.cBody, def, capsule)

        def.isSensor = true
        def.enableSensorEvents = true
        let circle = random.circle()
        let sensor = b2CreateCircleShape(pair.body, def, circle)
        let cSensor = C.b2CreateCircleShape(pair.cBody, def, circle)
        #expect(b2Shape_IsSensor(id) == C.b2Shape_IsSensor(cId))
        #expect(b2Shape_IsSensor(sensor) == C.b2Shape_IsSensor(cSensor))
        #expect(b2Shape_GetSensorCapacity(sensor) == C.b2Shape_GetSensorCapacity(cSensor))
        #expect(b2Shape_GetContactCapacity(id) == C.b2Shape_GetContactCapacity(cId))

        var token = 7
        withUnsafeMutablePointer(to: &token) { pointer in
            b2Shape_SetUserData(id, pointer)
            C.b2Shape_SetUserData(cId, pointer)
            #expect(b2Shape_GetUserData(id) == C.b2Shape_GetUserData(cId))
        }

        for _ in 0 ..< 20 {
            let friction = random.float(0 ... 2)
            b2Shape_SetFriction(id, friction)
            C.b2Shape_SetFriction(cId, friction)
            #expect(same(b2Shape_GetFriction(id), C.b2Shape_GetFriction(cId)))

            let restitution = random.float(0 ... 1)
            b2Shape_SetRestitution(id, restitution)
            C.b2Shape_SetRestitution(cId, restitution)
            #expect(same(b2Shape_GetRestitution(id), C.b2Shape_GetRestitution(cId)))

            let userMaterial = random.next()
            b2Shape_SetUserMaterial(id, userMaterial)
            C.b2Shape_SetUserMaterial(cId, userMaterial)
            #expect(b2Shape_GetUserMaterial(id) == C.b2Shape_GetUserMaterial(cId))

            var material = b2DefaultSurfaceMaterial()
            material.friction = random.float(0 ... 1)
            material.rollingResistance = random.float(0 ... 1)
            material.tangentSpeed = random.float(-1 ... 1)
            material.customColor = UInt32(truncatingIfNeeded: random.next())
            b2Shape_SetSurfaceMaterial(id, material)
            C.b2Shape_SetSurfaceMaterial(cId, material)
            #expect(same(b2Shape_GetSurfaceMaterial(id), C.b2Shape_GetSurfaceMaterial(cId)))

            var filter = b2DefaultFilter()
            filter.categoryBits = 1 << UInt64(random.int(0 ... 63))
            filter.maskBits = random.next()
            filter.groupIndex = Int32(random.int(-2 ... 2))
            b2Shape_SetFilter(id, filter)
            C.b2Shape_SetFilter(cId, filter)
            #expect(same(b2Shape_GetFilter(id), C.b2Shape_GetFilter(cId)))
            #expect(same(b2Shape_GetBounds(id), C.b2Shape_GetBounds(cId)))

            let flags = (0 ..< 4).map { _ in random.int(0 ... 1) == 0 }
            b2Shape_EnableSensorEvents(id, flags[0])
            C.b2Shape_EnableSensorEvents(cId, flags[0])
            b2Shape_EnableContactEvents(id, flags[1])
            C.b2Shape_EnableContactEvents(cId, flags[1])
            b2Shape_EnablePreSolveEvents(id, flags[2])
            C.b2Shape_EnablePreSolveEvents(cId, flags[2])
            b2Shape_EnableHitEvents(id, flags[3])
            C.b2Shape_EnableHitEvents(cId, flags[3])
            #expect(b2Shape_AreSensorEventsEnabled(id) == C.b2Shape_AreSensorEventsEnabled(cId))
            #expect(b2Shape_AreContactEventsEnabled(id) == C.b2Shape_AreContactEventsEnabled(cId))
            #expect(b2Shape_ArePreSolveEventsEnabled(id) == C.b2Shape_ArePreSolveEventsEnabled(cId))
            #expect(b2Shape_AreHitEventsEnabled(id) == C.b2Shape_AreHitEventsEnabled(cId))
        }

        b2DestroyShape(sensor, true)
        C.b2DestroyShape(cSensor, true)
        pair.expectSameMass()
    }

    @Test()
    func pointRayClosestPointAndMass() {
        var random = Random(seed: 35)
        let pair = Pair()
        defer { pair.destroy() }

        var ids: [(b2ShapeId, b2ShapeId)] = []
        for kind in 0 ..< 5 {
            let def = shapeDef(&random)
            switch kind {
            case 0:
                let circle = random.circle()
                ids.append((b2CreateCircleShape(pair.body, def, circle), C.b2CreateCircleShape(pair.cBody, def, circle)))
            case 1:
                let capsule = random.capsule()
                ids.append((b2CreateCapsuleShape(pair.body, def, capsule), C.b2CreateCapsuleShape(pair.cBody, def, capsule)))
            case 2:
                let polygon = random.polygon() ?? b2MakeBox(0.5, 0.25)
                ids.append((b2CreatePolygonShape(pair.body, def, polygon), C.b2CreatePolygonShape(pair.cBody, def, polygon)))
            case 3:
                let segment = random.segment()
                ids.append((b2CreateSegmentShape(pair.body, def, segment), C.b2CreateSegmentShape(pair.cBody, def, segment)))
            default:
                let chainSegment = random.chainSegment()
                ids.append(
                    (b2CreateChainSegmentShape(pair.body, def, chainSegment), C.b2CreateChainSegmentShape(pair.cBody, def, chainSegment))
                )
            }
        }

        for (id, cId) in ids {
            #expect(same(b2Shape_ComputeMassData(id), C.b2Shape_ComputeMassData(cId)))
            #expect(same(b2Shape_GetBounds(id), C.b2Shape_GetBounds(cId)))
            for _ in 0 ..< 50 {
                let point = random.vec2(-2 ... 5)
                #expect(b2Shape_TestPoint(id, point) == C.b2Shape_TestPoint(cId, point))
                #expect(same(b2Shape_GetClosestPoint(id, point), C.b2Shape_GetClosestPoint(cId, point)))

                let origin = random.vec2(-3 ... 6)
                let translation = random.vec2(-8 ... 8)
                #expect(same(b2Shape_CastRay(id, origin, translation), C.b2Shape_CastRay(cId, origin, translation)))
            }
        }
        pair.expectSameMass()
    }

    @Test()
    func chains() {
        var random = Random(seed: 36)
        let pair = Pair(type: b2_staticBody)
        defer { pair.destroy() }

        for isLoop in [false, true, false, true] {
            let points = (0 ..< random.int(4 ... 12)).map { i in
                b2Vec2(x: Float(i) * 1.5 + random.float(-0.2 ... 0.2), y: random.float(-1 ... 1) + (isLoop && i % 2 == 1 ? 4 : 0))
            }
            let segmentCount = isLoop ? points.count : points.count - 1
            let materials = (0 ..< (random.int(0 ... 1) == 0 ? 1 : segmentCount)).map { _ in
                var material = b2DefaultSurfaceMaterial()
                material.friction = random.float(0 ... 1)
                material.restitution = random.float(0 ... 1)
                return material
            }

            let (chain, cChain) = points.withUnsafeBufferPointer { points in
                materials.withUnsafeBufferPointer { materials in
                    var def = b2DefaultChainDef()
                    def.points = points.baseAddress
                    def.pointCount = Int32(points.count)
                    def.materials = materials.baseAddress
                    def.materialCount = Int32(materials.count)
                    def.isLoop = isLoop
                    def.ghost1 = b2Sub(points[0], b2Vec2(x: 1, y: 0))
                    def.ghost2 = b2Add(points[points.count - 1], b2Vec2(x: 1, y: 0))
                    def.filter.categoryBits = 4
                    return (b2CreateChain(pair.body, def), C.b2CreateChain(pair.cBody, def))
                }
            }

            #expect(same(chain, cChain))
            #expect(b2Chain_GetWorld(chain).index1 == pair.world.index1)
            #expect(b2Chain_GetSegmentCount(chain) == C.b2Chain_GetSegmentCount(cChain))

            var segments = [b2ShapeId](repeating: b2ShapeId(), count: segmentCount + 2)
            let count = b2Chain_GetSegments(chain, &segments, Int32(segments.count))
            let cSegments = C.b2Chain_GetSegments(cChain, Int32(segmentCount + 2))
            #expect(Int(count) == cSegments.count)
            for (segment, cSegment) in zip(segments.prefix(Int(count)), cSegments) {
                #expect(same(segment, cSegment))
                #expect(same(b2Shape_GetChainSegment(segment), C.b2Shape_GetChainSegment(cSegment)))
                #expect(same(b2Shape_GetParentChain(segment), C.b2Shape_GetParentChain(cSegment)))
                #expect(same(b2Shape_GetBounds(segment), C.b2Shape_GetBounds(cSegment)))
                #expect(same(b2Shape_GetFilter(segment), C.b2Shape_GetFilter(cSegment)))
            }

            for i in 0 ..< Int32(segmentCount) {
                #expect(same(b2Chain_GetSurfaceMaterial(chain, i), C.b2Chain_GetSurfaceMaterial(cChain, i)))
            }

            var material = b2DefaultSurfaceMaterial()
            material.friction = random.float(0 ... 1)
            let index = Int32(random.int(0 ... segmentCount - 1))
            b2Chain_SetSurfaceMaterial(chain, material, index)
            C.b2Chain_SetSurfaceMaterial(cChain, material, index)
            #expect(same(b2Chain_GetSurfaceMaterial(chain, index), C.b2Chain_GetSurfaceMaterial(cChain, index)))

            material.restitution = random.float(0 ... 1)
            b2Chain_SetAllSurfaceMaterials(chain, material)
            C.b2Chain_SetAllSurfaceMaterials(cChain, material)
            for i in 0 ..< Int32(segmentCount) {
                #expect(same(b2Chain_GetSurfaceMaterial(chain, i), C.b2Chain_GetSurfaceMaterial(cChain, i)))
            }

            if random.int(0 ... 1) == 0 {
                b2DestroyChain(chain)
                C.b2DestroyChain(cChain)
                #expect(b2Chain_IsValid(chain) == C.b2Chain_IsValid(cChain))
                for (segment, cSegment) in zip(segments.prefix(Int(count)), cSegments) {
                    #expect(b2Shape_IsValid(segment) == C.b2Shape_IsValid(cSegment))
                }
            }
        }
    }
}
}
