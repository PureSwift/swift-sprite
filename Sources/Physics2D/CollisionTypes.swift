//
//  CollisionTypes.swift
//  Physics2D
//
//  The types of Box2D's collision.h. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//

// MARK: Geometry

/// Low level ray cast input data
public struct b2RayCastInput: Sendable {
    /// Start point of the ray cast
    public var origin: b2Vec2
    /// Translation of the ray cast
    public var translation: b2Vec2
    /// The maximum fraction of the translation to consider, typically 1
    public var maxFraction: Float

    public init(origin: b2Vec2 = b2Vec2(), translation: b2Vec2 = b2Vec2(), maxFraction: Float = 0) {
        self.origin = origin
        self.translation = translation
        self.maxFraction = maxFraction
    }
}

/// A distance proxy is used by the GJK algorithm. It encapsulates any shape. You can provide
/// between 1 and B2_MAX_POLYGON_VERTICES points and a radius.
public struct b2ShapeProxy: Sendable {
    /// The point cloud
    public var points: FixedArray8<b2Vec2>
    /// The number of points. Must be greater than 0.
    public var count: Int32
    /// The external radius of the point cloud. May be zero.
    public var radius: Float

    public init(points: FixedArray8<b2Vec2> = FixedArray8(repeating: b2Vec2()), count: Int32 = 0, radius: Float = 0) {
        self.points = points
        self.count = count
        self.radius = radius
    }
}

/// Low level shape cast input in generic form. This allows casting an arbitrary point cloud wrapped
/// with a radius. For example, a circle is a single point with a non-zero radius. A capsule is two
/// points with a non-zero radius. A box is four points with a zero radius.
public struct b2ShapeCastInput: Sendable {
    /// A generic shape
    public var proxy: b2ShapeProxy
    /// The translation of the shape cast
    public var translation: b2Vec2
    /// The maximum fraction of the translation to consider, typically 1
    public var maxFraction: Float
    /// Allow shape cast to encroach when initially touching. This only works if the radius is
    /// greater than zero.
    public var canEncroach: Bool

    public init(proxy: b2ShapeProxy = b2ShapeProxy(), translation: b2Vec2 = b2Vec2(), maxFraction: Float = 0, canEncroach: Bool = false) {
        self.proxy = proxy
        self.translation = translation
        self.maxFraction = maxFraction
        self.canEncroach = canEncroach
    }
}

/// Low level ray cast or shape cast output data. The hit point is in the local or relative frame of
/// the input. Returns a zero fraction and normal in the case of initial overlap.
public struct b2CastOutput: Sendable {
    /// The surface normal at the hit point
    public var normal: b2Vec2
    /// The surface hit point
    public var point: b2Vec2
    /// The fraction of the input translation at collision
    public var fraction: Float
    /// The number of iterations used
    public var iterations: Int32
    /// Did the cast hit?
    public var hit: Bool

    public init(normal: b2Vec2 = b2Vec2(), point: b2Vec2 = b2Vec2(), fraction: Float = 0, iterations: Int32 = 0, hit: Bool = false) {
        self.normal = normal
        self.point = point
        self.fraction = fraction
        self.iterations = iterations
        self.hit = hit
    }
}

/// World-space cast output: a `b2CastOutput` in single precision.
public typealias b2WorldCastOutput = b2CastOutput

/// This holds the mass data computed for a shape.
public struct b2MassData: Sendable {
    /// The mass of the shape, usually in kilograms.
    public var mass: Float
    /// The position of the shape's centroid relative to the shape's origin.
    public var center: b2Vec2
    /// The rotational inertia of the shape about the shape center.
    public var rotationalInertia: Float

    public init(mass: Float = 0, center: b2Vec2 = b2Vec2(), rotationalInertia: Float = 0) {
        self.mass = mass
        self.center = center
        self.rotationalInertia = rotationalInertia
    }
}

/// A solid circle
public struct b2Circle: Sendable {
    /// The local center
    public var center: b2Vec2
    /// The radius
    public var radius: Float

