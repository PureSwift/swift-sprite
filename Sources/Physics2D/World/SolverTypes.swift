//
//  SolverTypes.swift
//  Physics2D
//
//  The types of Box2D's solver.h and contact_solver.h, and their inline
//  functions. The functions of solver.c and contact_solver.c are phase 3's.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  The solver runs single-threaded: a stage's blocks are claimed in order
//  by one worker, and the atomics are plain values. The `padding` arrays
//  Box2D puts between atomics to prevent false sharing aren't kept.
//

// MARK: solver.h

/// Solver stages. Prepare joints and prepare contacts are split up
/// because there is no need to store joint impulses.
struct b2SolverStageType: RawRepresentable, Equatable {
    var rawValue: UInt32

    @inline(__always)
    init(rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

let b2_stagePrepareJoints = b2SolverStageType(rawValue: 0)
let b2_stagePrepareContacts = b2SolverStageType(rawValue: 1)
let b2_stageIntegrateVelocities = b2SolverStageType(rawValue: 2)
let b2_stageWarmStart = b2SolverStageType(rawValue: 3)
let b2_stageSolve = b2SolverStageType(rawValue: 4)
let b2_stageIntegratePositions = b2SolverStageType(rawValue: 5)
let b2_stageRelax = b2SolverStageType(rawValue: 6)
let b2_stageRestitution = b2SolverStageType(rawValue: 7)
let b2_stageStoreImpulses = b2SolverStageType(rawValue: 8)

struct b2SolverBlockType: RawRepresentable, Equatable {
    var rawValue: UInt32

    @inline(__always)
    init(rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

let b2_bodyBlock = b2SolverBlockType(rawValue: 0)
let b2_jointBlock = b2SolverBlockType(rawValue: 1)
let b2_contactBlock = b2SolverBlockType(rawValue: 2)
let b2_graphJointBlock = b2SolverBlockType(rawValue: 3)
let b2_graphContactBlock = b2SolverBlockType(rawValue: 4)

/// Solver block describes a multithreaded unit of work.
struct b2SolverBlock {
    var startIndex: Int32 = 0
    var count: UInt16 = 0

    /// b2SolverBlockType
    var blockType: UInt8 = 0
    var colorIndex: UInt8 = 0
}

/// A unit of multithreaded work along with atomic synchronization. The syncIndex grows
/// monotonically allowing the solver block to be re-used across sub-steps.
struct b2SyncBlock {
    var block = b2SolverBlock()
    var syncIndex = b2AtomicInt()
}

/// Each stage must be completed before going to the next stage.
/// Non-iterative stages use a stage instance once while iterative stages re-use the same
/// instance each iteration.
struct b2SolverStage {
    var blocks: UnsafeMutablePointer<b2SyncBlock>? = nil
    var type = b2SolverStageType(rawValue: 0)
    var blockCount: Int32 = 0
    var colorIndex: UInt8 = 0
    var completionCount = b2AtomicInt()
}

/// Constraint softness
struct b2Softness {
    var biasRate: Float = 0
    var massScale: Float = 0
    var impulseScale: Float = 0
}

/// Prepare/store run as a flat parallel-for over the whole wide-constraint
/// range. Each span maps a slice of that range back to the color's
/// contact sims so workers can decode flat wide-slot indices without touching
/// graph state. The spans array has one entry per active color plus a sentinel
/// whose start == wideContactCount.
struct b2ContactPrepareSpan {
    var start: Int32 = 0
    var count: Int32 = 0
    var contacts: UnsafeMutablePointer<b2ContactSim>? = nil
}

/// Similar for the narrow phase.
struct b2ContactCollideSpan {
    var start: Int32 = 0
    var contacts: UnsafeMutablePointer<b2ContactSim>? = nil
}

/// Similar for joints
struct b2JointPrepareSpan {
    var start: Int32 = 0
    var count: Int32 = 0
    var joints: UnsafeMutablePointer<b2JointSim>? = nil
}

/// Context for a time step. Recreated each time step.
struct b2StepContext {
    /// time step
    var dt: Float = 0

    /// inverse time step (0 if dt == 0).
    var inv_dt: Float = 0

    /// sub-step
    var h: Float = 0
    var inv_h: Float = 0

    var subStepCount: Int32 = 0

    var contactSoftness = b2Softness()
    var staticSoftness = b2Softness()

    var restitutionThreshold: Float = 0
    var maxLinearVelocity: Float = 0

    var world: UnsafeMutablePointer<b2World>? = nil
    var graph: UnsafeMutablePointer<b2ConstraintGraph>? = nil

    /// shortcut to body states from awake set
    var states: UnsafeMutablePointer<b2BodyState>? = nil

    /// shortcut to body sims from awake set
    var sims: UnsafeMutablePointer<b2BodySim>? = nil

    /// array of all shape ids for shapes that have enlarged AABBs
    var enlargedShapes: UnsafeMutablePointer<Int32>? = nil
    var enlargedShapeCount: Int32 = 0

    /// Array of bullet bodies that need continuous collision handling
    var bulletBodies: UnsafeMutablePointer<Int32>? = nil
    var bulletBodyCount = b2AtomicInt()

    var anyRestitution = b2AtomicInt()

    /// Graph color spans for the narrow-phase, includes non-touching contacts as well.
    var collideSpans: UnsafePointer<b2ContactCollideSpan>? = nil

    /// Flat view of the wide contact constraint array used by prepare and store.
    /// prepareSpans has activeColorCount + 1 entries, the last being a sentinel
    /// at wideContactCount. wideContactConstraints is the contiguous base
    /// pointer; per-color slices live at colors[i].wideConstraints.
    var wideContactConstraints: UnsafeMutableRawPointer? = nil
    var contactPrepareSpans: UnsafeMutablePointer<b2ContactPrepareSpan>? = nil
    var wideContactCount: Int32 = 0

    var jointPrepareSpans: UnsafeMutablePointer<b2JointPrepareSpan>? = nil
    var jointCount: Int32 = 0

    var activeColorCount: Int32 = 0
    var workerCount: Int32 = 0

    var stages: UnsafeMutablePointer<b2SolverStage>? = nil
    var stageCount: Int32 = 0
    var enableWarmStarting: Bool = false

    /// This atomic is central to multi-threaded solver task synchronization.
    /// sync index (16-bits) | stage type (16-bits)
    var atomicSyncBits = b2AtomicU32()

    /// Race flag claimed by whichever runner reaches b2SolverTask with workerIndex 0 first.
    var mainClaimed = b2AtomicInt()
}

@inline(__always)
func b2MakeSoft(_ hertz: Float, _ zeta: Float, _ h: Float) -> b2Softness {
    if hertz == 0.0 {
        return b2Softness(biasRate: 0.0, massScale: 0.0, impulseScale: 0.0)
    }

    let omega = 2.0 * B2_PI * hertz
    let a1 = 2.0 * zeta + h * omega
    let a2 = h * omega * a1
    let a3 = 1.0 / (1.0 + a2)

    // bias = w / (2 * z + hw)
    // massScale = hw * (2 * z + hw) / (1 + hw * (2 * z + hw))
    // impulseScale = 1 / (1 + hw * (2 * z + hw))

    // If z == 0
    // bias = 1/h
    // massScale = hw^2 / (1 + hw^2)
    // impulseScale = 1 / (1 + hw^2)

    // w -> inf
    // bias = 1/h
    // massScale = 1
    // impulseScale = 0

    // if w = pi / 4  * inv_h
    // massScale = (pi/4)^2 / (1 + (pi/4)^2) = pi^2 / (16 + pi^2) ~= 0.38
    // impulseScale = 1 / (1 + (pi/4)^2) = 16 / (16 + pi^2) ~= 0.62

    // In all cases:
    // massScale + impulseScale == 1

    return b2Softness(biasRate: omega / a1, massScale: a2 * a3, impulseScale: a3)
}

// MARK: contact_solver.h

struct b2ContactConstraintPoint {
    var anchorA = b2Vec2(), anchorB = b2Vec2()
    var baseSeparation: Float = 0
    var relativeVelocity: Float = 0
    var normalImpulse: Float = 0
    var tangentImpulse: Float = 0
    var totalNormalImpulse: Float = 0
    var restitutionImpulse: Float = 0
    var normalMass: Float = 0
    var tangentMass: Float = 0
}

struct b2ContactConstraint {
    /// base-1, 0 for null
    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var points = FixedArray2(repeating: b2ContactConstraintPoint())
    var normal = b2Vec2()
    var invMassA: Float = 0, invMassB: Float = 0
    var invIA: Float = 0, invIB: Float = 0
    var friction: Float = 0
    var restitution: Float = 0
    var tangentSpeed: Float = 0
    var rollingResistance: Float = 0
    var rollingMass: Float = 0
    var rollingImpulse: Float = 0
    var softness = b2Softness()
    var pointCount: Int32 = 0
}
