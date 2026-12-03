//
//  JointSolverTests+Distance.swift
//  Physics2DTests
//
//  The distance, motor, mover and pogo joints against Box2D's: every public
//  setter and getter of the four types, and scenes stepped in both libraries
//  whose bodies, constraint forces and joint getters must be the same bits
//  after every step. Each scenario runs once on Physics2D and once on Box2D's
//  C library, through `DistanceMotorMoverPogoAPI`, and the traces must match.
//

import Testing
@testable import Physics2D

/// The distance, motor, mover and pogo joint API, and what a stepped scene
/// reads, over Physics2D's types. Box2D's C library conforms in
/// Oracle+DistanceMotorMoverPogo.swift.
protocol DistanceMotorMoverPogoAPI: JointAPI {
    func createPolygon(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ polygon: b2Polygon) -> b2ShapeId
    func step(_ worldId: b2WorldId, _ timeStep: Float, _ subStepCount: Int32)
    func enableWarmStarting(_ worldId: b2WorldId, _ flag: Bool)
    func transform(_ bodyId: b2BodyId) -> b2Transform
    func linearVelocity(_ bodyId: b2BodyId) -> b2Vec2
    func angularVelocity(_ bodyId: b2BodyId) -> Float
    func constraintForce(_ jointId: b2JointId) -> b2Vec2
    func constraintTorque(_ jointId: b2JointId) -> Float

    func distanceSetRestLength(_ j: b2JointId, _ length: Float)
    func distanceGetRestLength(_ j: b2JointId) -> Float
    func distanceEnableSpring(_ j: b2JointId, _ flag: Bool)
    func distanceIsSpringEnabled(_ j: b2JointId) -> Bool
    func distanceSetSpringForceRange(_ j: b2JointId, _ lower: Float, _ upper: Float)
    func distanceGetSpringForceRange(_ j: b2JointId) -> (Float, Float)
    func distanceSetSpringHertz(_ j: b2JointId, _ hertz: Float)
    func distanceSetSpringDampingRatio(_ j: b2JointId, _ ratio: Float)
    func distanceGetSpringHertz(_ j: b2JointId) -> Float
    func distanceGetSpringDampingRatio(_ j: b2JointId) -> Float
    func distanceGetSpringForce(_ j: b2JointId) -> Float
    func distanceEnableLimit(_ j: b2JointId, _ flag: Bool)
    func distanceIsLimitEnabled(_ j: b2JointId) -> Bool
    func distanceSetLimits(_ j: b2JointId, _ minLength: Float, _ maxLength: Float)
    func distanceGetLowerLimit(_ j: b2JointId) -> Float
    func distanceGetUpperLimit(_ j: b2JointId) -> Float
    func distanceGetCurrentLength(_ j: b2JointId) -> Float
    func distanceEnableMotor(_ j: b2JointId, _ flag: Bool)
    func distanceIsMotorEnabled(_ j: b2JointId) -> Bool
    func distanceSetTargetMotorSpeed(_ j: b2JointId, _ speed: Float)
    func distanceGetTargetMotorSpeed(_ j: b2JointId) -> Float
    func distanceSetMaxMotorForce(_ j: b2JointId, _ force: Float)
    func distanceGetMaxMotorForce(_ j: b2JointId) -> Float
    func distanceGetCurrentMotorForce(_ j: b2JointId) -> Float

    func motorSetLinearVelocity(_ j: b2JointId, _ v: b2Vec2)
    func motorGetLinearVelocity(_ j: b2JointId) -> b2Vec2
    func motorSetAngularVelocity(_ j: b2JointId, _ w: Float)
    func motorGetAngularVelocity(_ j: b2JointId) -> Float
    func motorSetMaxVelocityForce(_ j: b2JointId, _ f: Float)
    func motorGetMaxVelocityForce(_ j: b2JointId) -> Float
    func motorSetMaxVelocityTorque(_ j: b2JointId, _ t: Float)
    func motorGetMaxVelocityTorque(_ j: b2JointId) -> Float
    func motorSetLinearHertz(_ j: b2JointId, _ h: Float)
    func motorGetLinearHertz(_ j: b2JointId) -> Float
    func motorSetLinearDampingRatio(_ j: b2JointId, _ d: Float)
    func motorGetLinearDampingRatio(_ j: b2JointId) -> Float
    func motorSetAngularHertz(_ j: b2JointId, _ h: Float)
    func motorGetAngularHertz(_ j: b2JointId) -> Float
    func motorSetAngularDampingRatio(_ j: b2JointId, _ d: Float)
    func motorGetAngularDampingRatio(_ j: b2JointId) -> Float
    func motorSetMaxSpringForce(_ j: b2JointId, _ f: Float)
    func motorGetMaxSpringForce(_ j: b2JointId) -> Float
    func motorSetMaxSpringTorque(_ j: b2JointId, _ t: Float)
    func motorGetMaxSpringTorque(_ j: b2JointId) -> Float

