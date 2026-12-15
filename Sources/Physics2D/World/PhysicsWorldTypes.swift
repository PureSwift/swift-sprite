//
//  PhysicsWorldTypes.swift
//  Physics2D
//
//  The types of Box2D's physics_world.h, and its world array. The
//  functions of physics_world.c are in Pending/PhysicsWorld.swift.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  The world is reached by pointer, as in C: a `b2World*` is an
//  `UnsafeMutablePointer<b2World>` into `b2_worlds`. Left out of C's
//  struct: `scheduler` (the task system isn't ported: tasks run inline)
//  and `recording` (recording isn't ported).
//

/// Per thread task storage
struct b2TaskContext {
    /// Collect per thread sensor continuous hit events.
    var sensorHits = b2Array<b2SensorHit>()

    /// Broad-phase pairs.
    var pairKeys = b2Array<UInt64>()

    /// These bits align with the contact id capacity and signal a change in contact status
    var contactStateBitSet = b2BitSet()

    /// These bits align with the contact id capacity and signal a hit event.
    var hitEventBitSet = b2BitSet()

    /// Fast-path flag: true when this worker set at least one bit in hitEventBitSet this step.
    var hasHitEvents: Bool = false

    /// These bits align with the joint id capacity and signal a change in contact status
    var jointStateBitSet = b2BitSet()

    /// Used to track bodies with shapes that have enlarged AABBs. This avoids having a bit array
    /// that is very large when there are many static shapes.
    var enlargedSimBitSet = b2BitSet()

    /// Used to put islands to sleep
    var awakeIslandBitSet = b2BitSet()

    /// Per worker split island candidate
    var splitSleepTime: Float = 0
    var splitIslandId: Int32 = 0

    /// Number of contacts recycled this step (collide pass).
    var recycledContactCount: Int32 = 0
}

/// The world struct manages all physics entities, dynamic simulation,  and asynchronous queries.
/// The world also contains efficient memory management facilities.
struct b2World {
    var stack = b2Stack()
    var broadPhase = b2BroadPhase()
    var constraintGraph = b2ConstraintGraph()

    /// The body id pool is used to allocate and recycle body ids. Body ids
    /// provide a stable identifier for users, but incur caches misses when used
    /// to access body data. Aligns with b2Body.
    var bodyIdPool = b2IdPool()

    /// This is a sparse array that maps body ids to the body data
    /// stored in solver sets. As sims move within a set or across set.
    /// Indices come from id pool.
    var bodies = b2Array<b2Body>()

    /// Provides free list for solver sets.
    var solverSetIdPool = b2IdPool()

    /// Solvers sets allow sims to be stored in contiguous arrays. The first
    /// set is all static sims. The second set is active sims. The third set is disabled
    /// sims. The remaining sets are sleeping islands.
    var solverSets = b2Array<b2SolverSet>()

    /// Used to create stable ids for joints
    var jointIdPool = b2IdPool()

    /// This is a sparse array that maps joint ids to the joint data stored in the constraint graph
    /// or in the solver sets.
    var joints = b2Array<b2Joint>()

    /// Used to create stable ids for contacts
    var contactIdPool = b2IdPool()

    /// This is a sparse array that maps contact ids to the contact data stored in the constraint graph
    /// or in the solver sets.
    var contacts = b2Array<b2Contact>()

    /// Used to create stable ids for islands
    var islandIdPool = b2IdPool()

    /// Persistent islands
    var islands = b2Array<b2Island>()

    var shapeIdPool = b2IdPool()
    var chainIdPool = b2IdPool()

    /// These are sparse arrays that point into the pools above
    var shapes = b2Array<b2Shape>()

    /// Shape enlarged bounds (hot data split).
    var fatAABBs = b2Array<b2AABB>()

    var chainShapes = b2Array<b2ChainShape>()

    /// This is a dense array of sensor data.
    var sensors = b2Array<b2Sensor>()

    /// Per thread storage
    var taskContexts = b2Array<b2TaskContext>()
    var sensorTaskContexts = b2Array<b2SensorTaskContext>()

