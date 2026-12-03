//
//  JointSolverTests+Revolute.swift
//  Physics2DTests
//
//  The revolute and prismatic joints, the joint dispatch (constraint force
//  and torque, drawing) and `b2World_Draw`, against Box2D's: each scenario
//  runs once on Physics2D and once on Box2D's C library through
//  `RevolutePrismaticAPI`, and the traces must be the same bits. The scenarios that
//  step the world wait for the merged solver.
//

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif
import Testing
@testable import Physics2D

/// The revolute and prismatic API, the constraint force and torque, the
/// step and drawing, over Physics2D's types. Box2D's C library conforms in
/// Oracle+RevolutePrismatic.swift.
protocol RevolutePrismaticAPI: JointAPI {
    func step(_ worldId: b2WorldId, _ timeStep: Float, _ subStepCount: Int32)
    func enableWarmStarting(_ worldId: b2WorldId, _ flag: Bool)
    func jointEventCount(_ worldId: b2WorldId) -> Int32

    func createCircle(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ circle: b2Circle) -> b2ShapeId
    func createCapsule(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ capsule: b2Capsule) -> b2ShapeId
    func createPolygon(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ polygon: b2Polygon) -> b2ShapeId
    func createSegment(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ segment: b2Segment) -> b2ShapeId
    func createChain(_ bodyId: b2BodyId, _ def: b2ChainDef) -> b2ChainId

    func setName(_ bodyId: b2BodyId, _ name: String)
    func setBullet(_ bodyId: b2BodyId, _ flag: Bool)
    func setLinearVelocity(_ bodyId: b2BodyId, _ v: b2Vec2)
    func setAngularVelocity(_ bodyId: b2BodyId, _ w: Float)
    func transform(_ bodyId: b2BodyId) -> b2Transform
    func linearVelocity(_ bodyId: b2BodyId) -> b2Vec2
    func angularVelocity(_ bodyId: b2BodyId) -> Float

    func constraintForce(_ jointId: b2JointId) -> b2Vec2
    func constraintTorque(_ jointId: b2JointId) -> Float

    func revoluteEnableSpring(_ id: b2JointId, _ flag: Bool)
    func revoluteIsSpringEnabled(_ id: b2JointId) -> Bool
    func revoluteSetSpringHertz(_ id: b2JointId, _ value: Float)
    func revoluteGetSpringHertz(_ id: b2JointId) -> Float
    func revoluteSetSpringDampingRatio(_ id: b2JointId, _ value: Float)
    func revoluteGetSpringDampingRatio(_ id: b2JointId) -> Float
    func revoluteSetTargetAngle(_ id: b2JointId, _ value: Float)
    func revoluteGetTargetAngle(_ id: b2JointId) -> Float
    func revoluteEnableLimit(_ id: b2JointId, _ flag: Bool)
    func revoluteIsLimitEnabled(_ id: b2JointId) -> Bool
    func revoluteGetLowerLimit(_ id: b2JointId) -> Float
    func revoluteGetUpperLimit(_ id: b2JointId) -> Float
    func revoluteSetLimits(_ id: b2JointId, _ lower: Float, _ upper: Float)
    func revoluteEnableMotor(_ id: b2JointId, _ flag: Bool)
    func revoluteIsMotorEnabled(_ id: b2JointId) -> Bool
    func revoluteSetTargetMotorSpeed(_ id: b2JointId, _ value: Float)
    func revoluteGetTargetMotorSpeed(_ id: b2JointId) -> Float
    func revoluteSetMaxMotorTorque(_ id: b2JointId, _ value: Float)
    func revoluteGetMaxMotorTorque(_ id: b2JointId) -> Float
    func revoluteGetCurrentAngle(_ id: b2JointId) -> Float
    func revoluteGetCurrentSpeed(_ id: b2JointId) -> Float
    func revoluteGetCurrentMotorTorque(_ id: b2JointId) -> Float

    func prismaticEnableSpring(_ id: b2JointId, _ flag: Bool)
    func prismaticIsSpringEnabled(_ id: b2JointId) -> Bool
    func prismaticSetSpringHertz(_ id: b2JointId, _ value: Float)
    func prismaticGetSpringHertz(_ id: b2JointId) -> Float
    func prismaticSetSpringDampingRatio(_ id: b2JointId, _ value: Float)
    func prismaticGetSpringDampingRatio(_ id: b2JointId) -> Float
    func prismaticSetTargetTranslation(_ id: b2JointId, _ value: Float)
    func prismaticGetTargetTranslation(_ id: b2JointId) -> Float
    func prismaticEnableLimit(_ id: b2JointId, _ flag: Bool)
    func prismaticIsLimitEnabled(_ id: b2JointId) -> Bool
    func prismaticGetLowerLimit(_ id: b2JointId) -> Float
    func prismaticGetUpperLimit(_ id: b2JointId) -> Float
    func prismaticSetLimits(_ id: b2JointId, _ lower: Float, _ upper: Float)
    func prismaticEnableMotor(_ id: b2JointId, _ flag: Bool)
    func prismaticIsMotorEnabled(_ id: b2JointId) -> Bool
    func prismaticSetTargetMotorSpeed(_ id: b2JointId, _ value: Float)
    func prismaticGetTargetMotorSpeed(_ id: b2JointId) -> Float
    func prismaticSetMaxMotorForce(_ id: b2JointId, _ value: Float)
    func prismaticGetMaxMotorForce(_ id: b2JointId) -> Float
    func prismaticGetCurrentTranslation(_ id: b2JointId) -> Float
    func prismaticGetCurrentSpeed(_ id: b2JointId) -> Float
    func prismaticGetCurrentMotorForce(_ id: b2JointId) -> Float

    /// `b2World_Draw` with `options`' flags, bounds and scales, recording
    /// every callback into `trace`.
    func draw(_ worldId: b2WorldId, _ options: b2DebugDraw, _ trace: inout JointTrace)
}

extension SwiftJointAPI: RevolutePrismaticAPI {
    func step(_ worldId: b2WorldId, _ timeStep: Float, _ subStepCount: Int32) { b2World_Step(worldId, timeStep, subStepCount) }
    func enableWarmStarting(_ worldId: b2WorldId, _ flag: Bool) { b2World_EnableWarmStarting(worldId, flag) }
    func jointEventCount(_ worldId: b2WorldId) -> Int32 { b2World_GetJointEvents(worldId).count }

    func createCircle(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ circle: b2Circle) -> b2ShapeId { b2CreateCircleShape(bodyId, def, circle) }
    func createCapsule(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ capsule: b2Capsule) -> b2ShapeId { b2CreateCapsuleShape(bodyId, def, capsule) }
    func createPolygon(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ polygon: b2Polygon) -> b2ShapeId { b2CreatePolygonShape(bodyId, def, polygon) }
    func createSegment(_ bodyId: b2BodyId, _ def: b2ShapeDef, _ segment: b2Segment) -> b2ShapeId { b2CreateSegmentShape(bodyId, def, segment) }
    func createChain(_ bodyId: b2BodyId, _ def: b2ChainDef) -> b2ChainId { b2CreateChain(bodyId, def) }

