//
//  WorldTests.swift
//  Physics2DTests
//
//  The port of physics_world.c against Box2D's: worlds and their ids, the
//  settings, counters, id validation, the queries, explosions and the
//  static tree rebuild, each run on the same world built in both.
//
//  Worlds live in a global array in both libraries, so the suite runs
//  serially, and each test makes and destroys the same worlds on both
//  sides so their generations stay in step.
//

import Testing
@testable import Physics2D

/// A world built the same in Physics2D and in Box2D: the same bodies and
/// shapes, created in the same order, so ids match.
private struct Scene {
    var world: b2WorldId
    var cWorld: b2WorldId
    var bodies: [(b2BodyId, b2BodyId)] = []
    var shapes: [(b2ShapeId, b2ShapeId)] = []

    init(_ def: b2WorldDef = b2DefaultWorldDef()) {
        world = b2CreateWorld(def)
        cWorld = C.b2CreateWorld(def)
    }

    func destroy() {
        b2DestroyWorld(world)
        C.b2DestroyWorld(cWorld)
    }

    @discardableResult
    mutating func body(_ type: b2BodyType, _ position: b2Vec2, _ angle: Float) -> Int {
        var def = b2DefaultBodyDef()
        def.type = type
        def.position = position
        def.rotation = b2MakeRot(angle)
        let pair = (b2CreateBody(world, def), C.b2CreateBody(cWorld, def))
        bodies.append(pair)
        return bodies.count - 1
    }

    @discardableResult
    mutating func box(_ body: Int, _ halfWidth: Float, _ halfHeight: Float, _ center: b2Vec2, _ angle: Float, _ categoryBits: UInt64 = 1) -> Int {
        var def = b2DefaultShapeDef()
        def.filter.categoryBits = categoryBits
        let polygon = b2MakeOffsetBox(halfWidth, halfHeight, center, b2MakeRot(angle))
        shapes.append((b2CreatePolygonShape(bodies[body].0, def, polygon), C.b2CreatePolygonShape(bodies[body].1, def, polygon)))
        return shapes.count - 1
    }

    @discardableResult
    mutating func circle(_ body: Int, _ center: b2Vec2, _ radius: Float, _ categoryBits: UInt64 = 1) -> Int {
        var def = b2DefaultShapeDef()
        def.filter.categoryBits = categoryBits
        let circle = b2Circle(center: center, radius: radius)
        shapes.append((b2CreateCircleShape(bodies[body].0, def, circle), C.b2CreateCircleShape(bodies[body].1, def, circle)))
        return shapes.count - 1
    }

    /// A field of static, kinematic and dynamic boxes and circles, placed at random.
    static func random(seed: UInt64, count: Int = 60) -> Scene {
        var random = Random(seed: seed)
        var scene = Scene()
        let types = [b2_staticBody, b2_kinematicBody, b2_dynamicBody]
        let categories: [UInt64] = [1, 2, 4]
        for i in 0 ..< count {
            let body = scene.body(types[i % 3], random.vec2(-20 ... 20), random.float(-3 ... 3))
            let category = categories[random.int(0 ... 2)]
            if random.int(0 ... 1) == 0 {
                scene.box(body, random.float(0.2 ... 2), random.float(0.2 ... 2), random.vec2(-0.5 ... 0.5), random.float(-1 ... 1), category)
            } else {
                scene.circle(body, random.vec2(-0.5 ... 0.5), random.float(0.2 ... 1.5), category)
            }
            if random.int(0 ... 3) == 0 {
                scene.circle(body, random.vec2(-1 ... 1), random.float(0.2 ... 0.8), category)
            }
        }
        return scene
    }
}

/// The query filters the query tests try.
private let filters: [b2QueryFilter] = [
    b2DefaultQueryFilter(),
    b2QueryFilter(categoryBits: 1, maskBits: 1),
    b2QueryFilter(categoryBits: 2, maskBits: 2 | 4),
    b2QueryFilter(categoryBits: 1, maskBits: 0),
]

