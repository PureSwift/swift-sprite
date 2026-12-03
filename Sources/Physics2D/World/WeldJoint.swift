//
//  WeldJoint.swift
//  Physics2D
//
//  Box2D's weld_joint.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Recording (`B2_REC*`) is left out, as everywhere in the port. The
//  3-by-3 block solve, compiled out in Box2D (`B2_WELD_BLOCK_SOLVE 0`), is
//  left out too.
//

/// Set the weld joint linear stiffness in Hertz. 0 is rigid.
public func b2WeldJoint_SetLinearHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    B2_ASSERT(b2IsValidFloat(hertz) && hertz >= 0.0)
    let joint = b2GetJointSimCheckType(jointId, b2_weldJoint)!
    joint.weldJoint.pointee.linearHertz = hertz
}

/// Get the weld joint linear stiffness in Hertz
public func b2WeldJoint_GetLinearHertz(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_weldJoint)!
    return joint.weldJoint.pointee.linearHertz
}

/// Set the weld joint linear damping ratio (non-dimensional)
public func b2WeldJoint_SetLinearDampingRatio(_ jointId: b2JointId, _ dampingRatio: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    B2_ASSERT(b2IsValidFloat(dampingRatio) && dampingRatio >= 0.0)
    let joint = b2GetJointSimCheckType(jointId, b2_weldJoint)!
    joint.weldJoint.pointee.linearDampingRatio = dampingRatio
}

/// Get the weld joint linear damping ratio (non-dimensional)
public func b2WeldJoint_GetLinearDampingRatio(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_weldJoint)!
    return joint.weldJoint.pointee.linearDampingRatio
}

/// Set the weld joint angular stiffness in Hertz. 0 is rigid.
public func b2WeldJoint_SetAngularHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    B2_ASSERT(b2IsValidFloat(hertz) && hertz >= 0.0)
    let joint = b2GetJointSimCheckType(jointId, b2_weldJoint)!
    joint.weldJoint.pointee.angularHertz = hertz
}

/// Get the weld joint angular stiffness in Hertz
public func b2WeldJoint_GetAngularHertz(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_weldJoint)!
    return joint.weldJoint.pointee.angularHertz
}

/// Set weld joint angular damping ratio, non-dimensional
public func b2WeldJoint_SetAngularDampingRatio(_ jointId: b2JointId, _ dampingRatio: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio)) else { return }

    _ = b2GetWorld(Int32(jointId.world0))
    B2_ASSERT(b2IsValidFloat(dampingRatio) && dampingRatio >= 0.0)
    let joint = b2GetJointSimCheckType(jointId, b2_weldJoint)!
    joint.weldJoint.pointee.angularDampingRatio = dampingRatio
}

/// Get the weld joint angular damping ratio, non-dimensional
public func b2WeldJoint_GetAngularDampingRatio(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_weldJoint)!
    return joint.weldJoint.pointee.angularDampingRatio
}

func b2GetWeldJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2 {
    let force = b2MulSV(world.pointee.inv_h, base.weldJoint.pointee.linearImpulse)
    return force
}

func b2GetWeldJointTorque(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> Float {
    return world.pointee.inv_h * base.weldJoint.pointee.angularImpulse
}

// Point-to-point constraint
// C = p2 - p1
// Cdot = v2 - v1
//      = v2 + cross(w2, r2) - v1 - cross(w1, r1)
// J = [-E -r1_skew E r2_skew ]
// Identity used:
// w k % (rx i + ry j) = w * (-ry i + rx j)

// Angle constraint
// C = angle2 - angle1 - referenceAngle
// Cdot = w2 - w1
// J = [0 0 -1 0 0 1]
// K = invI1 + invI2

// 3x3 Block
// K = [J1] * invM * [J1T J2T]
//     [J2]
//   = [J1] * [invM * J1T invM * J2T]
//     [J2]
//   = [J1 * invM * J1T J1 * invM * J2T]
//     [J2 * invM * J1T J2 * invM * J2T]

func b2PrepareWeldJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_weldJoint)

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

    let joint = base.weldJoint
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

    let ka = iA + iB
    joint.pointee.axialMass = ka > 0.0 ? 1.0 / ka : 0.0

    if joint.pointee.linearHertz == 0.0 {
        joint.pointee.linearSpring = base.pointee.constraintSoftness
    } else {
        joint.pointee.linearSpring = b2MakeSoft(joint.pointee.linearHertz, joint.pointee.linearDampingRatio, context.pointee.h)
    }

    if joint.pointee.angularHertz == 0.0 {
        joint.pointee.angularSpring = base.pointee.constraintSoftness
    } else {
        joint.pointee.angularSpring = b2MakeSoft(joint.pointee.angularHertz, joint.pointee.angularDampingRatio, context.pointee.h)
    }

    if context.pointee.enableWarmStarting == false {
        joint.pointee.linearImpulse = b2Vec2_zero
        joint.pointee.angularImpulse = 0.0
    }
}