    func setName(_ bodyId: b2BodyId, _ name: String) { b2Body_SetName(bodyId, name) }
    func setBullet(_ bodyId: b2BodyId, _ flag: Bool) { b2Body_SetBullet(bodyId, flag) }
    func setLinearVelocity(_ bodyId: b2BodyId, _ v: b2Vec2) { b2Body_SetLinearVelocity(bodyId, v) }
    func setAngularVelocity(_ bodyId: b2BodyId, _ w: Float) { b2Body_SetAngularVelocity(bodyId, w) }
    func transform(_ bodyId: b2BodyId) -> b2Transform { b2Body_GetTransform(bodyId) }
    func linearVelocity(_ bodyId: b2BodyId) -> b2Vec2 { b2Body_GetLinearVelocity(bodyId) }
    func angularVelocity(_ bodyId: b2BodyId) -> Float { b2Body_GetAngularVelocity(bodyId) }

    func constraintForce(_ jointId: b2JointId) -> b2Vec2 { b2Joint_GetConstraintForce(jointId) }
    func constraintTorque(_ jointId: b2JointId) -> Float { b2Joint_GetConstraintTorque(jointId) }

    func revoluteEnableSpring(_ id: b2JointId, _ flag: Bool) { b2RevoluteJoint_EnableSpring(id, flag) }
    func revoluteIsSpringEnabled(_ id: b2JointId) -> Bool { b2RevoluteJoint_IsSpringEnabled(id) }
    func revoluteSetSpringHertz(_ id: b2JointId, _ value: Float) { b2RevoluteJoint_SetSpringHertz(id, value) }
    func revoluteGetSpringHertz(_ id: b2JointId) -> Float { b2RevoluteJoint_GetSpringHertz(id) }
    func revoluteSetSpringDampingRatio(_ id: b2JointId, _ value: Float) { b2RevoluteJoint_SetSpringDampingRatio(id, value) }
    func revoluteGetSpringDampingRatio(_ id: b2JointId) -> Float { b2RevoluteJoint_GetSpringDampingRatio(id) }
    func revoluteSetTargetAngle(_ id: b2JointId, _ value: Float) { b2RevoluteJoint_SetTargetAngle(id, value) }
    func revoluteGetTargetAngle(_ id: b2JointId) -> Float { b2RevoluteJoint_GetTargetAngle(id) }
    func revoluteEnableLimit(_ id: b2JointId, _ flag: Bool) { b2RevoluteJoint_EnableLimit(id, flag) }
    func revoluteIsLimitEnabled(_ id: b2JointId) -> Bool { b2RevoluteJoint_IsLimitEnabled(id) }
    func revoluteGetLowerLimit(_ id: b2JointId) -> Float { b2RevoluteJoint_GetLowerLimit(id) }
    func revoluteGetUpperLimit(_ id: b2JointId) -> Float { b2RevoluteJoint_GetUpperLimit(id) }
    func revoluteSetLimits(_ id: b2JointId, _ lower: Float, _ upper: Float) { b2RevoluteJoint_SetLimits(id, lower, upper) }
    func revoluteEnableMotor(_ id: b2JointId, _ flag: Bool) { b2RevoluteJoint_EnableMotor(id, flag) }
    func revoluteIsMotorEnabled(_ id: b2JointId) -> Bool { b2RevoluteJoint_IsMotorEnabled(id) }
    func revoluteSetTargetMotorSpeed(_ id: b2JointId, _ value: Float) { b2RevoluteJoint_SetTargetMotorSpeed(id, value) }
    func revoluteGetTargetMotorSpeed(_ id: b2JointId) -> Float { b2RevoluteJoint_GetTargetMotorSpeed(id) }
    func revoluteSetMaxMotorTorque(_ id: b2JointId, _ value: Float) { b2RevoluteJoint_SetMaxMotorTorque(id, value) }
    func revoluteGetMaxMotorTorque(_ id: b2JointId) -> Float { b2RevoluteJoint_GetMaxMotorTorque(id) }
    func revoluteGetCurrentAngle(_ id: b2JointId) -> Float { b2RevoluteJoint_GetCurrentAngle(id) }
    func revoluteGetCurrentSpeed(_ id: b2JointId) -> Float { b2RevoluteJoint_GetCurrentSpeed(id) }
    func revoluteGetCurrentMotorTorque(_ id: b2JointId) -> Float { b2RevoluteJoint_GetCurrentMotorTorque(id) }

    func prismaticEnableSpring(_ id: b2JointId, _ flag: Bool) { b2PrismaticJoint_EnableSpring(id, flag) }
    func prismaticIsSpringEnabled(_ id: b2JointId) -> Bool { b2PrismaticJoint_IsSpringEnabled(id) }
    func prismaticSetSpringHertz(_ id: b2JointId, _ value: Float) { b2PrismaticJoint_SetSpringHertz(id, value) }
    func prismaticGetSpringHertz(_ id: b2JointId) -> Float { b2PrismaticJoint_GetSpringHertz(id) }
    func prismaticSetSpringDampingRatio(_ id: b2JointId, _ value: Float) { b2PrismaticJoint_SetSpringDampingRatio(id, value) }
    func prismaticGetSpringDampingRatio(_ id: b2JointId) -> Float { b2PrismaticJoint_GetSpringDampingRatio(id) }
    func prismaticSetTargetTranslation(_ id: b2JointId, _ value: Float) { b2PrismaticJoint_SetTargetTranslation(id, value) }
    func prismaticGetTargetTranslation(_ id: b2JointId) -> Float { b2PrismaticJoint_GetTargetTranslation(id) }
    func prismaticEnableLimit(_ id: b2JointId, _ flag: Bool) { b2PrismaticJoint_EnableLimit(id, flag) }
    func prismaticIsLimitEnabled(_ id: b2JointId) -> Bool { b2PrismaticJoint_IsLimitEnabled(id) }
    func prismaticGetLowerLimit(_ id: b2JointId) -> Float { b2PrismaticJoint_GetLowerLimit(id) }
    func prismaticGetUpperLimit(_ id: b2JointId) -> Float { b2PrismaticJoint_GetUpperLimit(id) }
    func prismaticSetLimits(_ id: b2JointId, _ lower: Float, _ upper: Float) { b2PrismaticJoint_SetLimits(id, lower, upper) }
    func prismaticEnableMotor(_ id: b2JointId, _ flag: Bool) { b2PrismaticJoint_EnableMotor(id, flag) }
    func prismaticIsMotorEnabled(_ id: b2JointId) -> Bool { b2PrismaticJoint_IsMotorEnabled(id) }
    func prismaticSetTargetMotorSpeed(_ id: b2JointId, _ value: Float) { b2PrismaticJoint_SetTargetMotorSpeed(id, value) }
    func prismaticGetTargetMotorSpeed(_ id: b2JointId) -> Float { b2PrismaticJoint_GetTargetMotorSpeed(id) }
    func prismaticSetMaxMotorForce(_ id: b2JointId, _ value: Float) { b2PrismaticJoint_SetMaxMotorForce(id, value) }
    func prismaticGetMaxMotorForce(_ id: b2JointId) -> Float { b2PrismaticJoint_GetMaxMotorForce(id) }
    func prismaticGetCurrentTranslation(_ id: b2JointId) -> Float { b2PrismaticJoint_GetCurrentTranslation(id) }
    func prismaticGetCurrentSpeed(_ id: b2JointId) -> Float { b2PrismaticJoint_GetCurrentSpeed(id) }
    func prismaticGetCurrentMotorForce(_ id: b2JointId) -> Float { b2PrismaticJoint_GetCurrentMotorForce(id) }