    public init(center: b2Vec2 = b2Vec2(), radius: Float = 0) {
        self.center = center
        self.radius = radius
    }
}

/// A solid capsule can be viewed as two semicircles connected by a rectangle.
public struct b2Capsule: Sendable {
    /// Local center of the first semicircle
    public var center1: b2Vec2
    /// Local center of the second semicircle
    public var center2: b2Vec2
    /// The radius of the semicircles
    public var radius: Float

    public init(center1: b2Vec2 = b2Vec2(), center2: b2Vec2 = b2Vec2(), radius: Float = 0) {
        self.center1 = center1
        self.center2 = center2
        self.radius = radius
    }
}

/// A solid convex polygon. It is assumed that the interior of the polygon is to the left of each
/// edge. Polygons have a maximum number of vertices equal to B2_MAX_POLYGON_VERTICES. In most cases
/// you should not need many vertices for a convex polygon.
/// @warning DO NOT fill this out manually, instead use a helper function like b2MakePolygon or
/// b2MakeBox.
public struct b2Polygon: Sendable {
    /// The polygon vertices
    public var vertices: FixedArray8<b2Vec2>
    /// The outward normal vectors of the polygon sides
    public var normals: FixedArray8<b2Vec2>
    /// The centroid of the polygon
    public var centroid: b2Vec2
    /// The external radius for rounded polygons
    public var radius: Float
    /// The number of polygon vertices
    public var count: Int32

    public init(
        vertices: FixedArray8<b2Vec2> = FixedArray8(repeating: b2Vec2()),
        normals: FixedArray8<b2Vec2> = FixedArray8(repeating: b2Vec2()),
        centroid: b2Vec2 = b2Vec2(),
        radius: Float = 0,
        count: Int32 = 0
    ) {
        self.vertices = vertices
        self.normals = normals
        self.centroid = centroid
        self.radius = radius
        self.count = count
    }
}

/// A line segment with two-sided collision.
public struct b2Segment: Sendable {
    /// The first point
    public var point1: b2Vec2
    /// The second point
    public var point2: b2Vec2

    public init(point1: b2Vec2 = b2Vec2(), point2: b2Vec2 = b2Vec2()) {
        self.point1 = point1
        self.point2 = point2
    }
}

/// A line segment with one-sided collision. Only collides on the right side. Several of these are
/// generated for a chain shape.
/// ghost1 -> point1 -> point2 -> ghost2
public struct b2ChainSegment: Sendable {
    /// The tail ghost vertex
    public var ghost1: b2Vec2
    /// The line segment
    public var segment: b2Segment
    /// The head ghost vertex
    public var ghost2: b2Vec2
    /// The owning chain shape index (internal usage only)
    public var chainId: Int32

    public init(ghost1: b2Vec2 = b2Vec2(), segment: b2Segment = b2Segment(), ghost2: b2Vec2 = b2Vec2(), chainId: Int32 = 0) {
        self.ghost1 = ghost1
        self.segment = segment
        self.ghost2 = ghost2
        self.chainId = chainId
    }
}

/// A convex hull. Used to create convex polygons.
/// @warning Do not modify these values directly, instead use b2ComputeHull()
public struct b2Hull: Sendable {
    /// The final points of the hull
    public var points: FixedArray8<b2Vec2>
    /// The number of points
    public var count: Int32

    public init(points: FixedArray8<b2Vec2> = FixedArray8(repeating: b2Vec2()), count: Int32 = 0) {
        self.points = points
        self.count = count
    }
}

// MARK: Distance

/// Result of computing the distance between two line segments
public struct b2SegmentDistanceResult: Sendable {
    /// The closest point on the first segment
    public var closest1: b2Vec2
    /// The closest point on the second segment
    public var closest2: b2Vec2
    /// The barycentric coordinate on the first segment
    public var fraction1: Float
    /// The barycentric coordinate on the second segment
    public var fraction2: Float
    /// The squared distance between the closest points
    public var distanceSquared: Float