private func sameIds(_ a: [b2ShapeId], _ b: [b2ShapeId]) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { bytes($0) == bytes($1) }
}

private func sameHits(_ a: [CastHit], _ b: [CastHit]) -> Bool {
    a.count == b.count
        && zip(a, b).allSatisfy {
            bytes($0.shapeId) == bytes($1.shapeId) && same($0.point, $1.point) && same($0.normal, $1.normal) && same($0.fraction, $1.fraction)
        }
}

private func sameStats(_ a: b2TreeStats, _ b: b2TreeStats) -> Bool {
    a.nodeVisits == b.nodeVisits && a.leafVisits == b.leafVisits
}

// Physics2D's query callbacks, gathering as the oracle's do.

private func overlapAABB(_ world: b2WorldId, _ origin: b2Pos, _ aabb: b2AABB, _ filter: b2QueryFilter) -> ([b2ShapeId], b2TreeStats) {
    var found: [b2ShapeId] = []
    let stats = withUnsafeMutablePointer(to: &found) { found in
        b2World_OverlapAABB(world, origin, aabb, filter, { shapeId, context in
            context!.assumingMemoryBound(to: [b2ShapeId].self).pointee.append(shapeId)
            return true
        }, found)
    }
    return (found, stats)
}

private func overlapShape(_ world: b2WorldId, _ origin: b2Pos, _ proxy: b2ShapeProxy, _ filter: b2QueryFilter) -> ([b2ShapeId], b2TreeStats) {
    var found: [b2ShapeId] = []
    let stats = withUnsafeMutablePointer(to: &found) { found in
        b2World_OverlapShape(world, origin, proxy, filter, { shapeId, context in
            context!.assumingMemoryBound(to: [b2ShapeId].self).pointee.append(shapeId)
            return true
        }, found)
    }
    return (found, stats)
}

private func castRay(_ world: b2WorldId, _ origin: b2Pos, _ translation: b2Vec2, _ filter: b2QueryFilter, _ mode: CastMode) -> ([CastHit], b2TreeStats) {
    var gather = CastGather(mode: mode)
    let stats = withUnsafeMutablePointer(to: &gather) { gather in
        b2World_CastRay(world, origin, translation, filter, { shapeId, point, normal, fraction, context in
            let gather = context!.assumingMemoryBound(to: CastGather.self)
            gather.pointee.hits.append(CastHit(shapeId: shapeId, point: point, normal: normal, fraction: fraction))
            return gather.pointee.mode.reply(fraction)
        }, gather)
    }
    return (gather.hits, stats)
}

private func castShape(
    _ world: b2WorldId, _ origin: b2Pos, _ proxy: b2ShapeProxy, _ translation: b2Vec2, _ filter: b2QueryFilter, _ mode: CastMode
) -> ([CastHit], b2TreeStats) {
    var gather = CastGather(mode: mode)
    let stats = withUnsafeMutablePointer(to: &gather) { gather in
        b2World_CastShape(world, origin, proxy, translation, filter, { shapeId, point, normal, fraction, context in
            let gather = context!.assumingMemoryBound(to: CastGather.self)
            gather.pointee.hits.append(CastHit(shapeId: shapeId, point: point, normal: normal, fraction: fraction))
            return gather.pointee.mode.reply(fraction)
        }, gather)
    }
    return (gather.hits, stats)
}

private func collideMover(_ world: b2WorldId, _ origin: b2Pos, _ mover: b2Capsule, _ filter: b2QueryFilter) -> [PlaneHit] {
    var found: [PlaneHit] = []
    withUnsafeMutablePointer(to: &found) { found in
        b2World_CollideMover(world, origin, mover, filter, { shapeId, plane, context in
            context!.assumingMemoryBound(to: [PlaneHit].self).pointee.append(PlaneHit(shapeId: shapeId, result: plane!.pointee))
            return true
        }, found)
    }
    return found
}