    func draw(_ worldId: b2WorldId, _ options: b2DebugDraw, _ trace: inout JointTrace) {
        var draw = options
        draw.DrawPolygonFcn = { transform, vertices, count, color, context in
            recordDrawPolygon(context, 1, transform, UnsafeRawPointer(vertices), count, 0, color.rawValue)
        }
        draw.DrawSolidPolygonFcn = { transform, vertices, count, radius, color, context in
            recordDrawPolygon(context, 2, transform, UnsafeRawPointer(vertices), count, radius, color.rawValue)
        }
        draw.DrawCircleFcn = { center, radius, color, context in
            recordDraw(context, 3, [center.x, center.y, radius], color.rawValue)
        }
        draw.DrawSolidCircleFcn = { transform, center, radius, color, context in
            recordDraw(context, 4, [transform.p.x, transform.p.y, transform.q.c, transform.q.s, center.x, center.y, radius], color.rawValue)
        }
        draw.DrawSolidCapsuleFcn = { p1, p2, radius, color, context in
            recordDraw(context, 5, [p1.x, p1.y, p2.x, p2.y, radius], color.rawValue)
        }
        draw.DrawLineFcn = { p1, p2, color, context in
            recordDraw(context, 6, [p1.x, p1.y, p2.x, p2.y], color.rawValue)
        }
        draw.DrawTransformFcn = { transform, context in
            recordDraw(context, 7, [transform.p.x, transform.p.y, transform.q.c, transform.q.s], nil)
        }
        draw.DrawPointFcn = { p, size, color, context in
            recordDraw(context, 8, [p.x, p.y, size], color.rawValue)
        }
        draw.DrawStringFcn = { p, s, color, context in
            recordDraw(context, 9, [p.x, p.y], color.rawValue, s)
        }
        draw.DrawBoundsFcn = { aabb, color, context in
            recordDraw(context, 10, [aabb.lowerBound.x, aabb.lowerBound.y, aabb.upperBound.x, aabb.upperBound.y], color.rawValue)
        }

        withUnsafeMutablePointer(to: &trace) { trace in
            draw.context = UnsafeMutableRawPointer(trace)
            b2World_Draw(worldId, &draw)
        }
    }
}

// MARK: Draw recording

/// Records a draw callback into the `JointTrace` its context points to: a
/// tag naming the callback, its floats by their bits, its color, and its
/// string's bytes.
func recordDraw(_ context: UnsafeMutableRawPointer?, _ tag: Int32, _ values: [Float], _ color: UInt32?, _ text: UnsafePointer<CChar>? = nil) {
    let trace = context!.assumingMemoryBound(to: JointTrace.self)
    trace.pointee.add(tag)
    for value in values {
        trace.pointee.add(value)
    }
    if let color {
        trace.pointee.add(color)
    }
    if let text {
        var p = text
        while p.pointee != 0 {
            trace.pointee.add(Int32(p.pointee))
            p += 1
        }
        trace.pointee.add(Int32(-1))
    }
}

/// Records a polygon callback: the transform, the vertices, the radius and the color.
func recordDrawPolygon(
    _ context: UnsafeMutableRawPointer?, _ tag: Int32, _ transform: b2Transform, _ vertices: UnsafeRawPointer?, _ count: Int32,
    _ radius: Float, _ color: UInt32
) {
    var values = [transform.p.x, transform.p.y, transform.q.c, transform.q.s, Float(count)]
    let floats = vertices!.assumingMemoryBound(to: Float.self)
    for i in 0 ..< 2 * Int(count) {
        values.append(floats[i])
    }
    values.append(radius)
    recordDraw(context, tag, values, color)
}

/// Draw options: Box2D's defaults with the given flags set.
private func drawOptions(
    shapes: Bool = true, joints: Bool = false, jointExtras: Bool = false, bounds: Bool = false, mass: Bool = false,
    names: Bool = false, chainNormals: Bool = false, islands: Bool = false, graphColors: Bool = false,
    contacts: Bool = false, anchorA: Bool = false, normals: Bool = false, forces: Bool = false, features: Bool = false,
    friction: Bool = false, jointScale: Float = 1, forceScale: Float = 1, drawingBounds: b2AABB? = nil
) -> b2DebugDraw {
    var draw = b2DefaultDebugDraw()
    draw.drawShapes = shapes
    draw.drawJoints = joints
    draw.drawJointExtras = jointExtras
    draw.drawBounds = bounds
    draw.drawMass = mass
    draw.drawBodyNames = names
    draw.drawChainNormals = chainNormals
    draw.drawIslands = islands
    draw.drawGraphColors = graphColors
    draw.drawContacts = contacts
    draw.drawAnchorA = anchorA
    draw.drawContactNormals = normals
    draw.drawContactForces = forces
    draw.drawContactFeatures = features
    draw.drawFrictionForces = friction
    draw.jointScale = jointScale
    draw.forceScale = forceScale
    if let drawingBounds {
        draw.drawingBounds = drawingBounds
    }
    return draw
}

private func box(_ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float) -> b2AABB {
    b2AABB(lowerBound: b2Vec2(x: x0, y: y0), upperBound: b2Vec2(x: x1, y: y1))
}

// MARK: Scene building

private func makeRevolutePrismaticWorld<API: RevolutePrismaticAPI>(_ api: API) -> b2WorldId {
    var def = b2DefaultWorldDef()
    def.gravity = b2Vec2(x: 0, y: -10)
    return api.createWorld(def)
}

private func makeRevolutePrismaticBody<API: RevolutePrismaticAPI>(
    _ api: API, _ worldId: b2WorldId, _ type: b2BodyType, _ x: Float, _ y: Float, _ angle: Float = 0
) -> b2BodyId {
    var def = b2DefaultBodyDef()
    def.type = type
    def.position = b2Vec2(x: x, y: y)
    def.rotation = b2MakeRot(angle)
    return api.createBody(worldId, def)
}

/// A body with a box on it.
private func makeBoxBody<API: RevolutePrismaticAPI>(
    _ api: API, _ worldId: b2WorldId, _ type: b2BodyType, _ x: Float, _ y: Float, _ angle: Float = 0, halfWidth: Float = 0.5,
    halfHeight: Float = 0.25
) -> b2BodyId {
    let body = makeRevolutePrismaticBody(api, worldId, type, x, y, angle)
    _ = api.createPolygon(body, b2DefaultShapeDef(), b2MakeBox(halfWidth, halfHeight))
    return body
}

private func revoluteDef(_ a: b2BodyId, _ b: b2BodyId, _ frameA: b2Transform, _ frameB: b2Transform) -> b2RevoluteJointDef {
    var def = b2DefaultRevoluteJointDef()
    def.base.bodyIdA = a
    def.base.bodyIdB = b
    def.base.localFrameA = frameA
    def.base.localFrameB = frameB
    return def
}

