//
//  MotorJoint.swift
//  Physics2D
//
//  Box2D's motor_joint.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Recording (`B2_REC*`) is left out, as everywhere in the port.
//

/// Set the desired relative linear velocity in meters per second
public func b2MotorJoint_SetLinearVelocity(_ jointId: b2JointId, _ velocity: b2Vec2) {
    guard B2_CHECK_INPUT(b2IsValidVec2(velocity)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.linearVelocity = velocity
}

/// Get the desired relative linear velocity in meters per second
public func b2MotorJoint_GetLinearVelocity(_ jointId: b2JointId) -> b2Vec2 {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.linearVelocity
}

/// Set the desired relative angular velocity in radians per second
public func b2MotorJoint_SetAngularVelocity(_ jointId: b2JointId, _ velocity: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(velocity)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.angularVelocity = velocity
}

/// Get the desired relative angular velocity in radians per second
public func b2MotorJoint_GetAngularVelocity(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.angularVelocity
}

/// Set the motor joint maximum torque, usually in newton-meters
public func b2MotorJoint_SetMaxVelocityTorque(_ jointId: b2JointId, _ maxTorque: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(maxTorque)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.maxVelocityTorque = maxTorque
}

/// Get the motor joint maximum torque, usually in newton-meters
public func b2MotorJoint_GetMaxVelocityTorque(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.maxVelocityTorque
}

/// Set the motor joint maximum force, usually in newtons
public func b2MotorJoint_SetMaxVelocityForce(_ jointId: b2JointId, _ maxForce: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(maxForce)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.maxVelocityForce = maxForce
}

/// Get the motor joint maximum force, usually in newtons
public func b2MotorJoint_GetMaxVelocityForce(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.maxVelocityForce
}

/// Set the spring linear hertz stiffness
public func b2MotorJoint_SetLinearHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.linearHertz = hertz
}

/// Get the spring linear hertz stiffness
public func b2MotorJoint_GetLinearHertz(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.linearHertz
}

/// Set the spring linear damping ratio. Use 1.0 for critical damping.
public func b2MotorJoint_SetLinearDampingRatio(_ jointId: b2JointId, _ damping: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(damping)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.linearDampingRatio = damping
}

/// Get the spring linear damping ratio.
public func b2MotorJoint_GetLinearDampingRatio(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.linearDampingRatio
}

/// Set the spring angular hertz stiffness
public func b2MotorJoint_SetAngularHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.angularHertz = hertz
}

/// Get the spring angular hertz stiffness
public func b2MotorJoint_GetAngularHertz(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.angularHertz
}

/// Set the spring angular damping ratio. Use 1.0 for critical damping.
public func b2MotorJoint_SetAngularDampingRatio(_ jointId: b2JointId, _ damping: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(damping)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.angularDampingRatio = damping
}

/// Get the spring angular damping ratio.
public func b2MotorJoint_GetAngularDampingRatio(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.angularDampingRatio
}

/// Set the maximum spring force in newtons.
public func b2MotorJoint_SetMaxSpringForce(_ jointId: b2JointId, _ maxForce: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(maxForce)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.maxSpringForce = b2MaxFloat(0.0, maxForce)
}

/// Get the maximum spring force in newtons.
public func b2MotorJoint_GetMaxSpringForce(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.maxSpringForce
}

/// Set the maximum spring torque in newtons * meters
public func b2MotorJoint_SetMaxSpringTorque(_ jointId: b2JointId, _ maxTorque: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(maxTorque)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    joint.motorJoint.pointee.maxSpringTorque = b2MaxFloat(0.0, maxTorque)
}

/// Get the maximum spring torque in newtons * meters
public func b2MotorJoint_GetMaxSpringTorque(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_motorJoint)!
    return joint.motorJoint.pointee.maxSpringTorque
}

func b2GetMotorJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2 {
    let force = b2MulSV(world.pointee.inv_h, b2Add(base.motorJoint.pointee.linearVelocityImpulse, base.motorJoint.pointee.linearSpringImpulse))
    return force
}

