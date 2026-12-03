//
//  Oracle+Distance.swift
//  Physics2DTests
//
//  Box2D's distance.c functions, from its C library.
//

import CBox2D
import Physics2D

extension C {

    static func b2GetSweepTransform(_ sweep: Physics2D.b2Sweep, _ time: Float) -> Physics2D.b2Transform {
        reinterpret(withPointer(sweep, CBox2D.b2Sweep.self) { CBox2D.b2GetSweepTransform($0, time) })
    }

    static func b2ComputeSegmentDistance(_ p1: Physics2D.b2Vec2, _ q1: Physics2D.b2Vec2, _ p2: Physics2D.b2Vec2, _ q2: Physics2D.b2Vec2) -> Physics2D.b2SegmentDistanceResult {
        reinterpret(CBox2D.b2ComputeSegmentDistance(reinterpret(p1), reinterpret(q1), reinterpret(p2), reinterpret(q2)))
    }

    static func b2MakeProxy(_ points: UnsafePointer<Physics2D.b2Vec2>, _ count: Int32, _ radius: Float) -> Physics2D.b2ShapeProxy {
        points.withMemoryRebound(to: CBox2D.b2Vec2.self, capacity: max(Int(count), 1)) {
            reinterpret(CBox2D.b2MakeProxy($0, count, radius))
        }
    }

    static func b2MakeOffsetProxy(_ points: UnsafePointer<Physics2D.b2Vec2>, _ count: Int32, _ radius: Float, _ position: Physics2D.b2Vec2, _ rotation: Physics2D.b2Rot) -> Physics2D.b2ShapeProxy {
        points.withMemoryRebound(to: CBox2D.b2Vec2.self, capacity: max(Int(count), 1)) {
            reinterpret(CBox2D.b2MakeOffsetProxy($0, count, radius, reinterpret(position), reinterpret(rotation)))
        }
    }

    static func b2ComputeShapeDistance(
        _ input: Physics2D.b2DistanceInput,
        _ cache: inout Physics2D.b2SimplexCache,
        _ simplexes: UnsafeMutablePointer<Physics2D.b2Simplex>?,
        _ simplexCapacity: Int32
    ) -> Physics2D.b2DistanceOutput {
        var cCache: CBox2D.b2SimplexCache = reinterpret(cache)
        let output: CBox2D.b2DistanceOutput = withPointer(input, CBox2D.b2DistanceInput.self) { cInput in
            if let simplexes {
                return simplexes.withMemoryRebound(to: CBox2D.b2Simplex.self, capacity: max(Int(simplexCapacity), 1)) {
                    CBox2D.b2ComputeShapeDistance(cInput, &cCache, $0, simplexCapacity)
                }
            }
            return CBox2D.b2ComputeShapeDistance(cInput, &cCache, nil, simplexCapacity)
        }
        cache = reinterpret(cCache)
        return reinterpret(output)
    }

    static func b2CastShape(_ input: Physics2D.b2ShapeCastPairInput) -> Physics2D.b2CastOutput {
        reinterpret(withPointer(input, CBox2D.b2ShapeCastPairInput.self) { CBox2D.b2CastShape($0) })
    }

    static func b2ComputeTimeOfImpact(_ input: Physics2D.b2TOIInput) -> Physics2D.b2TOIOutput {
        reinterpret(withPointer(input, CBox2D.b2TOIInput.self) { CBox2D.b2ComputeTimeOfImpact($0) })
    }
}
