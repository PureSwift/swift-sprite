//
//  Oracle+WorldAPI.swift
//  Physics2DTests
//
//  Box2D's world API (physics_world.c), and the body and shape functions
//  that build a world to query, over Physics2D's types. A query's results
//  are gathered in the order Box2D's callback sees them.
//

import CBox2D
import Physics2D

/// A shape found by a cast: what the cast callback received.
struct CastHit {
    var shapeId: Physics2D.b2ShapeId
    var point: Physics2D.b2Pos
    var normal: Physics2D.b2Vec2
    var fraction: Float
}

/// A plane found by `b2World_CollideMover`.
struct PlaneHit {
    var shapeId: Physics2D.b2ShapeId
    var result: Physics2D.b2PlaneResult
}

/// What a cast callback returns: -1 to skip every shape, 0 to stop at the
/// first, the fraction to clip to the closest, 1 to gather every shape.
enum CastMode: CaseIterable {
    case skip, stop, clip, all

    func reply(_ fraction: Float) -> Float {
        switch self {
        case .skip: -1.0
        case .stop: 0.0
        case .clip: fraction
        case .all: 1.0
        }
    }
}

/// The context a test's cast callback gathers into.
struct CastGather {
    var mode: CastMode
    var hits: [CastHit] = []
}

extension C {

    // MARK: Worlds

    static func b2CreateWorld(_ def: Physics2D.b2WorldDef) -> Physics2D.b2WorldId {
        withPointer(def, CBox2D.b2WorldDef.self) { reinterpret(CBox2D.b2CreateWorld($0)) }
    }

    static func b2DestroyWorld(_ worldId: Physics2D.b2WorldId) {
        CBox2D.b2DestroyWorld(reinterpret(worldId))
    }

    static func b2World_IsValid(_ id: Physics2D.b2WorldId) -> Bool {
        CBox2D.b2World_IsValid(reinterpret(id))
    }

    static func b2Body_IsValid(_ id: Physics2D.b2BodyId) -> Bool {
        CBox2D.b2Body_IsValid(reinterpret(id))
    }

    static func b2Joint_IsValid(_ id: Physics2D.b2JointId) -> Bool {
        CBox2D.b2Joint_IsValid(reinterpret(id))
    }

    static func b2Contact_IsValid(_ id: Physics2D.b2ContactId) -> Bool {
        CBox2D.b2Contact_IsValid(reinterpret(id))
    }

    // MARK: Bodies and shapes

    static func b2CreateBody(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2BodyDef) -> Physics2D.b2BodyId {
        withPointer(def, CBox2D.b2BodyDef.self) { reinterpret(CBox2D.b2CreateBody(reinterpret(worldId), $0)) }
    }

    static func b2DestroyBody(_ bodyId: Physics2D.b2BodyId) {
        CBox2D.b2DestroyBody(reinterpret(bodyId))
    }

