//
//  DistanceTests.swift
//  Physics2DTests
//

import Testing
import Physics2D

/// Box2D's distance.c against its C library, bit for bit.
@Suite struct DistanceTests {

    // MARK: Generators

    /// A point cloud of 1...8 points around `center`, with a radius that's zero half the time.
    static func proxy(_ random: inout Random, count: Int? = nil, extent: Float = 1, center: b2Vec2 = b2Vec2()) -> b2ShapeProxy {
        let n = count ?? random.int(1 ... 8)
        var proxy = b2ShapeProxy()
        for i in 0 ..< n {
            proxy.points[i] = b2Add(center, random.vec2(-extent ... extent))
        }
        proxy.count = Int32(n)
        proxy.radius = random.int(0 ... 1) == 0 ? 0 : random.float(0 ... 0.5)
        return proxy
    }

    static func box(_ hx: Float, _ hy: Float, radius: Float = 0, center: b2Vec2 = b2Vec2()) -> b2ShapeProxy {
        var proxy = b2ShapeProxy()
        proxy.points[0] = b2Add(center, b2Vec2(x: -hx, y: -hy))
        proxy.points[1] = b2Add(center, b2Vec2(x: hx, y: -hy))
        proxy.points[2] = b2Add(center, b2Vec2(x: hx, y: hy))
        proxy.points[3] = b2Add(center, b2Vec2(x: -hx, y: hy))
        proxy.count = 4
        proxy.radius = radius
        return proxy
    }

    static func point(_ p: b2Vec2, radius: Float = 0) -> b2ShapeProxy {
        var proxy = b2ShapeProxy()
        proxy.points[0] = p
        proxy.count = 1
        proxy.radius = radius
        return proxy
    }

    static func segment(_ p1: b2Vec2, _ p2: b2Vec2, radius: Float = 0) -> b2ShapeProxy {
        var proxy = b2ShapeProxy()
        proxy.points[0] = p1
        proxy.points[1] = p2
        proxy.count = 2
        proxy.radius = radius
        return proxy
    }

    static func sweep(_ random: inout Random, _ range: ClosedRange<Float>) -> b2Sweep {
        let c1 = random.vec2(range)
        let c2 = random.int(0 ... 4) == 0 ? c1 : random.vec2(range)
        let q1 = random.rot()
        let q2 = random.int(0 ... 4) == 0 ? q1 : b2MakeRot(b2Rot_GetAngle(q1) + random.float(-1 ... 1))
        return b2Sweep(localCenter: random.vec2(-0.5 ... 0.5), c1: c1, c2: c2, q1: q1, q2: q2)
    }

    // MARK: Comparison

    static func describe(_ v: b2Vec2) -> String {
        "(\(v.x), \(v.y))"
    }

    static func describe(_ c: b2SimplexCache) -> String {
        "count \(c.count) A [\(c.indexA[0]), \(c.indexA[1]), \(c.indexA[2])] B [\(c.indexB[0]), \(c.indexB[1]), \(c.indexB[2])]"
    }

    static func describe(_ o: b2DistanceOutput) -> String {
        "pointA \(describe(o.pointA)) pointB \(describe(o.pointB)) normal \(describe(o.normal)) distance \(o.distance) iterations \(o.iterations) simplexCount \(o.simplexCount)"
    }

    static func describe(_ o: b2CastOutput) -> String {
        "normal \(describe(o.normal)) point \(describe(o.point)) fraction \(o.fraction) iterations \(o.iterations) hit \(o.hit)"
    }

    static func describe(_ o: b2TOIOutput) -> String {
        "state \(o.state.rawValue) point \(describe(o.point)) normal \(describe(o.normal)) fraction \(o.fraction)"
    }

    static func same(_ a: b2CastOutput, _ b: b2CastOutput) -> Bool {
        Physics2DTests.same(a.normal, b.normal) && Physics2DTests.same(a.point, b.point) && Physics2DTests.same(a.fraction, b.fraction)
            && a.iterations == b.iterations && a.hit == b.hit
    }

