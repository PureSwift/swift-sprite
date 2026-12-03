//
//  GeometryTests.swift
//  Physics2DTests
//

import Testing
import Physics2D

// MARK: Comparisons

func same(_ a: b2Polygon, _ b: b2Polygon) -> Bool {
    guard a.count == b.count, same(a.radius, b.radius), same(a.centroid, b.centroid) else { return false }
    return (0 ..< Int(a.count)).allSatisfy { same(a.vertices[$0], b.vertices[$0]) && same(a.normals[$0], b.normals[$0]) }
}

func same(_ a: b2MassData, _ b: b2MassData) -> Bool {
    same(a.mass, b.mass) && same(a.center, b.center) && same(a.rotationalInertia, b.rotationalInertia)
}

func same(_ a: b2AABB, _ b: b2AABB) -> Bool {
    same(a.lowerBound, b.lowerBound) && same(a.upperBound, b.upperBound)
}

func same(_ a: b2CastOutput, _ b: b2CastOutput) -> Bool {
    same(a.normal, b.normal) && same(a.point, b.point) && same(a.fraction, b.fraction) && a.iterations == b.iterations && a.hit == b.hit
}

/// Every field of both points, used or not: Box2D leaves a clipped second
/// point in place under a one-point manifold, and so must the port.
func same(_ a: b2LocalManifold, _ b: b2LocalManifold) -> Bool {
    guard same(a.normal, b.normal), a.pointCount == b.pointCount else { return false }
    return (0 ..< 2).allSatisfy {
        same(a.points[$0].point, b.points[$0].point) && same(a.points[$0].separation, b.points[$0].separation) && a.points[$0].id == b.points[$0].id
    }
}

func same(_ a: b2SimplexCache, _ b: b2SimplexCache) -> Bool {
    bytes(a) == bytes(b)
}

// MARK: Shapes

extension Random {

    /// A polygon from a random hull, possibly rounded, or nil if the hull failed.
    mutating func polygon(scale: Float = 1) -> b2Polygon? {
        let points = (0 ..< int(3 ... 8)).map { _ in vec2(-scale ... scale) }
        let hull = points.withUnsafeBufferPointer { b2ComputeHull($0.baseAddress!, Int32($0.count)) }
        guard hull.count >= 3 else { return nil }
        return b2MakePolygon(hull, int(0 ... 2) == 0 ? float(0 ... 0.3) : 0)
    }

    mutating func circle() -> b2Circle {
        b2Circle(center: vec2(-0.5 ... 0.5), radius: float(0.05 ... 1))
    }

    mutating func capsule() -> b2Capsule {
        var capsule = b2Capsule(center1: vec2(-1 ... 1), center2: vec2(-1 ... 1), radius: float(0 ... 0.5))
        if b2DistanceSquared(capsule.center1, capsule.center2) < 0.01 {
            capsule.center2 = b2Add(capsule.center1, b2Vec2(x: 0.3, y: 0.1))
        }
        return capsule
    }

    mutating func segment() -> b2Segment {
        let capsule = capsule()
        return b2Segment(point1: capsule.center1, point2: capsule.center2)
    }

    mutating func chainSegment() -> b2ChainSegment {
        let segment = segment()
        let d = b2Sub(segment.point2, segment.point1)
        return b2ChainSegment(
            ghost1: b2Add(b2Sub(segment.point1, d), vec2(-0.6 ... 0.6)),
            segment: segment,
            ghost2: b2Add(b2Add(segment.point2, d), vec2(-0.6 ... 0.6)),
            chainId: 0
        )
    }

    /// A transform near the origin, so shapes touch, overlap or nearly do.
    mutating func near() -> b2Transform {
        transform(-2 ... 2)
    }

    mutating func proxy() -> b2ShapeProxy {
        let points = (0 ..< int(1 ... 8)).map { _ in vec2(-0.5 ... 0.5) }
        return points.withUnsafeBufferPointer { b2MakeProxy($0.baseAddress!, Int32($0.count), int(0 ... 1) == 0 ? 0 : float(0 ... 0.3)) }
    }

