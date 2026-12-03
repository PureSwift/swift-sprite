//
//  JointTests.swift
//  Physics2DTests
//
//  Joints, islands and solver sets against Box2D's: each scenario runs once
//  on Physics2D and once on Box2D's C library through `JointAPI`, and the
//  traces of what the public API reports must be the same bits.
//

import Testing
@testable import Physics2D

/// The public world API a joint scenario uses, over Physics2D's types. Box2D's
/// C library conforms in Oracle+Joint.swift, reinterpreting the same bits.
protocol JointAPI {
    func createWorld(_ def: b2WorldDef) -> b2WorldId
    func destroyWorld(_ worldId: b2WorldId)
    func awakeBodyCount(_ worldId: b2WorldId) -> Int32

    func createBody(_ worldId: b2WorldId, _ def: b2BodyDef) -> b2BodyId
    func destroyBody(_ bodyId: b2BodyId)
    func setAwake(_ bodyId: b2BodyId, _ awake: Bool)
    func isAwake(_ bodyId: b2BodyId) -> Bool
    func disable(_ bodyId: b2BodyId)
    func enable(_ bodyId: b2BodyId)
    func isEnabled(_ bodyId: b2BodyId) -> Bool
    func jointCount(_ bodyId: b2BodyId) -> Int32

    func createDistanceJoint(_ worldId: b2WorldId, _ def: b2DistanceJointDef) -> b2JointId
    func createFilterJoint(_ worldId: b2WorldId, _ def: b2FilterJointDef) -> b2JointId
    func createMotorJoint(_ worldId: b2WorldId, _ def: b2MotorJointDef) -> b2JointId
    func createMoverJoint(_ worldId: b2WorldId, _ def: b2MoverJointDef) -> b2JointId
    func createPogoJoint(_ worldId: b2WorldId, _ def: b2PogoJointDef) -> b2JointId
    func createPrismaticJoint(_ worldId: b2WorldId, _ def: b2PrismaticJointDef) -> b2JointId
    func createRevoluteJoint(_ worldId: b2WorldId, _ def: b2RevoluteJointDef) -> b2JointId
    func createWeldJoint(_ worldId: b2WorldId, _ def: b2WeldJointDef) -> b2JointId
    func createWheelJoint(_ worldId: b2WorldId, _ def: b2WheelJointDef) -> b2JointId
    func destroyJoint(_ jointId: b2JointId)

    func isValid(_ jointId: b2JointId) -> Bool
    func type(_ jointId: b2JointId) -> UInt32
    func bodyA(_ jointId: b2JointId) -> b2BodyId
    func bodyB(_ jointId: b2JointId) -> b2BodyId
    func localFrameA(_ jointId: b2JointId) -> b2Transform
    func localFrameB(_ jointId: b2JointId) -> b2Transform
    func setLocalFrameA(_ jointId: b2JointId, _ frame: b2Transform)
    func setLocalFrameB(_ jointId: b2JointId, _ frame: b2Transform)
    func collideConnected(_ jointId: b2JointId) -> Bool
    func setCollideConnected(_ jointId: b2JointId, _ flag: Bool)
    func userData(_ jointId: b2JointId) -> UnsafeMutableRawPointer?
    func setUserData(_ jointId: b2JointId, _ userData: UnsafeMutableRawPointer?)
    func constraintTuning(_ jointId: b2JointId) -> (Float, Float)
    func setConstraintTuning(_ jointId: b2JointId, _ hertz: Float, _ dampingRatio: Float)
    func forceThreshold(_ jointId: b2JointId) -> Float
    func setForceThreshold(_ jointId: b2JointId, _ threshold: Float)
    func torqueThreshold(_ jointId: b2JointId) -> Float
    func setTorqueThreshold(_ jointId: b2JointId, _ threshold: Float)
    func linearSeparation(_ jointId: b2JointId) -> Float
    func angularSeparation(_ jointId: b2JointId) -> Float
    func wakeBodies(_ jointId: b2JointId)
}