    public init(closest1: b2Vec2 = b2Vec2(), closest2: b2Vec2 = b2Vec2(), fraction1: Float = 0, fraction2: Float = 0, distanceSquared: Float = 0) {
        self.closest1 = closest1
        self.closest2 = closest2
        self.fraction1 = fraction1
        self.fraction2 = fraction2
        self.distanceSquared = distanceSquared
    }
}

/// Used to warm start the GJK simplex. If you call b2ComputeShapeDistance multiple times with
/// nearby transforms this might improve performance. The distance cache must be initialized to zero
/// on the first call.
public struct b2SimplexCache: Sendable {
    /// The number of stored simplex points
    public var count: UInt16
    /// The cached simplex indices on shape A
    public var indexA: FixedArray3<UInt8>
    /// The cached simplex indices on shape B
    public var indexB: FixedArray3<UInt8>

    public init(count: UInt16 = 0, indexA: FixedArray3<UInt8> = FixedArray3(repeating: 0), indexB: FixedArray3<UInt8> = FixedArray3(repeating: 0)) {
        self.count = count
        self.indexA = indexA
        self.indexB = indexB
    }
}

public let b2_emptySimplexCache = b2SimplexCache()

/// Input for b2ComputeShapeDistance
public struct b2DistanceInput: Sendable {
    /// The proxy for shape A
    public var proxyA: b2ShapeProxy
    /// The proxy for shape B
    public var proxyB: b2ShapeProxy
    /// Transform of shape B in shape A's frame, the relative pose B in A (b2InvMulTransforms(
    /// worldA, worldB )). The query is origin independent and runs in frame A.
    public var transform: b2Transform
    /// Should the proxy radius be considered?
    public var useRadii: Bool

    public init(proxyA: b2ShapeProxy = b2ShapeProxy(), proxyB: b2ShapeProxy = b2ShapeProxy(), transform: b2Transform = b2Transform(), useRadii: Bool = false) {
        self.proxyA = proxyA
        self.proxyB = proxyB
        self.transform = transform
        self.useRadii = useRadii
    }
}

/// Output for b2ComputeShapeDistance
public struct b2DistanceOutput: Sendable {
    /// Closest point on shapeA, in shape A's frame
    public var pointA: b2Vec2
    /// Closest point on shapeB, in shape A's frame
    public var pointB: b2Vec2
    /// A to B normal in shape A's frame. Invalid if distance is zero.
    public var normal: b2Vec2
    /// The final distance, zero if overlapped
    public var distance: Float
    /// Number of GJK iterations used
    public var iterations: Int32
    /// The number of simplexes stored in the simplex array
    public var simplexCount: Int32

    public init(pointA: b2Vec2 = b2Vec2(), pointB: b2Vec2 = b2Vec2(), normal: b2Vec2 = b2Vec2(), distance: Float = 0, iterations: Int32 = 0, simplexCount: Int32 = 0) {
        self.pointA = pointA
        self.pointB = pointB
        self.normal = normal
        self.distance = distance
        self.iterations = iterations
        self.simplexCount = simplexCount
    }
}

/// Simplex vertex for debugging the GJK algorithm
public struct b2SimplexVertex: Sendable {
    /// support point in proxyA
    public var wA: b2Vec2
    /// support point in proxyB
    public var wB: b2Vec2
    /// wB - wA
    public var w: b2Vec2
    /// barycentric coordinate for closest point
    public var a: Float
    /// wA index
    public var indexA: Int32
    /// wB index
    public var indexB: Int32

    public init(wA: b2Vec2 = b2Vec2(), wB: b2Vec2 = b2Vec2(), w: b2Vec2 = b2Vec2(), a: Float = 0, indexA: Int32 = 0, indexB: Int32 = 0) {
        self.wA = wA
        self.wB = wB
        self.w = w
        self.a = a
        self.indexA = indexA
        self.indexB = indexB
    }
}