    func moverSetLinearVelocity(_ j: b2JointId, _ v: b2Vec2)
    func moverGetLinearVelocity(_ j: b2JointId) -> b2Vec2
    func moverSetMaxVelocityForce(_ j: b2JointId, _ f: b2Vec2)
    func moverGetMaxVelocityForce(_ j: b2JointId) -> b2Vec2

    func pogoSetRestLength(_ j: b2JointId, _ length: Float)
    func pogoGetRestLength(_ j: b2JointId) -> Float
    func pogoSetSpringHertz(_ j: b2JointId, _ hertz: Float)
    func pogoGetSpringHertz(_ j: b2JointId) -> Float
    func pogoSetSpringDampingRatio(_ j: b2JointId, _ ratio: Float)
    func pogoGetSpringDampingRatio(_ j: b2JointId) -> Float
    func pogoGetCurrentLength(_ j: b2JointId) -> Float
    func pogoGetCurrentSpeed(_ j: b2JointId) -> Float
    func pogoGetImpulse(_ j: b2JointId) -> Float
}

/// Physics2D's API.
extension SwiftJointAPI: DistanceMotorMoverPogoAPI {

    func distanceSetRestLength(_ j: b2JointId, _ length: Float) { b2DistanceJoint_SetRestLength(j, length) }
    func distanceGetRestLength(_ j: b2JointId) -> Float { b2DistanceJoint_GetRestLength(j) }
    func distanceEnableSpring(_ j: b2JointId, _ flag: Bool) { b2DistanceJoint_EnableSpring(j, flag) }
    func distanceIsSpringEnabled(_ j: b2JointId) -> Bool { b2DistanceJoint_IsSpringEnabled(j) }
    func distanceSetSpringForceRange(_ j: b2JointId, _ lower: Float, _ upper: Float) { b2DistanceJoint_SetSpringForceRange(j, lower, upper) }
    func distanceGetSpringForceRange(_ j: b2JointId) -> (Float, Float) {
        var lower: Float = 0
        var upper: Float = 0
        b2DistanceJoint_GetSpringForceRange(j, &lower, &upper)
        return (lower, upper)
    }
    func distanceSetSpringHertz(_ j: b2JointId, _ hertz: Float) { b2DistanceJoint_SetSpringHertz(j, hertz) }
    func distanceSetSpringDampingRatio(_ j: b2JointId, _ ratio: Float) { b2DistanceJoint_SetSpringDampingRatio(j, ratio) }
    func distanceGetSpringHertz(_ j: b2JointId) -> Float { b2DistanceJoint_GetSpringHertz(j) }
    func distanceGetSpringDampingRatio(_ j: b2JointId) -> Float { b2DistanceJoint_GetSpringDampingRatio(j) }
    func distanceGetSpringForce(_ j: b2JointId) -> Float { b2DistanceJoint_GetSpringForce(j) }
    func distanceEnableLimit(_ j: b2JointId, _ flag: Bool) { b2DistanceJoint_EnableLimit(j, flag) }
    func distanceIsLimitEnabled(_ j: b2JointId) -> Bool { b2DistanceJoint_IsLimitEnabled(j) }
    func distanceSetLimits(_ j: b2JointId, _ minLength: Float, _ maxLength: Float) { b2DistanceJoint_SetLimits(j, minLength, maxLength) }
    func distanceGetLowerLimit(_ j: b2JointId) -> Float { b2DistanceJoint_GetLowerLimit(j) }
    func distanceGetUpperLimit(_ j: b2JointId) -> Float { b2DistanceJoint_GetUpperLimit(j) }
    func distanceGetCurrentLength(_ j: b2JointId) -> Float { b2DistanceJoint_GetCurrentLength(j) }
    func distanceEnableMotor(_ j: b2JointId, _ flag: Bool) { b2DistanceJoint_EnableMotor(j, flag) }
    func distanceIsMotorEnabled(_ j: b2JointId) -> Bool { b2DistanceJoint_IsMotorEnabled(j) }
    func distanceSetTargetMotorSpeed(_ j: b2JointId, _ speed: Float) { b2DistanceJoint_SetTargetMotorSpeed(j, speed) }
    func distanceGetTargetMotorSpeed(_ j: b2JointId) -> Float { b2DistanceJoint_GetTargetMotorSpeed(j) }
    func distanceSetMaxMotorForce(_ j: b2JointId, _ force: Float) { b2DistanceJoint_SetMaxMotorForce(j, force) }
    func distanceGetMaxMotorForce(_ j: b2JointId) -> Float { b2DistanceJoint_GetMaxMotorForce(j) }
    func distanceGetCurrentMotorForce(_ j: b2JointId) -> Float { b2DistanceJoint_GetCurrentMotorForce(j) }

