//
//  Types.swift
//  Physics2D
//
//  Box2D's types.h: definitions, events, results and callbacks.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  A callback whose arguments C can represent is a `@convention(c)`
//  function pointer, as in C. One that takes a Box2D struct, such as a
//  `b2ShapeId`, can't be `@convention(c)`, as Swift doesn't represent its
//  own structs in C; it's `@convention(thin)`, a bare function pointer
//  with no context, one word wide, so the structs holding them are laid out
//  as C's are. Either takes a global function or a closure that captures
//  nothing; pass state through the `void*` context, as in C. In Swift 6
//  language mode a function name doesn't yet convert to `@convention(thin)`
//  ("nontrivial thin function reference"): wrap it in a closure literal,
//  `{ a, b, c in myFilter(a, b, c) }`, which does.
//
//  The replay and recording types at the end of types.h aren't ported:
//  recording and replay are left out.
//

/// Default filter category bits.
public let B2_DEFAULT_CATEGORY_BITS: UInt64 = 1

/// Default filter mask bits.
public let B2_DEFAULT_MASK_BITS: UInt64 = UInt64.max

/// Task interface This is the prototype for a Box2D task. Your task system is expected to run this
/// callback on a worker thread, exactly once per enqueue, passing back the same taskContext pointer
/// supplied to b2EnqueueTaskCallbackFcn.
/// @ingroup world
public typealias b2TaskCallbackFcn = @convention(c) (_ taskContext: UnsafeMutableRawPointer?) -> Void

/// These functions can be provided to Box2D to invoke a task system. Returns a pointer to the
/// user's task object. May be nullptr. A nullptr indicates to Box2D that the work was executed
/// serially within the callback and there is no need to call b2FinishTaskCallbackFcn.
/// @ingroup world
public typealias b2EnqueueTaskCallbackFcn = @convention(c) (
    _ task: b2TaskCallbackFcn?, _ taskContext: UnsafeMutableRawPointer?, _ userContext: UnsafeMutableRawPointer?
) -> UnsafeMutableRawPointer?

/// Finishes a user task object that wraps a Box2D task.
/// @ingroup world
public typealias b2FinishTaskCallbackFcn = @convention(c) (_ userTask: UnsafeMutableRawPointer?, _ userContext: UnsafeMutableRawPointer?) -> Void

/// Optional friction mixing callback. This intentionally provides no context objects because this
/// is called from a worker thread.
/// @warning This function should not attempt to modify Box2D state or user application state.
/// @ingroup world
public typealias b2FrictionCallbackFcn = @convention(c) (
    _ frictionA: Float, _ userMaterialIdA: UInt64, _ frictionB: Float, _ userMaterialIdB: UInt64
) -> Float

/// Optional restitution mixing callback. This intentionally provides no context objects because
/// this is called from a worker thread.
/// @warning This function should not attempt to modify Box2D state or user application state.
/// @ingroup world
public typealias b2RestitutionCallbackFcn = @convention(c) (
    _ restitutionA: Float, _ userMaterialIdA: UInt64, _ restitutionB: Float, _ userMaterialIdB: UInt64
) -> Float

/// Result from b2World_CastRayClosest If there is initial overlap the fraction and normal will be
/// zero while the point is an arbitrary point in the overlap region.
/// @ingroup world
public struct b2RayResult: Sendable {
    /// The shape hit.
    public var shapeId: b2ShapeId
    /// The point of contact, on the surface of the hit shape.
    public var point: b2Pos
    /// The unit normal vector at the point of contact.
    public var normal: b2Vec2
    /// The fraction of the input ray.
    public var fraction: Float
    /// The number of BVH nodes visited. Diagnostic.
    public var nodeVisits: Int32
    /// The number of BVH leaves visited. Diagnostic.
    public var leafVisits: Int32
    /// Did the ray hit? If false, all other data is invalid.
    public var hit: Bool

    public init(shapeId: b2ShapeId = b2ShapeId(), point: b2Pos = b2Pos(), normal: b2Vec2 = b2Vec2(), fraction: Float = 0, nodeVisits: Int32 = 0, leafVisits: Int32 = 0, hit: Bool = false) {
        self.shapeId = shapeId
        self.point = point
        self.normal = normal
        self.fraction = fraction
        self.nodeVisits = nodeVisits
        self.leafVisits = leafVisits
        self.hit = hit
    }
}

/// Optional world capacities that can be used to avoid run-time allocations.
/// @see b2World_GetMaxCapacity
/// @ingroup world
public struct b2Capacity: Sendable {
    /// Number of expected static shapes.
    public var staticShapeCount: Int32
    /// Number of expected dynamic and kinematic shapes.
    public var dynamicShapeCount: Int32
    /// Number of expected static bodies.
    public var staticBodyCount: Int32
    /// Number of expected dynamic and kinematic bodies.
    public var dynamicBodyCount: Int32
    /// Number of expected contacts.
    public var contactCount: Int32
    /// Reserve arena allocator space, used for temporary allocations.
    public var arenaByteCount: Int32

    public init(staticShapeCount: Int32 = 0, dynamicShapeCount: Int32 = 0, staticBodyCount: Int32 = 0, dynamicBodyCount: Int32 = 0, contactCount: Int32 = 0, arenaByteCount: Int32 = 0) {
        self.staticShapeCount = staticShapeCount
        self.dynamicShapeCount = dynamicShapeCount
        self.staticBodyCount = staticBodyCount
        self.dynamicBodyCount = dynamicBodyCount
        self.contactCount = contactCount
        self.arenaByteCount = arenaByteCount
    }
}

/// World definition used to create a simulation world. Must be initialized using
/// b2DefaultWorldDef().
/// @ingroup world
public struct b2WorldDef {
    /// Gravity vector. Box2D has no up-vector defined.
    public var gravity: b2Vec2
    /// Restitution speed threshold, usually in m/s. Collisions above this speed have restitution
    /// applied (will bounce).
    public var restitutionThreshold: Float
    /// Number of iterations of the restitution solver. More iterations can lead to less box
    /// spinning.
    /// @see B2_MAX_RESTITUTION_ITERATIONS
    public var restitutionIterations: Int32
    /// Enable full contact propagation in the restitution solver. Expensive. (Experimental)
    public var enableRestitutionPropagation: Bool
    /// Threshold speed for hit events. Usually meters per second.
    public var hitEventThreshold: Float
    /// Contact stiffness. Cycles per second. Increasing this increases the speed of overlap
    /// recovery, but can introduce jitter.
    public var contactHertz: Float
    /// Contact bounciness. Non-dimensional. You can speed up overlap recovery by decreasing this
    /// with the trade-off that overlap resolution becomes more energetic.
    public var contactDampingRatio: Float
    /// This parameter controls how fast overlap is resolved and usually has units of meters per
    /// second. This only puts a cap on the resolution speed. The resolution speed is increased by
    /// increasing the hertz and/or decreasing the damping ratio.
    public var contactSpeed: Float
    /// Maximum linear speed. Usually meters per second.
    public var maximumLinearSpeed: Float
    /// Optional mixing callback for friction. The default uses sqrt(frictionA * frictionB).
    public var frictionCallback: b2FrictionCallbackFcn?
    /// Optional mixing callback for restitution. The default uses max(restitutionA, restitutionB).
    public var restitutionCallback: b2RestitutionCallbackFcn?
    /// Can bodies go to sleep to improve performance
    public var enableSleep: Bool
    /// Enable continuous collision
    public var enableContinuous: Bool
    /// Number of workers for multithreading. Box2D performs best when using performance cores and
    /// accessing a single L3 cache (uniform memory). Efficiency cores and SMT provide little
    /// benefit and may even harm performance. This is clamped to the range [1, B2_MAX_WORKERS]. If
    /// task callbacks are provided then Box2D will use the user provided task system. If no task
    /// callbacks are installed then Box2D will run single-threaded with a worker count of 1, or use
    /// the internal scheduler with a worker count greater than 1.
    public var workerCount: Int32
    /// Function to spawn tasks
    public var enqueueTask: b2EnqueueTaskCallbackFcn?
    /// Function to finish a task
    public var finishTask: b2FinishTaskCallbackFcn?
    /// User context that is provided to enqueueTask and finishTask
    public var userTaskContext: UnsafeMutableRawPointer?
    /// User data
    public var userData: UnsafeMutableRawPointer?
    /// Optional initial capacities
    public var capacity: b2Capacity
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(gravity: b2Vec2 = b2Vec2(), restitutionThreshold: Float = 0, restitutionIterations: Int32 = 0, enableRestitutionPropagation: Bool = false, hitEventThreshold: Float = 0, contactHertz: Float = 0, contactDampingRatio: Float = 0, contactSpeed: Float = 0, maximumLinearSpeed: Float = 0, frictionCallback: b2FrictionCallbackFcn? = nil, restitutionCallback: b2RestitutionCallbackFcn? = nil, enableSleep: Bool = false, enableContinuous: Bool = false, workerCount: Int32 = 0, enqueueTask: b2EnqueueTaskCallbackFcn? = nil, finishTask: b2FinishTaskCallbackFcn? = nil, userTaskContext: UnsafeMutableRawPointer? = nil, userData: UnsafeMutableRawPointer? = nil, capacity: b2Capacity = b2Capacity(), internalValue: Int32 = 0) {
        self.gravity = gravity
        self.restitutionThreshold = restitutionThreshold
        self.restitutionIterations = restitutionIterations
        self.enableRestitutionPropagation = enableRestitutionPropagation
        self.hitEventThreshold = hitEventThreshold
        self.contactHertz = contactHertz
        self.contactDampingRatio = contactDampingRatio
        self.contactSpeed = contactSpeed
        self.maximumLinearSpeed = maximumLinearSpeed
        self.frictionCallback = frictionCallback
        self.restitutionCallback = restitutionCallback
        self.enableSleep = enableSleep
        self.enableContinuous = enableContinuous
        self.workerCount = workerCount
        self.enqueueTask = enqueueTask
        self.finishTask = finishTask
        self.userTaskContext = userTaskContext
        self.userData = userData
        self.capacity = capacity
        self.internalValue = internalValue
    }
}

/// The body simulation type. Each body is one of these three types. The type determines how the
/// body behaves in the simulation.
/// @ingroup body
public struct b2BodyType: RawRepresentable, Equatable, Sendable {
    public var rawValue: UInt32

