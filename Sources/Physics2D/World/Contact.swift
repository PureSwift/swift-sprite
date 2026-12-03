//
//  Contact.swift
//  Physics2D
//
//  Box2D's contact.c. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  C's registry of manifold functions, `b2_contactRegistry[5][5]`, is a
//  `switch` on the two shape types that returns the same `{ fcn, primary }`
//  entry, NULLs included. The function pointer is a tag, `b2ManifoldFcn`,
//  that `b2CallManifoldFcn` switches on: Swift can't yet store a reference
//  to a thin function, so a switch is what stays Embedded-safe, and it has
//  no global state.
//

// Contacts and determinism
// A deterministic simulation requires contacts to exist in the same order in b2Island no matter the thread count.
// The order must reproduce from run to run. This is necessary because the Gauss-Seidel constraint solver is order dependent.
//
// Creation:
// - Contacts are created using results from b2UpdateBroadPhasePairs
// - These results are ordered according to the order of the broad-phase move array
// - The move array is ordered according to the shape creation order using a bitset.
// - The island/shape/body order is determined by creation order
// - Logically contacts are only created for awake bodies, so they are immediately added to the awake contact array (serially)
//
// Island linking:
// - The awake contact array is built from the body-contact graph for all awake bodies in awake islands.
// - Awake contacts are solved in parallel and they generate contact state changes.
// - These state changes may link islands together using union find.
// - The state changes are ordered using a bit array that encompasses all contacts
// - As long as contacts are created in deterministic order, island link order is deterministic.
// - This keeps the order of contacts in islands deterministic

// Manifold functions should compute important results in local space to improve precision. However, this
// interface function takes two world transforms instead of a relative transform for these reasons:
//
// First:
// The anchors need to be computed relative to the shape origin in world space. This is necessary so the
// solver does not need to access static body transforms. Not even in constraint preparation. This approach
// has world space vectors yet retains precision.
//
// Second:
// b2ManifoldPoint::point is very useful for debugging and it is in world space.
//
// Third:
// The user may call the manifold functions directly and they should be easy to use and have easy to use
// results.

private func b2GetContactFullId(_ world: UnsafeMutablePointer<b2World>, _ contactId: b2ContactId) -> UnsafeMutablePointer<b2Contact> {
    let id = contactId.index1 - 1
    let contact = b2Array_Get(world.pointee.contacts, id)
    B2_ASSERT(contact.pointee.contactId == id && contact.pointee.generation == contactId.generation)
    return contact
}

public func b2Contact_GetData(_ contactId: b2ContactId) -> b2ContactData {
    let world = b2GetWorld(Int32(contactId.world0))
    let contact = b2GetContactFullId(world, contactId)
    let contactSim = b2GetContactSim(world, contact)
    let shapeA = b2Array_Get(world.pointee.shapes, contact.pointee.shapeIdA)
    let shapeB = b2Array_Get(world.pointee.shapes, contact.pointee.shapeIdB)

    let data = b2ContactData(
        contactId: contactId,
        shapeIdA: b2ShapeId(
            index1: shapeA.pointee.id + 1,
            world0: UInt16(contactId.world0),
            generation: shapeA.pointee.generation
        ),
        shapeIdB: b2ShapeId(
            index1: shapeB.pointee.id + 1,
            world0: UInt16(contactId.world0),
            generation: shapeB.pointee.generation
        ),
        manifold: contactSim.pointee.manifold
    )

    return data
}

/// C's `b2ManifoldFcn*`: which of the twelve manifold functions below. A
/// thin Swift function reference isn't available (nor Embedded-safe as a
/// stored value), so the registry stores this tag and `b2CallManifoldFcn`
/// switches on it to call the function.
struct b2ManifoldFcn: RawRepresentable, Equatable {
    var rawValue: Int32

