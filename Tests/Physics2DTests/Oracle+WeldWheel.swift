//
//  Oracle+WeldWheel.swift
//  Physics2DTests
//
//  Box2D's weld and wheel joint API (weld_joint.c, wheel_joint.c), and the
//  stepping and readback the joint simulation tests need, over Physics2D's
//  types. Only Box2D's exported functions are called.
//

import CBox2D
import Physics2D

extension C {

    /// Box2D's C library as a `WeldWheelAPI`.
    struct WeldWheelOracle: WeldWheelAPI {
        private func c(_ id: Physics2D.b2JointId) -> CBox2D.b2JointId { reinterpret(id) }
        private func c(_ id: Physics2D.b2BodyId) -> CBox2D.b2BodyId { reinterpret(id) }

        // MARK: Worlds and bodies

        func createWorld(_ def: Physics2D.b2WorldDef) -> Physics2D.b2WorldId { C.b2CreateWorld(def) }
        func destroyWorld(_ worldId: Physics2D.b2WorldId) { C.b2DestroyWorld(worldId) }
        func step(_ worldId: Physics2D.b2WorldId, _ timeStep: Float, _ subStepCount: Int32) {
            CBox2D.b2World_Step(reinterpret(worldId), timeStep, subStepCount)
        }
        func createBody(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2BodyDef) -> Physics2D.b2BodyId { C.b2CreateBody(worldId, def) }
        func setAwake(_ bodyId: Physics2D.b2BodyId, _ awake: Bool) { CBox2D.b2Body_SetAwake(c(bodyId), awake) }
        func createPolygon(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ polygon: Physics2D.b2Polygon) {
            _ = C.b2CreatePolygonShape(bodyId, def, polygon)
        }
        func createCircle(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ circle: Physics2D.b2Circle) {
            _ = C.b2CreateCircleShape(bodyId, def, circle)
        }
        func createSegment(_ bodyId: Physics2D.b2BodyId, _ def: Physics2D.b2ShapeDef, _ segment: Physics2D.b2Segment) {
            _ = C.b2CreateSegmentShape(bodyId, def, segment)
        }
        func transform(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2WorldTransform { reinterpret(CBox2D.b2Body_GetTransform(c(bodyId))) }
        func linearVelocity(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2 { reinterpret(CBox2D.b2Body_GetLinearVelocity(c(bodyId))) }
        func angularVelocity(_ bodyId: Physics2D.b2BodyId) -> Float { CBox2D.b2Body_GetAngularVelocity(c(bodyId)) }

        // MARK: Joints

        func createWeldJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2WeldJointDef) -> Physics2D.b2JointId {
            C.JointOracle().createWeldJoint(worldId, def)
        }
        func createWheelJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2WheelJointDef) -> Physics2D.b2JointId {
            C.JointOracle().createWheelJoint(worldId, def)
        }
        func constraintForce(_ jointId: Physics2D.b2JointId) -> Physics2D.b2Vec2 { reinterpret(CBox2D.b2Joint_GetConstraintForce(c(jointId))) }
        func constraintTorque(_ jointId: Physics2D.b2JointId) -> Float { CBox2D.b2Joint_GetConstraintTorque(c(jointId)) }

        // MARK: Weld joint

        func weldSetLinearHertz(_ id: Physics2D.b2JointId, _ v: Float) { CBox2D.b2WeldJoint_SetLinearHertz(c(id), v) }
        func weldLinearHertz(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WeldJoint_GetLinearHertz(c(id)) }
        func weldSetLinearDampingRatio(_ id: Physics2D.b2JointId, _ v: Float) { CBox2D.b2WeldJoint_SetLinearDampingRatio(c(id), v) }
        func weldLinearDampingRatio(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WeldJoint_GetLinearDampingRatio(c(id)) }
        func weldSetAngularHertz(_ id: Physics2D.b2JointId, _ v: Float) { CBox2D.b2WeldJoint_SetAngularHertz(c(id), v) }
        func weldAngularHertz(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WeldJoint_GetAngularHertz(c(id)) }
        func weldSetAngularDampingRatio(_ id: Physics2D.b2JointId, _ v: Float) { CBox2D.b2WeldJoint_SetAngularDampingRatio(c(id), v) }
        func weldAngularDampingRatio(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WeldJoint_GetAngularDampingRatio(c(id)) }

        // MARK: Wheel joint

        func wheelEnableSpring(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2WheelJoint_EnableSpring(c(id), flag) }
        func wheelIsSpringEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2WheelJoint_IsSpringEnabled(c(id)) }
        func wheelSetSpringHertz(_ id: Physics2D.b2JointId, _ v: Float) { CBox2D.b2WheelJoint_SetSpringHertz(c(id), v) }
        func wheelSpringHertz(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WheelJoint_GetSpringHertz(c(id)) }
        func wheelSetSpringDampingRatio(_ id: Physics2D.b2JointId, _ v: Float) { CBox2D.b2WheelJoint_SetSpringDampingRatio(c(id), v) }
        func wheelSpringDampingRatio(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WheelJoint_GetSpringDampingRatio(c(id)) }
        func wheelEnableLimit(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2WheelJoint_EnableLimit(c(id), flag) }
        func wheelIsLimitEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2WheelJoint_IsLimitEnabled(c(id)) }
        func wheelLowerLimit(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WheelJoint_GetLowerLimit(c(id)) }
        func wheelUpperLimit(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WheelJoint_GetUpperLimit(c(id)) }
        func wheelSetLimits(_ id: Physics2D.b2JointId, _ lower: Float, _ upper: Float) { CBox2D.b2WheelJoint_SetLimits(c(id), lower, upper) }
        func wheelEnableMotor(_ id: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2WheelJoint_EnableMotor(c(id), flag) }
        func wheelIsMotorEnabled(_ id: Physics2D.b2JointId) -> Bool { CBox2D.b2WheelJoint_IsMotorEnabled(c(id)) }
        func wheelSetTargetMotorSpeed(_ id: Physics2D.b2JointId, _ v: Float) { CBox2D.b2WheelJoint_SetTargetMotorSpeed(c(id), v) }
        func wheelTargetMotorSpeed(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WheelJoint_GetTargetMotorSpeed(c(id)) }
        func wheelSetMaxMotorTorque(_ id: Physics2D.b2JointId, _ v: Float) { CBox2D.b2WheelJoint_SetMaxMotorTorque(c(id), v) }
        func wheelMaxMotorTorque(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WheelJoint_GetMaxMotorTorque(c(id)) }
        func wheelCurrentMotorTorque(_ id: Physics2D.b2JointId) -> Float { CBox2D.b2WheelJoint_GetCurrentMotorTorque(c(id)) }
    }
}
