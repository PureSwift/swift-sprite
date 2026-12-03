//
//  Geometry.swift
//  Physics2D
//
//  Box2D's geometry.c. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  `b2ComputeFatShapeAABB` takes a world's `b2Shape`, and comes with the
//  world's shapes.
//

/// Validate ray cast input data (NaN, etc)
public func b2IsValidRay(_ input: b2RayCastInput) -> Bool {
    let isValid = b2IsValidVec2(input.origin) && b2IsValidVec2(input.translation) &&
        b2IsValidFloat(input.maxFraction) && 0 <= input.maxFraction && input.maxFraction < B2_HUGE
    return isValid
}

private func b2ComputePolygonCentroid(_ vertices: UnsafePointer<b2Vec2>, _ count: Int) -> b2Vec2 {
    var center = b2Vec2(x: 0, y: 0)
    var area: Float = 0

    // Get a reference point for forming triangles.
    // Use the first vertex to reduce round-off errors.
    let origin = vertices[0]

    let inv3: Float = 1.0 / 3.0

    var i = 1
    while i < count - 1 {
        // Triangle edges
        let e1 = b2Sub(vertices[i], origin)
        let e2 = b2Sub(vertices[i + 1], origin)
        let a = 0.5 * b2Cross(e1, e2)

        // Area weighted centroid
        center = b2MulAdd(center, a * inv3, b2Add(e1, e2))
        area += a
        i += 1
    }

    B2_ASSERT(area > FLT_EPSILON)
    let invArea = 1.0 / area
    center.x *= invArea
    center.y *= invArea

    // Restore offset
    center = b2Add(origin, center)

    return center
}

/// Make a convex polygon from a convex hull. This will assert if the hull is not valid.
/// @warning Do not manually fill in the hull data, it must come directly from b2ComputeHull
public func b2MakePolygon(_ hull: b2Hull, _ radius: Float) -> b2Polygon {
    B2_ASSERT(b2ValidateHull(hull))

    if hull.count < 3 {
        // Handle a bad hull when assertions are disabled
        return b2MakeSquare(0.5)
    }

    var shape = b2Polygon()
    shape.count = hull.count
    shape.radius = radius

    let count = Int(shape.count)

    // Copy vertices
    for i in 0 ..< count {
        shape.vertices[i] = hull.points[i]
    }

    // Compute normals. Ensure the edges have non-zero length.
    for i in 0 ..< count {
        let i1 = i
        let i2 = i + 1 < count ? i + 1 : 0
        let edge = b2Sub(shape.vertices[i2], shape.vertices[i1])
        B2_ASSERT(b2Dot(edge, edge) > FLT_EPSILON * FLT_EPSILON)
        shape.normals[i] = b2Normalize(b2CrossVS(edge, 1.0))
    }

    shape.centroid = shape.vertices.withUnsafeBufferPointer { b2ComputePolygonCentroid($0.baseAddress!, count) }

    return shape
}

/// Make an offset convex polygon from a convex hull. This will assert if the hull is not valid.
/// @warning Do not manually fill in the hull data, it must come directly from b2ComputeHull
public func b2MakeOffsetPolygon(_ hull: b2Hull, _ position: b2Vec2, _ rotation: b2Rot) -> b2Polygon {
    b2MakeOffsetRoundedPolygon(hull, position, rotation, 0)
}

/// Make an offset convex polygon from a convex hull with a radius. This will assert if the hull is
/// not valid.
/// @warning Do not manually fill in the hull data, it must come directly from b2ComputeHull
public func b2MakeOffsetRoundedPolygon(_ hull: b2Hull, _ position: b2Vec2, _ rotation: b2Rot, _ radius: Float) -> b2Polygon {
    B2_ASSERT(b2ValidateHull(hull))

    if hull.count < 3 {
        // Handle a bad hull when assertions are disabled
        return b2MakeSquare(0.5)
    }

    let transform = b2Transform(p: position, q: rotation)

    var shape = b2Polygon()
    shape.count = hull.count
    shape.radius = radius

    let count = Int(shape.count)

    // Copy vertices
    for i in 0 ..< count {
        shape.vertices[i] = b2TransformPoint(transform, hull.points[i])
    }

    // Compute normals. Ensure the edges have non-zero length.
    for i in 0 ..< count {
        let i1 = i
        let i2 = i + 1 < count ? i + 1 : 0
        let edge = b2Sub(shape.vertices[i2], shape.vertices[i1])
        B2_ASSERT(b2Dot(edge, edge) > FLT_EPSILON * FLT_EPSILON)
        shape.normals[i] = b2Normalize(b2CrossVS(edge, 1.0))
    }

    shape.centroid = shape.vertices.withUnsafeBufferPointer { b2ComputePolygonCentroid($0.baseAddress!, count) }

    return shape
}

/// Make a square polygon, bypassing the need for a convex hull.
/// @param halfWidth the half-width
public func b2MakeSquare(_ halfWidth: Float) -> b2Polygon {
    b2MakeBox(halfWidth, halfWidth)
}