/// Physics2D's API.
struct SwiftJointAPI: JointAPI {
    func createWorld(_ def: b2WorldDef) -> b2WorldId { b2CreateWorld(def) }
    func destroyWorld(_ worldId: b2WorldId) { b2DestroyWorld(worldId) }
    func awakeBodyCount(_ worldId: b2WorldId) -> Int32 { b2World_GetAwakeBodyCount(worldId) }

    func createBody(_ worldId: b2WorldId, _ def: b2BodyDef) -> b2BodyId { b2CreateBody(worldId, def) }
    func destroyBody(_ bodyId: b2BodyId) { b2DestroyBody(bodyId) }
    func setAwake(_ bodyId: b2BodyId, _ awake: Bool) { b2Body_SetAwake(bodyId, awake) }
    func isAwake(_ bodyId: b2BodyId) -> Bool { b2Body_IsAwake(bodyId) }
    func disable(_ bodyId: b2BodyId) { b2Body_Disable(bodyId) }
    func enable(_ bodyId: b2BodyId) { b2Body_Enable(bodyId) }
    func isEnabled(_ bodyId: b2BodyId) -> Bool { b2Body_IsEnabled(bodyId) }
    func jointCount(_ bodyId: b2BodyId) -> Int32 { b2Body_GetJointCount(bodyId) }

    func createDistanceJoint(_ worldId: b2WorldId, _ def: b2DistanceJointDef) -> b2JointId { b2CreateDistanceJoint(worldId, def) }
    func createFilterJoint(_ worldId: b2WorldId, _ def: b2FilterJointDef) -> b2JointId { b2CreateFilterJoint(worldId, def) }
    func createMotorJoint(_ worldId: b2WorldId, _ def: b2MotorJointDef) -> b2JointId { b2CreateMotorJoint(worldId, def) }
    func createMoverJoint(_ worldId: b2WorldId, _ def: b2MoverJointDef) -> b2JointId { b2CreateMoverJoint(worldId, def) }
    func createPogoJoint(_ worldId: b2WorldId, _ def: b2PogoJointDef) -> b2JointId { b2CreatePogoJoint(worldId, def) }
    func createPrismaticJoint(_ worldId: b2WorldId, _ def: b2PrismaticJointDef) -> b2JointId { b2CreatePrismaticJoint(worldId, def) }
    func createRevoluteJoint(_ worldId: b2WorldId, _ def: b2RevoluteJointDef) -> b2JointId { b2CreateRevoluteJoint(worldId, def) }
    func createWeldJoint(_ worldId: b2WorldId, _ def: b2WeldJointDef) -> b2JointId { b2CreateWeldJoint(worldId, def) }
    func createWheelJoint(_ worldId: b2WorldId, _ def: b2WheelJointDef) -> b2JointId { b2CreateWheelJoint(worldId, def) }
    func destroyJoint(_ jointId: b2JointId) { b2DestroyJoint(jointId) }

