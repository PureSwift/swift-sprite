//
//  ConstraintGraph.swift
//  Physics2D
//
//  Box2D's constraint_graph.c. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//

// Solver using graph coloring. Islands are only used for sleep.
// High-Performance Physical Simulations on Next-Generation Architecture with Many Cores
// http://web.eecs.umich.edu/~msmelyan/papers/physsim_onmanycore_itj.pdf

// Kinematic bodies have to be treated like dynamic bodies in graph coloring. Unlike static bodies, we cannot use a dummy solver
// body for kinematic bodies. We cannot access a kinematic body from multiple threads efficiently because the SIMD solver body
// scatter would write to the same kinematic body from multiple threads. Even if these writes don't modify the body, they will
// cause horrible cache stalls. To make this feasible I would need a way to block these writes.
// todo should be possible to branch on the scatters to avoid writing to kinematic bodies

// `B2_FORCE_OVERFLOW` is 0 in Box2D's build, so its branches are left out.

private func b2GetLinearShare(_ total: Int32, _ rampCount: Int32, _ rampIndex: Int32) -> Int32 {
    let weight = Int64(rampCount - rampIndex)
    let weightSum = Int64(rampCount) * Int64(rampCount + 1) / 2
    return Int32(truncatingIfNeeded: Int64(total) * weight / weightSum)
}

func b2CreateGraph(_ graph: inout b2ConstraintGraph, _ capacity: b2Capacity) {
    // C's _Static_asserts
    assert(B2_GRAPH_COLOR_COUNT >= 2, "must have at least two constraint graph colors")
    assert(B2_OVERFLOW_INDEX == B2_GRAPH_COLOR_COUNT - 1, "bad over flow index")
    assert(B2_DYNAMIC_COLOR_COUNT >= 2, "need more dynamic colors")

    graph = b2ConstraintGraph()

    let bodyCapacity = b2MaxInt(capacity.staticBodyCount + capacity.dynamicBodyCount, 16)

    let staticContactCount = capacity.contactCount / 8
    let dynamicContactCount = capacity.contactCount - staticContactCount
    let dynamicRampCount = B2_DYNAMIC_COLOR_COUNT / 2
    let staticRampCount = B2_GRAPH_COLOR_COUNT - B2_DYNAMIC_COLOR_COUNT

    let colors = b2Address(of: &graph.colors).base

    // Initialize graph color bit set.
    // No bitset for overflow color.
    for i in 0 ..< B2_OVERFLOW_INDEX {
        let color = colors + i
        color.pointee.bodySet = b2CreateBitSet(bodyCapacity)
        b2SetBitCountAndClear(&color.pointee.bodySet, bodyCapacity)

        var contactCapacity: Int32 = 0
        if i < dynamicRampCount {
            contactCapacity += b2GetLinearShare(dynamicContactCount, dynamicRampCount, i)
        }

        let staticRampIndex = B2_OVERFLOW_INDEX - 1 - i
        if staticRampIndex < staticRampCount {
            contactCapacity += b2GetLinearShare(staticContactCount, staticRampCount, staticRampIndex)
        }

        b2Array_Reserve(&color.pointee.contactSims, b2MaxInt(16, contactCapacity))
    }
}

func b2DestroyGraph(_ graph: inout b2ConstraintGraph) {
    let colors = b2Address(of: &graph.colors).base
    for i in 0 ..< B2_GRAPH_COLOR_COUNT {
        let color = colors + i

        // The bit set should never be used on the overflow color
        B2_ASSERT(i != B2_OVERFLOW_INDEX || color.pointee.bodySet.bits == nil)

        b2DestroyBitSet(&color.pointee.bodySet)
        b2Array_Destroy(&color.pointee.contactSims)
        b2Array_Destroy(&color.pointee.jointSims)
    }
}

