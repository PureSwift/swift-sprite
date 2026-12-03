//
//  RevoluteJoint.swift
//  Physics2D
//
//  Box2D's revolute_joint.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

// Point-to-point constraint
// C = pB - pA
// Cdot = vB - vA
//      = vB + cross(wB, rB) - vA - cross(wA, rA)
// J = [-E -skew(rA) E skew(rB) ]

// Identity used:
// w k % (rx i + ry j) = w * (-ry i + rx j)

// Motor constraint
// Cdot = wB - wA
// J = [0 0 -1 0 0 1]
// K = invIA + invIB

/// Enable/disable the revolute joint spring
public func b2RevoluteJoint_EnableSpring(_ jointId: b2JointId, _ enableSpring: Bool) {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    if enableSpring != joint.revoluteJoint.pointee.enableSpring {
        joint.revoluteJoint.pointee.enableSpring = enableSpring
        joint.revoluteJoint.pointee.springImpulse = 0.0
    }
}

/// It the revolute angular spring enabled?
public func b2RevoluteJoint_IsSpringEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.enableSpring
}

/// Set the revolute joint spring stiffness in Hertz
public func b2RevoluteJoint_SetSpringHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    joint.revoluteJoint.pointee.hertz = hertz
}

/// Get the revolute joint spring stiffness in Hertz
public func b2RevoluteJoint_GetSpringHertz(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.hertz
}

/// Set the revolute joint spring damping ratio, non-dimensional
public func b2RevoluteJoint_SetSpringDampingRatio(_ jointId: b2JointId, _ dampingRatio: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    joint.revoluteJoint.pointee.dampingRatio = dampingRatio
}

/// Get the revolute joint spring damping ratio, non-dimensional
public func b2RevoluteJoint_GetSpringDampingRatio(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.dampingRatio
}

/// Set the revolute joint spring target angle, radians
public func b2RevoluteJoint_SetTargetAngle(_ jointId: b2JointId, _ angle: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(angle)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    joint.revoluteJoint.pointee.targetAngle = angle
}

/// Get the revolute joint spring target angle, radians
public func b2RevoluteJoint_GetTargetAngle(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.targetAngle
}

/// Enable/disable the revolute joint limit
public func b2RevoluteJoint_EnableLimit(_ jointId: b2JointId, _ enableLimit: Bool) {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    if enableLimit != joint.revoluteJoint.pointee.enableLimit {
        joint.revoluteJoint.pointee.enableLimit = enableLimit
        joint.revoluteJoint.pointee.lowerImpulse = 0.0
        joint.revoluteJoint.pointee.upperImpulse = 0.0
    }
}

/// Is the revolute joint limit enabled?
public func b2RevoluteJoint_IsLimitEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.enableLimit
}

/// Get the revolute joint lower limit in radians
public func b2RevoluteJoint_GetLowerLimit(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.lowerAngle
}

/// Get the revolute joint upper limit in radians
public func b2RevoluteJoint_GetUpperLimit(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.upperAngle
}

/// Set the revolute joint limits in radians. It is expected that lower <= upper
/// and that -0.99 * B2_PI <= lower && upper <= -0.99 * B2_PI.
public func b2RevoluteJoint_SetLimits(_ jointId: b2JointId, _ lower: Float, _ upper: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(lower)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(upper)) else { return }

    B2_ASSERT(lower <= upper)

    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    let lowerAngle = b2MinFloat(lower, upper)
    let upperAngle = b2MaxFloat(lower, upper)
    joint.revoluteJoint.pointee.lowerAngle = b2ClampFloat(lowerAngle, -0.99 * B2_PI, 0.99 * B2_PI)
    joint.revoluteJoint.pointee.upperAngle = b2ClampFloat(upperAngle, -0.99 * B2_PI, 0.99 * B2_PI)
}