    @inline(__always)
    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

/// zero mass, zero velocity, may be manually moved
public let b2_staticBody = b2BodyType(rawValue: 0)
/// zero mass, velocity set by user, moved by solver
public let b2_kinematicBody = b2BodyType(rawValue: 1)
/// positive mass, velocity determined by forces, moved by solver
public let b2_dynamicBody = b2BodyType(rawValue: 2)
/// number of body types
public let b2_bodyTypeCount = b2BodyType(rawValue: 3)

/// Motion locks to restrict the body movement
/// @ingroup body
public struct b2MotionLocks: Sendable {
    /// Prevent translation along the x-axis
    public var linearX: Bool
    /// Prevent translation along the y-axis
    public var linearY: Bool
    /// Prevent rotation around the z-axis
    public var angularZ: Bool

    public init(linearX: Bool = false, linearY: Bool = false, angularZ: Bool = false) {
        self.linearX = linearX
        self.linearY = linearY
        self.angularZ = angularZ
    }
}

/// A body definition holds all the data needed to construct a rigid body. You can safely re-use
/// body definitions. Shapes are added to a body after construction. Body definitions are temporary
/// objects used to bundle creation parameters. Must be initialized using b2DefaultBodyDef().
/// @ingroup body
public struct b2BodyDef {
    /// The body type: static, kinematic, or dynamic.
    public var type: b2BodyType
    /// The initial world position of the body. Bodies should be created with the desired position.
    /// @note Creating bodies at the origin and then moving them nearly doubles the cost of body
    /// creation, especially if the body is moved after shapes have been added.
    public var position: b2Pos
    /// The initial world rotation of the body. Use b2MakeRot() if you have an angle.
    public var rotation: b2Rot
    /// The initial linear velocity of the body's origin. Usually in meters per second.
    public var linearVelocity: b2Vec2
    /// The initial angular velocity of the body. Radians per second.
    public var angularVelocity: Float
    /// Linear damping is used to reduce the linear velocity. The damping parameter can be larger
    /// than 1 but the damping effect becomes sensitive to the time step when the damping parameter
    /// is large. Generally linear damping is undesirable because it makes objects move slowly as if
    /// they are floating.
    public var linearDamping: Float
    /// Angular damping is used to reduce the angular velocity. The damping parameter can be larger
    /// than 1.0f but the damping effect becomes sensitive to the time step when the damping
    /// parameter is large. Angular damping can be used to slow down rotating bodies.
    public var angularDamping: Float
    /// Scale the gravity applied to this body. Non-dimensional.
    public var gravityScale: Float
    /// Sleep speed threshold, default is 0.05 meters per second
    public var sleepThreshold: Float
    /// Continuous collision safety factor. The solver only uses continuous collision if there is a
    /// risk of tunneling. If the body is moving fast enough to risk tunneling then it is considered
    /// a "fast body". This improves performance and prevents movement hitches. If a body moving N
    /// meters risks tunneling, then the body will be considered fast if it moves more than a
    /// safetyFactor times N meters over one full time step. Non-dimensional. Recommended range
    /// [0.01, 0.5]. Default is 0.5 for high performance with low tunneling risk.
    public var safetyFactor: Float
    /// Optional body name for debugging. Up to B2_NAME_LENGTH characters
    public var name: UnsafePointer<CChar>?
    /// Use this to store application specific body data.
    public var userData: UnsafeMutableRawPointer?
    /// Motion locks to restrict linear and angular movement. Caution: may lead to softer
    /// constraints along the locked direction
    public var motionLocks: b2MotionLocks
    /// Set this flag to false if this body should never fall asleep.
    public var enableSleep: Bool
    /// Is this body initially awake or sleeping?
    public var isAwake: Bool
    /// Treat this dynamic body as a high speed object that performs continuous collision detection
    /// against dynamic and kinematic bodies, but not other bullet bodies.
    /// @warning Bullets should be used sparingly. They are not a solution for general
    /// dynamic-versus-dynamic continuous collision. They do not guarantee accurate collision if
    /// both bodies are fast moving because the bullet does a continuous check after all non-bullet
    /// bodies have moved. You could get unlucky and have the bullet body end a time step very close
    /// to a non-bullet body and the non-bullet body then moves over the bullet body. In continuous
    /// collision, initial overlap is ignored to avoid freezing bodies in place. I do not recommend
    /// using them for game projectiles if precise collision timing is needed. Instead consider
    /// using a ray or shape cast. You can use a marching ray or shape cast for a projectile that
    /// moves over time. If you want a fast moving projectile to collide with a fast moving target,
    /// you need to consider the relative movement in your ray or shape cast. This is out of the
    /// scope of Box2D. So what are good use cases for bullets? Pinball games or games with dynamic
    /// containers that hold other objects. It should be a use case where it doesn't break the game
    /// if there is a collision missed, but having them captured improves the quality of the game.
    public var isBullet: Bool
    /// Used to disable a body. A disabled body does not move or collide.
    public var isEnabled: Bool
    /// This allows this body to bypass rotational speed limits. Should only be used for circular
    /// objects, like wheels.
    public var allowFastRotation: Bool
    /// Enable contact recycling. True by default. Leaving this enabled improves performance but may
    /// lead to ghost collisions that should be avoided on characters.
    public var enableContactRecycling: Bool
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(type: b2BodyType = b2BodyType(rawValue: 0), position: b2Pos = b2Pos(), rotation: b2Rot = b2Rot(), linearVelocity: b2Vec2 = b2Vec2(), angularVelocity: Float = 0, linearDamping: Float = 0, angularDamping: Float = 0, gravityScale: Float = 0, sleepThreshold: Float = 0, safetyFactor: Float = 0, name: UnsafePointer<CChar>? = nil, userData: UnsafeMutableRawPointer? = nil, motionLocks: b2MotionLocks = b2MotionLocks(), enableSleep: Bool = false, isAwake: Bool = false, isBullet: Bool = false, isEnabled: Bool = false, allowFastRotation: Bool = false, enableContactRecycling: Bool = false, internalValue: Int32 = 0) {
        self.type = type
        self.position = position
        self.rotation = rotation
        self.linearVelocity = linearVelocity
        self.angularVelocity = angularVelocity
        self.linearDamping = linearDamping
        self.angularDamping = angularDamping
        self.gravityScale = gravityScale
        self.sleepThreshold = sleepThreshold
        self.safetyFactor = safetyFactor
        self.name = name
        self.userData = userData
        self.motionLocks = motionLocks
        self.enableSleep = enableSleep
        self.isAwake = isAwake
        self.isBullet = isBullet
        self.isEnabled = isEnabled
        self.allowFastRotation = allowFastRotation
        self.enableContactRecycling = enableContactRecycling
        self.internalValue = internalValue
    }
}

/// This is used to filter collision on shapes. It affects shape-vs-shape collision and
/// shape-versus-query collision (such as b2World_CastRay).
/// @ingroup shape
public struct b2Filter: Sendable {
    /// The collision category bits. Normally you would just set one bit. The category bits should
    /// represent your application object types. For example:
    /// @code{.cpp}
    /// enum MyCategories
    /// {
    /// Static  = 0x00000001,
    /// Dynamic = 0x00000002,
    /// Debris  = 0x00000004,
    /// Player  = 0x00000008,
    /// // etc
    /// };
    /// @endcode
    public var categoryBits: UInt64
    /// The collision mask bits. This states the categories that this shape would accept for
    /// collision. For example, you may want your player to only collide with static objects and
    /// other players.
    /// @code{.c}
    /// maskBits = Static | Player;
    /// @endcode
    public var maskBits: UInt64
    /// Collision groups allow a certain group of objects to never collide (negative) or always
    /// collide (positive). A group index of zero has no effect. Non-zero group filtering always
    /// wins against the mask bits. For example, you may want ragdolls to collide with other
    /// ragdolls but you don't want ragdoll self-collision. In this case you would give each ragdoll
    /// a unique negative group index and apply that group index to all shapes on the ragdoll.
    public var groupIndex: Int32

    /// C's trailing padding, as a field: Swift lays a following field into
    /// a struct's tail padding and C doesn't, so a struct that holds this
    /// one would otherwise place its next field before C's.
    var _tailPadding: UInt32 = 0

    public init(categoryBits: UInt64 = 0, maskBits: UInt64 = 0, groupIndex: Int32 = 0) {
        self.categoryBits = categoryBits
        self.maskBits = maskBits
        self.groupIndex = groupIndex
    }
}

/// The query filter is used to filter collisions between queries and shapes. For example, you may
/// want a ray-cast representing a projectile to hit players and the static environment but not
/// debris.
/// @ingroup shape
public struct b2QueryFilter: Sendable {
    /// The collision category bits of this query. Normally you would just set one bit.
    public var categoryBits: UInt64
    /// The collision mask bits. This states the shape categories that this query would accept for
    /// collision.
    public var maskBits: UInt64

    public init(categoryBits: UInt64 = 0, maskBits: UInt64 = 0) {
        self.categoryBits = categoryBits
        self.maskBits = maskBits
    }
}

/// Shape type
/// @ingroup shape
public struct b2ShapeType: RawRepresentable, Equatable, Sendable {
    public var rawValue: UInt32

    @inline(__always)
    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

/// A circle with an offset
public let b2_circleShape = b2ShapeType(rawValue: 0)
/// A capsule is an extruded circle
public let b2_capsuleShape = b2ShapeType(rawValue: 1)
/// A line segment
public let b2_segmentShape = b2ShapeType(rawValue: 2)
/// A convex polygon
public let b2_polygonShape = b2ShapeType(rawValue: 3)
/// A line segment owned by a chain shape
public let b2_chainSegmentShape = b2ShapeType(rawValue: 4)
/// The number of shape types
public let b2_shapeTypeCount = b2ShapeType(rawValue: 5)

/// The surface material groups together parameters related to the shape surface, which is the 2D
/// boundary. Surface materials allow chain shapes to have per segment properties.
/// @ingroup shape
public struct b2SurfaceMaterial: Sendable {
    /// The Coulomb (dry) friction coefficient, usually in the range [0,1].
    public var friction: Float
    /// The coefficient of restitution (bounce) usually in the range [0,1].
    /// https://en.wikipedia.org/wiki/Coefficient_of_restitution
    public var restitution: Float
    /// The rolling resistance usually in the range [0,1].
    public var rollingResistance: Float
    /// The tangent speed for conveyor belts
    public var tangentSpeed: Float
    /// User material identifier. This is passed with query results and to friction and restitution
    /// combining functions. It is not used internally.
    public var userMaterialId: UInt64
    /// Custom debug draw color.
    public var customColor: UInt32

