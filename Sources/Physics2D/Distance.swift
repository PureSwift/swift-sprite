//
//  Distance.swift
//  Physics2D
//
//  Box2D's distance.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Evaluate the transform sweep at a specific time.
public func b2GetSweepTransform(_ sweep: b2Sweep, _ time: Float) -> b2Transform {
    // https://fgiesen.wordpress.com/2012/08/15/linear-interpolation-past-present-and-future/
    var xf = b2Transform()
    xf.p = b2Add(b2MulSV(1.0 - time, sweep.c1), b2MulSV(time, sweep.c2))

    let q = b2Rot(
        c: (1.0 - time) * sweep.q1.c + time * sweep.q2.c,
        s: (1.0 - time) * sweep.q1.s + time * sweep.q2.s
    )

    xf.q = b2NormalizeRot(q)

    // Shift to origin
    xf.p = b2Sub(xf.p, b2RotateVector(xf.q, sweep.localCenter))
    return xf
}

/// Compute the distance between two line segments, clamping at the end points if needed.
/// Follows Ericson 5.1.9 Closest Points of Two Line Segments
public func b2ComputeSegmentDistance(_ p1: b2Vec2, _ q1: b2Vec2, _ p2: b2Vec2, _ q2: b2Vec2) -> b2SegmentDistanceResult {
    var result = b2SegmentDistanceResult()

    let d1 = b2Sub(q1, p1)
    let d2 = b2Sub(q2, p2)
    let r = b2Sub(p1, p2)
    let dd1 = b2Dot(d1, d1)
    let dd2 = b2Dot(d2, d2)
    let rd1 = b2Dot(r, d1)
    let rd2 = b2Dot(r, d2)

    let epsSqr = FLT_EPSILON * FLT_EPSILON

    if dd1 < epsSqr || dd2 < epsSqr {
        // Handle all degeneracies
        if dd1 >= epsSqr {
            // Segment 2 is degenerate
            result.fraction1 = b2ClampFloat(-rd1 / dd1, 0.0, 1.0)
            result.fraction2 = 0.0
        } else if dd2 >= epsSqr {
            // Segment 1 is degenerate
            result.fraction1 = 0.0
            result.fraction2 = b2ClampFloat(rd2 / dd2, 0.0, 1.0)
        } else {
            result.fraction1 = 0.0
            result.fraction2 = 0.0
        }
    } else {
        // Non-degenerate segments
        let d12 = b2Dot(d1, d2)

        let denominator = dd1 * dd2 - d12 * d12

        // Fraction on segment 1
        var f1: Float = 0.0
        if denominator != 0.0 {
            // not parallel
            f1 = b2ClampFloat((d12 * rd2 - rd1 * dd2) / denominator, 0.0, 1.0)
        }

        // Compute point on segment 2 closest to p1 + f1 * d1
        var f2 = (d12 * f1 + rd2) / dd2

        // Clamping of segment 2 requires a do over on segment 1
        if f2 < 0.0 {
            f2 = 0.0
            f1 = b2ClampFloat(-rd1 / dd1, 0.0, 1.0)
        } else if f2 > 1.0 {
            f2 = 1.0
            f1 = b2ClampFloat((d12 - rd1) / dd1, 0.0, 1.0)
        }

        result.fraction1 = f1
        result.fraction2 = f2
    }

    result.closest1 = b2MulAdd(p1, result.fraction1, d1)
    result.closest2 = b2MulAdd(p2, result.fraction2, d2)
    result.distanceSquared = b2DistanceSquared(result.closest1, result.closest2)
    return result
}

/// Make a proxy for use in overlap, shape cast, and related functions. This is a deep copy of the
/// points.
public func b2MakeProxy(_ points: UnsafePointer<b2Vec2>, _ count: Int32, _ radius: Float) -> b2ShapeProxy {
    let count = b2MinInt(count, B2_MAX_POLYGON_VERTICES)
    var proxy = b2ShapeProxy()
    for i in 0 ..< Int(count) {
        proxy.points[i] = points[i]
    }
    proxy.count = count
    proxy.radius = radius
    return proxy
}

/// Make a proxy with a transform. This is a deep copy of the points.
public func b2MakeOffsetProxy(_ points: UnsafePointer<b2Vec2>, _ count: Int32, _ radius: Float, _ position: b2Vec2, _ rotation: b2Rot) -> b2ShapeProxy {
    let count = b2MinInt(count, B2_MAX_POLYGON_VERTICES)
    let transform = b2Transform(p: position, q: rotation)
    var proxy = b2ShapeProxy()
    for i in 0 ..< Int(count) {
        proxy.points[i] = b2TransformPoint(transform, points[i])
    }
    proxy.count = count
    proxy.radius = radius
    return proxy
}