    /// The vertices of a simplex in use, as C leaves the rest uninitialized.
    static func sameSimplex(_ a: b2Simplex, _ b: b2Simplex) -> Bool {
        guard a.count == b.count else { return false }
        let va = [a.v1, a.v2, a.v3]
        let vb = [b.v1, b.v2, b.v3]
        for i in 0 ..< min(Int(a.count), 3) where bytes(va[i]) != bytes(vb[i]) {
            return false
        }
        return true
    }

    /// Records mismatches, keeping the first few descriptions.
    struct Tally {
        var cases = 0
        var wrong = 0
        var first: [String] = []

        mutating func check(_ ok: Bool, _ message: @autoclosure () -> String) {
            cases += 1
            if !ok {
                wrong += 1
                if first.count < 5 {
                    first.append(message())
                }
            }
        }

        func expectAllMatched(_ name: String) {
            #expect(wrong == 0, "\(name): \(wrong) of \(cases) differ from C. \(first.joined(separator: " | "))")
            print("\(name): \(cases) cases, \(wrong) differ from C")
        }
    }

    // MARK: Sweep

    @Test func sweepTransformIsBox2Ds() {
        var random = Random(seed: 101)
        var tally = Tally()
        for index in 0 ..< 30_000 {
            let sweep = Self.sweep(&random, -10 ... 10)
            let times: [Float] = [0, 1, 0.5, random.float(0 ... 1), random.float(-1 ... 2)]
            let time = times[index % times.count]
            let ours = b2GetSweepTransform(sweep, time)
            let theirs = C.b2GetSweepTransform(sweep, time)
            tally.check(bytes(ours) == bytes(theirs), "case \(index) time \(time): p \(Self.describe(ours.p)) vs \(Self.describe(theirs.p)), q (\(ours.q.c), \(ours.q.s)) vs (\(theirs.q.c), \(theirs.q.s))")
        }
        // Edge cases: a zero sweep, and opposite rotations that cancel at the midpoint.
        let edges = [
            b2Sweep(),
            b2Sweep(localCenter: b2Vec2(x: 1, y: 0), c1: b2Vec2(), c2: b2Vec2(), q1: b2Rot(c: 1, s: 0), q2: b2Rot(c: -1, s: 0)),
            b2Sweep(localCenter: b2Vec2(x: 0, y: 1), c1: b2Vec2(x: 1, y: 2), c2: b2Vec2(x: 3, y: 4), q1: b2Rot(c: 0, s: 1), q2: b2Rot(c: 0, s: -1)),
        ]
        for (index, sweep) in edges.enumerated() {
            for time: Float in [0, 0.25, 0.5, 1] {
                let ours = b2GetSweepTransform(sweep, time)
                let theirs = C.b2GetSweepTransform(sweep, time)
                tally.check(bytes(ours) == bytes(theirs), "edge \(index) time \(time)")
            }
        }
        tally.expectAllMatched("b2GetSweepTransform")
    }

    // MARK: Segment distance