private func prismaticDef(_ a: b2BodyId, _ b: b2BodyId, _ frameA: b2Transform, _ frameB: b2Transform) -> b2PrismaticJointDef {
    var def = b2DefaultPrismaticJointDef()
    def.base.bodyIdA = a
    def.base.bodyIdB = b
    def.base.localFrameA = frameA
    def.base.localFrameB = frameB
    return def
}

private func frame(_ x: Float, _ y: Float, _ angle: Float = 0) -> b2Transform {
    b2Transform(p: b2Vec2(x: x, y: y), q: b2MakeRot(angle))
}

// MARK: Tracing

private func traceRevolute<API: RevolutePrismaticAPI>(_ api: API, _ trace: inout JointTrace, _ id: b2JointId) {
    trace.add(api.revoluteIsSpringEnabled(id))
    trace.add(api.revoluteGetSpringHertz(id))
    trace.add(api.revoluteGetSpringDampingRatio(id))
    trace.add(api.revoluteGetTargetAngle(id))
    trace.add(api.revoluteIsLimitEnabled(id))
    trace.add(api.revoluteGetLowerLimit(id))
    trace.add(api.revoluteGetUpperLimit(id))
    trace.add(api.revoluteIsMotorEnabled(id))
    trace.add(api.revoluteGetTargetMotorSpeed(id))
    trace.add(api.revoluteGetMaxMotorTorque(id))
    trace.add(api.revoluteGetCurrentAngle(id))
    trace.add(api.revoluteGetCurrentSpeed(id))
    trace.add(api.revoluteGetCurrentMotorTorque(id))
    traceConstraint(api, &trace, id)
}

private func tracePrismatic<API: RevolutePrismaticAPI>(_ api: API, _ trace: inout JointTrace, _ id: b2JointId) {
    trace.add(api.prismaticIsSpringEnabled(id))
    trace.add(api.prismaticGetSpringHertz(id))
    trace.add(api.prismaticGetSpringDampingRatio(id))
    trace.add(api.prismaticGetTargetTranslation(id))
    trace.add(api.prismaticIsLimitEnabled(id))
    trace.add(api.prismaticGetLowerLimit(id))
    trace.add(api.prismaticGetUpperLimit(id))
    trace.add(api.prismaticIsMotorEnabled(id))
    trace.add(api.prismaticGetTargetMotorSpeed(id))
    trace.add(api.prismaticGetMaxMotorForce(id))
    trace.add(api.prismaticGetCurrentTranslation(id))
    trace.add(api.prismaticGetCurrentSpeed(id))
    trace.add(api.prismaticGetCurrentMotorForce(id))
    traceConstraint(api, &trace, id)
}

private func traceConstraint<API: RevolutePrismaticAPI>(_ api: API, _ trace: inout JointTrace, _ id: b2JointId) {
    let force = api.constraintForce(id)
    trace.add(force.x)
    trace.add(force.y)
    trace.add(api.constraintTorque(id))
    trace.add(api.linearSeparation(id))
    trace.add(api.angularSeparation(id))
}

private func traceBody<API: RevolutePrismaticAPI>(_ api: API, _ trace: inout JointTrace, _ id: b2BodyId) {
    trace.add(api.transform(id))
    let v = api.linearVelocity(id)
    trace.add(v.x)
    trace.add(v.y)
    trace.add(api.angularVelocity(id))
    trace.add(api.isAwake(id))
}

// MARK: Scenarios

/// Every revolute and prismatic setter and getter, on awake, sleeping and
/// static-attached joints, without stepping.
func revolutePrismaticAPIScenario<API: RevolutePrismaticAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeRevolutePrismaticWorld(api)
    let ground = makeBoxBody(api, worldId, b2_staticBody, 0, 0, halfWidth: 10)
    let a = makeBoxBody(api, worldId, b2_dynamicBody, 1, 2, 0.3)
    let b = makeBoxBody(api, worldId, b2_dynamicBody, 3, 2.5, -0.7)
    let s = makeBoxBody(api, worldId, b2_dynamicBody, -3, 1, 1.1)

    var rdef = revoluteDef(ground, a, frame(1, 1.5, 0.2), frame(-0.25, 0.5, -0.4))
    rdef.enableSpring = true
    rdef.hertz = 3
    rdef.dampingRatio = 0.4
    rdef.targetAngle = 0.5
    rdef.enableLimit = true
    rdef.lowerAngle = -0.75
    rdef.upperAngle = 1.25
    rdef.enableMotor = true
    rdef.motorSpeed = 2
    rdef.maxMotorTorque = 15
    let r1 = api.createRevoluteJoint(worldId, rdef)
    let r2 = api.createRevoluteJoint(worldId, revoluteDef(a, b, frame(0.5, 0, 0.1), frame(-0.5, 0.125, 0.9)))
    let r3 = api.createRevoluteJoint(worldId, revoluteDef(ground, s, frame(-3, 1.5), frame(0, 0.5, 2.5)))

    var pdef = prismaticDef(ground, b, frame(3, 2, 0.6), frame(0.25, -0.125, -0.3))
    pdef.enableSpring = true
    pdef.hertz = 2
    pdef.dampingRatio = 0.7
    pdef.targetTranslation = 0.3
    pdef.enableLimit = true
    pdef.lowerTranslation = -1.5
    pdef.upperTranslation = 0.75
    pdef.enableMotor = true
    pdef.motorSpeed = -1
    pdef.maxMotorForce = 40
    let p1 = api.createPrismaticJoint(worldId, pdef)
    let p2 = api.createPrismaticJoint(worldId, prismaticDef(a, b, frame(0.5, 0.25, -1.2), frame(-0.5, 0, 0.4)))
    let p3 = api.createPrismaticJoint(worldId, prismaticDef(s, ground, frame(0.5, 0, 0.7), frame(-2, 1)))

    var fdef = b2DefaultFilterJointDef()
    fdef.base.bodyIdA = a
    fdef.base.bodyIdB = s
    let f = api.createFilterJoint(worldId, fdef)

    // Velocities, so the current speeds aren't zero, and a sleeping body,
    // which has no state
    api.setLinearVelocity(a, b2Vec2(x: 1.5, y: -0.5))
    api.setAngularVelocity(a, 0.75)
    api.setLinearVelocity(b, b2Vec2(x: -0.25, y: 2))
    api.setAngularVelocity(b, -1.25)
    api.setLinearVelocity(s, b2Vec2(x: 3, y: 1))
    api.setAngularVelocity(s, 2)
    api.setAwake(s, false)

    let revolutes = [r1, r2, r3]
    let prismatics = [p1, p2, p3]
    for r in revolutes { traceRevolute(api, &trace, r) }
    for p in prismatics { tracePrismatic(api, &trace, p) }
    let force = api.constraintForce(f)
    trace.add(force.x)
    trace.add(force.y)
    trace.add(api.constraintTorque(f))

    // The setters, then every getter again
    for (i, r) in revolutes.enumerated() {
        let k = Float(i)
        api.revoluteEnableSpring(r, i % 2 == 0)
        api.revoluteEnableSpring(r, i % 2 == 0)
        api.revoluteSetSpringHertz(r, 1.5 + k)
        api.revoluteSetSpringDampingRatio(r, 0.1 * k)
        api.revoluteSetTargetAngle(r, -0.3 * k)
        api.revoluteEnableLimit(r, i != 1)
        api.revoluteEnableMotor(r, i != 0)
        api.revoluteSetTargetMotorSpeed(r, 3 - k)
        api.revoluteSetMaxMotorTorque(r, 7.5 * k)
        traceRevolute(api, &trace, r)
    }

    // Limits, clamped to 0.99 pi
    let limits: [(Float, Float)] = [(-0.5, 0.5), (-4, 4), (0.25, 0.25), (-3.5, -3.25), (3, 3.5), (-0.1, 2.9)]
    for (lower, upper) in limits {
        for r in revolutes {
            api.revoluteSetLimits(r, lower, upper)
            trace.add(api.revoluteGetLowerLimit(r))
            trace.add(api.revoluteGetUpperLimit(r))
            trace.add(api.angularSeparation(r))
        }
    }

    for (i, p) in prismatics.enumerated() {
        let k = Float(i)
        api.prismaticEnableSpring(p, i % 2 == 1)
        api.prismaticSetSpringHertz(p, 4 + k)
        api.prismaticSetSpringDampingRatio(p, 0.25 * k)
        api.prismaticSetTargetTranslation(p, 1 - k)
        api.prismaticEnableLimit(p, i != 2)
        api.prismaticEnableLimit(p, i != 2)
        api.prismaticSetLimits(p, -2 + k, 3 - k)
        api.prismaticEnableMotor(p, i == 1)
        api.prismaticSetTargetMotorSpeed(p, 0.5 * k)
        api.prismaticSetMaxMotorForce(p, 100 + k)
        tracePrismatic(api, &trace, p)
    }

    // Moving a body moves the current angle and translation
    api.setAwake(s, true)
    api.setLinearVelocity(s, b2Vec2(x: -1, y: 0.5))
    for r in revolutes { traceRevolute(api, &trace, r) }
    for p in prismatics { tracePrismatic(api, &trace, p) }

    api.destroyWorld(worldId)
    return trace
}

