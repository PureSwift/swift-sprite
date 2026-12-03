//
//  HullTests.swift
//  Physics2DTests
//

import Testing
import Physics2D

/// Hulls and the mover's plane solver against Box2D's C library.
@Suite struct HullTests {

    /// Random point clouds: some spread out, some within a few slops of
    /// each other, some on a line, so welding and collinear merging run.
    func clouds(seed: UInt64, count: Int) -> [[b2Vec2]] {
        var random = Random(seed: seed)
        var clouds: [[b2Vec2]] = []
        for index in 0 ..< count {
            let n = random.int(1 ... 9)
            let scale: Float = [10, 1, 0.05, 0.01][index % 4]
            var points = (0 ..< n).map { _ in random.vec2(-scale ... scale) }
            if index % 7 == 0, n > 2 {
                // on a line, with a little noise
                let d = random.vec2(-1 ... 1)
                points = (0 ..< n).map { i in b2MulAdd(b2Vec2(x: 0, y: random.float(-0.004 ... 0.004)), Float(i), d) }
            }
            if index % 5 == 0, n > 3 {
                // a duplicate within the weld tolerance
                points[n - 1] = b2Add(points[0], b2Vec2(x: 0.001, y: 0))
            }
            clouds.append(points)
        }
        return clouds
    }

    @Test func hullsAreBox2Ds() {
        var empty = 0
        var mismatches: [Int] = []
        for (index, points) in clouds(seed: 11, count: 50_000).enumerated() {
            let ours = points.withUnsafeBufferPointer { b2ComputeHull($0.baseAddress!, Int32(points.count)) }
            let theirs = C.b2ComputeHull(points)
            if ours.count == 0 {
                empty += 1
            }
            var same = ours.count == theirs.count
            for i in 0 ..< Int(min(ours.count, 8)) where !Physics2DTests.same(ours.points[i], theirs.points[i]) {
                same = false
            }
            if !same {
                mismatches.append(index)
            }
            if ours.count > 0 {
                #expect(b2ValidateHull(ours) == C.b2ValidateHull(theirs))
            }
        }
        #expect(mismatches.isEmpty, "\(mismatches.count) hulls differ, the first cloud \(mismatches.first ?? -1)")
        // Some clouds fail, as Box2D's do, and most don't.
        #expect(empty > 0 && empty < 40_000)
    }

    @Test func validationIsBox2Ds() {
        var random = Random(seed: 12)
        for _ in 0 ..< 20_000 {
            var hull = b2Hull()
            hull.count = Int32(random.int(0 ... 8))
            for i in 0 ..< 8 {
                hull.points[i] = random.vec2(-2 ... 2)
            }
            #expect(b2ValidateHull(hull) == C.b2ValidateHull(hull))
        }
    }

    @Test func solvingPlanesIsBox2Ds() {
        var random = Random(seed: 13)
        for _ in 0 ..< 20_000 {
            var planes = (0 ..< random.int(0 ... 6)).map { _ in
                b2CollisionPlane(
                    plane: b2Plane(normal: b2Normalize(random.vec2(-1 ... 1)), offset: random.float(-0.5 ... 0.5)),
                    pushLimit: random.int(0 ... 3) == 0 ? random.float(0 ... 0.2) : .greatestFiniteMagnitude,
                    push: random.float(0 ... 1),
                    clipVelocity: random.int(0 ... 1) == 0
                )
            }
            var theirPlanes = planes
            let target = random.vec2(-1 ... 1)
            let ours = planes.withUnsafeMutableBufferPointer { b2SolvePlanes(target, $0.baseAddress!, Int32($0.count)) }
            let theirs = C.b2SolvePlanes(target, &theirPlanes)
            #expect(same(ours.delta, theirs.delta) && ours.iterationCount == theirs.iterationCount)
            #expect(zip(planes, theirPlanes).allSatisfy { same($0.push, $1.push) })

            let velocity = random.vec2(-5 ... 5)
            let clipped = planes.withUnsafeBufferPointer { b2ClipVector(velocity, $0.baseAddress!, Int32($0.count)) }
            #expect(same(clipped, C.b2ClipVector(velocity, planes)))
        }
    }
}
