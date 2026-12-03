//
//  PrismaticJoint.swift
//  Physics2D
//
//  Box2D's prismatic_joint.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Enable/disable the joint spring.
public func b2PrismaticJoint_EnableSpring(_ jointId: b2JointId, _ enableSpring: Bool) {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    if enableSpring != joint.prismaticJoint.pointee.enableSpring {
        joint.prismaticJoint.pointee.enableSpring = enableSpring
        joint.prismaticJoint.pointee.springImpulse = 0.0
    }
}

/// Is the prismatic joint spring enabled or not?
public func b2PrismaticJoint_IsSpringEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.enableSpring
}

/// Set the prismatic joint stiffness in Hertz.
/// This should usually be less than a quarter of the simulation rate. For example, if the simulation
/// runs at 60Hz then the joint stiffness should be 15Hz or less.
public func b2PrismaticJoint_SetSpringHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    joint.prismaticJoint.pointee.hertz = hertz
}

/// Get the prismatic joint stiffness in Hertz
public func b2PrismaticJoint_GetSpringHertz(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.hertz
}

/// Set the prismatic joint damping ratio (non-dimensional)
public func b2PrismaticJoint_SetSpringDampingRatio(_ jointId: b2JointId, _ dampingRatio: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    joint.prismaticJoint.pointee.dampingRatio = dampingRatio
}

/// Get the prismatic spring damping ratio (non-dimensional)
public func b2PrismaticJoint_GetSpringDampingRatio(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.dampingRatio
}

/// Set the prismatic joint spring target translation, usually in meters
public func b2PrismaticJoint_SetTargetTranslation(_ jointId: b2JointId, _ translation: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(translation)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    joint.prismaticJoint.pointee.targetTranslation = translation
}

/// Get the prismatic joint spring target translation, usually in meters
public func b2PrismaticJoint_GetTargetTranslation(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.targetTranslation
}

/// Enable/disable a prismatic joint limit
public func b2PrismaticJoint_EnableLimit(_ jointId: b2JointId, _ enableLimit: Bool) {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    if enableLimit != joint.prismaticJoint.pointee.enableLimit {
        joint.prismaticJoint.pointee.enableLimit = enableLimit
        joint.prismaticJoint.pointee.lowerImpulse = 0.0
        joint.prismaticJoint.pointee.upperImpulse = 0.0
    }
}

/// Is the prismatic joint limit enabled?
public func b2PrismaticJoint_IsLimitEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.enableLimit
}

/// Get the prismatic joint lower limit
public func b2PrismaticJoint_GetLowerLimit(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.lowerTranslation
}

/// Get the prismatic joint upper limit
public func b2PrismaticJoint_GetUpperLimit(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.upperTranslation
}

/// Set the prismatic joint limits
public func b2PrismaticJoint_SetLimits(_ jointId: b2JointId, _ lower: Float, _ upper: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(lower)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(upper)) else { return }

    B2_ASSERT(lower <= upper)

    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    joint.prismaticJoint.pointee.lowerTranslation = b2MinFloat(lower, upper)
    joint.prismaticJoint.pointee.upperTranslation = b2MaxFloat(lower, upper)
}

/// Enable/disable a prismatic joint motor
public func b2PrismaticJoint_EnableMotor(_ jointId: b2JointId, _ enableMotor: Bool) {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    if enableMotor != joint.prismaticJoint.pointee.enableMotor {
        joint.prismaticJoint.pointee.enableMotor = enableMotor
        joint.prismaticJoint.pointee.motorImpulse = 0.0
    }
}

/// Is the prismatic joint motor enabled?
public func b2PrismaticJoint_IsMotorEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.enableMotor
}

/// Set the prismatic joint motor speed, usually in meters per second
public func b2PrismaticJoint_SetTargetMotorSpeed(_ jointId: b2JointId, _ motorSpeed: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(motorSpeed)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    joint.prismaticJoint.pointee.motorSpeed = motorSpeed
}