    func isValid(_ jointId: b2JointId) -> Bool { b2Joint_IsValid(jointId) }
    func type(_ jointId: b2JointId) -> UInt32 { b2Joint_GetType(jointId).rawValue }
    func bodyA(_ jointId: b2JointId) -> b2BodyId { b2Joint_GetBodyA(jointId) }
    func bodyB(_ jointId: b2JointId) -> b2BodyId { b2Joint_GetBodyB(jointId) }
    func localFrameA(_ jointId: b2JointId) -> b2Transform { b2Joint_GetLocalFrameA(jointId) }
    func localFrameB(_ jointId: b2JointId) -> b2Transform { b2Joint_GetLocalFrameB(jointId) }
    func setLocalFrameA(_ jointId: b2JointId, _ frame: b2Transform) { b2Joint_SetLocalFrameA(jointId, frame) }
    func setLocalFrameB(_ jointId: b2JointId, _ frame: b2Transform) { b2Joint_SetLocalFrameB(jointId, frame) }
    func collideConnected(_ jointId: b2JointId) -> Bool { b2Joint_GetCollideConnected(jointId) }
    func setCollideConnected(_ jointId: b2JointId, _ flag: Bool) { b2Joint_SetCollideConnected(jointId, flag) }
    func userData(_ jointId: b2JointId) -> UnsafeMutableRawPointer? { b2Joint_GetUserData(jointId) }
    func setUserData(_ jointId: b2JointId, _ userData: UnsafeMutableRawPointer?) { b2Joint_SetUserData(jointId, userData) }
    func constraintTuning(_ jointId: b2JointId) -> (Float, Float) {
        var hertz: Float = 0
        var dampingRatio: Float = 0
        b2Joint_GetConstraintTuning(jointId, &hertz, &dampingRatio)
        return (hertz, dampingRatio)
    }
    func setConstraintTuning(_ jointId: b2JointId, _ hertz: Float, _ dampingRatio: Float) { b2Joint_SetConstraintTuning(jointId, hertz, dampingRatio) }
    func forceThreshold(_ jointId: b2JointId) -> Float { b2Joint_GetForceThreshold(jointId) }
    func setForceThreshold(_ jointId: b2JointId, _ threshold: Float) { b2Joint_SetForceThreshold(jointId, threshold) }
    func torqueThreshold(_ jointId: b2JointId) -> Float { b2Joint_GetTorqueThreshold(jointId) }
    func setTorqueThreshold(_ jointId: b2JointId, _ threshold: Float) { b2Joint_SetTorqueThreshold(jointId, threshold) }
    func linearSeparation(_ jointId: b2JointId) -> Float { b2Joint_GetLinearSeparation(jointId) }
    func angularSeparation(_ jointId: b2JointId) -> Float { b2Joint_GetAngularSeparation(jointId) }
    func wakeBodies(_ jointId: b2JointId) { b2Joint_WakeBodies(jointId) }
}

/// What a scenario saw, as integers: floats by their bits, so a trace
/// compares bit for bit.
struct JointTrace: Equatable, CustomStringConvertible {
    var values: [Int64] = []

    mutating func add(_ x: Int32) { values.append(Int64(x)) }
    mutating func add(_ x: UInt32) { values.append(Int64(x)) }
    mutating func add(_ x: UInt16) { values.append(Int64(x)) }
    mutating func add(_ x: Bool) { values.append(x ? 1 : 0) }
    mutating func add(_ x: Float) { values.append(Int64(x.bitPattern)) }
    mutating func add(_ p: UnsafeMutableRawPointer?) { values.append(Int64(Int(bitPattern: p))) }
    mutating func add(_ id: b2BodyId) { add(id.index1); add(id.generation) }
    mutating func add(_ id: b2JointId) { add(id.index1); add(id.generation) }
    mutating func add(_ t: b2Transform) { add(t.p.x); add(t.p.y); add(t.q.c); add(t.q.s) }

    var description: String { values.description }
}

// MARK: Scenarios

/// The world every scenario starts from.
private func makeWorld<API: JointAPI>(_ api: API) -> b2WorldId {
    var def = b2DefaultWorldDef()
    def.gravity = b2Vec2(x: 0, y: -10)
    return api.createWorld(def)
}

private func makeBody<API: JointAPI>(_ api: API, _ worldId: b2WorldId, _ type: b2BodyType, _ x: Float, _ y: Float) -> b2BodyId {
    var def = b2DefaultBodyDef()
    def.type = type
    def.position = b2Vec2(x: x, y: y)
    return api.createBody(worldId, def)
}

/// A base joint def between `a` and `b` that varies with `seed`.
private func makeBase(_ base: inout b2JointDef, _ a: b2BodyId, _ b: b2BodyId, _ seed: Int) {
    let s = Float(seed)
    base.bodyIdA = a
    base.bodyIdB = b
    base.localFrameA = b2Transform(p: b2Vec2(x: 0.25 * s, y: 0.5), q: b2Rot(c: 0.6, s: 0.8))
    base.localFrameB = b2Transform(p: b2Vec2(x: -0.5, y: 0.125 * s), q: b2Rot(c: 1, s: 0))
    base.collideConnected = seed % 3 == 0
    base.userData = UnsafeMutableRawPointer(bitPattern: 0x1000 + seed)
    base.forceThreshold = 100 + s
    base.torqueThreshold = 50 + s
    base.constraintHertz = 30
    base.constraintDampingRatio = 1
}