/// A world of every shape kind and body state, drawn with every flag that
/// doesn't need a step.
func drawShapesScenario<API: RevolutePrismaticAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeRevolutePrismaticWorld(api)

    // Ground: a segment, a box and a chain
    let ground = makeRevolutePrismaticBody(api, worldId, b2_staticBody, 0, 0)
    _ = api.createSegment(ground, b2DefaultShapeDef(), b2Segment(point1: b2Vec2(x: -20, y: 0), point2: b2Vec2(x: 20, y: 0.5)))
    _ = api.createPolygon(ground, b2DefaultShapeDef(), b2MakeOffsetBox(2, 0.5, b2Vec2(x: -10, y: 1), b2MakeRot(0.3)))
    let points = [b2Vec2(x: 5, y: 1), b2Vec2(x: 7, y: 1.5), b2Vec2(x: 9, y: 1.25), b2Vec2(x: 11, y: 2), b2Vec2(x: 13, y: 1.75)]
    points.withUnsafeBufferPointer { points in
        var chain = b2DefaultChainDef()
        chain.points = points.baseAddress
        chain.pointCount = Int32(points.count)
        chain.ghost1 = b2Vec2(x: 3, y: 0.5)
        chain.ghost2 = b2Vec2(x: 15, y: 2)
        _ = api.createChain(ground, chain)
    }
    api.setName(ground, "ground")

    // Dynamic bodies of each shape
    let ball = makeRevolutePrismaticBody(api, worldId, b2_dynamicBody, 0, 2)
    _ = api.createCircle(ball, b2DefaultShapeDef(), b2Circle(center: b2Vec2(x: 0.125, y: -0.25), radius: 0.5))
    api.setName(ball, "ball")

    let pill = makeRevolutePrismaticBody(api, worldId, b2_dynamicBody, 2, 2, 0.7)
    _ = api.createCapsule(pill, b2DefaultShapeDef(), b2Capsule(center1: b2Vec2(x: -0.5, y: 0), center2: b2Vec2(x: 0.5, y: 0.25), radius: 0.3))

    let rounded = makeRevolutePrismaticBody(api, worldId, b2_dynamicBody, 4, 2, -1.3)
    var dense = b2DefaultShapeDef()
    dense.density = 2.5
    _ = api.createPolygon(rounded, dense, b2MakeRoundedBox(0.75, 0.25, 0.1))
    api.setName(rounded, "rounded box")

    // A sensor, a custom color, a kinematic body and a bullet
    let sensing = makeBoxBody(api, worldId, b2_dynamicBody, 6, 3)
    var sensorDef = b2DefaultShapeDef()
    sensorDef.isSensor = true
    _ = api.createCircle(sensing, sensorDef, b2Circle(center: b2Vec2(x: 0, y: 1), radius: 0.75))

    let colored = makeRevolutePrismaticBody(api, worldId, b2_dynamicBody, 8, 3)
    var colorDef = b2DefaultShapeDef()
    colorDef.material.customColor = 0x12_34_56
    _ = api.createPolygon(colored, colorDef, b2MakeBox(0.3, 0.6))

    let kinematic = makeRevolutePrismaticBody(api, worldId, b2_kinematicBody, 10, 4, 0.2)
    _ = api.createCapsule(kinematic, b2DefaultShapeDef(), b2Capsule(center1: b2Vec2(x: 0, y: -0.5), center2: b2Vec2(x: 0, y: 0.5), radius: 0.2))

    let bullet = makeRevolutePrismaticBody(api, worldId, b2_dynamicBody, 12, 4)
    _ = api.createCircle(bullet, b2DefaultShapeDef(), b2Circle(center: b2Vec2(x: 0, y: 0), radius: 0.1))
    api.setBullet(bullet, true)

    // No mass: a bad body
    let massless = makeRevolutePrismaticBody(api, worldId, b2_dynamicBody, 14, 4)
    var zero = b2DefaultShapeDef()
    zero.density = 0
    _ = api.createCircle(massless, zero, b2Circle(center: b2Vec2(x: 0, y: 0), radius: 0.4))

    // Asleep, and disabled
    let sleeper = makeBoxBody(api, worldId, b2_dynamicBody, 16, 4, 0.4)
    api.setAwake(sleeper, false)
    let disabled = makeBoxBody(api, worldId, b2_dynamicBody, 18, 4)
    api.disable(disabled)

    let passes = [
        drawOptions(),
        drawOptions(bounds: true, mass: true, names: true, chainNormals: true, islands: true, graphColors: true),
        drawOptions(joints: true, bounds: true, mass: true, names: true, islands: true, contacts: true, drawingBounds: box(-1, -1, 3, 3)),
        drawOptions(shapes: false, bounds: true, mass: true, drawingBounds: box(5, 0, 30, 10)),
        drawOptions(names: true, chainNormals: true, drawingBounds: box(-100, -100, -50, -50)),
    ]
    for options in passes {
        api.draw(worldId, options, &trace)
        trace.add(Int32(-100))
    }

    api.destroyWorld(worldId)
    return trace
}