private func makeProxy(_ points: [b2Vec2], _ radius: Float) -> b2ShapeProxy {
    points.withUnsafeBufferPointer { b2MakeProxy($0.baseAddress!, Int32($0.count), radius) }
}

extension WorldSuites {

@Suite struct WorldTests {

    // MARK: Worlds

    @Test()
    func worldIdsAreBox2Ds() {
        let def = b2DefaultWorldDef()
        var worlds: [(b2WorldId, b2WorldId)] = []
        for _ in 0 ..< 4 {
            worlds.append((b2CreateWorld(def), C.b2CreateWorld(def)))
        }
        for (world, cWorld) in worlds {
            #expect(bytes(world) == bytes(cWorld), "\(world) vs \(cWorld)")
            #expect(b2World_IsValid(world) && C.b2World_IsValid(cWorld))
        }

        // A destroyed world's id goes stale; its slot comes back with the next generation.
        let (stale, cStale) = worlds[1]
        b2DestroyWorld(stale)
        C.b2DestroyWorld(cStale)
        #expect(b2World_IsValid(stale) == C.b2World_IsValid(cStale))
        #expect(b2World_IsValid(stale) == false)

        let again = (b2CreateWorld(def), C.b2CreateWorld(def))
        #expect(bytes(again.0) == bytes(again.1))
        #expect(again.0.index1 == stale.index1 && again.0.generation == stale.generation &+ 1)
        #expect(b2World_IsValid(stale) == C.b2World_IsValid(cStale))
        worlds[1] = again

        for (world, cWorld) in worlds {
            b2DestroyWorld(world)
            C.b2DestroyWorld(cWorld)
        }
    }

    @Test()
    func nullAndOutOfRangeWorldIdsAreInvalid() {
        for id in [b2WorldId(), b2WorldId(index1: 129, generation: 0), b2WorldId(index1: 0xFFFF, generation: 3), b2WorldId(index1: 5, generation: 7)] {
            #expect(b2World_IsValid(id) == C.b2World_IsValid(id), "\(id)")
        }
    }

    @Test()
    func worldDefIsTakenAsBox2DTakesIt() {
        var def = b2DefaultWorldDef()
        def.gravity = b2Vec2(x: 1.5, y: -3.25)
        def.restitutionThreshold = -2
        def.restitutionIterations = 200
        def.hitEventThreshold = -1
        def.contactHertz = 45
        def.contactDampingRatio = -4
        def.contactSpeed = 2.5
        def.maximumLinearSpeed = 77
        def.enableSleep = false
        def.enableContinuous = false
        def.enableRestitutionPropagation = true
        def.capacity = b2Capacity(staticShapeCount: 40, dynamicShapeCount: 30, staticBodyCount: 20, dynamicBodyCount: 10, contactCount: 50, arenaByteCount: 4096)

        let scene = Scene(def)
        let (w, c) = (scene.world, scene.cWorld)
        #expect(bytes(b2World_GetGravity(w)) == bytes(C.b2World_GetGravity(c)))
        #expect(same(b2World_GetRestitutionThreshold(w), C.b2World_GetRestitutionThreshold(c)))
        #expect(b2World_GetRestitutionIterations(w) == C.b2World_GetRestitutionIterations(c))
        #expect(same(b2World_GetHitEventThreshold(w), C.b2World_GetHitEventThreshold(c)))
        #expect(same(b2World_GetMaxLinearSpeed(w), C.b2World_GetMaxLinearSpeed(c)))
        #expect(same(b2World_GetContactRecycleDistance(w), C.b2World_GetContactRecycleDistance(c)))
        var tuning: (Float, Float, Float) = (0, 0, 0)
        b2World_GetContactTuning(w, &tuning.0, &tuning.1, &tuning.2)
        let cTuning = C.b2World_GetContactTuning(c)
        #expect(same(tuning.0, cTuning.0) && same(tuning.1, cTuning.1) && same(tuning.2, cTuning.2))
        #expect(b2World_IsSleepingEnabled(w) == C.b2World_IsSleepingEnabled(c))
        #expect(b2World_IsContinuousEnabled(w) == C.b2World_IsContinuousEnabled(c))
        #expect(b2World_IsWarmStartingEnabled(w) == C.b2World_IsWarmStartingEnabled(c))
        #expect(b2World_IsRestitutionPropagationEnabled(w) == C.b2World_IsRestitutionPropagationEnabled(c))
        #expect(b2World_GetWorkerCount(w) == C.b2World_GetWorkerCount(c))
        #expect(b2World_GetAwakeBodyCount(w) == C.b2World_GetAwakeBodyCount(c))
        #expect(bytes(b2World_GetMaxCapacity(w)) == bytes(C.b2World_GetMaxCapacity(c)))
        #expect(bytes(b2World_GetProfile(w)) == bytes(C.b2World_GetProfile(c)))
        #expect(bytes(b2World_GetBounds(w)) == bytes(C.b2World_GetBounds(c)))
        scene.destroy()
    }

