//
//  BodyTests.swift
//  Physics2DTests
//
//  body.c against Box2D's C library: each scenario runs through `Ours`
//  and `Theirs` (Oracle+Body.swift), records what the public API reports
//  after each operation, and the two records must be the same bits.
//
//  These need the merged world: world, shape, joint, island and solver
//  set functions are other agents' ports.
//

import Testing
import Physics2D

/// Physics2D.
enum Ours: BodyAPI {
    static func createWorld(gravity: b2Vec2) -> b2WorldId {
        var def = b2DefaultWorldDef()
        def.gravity = gravity
        return b2CreateWorld(def)
    }

    static func destroyWorld(_ worldId: b2WorldId) { b2DestroyWorld(worldId) }
    static func counters(_ worldId: b2WorldId) -> b2Counters { b2World_GetCounters(worldId) }
    static func awakeBodyCount(_ worldId: b2WorldId) -> Int32 { b2World_GetAwakeBodyCount(worldId) }
    static func createPolygon(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ polygon: b2Polygon) -> b2ShapeId { b2CreatePolygonShape(bodyId, def, polygon) }
    static func createCircle(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ circle: b2Circle) -> b2ShapeId { b2CreateCircleShape(bodyId, def, circle) }
    static func destroyShape(_ shapeId: b2ShapeId, _ updateBodyMass: Bool) { b2DestroyShape(shapeId, updateBodyMass) }
    static func createDistanceJoint(_ worldId: b2WorldId, _ def: b2DistanceJointDef) -> b2JointId { b2CreateDistanceJoint(worldId, def) }
    static func destroyJoint(_ jointId: b2JointId) { b2DestroyJoint(jointId) }
    static func createBody(_ worldId: b2WorldId, _ def: b2BodyDef) -> b2BodyId { b2CreateBody(worldId, def) }
    static func destroyBody(_ bodyId: b2BodyId) { b2DestroyBody(bodyId) }
    static func isValid(_ bodyId: b2BodyId) -> Bool { b2Body_IsValid(bodyId) }
    static func getType(_ bodyId: b2BodyId) -> b2BodyType { b2Body_GetType(bodyId) }
    static func setType(_ bodyId: b2BodyId, _ type: b2BodyType) { b2Body_SetType(bodyId, type) }

    static func setName(_ bodyId: b2BodyId, _ name: String?) {
        if let name {
            name.withCString { b2Body_SetName(bodyId, $0) }
        } else {
            b2Body_SetName(bodyId, nil)
        }
    }

    static func getName(_ bodyId: b2BodyId) -> [UInt8] {
        UnsafeRawBufferPointer(start: b2Body_GetName(bodyId), count: Int(B2_NAME_LENGTH) + 1).map { $0 }
    }

    static func setUserData(_ bodyId: b2BodyId, _ userData: UnsafeMutableRawPointer?) { b2Body_SetUserData(bodyId, userData) }
    static func getUserData(_ bodyId: b2BodyId) -> UnsafeMutableRawPointer? { b2Body_GetUserData(bodyId) }
    static func getPosition(_ bodyId: b2BodyId) -> b2Vec2 { b2Body_GetPosition(bodyId) }
    static func getRotation(_ bodyId: b2BodyId) -> b2Rot { b2Body_GetRotation(bodyId) }
    static func getTransform(_ bodyId: b2BodyId) -> b2WorldTransform { b2Body_GetTransform(bodyId) }
    static func setTransform(_ bodyId: b2BodyId, _ position: b2Vec2, _ rotation: b2Rot) { b2Body_SetTransform(bodyId, position, rotation) }
    static func getLocalPoint(_ bodyId: b2BodyId, _ worldPoint: b2Vec2) -> b2Vec2 { b2Body_GetLocalPoint(bodyId, worldPoint) }
    static func getWorldPoint(_ bodyId: b2BodyId, _ localPoint: b2Vec2) -> b2Vec2 { b2Body_GetWorldPoint(bodyId, localPoint) }
    static func getLocalVector(_ bodyId: b2BodyId, _ worldVector: b2Vec2) -> b2Vec2 { b2Body_GetLocalVector(bodyId, worldVector) }
    static func getWorldVector(_ bodyId: b2BodyId, _ localVector: b2Vec2) -> b2Vec2 { b2Body_GetWorldVector(bodyId, localVector) }
    static func getLinearVelocity(_ bodyId: b2BodyId) -> b2Vec2 { b2Body_GetLinearVelocity(bodyId) }
    static func getAngularVelocity(_ bodyId: b2BodyId) -> Float { b2Body_GetAngularVelocity(bodyId) }
    static func setLinearVelocity(_ bodyId: b2BodyId, _ v: b2Vec2) { b2Body_SetLinearVelocity(bodyId, v) }
    static func setAngularVelocity(_ bodyId: b2BodyId, _ w: Float) { b2Body_SetAngularVelocity(bodyId, w) }

    static func setTargetTransform(_ bodyId: b2BodyId, _ target: b2WorldTransform, _ timeStep: Float, _ wake: Bool) {
        b2Body_SetTargetTransform(bodyId, target, timeStep, wake)
    }