/// Revolute, prismatic, filter, motor, mover and pogo joints, drawn: the
/// joint types whose drawing is ported now. The joint extras draw the
/// constraint force and torque, which only the revolute, prismatic and
/// filter joints have here, so those passes bound the drawing to them.
func drawJointsScenario<API: RevolutePrismaticAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeRevolutePrismaticWorld(api)

    // Near: revolute, prismatic and filter joints
    let ground = makeBoxBody(api, worldId, b2_staticBody, 0, 0, halfWidth: 5)
    let a = makeBoxBody(api, worldId, b2_dynamicBody, 2, 3, 0.4)
    let b = makeBoxBody(api, worldId, b2_dynamicBody, 4, 3.5, -0.9)
    let c = makeBoxBody(api, worldId, b2_dynamicBody, 6, 2, 1.7)
    let d = makeBoxBody(api, worldId, b2_dynamicBody, 8, 2.5, -2.2)
    let e = makeBoxBody(api, worldId, b2_dynamicBody, 10, 2)

    var r1 = revoluteDef(ground, a, frame(2, 2.5, 0.3), frame(0, -0.5, -0.2))
    r1.enableLimit = true
    r1.lowerAngle = -0.5
    r1.upperAngle = 0.7
    r1.enableSpring = true
    r1.targetAngle = 0.3
    r1.base.drawScale = 1.5
    _ = api.createRevoluteJoint(worldId, r1)
    _ = api.createRevoluteJoint(worldId, revoluteDef(a, b, frame(0.5, 0.25, 0.8), frame(-0.5, 0, -0.6)))

    var p1 = prismaticDef(ground, c, frame(6, 1, 0.9), frame(0, 0.25, 0.1))
    p1.enableLimit = true
    p1.lowerTranslation = -1
    p1.upperTranslation = 2
    p1.enableSpring = true
    p1.targetTranslation = 0.5
    p1.base.drawScale = 0.5
    _ = api.createPrismaticJoint(worldId, p1)
    _ = api.createPrismaticJoint(worldId, prismaticDef(c, d, frame(0.5, 0, -0.3), frame(-0.25, 0.25, 1.4)))

    var filter = b2DefaultFilterJointDef()
    filter.base.bodyIdA = a
    filter.base.bodyIdB = d
    filter.base.localFrameA = frame(0.125, 0.25)
    filter.base.localFrameB = frame(-0.25, 0)
    _ = api.createFilterJoint(worldId, filter)

    // A joint to a disabled body isn't drawn
    _ = api.createRevoluteJoint(worldId, revoluteDef(d, e, frame(1, 0), frame(-1, 0)))
    api.disable(e)

    // Far: motor, mover and pogo joints
    let ground2 = makeBoxBody(api, worldId, b2_staticBody, 100, 0, halfWidth: 5)
    let m1 = makeBoxBody(api, worldId, b2_dynamicBody, 102, 2, 0.5)
    let m2 = makeBoxBody(api, worldId, b2_dynamicBody, 104, 2, -0.5)
    let m3 = makeBoxBody(api, worldId, b2_dynamicBody, 106, 3)

    var motor = b2DefaultMotorJointDef()
    motor.base.bodyIdA = ground2
    motor.base.bodyIdB = m1
    motor.base.localFrameA = frame(2, 2)
    _ = api.createMotorJoint(worldId, motor)

    var mover = b2DefaultMoverJointDef()
    mover.base.bodyIdA = ground2
    mover.base.bodyIdB = m2
    mover.base.localFrameB = frame(0.25, 0.5)
    _ = api.createMoverJoint(worldId, mover)

    var pogo = b2DefaultPogoJointDef()
    pogo.base.bodyIdA = m1
    pogo.base.bodyIdB = m3
    pogo.base.localFrameA = frame(0, 0.5)
    pogo.normal = b2Vec2(x: 0, y: 1)
    _ = api.createPogoJoint(worldId, pogo)

    // A sleeping pair: no graph color
    let sleeper = makeBoxBody(api, worldId, b2_dynamicBody, 110, 5)
    _ = api.createRevoluteJoint(worldId, revoluteDef(ground2, sleeper, frame(10, 5), frame(0, 0)))
    api.setAwake(sleeper, false)

    let near = box(-10, -10, 50, 50)
    let passes = [
        drawOptions(shapes: false, joints: true),
        drawOptions(joints: true, graphColors: true, jointScale: 2.5),
        drawOptions(shapes: false, joints: true, jointExtras: true, graphColors: true, drawingBounds: near),
        drawOptions(shapes: false, joints: true, jointExtras: true, jointScale: 0, drawingBounds: near),
        drawOptions(shapes: false, joints: true, mass: true, islands: true, drawingBounds: box(90, -10, 120, 10)),
    ]
    for options in passes {
        api.draw(worldId, options, &trace)
        trace.add(Int32(-100))
    }

    api.destroyWorld(worldId)
    return trace
}