    mutating func ray() -> b2RayCastInput {
        b2RayCastInput(origin: vec2(-3 ... 3), translation: vec2(-6 ... 6), maxFraction: int(0 ... 3) == 0 ? float(0 ... 1) : 1)
    }
}

/// Geometry and contact manifolds against Box2D's C library, bit for bit.
@Suite struct GeometryTests {

    @Test func polygonsAreBox2Ds() {
        var random = Random(seed: 21)
        var made = 0
        for _ in 0 ..< 20_000 {
            let points = (0 ..< random.int(3 ... 8)).map { _ in random.vec2(-2 ... 2) }
            let hull = points.withUnsafeBufferPointer { b2ComputeHull($0.baseAddress!, Int32($0.count)) }
            guard hull.count >= 3 else { continue }
            made += 1
            let radius = random.float(0 ... 0.5)
            let position = random.vec2(-10 ... 10)
            let rotation = random.rot()
            #expect(same(b2MakePolygon(hull, radius), C.b2MakePolygon(hull, radius)))
            #expect(same(b2MakeOffsetPolygon(hull, position, rotation), C.b2MakeOffsetPolygon(hull, position, rotation)))
            #expect(same(b2MakeOffsetRoundedPolygon(hull, position, rotation, radius), C.b2MakeOffsetRoundedPolygon(hull, position, rotation, radius)))
            let polygon = b2MakePolygon(hull, radius)
            let xf = random.transform(-10 ... 10)
            #expect(same(b2TransformPolygon(xf, polygon), C.b2TransformPolygon(xf, polygon)))
        }
        #expect(made > 10_000)

        for _ in 0 ..< 5_000 {
            let hx = random.float(0.01 ... 5), hy = random.float(0.01 ... 5), radius = random.float(0 ... 1)
            let center = random.vec2(-10 ... 10), rotation = random.rot()
            #expect(same(b2MakeBox(hx, hy), C.b2MakeBox(hx, hy)))
            #expect(same(b2MakeRoundedBox(hx, hy, radius), C.b2MakeRoundedBox(hx, hy, radius)))
            #expect(same(b2MakeOffsetBox(hx, hy, center, rotation), C.b2MakeOffsetBox(hx, hy, center, rotation)))
            #expect(same(b2MakeOffsetRoundedBox(hx, hy, center, rotation, radius), C.b2MakeOffsetRoundedBox(hx, hy, center, rotation, radius)))
        }
    }

    @Test func massIsBox2Ds() {
        var random = Random(seed: 22)
        for _ in 0 ..< 20_000 {
            let density = random.float(0.1 ... 10)
            let circle = random.circle()
            let capsule = random.capsule()
            #expect(same(b2ComputeCircleMass(circle, density), C.b2ComputeCircleMass(circle, density)))
            #expect(same(b2ComputeCapsuleMass(capsule, density), C.b2ComputeCapsuleMass(capsule, density)))
            if let polygon = random.polygon(scale: 3) {
                #expect(same(b2ComputePolygonMass(polygon, density), C.b2ComputePolygonMass(polygon, density)))
            }
        }
    }

    @Test func boundsAreBox2Ds() {
        var random = Random(seed: 23)
        for _ in 0 ..< 20_000 {
            // Far from the origin too, where rounding from double matters.
            let xf = random.transform(random.int(0 ... 1) == 0 ? -10 ... 10 : -1.0e5 ... 1.0e5)
            let circle = random.circle(), capsule = random.capsule(), segment = random.segment()
            #expect(same(b2ComputeCircleBounds(circle, xf), C.b2ComputeCircleBounds(circle, xf)))
            #expect(same(b2ComputeCapsuleBounds(capsule, xf), C.b2ComputeCapsuleBounds(capsule, xf)))
            #expect(same(b2ComputeSegmentBounds(segment, xf), C.b2ComputeSegmentBounds(segment, xf)))
            if let polygon = random.polygon() {
                #expect(same(b2ComputePolygonBounds(polygon, xf), C.b2ComputePolygonBounds(polygon, xf)))
            }
        }
    }

