//
//  Hull.swift
//  Physics2D
//
//  Box2D's hull.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// quickhull recursion
private func b2RecurseHull(_ p1: b2Vec2, _ p2: b2Vec2, _ ps: UnsafePointer<b2Vec2>, _ count: Int) -> b2Hull {
    var hull = b2Hull()
    hull.count = 0

    if count == 0 {
        return hull
    }

    // create an edge vector pointing from p1 to p2
    let e = b2Normalize(b2Sub(p2, p1))

    // discard points left of e and find point furthest to the right of e
    var rightPoints = FixedArray8(repeating: b2Vec2())
    var rightCount = 0

    var bestIndex = 0
    var bestDistance = b2Cross(b2Sub(ps[bestIndex], p1), e)
    if bestDistance > 0 {
        rightPoints[rightCount] = ps[bestIndex]
        rightCount += 1
    }

    var i = 1
    while i < count {
        let distance = b2Cross(b2Sub(ps[i], p1), e)
        if distance > bestDistance {
            bestIndex = i
            bestDistance = distance
        }

        if distance > 0 {
            rightPoints[rightCount] = ps[i]
            rightCount += 1
        }
        i += 1
    }

    if bestDistance < 2.0 * B2_LINEAR_SLOP {
        return hull
    }

    let bestPoint = ps[bestIndex]

    // compute hull to the right of p1-bestPoint
    let hull1 = rightPoints.withUnsafeBufferPointer { b2RecurseHull(p1, bestPoint, $0.baseAddress!, rightCount) }

    // compute hull to the right of bestPoint-p2
    let hull2 = rightPoints.withUnsafeBufferPointer { b2RecurseHull(bestPoint, p2, $0.baseAddress!, rightCount) }

    // stitch together hulls
    for i in 0 ..< Int(hull1.count) {
        hull.points[Int(hull.count)] = hull1.points[i]
        hull.count += 1
    }

    hull.points[Int(hull.count)] = bestPoint
    hull.count += 1

    for i in 0 ..< Int(hull2.count) {
        hull.points[Int(hull.count)] = hull2.points[i]
        hull.count += 1
    }

    B2_ASSERT(hull.count < B2_MAX_POLYGON_VERTICES)

    return hull
}