    static func getLocalPointVelocity(_ bodyId: b2BodyId, _ localPoint: b2Vec2) -> b2Vec2 { b2Body_GetLocalPointVelocity(bodyId, localPoint) }
    static func getWorldPointVelocity(_ bodyId: b2BodyId, _ worldPoint: b2Vec2) -> b2Vec2 { b2Body_GetWorldPointVelocity(bodyId, worldPoint) }
    static func applyForce(_ bodyId: b2BodyId, _ force: b2Vec2, _ point: b2Vec2, _ wake: Bool) { b2Body_ApplyForce(bodyId, force, point, wake) }
    static func applyForceToCenter(_ bodyId: b2BodyId, _ force: b2Vec2, _ wake: Bool) { b2Body_ApplyForceToCenter(bodyId, force, wake) }
    static func applyTorque(_ bodyId: b2BodyId, _ torque: Float, _ wake: Bool) { b2Body_ApplyTorque(bodyId, torque, wake) }
    static func clearForces(_ bodyId: b2BodyId) { b2Body_ClearForces(bodyId) }

    static func applyLinearImpulse(_ bodyId: b2BodyId, _ impulse: b2Vec2, _ point: b2Vec2, _ wake: Bool) {
        b2Body_ApplyLinearImpulse(bodyId, impulse, point, wake)
    }

    static func applyLinearImpulseToCenter(_ bodyId: b2BodyId, _ impulse: b2Vec2, _ wake: Bool) { b2Body_ApplyLinearImpulseToCenter(bodyId, impulse, wake) }
    static func applyAngularImpulse(_ bodyId: b2BodyId, _ impulse: Float, _ wake: Bool) { b2Body_ApplyAngularImpulse(bodyId, impulse, wake) }
    static func getMass(_ bodyId: b2BodyId) -> Float { b2Body_GetMass(bodyId) }
    static func getRotationalInertia(_ bodyId: b2BodyId) -> Float { b2Body_GetRotationalInertia(bodyId) }
    static func getLocalCenter(_ bodyId: b2BodyId) -> b2Vec2 { b2Body_GetLocalCenter(bodyId) }
    static func getWorldCenter(_ bodyId: b2BodyId) -> b2Vec2 { b2Body_GetWorldCenter(bodyId) }
    static func setMassData(_ bodyId: b2BodyId, _ massData: b2MassData) { b2Body_SetMassData(bodyId, massData) }
    static func getMassData(_ bodyId: b2BodyId) -> b2MassData { b2Body_GetMassData(bodyId) }
    static func updateMassFromShapes(_ bodyId: b2BodyId) { b2Body_UpdateMassFromShapes(bodyId) }
    static func setLinearDamping(_ bodyId: b2BodyId, _ value: Float) { b2Body_SetLinearDamping(bodyId, value) }
    static func getLinearDamping(_ bodyId: b2BodyId) -> Float { b2Body_GetLinearDamping(bodyId) }
    static func setAngularDamping(_ bodyId: b2BodyId, _ value: Float) { b2Body_SetAngularDamping(bodyId, value) }
    static func getAngularDamping(_ bodyId: b2BodyId) -> Float { b2Body_GetAngularDamping(bodyId) }
    static func setGravityScale(_ bodyId: b2BodyId, _ value: Float) { b2Body_SetGravityScale(bodyId, value) }
    static func getGravityScale(_ bodyId: b2BodyId) -> Float { b2Body_GetGravityScale(bodyId) }
    static func isAwake(_ bodyId: b2BodyId) -> Bool { b2Body_IsAwake(bodyId) }
    static func setAwake(_ bodyId: b2BodyId, _ awake: Bool) { b2Body_SetAwake(bodyId, awake) }
    static func wakeTouching(_ bodyId: b2BodyId) { b2Body_WakeTouching(bodyId) }
    static func isEnabled(_ bodyId: b2BodyId) -> Bool { b2Body_IsEnabled(bodyId) }
    static func isSleepingEnabled(_ bodyId: b2BodyId) -> Bool { b2Body_IsSleepingEnabled(bodyId) }
    static func setSleepThreshold(_ bodyId: b2BodyId, _ value: Float) { b2Body_SetSleepThreshold(bodyId, value) }
    static func getSleepThreshold(_ bodyId: b2BodyId) -> Float { b2Body_GetSleepThreshold(bodyId) }
    static func setSafetyFactor(_ bodyId: b2BodyId, _ value: Float) { b2Body_SetSafetyFactor(bodyId, value) }
    static func getSafetyFactor(_ bodyId: b2BodyId) -> Float { b2Body_GetSafetyFactor(bodyId) }
    static func enableSleeping(_ bodyId: b2BodyId, _ flag: Bool) { b2Body_EnableSleeping(bodyId, flag) }
    static func disable(_ bodyId: b2BodyId) { b2Body_Disable(bodyId) }
    static func enable(_ bodyId: b2BodyId) { b2Body_Enable(bodyId) }
    static func setMotionLocks(_ bodyId: b2BodyId, _ locks: b2MotionLocks) { b2Body_SetMotionLocks(bodyId, locks) }
    static func getMotionLocks(_ bodyId: b2BodyId) -> b2MotionLocks { b2Body_GetMotionLocks(bodyId) }
    static func setBullet(_ bodyId: b2BodyId, _ flag: Bool) { b2Body_SetBullet(bodyId, flag) }
    static func isBullet(_ bodyId: b2BodyId) -> Bool { b2Body_IsBullet(bodyId) }
    static func enableContactRecycling(_ bodyId: b2BodyId, _ flag: Bool) { b2Body_EnableContactRecycling(bodyId, flag) }
    static func isContactRecyclingEnabled(_ bodyId: b2BodyId) -> Bool { b2Body_IsContactRecyclingEnabled(bodyId) }
    static func enableContactEvents(_ bodyId: b2BodyId, _ flag: Bool) { b2Body_EnableContactEvents(bodyId, flag) }
    static func enableHitEvents(_ bodyId: b2BodyId, _ flag: Bool) { b2Body_EnableHitEvents(bodyId, flag) }
    static func getWorld(_ bodyId: b2BodyId) -> b2WorldId { b2Body_GetWorld(bodyId) }
    static func getShapeCount(_ bodyId: b2BodyId) -> Int32 { b2Body_GetShapeCount(bodyId) }