    @Test func segmentDistanceIsBox2Ds() {
        var random = Random(seed: 102)
        var tally = Tally()
        func compare(_ p1: b2Vec2, _ q1: b2Vec2, _ p2: b2Vec2, _ q2: b2Vec2, _ label: String) {
            let ours = b2ComputeSegmentDistance(p1, q1, p2, q2)
            let theirs = C.b2ComputeSegmentDistance(p1, q1, p2, q2)
            tally.check(
                bytes(ours) == bytes(theirs),
                "\(label): closest1 \(Self.describe(ours.closest1)) vs \(Self.describe(theirs.closest1)), closest2 \(Self.describe(ours.closest2)) vs \(Self.describe(theirs.closest2)), fractions \(ours.fraction1), \(ours.fraction2) vs \(theirs.fraction1), \(theirs.fraction2), distanceSquared \(ours.distanceSquared) vs \(theirs.distanceSquared)"
            )
        }
        for index in 0 ..< 50_000 {
            switch index % 5 {
            case 0, 1:
                // General segments.
                compare(random.vec2(-5 ... 5), random.vec2(-5 ... 5), random.vec2(-5 ... 5), random.vec2(-5 ... 5), "case \(index)")
            case 2:
                // Parallel segments: the same direction, scaled and shifted, on a grid so it's exact.
                let d = b2Vec2(x: Float(random.int(-4 ... 4)), y: Float(random.int(-4 ... 4)))
                let p1 = b2Vec2(x: Float(random.int(-8 ... 8)), y: Float(random.int(-8 ... 8)))
                let p2 = b2Vec2(x: Float(random.int(-8 ... 8)), y: Float(random.int(-8 ... 8)))
                let s = Float(random.int(-3 ... 3))
                compare(p1, b2Add(p1, d), p2, b2Add(p2, b2MulSV(s, d)), "parallel \(index)")
            case 3:
                // Degenerate: one or both segments a point.
                let p1 = random.vec2(-5 ... 5)
                let p2 = random.vec2(-5 ... 5)
                let tiny = random.float(0 ... 1.0e-7)
                switch random.int(0 ... 3) {
                case 0: compare(p1, p1, p2, random.vec2(-5 ... 5), "point-segment \(index)")
                case 1: compare(p1, random.vec2(-5 ... 5), p2, p2, "segment-point \(index)")
                case 2: compare(p1, p1, p2, p2, "point-point \(index)")
                default: compare(p1, b2Add(p1, b2Vec2(x: tiny, y: 0)), p2, b2Add(p2, b2Vec2(x: 0, y: tiny)), "tiny \(index)")
                }
            default:
                // Crossing and touching segments, near each other.
                let c = random.vec2(-2 ... 2)
                let a = random.vec2(-1 ... 1)
                let b = random.vec2(-1 ... 1)
                compare(b2Sub(c, a), b2Add(c, a), random.int(0 ... 1) == 0 ? c : b2Sub(c, b), b2Add(c, b), "crossing \(index)")
            }
        }
        let o = b2Vec2()
        let x = b2Vec2(x: 1, y: 0)
        let y = b2Vec2(x: 0, y: 1)
        compare(o, x, o, x, "identical")
        compare(o, x, x, o, "reversed")
        compare(o, x, b2Vec2(x: 2, y: 0), b2Vec2(x: 3, y: 0), "collinear apart")
        compare(o, x, b2Vec2(x: 0.5, y: 0), b2Vec2(x: 3, y: 0), "collinear overlapping")
        compare(o, x, y, b2Vec2(x: 1, y: 1), "parallel above")
        compare(o, x, b2Vec2(x: 1, y: 0), b2Vec2(x: 1, y: 1), "touching end")
        compare(o, o, o, o, "all zero")
        compare(o, x, b2Vec2(x: -1, y: 1), b2Vec2(x: -2, y: 2), "f2 below zero")
        compare(o, x, b2Vec2(x: 3, y: 1), b2Vec2(x: 2, y: 2), "f2 above one")
        tally.expectAllMatched("b2ComputeSegmentDistance")
    }

    // MARK: Proxies

    @Test func makeProxyIsBox2Ds() {
        var random = Random(seed: 103)
        var tally = Tally()
        for index in 0 ..< 20_000 {
            let count = random.int(1 ... 10)
            let points = (0 ..< 10).map { _ in random.vec2(-10 ... 10) }
            let radius = random.float(0 ... 1)
            let position = random.vec2(-10 ... 10)
            let rotation = random.rot()
            let pairs = points.withUnsafeBufferPointer { buffer in
                [
                    (b2MakeProxy(buffer.baseAddress!, Int32(count), radius), C.b2MakeProxy(buffer.baseAddress!, Int32(count), radius)),
                    (
                        b2MakeOffsetProxy(buffer.baseAddress!, Int32(count), radius, position, rotation),
                        C.b2MakeOffsetProxy(buffer.baseAddress!, Int32(count), radius, position, rotation)
                    ),
                ]
            }
            for (which, (ours, theirs)) in pairs.enumerated() {
                // C leaves the points past count uninitialized.
                var ok = ours.count == theirs.count && Physics2DTests.same(ours.radius, theirs.radius)
                for i in 0 ..< min(Int(ours.count), 8) where !Physics2DTests.same(ours.points[i], theirs.points[i]) {
                    ok = false
                }
                tally.check(ok, "case \(index) \(which == 0 ? "b2MakeProxy" : "b2MakeOffsetProxy") count \(count): count \(ours.count) vs \(theirs.count)")
            }
        }
        tally.expectAllMatched("b2MakeProxy/b2MakeOffsetProxy")
    }

