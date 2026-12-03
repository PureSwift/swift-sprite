//
//  JointSolverTests+Weld.swift
//  Physics2DTests
//
//  The weld and wheel joints (weld_joint.c, wheel_joint.c) against Box2D's:
//  each scenario runs once on Physics2D and once on Box2D's C library
//  through `WeldWheelAPI`, and the traces must be the same bits.
//

import Testing
@testable import Physics2D

/// The public API a weld or wheel joint scenario uses, over Physics2D's
/// types. Box2D's C library conforms in Oracle+WeldWheel.swift.
protocol WeldWheelAPI {
    func createWorld(_ def: b2WorldDef) -> b2WorldId
    func destroyWorld(_ worldId: b2WorldId)
    func step(_ worldId: b2WorldId, _ timeStep: Float, _ subStepCount: Int32)
    func createBody(_ worldId: b2WorldId, _ def: b2BodyDef) -> b2BodyId
    func setAwake(_ bodyId: b2BodyId, _ awake: Bool)
    func createPolygon(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ polygon: b2Polygon)
    func createCircle(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ circle: b2Circle)
    func createSegment(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ segment: b2Segment)
    func transform(_ bodyId: b2BodyId) -> b2WorldTransform
    func linearVelocity(_ bodyId: b2BodyId) -> b2Vec2
    func angularVelocity(_ bodyId: b2BodyId) -> Float

    func createWeldJoint(_ worldId: b2WorldId, _ def: b2WeldJointDef) -> b2JointId
    func createWheelJoint(_ worldId: b2WorldId, _ def: b2WheelJointDef) -> b2JointId
    func constraintForce(_ jointId: b2JointId) -> b2Vec2
    func constraintTorque(_ jointId: b2JointId) -> Float

    func weldSetLinearHertz(_ id: b2JointId, _ v: Float)
    func weldLinearHertz(_ id: b2JointId) -> Float
    func weldSetLinearDampingRatio(_ id: b2JointId, _ v: Float)
    func weldLinearDampingRatio(_ id: b2JointId) -> Float
    func weldSetAngularHertz(_ id: b2JointId, _ v: Float)
    func weldAngularHertz(_ id: b2JointId) -> Float
    func weldSetAngularDampingRatio(_ id: b2JointId, _ v: Float)
    func weldAngularDampingRatio(_ id: b2JointId) -> Float

    func wheelEnableSpring(_ id: b2JointId, _ flag: Bool)
    func wheelIsSpringEnabled(_ id: b2JointId) -> Bool
    func wheelSetSpringHertz(_ id: b2JointId, _ v: Float)
    func wheelSpringHertz(_ id: b2JointId) -> Float
    func wheelSetSpringDampingRatio(_ id: b2JointId, _ v: Float)
    func wheelSpringDampingRatio(_ id: b2JointId) -> Float
    func wheelEnableLimit(_ id: b2JointId, _ flag: Bool)
    func wheelIsLimitEnabled(_ id: b2JointId) -> Bool
    func wheelLowerLimit(_ id: b2JointId) -> Float
    func wheelUpperLimit(_ id: b2JointId) -> Float
    func wheelSetLimits(_ id: b2JointId, _ lower: Float, _ upper: Float)
    func wheelEnableMotor(_ id: b2JointId, _ flag: Bool)
    func wheelIsMotorEnabled(_ id: b2JointId) -> Bool
    func wheelSetTargetMotorSpeed(_ id: b2JointId, _ v: Float)
    func wheelTargetMotorSpeed(_ id: b2JointId) -> Float
    func wheelSetMaxMotorTorque(_ id: b2JointId, _ v: Float)
    func wheelMaxMotorTorque(_ id: b2JointId) -> Float
    func wheelCurrentMotorTorque(_ id: b2JointId) -> Float
}