@inline(__always)
func b2Weight2(_ a1: Float, _ w1: b2Vec2, _ a2: Float, _ w2: b2Vec2) -> b2Vec2 {
    b2Vec2(x: a1 * w1.x + a2 * w2.x, y: a1 * w1.y + a2 * w2.y)
}

@inline(__always)
func b2Weight3(_ a1: Float, _ w1: b2Vec2, _ a2: Float, _ w2: b2Vec2, _ a3: Float, _ w3: b2Vec2) -> b2Vec2 {
    b2Vec2(x: a1 * w1.x + a2 * w2.x + a3 * w3.x, y: a1 * w1.y + a2 * w2.y + a3 * w3.y)
}

@inline(__always)
func b2FindSupport(_ proxy: b2ShapeProxy, _ direction: b2Vec2) -> Int32 {
    let count = Int(proxy.count)

    var bestIndex = 0
    var bestValue = b2Dot(proxy.points[0], direction)
    var i = 1
    while i < count {
        let value = b2Dot(proxy.points[i], direction)
        if value > bestValue {
            bestIndex = i
            bestValue = value
        }
        i += 1
    }

    return Int32(bestIndex)
}

/// The simplex's vertices as an array: C's `{ &s.v1, &s.v2, &s.v3 }`.
extension b2Simplex {

    @inline(__always)
    fileprivate subscript(vertex index: Int) -> b2SimplexVertex {
        get {
            switch index {
            case 0: return v1
            case 1: return v2
            default:
                B2_ASSERT(index == 2)
                return v3
            }
        }
        set {
            switch index {
            case 0: v1 = newValue
            case 1: v2 = newValue
            default:
                B2_ASSERT(index == 2)
                v3 = newValue
            }
        }
    }
}

func b2MakeSimplexFromCache(_ cache: b2SimplexCache, _ proxyA: b2ShapeProxy, _ proxyB: b2ShapeProxy) -> b2Simplex {
    B2_ASSERT(cache.count <= 3)
    var s = b2Simplex()

    // Copy data from cache.
    s.count = Int32(cache.count)

    for i in 0 ..< Int(s.count) {
        var v = b2SimplexVertex()
        v.indexA = Int32(cache.indexA[i])
        v.indexB = Int32(cache.indexB[i])
        v.wA = proxyA.points[Int(v.indexA)]
        v.wB = proxyB.points[Int(v.indexB)]
        v.w = b2Sub(v.wA, v.wB)

        // invalid
        v.a = -1.0
        s[vertex: i] = v
    }

    // If the cache is empty or invalid ...
    if s.count == 0 {
        var v = s.v1
        v.indexA = 0
        v.indexB = 0
        v.wA = proxyA.points[0]
        v.wB = proxyB.points[0]
        v.w = b2Sub(v.wA, v.wB)
        v.a = 1.0
        s.v1 = v
        s.count = 1
    }

    return s
}

func b2MakeSimplexCache(_ simplex: b2Simplex) -> b2SimplexCache {
    var cache = b2SimplexCache()
    cache.count = UInt16(truncatingIfNeeded: simplex.count)
    for i in 0 ..< Int(simplex.count) {
        cache.indexA[i] = UInt8(truncatingIfNeeded: simplex[vertex: i].indexA)
        cache.indexB[i] = UInt8(truncatingIfNeeded: simplex[vertex: i].indexB)
    }

    return cache
}

func b2ComputeWitnessPoints(_ s: b2Simplex, _ a: inout b2Vec2, _ b: inout b2Vec2) {
    switch s.count {
    case 1:
        a = s.v1.wA
        b = s.v1.wB

    case 2:
        a = b2Weight2(s.v1.a, s.v1.wA, s.v2.a, s.v2.wA)
        b = b2Weight2(s.v1.a, s.v1.wB, s.v2.a, s.v2.wB)

    case 3:
        a = b2Weight3(s.v1.a, s.v1.wA, s.v2.a, s.v2.wA, s.v3.a, s.v3.wA)
        // todo why are these not equal?
        //*b = b2Weight3(s->v1.a, s->v1.wB, s->v2.a, s->v2.wB, s->v3.a, s->v3.wB);
        b = a

    default:
        a = b2Vec2_zero
        b = b2Vec2_zero
        B2_ASSERT(false)
    }
}