    // MARK: Shape distance

    /// Runs both, comparing the output, the cache after and the recorded simplexes.
    static func compareDistance(_ input: b2DistanceInput, _ cache: inout b2SimplexCache, capacity: Int, _ tally: inout Tally, _ label: @autoclosure () -> String) {
        var ourCache = cache
        var theirCache = cache
        var ourSimplexes = [b2Simplex](repeating: b2Simplex(), count: max(capacity, 1))
        var theirSimplexes = ourSimplexes
        let ours: b2DistanceOutput
        let theirs: b2DistanceOutput
        if capacity < 0 {
            ours = b2ComputeShapeDistance(input, &ourCache, nil, 0)
            theirs = C.b2ComputeShapeDistance(input, &theirCache, nil, 0)
        } else {
            ours = ourSimplexes.withUnsafeMutableBufferPointer { b2ComputeShapeDistance(input, &ourCache, $0.baseAddress, Int32(capacity)) }
            theirs = theirSimplexes.withUnsafeMutableBufferPointer { C.b2ComputeShapeDistance(input, &theirCache, $0.baseAddress, Int32(capacity)) }
        }
        var ok = bytes(ours) == bytes(theirs) && bytes(ourCache) == bytes(theirCache)
        if capacity > 0 {
            for i in 0 ..< Int(theirs.simplexCount) where !sameSimplex(ourSimplexes[i], theirSimplexes[i]) {
                ok = false
            }
        }
        tally.check(ok, "\(label()): ours \(describe(ours)) cache \(describe(ourCache)); C's \(describe(theirs)) cache \(describe(theirCache))")
        cache = theirCache
    }