/// Simplex from the GJK algorithm
public struct b2Simplex: Sendable {
    /// vertices
    public var v1: b2SimplexVertex
    public var v2: b2SimplexVertex
    public var v3: b2SimplexVertex
    /// number of valid vertices
    public var count: Int32

    public init(v1: b2SimplexVertex = b2SimplexVertex(), v2: b2SimplexVertex = b2SimplexVertex(), v3: b2SimplexVertex = b2SimplexVertex(), count: Int32 = 0) {
        self.v1 = v1
        self.v2 = v2
        self.v3 = v3
        self.count = count
    }
}

/// Input parameters for b2CastShape
public struct b2ShapeCastPairInput: Sendable {
    /// The proxy for shape A
    public var proxyA: b2ShapeProxy
    /// The proxy for shape B
    public var proxyB: b2ShapeProxy
    /// Transform of shape B in shape A's frame, the relative pose B in A
    public var transform: b2Transform
    /// The translation of shape B, in A's frame
    public var translationB: b2Vec2
    /// The fraction of the translation to consider, typically 1
    public var maxFraction: Float
    /// Allows shapes with a radius to move slightly closer if already touching
    public var canEncroach: Bool

    public init(
        proxyA: b2ShapeProxy = b2ShapeProxy(),
        proxyB: b2ShapeProxy = b2ShapeProxy(),
        transform: b2Transform = b2Transform(),
        translationB: b2Vec2 = b2Vec2(),
        maxFraction: Float = 0,
        canEncroach: Bool = false
    ) {
        self.proxyA = proxyA
        self.proxyB = proxyB
        self.transform = transform
        self.translationB = translationB
        self.maxFraction = maxFraction
        self.canEncroach = canEncroach
    }
}

/// This describes the motion of a body/shape for TOI computation. Shapes are defined with respect
/// to the body origin, which may not coincide with the center of mass. However, to support dynamics
/// we must interpolate the center of mass position.
public struct b2Sweep: Sendable {
    /// Local center of mass position
    public var localCenter: b2Vec2
    /// Starting center of mass world position
    public var c1: b2Vec2
    /// Ending center of mass world position
    public var c2: b2Vec2
    /// Starting world rotation
    public var q1: b2Rot
    /// Ending world rotation
    public var q2: b2Rot

    public init(localCenter: b2Vec2 = b2Vec2(), c1: b2Vec2 = b2Vec2(), c2: b2Vec2 = b2Vec2(), q1: b2Rot = b2Rot(), q2: b2Rot = b2Rot()) {
        self.localCenter = localCenter
        self.c1 = c1
        self.c2 = c2
        self.q1 = q1
        self.q2 = q2
    }
}

/// Time of impact input
public struct b2TOIInput: Sendable {
    /// The proxy for shape A
    public var proxyA: b2ShapeProxy
    /// The proxy for shape B
    public var proxyB: b2ShapeProxy
    /// The movement of shape A
    public var sweepA: b2Sweep
    /// The movement of shape B
    public var sweepB: b2Sweep
    /// Defines the sweep interval [0, maxFraction]
    public var maxFraction: Float

    public init(proxyA: b2ShapeProxy = b2ShapeProxy(), proxyB: b2ShapeProxy = b2ShapeProxy(), sweepA: b2Sweep = b2Sweep(), sweepB: b2Sweep = b2Sweep(), maxFraction: Float = 0) {
        self.proxyA = proxyA
        self.proxyB = proxyB
        self.sweepA = sweepA
        self.sweepB = sweepB
        self.maxFraction = maxFraction
    }
}

/// Describes the TOI output
public struct b2TOIState: RawRepresentable, Equatable, Sendable {
    public var rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

public let b2_toiStateUnknown = b2TOIState(rawValue: 0)
public let b2_toiStateFailed = b2TOIState(rawValue: 1)
public let b2_toiStateOverlapped = b2TOIState(rawValue: 2)
public let b2_toiStateHit = b2TOIState(rawValue: 3)
public let b2_toiStateSeparated = b2TOIState(rawValue: 4)

/// Time of impact output
public struct b2TOIOutput: Sendable {
    /// The type of result
    public var state: b2TOIState
    /// The hit point
    public var point: b2Vec2
    /// The hit normal
    public var normal: b2Vec2
    /// The sweep time of the collision
    public var fraction: Float