/// Make a box (rectangle) polygon, bypassing the need for a convex hull.
/// @param halfWidth the half-width (x-axis)
/// @param halfHeight the half-height (y-axis)
public func b2MakeBox(_ halfWidth: Float, _ halfHeight: Float) -> b2Polygon {
    B2_ASSERT(b2IsValidFloat(halfWidth) && halfWidth > 0)
    B2_ASSERT(b2IsValidFloat(halfHeight) && halfHeight > 0)

    var shape = b2Polygon()
    shape.count = 4
    shape.vertices[0] = b2Vec2(x: -halfWidth, y: -halfHeight)
    shape.vertices[1] = b2Vec2(x: halfWidth, y: -halfHeight)
    shape.vertices[2] = b2Vec2(x: halfWidth, y: halfHeight)
    shape.vertices[3] = b2Vec2(x: -halfWidth, y: halfHeight)
    shape.normals[0] = b2Vec2(x: 0, y: -1)
    shape.normals[1] = b2Vec2(x: 1, y: 0)
    shape.normals[2] = b2Vec2(x: 0, y: 1)
    shape.normals[3] = b2Vec2(x: -1, y: 0)
    shape.radius = 0
    shape.centroid = b2Vec2_zero
    return shape
}

/// Make a rounded box, bypassing the need for a convex hull.
/// @param halfWidth the half-width (x-axis)
/// @param halfHeight the half-height (y-axis)
/// @param radius the radius of the rounded extension
public func b2MakeRoundedBox(_ halfWidth: Float, _ halfHeight: Float, _ radius: Float) -> b2Polygon {
    B2_ASSERT(b2IsValidFloat(radius) && radius >= 0)
    var shape = b2MakeBox(halfWidth, halfHeight)
    shape.radius = radius
    return shape
}

/// Make an offset box, bypassing the need for a convex hull.
/// @param halfWidth the half-width (x-axis)
/// @param halfHeight the half-height (y-axis)
/// @param center the local center of the box
/// @param rotation the local rotation of the box
public func b2MakeOffsetBox(_ halfWidth: Float, _ halfHeight: Float, _ center: b2Vec2, _ rotation: b2Rot) -> b2Polygon {
    let xf = b2Transform(p: center, q: rotation)

    var shape = b2Polygon()
    shape.count = 4
    shape.vertices[0] = b2TransformPoint(xf, b2Vec2(x: -halfWidth, y: -halfHeight))
    shape.vertices[1] = b2TransformPoint(xf, b2Vec2(x: halfWidth, y: -halfHeight))
    shape.vertices[2] = b2TransformPoint(xf, b2Vec2(x: halfWidth, y: halfHeight))
    shape.vertices[3] = b2TransformPoint(xf, b2Vec2(x: -halfWidth, y: halfHeight))
    shape.normals[0] = b2RotateVector(xf.q, b2Vec2(x: 0, y: -1))
    shape.normals[1] = b2RotateVector(xf.q, b2Vec2(x: 1, y: 0))
    shape.normals[2] = b2RotateVector(xf.q, b2Vec2(x: 0, y: 1))
    shape.normals[3] = b2RotateVector(xf.q, b2Vec2(x: -1, y: 0))
    shape.radius = 0
    shape.centroid = xf.p
    return shape
}

/// Make an offset rounded box, bypassing the need for a convex hull.
/// @param halfWidth the half-width (x-axis)
/// @param halfHeight the half-height (y-axis)
/// @param center the local center of the box
/// @param rotation the local rotation of the box
/// @param radius the radius of the rounded extension
public func b2MakeOffsetRoundedBox(_ halfWidth: Float, _ halfHeight: Float, _ center: b2Vec2, _ rotation: b2Rot, _ radius: Float) -> b2Polygon {
    B2_ASSERT(b2IsValidFloat(radius) && radius >= 0)
    let xf = b2Transform(p: center, q: rotation)

    var shape = b2Polygon()
    shape.count = 4
    shape.vertices[0] = b2TransformPoint(xf, b2Vec2(x: -halfWidth, y: -halfHeight))
    shape.vertices[1] = b2TransformPoint(xf, b2Vec2(x: halfWidth, y: -halfHeight))
    shape.vertices[2] = b2TransformPoint(xf, b2Vec2(x: halfWidth, y: halfHeight))
    shape.vertices[3] = b2TransformPoint(xf, b2Vec2(x: -halfWidth, y: halfHeight))
    shape.normals[0] = b2RotateVector(xf.q, b2Vec2(x: 0, y: -1))
    shape.normals[1] = b2RotateVector(xf.q, b2Vec2(x: 1, y: 0))
    shape.normals[2] = b2RotateVector(xf.q, b2Vec2(x: 0, y: 1))
    shape.normals[3] = b2RotateVector(xf.q, b2Vec2(x: -1, y: 0))
    shape.radius = radius
    shape.centroid = xf.p
    return shape
}