/// Create the joint of type `type`, with settings that vary with `seed`.
private func makeJoint<API: JointAPI>(_ api: API, _ worldId: b2WorldId, _ type: b2JointType, _ a: b2BodyId, _ b: b2BodyId, _ seed: Int) -> b2JointId {
    let s = Float(seed)
    switch type {
    case b2_distanceJoint:
        var def = b2DefaultDistanceJointDef()
        makeBase(&def.base, a, b, seed)
        def.length = 1.5 + s
        def.enableSpring = seed % 2 == 0
        def.enableLimit = true
        def.minLength = 0.5
        def.maxLength = 3 + s
        def.hertz = 4
        def.dampingRatio = 0.5
        return api.createDistanceJoint(worldId, def)
    case b2_filterJoint:
        var def = b2DefaultFilterJointDef()
        makeBase(&def.base, a, b, seed)
        return api.createFilterJoint(worldId, def)
    case b2_motorJoint:
        var def = b2DefaultMotorJointDef()
        makeBase(&def.base, a, b, seed)
        def.linearVelocity = b2Vec2(x: 1, y: s)
        def.maxVelocityForce = 10
        def.angularVelocity = 0.5
        def.maxVelocityTorque = 5
        def.linearHertz = 2
        def.linearDampingRatio = 0.7
        def.maxSpringForce = 20
        return api.createMotorJoint(worldId, def)
    case b2_moverJoint:
        var def = b2DefaultMoverJointDef()
        makeBase(&def.base, a, b, seed)
        def.linearVelocity = b2Vec2(x: s, y: 2)
        def.maxVelocityForce = b2Vec2(x: 100, y: 200)
        return api.createMoverJoint(worldId, def)
    case b2_pogoJoint:
        var def = b2DefaultPogoJointDef()
        makeBase(&def.base, a, b, seed)
        def.normal = b2Vec2(x: 0, y: 1)
        def.restLength = 1
        def.hertz = 5
        def.dampingRatio = 0.3
        def.maxTensionForce = 50
        def.maxCompressionForce = 60
        return api.createPogoJoint(worldId, def)
    case b2_prismaticJoint:
        var def = b2DefaultPrismaticJointDef()
        makeBase(&def.base, a, b, seed)
        def.enableLimit = true
        def.lowerTranslation = -1
        def.upperTranslation = 0.25
        def.enableMotor = true
        def.maxMotorForce = 30
        def.motorSpeed = 1
        return api.createPrismaticJoint(worldId, def)
    case b2_revoluteJoint:
        var def = b2DefaultRevoluteJointDef()
        makeBase(&def.base, a, b, seed)
        def.enableLimit = true
        def.lowerAngle = -0.25
        def.upperAngle = 0.125
        def.targetAngle = 4
        return api.createRevoluteJoint(worldId, def)
    case b2_weldJoint:
        var def = b2DefaultWeldJointDef()
        makeBase(&def.base, a, b, seed)
        def.linearHertz = seed % 2 == 0 ? 0 : 5
        def.angularHertz = 0
        return api.createWeldJoint(worldId, def)
    default:
        var def = b2DefaultWheelJointDef()
        makeBase(&def.base, a, b, seed)
        def.enableLimit = true
        def.lowerTranslation = -0.5
        def.upperTranslation = 0.5
        return api.createWheelJoint(worldId, def)
    }
}