    public init(state: b2TOIState = b2_toiStateUnknown, point: b2Vec2 = b2Vec2(), normal: b2Vec2 = b2Vec2(), fraction: Float = 0) {
        self.state = state
        self.point = point
        self.normal = normal
        self.fraction = fraction
    }
}

// MARK: Collision

/// A manifold point is a contact point belonging to a contact manifold. It holds details related to
/// the geometry and dynamics of the contact points. Box2D uses speculative collision so some
/// contact points may be separated. You may use the totalNormalImpulse to determine if there was an
/// interaction during the time step.
public struct b2ManifoldPoint: Sendable {
    /// Location of the contact point relative to bodyA's center of mass in world space.
    public var anchorA: b2Vec2
    /// Similar for body B.
    public var anchorB: b2Vec2
    /// The separation of the contact point, negative if penetrating
    public var separation: Float
    /// The impulse along the manifold normal vector.
    public var normalImpulse: Float
    /// The friction impulse
    public var tangentImpulse: Float
    /// The total normal impulse applied across sub-stepping and restitution. This is important to
    /// identify speculative contact points that had an interaction in the time step. This includes
    /// the warm starting impulse, the sub-step delta impulse, and the restitution impulse.
    public var totalNormalImpulse: Float
    /// Relative normal velocity pre-solve. Negative when approaching. This is only computed if hit
    /// events are enabled.
    public var normalVelocity: Float
    /// Cached separation used for contact recycling
    public var baseSeparation: Float
    /// Uniquely identifies a contact point between two shapes
    public var id: UInt16
    /// Did this contact point exist the previous step?
    public var persisted: Bool

    public init(
        anchorA: b2Vec2 = b2Vec2(),
        anchorB: b2Vec2 = b2Vec2(),
        separation: Float = 0,
        normalImpulse: Float = 0,
        tangentImpulse: Float = 0,
        totalNormalImpulse: Float = 0,
        normalVelocity: Float = 0,
        baseSeparation: Float = 0,
        id: UInt16 = 0,
        persisted: Bool = false
    ) {
        self.anchorA = anchorA
        self.anchorB = anchorB
        self.separation = separation
        self.normalImpulse = normalImpulse
        self.tangentImpulse = tangentImpulse
        self.totalNormalImpulse = totalNormalImpulse
        self.normalVelocity = normalVelocity
        self.baseSeparation = baseSeparation
        self.id = id
        self.persisted = persisted
    }
}

/// A contact manifold describes the contact points between colliding shapes.
/// @note Box2D uses speculative collision so some contact points may be separated.
public struct b2Manifold: Sendable {
    /// The unit normal vector in world space, points from shape A to shape B.
    public var normal: b2Vec2
    /// Angular impulse applied for rolling resistance. N * m * s = kg * m^2 / s
    public var rollingImpulse: Float
    /// The manifold points, up to two are possible in 2D.
    public var points: FixedArray2<b2ManifoldPoint>
    /// The number of contact points, will be 0, 1, or 2.
    public var pointCount: Int32

    public init(normal: b2Vec2 = b2Vec2(), rollingImpulse: Float = 0, points: FixedArray2<b2ManifoldPoint> = FixedArray2(repeating: b2ManifoldPoint()), pointCount: Int32 = 0) {
        self.normal = normal
        self.rollingImpulse = rollingImpulse
        self.points = points
        self.pointCount = pointCount
    }
}

/// Contact manifold point in local coordinates (frame A).
public struct b2LocalManifoldPoint: Sendable {
    /// Contact point in frame A
    public var point: b2Vec2
    /// The separation of the contact point, negative if penetrating. May be positive or negative.
    public var separation: Float
    /// Uniquely identifies a contact point between two shapes
    public var id: UInt16

