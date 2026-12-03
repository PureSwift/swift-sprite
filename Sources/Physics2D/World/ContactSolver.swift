//
//  ContactSolver.swift
//  Physics2D
//
//  Box2D's contact_solver.c: the overflow contact solver, which runs the
//  contacts that don't fit the graph coloring one at a time, and the
//  dispatch to the wide (graph color) solver of ContactSolverWide.swift.
//  SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  Box2D's build for arm64 and SSE2 has no width 8 (`B2_SIMD_HAS_WIDTH_8`
//  is defined only for AVX2), so the wide functions always run the 4-wide
//  build, as Box2D's arm64 library does.
//

// contact separation for sub-stepping
// s = s0 + dot(cB + rB - cA - rA, normal)
// normal is held constant
// body positions c can translation and anchors r can rotate
// s(t) = s0 + dot(cB(t) + rB(t) - cA(t) - rA(t), normal)
// s(t) = s0 + dot(cB0 + dpB + rot(dqB, rB0) - cA0 - dpA - rot(dqA, rA0), normal)
// s(t) = s0 + dot(cB0 - cA0, normal) + dot(dpB - dpA + rot(dqB, rB0) - rot(dqA, rA0), normal)
// s_base = s0 + dot(cB0 - cA0, normal)

func b2PrepareContacts_Overflow(_ context: UnsafeMutablePointer<b2StepContext>) {
    let world = context.pointee.world!
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let constraints = color.pointee.overflowConstraints
    let contactCount = color.pointee.contactSims.count
    let contacts = color.pointee.contactSims.data
    let states = context.pointee.states

    #if DEBUG
    // B2_ENABLE_VALIDATION
    let bodies = world.pointee.bodies.data
    #endif

    // Stiffer for static contacts to avoid bodies getting pushed through the ground
    let contactSoftness = context.pointee.contactSoftness
    let staticSoftness = context.pointee.staticSoftness

    let warmStartScale: Float = world.pointee.enableWarmStarting ? 1.0 : 0.0
    var anyRestitution = false

    var i: Int32 = 0
    while i < contactCount {
        defer { i += 1 }
        let contactSim = contacts! + i

        let manifold = b2Address(of: &contactSim.pointee.manifold)
        let pointCount = manifold.pointee.pointCount

        B2_ASSERT(0 < pointCount && pointCount <= 2)

        let indexA = b2DecodeAwakeIndex(contactSim.pointee.encodedBodySimA)
        let indexB = b2DecodeAwakeIndex(contactSim.pointee.encodedBodySimB)

        #if DEBUG
        // B2_ENABLE_VALIDATION
        let bodyA = bodies! + contactSim.pointee.bodyIdA
        B2_ASSERT(contactSim.pointee.encodedBodySimA == b2EncodeBodySimIndex(bodyA))

        let bodyB = bodies! + contactSim.pointee.bodyIdB
        B2_ASSERT(contactSim.pointee.encodedBodySimB == b2EncodeBodySimIndex(bodyB))
        #endif

        let constraint = constraints! + i

        // 0 is null
        constraint.pointee.indexA = indexA + 1
        constraint.pointee.indexB = indexB + 1
        constraint.pointee.normal = manifold.pointee.normal
        constraint.pointee.friction = contactSim.pointee.friction
        constraint.pointee.restitution = contactSim.pointee.restitution
        constraint.pointee.rollingResistance = contactSim.pointee.rollingResistance
        constraint.pointee.rollingImpulse = warmStartScale * manifold.pointee.rollingImpulse
        constraint.pointee.tangentSpeed = contactSim.pointee.tangentSpeed
        constraint.pointee.pointCount = pointCount

        let haveRestitution = contactSim.pointee.restitution > 0.0
        let hitEvents = (contactSim.pointee.simFlags & b2_simEnableHitEvent) != 0
        let sampleVelocity = haveRestitution || hitEvents
        anyRestitution = anyRestitution || haveRestitution

        var vA = b2Vec2_zero
        var wA: Float = 0.0
        var vB = b2Vec2_zero
        var wB: Float = 0.0

        if sampleVelocity {
            if indexA != B2_NULL_INDEX {
                vA = states![Int(indexA)].linearVelocity
                wA = states![Int(indexA)].angularVelocity
            }

            if indexB != B2_NULL_INDEX {
                vB = states![Int(indexB)].linearVelocity
                wB = states![Int(indexB)].angularVelocity
            }
        }

        let mA = contactSim.pointee.invMassA
        let iA = contactSim.pointee.invIA
        let mB = contactSim.pointee.invMassB
        let iB = contactSim.pointee.invIB

        if indexA == B2_NULL_INDEX || indexB == B2_NULL_INDEX {
            constraint.pointee.softness = staticSoftness
        } else {
            constraint.pointee.softness = contactSoftness
        }

        // copy mass into constraint to avoid cache misses during sub-stepping
        constraint.pointee.invMassA = mA
        constraint.pointee.invIA = iA
        constraint.pointee.invMassB = mB
        constraint.pointee.invIB = iB

        do {
            let k = iA + iB
            constraint.pointee.rollingMass = k > 0.0 ? 1.0 / k : 0.0
        }

        let normal = constraint.pointee.normal
        let tangent = b2RightPerp(constraint.pointee.normal)

        let manifoldPoints = b2Address(of: &manifold.pointee.points).base
        let constraintPoints = b2Address(of: &constraint.pointee.points).base

        var j: Int32 = 0
        while j < pointCount {
            defer { j += 1 }
            let mp = manifoldPoints + j
            let cp = constraintPoints + j

            cp.pointee.normalImpulse = warmStartScale * mp.pointee.normalImpulse
            cp.pointee.tangentImpulse = warmStartScale * mp.pointee.tangentImpulse
            cp.pointee.totalNormalImpulse = 0.0
            cp.pointee.restitutionImpulse = 0.0

            let rA = mp.pointee.anchorA
            let rB = mp.pointee.anchorB

            cp.pointee.anchorA = rA
            cp.pointee.anchorB = rB
            cp.pointee.baseSeparation = mp.pointee.separation - b2Dot(b2Sub(rB, rA), normal)

            let rnA = b2Cross(rA, normal)
            let rnB = b2Cross(rB, normal)
            let kNormal = mA + mB + iA * rnA * rnA + iB * rnB * rnB
            cp.pointee.normalMass = kNormal > 0.0 ? 1.0 / kNormal : 0.0

            let rtA = b2Cross(rA, tangent)
            let rtB = b2Cross(rB, tangent)
            let kTangent = mA + mB + iA * rtA * rtA + iB * rtB * rtB
            cp.pointee.tangentMass = kTangent > 0.0 ? 1.0 / kTangent : 0.0

            // Only compute the normal velocity terms if needed.
            if sampleVelocity {
                let vrA = b2Add(vA, b2CrossSV(wA, rA))
                let vrB = b2Add(vB, b2CrossSV(wB, rB))
                let vn = b2Dot(normal, b2Sub(vrB, vrA))

                cp.pointee.relativeVelocity = vn
                mp.pointee.normalVelocity = vn
            } else {
                cp.pointee.relativeVelocity = 0.0
                mp.pointee.normalVelocity = 0.0
            }
        }
    }

    if anyRestitution {
        // Check if set first? Store per task context and OR?
        b2AtomicStoreInt(&context.pointee.anyRestitution, 1)
    }
}