    static func getShapes(_ bodyId: b2BodyId, _ capacity: Int32) -> [b2ShapeId] {
        var shapes = [b2ShapeId](repeating: b2ShapeId(), count: max(Int(capacity), 1))
        let count = shapes.withUnsafeMutableBufferPointer { b2Body_GetShapes(bodyId, $0.baseAddress!, capacity) }
        return Array(shapes[0 ..< Int(count)])
    }

    static func getJointCount(_ bodyId: b2BodyId) -> Int32 { b2Body_GetJointCount(bodyId) }

    static func getJoints(_ bodyId: b2BodyId, _ capacity: Int32) -> [b2JointId] {
        var joints = [b2JointId](repeating: b2JointId(), count: max(Int(capacity), 1))
        let count = joints.withUnsafeMutableBufferPointer { b2Body_GetJoints(bodyId, $0.baseAddress!, capacity) }
        return Array(joints[0 ..< Int(count)])
    }

    static func getContactCapacity(_ bodyId: b2BodyId) -> Int32 { b2Body_GetContactCapacity(bodyId) }

    static func getContactData(_ bodyId: b2BodyId, _ capacity: Int32) -> [b2ContactData] {
        var data = [b2ContactData](repeating: b2ContactData(), count: max(Int(capacity), 1))
        let count = data.withUnsafeMutableBufferPointer { b2Body_GetContactData(bodyId, $0.baseAddress!, capacity) }
        return Array(data[0 ..< Int(count)])
    }

    static func computeBounds(_ bodyId: b2BodyId) -> b2AABB { b2Body_ComputeBounds(bodyId) }
    static func getMinExtent(_ bodyId: b2BodyId) -> Float { b2Body_GetMinExtent(bodyId) }
    static func getMaxExtent(_ bodyId: b2BodyId) -> Float { b2Body_GetMaxExtent(bodyId) }
    static func getMaxExtentFromOrigin(_ bodyId: b2BodyId) -> Float { b2Body_GetMaxExtentFromOrigin(bodyId) }
}

// MARK: Recording

/// What a scenario saw, in order: a label and the bytes of a value.
final class Record {
    var entries: [(String, [UInt8])] = []

    /// The world the scenario runs in. Ids are recorded without their world
    /// index, which depends on what other tests have created, but checked
    /// to name this world.
    var worldId = b2WorldId()

    func add<T>(_ label: String, _ value: T) {
        entries.append((label, bytes(value)))
    }

    /// Bytes recorded as they are, such as a name.
    func add(_ label: String, _ value: [UInt8]) {
        entries.append((label, value))
    }

    func add(_ label: String, _ id: b2BodyId) {
        #expect(id.index1 == 0 || id.world0 == worldId.index1 - 1, "\(label): world \(id.world0)")
        entries.append((label, bytes(id.index1) + bytes(id.generation)))
    }

    func add(_ label: String, _ id: b2ShapeId) {
        #expect(id.index1 == 0 || id.world0 == worldId.index1 - 1, "\(label): world \(id.world0)")
        entries.append((label, bytes(id.index1) + bytes(id.generation)))
    }

    func add(_ label: String, _ id: b2JointId) {
        #expect(id.index1 == 0 || id.world0 == worldId.index1 - 1, "\(label): world \(id.world0)")
        entries.append((label, bytes(id.index1) + bytes(id.generation)))
    }

    func add(_ label: String, _ id: b2WorldId) {
        entries.append((label, bytes(id.index1 == worldId.index1) + bytes(id.generation == worldId.generation)))
    }

    func add(_ label: String, _ counters: b2Counters) {
        add(label + ".bodyCount", counters.bodyCount)
        add(label + ".shapeCount", counters.shapeCount)
        add(label + ".contactCount", counters.contactCount)
        add(label + ".jointCount", counters.jointCount)
        add(label + ".islandCount", counters.islandCount)
    }
}

