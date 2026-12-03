//
//  DistanceJoint.swift
//  Physics2D
//
//  Box2D's distance_joint.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Recording (`B2_REC*`) is left out, as everywhere in the port.
//

/// Set the rest length of a distance joint
/// @param jointId The id for a distance joint
/// @param length The new distance joint length
public func b2DistanceJoint_SetRestLength(_ jointId: b2JointId, _ length: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(length)) else { return }

    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint

    joint.pointee.length = b2ClampFloat(length, B2_LINEAR_SLOP, B2_HUGE)
    joint.pointee.impulse = 0.0
    joint.pointee.lowerImpulse = 0.0
    joint.pointee.upperImpulse = 0.0
}

/// Get the rest length of a distance joint
public func b2DistanceJoint_GetRestLength(_ jointId: b2JointId) -> Float {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint
    return joint.pointee.length
}

/// Enable joint limit. The limit only works if the joint spring is enabled. Otherwise the joint is
/// rigid and the limit has no effect.
public func b2DistanceJoint_EnableLimit(_ jointId: b2JointId, _ enableLimit: Bool) {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint
    joint.pointee.enableLimit = enableLimit
}

/// Is the distance joint limit enabled?
public func b2DistanceJoint_IsLimitEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    return joint.distanceJoint.pointee.enableLimit
}

/// Set the minimum and maximum length parameters of a distance joint
public func b2DistanceJoint_SetLimits(_ jointId: b2JointId, _ minLength: Float, _ maxLength: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(minLength)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(maxLength)) else { return }

    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint

    let minLength = b2ClampFloat(minLength, B2_LINEAR_SLOP, B2_HUGE)
    let maxLength = b2ClampFloat(maxLength, B2_LINEAR_SLOP, B2_HUGE)
    joint.pointee.minLength = b2MinFloat(minLength, maxLength)
    joint.pointee.maxLength = b2MaxFloat(minLength, maxLength)
}

/// Get the distance joint minimum length
public func b2DistanceJoint_GetLowerLimit(_ jointId: b2JointId) -> Float {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint
    return joint.pointee.minLength
}

/// Get the distance joint maximum length
public func b2DistanceJoint_GetUpperLimit(_ jointId: b2JointId) -> Float {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint
    return joint.pointee.maxLength
}

/// Get the current length of a distance joint
public func b2DistanceJoint_GetCurrentLength(_ jointId: b2JointId) -> Float {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!

    let world = b2GetWorld(Int32(jointId.world0))
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return 0.0
    }

    // Relative to body A so the difference stays in float precision far from the origin
    let wxfA = b2GetBodyTransform(world, base.pointee.bodyIdA)
    let transformA = b2ToRelativeTransform(wxfA, wxfA.p)
    let transformB = b2ToRelativeTransform(b2GetBodyTransform(world, base.pointee.bodyIdB), wxfA.p)

    let pA = b2TransformPoint(transformA, base.pointee.localFrameA.p)
    let pB = b2TransformPoint(transformB, base.pointee.localFrameB.p)
    let d = b2Sub(pB, pA)
    let length = b2Length(d)
    return length
}

/// Enable/disable the distance joint spring. When disabled the distance joint is rigid.
public func b2DistanceJoint_EnableSpring(_ jointId: b2JointId, _ enableSpring: Bool) {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    base.distanceJoint.pointee.enableSpring = enableSpring
}

/// Is the distance joint spring enabled?
public func b2DistanceJoint_IsSpringEnabled(_ jointId: b2JointId) -> Bool {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    return base.distanceJoint.pointee.enableSpring
}

/// Set the force range for the spring.
public func b2DistanceJoint_SetSpringForceRange(_ jointId: b2JointId, _ lowerForce: Float, _ upperForce: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(lowerForce)) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(upperForce)) else { return }

    B2_ASSERT(lowerForce <= upperForce)
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    base.distanceJoint.pointee.lowerSpringForce = b2MinFloat(lowerForce, upperForce)
    base.distanceJoint.pointee.upperSpringForce = b2MaxFloat(lowerForce, upperForce)
}

/// Get the force range for the spring. `lowerForce` and `upperForce` are
/// C's out pointers.
public func b2DistanceJoint_GetSpringForceRange(_ jointId: b2JointId, _ lowerForce: inout Float, _ upperForce: inout Float) {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    lowerForce = base.distanceJoint.pointee.lowerSpringForce
    upperForce = base.distanceJoint.pointee.upperSpringForce
}

