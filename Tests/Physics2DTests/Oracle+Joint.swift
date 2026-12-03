//
//  Oracle+Joint.swift
//  Physics2DTests
//
//  Box2D's world API for the joint scenarios of JointTests.swift: each call
//  reinterprets Physics2D's ids and defs as Box2D's, which have the same
//  layouts (checked by WorldTypesTests), and calls Box2D's C function.
//

import CBox2D
import Physics2D

extension C {

    /// Box2D's graph color for a constraint graph color slot.
    static func graphColor(_ index: Int32) -> UInt32 {
        CBox2D.b2GetGraphColor(index).rawValue
    }

    /// Box2D's C library as a `JointAPI`.
    struct JointOracle: JointAPI {
        private func c(_ id: Physics2D.b2WorldId) -> CBox2D.b2WorldId { reinterpret(id) }
        private func c(_ id: Physics2D.b2BodyId) -> CBox2D.b2BodyId { reinterpret(id) }
        private func c(_ id: Physics2D.b2JointId) -> CBox2D.b2JointId { reinterpret(id) }

        func createWorld(_ def: Physics2D.b2WorldDef) -> Physics2D.b2WorldId {
            var cDef: CBox2D.b2WorldDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateWorld(&cDef))
        }
        func destroyWorld(_ worldId: Physics2D.b2WorldId) { CBox2D.b2DestroyWorld(c(worldId)) }
        func awakeBodyCount(_ worldId: Physics2D.b2WorldId) -> Int32 { CBox2D.b2World_GetAwakeBodyCount(c(worldId)) }