func b2GetMotorJointTorque(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> Float {
    world.pointee.inv_h * (base.motorJoint.pointee.angularVelocityImpulse + base.motorJoint.pointee.angularSpringImpulse)
}

// Point-to-point constraint
// C = p2 - p1
// Cdot = v2 - v1
//      = v2 + cross(w2, r2) - v1 - cross(w1, r1)
// J = [-I -r1_skew I r2_skew ]
// Identity used:
// w k % (rx i + ry j) = w * (-ry i + rx j)

// Angle constraint
// C = angle2 - angle1 - referenceAngle
// Cdot = w2 - w1
// J = [0 0 -1 0 0 1]
// K = invI1 + invI2

func b2PrepareMotorJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_motorJoint)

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

    let joint = base.motorJoint
    joint.pointee.indexA = bodyA.pointee.setIndex == b2_awakeSet ? localIndexA : B2_NULL_INDEX
    joint.pointee.indexB = bodyB.pointee.setIndex == b2_awakeSet ? localIndexB : B2_NULL_INDEX

    // Compute joint anchor frames with world space rotation, relative to center of mass
    joint.pointee.frameA.q = b2MulRot(bodySimA.pointee.transform.q, base.pointee.localFrameA.q)
    joint.pointee.frameA.p = b2RotateVector(bodySimA.pointee.transform.q, b2Sub(base.pointee.localFrameA.p, bodySimA.pointee.localCenter))
    joint.pointee.frameB.q = b2MulRot(bodySimB.pointee.transform.q, base.pointee.localFrameB.q)
    joint.pointee.frameB.p = b2RotateVector(bodySimB.pointee.transform.q, b2Sub(base.pointee.localFrameB.p, bodySimB.pointee.localCenter))

    // Compute the initial center delta. Incremental position updates are relative to this.
    joint.pointee.deltaCenter = b2SubPos(bodySimB.pointee.center, bodySimA.pointee.center)

    let rA = joint.pointee.frameA.p
    let rB = joint.pointee.frameB.p

    joint.pointee.linearSpring = b2MakeSoft(joint.pointee.linearHertz, joint.pointee.linearDampingRatio, context.pointee.h)
    joint.pointee.angularSpring = b2MakeSoft(joint.pointee.angularHertz, joint.pointee.angularDampingRatio, context.pointee.h)

    var kl = b2Mat22()
    kl.cx.x = mA + mB + rA.y * rA.y * iA + rB.y * rB.y * iB
    kl.cx.y = -rA.y * rA.x * iA - rB.y * rB.x * iB
    kl.cy.x = kl.cx.y
    kl.cy.y = mA + mB + rA.x * rA.x * iA + rB.x * rB.x * iB
    joint.pointee.linearMass = b2GetInverse22(kl)

    let ka = iA + iB
    joint.pointee.angularMass = ka > 0.0 ? 1.0 / ka : 0.0

    if context.pointee.enableWarmStarting == false {
        joint.pointee.linearVelocityImpulse = b2Vec2_zero
        joint.pointee.angularVelocityImpulse = 0.0
        joint.pointee.linearSpringImpulse = b2Vec2_zero
        joint.pointee.angularSpringImpulse = 0.0
    }
}

func b2WarmStartMotorJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_motorJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    let joint = base.motorJoint

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        let linearImpulse = b2Add(joint.pointee.linearVelocityImpulse, joint.pointee.linearSpringImpulse)
        let angularImpulse = joint.pointee.angularVelocityImpulse + joint.pointee.angularSpringImpulse

        if stateA.pointee.flags & b2_dynamicFlag != 0 {
            stateA.pointee.linearVelocity = b2MulSub(stateA.pointee.linearVelocity, mA, linearImpulse)
            stateA.pointee.angularVelocity -= iA * (b2Cross(rA, linearImpulse) + angularImpulse)
        }

        if stateB.pointee.flags & b2_dynamicFlag != 0 {
            stateB.pointee.linearVelocity = b2MulAdd(stateB.pointee.linearVelocity, mB, linearImpulse)
            stateB.pointee.angularVelocity += iB * (b2Cross(rB, linearImpulse) + angularImpulse)
        }
    }
}