/// Set the spring stiffness in Hertz
public func b2DistanceJoint_SetSpringHertz(_ jointId: b2JointId, _ hertz: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz)) else { return }

    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    base.distanceJoint.pointee.hertz = hertz
}

/// Set the spring damping ratio, non-dimensional
public func b2DistanceJoint_SetSpringDampingRatio(_ jointId: b2JointId, _ dampingRatio: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio)) else { return }

    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    base.distanceJoint.pointee.dampingRatio = dampingRatio
}

/// Get the spring Hertz
public func b2DistanceJoint_GetSpringHertz(_ jointId: b2JointId) -> Float {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint
    return joint.pointee.hertz
}

/// Get the spring damping ratio
public func b2DistanceJoint_GetSpringDampingRatio(_ jointId: b2JointId) -> Float {
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint
    return joint.pointee.dampingRatio
}

/// Get the current spring force.
public func b2DistanceJoint_GetSpringForce(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    let joint = base.distanceJoint
    if joint.pointee.enableSpring {
        return joint.pointee.impulse * world.pointee.inv_h
    }

    return 0.0
}

/// Enable/disable the distance joint motor
public func b2DistanceJoint_EnableMotor(_ jointId: b2JointId, _ enableMotor: Bool) {
    let joint = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    if enableMotor != joint.distanceJoint.pointee.enableMotor {
        joint.distanceJoint.pointee.enableMotor = enableMotor
        joint.distanceJoint.pointee.motorImpulse = 0.0
    }
}

/// Is the distance joint motor enabled?
public func b2DistanceJoint_IsMotorEnabled(_ jointId: b2JointId) -> Bool {
    let joint = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    return joint.distanceJoint.pointee.enableMotor
}

/// Set the distance joint motor speed, usually in meters per second
public func b2DistanceJoint_SetTargetMotorSpeed(_ jointId: b2JointId, _ motorSpeed: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(motorSpeed)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    joint.distanceJoint.pointee.motorSpeed = motorSpeed
}

/// Get the distance joint motor speed, usually in meters per second
public func b2DistanceJoint_GetTargetMotorSpeed(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    return joint.distanceJoint.pointee.motorSpeed
}

/// Get the distance joint current motor force, usually in newtons
public func b2DistanceJoint_GetCurrentMotorForce(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let base = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    return world.pointee.inv_h * base.distanceJoint.pointee.motorImpulse
}

/// Set the distance joint maximum motor force, usually in newtons
public func b2DistanceJoint_SetMaxMotorForce(_ jointId: b2JointId, _ force: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(force)) else { return }

    let joint = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    joint.distanceJoint.pointee.maxMotorForce = force
}

/// Get the distance joint maximum motor force, usually in newtons
public func b2DistanceJoint_GetMaxMotorForce(_ jointId: b2JointId) -> Float {
    let joint = b2GetJointSimCheckType(jointId, b2_distanceJoint)!
    return joint.distanceJoint.pointee.maxMotorForce
}

func b2GetDistanceJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2 {
    let joint = base.distanceJoint

    let worldTransformA = b2GetBodyTransform(world, base.pointee.bodyIdA)
    let transformA = b2ToRelativeTransform(worldTransformA, worldTransformA.p)
    let worldTransformB = b2GetBodyTransform(world, base.pointee.bodyIdB)
    let transformB = b2ToRelativeTransform(worldTransformB, worldTransformA.p)

    let pA = b2TransformPoint(transformA, base.pointee.localFrameA.p)
    let pB = b2TransformPoint(transformB, base.pointee.localFrameB.p)
    let d = b2Sub(pB, pA)
    let axis = b2Normalize(d)
    let force = (joint.pointee.impulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse + joint.pointee.motorImpulse) * world.pointee.inv_h
    return b2MulSV(force, axis)
}

// 1-D constrained system
// m (v2 - v1) = lambda
// v2 + (beta/h) * x1 + gamma * lambda = 0, gamma has units of inverse mass.
// x2 = x1 + h * v2

// 1-D mass-damper-spring system
// m (v2 - v1) + h * d * v2 + h * k *