        func createBody(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2BodyDef) -> Physics2D.b2BodyId {
            var cDef: CBox2D.b2BodyDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateBody(c(worldId), &cDef))
        }
        func destroyBody(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2DestroyBody(c(bodyId)) }
        func setAwake(_ bodyId: Physics2D.b2BodyId, _ awake: Bool) { CBox2D.b2Body_SetAwake(c(bodyId), awake) }
        func isAwake(_ bodyId: Physics2D.b2BodyId) -> Bool { CBox2D.b2Body_IsAwake(c(bodyId)) }
        func disable(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2Body_Disable(c(bodyId)) }
        func enable(_ bodyId: Physics2D.b2BodyId) { CBox2D.b2Body_Enable(c(bodyId)) }
        func isEnabled(_ bodyId: Physics2D.b2BodyId) -> Bool { CBox2D.b2Body_IsEnabled(c(bodyId)) }
        func jointCount(_ bodyId: Physics2D.b2BodyId) -> Int32 { CBox2D.b2Body_GetJointCount(c(bodyId)) }

        func createDistanceJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2DistanceJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2DistanceJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateDistanceJoint(c(worldId), &cDef))
        }
        func createFilterJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2FilterJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2FilterJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateFilterJoint(c(worldId), &cDef))
        }
        func createMotorJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2MotorJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2MotorJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateMotorJoint(c(worldId), &cDef))
        }
        func createMoverJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2MoverJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2MoverJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateMoverJoint(c(worldId), &cDef))
        }
        func createPogoJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2PogoJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2PogoJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreatePogoJoint(c(worldId), &cDef))
        }
        func createPrismaticJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2PrismaticJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2PrismaticJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreatePrismaticJoint(c(worldId), &cDef))
        }
        func createRevoluteJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2RevoluteJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2RevoluteJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateRevoluteJoint(c(worldId), &cDef))
        }
        func createWeldJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2WeldJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2WeldJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateWeldJoint(c(worldId), &cDef))
        }
        func createWheelJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2WheelJointDef) -> Physics2D.b2JointId {
            var cDef: CBox2D.b2WheelJointDef = reinterpret(def)
            return reinterpret(CBox2D.b2CreateWheelJoint(c(worldId), &cDef))
        }
        func destroyJoint(_ jointId: Physics2D.b2JointId) { CBox2D.b2DestroyJoint(c(jointId)) }

        func isValid(_ jointId: Physics2D.b2JointId) -> Bool { CBox2D.b2Joint_IsValid(c(jointId)) }
        func type(_ jointId: Physics2D.b2JointId) -> UInt32 { CBox2D.b2Joint_GetType(c(jointId)).rawValue }
        func bodyA(_ jointId: Physics2D.b2JointId) -> Physics2D.b2BodyId { reinterpret(CBox2D.b2Joint_GetBodyA(c(jointId))) }
        func bodyB(_ jointId: Physics2D.b2JointId) -> Physics2D.b2BodyId { reinterpret(CBox2D.b2Joint_GetBodyB(c(jointId))) }
        func localFrameA(_ jointId: Physics2D.b2JointId) -> Physics2D.b2Transform { reinterpret(CBox2D.b2Joint_GetLocalFrameA(c(jointId))) }
        func localFrameB(_ jointId: Physics2D.b2JointId) -> Physics2D.b2Transform { reinterpret(CBox2D.b2Joint_GetLocalFrameB(c(jointId))) }
        func setLocalFrameA(_ jointId: Physics2D.b2JointId, _ frame: Physics2D.b2Transform) {
            CBox2D.b2Joint_SetLocalFrameA(c(jointId), reinterpret(frame))
        }
        func setLocalFrameB(_ jointId: Physics2D.b2JointId, _ frame: Physics2D.b2Transform) {
            CBox2D.b2Joint_SetLocalFrameB(c(jointId), reinterpret(frame))
        }
        func collideConnected(_ jointId: Physics2D.b2JointId) -> Bool { CBox2D.b2Joint_GetCollideConnected(c(jointId)) }
        func setCollideConnected(_ jointId: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2Joint_SetCollideConnected(c(jointId), flag) }
        func userData(_ jointId: Physics2D.b2JointId) -> UnsafeMutableRawPointer? { CBox2D.b2Joint_GetUserData(c(jointId)) }
        func setUserData(_ jointId: Physics2D.b2JointId, _ userData: UnsafeMutableRawPointer?) {
            CBox2D.b2Joint_SetUserData(c(jointId), userData)
        }
        func constraintTuning(_ jointId: Physics2D.b2JointId) -> (Float, Float) {
            var hertz: Float = 0
            var dampingRatio: Float = 0
            CBox2D.b2Joint_GetConstraintTuning(c(jointId), &hertz, &dampingRatio)
            return (hertz, dampingRatio)
        }
        func setConstraintTuning(_ jointId: Physics2D.b2JointId, _ hertz: Float, _ dampingRatio: Float) {
            CBox2D.b2Joint_SetConstraintTuning(c(jointId), hertz, dampingRatio)
        }
        func forceThreshold(_ jointId: Physics2D.b2JointId) -> Float { CBox2D.b2Joint_GetForceThreshold(c(jointId)) }
        func setForceThreshold(_ jointId: Physics2D.b2JointId, _ threshold: Float) { CBox2D.b2Joint_SetForceThreshold(c(jointId), threshold) }
        func torqueThreshold(_ jointId: Physics2D.b2JointId) -> Float { CBox2D.b2Joint_GetTorqueThreshold(c(jointId)) }
        func setTorqueThreshold(_ jointId: Physics2D.b2JointId, _ threshold: Float) { CBox2D.b2Joint_SetTorqueThreshold(c(jointId), threshold) }
        func linearSeparation(_ jointId: Physics2D.b2JointId) -> Float { CBox2D.b2Joint_GetLinearSeparation(c(jointId)) }
        func angularSeparation(_ jointId: Physics2D.b2JointId) -> Float { CBox2D.b2Joint_GetAngularSeparation(c(jointId)) }
        func wakeBodies(_ jointId: Physics2D.b2JointId) { CBox2D.b2Joint_WakeBodies(c(jointId)) }
    }
}
