//
//  PogoJoint.swift
//  Physics2D
//
//  Box2D's pogo_joint.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Recording (`B2_REC*`) is left out, as everywhere in the port.
//

private let b2_pogoAxis = b2Vec2(x: 0.0, y: 1.0)

/// Set the rest length of a pogo joint
/// @param jointId The id for a pogo joint
/// @param length The new pogo joint length
public func b2PogoJoint_SetRestLength(_ jointId: b2JointId, _ length: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(length)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_pogoJoint)!
    joint.pogoJoint.pointee.restLength = length
}

/// Get the rest length of a pogo joint
public func b2PogoJoint_GetRestLength(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_pogoJoint)!
    return joint.pogoJoint.pointee.restLength
}

/// Get the spring Hertz
public func b2PogoJoint_GetSpringHertz(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_pogoJoint)!
    return joint.pogoJoint.pointee.hertz
}

/// Set the spring stiffness in Hertz
public func b2PogoJoint_SetSpringHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_pogoJoint)!
    joint.pogoJoint.pointee.hertz = hertz
}

/// Set the spring damping ratio, non-dimensional
public func b2PogoJoint_SetSpringDampingRatio(_ jointId: b2JointId, _ dampingRatio: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_pogoJoint)!
    joint.pogoJoint.pointee.dampingRatio = dampingRatio
}

/// Get the spring damping ratio
public func b2PogoJoint_GetSpringDampingRatio(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_pogoJoint)!
    return joint.pogoJoint.pointee.dampingRatio
}

/// Get the current length of the pogo.
public func b2PogoJoint_GetCurrentLength(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let jointSim = b2GetJointSimCheckType(jointId, b2_pogoJoint)!

    // Relative to body A so the difference stays in float precision far from the origin
    let wxfA = b2GetBodyTransform(world, jointSim.pointee.bodyIdA)
    let transformA = b2ToRelativeTransform(wxfA, wxfA.p)
    let transformB = b2ToRelativeTransform(b2GetBodyTransform(world, jointSim.pointee.bodyIdB), wxfA.p)

    var axis = b2RotateVector(jointSim.pointee.localFrameB.q, b2_pogoAxis)
    axis = b2RotateVector(transformB.q, axis)
    let pA = b2TransformPoint(transformA, jointSim.pointee.localFrameA.p)
    let pB = b2TransformPoint(transformB, jointSim.pointee.localFrameB.p)
    let d = b2Sub(pB, pA)
    let length = b2Dot(d, axis)
    return length
}

/// Get the internal pogo impulse.
public func b2PogoJoint_GetImpulse(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_pogoJoint)!
    return joint.pogoJoint.pointee.impulse
}

/// Get the internal pogo velocity.
public func b2PogoJoint_GetCurrentSpeed(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_pogoJoint)!
    return joint.pogoJoint.pointee.velocity
}

func b2GetPogoJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2 {
    let force = b2MulSV(world.pointee.inv_h * base.pogoJoint.pointee.impulse, base.pogoJoint.pointee.normal)
    return force
}

func b2PreparePogoJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_pogoJoint)

    let world = context.pointee.world!

    // chase body id to the solver set where the body lives
    let idA = base.pointee.bodyIdA
    let idB = base.pointee.bodyIdB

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

    let joint = base.pogoJoint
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

    // compute effective mass
    let crA = b2Cross(rA, joint.pointee.normal)
    let crB = b2Cross(rB, joint.pointee.normal)
    let k = mA + mB + iA * crA * crA + iB * crB * crB
    joint.pointee.linearMass = k > 0.0 ? 1.0 / k : 0.0

    if context.pointee.enableWarmStarting == false {
        joint.pointee.impulse = 0.0
    }
}

func b2WarmStartPogoJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_pogoJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    let joint = base.pogoJoint

    if joint.pointee.hertz == 0.0 {
        joint.pointee.impulse = 0.0
        return
    }

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB
        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        let linearImpulse = b2MulSV(joint.pointee.impulse, joint.pointee.normal)

        if stateA.pointee.flags & b2_dynamicFlag != 0 {
            stateA.pointee.linearVelocity = b2MulSub(stateA.pointee.linearVelocity, mA, linearImpulse)
            stateA.pointee.angularVelocity -= iA * b2Cross(rA, linearImpulse)
        }

        if stateB.pointee.flags & b2_dynamicFlag != 0 {
            stateB.pointee.linearVelocity = b2MulAdd(stateB.pointee.linearVelocity, mB, linearImpulse)
            stateB.pointee.angularVelocity += iB * b2Cross(rB, linearImpulse)
        }
    }
}

func b2SolvePogoJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool) {
    B2_ASSERT(base.pointee.type == b2_pogoJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    let joint = base.pogoJoint
    if joint.pointee.hertz == 0.0 {
        joint.pointee.impulse = 0.0
        return
    }

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        var vA = stateA.pointee.linearVelocity
        var wA = stateA.pointee.angularVelocity
        var vB = stateB.pointee.linearVelocity
        var wB = stateB.pointee.angularVelocity

        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.frameA.p)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.frameB.p)

        var bias: Float = 0.0
        if useBias {
            // This is a custom pogo position correction designed to avoid feeding velocity into
            // the mover body. Otherwise the mover can make huge jumps going up stairs. This still
            // works with continuous collision.

            let dcA = stateA.pointee.deltaPosition
            let dcB = stateB.pointee.deltaPosition
            let d = b2Add(b2Add(b2Sub(dcB, dcA), b2Sub(rB, rA)), joint.pointee.deltaCenter)

            // The pogo axis is usually fixed as the world y-axis. Different than the ground normal.
            let pogoAxis = b2RotateVector(joint.pointee.frameB.q, b2_pogoAxis)
            let c = b2Dot(pogoAxis, d) - joint.pointee.restLength

            // This could be divided by dot(joint->normal, pogoAxis) to account for the constraint
            // direction, but I'd rather diminish the pogo recovery rate than risk making it huge.
            joint.pointee.velocity = b2SpringDamper(joint.pointee.hertz, joint.pointee.dampingRatio, c, joint.pointee.velocity, context.pointee.h)
            bias = -joint.pointee.velocity
        }

        let vr = b2Sub(b2Add(vB, b2CrossSV(wB, rB)), b2Add(vA, b2CrossSV(wA, rA)))
        let cdot = b2Dot(joint.pointee.normal, vr)

        let maxTensionImpulse = context.pointee.h * joint.pointee.maxTensionForce
        let maxCompressionImpulse = context.pointee.h * joint.pointee.maxCompressionForce
        let oldImpulse = joint.pointee.impulse
        var impulse = -joint.pointee.linearMass * (cdot + bias)
        joint.pointee.impulse = b2ClampFloat(joint.pointee.impulse + impulse, -maxTensionImpulse, maxCompressionImpulse)
        impulse = joint.pointee.impulse - oldImpulse

        let P = b2MulSV(impulse, joint.pointee.normal)
        vA = b2MulSub(vA, mA, P)
        wA -= iA * b2Cross(rA, P)
        vB = b2MulAdd(vB, mB, P)
        wB += iB * b2Cross(rB, P)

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