// Solve a line segment using barycentric coordinates.
//
// p = a1 * w1 + a2 * w2
// a1 + a2 = 1
//
// The vector from the origin to the closest point on the line is
// perpendicular to the line.
// e12 = w2 - w1
// dot(p, e) = 0
// a1 * dot(w1, e) + a2 * dot(w2, e) = 0
//
// 2-by-2 linear system
// [1      1     ][a1] = [1]
// [w1.e12 w2.e12][a2] = [0]
//
// Define
// d12_1 =  dot(w2, e12)
// d12_2 = -dot(w1, e12)
// d12 = d12_1 + d12_2
//
// Solution
// a1 = d12_1 / d12
// a2 = d12_2 / d12
//
// returns a vector that points towards the origin
func b2SolveSimplex2(_ s: inout b2Simplex) -> b2Vec2 {
    let w1 = s.v1.w
    let w2 = s.v2.w
    let e12 = b2Sub(w2, w1)

    // w1 region
    let d12_2 = -b2Dot(w1, e12)
    if d12_2 <= 0.0 {
        // a2 <= 0, so we clamp it to 0
        s.v1.a = 1.0
        s.count = 1
        return b2Neg(w1)
    }

    // w2 region
    let d12_1 = b2Dot(w2, e12)
    if d12_1 <= 0.0 {
        // a1 <= 0, so we clamp it to 0
        s.v2.a = 1.0
        s.count = 1
        s.v1 = s.v2
        return b2Neg(w2)
    }

    // Must be in e12 region.
    let inv_d12 = 1.0 / (d12_1 + d12_2)
    s.v1.a = d12_1 * inv_d12
    s.v2.a = d12_2 * inv_d12
    s.count = 2
    return b2CrossSV(b2Cross(b2Add(w1, w2), e12), e12)
}

func b2SolveSimplex3(_ s: inout b2Simplex) -> b2Vec2 {
    let w1 = s.v1.w
    let w2 = s.v2.w
    let w3 = s.v3.w

    // Edge12
    // [1      1     ][a1] = [1]
    // [w1.e12 w2.e12][a2] = [0]
    // a3 = 0
    let e12 = b2Sub(w2, w1)
    let w1e12 = b2Dot(w1, e12)
    let w2e12 = b2Dot(w2, e12)
    let d12_1 = w2e12
    let d12_2 = -w1e12

    // Edge13
    // [1      1     ][a1] = [1]
    // [w1.e13 w3.e13][a3] = [0]
    // a2 = 0
    let e13 = b2Sub(w3, w1)
    let w1e13 = b2Dot(w1, e13)
    let w3e13 = b2Dot(w3, e13)
    let d13_1 = w3e13
    let d13_2 = -w1e13

    // Edge23
    // [1      1     ][a2] = [1]
    // [w2.e23 w3.e23][a3] = [0]
    // a1 = 0
    let e23 = b2Sub(w3, w2)
    let w2e23 = b2Dot(w2, e23)
    let w3e23 = b2Dot(w3, e23)
    let d23_1 = w3e23
    let d23_2 = -w2e23

    // Triangle123
    let n123 = b2Cross(e12, e13)

    let d123_1 = n123 * b2Cross(w2, w3)
    let d123_2 = n123 * b2Cross(w3, w1)
    let d123_3 = n123 * b2Cross(w1, w2)

    // w1 region
    if d12_2 <= 0.0 && d13_2 <= 0.0 {
        s.v1.a = 1.0
        s.count = 1
        return b2Neg(w1)
    }

    // e12
    if d12_1 > 0.0 && d12_2 > 0.0 && d123_3 <= 0.0 {
        let inv_d12 = 1.0 / (d12_1 + d12_2)
        s.v1.a = d12_1 * inv_d12
        s.v2.a = d12_2 * inv_d12
        s.count = 2
        return b2CrossSV(b2Cross(b2Add(w1, w2), e12), e12)
    }

    // e13
    if d13_1 > 0.0 && d13_2 > 0.0 && d123_2 <= 0.0 {
        let inv_d13 = 1.0 / (d13_1 + d13_2)
        s.v1.a = d13_1 * inv_d13
        s.v3.a = d13_2 * inv_d13
        s.count = 2
        s.v2 = s.v3
        return b2CrossSV(b2Cross(b2Add(w1, w3), e13), e13)
    }

    // w2 region
    if d12_1 <= 0.0 && d23_2 <= 0.0 {
        s.v2.a = 1.0
        s.count = 1
        s.v1 = s.v2
        return b2Neg(w2)
    }

    // w3 region
    if d13_1 <= 0.0 && d23_1 <= 0.0 {
        s.v3.a = 1.0
        s.count = 1
        s.v1 = s.v3
        return b2Neg(w3)
    }

    // e23
    if d23_1 > 0.0 && d23_2 > 0.0 && d123_1 <= 0.0 {
        let inv_d23 = 1.0 / (d23_1 + d23_2)
        s.v2.a = d23_1 * inv_d23
        s.v3.a = d23_2 * inv_d23
        s.count = 2
        s.v1 = s.v3
        return b2CrossSV(b2Cross(b2Add(w2, w3), e23), e23)
    }

    // Must be in triangle123
    let inv_d123 = 1.0 / (d123_1 + d123_2 + d123_3)
    s.v1.a = d123_1 * inv_d123
    s.v2.a = d123_2 * inv_d123
    s.v3.a = d123_3 * inv_d123
    s.count = 3

    // No search direction
    return b2Vec2_zero
}