private func traceJoint<API: JointAPI>(_ api: API, _ trace: inout JointTrace, _ jointId: b2JointId) {
    trace.add(jointId)
    trace.add(api.isValid(jointId))
    trace.add(api.type(jointId))
    trace.add(api.bodyA(jointId))
    trace.add(api.bodyB(jointId))
    trace.add(api.localFrameA(jointId))
    trace.add(api.localFrameB(jointId))
    trace.add(api.collideConnected(jointId))
    trace.add(api.userData(jointId))
    let (hertz, dampingRatio) = api.constraintTuning(jointId)
    trace.add(hertz)
    trace.add(dampingRatio)
    trace.add(api.forceThreshold(jointId))
    trace.add(api.torqueThreshold(jointId))
    // Box2D asserts for the joints its separation switches leave out (mover
    // and pogo). Its release library returns 0; a debug build traps, in C
    // and here alike.
    let type = api.type(jointId)
    if type != b2_moverJoint.rawValue && type != b2_pogoJoint.rawValue {
        trace.add(api.linearSeparation(jointId))
        trace.add(api.angularSeparation(jointId))
    }
}

private func traceBodies<API: JointAPI>(_ api: API, _ trace: inout JointTrace, _ worldId: b2WorldId, _ bodies: [b2BodyId]) {
    trace.add(api.awakeBodyCount(worldId))
    for body in bodies {
        trace.add(api.isAwake(body))
        trace.add(api.isEnabled(body))
        trace.add(api.jointCount(body))
    }
}

/// Every joint type, between a static and a dynamic body or two dynamic
/// bodies, then the generic setters.
func jointCreationScenario<API: JointAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWorld(api)
    let ground = makeBody(api, worldId, b2_staticBody, 0, 0)
    var bodies: [b2BodyId] = []
    for i in 0 ..< 4 {
        bodies.append(makeBody(api, worldId, b2_dynamicBody, Float(i) + 1, 0.5 * Float(i)))
    }

    var joints: [b2JointId] = []
    for t in 0 ..< 9 {
        let a = t % 2 == 0 ? ground : bodies[t % 4]
        let b = bodies[(t + 1) % 4]
        joints.append(makeJoint(api, worldId, b2JointType(rawValue: UInt32(t)), a, b, t))
    }

    for joint in joints {
        traceJoint(api, &trace, joint)
    }
    traceBodies(api, &trace, worldId, [ground] + bodies)

    // The generic setters
    for (i, joint) in joints.enumerated() {
        let s = Float(i)
        api.setLocalFrameA(joint, b2Transform(p: b2Vec2(x: s, y: -s), q: b2Rot(c: 0.8, s: -0.6)))
        api.setLocalFrameB(joint, b2Transform(p: b2Vec2(x: 0.5, y: 0.75), q: b2Rot(c: 0, s: 1)))
        api.setCollideConnected(joint, i % 2 == 0)
        api.setUserData(joint, i % 3 == 0 ? nil : UnsafeMutableRawPointer(bitPattern: 0x2000 + i))
        api.setConstraintTuning(joint, 10 + s, 0.5)
        api.setForceThreshold(joint, 7 + s)
        api.setTorqueThreshold(joint, 8)
        traceJoint(api, &trace, joint)
    }

    api.destroyWorld(worldId)
    return trace
}

/// Destroying joints and bodies with joints, and recycling joint ids.
func jointDestructionScenario<API: JointAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWorld(api)
    let ground = makeBody(api, worldId, b2_staticBody, 0, 0)
    let b0 = makeBody(api, worldId, b2_dynamicBody, 1, 0)
    let b1 = makeBody(api, worldId, b2_dynamicBody, 2, 0)
    let b2 = makeBody(api, worldId, b2_dynamicBody, 3, 0)
    let bodies = [ground, b0, b1, b2]

    var joints: [b2JointId] = []
    joints.append(makeJoint(api, worldId, b2_revoluteJoint, ground, b0, 0))
    joints.append(makeJoint(api, worldId, b2_revoluteJoint, b0, b1, 1))
    joints.append(makeJoint(api, worldId, b2_weldJoint, b1, b2, 2))
    joints.append(makeJoint(api, worldId, b2_distanceJoint, b0, b2, 3))
    traceBodies(api, &trace, worldId, bodies)

    api.destroyJoint(joints[1])
    for joint in joints {
        trace.add(api.isValid(joint))
    }
    traceBodies(api, &trace, worldId, bodies)

    // reuses the freed id with the next generation
    joints.append(makeJoint(api, worldId, b2_prismaticJoint, b1, b0, 4))
    traceJoint(api, &trace, joints[4])

    api.destroyBody(b0)
    for joint in joints {
        trace.add(api.isValid(joint))
    }
    traceBodies(api, &trace, worldId, [ground, b1, b2])

    joints.append(makeJoint(api, worldId, b2_wheelJoint, b1, b2, 5))
    joints.append(makeJoint(api, worldId, b2_motorJoint, ground, b1, 6))
    traceJoint(api, &trace, joints[5])
    traceJoint(api, &trace, joints[6])
    traceBodies(api, &trace, worldId, [ground, b1, b2])

    api.destroyWorld(worldId)
    return trace
}