    @Test func pointTestsAreBox2Ds() {
        var random = Random(seed: 24)
        var inside = 0
        for _ in 0 ..< 20_000 {
            let point = random.vec2(-1.5 ... 1.5)
            let circle = random.circle(), capsule = random.capsule()
            #expect(b2PointInCircle(circle, point) == C.b2PointInCircle(circle, point))
            #expect(b2PointInCapsule(capsule, point) == C.b2PointInCapsule(capsule, point))
            if let polygon = random.polygon() {
                let ours = b2PointInPolygon(polygon, point)
                #expect(ours == C.b2PointInPolygon(polygon, point))
                inside += ours ? 1 : 0
            }
        }
        #expect(inside > 1_000)
    }

    @Test func rayCastsAreBox2Ds() {
        var random = Random(seed: 25)
        var hits = 0
        for _ in 0 ..< 30_000 {
            var ray = random.ray()
            if random.int(0 ... 9) == 0 {
                ray.translation = b2Vec2_zero
            }
            #expect(b2IsValidRay(ray) == C.b2IsValidRay(ray))
            let circle = random.circle(), capsule = random.capsule(), segment = random.segment()
            let oneSided = random.int(0 ... 1) == 0
            let outputs = [
                (b2CastRayCircle(circle, ray), C.b2CastRayCircle(circle, ray)),
                (b2CastRayCapsule(capsule, ray), C.b2CastRayCapsule(capsule, ray)),
                (b2CastRaySegment(segment, ray, oneSided), C.b2CastRaySegment(segment, ray, oneSided)),
            ]
            for (ours, theirs) in outputs {
                #expect(same(ours, theirs))
                hits += ours.hit ? 1 : 0
            }
            if let polygon = random.polygon() {
                #expect(same(b2CastRayPolygon(polygon, ray), C.b2CastRayPolygon(polygon, ray)))
            }
        }
        #expect(hits > 5_000)
    }

    @Test func shapeCastsAreBox2Ds() {
        var random = Random(seed: 26)
        var hits = 0
        for _ in 0 ..< 10_000 {
            let input = b2ShapeCastInput(
                proxy: random.proxy(),
                translation: random.vec2(-4 ... 4),
                maxFraction: random.float(0.2 ... 1),
                canEncroach: random.int(0 ... 1) == 0
            )
            var inputAtOrigin = input
            for i in 0 ..< Int(input.proxy.count) {
                inputAtOrigin.proxy.points[i] = b2Add(input.proxy.points[i], random.vec2(-2 ... 2))
            }
            let circle = random.circle(), capsule = random.capsule(), segment = random.segment()
            let outputs = [
                (b2CastShapeCircle(circle, inputAtOrigin), C.b2CastShapeCircle(circle, inputAtOrigin)),
                (b2CastShapeCapsule(capsule, inputAtOrigin), C.b2CastShapeCapsule(capsule, inputAtOrigin)),
                (b2CastShapeSegment(segment, inputAtOrigin), C.b2CastShapeSegment(segment, inputAtOrigin)),
            ]
            for (ours, theirs) in outputs {
                #expect(same(ours, theirs))
                hits += ours.hit ? 1 : 0
            }
            if let polygon = random.polygon() {
                #expect(same(b2CastShapePolygon(polygon, inputAtOrigin), C.b2CastShapePolygon(polygon, inputAtOrigin)))
            }
        }
        #expect(hits > 2_000)
    }

    // MARK: Manifolds

    @Test func roundManifoldsAreBox2Ds() {
        var random = Random(seed: 27)
        var touching = 0
        for _ in 0 ..< 20_000 {
            let xf = random.near()
            let circleA = random.circle(), circleB = random.circle()
            let capsuleA = random.capsule(), capsuleB = random.capsule()
            let segment = random.segment()
            let pairs = [
                (b2CollideCircles(circleA, circleB, xf), C.b2CollideCircles(circleA, circleB, xf)),
                (b2CollideCapsuleAndCircle(capsuleA, circleB, xf), C.b2CollideCapsuleAndCircle(capsuleA, circleB, xf)),
                (b2CollideSegmentAndCircle(segment, circleB, xf), C.b2CollideSegmentAndCircle(segment, circleB, xf)),
                (b2CollideCapsules(capsuleA, capsuleB, xf), C.b2CollideCapsules(capsuleA, capsuleB, xf)),
                (b2CollideSegmentAndCapsule(segment, capsuleB, xf), C.b2CollideSegmentAndCapsule(segment, capsuleB, xf)),
            ]
            for (ours, theirs) in pairs {
                #expect(same(ours, theirs))
                touching += ours.pointCount > 0 ? 1 : 0
            }
        }
        #expect(touching > 20_000)
    }

