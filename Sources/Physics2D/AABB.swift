//
//  AABB.swift
//  Physics2D
//
//  Box2D's aabb.h and aabb.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Is this a valid bounding box? Not NaN or infinity. Upper bound greater than or equal to lower
/// bound.
public func b2IsValidAABB(_ a: b2AABB) -> Bool {
    let d = b2Sub(a.upperBound, a.lowerBound)
    var valid = d.x >= 0 && d.y >= 0
    valid = valid && b2IsValidVec2(a.lowerBound) && b2IsValidVec2(a.upperBound)
    return valid
}

/// Get surface area of an AABB (the perimeter length)
@inline(__always)
func b2Perimeter(_ a: b2AABB) -> Float {
    let wx = a.upperBound.x - a.lowerBound.x
    let wy = a.upperBound.y - a.lowerBound.y
    return 2.0 * (wx + wy)
}

/// Enlarge a to contain b
/// @return true if the AABB grew
@inline(__always)
func b2EnlargeAABB(_ a: inout b2AABB, _ b: b2AABB) -> Bool {
    var changed = false
    if b.lowerBound.x < a.lowerBound.x {
        a.lowerBound.x = b.lowerBound.x
        changed = true
    }

    if b.lowerBound.y < a.lowerBound.y {
        a.lowerBound.y = b.lowerBound.y
        changed = true
    }

    if a.upperBound.x < b.upperBound.x {
        a.upperBound.x = b.upperBound.x
        changed = true
    }

    if a.upperBound.y < b.upperBound.y {
        a.upperBound.y = b.upperBound.y
        changed = true
    }

    return changed
}

/// Translate a relative AABB into world space, adding in double and rounding once, as Box2D does.
@inline(__always)
func b2OffsetAABB(_ box: b2AABB, _ origin: b2Pos) -> b2AABB {
    var result = b2AABB()
    result.lowerBound.x = b2RoundDownFloat(Double(origin.x) + Double(box.lowerBound.x))
    result.lowerBound.y = b2RoundDownFloat(Double(origin.y) + Double(box.lowerBound.y))
    result.upperBound.x = b2RoundUpFloat(Double(origin.x) + Double(box.upperBound.x))
    result.upperBound.y = b2RoundUpFloat(Double(origin.y) + Double(box.upperBound.y))
    return result
}

/// Ray cast an AABB. From Real-time Collision Detection, p179.
func b2AABB_RayCast(_ a: b2AABB, _ p1: b2Vec2, _ p2: b2Vec2) -> b2CastOutput {
    // Radius not handled
    var output = b2CastOutput()

    var tMin = -FLT_MAX
    var tMax = FLT_MAX

    let p = p1
    let d = b2Sub(p2, p1)
    let absD = b2Abs(d)

    var normal = b2Vec2_zero

    // x-coordinate
    if absD.x < FLT_EPSILON {
        // parallel
        if p.x < a.lowerBound.x || a.upperBound.x < p.x {
            return output
        }
    } else {
        let inv_d = 1.0 / d.x
        var t1 = (a.lowerBound.x - p.x) * inv_d
        var t2 = (a.upperBound.x - p.x) * inv_d

        // Sign of the normal vector.
        var s: Float = -1.0

        if t1 > t2 {
            let tmp = t1
            t1 = t2
            t2 = tmp
            s = 1.0
        }

        // Push the min up
        if t1 > tMin {
            normal.y = 0
            normal.x = s
            tMin = t1
        }

        // Pull the max down
        tMax = b2MinFloat(tMax, t2)

        if tMin > tMax {
            return output
        }
    }

    // y-coordinate
    if absD.y < FLT_EPSILON {
        // parallel
        if p.y < a.lowerBound.y || a.upperBound.y < p.y {
            return output
        }
    } else {
        let inv_d = 1.0 / d.y
        var t1 = (a.lowerBound.y - p.y) * inv_d
        var t2 = (a.upperBound.y - p.y) * inv_d

        // Sign of the normal vector.
        var s: Float = -1.0

        if t1 > t2 {
            let tmp = t1
            t1 = t2
            t2 = tmp
            s = 1.0
        }

        // Push the min up
        if t1 > tMin {
            normal.x = 0
            normal.y = s
            tMin = t1
        }

        // Pull the max down
        tMax = b2MinFloat(tMax, t2)

        if tMin > tMax {
            return output
        }
    }

    // Does the ray start inside the box?
    if tMin < 0 {
        return output
    }

    // Does the ray intersect beyond the segment length?
    if 1.0 < tMin {
        return output
    }

    // Intersection.
    output.fraction = tMin
    output.normal = normal
    output.point = b2Lerp(p1, p2, tMin)
    output.hit = true
    return output
}
