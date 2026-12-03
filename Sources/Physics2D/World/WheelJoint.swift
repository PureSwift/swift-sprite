//
//  WheelJoint.swift
//  Physics2D
//
//  Box2D's wheel_joint.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Recording (`B2_REC*`) is left out, as everywhere in the port, and so is
//  the compiled-out `b2WheelJoint_Dump`.
//

/// Enable/disable the wheel joint spring
public func b2WheelJoint_EnableSpring(_ jointId: b2JointId, _ enableSpring: Bool) {
    _ = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!

    if enableSpring != joint.wheelJoint.pointee.enableSpring {
        joint.wheelJoint.pointee.enableSpring = enableSpring
        joint.wheelJoint.pointee.springImpulse = 0.0
    }
}

/// Is the wheel joint spring enabled?
public func b2WheelJoint_IsSpringEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.enableSpring
}

/// Set the wheel joint stiffness in Hertz
public func b2WheelJoint_SetSpringHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    joint.wheelJoint.pointee.hertz = hertz
}

/// Get the wheel joint stiffness in Hertz
public func b2WheelJoint_GetSpringHertz(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.hertz
}

/// Set the wheel joint damping ratio, non-dimensional
public func b2WheelJoint_SetSpringDampingRatio(_ jointId: b2JointId, _ dampingRatio: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    joint.wheelJoint.pointee.dampingRatio = dampingRatio
}

/// Get the wheel joint damping ratio, non-dimensional
public func b2WheelJoint_GetSpringDampingRatio(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.dampingRatio
}

/// Enable/disable the wheel joint limit
public func b2WheelJoint_EnableLimit(_ jointId: b2JointId, _ enableLimit: Bool) {
    _ = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    if joint.wheelJoint.pointee.enableLimit != enableLimit {
        joint.wheelJoint.pointee.lowerImpulse = 0.0
        joint.wheelJoint.pointee.upperImpulse = 0.0
        joint.wheelJoint.pointee.enableLimit = enableLimit
    }
}

/// Is the wheel joint limit enabled?
public func b2WheelJoint_IsLimitEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.enableLimit
}

/// Get the wheel joint lower limit
public func b2WheelJoint_GetLowerLimit(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.lowerTranslation
}

/// Get the wheel joint upper limit
public func b2WheelJoint_GetUpperLimit(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.upperTranslation
}

/// Set the wheel joint limits
public func b2WheelJoint_SetLimits(_ jointId: b2JointId, _ lower: Float, _ upper: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(lower)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(upper)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    B2_ASSERT(lower <= upper)

    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    joint.wheelJoint.pointee.lowerTranslation = b2MinFloat(lower, upper)
    joint.wheelJoint.pointee.upperTranslation = b2MaxFloat(lower, upper)
}

/// Enable/disable the wheel joint motor
public func b2WheelJoint_EnableMotor(_ jointId: b2JointId, _ enableMotor: Bool) {
    _ = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    if joint.wheelJoint.pointee.enableMotor != enableMotor {
        joint.wheelJoint.pointee.motorImpulse = 0.0
        joint.wheelJoint.pointee.enableMotor = enableMotor
    }
}

/// Is the wheel joint motor enabled?
public func b2WheelJoint_IsMotorEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.enableMotor
}

/// Set the wheel joint motor speed in radians per second
public func b2WheelJoint_SetTargetMotorSpeed(_ jointId: b2JointId, _ motorSpeed: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(motorSpeed)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    joint.wheelJoint.pointee.motorSpeed = motorSpeed
}

/// Get the wheel joint motor speed in radians per second
public func b2WheelJoint_GetTargetMotorSpeed(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.motorSpeed
}

/// Get the wheel joint current motor torque, usually in newton-meters
public func b2WheelJoint_GetCurrentMotorTorque(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return world.pointee.inv_h * joint.wheelJoint.pointee.motorImpulse
}

/// Set the wheel joint maximum motor torque, usually in newton-meters
public func b2WheelJoint_SetMaxMotorTorque(_ jointId: b2JointId, _ torque: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(torque)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    joint.wheelJoint.pointee.maxMotorTorque = torque
}

/// Get the wheel joint maximum motor torque, usually in newton-meters
public func b2WheelJoint_GetMaxMotorTorque(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_wheelJoint)!
    return joint.wheelJoint.pointee.maxMotorTorque
}