/// Get the prismatic joint motor speed, usually in meters per second
public func b2PrismaticJoint_GetTargetMotorSpeed(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.motorSpeed
}

/// Get the prismatic joint current motor force, usually in newtons
public func b2PrismaticJoint_GetCurrentMotorForce(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let base = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return world.pointee.inv_h * base.prismaticJoint.pointee.motorImpulse
}

/// Set the prismatic joint maximum motor force, usually in newtons
public func b2PrismaticJoint_SetMaxMotorForce(_ jointId: b2JointId, _ force: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(force)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    joint.prismaticJoint.pointee.maxMotorForce = force
}

/// Get the prismatic joint maximum motor force, usually in newtons
public func b2PrismaticJoint_GetMaxMotorForce(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    return joint.prismaticJoint.pointee.maxMotorForce
}

/// Get the current joint translation, usually in meters.
public func b2PrismaticJoint_GetCurrentTranslation(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let jointSim = b2GetJointSimCheckType(jointId, b2_prismaticJoint)!
    // Relative to body A so the difference stays in float precision far from the origin
    let wxfA = b2GetBodyTransform(world, jointSim.pointee.bodyIdA)
    let transformA = b2ToRelativeTransform(wxfA, wxfA.p)
    let transformB = b2ToRelativeTransform(b2GetBodyTransform(world, jointSim.pointee.bodyIdB), wxfA.p)

    let localAxisA = b2RotateVector(jointSim.pointee.localFrameA.q, b2Vec2(x: 1.0, y: 0.0))
    let axisA = b2RotateVector(transformA.q, localAxisA)
    let pA = b2TransformPoint(transformA, jointSim.pointee.localFrameA.p)
    let pB = b2TransformPoint(transformB, jointSim.pointee.localFrameB.p)
    let d = b2Sub(pB, pA)
    let translation = b2Dot(d, axisA)
    return translation
}

/// Get the current joint translation speed, usually in meters per second.
public func b2PrismaticJoint_GetCurrentSpeed(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    B2_ASSERT(joint.pointee.type == b2_prismaticJoint)
    let base = b2GetJointSim(world, joint)
    B2_ASSERT(base.pointee.type == b2_prismaticJoint)

    let bodyA = b2Array_Get(world.pointee.bodies, base.pointee.bodyIdA)
    let bodyB = b2Array_Get(world.pointee.bodies, base.pointee.bodyIdB)
    let bodySimA = b2GetBodySim(world, bodyA)
    let bodySimB = b2GetBodySim(world, bodyB)
    let bodyStateA = b2GetBodyState(world, bodyA)
    let bodyStateB = b2GetBodyState(world, bodyB)

    let qA = bodySimA.pointee.transform.q
    let qB = bodySimB.pointee.transform.q

    let localAxisA = b2RotateVector(base.pointee.localFrameA.q, b2Vec2(x: 1.0, y: 0.0))
    let axisA = b2RotateVector(qA, localAxisA)
    let rA = b2RotateVector(qA, b2Sub(base.pointee.localFrameA.p, bodySimA.pointee.localCenter))
    let rB = b2RotateVector(qB, b2Sub(base.pointee.localFrameB.p, bodySimB.pointee.localCenter))

    // Difference the centers in double so the speed stays exact far from the origin
    let dc = b2SubPos(bodySimB.pointee.center, bodySimA.pointee.center)
    let d = b2Add(dc, b2Sub(rB, rA))

    let vA = bodyStateA != nil ? bodyStateA!.pointee.linearVelocity : b2Vec2_zero
    let vB = bodyStateB != nil ? bodyStateB!.pointee.linearVelocity : b2Vec2_zero
    let wA: Float = bodyStateA != nil ? bodyStateA!.pointee.angularVelocity : 0.0
    let wB: Float = bodyStateB != nil ? bodyStateB!.pointee.angularVelocity : 0.0

    let vRel = b2Sub(b2Add(vB, b2CrossSV(wB, rB)), b2Add(vA, b2CrossSV(wA, rA)))
    let speed = b2Dot(d, b2CrossSV(wA, axisA)) + b2Dot(axisA, vRel)
    return speed
}