    func motorSetLinearVelocity(_ j: b2JointId, _ v: b2Vec2) { b2MotorJoint_SetLinearVelocity(j, v) }
    func motorGetLinearVelocity(_ j: b2JointId) -> b2Vec2 { b2MotorJoint_GetLinearVelocity(j) }
    func motorSetAngularVelocity(_ j: b2JointId, _ w: Float) { b2MotorJoint_SetAngularVelocity(j, w) }
    func motorGetAngularVelocity(_ j: b2JointId) -> Float { b2MotorJoint_GetAngularVelocity(j) }
    func motorSetMaxVelocityForce(_ j: b2JointId, _ f: Float) { b2MotorJoint_SetMaxVelocityForce(j, f) }
    func motorGetMaxVelocityForce(_ j: b2JointId) -> Float { b2MotorJoint_GetMaxVelocityForce(j) }
    func motorSetMaxVelocityTorque(_ j: b2JointId, _ t: Float) { b2MotorJoint_SetMaxVelocityTorque(j, t) }
    func motorGetMaxVelocityTorque(_ j: b2JointId) -> Float { b2MotorJoint_GetMaxVelocityTorque(j) }
    func motorSetLinearHertz(_ j: b2JointId, _ h: Float) { b2MotorJoint_SetLinearHertz(j, h) }
    func motorGetLinearHertz(_ j: b2JointId) -> Float { b2MotorJoint_GetLinearHertz(j) }
    func motorSetLinearDampingRatio(_ j: b2JointId, _ d: Float) { b2MotorJoint_SetLinearDampingRatio(j, d) }
    func motorGetLinearDampingRatio(_ j: b2JointId) -> Float { b2MotorJoint_GetLinearDampingRatio(j) }
    func motorSetAngularHertz(_ j: b2JointId, _ h: Float) { b2MotorJoint_SetAngularHertz(j, h) }
    func motorGetAngularHertz(_ j: b2JointId) -> Float { b2MotorJoint_GetAngularHertz(j) }
    func motorSetAngularDampingRatio(_ j: b2JointId, _ d: Float) { b2MotorJoint_SetAngularDampingRatio(j, d) }
    func motorGetAngularDampingRatio(_ j: b2JointId) -> Float { b2MotorJoint_GetAngularDampingRatio(j) }
    func motorSetMaxSpringForce(_ j: b2JointId, _ f: Float) { b2MotorJoint_SetMaxSpringForce(j, f) }
    func motorGetMaxSpringForce(_ j: b2JointId) -> Float { b2MotorJoint_GetMaxSpringForce(j) }
    func motorSetMaxSpringTorque(_ j: b2JointId, _ t: Float) { b2MotorJoint_SetMaxSpringTorque(j, t) }
    func motorGetMaxSpringTorque(_ j: b2JointId) -> Float { b2MotorJoint_GetMaxSpringTorque(j) }

    func moverSetLinearVelocity(_ j: b2JointId, _ v: b2Vec2) { b2MoverJoint_SetLinearVelocity(j, v) }
    func moverGetLinearVelocity(_ j: b2JointId) -> b2Vec2 { b2MoverJoint_GetLinearVelocity(j) }
    func moverSetMaxVelocityForce(_ j: b2JointId, _ f: b2Vec2) { b2MoverJoint_SetMaxVelocityForce(j, f) }
    func moverGetMaxVelocityForce(_ j: b2JointId) -> b2Vec2 { b2MoverJoint_GetMaxVelocityForce(j) }

    func pogoSetRestLength(_ j: b2JointId, _ length: Float) { b2PogoJoint_SetRestLength(j, length) }
    func pogoGetRestLength(_ j: b2JointId) -> Float { b2PogoJoint_GetRestLength(j) }
    func pogoSetSpringHertz(_ j: b2JointId, _ hertz: Float) { b2PogoJoint_SetSpringHertz(j, hertz) }
    func pogoGetSpringHertz(_ j: b2JointId) -> Float { b2PogoJoint_GetSpringHertz(j) }
    func pogoSetSpringDampingRatio(_ j: b2JointId, _ ratio: Float) { b2PogoJoint_SetSpringDampingRatio(j, ratio) }
    func pogoGetSpringDampingRatio(_ j: b2JointId) -> Float { b2PogoJoint_GetSpringDampingRatio(j) }
    func pogoGetCurrentLength(_ j: b2JointId) -> Float { b2PogoJoint_GetCurrentLength(j) }
    func pogoGetCurrentSpeed(_ j: b2JointId) -> Float { b2PogoJoint_GetCurrentSpeed(j) }
    func pogoGetImpulse(_ j: b2JointId) -> Float { b2PogoJoint_GetImpulse(j) }
}

