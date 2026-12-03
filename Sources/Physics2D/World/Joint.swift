//
//  Joint.swift
//  Physics2D
//
//  Box2D's joint.c, its generic part: creation, destruction, the island
//  links and the generic `b2Joint_*` API. The default joint definitions are
//  in Types+Defaults.swift; the functions that dispatch into the per-type
//  joint files (`b2PrepareJoint`, `b2SolveJoint`, `b2DrawJoint`, ...) are
//  phase 4's. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

func b2GetJointFullId(_ world: UnsafeMutablePointer<b2World>, _ jointId: b2JointId) -> UnsafeMutablePointer<b2Joint> {
    let id = jointId.index1 - 1
    let joint = b2Array_Get(world.pointee.joints, id)
    B2_ASSERT(joint.pointee.jointId == id && joint.pointee.generation == jointId.generation)
    return joint
}

func b2GetJointSim(_ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>) -> UnsafeMutablePointer<b2JointSim> {
    if joint.pointee.setIndex == b2_awakeSet {
        B2_ASSERT(0 <= joint.pointee.colorIndex && joint.pointee.colorIndex < B2_GRAPH_COLOR_COUNT)
        let color = b2Address(of: &world.pointee.constraintGraph.colors).base + joint.pointee.colorIndex
        return b2Array_Get(color.pointee.jointSims, joint.pointee.localIndex)
    }

    let set = b2Array_Get(world.pointee.solverSets, joint.pointee.setIndex)
    return b2Array_Get(set.pointee.jointSims, joint.pointee.localIndex)
}

/// nil if the world is locked, as C's NULL.
func b2GetJointSimCheckType(_ jointId: b2JointId, _ type: b2JointType) -> UnsafeMutablePointer<b2JointSim>? {
    let world = b2GetWorld(Int32(jointId.world0))
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return nil
    }

    let joint = b2GetJointFullId(world, jointId)
    B2_ASSERT(joint.pointee.type == type)
    let jointSim = b2GetJointSim(world, joint)
    B2_ASSERT(jointSim.pointee.type == type)
    return jointSim
}

private func b2DestroyContactsBetweenBodies(_ world: UnsafeMutablePointer<b2World>, _ bodyA: UnsafeMutablePointer<b2Body>, _ bodyB: UnsafeMutablePointer<b2Body>) {
    var contactKey: Int32
    let otherBodyId: Int32

    // use the smaller of the two contact lists
    if bodyA.pointee.contactCount < bodyB.pointee.contactCount {
        contactKey = bodyA.pointee.headContactKey
        otherBodyId = bodyB.pointee.id
    } else {
        contactKey = bodyB.pointee.headContactKey
        otherBodyId = bodyA.pointee.id
    }

    // destroy the contacts
    while contactKey != B2_NULL_INDEX {
        let contactId = contactKey >> 1
        let edgeIndex = contactKey & 1

        let contact = b2Array_Get(world.pointee.contacts, contactId)
        contactKey = contact.pointee.edges[edgeIndex].nextKey

        let otherEdgeIndex = edgeIndex ^ 1
        if contact.pointee.edges[otherEdgeIndex].bodyId == otherBodyId {
            // Careful, this removes the contact from the current doubly linked list
            b2DestroyContact(world, contact)
        }
    }

    b2ValidateSolverSets(world)
}

private func b2IsValidJointDef(_ def: b2JointDef) -> Bool {
    b2IsValidTransform(def.localFrameA) && b2IsValidTransform(def.localFrameB)
        && b2IsValidFloat(def.forceThreshold) && def.forceThreshold >= 0.0 && b2IsValidFloat(def.torqueThreshold)
        && def.torqueThreshold >= 0.0 && b2IsValidFloat(def.constraintHertz) && def.constraintHertz >= 0.0
        && b2IsValidFloat(def.constraintDampingRatio) && def.constraintDampingRatio >= 0.0
        && b2IsValidFloat(def.drawScale)
}

private struct b2JointPair {
    var joint: UnsafeMutablePointer<b2Joint>
    var jointSim: UnsafeMutablePointer<b2JointSim>
}

/// C's `memset( jointSim, 0, sizeof( b2JointSim ) )`.
@inline(__always)
private func b2ZeroJointSim(_ jointSim: UnsafeMutablePointer<b2JointSim>) {
    UnsafeMutableRawPointer(jointSim).initializeMemory(as: UInt8.self, repeating: 0, count: MemoryLayout<b2JointSim>.size)
}

