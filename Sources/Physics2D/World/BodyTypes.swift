//
//  BodyTypes.swift
//  Physics2D
//
//  The types of Box2D's body.h, and its inline functions. The functions
//  of body.c are in Pending/Body.swift. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

// MARK: b2BodyFlags

/// This body has fixed translation along the x-axis
let b2_lockLinearX: UInt32 = 0x0000_0001

/// This body has fixed translation along the y-axis
let b2_lockLinearY: UInt32 = 0x0000_0002

/// This body has fixed rotation
let b2_lockAngularZ: UInt32 = 0x0000_0004

/// This flag is used for debug draw and contact recycling. Only on b2BodySim.
let b2_isFast: UInt32 = 0x0000_0008

/// This dynamic body does a final CCD pass against all body types, but not other bullets
let b2_isBullet: UInt32 = 0x0000_0010

/// This body was speed capped in the current time step
let b2_isSpeedCapped: UInt32 = 0x0000_0020

/// This body had a time of impact event in the current time step (body sim only).
let b2_hadTimeOfImpact: UInt32 = 0x0000_0040

/// This body has no limit on angular velocity
let b2_allowFastRotation: UInt32 = 0x0000_0080

/// This bullet body needs to have its AABB increased. Needed because bullets don't follow
/// the standard broad-phase update.
let b2_enlargeBulletBounds: UInt32 = 0x0000_0100

/// This body is dynamic so the solver should write to it.
/// This prevents writing to kinematic bodies that causes a multithreaded sharing
/// cache coherence problem even when the values are not changing.
/// Used for b2BodyState flags.
let b2_dynamicFlag: UInt32 = 0x0000_0200

/// Flag to indicate the user has used the updateBodyMass option to defer mass
/// computation but b2Body_UpdateMassFromShapes was not called before the world step.
let b2_dirtyMass: UInt32 = 0x0000_0400

let b2_enableSleep: UInt32 = 0x0000_0800

let b2_bodyEnableContactRecycling: UInt32 = 0x0000_1000

/// All lock flags
let b2_allLocks: UInt32 = b2_lockAngularZ | b2_lockLinearX | b2_lockLinearY

/// If this flag is set then the body has fixed rotation
let b2_fixedRotation: UInt32 = b2_lockAngularZ

/// These flags are transient per time step. These may be different across b2Body, b2BodySim, and b2BodyState.
let b2_bodyTransientFlags: UInt32 = b2_isSpeedCapped | b2_hadTimeOfImpact

// MARK: Types

/// Body organizational details that are not used in the solver.
struct b2Body {
    var userData: UnsafeMutableRawPointer? = nil

    /// index of solver set stored in b2World
    /// may be B2_NULL_INDEX
    var setIndex: Int32 = 0

    /// body sim and state index within set
    /// may be B2_NULL_INDEX
    var localIndex: Int32 = 0

    /// [31 : contactId | 1 : edgeIndex]
    var headContactKey: Int32 = 0
    var contactCount: Int32 = 0

    /// todo maybe move this to the body sim
    var headShapeId: Int32 = 0
    var shapeCount: Int32 = 0

    var headChainId: Int32 = 0

    /// [31 : jointId | 1 : edgeIndex]
    var headJointKey: Int32 = 0
    var jointCount: Int32 = 0

    /// All enabled dynamic and kinematic bodies are in an island.
    var islandId: Int32 = 0

    /// Need this island index for faster union-find
    var islandIndex: Int32 = 0

    var mass: Float = 0

    /// Rotational inertia about the center of mass.
    var inertia: Float = 0

    var sleepThreshold: Float = 0
    var sleepTime: Float = 0
    var safetyFactor: Float = 0

    /// this is used to adjust the fellAsleep flag in the body move array
    var bodyMoveIndex: Int32 = 0

    var id: Int32 = 0

    /// b2BodyFlags
    var flags: UInt32 = 0

    var type = b2BodyType(rawValue: 0)

    /// This is monotonically advanced when a body is allocated in this slot
    /// Used to check for invalid b2BodyId
    var generation: UInt16 = 0

    /// C's `char name[B2_NAME_LENGTH + 1]`, nul terminated.
    var name = FixedArray11<CChar>(repeating: 0)
}

/// Body State
/// The body state is designed for fast conversion to and from SIMD via scatter-gather.
/// Only awake dynamic and kinematic bodies have a body state.
/// This is used in the performance critical constraint solver
///
/// Note:
/// I rotate joint anchors each sub-step but not contact anchors. Joint stability improves a lot by rotating joint anchors
/// according to substep progress. Contacts have reduced stability when anchors are rotated during substeps, especially for
/// round shapes.
///
/// 32 bytes
struct b2BodyState {
    var linearVelocity = b2Vec2() // 8
    var angularVelocity: Float = 0 // 4