/// Transform a polygon. This is useful for transferring a shape from one body to another.
public func b2TransformPolygon(_ transform: b2Transform, _ polygon: b2Polygon) -> b2Polygon {
    var p = polygon

    for i in 0 ..< Int(p.count) {
        p.vertices[i] = b2TransformPoint(transform, p.vertices[i])
        p.normals[i] = b2RotateVector(transform.q, p.normals[i])
    }

    p.centroid = b2TransformPoint(transform, p.centroid)

    return p
}

/// Compute mass properties of a circle
public func b2ComputeCircleMass(_ shape: b2Circle, _ density: Float) -> b2MassData {
    let rr = shape.radius * shape.radius

    var massData = b2MassData()
    massData.mass = density * B2_PI * rr
    massData.center = shape.center

    // inertia about the center of mass
    massData.rotationalInertia = massData.mass * 0.5 * rr

    return massData
}

/// Compute mass properties of a capsule
public func b2ComputeCapsuleMass(_ shape: b2Capsule, _ density: Float) -> b2MassData {
    let radius = shape.radius
    let rr = radius * radius
    let p1 = shape.center1
    let p2 = shape.center2
    let length = b2Length(b2Sub(p2, p1))
    let ll = length * length

    let circleMass = density * (B2_PI * radius * radius)
    let boxMass = density * (2.0 * radius * length)

    var massData = b2MassData()
    massData.mass = circleMass + boxMass
    massData.center.x = 0.5 * (p1.x + p2.x)
    massData.center.y = 0.5 * (p1.y + p2.y)

    // two offset half circles, both halves add up to full circle and each half is offset by half length
    // semi-circle centroid = 4 r / 3 pi
    // Need to apply parallel-axis theorem twice:
    // 1. shift semi-circle centroid to origin
    // 2. shift semi-circle to box end
    // m * ((h + lc)^2 - lc^2) = m * (h^2 + 2 * h * lc)
    // See: https://en.wikipedia.org/wiki/Parallel_axis_theorem
    // I verified this formula by computing the convex hull of a 128 vertex capsule

    // half circle centroid
    let lc = 4.0 * radius / (3.0 * B2_PI)

    // half length of rectangular portion of capsule
    let h = 0.5 * length

    let circleInertia = circleMass * (0.5 * rr + h * h + 2.0 * h * lc)
    let boxInertia = boxMass * (4.0 * rr + ll) / 12.0
    massData.rotationalInertia = circleInertia + boxInertia

    return massData
}

/// Compute mass properties of a polygon
public func b2ComputePolygonMass(_ shape: b2Polygon, _ density: Float) -> b2MassData {
    // Polygon mass, centroid, and inertia.
    // Let rho be the polygon density in mass per unit area.
    // Then:
    // mass = rho * int(dA)
    // centroid.x = (1/mass) * rho * int(x * dA)
    // centroid.y = (1/mass) * rho * int(y * dA)
    // I = rho * int((x*x + y*y) * dA)
    //
    // We can compute these integrals by summing all the integrals
    // for each triangle of the polygon. To evaluate the integral
    // for a single triangle, we make a change of variables to
    // the (u,v) coordinates of the triangle:
    // x = x0 + e1x * u + e2x * v
    // y = y0 + e1y * u + e2y * v
    // where 0 <= u && 0 <= v && u + v <= 1.
    //
    // We integrate u from [0,1-v] and then v from [0,1].
    // We also need to use the Jacobian of the transformation:
    // D = cross(e1, e2)
    //
    // Simplification: triangle centroid = (1/3) * (p1 + p2 + p3)
    //
    // The rest of the derivation is handled by computer algebra.

    B2_ASSERT(shape.count > 0)

    if shape.count == 1 {
        var circle = b2Circle()
        circle.center = shape.vertices[0]
        circle.radius = shape.radius
        return b2ComputeCircleMass(circle, density)
    }

    if shape.count == 2 {
        var capsule = b2Capsule()
        capsule.center1 = shape.vertices[0]
        capsule.center2 = shape.vertices[1]
        capsule.radius = shape.radius
        return b2ComputeCapsuleMass(capsule, density)
    }

    var vertices = FixedArray8(repeating: b2Vec2())
    let count = Int(shape.count)
    let radius = shape.radius

    if radius > 0 {
        // Approximate mass of rounded polygons by pushing out the vertices.
        let sqrt2: Float = 1.412
        for i in 0 ..< count {
            let j = i == 0 ? count - 1 : i - 1
            let n1 = shape.normals[j]
            let n2 = shape.normals[i]

            let mid = b2Normalize(b2Add(n1, n2))
            vertices[i] = b2MulAdd(shape.vertices[i], sqrt2 * radius, mid)
        }
    } else {
        for i in 0 ..< count {
            vertices[i] = shape.vertices[i]
        }
    }

    var center = b2Vec2(x: 0, y: 0)
    var area: Float = 0
    var rotationalInertia: Float = 0

    // Get a reference point for forming triangles.
    // Use the first vertex to reduce round-off errors.
    let r = vertices[0]

    let inv3: Float = 1.0 / 3.0

    var i = 1
    while i < count - 1 {
        // Triangle edges
        let e1 = b2Sub(vertices[i], r)
        let e2 = b2Sub(vertices[i + 1], r)

        let D = b2Cross(e1, e2)

        let triangleArea = 0.5 * D
        area += triangleArea

        // Area weighted centroid, r at origin
        center = b2MulAdd(center, triangleArea * inv3, b2Add(e1, e2))

        let ex1 = e1.x, ey1 = e1.y
        let ex2 = e2.x, ey2 = e2.y

        let intx2 = ex1 * ex1 + ex2 * ex1 + ex2 * ex2
        let inty2 = ey1 * ey1 + ey2 * ey1 + ey2 * ey2

        rotationalInertia += (0.25 * inv3 * D) * (intx2 + inty2)
        i += 1
    }

    var massData = b2MassData()

    // Total mass
    massData.mass = density * area

    // Center of mass, shift back from origin at r
    B2_ASSERT(area > FLT_EPSILON)
    let invArea = 1.0 / area
    center.x *= invArea
    center.y *= invArea
    massData.center = b2Add(r, center)

    // Inertia tensor relative to the local origin (point s).
    massData.rotationalInertia = density * rotationalInertia

    // Shift inertia to center of mass
    massData.rotationalInertia -= massData.mass * b2Dot(center, center)

    // If this goes negative we are hosed
    B2_ASSERT(massData.rotationalInertia >= 0)

    return massData
}