private func b2CreateJoint(_ world: UnsafeMutablePointer<b2World>, _ def: b2JointDef, _ type: b2JointType) -> b2JointPair {
    B2_ASSERT(b2IsValidTransform(def.localFrameA))
    B2_ASSERT(b2IsValidTransform(def.localFrameB))
    B2_ASSERT(world.pointee.worldId == def.bodyIdA.world0)
    B2_ASSERT(world.pointee.worldId == def.bodyIdB.world0)
    B2_ASSERT(B2_ID_EQUALS(def.bodyIdA, def.bodyIdB) == false)

    let bodyA = b2GetBodyFullId(world, def.bodyIdA)
    let bodyB = b2GetBodyFullId(world, def.bodyIdB)

    // If the joint prevents collisions, then destroy all contacts between attached bodies.
    // Do this first so world arrays are not disturbed in the following code.
    if def.collideConnected == false {
        b2DestroyContactsBetweenBodies(world, bodyA, bodyB)
    }

    let bodyIdA = bodyA.pointee.id
    let bodyIdB = bodyB.pointee.id
    let maxSetIndex = b2MaxInt(bodyA.pointee.setIndex, bodyB.pointee.setIndex)

    // Create joint id and joint
    let jointId = b2AllocId(&world.pointee.jointIdPool)
    if jointId == world.pointee.joints.count {
        b2Array_Push(&world.pointee.joints, b2Joint())
    }

    let joint = b2Array_Get(world.pointee.joints, jointId)
    joint.pointee.jointId = jointId
    joint.pointee.userData = def.userData
    joint.pointee.generation &+= 1
    joint.pointee.setIndex = B2_NULL_INDEX
    joint.pointee.colorIndex = B2_NULL_INDEX
    joint.pointee.localIndex = B2_NULL_INDEX
    joint.pointee.islandId = B2_NULL_INDEX
    joint.pointee.islandIndex = B2_NULL_INDEX
    joint.pointee.drawScale = def.drawScale
    joint.pointee.type = type
    joint.pointee.collideConnected = def.collideConnected

    let edges = b2Address(of: &joint.pointee.edges).base

    // Doubly linked list on bodyA
    edges[0].bodyId = bodyIdA
    edges[0].prevKey = B2_NULL_INDEX
    edges[0].nextKey = bodyA.pointee.headJointKey

    let keyA = (jointId << 1) | 0
    if bodyA.pointee.headJointKey != B2_NULL_INDEX {
        let jointA = b2Array_Get(world.pointee.joints, bodyA.pointee.headJointKey >> 1)
        let edgeA = b2Address(of: &jointA.pointee.edges).base + (bodyA.pointee.headJointKey & 1)
        edgeA.pointee.prevKey = keyA
    }
    bodyA.pointee.headJointKey = keyA
    bodyA.pointee.jointCount += 1

    // Doubly linked list on bodyB
    edges[1].bodyId = bodyIdB
    edges[1].prevKey = B2_NULL_INDEX
    edges[1].nextKey = bodyB.pointee.headJointKey

    let keyB = (jointId << 1) | 1
    if bodyB.pointee.headJointKey != B2_NULL_INDEX {
        let jointB = b2Array_Get(world.pointee.joints, bodyB.pointee.headJointKey >> 1)
        let edgeB = b2Address(of: &jointB.pointee.edges).base + (bodyB.pointee.headJointKey & 1)
        edgeB.pointee.prevKey = keyB
    }
    bodyB.pointee.headJointKey = keyB
    bodyB.pointee.jointCount += 1

    var jointSim: UnsafeMutablePointer<b2JointSim>

    if bodyA.pointee.setIndex == b2_disabledSet || bodyB.pointee.setIndex == b2_disabledSet {
        // if either body is disabled, create in disabled set
        let set = b2Array_Get(world.pointee.solverSets, b2_disabledSet)
        joint.pointee.setIndex = b2_disabledSet
        joint.pointee.localIndex = set.pointee.jointSims.count

        jointSim = b2Array_Emplace(&set.pointee.jointSims)
        b2ZeroJointSim(jointSim)

        jointSim.pointee.jointId = jointId
        jointSim.pointee.bodyIdA = bodyIdA
        jointSim.pointee.bodyIdB = bodyIdB
    } else if bodyA.pointee.type != b2_dynamicBody && bodyB.pointee.type != b2_dynamicBody {
        // joint is not attached to a dynamic body
        let set = b2Array_Get(world.pointee.solverSets, b2_staticSet)
        joint.pointee.setIndex = b2_staticSet
        joint.pointee.localIndex = set.pointee.jointSims.count

        jointSim = b2Array_Emplace(&set.pointee.jointSims)
        b2ZeroJointSim(jointSim)

        jointSim.pointee.jointId = jointId
        jointSim.pointee.bodyIdA = bodyIdA
        jointSim.pointee.bodyIdB = bodyIdB
    } else if bodyA.pointee.setIndex == b2_awakeSet || bodyB.pointee.setIndex == b2_awakeSet {
        // if either body is sleeping, wake it
        if maxSetIndex >= b2_firstSleepingSet {
            b2WakeSolverSet(world, maxSetIndex)
        }

        joint.pointee.setIndex = b2_awakeSet

        jointSim = b2CreateJointInGraph(world, joint)
        jointSim.pointee.jointId = jointId
        jointSim.pointee.bodyIdA = bodyIdA
        jointSim.pointee.bodyIdB = bodyIdB
    } else {
        // joint connected between sleeping and/or static bodies
        B2_ASSERT(bodyA.pointee.setIndex >= b2_firstSleepingSet || bodyB.pointee.setIndex >= b2_firstSleepingSet)
        B2_ASSERT(bodyA.pointee.setIndex != b2_staticSet || bodyB.pointee.setIndex != b2_staticSet)

        // joint should go into the sleeping set (not static set)
        var setIndex = maxSetIndex

        let set = b2Array_Get(world.pointee.solverSets, setIndex)
        joint.pointee.setIndex = setIndex
        joint.pointee.localIndex = set.pointee.jointSims.count

        jointSim = b2Array_Emplace(&set.pointee.jointSims)
        b2ZeroJointSim(jointSim)

        // These must be set to accommodate the merge below
        jointSim.pointee.jointId = jointId
        jointSim.pointee.bodyIdA = bodyIdA
        jointSim.pointee.bodyIdB = bodyIdB

        if bodyA.pointee.setIndex != bodyB.pointee.setIndex && bodyA.pointee.setIndex >= b2_firstSleepingSet
            && bodyB.pointee.setIndex >= b2_firstSleepingSet
        {
            // merge sleeping sets
            b2MergeSolverSets(world, bodyA.pointee.setIndex, bodyB.pointee.setIndex)
            B2_ASSERT(bodyA.pointee.setIndex == bodyB.pointee.setIndex)

            // fix potentially invalid set index
            setIndex = bodyA.pointee.setIndex

            let mergedSet = b2Array_Get(world.pointee.solverSets, setIndex)

            // Careful! The joint sim pointer was orphaned by the set merge.
            jointSim = b2Array_Get(mergedSet.pointee.jointSims, joint.pointee.localIndex)
        }

        B2_ASSERT(joint.pointee.setIndex == setIndex)
    }

    jointSim.pointee.localFrameA = def.localFrameA
    jointSim.pointee.localFrameB = def.localFrameB
    jointSim.pointee.type = type
    jointSim.pointee.constraintHertz = def.constraintHertz
    jointSim.pointee.constraintDampingRatio = def.constraintDampingRatio
    jointSim.pointee.constraintSoftness = b2Softness(biasRate: 0.0, massScale: 1.0, impulseScale: 0.0)

    B2_ASSERT(b2IsValidFloat(def.forceThreshold) && def.forceThreshold >= 0.0)
    B2_ASSERT(b2IsValidFloat(def.torqueThreshold) && def.torqueThreshold >= 0.0)

    jointSim.pointee.forceThreshold = def.forceThreshold
    jointSim.pointee.torqueThreshold = def.torqueThreshold

    B2_ASSERT(jointSim.pointee.jointId == jointId)
    B2_ASSERT(jointSim.pointee.bodyIdA == bodyIdA)
    B2_ASSERT(jointSim.pointee.bodyIdB == bodyIdB)

    if joint.pointee.setIndex > b2_disabledSet {
        // Add edge to island graph
        b2LinkJoint(world, joint)
    }

    b2ValidateSolverSets(world)

    return b2JointPair(joint: joint, jointSim: jointSim)
}