/// Physics2D's API.
struct SwiftWeldWheelAPI: WeldWheelAPI {
    func createWorld(_ def: b2WorldDef) -> b2WorldId { b2CreateWorld(def) }
    func destroyWorld(_ worldId: b2WorldId) { b2DestroyWorld(worldId) }
    func step(_ worldId: b2WorldId, _ timeStep: Float, _ subStepCount: Int32) { b2World_Step(worldId, timeStep, subStepCount) }
    func createBody(_ worldId: b2WorldId, _ def: b2BodyDef) -> b2BodyId { b2CreateBody(worldId, def) }
    func setAwake(_ bodyId: b2BodyId, _ awake: Bool) { b2Body_SetAwake(bodyId, awake) }
    func createPolygon(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ polygon: b2Polygon) { _ = b2CreatePolygonShape(bodyId, def, polygon) }
    func createCircle(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ circle: b2Circle) { _ = b2CreateCircleShape(bodyId, def, circle) }
    func createSegment(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ segment: b2Segment) { _ = b2CreateSegmentShape(bodyId, def, segment) }
    func transform(_ bodyId: b2BodyId) -> b2WorldTransform { b2Body_GetTransform(bodyId) }
    func linearVelocity(_ bodyId: b2BodyId) -> b2Vec2 { b2Body_GetLinearVelocity(bodyId) }
    func angularVelocity(_ bodyId: b2BodyId) -> Float { b2Body_GetAngularVelocity(bodyId) }

    func createWeldJoint(_ worldId: b2WorldId, _ def: b2WeldJointDef) -> b2JointId { b2CreateWeldJoint(worldId, def) }
    func createWheelJoint(_ worldId: b2WorldId, _ def: b2WheelJointDef) -> b2JointId { b2CreateWheelJoint(worldId, def) }
    func constraintForce(_ jointId: b2JointId) -> b2Vec2 { b2Joint_GetConstraintForce(jointId) }
    func constraintTorque(_ jointId: b2JointId) -> Float { b2Joint_GetConstraintTorque(jointId) }

    func weldSetLinearHertz(_ id: b2JointId, _ v: Float) { b2WeldJoint_SetLinearHertz(id, v) }
    func weldLinearHertz(_ id: b2JointId) -> Float { b2WeldJoint_GetLinearHertz(id) }
    func weldSetLinearDampingRatio(_ id: b2JointId, _ v: Float) { b2WeldJoint_SetLinearDampingRatio(id, v) }
    func weldLinearDampingRatio(_ id: b2JointId) -> Float { b2WeldJoint_GetLinearDampingRatio(id) }
    func weldSetAngularHertz(_ id: b2JointId, _ v: Float) { b2WeldJoint_SetAngularHertz(id, v) }
    func weldAngularHertz(_ id: b2JointId) -> Float { b2WeldJoint_GetAngularHertz(id) }
    func weldSetAngularDampingRatio(_ id: b2JointId, _ v: Float) { b2WeldJoint_SetAngularDampingRatio(id, v) }
    func weldAngularDampingRatio(_ id: b2JointId) -> Float { b2WeldJoint_GetAngularDampingRatio(id) }

    func wheelEnableSpring(_ id: b2JointId, _ flag: Bool) { b2WheelJoint_EnableSpring(id, flag) }
    func wheelIsSpringEnabled(_ id: b2JointId) -> Bool { b2WheelJoint_IsSpringEnabled(id) }
    func wheelSetSpringHertz(_ id: b2JointId, _ v: Float) { b2WheelJoint_SetSpringHertz(id, v) }
    func wheelSpringHertz(_ id: b2JointId) -> Float { b2WheelJoint_GetSpringHertz(id) }
    func wheelSetSpringDampingRatio(_ id: b2JointId, _ v: Float) { b2WheelJoint_SetSpringDampingRatio(id, v) }
    func wheelSpringDampingRatio(_ id: b2JointId) -> Float { b2WheelJoint_GetSpringDampingRatio(id) }
    func wheelEnableLimit(_ id: b2JointId, _ flag: Bool) { b2WheelJoint_EnableLimit(id, flag) }
    func wheelIsLimitEnabled(_ id: b2JointId) -> Bool { b2WheelJoint_IsLimitEnabled(id) }
    func wheelLowerLimit(_ id: b2JointId) -> Float { b2WheelJoint_GetLowerLimit(id) }
    func wheelUpperLimit(_ id: b2JointId) -> Float { b2WheelJoint_GetUpperLimit(id) }
    func wheelSetLimits(_ id: b2JointId, _ lower: Float, _ upper: Float) { b2WheelJoint_SetLimits(id, lower, upper) }
    func wheelEnableMotor(_ id: b2JointId, _ flag: Bool) { b2WheelJoint_EnableMotor(id, flag) }
    func wheelIsMotorEnabled(_ id: b2JointId) -> Bool { b2WheelJoint_IsMotorEnabled(id) }
    func wheelSetTargetMotorSpeed(_ id: b2JointId, _ v: Float) { b2WheelJoint_SetTargetMotorSpeed(id, v) }
    func wheelTargetMotorSpeed(_ id: b2JointId) -> Float { b2WheelJoint_GetTargetMotorSpeed(id) }
    func wheelSetMaxMotorTorque(_ id: b2JointId, _ v: Float) { b2WheelJoint_SetMaxMotorTorque(id, v) }
    func wheelMaxMotorTorque(_ id: b2JointId) -> Float { b2WheelJoint_GetMaxMotorTorque(id) }
    func wheelCurrentMotorTorque(_ id: b2JointId) -> Float { b2WheelJoint_GetCurrentMotorTorque(id) }
}