func b2GetWheelJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2 {
    let qA = b2GetBodyTransform(world, base.pointee.bodyIdA).q

    let localAxisA = b2RotateVector(base.pointee.localFrameA.q, b2Vec2(x: 1.0, y: 0.0))
    let axisA = b2RotateVector(qA, localAxisA)
    let perpA = b2LeftPerp(axisA)

    let joint = base.wheelJoint

    let perpForce = world.pointee.inv_h * joint.pointee.perpImpulse
    let axialForce = world.pointee.inv_h * (joint.pointee.springImpulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse)

    let force = b2Add(b2MulSV(perpForce, perpA), b2MulSV(axialForce, axisA))
    return force
}

func b2GetWheelJointTorque(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> Float {
    return world.pointee.inv_h * base.wheelJoint.pointee.motorImpulse
}

// Linear constraint (point-to-line)
// d = pB - pA = xB + rB - xA - rA
// C = dot(ay, d)
// Cdot = dot(d, cross(wA, ay)) + dot(ay, vB + cross(wB, rB) - vA - cross(wA, rA))
//      = -dot(ay, vA) - dot(cross(d + rA, ay), wA) + dot(ay, vB) + dot(cross(rB, ay), vB)
// J = [-ay, -cross(d + rA, ay), ay, cross(rB, ay)]

// Spring linear constraint
// C = dot(ax, d)
// Cdot = = -dot(ax, vA) - dot(cross(d + rA, ax), wA) + dot(ax, vB) + dot(cross(rB, ax), vB)
// J = [-ax -cross(d+rA, ax) ax cross(rB, ax)]

// Motor rotational constraint
// Cdot = wB - wA
// J = [0 0 -1 0 0 1]

func b2PrepareWheelJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_wheelJoint)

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

    let joint = base.wheelJoint

    joint.pointee.indexA = bodyA.pointee.setIndex == b2_awakeSet ? localIndexA : B2_NULL_INDEX
    joint.pointee.indexB = bodyB.pointee.setIndex == b2_awakeSet ? localIndexB : B2_NULL_INDEX

    // Compute joint anchor frames with world space rotation, relative to center of mass
    joint.pointee.frameA.q = b2MulRot(bodySimA.pointee.transform.q, base.pointee.localFrameA.q)
    joint.pointee.frameA.p = b2RotateVector(
        bodySimA.pointee.transform.q, b2Sub(base.pointee.localFrameA.p, bodySimA.pointee.localCenter))
    joint.pointee.frameB.q = b2MulRot(bodySimB.pointee.transform.q, base.pointee.localFrameB.q)
    joint.pointee.frameB.p = b2RotateVector(
        bodySimB.pointee.transform.q, b2Sub(base.pointee.localFrameB.p, bodySimB.pointee.localCenter))

    // Compute the initial center delta. Incremental position updates are relative to this.
    joint.pointee.deltaCenter = b2SubPos(bodySimB.pointee.center, bodySimA.pointee.center)

    let rA = joint.pointee.frameA.p
    let rB = joint.pointee.frameB.p

    let d = b2Add(joint.pointee.deltaCenter, b2Sub(rB, rA))
    let axisA = b2RotateVector(joint.pointee.frameA.q, b2Vec2(x: 1.0, y: 0.0))
    let perpA = b2LeftPerp(axisA)

    // perpendicular constraint (keep wheel on line)
    let s1 = b2Cross(b2Add(d, rA), perpA)
    let s2 = b2Cross(rB, perpA)

    let kp = mA + mB + iA * s1 * s1 + iB * s2 * s2
    joint.pointee.perpMass = kp > 0.0 ? 1.0 / kp : 0.0

    // spring constraint
    let a1 = b2Cross(b2Add(d, rA), axisA)
    let a2 = b2Cross(rB, axisA)

    let ka = mA + mB + iA * a1 * a1 + iB * a2 * a2
    joint.pointee.axialMass = ka > 0.0 ? 1.0 / ka : 0.0

    joint.pointee.springSoftness = b2MakeSoft(joint.pointee.hertz, joint.pointee.dampingRatio, context.pointee.h)

    let km = iA + iB
    joint.pointee.motorMass = km > 0.0 ? 1.0 / km : 0.0

    if context.pointee.enableWarmStarting == false {
        joint.pointee.perpImpulse = 0.0
        joint.pointee.springImpulse = 0.0
        joint.pointee.motorImpulse = 0.0
        joint.pointee.lowerImpulse = 0.0
        joint.pointee.upperImpulse = 0.0
    }
}