    @Test func polygonManifoldsAreBox2Ds() {
        var random = Random(seed: 28)
        var points = [0, 0, 0]
        for index in 0 ..< 30_000 {
            guard let polygonA = random.polygon(), let polygonB = random.polygon() else { continue }
            // Some resting exactly face to face, rotated by right angles.
            var xf = random.near()
            if index % 5 == 0 {
                xf.q = [b2Rot(c: 1, s: 0), b2Rot(c: 0, s: 1), b2Rot(c: -1, s: 0), b2Rot(c: 0, s: -1)][random.int(0 ... 3)]
            }
            let circle = random.circle(), capsule = random.capsule(), segment = random.segment()
            let pairs = [
                (b2CollidePolygonAndCircle(polygonA, circle, xf), C.b2CollidePolygonAndCircle(polygonA, circle, xf)),
                (b2CollidePolygonAndCapsule(polygonA, capsule, xf), C.b2CollidePolygonAndCapsule(polygonA, capsule, xf)),
                (b2CollidePolygons(polygonA, polygonB, xf), C.b2CollidePolygons(polygonA, polygonB, xf)),
                (b2CollideSegmentAndPolygon(segment, polygonB, xf), C.b2CollideSegmentAndPolygon(segment, polygonB, xf)),
            ]
            for (ours, theirs) in pairs {
                #expect(same(ours, theirs))
                points[Int(ours.pointCount)] += 1
            }
        }
        #expect(points[1] > 1_000 && points[2] > 1_000)

        // Boxes stacked face to face, as a pyramid's are.
        let box = b2MakeBox(0.5, 0.5)
        for dx in stride(from: Float(-1.2), through: 1.2, by: 0.05) {
            for dy in [Float(0.98), 0.99, 1, 1.005, 1.01, 1.02] {
                let xf = b2Transform(p: b2Vec2(x: dx, y: dy), q: b2Rot(c: 1, s: 0))
                #expect(same(b2CollidePolygons(box, box, xf), C.b2CollidePolygons(box, box, xf)), "boxes at (\(dx), \(dy))")
            }
        }
    }

    @Test func chainManifoldsAreBox2Ds() {
        var random = Random(seed: 29)
        var touching = 0
        for _ in 0 ..< 30_000 {
            let chain = random.chainSegment()
            let xf = random.near()
            let circle = random.circle(), capsule = random.capsule()
            #expect(same(b2CollideChainSegmentAndCircle(chain, circle, xf), C.b2CollideChainSegmentAndCircle(chain, circle, xf)))

            // The cache is carried between calls, as a contact carries it.
            var ourCache = b2SimplexCache(), theirCache = b2SimplexCache()
            for step in 0 ..< 3 {
                var moved = xf
                moved.p = b2MulAdd(xf.p, Float(step) * 0.02, b2Vec2(x: 1, y: -1))
                let ours = b2CollideChainSegmentAndCapsule(chain, capsule, moved, &ourCache)
                let theirs = C.b2CollideChainSegmentAndCapsule(chain, capsule, moved, &theirCache)
                #expect(same(ours, theirs) && same(ourCache, theirCache))
                touching += ours.pointCount > 0 ? 1 : 0
            }
            if let polygon = random.polygon() {
                var ourCache = b2SimplexCache(), theirCache = b2SimplexCache()
                for step in 0 ..< 3 {
                    var moved = xf
                    moved.p = b2MulAdd(xf.p, Float(step) * 0.02, b2Vec2(x: -1, y: -1))
                    let ours = b2CollideChainSegmentAndPolygon(chain, polygon, moved, &ourCache)
                    let theirs = C.b2CollideChainSegmentAndPolygon(chain, polygon, moved, &theirCache)
                    #expect(same(ours, theirs) && same(ourCache, theirCache))
                    touching += ours.pointCount > 0 ? 1 : 0
                }
            }
        }
        #expect(touching > 5_000)
    }
}