    /// C's trailing padding, as a field: Swift lays a following field into
    /// a struct's tail padding and C doesn't, so a struct that holds this
    /// one would otherwise place its next field before C's.
    var _tailPadding: UInt32 = 0

    public init(friction: Float = 0, restitution: Float = 0, rollingResistance: Float = 0, tangentSpeed: Float = 0, userMaterialId: UInt64 = 0, customColor: UInt32 = 0) {
        self.friction = friction
        self.restitution = restitution
        self.rollingResistance = rollingResistance
        self.tangentSpeed = tangentSpeed
        self.userMaterialId = userMaterialId
        self.customColor = customColor
    }
}

/// Used to create a shape. This is a temporary object used to bundle shape creation parameters. You
/// may use the same shape definition to create multiple shapes. Must be initialized using
/// b2DefaultShapeDef().
/// @ingroup shape
public struct b2ShapeDef {
    /// Use this to store application specific shape data.
    public var userData: UnsafeMutableRawPointer?
    /// The surface material for this shape.
    public var material: b2SurfaceMaterial
    /// The density, usually in kg/m^2. This is not part of the surface material because this is for
    /// the interior, which may have other considerations, such as being hollow. For example a wood
    /// barrel may be hollow or full of water.
    public var density: Float
    /// Collision filtering data.
    public var filter: b2Filter
    /// Enable custom filtering. Only one of the two shapes needs to enable custom filtering. See
    /// b2World_SetCustomFilterCallback.
    public var enableCustomFiltering: Bool
    /// A sensor shape generates overlap events but never generates a collision response. Fast
    /// moving sensors may miss overlaps. Instead, use a ray or shape cast for those scenarios.
    /// Sensors still contribute to the body mass if they have non-zero density.
    /// @note Sensor events are disabled by default.
    /// @see enableSensorEvents
    public var isSensor: Bool
    /// Enable sensor events for this shape. This applies to sensors and non-sensors. Both shapes
    /// involved must have this flag set to true. False by default, even for sensors.
    public var enableSensorEvents: Bool
    /// Enable contact events for this shape. Only applies to kinematic and dynamic bodies. Only one
    /// shape involved needs this flag set to true. Ignored for sensors. False by default.
    public var enableContactEvents: Bool
    /// Enable hit events for this shape. Only applies to kinematic and dynamic bodies. Only one
    /// shape involved needs this flag set to true. Ignored for sensors. False by default.
    public var enableHitEvents: Bool
    /// Enable pre-solve contact events for this shape. Only applies to dynamic bodies. These are
    /// expensive and must be carefully handled due to multithreading. Ignored for sensors.
    public var enablePreSolveEvents: Bool
    /// When shapes are created they will scan the environment for collision the next time step.
    /// This can significantly slow down static body creation when there are many static shapes.
    /// This flag is ignored for dynamic and kinematic shapes which always invoke contact creation.
    public var invokeContactCreation: Bool
    /// Should the body update the mass properties when this shape is created. Default is true.
    /// Warning: if this is false, you MUST call b2Body_UpdateMassFromShapes or b2Body_SetMassData
    /// before simulating the world.
    public var updateBodyMass: Bool
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(userData: UnsafeMutableRawPointer? = nil, material: b2SurfaceMaterial = b2SurfaceMaterial(), density: Float = 0, filter: b2Filter = b2Filter(), enableCustomFiltering: Bool = false, isSensor: Bool = false, enableSensorEvents: Bool = false, enableContactEvents: Bool = false, enableHitEvents: Bool = false, enablePreSolveEvents: Bool = false, invokeContactCreation: Bool = false, updateBodyMass: Bool = false, internalValue: Int32 = 0) {
        self.userData = userData
        self.material = material
        self.density = density
        self.filter = filter
        self.enableCustomFiltering = enableCustomFiltering
        self.isSensor = isSensor
        self.enableSensorEvents = enableSensorEvents
        self.enableContactEvents = enableContactEvents
        self.enableHitEvents = enableHitEvents
        self.enablePreSolveEvents = enablePreSolveEvents
        self.invokeContactCreation = invokeContactCreation
        self.updateBodyMass = updateBodyMass
        self.internalValue = internalValue
    }
}

/// Used to create a chain of line segments. This is designed to eliminate ghost collisions with
/// some limitations.
/// - chains are one-sided
/// - chains have no mass and should be used on static bodies
/// - chains have a counter-clockwise winding order (normal points right of segment direction)
/// - chains are either a loop or open
/// - the distance between any two points must be greater than B2_LINEAR_SLOP
/// - a chain shape should not self intersect (this is not validated)
/// - an open chain shape needs a leading and trailing ghost point.
/// - you may overlap two open chains using the ghost points to get smooth collision.
/// - a chain shape creates multiple line segment shapes on the body
/// https://en.wikipedia.org/wiki/Polygonal_chain
/// Must be initialized using b2DefaultChainDef().
/// @warning Do not use chain shapes unless you understand the limitations. This is an advanced
/// feature.
/// @ingroup chain
public struct b2ChainDef {
    /// Use this to store application specific shape data.
    public var userData: UnsafeMutableRawPointer?
    /// Array of chain points. Each consecutive pair forms a segment. For a loop the last and first
    /// point form a segment. Cloned.
    public var points: UnsafePointer<b2Vec2>?
    /// The point count. At least 2 for an open chain and at least 3 for a loop.
    /// segmentCount = isLoop ? pointCount : pointCount - 1
    public var pointCount: Int32
    /// Leading ghost point for an open chain. Distance from first point must be greater than
    /// B2_LINEAR_SLOP. Ignored for loops.
    public var ghost1: b2Vec2
    /// Ending ghost point for an open chain. Distance from last point must be greater than
    /// B2_LINEAR_SLOP. Ignored for loops.
    public var ghost2: b2Vec2
    /// One material for the whole chain or one for each segment. Cloned.
    public var materials: UnsafePointer<b2SurfaceMaterial>?
    /// The material count. Must be 1 or the segment count.
    public var materialCount: Int32
    /// Contact filtering data.
    public var filter: b2Filter
    /// Indicates a closed chain formed by connecting the first and last point.
    public var isLoop: Bool
    /// Enable sensors to detect this chain. False by default.
    public var enableSensorEvents: Bool
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(userData: UnsafeMutableRawPointer? = nil, points: UnsafePointer<b2Vec2>? = nil, pointCount: Int32 = 0, ghost1: b2Vec2 = b2Vec2(), ghost2: b2Vec2 = b2Vec2(), materials: UnsafePointer<b2SurfaceMaterial>? = nil, materialCount: Int32 = 0, filter: b2Filter = b2Filter(), isLoop: Bool = false, enableSensorEvents: Bool = false, internalValue: Int32 = 0) {
        self.userData = userData
        self.points = points
        self.pointCount = pointCount
        self.ghost1 = ghost1
        self.ghost2 = ghost2
        self.materials = materials
        self.materialCount = materialCount
        self.filter = filter
        self.isLoop = isLoop
        self.enableSensorEvents = enableSensorEvents
        self.internalValue = internalValue
    }
}

/// Profiling data. Times are in milliseconds.
/// @ingroup world
public struct b2Profile: Sendable {
    public var step: Float
    public var pairs: Float
    public var collide: Float
    public var solve: Float
    public var solverSetup: Float
    public var constraints: Float
    public var prepareConstraints: Float
    public var integrateVelocities: Float
    public var warmStart: Float
    public var solveImpulses: Float
    public var integratePositions: Float
    public var relaxImpulses: Float
    public var restitution: Float
    public var storeImpulses: Float
    public var splitIslands: Float
    public var transforms: Float
    public var sensorHits: Float
    public var jointEvents: Float
    public var hitEvents: Float
    public var refit: Float
    public var bullets: Float
    public var sleepIslands: Float
    public var sensors: Float

    public init(step: Float = 0, pairs: Float = 0, collide: Float = 0, solve: Float = 0, solverSetup: Float = 0, constraints: Float = 0, prepareConstraints: Float = 0, integrateVelocities: Float = 0, warmStart: Float = 0, solveImpulses: Float = 0, integratePositions: Float = 0, relaxImpulses: Float = 0, restitution: Float = 0, storeImpulses: Float = 0, splitIslands: Float = 0, transforms: Float = 0, sensorHits: Float = 0, jointEvents: Float = 0, hitEvents: Float = 0, refit: Float = 0, bullets: Float = 0, sleepIslands: Float = 0, sensors: Float = 0) {
        self.step = step
        self.pairs = pairs
        self.collide = collide
        self.solve = solve
        self.solverSetup = solverSetup
        self.constraints = constraints
        self.prepareConstraints = prepareConstraints
        self.integrateVelocities = integrateVelocities
        self.warmStart = warmStart
        self.solveImpulses = solveImpulses
        self.integratePositions = integratePositions
        self.relaxImpulses = relaxImpulses
        self.restitution = restitution
        self.storeImpulses = storeImpulses
        self.splitIslands = splitIslands
        self.transforms = transforms
        self.sensorHits = sensorHits
        self.jointEvents = jointEvents
        self.hitEvents = hitEvents
        self.refit = refit
        self.bullets = bullets
        self.sleepIslands = sleepIslands
        self.sensors = sensors
    }
}

/// Counters that give details of the simulation size.
/// @ingroup world
public struct b2Counters: Sendable {
    public var byteCount: Int
    public var bodyCount: Int32
    public var shapeCount: Int32
    public var contactCount: Int32
    public var jointCount: Int32
    public var islandCount: Int32
    public var stackUsed: Int32
    public var staticTreeHeight: Int32
    public var treeHeight: Int32
    public var taskCount: Int32
    public var colorCounts: FixedArray24<Int32>
    /// Number of contacts touched by the collide pass (graph contacts + awake-set non-touching).
    public var awakeContactCount: Int32
    /// Number of contacts recycled in the most recent step.
    public var recycledContactCount: Int32