func b2WarmStartWheelJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_wheelJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    let joint = base.wheelJoint

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        let d = b2Add(
            b2Add(b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition), joint.pointee.deltaCenter), b2Sub(rB, rA))
        var axisA = b2RotateVector(joint.pointee.frameA.q, b2Vec2(x: 1.0, y: 0.0))
        axisA = b2RotateVector(stateA.pointee.deltaRotation, axisA)
        let perpA = b2LeftPerp(axisA)

        let a1 = b2Cross(b2Add(d, rA), axisA)
        let a2 = b2Cross(rB, axisA)
        let s1 = b2Cross(b2Add(d, rA), perpA)
        let s2 = b2Cross(rB, perpA)

        let axialImpulse = joint.pointee.springImpulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse

        let P = b2Add(b2MulSV(axialImpulse, axisA), b2MulSV(joint.pointee.perpImpulse, perpA))
        let LA = axialImpulse * a1 + joint.pointee.perpImpulse * s1 + joint.pointee.motorImpulse
        let LB = axialImpulse * a2 + joint.pointee.perpImpulse * s2 + joint.pointee.motorImpulse

        if (stateA.pointee.flags & b2_dynamicFlag) != 0 {
            stateA.pointee.linearVelocity = b2MulSub(stateA.pointee.linearVelocity, mA, P)
            stateA.pointee.angularVelocity -= iA * LA
        }

        if (stateB.pointee.flags & b2_dynamicFlag) != 0 {
            stateB.pointee.linearVelocity = b2MulAdd(stateB.pointee.linearVelocity, mB, P)
            stateB.pointee.angularVelocity += iB * LB
        }
    }
}

func b2SolveWheelJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool) {
    B2_ASSERT(base.pointee.type == b2_wheelJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    let joint = base.wheelJoint

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        var vA = stateA.pointee.linearVelocity
        var wA = stateA.pointee.angularVelocity
        var vB = stateB.pointee.linearVelocity
        var wB = stateB.pointee.angularVelocity

        let fixedRotation = (iA + iB == 0.0)

        // current anchors
        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        let d = b2Add(
            b2Add(b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition), joint.pointee.deltaCenter), b2Sub(rB, rA))
        var axisA = b2RotateVector(joint.pointee.frameA.q, b2Vec2(x: 1.0, y: 0.0))
        axisA = b2RotateVector(stateA.pointee.deltaRotation, axisA)
        let translation = b2Dot(axisA, d)

        let a1 = b2Cross(b2Add(d, rA), axisA)
        let a2 = b2Cross(rB, axisA)

        // motor constraint
        if joint.pointee.enableMotor && fixedRotation == false {
            let Cdot = wB - wA - joint.pointee.motorSpeed
            var impulse = -joint.pointee.motorMass * Cdot
            let oldImpulse = joint.pointee.motorImpulse
            let maxImpulse = context.pointee.h * joint.pointee.maxMotorTorque
            joint.pointee.motorImpulse = b2ClampFloat(joint.pointee.motorImpulse + impulse, -maxImpulse, maxImpulse)
            impulse = joint.pointee.motorImpulse - oldImpulse

            wA -= iA * impulse
            wB += iB * impulse
        }

        // spring constraint
        if joint.pointee.enableSpring {
            // This is a real spring and should be applied even during relax
            let C = translation
            let bias = joint.pointee.springSoftness.biasRate * C
            let massScale = joint.pointee.springSoftness.massScale
            let impulseScale = joint.pointee.springSoftness.impulseScale

            let Cdot = b2Dot(axisA, b2Sub(vB, vA)) + a2 * wB - a1 * wA
            let impulse = -massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * joint.pointee.springImpulse
            joint.pointee.springImpulse += impulse

            let P = b2MulSV(impulse, axisA)
            let LA = impulse * a1
            let LB = impulse * a2

            vA = b2MulSub(vA, mA, P)
            wA -= iA * LA
            vB = b2MulAdd(vB, mB, P)
            wB += iB * LB
        }

        if joint.pointee.enableLimit {
            // Lower limit
            do {
                let C = translation - joint.pointee.lowerTranslation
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

                let Cdot = b2Dot(axisA, b2Sub(vB, vA)) + a2 * wB - a1 * wA
                var impulse = -massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * joint.pointee.lowerImpulse
                let oldImpulse = joint.pointee.lowerImpulse
                joint.pointee.lowerImpulse = b2MaxFloat(oldImpulse + impulse, 0.0)
                impulse = joint.pointee.lowerImpulse - oldImpulse

                let P = b2MulSV(impulse, axisA)
                let LA = impulse * a1
                let LB = impulse * a2

                vA = b2MulSub(vA, mA, P)
                wA -= iA * LA
                vB = b2MulAdd(vB, mB, P)
                wB += iB * LB
            }

            // Upper limit
            // Note: signs are flipped to keep C positive when the constraint is satisfied.
            // This also keeps the impulse positive when the limit is active.
            do {
                // sign flipped
                let C = joint.pointee.upperTranslation - translation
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
                let Cdot = b2Dot(axisA, b2Sub(vA, vB)) + a1 * wA - a2 * wB
                var impulse = -massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * joint.pointee.upperImpulse
                let oldImpulse = joint.pointee.upperImpulse
                joint.pointee.upperImpulse = b2MaxFloat(oldImpulse + impulse, 0.0)
                impulse = joint.pointee.upperImpulse - oldImpulse

                let P = b2MulSV(impulse, axisA)
                let LA = impulse * a1
                let LB = impulse * a2

                // sign flipped on applied impulse
                vA = b2MulAdd(vA, mA, P)
                wA += iA * LA
                vB = b2MulSub(vB, mB, P)
                wB -= iB * LB
            }
        }

        // point to line constraint
        do {
            let perpA = b2LeftPerp(axisA)

            var bias: Float = 0.0
            var massScale: Float = 1.0
            var impulseScale: Float = 0.0
            if useBias {
                let C = b2Dot(perpA, d)
                bias = base.pointee.constraintSoftness.biasRate * C
                massScale = base.pointee.constraintSoftness.massScale
                impulseScale = base.pointee.constraintSoftness.impulseScale
            }

            let s1 = b2Cross(b2Add(d, rA), perpA)
            let s2 = b2Cross(rB, perpA)
            let Cdot = b2Dot(perpA, b2Sub(vB, vA)) + s2 * wB - s1 * wA

            let impulse = -massScale * joint.pointee.perpMass * (Cdot + bias) - impulseScale * joint.pointee.perpImpulse
            joint.pointee.perpImpulse += impulse

            let P = b2MulSV(impulse, perpA)
            let LA = impulse * s1
            let LB = impulse * s2

            vA = b2MulSub(vA, mA, P)
            wA -= iA * LA
            vB = b2MulAdd(vB, mB, P)
            wB += iB * LB
        }

        if (stateA.pointee.flags & b2_dynamicFlag) != 0 {
            stateA.pointee.linearVelocity = vA
            stateA.pointee.angularVelocity = wA
        }

        if (stateB.pointee.flags & b2_dynamicFlag) != 0 {
            stateB.pointee.linearVelocity = vB
            stateB.pointee.angularVelocity = wB
        }
    }
}