func b2GetPrismaticJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2 {
    let qA = b2GetBodyTransform(world, base.pointee.bodyIdA).q

    let joint = base.prismaticJoint

    let localAxisA = b2RotateVector(base.pointee.localFrameA.q, b2Vec2(x: 1.0, y: 0.0))
    let axisA = b2RotateVector(qA, localAxisA)
    let perpA = b2LeftPerp(axisA)

    let inv_h = world.pointee.inv_h
    let perpForce = inv_h * joint.pointee.impulse.x
    let axialForce = inv_h * (joint.pointee.motorImpulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse)

    let force = b2Add(b2MulSV(perpForce, perpA), b2MulSV(axialForce, axisA))
    return force
}

func b2GetPrismaticJointTorque(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> Float {
    world.pointee.inv_h * base.prismaticJoint.pointee.impulse.y
}

// Linear constraint (point-to-line)
// d = pB - pA = xB + rB - xA - rA
// C = dot(perp, d)
// Cdot = dot(d, cross(wA, perp)) + dot(perp, vB + cross(wB, rB) - vA - cross(wA, rA))
//      = -dot(perp, vA) - dot(cross(rA + d, perp), wA) + dot(perp, vB) + dot(cross(rB, perp), vB)
// J = [-perp, -cross(rA + d, perp), perp, cross(rB, perp)]
//
// Angular constraint
// C = aB - aA + a_initial
// Cdot = wB - wA
// J = [0 0 -1 0 0 1]
//
// K = J * invM * JT
//
// J = [-a -sA a sB]
//     [0  -1  0  1]
// a = perp
// sA = cross(rA + d, a) = cross(pB - xA, a)
// sB = cross(rB, a) = cross(pB - xB, a)

// Motor/Limit linear constraint
// C = dot(axA, d)
// Cdot = -dot(axA, vA) - dot(cross(rA + d, axA), wA) + dot(axA, vB) + dot(cross(rB, axA), vB)
// J = [-axA -cross(rA + d, axA) axA cross(rB, ax1)]

// Predictive limit is applied even when the limit is not active.
// Prevents a constraint speed that can lead to a constraint error in one time step.
// Want C2 = C1 + h * Cdot >= 0
// Or:
// Cdot + C1/h >= 0
// I do not apply a negative constraint error because that is handled in position correction.
// So:
// Cdot + max(C1, 0)/h >= 0

// Block Solver
// We develop a block solver that includes the angular and linear constraints. This makes the limit stiffer.
//
// The Jacobian has 2 rows:
// J = [-uT -s1 uT s2] // linear
//     [0   -1   0  1] // angular
//
// u = perp
// s1 = cross(d + r1, u), s2 = cross(r2, u)
// a1 = cross(d + r1, v), a2 = cross(r2, v)

func b2PreparePrismaticJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_prismaticJoint)

    // chase body id to the solver set where the body lives
    let idA = base.pointee.bodyIdA
    let idB = base.pointee.bodyIdB

    let world = context.pointee.world!

    let bodyA = b2Array_Get(world.pointee.bodies, idA)
    let bodyB = b2Array_Get(world.pointee.bodies, idB)

    B2_ASSERT(bodyA.pointee.setIndex == b2_awakeSet || bodyB.pointee.setIndex == b2_awakeSet)
    let setA = b2Array_Get(world.pointee.solverSets, bodyA.pointee.setIndex)
    let setB = b2Array_Get(world.pointee.solverSets, bodyB.pointee.setIndex)

    let localIndexA = bodyA.pointee.localIndex
    let localIndexB = bodyB.pointee.localIndex

    let bodySimA = b2Array_Get(setA.pointee.bodySims, localIndexA)
    let bodySimB = b2Array_Get(setB.pointee.bodySims, localIndexB)

    let mA = bodySimA.pointee.invMass
    let iA = bodySimA.pointee.invInertia
    let mB = bodySimB.pointee.invMass
    let iB = bodySimB.pointee.invInertia

    base.pointee.invMassA = mA
    base.pointee.invMassB = mB
    base.pointee.invIA = iA
    base.pointee.invIB = iB

    let joint = base.prismaticJoint
    joint.pointee.indexA = bodyA.pointee.setIndex == b2_awakeSet ? localIndexA : B2_NULL_INDEX
    joint.pointee.indexB = bodyB.pointee.setIndex == b2_awakeSet ? localIndexB : B2_NULL_INDEX

    // Compute joint anchor frames with world space rotation, relative to center of mass
    joint.pointee.frameA.q = b2MulRot(bodySimA.pointee.transform.q, base.pointee.localFrameA.q)
    joint.pointee.frameA.p = b2RotateVector(bodySimA.pointee.transform.q, b2Sub(base.pointee.localFrameA.p, bodySimA.pointee.localCenter))
    joint.pointee.frameB.q = b2MulRot(bodySimB.pointee.transform.q, base.pointee.localFrameB.q)
    joint.pointee.frameB.p = b2RotateVector(bodySimB.pointee.transform.q, b2Sub(base.pointee.localFrameB.p, bodySimB.pointee.localCenter))

    // Compute the initial center delta. Incremental position updates are relative to this.
    joint.pointee.deltaCenter = b2SubPos(bodySimB.pointee.center, bodySimA.pointee.center)

    joint.pointee.springSoftness = b2MakeSoft(joint.pointee.hertz, joint.pointee.dampingRatio, context.pointee.h)

    if context.pointee.enableWarmStarting == false {
        joint.pointee.impulse = b2Vec2_zero
        joint.pointee.springImpulse = 0.0
        joint.pointee.motorImpulse = 0.0
        joint.pointee.lowerImpulse = 0.0
        joint.pointee.upperImpulse = 0.0
    }
}