/// Enable/disable a revolute joint motor
public func b2RevoluteJoint_EnableMotor(_ jointId: b2JointId, _ enableMotor: Bool) {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    if enableMotor != joint.revoluteJoint.pointee.enableMotor {
        joint.revoluteJoint.pointee.enableMotor = enableMotor
        joint.revoluteJoint.pointee.motorImpulse = 0.0
    }
}

/// Is the revolute joint motor enabled?
public func b2RevoluteJoint_IsMotorEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.enableMotor
}

/// Set the revolute joint motor speed in radians per second
public func b2RevoluteJoint_SetTargetMotorSpeed(_ jointId: b2JointId, _ motorSpeed: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(motorSpeed)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    joint.revoluteJoint.pointee.motorSpeed = motorSpeed
}

/// Get the revolute joint motor speed in radians per second
public func b2RevoluteJoint_GetTargetMotorSpeed(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.motorSpeed
}

/// Set the revolute joint maximum motor torque, usually in newton-meters
public func b2RevoluteJoint_SetMaxMotorTorque(_ jointId: b2JointId, _ torque: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(torque)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    joint.revoluteJoint.pointee.maxMotorTorque = torque
}

/// Get the revolute joint maximum motor torque, usually in newton-meters
public func b2RevoluteJoint_GetMaxMotorTorque(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return joint.revoluteJoint.pointee.maxMotorTorque
}

/// Get the revolute joint current angle in radians relative to the reference angle
/// @see b2RevoluteJointDef::referenceAngle
public func b2RevoluteJoint_GetCurrentAngle(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let jointSim = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    let qA = b2MulRot(b2GetBodyTransform(world, jointSim.pointee.bodyIdA).q, jointSim.pointee.localFrameA.q)
    let qB = b2MulRot(b2GetBodyTransform(world, jointSim.pointee.bodyIdB).q, jointSim.pointee.localFrameB.q)

    let angle = b2RelativeAngle(qA, qB)
    return angle
}

/// Get the revolute joint current angular speed in radians per second
public func b2RevoluteJoint_GetCurrentSpeed(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let base = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!

    let bodyA = b2Array_Get(world.pointee.bodies, base.pointee.bodyIdA)
    let bodyB = b2Array_Get(world.pointee.bodies, base.pointee.bodyIdB)
    let bodyStateA = b2GetBodyState(world, bodyA)
    let bodyStateB = b2GetBodyState(world, bodyB)

    let wA: Float = bodyStateA != nil ? bodyStateA!.pointee.angularVelocity : 0.0
    let wB: Float = bodyStateB != nil ? bodyStateB!.pointee.angularVelocity : 0.0

    return wB - wA
}

/// Get the revolute joint current motor torque, usually in newton-meters
public func b2RevoluteJoint_GetCurrentMotorTorque(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_revoluteJoint)!
    return world.pointee.inv_h * joint.revoluteJoint.pointee.motorImpulse
}

func b2GetRevoluteJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2 {
    let force = b2MulSV(world.pointee.inv_h, base.revoluteJoint.pointee.linearImpulse)
    return force
}