/// Compute the closest points between two shapes represented as point clouds. b2SimplexCache cache
/// is input/output. On the first call set b2SimplexCache.count to zero. The underlying GJK
/// algorithm may be debugged by passing in debug simplexes and capacity. You may pass in NULL and 0
/// for these.
// Uses GJK for computing the distance between convex shapes.
// https://box2d.org/files/ErinCatto_GJK_GDC2010.pdf
// I spent time optimizing this and could find no further significant gains 3/30/2025
public func b2ComputeShapeDistance(
    _ input: b2DistanceInput,
    _ cache: inout b2SimplexCache,
    _ simplexes: UnsafeMutablePointer<b2Simplex>?,
    _ simplexCapacity: Int32
) -> b2DistanceOutput {
    B2_ASSERT(input.proxyA.count > 0 && input.proxyB.count > 0)
    B2_ASSERT(input.proxyA.radius >= 0.0)
    B2_ASSERT(input.proxyB.radius >= 0.0)

    var output = b2DistanceOutput()

    let proxyA = input.proxyA

    // Get proxyB in frame A to avoid further transforms in the main loop.
    // This is still a performance gain at 8 points.
    var localProxyB = b2ShapeProxy()
    do {
        localProxyB.count = input.proxyB.count
        localProxyB.radius = input.proxyB.radius
        for i in 0 ..< Int(localProxyB.count) {
            localProxyB.points[i] = b2TransformPoint(input.transform, input.proxyB.points[i])
        }
    }

    // Initialize the simplex.
    var simplex = b2MakeSimplexFromCache(cache, proxyA, localProxyB)

    var simplexIndex: Int32 = 0
    if let simplexes, simplexIndex < simplexCapacity {
        simplexes[Int(simplexIndex)] = simplex
        simplexIndex += 1
    }

    var nonUnitNormal = b2Vec2_zero

    // These store the vertices of the last simplex so that we can check for duplicates and prevent cycling.
    var saveA = FixedArray3<Int32>(repeating: 0)
    var saveB = FixedArray3<Int32>(repeating: 0)

    // Main iteration loop. All computations are done in frame A.
    let maxIterations: Int32 = 20
    var iteration: Int32 = 0
    while iteration < maxIterations {
        // Copy simplex so we can identify duplicates.
        let saveCount = Int(simplex.count)
        for i in 0 ..< saveCount {
            saveA[i] = simplex[vertex: i].indexA
            saveB[i] = simplex[vertex: i].indexB
        }

        var d = b2Vec2()
        switch simplex.count {
        case 1:
            d = b2Neg(simplex.v1.w)

        case 2:
            d = b2SolveSimplex2(&simplex)

        case 3:
            d = b2SolveSimplex3(&simplex)

        default:
            B2_ASSERT(false)
        }

        // If we have 3 points, then the origin is in the corresponding triangle.
        if simplex.count == 3 {
            // Overlap
            cache = b2MakeSimplexCache(simplex)
            var localPointA = b2Vec2(), localPointB = b2Vec2()
            b2ComputeWitnessPoints(simplex, &localPointA, &localPointB)
            output.distance = 0.0
            output.pointA = localPointA
            output.pointB = localPointB
            return output
        }

        // Box2D records the simplex here when NDEBUG isn't defined; its release build, which this
        // port matches, doesn't.

        // Ensure the search direction is numerically fit.
        if b2Dot(d, d) < 1000.0 * FLT_MIN {
            // This is unlikely but could lead to bad cycling.
            // The branch predictor seems to make this check have low cost.

            // The origin is probably contained by a line segment
            // or triangle. Thus the shapes are overlapped.

            cache = b2MakeSimplexCache(simplex)

            // Must return overlap due to invalid normal.
            var localPointA = b2Vec2(), localPointB = b2Vec2()
            b2ComputeWitnessPoints(simplex, &localPointA, &localPointB)
            output.distance = 0.0
            output.pointA = localPointA
            output.pointB = localPointB
            return output
        }

        // Save the normal
        nonUnitNormal = d

        // Compute a tentative new simplex vertex using support points.
        // support = support(a, d) - support(b, -d)
        var vertex = simplex[vertex: Int(simplex.count)]
        vertex.indexA = b2FindSupport(proxyA, d)
        vertex.wA = proxyA.points[Int(vertex.indexA)]
        vertex.indexB = b2FindSupport(localProxyB, b2Neg(d))
        vertex.wB = localProxyB.points[Int(vertex.indexB)]
        vertex.w = b2Sub(vertex.wA, vertex.wB)
        simplex[vertex: Int(simplex.count)] = vertex

        // Iteration count is equated to the number of support point calls.
        iteration += 1

        // Check for duplicate support points. This is the main termination criteria.
        var duplicate = false
        for i in 0 ..< saveCount {
            if vertex.indexA == saveA[i] && vertex.indexB == saveB[i] {
                duplicate = true
                break
            }
        }

        // If we found a duplicate support point we must exit to avoid cycling.
        if duplicate {
            break
        }

        // New vertex is valid and needed.
        simplex.count += 1
    }

    // Box2D records the final simplex here when NDEBUG isn't defined; its release build doesn't.

    // Prepare output in frame A
    let normal = b2Normalize(nonUnitNormal)
    B2_ASSERT(b2IsNormalized(normal))

    var localPointA = b2Vec2(), localPointB = b2Vec2()
    b2ComputeWitnessPoints(simplex, &localPointA, &localPointB)
    output.normal = normal
    output.distance = b2Distance(localPointA, localPointB)
    output.pointA = localPointA
    output.pointB = localPointB
    output.iterations = iteration
    output.simplexCount = simplexIndex

    // Cache the simplex
    cache = b2MakeSimplexCache(simplex)

    // Apply radii if requested
    if input.useRadii {
        let radiusA = input.proxyA.radius
        let radiusB = input.proxyB.radius
        output.distance = b2MaxFloat(0.0, output.distance - radiusA - radiusB)

        // Keep closest points on perimeter even if overlapped, this way the points move smoothly.
        output.pointA = b2MulAdd(output.pointA, radiusA, normal)
        output.pointB = b2MulSub(output.pointB, radiusB, normal)
    }

    return output
}