func b2WarmStartPrismaticJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_prismaticJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let joint = base.prismaticJoint

        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        let d = b2Add(b2Add(b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition), joint.pointee.deltaCenter), b2Sub(rB, rA))

        var axisA = b2RotateVector(joint.pointee.frameA.q, b2Vec2(x: 1.0, y: 0.0))
        axisA = b2RotateVector(stateA.pointee.deltaRotation, axisA)

        // impulse is applied at anchor point on body B
        let a1 = b2Cross(b2Add(rA, d), axisA)
        let a2 = b2Cross(rB, axisA)
        let axialImpulse = joint.pointee.springImpulse + joint.pointee.motorImpulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse

        // perpendicular constraint
        let perpA = b2LeftPerp(axisA)
        let s1 = b2Cross(b2Add(rA, d), perpA)
        let s2 = b2Cross(rB, perpA)
        let perpImpulse = joint.pointee.impulse.x
        let angleImpulse = joint.pointee.impulse.y

        let P = b2Add(b2MulSV(axialImpulse, axisA), b2MulSV(perpImpulse, perpA))
        let LA = axialImpulse * a1 + perpImpulse * s1 + angleImpulse
        let LB = axialImpulse * a2 + perpImpulse * s2 + angleImpulse

        if stateA.pointee.flags & b2_dynamicFlag != 0 {
            stateA.pointee.linearVelocity = b2MulSub(stateA.pointee.linearVelocity, mA, P)
            stateA.pointee.angularVelocity -= iA * LA
        }

        if stateB.pointee.flags & b2_dynamicFlag != 0 {
            stateB.pointee.linearVelocity = b2MulAdd(stateB.pointee.linearVelocity, mB, P)
            stateB.pointee.angularVelocity += iB * LB
        }
    }
}