// AABBs are built in double and narrowed to float once. In large world mode the narrowing rounds
// outward so the box always contains the shape, and the inflation (speculative margin) folds into
// the double step, otherwise it vanishes into a float ULP far from the origin. In float mode the
// rounding helpers are plain casts.

func b2ComputeCircleFatAABB(_ shape: b2Circle, _ xf: b2WorldTransform, _ extra: Float) -> b2AABB {
    let c = b2TransformWorldPoint(xf, shape.center)
    let r = Double(shape.radius) + Double(extra)
    return b2AABB(
        lowerBound: b2Vec2(x: b2RoundDownFloat(Double(c.x) - r), y: b2RoundDownFloat(Double(c.y) - r)),
        upperBound: b2Vec2(x: b2RoundUpFloat(Double(c.x) + r), y: b2RoundUpFloat(Double(c.y) + r))
    )
}

func b2ComputeCapsuleFatAABB(_ shape: b2Capsule, _ xf: b2WorldTransform, _ extra: Float) -> b2AABB {
    let v1 = b2TransformWorldPoint(xf, shape.center1)
    let v2 = b2TransformWorldPoint(xf, shape.center2)
    let r = Double(shape.radius) + Double(extra)
    return b2AABB(
        lowerBound: b2Vec2(
            x: b2RoundDownFloat(Double(v1.x < v2.x ? v1.x : v2.x) - r),
            y: b2RoundDownFloat(Double(v1.y < v2.y ? v1.y : v2.y) - r)
        ),
        upperBound: b2Vec2(
            x: b2RoundUpFloat(Double(v1.x > v2.x ? v1.x : v2.x) + r),
            y: b2RoundUpFloat(Double(v1.y > v2.y ? v1.y : v2.y) + r)
        )
    )
}

func b2ComputePolygonFatAABB(_ shape: b2Polygon, _ xf: b2WorldTransform, _ extra: Float) -> b2AABB {
    B2_ASSERT(shape.count > 0)
    var v = b2TransformWorldPoint(xf, shape.vertices[0])
    var lx = Double(v.x), ly = Double(v.y), ux = Double(v.x), uy = Double(v.y)

    var i = 1
    while i < Int(shape.count) {
        v = b2TransformWorldPoint(xf, shape.vertices[i])
        lx = Double(v.x) < lx ? Double(v.x) : lx
        ly = Double(v.y) < ly ? Double(v.y) : ly
        ux = Double(v.x) > ux ? Double(v.x) : ux
        uy = Double(v.y) > uy ? Double(v.y) : uy
        i += 1
    }

    let r = Double(shape.radius) + Double(extra)
    return b2AABB(
        lowerBound: b2Vec2(x: b2RoundDownFloat(lx - r), y: b2RoundDownFloat(ly - r)),
        upperBound: b2Vec2(x: b2RoundUpFloat(ux + r), y: b2RoundUpFloat(uy + r))
    )
}

func b2ComputeSegmentFatAABB(_ shape: b2Segment, _ xf: b2WorldTransform, _ extra: Float) -> b2AABB {
    let v1 = b2TransformWorldPoint(xf, shape.point1)
    let v2 = b2TransformWorldPoint(xf, shape.point2)
    let e = Double(extra)
    return b2AABB(
        lowerBound: b2Vec2(
            x: b2RoundDownFloat(Double(v1.x < v2.x ? v1.x : v2.x) - e),
            y: b2RoundDownFloat(Double(v1.y < v2.y ? v1.y : v2.y) - e)
        ),
        upperBound: b2Vec2(
            x: b2RoundUpFloat(Double(v1.x > v2.x ? v1.x : v2.x) + e),
            y: b2RoundUpFloat(Double(v1.y > v2.y ? v1.y : v2.y) + e)
        )
    )
}