/// Runs a scenario through both libraries and expects the same record.
func expectSameAsBox2D(_ ours: Record, _ theirs: Record, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(ours.entries.count == theirs.entries.count, "\(ours.entries.count) entries, Box2D's \(theirs.entries.count)", sourceLocation: sourceLocation)
    var differences: [String] = []
    for (a, b) in zip(ours.entries, theirs.entries) {
        if a.0 != b.0 {
            differences.append("order: \(a.0) vs \(b.0)")
            break
        }
        if a.1 != b.1 {
            differences.append("\(a.0): \(a.1) vs Box2D's \(b.1)")
        }
    }
    #expect(differences.isEmpty, "\(differences.count) differ: \(differences.prefix(12).joined(separator: "; "))", sourceLocation: sourceLocation)
}

/// Every getter of a body.
func recordBody<API: BodyAPI>(_ api: API.Type, _ r: Record, _ label: String, _ bodyId: b2BodyId, probe: b2Vec2 = b2Vec2(x: 0.75, y: -1.25)) {
    let l = label + "."
    r.add(l + "isValid", api.isValid(bodyId))
    guard api.isValid(bodyId) else { return }
    r.add(l + "type", api.getType(bodyId))
    r.add(l + "name", api.getName(bodyId))
    r.add(l + "position", api.getPosition(bodyId))
    r.add(l + "rotation", api.getRotation(bodyId))
    r.add(l + "transform", api.getTransform(bodyId))
    r.add(l + "localPoint", api.getLocalPoint(bodyId, probe))
    r.add(l + "worldPoint", api.getWorldPoint(bodyId, probe))
    r.add(l + "localVector", api.getLocalVector(bodyId, probe))
    r.add(l + "worldVector", api.getWorldVector(bodyId, probe))
    r.add(l + "linearVelocity", api.getLinearVelocity(bodyId))
    r.add(l + "angularVelocity", api.getAngularVelocity(bodyId))
    r.add(l + "localPointVelocity", api.getLocalPointVelocity(bodyId, probe))
    r.add(l + "worldPointVelocity", api.getWorldPointVelocity(bodyId, probe))
    r.add(l + "mass", api.getMass(bodyId))
    r.add(l + "rotationalInertia", api.getRotationalInertia(bodyId))
    r.add(l + "localCenter", api.getLocalCenter(bodyId))
    r.add(l + "worldCenter", api.getWorldCenter(bodyId))
    r.add(l + "massData", api.getMassData(bodyId))
    r.add(l + "linearDamping", api.getLinearDamping(bodyId))
    r.add(l + "angularDamping", api.getAngularDamping(bodyId))
    r.add(l + "gravityScale", api.getGravityScale(bodyId))
    r.add(l + "isAwake", api.isAwake(bodyId))
    r.add(l + "isEnabled", api.isEnabled(bodyId))
    r.add(l + "isSleepingEnabled", api.isSleepingEnabled(bodyId))
    r.add(l + "sleepThreshold", api.getSleepThreshold(bodyId))
    r.add(l + "safetyFactor", api.getSafetyFactor(bodyId))
    r.add(l + "motionLocks", api.getMotionLocks(bodyId))
    r.add(l + "isBullet", api.isBullet(bodyId))
    r.add(l + "isContactRecyclingEnabled", api.isContactRecyclingEnabled(bodyId))
    r.add(l + "world", api.getWorld(bodyId))
    r.add(l + "shapeCount", api.getShapeCount(bodyId))
    for (i, shape) in api.getShapes(bodyId, 16).enumerated() {
        r.add(l + "shapes[\(i)]", shape)
    }
    r.add(l + "shapes(capacity 1).count", api.getShapes(bodyId, 1).count)
    r.add(l + "jointCount", api.getJointCount(bodyId))
    for (i, joint) in api.getJoints(bodyId, 16).enumerated() {
        r.add(l + "joints[\(i)]", joint)
    }
    r.add(l + "contactCapacity", api.getContactCapacity(bodyId))
    r.add(l + "contactData.count", api.getContactData(bodyId, 16).count)
    r.add(l + "bounds", api.computeBounds(bodyId))
    r.add(l + "minExtent", api.getMinExtent(bodyId))
    r.add(l + "maxExtent", api.getMaxExtent(bodyId))
    r.add(l + "maxExtentFromOrigin", api.getMaxExtentFromOrigin(bodyId))
}

func recordWorld<API: BodyAPI>(_ api: API.Type, _ r: Record, _ label: String) {
    r.add(label + ".counters", api.counters(r.worldId))
    r.add(label + ".awakeBodyCount", api.awakeBodyCount(r.worldId))
}

// MARK: Scenarios

/// A C string that lives as long as the program.
func cString(_ string: StaticString) -> UnsafePointer<CChar> {
    UnsafeRawPointer(string.utf8Start).assumingMemoryBound(to: CChar.self)
}

/// A body definition with Box2D's defaults and the given changes.
func bodyDef(_ type: b2BodyType, at position: b2Vec2 = b2Vec2(), angle: Float = 0, _ change: (inout b2BodyDef) -> Void = { _ in }) -> b2BodyDef {
    var def = b2DefaultBodyDef()
    def.type = type
    def.position = position
    def.rotation = b2MakeRot(angle)
    change(&def)
    return def
}