/// Create a distance joint
/// @see b2DistanceJointDef for details
public func b2CreateDistanceJoint(_ worldId: b2WorldId, _ def: b2DistanceJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.length) && def.length > 0.0) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.hertz)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.dampingRatio)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.minLength)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxLength)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxMotorForce)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.motorSpeed)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.lowerSpringForce)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.upperSpringForce)) else { return b2JointId() }
    B2_ASSERT(def.lowerSpringForce <= def.upperSpringForce)

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_distanceJoint)

    let joint = pair.jointSim

    let distanceJoint = joint.distanceJoint
    let empty = b2DistanceJoint()
    distanceJoint.pointee = empty
    distanceJoint.pointee.length = b2MaxFloat(def.length, B2_LINEAR_SLOP)
    distanceJoint.pointee.hertz = def.hertz
    distanceJoint.pointee.dampingRatio = def.dampingRatio
    distanceJoint.pointee.minLength = b2MaxFloat(def.minLength, B2_LINEAR_SLOP)
    distanceJoint.pointee.maxLength = b2MaxFloat(def.minLength, def.maxLength)
    distanceJoint.pointee.maxMotorForce = def.maxMotorForce
    distanceJoint.pointee.motorSpeed = def.motorSpeed
    distanceJoint.pointee.enableSpring = def.enableSpring
    distanceJoint.pointee.lowerSpringForce = b2MinFloat(def.lowerSpringForce, def.upperSpringForce)
    distanceJoint.pointee.upperSpringForce = b2MaxFloat(def.lowerSpringForce, def.upperSpringForce)
    distanceJoint.pointee.enableLimit = def.enableLimit
    distanceJoint.pointee.enableMotor = def.enableMotor
    distanceJoint.pointee.impulse = 0.0
    distanceJoint.pointee.lowerImpulse = 0.0
    distanceJoint.pointee.upperImpulse = 0.0
    distanceJoint.pointee.motorImpulse = 0.0

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

/// Create a filter joint.
/// @see b2FilterJointDef for details
public func b2CreateFilterJoint(_ worldId: b2WorldId, _ def: b2FilterJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_filterJoint)

    let joint = pair.jointSim

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

/// Create a motor joint
/// @see b2MotorJointDef for details
public func b2CreateMotorJoint(_ worldId: b2WorldId, _ def: b2MotorJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidVec2(def.linearVelocity)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxVelocityForce)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.angularVelocity)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxVelocityTorque)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.linearHertz)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.linearDampingRatio)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxSpringForce)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.angularHertz)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.angularDampingRatio)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxSpringTorque)) else { return b2JointId() }

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_motorJoint)
    let joint = pair.jointSim

    let motorJoint = joint.motorJoint
    motorJoint.pointee = b2MotorJoint()
    motorJoint.pointee.linearVelocity = def.linearVelocity
    motorJoint.pointee.maxVelocityForce = def.maxVelocityForce
    motorJoint.pointee.angularVelocity = def.angularVelocity
    motorJoint.pointee.maxVelocityTorque = def.maxVelocityTorque
    motorJoint.pointee.linearHertz = def.linearHertz
    motorJoint.pointee.linearDampingRatio = def.linearDampingRatio
    motorJoint.pointee.maxSpringForce = def.maxSpringForce
    motorJoint.pointee.angularHertz = def.angularHertz
    motorJoint.pointee.angularDampingRatio = def.angularDampingRatio
    motorJoint.pointee.maxSpringTorque = def.maxSpringTorque

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