/// Sleep and wake through `b2Body_SetAwake`, with joints linking bodies into
/// islands: putting an island to sleep, merging sleeping sets with a joint,
/// waking a merged set, splitting an island after a joint is destroyed.
func jointSleepScenario<API: JointAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWorld(api)
    let ground = makeBody(api, worldId, b2_staticBody, 0, 0)
    var bodies: [b2BodyId] = []
    for i in 0 ..< 7 {
        bodies.append(makeBody(api, worldId, b2_dynamicBody, Float(i), 1))
    }
    let all = [ground] + bodies

    // a chain b0-b1-b2-b3, a pair b4-b5 and b6 alone
    let j01 = makeJoint(api, worldId, b2_revoluteJoint, bodies[0], bodies[1], 0)
    let j12 = makeJoint(api, worldId, b2_revoluteJoint, bodies[1], bodies[2], 1)
    _ = makeJoint(api, worldId, b2_revoluteJoint, bodies[2], bodies[3], 2)
    _ = makeJoint(api, worldId, b2_weldJoint, bodies[4], bodies[5], 3)
    traceBodies(api, &trace, worldId, all)

    api.setAwake(bodies[1], false)
    traceBodies(api, &trace, worldId, all)

    api.setAwake(bodies[4], false)
    traceBodies(api, &trace, worldId, all)

    // a joint between two sleeping sets merges them, still asleep
    let j04 = makeJoint(api, worldId, b2_distanceJoint, bodies[0], bodies[4], 4)
    traceBodies(api, &trace, worldId, all)
    traceJoint(api, &trace, j04)

    // waking one wakes the merged set
    api.setAwake(bodies[5], true)
    traceBodies(api, &trace, worldId, all)

    // destroying the middle joint leaves the island to split before it sleeps
    api.destroyJoint(j12)
    api.setAwake(bodies[0], false)
    traceBodies(api, &trace, worldId, all)

    api.wakeBodies(j01)
    traceBodies(api, &trace, worldId, all)

    // a joint to the ground, then sleep, then a joint to an awake body wakes it
    _ = makeJoint(api, worldId, b2_wheelJoint, ground, bodies[6], 5)
    api.setAwake(bodies[6], false)
    traceBodies(api, &trace, worldId, all)
    api.setAwake(bodies[2], false)
    api.setAwake(bodies[0], false)
    traceBodies(api, &trace, worldId, all)
    let j63 = makeJoint(api, worldId, b2_prismaticJoint, bodies[6], bodies[3], 6)
    traceBodies(api, &trace, worldId, all)
    traceJoint(api, &trace, j63)

    // a sleeping body's joint destroyed wakes it
    api.setAwake(bodies[3], false)
    traceBodies(api, &trace, worldId, all)
    api.destroyJoint(j63)
    traceBodies(api, &trace, worldId, all)

    api.destroyWorld(worldId)
    return trace
}