/// Compute the convex hull of a set of points. Returns an empty hull if it fails.
///
/// quickhull algorithm
/// - merges vertices based on B2_LINEAR_SLOP
/// - removes collinear points using B2_LINEAR_SLOP
/// - returns an empty hull if it fails
///
/// Some failure cases:
/// - all points very close together
/// - all points on a line
/// - less than 3 points
/// - more than B2_MAX_POLYGON_VERTICES points
/// @warning Do not modify a hull once it has been computed
public func b2ComputeHull(_ points: UnsafePointer<b2Vec2>, _ count: Int32) -> b2Hull {
    var hull = b2Hull()
    hull.count = 0

    if count < 3 || count > B2_MAX_POLYGON_VERTICES {
        // check your data
        return hull
    }

    let count = Int(b2MinInt(count, B2_MAX_POLYGON_VERTICES))

    var aabb = b2AABB(lowerBound: b2Vec2(x: FLT_MAX, y: FLT_MAX), upperBound: b2Vec2(x: -FLT_MAX, y: -FLT_MAX))

    // Perform aggressive point welding. First point always remains.
    // Also compute the bounding box for later.
    var ps = FixedArray8(repeating: b2Vec2())
    var n = 0
    let linearSlop = B2_LINEAR_SLOP
    let tolSqr = 0.25 * linearSlop * linearSlop
    for i in 0 ..< count {
        aabb.lowerBound = b2Min(aabb.lowerBound, points[i])
        aabb.upperBound = b2Max(aabb.upperBound, points[i])

        let vi = points[i]

        var unique = true
        for j in 0 ..< n {
            let vj = ps[j]

            let distSqr = b2DistanceSquared(vi, vj)
            if distSqr < tolSqr {
                unique = false
                break
            }
        }

        if unique {
            ps[n] = vi
            n += 1
        }
    }

    if n < 3 {
        // all points very close together, check your data and check your scale
        return hull
    }

    // Find an extreme point as the first point on the hull
    let c = b2AABB_Center(aabb)
    var f1 = 0
    var dsq1 = b2DistanceSquared(c, ps[f1])
    for i in 1 ..< n {
        let dsq = b2DistanceSquared(c, ps[i])
        if dsq > dsq1 {
            f1 = i
            dsq1 = dsq
        }
    }

    // remove p1 from working set
    let p1 = ps[f1]
    ps[f1] = ps[n - 1]
    n = n - 1

    var f2 = 0
    var dsq2 = b2DistanceSquared(p1, ps[f2])
    for i in 1 ..< n {
        let dsq = b2DistanceSquared(p1, ps[i])
        if dsq > dsq2 {
            f2 = i
            dsq2 = dsq
        }
    }

    // remove p2 from working set
    let p2 = ps[f2]
    ps[f2] = ps[n - 1]
    n = n - 1

    // split the points into points that are left and right of the line p1-p2.
    var rightPoints = FixedArray8(repeating: b2Vec2())
    var rightCount = 0

    var leftPoints = FixedArray8(repeating: b2Vec2())
    var leftCount = 0

    let e = b2Normalize(b2Sub(p2, p1))

    for i in 0 ..< n {
        let d = b2Cross(b2Sub(ps[i], p1), e)

        // slop used here to skip points that are very close to the line p1-p2
        if d >= 2.0 * linearSlop {
            rightPoints[rightCount] = ps[i]
            rightCount += 1
        } else if d <= -2.0 * linearSlop {
            leftPoints[leftCount] = ps[i]
            leftCount += 1
        }
    }

    // compute hulls on right and left
    let hull1 = rightPoints.withUnsafeBufferPointer { b2RecurseHull(p1, p2, $0.baseAddress!, rightCount) }
    let hull2 = leftPoints.withUnsafeBufferPointer { b2RecurseHull(p2, p1, $0.baseAddress!, leftCount) }

    if hull1.count == 0 && hull2.count == 0 {
        // all points collinear
        return hull
    }

    // stitch hulls together, preserving CCW winding order
    hull.points[Int(hull.count)] = p1
    hull.count += 1

    for i in 0 ..< Int(hull1.count) {
        hull.points[Int(hull.count)] = hull1.points[i]
        hull.count += 1
    }

    hull.points[Int(hull.count)] = p2
    hull.count += 1

    for i in 0 ..< Int(hull2.count) {
        hull.points[Int(hull.count)] = hull2.points[i]
        hull.count += 1
    }

    B2_ASSERT(hull.count <= B2_MAX_POLYGON_VERTICES)

    // merge collinear
    var searching = true
    while searching && hull.count > 2 {
        searching = false

        let hullCount = Int(hull.count)
        for i in 0 ..< hullCount {
            let i1 = i
            let i2 = (i + 1) % hullCount
            let i3 = (i + 2) % hullCount

            let s1 = hull.points[i1]
            let s2 = hull.points[i2]
            let s3 = hull.points[i3]

            // unit edge vector for s1-s3
            let r = b2Normalize(b2Sub(s3, s1))

            let distance = b2Cross(b2Sub(s2, s1), r)
            if distance <= 2.0 * linearSlop {
                // remove midpoint from hull
                var j = i2
                while j < hullCount - 1 {
                    hull.points[j] = hull.points[j + 1]
                    j += 1
                }
                hull.count -= 1

                // continue searching for collinear points
                searching = true

                break
            }
        }
    }

    if hull.count < 3 {
        // all points collinear, shouldn't be reached since this was validated above
        hull.count = 0
    }

    return hull
}

/// This determines if a hull is valid. Checks for:
/// - convexity
/// - collinear points
///
/// This is expensive and should not be called at runtime.
public func b2ValidateHull(_ hull: b2Hull) -> Bool {
    if hull.count < 3 || B2_MAX_POLYGON_VERTICES < hull.count {
        return false
    }

    let count = Int(hull.count)

    // test that every point is behind every edge
    for i in 0 ..< count {
        // create an edge vector
        let i1 = i
        let i2 = i < count - 1 ? i1 + 1 : 0
        let p = hull.points[i1]
        let e = b2Normalize(b2Sub(hull.points[i2], p))

        for j in 0 ..< count {
            // skip points that subtend the current edge
            if j == i1 || j == i2 {
                continue
            }

            let distance = b2Cross(b2Sub(hull.points[j], p), e)
            if distance >= 0 {
                return false
            }
        }
    }

    // test for collinear points
    let linearSlop = B2_LINEAR_SLOP
    for i in 0 ..< count {
        let i1 = i
        let i2 = (i + 1) % count
        let i3 = (i + 2) % count

        let p1 = hull.points[i1]
        let p2 = hull.points[i2]
        let p3 = hull.points[i3]

        let e = b2Normalize(b2Sub(p3, p1))

        let distance = b2Cross(b2Sub(p2, p1), e)
        if distance <= linearSlop {
            // p1-p2-p3 are collinear
            return false
        }
    }

    return true
}