    // MARK: Settings

    @Test()
    func settersAndGettersAreBox2Ds() {
        let scene = Scene()
        let (w, c) = (scene.world, scene.cWorld)

        for flag in [false, true, false] {
            b2World_EnableSleeping(w, flag)
            C.b2World_EnableSleeping(c, flag)
            #expect(b2World_IsSleepingEnabled(w) == C.b2World_IsSleepingEnabled(c))

            b2World_EnableWarmStarting(w, flag)
            C.b2World_EnableWarmStarting(c, flag)
            #expect(b2World_IsWarmStartingEnabled(w) == C.b2World_IsWarmStartingEnabled(c))

            b2World_EnableContinuous(w, flag)
            C.b2World_EnableContinuous(c, flag)
            #expect(b2World_IsContinuousEnabled(w) == C.b2World_IsContinuousEnabled(c))

            b2World_EnableRestitutionPropagation(w, flag)
            C.b2World_EnableRestitutionPropagation(c, flag)
            #expect(b2World_IsRestitutionPropagationEnabled(w) == C.b2World_IsRestitutionPropagationEnabled(c))

            b2World_EnableSSE2Fallback(w, flag)
            C.b2World_EnableSSE2Fallback(c, flag)
        }

        // Values below zero clamp to zero; iterations clamp to B2_MAX_RESTITUTION_ITERATIONS.
        for value: Float in [0, 0.5, 3, 1e30, -0.0] {
            b2World_SetRestitutionThreshold(w, value)
            C.b2World_SetRestitutionThreshold(c, value)
            #expect(same(b2World_GetRestitutionThreshold(w), C.b2World_GetRestitutionThreshold(c)))

            b2World_SetHitEventThreshold(w, value)
            C.b2World_SetHitEventThreshold(c, value)
            #expect(same(b2World_GetHitEventThreshold(w), C.b2World_GetHitEventThreshold(c)))

            b2World_SetContactRecycleDistance(w, value)
            C.b2World_SetContactRecycleDistance(c, value)
            #expect(same(b2World_GetContactRecycleDistance(w), C.b2World_GetContactRecycleDistance(c)))

            b2World_SetContactTuning(w, value, value * 0.5, value * 2)
            C.b2World_SetContactTuning(c, value, value * 0.5, value * 2)
            var tuning: (Float, Float, Float) = (0, 0, 0)
            b2World_GetContactTuning(w, &tuning.0, &tuning.1, &tuning.2)
            let cTuning = C.b2World_GetContactTuning(c)
            #expect(same(tuning.0, cTuning.0) && same(tuning.1, cTuning.1) && same(tuning.2, cTuning.2))
        }

        for iterations: Int32 in [0, 1, 10, 63, 64, 1000] {
            b2World_SetRestitutionIterations(w, iterations)
            C.b2World_SetRestitutionIterations(c, iterations)
            #expect(b2World_GetRestitutionIterations(w) == C.b2World_GetRestitutionIterations(c))
        }

        for speed: Float in [0.25, 4, 400, 1e20] {
            b2World_SetMaxLinearSpeed(w, speed)
            C.b2World_SetMaxLinearSpeed(c, speed)
            #expect(same(b2World_GetMaxLinearSpeed(w), C.b2World_GetMaxLinearSpeed(c)))
        }

        for gravity in [b2Vec2(x: 0, y: -10), b2Vec2(x: 3.5, y: 2), b2Vec2(x: -0.0, y: 0)] {
            b2World_SetGravity(w, gravity)
            C.b2World_SetGravity(c, gravity)
            #expect(bytes(b2World_GetGravity(w)) == bytes(C.b2World_GetGravity(c)))
        }

        for count: Int32 in [4, 1, 0, 64, 2, 2] {
            b2World_SetWorkerCount(w, count)
            C.b2World_SetWorkerCount(c, count)
            #expect(b2World_GetWorkerCount(w) == C.b2World_GetWorkerCount(c))
        }

        scene.destroy()
    }

