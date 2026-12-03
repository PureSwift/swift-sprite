//
//  Oracle+DistanceMotorMoverPogo.swift
//  Physics2DTests
//
//  Box2D's distance, motor, mover and pogo joint API, and the stepping the
//  scenes of JointSolverTests+Distance.swift use, as `DistanceMotorMoverPogoAPI`: each call
//  reinterprets Physics2D's ids and values as Box2D's, which have the same
//  layouts, and calls Box2D's exported C function.
//

import CBox2D
import Physics2D

extension C.JointOracle: DistanceMotorMoverPogoAPI {
    private func c(_ id: Physics2D.b2WorldId) -> CBox2D.b2WorldId { reinterpret(id) }
    private func c(_ id: Physics2D.b2BodyId) -> CBox2D.b2BodyId { reinterpret(id) }
    private func c(_ id: Physics2D.b2JointId) -> CBox2D.b2JointId { reinterpret(id) }
    private func c(_ v: Physics2D.b2Vec2) -> CBox2D.b2Vec2 { reinterpret(v) }
    private func p(_ v: CBox2D.b2Vec2) -> Physics2D.b2Vec2 { reinterpret(v) }

    // MARK: World and bodies (the shared ones are in Oracle+RevolutePrismatic.swift)


    // MARK: Distance joint

    func distanceSetRestLength(_ j: Physics2D.b2JointId, _ length: Float) { CBox2D.b2DistanceJoint_SetRestLength(c(j), length) }
    func distanceGetRestLength(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetRestLength(c(j)) }
    func distanceEnableSpring(_ j: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2DistanceJoint_EnableSpring(c(j), flag) }
    func distanceIsSpringEnabled(_ j: Physics2D.b2JointId) -> Bool { CBox2D.b2DistanceJoint_IsSpringEnabled(c(j)) }
    func distanceSetSpringForceRange(_ j: Physics2D.b2JointId, _ lower: Float, _ upper: Float) {
        CBox2D.b2DistanceJoint_SetSpringForceRange(c(j), lower, upper)
    }
    func distanceGetSpringForceRange(_ j: Physics2D.b2JointId) -> (Float, Float) {
        var lower: Float = 0
        var upper: Float = 0
        CBox2D.b2DistanceJoint_GetSpringForceRange(c(j), &lower, &upper)
        return (lower, upper)
    }
    func distanceSetSpringHertz(_ j: Physics2D.b2JointId, _ hertz: Float) { CBox2D.b2DistanceJoint_SetSpringHertz(c(j), hertz) }
    func distanceSetSpringDampingRatio(_ j: Physics2D.b2JointId, _ ratio: Float) { CBox2D.b2DistanceJoint_SetSpringDampingRatio(c(j), ratio) }
    func distanceGetSpringHertz(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetSpringHertz(c(j)) }
    func distanceGetSpringDampingRatio(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetSpringDampingRatio(c(j)) }
    func distanceGetSpringForce(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetSpringForce(c(j)) }
    func distanceEnableLimit(_ j: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2DistanceJoint_EnableLimit(c(j), flag) }
    func distanceIsLimitEnabled(_ j: Physics2D.b2JointId) -> Bool { CBox2D.b2DistanceJoint_IsLimitEnabled(c(j)) }
    func distanceSetLimits(_ j: Physics2D.b2JointId, _ minLength: Float, _ maxLength: Float) {
        CBox2D.b2DistanceJoint_SetLimits(c(j), minLength, maxLength)
    }
    func distanceGetLowerLimit(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetLowerLimit(c(j)) }
    func distanceGetUpperLimit(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetUpperLimit(c(j)) }
    func distanceGetCurrentLength(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetCurrentLength(c(j)) }
    func distanceEnableMotor(_ j: Physics2D.b2JointId, _ flag: Bool) { CBox2D.b2DistanceJoint_EnableMotor(c(j), flag) }
    func distanceIsMotorEnabled(_ j: Physics2D.b2JointId) -> Bool { CBox2D.b2DistanceJoint_IsMotorEnabled(c(j)) }
    func distanceSetTargetMotorSpeed(_ j: Physics2D.b2JointId, _ speed: Float) { CBox2D.b2DistanceJoint_SetTargetMotorSpeed(c(j), speed) }
    func distanceGetTargetMotorSpeed(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetTargetMotorSpeed(c(j)) }
    func distanceSetMaxMotorForce(_ j: Physics2D.b2JointId, _ force: Float) { CBox2D.b2DistanceJoint_SetMaxMotorForce(c(j), force) }
    func distanceGetMaxMotorForce(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetMaxMotorForce(c(j)) }
    func distanceGetCurrentMotorForce(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2DistanceJoint_GetCurrentMotorForce(c(j)) }

    // MARK: Motor joint