/// Perform a linear shape cast of shape B moving and shape A fixed. Determines the hit point,
/// normal, and translation fraction. The query runs in frame A, so the hit point and normal are
/// returned in frame A. Initially touching shapes return a zero fraction in the output.
// Shape cast using conservative advancement
public func b2CastShape(_ input: b2ShapeCastPairInput) -> b2CastOutput {
    // Compute tolerance
    let linearSlop = B2_LINEAR_SLOP
    let totalRadius = input.proxyA.radius + input.proxyB.radius
    var target = b2MaxFloat(linearSlop, totalRadius - linearSlop)
    let tolerance = 0.25 * linearSlop

    B2_ASSERT(target > tolerance)

    // Prepare input for distance query
    var cache = b2SimplexCache()

    var fraction: Float = 0.0

    var distanceInput = b2DistanceInput()
    distanceInput.proxyA = input.proxyA
    distanceInput.proxyB = input.proxyB
    distanceInput.useRadii = false

    // The whole cast runs in frame A. Advance the relative pose of B in float each iteration,
    // which keeps the math near the local origin and avoids re-relativizing world poses.
    distanceInput.transform = input.transform

    let delta2 = input.translationB
    var output = b2CastOutput()

    var iteration: Int32 = 0
    let maxIterations: Int32 = 20

    while iteration < maxIterations {
        output.iterations += 1

        let distanceOutput = b2ComputeShapeDistance(distanceInput, &cache, nil, 0)

        if distanceOutput.distance < target + tolerance {
            if iteration == 0 {
                if input.canEncroach && distanceOutput.distance > 2.0 * linearSlop {
                    target = distanceOutput.distance - linearSlop
                } else {
                    // Initial overlap
                    output.hit = true

                    // Compute a common point
                    let c1 = b2MulAdd(distanceOutput.pointA, input.proxyA.radius, distanceOutput.normal)
                    let c2 = b2MulAdd(distanceOutput.pointB, -input.proxyB.radius, distanceOutput.normal)
                    output.point = b2Lerp(c1, c2, 0.5)
                    return output
                }
            } else {
                // Regular hit
                B2_ASSERT(distanceOutput.distance > 0.0 && b2IsNormalized(distanceOutput.normal))
                output.fraction = fraction
                output.point = b2MulAdd(distanceOutput.pointA, input.proxyA.radius, distanceOutput.normal)
                output.normal = distanceOutput.normal
                output.hit = true
                return output
            }
        }

        B2_ASSERT(distanceOutput.distance > 0.0)
        B2_ASSERT(b2IsNormalized(distanceOutput.normal))

        // Check if shapes are approaching each other
        let denominator = b2Dot(delta2, distanceOutput.normal)
        if denominator >= 0.0 {
            // Miss
            return output
        }

        // Advance sweep
        fraction += (target - distanceOutput.distance) / denominator
        if fraction >= input.maxFraction {
            // Miss
            return output
        }

        distanceInput.transform.p = b2MulAdd(input.transform.p, fraction, delta2)

        iteration += 1
    }

    // Failure!
    return output
}

// Box2D's experimental b2ShapeCastMerged is compiled out (`#if 0`) and isn't ported.

struct b2SeparationType: RawRepresentable, Equatable {
    var rawValue: UInt32

    init(rawValue: UInt32) {
        self.rawValue = rawValue
    }
}

let b2_pointsType = b2SeparationType(rawValue: 0)
let b2_faceAType = b2SeparationType(rawValue: 1)
let b2_faceBType = b2SeparationType(rawValue: 2)