/// Create a mover joint
/// @see b2MoverJointDef for details
public func b2CreateMoverJoint(_ worldId: b2WorldId, _ def: b2MoverJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidVec2(def.linearVelocity)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidVec2(def.maxVelocityForce)) else { return b2JointId() }

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_moverJoint)
    let joint = pair.jointSim

    let moverJoint = joint.moverJoint
    moverJoint.pointee = b2MoverJoint()
    moverJoint.pointee.linearVelocity = def.linearVelocity
    moverJoint.pointee.maxVelocityForce = def.maxVelocityForce

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

/// Create a pogo joint
/// @see b2PogoJointDef for details
public func b2CreatePogoJoint(_ worldId: b2WorldId, _ def: b2PogoJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidVec2(def.normal)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.restLength) && def.restLength >= 0.0) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.hertz) && def.hertz >= 0.0) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.dampingRatio) && def.dampingRatio >= 0.0) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxTensionForce) && def.maxTensionForce >= 0.0) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxCompressionForce) && def.maxCompressionForce >= 0.0) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.impulse)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.velocity)) else { return b2JointId() }

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_pogoJoint)

    let joint = pair.jointSim

    let pogoJoint = joint.pogoJoint
    pogoJoint.pointee = b2PogoJoint()
    pogoJoint.pointee.restLength = def.restLength
    pogoJoint.pointee.hertz = def.hertz
    pogoJoint.pointee.dampingRatio = def.dampingRatio
    pogoJoint.pointee.maxTensionForce = def.maxTensionForce
    pogoJoint.pointee.maxCompressionForce = def.maxCompressionForce
    pogoJoint.pointee.normal = def.normal
    pogoJoint.pointee.impulse = def.impulse
    pogoJoint.pointee.velocity = def.velocity

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

/// Create a prismatic (slider) joint.
/// @see b2PrismaticJointDef for details
public func b2CreatePrismaticJoint(_ worldId: b2WorldId, _ def: b2PrismaticJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.hertz)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.dampingRatio)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.targetTranslation)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.lowerTranslation)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.upperTranslation)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxMotorForce)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.motorSpeed)) else { return b2JointId() }
    B2_ASSERT(def.lowerTranslation <= def.upperTranslation)

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_prismaticJoint)

    let joint = pair.jointSim

    let prismaticJoint = joint.prismaticJoint
    prismaticJoint.pointee = b2PrismaticJoint()
    prismaticJoint.pointee.hertz = def.hertz
    prismaticJoint.pointee.dampingRatio = def.dampingRatio
    prismaticJoint.pointee.targetTranslation = def.targetTranslation
    prismaticJoint.pointee.lowerTranslation = b2MinFloat(def.lowerTranslation, def.upperTranslation)
    prismaticJoint.pointee.upperTranslation = b2MaxFloat(def.lowerTranslation, def.upperTranslation)
    prismaticJoint.pointee.maxMotorForce = def.maxMotorForce
    prismaticJoint.pointee.motorSpeed = def.motorSpeed
    prismaticJoint.pointee.enableSpring = def.enableSpring
    prismaticJoint.pointee.enableLimit = def.enableLimit
    prismaticJoint.pointee.enableMotor = def.enableMotor

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

/// Create a revolute joint
/// @see b2RevoluteJointDef for details
public func b2CreateRevoluteJoint(_ worldId: b2WorldId, _ def: b2RevoluteJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.targetAngle)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.hertz)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.dampingRatio)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.lowerAngle)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.upperAngle)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxMotorTorque)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.motorSpeed)) else { return b2JointId() }
    B2_ASSERT(def.lowerAngle <= def.upperAngle)

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_revoluteJoint)

    let joint = pair.jointSim

    let revoluteJoint = joint.revoluteJoint
    let empty = b2RevoluteJoint()
    revoluteJoint.pointee = empty

    revoluteJoint.pointee.targetAngle = b2ClampFloat(def.targetAngle, -B2_PI, B2_PI)
    revoluteJoint.pointee.hertz = def.hertz
    revoluteJoint.pointee.dampingRatio = def.dampingRatio

    let lowerAngle = b2MinFloat(def.lowerAngle, def.upperAngle)
    let upperAngle = b2MaxFloat(def.lowerAngle, def.upperAngle)
    revoluteJoint.pointee.lowerAngle = b2ClampFloat(lowerAngle, -0.99 * B2_PI, 0.99 * B2_PI)
    revoluteJoint.pointee.upperAngle = b2ClampFloat(upperAngle, -0.99 * B2_PI, 0.99 * B2_PI)

    revoluteJoint.pointee.maxMotorTorque = def.maxMotorTorque
    revoluteJoint.pointee.motorSpeed = def.motorSpeed
    revoluteJoint.pointee.enableSpring = def.enableSpring
    revoluteJoint.pointee.enableLimit = def.enableLimit
    revoluteJoint.pointee.enableMotor = def.enableMotor

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