// MARK: Scene helpers

private func makeWeldWheelWorld<API: WeldWheelAPI>(_ api: API) -> b2WorldId {
    var def = b2DefaultWorldDef()
    def.gravity = b2Vec2(x: 0, y: -10)
    return api.createWorld(def)
}

private func makeWeldWheelBody<API: WeldWheelAPI>(
    _ api: API, _ worldId: b2WorldId, _ type: b2BodyType, _ x: Float, _ y: Float, _ angle: Float = 0
) -> b2BodyId {
    var def = b2DefaultBodyDef()
    def.type = type
    def.position = b2Vec2(x: x, y: y)
    def.rotation = b2MakeRot(angle)
    return api.createBody(worldId, def)
}

private func traceWeld<API: WeldWheelAPI>(_ api: API, _ trace: inout JointTrace, _ id: b2JointId) {
    trace.add(api.weldLinearHertz(id))
    trace.add(api.weldLinearDampingRatio(id))
    trace.add(api.weldAngularHertz(id))
    trace.add(api.weldAngularDampingRatio(id))
}

private func traceWheel<API: WeldWheelAPI>(_ api: API, _ trace: inout JointTrace, _ id: b2JointId) {
    trace.add(api.wheelIsSpringEnabled(id))
    trace.add(api.wheelSpringHertz(id))
    trace.add(api.wheelSpringDampingRatio(id))
    trace.add(api.wheelIsLimitEnabled(id))
    trace.add(api.wheelLowerLimit(id))
    trace.add(api.wheelUpperLimit(id))
    trace.add(api.wheelIsMotorEnabled(id))
    trace.add(api.wheelTargetMotorSpeed(id))
    trace.add(api.wheelMaxMotorTorque(id))
    trace.add(api.wheelCurrentMotorTorque(id))
}

private func traceBody<API: WeldWheelAPI>(_ api: API, _ trace: inout JointTrace, _ id: b2BodyId) {
    let t = api.transform(id)
    trace.add(t.p.x)
    trace.add(t.p.y)
    trace.add(t.q.c)
    trace.add(t.q.s)
    let v = api.linearVelocity(id)
    trace.add(v.x)
    trace.add(v.y)
    trace.add(api.angularVelocity(id))
}

private func traceReaction<API: WeldWheelAPI>(_ api: API, _ trace: inout JointTrace, _ id: b2JointId) {
    let f = api.constraintForce(id)
    trace.add(f.x)
    trace.add(f.y)
    trace.add(api.constraintTorque(id))
}

// MARK: Setter and getter scenarios

/// Every weld joint setter and getter, awake and asleep.
private func weldAccessorScenario<API: WeldWheelAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWeldWheelWorld(api)
    let ground = makeWeldWheelBody(api, worldId, b2_staticBody, 0, 0)
    let body = makeWeldWheelBody(api, worldId, b2_dynamicBody, 1, 0.5, 0.25)

    var def = b2DefaultWeldJointDef()
    def.base.bodyIdA = ground
    def.base.bodyIdB = body
    def.base.localFrameA = b2Transform(p: b2Vec2(x: 1, y: 0.5), q: b2Rot(c: 0.6, s: 0.8))
    def.linearHertz = 5
    def.linearDampingRatio = 0.7
    def.angularHertz = 2.5
    def.angularDampingRatio = 0.3
    let joint = api.createWeldJoint(worldId, def)
    trace.add(joint)
    traceWeld(api, &trace, joint)

    api.weldSetLinearHertz(joint, 12.5)
    api.weldSetLinearDampingRatio(joint, 1.5)
    api.weldSetAngularHertz(joint, 0.125)
    api.weldSetAngularDampingRatio(joint, 4)
    traceWeld(api, &trace, joint)

    // rigid
    api.weldSetLinearHertz(joint, 0)
    api.weldSetLinearDampingRatio(joint, 0)
    api.weldSetAngularHertz(joint, 0)
    api.weldSetAngularDampingRatio(joint, 0)
    traceWeld(api, &trace, joint)

    // in a sleeping solver set
    api.setAwake(body, false)
    api.weldSetLinearHertz(joint, 3)
    api.weldSetAngularDampingRatio(joint, 0.875)
    traceWeld(api, &trace, joint)

    // between two dynamic bodies, the second joint in the world
    let other = makeWeldWheelBody(api, worldId, b2_dynamicBody, 2, 0.5)
    var def2 = b2DefaultWeldJointDef()
    def2.base.bodyIdA = body
    def2.base.bodyIdB = other
    let joint2 = api.createWeldJoint(worldId, def2)
    trace.add(joint2)
    traceWeld(api, &trace, joint2)
    api.weldSetAngularHertz(joint2, 7)
    traceWeld(api, &trace, joint2)
    traceWeld(api, &trace, joint)

    api.destroyWorld(worldId)
    return trace
}