/// Disabling and enabling bodies with joints, which moves the joints between
/// sets.
func jointDisableScenario<API: JointAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWorld(api)
    let ground = makeBody(api, worldId, b2_staticBody, 0, 0)
    let b0 = makeBody(api, worldId, b2_dynamicBody, 1, 0)
    let b1 = makeBody(api, worldId, b2_dynamicBody, 2, 0)
    let b2 = makeBody(api, worldId, b2_dynamicBody, 3, 0)
    let b3 = makeBody(api, worldId, b2_kinematicBody, 4, 0)
    let all = [ground, b0, b1, b2, b3]

    let j01 = makeJoint(api, worldId, b2_revoluteJoint, b0, b1, 0)
    let j12 = makeJoint(api, worldId, b2_weldJoint, b1, b2, 1)
    let jg0 = makeJoint(api, worldId, b2_motorJoint, ground, b0, 2)
    let j23 = makeJoint(api, worldId, b2_distanceJoint, b2, b3, 3)
    // a joint without a dynamic body goes to the static set
    let jg3 = makeJoint(api, worldId, b2_filterJoint, ground, b3, 4)
    traceBodies(api, &trace, worldId, all)

    api.disable(b1)
    traceBodies(api, &trace, worldId, all)
    for joint in [j01, j12, jg0, j23, jg3] {
        traceJoint(api, &trace, joint)
    }

    // a joint to a disabled body goes to the disabled set
    let j13 = makeJoint(api, worldId, b2_wheelJoint, b1, b3, 5)
    traceJoint(api, &trace, j13)
    traceBodies(api, &trace, worldId, all)

    api.setAwake(b0, false)
    traceBodies(api, &trace, worldId, all)

    api.enable(b1)
    traceBodies(api, &trace, worldId, all)
    for joint in [j01, j12, jg0, j23, jg3, j13] {
        traceJoint(api, &trace, joint)
    }

    api.disable(b0)
    api.destroyJoint(j01)
    api.enable(b0)
    traceBodies(api, &trace, worldId, all)

    api.disable(b2)
    api.disable(b3)
    api.enable(b2)
    api.enable(b3)
    traceBodies(api, &trace, worldId, all)
    for joint in [j12, jg0, j23, jg3, j13] {
        traceJoint(api, &trace, joint)
    }

    api.destroyWorld(worldId)
    return trace
}

// MARK: Tests

extension WorldSuites {

@Suite struct JointTests {

    @Test()
    func createsEveryJointTypeAsBox2D() {
        #expect(jointCreationScenario(SwiftJointAPI()) == jointCreationScenario(C.JointOracle()))
    }

    @Test()
    func destroysJointsAndBodiesAsBox2D() {
        #expect(jointDestructionScenario(SwiftJointAPI()) == jointDestructionScenario(C.JointOracle()))
    }

    @Test()
    func sleepsAndWakesIslandsAsBox2D() {
        #expect(jointSleepScenario(SwiftJointAPI()) == jointSleepScenario(C.JointOracle()))
    }

    @Test()
    func disablesAndEnablesBodiesWithJointsAsBox2D() {
        #expect(jointDisableScenario(SwiftJointAPI()) == jointDisableScenario(C.JointOracle()))
    }

    /// The joint world in this world's set: `b2Joint_GetWorld` is this
    /// world's id.
    @Test()
    func jointKnowsItsWorld() {
        let api = SwiftJointAPI()
        let worldId = makeWorld(api)
        let a = makeBody(api, worldId, b2_staticBody, 0, 0)
        let b = makeBody(api, worldId, b2_dynamicBody, 1, 0)
        let joint = makeJoint(api, worldId, b2_revoluteJoint, a, b, 0)
        let jointWorld = b2Joint_GetWorld(joint)
        #expect(jointWorld.index1 == worldId.index1 && jointWorld.generation == worldId.generation)
        api.destroyWorld(worldId)

        // Create and destroy a C world too, so both libraries' world slots
        // keep the same generations for the tests that compare ids.
        let oracle = C.JointOracle()
        oracle.destroyWorld(makeWorld(oracle))
    }

    /// The graph color table is Box2D's.
    @Test func graphColorsAreBox2Ds() {
        for i in 0 ..< B2_GRAPH_COLOR_COUNT {
            #expect(b2GetGraphColor(i).rawValue == C.graphColor(i), "color \(i)")
        }
    }
}
}