    @Test()
    func userDataIsKept() {
        let scene = Scene()
        var token = 42
        withUnsafeMutablePointer(to: &token) { token in
            b2World_SetUserData(scene.world, token)
            C.b2World_SetUserData(scene.cWorld, token)
            #expect(b2World_GetUserData(scene.world) == C.b2World_GetUserData(scene.cWorld))
            #expect(b2World_GetUserData(scene.world) == UnsafeMutableRawPointer(token))
        }
        b2World_SetUserData(scene.world, nil)
        C.b2World_SetUserData(scene.cWorld, nil)
        #expect(b2World_GetUserData(scene.world) == C.b2World_GetUserData(scene.cWorld))
        scene.destroy()
    }

    // MARK: State

    @Test()
    func countersBoundsAndEventsAreBox2Ds() {
        var scene = Scene.random(seed: 0x5eed_0001, count: 90)
        let (w, c) = (scene.world, scene.cWorld)

        func check() {
            let counters = b2World_GetCounters(w)
            let cCounters = C.b2World_GetCounters(c)
            #expect(counters.bodyCount == cCounters.bodyCount)
            #expect(counters.shapeCount == cCounters.shapeCount)
            #expect(counters.contactCount == cCounters.contactCount)
            #expect(counters.jointCount == cCounters.jointCount)
            #expect(counters.islandCount == cCounters.islandCount)
            #expect(counters.staticTreeHeight == cCounters.staticTreeHeight)
            #expect(counters.treeHeight == cCounters.treeHeight)
            #expect(counters.taskCount == cCounters.taskCount)
            #expect(bytes(counters.colorCounts) == bytes(cCounters.colorCounts))
            #expect(counters.awakeContactCount == cCounters.awakeContactCount)
            #expect(counters.recycledContactCount == cCounters.recycledContactCount)
            #expect(b2World_GetAwakeBodyCount(w) == C.b2World_GetAwakeBodyCount(c))
            #expect(bytes(b2World_GetBounds(w)) == bytes(C.b2World_GetBounds(c)))
            #expect(bytes(b2World_GetMaxCapacity(w)) == bytes(C.b2World_GetMaxCapacity(c)))

            let body = b2World_GetBodyEvents(w)
            let sensor = b2World_GetSensorEvents(w)
            let contact = b2World_GetContactEvents(w)
            let joint = b2World_GetJointEvents(w)
            let counts = [body.moveCount, sensor.beginCount, sensor.endCount, contact.beginCount, contact.endCount, contact.hitCount, joint.count]
            #expect(counts == C.eventCounts(c))
        }

        check()

        // Destroying some shapes and bodies changes the counts and the trees.
        for i in stride(from: 0, to: scene.shapes.count, by: 7) {
            b2DestroyShape(scene.shapes[i].0, true)
            C.b2DestroyShape(scene.shapes[i].1, true)
        }
        for i in stride(from: 1, to: scene.bodies.count, by: 5) {
            b2DestroyBody(scene.bodies[i].0)
            C.b2DestroyBody(scene.bodies[i].1)
        }
        check()

        b2World_RebuildStaticTree(w)
        C.b2World_RebuildStaticTree(c)
        check()

        scene.bodies.removeAll()
        scene.destroy()
    }