func shapeDef(density: Float = 1) -> b2ShapeDef {
    var def = b2DefaultShapeDef()
    def.density = density
    return def
}

/// Creates, destroys and recreates bodies of each kind: ids, generations,
/// validity and the world's counts.
func lifecycleScenario<API: BodyAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    recordWorld(api, r, "empty")

    var bodies: [b2BodyId] = []
    let kinds: [(b2BodyType, Bool, Bool)] = [
        // type, awake, enabled
        (b2_staticBody, true, true), (b2_kinematicBody, true, true), (b2_dynamicBody, true, true),
        (b2_dynamicBody, false, true), (b2_kinematicBody, false, true), (b2_dynamicBody, true, false),
        (b2_staticBody, true, false), (b2_dynamicBody, false, true),
    ]
    for (i, (type, awake, enabled)) in kinds.enumerated() {
        let def = bodyDef(type, at: b2Vec2(x: Float(i), y: 2 * Float(i)), angle: 0.3 * Float(i)) {
            $0.isAwake = awake
            $0.isEnabled = enabled
            $0.linearVelocity = b2Vec2(x: 1, y: -2)
            $0.angularVelocity = 0.5
            // longer than B2_NAME_LENGTH, shorter, and none
            $0.name = [cString("a body with a long name"), cString("short"), nil][i % 3]
        }
        let id = api.createBody(r.worldId, def)
        bodies.append(id)
        r.add("create[\(i)]", id)
        recordBody(api, r, "body[\(i)]", id)
        recordWorld(api, r, "after create[\(i)]")
    }

    // Destroy every other one, then reuse the slots: the generation advances.
    for i in stride(from: 0, to: bodies.count, by: 2) {
        api.destroyBody(bodies[i])
        r.add("destroyed[\(i)].isValid", api.isValid(bodies[i]))
        recordWorld(api, r, "after destroy[\(i)]")
    }
    for i in 0 ..< 6 {
        let id = api.createBody(r.worldId, bodyDef(b2_dynamicBody, at: b2Vec2(x: -Float(i), y: 1)))
        r.add("recreate[\(i)]", id)
        recordBody(api, r, "recreated[\(i)]", id)
    }
    recordWorld(api, r, "end")
    for i in stride(from: 0, to: bodies.count, by: 2) {
        r.add("stale[\(i)].isValid", api.isValid(bodies[i]))
    }
    api.destroyWorld(r.worldId)
    return r
}

/// Bodies with shapes, every getter, and point and vector conversions at
/// random points.
func gettersScenario<API: BodyAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    var random = Random(seed: 7)

    for i in 0 ..< 12 {
        let type = [b2_staticBody, b2_kinematicBody, b2_dynamicBody][i % 3]
        let def = bodyDef(type, at: random.vec2(-50 ... 50), angle: random.float(-3 ... 3)) {
            $0.linearVelocity = random.vec2(-5 ... 5)
            $0.angularVelocity = random.float(-2 ... 2)
            $0.linearDamping = random.float(0 ... 1)
            $0.angularDamping = random.float(0 ... 1)
            $0.gravityScale = random.float(-1 ... 2)
            $0.isBullet = i % 4 == 0
            $0.enableSleep = i % 5 != 0
            $0.motionLocks = b2MotionLocks(linearX: i % 6 == 1, linearY: i % 7 == 2, angularZ: i % 4 == 3)
            $0.enableContactRecycling = i % 2 == 0
        }
        let id = api.createBody(r.worldId, def)
        r.add("create[\(i)]", id)
        for j in 0 ..< i % 4 {
            if j % 2 == 0 {
                let box = b2MakeOffsetBox(random.float(0.1 ... 2), random.float(0.1 ... 2), random.vec2(-1 ... 1), b2MakeRot(random.float(-3 ... 3)))
                r.add("shape[\(i)][\(j)]", api.createPolygon(id, shapeDef(density: random.float(0 ... 3)), box))
            } else {
                let circle = b2Circle(center: random.vec2(-1 ... 1), radius: random.float(0.1 ... 1.5))
                r.add("shape[\(i)][\(j)]", api.createCircle(id, shapeDef(density: random.float(0.5 ... 3)), circle))
            }
        }
        for k in 0 ..< 4 {
            recordBody(api, r, "body[\(i)] probe \(k)", id, probe: random.vec2(-100 ... 100))
        }
    }
    recordWorld(api, r, "end")
    api.destroyWorld(r.worldId)
    return r
}