    var bodyMoveEvents = b2Array<b2BodyMoveEvent>()
    var sensorBeginEvents = b2Array<b2SensorBeginTouchEvent>()
    var contactBeginEvents = b2Array<b2ContactBeginTouchEvent>()

    /// End events are double buffered so that the user doesn't need to flush events
    var sensorEndEvents = FixedArray2(repeating: b2Array<b2SensorEndTouchEvent>())
    var contactEndEvents = FixedArray2(repeating: b2Array<b2ContactEndTouchEvent>())
    var endEventArrayIndex: Int32 = 0

    var contactHitEvents = b2Array<b2ContactHitEvent>()
    var jointEvents = b2Array<b2JointEvent>()

    /// Used to track debug draw
    var debugBodySet = b2BitSet()
    var debugJointSet = b2BitSet()
    var debugContactSet = b2BitSet()
    var debugIslandSet = b2BitSet()

    /// Id that is incremented every time step
    var stepIndex: UInt64 = 0

    /// Identify islands for splitting as follows:
    /// - I want to split islands so smaller islands can sleep
    /// - when a body comes to rest and its sleep timer trips, I can look at the island and flag it for splitting
    ///   if it has removed constraints
    /// - islands that have removed constraints must be put split first because I don't want to wake bodies incorrectly
    /// - otherwise I can use the awake islands that have bodies wanting to sleep as the splitting candidates
    /// - if no bodies want to sleep then there is no reason to perform island splitting
    var splitIslandId: Int32 = 0

    var gravity = b2Vec2()
    var hitEventThreshold: Float = 0
    var restitutionThreshold: Float = 0
    var restitutionIterations: Int32 = 0
    var enableRestitutionPropagation: Bool = false
    var maxLinearSpeed: Float = 0
    var contactSpeed: Float = 0
    var contactHertz: Float = 0
    var contactDampingRatio: Float = 0
    var contactRecycleDistance: Float = 0

    var frictionCallback: b2FrictionCallbackFcn? = nil
    var restitutionCallback: b2RestitutionCallbackFcn? = nil

    var generation: UInt16 = 0

    var profile = b2Profile()
    var maxCapacity = b2Capacity()

    var preSolveFcn: b2PreSolveCallbackFcn? = nil
    var preContinuousFcn: b2PreContinuousCallbackFcn? = nil
    var preSolveContext: UnsafeMutableRawPointer? = nil

    var customFilterFcn: b2CustomFilterCallbackFcn? = nil
    var customFilterContext: UnsafeMutableRawPointer? = nil

    /// Not in C: which bodies a contact moves. Every dynamic body, as in C, when nil.
    var contactResponseFcn: b2ContactResponseCallbackFcn? = nil
    var contactResponseContext: UnsafeMutableRawPointer? = nil

    var workerCount: Int32 = 0
    var simdWidth: Int32 = 0
    var enqueueTaskFcn: b2EnqueueTaskCallbackFcn? = nil
    var finishTaskFcn: b2FinishTaskCallbackFcn? = nil
    var userTaskContext: UnsafeMutableRawPointer? = nil
    var userTreeTask: UnsafeMutableRawPointer? = nil

    var userData: UnsafeMutableRawPointer? = nil

    /// Remember type step used for reporting forces and torques
    /// inverse sub-step
    var inv_h: Float = 0

    /// inverse full-step
    var inv_dt: Float = 0

    var activeTaskCount: Int32 = 0
    var taskCount: Int32 = 0

    var worldId: UInt16 = 0

    var enableSleep: Bool = false
    var locked: Bool = false
    var enableWarmStarting: Bool = false
    var enableContinuous: Bool = false
    var inUse: Bool = false
}

/// C's `static b2World b2_worlds[B2_MAX_WORLDS]`: zeroed, allocated on
/// first use and never freed.
nonisolated(unsafe) let b2_worlds: UnsafeMutablePointer<b2World> = {
    let worlds = UnsafeMutablePointer<b2World>.allocate(capacity: Int(B2_MAX_WORLDS))
    worlds.initialize(repeating: b2World(), count: Int(B2_MAX_WORLDS))
    return worlds
}()