    public init(point: b2Vec2 = b2Vec2(), separation: Float = 0, id: UInt16 = 0) {
        self.point = point
        self.separation = separation
        self.id = id
    }
}

/// Contact manifold in local coordinates (frame A).
public struct b2LocalManifold: Sendable {
    /// The unit normal vector in frame A, points from shape A to shape B
    public var normal: b2Vec2
    /// The manifold points, up to two are possible in 2D
    public var points: FixedArray2<b2LocalManifoldPoint>
    /// The number of contact points, will be 0, 1, or 2
    public var pointCount: Int32

    public init(normal: b2Vec2 = b2Vec2(), points: FixedArray2<b2LocalManifoldPoint> = FixedArray2(repeating: b2LocalManifoldPoint()), pointCount: Int32 = 0) {
        self.normal = normal
        self.points = points
        self.pointCount = pointCount
    }
}

// MARK: Dynamic tree

/// These are performance results returned by dynamic tree queries.
public struct b2TreeStats: Sendable {
    /// Number of internal nodes visited during the query
    public var nodeVisits: Int32
    /// Number of leaf nodes visited during the query
    public var leafVisits: Int32

    public init(nodeVisits: Int32 = 0, leafVisits: Int32 = 0) {
        self.nodeVisits = nodeVisits
        self.leafVisits = leafVisits
    }
}

/// Input for casting an AABB through a dynamic tree
public struct b2BoxCastInput: Sendable {
    /// The AABB to cast, in the tree's frame.
    public var box: b2AABB
    /// The sweep translation.
    public var translation: b2Vec2
    /// The maximum fraction of the translation to consider, typically 1.
    public var maxFraction: Float

    public init(box: b2AABB = b2AABB(), translation: b2Vec2 = b2Vec2(), maxFraction: Float = 0) {
        self.box = box
        self.translation = translation
        self.maxFraction = maxFraction
    }
}

// MARK: Character mover

/// These are the collision planes returned from b2World_CollideMover. The plane and point are
/// relative to the query origin, matching the mover capsule.
public struct b2PlaneResult: Sendable {
    /// The collision plane between the mover and a convex shape
    public var plane: b2Plane
    /// The collision point on the shape.
    public var point: b2Vec2
    /// Did the collision register a hit? If not this plane should be ignored.
    public var hit: Bool

    public init(plane: b2Plane = b2Plane(), point: b2Vec2 = b2Vec2(), hit: Bool = false) {
        self.plane = plane
        self.point = point
        self.hit = hit
    }
}

/// These are collision planes that can be fed to b2SolvePlanes. Normally this is assembled by the
/// user from plane results in b2PlaneResult.
public struct b2CollisionPlane: Sendable {
    /// The collision plane between the mover and some shape.
    public var plane: b2Plane
    /// Setting this to FLT_MAX makes the plane as rigid as possible. Lower values can make the
    /// plane collision soft. Usually in meters.
    public var pushLimit: Float
    /// The push on the mover determined by b2SolvePlanes. Usually in meters.
    public var push: Float
    /// Indicates if b2ClipVector should clip against this plane. Should be false for soft
    /// collision.
    public var clipVelocity: Bool

    public init(plane: b2Plane = b2Plane(), pushLimit: Float = 0, push: Float = 0, clipVelocity: Bool = false) {
        self.plane = plane
        self.pushLimit = pushLimit
        self.push = push
        self.clipVelocity = clipVelocity
    }
}

/// Result returned by b2SolvePlanes.
public struct b2PlaneSolverResult: Sendable {
    /// The final relative translation.
    public var delta: b2Vec2
    /// The number of iterations used by the plane solver. For diagnostics.
    public var iterationCount: Int32

    public init(delta: b2Vec2 = b2Vec2(), iterationCount: Int32 = 0) {
        self.delta = delta
        self.iterationCount = iterationCount
    }
}