/// Every setter, each followed by the getters.
func settersScenario<API: BodyAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    var random = Random(seed: 13)

    let types = [b2_staticBody, b2_kinematicBody, b2_dynamicBody, b2_dynamicBody]
    var userData = [UInt8](repeating: 0, count: 4)
    userData.withUnsafeMutableBytes { userDataBytes in
        for (i, type) in types.enumerated() {
            let id = api.createBody(r.worldId, bodyDef(type, at: random.vec2(-10 ... 10)) { $0.isAwake = i != 3 })
            r.add("box[\(i)]", api.createPolygon(id, shapeDef(), b2MakeBox(0.5, 0.25)))
            let b = "body[\(i)]"

            api.setTransform(id, random.vec2(-20 ... 20), b2MakeRot(random.float(-3 ... 3)))
            recordBody(api, r, b + " transform", id)
            api.setLinearVelocity(id, random.vec2(-3 ... 3))
            api.setAngularVelocity(id, random.float(-3 ... 3))
            recordBody(api, r, b + " velocity", id)
            api.setLinearVelocity(id, b2Vec2())
            api.setAngularVelocity(id, 0)
            recordBody(api, r, b + " zero velocity", id)

            let target = b2WorldTransform(p: random.vec2(-20 ... 20), q: b2MakeRot(random.float(-3 ... 3)))
            api.setTargetTransform(id, target, 1.0 / 60.0, false)
            recordBody(api, r, b + " target no wake", id)
            api.setTargetTransform(id, target, 1.0 / 60.0, true)
            recordBody(api, r, b + " target", id)
            api.setTargetTransform(id, target, 0, true)
            recordBody(api, r, b + " target zero step", id)

            api.setLinearDamping(id, 0.25)
            api.setAngularDamping(id, 0.75)
            api.setGravityScale(id, -0.5)
            api.setSleepThreshold(id, 0.125)
            api.setSafetyFactor(id, 0.3)
            api.setBullet(id, true)
            api.enableContactRecycling(id, false)
            api.enableContactEvents(id, false)
            api.enableHitEvents(id, true)
            api.setName(id, "body number \(i)")
            api.setUserData(id, userDataBytes.baseAddress! + i)
            r.add(b + " userData", api.getUserData(id) == userDataBytes.baseAddress! + i)
            recordBody(api, r, b + " settings", id)

            api.setName(id, "b\(i)")
            api.setBullet(id, false)
            api.enableContactRecycling(id, true)
            recordBody(api, r, b + " short name", id)
            api.setName(id, nil)
            api.setUserData(id, nil)
            r.add(b + " no userData", api.getUserData(id) == nil)
            recordBody(api, r, b + " no name", id)

            api.setMotionLocks(id, b2MotionLocks(linearX: true, linearY: false, angularZ: true))
            recordBody(api, r, b + " locks", id)
            api.setMotionLocks(id, b2MotionLocks())
            recordBody(api, r, b + " unlocked", id)
        }
    }
    recordWorld(api, r, "end")
    api.destroyWorld(r.worldId)
    return r
}

/// Mass from shapes, overridden mass data and the extents.
func massScenario<API: BodyAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    var random = Random(seed: 21)

    for i in 0 ..< 10 {
        let id = api.createBody(r.worldId, bodyDef(i % 5 == 4 ? b2_kinematicBody : b2_dynamicBody, at: random.vec2(-5 ... 5), angle: random.float(-3 ... 3)) {
            $0.angularVelocity = 1.5
        })
        var shapes: [b2ShapeId] = []
        for j in 0 ... i % 5 {
            let density: Float = j == 2 ? 0 : random.float(0.1 ... 5)
            if j % 2 == 0 {
                let box = b2MakeOffsetBox(random.float(0.1 ... 2), random.float(0.1 ... 2), random.vec2(-2 ... 2), b2MakeRot(random.float(-3 ... 3)))
                shapes.append(api.createPolygon(id, shapeDef(density: density), box))
            } else {
                shapes.append(api.createCircle(id, shapeDef(density: density), b2Circle(center: random.vec2(-2 ... 2), radius: random.float(0.1 ... 1))))
            }
            recordBody(api, r, "body[\(i)] shape \(j)", id)
        }

        api.setMassData(id, b2MassData(mass: random.float(0.5 ... 10), center: random.vec2(-1 ... 1), rotationalInertia: random.float(0.1 ... 4)))
        recordBody(api, r, "body[\(i)] mass data", id)
        api.updateMassFromShapes(id)
        recordBody(api, r, "body[\(i)] from shapes", id)

        api.setMotionLocks(id, b2MotionLocks(angularZ: true))
        recordBody(api, r, "body[\(i)] fixed rotation", id)
        api.setMassData(id, b2MassData(mass: 2, center: b2Vec2(x: 0.5, y: 0), rotationalInertia: 3))
        recordBody(api, r, "body[\(i)] fixed rotation mass data", id)
        api.setMotionLocks(id, b2MotionLocks())

        api.destroyShape(shapes[0], true)
        recordBody(api, r, "body[\(i)] destroyed shape", id)
        if shapes.count > 1 {
            api.destroyShape(shapes[1], false)
            recordBody(api, r, "body[\(i)] destroyed shape no update", id)
            api.updateMassFromShapes(id)
            recordBody(api, r, "body[\(i)] updated", id)
        }
        recordWorld(api, r, "body[\(i)]")
    }
    api.destroyWorld(r.worldId)
    return r
}