/// Create a weld joint
/// @see b2WeldJointDef for details
public func b2CreateWeldJoint(_ worldId: b2WorldId, _ def: b2WeldJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.linearHertz)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.angularHertz)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.linearDampingRatio)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.angularDampingRatio)) else { return b2JointId() }

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_weldJoint)

    let joint = pair.jointSim

    let weldJoint = joint.weldJoint
    let empty = b2WeldJoint()
    weldJoint.pointee = empty
    weldJoint.pointee.linearHertz = def.linearHertz
    weldJoint.pointee.linearDampingRatio = def.linearDampingRatio
    weldJoint.pointee.angularHertz = def.angularHertz
    weldJoint.pointee.angularDampingRatio = def.angularDampingRatio
    weldJoint.pointee.linearImpulse = b2Vec2_zero
    weldJoint.pointee.angularImpulse = 0.0

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

/// Create a wheel joint
/// @see b2WheelJointDef for details
public func b2CreateWheelJoint(_ worldId: b2WorldId, _ def: b2WheelJointDef) -> b2JointId {
    B2_CHECK_DEF(def.internalValue)
    guard B2_CHECK_INPUT(b2IsValidJointDef(def.base)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.hertz)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.dampingRatio)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.lowerTranslation)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.upperTranslation)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.maxMotorTorque)) else { return b2JointId() }
    guard B2_CHECK_INPUT(b2IsValidFloat(def.motorSpeed)) else { return b2JointId() }
    B2_ASSERT(def.lowerTranslation <= def.upperTranslation)

    let world = b2GetWorldFromId(worldId)

    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return b2JointId()
    }

    let pair = b2CreateJoint(world, def.base, b2_wheelJoint)

    let joint = pair.jointSim

    let wheelJoint = joint.wheelJoint
    wheelJoint.pointee = b2WheelJoint()
    wheelJoint.pointee.perpMass = 0.0
    wheelJoint.pointee.axialMass = 0.0
    wheelJoint.pointee.motorImpulse = 0.0
    wheelJoint.pointee.lowerImpulse = 0.0
    wheelJoint.pointee.upperImpulse = 0.0
    wheelJoint.pointee.lowerTranslation = b2MinFloat(def.lowerTranslation, def.upperTranslation)
    wheelJoint.pointee.upperTranslation = b2MaxFloat(def.lowerTranslation, def.upperTranslation)
    wheelJoint.pointee.maxMotorTorque = def.maxMotorTorque
    wheelJoint.pointee.motorSpeed = def.motorSpeed
    wheelJoint.pointee.hertz = def.hertz
    wheelJoint.pointee.dampingRatio = def.dampingRatio
    wheelJoint.pointee.enableSpring = def.enableSpring
    wheelJoint.pointee.enableLimit = def.enableLimit
    wheelJoint.pointee.enableMotor = def.enableMotor

    let jointId = b2JointId(index1: joint.pointee.jointId + 1, world0: world.pointee.worldId, generation: pair.joint.pointee.generation)

    return jointId
}

func b2DestroyJointInternal(_ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>) {
    let jointId = joint.pointee.jointId

    let edgeA = b2Address(of: &joint.pointee.edges).base + 0
    let edgeB = b2Address(of: &joint.pointee.edges).base + 1

    let idA = edgeA.pointee.bodyId
    let idB = edgeB.pointee.bodyId
    let bodyA = b2Array_Get(world.pointee.bodies, idA)
    let bodyB = b2Array_Get(world.pointee.bodies, idB)

    // Remove from body A
    if edgeA.pointee.prevKey != B2_NULL_INDEX {
        let prevJoint = b2Array_Get(world.pointee.joints, edgeA.pointee.prevKey >> 1)
        let prevEdge = b2Address(of: &prevJoint.pointee.edges).base + (edgeA.pointee.prevKey & 1)
        prevEdge.pointee.nextKey = edgeA.pointee.nextKey
    }

    if edgeA.pointee.nextKey != B2_NULL_INDEX {
        let nextJoint = b2Array_Get(world.pointee.joints, edgeA.pointee.nextKey >> 1)
        let nextEdge = b2Address(of: &nextJoint.pointee.edges).base + (edgeA.pointee.nextKey & 1)
        nextEdge.pointee.prevKey = edgeA.pointee.prevKey
    }

    let edgeKeyA = (jointId << 1) | 0
    if bodyA.pointee.headJointKey == edgeKeyA {
        bodyA.pointee.headJointKey = edgeA.pointee.nextKey
    }

    bodyA.pointee.jointCount -= 1

    // Remove from body B
    if edgeB.pointee.prevKey != B2_NULL_INDEX {
        let prevJoint = b2Array_Get(world.pointee.joints, edgeB.pointee.prevKey >> 1)
        let prevEdge = b2Address(of: &prevJoint.pointee.edges).base + (edgeB.pointee.prevKey & 1)
        prevEdge.pointee.nextKey = edgeB.pointee.nextKey
    }

    if edgeB.pointee.nextKey != B2_NULL_INDEX {
        let nextJoint = b2Array_Get(world.pointee.joints, edgeB.pointee.nextKey >> 1)
        let nextEdge = b2Address(of: &nextJoint.pointee.edges).base + (edgeB.pointee.nextKey & 1)
        nextEdge.pointee.prevKey = edgeB.pointee.prevKey
    }

    let edgeKeyB = (jointId << 1) | 1
    if bodyB.pointee.headJointKey == edgeKeyB {
        bodyB.pointee.headJointKey = edgeB.pointee.nextKey
    }

    bodyB.pointee.jointCount -= 1

    if joint.pointee.islandId != B2_NULL_INDEX {
        B2_ASSERT(joint.pointee.setIndex > b2_disabledSet)
        b2UnlinkJoint(world, joint)
    } else {
        B2_ASSERT(joint.pointee.setIndex <= b2_disabledSet)
    }

    // Remove joint from solver set that owns it
    let setIndex = joint.pointee.setIndex
    let localIndex = joint.pointee.localIndex

    if setIndex == b2_awakeSet {
        b2RemoveJointFromGraph(world, joint.pointee.edges[0].bodyId, joint.pointee.edges[1].bodyId, joint.pointee.colorIndex, localIndex)
    } else {
        let set = b2Array_Get(world.pointee.solverSets, setIndex)
        let movedIndex = b2Array_RemoveSwap(&set.pointee.jointSims, localIndex)
        if movedIndex != B2_NULL_INDEX {
            // Fix moved joint
            let movedJointSim = set.pointee.jointSims.data! + localIndex
            let movedId = movedJointSim.pointee.jointId
            let movedJoint = b2Array_Get(world.pointee.joints, movedId)
            B2_ASSERT(movedJoint.pointee.localIndex == movedIndex)
            movedJoint.pointee.localIndex = localIndex
        }
    }

    // Free joint and id (preserve joint generation)
    joint.pointee.setIndex = B2_NULL_INDEX
    joint.pointee.localIndex = B2_NULL_INDEX
    joint.pointee.colorIndex = B2_NULL_INDEX
    joint.pointee.jointId = B2_NULL_INDEX
    b2FreeId(&world.pointee.jointIdPool, jointId)

    b2WakeBody(world, bodyA)
    b2WakeBody(world, bodyB)

    b2ValidateSolverSets(world)
}