// MARK: Scene building

private func distanceMotorMoverPogoWorld<API: DistanceMotorMoverPogoAPI>(_ api: API, gravity: b2Vec2 = b2Vec2(x: 0, y: -10)) -> b2WorldId {
    var def = b2DefaultWorldDef()
    def.gravity = gravity
    return api.createWorld(def)
}

/// A body at `(x, y)` with rotation `q`, and a box when it is not static.
private func distanceMotorMoverPogoBody<API: DistanceMotorMoverPogoAPI>(
    _ api: API, _ worldId: b2WorldId, _ type: b2BodyType, _ x: Float, _ y: Float,
    _ q: b2Rot = b2Rot(c: 1, s: 0), box: Bool = true
) -> b2BodyId {
    var def = b2DefaultBodyDef()
    def.type = type
    def.position = b2Vec2(x: x, y: y)
    def.rotation = q
    let bodyId = api.createBody(worldId, def)
    if box {
        var shapeDef = b2DefaultShapeDef()
        shapeDef.density = 2
        _ = api.createPolygon(bodyId, shapeDef, b2MakeBox(0.25, 0.5))
    }
    return bodyId
}

private func setJointBodies(_ base: inout b2JointDef, _ a: b2BodyId, _ b: b2BodyId) {
    base.bodyIdA = a
    base.bodyIdB = b
    base.localFrameA = b2Transform(p: b2Vec2(x: 0.25, y: -0.5), q: b2Rot(c: 0.6, s: 0.8))
    base.localFrameB = b2Transform(p: b2Vec2(x: -0.125, y: 0.375), q: b2Rot(c: 0.8, s: -0.6))
    base.constraintHertz = 60
    base.constraintDampingRatio = 2
}

// MARK: Getter traces

private func traceDistance<API: DistanceMotorMoverPogoAPI>(_ api: API, _ trace: inout JointTrace, _ j: b2JointId) {
    trace.add(api.distanceGetRestLength(j))
    trace.add(api.distanceIsSpringEnabled(j))
    let (lower, upper) = api.distanceGetSpringForceRange(j)
    trace.add(lower)
    trace.add(upper)
    trace.add(api.distanceGetSpringHertz(j))
    trace.add(api.distanceGetSpringDampingRatio(j))
    trace.add(api.distanceGetSpringForce(j))
    trace.add(api.distanceIsLimitEnabled(j))
    trace.add(api.distanceGetLowerLimit(j))
    trace.add(api.distanceGetUpperLimit(j))
    trace.add(api.distanceGetCurrentLength(j))
    trace.add(api.distanceIsMotorEnabled(j))
    trace.add(api.distanceGetTargetMotorSpeed(j))
    trace.add(api.distanceGetMaxMotorForce(j))
    trace.add(api.distanceGetCurrentMotorForce(j))
}

private func traceMotor<API: DistanceMotorMoverPogoAPI>(_ api: API, _ trace: inout JointTrace, _ j: b2JointId) {
    let v = api.motorGetLinearVelocity(j)
    trace.add(v.x)
    trace.add(v.y)
    trace.add(api.motorGetAngularVelocity(j))
    trace.add(api.motorGetMaxVelocityForce(j))
    trace.add(api.motorGetMaxVelocityTorque(j))
    trace.add(api.motorGetLinearHertz(j))
    trace.add(api.motorGetLinearDampingRatio(j))
    trace.add(api.motorGetAngularHertz(j))
    trace.add(api.motorGetAngularDampingRatio(j))
    trace.add(api.motorGetMaxSpringForce(j))
    trace.add(api.motorGetMaxSpringTorque(j))
}

private func traceMover<API: DistanceMotorMoverPogoAPI>(_ api: API, _ trace: inout JointTrace, _ j: b2JointId) {
    let v = api.moverGetLinearVelocity(j)
    trace.add(v.x)
    trace.add(v.y)
    let f = api.moverGetMaxVelocityForce(j)
    trace.add(f.x)
    trace.add(f.y)
}

private func tracePogo<API: DistanceMotorMoverPogoAPI>(_ api: API, _ trace: inout JointTrace, _ j: b2JointId) {
    trace.add(api.pogoGetRestLength(j))
    trace.add(api.pogoGetSpringHertz(j))
    trace.add(api.pogoGetSpringDampingRatio(j))
    trace.add(api.pogoGetCurrentLength(j))
    trace.add(api.pogoGetCurrentSpeed(j))
    trace.add(api.pogoGetImpulse(j))
}

