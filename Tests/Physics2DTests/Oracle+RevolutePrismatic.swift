//
//  Oracle+RevolutePrismatic.swift
//  Physics2DTests
//
//  Box2D's revolute and prismatic joint API, the joint constraint force and
//  torque, the world step and debug drawing, for JointSolverTests+Revolute:
//  `C.JointOracle` as a `RevolutePrismaticAPI`. Each call reinterprets Physics2D's ids
//  and defs as Box2D's, which have the same layouts.
//

import CBox2D
import Physics2D

extension C.JointOracle: RevolutePrismaticAPI {
    private func c(_ id: Physics2D.b2WorldId) -> CBox2D.b2WorldId { reinterpret(id) }
    private func c(_ id: Physics2D.b2BodyId) -> CBox2D.b2BodyId { reinterpret(id) }
    private func c(_ id: Physics2D.b2JointId) -> CBox2D.b2JointId { reinterpret(id) }

    // MARK: World, bodies and shapes

    func step(_ worldId: Physics2D.b2WorldId, _ timeStep: Float, _ subStepCount: Int32) {
        CBox2D.b2World_Step(c(worldId), timeStep, subStepCount)
    }
    func enableWarmStarting(_ worldId: Physics2D.b2WorldId, _ flag: Bool) { CBox2D.b2World_EnableWarmStarting(c(worldId), flag) }
    func jointEventCount(_ worldId: Physics2D.b2WorldId) -> Int32 { CBox2D.b2World_GetJointEvents(c(worldId)).count }

    func createCircle(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ circle: Physics2D.b2Circle) -> Physics2D.b2ShapeId {
        C.b2CreateCircleShape(bodyId, def, circle)
    }
    func createCapsule(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ capsule: Physics2D.b2Capsule) -> Physics2D.b2ShapeId {
        C.b2CreateCapsuleShape(bodyId, def, capsule)
    }
    func createPolygon(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ polygon: Physics2D.b2Polygon) -> Physics2D.b2ShapeId {
        C.b2CreatePolygonShape(bodyId, def, polygon)
    }
    func createSegment(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ segment: Physics2D.b2Segment) -> Physics2D.b2ShapeId {
        C.b2CreateSegmentShape(bodyId, def, segment)
    }
    func createChain(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ChainDef) -> Physics2D.b2ChainId {
        C.b2CreateChain(bodyId, def)
    }