// C = norm(p2 - p1) - L
// u = (p2 - p1) / norm(p2 - p1)
// Cdot = dot(u, v2 + cross(w2, r2) - v1 - cross(w1, r1))
// J = [-u -cross(r1, u) u cross(r2, u)]
// K = J * invM * JT
//   = invMass1 + invI1 * cross(r1, u)^2 + invMass2 + invI2 * cross(r2, u)^2

func b2PrepareDistanceJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_distanceJoint)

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

    let joint = base.distanceJoint

    joint.pointee.indexA = bodyA.pointee.setIndex == b2_awakeSet ? localIndexA : B2_NULL_INDEX
    joint.pointee.indexB = bodyB.pointee.setIndex == b2_awakeSet ? localIndexB : B2_NULL_INDEX

    // initial anchors in world space
    joint.pointee.anchorA = b2RotateVector(bodySimA.pointee.transform.q, b2Sub(base.pointee.localFrameA.p, bodySimA.pointee.localCenter))
    joint.pointee.anchorB = b2RotateVector(bodySimB.pointee.transform.q, b2Sub(base.pointee.localFrameB.p, bodySimB.pointee.localCenter))
    joint.pointee.deltaCenter = b2SubPos(bodySimB.pointee.center, bodySimA.pointee.center)

    let rA = joint.pointee.anchorA
    let rB = joint.pointee.anchorB
    let separation = b2Add(b2Sub(rB, rA), joint.pointee.deltaCenter)
    let axis = b2Normalize(separation)

    // compute effective mass
    let crA = b2Cross(rA, axis)
    let crB = b2Cross(rB, axis)
    let k = mA + mB + iA * crA * crA + iB * crB * crB
    joint.pointee.axialMass = k > 0.0 ? 1.0 / k : 0.0

    joint.pointee.distanceSoftness = b2MakeSoft(joint.pointee.hertz, joint.pointee.dampingRatio, context.pointee.h)

    if context.pointee.enableWarmStarting == false {
        joint.pointee.impulse = 0.0
        joint.pointee.lowerImpulse = 0.0
        joint.pointee.upperImpulse = 0.0
        joint.pointee.motorImpulse = 0.0
    }
}

func b2WarmStartDistanceJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    B2_ASSERT(base.pointee.type == b2_distanceJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let joint = base.distanceJoint
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.anchorA)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.anchorB)

        let ds = b2Add(b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition), b2Sub(rB, rA))
        let separation = b2Add(joint.pointee.deltaCenter, ds)
        let axis = b2Normalize(separation)

        let axialImpulse = joint.pointee.impulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse + joint.pointee.motorImpulse
        let P = b2MulSV(axialImpulse, axis)

        if stateA.pointee.flags & b2_dynamicFlag != 0 {
            stateA.pointee.linearVelocity = b2MulSub(stateA.pointee.linearVelocity, mA, P)
            stateA.pointee.angularVelocity -= iA * b2Cross(rA, P)
        }

        if stateB.pointee.flags & b2_dynamicFlag != 0 {
            stateB.pointee.linearVelocity = b2MulAdd(stateB.pointee.linearVelocity, mB, P)
            stateB.pointee.angularVelocity += iB * b2Cross(rB, P)
        }
    }
}