/// Box2D keeps pointers to the proxies; this keeps copies, which read the same.
struct b2SeparationFunction {
    var proxyA: b2ShapeProxy
    var proxyB: b2ShapeProxy
    var sweepA: b2Sweep
    var sweepB: b2Sweep
    var localPoint: b2Vec2
    var axis: b2Vec2
    var type: b2SeparationType
}

func b2MakeSeparationFunction(
    _ cache: b2SimplexCache,
    _ proxyA: b2ShapeProxy,
    _ sweepA: b2Sweep,
    _ proxyB: b2ShapeProxy,
    _ sweepB: b2Sweep,
    _ t1: Float
) -> b2SeparationFunction {
    var f = b2SeparationFunction(
        proxyA: proxyA,
        proxyB: proxyB,
        sweepA: sweepA,
        sweepB: sweepB,
        localPoint: b2Vec2(),
        axis: b2Vec2(),
        type: b2_pointsType
    )

    let count = Int32(cache.count)
    B2_ASSERT(0 < count && count < 3)

    let xfA = b2GetSweepTransform(sweepA, t1)
    let xfB = b2GetSweepTransform(sweepB, t1)

    if count == 1 {
        f.type = b2_pointsType
        let localPointA = proxyA.points[Int(cache.indexA[0])]
        let localPointB = proxyB.points[Int(cache.indexB[0])]
        let pointA = b2TransformPoint(xfA, localPointA)
        let pointB = b2TransformPoint(xfB, localPointB)
        f.axis = b2Normalize(b2Sub(pointB, pointA))
        f.localPoint = b2Vec2_zero
        return f
    }

    if cache.indexA[0] == cache.indexA[1] {
        // Two points on B and one on A.
        f.type = b2_faceBType
        let localPointB1 = proxyB.points[Int(cache.indexB[0])]
        let localPointB2 = proxyB.points[Int(cache.indexB[1])]

        f.axis = b2CrossVS(b2Sub(localPointB2, localPointB1), 1.0)
        f.axis = b2Normalize(f.axis)
        let normal = b2RotateVector(xfB.q, f.axis)

        f.localPoint = b2Vec2(x: 0.5 * (localPointB1.x + localPointB2.x), y: 0.5 * (localPointB1.y + localPointB2.y))
        let pointB = b2TransformPoint(xfB, f.localPoint)

        let localPointA = proxyA.points[Int(cache.indexA[0])]
        let pointA = b2TransformPoint(xfA, localPointA)

        let s = b2Dot(b2Sub(pointA, pointB), normal)
        if s < 0.0 {
            f.axis = b2Neg(f.axis)
        }
        return f
    }

    // Two points on A and one or two points on B.
    f.type = b2_faceAType
    let localPointA1 = proxyA.points[Int(cache.indexA[0])]
    let localPointA2 = proxyA.points[Int(cache.indexA[1])]

    f.axis = b2CrossVS(b2Sub(localPointA2, localPointA1), 1.0)
    f.axis = b2Normalize(f.axis)
    let normal = b2RotateVector(xfA.q, f.axis)

    f.localPoint = b2Vec2(x: 0.5 * (localPointA1.x + localPointA2.x), y: 0.5 * (localPointA1.y + localPointA2.y))
    let pointA = b2TransformPoint(xfA, f.localPoint)

    let localPointB = proxyB.points[Int(cache.indexB[0])]
    let pointB = b2TransformPoint(xfB, localPointB)

    let s = b2Dot(b2Sub(pointB, pointA), normal)
    if s < 0.0 {
        f.axis = b2Neg(f.axis)
    }
    return f
}

func b2FindMinSeparation(_ f: b2SeparationFunction, _ indexA: inout Int32, _ indexB: inout Int32, _ t: Float) -> Float {
    let xfA = b2GetSweepTransform(f.sweepA, t)
    let xfB = b2GetSweepTransform(f.sweepB, t)

    switch f.type {
    case b2_pointsType:
        let axisA = b2InvRotateVector(xfA.q, f.axis)
        let axisB = b2InvRotateVector(xfB.q, b2Neg(f.axis))

        indexA = b2FindSupport(f.proxyA, axisA)
        indexB = b2FindSupport(f.proxyB, axisB)

        let localPointA = f.proxyA.points[Int(indexA)]
        let localPointB = f.proxyB.points[Int(indexB)]

        let pointA = b2TransformPoint(xfA, localPointA)
        let pointB = b2TransformPoint(xfB, localPointB)

        let separation = b2Dot(b2Sub(pointB, pointA), f.axis)
        return separation

    case b2_faceAType:
        let normal = b2RotateVector(xfA.q, f.axis)
        let pointA = b2TransformPoint(xfA, f.localPoint)

        let axisB = b2InvRotateVector(xfB.q, b2Neg(normal))

        indexA = -1
        indexB = b2FindSupport(f.proxyB, axisB)

        let localPointB = f.proxyB.points[Int(indexB)]
        let pointB = b2TransformPoint(xfB, localPointB)

        let separation = b2Dot(b2Sub(pointB, pointA), normal)
        return separation

    case b2_faceBType:
        let normal = b2RotateVector(xfB.q, f.axis)
        let pointB = b2TransformPoint(xfB, f.localPoint)

        let axisA = b2InvRotateVector(xfA.q, b2Neg(normal))

        indexB = -1
        indexA = b2FindSupport(f.proxyA, axisA)

        let localPointA = f.proxyA.points[Int(indexA)]
        let pointA = b2TransformPoint(xfA, localPointA)

        let separation = b2Dot(b2Sub(pointA, pointB), normal)
        return separation

    default:
        B2_ASSERT(false)
        indexA = -1
        indexB = -1
        return 0.0
    }
}