    @Test()
    func emptyWorldHasNoBounds() {
        let scene = Scene()
        #expect(bytes(b2World_GetBounds(scene.world)) == bytes(C.b2World_GetBounds(scene.cWorld)))
        #expect(bytes(b2World_GetProfile(scene.world)) == bytes(C.b2World_GetProfile(scene.cWorld)))
        scene.destroy()
    }

    // MARK: Ids

    @Test()
    func idValidationIsBox2Ds() {
        var scene = Scene.random(seed: 0x1d5, count: 30)
        let world0 = UInt16(scene.world.index1 - 1)

        func check() {
            for (body, cBody) in scene.bodies {
                #expect(bytes(body) == bytes(cBody))
                #expect(b2Body_IsValid(body) == C.b2Body_IsValid(cBody))
            }
            for (shape, cShape) in scene.shapes {
                #expect(bytes(shape) == bytes(cShape))
                #expect(b2Shape_IsValid(shape) == C.b2Shape_IsValid(cShape))
            }
        }

        check()
        for i in stride(from: 0, to: scene.shapes.count, by: 4) {
            b2DestroyShape(scene.shapes[i].0, false)
            C.b2DestroyShape(scene.shapes[i].1, false)
        }
        for i in stride(from: 2, to: scene.bodies.count, by: 3) {
            b2DestroyBody(scene.bodies[i].0)
            C.b2DestroyBody(scene.bodies[i].1)
        }
        check()

        // Recycled slots take a new generation, so the old ids stay invalid.
        let body = scene.body(b2_dynamicBody, b2Vec2(x: 1, y: 2), 0.5)
        scene.circle(body, b2Vec2(), 0.5)
        check()

        // Ids that never named anything.
        let generations: [UInt16] = [0, 1, 2]
        for index1: Int32 in [-1, 0, 1, 2, 5000] {
            for world in [world0, world0 &+ 1, 128, 0xFFFF] {
                for generation in generations {
                    let bodyId = b2BodyId(index1: index1, world0: world, generation: generation)
                    #expect(b2Body_IsValid(bodyId) == C.b2Body_IsValid(bodyId))
                    let shapeId = b2ShapeId(index1: index1, world0: world, generation: generation)
                    #expect(b2Shape_IsValid(shapeId) == C.b2Shape_IsValid(shapeId))
                    let chainId = b2ChainId(index1: index1, world0: world, generation: generation)
                    #expect(b2Chain_IsValid(chainId) == C.b2Chain_IsValid(chainId))
                    let jointId = b2JointId(index1: index1, world0: world, generation: generation)
                    #expect(b2Joint_IsValid(jointId) == C.b2Joint_IsValid(jointId))
                    let contactId = b2ContactId(index1: index1, world0: world, padding: 0, generation: UInt32(generation))
                    #expect(b2Contact_IsValid(contactId) == C.b2Contact_IsValid(contactId))
                }
            }
        }

        scene.destroy()
    }

    // MARK: Queries

    @Test()
    func overlapAABBIsBox2Ds() {
        let scene = Scene.random(seed: 0xaabb)
        var random = Random(seed: 0xaabb_0002)
        for _ in 0 ..< 60 {
            let origin = random.vec2(-25 ... 25)
            let lower = random.vec2(-6 ... 0)
            let aabb = b2AABB(lowerBound: lower, upperBound: b2Add(lower, random.vec2(0 ... 8)))
            for filter in filters {
                let (found, stats) = overlapAABB(scene.world, origin, aabb, filter)
                let (cFound, cStats) = C.b2World_OverlapAABB(scene.cWorld, origin, aabb, filter)
                #expect(sameIds(found, cFound), "origin \(origin), aabb \(aabb)")
                #expect(sameStats(stats, cStats))
            }
        }
        scene.destroy()
    }