func b2SolvePrismaticJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool) {
    B2_ASSERT(base.pointee.type == b2_prismaticJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let joint = base.prismaticJoint

        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        var vA = stateA.pointee.linearVelocity
        var wA = stateA.pointee.angularVelocity
        var vB = stateB.pointee.linearVelocity
        var wB = stateB.pointee.angularVelocity

        let qA = b2MulRot(stateA.pointee.deltaRotation, joint.pointee.frameA.q)
        let qB = b2MulRot(stateB.pointee.deltaRotation, joint.pointee.frameB.q)
        let relQ = b2InvMulRot(qA, qB)

        // current anchors
        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        let d = b2Add(b2Add(b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition), joint.pointee.deltaCenter), b2Sub(rB, rA))

        var axisA = b2RotateVector(joint.pointee.frameA.q, b2Vec2(x: 1.0, y: 0.0))
        axisA = b2RotateVector(stateA.pointee.deltaRotation, axisA)
        let translation = b2Dot(axisA, d)

        // These scalars are for torques generated by axial forces
        let a1 = b2Cross(b2Add(rA, d), axisA)
        let a2 = b2Cross(rB, axisA)

        let k = mA + mB + iA * a1 * a1 + iB * a2 * a2
        let axialMass: Float = k > 0.0 ? 1.0 / k : 0.0

        let softness = base.pointee.constraintSoftness

        // spring constraint
        if joint.pointee.enableSpring {
            // This is a real spring and should be applied even during relax
            let C = translation - joint.pointee.targetTranslation
            let bias = joint.pointee.springSoftness.biasRate * C
            let massScale = joint.pointee.springSoftness.massScale
            let impulseScale = joint.pointee.springSoftness.impulseScale

            let Cdot = b2Dot(axisA, b2Sub(vB, vA)) + a2 * wB - a1 * wA
            let deltaImpulse = -massScale * axialMass * (Cdot + bias) - impulseScale * joint.pointee.springImpulse
            joint.pointee.springImpulse += deltaImpulse

            let P = b2MulSV(deltaImpulse, axisA)
            let LA = deltaImpulse * a1
            let LB = deltaImpulse * a2

            vA = b2MulSub(vA, mA, P)
            wA -= iA * LA
            vB = b2MulAdd(vB, mB, P)
            wB += iB * LB
        }

        // Solve motor constraint
        if joint.pointee.enableMotor {
            let Cdot = b2Dot(axisA, b2Sub(vB, vA)) + a2 * wB - a1 * wA
            var impulse = axialMass * (joint.pointee.motorSpeed - Cdot)
            let oldImpulse = joint.pointee.motorImpulse
            let maxImpulse = context.pointee.h * joint.pointee.maxMotorForce
            joint.pointee.motorImpulse = b2ClampFloat(joint.pointee.motorImpulse + impulse, -maxImpulse, maxImpulse)
            impulse = joint.pointee.motorImpulse - oldImpulse

            let P = b2MulSV(impulse, axisA)
            let LA = impulse * a1
            let LB = impulse * a2

            vA = b2MulSub(vA, mA, P)
            wA -= iA * LA
            vB = b2MulAdd(vB, mB, P)
            wB += iB * LB
        }

        if joint.pointee.enableLimit {
            // Clamp the speculative distance to a reasonable value
            let speculativeDistance = 0.25 * (joint.pointee.upperTranslation - joint.pointee.lowerTranslation)

            // Lower limit
            do {
                let C = translation - joint.pointee.lowerTranslation

                if C < speculativeDistance {
                    var bias: Float = 0.0
                    var massScale: Float = 1.0
                    var impulseScale: Float = 0.0

                    if C > 0.0 {
                        // speculation
                        let safe = b2GetLengthUnitsPerMeter()
                        bias = b2MinFloat(C, safe) * context.pointee.inv_h
                    } else if useBias {
                        bias = softness.biasRate * C
                        massScale = softness.massScale
                        impulseScale = softness.impulseScale
                    }

                    let oldImpulse = joint.pointee.lowerImpulse
                    let Cdot = b2Dot(axisA, b2Sub(vB, vA)) + a2 * wB - a1 * wA
                    var deltaImpulse = -axialMass * massScale * (Cdot + bias) - impulseScale * oldImpulse
                    joint.pointee.lowerImpulse = b2MaxFloat(oldImpulse + deltaImpulse, 0.0)
                    deltaImpulse = joint.pointee.lowerImpulse - oldImpulse

                    let P = b2MulSV(deltaImpulse, axisA)
                    let LA = deltaImpulse * a1
                    let LB = deltaImpulse * a2

                    vA = b2MulSub(vA, mA, P)
                    wA -= iA * LA
                    vB = b2MulAdd(vB, mB, P)
                    wB += iB * LB
                } else {
                    joint.pointee.lowerImpulse = 0.0
                }
            }

            // Upper limit
            // Note: signs are flipped to keep C positive when the constraint is satisfied.
            // This also keeps the impulse positive when the limit is active.
            do {
                // sign flipped
                let C = joint.pointee.upperTranslation - translation

                if C < speculativeDistance {
                    var bias: Float = 0.0
                    var massScale: Float = 1.0
                    var impulseScale: Float = 0.0

                    if C > 0.0 {
                        // speculation
                        let safe = b2GetLengthUnitsPerMeter()
                        bias = b2MinFloat(C, safe) * context.pointee.inv_h
                    } else if useBias {
                        bias = softness.biasRate * C
                        massScale = softness.massScale
                        impulseScale = softness.impulseScale
                    }

                    let oldImpulse = joint.pointee.upperImpulse

                    // sign flipped
                    let Cdot = b2Dot(axisA, b2Sub(vA, vB)) + a1 * wA - a2 * wB
                    var deltaImpulse = -axialMass * massScale * (Cdot + bias) - impulseScale * oldImpulse
                    joint.pointee.upperImpulse = b2MaxFloat(oldImpulse + deltaImpulse, 0.0)
                    deltaImpulse = joint.pointee.upperImpulse - oldImpulse

                    let P = b2MulSV(deltaImpulse, axisA)
                    let LA = deltaImpulse * a1
                    let LB = deltaImpulse * a2

                    // sign flipped
                    vA = b2MulAdd(vA, mA, P)
                    wA += iA * LA
                    vB = b2MulSub(vB, mB, P)
                    wB -= iB * LB
                } else {
                    joint.pointee.upperImpulse = 0.0
                }
            }
        }

        // Solve the prismatic constraint in block form
        do {
            let perpA = b2LeftPerp(axisA)

            // These scalars are for torques generated by the perpendicular constraint force
            let s1 = b2Cross(b2Add(d, rA), perpA)
            let s2 = b2Cross(rB, perpA)

            var Cdot = b2Vec2()
            Cdot.x = b2Dot(perpA, b2Sub(vB, vA)) + s2 * wB - s1 * wA
            Cdot.y = wB - wA

            var bias = b2Vec2_zero
            var massScale: Float = 1.0
            var impulseScale: Float = 0.0
            if useBias {
                var C = b2Vec2()
                C.x = b2Dot(perpA, d)
                C.y = b2Rot_GetAngle(relQ)

                bias = b2MulSV(softness.biasRate, C)
                massScale = softness.massScale
                impulseScale = softness.impulseScale
            }

            let k11 = mA + mB + iA * s1 * s1 + iB * s2 * s2
            let k12 = iA * s1 + iB * s2
            var k22 = iA + iB
            if k22 == 0.0 {
                // For bodies with fixed rotation.
                k22 = 1.0
            }

            let K = b2Mat22(cx: b2Vec2(x: k11, y: k12), cy: b2Vec2(x: k12, y: k22))

            let b = b2Solve22(K, b2Add(Cdot, bias))
            var deltaImpulse = b2Vec2()
            deltaImpulse.x = -massScale * b.x - impulseScale * joint.pointee.impulse.x
            deltaImpulse.y = -massScale * b.y - impulseScale * joint.pointee.impulse.y

            joint.pointee.impulse.x += deltaImpulse.x
            joint.pointee.impulse.y += deltaImpulse.y

            let P = b2MulSV(deltaImpulse.x, perpA)
            let LA = deltaImpulse.x * s1 + deltaImpulse.y
            let LB = deltaImpulse.x * s2 + deltaImpulse.y

            vA = b2MulSub(vA, mA, P)
            wA -= iA * LA
            vB = b2MulAdd(vB, mB, P)
            wB += iB * LB
        }

        B2_ASSERT(b2IsValidVec2(vA))
        B2_ASSERT(b2IsValidFloat(wA))
        B2_ASSERT(b2IsValidVec2(vB))
        B2_ASSERT(b2IsValidFloat(wB))

        if stateA.pointee.flags & b2_dynamicFlag != 0 {
            stateA.pointee.linearVelocity = vA
            stateA.pointee.angularVelocity = wA
        }

        if stateB.pointee.flags & b2_dynamicFlag != 0 {
            stateB.pointee.linearVelocity = vB
            stateB.pointee.angularVelocity = wB
        }
    }
}