    public init(byteCount: Int = 0, bodyCount: Int32 = 0, shapeCount: Int32 = 0, contactCount: Int32 = 0, jointCount: Int32 = 0, islandCount: Int32 = 0, stackUsed: Int32 = 0, staticTreeHeight: Int32 = 0, treeHeight: Int32 = 0, taskCount: Int32 = 0, colorCounts: FixedArray24<Int32> = FixedArray24(repeating: 0), awakeContactCount: Int32 = 0, recycledContactCount: Int32 = 0) {
        self.byteCount = byteCount
        self.bodyCount = bodyCount
        self.shapeCount = shapeCount
        self.contactCount = contactCount
        self.jointCount = jointCount
        self.islandCount = islandCount
        self.stackUsed = stackUsed
        self.staticTreeHeight = staticTreeHeight
        self.treeHeight = treeHeight
        self.taskCount = taskCount
        self.colorCounts = colorCounts
        self.awakeContactCount = awakeContactCount
        self.recycledContactCount = recycledContactCount
    }
}

/// Joint type enumeration
/// 
/// This is useful because all joint types use b2JointId and sometimes you want to get the type of a
/// joint.
/// @ingroup joint
public struct b2JointType: RawRepresentable, Equatable, Sendable {
    public var rawValue: UInt32

    @inline(__always)
    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

/// constrain the distance between two points
public let b2_distanceJoint = b2JointType(rawValue: 0)
/// filter collision between two bodies
public let b2_filterJoint = b2JointType(rawValue: 1)
/// fully control the movement of a body
public let b2_motorJoint = b2JointType(rawValue: 2)
/// control the movement of the dynamic character mover
public let b2_moverJoint = b2JointType(rawValue: 3)
/// ground interaction for the dynamic character mover
public let b2_pogoJoint = b2JointType(rawValue: 4)
/// slide along an axis
public let b2_prismaticJoint = b2JointType(rawValue: 5)
/// rotate around a pivot
public let b2_revoluteJoint = b2JointType(rawValue: 6)
/// bring two bodies together with some flex
public let b2_weldJoint = b2JointType(rawValue: 7)
/// wheel spins with shock absorber
public let b2_wheelJoint = b2JointType(rawValue: 8)

/// Base joint definition used by all joint types. The local frames are measured from the body's
/// origin rather than the center of mass because:
/// 1. you might not know where the center of mass will be.
/// 2. if you add/remove shapes from a body and recompute the mass, the joints will be broken.
/// @ingroup joint
public struct b2JointDef {
    /// User data pointer
    public var userData: UnsafeMutableRawPointer?
    /// The first attached body
    public var bodyIdA: b2BodyId
    /// The second attached body
    public var bodyIdB: b2BodyId
    /// The first local joint frame
    public var localFrameA: b2Transform
    /// The second local joint frame
    public var localFrameB: b2Transform
    /// Force threshold for joint events
    public var forceThreshold: Float
    /// Torque threshold for joint events
    public var torqueThreshold: Float
    /// Constraint hertz (advanced feature)
    public var constraintHertz: Float
    /// Constraint damping ratio (advanced feature)
    public var constraintDampingRatio: Float
    /// Debug draw scale
    public var drawScale: Float
    /// Set this flag to true if the attached bodies should collide
    public var collideConnected: Bool

    /// C's trailing padding, as a field: Swift lays a following field into
    /// a struct's tail padding and C doesn't, so a struct that holds this
    /// one would otherwise place its next field before C's.
    var _tailPadding: (UInt8, UInt8, UInt8) = (0, 0, 0)

    public init(userData: UnsafeMutableRawPointer? = nil, bodyIdA: b2BodyId = b2BodyId(), bodyIdB: b2BodyId = b2BodyId(), localFrameA: b2Transform = b2Transform(), localFrameB: b2Transform = b2Transform(), forceThreshold: Float = 0, torqueThreshold: Float = 0, constraintHertz: Float = 0, constraintDampingRatio: Float = 0, drawScale: Float = 0, collideConnected: Bool = false) {
        self.userData = userData
        self.bodyIdA = bodyIdA
        self.bodyIdB = bodyIdB
        self.localFrameA = localFrameA
        self.localFrameB = localFrameB
        self.forceThreshold = forceThreshold
        self.torqueThreshold = torqueThreshold
        self.constraintHertz = constraintHertz
        self.constraintDampingRatio = constraintDampingRatio
        self.drawScale = drawScale
        self.collideConnected = collideConnected
    }
}

/// Distance joint definition Connects a point on body A with a point on body B by a segment. Useful
/// for ropes and springs.
/// @ingroup distance_joint
public struct b2DistanceJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// The rest length of this joint. Clamped to a stable minimum value.
    public var length: Float
    /// Enable the distance constraint to behave like a spring. If false then the distance joint
    /// will be rigid, overriding the limit and motor.
    public var enableSpring: Bool
    /// The lower spring force controls how much tension it can sustain.
    public var lowerSpringForce: Float
    /// The upper spring force controls how much compression it can sustain.
    public var upperSpringForce: Float
    /// The spring linear stiffness Hertz, cycles per second.
    public var hertz: Float
    /// The spring linear damping ratio, non-dimensional
    public var dampingRatio: Float
    /// Enable/disable the joint limit
    public var enableLimit: Bool
    /// Minimum length for limit. Clamped to a stable minimum value.
    public var minLength: Float
    /// Maximum length for limit. Must be greater than or equal to the minimum length.
    public var maxLength: Float
    /// Enable/disable the joint motor
    public var enableMotor: Bool
    /// The maximum motor force, usually in newtons
    public var maxMotorForce: Float
    /// The desired motor speed, usually in meters per second
    public var motorSpeed: Float
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), length: Float = 0, enableSpring: Bool = false, lowerSpringForce: Float = 0, upperSpringForce: Float = 0, hertz: Float = 0, dampingRatio: Float = 0, enableLimit: Bool = false, minLength: Float = 0, maxLength: Float = 0, enableMotor: Bool = false, maxMotorForce: Float = 0, motorSpeed: Float = 0, internalValue: Int32 = 0) {
        self.base = base
        self.length = length
        self.enableSpring = enableSpring
        self.lowerSpringForce = lowerSpringForce
        self.upperSpringForce = upperSpringForce
        self.hertz = hertz
        self.dampingRatio = dampingRatio
        self.enableLimit = enableLimit
        self.minLength = minLength
        self.maxLength = maxLength
        self.enableMotor = enableMotor
        self.maxMotorForce = maxMotorForce
        self.motorSpeed = motorSpeed
        self.internalValue = internalValue
    }
}

/// A filter joint is used to disable collision between two specific bodies.
/// 
/// @ingroup filter_joint
public struct b2FilterJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), internalValue: Int32 = 0) {
        self.base = base
        self.internalValue = internalValue
    }
}

/// A motor joint is used to control the relative velocity and/or transform between two bodies. With
/// a velocity of zero this acts like top-down friction.
/// @ingroup motor_joint
public struct b2MotorJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// The desired linear velocity
    public var linearVelocity: b2Vec2
    /// The maximum motor force in newtons
    public var maxVelocityForce: Float
    /// The desired angular velocity
    public var angularVelocity: Float
    /// The maximum motor torque in newton-meters
    public var maxVelocityTorque: Float
    /// Linear spring hertz for position control
    public var linearHertz: Float
    /// Linear spring damping ratio
    public var linearDampingRatio: Float
    /// Maximum spring force in newtons
    public var maxSpringForce: Float
    /// Angular spring hertz for position control
    public var angularHertz: Float
    /// Angular spring damping ratio
    public var angularDampingRatio: Float
    /// Maximum spring torque in newton-meters
    public var maxSpringTorque: Float
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), linearVelocity: b2Vec2 = b2Vec2(), maxVelocityForce: Float = 0, angularVelocity: Float = 0, maxVelocityTorque: Float = 0, linearHertz: Float = 0, linearDampingRatio: Float = 0, maxSpringForce: Float = 0, angularHertz: Float = 0, angularDampingRatio: Float = 0, maxSpringTorque: Float = 0, internalValue: Int32 = 0) {
        self.base = base
        self.linearVelocity = linearVelocity
        self.maxVelocityForce = maxVelocityForce
        self.angularVelocity = angularVelocity
        self.maxVelocityTorque = maxVelocityTorque
        self.linearHertz = linearHertz
        self.linearDampingRatio = linearDampingRatio
        self.maxSpringForce = maxSpringForce
        self.angularHertz = angularHertz
        self.angularDampingRatio = angularDampingRatio
        self.maxSpringTorque = maxSpringTorque
        self.internalValue = internalValue
    }
}

/// A mover joint is used to move a dynamic character mover through velocity commands. The x and y
/// directions are handled separately. Does not affect rotation.
/// @ingroup mover_joint
public struct b2MoverJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// The desired linear velocity
    public var linearVelocity: b2Vec2
    /// The maximum motor force in newtons.
    public var maxVelocityForce: b2Vec2
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), linearVelocity: b2Vec2 = b2Vec2(), maxVelocityForce: b2Vec2 = b2Vec2(), internalValue: Int32 = 0) {
        self.base = base
        self.linearVelocity = linearVelocity
        self.maxVelocityForce = maxVelocityForce
        self.internalValue = internalValue
    }
}

/// Pogo joint definition
/// @ingroup pogo_joint
public struct b2PogoJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// Normal vector at the contact
    public var normal: b2Vec2
    /// The spring stiffness Hertz, cycles per second
    public var hertz: Float
    /// The spring damping ratio, non-dimensional
    public var dampingRatio: Float
    /// Spring length.
    public var restLength: Float
    /// Maximum tension force. Controls how sticky the mover is to ground.
    public var maxTensionForce: Float
    /// Maximum compression force. How hard the pogo pushes the mover up from the ground.
    public var maxCompressionForce: Float
    /// The initial pogo internal impulse. The pogo is typically recreated every frame. This gives a
    /// way to move the internal state forward for smoother spring behavior.
    public var impulse: Float
    /// The initial pogo internal velocity. The pogo is typically recreated every frame. This gives
    /// a way to move the internal state forward for smoother spring behavior.
    public var velocity: Float
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), normal: b2Vec2 = b2Vec2(), hertz: Float = 0, dampingRatio: Float = 0, restLength: Float = 0, maxTensionForce: Float = 0, maxCompressionForce: Float = 0, impulse: Float = 0, velocity: Float = 0, internalValue: Int32 = 0) {
        self.base = base
        self.normal = normal
        self.hertz = hertz
        self.dampingRatio = dampingRatio
        self.restLength = restLength
        self.maxTensionForce = maxTensionForce
        self.maxCompressionForce = maxCompressionForce
        self.impulse = impulse
        self.velocity = velocity
        self.internalValue = internalValue
    }
}