/// Every joint type and contacts, after steps, drawn with every flag.
func drawSteppedWorldScenario<API: RevolutePrismaticAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeRevolutePrismaticWorld(api)
    let ground = makeBoxBody(api, worldId, b2_staticBody, 0, 0, halfWidth: 40, halfHeight: 0.5)

    var bodies: [b2BodyId] = []
    for i in 0 ..< 10 {
        bodies.append(makeBoxBody(api, worldId, b2_dynamicBody, Float(i) * 3 - 15, 2 + 0.25 * Float(i), 0.1 * Float(i)))
    }

    for t in 0 ..< 9 {
        let a = t % 2 == 0 ? ground : bodies[t]
        let b = bodies[t + 1]
        switch b2JointType(rawValue: UInt32(t)) {
        case b2_distanceJoint:
            var def = b2DefaultDistanceJointDef()
            def.base.bodyIdA = a
            def.base.bodyIdB = b
            def.length = 2
            def.enableSpring = true
            def.hertz = 2
            def.enableLimit = true
            def.minLength = 1
            def.maxLength = 3
            _ = api.createDistanceJoint(worldId, def)
        case b2_filterJoint:
            var def = b2DefaultFilterJointDef()
            def.base.bodyIdA = a
            def.base.bodyIdB = b
            _ = api.createFilterJoint(worldId, def)
        case b2_motorJoint:
            var def = b2DefaultMotorJointDef()
            def.base.bodyIdA = a
            def.base.bodyIdB = b
            def.maxVelocityForce = 10
            def.linearHertz = 2
            def.maxSpringForce = 20
            _ = api.createMotorJoint(worldId, def)
        case b2_moverJoint:
            var def = b2DefaultMoverJointDef()
            def.base.bodyIdA = a
            def.base.bodyIdB = b
            def.linearVelocity = b2Vec2(x: 1, y: 0)
            def.maxVelocityForce = b2Vec2(x: 50, y: 50)
            _ = api.createMoverJoint(worldId, def)
        case b2_pogoJoint:
            var def = b2DefaultPogoJointDef()
            def.base.bodyIdA = a
            def.base.bodyIdB = b
            def.normal = b2Vec2(x: 0, y: 1)
            def.restLength = 1.5
            def.hertz = 4
            def.dampingRatio = 0.5
            def.maxTensionForce = 100
            def.maxCompressionForce = 100
            _ = api.createPogoJoint(worldId, def)
        case b2_prismaticJoint:
            var def = prismaticDef(a, b, frame(0.5, 0.5, 0.3), frame(0, 0))
            def.enableLimit = true
            def.lowerTranslation = -1
            def.upperTranslation = 1
            def.enableSpring = true
            def.hertz = 3
            _ = api.createPrismaticJoint(worldId, def)
        case b2_revoluteJoint:
            var def = revoluteDef(a, b, frame(0.5, 0.25), frame(-0.5, 0))
            def.enableLimit = true
            def.lowerAngle = -0.5
            def.upperAngle = 0.5
            def.enableMotor = true
            def.motorSpeed = 1
            def.maxMotorTorque = 10
            _ = api.createRevoluteJoint(worldId, def)
        case b2_weldJoint:
            var def = b2DefaultWeldJointDef()
            def.base.bodyIdA = a
            def.base.bodyIdB = b
            def.base.localFrameA = frame(1, 0)
            def.linearHertz = 5
            def.angularHertz = 5
            _ = api.createWeldJoint(worldId, def)
        default:
            var def = b2DefaultWheelJointDef()
            def.base.bodyIdA = a
            def.base.bodyIdB = b
            def.enableLimit = true
            def.lowerTranslation = -0.5
            def.upperTranslation = 0.5
            def.enableMotor = true
            def.motorSpeed = 2
            def.maxMotorTorque = 5
            _ = api.createWheelJoint(worldId, def)
        }
    }

    for _ in 0 ..< 30 {
        api.step(worldId, 1.0 / 60.0, 4)
    }

    let passes = [
        drawOptions(joints: true, bounds: true, mass: true, islands: true, graphColors: true, contacts: true),
        // No joint extras: Box2D asks every joint for its torque there, and
        // asserts on the mover and pogo joints, which have none. Its release
        // library carries on; a debug build traps. drawJointsScenario draws
        // extras for the joints that have them.
        drawOptions(joints: true, contacts: true, normals: true, features: true, friction: true),
        drawOptions(contacts: true, anchorA: true, forces: true, friction: true, forceScale: 0.05),
    ]
    for options in passes {
        api.draw(worldId, options, &trace)
        trace.add(Int32(-100))
    }

    api.destroyWorld(worldId)
    return trace
}

/// A chain of hinged boxes swinging from a static anchor.
func hingeChainScenario<API: RevolutePrismaticAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeRevolutePrismaticWorld(api)
    let ground = makeBoxBody(api, worldId, b2_staticBody, 0, 20, halfWidth: 0.5)

    var bodies: [b2BodyId] = []
    var joints: [b2JointId] = []
    var previous = ground
    for i in 0 ..< 8 {
        let body = makeBoxBody(api, worldId, b2_dynamicBody, 1 + Float(i), 20)
        let frameA = i == 0 ? frame(0.5, 0) : frame(0.5, 0)
        var def = revoluteDef(previous, body, frameA, frame(-0.5, 0))
        def.base.collideConnected = false
        if i == 3 {
            def.enableLimit = true
            def.lowerAngle = -0.25
            def.upperAngle = 0.25
        }
        joints.append(api.createRevoluteJoint(worldId, def))
        bodies.append(body)
        previous = body
    }

    for _ in 0 ..< 90 {
        api.step(worldId, 1.0 / 60.0, 4)
        for body in bodies { traceBody(api, &trace, body) }
        for joint in joints { traceRevolute(api, &trace, joint) }
    }

    api.destroyWorld(worldId)
    return trace
}

/// A revolute arm with a spring, a motor and a limit, changed as it runs.
func revoluteMotorScenario<API: RevolutePrismaticAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeRevolutePrismaticWorld(api)
    let ground = makeBoxBody(api, worldId, b2_staticBody, 0, 0, halfWidth: 20)
    let arm = makeBoxBody(api, worldId, b2_dynamicBody, 0, 5, 0, halfWidth: 2, halfHeight: 0.2)
    let tip = makeBoxBody(api, worldId, b2_dynamicBody, 2.5, 5)

    var def = revoluteDef(ground, arm, frame(0, 5), frame(-1.5, 0))
    def.enableSpring = true
    def.hertz = 2
    def.dampingRatio = 0.3
    def.targetAngle = 0.5
    def.enableMotor = true
    def.motorSpeed = 1.5
    def.maxMotorTorque = 50
    def.enableLimit = true
    def.lowerAngle = -0.5
    def.upperAngle = 1
    def.base.forceThreshold = 10
    def.base.torqueThreshold = 5
    let hinge = api.createRevoluteJoint(worldId, def)

    var free = revoluteDef(arm, tip, frame(2, 0), frame(-0.5, 0))
    free.enableSpring = true
    free.hertz = 0
    let elbow = api.createRevoluteJoint(worldId, free)

    for step in 0 ..< 120 {
        switch step {
        case 30: api.revoluteEnableMotor(hinge, false)
        case 45: api.revoluteSetLimits(hinge, -1, 0.25)
        case 60: api.enableWarmStarting(worldId, false)
        case 75: api.revoluteEnableSpring(hinge, false)
        case 90: api.revoluteEnableLimit(hinge, false); api.enableWarmStarting(worldId, true)
        default: break
        }
        api.step(worldId, 1.0 / 60.0, 4)
        trace.add(api.jointEventCount(worldId))
        for body in [arm, tip] { traceBody(api, &trace, body) }
        traceRevolute(api, &trace, hinge)
        traceRevolute(api, &trace, elbow)
    }

    api.destroyWorld(worldId)
    return trace
}