    @inline(__always)
    init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    static let b2CircleManifold = b2ManifoldFcn(rawValue: 1)
    static let b2CapsuleAndCircleManifold = b2ManifoldFcn(rawValue: 2)
    static let b2CapsuleManifold = b2ManifoldFcn(rawValue: 3)
    static let b2PolygonAndCircleManifold = b2ManifoldFcn(rawValue: 4)
    static let b2PolygonAndCapsuleManifold = b2ManifoldFcn(rawValue: 5)
    static let b2PolygonManifold = b2ManifoldFcn(rawValue: 6)
    static let b2SegmentAndCircleManifold = b2ManifoldFcn(rawValue: 7)
    static let b2SegmentAndCapsuleManifold = b2ManifoldFcn(rawValue: 8)
    static let b2SegmentAndPolygonManifold = b2ManifoldFcn(rawValue: 9)
    static let b2ChainSegmentAndCircleManifold = b2ManifoldFcn(rawValue: 10)
    static let b2ChainSegmentAndCapsuleManifold = b2ManifoldFcn(rawValue: 11)
    static let b2ChainSegmentAndPolygonManifold = b2ManifoldFcn(rawValue: 12)
}

struct b2ContactRegister {
    var fcn: b2ManifoldFcn?
    var primary: Bool
}

private func b2CircleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideCircles(shapeA.pointee.circle, shapeB.pointee.circle, xf)
}

private func b2CapsuleAndCircleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideCapsuleAndCircle(shapeA.pointee.capsule, shapeB.pointee.circle, xf)
}

private func b2CapsuleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideCapsules(shapeA.pointee.capsule, shapeB.pointee.capsule, xf)
}

private func b2PolygonAndCircleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollidePolygonAndCircle(shapeA.pointee.polygon, shapeB.pointee.circle, xf)
}

private func b2PolygonAndCapsuleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollidePolygonAndCapsule(shapeA.pointee.polygon, shapeB.pointee.capsule, xf)
}

private func b2PolygonManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollidePolygons(shapeA.pointee.polygon, shapeB.pointee.polygon, xf)
}

private func b2SegmentAndCircleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideSegmentAndCircle(shapeA.pointee.segment, shapeB.pointee.circle, xf)
}

private func b2SegmentAndCapsuleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideSegmentAndCapsule(shapeA.pointee.segment, shapeB.pointee.capsule, xf)
}

private func b2SegmentAndPolygonManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideSegmentAndPolygon(shapeA.pointee.segment, shapeB.pointee.polygon, xf)
}

private func b2ChainSegmentAndCircleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideChainSegmentAndCircle(shapeA.pointee.chainSegment, shapeB.pointee.circle, xf)
}

private func b2ChainSegmentAndCapsuleManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideChainSegmentAndCapsule(shapeA.pointee.chainSegment, shapeB.pointee.capsule, xf, &cache.pointee)
}

private func b2ChainSegmentAndPolygonManifold(
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    b2CollideChainSegmentAndPolygon(shapeA.pointee.chainSegment, shapeB.pointee.polygon, xf, &cache.pointee)
}