func b2DrawWheelJoint(_ draw: UnsafeMutablePointer<b2DebugDraw>, _ base: UnsafeMutablePointer<b2JointSim>, _ transformA: b2WorldTransform, _ transformB: b2WorldTransform, _ drawScale: Float) {
    B2_ASSERT(base.pointee.type == b2_wheelJoint)

    let joint = base.wheelJoint

    let frameA = b2MulWorldTransforms(transformA, base.pointee.localFrameA)
    let frameB = b2MulWorldTransforms(transformB, base.pointee.localFrameB)
    let axisA = b2RotateVector(frameA.q, b2Vec2(x: 1.0, y: 0.0))

    let c1 = b2_colorGray
    let c2 = b2_colorGreen
    let c3 = b2_colorRed
    let c4 = b2_colorDimGray
    let c5 = b2_colorBlue

    draw.pointee.DrawLineFcn!(frameA.p, frameB.p, c5, draw.pointee.context)

    if joint.pointee.enableLimit {
        let lower = b2OffsetPos(frameA.p, b2MulSV(joint.pointee.lowerTranslation, axisA))
        let upper = b2OffsetPos(frameA.p, b2MulSV(joint.pointee.upperTranslation, axisA))
        let perp = b2LeftPerp(axisA)
        draw.pointee.DrawLineFcn!(lower, upper, c1, draw.pointee.context)
        draw.pointee.DrawLineFcn!(
            b2OffsetPos(lower, b2MulSV(-0.1 * drawScale, perp)),
            b2OffsetPos(lower, b2MulSV(0.1 * drawScale, perp)), c2, draw.pointee.context)
        draw.pointee.DrawLineFcn!(
            b2OffsetPos(upper, b2MulSV(-0.1 * drawScale, perp)),
            b2OffsetPos(upper, b2MulSV(0.1 * drawScale, perp)), c3, draw.pointee.context)
    } else {
        draw.pointee.DrawLineFcn!(b2OffsetPos(frameA.p, b2Neg(axisA)), b2OffsetPos(frameA.p, axisA), c1, draw.pointee.context)
    }

    draw.pointee.DrawPointFcn!(frameA.p, 5.0, c1, draw.pointee.context)
    draw.pointee.DrawPointFcn!(frameB.p, 5.0, c4, draw.pointee.context)
}