private func traceTypeGetters<API: DistanceMotorMoverPogoAPI>(_ api: API, _ trace: inout JointTrace, _ j: b2JointId) {
    switch b2JointType(rawValue: api.type(j)) {
    case b2_distanceJoint: traceDistance(api, &trace, j)
    case b2_motorJoint: traceMotor(api, &trace, j)
    case b2_moverJoint: traceMover(api, &trace, j)
    case b2_pogoJoint: tracePogo(api, &trace, j)
    default: Issue.record("not a joint of this suite")
    }
}

/// The getters again with the joint's sim in the disabled set, then in a
/// sleeping set, then awake.
private func traceAcrossSets<API: DistanceMotorMoverPogoAPI>(_ api: API, _ trace: inout JointTrace, _ j: b2JointId, _ body: b2BodyId) {
    api.disable(body)
    traceTypeGetters(api, &trace, j)
    api.enable(body)
    traceTypeGetters(api, &trace, j)
    api.setAwake(body, false)
    trace.add(api.isAwake(body))
    traceTypeGetters(api, &trace, j)
    api.setAwake(body, true)
    traceTypeGetters(api, &trace, j)
}

// MARK: API scenarios

/// Every distance joint setter and getter, clamps included.
func distanceJointAPIScenario<API: DistanceMotorMoverPogoAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = distanceMotorMoverPogoWorld(api)
    let ground = distanceMotorMoverPogoBody(api, worldId, b2_staticBody, 0, 0, box: false)
    let body = distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, 2, 1, b2Rot(c: 0.6, s: 0.8))

    var def = b2DefaultDistanceJointDef()
    setJointBodies(&def.base, ground, body)
    def.length = 2
    def.minLength = 1
    def.maxLength = 3
    def.hertz = 3
    def.dampingRatio = 0.25
    def.lowerSpringForce = -20
    def.upperSpringForce = 30
    def.maxMotorForce = 40
    def.motorSpeed = 0.5
    let j = api.createDistanceJoint(worldId, def)
    traceDistance(api, &trace, j)

    api.distanceSetRestLength(j, 2.5)
    traceDistance(api, &trace, j)
    api.distanceSetRestLength(j, 0)
    traceDistance(api, &trace, j)
    api.distanceSetRestLength(j, 1e9)
    traceDistance(api, &trace, j)

    api.distanceSetLimits(j, 3, 1)
    traceDistance(api, &trace, j)
    api.distanceSetLimits(j, -1, 1e9)
    traceDistance(api, &trace, j)
    api.distanceSetLimits(j, 1.5, 1.5)
    traceDistance(api, &trace, j)

    api.distanceEnableSpring(j, true)
    api.distanceEnableLimit(j, true)
    traceDistance(api, &trace, j)
    api.distanceSetSpringForceRange(j, -5, 7)
    api.distanceSetSpringHertz(j, 9)
    api.distanceSetSpringDampingRatio(j, 0.75)
    traceDistance(api, &trace, j)

    api.distanceEnableMotor(j, true)
    api.distanceEnableMotor(j, true)
    api.distanceSetTargetMotorSpeed(j, -2)
    api.distanceSetMaxMotorForce(j, 12)
    traceDistance(api, &trace, j)
    api.distanceEnableMotor(j, false)
    api.distanceEnableSpring(j, false)
    api.distanceEnableLimit(j, false)
    traceDistance(api, &trace, j)

    traceAcrossSets(api, &trace, j, body)
    api.destroyWorld(worldId)
    return trace
}

/// Every motor joint setter and getter, clamps included.
func motorJointAPIScenario<API: DistanceMotorMoverPogoAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = distanceMotorMoverPogoWorld(api)
    let ground = distanceMotorMoverPogoBody(api, worldId, b2_staticBody, 0, 0, box: false)
    let body = distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, -1, 2, b2Rot(c: 0.8, s: 0.6))

    var def = b2DefaultMotorJointDef()
    setJointBodies(&def.base, ground, body)
    def.linearVelocity = b2Vec2(x: 1, y: -2)
    def.maxVelocityForce = 10
    def.angularVelocity = 0.5
    def.maxVelocityTorque = 5
    def.linearHertz = 2
    def.linearDampingRatio = 0.7
    def.maxSpringForce = 20
    def.angularHertz = 3
    def.angularDampingRatio = 0.9
    def.maxSpringTorque = 15
    let j = api.createMotorJoint(worldId, def)
    traceMotor(api, &trace, j)

    api.motorSetLinearVelocity(j, b2Vec2(x: -3, y: 4))
    api.motorSetAngularVelocity(j, -1.25)
    api.motorSetMaxVelocityForce(j, 33)
    api.motorSetMaxVelocityTorque(j, 44)
    traceMotor(api, &trace, j)
    api.motorSetLinearHertz(j, 6)
    api.motorSetLinearDampingRatio(j, 0.1)
    api.motorSetAngularHertz(j, 7)
    api.motorSetAngularDampingRatio(j, 0.2)
    traceMotor(api, &trace, j)
    api.motorSetMaxSpringForce(j, 55)
    api.motorSetMaxSpringTorque(j, 66)
    traceMotor(api, &trace, j)
    api.motorSetMaxSpringForce(j, -3)
    api.motorSetMaxSpringTorque(j, -4)
    traceMotor(api, &trace, j)

    traceAcrossSets(api, &trace, j, body)
    api.destroyWorld(worldId)
    return trace
}