/// Compute the bounding box of a transformed circle
public func b2ComputeCircleBounds(_ shape: b2Circle, _ xf: b2WorldTransform) -> b2AABB {
    b2ComputeCircleFatAABB(shape, xf, 0)
}

/// Compute the bounding box of a transformed capsule
public func b2ComputeCapsuleBounds(_ shape: b2Capsule, _ xf: b2WorldTransform) -> b2AABB {
    b2ComputeCapsuleFatAABB(shape, xf, 0)
}

/// Compute the bounding box of a transformed polygon
public func b2ComputePolygonBounds(_ shape: b2Polygon, _ xf: b2WorldTransform) -> b2AABB {
    b2ComputePolygonFatAABB(shape, xf, 0)
}

/// Compute the bounding box of a transformed line segment
public func b2ComputeSegmentBounds(_ shape: b2Segment, _ xf: b2WorldTransform) -> b2AABB {
    b2ComputeSegmentFatAABB(shape, xf, 0)
}

/// Test a point for overlap with a circle in local space
public func b2PointInCircle(_ shape: b2Circle, _ point: b2Vec2) -> Bool {
    let center = shape.center
    return b2DistanceSquared(point, center) <= shape.radius * shape.radius
}

/// Test a point for overlap with a capsule in local space
public func b2PointInCapsule(_ shape: b2Capsule, _ point: b2Vec2) -> Bool {
    let rr = shape.radius * shape.radius
    let p1 = shape.center1
    let p2 = shape.center2

    let d = b2Sub(p2, p1)
    let dd = b2Dot(d, d)
    if dd == 0 {
        // Capsule is really a circle
        return b2DistanceSquared(point, p1) <= rr
    }

    // Get closest point on capsule segment
    // c = p1 + t * d
    // dot(point - c, d) = 0
    // dot(point - p1 - t * d, d) = 0
    // t = dot(point - p1, d) / dot(d, d)
    var t = b2Dot(b2Sub(point, p1), d) / dd
    t = b2ClampFloat(t, 0, 1)
    let c = b2MulAdd(p1, t, d)

    // Is query point within radius around closest point?
    return b2DistanceSquared(point, c) <= rr
}

/// Test a point for overlap with a convex polygon in local space
public func b2PointInPolygon(_ shape: b2Polygon, _ point: b2Vec2) -> Bool {
    var input = b2DistanceInput()
    input.proxyA = b2MakePolygonProxy(shape, 0)
    input.proxyB = withUnsafePointer(to: point) { b2MakeProxy($0, 1, 0) }
    input.transform = b2Transform_identity
    input.useRadii = false

    var cache = b2SimplexCache()
    let output = b2ComputeShapeDistance(input, &cache, nil, 0)

    return output.distance <= shape.radius
}

/// Ray cast versus circle shape in local space.
///
/// Precision Improvements for Ray / Sphere Intersection - Ray Tracing Gems 2019
/// http://www.codercorner.com/blog/?p=321
public func b2CastRayCircle(_ shape: b2Circle, _ input: b2RayCastInput) -> b2CastOutput {
    B2_ASSERT(b2IsValidRay(input))

    let p = shape.center

    var output = b2CastOutput()

    // Shift ray so circle center is the origin
    let s = b2Sub(input.origin, p)

    let r = shape.radius
    let rr = r * r

    var length: Float = 0
    let d = b2GetLengthAndNormalize(&length, input.translation)
    if length == 0 {
        // zero length ray

        if b2LengthSquared(s) < rr {
            // initial overlap
            output.point = input.origin
            output.hit = true
        }

        return output
    }

    // Find closest point on ray to origin

    // solve: dot(s + t * d, d) = 0
    let t = -b2Dot(s, d)

    // c is the closest point on the line to the origin
    let c = b2MulAdd(s, t, d)

    let cc = b2Dot(c, c)

    if cc > rr {
        // closest point is outside the circle
        return output
    }

    // Pythagoras
    let h = (rr - cc).squareRoot()

    let fraction = t - h

    if fraction < 0 || input.maxFraction * length < fraction {
        // intersection is point outside the range of the ray segment

        if b2LengthSquared(s) < rr {
            // initial overlap
            output.point = input.origin
            output.hit = true
        }

        return output
    }

    // hit point relative to center
    let hitPoint = b2MulAdd(s, fraction, d)

    output.fraction = fraction / length
    output.normal = b2Normalize(hitPoint)
    output.point = b2MulAdd(p, shape.radius, output.normal)
    output.hit = true

    return output
}