/// Forces, impulses and the velocities they leave, including the speed
/// limit, on awake, sleeping, disabled, kinematic and static bodies.
func impulseScenario<API: BodyAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    var random = Random(seed: 34)

    let setups: [(b2BodyType, Bool, Bool)] = [
        (b2_dynamicBody, true, true), (b2_dynamicBody, false, true), (b2_dynamicBody, true, false),
        (b2_kinematicBody, true, true), (b2_staticBody, true, true), (b2_dynamicBody, false, true),
    ]
    for (i, (type, awake, enabled)) in setups.enumerated() {
        let id = api.createBody(r.worldId, bodyDef(type, at: random.vec2(-5 ... 5), angle: random.float(-3 ... 3)) {
            $0.isAwake = awake
            $0.isEnabled = enabled
        })
        _ = api.createPolygon(id, shapeDef(density: 2), b2MakeOffsetBox(1, 0.5, b2Vec2(x: 0.25, y: -0.1), b2MakeRot(0.2)))
        let b = "body[\(i)]"
        let wake = i != 5

        for k in 0 ..< 3 {
            api.applyForce(id, random.vec2(-10 ... 10), random.vec2(-5 ... 5), wake)
            api.applyForceToCenter(id, random.vec2(-10 ... 10), wake)
            api.applyTorque(id, random.float(-10 ... 10), wake)
            recordBody(api, r, b + " force \(k)", id)
            api.applyLinearImpulse(id, random.vec2(-10 ... 10), random.vec2(-5 ... 5), wake)
            recordBody(api, r, b + " impulse \(k)", id)
            api.applyLinearImpulseToCenter(id, random.vec2(-10 ... 10), wake)
            recordBody(api, r, b + " center impulse \(k)", id)
            api.applyAngularImpulse(id, random.float(-10 ... 10), wake)
            recordBody(api, r, b + " angular impulse \(k)", id)
        }
        api.clearForces(id)

        // Past the 400 m/s limit
        api.applyLinearImpulse(id, b2Vec2(x: 1.0e5, y: -3.0e5), b2Vec2(x: 1, y: 1), true)
        recordBody(api, r, b + " limited", id)
        api.applyLinearImpulseToCenter(id, b2Vec2(x: -7.0e5, y: 2.0e5), true)
        recordBody(api, r, b + " center limited", id)
        recordWorld(api, r, b)
    }
    api.destroyWorld(r.worldId)
    return r
}

/// Two bodies joined by a distance joint, a third alone.
func joinedBodies<API: BodyAPI>(_ api: API.Type, _ r: Record, _ typeA: b2BodyType, _ typeB: b2BodyType) -> (b2BodyId, b2BodyId, b2BodyId, b2JointId) {
    let a = api.createBody(r.worldId, bodyDef(typeA, at: b2Vec2(x: -2, y: 0)))
    let b = api.createBody(r.worldId, bodyDef(typeB, at: b2Vec2(x: 2, y: 0.5), angle: 0.4))
    let c = api.createBody(r.worldId, bodyDef(b2_dynamicBody, at: b2Vec2(x: 0, y: 5)))
    _ = api.createPolygon(a, shapeDef(), b2MakeBox(0.5, 0.5))
    _ = api.createCircle(b, shapeDef(density: 3), b2Circle(center: b2Vec2(x: 0.1, y: 0), radius: 0.4))
    _ = api.createPolygon(c, shapeDef(), b2MakeBox(1, 0.2))
    var def = b2DefaultDistanceJointDef()
    def.base.bodyIdA = a
    def.base.bodyIdB = b
    def.length = 4
    let joint = api.createDistanceJoint(r.worldId, def)
    r.add("joint", joint)
    return (a, b, c, joint)
}

/// Every change of type, with and without a joint, and the shape and
/// joint lists.
func setTypeScenario<API: BodyAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    let types = [b2_staticBody, b2_kinematicBody, b2_dynamicBody]

    for (i, typeA) in types.enumerated() {
        for (j, typeB) in types.enumerated() {
            let (a, b, c, joint) = joinedBodies(api, r, typeA, typeB)
            for (k, type) in (types + types.reversed()).enumerated() {
                api.setType(a, type)
                let label = "pair \(i)\(j) a -> \(k)"
                recordBody(api, r, label + " a", a)
                recordBody(api, r, label + " b", b)
                recordWorld(api, r, label)
                api.setType(c, type)
                recordBody(api, r, label + " c", c)
            }
            // A sleeping body changing type
            api.setType(c, b2_dynamicBody)
            api.setAwake(c, false)
            api.setType(c, b2_kinematicBody)
            recordBody(api, r, "pair \(i)\(j) sleeping c", c)
            // A disabled body changing type
            api.disable(b)
            api.setType(b, b2_dynamicBody)
            recordBody(api, r, "pair \(i)\(j) disabled b", b)
            api.enable(b)
            recordBody(api, r, "pair \(i)\(j) enabled b", b)
            recordWorld(api, r, "pair \(i)\(j)")

            api.destroyJoint(joint)
            recordBody(api, r, "pair \(i)\(j) unjoined a", a)
            api.destroyBody(a)
            api.destroyBody(b)
            api.destroyBody(c)
            recordWorld(api, r, "pair \(i)\(j) destroyed")
        }
    }
    api.destroyWorld(r.worldId)
    return r
}