func b2SolveMotorJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_motorJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let joint = base.motorJoint
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        var vA = stateA.pointee.linearVelocity
        var wA = stateA.pointee.angularVelocity
        var vB = stateB.pointee.linearVelocity
        var wB = stateB.pointee.angularVelocity

        // angular spring
        if joint.pointee.maxSpringTorque > 0.0 && joint.pointee.angularHertz > 0.0 {
            let qA = b2MulRot(stateA.pointee.deltaRotation, joint.pointee.frameA.q)
            let qB = b2MulRot(stateB.pointee.deltaRotation, joint.pointee.frameB.q)
            let relQ = b2InvMulRot(qA, qB)

            let c = b2Rot_GetAngle(relQ)
            let bias = joint.pointee.angularSpring.biasRate * c
            let massScale = joint.pointee.angularSpring.massScale
            let impulseScale = joint.pointee.angularSpring.impulseScale

            let cdot = wB - wA

            let maxImpulse = context.pointee.h * joint.pointee.maxSpringTorque
            let oldImpulse = joint.pointee.angularSpringImpulse
            var impulse = -massScale * joint.pointee.angularMass * (cdot + bias) - impulseScale * oldImpulse
            joint.pointee.angularSpringImpulse = b2ClampFloat(oldImpulse + impulse, -maxImpulse, maxImpulse)
            impulse = joint.pointee.angularSpringImpulse - oldImpulse

            wA -= iA * impulse
            wB += iB * impulse
        }

        // angular velocity
        if joint.pointee.maxVelocityTorque > 0.0 {
            let cdot = wB - wA - joint.pointee.angularVelocity
            var impulse = -joint.pointee.angularMass * cdot

            let maxImpulse = context.pointee.h * joint.pointee.maxVelocityTorque
            let oldImpulse = joint.pointee.angularVelocityImpulse
            joint.pointee.angularVelocityImpulse = b2ClampFloat(oldImpulse + impulse, -maxImpulse, maxImpulse)
            impulse = joint.pointee.angularVelocityImpulse - oldImpulse

            wA -= iA * impulse
            wB += iB * impulse
        }

        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        // linear spring
        if joint.pointee.maxSpringForce > 0.0 && joint.pointee.linearHertz > 0.0 {
            let dcA = stateA.pointee.deltaPosition
            let dcB = stateB.pointee.deltaPosition
            let c = b2Add(b2Add(b2Sub(dcB, dcA), b2Sub(rB, rA)), joint.pointee.deltaCenter)

            let bias = b2MulSV(joint.pointee.linearSpring.biasRate, c)
            let massScale = joint.pointee.linearSpring.massScale
            let impulseScale = joint.pointee.linearSpring.impulseScale

            var cdot = b2Sub(b2Add(vB, b2CrossSV(wB, rB)), b2Add(vA, b2CrossSV(wA, rA)))
            cdot = b2Add(cdot, bias)

            // Updating the effective mass here may be overkill
            var kl = b2Mat22()
            kl.cx.x = mA + mB + rA.y * rA.y * iA + rB.y * rB.y * iB
            kl.cx.y = -rA.y * rA.x * iA - rB.y * rB.x * iB
            kl.cy.x = kl.cx.y
            kl.cy.y = mA + mB + rA.x * rA.x * iA + rB.x * rB.x * iB
            joint.pointee.linearMass = b2GetInverse22(kl)

            let b = b2MulMV(joint.pointee.linearMass, cdot)

            let oldImpulse = joint.pointee.linearSpringImpulse
            var impulse = b2Vec2(
                x: -massScale * b.x - impulseScale * oldImpulse.x,
                y: -massScale * b.y - impulseScale * oldImpulse.y
            )

            let maxImpulse = context.pointee.h * joint.pointee.maxSpringForce
            joint.pointee.linearSpringImpulse = b2Add(joint.pointee.linearSpringImpulse, impulse)

            if b2LengthSquared(joint.pointee.linearSpringImpulse) > maxImpulse * maxImpulse {
                joint.pointee.linearSpringImpulse = b2Normalize(joint.pointee.linearSpringImpulse)
                joint.pointee.linearSpringImpulse.x *= maxImpulse
                joint.pointee.linearSpringImpulse.y *= maxImpulse
            }

            impulse = b2Sub(joint.pointee.linearSpringImpulse, oldImpulse)

            vA = b2MulSub(vA, mA, impulse)
            wA -= iA * b2Cross(rA, impulse)
            vB = b2MulAdd(vB, mB, impulse)
            wB += iB * b2Cross(rB, impulse)
        }

        // linear velocity
        if joint.pointee.maxVelocityForce > 0.0 {
            var cdot = b2Sub(b2Add(vB, b2CrossSV(wB, rB)), b2Add(vA, b2CrossSV(wA, rA)))
            cdot = b2Sub(cdot, joint.pointee.linearVelocity)
            let b = b2MulMV(joint.pointee.linearMass, cdot)
            var impulse = b2Vec2(x: -b.x, y: -b.y)

            let oldImpulse = joint.pointee.linearVelocityImpulse
            let maxImpulse = context.pointee.h * joint.pointee.maxVelocityForce
            joint.pointee.linearVelocityImpulse = b2Add(joint.pointee.linearVelocityImpulse, impulse)

            if b2LengthSquared(joint.pointee.linearVelocityImpulse) > maxImpulse * maxImpulse {
                joint.pointee.linearVelocityImpulse = b2Normalize(joint.pointee.linearVelocityImpulse)
                joint.pointee.linearVelocityImpulse.x *= maxImpulse
                joint.pointee.linearVelocityImpulse.y *= maxImpulse
            }

            impulse = b2Sub(joint.pointee.linearVelocityImpulse, oldImpulse)

            vA = b2MulSub(vA, mA, impulse)
            wA -= iA * b2Cross(rA, impulse)
            vB = b2MulAdd(vB, mB, impulse)
            wB += iB * b2Cross(rB, impulse)
        }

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