    func setName(_ bodyId: Physics2D.b2BodyId, _ name: String) { CBox2D.b2Body_SetName(c(bodyId), name) }
    func setBullet(_ bodyId: Physics2D.b2BodyId, _ flag: Bool) { CBox2D.b2Body_SetBullet(c(bodyId), flag) }
    func setLinearVelocity(_ bodyId: Physics2D.b2BodyId, _ v: Physics2D.b2Vec2) { CBox2D.b2Body_SetLinearVelocity(c(bodyId), reinterpret(v)) }
    func setAngularVelocity(_ bodyId: Physics2D.b2BodyId, _ w: Float) { CBox2D.b2Body_SetAngularVelocity(c(bodyId), w) }
    func transform(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Transform { reinterpret(CBox2D.b2Body_GetTransform(c(bodyId))) }
    func linearVelocity(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2 { reinterpret(CBox2D.b2Body_GetLinearVelocity(c(bodyId))) }
    func angularVelocity(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetAngularVelocity(c(bodyId)) }

    // MARK: Joints

    func constraintForce(_ jointId: Physics2D.b2JointId) -> Physics2D.b2Vec2 { reinterpret(CBox2D.b2Joint_GetConstraintForce(c(jointId))) }
    func constraintTorque(_ jointId: Physics2D.b2JointId) -> Float { CBox2D.b2Joint_GetConstraintTorque(c(jointId)) }

    func revoluteEnableSpring(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2RevoluteJoint_EnableSpring(c(id), flag) }
    func revoluteIsSpringEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2RevoluteJoint_IsSpringEnabled(c(id)) }
    func revoluteSetSpringHertz(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2RevoluteJoint_SetSpringHertz(c(id), value) }
    func revoluteGetSpringHertz(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetSpringHertz(c(id)) }
    func revoluteSetSpringDampingRatio(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2RevoluteJoint_SetSpringDampingRatio(c(id), value) }
    func revoluteGetSpringDampingRatio(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetSpringDampingRatio(c(id)) }
    func revoluteSetTargetAngle(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2RevoluteJoint_SetTargetAngle(c(id), value) }
    func revoluteGetTargetAngle(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetTargetAngle(c(id)) }
    func revoluteEnableLimit(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2RevoluteJoint_EnableLimit(c(id), flag) }
    func revoluteIsLimitEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2RevoluteJoint_IsLimitEnabled(c(id)) }
    func revoluteGetLowerLimit(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetLowerLimit(c(id)) }
    func revoluteGetUpperLimit(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetUpperLimit(c(id)) }
    func revoluteSetLimits(_ id: Physics2D.b2JointId, _ lower: Float, _ upper: Float) { CBox2D.b2RevoluteJoint_SetLimits(c(id), lower, upper) }
    func revoluteEnableMotor(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2RevoluteJoint_EnableMotor(c(id), flag) }
    func revoluteIsMotorEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2RevoluteJoint_IsMotorEnabled(c(id)) }
    func revoluteSetTargetMotorSpeed(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2RevoluteJoint_SetTargetMotorSpeed(c(id), value) }
    func revoluteGetTargetMotorSpeed(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetTargetMotorSpeed(c(id)) }
    func revoluteSetMaxMotorTorque(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2RevoluteJoint_SetMaxMotorTorque(c(id), value) }
    func revoluteGetMaxMotorTorque(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetMaxMotorTorque(c(id)) }
    func revoluteGetCurrentAngle(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetCurrentAngle(c(id)) }
    func revoluteGetCurrentSpeed(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetCurrentSpeed(c(id)) }
    func revoluteGetCurrentMotorTorque(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2RevoluteJoint_GetCurrentMotorTorque(c(id)) }

    func prismaticEnableSpring(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2PrismaticJoint_EnableSpring(c(id), flag) }
    func prismaticIsSpringEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2PrismaticJoint_IsSpringEnabled(c(id)) }
    func prismaticSetSpringHertz(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2PrismaticJoint_SetSpringHertz(c(id), value) }
    func prismaticGetSpringHertz(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetSpringHertz(c(id)) }
    func prismaticSetSpringDampingRatio(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2PrismaticJoint_SetSpringDampingRatio(c(id), value) }
    func prismaticGetSpringDampingRatio(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetSpringDampingRatio(c(id)) }
    func prismaticSetTargetTranslation(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2PrismaticJoint_SetTargetTranslation(c(id), value) }
    func prismaticGetTargetTranslation(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetTargetTranslation(c(id)) }
    func prismaticEnableLimit(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2PrismaticJoint_EnableLimit(c(id), flag) }
    func prismaticIsLimitEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2PrismaticJoint_IsLimitEnabled(c(id)) }
    func prismaticGetLowerLimit(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetLowerLimit(c(id)) }
    func prismaticGetUpperLimit(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetUpperLimit(c(id)) }
    func prismaticSetLimits(_ id: Physics2D.b2JointId, _ lower: Float, _ upper: Float) { CBox2D.b2PrismaticJoint_SetLimits(c(id), lower, upper) }
    func prismaticEnableMotor(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2PrismaticJoint_EnableMotor(c(id), flag) }
    func prismaticIsMotorEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2PrismaticJoint_IsMotorEnabled(c(id)) }
    func prismaticSetTargetMotorSpeed(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2PrismaticJoint_SetTargetMotorSpeed(c(id), value) }
    func prismaticGetTargetMotorSpeed(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetTargetMotorSpeed(c(id)) }
    func prismaticSetMaxMotorForce(_ id: Physics2D.b2JointId, _ value: Float) { CBox2D.b2PrismaticJoint_SetMaxMotorForce(c(id), value) }
    func prismaticGetMaxMotorForce(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetMaxMotorForce(c(id)) }
    func prismaticGetCurrentTranslation(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetCurrentTranslation(c(id)) }
    func prismaticGetCurrentSpeed(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetCurrentSpeed(c(id)) }
    func prismaticGetCurrentMotorForce(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2PrismaticJoint_GetCurrentMotorForce(c(id)) }

    // MARK: Drawing

    /// `b2World_Draw` with `options`' flags, bounds and scales, and callbacks
    /// that record what they receive into `trace`.
    func draw(_ worldId: Physics2D.b2WorldId, _ options: Physics2D.b2DebugDraw, _ trace: inout JointTrace) {
        var draw = CBox2D.b2DefaultDebugDraw()
        draw.DrawPolygonFcn = { transform, vertices, count, color, context in
            recordDrawPolygon(context, 1, reinterpret(transform), UnsafeRawPointer(vertices), count, 0, color.rawValue)
        }
        draw.DrawSolidPolygonFcn = { transform, vertices, count, radius, color, context in
            recordDrawPolygon(context, 2, reinterpret(transform), UnsafeRawPointer(vertices), count, radius, color.rawValue)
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

        draw.drawingBounds = reinterpret(options.drawingBounds)
        draw.forceScale = options.forceScale
        draw.jointScale = options.jointScale
        draw.drawContacts = options.drawContacts
        draw.drawAnchorA = options.drawAnchorA
        draw.drawShapes = options.drawShapes
        draw.drawChainNormals = options.drawChainNormals
        draw.drawJoints = options.drawJoints
        draw.drawJointExtras = options.drawJointExtras
        draw.drawBounds = options.drawBounds
        draw.drawMass = options.drawMass
        draw.drawBodyNames = options.drawBodyNames
        draw.drawGraphColors = options.drawGraphColors
        draw.drawContactFeatures = options.drawContactFeatures
        draw.drawContactNormals = options.drawContactNormals
        draw.drawContactForces = options.drawContactForces
        draw.drawFrictionForces = options.drawFrictionForces
        draw.drawIslands = options.drawIslands

        withUnsafeMutablePointer(to: &trace) { trace in
            draw.context = UnsafeMutableRawPointer(trace)
            CBox2D.b2World_Draw(c(worldId), &draw)
        }
    }
}