//
func b2EvaluateSeparation(_ f: b2SeparationFunction, _ indexA: Int32, _ indexB: Int32, _ t: Float) -> Float {
    let xfA = b2GetSweepTransform(f.sweepA, t)
    let xfB = b2GetSweepTransform(f.sweepB, t)

    switch f.type {
    case b2_pointsType:
        let localPointA = f.proxyA.points[Int(indexA)]
        let localPointB = f.proxyB.points[Int(indexB)]

        let pointA = b2TransformPoint(xfA, localPointA)
        let pointB = b2TransformPoint(xfB, localPointB)

        let separation = b2Dot(b2Sub(pointB, pointA), f.axis)
        return separation

    case b2_faceAType:
        let normal = b2RotateVector(xfA.q, f.axis)
        let pointA = b2TransformPoint(xfA, f.localPoint)

        let localPointB = f.proxyB.points[Int(indexB)]
        let pointB = b2TransformPoint(xfB, localPointB)

        let separation = b2Dot(b2Sub(pointB, pointA), normal)
        return separation

    case b2_faceBType:
        let normal = b2RotateVector(xfB.q, f.axis)
        let pointB = b2TransformPoint(xfB, f.localPoint)

        let localPointA = f.proxyA.points[Int(indexA)]
        let pointA = b2TransformPoint(xfA, localPointA)

        let separation = b2Dot(b2Sub(pointA, pointB), normal)
        return separation

    default:
        B2_ASSERT(false)
        return 0.0
    }
}