    @Test func shapeDistanceIsBox2Ds() {
        var random = Random(seed: 104)
        var tally = Tally()
        var overlaps = 0
        var carried = b2SimplexCache()
        for index in 0 ..< 6_000 {
            let proxyA = Self.proxy(&random, extent: random.float(0.05 ... 2))
            let proxyB = Self.proxy(&random, extent: random.float(0.05 ... 2))
            var transform = random.transform(-3 ... 3)
            let useRadii = random.int(0 ... 1) == 0
            // Start from an empty cache, or from the last case's cache when its indexes are valid here.
            var cache = b2SimplexCache()
            if index % 3 == 0 {
                var valid = true
                for i in 0 ..< Int(carried.count) where Int32(carried.indexA[i]) >= proxyA.count || Int32(carried.indexB[i]) >= proxyB.count {
                    valid = false
                }
                if valid {
                    cache = carried
                }
            }
            // A few calls with a nearby transform, carrying the cache.
            for step in 0 ..< 4 {
                let input = b2DistanceInput(proxyA: proxyA, proxyB: proxyB, transform: transform, useRadii: useRadii)
                let capacity = [-1, 0, 1, 4][(index + step) % 4]
                Self.compareDistance(input, &cache, capacity: capacity, &tally, "case \(index) step \(step)")
                if cache.count == 3 {
                    overlaps += 1
                }
                transform.p = b2Add(transform.p, random.vec2(-0.1 ... 0.1))
                transform.q = b2MakeRot(b2Rot_GetAngle(transform.q) + random.float(-0.1 ... 0.1))
            }
            carried = cache
        }

        // Edge cases.
        var cache = b2SimplexCache()
        let identity = b2Transform_identity
        let edges: [(String, b2ShapeProxy, b2ShapeProxy, b2Transform)] = [
            ("same box", Self.box(1, 1), Self.box(1, 1), identity),
            ("touching boxes", Self.box(1, 1), Self.box(1, 1), b2Transform(p: b2Vec2(x: 2, y: 0), q: b2Rot(c: 1, s: 0))),
            ("touching corners", Self.box(1, 1), Self.box(1, 1), b2Transform(p: b2Vec2(x: 2, y: 2), q: b2Rot(c: 1, s: 0))),
            ("parallel edges apart", Self.box(1, 1), Self.box(1, 1), b2Transform(p: b2Vec2(x: 3, y: 0.5), q: b2Rot(c: 1, s: 0))),
            ("overlapping boxes", Self.box(1, 1), Self.box(0.5, 2), b2Transform(p: b2Vec2(x: 1, y: 0), q: b2MakeRot(0.3))),
            ("coincident points", Self.point(b2Vec2()), Self.point(b2Vec2()), identity),
            ("points apart", Self.point(b2Vec2(x: 1, y: 1), radius: 0.5), Self.point(b2Vec2(x: -1, y: 0), radius: 0.25), identity),
            ("point on segment", Self.segment(b2Vec2(x: -1, y: 0), b2Vec2(x: 1, y: 0)), Self.point(b2Vec2()), identity),
            ("crossing segments", Self.segment(b2Vec2(x: -1, y: 0), b2Vec2(x: 1, y: 0)), Self.segment(b2Vec2(x: 0, y: -1), b2Vec2(x: 0, y: 1)), identity),
            ("parallel segments", Self.segment(b2Vec2(x: -1, y: 0), b2Vec2(x: 1, y: 0)), Self.segment(b2Vec2(x: -1, y: 1), b2Vec2(x: 1, y: 1)), identity),
            ("collinear segments", Self.segment(b2Vec2(x: -1, y: 0), b2Vec2(x: 1, y: 0)), Self.segment(b2Vec2(x: 2, y: 0), b2Vec2(x: 3, y: 0)), identity),
            ("degenerate segment", Self.segment(b2Vec2(x: 1, y: 1), b2Vec2(x: 1, y: 1)), Self.box(0.5, 0.5), identity),
            ("rounded touching", Self.box(1, 1, radius: 0.5), Self.box(1, 1, radius: 0.5), b2Transform(p: b2Vec2(x: 3, y: 0), q: b2Rot(c: 1, s: 0))),
            ("far apart", Self.box(1, 1), Self.box(1, 1), b2Transform(p: b2Vec2(x: 1000, y: -500), q: b2MakeRot(1))),
            ("tiny shapes", Self.box(1.0e-6, 1.0e-6), Self.box(1.0e-6, 1.0e-6), b2Transform(p: b2Vec2(x: 1.0e-5, y: 0), q: b2Rot(c: 1, s: 0))),
        ]
        for (name, proxyA, proxyB, transform) in edges {
            for useRadii in [false, true] {
                for warm in [false, true] {
                    if !warm {
                        cache = b2SimplexCache()
                    }
                    let input = b2DistanceInput(proxyA: proxyA, proxyB: proxyB, transform: transform, useRadii: useRadii)
                    Self.compareDistance(input, &cache, capacity: 4, &tally, "\(name) useRadii \(useRadii) warm \(warm)")
                }
            }
        }
        print("b2ComputeShapeDistance: \(overlaps) calls ended with a triangle (overlap)")
        tally.expectAllMatched("b2ComputeShapeDistance")
    }

    // MARK: Shape cast