/// Every mover joint setter and getter.
func moverJointAPIScenario<API: DistanceMotorMoverPogoAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = distanceMotorMoverPogoWorld(api)
    let ground = distanceMotorMoverPogoBody(api, worldId, b2_staticBody, 0, 0, box: false)
    let body = distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, 3, 0.5)

    var def = b2DefaultMoverJointDef()
    setJointBodies(&def.base, ground, body)
    def.linearVelocity = b2Vec2(x: 2, y: 0.5)
    def.maxVelocityForce = b2Vec2(x: 100, y: 200)
    let j = api.createMoverJoint(worldId, def)
    traceMover(api, &trace, j)

    api.moverSetLinearVelocity(j, b2Vec2(x: -1, y: 3))
    traceMover(api, &trace, j)
    api.moverSetMaxVelocityForce(j, b2Vec2(x: 0, y: 7))
    traceMover(api, &trace, j)

    traceAcrossSets(api, &trace, j, body)
    api.destroyWorld(worldId)
    return trace
}

/// Every pogo joint setter and getter.
func pogoJointAPIScenario<API: DistanceMotorMoverPogoAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = distanceMotorMoverPogoWorld(api)
    let ground = distanceMotorMoverPogoBody(api, worldId, b2_staticBody, 0, 0, box: false)
    let body = distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, 0.5, 1.5, b2Rot(c: 0.6, s: -0.8))

    var def = b2DefaultPogoJointDef()
    setJointBodies(&def.base, ground, body)
    def.normal = b2Vec2(x: 0.6, y: 0.8)
    def.restLength = 1
    def.hertz = 5
    def.dampingRatio = 0.3
    def.maxTensionForce = 50
    def.maxCompressionForce = 60
    def.impulse = 0.125
    def.velocity = -0.75
    let j = api.createPogoJoint(worldId, def)
    tracePogo(api, &trace, j)

    api.pogoSetRestLength(j, 2.25)
    tracePogo(api, &trace, j)
    api.pogoSetSpringHertz(j, 8)
    api.pogoSetSpringDampingRatio(j, 1.5)
    tracePogo(api, &trace, j)

    traceAcrossSets(api, &trace, j, body)
    api.destroyWorld(worldId)
    return trace
}

// MARK: Simulation scenes

/// A stepped scene: one of the cases `buildDistanceMotorMoverPogoScene` builds.
struct DistanceMotorMoverPogoScene: CustomTestStringConvertible, Sendable {
    var name: String
    var index: Int

    var testDescription: String { name }

    static let distance: [DistanceMotorMoverPogoScene] = [
        "distance rigid", "distance rigid, two dynamic bodies", "distance spring",
        "distance spring and limits", "distance spring, limits and motor", "distance spring force range",
        "distance spring with equal limits", "distance motor without spring force",
        "distance rigid without warm starting", "distance spring changed while stepping",
    ].enumerated().map { DistanceMotorMoverPogoScene(name: $1, index: $0) }

    static let motor: [DistanceMotorMoverPogoScene] = [
        "motor velocity", "motor springs", "motor springs and velocity",
        "motor between dynamic bodies", "motor changed while stepping", "motor without warm starting",
    ].enumerated().map { DistanceMotorMoverPogoScene(name: $1, index: 100 + $0) }

    static let mover: [DistanceMotorMoverPogoScene] = [
        "mover velocity", "mover without force", "mover force on one axis", "mover changed while stepping",
    ].enumerated().map { DistanceMotorMoverPogoScene(name: $1, index: 200 + $0) }

    static let pogo: [DistanceMotorMoverPogoScene] = [
        "pogo spring", "pogo without spring", "pogo tilted normal", "pogo changed while stepping",
        "pogo without warm starting",
    ].enumerated().map { DistanceMotorMoverPogoScene(name: $1, index: 300 + $0) }
}

/// The bodies a scene traces, its joint, and what changes as it steps.
private struct DistanceMotorMoverPogoBuilt {
    var bodies: [b2BodyId]
    var joint: b2JointId
}