/// Ray cast versus capsule shape in local space.
public func b2CastRayCapsule(_ shape: b2Capsule, _ input: b2RayCastInput) -> b2CastOutput {
    B2_ASSERT(b2IsValidRay(input))

    var output = b2CastOutput()

    let v1 = shape.center1
    let v2 = shape.center2

    let e = b2Sub(v2, v1)

    var capsuleLength: Float = 0
    let a = b2GetLengthAndNormalize(&capsuleLength, e)

    if capsuleLength < FLT_EPSILON {
        // Capsule is really a circle
        let circle = b2Circle(center: v1, radius: shape.radius)
        return b2CastRayCircle(circle, input)
    }

    let p1 = input.origin
    let d = input.translation

    // Ray from capsule start to ray start
    let q = b2Sub(p1, v1)
    let qa = b2Dot(q, a)

    // Vector to ray start that is perpendicular to capsule axis
    let qp = b2MulAdd(q, -qa, a)

    let radius = shape.radius

    // Does the ray start within the infinite length capsule?
    if b2Dot(qp, qp) < radius * radius {
        if qa < 0 {
            // start point behind capsule segment
            let circle = b2Circle(center: v1, radius: shape.radius)
            return b2CastRayCircle(circle, input)
        }

        if qa > capsuleLength {
            // start point ahead of capsule segment
            let circle = b2Circle(center: v2, radius: shape.radius)
            return b2CastRayCircle(circle, input)
        }

        // ray starts inside capsule -> no hit
        output.point = input.origin
        output.hit = true
        return output
    }

    // Perpendicular to capsule axis, pointing right
    var n = b2Vec2(x: a.y, y: -a.x)

    var rayLength: Float = 0
    let u = b2GetLengthAndNormalize(&rayLength, d)

    // Intersect ray with infinite length capsule
    // v1 + radius * n + s1 * a = p1 + s2 * u
    // v1 - radius * n + s1 * a = p1 + s2 * u

    // s1 * a - s2 * u = b
    // b = q - radius * ap
    // or
    // b = q + radius * ap

    // Cramer's rule [a -u]
    let den = -a.x * u.y + u.x * a.y
    if -FLT_EPSILON < den && den < FLT_EPSILON {
        // Ray is parallel to capsule and outside infinite length capsule
        return output
    }

    let b1 = b2MulSub(q, radius, n)
    let b2 = b2MulAdd(q, radius, n)

    let invDen = 1.0 / den

    // Cramer's rule [a b1]
    let s21 = (a.x * b1.y - b1.x * a.y) * invDen

    // Cramer's rule [a b2]
    let s22 = (a.x * b2.y - b2.x * a.y) * invDen

    let s2: Float
    let b: b2Vec2
    if s21 < s22 {
        s2 = s21
        b = b1
    } else {
        s2 = s22
        b = b2
        n = b2Neg(n)
    }

    if s2 < 0 || input.maxFraction * rayLength < s2 {
        return output
    }

    // Cramer's rule [b -u]
    let s1 = (-b.x * u.y + u.x * b.y) * invDen

    if s1 < 0 {
        // ray passes behind capsule segment
        let circle = b2Circle(center: v1, radius: shape.radius)
        return b2CastRayCircle(circle, input)
    } else if capsuleLength < s1 {
        // ray passes ahead of capsule segment
        let circle = b2Circle(center: v2, radius: shape.radius)
        return b2CastRayCircle(circle, input)
    } else {
        // ray hits capsule side
        output.fraction = s2 / rayLength
        output.point = b2Add(b2Lerp(v1, v2, s1 / capsuleLength), b2MulSV(shape.radius, n))
        output.normal = n
        output.hit = true
        return output
    }
}

/// Ray cast versus segment shape in local space. Optionally treat the segment as one-sided with
/// hits from the left side being treated as a miss.
public func b2CastRaySegment(_ shape: b2Segment, _ input: b2RayCastInput, _ oneSided: Bool) -> b2CastOutput {
    if oneSided {
        // Skip left-side collision
        let offset = b2Cross(b2Sub(input.origin, shape.point1), b2Sub(shape.point2, shape.point1))
        if offset < 0 {
            return b2CastOutput()
        }
    }

    // Put the ray into the edge's frame of reference.
    let p1 = input.origin
    let d = input.translation

    let v1 = shape.point1
    let v2 = shape.point2
    let e = b2Sub(v2, v1)

    var output = b2CastOutput()

    var length: Float = 0
    let eUnit = b2GetLengthAndNormalize(&length, e)
    if length == 0 {
        return output
    }

    // Normal points to the right, looking from v1 towards v2
    var normal = b2RightPerp(eUnit)

    // Intersect ray with infinite segment using normal
    // Similar to intersecting a ray with an infinite plane
    // p = p1 + t * d
    // dot(normal, p - v1) = 0
    // dot(normal, p1 - v1) + t * dot(normal, d) = 0
    let numerator = b2Dot(normal, b2Sub(v1, p1))
    let denominator = b2Dot(normal, d)

    if denominator == 0 {
        // parallel
        return output
    }

    let t = numerator / denominator
    if t < 0 || input.maxFraction < t {
        // out of ray range
        return output
    }

    // Intersection point on infinite segment
    let p = b2MulAdd(p1, t, d)

    // Compute position of p along segment
    // p = v1 + s * e
    // s = dot(p - v1, e) / dot(e, e)

    let s = b2Dot(b2Sub(p, v1), eUnit)
    if s < 0 || length < s {
        // out of segment range
        return output
    }

    if numerator > 0 {
        normal = b2Neg(normal)
    }

    output.fraction = t
    output.point = p
    output.normal = normal
    output.hit = true

    return output
}