    @Test func castShapeIsBox2Ds() {
        var random = Random(seed: 105)
        var tally = Tally()
        var hits = 0
        var initial = 0
        func compare(_ input: b2ShapeCastPairInput, _ label: @autoclosure () -> String) {
            let ours = b2CastShape(input)
            let theirs = C.b2CastShape(input)
            let ok = bytes(ours) == bytes(theirs) || Self.same(ours, theirs)
            tally.check(ok, "\(label()): ours \(Self.describe(ours)); C's \(Self.describe(theirs))")
            if theirs.hit {
                hits += 1
                if theirs.fraction == 0 {
                    initial += 1
                }
            }
        }
        for index in 0 ..< 15_000 {
            let proxyA = Self.proxy(&random, extent: random.float(0.05 ... 1.5))
            let proxyB = Self.proxy(&random, extent: random.float(0.05 ... 1.5))
            let transform = random.transform(-4 ... 4)
            // Aim B roughly at A most of the time.
            let toward = b2Neg(transform.p)
            let translation: b2Vec2
            switch index % 4 {
            case 0: translation = random.vec2(-8 ... 8)
            case 1: translation = b2Vec2()
            default: translation = b2Add(b2MulSV(random.float(0.5 ... 2), toward), random.vec2(-1 ... 1))
            }
            let input = b2ShapeCastPairInput(
                proxyA: proxyA,
                proxyB: proxyB,
                transform: transform,
                translationB: translation,
                maxFraction: random.int(0 ... 2) == 0 ? random.float(0 ... 1) : 1,
                canEncroach: random.int(0 ... 1) == 0
            )
            compare(input, "case \(index)")
        }
        // Edge cases: touching and overlapping, with and without encroaching, and zero translation.
        let x = b2Rot(c: 1, s: 0)
        for canEncroach in [false, true] {
            for translation in [b2Vec2(), b2Vec2(x: -4, y: 0), b2Vec2(x: 4, y: 0), b2Vec2(x: 0, y: -4)] {
                let cases: [(String, b2ShapeProxy, b2ShapeProxy, b2Transform)] = [
                    ("touching boxes", Self.box(1, 1), Self.box(1, 1), b2Transform(p: b2Vec2(x: 2, y: 0), q: x)),
                    ("touching rounded", Self.box(1, 1, radius: 0.1), Self.box(1, 1, radius: 0.1), b2Transform(p: b2Vec2(x: 2.2, y: 0), q: x)),
                    ("near rounded", Self.box(1, 1, radius: 0.1), Self.box(1, 1, radius: 0.1), b2Transform(p: b2Vec2(x: 2.215, y: 0), q: x)),
                    ("overlapping", Self.box(1, 1), Self.box(1, 1), b2Transform(p: b2Vec2(x: 1, y: 0.5), q: x)),
                    ("circles apart", Self.point(b2Vec2(), radius: 0.5), Self.point(b2Vec2(), radius: 0.5), b2Transform(p: b2Vec2(x: 3, y: 0), q: x)),
                    ("circles touching", Self.point(b2Vec2(), radius: 0.5), Self.point(b2Vec2(), radius: 0.5), b2Transform(p: b2Vec2(x: 1.01, y: 0), q: x)),
                    ("segment and box", Self.segment(b2Vec2(x: -2, y: 0), b2Vec2(x: 2, y: 0)), Self.box(0.5, 0.5), b2Transform(p: b2Vec2(x: 0, y: 3), q: b2MakeRot(0.7))),
                    ("parallel edges", Self.box(1, 1), Self.box(1, 1), b2Transform(p: b2Vec2(x: 3, y: 0.5), q: x)),
                ]
                for (name, proxyA, proxyB, transform) in cases {
                    let input = b2ShapeCastPairInput(proxyA: proxyA, proxyB: proxyB, transform: transform, translationB: translation, maxFraction: 1, canEncroach: canEncroach)
                    compare(input, "\(name) translation \(Self.describe(translation)) canEncroach \(canEncroach)")
                }
            }
        }
        print("b2CastShape: \(hits) hits, \(initial) at fraction zero")
        tally.expectAllMatched("b2CastShape")
    }

    // MARK: Time of impact