private func buildDistanceMotorMoverPogoScene<API: DistanceMotorMoverPogoAPI>(_ api: API, _ worldId: b2WorldId, _ index: Int) -> DistanceMotorMoverPogoBuilt {
    let ground = distanceMotorMoverPogoBody(api, worldId, b2_staticBody, 0, 0, box: false)
    switch index {
    case 0 ..< 100:
        let twoDynamic = index == 1
        let a = twoDynamic ? distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, -1, 3) : ground
        let b = distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, 2, 2, b2Rot(c: 0.6, s: 0.8))
        var def = b2DefaultDistanceJointDef()
        setJointBodies(&def.base, a, b)
        def.length = 2
        def.minLength = 1
        def.maxLength = 2.5
        def.hertz = 2
        def.dampingRatio = 0.4
        switch index {
        case 2:
            def.enableSpring = true
        case 3:
            def.enableSpring = true
            def.enableLimit = true
        case 4:
            def.enableSpring = true
            def.enableLimit = true
            def.enableMotor = true
            def.maxMotorForce = 25
            def.motorSpeed = -1
        case 5:
            def.enableSpring = true
            def.lowerSpringForce = -8
            def.upperSpringForce = 3
        case 6:
            def.enableSpring = true
            def.enableLimit = true
            def.minLength = 1.75
            def.maxLength = 1.75
        case 7:
            def.enableSpring = true
            def.hertz = 0
            def.enableMotor = true
            def.maxMotorForce = 10
            def.motorSpeed = 2
        case 8:
            api.enableWarmStarting(worldId, false)
        case 9:
            def.enableSpring = true
            def.enableLimit = true
        default:
            break
        }
        let j = api.createDistanceJoint(worldId, def)
        return DistanceMotorMoverPogoBuilt(bodies: twoDynamic ? [a, b] : [b], joint: j)

    case 100 ..< 200:
        let twoDynamic = index == 103
        let a = twoDynamic ? distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, 1, 1) : ground
        let b = distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, -1, 2, b2Rot(c: 0.8, s: 0.6))
        var def = b2DefaultMotorJointDef()
        setJointBodies(&def.base, a, b)
        def.linearVelocity = b2Vec2(x: 1, y: 0.5)
        def.angularVelocity = 1.5
        def.linearHertz = 3
        def.linearDampingRatio = 0.7
        def.angularHertz = 2
        def.angularDampingRatio = 0.5
        switch index {
        case 100:
            def.maxVelocityForce = 50
            def.maxVelocityTorque = 20
        case 101:
            def.maxSpringForce = 80
            def.maxSpringTorque = 30
        case 105:
            api.enableWarmStarting(worldId, false)
            fallthrough
        default:
            def.maxVelocityForce = 5
            def.maxVelocityTorque = 2
            def.maxSpringForce = 80
            def.maxSpringTorque = 30
        }
        let j = api.createMotorJoint(worldId, def)
        return DistanceMotorMoverPogoBuilt(bodies: twoDynamic ? [a, b] : [b], joint: j)

    case 200 ..< 300:
        let b = distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, 0, 3)
        var def = b2DefaultMoverJointDef()
        setJointBodies(&def.base, ground, b)
        def.linearVelocity = b2Vec2(x: 2, y: 1)
        switch index {
        case 201:
            def.maxVelocityForce = b2Vec2(x: 0, y: 0)
        case 202:
            def.maxVelocityForce = b2Vec2(x: 0, y: 30)
        default:
            def.maxVelocityForce = b2Vec2(x: 20, y: 40)
        }
        let j = api.createMoverJoint(worldId, def)
        return DistanceMotorMoverPogoBuilt(bodies: [b], joint: j)

    default:
        let b = distanceMotorMoverPogoBody(api, worldId, b2_dynamicBody, 0.25, 1.5)
        var def = b2DefaultPogoJointDef()
        setJointBodies(&def.base, ground, b)
        def.base.localFrameA = b2Transform(p: b2Vec2(x: 0.25, y: 0), q: b2Rot(c: 1, s: 0))
        def.base.localFrameB = b2Transform(p: b2Vec2(x: 0, y: -0.5), q: b2Rot(c: 1, s: 0))
        def.normal = b2Vec2(x: 0, y: 1)
        def.restLength = 1.25
        def.hertz = 4
        def.dampingRatio = 0.6
        def.maxTensionForce = 10
        def.maxCompressionForce = 200
        switch index {
        case 301:
            def.hertz = 0
        case 302:
            def.normal = b2Vec2(x: 0.6, y: 0.8)
        case 304:
            api.enableWarmStarting(worldId, false)
        default:
            break
        }
        let j = api.createPogoJoint(worldId, def)
        return DistanceMotorMoverPogoBuilt(bodies: [b], joint: j)
    }
}