    @Test()
    func overlapShapeIsBox2Ds() {
        let scene = Scene.random(seed: 0x0b1a)
        var random = Random(seed: 0x0b1a_0002)
        for _ in 0 ..< 60 {
            let origin = random.vec2(-25 ... 25)
            let count = random.int(1 ... 6)
            let points = (0 ..< count).map { _ in random.vec2(-3 ... 3) }
            let proxy = makeProxy(points, random.int(0 ... 1) == 0 ? 0 : random.float(0.1 ... 1))
            for filter in filters {
                let (found, stats) = overlapShape(scene.world, origin, proxy, filter)
                let (cFound, cStats) = C.b2World_OverlapShape(scene.cWorld, origin, proxy, filter)
                #expect(sameIds(found, cFound), "origin \(origin)")
                #expect(sameStats(stats, cStats))
            }
        }
        scene.destroy()
    }

    @Test()
    func castRayIsBox2Ds() {
        let scene = Scene.random(seed: 0x4a1)
        var random = Random(seed: 0x4a1_0002)
        for _ in 0 ..< 60 {
            let origin = random.vec2(-30 ... 30)
            let translation = random.vec2(-40 ... 40)
            for filter in filters {
                for mode in CastMode.allCases {
                    let (hits, stats) = castRay(scene.world, origin, translation, filter, mode)
                    let (cHits, cStats) = C.b2World_CastRay(scene.cWorld, origin, translation, filter, mode)
                    #expect(sameHits(hits, cHits), "origin \(origin), translation \(translation), \(mode)")
                    #expect(sameStats(stats, cStats))
                }

                let closest = b2World_CastRayClosest(scene.world, origin, translation, filter)
                let cClosest = C.b2World_CastRayClosest(scene.cWorld, origin, translation, filter)
                #expect(bytes(closest) == bytes(cClosest), "origin \(origin), translation \(translation)")
            }
        }
        scene.destroy()
    }

    @Test()
    func castShapeIsBox2Ds() {
        let scene = Scene.random(seed: 0xca57)
        var random = Random(seed: 0xca57_0002)
        for _ in 0 ..< 40 {
            let origin = random.vec2(-25 ... 25)
            let translation = random.vec2(-20 ... 20)
            let count = random.int(1 ... 5)
            let points = (0 ..< count).map { _ in random.vec2(-1 ... 1) }
            let proxy = makeProxy(points, random.int(0 ... 1) == 0 ? 0 : random.float(0.1 ... 0.6))
            for filter in filters {
                for mode in CastMode.allCases {
                    let (hits, stats) = castShape(scene.world, origin, proxy, translation, filter, mode)
                    let (cHits, cStats) = C.b2World_CastShape(scene.cWorld, origin, proxy, translation, filter, mode)
                    #expect(sameHits(hits, cHits), "origin \(origin), translation \(translation), \(mode)")
                    #expect(sameStats(stats, cStats))
                }
            }
        }
        scene.destroy()
    }

    @Test()
    func moverQueriesAreBox2Ds() {
        let scene = Scene.random(seed: 0x307e)
        var random = Random(seed: 0x307e_0002)
        for _ in 0 ..< 60 {
            let origin = random.vec2(-25 ... 25)
            let mover = b2Capsule(center1: random.vec2(-1 ... 1), center2: random.vec2(-1 ... 1), radius: random.float(0.1 ... 0.8))
            let translation = random.vec2(-15 ... 15)
            for filter in filters {
                let fraction = b2World_CastMover(scene.world, origin, mover, translation, filter)
                let cFraction = C.b2World_CastMover(scene.cWorld, origin, mover, translation, filter)
                #expect(same(fraction, cFraction), "origin \(origin), translation \(translation)")

                let planes = collideMover(scene.world, origin, mover, filter)
                let cPlanes = C.b2World_CollideMover(scene.cWorld, origin, mover, filter)
                #expect(planes.count == cPlanes.count)
                for (plane, cPlane) in zip(planes, cPlanes) {
                    #expect(bytes(plane.shapeId) == bytes(cPlane.shapeId))
                    #expect(bytes(plane.result) == bytes(cPlane.result))
                }
            }
        }
        scene.destroy()
    }

