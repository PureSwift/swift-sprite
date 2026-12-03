//
//  ContactTypes.swift
//  Physics2D
//
//  The types of Box2D's contact.h, and its inline functions. The functions
//  of contact.c are in Pending/Contact.swift. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

// MARK: b2ContactFlags

/// Set when the solid shapes are touching.
let b2_contactTouchingFlag: UInt32 = 0x0000_0001

/// Contact has a hit event
let b2_contactHitEventFlag: UInt32 = 0x0000_0002

/// This contact wants contact events
let b2_contactEnableContactEvents: UInt32 = 0x0000_0004

let b2_contactRecycleFlag: UInt32 = 0x0000_0008

/// Set when the shapes are touching
let b2_simTouchingFlag: UInt32 = 0x0001_0000

/// This contact no longer has overlapping AABBs
let b2_simDisjoint: UInt32 = 0x0002_0000

/// This contact started touching
let b2_simStartedTouching: UInt32 = 0x0004_0000

/// This contact stopped touching
let b2_simStoppedTouching: UInt32 = 0x0008_0000

/// This contact has a hit event
let b2_simEnableHitEvent: UInt32 = 0x0010_0000

/// This contact wants pre-solve events
let b2_simEnablePreSolveEvents: UInt32 = 0x0020_0000

/// This contact has a cached relative transform
let b2_simRelativeTransformValid: UInt32 = 0x0040_0000

// MARK: Types

/// A contact edge is used to connect bodies and contacts together
/// in a contact graph where each body is a node and each contact
/// is an edge. A contact edge belongs to a doubly linked list
/// maintained in each attached body. Each contact has two contact
/// edges, one for each attached body.
struct b2ContactEdge {
    var bodyId: Int32 = 0
    var prevKey: Int32 = 0
    var nextKey: Int32 = 0
}

/// Cold contact data. Used as a persistent handle and for persistent island
/// connectivity.
struct b2Contact {
    var edges = FixedArray2(repeating: b2ContactEdge())

    /// A contact only belongs to an island if touching, otherwise B2_NULL_INDEX.
    var islandId: Int32 = 0

    /// Index into the island's contacts array for O(1) swap-removal.
    /// B2_NULL_INDEX when not in an island.
    var islandIndex: Int32 = 0

    /// index of simulation set stored in b2World
    /// B2_NULL_INDEX when slot is free
    var setIndex: Int32 = 0

    /// index into the constraint graph color array
    /// B2_NULL_INDEX for non-touching or sleeping contacts
    /// B2_NULL_INDEX when slot is free
    var colorIndex: Int32 = 0

    /// contact index within set or graph color
    /// B2_NULL_INDEX when slot is free
    var localIndex: Int32 = 0

    var shapeIdA: Int32 = 0
    var shapeIdB: Int32 = 0
    var contactId: Int32 = 0

    /// b2ContactFlags
    var flags: UInt32 = 0

    /// This is monotonically advanced when a contact is allocated in this slot
    /// Used to check for invalid b2ContactId
    var generation: UInt32 = 0
}

/// The class manages contact between two shapes. A contact exists for each overlapping
/// AABB in the broad-phase (except if filtered). Therefore a contact object may exist
/// that has no contact points.
struct b2ContactSim {
    var contactId: Int32 = 0

    /// Cache for contact recycling.
    var cachedRotationA = b2Rot()
    var cachedRotationB = b2Rot()
    var cachedRelativePose = b2Transform()

    #if DEBUG
    // B2_ENABLE_VALIDATION
    var bodyIdA: Int32 = 0
    var bodyIdB: Int32 = 0
    #endif

    var encodedBodySimA: Int32 = 0
    var encodedBodySimB: Int32 = 0

    /// b2ContactFlags
    var simFlags: UInt32 = 0

    var shapeIdA: Int32 = 0
    var shapeIdB: Int32 = 0

    var invMassA: Float = 0
    var invIA: Float = 0

    var invMassB: Float = 0
    var invIB: Float = 0

    var manifold = b2Manifold()

    /// Mixed friction and restitution
    var friction: Float = 0
    var restitution: Float = 0
    var rollingResistance: Float = 0
    var tangentSpeed: Float = 0

    var cache = b2SimplexCache()
}

// MARK: Inline functions

@inline(__always)
func b2MixFriction(_ frictionA: Float, _ frictionB: Float) -> Float {
    (frictionA * frictionB).squareRoot()
}

@inline(__always)
func b2MixRestitution(_ restitutionA: Float, _ restitutionB: Float) -> Float {
    b2MaxFloat(restitutionA, restitutionB)
}