func b2GetRevoluteJointTorque(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> Float {
    let revolute = base.revoluteJoint
    let torque = world.pointee.inv_h * (revolute.pointee.motorImpulse + revolute.pointee.lowerImpulse - revolute.pointee.upperImpulse)
    return torque
}

func b2PrepareRevoluteJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_revoluteJoint)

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

    let joint = base.revoluteJoint

    joint.pointee.indexA = bodyA.pointee.setIndex == b2_awakeSet ? localIndexA : B2_NULL_INDEX
    joint.pointee.indexB = bodyB.pointee.setIndex == b2_awakeSet ? localIndexB : B2_NULL_INDEX

    // Compute joint anchor frames with world space rotation, relative to center of mass.
    // Avoid round-off here as much as possible.
    // b2Vec2 pf = (xf.p - c) + rot(xf.q, f.p)
    // pf = xf.p - (xf.p + rot(xf.q, lc)) + rot(xf.q, f.p)
    // pf = rot(xf.q, f.p - lc)
    joint.pointee.frameA.q = b2MulRot(bodySimA.pointee.transform.q, base.pointee.localFrameA.q)
    joint.pointee.frameA.p = b2RotateVector(bodySimA.pointee.transform.q, b2Sub(base.pointee.localFrameA.p, bodySimA.pointee.localCenter))
    joint.pointee.frameB.q = b2MulRot(bodySimB.pointee.transform.q, base.pointee.localFrameB.q)
    joint.pointee.frameB.p = b2RotateVector(bodySimB.pointee.transform.q, b2Sub(base.pointee.localFrameB.p, bodySimB.pointee.localCenter))

    // Compute the initial center delta. Incremental position updates are relative to this.
    joint.pointee.deltaCenter = b2SubPos(bodySimB.pointee.center, bodySimA.pointee.center)

    let k = iA + iB
    joint.pointee.axialMass = k > 0.0 ? 1.0 / k : 0.0

    joint.pointee.springSoftness = b2MakeSoft(joint.pointee.hertz, joint.pointee.dampingRatio, context.pointee.h)

    if context.pointee.enableWarmStarting == false {
        joint.pointee.linearImpulse = b2Vec2_zero
        joint.pointee.springImpulse = 0.0
        joint.pointee.motorImpulse = 0.0
        joint.pointee.lowerImpulse = 0.0
        joint.pointee.upperImpulse = 0.0
    }
}

func b2WarmStartRevoluteJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_revoluteJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let joint = base.revoluteJoint
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        let axialImpulse = joint.pointee.springImpulse + joint.pointee.motorImpulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse

        if stateA.pointee.flags & b2_dynamicFlag != 0 {
            stateA.pointee.linearVelocity = b2MulSub(stateA.pointee.linearVelocity, mA, joint.pointee.linearImpulse)
            stateA.pointee.angularVelocity -= iA * (b2Cross(rA, joint.pointee.linearImpulse) + axialImpulse)
        }

        if stateB.pointee.flags & b2_dynamicFlag != 0 {
            stateB.pointee.linearVelocity = b2MulAdd(stateB.pointee.linearVelocity, mB, joint.pointee.linearImpulse)
            stateB.pointee.angularVelocity += iB * (b2Cross(rB, joint.pointee.linearImpulse) + axialImpulse)
        }
    }
}