/// Contacts are always created as non-touching. They get moved into the constraint
/// graph once they are found to be touching.
func b2AddContactToGraph(_ world: UnsafeMutablePointer<b2World>, _ contactSim: UnsafeMutablePointer<b2ContactSim>, _ contact: UnsafeMutablePointer<b2Contact>) {
    B2_ASSERT(contactSim.pointee.manifold.pointCount > 0)
    B2_ASSERT(contactSim.pointee.simFlags & b2_simTouchingFlag != 0)
    B2_ASSERT(contact.pointee.flags & b2_contactTouchingFlag != 0)

    let graph = b2Address(of: &world.pointee.constraintGraph)
    let colors = b2Address(of: &graph.pointee.colors).base
    var colorIndex = B2_OVERFLOW_INDEX

    let bodyIdA = contact.pointee.edges[0].bodyId
    let bodyIdB = contact.pointee.edges[1].bodyId
    let bodyA = b2Array_Get(world.pointee.bodies, bodyIdA)
    let bodyB = b2Array_Get(world.pointee.bodies, bodyIdB)

    let typeA = bodyA.pointee.type
    let typeB = bodyB.pointee.type
    B2_ASSERT(typeA == b2_dynamicBody || typeB == b2_dynamicBody)

    if typeA == b2_dynamicBody && typeB == b2_dynamicBody {
        // Dynamic constraint colors cannot encroach on colors reserved for static constraints
        for i in 0 ..< B2_DYNAMIC_COLOR_COUNT {
            let color = colors + i
            if b2GetBit(color.pointee.bodySet, bodyIdA) || b2GetBit(color.pointee.bodySet, bodyIdB) {
                continue
            }

            b2SetBitGrow(&color.pointee.bodySet, bodyIdA)
            b2SetBitGrow(&color.pointee.bodySet, bodyIdB)
            colorIndex = i
            break
        }
    } else if typeA == b2_dynamicBody {
        // Static constraint colors build from the end to get higher priority than dyn-dyn constraints
        var i = B2_OVERFLOW_INDEX - 1
        while i >= 1 {
            defer { i -= 1 }
            let color = colors + i
            if b2GetBit(color.pointee.bodySet, bodyIdA) {
                continue
            }

            b2SetBitGrow(&color.pointee.bodySet, bodyIdA)
            colorIndex = i
            break
        }
    } else if typeB == b2_dynamicBody {
        // Static constraint colors build from the end to get higher priority than dyn-dyn constraints
        var i = B2_OVERFLOW_INDEX - 1
        while i >= 1 {
            defer { i -= 1 }
            let color = colors + i
            if b2GetBit(color.pointee.bodySet, bodyIdB) {
                continue
            }

            b2SetBitGrow(&color.pointee.bodySet, bodyIdB)
            colorIndex = i
            break
        }
    }

    let color = colors + colorIndex
    contact.pointee.colorIndex = colorIndex
    contact.pointee.localIndex = color.pointee.contactSims.count

    let newContact = b2Array_Emplace(&color.pointee.contactSims)
    newContact.pointee = contactSim.pointee

    // todo perhaps skip this if the contact is already awake

    if typeA == b2_staticBody {
        newContact.pointee.encodedBodySimA = b2EncodeBodySimIndex(bodyA)
        newContact.pointee.invMassA = 0.0
        newContact.pointee.invIA = 0.0
    } else {
        B2_ASSERT(bodyA.pointee.setIndex == b2_awakeSet)
        let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)

        let localIndex = bodyA.pointee.localIndex
        newContact.pointee.encodedBodySimA = localIndex

        let bodySimA = b2Array_Get(awakeSet.pointee.bodySims, localIndex)
        newContact.pointee.invMassA = bodySimA.pointee.invMass
        newContact.pointee.invIA = bodySimA.pointee.invInertia
    }

    if typeB == b2_staticBody {
        newContact.pointee.encodedBodySimB = b2EncodeBodySimIndex(bodyB)
        newContact.pointee.invMassB = 0.0
        newContact.pointee.invIB = 0.0
    } else {
        B2_ASSERT(bodyB.pointee.setIndex == b2_awakeSet)
        let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)

        let localIndex = bodyB.pointee.localIndex
        newContact.pointee.encodedBodySimB = localIndex

        let bodySimB = b2Array_Get(awakeSet.pointee.bodySims, localIndex)
        newContact.pointee.invMassB = bodySimB.pointee.invMass
        newContact.pointee.invIB = bodySimB.pointee.invInertia
    }

    b2ApplyContactResponse(world, newContact)
}