/// Destroy a joint. Optionally wake attached bodies.
public func b2DestroyJoint(_ jointId: b2JointId) {
    let world = b2GetWorld(Int32(jointId.world0))
    B2_ASSERT(world.pointee.locked == false)

    if world.pointee.locked {
        return
    }

    let joint = b2GetJointFullId(world, jointId)

    b2DestroyJointInternal(world, joint)
}

/// Get the joint type
public func b2Joint_GetType(_ jointId: b2JointId) -> b2JointType {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    return joint.pointee.type
}

/// Get body A id on a joint
public func b2Joint_GetBodyA(_ jointId: b2JointId) -> b2BodyId {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    return b2MakeBodyId(world, joint.pointee.edges[0].bodyId)
}

/// Get body B id on a joint
public func b2Joint_GetBodyB(_ jointId: b2JointId) -> b2BodyId {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    return b2MakeBodyId(world, joint.pointee.edges[1].bodyId)
}

/// Get the world that owns this joint
public func b2Joint_GetWorld(_ jointId: b2JointId) -> b2WorldId {
    let world = b2GetWorld(Int32(jointId.world0))
    return b2WorldId(index1: jointId.world0 + 1, generation: world.pointee.generation)
}

/// Set the local frame on bodyA
public func b2Joint_SetLocalFrameA(_ jointId: b2JointId, _ localFrame: b2Transform) {
    guard B2_CHECK_INPUT(b2IsValidTransform(localFrame)) else { return }

    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let jointSim = b2GetJointSim(world, joint)
    jointSim.pointee.localFrameA = localFrame
}

/// Get the local frame on bodyA
public func b2Joint_GetLocalFrameA(_ jointId: b2JointId) -> b2Transform {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let jointSim = b2GetJointSim(world, joint)
    return jointSim.pointee.localFrameA
}

/// Set the local frame on bodyB
public func b2Joint_SetLocalFrameB(_ jointId: b2JointId, _ localFrame: b2Transform) {
    guard B2_CHECK_INPUT(b2IsValidTransform(localFrame)) else { return }

    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let jointSim = b2GetJointSim(world, joint)
    jointSim.pointee.localFrameB = localFrame
}

/// Get the local frame on bodyB
public func b2Joint_GetLocalFrameB(_ jointId: b2JointId) -> b2Transform {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let jointSim = b2GetJointSim(world, joint)
    return jointSim.pointee.localFrameB
}

/// Toggle collision between connected bodies
public func b2Joint_SetCollideConnected(_ jointId: b2JointId, _ shouldCollide: Bool) {
    guard let world = b2GetWorldLocked(Int32(jointId.world0)) else {
        return
    }

    let joint = b2GetJointFullId(world, jointId)
    if joint.pointee.collideConnected == shouldCollide {
        return
    }

    joint.pointee.collideConnected = shouldCollide

    let bodyA = b2Array_Get(world.pointee.bodies, joint.pointee.edges[0].bodyId)
    let bodyB = b2Array_Get(world.pointee.bodies, joint.pointee.edges[1].bodyId)

    if shouldCollide {
        let typeA = bodyA.pointee.type
        let typeB = bodyB.pointee.type

        var shapeId = B2_NULL_INDEX
        if typeA == b2_dynamicBody && typeB == b2_dynamicBody {
            shapeId = bodyA.pointee.shapeCount < bodyB.pointee.shapeCount ? bodyA.pointee.headShapeId : bodyB.pointee.headShapeId
        } else if typeA == b2_dynamicBody {
            shapeId = bodyA.pointee.headShapeId
        } else if typeB == b2_dynamicBody {
            shapeId = bodyB.pointee.headShapeId
        }

        while shapeId != B2_NULL_INDEX {
            let shape = b2Array_Get(world.pointee.shapes, shapeId)

            if shape.pointee.proxyKey != B2_NULL_INDEX {
                b2BroadPhase_MarkProxyMovedSerial(&world.pointee.broadPhase, shape.pointee.proxyKey)
            }

            shapeId = shape.pointee.nextShapeId
        }
    } else {
        b2DestroyContactsBetweenBodies(world, bodyA, bodyB)
    }
}