/// Prismatic joint definition Body B may slide along the x-axis in local frame A. Body B cannot
/// rotate relative to body A. The joint translation is zero when the local frame origins coincide
/// in world space.
/// @ingroup prismatic_joint
public struct b2PrismaticJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// Enable a linear spring along the prismatic joint axis
    public var enableSpring: Bool
    /// The spring stiffness Hertz, cycles per second
    public var hertz: Float
    /// The spring damping ratio, non-dimensional
    public var dampingRatio: Float
    /// The target translation for the joint in meters. The spring-damper will drive to this
    /// translation.
    public var targetTranslation: Float
    /// Enable/disable the joint limit
    public var enableLimit: Bool
    /// The lower translation limit
    public var lowerTranslation: Float
    /// The upper translation limit
    public var upperTranslation: Float
    /// Enable/disable the joint motor
    public var enableMotor: Bool
    /// The maximum motor force, typically in newtons
    public var maxMotorForce: Float
    /// The desired motor speed, typically in meters per second
    public var motorSpeed: Float
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), enableSpring: Bool = false, hertz: Float = 0, dampingRatio: Float = 0, targetTranslation: Float = 0, enableLimit: Bool = false, lowerTranslation: Float = 0, upperTranslation: Float = 0, enableMotor: Bool = false, maxMotorForce: Float = 0, motorSpeed: Float = 0, internalValue: Int32 = 0) {
        self.base = base
        self.enableSpring = enableSpring
        self.hertz = hertz
        self.dampingRatio = dampingRatio
        self.targetTranslation = targetTranslation
        self.enableLimit = enableLimit
        self.lowerTranslation = lowerTranslation
        self.upperTranslation = upperTranslation
        self.enableMotor = enableMotor
        self.maxMotorForce = maxMotorForce
        self.motorSpeed = motorSpeed
        self.internalValue = internalValue
    }
}

/// Revolute joint definition A point on body B is fixed to a point on body A. Allows relative
/// rotation.
/// @ingroup revolute_joint
public struct b2RevoluteJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// The target angle for the joint in radians. The spring-damper will drive to this angle.
    public var targetAngle: Float
    /// Enable a rotational spring on the revolute hinge axis
    public var enableSpring: Bool
    /// The spring stiffness Hertz, cycles per second
    public var hertz: Float
    /// The spring damping ratio, non-dimensional
    public var dampingRatio: Float
    /// A flag to enable joint limits
    public var enableLimit: Bool
    /// The lower angle for the joint limit in radians. Minimum of -0.99*pi radians.
    public var lowerAngle: Float
    /// The upper angle for the joint limit in radians. Maximum of 0.99*pi radians.
    public var upperAngle: Float
    /// A flag to enable the joint motor
    public var enableMotor: Bool
    /// The maximum motor torque, typically in newton-meters
    public var maxMotorTorque: Float
    /// The desired motor speed in radians per second
    public var motorSpeed: Float
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), targetAngle: Float = 0, enableSpring: Bool = false, hertz: Float = 0, dampingRatio: Float = 0, enableLimit: Bool = false, lowerAngle: Float = 0, upperAngle: Float = 0, enableMotor: Bool = false, maxMotorTorque: Float = 0, motorSpeed: Float = 0, internalValue: Int32 = 0) {
        self.base = base
        self.targetAngle = targetAngle
        self.enableSpring = enableSpring
        self.hertz = hertz
        self.dampingRatio = dampingRatio
        self.enableLimit = enableLimit
        self.lowerAngle = lowerAngle
        self.upperAngle = upperAngle
        self.enableMotor = enableMotor
        self.maxMotorTorque = maxMotorTorque
        self.motorSpeed = motorSpeed
        self.internalValue = internalValue
    }
}

/// Weld joint definition Connects two bodies together rigidly. This constraint provides springs to
/// mimic soft-body simulation.
/// @note The approximate solver in Box2D cannot hold many bodies together rigidly
/// @ingroup weld_joint
public struct b2WeldJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// Linear stiffness expressed as Hertz (cycles per second). Use zero for maximum stiffness.
    public var linearHertz: Float
    /// Angular stiffness as Hertz (cycles per second). Use zero for maximum stiffness.
    public var angularHertz: Float
    /// Linear damping ratio, non-dimensional. Use 1 for critical damping.
    public var linearDampingRatio: Float
    /// Angular damping ratio, non-dimensional. Use 1 for critical damping.
    public var angularDampingRatio: Float
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), linearHertz: Float = 0, angularHertz: Float = 0, linearDampingRatio: Float = 0, angularDampingRatio: Float = 0, internalValue: Int32 = 0) {
        self.base = base
        self.linearHertz = linearHertz
        self.angularHertz = angularHertz
        self.linearDampingRatio = linearDampingRatio
        self.angularDampingRatio = angularDampingRatio
        self.internalValue = internalValue
    }
}

/// Wheel joint definition Body B is a wheel that may rotate freely and slide along the local x-axis
/// in frame A. The joint translation is zero when the local frame origins coincide in world space.
/// @ingroup wheel_joint
public struct b2WheelJointDef {
    /// Base joint definition
    public var base: b2JointDef
    /// Enable a linear spring along the local axis
    public var enableSpring: Bool
    /// Spring stiffness in Hertz
    public var hertz: Float
    /// Spring damping ratio, non-dimensional
    public var dampingRatio: Float
    /// Enable/disable the joint linear limit
    public var enableLimit: Bool
    /// The lower translation limit
    public var lowerTranslation: Float
    /// The upper translation limit
    public var upperTranslation: Float
    /// Enable/disable the joint rotational motor
    public var enableMotor: Bool
    /// The maximum motor torque, typically in newton-meters
    public var maxMotorTorque: Float
    /// The desired motor speed in radians per second
    public var motorSpeed: Float
    /// Used internally to detect a valid definition. DO NOT SET.
    public var internalValue: Int32

    public init(base: b2JointDef = b2JointDef(), enableSpring: Bool = false, hertz: Float = 0, dampingRatio: Float = 0, enableLimit: Bool = false, lowerTranslation: Float = 0, upperTranslation: Float = 0, enableMotor: Bool = false, maxMotorTorque: Float = 0, motorSpeed: Float = 0, internalValue: Int32 = 0) {
        self.base = base
        self.enableSpring = enableSpring
        self.hertz = hertz
        self.dampingRatio = dampingRatio
        self.enableLimit = enableLimit
        self.lowerTranslation = lowerTranslation
        self.upperTranslation = upperTranslation
        self.enableMotor = enableMotor
        self.maxMotorTorque = maxMotorTorque
        self.motorSpeed = motorSpeed
        self.internalValue = internalValue
    }
}

/// The explosion definition is used to configure options for explosions. Explosions consider shape
/// geometry when computing the impulse.
/// @ingroup world
public struct b2ExplosionDef: Sendable {
    /// Mask bits to filter shapes
    public var maskBits: UInt64
    /// The center of the explosion in world space
    public var position: b2Pos
    /// The radius of the explosion
    public var radius: Float
    /// The falloff distance beyond the radius. Impulse is reduced to zero at this distance.
    public var falloff: Float
    /// Impulse per unit length. This applies an impulse according to the shape perimeter that is
    /// facing the explosion. Explosions only apply to circles, capsules, and polygons. This may be
    /// negative for implosions.
    public var impulsePerLength: Float

    public init(maskBits: UInt64 = 0, position: b2Pos = b2Pos(), radius: Float = 0, falloff: Float = 0, impulsePerLength: Float = 0) {
        self.maskBits = maskBits
        self.position = position
        self.radius = radius
        self.falloff = falloff
        self.impulsePerLength = impulsePerLength
    }
}

/// A begin touch event is generated when a shape starts to overlap a sensor shape.
public struct b2SensorBeginTouchEvent: Sendable {
    /// The id of the sensor shape
    public var sensorShapeId: b2ShapeId
    /// The id of the shape that began touching the sensor shape
    public var visitorShapeId: b2ShapeId

    public init(sensorShapeId: b2ShapeId = b2ShapeId(), visitorShapeId: b2ShapeId = b2ShapeId()) {
        self.sensorShapeId = sensorShapeId
        self.visitorShapeId = visitorShapeId
    }
}

/// An end touch event is generated when a shape stops overlapping a sensor shape. Normally this
/// event is generated from simulation movement. However, this event can also be generated from API
/// interactions: setting the body transform, destroying a body or shape, or changing a filter. You
/// will also get an end event if the sensor is destroyed. Therefore you should always confirm the
/// shape id is valid using b2Shape_IsValid.
public struct b2SensorEndTouchEvent: Sendable {
    /// The id of the sensor shape
    /// @warning this shape may have been destroyed
    /// @see b2Shape_IsValid
    public var sensorShapeId: b2ShapeId
    /// The id of the shape that stopped touching the sensor shape
    /// @warning this shape may have been destroyed
    /// @see b2Shape_IsValid
    public var visitorShapeId: b2ShapeId

    public init(sensorShapeId: b2ShapeId = b2ShapeId(), visitorShapeId: b2ShapeId = b2ShapeId()) {
        self.sensorShapeId = sensorShapeId
        self.visitorShapeId = visitorShapeId
    }
}

/// Sensor events are buffered in the world and are available as begin/end overlap event arrays
/// after the time step is complete. Note: these may become invalid if bodies and/or shapes are
/// destroyed
public struct b2SensorEvents {
    /// Array of sensor begin touch events
    public var beginEvents: UnsafeMutablePointer<b2SensorBeginTouchEvent>?
    /// Array of sensor end touch events
    public var endEvents: UnsafeMutablePointer<b2SensorEndTouchEvent>?
    /// The number of begin touch events
    public var beginCount: Int32
    /// The number of end touch events
    public var endCount: Int32