/// Ray cast versus polygon shape in local space.
public func b2CastRayPolygon(_ shape: b2Polygon, _ input: b2RayCastInput) -> b2CastOutput {
    B2_ASSERT(b2IsValidRay(input))

    if shape.radius == 0 {
        // Shift all math to first vertex since the polygon may be far
        // from the origin.
        let base = shape.vertices[0]

        let p1 = b2Sub(input.origin, base)
        let d = input.translation

        var lower: Float = 0, upper = input.maxFraction

        var index = -1

        var output = b2CastOutput()

        for edgeIndex in 0 ..< Int(shape.count) {
            // p = p1 + a * d
            // dot(normal, p - v) = 0
            // dot(normal, p1 - v) + a * dot(normal, d) = 0
            let vertex = b2Sub(shape.vertices[edgeIndex], base)
            let numerator = b2Dot(shape.normals[edgeIndex], b2Sub(vertex, p1))
            let denominator = b2Dot(shape.normals[edgeIndex], d)

            if denominator == 0 {
                // Parallel and runs outside edge
                if numerator < 0 {
                    return output
                }
            } else {
                // Note: we want this predicate without division:
                // lower < numerator / denominator, where denominator < 0
                // Since denominator < 0, we have to flip the inequality:
                // lower < numerator / denominator <==> denominator * lower > numerator.
                if denominator < 0 && numerator < lower * denominator {
                    // Increase lower.
                    // The segment enters this half-space.
                    lower = numerator / denominator
                    index = edgeIndex
                } else if denominator > 0 && numerator < upper * denominator {
                    // Decrease upper.
                    // The segment exits this half-space.
                    upper = numerator / denominator
                }
            }

            if upper < lower {
                // Ray misses
                return output
            }
        }

        B2_ASSERT(0 <= lower && lower <= input.maxFraction)

        if index >= 0 {
            output.fraction = lower
            output.normal = shape.normals[index]
            output.point = b2MulAdd(input.origin, lower, d)
            output.hit = true
        } else {
            // initial overlap
            output.point = input.origin
            output.hit = true
        }

        return output
    }

    var castInput = b2ShapeCastPairInput()
    castInput.proxyA = b2MakePolygonProxy(shape, shape.radius)
    castInput.proxyB = withUnsafePointer(to: input.origin) { b2MakeProxy($0, 1, 0) }
    castInput.transform = b2Transform_identity
    castInput.translationB = input.translation
    castInput.maxFraction = input.maxFraction
    castInput.canEncroach = false
    return b2CastShape(castInput)
}

/// Shape cast versus a circle.
public func b2CastShapeCircle(_ shape: b2Circle, _ input: b2ShapeCastInput) -> b2CastOutput {
    var pairInput = b2ShapeCastPairInput()
    pairInput.proxyA = withUnsafePointer(to: shape.center) { b2MakeProxy($0, 1, shape.radius) }
    pairInput.proxyB = input.proxy
    pairInput.transform = b2Transform_identity
    pairInput.translationB = input.translation
    pairInput.maxFraction = input.maxFraction
    pairInput.canEncroach = input.canEncroach

    return b2CastShape(pairInput)
}

/// Shape cast versus a capsule.
public func b2CastShapeCapsule(_ shape: b2Capsule, _ input: b2ShapeCastInput) -> b2CastOutput {
    var pairInput = b2ShapeCastPairInput()
    pairInput.proxyA = b2MakeTwoPointProxy(shape.center1, shape.center2, shape.radius)
    pairInput.proxyB = input.proxy
    pairInput.transform = b2Transform_identity
    pairInput.translationB = input.translation
    pairInput.maxFraction = input.maxFraction
    pairInput.canEncroach = input.canEncroach

    return b2CastShape(pairInput)
}

/// Shape cast versus a line segment.
public func b2CastShapeSegment(_ shape: b2Segment, _ input: b2ShapeCastInput) -> b2CastOutput {
    var pairInput = b2ShapeCastPairInput()
    pairInput.proxyA = b2MakeTwoPointProxy(shape.point1, shape.point2, 0)
    pairInput.proxyB = input.proxy
    pairInput.transform = b2Transform_identity
    pairInput.translationB = input.translation
    pairInput.maxFraction = input.maxFraction
    pairInput.canEncroach = input.canEncroach

    return b2CastShape(pairInput)
}

/// Shape cast versus a convex polygon.
public func b2CastShapePolygon(_ shape: b2Polygon, _ input: b2ShapeCastInput) -> b2CastOutput {
    var pairInput = b2ShapeCastPairInput()
    pairInput.proxyA = b2MakePolygonProxy(shape, shape.radius)
    pairInput.proxyB = input.proxy
    pairInput.transform = b2Transform_identity
    pairInput.translationB = input.translation
    pairInput.maxFraction = input.maxFraction
    pairInput.canEncroach = input.canEncroach

    return b2CastShape(pairInput)
}