/// Is collision allowed between connected bodies?
public func b2Joint_GetCollideConnected(_ jointId: b2JointId) -> Bool {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    return joint.pointee.collideConnected
}

/// Set the user data on a joint
public func b2Joint_SetUserData(_ jointId: b2JointId, _ userData: UnsafeMutableRawPointer?) {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    joint.pointee.userData = userData
}

/// Get the user data on a joint
public func b2Joint_GetUserData(_ jointId: b2JointId) -> UnsafeMutableRawPointer? {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    return joint.pointee.userData
}

/// Wake the bodies connect to this joint
public func b2Joint_WakeBodies(_ jointId: b2JointId) {
    guard let world = b2GetWorldLocked(Int32(jointId.world0)) else {
        return
    }

    let joint = b2GetJointFullId(world, jointId)
    let bodyA = b2Array_Get(world.pointee.bodies, joint.pointee.edges[0].bodyId)
    let bodyB = b2Array_Get(world.pointee.bodies, joint.pointee.edges[1].bodyId)

    b2WakeBody(world, bodyA)
    b2WakeBody(world, bodyB)
}

/// Called by `b2SolveJointsTask`, which phase 4 owns. `force` and `torque`
/// are C's out pointers.
func b2GetJointReaction(_ sim: UnsafeMutablePointer<b2JointSim>, _ invTimeStep: Float, _ force: inout Float, _ torque: inout Float) {
    var linearImpulse: Float = 0.0
    var angularImpulse: Float = 0.0

    switch sim.pointee.type {
    case b2_distanceJoint:
        let joint = sim.distanceJoint
        linearImpulse = b2AbsFloat(joint.pointee.impulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse + joint.pointee.motorImpulse)

    case b2_motorJoint:
        let joint = sim.motorJoint
        linearImpulse = b2Length(b2Add(joint.pointee.linearVelocityImpulse, joint.pointee.linearSpringImpulse))
        angularImpulse = b2AbsFloat(joint.pointee.angularVelocityImpulse + joint.pointee.angularSpringImpulse)

    case b2_moverJoint:
        let joint = sim.moverJoint
        linearImpulse = b2Length(joint.pointee.linearVelocityImpulse)

    case b2_pogoJoint:
        let joint = sim.pogoJoint
        linearImpulse = b2AbsFloat(joint.pointee.impulse)

    case b2_prismaticJoint:
        let joint = sim.prismaticJoint
        let perpImpulse = joint.pointee.impulse.x
        let axialImpulse = joint.pointee.motorImpulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse
        linearImpulse = (perpImpulse * perpImpulse + axialImpulse * axialImpulse).squareRoot()
        angularImpulse = b2AbsFloat(joint.pointee.impulse.y)

    case b2_revoluteJoint:
        let joint = sim.revoluteJoint

        linearImpulse = b2Length(joint.pointee.linearImpulse)
        angularImpulse = b2AbsFloat(joint.pointee.motorImpulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse)

    case b2_weldJoint:
        let joint = sim.weldJoint
        linearImpulse = b2Length(joint.pointee.linearImpulse)
        angularImpulse = b2AbsFloat(joint.pointee.angularImpulse)

    case b2_wheelJoint:
        let joint = sim.wheelJoint
        let perpImpulse = joint.pointee.perpImpulse
        let axialImpulse = joint.pointee.springImpulse + joint.pointee.lowerImpulse - joint.pointee.upperImpulse
        linearImpulse = (perpImpulse * perpImpulse + axialImpulse * axialImpulse).squareRoot()
        angularImpulse = b2AbsFloat(joint.pointee.motorImpulse)

    default:
        break
    }

    force = linearImpulse * invTimeStep
    torque = angularImpulse * invTimeStep
}