func b2SolveRevoluteJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool) {
    B2_ASSERT(base.pointee.type == b2_revoluteJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let joint = base.revoluteJoint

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

        let linearCdot = b2Sub(b2Add(vB, b2CrossSV(wB, rB)), b2Add(vA, b2CrossSV(wA, rA)))
        var angularCdot = wB - wA
        var axialImpulse: Float = 0.0

        let k = iA + iB
        let fixedRotation = (k == 0.0)

        // Solve spring.
        if joint.pointee.enableSpring && fixedRotation == false {
            let jointAngle = b2Rot_GetAngle(relQ)
            let jointAngleDelta = b2UnwindAngle(jointAngle - joint.pointee.targetAngle)

            let C = jointAngleDelta
            let bias = joint.pointee.springSoftness.biasRate * C
            let massScale = joint.pointee.springSoftness.massScale
            let impulseScale = joint.pointee.springSoftness.impulseScale

            let Cdot = angularCdot
            let impulse = -massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * joint.pointee.springImpulse
            joint.pointee.springImpulse += impulse

            angularCdot += k * impulse
            axialImpulse += impulse
        }

        // Solve motor constraint.
        if joint.pointee.enableMotor && fixedRotation == false {
            let Cdot = angularCdot - joint.pointee.motorSpeed
            let oldImpulse = joint.pointee.motorImpulse
            let maxImpulse = context.pointee.h * joint.pointee.maxMotorTorque
            let impulse = b2ClampFloat(-joint.pointee.axialMass * Cdot, -maxImpulse - oldImpulse, maxImpulse - oldImpulse)
            joint.pointee.motorImpulse = oldImpulse + impulse

            angularCdot += k * impulse
            axialImpulse += impulse
        }

        if joint.pointee.enableLimit && fixedRotation == false {
            let jointAngle = b2Rot_GetAngle(relQ)

            // Lower limit
            do {
                let C = jointAngle - joint.pointee.lowerAngle
                var bias: Float = 0.0
                var massScale: Float = 1.0
                var impulseScale: Float = 0.0
                if C > 0.0 {
                    // speculation
                    bias = C * context.pointee.inv_h
                } else if useBias {
                    bias = base.pointee.constraintSoftness.biasRate * C
                    massScale = base.pointee.constraintSoftness.massScale
                    impulseScale = base.pointee.constraintSoftness.impulseScale
                }

                let Cdot = angularCdot
                let oldImpulse = joint.pointee.lowerImpulse
                let impulse = b2MaxFloat(-massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * oldImpulse, -oldImpulse)
                joint.pointee.lowerImpulse = oldImpulse + impulse

                angularCdot += k * impulse
                axialImpulse += impulse
            }

            // Upper limit
            // Note: signs are flipped to keep C positive when the constraint is satisfied.
            // This also keeps the impulse positive when the limit is active.
            do {
                let C = joint.pointee.upperAngle - jointAngle
                var bias: Float = 0.0
                var massScale: Float = 1.0
                var impulseScale: Float = 0.0
                if C > 0.0 {
                    // speculation
                    bias = C * context.pointee.inv_h
                } else if useBias {
                    bias = base.pointee.constraintSoftness.biasRate * C
                    massScale = base.pointee.constraintSoftness.massScale
                    impulseScale = base.pointee.constraintSoftness.impulseScale
                }

                // sign flipped on Cdot
                let Cdot = -angularCdot
                let oldImpulse = joint.pointee.upperImpulse
                let impulse = b2MaxFloat(-massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * oldImpulse, -oldImpulse)
                joint.pointee.upperImpulse = oldImpulse + impulse

                // sign flipped on applied impulse
                axialImpulse -= impulse
            }
        }

        // Solve point-to-point constraint
        do {
            // J = [-I -r1_skew I r2_skew]
            // r_skew = [-ry; rx]
            // K = [ mA+r1y^2*iA+mB+r2y^2*iB,  -r1y*iA*r1x-r2y*iB*r2x]
            //     [  -r1y*iA*r1x-r2y*iB*r2x, mA+r1x^2*iA+mB+r2x^2*iB]

            let Cdot = b2MulAdd(linearCdot, axialImpulse, b2Add(b2CrossSV(iA, rA), b2CrossSV(iB, rB)))

            var bias = b2Vec2_zero
            var massScale: Float = 1.0
            var impulseScale: Float = 0.0
            if useBias {
                let dcA = stateA.pointee.deltaPosition
                let dcB = stateB.pointee.deltaPosition

                let separation = b2Add(b2Add(b2Sub(dcB, dcA), b2Sub(rB, rA)), joint.pointee.deltaCenter)
                bias = b2MulSV(base.pointee.constraintSoftness.biasRate, separation)
                massScale = base.pointee.constraintSoftness.massScale
                impulseScale = base.pointee.constraintSoftness.impulseScale
            }

            var K = b2Mat22()
            K.cx.x = mA + mB + rA.y * rA.y * iA + rB.y * rB.y * iB
            K.cy.x = -rA.y * rA.x * iA - rB.y * rB.x * iB
            K.cx.y = K.cy.x
            K.cy.y = mA + mB + rA.x * rA.x * iA + rB.x * rB.x * iB
            let b = b2Solve22(K, b2Add(Cdot, bias))

            var impulse = b2Vec2()
            impulse.x = -massScale * b.x - impulseScale * joint.pointee.linearImpulse.x
            impulse.y = -massScale * b.y - impulseScale * joint.pointee.linearImpulse.y
            joint.pointee.linearImpulse.x += impulse.x
            joint.pointee.linearImpulse.y += impulse.y

            vA = b2MulSub(vA, mA, impulse)
            wA -= iA * (b2Cross(rA, impulse) + axialImpulse)
            vB = b2MulAdd(vB, mB, impulse)
            wB += iB * (b2Cross(rB, impulse) + axialImpulse)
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

func b2DrawRevoluteJoint(
    _ draw: UnsafeMutablePointer<b2DebugDraw>, _ base: UnsafeMutablePointer<b2JointSim>, _ transformA: b2WorldTransform,
    _ transformB: b2WorldTransform, _ drawScale: Float
) {
    B2_ASSERT(base.pointee.type == b2_revoluteJoint)

    let joint = base.revoluteJoint

    let frameA = b2MulWorldTransforms(transformA, base.pointee.localFrameA)
    let frameB = b2MulWorldTransforms(transformB, base.pointee.localFrameB)

    let radius: Float = 0.25 * drawScale
    draw.pointee.DrawCircleFcn!(frameB.p, radius, b2_colorGray, draw.pointee.context)

    let rx = b2Vec2(x: radius, y: 0.0)
    var r = b2RotateVector(frameA.q, rx)
    draw.pointee.DrawLineFcn!(frameA.p, b2OffsetPos(frameA.p, r), b2_colorGray, draw.pointee.context)

    r = b2RotateVector(frameB.q, rx)
    draw.pointee.DrawLineFcn!(frameB.p, b2OffsetPos(frameB.p, r), b2_colorBlue, draw.pointee.context)

    if draw.pointee.drawJointExtras {
        let jointAngle = b2RelativeAngle(frameA.q, frameB.q)
        b2DrawFormat(32) { buffer in
            // snprintf( buffer, 32, " %.1f deg", 180.0f * jointAngle / B2_PI )
            buffer.append(" ")
            buffer.appendFixed(180.0 * jointAngle / B2_PI, 1)
            buffer.append(" deg")
            draw.pointee.DrawStringFcn!(b2OffsetPos(frameA.p, r), buffer.string, b2_colorWhite, draw.pointee.context)
        }
    }

    let lowerAngle = joint.pointee.lowerAngle
    let upperAngle = joint.pointee.upperAngle

    if joint.pointee.enableLimit {
        let rotLo = b2MulRot(frameA.q, b2MakeRot(lowerAngle))
        let rlo = b2RotateVector(rotLo, rx)

        let rotHi = b2MulRot(frameA.q, b2MakeRot(upperAngle))
        let rhi = b2RotateVector(rotHi, rx)

        draw.pointee.DrawLineFcn!(frameB.p, b2OffsetPos(frameB.p, rlo), b2_colorGreen, draw.pointee.context)
        draw.pointee.DrawLineFcn!(frameB.p, b2OffsetPos(frameB.p, rhi), b2_colorRed, draw.pointee.context)
    }

    if joint.pointee.enableSpring {
        let q = b2MulRot(frameA.q, b2MakeRot(joint.pointee.targetAngle))
        let v = b2RotateVector(q, rx)
        draw.pointee.DrawLineFcn!(frameB.p, b2OffsetPos(frameB.p, v), b2_colorViolet, draw.pointee.context)
    }

    let color = b2_colorGold
    draw.pointee.DrawLineFcn!(frameA.p, frameB.p, color, draw.pointee.context)

    if draw.pointee.drawJointExtras {
        draw.pointee.DrawLineFcn!(transformA.p, frameA.p, color, draw.pointee.context)
        draw.pointee.DrawLineFcn!(transformB.p, frameB.p, color, draw.pointee.context)
    }

    // char buffer[32];
    // sprintf(buffer, "%.1f", b2Length(joint->impulse));
    // draw->DrawString(pA, buffer, draw->context);
}
