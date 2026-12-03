//
//  MoverJoint.swift
//  Physics2D
//
//  Box2D's mover_joint.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Recording (`B2_REC*`) is left out, as everywhere in the port.
//

/// Set the desired relative linear velocity in meters per second
public func b2MoverJoint_SetLinearVelocity(_ jointId: b2JointId, _ velocity: b2Vec2) {
    guard B2_CHECK_INPUT(b2IsValidVec2(velocity)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_moverJoint)!
    joint.moverJoint.pointee.linearVelocity = velocity
}

/// Get the desired relative linear velocity in meters per second
public func b2MoverJoint_GetLinearVelocity(_ jointId: b2JointId) -> b2Vec2 {
    let joint = b2GetJointSimCheckType(jointId, b2_moverJoint)!
    return joint.moverJoint.pointee.linearVelocity
}

/// Set the joint maximum force, usually in newtons
public func b2MoverJoint_SetMaxVelocityForce(_ jointId: b2JointId, _ maxForce: b2Vec2) {
    guard B2_CHECK_INPUT(b2IsValidVec2(maxForce)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_moverJoint)!
    joint.moverJoint.pointee.maxVelocityForce = maxForce
}

/// Get the joint maximum force, usually in newtons
public func b2MoverJoint_GetMaxVelocityForce(_ jointId: b2JointId) -> b2Vec2 {
    let joint = b2GetJointSimCheckType(jointId, b2_moverJoint)!
    return joint.moverJoint.pointee.maxVelocityForce
}

func b2GetMoverJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2 {
    let force = b2MulSV(world.pointee.inv_h, base.moverJoint.pointee.linearVelocityImpulse)
    return force
}

func b2PrepareMoverJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_moverJoint)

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
    let mB = bodySimB.pointee.invMass

    base.pointee.invMassA = mA
    base.pointee.invMassB = mB
    base.pointee.invIA = 0.0
    base.pointee.invIB = 0.0

    let joint = base.moverJoint
    joint.pointee.indexA = bodyA.pointee.setIndex == b2_awakeSet ? localIndexA : B2_NULL_INDEX
    joint.pointee.indexB = bodyB.pointee.setIndex == b2_awakeSet ? localIndexB : B2_NULL_INDEX

    let k = mA + mB
    joint.pointee.linearMass = k > 0.0 ? 1.0 / k : 0.0

    if context.pointee.enableWarmStarting == false {
        joint.pointee.linearVelocityImpulse = b2Vec2_zero
    }
}

func b2WarmStartMoverJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_moverJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB

    let joint = base.moverJoint

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        if stateA.pointee.flags & b2_dynamicFlag != 0 {
            stateA.pointee.linearVelocity = b2MulSub(stateA.pointee.linearVelocity, mA, joint.pointee.linearVelocityImpulse)
        }

        if stateB.pointee.flags & b2_dynamicFlag != 0 {
            stateB.pointee.linearVelocity = b2MulAdd(stateB.pointee.linearVelocity, mB, joint.pointee.linearVelocityImpulse)
        }
    }
}

func b2SolveMoverJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_moverJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let joint = base.moverJoint
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        var vA = stateA.pointee.linearVelocity
        var vB = stateB.pointee.linearVelocity

        // linear velocity
        if joint.pointee.maxVelocityForce.x > 0.0 || joint.pointee.maxVelocityForce.y > 0.0 {
            var cdot = b2Sub(vB, vA)
            cdot = b2Sub(cdot, joint.pointee.linearVelocity)
            let b = b2MulSV(joint.pointee.linearMass, cdot)
            var impulse = b2Vec2(x: -b.x, y: -b.y)

            let oldImpulse = joint.pointee.linearVelocityImpulse
            joint.pointee.linearVelocityImpulse = b2Add(joint.pointee.linearVelocityImpulse, impulse)
            let maxImpulse = b2MulSV(context.pointee.h, joint.pointee.maxVelocityForce)

            // clamp x and y separately
            joint.pointee.linearVelocityImpulse = b2Clamp(joint.pointee.linearVelocityImpulse, b2Neg(maxImpulse), maxImpulse)

            impulse = b2Sub(joint.pointee.linearVelocityImpulse, oldImpulse)
            vA = b2MulSub(vA, mA, impulse)
            vB = b2MulAdd(vB, mB, impulse)
        } else {
            joint.pointee.linearVelocityImpulse = b2Vec2_zero
        }

        if stateA.pointee.flags & b2_dynamicFlag != 0 {
            stateA.pointee.linearVelocity = vA
        }

        if stateB.pointee.flags & b2_dynamicFlag != 0 {
            stateB.pointee.linearVelocity = vB
        }
    }
}