/// C's `b2_contactRegistry[typeA][typeB]`: every entry of the table, NULLs
/// included (a missing entry is `{ NULL, false }`).
private func b2_contactRegistry(_ typeA: b2ShapeType, _ typeB: b2ShapeType) -> b2ContactRegister {
    switch typeA {
    case b2_circleShape:
        switch typeB {
        case b2_circleShape: return b2ContactRegister(fcn: .b2CircleManifold, primary: true)
        case b2_capsuleShape: return b2ContactRegister(fcn: .b2CapsuleAndCircleManifold, primary: false)
        case b2_segmentShape: return b2ContactRegister(fcn: .b2SegmentAndCircleManifold, primary: false)
        case b2_polygonShape: return b2ContactRegister(fcn: .b2PolygonAndCircleManifold, primary: false)
        case b2_chainSegmentShape: return b2ContactRegister(fcn: .b2ChainSegmentAndCircleManifold, primary: false)
        default: return b2ContactRegister(fcn: nil, primary: false)
        }
    case b2_capsuleShape:
        switch typeB {
        case b2_circleShape: return b2ContactRegister(fcn: .b2CapsuleAndCircleManifold, primary: true)
        case b2_capsuleShape: return b2ContactRegister(fcn: .b2CapsuleManifold, primary: true)
        case b2_segmentShape: return b2ContactRegister(fcn: .b2SegmentAndCapsuleManifold, primary: false)
        case b2_polygonShape: return b2ContactRegister(fcn: .b2PolygonAndCapsuleManifold, primary: false)
        case b2_chainSegmentShape: return b2ContactRegister(fcn: .b2ChainSegmentAndCapsuleManifold, primary: false)
        default: return b2ContactRegister(fcn: nil, primary: false)
        }
    case b2_segmentShape:
        switch typeB {
        case b2_circleShape: return b2ContactRegister(fcn: .b2SegmentAndCircleManifold, primary: true)
        case b2_capsuleShape: return b2ContactRegister(fcn: .b2SegmentAndCapsuleManifold, primary: true)
        case b2_polygonShape: return b2ContactRegister(fcn: .b2SegmentAndPolygonManifold, primary: true)
        // b2_segmentShape and b2_chainSegmentShape: NULL
        default: return b2ContactRegister(fcn: nil, primary: false)
        }
    case b2_polygonShape:
        switch typeB {
        case b2_circleShape: return b2ContactRegister(fcn: .b2PolygonAndCircleManifold, primary: true)
        case b2_capsuleShape: return b2ContactRegister(fcn: .b2PolygonAndCapsuleManifold, primary: true)
        case b2_segmentShape: return b2ContactRegister(fcn: .b2SegmentAndPolygonManifold, primary: false)
        case b2_polygonShape: return b2ContactRegister(fcn: .b2PolygonManifold, primary: true)
        case b2_chainSegmentShape: return b2ContactRegister(fcn: .b2ChainSegmentAndPolygonManifold, primary: false)
        default: return b2ContactRegister(fcn: nil, primary: false)
        }
    case b2_chainSegmentShape:
        switch typeB {
        case b2_circleShape: return b2ContactRegister(fcn: .b2ChainSegmentAndCircleManifold, primary: true)
        case b2_capsuleShape: return b2ContactRegister(fcn: .b2ChainSegmentAndCapsuleManifold, primary: true)
        case b2_polygonShape: return b2ContactRegister(fcn: .b2ChainSegmentAndPolygonManifold, primary: true)
        // b2_segmentShape and b2_chainSegmentShape: NULL
        default: return b2ContactRegister(fcn: nil, primary: false)
        }
    default:
        return b2ContactRegister(fcn: nil, primary: false)
    }
}

/// C's call through the registry's function pointer, `fcn( shapeA, shapeB, xf, cache )`.
private func b2CallManifoldFcn(
    _ fcn: b2ManifoldFcn, _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>, _ xf: b2Transform,
    _ cache: UnsafeMutablePointer<b2SimplexCache>
) -> b2LocalManifold {
    switch fcn {
    case .b2CircleManifold: return b2CircleManifold(shapeA, shapeB, xf, cache)
    case .b2CapsuleAndCircleManifold: return b2CapsuleAndCircleManifold(shapeA, shapeB, xf, cache)
    case .b2CapsuleManifold: return b2CapsuleManifold(shapeA, shapeB, xf, cache)
    case .b2PolygonAndCircleManifold: return b2PolygonAndCircleManifold(shapeA, shapeB, xf, cache)
    case .b2PolygonAndCapsuleManifold: return b2PolygonAndCapsuleManifold(shapeA, shapeB, xf, cache)
    case .b2PolygonManifold: return b2PolygonManifold(shapeA, shapeB, xf, cache)
    case .b2SegmentAndCircleManifold: return b2SegmentAndCircleManifold(shapeA, shapeB, xf, cache)
    case .b2SegmentAndCapsuleManifold: return b2SegmentAndCapsuleManifold(shapeA, shapeB, xf, cache)
    case .b2SegmentAndPolygonManifold: return b2SegmentAndPolygonManifold(shapeA, shapeB, xf, cache)
    case .b2ChainSegmentAndCircleManifold: return b2ChainSegmentAndCircleManifold(shapeA, shapeB, xf, cache)
    case .b2ChainSegmentAndCapsuleManifold: return b2ChainSegmentAndCapsuleManifold(shapeA, shapeB, xf, cache)
    case .b2ChainSegmentAndPolygonManifold: return b2ChainSegmentAndPolygonManifold(shapeA, shapeB, xf, cache)
    default:
        B2_ASSERT(false)
        return b2LocalManifold()
    }
}

func b2CanCollide(_ typeA: b2ShapeType, _ typeB: b2ShapeType) -> Bool {
    b2_contactRegistry(typeA, typeB).fcn != nil
}

