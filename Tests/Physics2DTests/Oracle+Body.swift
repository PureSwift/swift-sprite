//
//  Oracle+Body.swift
//  Physics2DTests
//
//  Box2D's body API (body.c), and the world, shape and joint calls the
//  body tests need, as one protocol over Physics2D's types. `BodyTests`
//  runs each scenario through `Ours` (Physics2D) and `Theirs` (Box2D's C
//  library) and compares what the two record, bit for bit.
//

import CBox2D
import Physics2D

/// The body API, and what a body test needs around it.
protocol BodyAPI {
    // World
    static func createWorld(gravity: Physics2D.b2Vec2) -> Physics2D.b2WorldId
    static func destroyWorld(_ worldId: Physics2D.b2WorldId)
    static func counters(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2Counters
    static func awakeBodyCount(_ worldId: Physics2D.b2WorldId) -> Int32

    // Shapes and joints
    static func createPolygon(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ polygon: Physics2D.b2Polygon) -> Physics2D.b2ShapeId
    static func createCircle(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ circle: Physics2D.b2Circle) -> Physics2D.b2ShapeId
    static func destroyShape(_ shapeId: Physics2D.b2ShapeId, _ updateBodyMass: Bool)
    static func createDistanceJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2DistanceJointDef) -> Physics2D.b2JointId
    static func destroyJoint(_ jointId: Physics2D.b2JointId)