func b2RemoveContactFromGraph(_ world: UnsafeMutablePointer<b2World>, _ bodyIdA: Int32, _ bodyIdB: Int32, _ colorIndex: Int32, _ localIndex: Int32) {
    let graph = b2Address(of: &world.pointee.constraintGraph)

    B2_ASSERT(0 <= colorIndex && colorIndex < B2_GRAPH_COLOR_COUNT)
    let color = b2Address(of: &graph.pointee.colors).base + colorIndex

    if colorIndex != B2_OVERFLOW_INDEX {
        // This might clear a bit for a kinematic or static body, but this has no effect
        b2ClearBit(&color.pointee.bodySet, bodyIdA)
        b2ClearBit(&color.pointee.bodySet, bodyIdB)
    }

    let movedIndex = b2Array_RemoveSwap(&color.pointee.contactSims, localIndex)
    if movedIndex != B2_NULL_INDEX {
        // Fix index on swapped contact
        let movedContactSim = color.pointee.contactSims.data! + localIndex

        // Fix moved contact
        let movedId = movedContactSim.pointee.contactId
        let movedContact = b2Array_Get(world.pointee.contacts, movedId)
        B2_ASSERT(movedContact.pointee.setIndex == b2_awakeSet)
        B2_ASSERT(movedContact.pointee.colorIndex == colorIndex)
        B2_ASSERT(movedContact.pointee.localIndex == movedIndex)
        movedContact.pointee.localIndex = localIndex
    }
}

/// Notice that a joint cannot share the same color as a contact between the same two bodies. This means I can solve contacts and
/// joints in parallel with each other within each color.
private func b2AssignJointColor(
    _ graph: UnsafeMutablePointer<b2ConstraintGraph>, _ bodyIdA: Int32, _ bodyIdB: Int32, _ typeA: b2BodyType, _ typeB: b2BodyType
) -> Int32 {
    B2_ASSERT(typeA == b2_dynamicBody || typeB == b2_dynamicBody)

    let colors = b2Address(of: &graph.pointee.colors).base

    if typeA == b2_dynamicBody && typeB == b2_dynamicBody {
        // Dynamic constraint colors cannot encroach on colors reserved for static constraints
        for i in 0 ..< B2_DYNAMIC_COLOR_COUNT {
            let color = colors + i
            if b2GetBit(color.pointee.bodySet, bodyIdA) || b2GetBit(color.pointee.bodySet, bodyIdB) {
                continue
            }

            b2SetBitGrow(&color.pointee.bodySet, bodyIdA)
            b2SetBitGrow(&color.pointee.bodySet, bodyIdB)
            return i
        }
    } else if typeA == b2_dynamicBody {
        // Static constraint colors build from the end to get higher priority than dyn-dyn constraints
        var i = B2_OVERFLOW_INDEX - 1
        while i >= 1 {
            defer { i -= 1 }
            let color = colors + i
            if b2GetBit(color.pointee.bodySet, bodyIdA) {
                continue
            }

            b2SetBitGrow(&color.pointee.bodySet, bodyIdA)
            return i
        }
    } else if typeB == b2_dynamicBody {
        // Static constraint colors build from the end to get higher priority than dyn-dyn constraints
        var i = B2_OVERFLOW_INDEX - 1
        while i >= 1 {
            defer { i -= 1 }
            let color = colors + i
            if b2GetBit(color.pointee.bodySet, bodyIdB) {
                continue
            }

            b2SetBitGrow(&color.pointee.bodySet, bodyIdB)
            return i
        }
    }

    return B2_OVERFLOW_INDEX
}