func b2CollideMoverAndCircle(_ mover: b2Capsule, _ shape: b2Circle) -> b2PlaneResult {
    var distanceInput = b2DistanceInput()
    distanceInput.proxyA = withUnsafePointer(to: shape.center) { b2MakeProxy($0, 1, 0) }
    distanceInput.proxyB = b2MakeTwoPointProxy(mover.center1, mover.center2, mover.radius)
    distanceInput.transform = b2Transform_identity
    distanceInput.useRadii = false

    let totalRadius = mover.radius + shape.radius

    var cache = b2SimplexCache()
    let distanceOutput = b2ComputeShapeDistance(distanceInput, &cache, nil, 0)

    if distanceOutput.distance <= totalRadius {
        let plane = b2Plane(normal: distanceOutput.normal, offset: totalRadius - distanceOutput.distance)
        return b2PlaneResult(plane: plane, point: distanceOutput.pointA, hit: true)
    }

    return b2PlaneResult()
}

func b2CollideMoverAndCapsule(_ mover: b2Capsule, _ shape: b2Capsule) -> b2PlaneResult {
    var distanceInput = b2DistanceInput()
    distanceInput.proxyA = b2MakeTwoPointProxy(shape.center1, shape.center2, 0)
    distanceInput.proxyB = b2MakeTwoPointProxy(mover.center1, mover.center2, mover.radius)
    distanceInput.transform = b2Transform_identity
    distanceInput.useRadii = false

    let totalRadius = mover.radius + shape.radius

    var cache = b2SimplexCache()
    let distanceOutput = b2ComputeShapeDistance(distanceInput, &cache, nil, 0)

    if distanceOutput.distance <= totalRadius {
        let plane = b2Plane(normal: distanceOutput.normal, offset: totalRadius - distanceOutput.distance)
        return b2PlaneResult(plane: plane, point: distanceOutput.pointA, hit: true)
    }

    return b2PlaneResult()
}

func b2CollideMoverAndPolygon(_ mover: b2Capsule, _ shape: b2Polygon) -> b2PlaneResult {
    var distanceInput = b2DistanceInput()
    distanceInput.proxyA = b2MakePolygonProxy(shape, shape.radius)
    distanceInput.proxyB = b2MakeTwoPointProxy(mover.center1, mover.center2, mover.radius)
    distanceInput.transform = b2Transform_identity
    distanceInput.useRadii = false

    let totalRadius = mover.radius + shape.radius

    var cache = b2SimplexCache()
    let distanceOutput = b2ComputeShapeDistance(distanceInput, &cache, nil, 0)

    if distanceOutput.distance <= totalRadius {
        let plane = b2Plane(normal: distanceOutput.normal, offset: totalRadius - distanceOutput.distance)
        return b2PlaneResult(plane: plane, point: distanceOutput.pointA, hit: true)
    }

    return b2PlaneResult()
}

func b2CollideMoverAndSegment(_ mover: b2Capsule, _ shape: b2Segment) -> b2PlaneResult {
    var distanceInput = b2DistanceInput()
    distanceInput.proxyA = b2MakeTwoPointProxy(shape.point1, shape.point2, 0)
    distanceInput.proxyB = b2MakeTwoPointProxy(mover.center1, mover.center2, mover.radius)
    distanceInput.transform = b2Transform_identity
    distanceInput.useRadii = false

    let totalRadius = mover.radius

    var cache = b2SimplexCache()
    let distanceOutput = b2ComputeShapeDistance(distanceInput, &cache, nil, 0)

    if distanceOutput.distance <= totalRadius {
        let plane = b2Plane(normal: distanceOutput.normal, offset: totalRadius - distanceOutput.distance)
        return b2PlaneResult(plane: plane, point: distanceOutput.pointA, hit: true)
    }

    return b2PlaneResult()
}

// MARK: Proxies of Box2D's adjacent fields

/// `b2MakeProxy( polygon->vertices, polygon->count, radius )`.
@inline(__always)
func b2MakePolygonProxy(_ polygon: b2Polygon, _ radius: Float) -> b2ShapeProxy {
    polygon.vertices.withUnsafeBufferPointer { b2MakeProxy($0.baseAddress!, polygon.count, radius) }
}

/// `b2MakeProxy( &shape->center1, 2, radius )`: Box2D passes two adjacent
/// fields, such as a capsule's centers, as an array of two.
@inline(__always)
func b2MakeTwoPointProxy(_ point1: b2Vec2, _ point2: b2Vec2, _ radius: Float) -> b2ShapeProxy {
    let points = FixedArray2(point1, point2)
    return withUnsafePointer(to: points.storage) {
        b2MakeProxy(UnsafeRawPointer($0).assumingMemoryBound(to: b2Vec2.self), 2, radius)
    }
}