    public init(beginEvents: UnsafeMutablePointer<b2SensorBeginTouchEvent>? = nil, endEvents: UnsafeMutablePointer<b2SensorEndTouchEvent>? = nil, beginCount: Int32 = 0, endCount: Int32 = 0) {
        self.beginEvents = beginEvents
        self.endEvents = endEvents
        self.beginCount = beginCount
        self.endCount = endCount
    }
}

/// A begin touch event is generated when two shapes begin touching.
public struct b2ContactBeginTouchEvent: Sendable {
    /// Id of the first shape
    public var shapeIdA: b2ShapeId
    /// Id of the second shape
    public var shapeIdB: b2ShapeId
    /// The transient contact id. This contact may be destroyed automatically when the world is
    /// modified or simulated. Use b2Contact_IsValid before using this id.
    public var contactId: b2ContactId

    public init(shapeIdA: b2ShapeId = b2ShapeId(), shapeIdB: b2ShapeId = b2ShapeId(), contactId: b2ContactId = b2ContactId()) {
        self.shapeIdA = shapeIdA
        self.shapeIdB = shapeIdB
        self.contactId = contactId
    }
}

/// An end touch event is generated when two shapes stop touching. You will get an end event if you
/// do anything that destroys contacts previous to the last world step. These include things like
/// setting the transform, destroying a body or shape, or changing a filter or body type.
public struct b2ContactEndTouchEvent: Sendable {
    /// Id of the first shape
    /// @warning this shape may have been destroyed
    /// @see b2Shape_IsValid
    public var shapeIdA: b2ShapeId
    /// Id of the second shape
    /// @warning this shape may have been destroyed
    /// @see b2Shape_IsValid
    public var shapeIdB: b2ShapeId
    /// Id of the contact.
    /// @warning this contact may have been destroyed
    /// @see b2Contact_IsValid
    public var contactId: b2ContactId

    public init(shapeIdA: b2ShapeId = b2ShapeId(), shapeIdB: b2ShapeId = b2ShapeId(), contactId: b2ContactId = b2ContactId()) {
        self.shapeIdA = shapeIdA
        self.shapeIdB = shapeIdB
        self.contactId = contactId
    }
}

/// A hit event is generated when two shapes collide with a speed faster than the hit event
/// threshold. This may be reported for speculative contacts that have a confirmed impulse.
public struct b2ContactHitEvent: Sendable {
    /// Id of the first shape
    public var shapeIdA: b2ShapeId
    /// Id of the second shape
    public var shapeIdB: b2ShapeId
    /// Id of the contact.
    /// @warning this contact may have been destroyed
    /// @see b2Contact_IsValid
    public var contactId: b2ContactId
    /// Point where the shapes hit. This is a mid-point between the two surfaces. It could be a
    /// speculative point where the shapes were not touching at the beginning of the time step. The
    /// point is reconstructed after the step, so when both bodies are moving it may trail the
    /// impact by up to one step of motion.
    public var point: b2Pos
    /// Normal vector pointing from shape A to shape B
    public var normal: b2Vec2
    /// The speed the shapes are approaching. Always positive. Typically in meters per second.
    public var approachSpeed: Float

    public init(shapeIdA: b2ShapeId = b2ShapeId(), shapeIdB: b2ShapeId = b2ShapeId(), contactId: b2ContactId = b2ContactId(), point: b2Pos = b2Pos(), normal: b2Vec2 = b2Vec2(), approachSpeed: Float = 0) {
        self.shapeIdA = shapeIdA
        self.shapeIdB = shapeIdB
        self.contactId = contactId
        self.point = point
        self.normal = normal
        self.approachSpeed = approachSpeed
    }
}

/// Contact events are buffered in the Box2D world and are available as event arrays after the time
/// step is complete. Note: these may become invalid if bodies and/or shapes are destroyed
public struct b2ContactEvents {
    /// Array of begin touch events
    public var beginEvents: UnsafeMutablePointer<b2ContactBeginTouchEvent>?
    /// Array of end touch events
    public var endEvents: UnsafeMutablePointer<b2ContactEndTouchEvent>?
    /// Array of hit events
    public var hitEvents: UnsafeMutablePointer<b2ContactHitEvent>?
    /// Number of begin touch events
    public var beginCount: Int32
    /// Number of end touch events
    public var endCount: Int32
    /// Number of hit events
    public var hitCount: Int32

    public init(beginEvents: UnsafeMutablePointer<b2ContactBeginTouchEvent>? = nil, endEvents: UnsafeMutablePointer<b2ContactEndTouchEvent>? = nil, hitEvents: UnsafeMutablePointer<b2ContactHitEvent>? = nil, beginCount: Int32 = 0, endCount: Int32 = 0, hitCount: Int32 = 0) {
        self.beginEvents = beginEvents
        self.endEvents = endEvents
        self.hitEvents = hitEvents
        self.beginCount = beginCount
        self.endCount = endCount
        self.hitCount = hitCount
    }
}

/// Body move events triggered when a body moves. Triggered when a body moves due to simulation. Not
/// reported for bodies moved by the user. This also has a flag to indicate that the body went to
/// sleep so the application can also sleep that actor/entity/object associated with the body. On
/// the other hand if the flag does not indicate the body went to sleep then the application can
/// treat the actor/entity/object associated with the body as awake. This is an efficient way for an
/// application to update game object transforms rather than calling functions such as
/// b2Body_GetTransform() because this data is delivered as a contiguous array and it is only
/// populated with bodies that have moved.
/// @note If sleeping is disabled all dynamic and kinematic bodies will trigger move events.
public struct b2BodyMoveEvent {
    /// The body user data.
    public var userData: UnsafeMutableRawPointer?
    /// The world transform of the body.
    public var transform: b2WorldTransform
    /// The id of the body that moved.
    public var bodyId: b2BodyId
    /// Did the body fall asleep this time step?
    public var fellAsleep: Bool

    public init(userData: UnsafeMutableRawPointer? = nil, transform: b2WorldTransform = b2WorldTransform(), bodyId: b2BodyId = b2BodyId(), fellAsleep: Bool = false) {
        self.userData = userData
        self.transform = transform
        self.bodyId = bodyId
        self.fellAsleep = fellAsleep
    }
}

/// Body events are buffered in the Box2D world and are available as event arrays after the time
/// step is complete. Note: this data becomes invalid if bodies are destroyed
public struct b2BodyEvents {
    /// Array of move events
    public var moveEvents: UnsafeMutablePointer<b2BodyMoveEvent>?
    /// Number of move events
    public var moveCount: Int32

    public init(moveEvents: UnsafeMutablePointer<b2BodyMoveEvent>? = nil, moveCount: Int32 = 0) {
        self.moveEvents = moveEvents
        self.moveCount = moveCount
    }
}

/// Joint events report joints that are awake and have a force and/or torque exceeding the
/// threshold. The observed forces and torques are not returned for efficiency reasons.
public struct b2JointEvent {
    /// The joint id
    public var jointId: b2JointId
    /// The user data from the joint for convenience
    public var userData: UnsafeMutableRawPointer?

    public init(jointId: b2JointId = b2JointId(), userData: UnsafeMutableRawPointer? = nil) {
        self.jointId = jointId
        self.userData = userData
    }
}

/// Joint events are buffered in the world and are available as event arrays after the time step is
/// complete. Note: this data becomes invalid if joints are destroyed
public struct b2JointEvents {
    /// Array of events
    public var jointEvents: UnsafeMutablePointer<b2JointEvent>?
    /// Number of events
    public var count: Int32

    public init(jointEvents: UnsafeMutablePointer<b2JointEvent>? = nil, count: Int32 = 0) {
        self.jointEvents = jointEvents
        self.count = count
    }
}

/// The contact data for two shapes. By convention the manifold normal points from shape A to shape
/// B.
/// @see b2Shape_GetContactData() and b2Body_GetContactData()
/// @ingroup contact
public struct b2ContactData: Sendable {
    /// The contact id. You may hold onto this to track a contact across time steps. This id may
    /// become orphaned. Use b2Contact_IsValid before using it for other functions.
    public var contactId: b2ContactId
    /// The first shape id.
    public var shapeIdA: b2ShapeId
    /// The second shape id.
    public var shapeIdB: b2ShapeId
    /// The manifold copied from the contact.
    public var manifold: b2Manifold

    public init(contactId: b2ContactId = b2ContactId(), shapeIdA: b2ShapeId = b2ShapeId(), shapeIdB: b2ShapeId = b2ShapeId(), manifold: b2Manifold = b2Manifold()) {
        self.contactId = contactId
        self.shapeIdA = shapeIdA
        self.shapeIdB = shapeIdB
        self.manifold = manifold
    }
}

/// These colors are used for debug draw and mostly match the named SVG colors.
/// See https://www.rapidtables.com/web/color/index.html
/// https://johndecember.com/html/spec/colorsvg.html
/// https://upload.wikimedia.org/wikipedia/commons/2/2b/SVG_Recognized_color_keyword_names.svg
/// @ingroup debug
public struct b2HexColor: RawRepresentable, Equatable, Sendable {
    public var rawValue: UInt32