/// Every wheel joint setter and getter, awake and asleep.
private func wheelAccessorScenario<API: WeldWheelAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWeldWheelWorld(api)
    let chassis = makeWeldWheelBody(api, worldId, b2_dynamicBody, 0, 1)
    let wheel = makeWeldWheelBody(api, worldId, b2_dynamicBody, 1, 0.5)

    var def = b2DefaultWheelJointDef()
    def.base.bodyIdA = chassis
    def.base.bodyIdB = wheel
    def.base.localFrameA = b2Transform(p: b2Vec2(x: 1, y: -0.5), q: b2MakeRot(0.5 * B2_PI))
    def.enableSpring = true
    def.hertz = 4
    def.dampingRatio = 0.7
    def.enableLimit = true
    def.lowerTranslation = -0.25
    def.upperTranslation = 0.25
    def.enableMotor = true
    def.maxMotorTorque = 10
    def.motorSpeed = 3
    let joint = api.createWheelJoint(worldId, def)
    trace.add(joint)
    traceWheel(api, &trace, joint)

    // the same values, then flips
    api.wheelEnableSpring(joint, true)
    api.wheelEnableLimit(joint, true)
    api.wheelEnableMotor(joint, true)
    traceWheel(api, &trace, joint)
    api.wheelEnableSpring(joint, false)
    api.wheelEnableLimit(joint, false)
    api.wheelEnableMotor(joint, false)
    traceWheel(api, &trace, joint)

    api.wheelSetSpringHertz(joint, 7.5)
    api.wheelSetSpringDampingRatio(joint, 0.125)
    api.wheelSetLimits(joint, -1.5, 0.75)
    api.wheelSetTargetMotorSpeed(joint, -2.25)
    api.wheelSetMaxMotorTorque(joint, 0.5)
    traceWheel(api, &trace, joint)

    // an empty range
    api.wheelSetLimits(joint, 0.375, 0.375)
    api.wheelEnableLimit(joint, true)
    api.wheelEnableMotor(joint, true)
    api.wheelEnableSpring(joint, true)
    traceWheel(api, &trace, joint)

    // in a sleeping solver set
    api.setAwake(chassis, false)
    api.wheelSetSpringHertz(joint, 0)
    api.wheelSetLimits(joint, -2, 3)
    api.wheelSetTargetMotorSpeed(joint, 9)
    api.wheelEnableMotor(joint, false)
    traceWheel(api, &trace, joint)

    api.destroyWorld(worldId)
    return trace
}

// MARK: Simulation scenarios