// WARNING: this should never fail to create a contact because the pair already exists in the pairSet.
func b2CreateContact(_ world: UnsafeMutablePointer<b2World>, _ shapeA: UnsafeMutablePointer<b2Shape>, _ shapeB: UnsafeMutablePointer<b2Shape>) {
    let type1 = shapeA.pointee.type
    let type2 = shapeB.pointee.type

    B2_ASSERT(type1.rawValue < b2_shapeTypeCount.rawValue)
    B2_ASSERT(type2.rawValue < b2_shapeTypeCount.rawValue)

    if b2_contactRegistry(type1, type2).fcn == nil {
        // For example, no segment vs segment collision
        return
    }

    if b2_contactRegistry(type1, type2).primary == false {
        // flip order
        b2CreateContact(world, shapeB, shapeA)
        return
    }

    let bodyA = b2Array_Get(world.pointee.bodies, shapeA.pointee.bodyId)
    let bodyB = b2Array_Get(world.pointee.bodies, shapeB.pointee.bodyId)

    B2_ASSERT(bodyA.pointee.setIndex != b2_disabledSet && bodyB.pointee.setIndex != b2_disabledSet)
    B2_ASSERT(bodyA.pointee.setIndex != b2_staticSet || bodyB.pointee.setIndex != b2_staticSet)

    let setIndex: Int32
    if bodyA.pointee.setIndex == b2_awakeSet || bodyB.pointee.setIndex == b2_awakeSet {
        setIndex = b2_awakeSet
    } else {
        // sleeping and non-touching contacts live in the disabled set
        // later if this set is found to be touching then the sleeping
        // islands will be linked and the contact moved to the merged island
        setIndex = b2_disabledSet
    }

    let set = b2Array_Get(world.pointee.solverSets, setIndex)

    // Create contact key and contact
    let contactId = b2AllocId(&world.pointee.contactIdPool)
    if contactId == world.pointee.contacts.count {
        b2Array_Push(&world.pointee.contacts, b2Contact())
    }

    let shapeIdA = shapeA.pointee.id
    let shapeIdB = shapeB.pointee.id

    let contact = b2Array_Get(world.pointee.contacts, contactId)
    contact.pointee.contactId = contactId
    contact.pointee.generation &+= 1
    contact.pointee.setIndex = setIndex
    contact.pointee.colorIndex = B2_NULL_INDEX
    contact.pointee.localIndex = set.pointee.contactSims.count
    contact.pointee.islandId = B2_NULL_INDEX
    contact.pointee.islandIndex = B2_NULL_INDEX
    contact.pointee.shapeIdA = shapeIdA
    contact.pointee.shapeIdB = shapeIdB
    contact.pointee.flags = 0

    // Both bodies must enable recycling
    if (bodyA.pointee.flags & b2_bodyEnableContactRecycling) != 0 && (bodyB.pointee.flags & b2_bodyEnableContactRecycling) != 0 {
        contact.pointee.flags |= b2_contactRecycleFlag
    }

    B2_ASSERT(shapeA.pointee.sensorIndex == B2_NULL_INDEX && shapeB.pointee.sensorIndex == B2_NULL_INDEX)

    if shapeA.pointee.enableContactEvents || shapeB.pointee.enableContactEvents {
        contact.pointee.flags |= b2_contactEnableContactEvents
    }

    let edges = b2Address(of: &contact.pointee.edges).base

    // Connect to body A
    do {
        edges[0].bodyId = shapeA.pointee.bodyId
        edges[0].prevKey = B2_NULL_INDEX
        edges[0].nextKey = bodyA.pointee.headContactKey

        let keyA = (contactId << 1) | 0
        let headContactKey = bodyA.pointee.headContactKey
        if headContactKey != B2_NULL_INDEX {
            let headContact = b2Array_Get(world.pointee.contacts, headContactKey >> 1)
            b2Address(of: &headContact.pointee.edges).base[headContactKey & 1].prevKey = keyA
        }
        bodyA.pointee.headContactKey = keyA
        bodyA.pointee.contactCount += 1
    }

    // Connect to body B
    do {
        edges[1].bodyId = shapeB.pointee.bodyId
        edges[1].prevKey = B2_NULL_INDEX
        edges[1].nextKey = bodyB.pointee.headContactKey

        let keyB = (contactId << 1) | 1
        let headContactKey = bodyB.pointee.headContactKey
        if bodyB.pointee.headContactKey != B2_NULL_INDEX {
            let headContact = b2Array_Get(world.pointee.contacts, headContactKey >> 1)
            b2Address(of: &headContact.pointee.edges).base[headContactKey & 1].prevKey = keyB
        }
        bodyB.pointee.headContactKey = keyB
        bodyB.pointee.contactCount += 1
    }

    // Add to pair set for fast lookup.
    let pairKey = B2_SHAPE_PAIR_KEY(shapeIdA, shapeIdB)
    b2AddKey(&world.pointee.broadPhase.pairSet, pairKey)

    // Contacts are created as non-touching. Later if they are found to be touching
    // they will link islands and be moved into the constraint graph.
    let contactSim = b2Array_Emplace(&set.pointee.contactSims)
    // C leaves the fields it doesn't set (the recycling cache and rolling
    // resistance) as the memory held; they're zeroed here, and nothing reads
    // them before b2UpdateContact and the recycling flag set them.
    contactSim.initialize(to: b2ContactSim())
    contactSim.pointee.contactId = contactId

    #if DEBUG
    // B2_ENABLE_VALIDATION
    contactSim.pointee.bodyIdA = shapeA.pointee.bodyId
    contactSim.pointee.bodyIdB = shapeB.pointee.bodyId
    #endif

    contactSim.pointee.encodedBodySimA = b2EncodeBodySimIndex(bodyA)
    contactSim.pointee.encodedBodySimB = b2EncodeBodySimIndex(bodyB)
    contactSim.pointee.invMassA = 0.0
    contactSim.pointee.invIA = 0.0
    contactSim.pointee.invMassB = 0.0
    contactSim.pointee.invIB = 0.0
    contactSim.pointee.shapeIdA = shapeIdA
    contactSim.pointee.shapeIdB = shapeIdB
    contactSim.pointee.cache = b2_emptySimplexCache
    contactSim.pointee.manifold = b2Manifold()

    // These get updated in the narrow phase, but these are needed for first touch
    if let frictionCallback = world.pointee.frictionCallback {
        contactSim.pointee.friction = frictionCallback(
            shapeA.pointee.material.friction, shapeA.pointee.material.userMaterialId,
            shapeB.pointee.material.friction, shapeB.pointee.material.userMaterialId
        )
    } else {
        contactSim.pointee.friction = b2MixFriction(shapeA.pointee.material.friction, shapeB.pointee.material.friction)
    }

    if let restitutionCallback = world.pointee.restitutionCallback {
        contactSim.pointee.restitution = restitutionCallback(
            shapeA.pointee.material.restitution, shapeA.pointee.material.userMaterialId,
            shapeB.pointee.material.restitution, shapeB.pointee.material.userMaterialId
        )
    } else {
        contactSim.pointee.restitution = b2MixRestitution(shapeA.pointee.material.restitution, shapeB.pointee.material.restitution)
    }

    contactSim.pointee.tangentSpeed = 0.0
    contactSim.pointee.simFlags = contact.pointee.flags

    if shapeA.pointee.enablePreSolveEvents || shapeB.pointee.enablePreSolveEvents {
        contactSim.pointee.simFlags |= b2_simEnablePreSolveEvents
    }
}