func b2DrawPrismaticJoint(
    _ draw: UnsafeMutablePointer<b2DebugDraw>, _ base: UnsafeMutablePointer<b2JointSim>, _ transformA: b2WorldTransform,
    _ transformB: b2WorldTransform, _ drawScale: Float
) {
    B2_ASSERT(base.pointee.type == b2_prismaticJoint)

    let joint = base.prismaticJoint

    let frameA = b2MulWorldTransforms(transformA, base.pointee.localFrameA)
    let frameB = b2MulWorldTransforms(transformB, base.pointee.localFrameB)
    let axisA = b2RotateVector(frameA.q, b2Vec2(x: 1.0, y: 0.0))

    draw.pointee.DrawLineFcn!(frameA.p, frameB.p, b2_colorDimGray, draw.pointee.context)

    if joint.pointee.enableLimit {
        let b: Float = 0.25 * drawScale
        let lower = b2OffsetPos(frameA.p, b2MulSV(joint.pointee.lowerTranslation, axisA))
        let upper = b2OffsetPos(frameA.p, b2MulSV(joint.pointee.upperTranslation, axisA))
        let perp = b2LeftPerp(axisA)
        draw.pointee.DrawLineFcn!(lower, upper, b2_colorGray, draw.pointee.context)
        draw.pointee.DrawLineFcn!(
            b2OffsetPos(lower, b2MulSV(-b, perp)), b2OffsetPos(lower, b2MulSV(b, perp)), b2_colorGreen, draw.pointee.context
        )
        draw.pointee.DrawLineFcn!(
            b2OffsetPos(upper, b2MulSV(-b, perp)), b2OffsetPos(upper, b2MulSV(b, perp)), b2_colorRed, draw.pointee.context
        )
    } else {
        draw.pointee.DrawLineFcn!(b2OffsetPos(frameA.p, b2Neg(axisA)), b2OffsetPos(frameA.p, axisA), b2_colorGray, draw.pointee.context)
    }

    if joint.pointee.enableSpring {
        let p = b2OffsetPos(frameA.p, b2MulSV(joint.pointee.targetTranslation, axisA))
        draw.pointee.DrawPointFcn!(p, 8.0, b2_colorViolet, draw.pointee.context)
    }

    draw.pointee.DrawPointFcn!(frameA.p, 5.0, b2_colorGray, draw.pointee.context)
    draw.pointee.DrawPointFcn!(frameB.p, 5.0, b2_colorBlue, draw.pointee.context)
}