/// Prismatic joints: an elevator with a limit and a motor, and a spring
/// between two dynamic bodies.
func prismaticScenario<API: RevolutePrismaticAPI>(_ api: API) -> JointTrace {
    var trace = JointTrace()
    let worldId = makeRevolutePrismaticWorld(api)
    let ground = makeBoxBody(api, worldId, b2_staticBody, 0, 0, halfWidth: 20)
    let car = makeBoxBody(api, worldId, b2_dynamicBody, 0, 2, 0, halfWidth: 1)
    let load = makeBoxBody(api, worldId, b2_dynamicBody, 3, 3, 0.3)
    let slider = makeBoxBody(api, worldId, b2_dynamicBody, -4, 5, -0.2)

    var def = prismaticDef(ground, car, frame(0, 2, 0.5 * B2_PI), frame(0, 0))
    def.enableLimit = true
    def.lowerTranslation = 0
    def.upperTranslation = 3
    def.enableMotor = true
    def.motorSpeed = 2
    def.maxMotorForce = 500
    let elevator = api.createPrismaticJoint(worldId, def)

    var springDef = prismaticDef(car, load, frame(1, 0.5, 0.3), frame(0, 0))
    springDef.enableSpring = true
    springDef.hertz = 3
    springDef.dampingRatio = 0.2
    springDef.targetTranslation = 1
    springDef.base.forceThreshold = 0
    let spring = api.createPrismaticJoint(worldId, springDef)

    var slideDef = prismaticDef(ground, slider, frame(-4, 5, -0.2), frame(0, 0))
    slideDef.enableLimit = true
    slideDef.lowerTranslation = -2
    slideDef.upperTranslation = -1
    let slide = api.createPrismaticJoint(worldId, slideDef)

    let joints = [elevator, spring, slide]
    for step in 0 ..< 120 {
        switch step {
        case 40: api.prismaticSetTargetMotorSpeed(elevator, -3)
        case 60: api.prismaticSetLimits(slide, -0.5, 0.5); api.prismaticEnableMotor(slide, true); api.prismaticSetMaxMotorForce(slide, 10)
        case 80: api.prismaticEnableSpring(spring, false); api.enableWarmStarting(worldId, false)
        case 100: api.prismaticEnableLimit(elevator, false)
        default: break
        }
        api.step(worldId, 1.0 / 60.0, 4)
        trace.add(api.jointEventCount(worldId))
        for body in [car, load, slider] { traceBody(api, &trace, body) }
        for joint in joints { tracePrismatic(api, &trace, joint) }
    }

    api.destroyWorld(worldId)
    return trace
}

// MARK: snprintf

/// The C library's `snprintf` of one double, the oracle for the draw
/// strings' formatting.
private func cFormat(_ format: String, _ value: Double, _ size: Int) -> [UInt8] {
    var buffer = [CChar](repeating: 0, count: size)
    _ = withVaList([value]) { vsnprintf(&buffer, size, format, $0) }
    return buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
}

private func cFormat(_ format: String, _ value: Int32, _ size: Int) -> [UInt8] {
    var buffer = [CChar](repeating: 0, count: size)
    _ = withVaList([value]) { vsnprintf(&buffer, size, format, $0) }
    return buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
}

private func portFormat(_ size: Int, _ body: (inout b2DrawFormatBuffer) -> Void) -> [UInt8] {
    var result: [UInt8] = []
    b2DrawFormat(size) { buffer in
        body(&buffer)
        var p = buffer.string
        while p.pointee != 0 {
            result.append(UInt8(bitPattern: p.pointee))
            p += 1
        }
    }
    return result
}

// MARK: Tests

extension WorldSuites {

@Suite struct RevolutePrismaticTests {

    @Test()
    func revoluteAndPrismaticAPIAreBox2Ds() {
        #expect(revolutePrismaticAPIScenario(SwiftJointAPI()) == revolutePrismaticAPIScenario(C.JointOracle()))
    }

    @Test()
    func drawsShapesAsBox2D() {
        let ours = drawShapesScenario(SwiftJointAPI())
        let theirs = drawShapesScenario(C.JointOracle())
        #expect(ours.values.count > 100)
        #expect(ours == theirs)
    }

    @Test()
    func drawsJointsAsBox2D() {
        let ours = drawJointsScenario(SwiftJointAPI())
        let theirs = drawJointsScenario(C.JointOracle())
        #expect(ours.values.count > 100)
        #expect(ours == theirs)
    }

    @Test()
    func drawsEveryJointAndContactAsBox2D() {
        #expect(drawSteppedWorldScenario(SwiftJointAPI()) == drawSteppedWorldScenario(C.JointOracle()))
    }

    @Test()
    func hingeChainStepsAsBox2D() {
        #expect(hingeChainScenario(SwiftJointAPI()) == hingeChainScenario(C.JointOracle()))
    }

    @Test()
    func revoluteSpringMotorAndLimitStepAsBox2D() {
        #expect(revoluteMotorScenario(SwiftJointAPI()) == revoluteMotorScenario(C.JointOracle()))
    }

    @Test()
    func prismaticJointsStepAsBox2D() {
        #expect(prismaticScenario(SwiftJointAPI()) == prismaticScenario(C.JointOracle()))
    }
}
}

/// The draw strings' `snprintf`, against the C library's.
@Suite struct DrawFormatTests {

    static let specials: [Float] = [
        0, -0, 0.05, -0.05, 0.25, 0.35, 0.45, 0.125, 0.005, 0.015, 0.995, 9.95, 9.5, 10.5, 0.5, 1.5, 2.5, -2.5, Float(bitPattern: 1), -Float(bitPattern: 1),
        .leastNormalMagnitude, .greatestFiniteMagnitude, -.greatestFiniteMagnitude, 999999.5, 999999.4, 99999.95, 9999.995, 0.0001,
        0.00009999, 0.0000999995, 1e-5, 123456.5, 1234567, 100000, 1000000, 16777216, 1e10, 3.14159265, 180, -0.0001, .infinity,
        -.infinity, .nan, -.nan,
    ]

    static func values() -> [Float] {
        var random = Random(seed: 7)
        var values = specials
        for _ in 0 ..< 1500 {
            let bits = UInt32(truncatingIfNeeded: random.next())
            let value = Float(bitPattern: bits)
            if value.isFinite {
                values.append(value)
            }
        }
        for _ in 0 ..< 1000 {
            values.append(random.float(-2000 ... 2000))
            values.append(random.float(-1 ... 1) * 0.001)
        }
        return values
    }

    @Test func fixedIsSnprintfs() {
        for value in Self.values() {
            for precision in 1 ... 2 {
                let ours = portFormat(64) { $0.appendFixed(value, precision) }
                let theirs = cFormat("%.\(precision)f", Double(value), 64)
                #expect(ours == theirs, "%.\(precision)f of \(value) (\(value.bitPattern))")
            }
        }
    }

    @Test func generalIsSnprintfs() {
        for value in Self.values() {
            let ours = portFormat(64) { $0.appendGeneral(value) }
            let theirs = cFormat("%g", Double(value), 64)
            #expect(ours == theirs, "%g of \(value) (\(value.bitPattern))")
        }
    }

    @Test func intIsSnprintfs() {
        let values: [Int32] = [0, 1, -1, 9, 10, 99, 100, 65535, Int32.max, Int32.min, -123456]
        for value in values {
            let ours = portFormat(32) { $0.appendInt(value) }
            #expect(ours == cFormat("%d", value, 32), "%d of \(value)")
        }
    }

    /// Box2D's draw strings, cut at the buffer's size.
    @Test func truncatesAsSnprintf() {
        for value: Float in [3.4e38, -3.4e38, 1e20, 12.345, -0.004] {
            let ours = portFormat(32) { $0.append("  "); $0.appendFixed(value, 2) }
            #expect(ours == cFormat("  %.2f", Double(value), 32), "\(value)")

            let deg = portFormat(32) { $0.append(" "); $0.appendFixed(value, 1); $0.append(" deg") }
            #expect(deg == cFormat(" %.1f deg", Double(value), 32), "\(value)")
        }

        for size in [1, 2, 5, 10] {
            let ours = portFormat(size) { $0.append("f = ["); $0.appendGeneral(-1.5e-7) }
            #expect(ours == cFormat("f = [%g", Double(Float(-1.5e-7)), size), "\(size)")
        }
    }
}