    @inline(__always)
    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

public let b2_colorAliceBlue = b2HexColor(rawValue: 0xF0F8FF)
public let b2_colorAntiqueWhite = b2HexColor(rawValue: 0xFAEBD7)
public let b2_colorAqua = b2HexColor(rawValue: 0x00FFFF)
public let b2_colorAquamarine = b2HexColor(rawValue: 0x7FFFD4)
public let b2_colorAzure = b2HexColor(rawValue: 0xF0FFFF)
public let b2_colorBeige = b2HexColor(rawValue: 0xF5F5DC)
public let b2_colorBisque = b2HexColor(rawValue: 0xFFE4C4)
public let b2_colorBlack = b2HexColor(rawValue: 0x000000)
public let b2_colorBlanchedAlmond = b2HexColor(rawValue: 0xFFEBCD)
public let b2_colorBlue = b2HexColor(rawValue: 0x0000FF)
public let b2_colorBlueViolet = b2HexColor(rawValue: 0x8A2BE2)
public let b2_colorBrown = b2HexColor(rawValue: 0xA52A2A)
public let b2_colorBurlywood = b2HexColor(rawValue: 0xDEB887)
public let b2_colorCadetBlue = b2HexColor(rawValue: 0x5F9EA0)
public let b2_colorChartreuse = b2HexColor(rawValue: 0x7FFF00)
public let b2_colorChocolate = b2HexColor(rawValue: 0xD2691E)
public let b2_colorCoral = b2HexColor(rawValue: 0xFF7F50)
public let b2_colorCornflowerBlue = b2HexColor(rawValue: 0x6495ED)
public let b2_colorCornsilk = b2HexColor(rawValue: 0xFFF8DC)
public let b2_colorCrimson = b2HexColor(rawValue: 0xDC143C)
public let b2_colorCyan = b2HexColor(rawValue: 0x00FFFF)
public let b2_colorDarkBlue = b2HexColor(rawValue: 0x00008B)
public let b2_colorDarkCyan = b2HexColor(rawValue: 0x008B8B)
public let b2_colorDarkGoldenRod = b2HexColor(rawValue: 0xB8860B)
public let b2_colorDarkGray = b2HexColor(rawValue: 0xA9A9A9)
public let b2_colorDarkGreen = b2HexColor(rawValue: 0x006400)
public let b2_colorDarkKhaki = b2HexColor(rawValue: 0xBDB76B)
public let b2_colorDarkMagenta = b2HexColor(rawValue: 0x8B008B)
public let b2_colorDarkOliveGreen = b2HexColor(rawValue: 0x556B2F)
public let b2_colorDarkOrange = b2HexColor(rawValue: 0xFF8C00)
public let b2_colorDarkOrchid = b2HexColor(rawValue: 0x9932CC)
public let b2_colorDarkRed = b2HexColor(rawValue: 0x8B0000)
public let b2_colorDarkSalmon = b2HexColor(rawValue: 0xE9967A)
public let b2_colorDarkSeaGreen = b2HexColor(rawValue: 0x8FBC8F)
public let b2_colorDarkSlateBlue = b2HexColor(rawValue: 0x483D8B)
public let b2_colorDarkSlateGray = b2HexColor(rawValue: 0x2F4F4F)
public let b2_colorDarkTurquoise = b2HexColor(rawValue: 0x00CED1)
public let b2_colorDarkViolet = b2HexColor(rawValue: 0x9400D3)
public let b2_colorDeepPink = b2HexColor(rawValue: 0xFF1493)
public let b2_colorDeepSkyBlue = b2HexColor(rawValue: 0x00BFFF)
public let b2_colorDimGray = b2HexColor(rawValue: 0x696969)
public let b2_colorDodgerBlue = b2HexColor(rawValue: 0x1E90FF)
public let b2_colorFireBrick = b2HexColor(rawValue: 0xB22222)
public let b2_colorFloralWhite = b2HexColor(rawValue: 0xFFFAF0)
public let b2_colorForestGreen = b2HexColor(rawValue: 0x228B22)
public let b2_colorFuchsia = b2HexColor(rawValue: 0xFF00FF)
public let b2_colorGainsboro = b2HexColor(rawValue: 0xDCDCDC)
public let b2_colorGhostWhite = b2HexColor(rawValue: 0xF8F8FF)
public let b2_colorGold = b2HexColor(rawValue: 0xFFD700)
public let b2_colorGoldenRod = b2HexColor(rawValue: 0xDAA520)
public let b2_colorGray = b2HexColor(rawValue: 0x808080)
public let b2_colorGreen = b2HexColor(rawValue: 0x008000)
public let b2_colorGreenYellow = b2HexColor(rawValue: 0xADFF2F)
public let b2_colorHoneyDew = b2HexColor(rawValue: 0xF0FFF0)
public let b2_colorHotPink = b2HexColor(rawValue: 0xFF69B4)
public let b2_colorIndianRed = b2HexColor(rawValue: 0xCD5C5C)
public let b2_colorIndigo = b2HexColor(rawValue: 0x4B0082)
public let b2_colorIvory = b2HexColor(rawValue: 0xFFFFF0)
public let b2_colorKhaki = b2HexColor(rawValue: 0xF0E68C)
public let b2_colorLavender = b2HexColor(rawValue: 0xE6E6FA)
public let b2_colorLavenderBlush = b2HexColor(rawValue: 0xFFF0F5)
public let b2_colorLawnGreen = b2HexColor(rawValue: 0x7CFC00)
public let b2_colorLemonChiffon = b2HexColor(rawValue: 0xFFFACD)
public let b2_colorLightBlue = b2HexColor(rawValue: 0xADD8E6)
public let b2_colorLightCoral = b2HexColor(rawValue: 0xF08080)
public let b2_colorLightCyan = b2HexColor(rawValue: 0xE0FFFF)
public let b2_colorLightGoldenRodYellow = b2HexColor(rawValue: 0xFAFAD2)
public let b2_colorLightGray = b2HexColor(rawValue: 0xD3D3D3)
public let b2_colorLightGreen = b2HexColor(rawValue: 0x90EE90)
public let b2_colorLightPink = b2HexColor(rawValue: 0xFFB6C1)
public let b2_colorLightSalmon = b2HexColor(rawValue: 0xFFA07A)
public let b2_colorLightSeaGreen = b2HexColor(rawValue: 0x20B2AA)
public let b2_colorLightSkyBlue = b2HexColor(rawValue: 0x87CEFA)
public let b2_colorLightSlateGray = b2HexColor(rawValue: 0x778899)
public let b2_colorLightSteelBlue = b2HexColor(rawValue: 0xB0C4DE)
public let b2_colorLightYellow = b2HexColor(rawValue: 0xFFFFE0)
public let b2_colorLime = b2HexColor(rawValue: 0x00FF00)
public let b2_colorLimeGreen = b2HexColor(rawValue: 0x32CD32)
public let b2_colorLinen = b2HexColor(rawValue: 0xFAF0E6)
public let b2_colorMagenta = b2HexColor(rawValue: 0xFF00FF)
public let b2_colorMaroon = b2HexColor(rawValue: 0x800000)
public let b2_colorMediumAquaMarine = b2HexColor(rawValue: 0x66CDAA)
public let b2_colorMediumBlue = b2HexColor(rawValue: 0x0000CD)
public let b2_colorMediumOrchid = b2HexColor(rawValue: 0xBA55D3)
public let b2_colorMediumPurple = b2HexColor(rawValue: 0x9370DB)
public let b2_colorMediumSeaGreen = b2HexColor(rawValue: 0x3CB371)
public let b2_colorMediumSlateBlue = b2HexColor(rawValue: 0x7B68EE)
public let b2_colorMediumSpringGreen = b2HexColor(rawValue: 0x00FA9A)
public let b2_colorMediumTurquoise = b2HexColor(rawValue: 0x48D1CC)
public let b2_colorMediumVioletRed = b2HexColor(rawValue: 0xC71585)
public let b2_colorMidnightBlue = b2HexColor(rawValue: 0x191970)
public let b2_colorMintCream = b2HexColor(rawValue: 0xF5FFFA)
public let b2_colorMistyRose = b2HexColor(rawValue: 0xFFE4E1)
public let b2_colorMoccasin = b2HexColor(rawValue: 0xFFE4B5)
public let b2_colorNavajoWhite = b2HexColor(rawValue: 0xFFDEAD)
public let b2_colorNavy = b2HexColor(rawValue: 0x000080)
public let b2_colorOldLace = b2HexColor(rawValue: 0xFDF5E6)
public let b2_colorOlive = b2HexColor(rawValue: 0x808000)
public let b2_colorOliveDrab = b2HexColor(rawValue: 0x6B8E23)
public let b2_colorOrange = b2HexColor(rawValue: 0xFFA500)
public let b2_colorOrangeRed = b2HexColor(rawValue: 0xFF4500)
public let b2_colorOrchid = b2HexColor(rawValue: 0xDA70D6)
public let b2_colorPaleGoldenRod = b2HexColor(rawValue: 0xEEE8AA)
public let b2_colorPaleGreen = b2HexColor(rawValue: 0x98FB98)
public let b2_colorPaleTurquoise = b2HexColor(rawValue: 0xAFEEEE)
public let b2_colorPaleVioletRed = b2HexColor(rawValue: 0xDB7093)
public let b2_colorPapayaWhip = b2HexColor(rawValue: 0xFFEFD5)
public let b2_colorPeachPuff = b2HexColor(rawValue: 0xFFDAB9)
public let b2_colorPeru = b2HexColor(rawValue: 0xCD853F)
public let b2_colorPink = b2HexColor(rawValue: 0xFFC0CB)
public let b2_colorPlum = b2HexColor(rawValue: 0xDDA0DD)
public let b2_colorPowderBlue = b2HexColor(rawValue: 0xB0E0E6)
public let b2_colorPurple = b2HexColor(rawValue: 0x800080)
public let b2_colorRebeccaPurple = b2HexColor(rawValue: 0x663399)
public let b2_colorRed = b2HexColor(rawValue: 0xFF0000)
public let b2_colorRosyBrown = b2HexColor(rawValue: 0xBC8F8F)
public let b2_colorRoyalBlue = b2HexColor(rawValue: 0x4169E1)
public let b2_colorSaddleBrown = b2HexColor(rawValue: 0x8B4513)
public let b2_colorSalmon = b2HexColor(rawValue: 0xFA8072)
public let b2_colorSandyBrown = b2HexColor(rawValue: 0xF4A460)
public let b2_colorSeaGreen = b2HexColor(rawValue: 0x2E8B57)
public let b2_colorSeaShell = b2HexColor(rawValue: 0xFFF5EE)
public let b2_colorSienna = b2HexColor(rawValue: 0xA0522D)
public let b2_colorSilver = b2HexColor(rawValue: 0xC0C0C0)
public let b2_colorSkyBlue = b2HexColor(rawValue: 0x87CEEB)
public let b2_colorSlateBlue = b2HexColor(rawValue: 0x6A5ACD)
public let b2_colorSlateGray = b2HexColor(rawValue: 0x708090)
public let b2_colorSnow = b2HexColor(rawValue: 0xFFFAFA)
public let b2_colorSpringGreen = b2HexColor(rawValue: 0x00FF7F)
public let b2_colorSteelBlue = b2HexColor(rawValue: 0x4682B4)
public let b2_colorTan = b2HexColor(rawValue: 0xD2B48C)
public let b2_colorTeal = b2HexColor(rawValue: 0x008080)
public let b2_colorThistle = b2HexColor(rawValue: 0xD8BFD8)
public let b2_colorTomato = b2HexColor(rawValue: 0xFF6347)
public let b2_colorTurquoise = b2HexColor(rawValue: 0x40E0D0)
public let b2_colorViolet = b2HexColor(rawValue: 0xEE82EE)
public let b2_colorWheat = b2HexColor(rawValue: 0xF5DEB3)
public let b2_colorWhite = b2HexColor(rawValue: 0xFFFFFF)
public let b2_colorWhiteSmoke = b2HexColor(rawValue: 0xF5F5F5)
public let b2_colorYellow = b2HexColor(rawValue: 0xFFFF00)
public let b2_colorYellowGreen = b2HexColor(rawValue: 0x9ACD32)
public let b2_colorBox2DRed = b2HexColor(rawValue: 0xDC3132)
public let b2_colorBox2DBlue = b2HexColor(rawValue: 0x30AEBF)
public let b2_colorBox2DGreen = b2HexColor(rawValue: 0x8CC924)
public let b2_colorBox2DYellow = b2HexColor(rawValue: 0xFFEE8C)

/// Prototype for a contact filter callback. This is called when a contact pair is considered for
/// collision. This allows you to perform custom logic to prevent collision between shapes. This is
/// only called if one of the two shapes has custom filtering enabled. Notes:
/// - this function must be thread-safe
/// - this is only called if one of the two shapes has enabled custom filtering
/// - this may be called for awake dynamic bodies and sensors Return false if you want to disable
///   the collision
/// @see b2ShapeDef
/// @warning Do not attempt to modify the world inside this callback
/// @ingroup world
public typealias b2CustomFilterCallbackFcn = @convention(thin) (
    _ shapeIdA: b2ShapeId, _ shapeIdB: b2ShapeId, _ context: UnsafeMutableRawPointer?
) -> Bool

/// Prototype for a contact response callback, which Box2D's C library doesn't have. This is called
/// each step for both shapes of a contact, in either order, and returns whether the contact moves the
/// first shape's body. A body the contact doesn't move pushes the other as if it had infinite mass.
/// The same notes as for `b2CustomFilterCallbackFcn` apply.
/// @ingroup world
public typealias b2ContactResponseCallbackFcn = @convention(thin) (
    _ shapeId: b2ShapeId, _ otherShapeId: b2ShapeId, _ context: UnsafeMutableRawPointer?
) -> Bool

/// Prototype for a pre-solve callback. This is called after a contact manifold is updated. This
/// allows you to inspect a manifold before it goes to the solver. If you are careful, you can
/// modify the manifold (e.g. modify the normal). You can set the manifold point count to zero to
/// disable collision. Notes:
/// - this function must be thread-safe
/// - this is only called if the shape has enabled pre-solve events
/// - this is called only for awake dynamic bodies
/// - this is not called for sensors
/// - the supplied manifold impulses are not reliable
/// @warning Do not attempt to modify the world inside this callback
/// @ingroup world
public typealias b2PreSolveCallbackFcn = @convention(thin) (
    _ shapeIdA: b2ShapeId, _ shapeIdB: b2ShapeId, _ manifold: UnsafeMutablePointer<b2Manifold>?, _ context: UnsafeMutableRawPointer?
) -> Void

/// Prototype for a pre-continuous callback. This is called when a time of impact event is computed
/// in continuous collision. This function can be used to skip the event. Unlike the pre-solve
/// callback, this only supplies the point and normal. At this stage of the solver the manifold may
/// not exist or may be stale. Notes:
/// - this function must be thread-safe
/// - this is only called if the shape has enabled pre-solve events
/// - this is called only for awake dynamic bodies
/// - this is not called for sensors Return false if you want to disable the time of impact event.
/// @warning Do not attempt to modify the world inside this callback
/// @ingroup world
public typealias b2PreContinuousCallbackFcn = @convention(thin) (
    _ shapeIdA: b2ShapeId, _ shapeIdB: b2ShapeId, _ point: b2Pos, _ normal: b2Vec2, _ context: UnsafeMutableRawPointer?
) -> Bool

/// Prototype callback for overlap queries. Called for each shape found in the query.
/// @see b2World_OverlapAABB
/// @return false to terminate the query.
/// @ingroup world
public typealias b2OverlapResultCallbackFcn = @convention(thin) (_ shapeId: b2ShapeId, _ context: UnsafeMutableRawPointer?) -> Bool

/// Prototype callback for ray and shape casts. Called for each shape found in the query. You
/// control how the ray cast proceeds by returning a float:
/// - return -1: ignore this shape and continue
/// - return 0: terminate the ray cast
/// - return fraction: clip the ray to this point
/// - return 1: don't clip the ray and continue A cast with initial overlap will return a zero
///   fraction and a zero normal.
/// @return -1 to filter, 0 to terminate, fraction to clip the ray for closest hit, 1 to continue
/// @see b2World_CastRay
/// @ingroup world
public typealias b2CastResultCallbackFcn = @convention(thin) (
    _ shapeId: b2ShapeId, _ point: b2Pos, _ normal: b2Vec2, _ fraction: Float, _ context: UnsafeMutableRawPointer?
) -> Float

/// Used to collect collision planes for character movers. Return true to continue gathering planes.
/// @ingroup character
public typealias b2PlaneResultCallbackFcn = @convention(thin) (
    _ shapeId: b2ShapeId, _ plane: UnsafePointer<b2PlaneResult>?, _ context: UnsafeMutableRawPointer?
) -> Bool

/// This struct holds callbacks you can implement to draw a Box2D world. Callbacks receive world
/// coordinates. In large world mode the translation is double precision so it stays accurate far
/// from the origin. Shift into your own camera frame inside the callbacks. Initialize with
/// b2DefaultDebugDraw.
/// @ingroup debug
public struct b2DebugDraw {
    /// Draw a closed polygon provided in CCW order.
    public var DrawPolygonFcn: (@convention(thin) (
        _ transform: b2WorldTransform, _ vertices: UnsafePointer<b2Vec2>?, _ vertexCount: Int32, _ color: b2HexColor,
        _ context: UnsafeMutableRawPointer?
    ) -> Void)?