/// A beam of two boxes welded to the ground and to each other, sagging
/// under gravity. `soft` gives the weld to the ground a linear and angular
/// spring; otherwise both welds are rigid.
private func weldSimulationScenario<API: WeldWheelAPI>(_ api: API, soft: Bool) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWeldWheelWorld(api)
    let ground = makeWeldWheelBody(api, worldId, b2_staticBody, 0, 0)
    let shapeDef = b2DefaultShapeDef()
    api.createSegment(ground, shapeDef, b2Segment(point1: b2Vec2(x: -20, y: 0), point2: b2Vec2(x: 20, y: 0)))

    let box = b2MakeBox(0.5, 0.125)
    let b1 = makeWeldWheelBody(api, worldId, b2_dynamicBody, 0.5, 5)
    api.createPolygon(b1, shapeDef, box)
    let b2 = makeWeldWheelBody(api, worldId, b2_dynamicBody, 1.5, 5, 0.125)
    api.createPolygon(b2, shapeDef, box)

    var def = b2DefaultWeldJointDef()
    def.base.bodyIdA = ground
    def.base.bodyIdB = b1
    def.base.localFrameA = b2Transform(p: b2Vec2(x: 0, y: 5), q: b2Rot(c: 1, s: 0))
    def.base.localFrameB = b2Transform(p: b2Vec2(x: -0.5, y: 0), q: b2Rot(c: 1, s: 0))
    if soft {
        def.linearHertz = 5
        def.linearDampingRatio = 0.5
        def.angularHertz = 3
        def.angularDampingRatio = 0.25
    }
    let j1 = api.createWeldJoint(worldId, def)

    var def2 = b2DefaultWeldJointDef()
    def2.base.bodyIdA = b1
    def2.base.bodyIdB = b2
    def2.base.localFrameA = b2Transform(p: b2Vec2(x: 0.5, y: 0), q: b2Rot(c: 1, s: 0))
    def2.base.localFrameB = b2Transform(p: b2Vec2(x: -0.5, y: 0), q: b2Rot(c: 1, s: 0))
    def2.base.constraintHertz = 30
    def2.base.constraintDampingRatio = 2
    let j2 = api.createWeldJoint(worldId, def2)

    for i in 0 ..< 90 {
        if i == 45 {
            // retune mid-run
            api.weldSetAngularHertz(j2, soft ? 0 : 8)
            api.weldSetLinearHertz(j2, soft ? 0 : 6)
            api.weldSetLinearDampingRatio(j2, 0.75)
        }
        api.step(worldId, 1.0 / 60.0, 4)
        traceBody(api, &trace, b1)
        traceBody(api, &trace, b2)
        traceReaction(api, &trace, j1)
        traceReaction(api, &trace, j2)
        traceWeld(api, &trace, j1)
        traceWeld(api, &trace, j2)
    }

    api.destroyWorld(worldId)
    return trace
}

/// A simple car: a box chassis on two circle wheels with sprung, limited,
/// motorized wheel joints, driving over bumpy ground.
private func carScenario<API: WeldWheelAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWeldWheelWorld(api)
    let ground = makeWeldWheelBody(api, worldId, b2_staticBody, 0, 0)
    var groundShape = b2DefaultShapeDef()
    groundShape.material.friction = 0.8
    api.createSegment(ground, groundShape, b2Segment(point1: b2Vec2(x: -20, y: 0), point2: b2Vec2(x: 60, y: 0)))
    for k in 0 ..< 6 {
        let x = 4 + 3 * Float(k)
        api.createPolygon(ground, groundShape, b2MakeOffsetBox(0.5, 0.125, b2Vec2(x: x, y: 0), b2MakeRot(0.25)))
    }

    var chassisShape = b2DefaultShapeDef()
    chassisShape.density = 1
    let chassis = makeWeldWheelBody(api, worldId, b2_dynamicBody, 0, 1)
    api.createPolygon(chassis, chassisShape, b2MakeBox(1.5, 0.25))

    var wheelShape = b2DefaultShapeDef()
    wheelShape.density = 2
    wheelShape.material.friction = 1.5
    let circle = b2Circle(center: b2Vec2(), radius: 0.4)
    let rear = makeWeldWheelBody(api, worldId, b2_dynamicBody, -1, 0.4)
    api.createCircle(rear, wheelShape, circle)
    let front = makeWeldWheelBody(api, worldId, b2_dynamicBody, 1, 0.4)
    api.createCircle(front, wheelShape, circle)

    func wheelDef(_ wheel: b2BodyId, _ x: Float) -> b2WheelJointDef {
        var def = b2DefaultWheelJointDef()
        def.base.bodyIdA = chassis
        def.base.bodyIdB = wheel
        def.base.localFrameA = b2Transform(p: b2Vec2(x: x, y: -0.6), q: b2MakeRot(0.5 * B2_PI))
        def.enableSpring = true
        def.hertz = 5
        def.dampingRatio = 0.7
        def.enableLimit = true
        def.lowerTranslation = -0.25
        def.upperTranslation = 0.25
        def.enableMotor = true
        def.maxMotorTorque = 20
        def.motorSpeed = 0
        return def
    }
    let rearJoint = api.createWheelJoint(worldId, wheelDef(rear, -1))
    let frontJoint = api.createWheelJoint(worldId, wheelDef(front, 1))

    for i in 0 ..< 180 {
        switch i {
        case 20:
            api.wheelSetTargetMotorSpeed(rearJoint, -8)
            api.wheelSetTargetMotorSpeed(frontJoint, -8)
        case 80:
            // free-wheel the front, stiffen the rear
            api.wheelEnableMotor(frontJoint, false)
            api.wheelSetSpringHertz(rearJoint, 9)
            api.wheelSetLimits(rearJoint, -0.0625, 0.0625)
        case 120:
            // brake, and drop the spring and limits
            api.wheelEnableMotor(frontJoint, true)
            api.wheelSetTargetMotorSpeed(rearJoint, 0)
            api.wheelSetTargetMotorSpeed(frontJoint, 0)
            api.wheelSetMaxMotorTorque(rearJoint, 50)
            api.wheelEnableSpring(frontJoint, false)
            api.wheelEnableLimit(frontJoint, false)
        default:
            break
        }
        api.step(worldId, 1.0 / 60.0, 4)
        traceBody(api, &trace, chassis)
        traceBody(api, &trace, rear)
        traceBody(api, &trace, front)
        traceReaction(api, &trace, rearJoint)
        traceReaction(api, &trace, frontJoint)
        traceWheel(api, &trace, rearJoint)
        traceWheel(api, &trace, frontJoint)
    }

    api.destroyWorld(worldId)
    return trace
}