    func motorSetLinearVelocity(_ j: Physics2D.b2JointId, _ v: Physics2D.b2Vec2) { CBox2D.b2MotorJoint_SetLinearVelocity(c(j), c(v)) }
    func motorGetLinearVelocity(_ j: Physics2D.b2JointId) -> Physics2D.b2Vec2 { p(CBox2D.b2MotorJoint_GetLinearVelocity(c(j))) }
    func motorSetAngularVelocity(_ j: Physics2D.b2JointId, _ w: Float) { CBox2D.b2MotorJoint_SetAngularVelocity(c(j), w) }
    func motorGetAngularVelocity(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetAngularVelocity(c(j)) }
    func motorSetMaxVelocityForce(_ j: Physics2D.b2JointId, _ f: Float) { CBox2D.b2MotorJoint_SetMaxVelocityForce(c(j), f) }
    func motorGetMaxVelocityForce(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetMaxVelocityForce(c(j)) }
    func motorSetMaxVelocityTorque(_ j: Physics2D.b2JointId, _ t: Float) { CBox2D.b2MotorJoint_SetMaxVelocityTorque(c(j), t) }
    func motorGetMaxVelocityTorque(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetMaxVelocityTorque(c(j)) }
    func motorSetLinearHertz(_ j: Physics2D.b2JointId, _ h: Float) { CBox2D.b2MotorJoint_SetLinearHertz(c(j), h) }
    func motorGetLinearHertz(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetLinearHertz(c(j)) }
    func motorSetLinearDampingRatio(_ j: Physics2D.b2JointId, _ d: Float) { CBox2D.b2MotorJoint_SetLinearDampingRatio(c(j), d) }
    func motorGetLinearDampingRatio(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetLinearDampingRatio(c(j)) }
    func motorSetAngularHertz(_ j: Physics2D.b2JointId, _ h: Float) { CBox2D.b2MotorJoint_SetAngularHertz(c(j), h) }
    func motorGetAngularHertz(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetAngularHertz(c(j)) }
    func motorSetAngularDampingRatio(_ j: Physics2D.b2JointId, _ d: Float) { CBox2D.b2MotorJoint_SetAngularDampingRatio(c(j), d) }
    func motorGetAngularDampingRatio(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetAngularDampingRatio(c(j)) }
    func motorSetMaxSpringForce(_ j: Physics2D.b2JointId, _ f: Float) { CBox2D.b2MotorJoint_SetMaxSpringForce(c(j), f) }
    func motorGetMaxSpringForce(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetMaxSpringForce(c(j)) }
    func motorSetMaxSpringTorque(_ j: Physics2D.b2JointId, _ t: Float) { CBox2D.b2MotorJoint_SetMaxSpringTorque(c(j), t) }
    func motorGetMaxSpringTorque(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2MotorJoint_GetMaxSpringTorque(c(j)) }

    // MARK: Mover joint

    func moverSetLinearVelocity(_ j: Physics2D.b2JointId, _ v: Physics2D.b2Vec2) { CBox2D.b2MoverJoint_SetLinearVelocity(c(j), c(v)) }
    func moverGetLinearVelocity(_ j: Physics2D.b2JointId) -> Physics2D.b2Vec2 { p(CBox2D.b2MoverJoint_GetLinearVelocity(c(j))) }
    func moverSetMaxVelocityForce(_ j: Physics2D.b2JointId, _ f: Physics2D.b2Vec2) { CBox2D.b2MoverJoint_SetMaxVelocityForce(c(j), c(f)) }
    func moverGetMaxVelocityForce(_ j: Physics2D.b2JointId) -> Physics2D.b2Vec2 { p(CBox2D.b2MoverJoint_GetMaxVelocityForce(c(j))) }

    // MARK: Pogo joint

    func pogoSetRestLength(_ j: Physics2D.b2JointId, _ length: Float) { CBox2D.b2PogoJoint_SetRestLength(c(j), length) }
    func pogoGetRestLength(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2PogoJoint_GetRestLength(c(j)) }
    func pogoSetSpringHertz(_ j: Physics2D.b2JointId, _ hertz: Float) { CBox2D.b2PogoJoint_SetSpringHertz(c(j), hertz) }
    func pogoGetSpringHertz(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2PogoJoint_GetSpringHertz(c(j)) }
    func pogoSetSpringDampingRatio(_ j: Physics2D.b2JointId, _ ratio: Float) { CBox2D.b2PogoJoint_SetSpringDampingRatio(c(j), ratio) }
    func pogoGetSpringDampingRatio(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2PogoJoint_GetSpringDampingRatio(c(j)) }
    func pogoGetCurrentLength(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2PogoJoint_GetCurrentLength(c(j)) }
    func pogoGetCurrentSpeed(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2PogoJoint_GetCurrentSpeed(c(j)) }
    func pogoGetImpulse(_ j: Physics2D.b2JointId) -> Float { CBox2D.b2PogoJoint_GetImpulse(c(j)) }
}