func b2WarmStartWeldJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    let joint = base.weldJoint

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        if (stateA.pointee.flags & b2_dynamicFlag) != 0 {
            stateA.pointee.linearVelocity = b2MulSub(stateA.pointee.linearVelocity, mA, joint.pointee.linearImpulse)
            stateA.pointee.angularVelocity -= iA * (b2Cross(rA, joint.pointee.linearImpulse) + joint.pointee.angularImpulse)
        }

        if (stateB.pointee.flags & b2_dynamicFlag) != 0 {
            stateB.pointee.linearVelocity = b2MulAdd(stateB.pointee.linearVelocity, mB, joint.pointee.linearImpulse)
            stateB.pointee.angularVelocity += iB * (b2Cross(rB, joint.pointee.linearImpulse) + joint.pointee.angularImpulse)
        }
    }
}

func b2SolveWeldJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool) {
    B2_ASSERT(base.pointee.type == b2_weldJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    let joint = base.weldJoint

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        var vA = stateA.pointee.linearVelocity
        var wA = stateA.pointee.angularVelocity
        var vB = stateB.pointee.linearVelocity
        var wB = stateB.pointee.angularVelocity

        // Block solve doesn't work correctly with mixed stiffness values

        // angular constraint
        do {
            let qA = b2MulRot(stateA.pointee.deltaRotation, joint.pointee.frameA.q)
            let qB = b2MulRot(stateB.pointee.deltaRotation, joint.pointee.frameB.q)
            let relQ = b2InvMulRot(qA, qB)
            let jointAngle = b2Rot_GetAngle(relQ)

            var bias: Float = 0.0
            var massScale: Float = 1.0
            var impulseScale: Float = 0.0
            if useBias || joint.pointee.angularHertz > 0.0 {
                let C = jointAngle
                bias = joint.pointee.angularSpring.biasRate * C
                massScale = joint.pointee.angularSpring.massScale
                impulseScale = joint.pointee.angularSpring.impulseScale
            }

            let Cdot = wB - wA
            let impulse = -massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * joint.pointee.angularImpulse
            joint.pointee.angularImpulse += impulse

            wA -= iA * impulse
            wB += iB * impulse
        }

        // linear constraint
        do {
            let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
            let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

            var bias = b2Vec2_zero
            var massScale: Float = 1.0
            var impulseScale: Float = 0.0
            if useBias || joint.pointee.linearHertz > 0.0 {
                let dcA = stateA.pointee.deltaPosition
                let dcB = stateB.pointee.deltaPosition
                let C = b2Add(b2Add(b2Sub(dcB, dcA), b2Sub(rB, rA)), joint.pointee.deltaCenter)

                bias = b2MulSV(joint.pointee.linearSpring.biasRate, C)
                massScale = joint.pointee.linearSpring.massScale
                impulseScale = joint.pointee.linearSpring.impulseScale
            }

            let Cdot = b2Sub(b2Add(vB, b2CrossSV(wB, rB)), b2Add(vA, b2CrossSV(wA, rA)))

            var K = b2Mat22()
            K.cx.x = mA + mB + rA.y * rA.y * iA + rB.y * rB.y * iB
            K.cy.x = -rA.y * rA.x * iA - rB.y * rB.x * iB
            K.cx.y = K.cy.x
            K.cy.y = mA + mB + rA.x * rA.x * iA + rB.x * rB.x * iB
            let b = b2Solve22(K, b2Add(Cdot, bias))

            let impulse = b2Vec2(
                x: -massScale * b.x - impulseScale * joint.pointee.linearImpulse.x,
                y: -massScale * b.y - impulseScale * joint.pointee.linearImpulse.y
            )

            joint.pointee.linearImpulse = b2Add(joint.pointee.linearImpulse, impulse)

            vA = b2MulSub(vA, mA, impulse)
            wA -= iA * b2Cross(rA, impulse)
            vB = b2MulAdd(vB, mB, impulse)
            wB += iB * b2Cross(rB, impulse)
        }

        B2_ASSERT(b2IsValidVec2(vA))
        B2_ASSERT(b2IsValidFloat(wA))
        B2_ASSERT(b2IsValidVec2(vB))
        B2_ASSERT(b2IsValidFloat(wB))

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

func b2DrawWeldJoint(_ draw: UnsafeMutablePointer<b2DebugDraw>, _ base: UnsafeMutablePointer<b2JointSim>, _ transformA: b2WorldTransform, _ transformB: b2WorldTransform, _ drawScale: Float) {
    B2_ASSERT(base.pointee.type == b2_weldJoint)

    let frameA = b2MulWorldTransforms(transformA, base.pointee.localFrameA)
    let frameB = b2MulWorldTransforms(transformB, base.pointee.localFrameB)

    var box = b2MakeBox(0.25 * drawScale, 0.125 * drawScale)
    let vertices = b2Address(of: &box.vertices).base
    draw.pointee.DrawPolygonFcn!(frameA, vertices, 4, b2_colorDarkOrange, draw.pointee.context)
    draw.pointee.DrawPolygonFcn!(frameB, vertices, 4, b2_colorDarkCyan, draw.pointee.context)
}