/// Disabling and enabling bodies, joined and not, in either order.
func enableScenario<API: BodyAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    let types = [b2_staticBody, b2_kinematicBody, b2_dynamicBody]

    for (i, typeA) in types.enumerated() {
        let (a, b, c, _) = joinedBodies(api, r, typeA, b2_dynamicBody)
        let order: [(String, b2BodyId, Bool)] = [
            ("a off", a, false), ("b off", b, false), ("a on", a, true), ("b on", b, true),
            ("b off", b, false), ("a off", a, false), ("b on", b, true), ("a on", a, true),
            ("c off", c, false), ("c off again", c, false), ("c on", c, true), ("c on again", c, true),
        ]
        for (k, (name, id, on)) in order.enumerated() {
            if on { api.enable(id) } else { api.disable(id) }
            let label = "set \(i) step \(k) \(name)"
            recordBody(api, r, label + " a", a)
            recordBody(api, r, label + " b", b)
            recordBody(api, r, label + " c", c)
            recordWorld(api, r, label)
        }
        // Destroying a disabled body takes its joint
        api.disable(a)
        api.destroyBody(a)
        recordBody(api, r, "set \(i) destroyed a, b", b)
        recordWorld(api, r, "set \(i) destroyed a")
        api.destroyBody(b)
        api.destroyBody(c)
    }
    api.destroyWorld(r.worldId)
    return r
}

/// Sleeping and waking, alone and through a joint.
func sleepScenario<API: BodyAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))

    let (a, b, c, joint) = joinedBodies(api, r, b2_dynamicBody, b2_dynamicBody)
    let steps: [(String, () -> Void)] = [
        ("a sleeps", { api.setAwake(a, false) }),
        ("c sleeps", { api.setAwake(c, false) }),
        ("b wakes", { api.setAwake(b, true) }),
        ("c wakes by velocity", { api.setLinearVelocity(c, b2Vec2(x: 1, y: 0)) }),
        ("c sleeps", { api.setAwake(c, false) }),
        ("c wakes by angular velocity", { api.setAngularVelocity(c, 2) }),
        ("a sleeps", { api.setAwake(a, false) }),
        ("a impulse without wake", { api.applyLinearImpulseToCenter(a, b2Vec2(x: 3, y: 0), false) }),
        ("a impulse with wake", { api.applyLinearImpulseToCenter(a, b2Vec2(x: 3, y: 0), true) }),
        ("a no sleeping", { api.enableSleeping(a, false) }),
        ("a sleeps", { api.setAwake(a, false) }),
        ("a sleeping", { api.enableSleeping(a, true) }),
        ("a sleeps", { api.setAwake(a, false) }),
        ("a wakes touching", { api.wakeTouching(a) }),
        ("joint destroyed", { api.destroyJoint(joint) }),
        ("b sleeps alone", { api.setAwake(b, false) }),
        ("a still awake?", {}),
        ("b slow target", { api.setTargetTransform(b, api.getTransform(b), 1.0 / 60.0, true) }),
        ("b fast target", { api.setTargetTransform(b, b2WorldTransform(p: b2Vec2(x: 9, y: 9), q: b2Rot_identity), 1.0 / 60.0, true) }),
        ("b sleeps", { api.setAwake(b, false) }),
        ("b destroyed asleep", { api.destroyBody(b) }),
    ]
    for (k, (name, step)) in steps.enumerated() {
        step()
        let label = "step \(k) \(name)"
        recordBody(api, r, label + " a", a)
        recordBody(api, r, label + " b", b)
        recordBody(api, r, label + " c", c)
        recordWorld(api, r, label)
    }
    api.destroyWorld(r.worldId)
    return r
}

// MARK: Tests

/// The body API against Box2D's. The scenarios share the world arrays of
/// both libraries, so they run one at a time.
extension WorldSuites {

@Suite struct BodyTests {

    @Test() func lifecycleIsBox2Ds() {
        expectSameAsBox2D(lifecycleScenario(Ours.self), lifecycleScenario(Theirs.self))
    }

    @Test() func gettersAreBox2Ds() {
        expectSameAsBox2D(gettersScenario(Ours.self), gettersScenario(Theirs.self))
    }

    @Test() func settersAreBox2Ds() {
        expectSameAsBox2D(settersScenario(Ours.self), settersScenario(Theirs.self))
    }

    @Test() func massIsBox2Ds() {
        expectSameAsBox2D(massScenario(Ours.self), massScenario(Theirs.self))
    }

    @Test() func forcesAndImpulsesAreBox2Ds() {
        expectSameAsBox2D(impulseScenario(Ours.self), impulseScenario(Theirs.self))
    }

    @Test() func setTypeIsBox2Ds() {
        expectSameAsBox2D(setTypeScenario(Ours.self), setTypeScenario(Theirs.self))
    }

    @Test() func enableAndDisableAreBox2Ds() {
        expectSameAsBox2D(enableScenario(Ours.self), enableScenario(Theirs.self))
    }

    @Test() func sleepAndWakeAreBox2Ds() {
        expectSameAsBox2D(sleepScenario(Ours.self), sleepScenario(Theirs.self))
    }
}
}