/// A wheel joint between a static body and a dynamic one with a fixed
/// rotation, which skips the motor, held at its upper limit by gravity.
private func fixedRotationWheelScenario<API: WeldWheelAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeWeldWheelWorld(api)
    let ground = makeWeldWheelBody(api, worldId, b2_staticBody, 0, 0)

    var bodyDef = b2DefaultBodyDef()
    bodyDef.type = b2_dynamicBody
    bodyDef.position = b2Vec2(x: 0, y: 2)
    bodyDef.motionLocks.angularZ = true
    let slider = api.createBody(worldId, bodyDef)
    api.createPolygon(slider, b2DefaultShapeDef(), b2MakeBox(0.25, 0.25))

    var def = b2DefaultWheelJointDef()
    def.base.bodyIdA = ground
    def.base.bodyIdB = slider
    def.base.localFrameA = b2Transform(p: b2Vec2(x: 0, y: 2), q: b2MakeRot(0.375 * B2_PI))
    def.enableSpring = false
    def.enableLimit = true
    def.lowerTranslation = -0.5
    def.upperTranslation = 0.5
    def.enableMotor = true
    def.maxMotorTorque = 100
    def.motorSpeed = 4
    let joint = api.createWheelJoint(worldId, def)

    for _ in 0 ..< 60 {
        api.step(worldId, 1.0 / 60.0, 4)
        traceBody(api, &trace, slider)
        traceReaction(api, &trace, joint)
        traceWheel(api, &trace, joint)
    }

    api.destroyWorld(worldId)
    return trace
}

// MARK: Tests

extension WorldSuites {

@Suite struct WeldWheelJointTests {

    @Test()
    func weldSettersAndGettersAreBox2Ds() {
        #expect(weldAccessorScenario(SwiftWeldWheelAPI()) == weldAccessorScenario(C.WeldWheelOracle()))
    }

    @Test()
    func wheelSettersAndGettersAreBox2Ds() {
        #expect(wheelAccessorScenario(SwiftWeldWheelAPI()) == wheelAccessorScenario(C.WeldWheelOracle()))
    }

    @Test()
    func softWeldStepsAsBox2D() {
        #expect(weldSimulationScenario(SwiftWeldWheelAPI(), soft: true) == weldSimulationScenario(C.WeldWheelOracle(), soft: true))
    }

    @Test()
    func rigidWeldStepsAsBox2D() {
        #expect(weldSimulationScenario(SwiftWeldWheelAPI(), soft: false) == weldSimulationScenario(C.WeldWheelOracle(), soft: false))
    }

    @Test()
    func carStepsAsBox2D() {
        #expect(carScenario(SwiftWeldWheelAPI()) == carScenario(C.WeldWheelOracle()))
    }

    @Test()
    func fixedRotationWheelStepsAsBox2D() {
        #expect(fixedRotationWheelScenario(SwiftWeldWheelAPI()) == fixedRotationWheelScenario(C.WeldWheelOracle()))
    }
}
}