    // Bodies
    static func createBody(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2BodyDef) -> Physics2D.b2BodyId
    static func destroyBody(_ bodyId: Physics2D.b2BodyId)
    static func isValid(_ bodyId: Physics2D.b2BodyId) -> Bool
    static func getType(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2BodyType
    static func setType(_ bodyId: Physics2D.b2BodyId, _ type: Physics2D.b2BodyType)
    static func setName(_ bodyId: Physics2D.b2BodyId, _ name: String?)
    static func getName(_ bodyId: Physics2D.b2BodyId) -> [UInt8]
    static func setUserData(_ bodyId: Physics2D.b2BodyId, _ userData: UnsafeMutableRawPointer?)
    static func getUserData(_ bodyId: Physics2D.b2BodyId) -> UnsafeMutableRawPointer?
    static func getPosition(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2
    static func getRotation(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Rot
    static func getTransform(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2WorldTransform
    static func setTransform(_ bodyId: Physics2D.b2BodyId, _ position: Physics2D.b2Vec2, _ rotation: Physics2D.b2Rot)
    static func getLocalPoint(_ bodyId: Physics2D.b2BodyId, _ worldPoint: Physics2D.b2Vec2) -> Physics2D.b2Vec2
    static func getWorldPoint(_ bodyId: Physics2D.b2BodyId, _ localPoint: Physics2D.b2Vec2) -> Physics2D.b2Vec2
    static func getLocalVector(_ bodyId: Physics2D.b2BodyId, _ worldVector: Physics2D.b2Vec2) -> Physics2D.b2Vec2
    static func getWorldVector(_ bodyId: Physics2D.b2BodyId, _ localVector: Physics2D.b2Vec2) -> Physics2D.b2Vec2
    static func getLinearVelocity(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2
    static func getAngularVelocity(_ bodyId: Physics2D.b2BodyId) -> Float
    static func setLinearVelocity(_ bodyId: Physics2D.b2BodyId, _ v: Physics2D.b2Vec2)
    static func setAngularVelocity(_ bodyId: Physics2D.b2BodyId, _ w: Float)
    static func setTargetTransform(_ bodyId: Physics2D.b2BodyId, _ target: Physics2D.b2WorldTransform, _ timeStep: Float, _ wake: Bool)
    static func getLocalPointVelocity(_ bodyId: Physics2D.b2BodyId, _ localPoint: Physics2D.b2Vec2) -> Physics2D.b2Vec2
    static func getWorldPointVelocity(_ bodyId: Physics2D.b2BodyId, _ worldPoint: Physics2D.b2Vec2) -> Physics2D.b2Vec2
    static func applyForce(_ bodyId: Physics2D.b2BodyId, _ force: Physics2D.b2Vec2, _ point: Physics2D.b2Vec2, _ wake: Bool)
    static func applyForceToCenter(_ bodyId: Physics2D.b2BodyId, _ force: Physics2D.b2Vec2, _ wake: Bool)
    static func applyTorque(_ bodyId: Physics2D.b2BodyId, _ torque: Float, _ wake: Bool)
    static func clearForces(_ bodyId: Physics2D.b2BodyId)
    static func applyLinearImpulse(_ bodyId: Physics2D.b2BodyId, _ impulse: Physics2D.b2Vec2, _ point: Physics2D.b2Vec2, _ wake: Bool)
    static func applyLinearImpulseToCenter(_ bodyId: Physics2D.b2BodyId, _ impulse: Physics2D.b2Vec2, _ wake: Bool)
    static func applyAngularImpulse(_ bodyId: Physics2D.b2BodyId, _ impulse: Float, _ wake: Bool)
    static func getMass(_ bodyId: Physics2D.b2BodyId) -> Float
    static func getRotationalInertia(_ bodyId: Physics2D.b2BodyId) -> Float
    static func getLocalCenter(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2
    static func getWorldCenter(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2
    static func setMassData(_ bodyId: Physics2D.b2BodyId, _ massData: Physics2D.b2MassData)
    static func getMassData(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2MassData
    static func updateMassFromShapes(_ bodyId: Physics2D.b2BodyId)
    static func setLinearDamping(_ bodyId: Physics2D.b2BodyId, _ value: Float)
    static func getLinearDamping(_ bodyId: Physics2D.b2BodyId) -> Float
    static func setAngularDamping(_ bodyId: Physics2D.b2BodyId, _ value: Float)
    static func getAngularDamping(_ bodyId: Physics2D.b2BodyId) -> Float
    static func setGravityScale(_ bodyId: Physics2D.b2BodyId, _ value: Float)
    static func getGravityScale(_ bodyId: Physics2D.b2BodyId) -> Float
    static func isAwake(_ bodyId: Physics2D.b2BodyId) -> Bool
    static func setAwake(_ bodyId: Physics2D.b2BodyId, _ awake: Bool)
    static func wakeTouching(_ bodyId: Physics2D.b2BodyId)
    static func isEnabled(_ bodyId: Physics2D.b2BodyId) -> Bool
    static func isSleepingEnabled(_ bodyId: Physics2D.b2BodyId) -> Bool
    static func setSleepThreshold(_ bodyId: Physics2D.b2BodyId, _ value: Float)
    static func getSleepThreshold(_ bodyId: Physics2D.b2BodyId) -> Float
    static func setSafetyFactor(_ bodyId: Physics2D.b2BodyId, _ value: Float)
    static func getSafetyFactor(_ bodyId: Physics2D.b2BodyId) -> Float
    static func enableSleeping(_ bodyId: Physics2D.b2BodyId, _ flag: Bool)
    static func disable(_ bodyId: Physics2D.b2BodyId)
    static func enable(_ bodyId: Physics2D.b2BodyId)
    static func setMotionLocks(_ bodyId: Physics2D.b2BodyId, _ locks: Physics2D.b2MotionLocks)
    static func getMotionLocks(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2MotionLocks
    static func setBullet(_ bodyId: Physics2D.b2BodyId, _ flag: Bool)
    static func isBullet(_ bodyId: Physics2D.b2BodyId) -> Bool
    static func enableContactRecycling(_ bodyId: Physics2D.b2BodyId, _ flag: Bool)
    static func isContactRecyclingEnabled(_ bodyId: Physics2D.b2BodyId) -> Bool
    static func enableContactEvents(_ bodyId: Physics2D.b2BodyId, _ flag: Bool)
    static func enableHitEvents(_ bodyId: Physics2D.b2BodyId, _ flag: Bool)
    static func getWorld(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2WorldId
    static func getShapeCount(_ bodyId: Physics2D.b2BodyId) -> Int32
    static func getShapes(_ bodyId: Physics2D.b2BodyId, _ capacity: Int32) -> [Physics2D.b2ShapeId]
    static func getJointCount(_ bodyId: Physics2D.b2BodyId) -> Int32
    static func getJoints(_ bodyId: Physics2D.b2BodyId, _ capacity: Int32) -> [Physics2D.b2JointId]
    static func getContactCapacity(_ bodyId: Physics2D.b2BodyId) -> Int32
    static func getContactData(_ bodyId: Physics2D.b2BodyId, _ capacity: Int32) -> [Physics2D.b2ContactData]
    static func computeBounds(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2AABB
    static func getMinExtent(_ bodyId: Physics2D.b2BodyId) -> Float
    static func getMaxExtent(_ bodyId: Physics2D.b2BodyId) -> Float
    static func getMaxExtentFromOrigin(_ bodyId: Physics2D.b2BodyId) -> Float
}

/// Box2D's C library.
enum Theirs: BodyAPI {

    private static func id(_ bodyId: Physics2D.b2BodyId) -> CBox2D.b2BodyId {
        reinterpret(bodyId)
    }

    // MARK: World

    static func createWorld(gravity: Physics2D.b2Vec2) -> Physics2D.b2WorldId {
        var def = CBox2D.b2DefaultWorldDef()
        def.gravity = reinterpret(gravity)
        return reinterpret(CBox2D.b2CreateWorld(&def))
    }

    static func destroyWorld(_ worldId: Physics2D.b2WorldId) {
        CBox2D.b2DestroyWorld(reinterpret(worldId))
    }

    static func counters(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2Counters {
        reinterpret(CBox2D.b2World_GetCounters(reinterpret(worldId)))
    }

    static func awakeBodyCount(_ worldId: Physics2D.b2WorldId) -> Int32 {
        CBox2D.b2World_GetAwakeBodyCount(reinterpret(worldId))
    }

    // MARK: Shapes and joints

    static func createPolygon(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ polygon: Physics2D.b2Polygon) -> Physics2D.b2ShapeId {
        var cDef: CBox2D.b2ShapeDef = reinterpret(def)
        var cPolygon: CBox2D.b2Polygon = reinterpret(polygon)
        return reinterpret(CBox2D.b2CreatePolygonShape(id(bodyId), &cDef, &cPolygon))
    }

    static func createCircle(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ circle: Physics2D.b2Circle) -> Physics2D.b2ShapeId {
        var cDef: CBox2D.b2ShapeDef = reinterpret(def)
        var cCircle: CBox2D.b2Circle = reinterpret(circle)
        return reinterpret(CBox2D.b2CreateCircleShape(id(bodyId), &cDef, &cCircle))
    }

    static func destroyShape(_ shapeId: Physics2D.b2ShapeId, _ updateBodyMass: Bool) {
        CBox2D.b2DestroyShape(reinterpret(shapeId), updateBodyMass)
    }

    static func createDistanceJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2DistanceJointDef) -> Physics2D.b2JointId {
        var cDef: CBox2D.b2DistanceJointDef = reinterpret(def)
        return reinterpret(CBox2D.b2CreateDistanceJoint(reinterpret(worldId), &cDef))
    }

    static func destroyJoint(_ jointId: Physics2D.b2JointId) {
        CBox2D.b2DestroyJoint(reinterpret(jointId))
    }

    // MARK: Bodies

    static func createBody(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2BodyDef) -> Physics2D.b2BodyId {
        var cDef: CBox2D.b2BodyDef = reinterpret(def)
        return reinterpret(CBox2D.b2CreateBody(reinterpret(worldId), &cDef))
    }

    static func destroyBody(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2DestroyBody(id(bodyId)) }
    static func isValid(_ bodyId: Physics2D.b2BodyId) -> Bool { CBox2D.b2Body_IsValid(id(bodyId)) }
    static func getType(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2BodyType { reinterpret(CBox2D.b2Body_GetType(id(bodyId))) }
    static func setType(_ bodyId: Physics2D.b2BodyId, _ type: Physics2D.b2BodyType) { CBox2D.b2Body_SetType(id(bodyId), reinterpret(type)) }

    static func setName(_ bodyId: Physics2D.b2BodyId, _ name: String?) {
        if let name {
            name.withCString { CBox2D.b2Body_SetName(id(bodyId), $0) }
        } else {
            CBox2D.b2Body_SetName(id(bodyId), nil)
        }
    }

    static func getName(_ bodyId: Physics2D.b2BodyId) -> [UInt8] {
        let name = CBox2D.b2Body_GetName(id(bodyId))!
        return UnsafeRawBufferPointer(start: name, count: Int(Physics2D.B2_NAME_LENGTH) + 1).map { $0 }
    }

    static func setUserData(_ bodyId: Physics2D.b2BodyId, _ userData: UnsafeMutableRawPointer?) { CBox2D.b2Body_SetUserData(id(bodyId), userData) }
    static func getUserData(_ bodyId: Physics2D.b2BodyId) -> UnsafeMutableRawPointer? { CBox2D.b2Body_GetUserData(id(bodyId)) }
    static func getPosition(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2 { reinterpret(CBox2D.b2Body_GetPosition(id(bodyId))) }
    static func getRotation(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Rot { reinterpret(CBox2D.b2Body_GetRotation(id(bodyId))) }
    static func getTransform(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2WorldTransform { reinterpret(CBox2D.b2Body_GetTransform(id(bodyId))) }

    static func setTransform(_ bodyId: Physics2D.b2BodyId, _ position: Physics2D.b2Vec2, _ rotation: Physics2D.b2Rot) {
        CBox2D.b2Body_SetTransform(id(bodyId), reinterpret(position), reinterpret(rotation))
    }

    static func getLocalPoint(_ bodyId: Physics2D.b2BodyId, _ worldPoint: Physics2D.b2Vec2) -> Physics2D.b2Vec2 {
        reinterpret(CBox2D.b2Body_GetLocalPoint(id(bodyId), reinterpret(worldPoint)))
    }

    static func getWorldPoint(_ bodyId: Physics2D.b2BodyId, _ localPoint: Physics2D.b2Vec2) -> Physics2D.b2Vec2 {
        reinterpret(CBox2D.b2Body_GetWorldPoint(id(bodyId), reinterpret(localPoint)))
    }

    static func getLocalVector(_ bodyId: Physics2D.b2BodyId, _ worldVector: Physics2D.b2Vec2) -> Physics2D.b2Vec2 {
        reinterpret(CBox2D.b2Body_GetLocalVector(id(bodyId), reinterpret(worldVector)))
    }

    static func getWorldVector(_ bodyId: Physics2D.b2BodyId, _ localVector: Physics2D.b2Vec2) -> Physics2D.b2Vec2 {
        reinterpret(CBox2D.b2Body_GetWorldVector(id(bodyId), reinterpret(localVector)))
    }

    static func getLinearVelocity(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2 { reinterpret(CBox2D.b2Body_GetLinearVelocity(id(bodyId))) }
    static func getAngularVelocity(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetAngularVelocity(id(bodyId)) }
    static func setLinearVelocity(_ bodyId: Physics2D.b2BodyId, _ v: Physics2D.b2Vec2) { CBox2D.b2Body_SetLinearVelocity(id(bodyId), reinterpret(v)) }
    static func setAngularVelocity(_ bodyId: Physics2D.b2BodyId, _ w: Float) { CBox2D.b2Body_SetAngularVelocity(id(bodyId), w) }

    static func setTargetTransform(_ bodyId: Physics2D.b2BodyId, _ target: Physics2D.b2WorldTransform, _ timeStep: Float, _ wake: Bool) {
        CBox2D.b2Body_SetTargetTransform(id(bodyId), reinterpret(target), timeStep, wake)
    }

    static func getLocalPointVelocity(_ bodyId: Physics2D.b2BodyId, _ localPoint: Physics2D.b2Vec2) -> Physics2D.b2Vec2 {
        reinterpret(CBox2D.b2Body_GetLocalPointVelocity(id(bodyId), reinterpret(localPoint)))
    }

    static func getWorldPointVelocity(_ bodyId: Physics2D.b2BodyId, _ worldPoint: Physics2D.b2Vec2) -> Physics2D.b2Vec2 {
        reinterpret(CBox2D.b2Body_GetWorldPointVelocity(id(bodyId), reinterpret(worldPoint)))
    }

    static func applyForce(_ bodyId: Physics2D.b2BodyId, _ force: Physics2D.b2Vec2, _ point: Physics2D.b2Vec2, _ wake: Bool) {
        CBox2D.b2Body_ApplyForce(id(bodyId), reinterpret(force), reinterpret(point), wake)
    }

    static func applyForceToCenter(_ bodyId: Physics2D.b2BodyId, _ force: Physics2D.b2Vec2, _ wake: Bool) {
        CBox2D.b2Body_ApplyForceToCenter(id(bodyId), reinterpret(force), wake)
    }

    static func applyTorque(_ bodyId: Physics2D.b2BodyId, _ torque: Float, _ wake: Bool) { CBox2D.b2Body_ApplyTorque(id(bodyId), torque, wake) }
    static func clearForces(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2Body_ClearForces(id(bodyId)) }

    static func applyLinearImpulse(_ bodyId: Physics2D.b2BodyId, _ impulse: Physics2D.b2Vec2, _ point: Physics2D.b2Vec2, _ wake: Bool) {
        CBox2D.b2Body_ApplyLinearImpulse(id(bodyId), reinterpret(impulse), reinterpret(point), wake)
    }

    static func applyLinearImpulseToCenter(_ bodyId: Physics2D.b2BodyId, _ impulse: Physics2D.b2Vec2, _ wake: Bool) {
        CBox2D.b2Body_ApplyLinearImpulseToCenter(id(bodyId), reinterpret(impulse), wake)
    }

    static func applyAngularImpulse(_ bodyId: Physics2D.b2BodyId, _ impulse: Float, _ wake: Bool) {
        CBox2D.b2Body_ApplyAngularImpulse(id(bodyId), impulse, wake)
    }

    static func getMass(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetMass(id(bodyId)) }
    static func getRotationalInertia(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetRotationalInertia(id(bodyId)) }
    static func getLocalCenter(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2 { reinterpret(CBox2D.b2Body_GetLocalCenter(id(bodyId))) }
    static func getWorldCenter(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2 { reinterpret(CBox2D.b2Body_GetWorldCenter(id(bodyId))) }
    static func setMassData(_ bodyId: Physics2D.b2BodyId, _ massData: Physics2D.b2MassData) { CBox2D.b2Body_SetMassData(id(bodyId), reinterpret(massData)) }
    static func getMassData(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2MassData { reinterpret(CBox2D.b2Body_GetMassData(id(bodyId))) }
    static func updateMassFromShapes(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2Body_UpdateMassFromShapes(id(bodyId)) }
    static func setLinearDamping(_ bodyId: Physics2D.b2BodyId, _ value: Float) { CBox2D.b2Body_SetLinearDamping(id(bodyId), value) }
    static func getLinearDamping(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetLinearDamping(id(bodyId)) }
    static func setAngularDamping(_ bodyId: Physics2D.b2BodyId, _ value: Float) { CBox2D.b2Body_SetAngularDamping(id(bodyId), value) }
    static func getAngularDamping(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetAngularDamping(id(bodyId)) }
    static func setGravityScale(_ bodyId: Physics2D.b2BodyId, _ value: Float) { CBox2D.b2Body_SetGravityScale(id(bodyId), value) }
    static func getGravityScale(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetGravityScale(id(bodyId)) }
    static func isAwake(_ bodyId: Physics2D.b2BodyId) -> Bool { CBox2D.b2Body_IsAwake(id(bodyId)) }
    static func setAwake(_ bodyId: Physics2D.b2BodyId, _ awake: Bool) { CBox2D.b2Body_SetAwake(id(bodyId), awake) }
    static func wakeTouching(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2Body_WakeTouching(id(bodyId)) }
    static func isEnabled(_ bodyId: Physics2D.b2BodyId) -> Bool { CBox2D.b2Body_IsEnabled(id(bodyId)) }
    static func isSleepingEnabled(_ bodyId: Physics2D.b2BodyId) -> Bool { CBox2D.b2Body_IsSleepingEnabled(id(bodyId)) }
    static func setSleepThreshold(_ bodyId: Physics2D.b2BodyId, _ value: Float) { CBox2D.b2Body_SetSleepThreshold(id(bodyId), value) }
    static func getSleepThreshold(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetSleepThreshold(id(bodyId)) }
    static func setSafetyFactor(_ bodyId: Physics2D.b2BodyId, _ value: Float) { CBox2D.b2Body_SetSafetyFactor(id(bodyId), value) }
    static func getSafetyFactor(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetSafetyFactor(id(bodyId)) }
    static func enableSleeping(_ bodyId: Physics2D.b2BodyId, _ flag: Bool) { CBox2D.b2Body_EnableSleeping(id(bodyId), flag) }
    static func disable(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2Body_Disable(id(bodyId)) }
    static func enable(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2Body_Enable(id(bodyId)) }
    static func setMotionLocks(_ bodyId: Physics2D.b2BodyId, _ locks: Physics2D.b2MotionLocks) { CBox2D.b2Body_SetMotionLocks(id(bodyId), reinterpret(locks)) }
    static func getMotionLocks(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2MotionLocks { reinterpret(CBox2D.b2Body_GetMotionLocks(id(bodyId))) }
    static func setBullet(_ bodyId: Physics2D.b2BodyId, _ flag: Bool) { CBox2D.b2Body_SetBullet(id(bodyId), flag) }
    static func isBullet(_ bodyId: Physics2D.b2BodyId) -> Bool { CBox2D.b2Body_IsBullet(id(bodyId)) }
    static func enableContactRecycling(_ bodyId: Physics2D.b2BodyId, _ flag: Bool) { CBox2D.b2Body_EnableContactRecycling(id(bodyId), flag) }
    static func isContactRecyclingEnabled(_ bodyId: Physics2D.b2BodyId) -> Bool { CBox2D.b2Body_IsContactRecyclingEnabled(id(bodyId)) }
    static func enableContactEvents(_ bodyId: Physics2D.b2BodyId, _ flag: Bool) { CBox2D.b2Body_EnableContactEvents(id(bodyId), flag) }
    static func enableHitEvents(_ bodyId: Physics2D.b2BodyId, _ flag: Bool) { CBox2D.b2Body_EnableHitEvents(id(bodyId), flag) }
    static func getWorld(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2WorldId { reinterpret(CBox2D.b2Body_GetWorld(id(bodyId))) }
    static func getShapeCount(_ bodyId: Physics2D.b2BodyId) -> Int32 { CBox2D.b2Body_GetShapeCount(id(bodyId)) }

    static func getShapes(_ bodyId: Physics2D.b2BodyId, _ capacity: Int32) -> [Physics2D.b2ShapeId] {
        var shapes = [CBox2D.b2ShapeId](repeating: CBox2D.b2ShapeId(), count: max(Int(capacity), 1))
        let count = CBox2D.b2Body_GetShapes(id(bodyId), &shapes, capacity)
        return shapes[0 ..< Int(count)].map { reinterpret($0) }
    }

    static func getJointCount(_ bodyId: Physics2D.b2BodyId) -> Int32 { CBox2D.b2Body_GetJointCount(id(bodyId)) }

    static func getJoints(_ bodyId: Physics2D.b2BodyId, _ capacity: Int32) -> [Physics2D.b2JointId] {
        var joints = [CBox2D.b2JointId](repeating: CBox2D.b2JointId(), count: max(Int(capacity), 1))
        let count = CBox2D.b2Body_GetJoints(id(bodyId), &joints, capacity)
        return joints[0 ..< Int(count)].map { reinterpret($0) }
    }

    static func getContactCapacity(_ bodyId: Physics2D.b2BodyId) -> Int32 { CBox2D.b2Body_GetContactCapacity(id(bodyId)) }

    static func getContactData(_ bodyId: Physics2D.b2BodyId, _ capacity: Int32) -> [Physics2D.b2ContactData] {
        var data = [CBox2D.b2ContactData](repeating: CBox2D.b2ContactData(), count: max(Int(capacity), 1))
        let count = CBox2D.b2Body_GetContactData(id(bodyId), &data, capacity)
        return data[0 ..< Int(count)].map { reinterpret($0) }
    }

    static func computeBounds(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2AABB { reinterpret(CBox2D.b2Body_ComputeBounds(id(bodyId))) }
    static func getMinExtent(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetMinExtent(id(bodyId)) }
    static func getMaxExtent(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetMaxExtent(id(bodyId)) }
    static func getMaxExtentFromOrigin(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetMaxExtentFromOrigin(id(bodyId)) }
}