    @Test func timeOfImpactIsBox2Ds() {
        var random = Random(seed: 106)
        var tally = Tally()
        var states = [UInt32: Int]()
        func compare(_ input: b2TOIInput, _ label: @autoclosure () -> String) {
            let ours = b2ComputeTimeOfImpact(input)
            let theirs = C.b2ComputeTimeOfImpact(input)
            tally.check(bytes(ours) == bytes(theirs), "\(label()): ours \(Self.describe(ours)); C's \(Self.describe(theirs))")
            states[theirs.state.rawValue, default: 0] += 1
        }
        for index in 0 ..< 20_000 {
            var proxyA = Self.proxy(&random, extent: random.float(0.05 ... 1))
            var proxyB = Self.proxy(&random, extent: random.float(0.05 ... 1))
            var sweepA = Self.sweep(&random, -2 ... 2)
            var sweepB = Self.sweep(&random, -2 ... 2)
            if index % 3 == 0 {
                // Fast and crossing: swap the ends so they pass each other.
                sweepB.c2 = sweepA.c1
                sweepA.c2 = sweepB.c1
            }
            if index % 7 == 0 {
                // A thin, spinning shape.
                sweepA.q2 = b2MakeRot(b2Rot_GetAngle(sweepA.q1) + 3)
            }
            if index % 5 == 0 {
                // Long, thin, spinning sticks, which make the root finder work.
                proxyA = Self.segment(random.vec2(-4 ... 4), random.vec2(-4 ... 4), radius: random.int(0 ... 1) == 0 ? 0 : 0.01)
                proxyB = Self.segment(random.vec2(-4 ... 4), random.vec2(-4 ... 4), radius: random.int(0 ... 1) == 0 ? 0 : 0.01)
                sweepA.q2 = b2MakeRot(b2Rot_GetAngle(sweepA.q1) + random.float(-3.1 ... 3.1))
                sweepB.q2 = b2MakeRot(b2Rot_GetAngle(sweepB.q1) + random.float(-3.1 ... 3.1))
            }
            let input = b2TOIInput(
                proxyA: proxyA,
                proxyB: proxyB,
                sweepA: sweepA,
                sweepB: sweepB,
                maxFraction: random.int(0 ... 2) == 0 ? random.float(0.1 ... 1) : 1
            )
            compare(input, "case \(index)")
        }
        // Edge cases: no motion, overlapping at the start, touching at the start, a bullet through a thin wall.
        let still = b2Sweep(localCenter: b2Vec2(), c1: b2Vec2(), c2: b2Vec2(), q1: b2Rot(c: 1, s: 0), q2: b2Rot(c: 1, s: 0))
        func moving(_ from: b2Vec2, _ to: b2Vec2, _ angle: Float = 0) -> b2Sweep {
            b2Sweep(localCenter: b2Vec2(), c1: from, c2: to, q1: b2Rot(c: 1, s: 0), q2: b2MakeRot(angle))
        }
        let edges: [(String, b2ShapeProxy, b2ShapeProxy, b2Sweep, b2Sweep)] = [
            ("no motion apart", Self.box(1, 1), Self.box(1, 1), still, moving(b2Vec2(x: 3, y: 0), b2Vec2(x: 3, y: 0))),
            ("no motion overlapping", Self.box(1, 1), Self.box(1, 1), still, moving(b2Vec2(x: 1, y: 0), b2Vec2(x: 1, y: 0))),
            ("touching at start", Self.box(1, 1), Self.box(1, 1), still, moving(b2Vec2(x: 2.004, y: 0), b2Vec2(x: 0, y: 0))),
            ("bullet through wall", Self.box(0.05, 5), Self.point(b2Vec2(), radius: 0.1), still, moving(b2Vec2(x: -10, y: 0), b2Vec2(x: 10, y: 0))),
            ("box through wall", Self.box(0.05, 5), Self.box(0.25, 0.25), still, moving(b2Vec2(x: -10, y: 1), b2Vec2(x: 10, y: -1), 2)),
            ("miss", Self.box(1, 1), Self.box(1, 1), still, moving(b2Vec2(x: -10, y: 5), b2Vec2(x: 10, y: 5))),
            ("spinning stick", Self.segment(b2Vec2(x: -3, y: 0), b2Vec2(x: 3, y: 0)), Self.point(b2Vec2(), radius: 0.05), moving(b2Vec2(), b2Vec2(), 3), moving(b2Vec2(x: 0, y: 2), b2Vec2(x: 0, y: 2))),
        ]
        for (name, proxyA, proxyB, sweepA, sweepB) in edges {
            for maxFraction: Float in [1, 0.5] {
                compare(b2TOIInput(proxyA: proxyA, proxyB: proxyB, sweepA: sweepA, sweepB: sweepB, maxFraction: maxFraction), "\(name) maxFraction \(maxFraction)")
            }
        }
        print("b2ComputeTimeOfImpact states (C's): \(states.sorted { $0.key < $1.key })")
        tally.expectAllMatched("b2ComputeTimeOfImpact")
    }
}