    /// Draw a solid closed polygon provided in CCW order.
    public var DrawSolidPolygonFcn: (@convention(thin) (
        _ transform: b2WorldTransform, _ vertices: UnsafePointer<b2Vec2>?, _ vertexCount: Int32, _ radius: Float,
        _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
    ) -> Void)?

    /// Draw a circle.
    public var DrawCircleFcn: (@convention(thin) (
        _ center: b2Pos, _ radius: Float, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
    ) -> Void)?

    /// Draw a solid circle.
    public var DrawSolidCircleFcn: (@convention(thin) (
        _ transform: b2WorldTransform, _ center: b2Vec2, _ radius: Float, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
    ) -> Void)?

    /// Draw a solid capsule.
    public var DrawSolidCapsuleFcn: (@convention(thin) (
        _ p1: b2Pos, _ p2: b2Pos, _ radius: Float, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
    ) -> Void)?

    /// Draw a line segment.
    public var DrawLineFcn: (@convention(thin) (
        _ p1: b2Pos, _ p2: b2Pos, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
    ) -> Void)?

    /// Draw a transform. Choose your own length scale.
    public var DrawTransformFcn: (@convention(thin) (_ transform: b2WorldTransform, _ context: UnsafeMutableRawPointer?) -> Void)?

    /// Draw a point.
    public var DrawPointFcn: (@convention(thin) (
        _ p: b2Pos, _ size: Float, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
    ) -> Void)?

    /// Draw a string in world space
    public var DrawStringFcn: (@convention(thin) (
        _ p: b2Pos, _ s: UnsafePointer<CChar>?, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
    ) -> Void)?

    /// Draw a bounding box. With double precision enabled, the single precision bounding box gets
    /// increasing padding when moving far from the origin.
    public var DrawBoundsFcn: (@convention(thin) (_ aabb: b2AABB, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?) -> Void)?

    /// World bounds used for debug draw. An empty box draws nothing.
    public var drawingBounds: b2AABB
    /// Scale to use when drawing forces
    public var forceScale: Float
    /// Global scaling for joint drawing
    public var jointScale: Float
    /// Option to draw contact points
    public var drawContacts: Bool
    /// Draw anchor A for contact points (instead of anchorB)
    public var drawAnchorA: Bool
    /// Option to draw shapes
    public var drawShapes: Bool
    /// Option to draw chain shape normals
    public var drawChainNormals: Bool
    /// Option to draw joints
    public var drawJoints: Bool
    /// Option to draw additional information for joints
    public var drawJointExtras: Bool
    /// Option to draw the bounding boxes for shapes
    public var drawBounds: Bool
    /// Option to draw the mass and center of mass of dynamic bodies
    public var drawMass: Bool
    /// Option to draw body names
    public var drawBodyNames: Bool
    /// Option to visualize the graph coloring used for contacts and joints
    public var drawGraphColors: Bool
    /// Option to draw contact feature ids
    public var drawContactFeatures: Bool
    /// Option to draw contact normals
    public var drawContactNormals: Bool
    /// Option to draw contact normal forces
    public var drawContactForces: Bool
    /// Option to draw contact friction forces
    public var drawFrictionForces: Bool
    /// Option to draw islands as bounding boxes
    public var drawIslands: Bool
    /// User context that is passed as an argument to drawing callback functions
    public var context: UnsafeMutableRawPointer?

    /// All zero, as C's `b2DebugDraw draw = { 0 }`.
    public init() {
        DrawPolygonFcn = nil
        DrawSolidPolygonFcn = nil
        DrawCircleFcn = nil
        DrawSolidCircleFcn = nil
        DrawSolidCapsuleFcn = nil
        DrawLineFcn = nil
        DrawTransformFcn = nil
        DrawPointFcn = nil
        DrawStringFcn = nil
        DrawBoundsFcn = nil
        drawingBounds = b2AABB()
        forceScale = 0
        jointScale = 0
        drawContacts = false
        drawAnchorA = false
        drawShapes = false
        drawChainNormals = false
        drawJoints = false
        drawJointExtras = false
        drawBounds = false
        drawMass = false
        drawBodyNames = false
        drawGraphColors = false
        drawContactFeatures = false
        drawContactNormals = false
        drawContactForces = false
        drawFrictionForces = false
        drawIslands = false
        context = nil
    }
}