/// Compute the upper bound on time before two shapes penetrate. Time is represented as a fraction
/// between [0,maxFraction]. This uses a swept separating axis and may miss some intermediate,
/// non-tunneling collisions. If you change the time interval, you should call this function again.
// CCD via the local separating axis method. This seeks progression
// by computing the largest time at which separation is maintained.
public func b2ComputeTimeOfImpact(_ input: b2TOIInput) -> b2TOIOutput {
    var output = b2TOIOutput()
    output.state = b2_toiStateUnknown
    output.fraction = input.maxFraction

    let sweepA = input.sweepA
    let sweepB = input.sweepB
    B2_ASSERT(b2IsNormalizedRot(sweepA.q1) && b2IsNormalizedRot(sweepA.q2))
    B2_ASSERT(b2IsNormalizedRot(sweepB.q1) && b2IsNormalizedRot(sweepB.q2))

    // todo_erin
    // c1 can be at the origin yet the points are far away
    // b2Vec2 origin = b2Add(sweepA.c1, input->proxyA.points[0]);

    let proxyA = input.proxyA
    let proxyB = input.proxyB

    let tMax = input.maxFraction

    // Setup target distance and tolerance
    let totalRadius = proxyA.radius + proxyB.radius
    let target = b2MaxFloat(B2_LINEAR_SLOP, totalRadius - B2_LINEAR_SLOP)
    let tolerance = 0.25 * B2_LINEAR_SLOP
    B2_ASSERT(target > tolerance)

    var t1: Float = 0.0
    let k_maxIterations: Int32 = 20
    var distanceIterations: Int32 = 0

    // Prepare input for distance query.
    var cache = b2SimplexCache()
    var distanceInput = b2DistanceInput()
    distanceInput.proxyA = input.proxyA
    distanceInput.proxyB = input.proxyB
    distanceInput.useRadii = false

    // The outer loop progressively attempts to compute new separating axes.
    // This loop terminates when an axis is repeated (no progress is made).
    while true {
        // Get the distance between shapes. We can also use the results to get a separating axis.
        let xfA = b2GetSweepTransform(sweepA, t1)
        let xfB = b2GetSweepTransform(sweepB, t1)
        distanceInput.transform = b2InvMulTransforms(xfA, xfB)
        let distanceOutput = b2ComputeShapeDistance(distanceInput, &cache, nil, 0)

        // The distance query runs in frame A, project the witness data back to world
        let worldNormal = b2RotateVector(xfA.q, distanceOutput.normal)
        let worldPointA = b2TransformPoint(xfA, distanceOutput.pointA)
        let worldPointB = b2TransformPoint(xfA, distanceOutput.pointB)

        // Progressive time of impact. This handles slender geometry well but introduces
        // significant time loss.
        // if (distanceIterations == 0)
        //{
        //	if ( distanceOutput.distance > totalRadius + B2_SPECULATIVE_DISTANCE )
        //	{
        //		target = totalRadius + B2_SPECULATIVE_DISTANCE - tolerance;
        //	}
        //	else
        //	{
        //		target = distanceOutput.distance - 1.5f * tolerance;
        //		target = b2MaxFloat( target, 2.0f * tolerance );
        //	}
        //}

        distanceIterations += 1

        // If the shapes are overlapped, we give up on continuous collision.
        if distanceOutput.distance <= 0.0 {
            // Failure!
            output.state = b2_toiStateOverlapped
            output.fraction = 0.0
            break
        }

        if distanceOutput.distance <= target + tolerance {
            // Success!
            output.state = b2_toiStateHit
            // Averaged hit point
            let pA = b2MulAdd(worldPointA, proxyA.radius, worldNormal)
            let pB = b2MulAdd(worldPointB, -proxyB.radius, worldNormal)
            output.point = b2Lerp(pA, pB, 0.5)
            output.normal = worldNormal
            output.fraction = t1
            break
        }

        // Initialize the separating axis.
        let fcn = b2MakeSeparationFunction(cache, proxyA, sweepA, proxyB, sweepB, t1)

        // Compute the TOI on the separating axis. We do this by successively
        // resolving the deepest point. This loop is bounded by the number of vertices.
        var done = false
        var t2 = tMax
        var pushBackIterations: Int32 = 0
        while true {
            // Find the deepest point at t2. Store the witness point indices.
            var indexA: Int32 = 0, indexB: Int32 = 0
            var s2 = b2FindMinSeparation(fcn, &indexA, &indexB, t2)

            // Is the final configuration separated?
            if s2 > target + tolerance {
                // Victory!
                output.state = b2_toiStateSeparated
                output.fraction = tMax
                done = true
                break
            }

            // Has the separation reached tolerance?
            if s2 > target - tolerance {
                // Advance the sweeps
                t1 = t2
                break
            }

            // Compute the initial separation of the witness points.
            var s1 = b2EvaluateSeparation(fcn, indexA, indexB, t1)

            // Check for initial overlap. This might happen if the root finder runs out of iterations.
            if s1 < target - tolerance {
                output.state = b2_toiStateFailed
                output.fraction = t1
                done = true
                break
            }

            // Check for touching
            if s1 <= target + tolerance {
                // Success! t1 should hold the TOI (could be 0.0).
                output.state = b2_toiStateHit
                // Averaged hit point
                let pA = b2MulAdd(worldPointA, proxyA.radius, worldNormal)
                let pB = b2MulAdd(worldPointB, -proxyB.radius, worldNormal)
                output.point = b2Lerp(pA, pB, 0.5)
                output.normal = worldNormal
                output.fraction = t1
                done = true
                break
            }

            // Compute 1D root of: f(x) - target = 0
            var rootIterationCount: Int32 = 0
            var a1 = t1, a2 = t2
            while true {
                // Use a mix of false position and bisection.
                let t: Float
                if rootIterationCount & 1 != 0 {
                    // False position to improve convergence.
                    t = a1 + (target - s1) * (a2 - a1) / (s2 - s1)
                } else {
                    // Bisection to guarantee progress.
                    t = 0.5 * (a1 + a2)
                }

                rootIterationCount += 1

                let s = b2EvaluateSeparation(fcn, indexA, indexB, t)

                // Has the separation reached tolerance?
                if b2AbsFloat(s - target) < tolerance {
                    // t2 holds a tentative value for t1
                    t2 = t
                    break
                }

                // Ensure we continue to bracket the root.
                if s > target {
                    a1 = t
                    s1 = s
                } else {
                    a2 = t
                    s2 = s
                }

                if rootIterationCount == 50 {
                    break
                }
            }

            pushBackIterations += 1

            if pushBackIterations == B2_MAX_POLYGON_VERTICES {
                break
            }
        }

        if done {
            break
        }

        if distanceIterations == k_maxIterations {
            // Root finder got stuck. Semi-victory.
            output.state = b2_toiStateFailed
            // Averaged hit point
            let pA = b2MulAdd(worldPointA, proxyA.radius, worldNormal)
            let pB = b2MulAdd(worldPointB, -proxyB.radius, worldNormal)
            output.point = b2Lerp(pA, pB, 0.5)
            output.normal = worldNormal
            output.fraction = t1
            break
        }
    }

    return output
}