/// What a scene changes before step `step`.
private func changeDistanceMotorMoverPogoScene<API: DistanceMotorMoverPogoAPI>(_ api: API, _ index: Int, _ j: b2JointId, _ step: Int) {
    guard step == 20 else { return }
    switch index {
    case 9:
        api.distanceSetRestLength(j, 1.25)
        api.distanceSetLimits(j, 0.5, 1.5)
        api.distanceSetSpringHertz(j, 6)
        api.distanceEnableMotor(j, true)
        api.distanceSetMaxMotorForce(j, 4)
        api.distanceSetTargetMotorSpeed(j, 0.5)
    case 104:
        api.motorSetLinearVelocity(j, b2Vec2(x: -2, y: 1))
        api.motorSetAngularVelocity(j, -0.5)
        api.motorSetMaxSpringForce(j, 0)
        api.motorSetAngularHertz(j, 5)
    case 203:
        api.moverSetLinearVelocity(j, b2Vec2(x: -1, y: -0.5))
        api.moverSetMaxVelocityForce(j, b2Vec2(x: 60, y: 0))
    case 303:
        api.pogoSetRestLength(j, 0.75)
        api.pogoSetSpringHertz(j, 9)
        api.pogoSetSpringDampingRatio(j, 0.2)
    default:
        break
    }
}

/// Steps scene `index` and traces bodies, constraint force and torque, and
/// the joint's own getters after every step.
func distanceMotorMoverPogoSimulation<API: DistanceMotorMoverPogoAPI>(_ api: API, _ index: Int) -> JointTrace {
    var trace = JointTrace()
    let worldId = distanceMotorMoverPogoWorld(api)
    let built = buildDistanceMotorMoverPogoScene(api, worldId, index)

    for step in 0 ..< 60 {
        changeDistanceMotorMoverPogoScene(api, index, built.joint, step)
        api.step(worldId, 1.0 / 60.0, 4)
        for body in built.bodies {
            trace.add(api.transform(body))
            let v = api.linearVelocity(body)
            trace.add(v.x)
            trace.add(v.y)
            trace.add(api.angularVelocity(body))
        }
        let force = api.constraintForce(built.joint)
        trace.add(force.x)
        trace.add(force.y)
        // Box2D asserts on the torque of mover and pogo joints, which have
        // none. Its release library returns 0; a debug build traps.
        let type = api.type(built.joint)
        if type != b2_moverJoint.rawValue && type != b2_pogoJoint.rawValue {
            trace.add(api.constraintTorque(built.joint))
        }
        traceTypeGetters(api, &trace, built.joint)
    }

    api.destroyWorld(worldId)
    return trace
}

// MARK: Tests

extension WorldSuites {

@Suite struct DistanceMotorMoverPogoJointTests {

    @Test()
    func distanceJointAPIIsBox2Ds() {
        #expect(distanceJointAPIScenario(SwiftJointAPI()) == distanceJointAPIScenario(C.JointOracle()))
    }

    @Test()
    func motorJointAPIIsBox2Ds() {
        #expect(motorJointAPIScenario(SwiftJointAPI()) == motorJointAPIScenario(C.JointOracle()))
    }

    @Test()
    func moverJointAPIIsBox2Ds() {
        #expect(moverJointAPIScenario(SwiftJointAPI()) == moverJointAPIScenario(C.JointOracle()))
    }

    @Test()
    func pogoJointAPIIsBox2Ds() {
        #expect(pogoJointAPIScenario(SwiftJointAPI()) == pogoJointAPIScenario(C.JointOracle()))
    }

    @Test(arguments: DistanceMotorMoverPogoScene.distance)
    func distanceJointStepsAsBox2D(_ scene: DistanceMotorMoverPogoScene) {
        #expect(distanceMotorMoverPogoSimulation(SwiftJointAPI(), scene.index) == distanceMotorMoverPogoSimulation(C.JointOracle(), scene.index))
    }

    @Test(arguments: DistanceMotorMoverPogoScene.motor)
    func motorJointStepsAsBox2D(_ scene: DistanceMotorMoverPogoScene) {
        #expect(distanceMotorMoverPogoSimulation(SwiftJointAPI(), scene.index) == distanceMotorMoverPogoSimulation(C.JointOracle(), scene.index))
    }

    @Test(arguments: DistanceMotorMoverPogoScene.mover)
    func moverJointStepsAsBox2D(_ scene: DistanceMotorMoverPogoScene) {
        #expect(distanceMotorMoverPogoSimulation(SwiftJointAPI(), scene.index) == distanceMotorMoverPogoSimulation(C.JointOracle(), scene.index))
    }

    @Test(arguments: DistanceMotorMoverPogoScene.pogo)
    func pogoJointStepsAsBox2D(_ scene: DistanceMotorMoverPogoScene) {
        #expect(distanceMotorMoverPogoSimulation(SwiftJointAPI(), scene.index) == distanceMotorMoverPogoSimulation(C.JointOracle(), scene.index))
    }
}
}