    @Test()
    func queriesFarFromTheOriginAreBox2Ds() {
        var scene = Scene()
        let far = b2Vec2(x: 3.0e5, y: -1.5e5)
        for i in 0 ..< 12 {
            let body = scene.body(i % 2 == 0 ? b2_staticBody : b2_dynamicBody, b2Add(far, b2Vec2(x: Float(i) * 1.5, y: Float(i % 3))), Float(i) * 0.3)
            scene.box(body, 0.5, 0.25, b2Vec2(), 0)
        }
        let origin = b2Add(far, b2Vec2(x: -2, y: 0.5))
        let filter = b2DefaultQueryFilter()

        let (hits, stats) = castRay(scene.world, origin, b2Vec2(x: 30, y: 0.25), filter, .all)
        let (cHits, cStats) = C.b2World_CastRay(scene.cWorld, origin, b2Vec2(x: 30, y: 0.25), filter, .all)
        #expect(sameHits(hits, cHits))
        #expect(sameStats(stats, cStats))

        let aabb = b2AABB(lowerBound: b2Vec2(x: -1, y: -1), upperBound: b2Vec2(x: 10, y: 3))
        let (found, _) = overlapAABB(scene.world, origin, aabb, filter)
        let (cFound, _) = C.b2World_OverlapAABB(scene.cWorld, origin, aabb, filter)
        #expect(sameIds(found, cFound))

        scene.destroy()
    }

    // MARK: Explosions

    @Test()
    func explosionsAreBox2Ds() {
        let scene = Scene.random(seed: 0xb00f, count: 90)
        var random = Random(seed: 0xb00f_0002)
        for _ in 0 ..< 8 {
            var def = b2DefaultExplosionDef()
            def.position = random.vec2(-20 ... 20)
            def.radius = random.float(0 ... 8)
            def.falloff = random.int(0 ... 2) == 0 ? 0 : random.float(0.5 ... 4)
            def.impulsePerLength = random.float(-5 ... 20)
            def.maskBits = [UInt64.max, 1, 2 | 4][random.int(0 ... 2)]

            b2World_Explode(scene.world, def)
            C.b2World_Explode(scene.cWorld, def)

            for (body, cBody) in scene.bodies {
                #expect(bytes(b2Body_GetLinearVelocity(body)) == bytes(C.b2Body_GetLinearVelocity(cBody)))
                #expect(same(b2Body_GetAngularVelocity(body), C.b2Body_GetAngularVelocity(cBody)))
            }
            #expect(b2World_GetAwakeBodyCount(scene.world) == C.b2World_GetAwakeBodyCount(scene.cWorld))
        }
        scene.destroy()
    }

    // MARK: Static tree

    @Test()
    func rebuildingTheStaticTreeKeepsQueriesBox2Ds() {
        let scene = Scene.random(seed: 0x7ee, count: 90)
        b2World_RebuildStaticTree(scene.world)
        C.b2World_RebuildStaticTree(scene.cWorld)
        #expect(b2World_GetCounters(scene.world).staticTreeHeight == C.b2World_GetCounters(scene.cWorld).staticTreeHeight)

        var random = Random(seed: 0x7ee_0002)
        for _ in 0 ..< 30 {
            let origin = random.vec2(-25 ... 25)
            let aabb = b2AABB(lowerBound: b2Vec2(x: -4, y: -4), upperBound: b2Vec2(x: 4, y: 4))
            let (found, stats) = overlapAABB(scene.world, origin, aabb, b2DefaultQueryFilter())
            let (cFound, cStats) = C.b2World_OverlapAABB(scene.cWorld, origin, aabb, b2DefaultQueryFilter())
            #expect(sameIds(found, cFound))
            #expect(sameStats(stats, cStats))
        }
        scene.destroy()
    }
}
}