// A contact is destroyed when:
// - broad-phase proxies stop overlapping
// - a body is destroyed
// - a body is disabled
// - a body changes type from dynamic to kinematic or static
// - a shape is destroyed
// - contact filtering is modified
func b2DestroyContact(_ world: UnsafeMutablePointer<b2World>, _ contact: UnsafeMutablePointer<b2Contact>) {
    // Remove pair from set
    let pairKey = B2_SHAPE_PAIR_KEY(contact.pointee.shapeIdA, contact.pointee.shapeIdB)
    b2RemoveKey(&world.pointee.broadPhase.pairSet, pairKey)

    let edgeA = b2Address(of: &contact.pointee.edges).base + 0
    let edgeB = b2Address(of: &contact.pointee.edges).base + 1

    let bodyIdA = edgeA.pointee.bodyId
    let bodyIdB = edgeB.pointee.bodyId
    let bodyA = b2Array_Get(world.pointee.bodies, bodyIdA)
    let bodyB = b2Array_Get(world.pointee.bodies, bodyIdB)

    let flags = contact.pointee.flags
    let touching = (flags & b2_contactTouchingFlag) != 0

    // End touch event
    if touching && (flags & b2_contactEnableContactEvents) != 0 {
        let worldId = world.pointee.worldId
        let shapeA = b2Array_Get(world.pointee.shapes, contact.pointee.shapeIdA)
        let shapeB = b2Array_Get(world.pointee.shapes, contact.pointee.shapeIdB)
        let shapeIdA = b2ShapeId(index1: shapeA.pointee.id + 1, world0: worldId, generation: shapeA.pointee.generation)
        let shapeIdB = b2ShapeId(index1: shapeB.pointee.id + 1, world0: worldId, generation: shapeB.pointee.generation)

        let contactId = b2ContactId(
            index1: contact.pointee.contactId + 1,
            world0: world.pointee.worldId,
            padding: 0,
            generation: contact.pointee.generation
        )

        let event = b2ContactEndTouchEvent(
            shapeIdA: shapeIdA,
            shapeIdB: shapeIdB,
            contactId: contactId
        )

        let endEvents = b2Address(of: &world.pointee.contactEndEvents).base + world.pointee.endEventArrayIndex
        b2Array_Push(&endEvents.pointee, event)
    }

    // Remove from body A
    if edgeA.pointee.prevKey != B2_NULL_INDEX {
        let prevContact = b2Array_Get(world.pointee.contacts, edgeA.pointee.prevKey >> 1)
        let prevEdge = b2Address(of: &prevContact.pointee.edges).base + (edgeA.pointee.prevKey & 1)
        prevEdge.pointee.nextKey = edgeA.pointee.nextKey
    }

    if edgeA.pointee.nextKey != B2_NULL_INDEX {
        let nextContact = b2Array_Get(world.pointee.contacts, edgeA.pointee.nextKey >> 1)
        let nextEdge = b2Address(of: &nextContact.pointee.edges).base + (edgeA.pointee.nextKey & 1)
        nextEdge.pointee.prevKey = edgeA.pointee.prevKey
    }

    let contactId = contact.pointee.contactId

    let edgeKeyA = (contactId << 1) | 0
    if bodyA.pointee.headContactKey == edgeKeyA {
        bodyA.pointee.headContactKey = edgeA.pointee.nextKey
    }

    bodyA.pointee.contactCount -= 1

    // Remove from body B
    if edgeB.pointee.prevKey != B2_NULL_INDEX {
        let prevContact = b2Array_Get(world.pointee.contacts, edgeB.pointee.prevKey >> 1)
        let prevEdge = b2Address(of: &prevContact.pointee.edges).base + (edgeB.pointee.prevKey & 1)
        prevEdge.pointee.nextKey = edgeB.pointee.nextKey
    }

    if edgeB.pointee.nextKey != B2_NULL_INDEX {
        let nextContact = b2Array_Get(world.pointee.contacts, edgeB.pointee.nextKey >> 1)
        let nextEdge = b2Address(of: &nextContact.pointee.edges).base + (edgeB.pointee.nextKey & 1)
        nextEdge.pointee.prevKey = edgeB.pointee.prevKey
    }

    let edgeKeyB = (contactId << 1) | 1
    if bodyB.pointee.headContactKey == edgeKeyB {
        bodyB.pointee.headContactKey = edgeB.pointee.nextKey
    }

    bodyB.pointee.contactCount -= 1

    // Remove contact from island.
    if contact.pointee.islandId != B2_NULL_INDEX {
        b2UnlinkContact(world, contact)
    }

    if contact.pointee.colorIndex != B2_NULL_INDEX {
        // contact is an active constraint
        B2_ASSERT(contact.pointee.setIndex == b2_awakeSet)
        b2RemoveContactFromGraph(world, bodyIdA, bodyIdB, contact.pointee.colorIndex, contact.pointee.localIndex)
    } else {
        // contact is non-touching or is sleeping
        B2_ASSERT(contact.pointee.setIndex != b2_awakeSet || (contact.pointee.flags & b2_contactTouchingFlag) == 0)
        let set = b2Array_Get(world.pointee.solverSets, contact.pointee.setIndex)

        let movedIndex = b2Array_RemoveSwap(&set.pointee.contactSims, contact.pointee.localIndex)
        if movedIndex != B2_NULL_INDEX {
            let movedContactSim = set.pointee.contactSims.data! + contact.pointee.localIndex
            let movedContact = b2Array_Get(world.pointee.contacts, movedContactSim.pointee.contactId)
            movedContact.pointee.localIndex = contact.pointee.localIndex
        }
    }

    // Free contact and id (preserve generation)
    contact.pointee.contactId = B2_NULL_INDEX
    contact.pointee.setIndex = B2_NULL_INDEX
    contact.pointee.colorIndex = B2_NULL_INDEX
    contact.pointee.localIndex = B2_NULL_INDEX
    b2FreeId(&world.pointee.contactIdPool, contactId)

    if touching {
        b2WakeBody(world, bodyA)
        b2WakeBody(world, bodyB)
    }
}