func b2SolveDistanceJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool) {
    B2_ASSERT(base.pointee.type == b2_distanceJoint)

    let mA = base.pointee.invMassA
    let mB = base.pointee.invMassB
    let iA = base.pointee.invIA
    let iB = base.pointee.invIB

    // dummy state for static bodies
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        let joint = base.distanceJoint
        let stateA = joint.pointee.indexA == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexA
        let stateB = joint.pointee.indexB == B2_NULL_INDEX ? dummyState : context.pointee.states! + joint.pointee.indexB

        var vA = stateA.pointee.linearVelocity
        var wA = stateA.pointee.angularVelocity
        var vB = stateB.pointee.linearVelocity
        var wB = stateB.pointee.angularVelocity

        // current anchors
        let rA = b2RotateVector(stateA.pointee.deltaRotation, joint.pointee.anchorA)
        let rB = b2RotateVector(stateB.pointee.deltaRotation, joint.pointee.anchorB)

        // current separation
        let ds = b2Add(b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition), b2Sub(rB, rA))
        let separation = b2Add(joint.pointee.deltaCenter, ds)

        let length = b2Length(separation)
        let axis = b2Normalize(separation)

        // joint is soft if
        // - spring is enabled
        // - and (joint limit is disabled or limits are not equal)
        if joint.pointee.enableSpring && (joint.pointee.minLength < joint.pointee.maxLength || joint.pointee.enableLimit == false) {
            // spring
            if joint.pointee.hertz > 0.0 {
                // Cdot = dot(u, v + cross(w, r))
                let vr = b2Add(b2Sub(vB, vA), b2Sub(b2CrossSV(wB, rB), b2CrossSV(wA, rA)))
                let cdot = b2Dot(axis, vr)
                let c = length - joint.pointee.length
                let bias = joint.pointee.distanceSoftness.biasRate * c

                let m = joint.pointee.distanceSoftness.massScale * joint.pointee.axialMass
                let oldImpulse = joint.pointee.impulse
                var impulse = -m * (cdot + bias) - joint.pointee.distanceSoftness.impulseScale * oldImpulse

                let h = context.pointee.h
                joint.pointee.impulse = b2ClampFloat(joint.pointee.impulse + impulse, joint.pointee.lowerSpringForce * h, joint.pointee.upperSpringForce * h)
                impulse = joint.pointee.impulse - oldImpulse

                let P = b2MulSV(impulse, axis)
                vA = b2MulSub(vA, mA, P)
                wA -= iA * b2Cross(rA, P)
                vB = b2MulAdd(vB, mB, P)
                wB += iB * b2Cross(rB, P)
            }

            if joint.pointee.enableMotor {
                let vr = b2Add(b2Sub(vB, vA), b2Sub(b2CrossSV(wB, rB), b2CrossSV(wA, rA)))
                let Cdot = b2Dot(axis, vr)
                var impulse = joint.pointee.axialMass * (joint.pointee.motorSpeed - Cdot)
                let oldImpulse = joint.pointee.motorImpulse
                let maxImpulse = context.pointee.h * joint.pointee.maxMotorForce
                joint.pointee.motorImpulse = b2ClampFloat(joint.pointee.motorImpulse + impulse, -maxImpulse, maxImpulse)
                impulse = joint.pointee.motorImpulse - oldImpulse

                let P = b2MulSV(impulse, axis)
                vA = b2MulSub(vA, mA, P)
                wA -= iA * b2Cross(rA, P)
                vB = b2MulAdd(vB, mB, P)
                wB += iB * b2Cross(rB, P)
            }

            if joint.pointee.enableLimit {
                // lower limit
                do {
                    let vr = b2Add(b2Sub(vB, vA), b2Sub(b2CrossSV(wB, rB), b2CrossSV(wA, rA)))
                    let cdot = b2Dot(axis, vr)

                    let c = length - joint.pointee.minLength

                    var bias: Float = 0.0
                    var massScale: Float = 1.0
                    var impulseScale: Float = 0.0
                    if c > 0.0 {
                        // speculative
                        bias = c * context.pointee.inv_h
                    } else if useBias {
                        bias = base.pointee.constraintSoftness.biasRate * c
                        massScale = base.pointee.constraintSoftness.massScale
                        impulseScale = base.pointee.constraintSoftness.impulseScale
                    }

                    var impulse = -massScale * joint.pointee.axialMass * (cdot + bias) - impulseScale * joint.pointee.lowerImpulse
                    let newImpulse = b2MaxFloat(0.0, joint.pointee.lowerImpulse + impulse)
                    impulse = newImpulse - joint.pointee.lowerImpulse
                    joint.pointee.lowerImpulse = newImpulse

                    let P = b2MulSV(impulse, axis)
                    vA = b2MulSub(vA, mA, P)
                    wA -= iA * b2Cross(rA, P)
                    vB = b2MulAdd(vB, mB, P)
                    wB += iB * b2Cross(rB, P)
                }

                // upper
                do {
                    let vr = b2Add(b2Sub(vA, vB), b2Sub(b2CrossSV(wA, rA), b2CrossSV(wB, rB)))
                    let Cdot = b2Dot(axis, vr)

                    let C = joint.pointee.maxLength - length

                    var bias: Float = 0.0
                    var massScale: Float = 1.0
                    var impulseScale: Float = 0.0
                    if C > 0.0 {
                        // speculative
                        bias = C * context.pointee.inv_h
                    } else if useBias {
                        bias = base.pointee.constraintSoftness.biasRate * C
                        massScale = base.pointee.constraintSoftness.massScale
                        impulseScale = base.pointee.constraintSoftness.impulseScale
                    }

                    var impulse = -massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * joint.pointee.upperImpulse
                    let newImpulse = b2MaxFloat(0.0, joint.pointee.upperImpulse + impulse)
                    impulse = newImpulse - joint.pointee.upperImpulse
                    joint.pointee.upperImpulse = newImpulse

                    let P = b2MulSV(-impulse, axis)
                    vA = b2MulSub(vA, mA, P)
                    wA -= iA * b2Cross(rA, P)
                    vB = b2MulAdd(vB, mB, P)
                    wB += iB * b2Cross(rB, P)
                }
            }
        } else {
            // rigid constraint
            let vr = b2Add(b2Sub(vB, vA), b2Sub(b2CrossSV(wB, rB), b2CrossSV(wA, rA)))
            let Cdot = b2Dot(axis, vr)

            let C = length - joint.pointee.length

            var bias: Float = 0.0
            var massScale: Float = 1.0
            var impulseScale: Float = 0.0
            if useBias {
                bias = base.pointee.constraintSoftness.biasRate * C
                massScale = base.pointee.constraintSoftness.massScale
                impulseScale = base.pointee.constraintSoftness.impulseScale
            }

            let impulse = -massScale * joint.pointee.axialMass * (Cdot + bias) - impulseScale * joint.pointee.impulse
            joint.pointee.impulse += impulse

            let P = b2MulSV(impulse, axis)
            vA = b2MulSub(vA, mA, P)
            wA -= iA * b2Cross(rA, P)
            vB = b2MulAdd(vB, mB, P)
            wB += iB * b2Cross(rB, P)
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

func b2DrawDistanceJoint(_ draw: UnsafeMutablePointer<b2DebugDraw>, _ base: UnsafeMutablePointer<b2JointSim>, _ transformA: b2WorldTransform, _ transformB: b2WorldTransform) {
    B2_ASSERT(base.pointee.type == b2_distanceJoint)

    let joint = base.distanceJoint

    let pA = b2TransformWorldPoint(transformA, base.pointee.localFrameA.p)
    let pB = b2TransformWorldPoint(transformB, base.pointee.localFrameB.p)

    let axis = b2Normalize(b2SubPos(pB, pA))

    if joint.pointee.minLength < joint.pointee.maxLength && joint.pointee.enableLimit {
        let pMin = b2OffsetPos(pA, b2MulSV(joint.pointee.minLength, axis))
        let pMax = b2OffsetPos(pA, b2MulSV(joint.pointee.maxLength, axis))
        let offset = b2MulSV(0.05 * b2GetLengthUnitsPerMeter(), b2RightPerp(axis))

        if joint.pointee.minLength > B2_LINEAR_SLOP {
            draw.pointee.DrawLineFcn!(b2OffsetPos(pMin, b2Neg(offset)), b2OffsetPos(pMin, offset), b2_colorLightGreen, draw.pointee.context)
        }

        if joint.pointee.maxLength < B2_HUGE {
            draw.pointee.DrawLineFcn!(b2OffsetPos(pMax, b2Neg(offset)), b2OffsetPos(pMax, offset), b2_colorRed, draw.pointee.context)
        }

        if joint.pointee.minLength > B2_LINEAR_SLOP && joint.pointee.maxLength < B2_HUGE {
            draw.pointee.DrawLineFcn!(pMin, pMax, b2_colorGray, draw.pointee.context)
        }
    }

    draw.pointee.DrawLineFcn!(pA, pB, b2_colorWhite, draw.pointee.context)
    draw.pointee.DrawPointFcn!(pA, 4.0, b2_colorWhite, draw.pointee.context)
    draw.pointee.DrawPointFcn!(pB, 4.0, b2_colorWhite, draw.pointee.context)

    if joint.pointee.hertz > 0.0 && joint.pointee.enableSpring {
        let pRest = b2OffsetPos(pA, b2MulSV(joint.pointee.length, axis))
        draw.pointee.DrawPointFcn!(pRest, 4.0, b2_colorBlue, draw.pointee.context)
    }
}