func b2WarmStartContacts_Overflow(_ context: UnsafeMutablePointer<b2StepContext>) {
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let constraints = color.pointee.overflowConstraints
    let contactCount = color.pointee.contactSims.count
    let world = context.pointee.world!
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let states = awakeSet.pointee.bodyStates.data

    // This is a dummy state to represent a static body because static bodies don't have a solver body.
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        var i: Int32 = 0
        while i < contactCount {
            defer { i += 1 }
            let constraint = constraints! + i

            let indexA = constraint.pointee.indexA - 1
            let indexB = constraint.pointee.indexB - 1

            let stateA = indexA == B2_NULL_INDEX ? dummyState : states! + indexA
            let stateB = indexB == B2_NULL_INDEX ? dummyState : states! + indexB

            var vA = stateA.pointee.linearVelocity
            var wA = stateA.pointee.angularVelocity
            var vB = stateB.pointee.linearVelocity
            var wB = stateB.pointee.angularVelocity

            let mA = constraint.pointee.invMassA
            let iA = constraint.pointee.invIA
            let mB = constraint.pointee.invMassB
            let iB = constraint.pointee.invIB

            // Stiffer for static contacts to avoid bodies getting pushed through the ground
            let normal = constraint.pointee.normal
            let tangent = b2RightPerp(constraint.pointee.normal)
            let pointCount = constraint.pointee.pointCount

            let constraintPoints = b2Address(of: &constraint.pointee.points).base

            var j: Int32 = 0
            while j < pointCount {
                defer { j += 1 }
                let cp = constraintPoints + j

                // fixed anchors
                let rA = cp.pointee.anchorA
                let rB = cp.pointee.anchorB

                let P = b2Add(b2MulSV(cp.pointee.normalImpulse, normal), b2MulSV(cp.pointee.tangentImpulse, tangent))

                cp.pointee.totalNormalImpulse += cp.pointee.normalImpulse

                wA -= iA * b2Cross(rA, P)
                vA = b2MulAdd(vA, -mA, P)
                wB += iB * b2Cross(rB, P)
                vB = b2MulAdd(vB, mB, P)
            }

            wA -= iA * constraint.pointee.rollingImpulse
            wB += iB * constraint.pointee.rollingImpulse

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
}

/// Solve the non-penetration constraints with the soft bias. No friction and no restitution.
func b2PushContacts_Overflow(_ context: UnsafeMutablePointer<b2StepContext>) {
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let constraints = color.pointee.overflowConstraints
    let contactCount = color.pointee.contactSims.count
    let world = context.pointee.world!
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let states = awakeSet.pointee.bodyStates.data

    let inv_h = context.pointee.inv_h
    let contactSpeed = context.pointee.world!.pointee.contactSpeed

    // This is a dummy body to represent a static body since static bodies don't have a solver body.
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        var i: Int32 = 0
        while i < contactCount {
            defer { i += 1 }
            let constraint = constraints! + i
            let mA = constraint.pointee.invMassA
            let iA = constraint.pointee.invIA
            let mB = constraint.pointee.invMassB
            let iB = constraint.pointee.invIB

            let indexA = constraint.pointee.indexA - 1
            let indexB = constraint.pointee.indexB - 1

            let stateA = indexA == B2_NULL_INDEX ? dummyState : states! + indexA
            var vA = stateA.pointee.linearVelocity
            var wA = stateA.pointee.angularVelocity
            let dqA = stateA.pointee.deltaRotation

            let stateB = indexB == B2_NULL_INDEX ? dummyState : states! + indexB
            var vB = stateB.pointee.linearVelocity
            var wB = stateB.pointee.angularVelocity
            let dqB = stateB.pointee.deltaRotation

            let dp = b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition)

            let normal = constraint.pointee.normal
            let softness = constraint.pointee.softness
            let pointCount = constraint.pointee.pointCount

            let vnc = b2Dot(b2Sub(vB, vA), normal)

            var rnA = FixedArray2<Float>(repeating: 0.0), rnB = FixedArray2<Float>(repeating: 0.0)
            var impulses = FixedArray2<Float>(repeating: 0.0)
            var normalImpulse: Float = 0.0
            var angularA: Float = 0.0
            var angularB: Float = 0.0

            let constraintPoints = b2Address(of: &constraint.pointee.points).base

            var j: Int32 = 0
            while j < pointCount {
                defer { j += 1 }
                let cp = constraintPoints + j

                // fixed anchor points
                let rA = cp.pointee.anchorA
                let rB = cp.pointee.anchorB

                // compute current separation
                // this is subject to round-off error if the anchor is far from the body center of mass
                let ds = b2Add(dp, b2Sub(b2RotateVector(dqB, rB), b2RotateVector(dqA, rA)))
                let s = cp.pointee.baseSeparation + b2Dot(ds, normal)

                let velocityBias: Float
                let massScale: Float
                let impulseScale: Float
                if s > 0.0 {
                    // speculative bias is positive
                    velocityBias = s * inv_h
                    massScale = 1.0
                    impulseScale = 0.0
                } else {
                    // overlap bias is negative
                    velocityBias = b2MaxFloat(softness.massScale * softness.biasRate * s, -contactSpeed)
                    massScale = softness.massScale
                    impulseScale = softness.impulseScale
                }

                rnA[j] = b2Cross(rA, normal)
                rnB[j] = b2Cross(rB, normal)

                // Relative normal velocity at contact.
                var vn = vnc + wB * rnB[j] - wA * rnA[j]
                var k: Int32 = 0
                while k < j {
                    defer { k += 1 }
                    // Point 2 only depends on the impulse from point 1.
                    vn += (mA + mB + iA * rnA[k] * rnA[j] + iB * rnB[k] * rnB[j]) * impulses[k]
                }

                let impulse = b2MaxFloat(-cp.pointee.normalMass * (massScale * vn + velocityBias) - impulseScale * cp.pointee.normalImpulse,
                                         -cp.pointee.normalImpulse)
                cp.pointee.normalImpulse += impulse
                cp.pointee.totalNormalImpulse += impulse

                impulses[j] = impulse

                // These accumulators are not used until the loop is done.
                normalImpulse += impulse
                angularA += impulse * rnA[j]
                angularB += impulse * rnB[j]
            }

            let P = b2MulSV(normalImpulse, normal)
            vA = b2MulSub(vA, mA, P)
            wA -= iA * angularA
            vB = b2MulAdd(vB, mB, P)
            wB += iB * angularB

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
}

/// Solve contacts: normal, friction and rolling resistance.
func b2SolveContacts_Overflow(_ context: UnsafeMutablePointer<b2StepContext>) {
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let constraints = color.pointee.overflowConstraints
    let contactCount = color.pointee.contactSims.count
    let world = context.pointee.world!
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let states = awakeSet.pointee.bodyStates.data

    let inv_h = context.pointee.inv_h

    // This is a dummy body to represent a static body since static bodies don't have a solver body.
    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        var i: Int32 = 0
        while i < contactCount {
            defer { i += 1 }
            let constraint = constraints! + i
            let mA = constraint.pointee.invMassA
            let iA = constraint.pointee.invIA
            let mB = constraint.pointee.invMassB
            let iB = constraint.pointee.invIB

            let indexA = constraint.pointee.indexA - 1
            let indexB = constraint.pointee.indexB - 1

            let stateA = indexA == B2_NULL_INDEX ? dummyState : states! + indexA
            var vA = stateA.pointee.linearVelocity
            var wA = stateA.pointee.angularVelocity
            let dqA = stateA.pointee.deltaRotation

            let stateB = indexB == B2_NULL_INDEX ? dummyState : states! + indexB
            var vB = stateB.pointee.linearVelocity
            var wB = stateB.pointee.angularVelocity
            let dqB = stateB.pointee.deltaRotation

            let dp = b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition)

            let normal = constraint.pointee.normal
            let tangent = b2RightPerp(normal)
            let friction = constraint.pointee.friction

            let pointCount = constraint.pointee.pointCount
            var totalNormalImpulse: Float = 0.0

            let dv = b2Sub(vB, vA)
            let vnc = b2Dot(dv, normal)

            // vt = dot(vrB - sB * tangent - (vrA + sA * tangent), tangent)
            //    = dot(vrB - vrA, tangent) - (sA + sB)
            let vtc = b2Dot(dv, tangent) - constraint.pointee.tangentSpeed

            var normalImpulses = FixedArray2<Float>(repeating: 0.0)
            var tangentImpulses = FixedArray2<Float>(repeating: 0.0)

            let constraintPoints = b2Address(of: &constraint.pointee.points).base

            // Cache cross products
            var rnA = FixedArray2<Float>(repeating: 0.0), rnB = FixedArray2<Float>(repeating: 0.0)
            var rtA = FixedArray2<Float>(repeating: 0.0), rtB = FixedArray2<Float>(repeating: 0.0)
            var j: Int32 = 0
            while j < pointCount {
                defer { j += 1 }
                let cp = constraintPoints + j
                rnA[j] = b2Cross(cp.pointee.anchorA, normal)
                rnB[j] = b2Cross(cp.pointee.anchorB, normal)
                rtA[j] = b2Cross(cp.pointee.anchorA, tangent)
                rtB[j] = b2Cross(cp.pointee.anchorB, tangent)
            }

            j = 0
            while j < pointCount {
                defer { j += 1 }
                let cp = constraintPoints + j

                // Fixed anchor points.
                let rA = cp.pointee.anchorA
                let rB = cp.pointee.anchorB

                // Compute current separation.
                // This is subject to round-off error if the anchor is far from the body center of mass.
                let ds = b2Add(dp, b2Sub(b2RotateVector(dqB, rB), b2RotateVector(dqA, rA)))
                let s = cp.pointee.baseSeparation + b2Dot(ds, normal)

                // Speculative bias, zero when overlapped.
                let velocityBias: Float = s > 0.0 ? s * inv_h : 0.0

                // Relative normal velocity at contact.
                var vn = vnc + wB * rnB[j] - wA * rnA[j]
                var k: Int32 = 0
                while k < j {
                    defer { k += 1 }
                    // This allows getting point 2 normal velocity with only one dependency.
                    vn += (mA + mB + iA * rnA[k] * rnA[j] + iB * rnB[k] * rnB[j]) * normalImpulses[k]
                }

                let impulse = b2MaxFloat(-cp.pointee.normalMass * (vn + velocityBias), -cp.pointee.normalImpulse)
                cp.pointee.normalImpulse += impulse
                cp.pointee.totalNormalImpulse += impulse
                normalImpulses[j] = impulse

                // This is used for rolling resistance
                totalNormalImpulse += cp.pointee.normalImpulse
            }

            // Rolling resistance
            let rollingImpulse: Float
            do {
                var Cdot = wB - wA
                j = 0
                while j < pointCount {
                    defer { j += 1 }
                    Cdot += (iA * rnA[j] + iB * rnB[j]) * normalImpulses[j]
                }

                let lambda = constraint.pointee.rollingImpulse
                let maxLambda = constraint.pointee.rollingResistance * totalNormalImpulse
                constraint.pointee.rollingImpulse = b2ClampFloat(lambda - constraint.pointee.rollingMass * Cdot, -maxLambda, maxLambda)
                rollingImpulse = constraint.pointee.rollingImpulse - lambda
            }

            // Friction
            j = 0
            while j < pointCount {
                defer { j += 1 }
                let cp = constraintPoints + j

                // relative tangent velocity at contact
                var vt = vtc + wB * rtB[j] - wA * rtA[j] + (iA * rtA[j] + iB * rtB[j]) * rollingImpulse
                var k: Int32 = 0
                while k < pointCount {
                    defer { k += 1 }
                    vt += (iA * rtA[j] * rnA[k] + iB * rtB[j] * rnB[k]) * normalImpulses[k]
                }

                k = 0
                while k < j {
                    defer { k += 1 }
                    vt += (mA + mB + iA * rtA[k] * rtA[j] + iB * rtB[k] * rtB[j]) * tangentImpulses[k]
                }

                // clamp the accumulated force
                let maxFriction = friction * cp.pointee.normalImpulse
                let impulse = b2ClampFloat(-cp.pointee.tangentMass * vt, -maxFriction - cp.pointee.tangentImpulse,
                                           maxFriction - cp.pointee.tangentImpulse)
                cp.pointee.tangentImpulse += impulse
                tangentImpulses[j] = impulse
            }

            var normalImpulse: Float = 0.0
            var tangentImpulse: Float = 0.0
            var angularA = rollingImpulse
            var angularB = rollingImpulse
            j = 0
            while j < pointCount {
                defer { j += 1 }
                normalImpulse += normalImpulses[j]
                tangentImpulse += tangentImpulses[j]
                angularA += normalImpulses[j] * rnA[j] + tangentImpulses[j] * rtA[j]
                angularB += normalImpulses[j] * rnB[j] + tangentImpulses[j] * rtB[j]
            }

            let P = b2Add(b2MulSV(normalImpulse, normal), b2MulSV(tangentImpulse, tangent))
            vA = b2MulSub(vA, mA, P)
            wA -= iA * angularA
            vB = b2MulAdd(vB, mB, P)
            wB += iB * angularB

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
}

func b2ApplyRestitution_Overflow(_ context: UnsafeMutablePointer<b2StepContext>) {
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let constraints = color.pointee.overflowConstraints
    let contactCount = color.pointee.contactSims.count
    let world = context.pointee.world!
    let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
    let states = awakeSet.pointee.bodyStates.data

    let threshold = world.pointee.restitutionThreshold
    let inv_h = context.pointee.inv_h
    let propagate = world.pointee.enableRestitutionPropagation

    var dummyState = b2_identityBodyState

    withUnsafeMutablePointer(to: &dummyState) { dummyState in
        var i: Int32 = 0
        while i < contactCount {
            defer { i += 1 }
            let constraint = constraints! + i
            if propagate == false && constraint.pointee.restitution == 0.0 {
                continue
            }

            let mA = constraint.pointee.invMassA
            let iA = constraint.pointee.invIA
            let mB = constraint.pointee.invMassB
            let iB = constraint.pointee.invIB

            let indexA = constraint.pointee.indexA - 1
            let indexB = constraint.pointee.indexB - 1

            let stateA = indexA == B2_NULL_INDEX ? dummyState : states! + indexA
            var vA = stateA.pointee.linearVelocity
            var wA = stateA.pointee.angularVelocity
            let dqA = stateA.pointee.deltaRotation

            let stateB = indexB == B2_NULL_INDEX ? dummyState : states! + indexB
            var vB = stateB.pointee.linearVelocity
            var wB = stateB.pointee.angularVelocity
            let dqB = stateB.pointee.deltaRotation

            let dp = b2Sub(stateB.pointee.deltaPosition, stateA.pointee.deltaPosition)

            let normal = constraint.pointee.normal
            let restitution = constraint.pointee.restitution
            let pointCount = constraint.pointee.pointCount

            let constraintPoints = b2Address(of: &constraint.pointee.points).base

            var j: Int32 = 0
            while j < pointCount {
                defer { j += 1 }
                let cp = constraintPoints + j

                let rA = cp.pointee.anchorA
                let rB = cp.pointee.anchorB

                // The total normal impulse is 0 for speculative points.
                let compressionImpulse = cp.pointee.totalNormalImpulse - cp.pointee.restitutionImpulse
                let armed = restitution > 0.0 && cp.pointee.relativeVelocity < -threshold && compressionImpulse > 0.0

                let velocityBias: Float
                if armed {
                    velocityBias = restitution * cp.pointee.relativeVelocity
                } else {
                    let ds = b2Add(dp, b2Sub(b2RotateVector(dqB, rB), b2RotateVector(dqA, rA)))
                    let s = cp.pointee.baseSeparation + b2Dot(ds, normal)

                    velocityBias = s > 0.0 ? s * inv_h : 0.0
                }

                let vrA = b2Add(vA, b2CrossSV(wA, rA))
                let vrB = b2Add(vB, b2CrossSV(wB, rB))
                let vn = b2Dot(b2Sub(vrB, vrA), normal)

                var impulse = -cp.pointee.normalMass * (vn + velocityBias)

                let newImpulse = b2MaxFloat(cp.pointee.normalImpulse + impulse, 0.0)
                impulse = newImpulse - cp.pointee.normalImpulse

                let approachImpulse = b2MinFloat(b2MaxFloat(-cp.pointee.normalMass * vn, 0.0), b2MaxFloat(impulse, 0.0))

                if armed {
                    // Poisson kinetic restitution guarantees no energy gain.
                    let allowance = restitution * (compressionImpulse + approachImpulse) - cp.pointee.restitutionImpulse
                    impulse = b2MinFloat(impulse, approachImpulse + b2MaxFloat(allowance, 0.0))
                }

                cp.pointee.normalImpulse += impulse
                cp.pointee.restitutionImpulse += impulse - approachImpulse
                cp.pointee.totalNormalImpulse += impulse

                let P = b2MulSV(impulse, normal)
                vA = b2MulSub(vA, mA, P)
                wA -= iA * b2Cross(rA, P)

                vB = b2MulAdd(vB, mB, P)
                wB += iB * b2Cross(rB, P)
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
}

func b2StoreImpulses_Overflow(_ context: UnsafeMutablePointer<b2StepContext>) {
    let world = context.pointee.world!
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let constraints = color.pointee.overflowConstraints
    let contactSims = color.pointee.contactSims.data
    let taskContext = world.pointee.taskContexts.data! + 0
    let contactCount = color.pointee.contactSims.count
    let negHitThreshold = -world.pointee.hitEventThreshold
    var hasHitEvents = taskContext.pointee.hasHitEvents

    var i: Int32 = 0
    while i < contactCount {
        defer { i += 1 }
        let constraint = constraints! + i
        let contactSim = contactSims! + i
        let manifold = b2Address(of: &contactSim.pointee.manifold)
        let manifoldPoints = b2Address(of: &manifold.pointee.points).base
        let pointCount = manifold.pointee.pointCount

        var j: Int32 = 0
        while j < pointCount {
            defer { j += 1 }
            let mp = manifoldPoints + j
            mp.pointee.normalImpulse = constraint.pointee.points[j].normalImpulse
            mp.pointee.tangentImpulse = constraint.pointee.points[j].tangentImpulse
            mp.pointee.totalNormalImpulse = constraint.pointee.points[j].totalNormalImpulse
        }

        if (contactSim.pointee.simFlags & b2_simEnableHitEvent) != 0 {
            j = 0
            while j < contactSim.pointee.manifold.pointCount {
                defer { j += 1 }
                let mp = manifoldPoints + j

                // Need to check total impulse because the point may be speculative and not colliding
                if mp.pointee.normalVelocity < negHitThreshold && mp.pointee.totalNormalImpulse > 0.0 {
                    b2SetBit(&taskContext.pointee.hitEventBitSet, contactSim.pointee.contactId)
                    hasHitEvents = true
                    break
                }
            }
        }

        manifold.pointee.rollingImpulse = constraint.pointee.rollingImpulse
    }

    taskContext.pointee.hasHitEvents = hasHitEvents
}

// The wide dispatch. Box2D's arm64 build has no width 8, so these always
// take the 4-wide build, whatever `world->simdWidth` says.

func b2PrepareContacts_Wide(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    b2PrepareContacts_WideW4(block, context)
}

func b2WarmStartContacts_Wide(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    b2WarmStartContacts_WideW4(block, context)
}

func b2PushContacts_Wide(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    b2PushContacts_WideW4(block, context)
}

func b2SolveContacts_Wide(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    b2SolveContacts_WideW4(block, context)
}

func b2ApplyRestitution_Wide(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    b2ApplyRestitution_WideW4(block, context)
}

func b2StoreImpulses_Wide(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>, _ workerIndex: Int32) {
    b2StoreImpulses_WideW4(block, context, workerIndex)
}

func b2GetWideContactConstraintByteCount(_ simdWidth: Int32) -> Int32 {
    _ = simdWidth
    return b2GetWideContactConstraintByteCountW4()
}