func b2GetContactSim(_ world: UnsafeMutablePointer<b2World>, _ contact: UnsafeMutablePointer<b2Contact>) -> UnsafeMutablePointer<b2ContactSim> {
    if contact.pointee.setIndex == b2_awakeSet && contact.pointee.colorIndex != B2_NULL_INDEX {
        // contact lives in constraint graph
        B2_ASSERT(0 <= contact.pointee.colorIndex && contact.pointee.colorIndex < B2_GRAPH_COLOR_COUNT)
        let color = b2Address(of: &world.pointee.constraintGraph.colors).base + contact.pointee.colorIndex
        return b2Array_Get(color.pointee.contactSims, contact.pointee.localIndex)
    }

    let set = b2Array_Get(world.pointee.solverSets, contact.pointee.setIndex)
    return b2Array_Get(set.pointee.contactSims, contact.pointee.localIndex)
}

/// Update the contact manifold and touching status.
/// Note: do not assume the shape AABBs are overlapping or are valid.
func b2UpdateContact(
    _ world: UnsafeMutablePointer<b2World>, _ contactSim: UnsafeMutablePointer<b2ContactSim>,
    _ shapeA: UnsafeMutablePointer<b2Shape>, _ transformA: b2WorldTransform, _ centerOffsetA: b2Vec2,
    _ shapeB: UnsafeMutablePointer<b2Shape>, _ transformB: b2WorldTransform, _ centerOffsetB: b2Vec2
) -> Bool {
    // Save old manifold
    let oldManifold = contactSim.pointee.manifold

    // Compute the manifold in frame A, then marshal it to world anchors relative to each shape origin.
    // The relative pose differences the two world positions before the narrow phase runs in frame A,
    // so precision is retained far from the origin.
    // anchorB = worldPoint - pB = rot(qA, localAnchorA) + pA - pB = anchorA + (pA - pB)
    let relativeTransform = b2InvMulWorldTransforms(transformA, transformB)
    let fcn = b2_contactRegistry(shapeA.pointee.type, shapeB.pointee.type).fcn!
    let local = b2CallManifoldFcn(fcn, shapeA, shapeB, relativeTransform, b2Address(of: &contactSim.pointee.cache))

    contactSim.pointee.manifold = b2Manifold()
    contactSim.pointee.manifold.normal = b2RotateVector(transformA.q, local.normal)
    contactSim.pointee.manifold.pointCount = local.pointCount

    let points = b2Address(of: &contactSim.pointee.manifold.points).base
    let originDelta = b2SubPos(transformA.p, transformB.p)
    for i in 0 ..< local.pointCount {
        let mp = points + i
        mp.pointee.anchorA = b2RotateVector(transformA.q, local.points[i].point)
        mp.pointee.anchorB = b2Add(mp.pointee.anchorA, originDelta)
        mp.pointee.separation = local.points[i].separation
        mp.pointee.id = local.points[i].id
    }

    // Keep these updated in case the values on the shapes are modified
    if let frictionCallback = world.pointee.frictionCallback {
        contactSim.pointee.friction = frictionCallback(
            shapeA.pointee.material.friction, shapeA.pointee.material.userMaterialId,
            shapeB.pointee.material.friction, shapeB.pointee.material.userMaterialId
        )
    } else {
        contactSim.pointee.friction = b2MixFriction(shapeA.pointee.material.friction, shapeB.pointee.material.friction)
    }

    if let restitutionCallback = world.pointee.restitutionCallback {
        contactSim.pointee.restitution = restitutionCallback(
            shapeA.pointee.material.restitution, shapeA.pointee.material.userMaterialId,
            shapeB.pointee.material.restitution, shapeB.pointee.material.userMaterialId
        )
    } else {
        contactSim.pointee.restitution = b2MixRestitution(shapeA.pointee.material.restitution, shapeB.pointee.material.restitution)
    }

    if shapeA.pointee.material.rollingResistance > 0.0 || shapeB.pointee.material.rollingResistance > 0.0 {
        let radiusA = b2GetShapeRadius(shapeA)
        let radiusB = b2GetShapeRadius(shapeB)
        let maxRadius = b2MaxFloat(radiusA, radiusB)
        contactSim.pointee.rollingResistance =
            b2MaxFloat(shapeA.pointee.material.rollingResistance, shapeB.pointee.material.rollingResistance) * maxRadius
    } else {
        contactSim.pointee.rollingResistance = 0.0
    }

    contactSim.pointee.tangentSpeed = shapeA.pointee.material.tangentSpeed + shapeB.pointee.material.tangentSpeed

    var pointCount = contactSim.pointee.manifold.pointCount
    var touching = pointCount > 0

    if touching, let preSolveFcn = world.pointee.preSolveFcn, (contactSim.pointee.simFlags & b2_simEnablePreSolveEvents) != 0 {
        let shapeIdA = b2ShapeId(index1: shapeA.pointee.id + 1, world0: world.pointee.worldId, generation: shapeA.pointee.generation)
        let shapeIdB = b2ShapeId(index1: shapeB.pointee.id + 1, world0: world.pointee.worldId, generation: shapeB.pointee.generation)

        // This call assumes thread safety.
        preSolveFcn(shapeIdA, shapeIdB, b2Address(of: &contactSim.pointee.manifold), world.pointee.preSolveContext)

        // Keep these current.
        pointCount = contactSim.pointee.manifold.pointCount
        touching = pointCount > 0

        // Mark recycling dirty.
        if touching == false {
            contactSim.pointee.simFlags &= ~b2_simRelativeTransformValid
        }
    }

    if touching && (shapeA.pointee.enableHitEvents || shapeB.pointee.enableHitEvents) {
        contactSim.pointee.simFlags |= b2_simEnableHitEvent
    } else {
        contactSim.pointee.simFlags &= ~b2_simEnableHitEvent
    }

    if pointCount > 0 {
        contactSim.pointee.manifold.rollingImpulse = oldManifold.rollingImpulse

        // Match old contact ids to new contact ids and copy the
        // stored impulses to warm start the solver.
        var unmatchedCount: Int32 = 0
        for i in 0 ..< pointCount {
            let mp2 = points + i

            // shift anchors to be center of mass relative
            mp2.pointee.anchorA = b2Sub(mp2.pointee.anchorA, centerOffsetA)
            mp2.pointee.anchorB = b2Sub(mp2.pointee.anchorB, centerOffsetB)

            mp2.pointee.normalImpulse = 0.0
            mp2.pointee.tangentImpulse = 0.0
            mp2.pointee.totalNormalImpulse = 0.0
            mp2.pointee.normalVelocity = 0.0
            mp2.pointee.persisted = false

            let id2 = mp2.pointee.id

            for j in 0 ..< Int(oldManifold.pointCount) {
                let mp1 = oldManifold.points[j]

                if mp1.id == id2 {
                    mp2.pointee.normalImpulse = mp1.normalImpulse
                    mp2.pointee.tangentImpulse = mp1.tangentImpulse
                    mp2.pointee.persisted = true

                    break
                }
            }

            unmatchedCount += mp2.pointee.persisted ? 0 : 1
        }

        _ = unmatchedCount
    }

    // C keeps a disabled (`#if 0`) block here that spreads unmatched old impulses over new points.

    if touching {
        contactSim.pointee.simFlags |= b2_simTouchingFlag
    } else {
        contactSim.pointee.simFlags &= ~b2_simTouchingFlag
    }

    return touching
}