func b2CreateJointInGraph(_ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>) -> UnsafeMutablePointer<b2JointSim> {
    let graph = b2Address(of: &world.pointee.constraintGraph)

    let bodyIdA = joint.pointee.edges[0].bodyId
    let bodyIdB = joint.pointee.edges[1].bodyId
    let bodyA = b2Array_Get(world.pointee.bodies, bodyIdA)
    let bodyB = b2Array_Get(world.pointee.bodies, bodyIdB)

    let colorIndex = b2AssignJointColor(graph, bodyIdA, bodyIdB, bodyA.pointee.type, bodyB.pointee.type)

    let color = b2Address(of: &graph.pointee.colors).base + colorIndex
    let jointSim = b2Array_Emplace(&color.pointee.jointSims)
    UnsafeMutableRawPointer(jointSim).initializeMemory(as: UInt8.self, repeating: 0, count: MemoryLayout<b2JointSim>.size)

    joint.pointee.colorIndex = colorIndex
    joint.pointee.localIndex = color.pointee.jointSims.count - 1
    return jointSim
}

func b2AddJointToGraph(_ world: UnsafeMutablePointer<b2World>, _ jointSim: UnsafeMutablePointer<b2JointSim>, _ joint: UnsafeMutablePointer<b2Joint>) {
    let jointDst = b2CreateJointInGraph(world, joint)
    jointDst.pointee = jointSim.pointee
}

func b2RemoveJointFromGraph(_ world: UnsafeMutablePointer<b2World>, _ bodyIdA: Int32, _ bodyIdB: Int32, _ colorIndex: Int32, _ localIndex: Int32) {
    let graph = b2Address(of: &world.pointee.constraintGraph)

    B2_ASSERT(0 <= colorIndex && colorIndex < B2_GRAPH_COLOR_COUNT)
    let color = b2Address(of: &graph.pointee.colors).base + colorIndex

    if colorIndex != B2_OVERFLOW_INDEX {
        // May clear static bodies, no effect
        b2ClearBit(&color.pointee.bodySet, bodyIdA)
        b2ClearBit(&color.pointee.bodySet, bodyIdB)
    }

    let movedIndex = b2Array_RemoveSwap(&color.pointee.jointSims, localIndex)
    if movedIndex != B2_NULL_INDEX {
        // Fix moved joint
        let movedJointSim = color.pointee.jointSims.data! + localIndex
        let movedId = movedJointSim.pointee.jointId
        let movedJoint = b2Array_Get(world.pointee.joints, movedId)
        B2_ASSERT(movedJoint.pointee.setIndex == b2_awakeSet)
        B2_ASSERT(movedJoint.pointee.colorIndex == colorIndex)
        B2_ASSERT(movedJoint.pointee.localIndex == movedIndex)
        movedJoint.pointee.localIndex = localIndex
    }
}

/// C's `static const b2HexColor b2_graphColors[B2_GRAPH_COLOR_COUNT]`.
private let b2_graphColors: FixedArray24<b2HexColor> = {
    var colors = FixedArray24(repeating: b2HexColor(rawValue: 0))
    colors[0] = b2_colorRed
    colors[1] = b2_colorOrange
    colors[2] = b2_colorYellow
    colors[3] = b2_colorLimeGreen
    colors[4] = b2_colorSpringGreen
    colors[5] = b2_colorAqua
    colors[6] = b2_colorDodgerBlue
    colors[7] = b2_colorBlueViolet
    colors[8] = b2_colorMagenta
    colors[9] = b2_colorDeepPink
    colors[10] = b2_colorCrimson
    colors[11] = b2_colorCoral
    colors[12] = b2_colorGold
    colors[13] = b2_colorGreenYellow
    colors[14] = b2_colorMediumSeaGreen
    colors[15] = b2_colorTurquoise
    colors[16] = b2_colorDeepSkyBlue
    colors[17] = b2_colorCornflowerBlue
    colors[18] = b2_colorMediumSlateBlue
    colors[19] = b2_colorMediumOrchid
    colors[20] = b2_colorHotPink
    colors[21] = b2_colorTomato
    colors[22] = b2_colorKhaki
    colors[23] = b2_colorSilver
    return colors
}()

/// Get the visualization color assigned to a constraint graph color slot. The last index
/// (B2_GRAPH_COLOR_COUNT - 1) is the overflow color.
/// @ingroup debug
public func b2GetGraphColor(_ index: Int32) -> b2HexColor {
    B2_ASSERT(0 <= index && index < B2_GRAPH_COLOR_COUNT)
    return b2_graphColors[index]
}