    static func b2Body_GetLinearVelocity(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2 {
        reinterpret(CBox2D.b2Body_GetLinearVelocity(reinterpret(bodyId)))
    }

    static func b2Body_GetAngularVelocity(_ bodyId: Physics2D.b2BodyId) -> Float {
        CBox2D.b2Body_GetAngularVelocity(reinterpret(bodyId))
    }

    // MARK: Settings

    static func b2World_EnableSleeping(_ worldId: Physics2D.b2WorldId, _ flag: Bool) {
        CBox2D.b2World_EnableSleeping(reinterpret(worldId), flag)
    }

    static func b2World_IsSleepingEnabled(_ worldId: Physics2D.b2WorldId) -> Bool {
        CBox2D.b2World_IsSleepingEnabled(reinterpret(worldId))
    }

    static func b2World_EnableWarmStarting(_ worldId: Physics2D.b2WorldId, _ flag: Bool) {
        CBox2D.b2World_EnableWarmStarting(reinterpret(worldId), flag)
    }

    static func b2World_IsWarmStartingEnabled(_ worldId: Physics2D.b2WorldId) -> Bool {
        CBox2D.b2World_IsWarmStartingEnabled(reinterpret(worldId))
    }

    static func b2World_EnableContinuous(_ worldId: Physics2D.b2WorldId, _ flag: Bool) {
        CBox2D.b2World_EnableContinuous(reinterpret(worldId), flag)
    }

    static func b2World_IsContinuousEnabled(_ worldId: Physics2D.b2WorldId) -> Bool {
        CBox2D.b2World_IsContinuousEnabled(reinterpret(worldId))
    }

    static func b2World_EnableRestitutionPropagation(_ worldId: Physics2D.b2WorldId, _ flag: Bool) {
        CBox2D.b2World_EnableRestitutionPropagation(reinterpret(worldId), flag)
    }

    static func b2World_IsRestitutionPropagationEnabled(_ worldId: Physics2D.b2WorldId) -> Bool {
        CBox2D.b2World_IsRestitutionPropagationEnabled(reinterpret(worldId))
    }

    static func b2World_EnableSSE2Fallback(_ worldId: Physics2D.b2WorldId, _ flag: Bool) {
        CBox2D.b2World_EnableSSE2Fallback(reinterpret(worldId), flag)
    }

    static func b2World_SetRestitutionThreshold(_ worldId: Physics2D.b2WorldId, _ value: Float) {
        CBox2D.b2World_SetRestitutionThreshold(reinterpret(worldId), value)
    }

    static func b2World_GetRestitutionThreshold(_ worldId: Physics2D.b2WorldId) -> Float {
        CBox2D.b2World_GetRestitutionThreshold(reinterpret(worldId))
    }

    static func b2World_SetRestitutionIterations(_ worldId: Physics2D.b2WorldId, _ iterations: Int32) {
        CBox2D.b2World_SetRestitutionIterations(reinterpret(worldId), iterations)
    }

    static func b2World_GetRestitutionIterations(_ worldId: Physics2D.b2WorldId) -> Int32 {
        CBox2D.b2World_GetRestitutionIterations(reinterpret(worldId))
    }

    static func b2World_SetHitEventThreshold(_ worldId: Physics2D.b2WorldId, _ value: Float) {
        CBox2D.b2World_SetHitEventThreshold(reinterpret(worldId), value)
    }

    static func b2World_GetHitEventThreshold(_ worldId: Physics2D.b2WorldId) -> Float {
        CBox2D.b2World_GetHitEventThreshold(reinterpret(worldId))
    }

    static func b2World_SetContactTuning(_ worldId: Physics2D.b2WorldId, _ hertz: Float, _ dampingRatio: Float, _ pushSpeed: Float) {
        CBox2D.b2World_SetContactTuning(reinterpret(worldId), hertz, dampingRatio, pushSpeed)
    }

    static func b2World_GetContactTuning(_ worldId: Physics2D.b2WorldId) -> (Float, Float, Float) {
        var hertz: Float = 0
        var dampingRatio: Float = 0
        var pushSpeed: Float = 0
        CBox2D.b2World_GetContactTuning(reinterpret(worldId), &hertz, &dampingRatio, &pushSpeed)
        return (hertz, dampingRatio, pushSpeed)
    }

    static func b2World_SetContactRecycleDistance(_ worldId: Physics2D.b2WorldId, _ value: Float) {
        CBox2D.b2World_SetContactRecycleDistance(reinterpret(worldId), value)
    }

    static func b2World_GetContactRecycleDistance(_ worldId: Physics2D.b2WorldId) -> Float {
        CBox2D.b2World_GetContactRecycleDistance(reinterpret(worldId))
    }

    static func b2World_SetMaxLinearSpeed(_ worldId: Physics2D.b2WorldId, _ value: Float) {
        CBox2D.b2World_SetMaxLinearSpeed(reinterpret(worldId), value)
    }

    static func b2World_GetMaxLinearSpeed(_ worldId: Physics2D.b2WorldId) -> Float {
        CBox2D.b2World_GetMaxLinearSpeed(reinterpret(worldId))
    }

    static func b2World_SetGravity(_ worldId: Physics2D.b2WorldId, _ gravity: Physics2D.b2Vec2) {
        CBox2D.b2World_SetGravity(reinterpret(worldId), reinterpret(gravity))
    }

    static func b2World_GetGravity(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2Vec2 {
        reinterpret(CBox2D.b2World_GetGravity(reinterpret(worldId)))
    }

    static func b2World_SetUserData(_ worldId: Physics2D.b2WorldId, _ userData: UnsafeMutableRawPointer?) {
        CBox2D.b2World_SetUserData(reinterpret(worldId), userData)
    }

    static func b2World_GetUserData(_ worldId: Physics2D.b2WorldId) -> UnsafeMutableRawPointer? {
        CBox2D.b2World_GetUserData(reinterpret(worldId))
    }

    static func b2World_SetWorkerCount(_ worldId: Physics2D.b2WorldId, _ count: Int32) {
        CBox2D.b2World_SetWorkerCount(reinterpret(worldId), count)
    }

    static func b2World_GetWorkerCount(_ worldId: Physics2D.b2WorldId) -> Int32 {
        CBox2D.b2World_GetWorkerCount(reinterpret(worldId))
    }

    // MARK: State

    static func b2World_GetAwakeBodyCount(_ worldId: Physics2D.b2WorldId) -> Int32 {
        CBox2D.b2World_GetAwakeBodyCount(reinterpret(worldId))
    }

    static func b2World_GetCounters(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2Counters {
        reinterpret(CBox2D.b2World_GetCounters(reinterpret(worldId)))
    }

    static func b2World_GetMaxCapacity(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2Capacity {
        reinterpret(CBox2D.b2World_GetMaxCapacity(reinterpret(worldId)))
    }

    static func b2World_GetProfile(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2Profile {
        reinterpret(CBox2D.b2World_GetProfile(reinterpret(worldId)))
    }

    static func b2World_GetBounds(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2AABB {
        reinterpret(CBox2D.b2World_GetBounds(reinterpret(worldId)))
    }

    /// The event counts: body moves, sensor begin and end, contact begin, end and hit, joints.
    static func eventCounts(_ worldId: Physics2D.b2WorldId) -> [Int32] {
        let id: CBox2D.b2WorldId = reinterpret(worldId)
        let body = CBox2D.b2World_GetBodyEvents(id)
        let sensor = CBox2D.b2World_GetSensorEvents(id)
        let contact = CBox2D.b2World_GetContactEvents(id)
        let joint = CBox2D.b2World_GetJointEvents(id)
        return [body.moveCount, sensor.beginCount, sensor.endCount, contact.beginCount, contact.endCount, contact.hitCount, joint.count]
    }

    // MARK: Queries

    static func b2World_OverlapAABB(
        _ worldId: Physics2D.b2WorldId, _ origin: Physics2D.b2Pos, _ aabb: Physics2D.b2AABB, _ filter: Physics2D.b2QueryFilter
    ) -> ([Physics2D.b2ShapeId], Physics2D.b2TreeStats) {
        var found: [Physics2D.b2ShapeId] = []
        let stats = withUnsafeMutablePointer(to: &found) { found in
            CBox2D.b2World_OverlapAABB(
                reinterpret(worldId), reinterpret(origin), reinterpret(aabb), reinterpret(filter),
                { shapeId, context in
                    context!.assumingMemoryBound(to: [Physics2D.b2ShapeId].self).pointee.append(reinterpret(shapeId))
                    return true
                }, found
            )
        }
        return (found, reinterpret(stats))
    }

    static func b2World_OverlapShape(
        _ worldId: Physics2D.b2WorldId, _ origin: Physics2D.b2Pos, _ proxy: Physics2D.b2ShapeProxy, _ filter: Physics2D.b2QueryFilter
    ) -> ([Physics2D.b2ShapeId], Physics2D.b2TreeStats) {
        var found: [Physics2D.b2ShapeId] = []
        let stats = withUnsafeMutablePointer(to: &found) { found in
            withPointer(proxy, CBox2D.b2ShapeProxy.self) { proxy in
                CBox2D.b2World_OverlapShape(
                    reinterpret(worldId), reinterpret(origin), proxy, reinterpret(filter),
                    { shapeId, context in
                        context!.assumingMemoryBound(to: [Physics2D.b2ShapeId].self).pointee.append(reinterpret(shapeId))
                        return true
                    }, found
                )
            }
        }
        return (found, reinterpret(stats))
    }

    static func b2World_CastRay(
        _ worldId: Physics2D.b2WorldId, _ origin: Physics2D.b2Pos, _ translation: Physics2D.b2Vec2,
        _ filter: Physics2D.b2QueryFilter, _ mode: CastMode
    ) -> ([CastHit], Physics2D.b2TreeStats) {
        var gather = CastGather(mode: mode)
        let stats = withUnsafeMutablePointer(to: &gather) { gather in
            CBox2D.b2World_CastRay(
                reinterpret(worldId), reinterpret(origin), reinterpret(translation), reinterpret(filter),
                { shapeId, point, normal, fraction, context in
                    let gather = context!.assumingMemoryBound(to: CastGather.self)
                    gather.pointee.hits.append(CastHit(shapeId: reinterpret(shapeId), point: reinterpret(point), normal: reinterpret(normal), fraction: fraction))
                    return gather.pointee.mode.reply(fraction)
                }, gather
            )
        }
        return (gather.hits, reinterpret(stats))
    }

    static func b2World_CastRayClosest(
        _ worldId: Physics2D.b2WorldId, _ origin: Physics2D.b2Pos, _ translation: Physics2D.b2Vec2, _ filter: Physics2D.b2QueryFilter
    ) -> Physics2D.b2RayResult {
        reinterpret(CBox2D.b2World_CastRayClosest(reinterpret(worldId), reinterpret(origin), reinterpret(translation), reinterpret(filter)))
    }

    static func b2World_CastShape(
        _ worldId: Physics2D.b2WorldId, _ origin: Physics2D.b2Pos, _ proxy: Physics2D.b2ShapeProxy, _ translation: Physics2D.b2Vec2,
        _ filter: Physics2D.b2QueryFilter, _ mode: CastMode
    ) -> ([CastHit], Physics2D.b2TreeStats) {
        var gather = CastGather(mode: mode)
        let stats = withUnsafeMutablePointer(to: &gather) { gather in
            withPointer(proxy, CBox2D.b2ShapeProxy.self) { proxy in
                CBox2D.b2World_CastShape(
                    reinterpret(worldId), reinterpret(origin), proxy, reinterpret(translation), reinterpret(filter),
                    { shapeId, point, normal, fraction, context in
                        let gather = context!.assumingMemoryBound(to: CastGather.self)
                        gather.pointee.hits.append(CastHit(shapeId: reinterpret(shapeId), point: reinterpret(point), normal: reinterpret(normal), fraction: fraction))
                        return gather.pointee.mode.reply(fraction)
                    }, gather
                )
            }
        }
        return (gather.hits, reinterpret(stats))
    }

    static func b2World_CastMover(
        _ worldId: Physics2D.b2WorldId, _ origin: Physics2D.b2Pos, _ mover: Physics2D.b2Capsule, _ translation: Physics2D.b2Vec2,
        _ filter: Physics2D.b2QueryFilter
    ) -> Float {
        withPointer(mover, CBox2D.b2Capsule.self) {
            CBox2D.b2World_CastMover(reinterpret(worldId), reinterpret(origin), $0, reinterpret(translation), reinterpret(filter))
        }
    }

    static func b2World_CollideMover(
        _ worldId: Physics2D.b2WorldId, _ origin: Physics2D.b2Pos, _ mover: Physics2D.b2Capsule, _ filter: Physics2D.b2QueryFilter
    ) -> [PlaneHit] {
        var found: [PlaneHit] = []
        withUnsafeMutablePointer(to: &found) { found in
            withPointer(mover, CBox2D.b2Capsule.self) { mover in
                CBox2D.b2World_CollideMover(
                    reinterpret(worldId), reinterpret(origin), mover, reinterpret(filter),
                    { shapeId, plane, context in
                        context!.assumingMemoryBound(to: [PlaneHit].self).pointee.append(
                            PlaneHit(shapeId: reinterpret(shapeId), result: reinterpret(plane!.pointee))
                        )
                        return true
                    }, found
                )
            }
        }
        return found
    }

    static func b2World_Explode(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2ExplosionDef) {
        withPointer(def, CBox2D.b2ExplosionDef.self) { CBox2D.b2World_Explode(reinterpret(worldId), $0) }
    }

    static func b2World_RebuildStaticTree(_ worldId: Physics2D.b2WorldId) {
        CBox2D.b2World_RebuildStaticTree(reinterpret(worldId))
    }
}