/// Get the current linear separation error for this joint. Does not consider admissible movement. Usually in meters.
public func b2Joint_GetLinearSeparation(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let base = b2GetJointSim(world, joint)

    // Relative to body A so the difference stays in float precision far from the origin
    let wxfA = b2GetBodyTransform(world, joint.pointee.edges[0].bodyId)
    let xfA = b2ToRelativeTransform(wxfA, wxfA.p)
    let xfB = b2ToRelativeTransform(b2GetBodyTransform(world, joint.pointee.edges[1].bodyId), wxfA.p)

    let pA = b2TransformPoint(xfA, base.pointee.localFrameA.p)
    let pB = b2TransformPoint(xfB, base.pointee.localFrameB.p)
    let dp = b2Sub(pB, pA)

    switch joint.pointee.type {
    case b2_distanceJoint:
        let distanceJoint = base.distanceJoint
        let length = b2Length(dp)
        if distanceJoint.pointee.enableSpring {
            if distanceJoint.pointee.enableLimit {
                if length < distanceJoint.pointee.minLength {
                    return distanceJoint.pointee.minLength - length
                }

                if length > distanceJoint.pointee.maxLength {
                    return length - distanceJoint.pointee.maxLength
                }

                return 0.0
            }

            return 0.0
        }

        return b2AbsFloat(length - distanceJoint.pointee.length)

    case b2_motorJoint:
        return 0.0

    case b2_filterJoint:
        return 0.0

    case b2_prismaticJoint:
        let prismaticJoint = base.prismaticJoint
        let axisA = b2RotateVector(xfA.q, b2Vec2(x: 1.0, y: 0.0))
        let perpA = b2LeftPerp(axisA)
        let perpendicularSeparation = b2AbsFloat(b2Dot(perpA, dp))
        var limitSeparation: Float = 0.0

        if prismaticJoint.pointee.enableLimit {
            let translation = b2Dot(axisA, dp)
            if translation < prismaticJoint.pointee.lowerTranslation {
                limitSeparation = prismaticJoint.pointee.lowerTranslation - translation
            }

            if prismaticJoint.pointee.upperTranslation < translation {
                limitSeparation = translation - prismaticJoint.pointee.upperTranslation
            }
        }

        return (perpendicularSeparation * perpendicularSeparation + limitSeparation * limitSeparation).squareRoot()

    case b2_revoluteJoint:
        return b2Length(dp)

    case b2_weldJoint:
        let weldJoint = base.weldJoint
        if weldJoint.pointee.linearHertz == 0.0 {
            return b2Length(dp)
        }

        return 0.0

    case b2_wheelJoint:
        let wheelJoint = base.wheelJoint
        let axisA = b2RotateVector(xfA.q, b2Vec2(x: 1.0, y: 0.0))
        let perpA = b2LeftPerp(axisA)
        let perpendicularSeparation = b2AbsFloat(b2Dot(perpA, dp))
        var limitSeparation: Float = 0.0

        if wheelJoint.pointee.enableLimit {
            let translation = b2Dot(axisA, dp)
            if translation < wheelJoint.pointee.lowerTranslation {
                limitSeparation = wheelJoint.pointee.lowerTranslation - translation
            }

            if wheelJoint.pointee.upperTranslation < translation {
                limitSeparation = translation - wheelJoint.pointee.upperTranslation
            }
        }

        return (perpendicularSeparation * perpendicularSeparation + limitSeparation * limitSeparation).squareRoot()

    default:
        B2_ASSERT(false)
        return 0.0
    }
}

/// Get the current angular separation error for this joint. Does not consider admissible movement. Usually in meters.
public func b2Joint_GetAngularSeparation(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let base = b2GetJointSim(world, joint)

    let qA = b2GetBodyTransform(world, joint.pointee.edges[0].bodyId).q
    let qB = b2GetBodyTransform(world, joint.pointee.edges[1].bodyId).q
    let relativeAngle = b2RelativeAngle(qA, qB)

    switch joint.pointee.type {
    case b2_distanceJoint:
        return 0.0

    case b2_motorJoint:
        return 0.0

    case b2_filterJoint:
        return 0.0

    case b2_prismaticJoint:
        return relativeAngle

    case b2_revoluteJoint:
        let revoluteJoint = base.revoluteJoint
        if revoluteJoint.pointee.enableLimit {
            let angle = relativeAngle
            if angle < revoluteJoint.pointee.lowerAngle {
                return revoluteJoint.pointee.lowerAngle - angle
            }

            if revoluteJoint.pointee.upperAngle < angle {
                return angle - revoluteJoint.pointee.upperAngle
            }
        }

        return 0.0

    case b2_weldJoint:
        let weldJoint = base.weldJoint
        if weldJoint.pointee.angularHertz == 0.0 {
            return relativeAngle
        }

        return 0.0

    case b2_wheelJoint:
        return 0.0

    default:
        B2_ASSERT(false)
        return 0.0
    }
}

/// Set the joint constraint tuning. Advanced feature.
public func b2Joint_SetConstraintTuning(_ jointId: b2JointId, _ hertz: Float, _ dampingRatio: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(hertz) && hertz >= 0.0) else { return }
    guard B2_CHECK_INPUT(b2IsValidFloat(dampingRatio) && dampingRatio >= 0.0) else { return }

    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let base = b2GetJointSim(world, joint)
    base.pointee.constraintHertz = hertz
    base.pointee.constraintDampingRatio = dampingRatio
}

/// Get the joint constraint tuning. Advanced feature. `hertz` and
/// `dampingRatio` are C's out pointers.
public func b2Joint_GetConstraintTuning(_ jointId: b2JointId, _ hertz: inout Float, _ dampingRatio: inout Float) {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let base = b2GetJointSim(world, joint)
    hertz = base.pointee.constraintHertz
    dampingRatio = base.pointee.constraintDampingRatio
}

/// Set the force threshold for joint events (Newtons)
public func b2Joint_SetForceThreshold(_ jointId: b2JointId, _ threshold: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(threshold) && threshold >= 0.0) else { return }

    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let base = b2GetJointSim(world, joint)
    base.pointee.forceThreshold = threshold
}

/// Get the force threshold for joint events (Newtons)
public func b2Joint_GetForceThreshold(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let base = b2GetJointSim(world, joint)
    return base.pointee.forceThreshold
}

/// Set the torque threshold for joint events (N-m)
public func b2Joint_SetTorqueThreshold(_ jointId: b2JointId, _ threshold: Float) {
    guard B2_CHECK_INPUT(b2IsValidFloat(threshold) && threshold >= 0.0) else { return }

    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let base = b2GetJointSim(world, joint)
    base.pointee.torqueThreshold = threshold
}

/// Get the torque threshold for joint events (N-m)
public func b2Joint_GetTorqueThreshold(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    let base = b2GetJointSim(world, joint)
    return base.pointee.torqueThreshold
}