    /// b2BodyFlags
    /// Important flags: locking, dynamic
    var flags: UInt32 = 0 // 4

    /// Using delta position reduces round-off error far from the origin
    var deltaPosition = b2Vec2() // 8

    /// Using delta rotation because I cannot access the full rotation on static bodies in
    /// the solver and must use zero delta rotation for static bodies (c,s) = (1,0)
    var deltaRotation = b2Rot() // 8
}

/// Identity body state, notice the deltaRotation is {1, 0}
let b2_identityBodyState = b2BodyState(
    linearVelocity: b2Vec2(x: 0.0, y: 0.0), angularVelocity: 0.0, flags: 0, deltaPosition: b2Vec2(x: 0.0, y: 0.0),
    deltaRotation: b2Rot(c: 1.0, s: 0.0)
)

/// Body simulation data used for integration of position and velocity
/// Transform data used for collision and solver preparation.
struct b2BodySim {
    /// transform for body origin, double translation in large world mode
    var transform = b2WorldTransform()

    /// center of mass position in world space
    var center = b2Pos()

    /// previous rotation and COM for TOI
    var rotation0 = b2Rot()
    var center0 = b2Pos()

    /// location of center of mass relative to the body origin
    var localCenter = b2Vec2()

    var force = b2Vec2()
    var torque: Float = 0

    /// inverse inertia
    var invMass: Float = 0
    var invInertia: Float = 0

    var minExtent: Float = 0
    var maxExtent: Float = 0
    var linearDamping: Float = 0
    var angularDamping: Float = 0
    var gravityScale: Float = 0

    /// Index of b2Body
    var bodyId: Int32 = 0

    /// b2BodyFlags
    var flags: UInt32 = 0
}

// MARK: Inline functions

/// Build a sweep relative to a base position so continuous collision keeps float precision far
/// from the origin. The base cancels out of the relative motion the TOI actually solves.
@inline(__always)
func b2MakeRelativeSweep(_ bodySim: UnsafePointer<b2BodySim>, _ base: b2Pos) -> b2Sweep {
    var s = b2Sweep()
    s.c1 = b2SubPos(bodySim.pointee.center0, base)
    s.c2 = b2SubPos(bodySim.pointee.center, base)
    s.q1 = bodySim.pointee.rotation0
    s.q2 = bodySim.pointee.transform.q
    s.localCenter = bodySim.pointee.localCenter
    return s
}

@inline(__always)
func b2GetBodySim(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) -> UnsafeMutablePointer<b2BodySim> {
    let set = b2Array_Get(world.pointee.solverSets, body.pointee.setIndex)
    let bodySim = b2Array_Get(set.pointee.bodySims, body.pointee.localIndex)
    return bodySim
}

@inline(__always)
func b2GetBodyState(_ world: UnsafeMutablePointer<b2World>, _ body: UnsafeMutablePointer<b2Body>) -> UnsafeMutablePointer<b2BodyState>? {
    if body.pointee.setIndex == b2_awakeSet {
        let set = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
        return b2Array_Get(set.pointee.bodyStates, body.pointee.localIndex)
    }

    return nil
}

/// This encodes the body sim index for storage in the contact sim. This helps
/// avoid a lookup and cache miss in the narrow phase.
@inline(__always)
func b2EncodeBodySimIndex(_ body: UnsafePointer<b2Body>) -> Int32 {
    if body.pointee.setIndex == b2_awakeSet {
        return body.pointee.localIndex
    }

    if body.pointee.setIndex == b2_staticSet {
        return -(body.pointee.localIndex + 2)
    }

    return B2_NULL_INDEX
}

@inline(__always)
func b2IsStaticSimIndex(_ encodedBodySimIndex: Int32) -> Bool {
    encodedBodySimIndex < B2_NULL_INDEX
}

/// In the contact solver a static body sim is expected to have null index.
@inline(__always)
func b2DecodeAwakeIndex(_ encodedBodySimIndex: Int32) -> Int32 {
    encodedBodySimIndex >= 0 ? encodedBodySimIndex : B2_NULL_INDEX
}

/// When a body goes to sleep the contact sim has a null index for it. This
/// also handles the case where the body is static and has an encoded
/// sim index of -2 or less.
@inline(__always)
func b2SleepBodySimIndex(_ encodedIndex: Int32) -> Int32 {
    encodedIndex >= 0 ? B2_NULL_INDEX : encodedIndex
}
