//
//  Oracle+Shape.swift
//  Physics2DTests
//
//  Box2D's shape.c API, and the world and body calls its tests need, over
//  Physics2D's types: each takes and returns Physics2D's values, passed to
//  Box2D as its C types of the same layout.
//

import CBox2D
import Physics2D

extension C {

    // MARK: World and body

    static func b2Body_GetMassData(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2MassData {
        reinterpret(CBox2D.b2Body_GetMassData(reinterpret(bodyId)))
    }

    // MARK: Shapes

    static func b2CreateCircleShape(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ circle: Physics2D.b2Circle) -> Physics2D.b2ShapeId {
        withPointer(def, CBox2D.b2ShapeDef.self) { d in
            withPointer(circle, CBox2D.b2Circle.self) { reinterpret(CBox2D.b2CreateCircleShape(reinterpret(bodyId), d, $0)) }
        }
    }

    static func b2CreateCapsuleShape(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ capsule: Physics2D.b2Capsule) -> Physics2D.b2ShapeId {
        withPointer(def, CBox2D.b2ShapeDef.self) { d in
            withPointer(capsule, CBox2D.b2Capsule.self) { reinterpret(CBox2D.b2CreateCapsuleShape(reinterpret(bodyId), d, $0)) }
        }
    }

    static func b2CreatePolygonShape(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ polygon: Physics2D.b2Polygon) -> Physics2D.b2ShapeId {
        withPointer(def, CBox2D.b2ShapeDef.self) { d in
            withPointer(polygon, CBox2D.b2Polygon.self) { reinterpret(CBox2D.b2CreatePolygonShape(reinterpret(bodyId), d, $0)) }
        }
    }

    static func b2CreateSegmentShape(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ segment: Physics2D.b2Segment) -> Physics2D.b2ShapeId {
        withPointer(def, CBox2D.b2ShapeDef.self) { d in
            withPointer(segment, CBox2D.b2Segment.self) { reinterpret(CBox2D.b2CreateSegmentShape(reinterpret(bodyId), d, $0)) }
        }
    }

    static func b2CreateChainSegmentShape(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ chainSegment: Physics2D.b2ChainSegment) -> Physics2D.b2ShapeId {
        withPointer(def, CBox2D.b2ShapeDef.self) { d in
            withPointer(chainSegment, CBox2D.b2ChainSegment.self) { reinterpret(CBox2D.b2CreateChainSegmentShape(reinterpret(bodyId), d, $0)) }
        }
    }

    static func b2DestroyShape(_ shapeId: Physics2D.b2ShapeId, _ updateBodyMass: Bool) {
        CBox2D.b2DestroyShape(reinterpret(shapeId), updateBodyMass)
    }

    static func b2Shape_IsValid(_ shapeId: Physics2D.b2ShapeId) -> Bool {
        CBox2D.b2Shape_IsValid(reinterpret(shapeId))
    }

    static func b2Shape_GetType(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2ShapeType {
        reinterpret(CBox2D.b2Shape_GetType(reinterpret(shapeId)))
    }

    static func b2Shape_GetBody(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2BodyId {
        reinterpret(CBox2D.b2Shape_GetBody(reinterpret(shapeId)))
    }

    static func b2Shape_IsSensor(_ shapeId: Physics2D.b2ShapeId) -> Bool {
        CBox2D.b2Shape_IsSensor(reinterpret(shapeId))
    }

    static func b2Shape_SetUserData(_ shapeId: Physics2D.b2ShapeId, _ userData: UnsafeMutableRawPointer?) {
        CBox2D.b2Shape_SetUserData(reinterpret(shapeId), userData)
    }

    static func b2Shape_GetUserData(_ shapeId: Physics2D.b2ShapeId) -> UnsafeMutableRawPointer? {
        CBox2D.b2Shape_GetUserData(reinterpret(shapeId))
    }

    static func b2Shape_SetDensity(_ shapeId: Physics2D.b2ShapeId, _ density: Float, _ updateBodyMass: Bool) {
        CBox2D.b2Shape_SetDensity(reinterpret(shapeId), density, updateBodyMass)
    }

    static func b2Shape_GetDensity(_ shapeId: Physics2D.b2ShapeId) -> Float {
        CBox2D.b2Shape_GetDensity(reinterpret(shapeId))
    }

    static func b2Shape_SetFriction(_ shapeId: Physics2D.b2ShapeId, _ friction: Float) {
        CBox2D.b2Shape_SetFriction(reinterpret(shapeId), friction)
    }

    static func b2Shape_GetFriction(_ shapeId: Physics2D.b2ShapeId) -> Float {
        CBox2D.b2Shape_GetFriction(reinterpret(shapeId))
    }

    static func b2Shape_SetRestitution(_ shapeId: Physics2D.b2ShapeId, _ restitution: Float) {
        CBox2D.b2Shape_SetRestitution(reinterpret(shapeId), restitution)
    }

    static func b2Shape_GetRestitution(_ shapeId: Physics2D.b2ShapeId) -> Float {
        CBox2D.b2Shape_GetRestitution(reinterpret(shapeId))
    }

    static func b2Shape_SetUserMaterial(_ shapeId: Physics2D.b2ShapeId, _ material: UInt64) {
        CBox2D.b2Shape_SetUserMaterial(reinterpret(shapeId), material)
    }

    static func b2Shape_GetUserMaterial(_ shapeId: Physics2D.b2ShapeId) -> UInt64 {
        CBox2D.b2Shape_GetUserMaterial(reinterpret(shapeId))
    }

    static func b2Shape_SetSurfaceMaterial(_ shapeId: Physics2D.b2ShapeId, _ material: Physics2D.b2SurfaceMaterial) {
        withPointer(material, CBox2D.b2SurfaceMaterial.self) { CBox2D.b2Shape_SetSurfaceMaterial(reinterpret(shapeId), $0) }
    }

    static func b2Shape_GetSurfaceMaterial(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2SurfaceMaterial {
        reinterpret(CBox2D.b2Shape_GetSurfaceMaterial(reinterpret(shapeId)))
    }

    static func b2Shape_SetFilter(_ shapeId: Physics2D.b2ShapeId, _ filter: Physics2D.b2Filter) {
        CBox2D.b2Shape_SetFilter(reinterpret(shapeId), reinterpret(filter))
    }

    static func b2Shape_GetFilter(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2Filter {
        reinterpret(CBox2D.b2Shape_GetFilter(reinterpret(shapeId)))
    }

    static func b2Shape_EnableSensorEvents(_ shapeId: Physics2D.b2ShapeId, _ flag: Bool) {
        CBox2D.b2Shape_EnableSensorEvents(reinterpret(shapeId), flag)
    }

    static func b2Shape_AreSensorEventsEnabled(_ shapeId: Physics2D.b2ShapeId) -> Bool {
        CBox2D.b2Shape_AreSensorEventsEnabled(reinterpret(shapeId))
    }

    static func b2Shape_EnableContactEvents(_ shapeId: Physics2D.b2ShapeId, _ flag: Bool) {
        CBox2D.b2Shape_EnableContactEvents(reinterpret(shapeId), flag)
    }

    static func b2Shape_AreContactEventsEnabled(_ shapeId: Physics2D.b2ShapeId) -> Bool {
        CBox2D.b2Shape_AreContactEventsEnabled(reinterpret(shapeId))
    }

    static func b2Shape_EnablePreSolveEvents(_ shapeId: Physics2D.b2ShapeId, _ flag: Bool) {
        CBox2D.b2Shape_EnablePreSolveEvents(reinterpret(shapeId), flag)
    }

    static func b2Shape_ArePreSolveEventsEnabled(_ shapeId: Physics2D.b2ShapeId) -> Bool {
        CBox2D.b2Shape_ArePreSolveEventsEnabled(reinterpret(shapeId))
    }

    static func b2Shape_EnableHitEvents(_ shapeId: Physics2D.b2ShapeId, _ flag: Bool) {
        CBox2D.b2Shape_EnableHitEvents(reinterpret(shapeId), flag)
    }

    static func b2Shape_AreHitEventsEnabled(_ shapeId: Physics2D.b2ShapeId) -> Bool {
        CBox2D.b2Shape_AreHitEventsEnabled(reinterpret(shapeId))
    }

    static func b2Shape_TestPoint(_ shapeId: Physics2D.b2ShapeId, _ point: Physics2D.b2Pos) -> Bool {
        CBox2D.b2Shape_TestPoint(reinterpret(shapeId), reinterpret(point))
    }

    static func b2Shape_CastRay(_ shapeId: Physics2D.b2ShapeId, _ origin: Physics2D.b2Pos, _ translation: Physics2D.b2Vec2) -> Physics2D.b2WorldCastOutput {
        reinterpret(CBox2D.b2Shape_CastRay(reinterpret(shapeId), reinterpret(origin), reinterpret(translation)))
    }

    static func b2Shape_GetCircle(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2Circle {
        reinterpret(CBox2D.b2Shape_GetCircle(reinterpret(shapeId)))
    }

    static func b2Shape_GetSegment(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2Segment {
        reinterpret(CBox2D.b2Shape_GetSegment(reinterpret(shapeId)))
    }

    static func b2Shape_GetChainSegment(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2ChainSegment {
        reinterpret(CBox2D.b2Shape_GetChainSegment(reinterpret(shapeId)))
    }

    static func b2Shape_GetCapsule(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2Capsule {
        reinterpret(CBox2D.b2Shape_GetCapsule(reinterpret(shapeId)))
    }

    static func b2Shape_GetPolygon(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2Polygon {
        reinterpret(CBox2D.b2Shape_GetPolygon(reinterpret(shapeId)))
    }

    static func b2Shape_SetCircle(_ shapeId: Physics2D.b2ShapeId, _ circle: Physics2D.b2Circle) {
        withPointer(circle, CBox2D.b2Circle.self) { CBox2D.b2Shape_SetCircle(reinterpret(shapeId), $0) }
    }

    static func b2Shape_SetCapsule(_ shapeId: Physics2D.b2ShapeId, _ capsule: Physics2D.b2Capsule) {
        withPointer(capsule, CBox2D.b2Capsule.self) { CBox2D.b2Shape_SetCapsule(reinterpret(shapeId), $0) }
    }

    static func b2Shape_SetSegment(_ shapeId: Physics2D.b2ShapeId, _ segment: Physics2D.b2Segment) {
        withPointer(segment, CBox2D.b2Segment.self) { CBox2D.b2Shape_SetSegment(reinterpret(shapeId), $0) }
    }

    static func b2Shape_SetPolygon(_ shapeId: Physics2D.b2ShapeId, _ polygon: Physics2D.b2Polygon) {
        withPointer(polygon, CBox2D.b2Polygon.self) { CBox2D.b2Shape_SetPolygon(reinterpret(shapeId), $0) }
    }

    static func b2Shape_SetChainSegment(_ shapeId: Physics2D.b2ShapeId, _ chainSegment: Physics2D.b2ChainSegment) {
        withPointer(chainSegment, CBox2D.b2ChainSegment.self) { CBox2D.b2Shape_SetChainSegment(reinterpret(shapeId), $0) }
    }

    static func b2Shape_GetParentChain(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2ChainId {
        reinterpret(CBox2D.b2Shape_GetParentChain(reinterpret(shapeId)))
    }

    static func b2Shape_GetContactCapacity(_ shapeId: Physics2D.b2ShapeId) -> Int32 {
        CBox2D.b2Shape_GetContactCapacity(reinterpret(shapeId))
    }

    static func b2Shape_GetSensorCapacity(_ shapeId: Physics2D.b2ShapeId) -> Int32 {
        CBox2D.b2Shape_GetSensorCapacity(reinterpret(shapeId))
    }

    static func b2Shape_GetBounds(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2AABB {
        reinterpret(CBox2D.b2Shape_GetBounds(reinterpret(shapeId)))
    }

    static func b2Shape_ComputeMassData(_ shapeId: Physics2D.b2ShapeId) -> Physics2D.b2MassData {
        reinterpret(CBox2D.b2Shape_ComputeMassData(reinterpret(shapeId)))
    }

    static func b2Shape_GetClosestPoint(_ shapeId: Physics2D.b2ShapeId, _ target: Physics2D.b2Pos) -> Physics2D.b2Pos {
        reinterpret(CBox2D.b2Shape_GetClosestPoint(reinterpret(shapeId), reinterpret(target)))
    }

    // MARK: Chains

    static func b2CreateChain(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ChainDef) -> Physics2D.b2ChainId {
        withPointer(def, CBox2D.b2ChainDef.self) { reinterpret(CBox2D.b2CreateChain(reinterpret(bodyId), $0)) }
    }

    static func b2DestroyChain(_ chainId: Physics2D.b2ChainId) {
        CBox2D.b2DestroyChain(reinterpret(chainId))
    }

    static func b2Chain_IsValid(_ chainId: Physics2D.b2ChainId) -> Bool {
        CBox2D.b2Chain_IsValid(reinterpret(chainId))
    }

    static func b2Chain_GetSegmentCount(_ chainId: Physics2D.b2ChainId) -> Int32 {
        CBox2D.b2Chain_GetSegmentCount(reinterpret(chainId))
    }

    static func b2Chain_GetSegments(_ chainId: Physics2D.b2ChainId, _ capacity: Int32) -> [Physics2D.b2ShapeId] {
        var ids = [CBox2D.b2ShapeId](repeating: CBox2D.b2ShapeId(), count: Int(capacity))
        let count = CBox2D.b2Chain_GetSegments(reinterpret(chainId), &ids, capacity)
        return ids.prefix(Int(count)).map { reinterpret($0) }
    }

    static func b2Chain_SetSurfaceMaterial(_ chainId: Physics2D.b2ChainId, _ material: Physics2D.b2SurfaceMaterial, _ segmentIndex: Int32) {
        withPointer(material, CBox2D.b2SurfaceMaterial.self) { CBox2D.b2Chain_SetSurfaceMaterial(reinterpret(chainId), $0, segmentIndex) }
    }

    static func b2Chain_SetAllSurfaceMaterials(_ chainId: Physics2D.b2ChainId, _ material: Physics2D.b2SurfaceMaterial) {
        withPointer(material, CBox2D.b2SurfaceMaterial.self) { CBox2D.b2Chain_SetAllSurfaceMaterials(reinterpret(chainId), $0) }
    }

    static func b2Chain_GetSurfaceMaterial(_ chainId: Physics2D.b2ChainId, _ segmentIndex: Int32) -> Physics2D.b2SurfaceMaterial {
        reinterpret(CBox2D.b2Chain_GetSurfaceMaterial(reinterpret(chainId), segmentIndex))
    }
}
