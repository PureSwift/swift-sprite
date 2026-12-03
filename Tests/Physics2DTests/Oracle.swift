//
//  Oracle.swift
//  Physics2DTests
//
//  Box2D's C library, the oracle the port is checked against. Only this
//  file imports it, so a test reads Physics2D's names and calls `C.` for
//  Box2D's own.
//

import CBox2D
import Physics2D

/// The same bits as another type of the same layout: a Physics2D type and
/// Box2D's C type of the same name. Checked by `LayoutTests`.
func reinterpret<A, B>(_ value: A, as _: B.Type = B.self) -> B {
    precondition(MemoryLayout<A>.stride == MemoryLayout<B>.stride, "\(A.self) and \(B.self) differ in size")
    precondition(MemoryLayout<A>.alignment == MemoryLayout<B>.alignment, "\(A.self) and \(B.self) differ in alignment")
    return withUnsafeTemporaryAllocation(byteCount: MemoryLayout<B>.stride, alignment: MemoryLayout<B>.alignment) { raw in
        raw.initializeMemory(as: UInt8.self, repeating: 0)
        withUnsafeBytes(of: value) { raw.copyMemory(from: $0) }
        return raw.load(as: B.self)
    }
}

/// Box2D's C functions over Physics2D's types.
enum C {

    /// Calls a C function with a Physics2D value as its C type.
    static func call<A, CA, CR, R>(_ a: A, _ ca: CA.Type, _ body: (CA) -> CR) -> R {
        reinterpret(body(reinterpret(a, as: CA.self)), as: R.self)
    }

    /// Calls a C function with a pointer to a Physics2D value as its C type.
    static func withPointer<A, CA, R>(_ a: A, _ ca: CA.Type, _ body: (UnsafePointer<CA>) -> R) -> R {
        var c: CA = reinterpret(a)
        return withUnsafePointer(to: &c, body)
    }

    // MARK: Layouts

    /// Physics2D's types and Box2D's, as (name, Swift size, Swift stride, C stride).
    static let layouts: [(String, Int, Int, Int, Int, Int)] = [
        row(Physics2D.b2Vec2.self, CBox2D.b2Vec2.self),
        row(Physics2D.b2Rot.self, CBox2D.b2Rot.self),
        row(Physics2D.b2CosSin.self, CBox2D.b2CosSin.self),
        row(Physics2D.b2Transform.self, CBox2D.b2Transform.self),
        row(Physics2D.b2Mat22.self, CBox2D.b2Mat22.self),
        row(Physics2D.b2AABB.self, CBox2D.b2AABB.self),
        row(Physics2D.b2Plane.self, CBox2D.b2Plane.self),
        row(Physics2D.b2RayCastInput.self, CBox2D.b2RayCastInput.self),
        row(Physics2D.b2ShapeProxy.self, CBox2D.b2ShapeProxy.self),
        row(Physics2D.b2ShapeCastInput.self, CBox2D.b2ShapeCastInput.self),
        row(Physics2D.b2CastOutput.self, CBox2D.b2CastOutput.self),
        row(Physics2D.b2MassData.self, CBox2D.b2MassData.self),
        row(Physics2D.b2Circle.self, CBox2D.b2Circle.self),
        row(Physics2D.b2Capsule.self, CBox2D.b2Capsule.self),
        row(Physics2D.b2Polygon.self, CBox2D.b2Polygon.self),
        row(Physics2D.b2Segment.self, CBox2D.b2Segment.self),
        row(Physics2D.b2ChainSegment.self, CBox2D.b2ChainSegment.self),
        row(Physics2D.b2Hull.self, CBox2D.b2Hull.self),
        row(Physics2D.b2SegmentDistanceResult.self, CBox2D.b2SegmentDistanceResult.self),
        row(Physics2D.b2SimplexCache.self, CBox2D.b2SimplexCache.self),
        row(Physics2D.b2DistanceInput.self, CBox2D.b2DistanceInput.self),
        row(Physics2D.b2DistanceOutput.self, CBox2D.b2DistanceOutput.self),
        row(Physics2D.b2SimplexVertex.self, CBox2D.b2SimplexVertex.self),
        row(Physics2D.b2Simplex.self, CBox2D.b2Simplex.self),
        row(Physics2D.b2ShapeCastPairInput.self, CBox2D.b2ShapeCastPairInput.self),
        row(Physics2D.b2Sweep.self, CBox2D.b2Sweep.self),
        row(Physics2D.b2TOIInput.self, CBox2D.b2TOIInput.self),
        row(Physics2D.b2TOIOutput.self, CBox2D.b2TOIOutput.self),
        row(Physics2D.b2ManifoldPoint.self, CBox2D.b2ManifoldPoint.self),
        row(Physics2D.b2Manifold.self, CBox2D.b2Manifold.self),
        row(Physics2D.b2LocalManifoldPoint.self, CBox2D.b2LocalManifoldPoint.self),
        row(Physics2D.b2LocalManifold.self, CBox2D.b2LocalManifold.self),
        row(Physics2D.b2TreeStats.self, CBox2D.b2TreeStats.self),
        row(Physics2D.b2BoxCastInput.self, CBox2D.b2BoxCastInput.self),
        row(Physics2D.b2PlaneResult.self, CBox2D.b2PlaneResult.self),
        row(Physics2D.b2CollisionPlane.self, CBox2D.b2CollisionPlane.self),
        row(Physics2D.b2PlaneSolverResult.self, CBox2D.b2PlaneSolverResult.self),
    ]

    /// Fields whose offsets could differ: after an array, a bool or a
    /// 16-bit integer.
    static let offsets: [(String, Int?, Int?)] = [
        ("b2Polygon.centroid", MemoryLayout<Physics2D.b2Polygon>.offset(of: \.centroid), MemoryLayout<CBox2D.b2Polygon>.offset(of: \.centroid)),
        ("b2Polygon.radius", MemoryLayout<Physics2D.b2Polygon>.offset(of: \.radius), MemoryLayout<CBox2D.b2Polygon>.offset(of: \.radius)),
        ("b2Polygon.count", MemoryLayout<Physics2D.b2Polygon>.offset(of: \.count), MemoryLayout<CBox2D.b2Polygon>.offset(of: \.count)),
        ("b2ShapeProxy.radius", MemoryLayout<Physics2D.b2ShapeProxy>.offset(of: \.radius), MemoryLayout<CBox2D.b2ShapeProxy>.offset(of: \.radius)),
        ("b2ShapeCastInput.canEncroach", MemoryLayout<Physics2D.b2ShapeCastInput>.offset(of: \.canEncroach), MemoryLayout<CBox2D.b2ShapeCastInput>.offset(of: \.canEncroach)),
        ("b2CastOutput.hit", MemoryLayout<Physics2D.b2CastOutput>.offset(of: \.hit), MemoryLayout<CBox2D.b2CastOutput>.offset(of: \.hit)),
        ("b2SimplexCache.indexB", MemoryLayout<Physics2D.b2SimplexCache>.offset(of: \.indexB), MemoryLayout<CBox2D.b2SimplexCache>.offset(of: \.indexB)),
        ("b2DistanceInput.transform", MemoryLayout<Physics2D.b2DistanceInput>.offset(of: \.transform), MemoryLayout<CBox2D.b2DistanceInput>.offset(of: \.transform)),
        ("b2DistanceInput.useRadii", MemoryLayout<Physics2D.b2DistanceInput>.offset(of: \.useRadii), MemoryLayout<CBox2D.b2DistanceInput>.offset(of: \.useRadii)),
        ("b2ShapeCastPairInput.canEncroach", MemoryLayout<Physics2D.b2ShapeCastPairInput>.offset(of: \.canEncroach), MemoryLayout<CBox2D.b2ShapeCastPairInput>.offset(of: \.canEncroach)),
        ("b2TOIInput.maxFraction", MemoryLayout<Physics2D.b2TOIInput>.offset(of: \.maxFraction), MemoryLayout<CBox2D.b2TOIInput>.offset(of: \.maxFraction)),
        ("b2TOIOutput.point", MemoryLayout<Physics2D.b2TOIOutput>.offset(of: \.point), MemoryLayout<CBox2D.b2TOIOutput>.offset(of: \.point)),
        ("b2ManifoldPoint.id", MemoryLayout<Physics2D.b2ManifoldPoint>.offset(of: \.id), MemoryLayout<CBox2D.b2ManifoldPoint>.offset(of: \.id)),
        ("b2ManifoldPoint.persisted", MemoryLayout<Physics2D.b2ManifoldPoint>.offset(of: \.persisted), MemoryLayout<CBox2D.b2ManifoldPoint>.offset(of: \.persisted)),
        ("b2Manifold.points", MemoryLayout<Physics2D.b2Manifold>.offset(of: \.points), MemoryLayout<CBox2D.b2Manifold>.offset(of: \.points)),
        ("b2Manifold.pointCount", MemoryLayout<Physics2D.b2Manifold>.offset(of: \.pointCount), MemoryLayout<CBox2D.b2Manifold>.offset(of: \.pointCount)),
        ("b2LocalManifold.pointCount", MemoryLayout<Physics2D.b2LocalManifold>.offset(of: \.pointCount), MemoryLayout<CBox2D.b2LocalManifold>.offset(of: \.pointCount)),
        ("b2CollisionPlane.clipVelocity", MemoryLayout<Physics2D.b2CollisionPlane>.offset(of: \.clipVelocity), MemoryLayout<CBox2D.b2CollisionPlane>.offset(of: \.clipVelocity)),
    ]

    private static func row<S, T>(_ s: S.Type, _ c: T.Type) -> (String, Int, Int, Int, Int, Int) {
        ("\(S.self)", MemoryLayout<S>.size, MemoryLayout<S>.stride, MemoryLayout<T>.stride, MemoryLayout<S>.alignment, MemoryLayout<T>.alignment)
    }

    // MARK: Math

    static func b2Atan2(_ y: Float, _ x: Float) -> Float {
        CBox2D.b2Atan2(y, x)
    }

    static func b2ComputeCosSin(_ radians: Float) -> Physics2D.b2CosSin {
        reinterpret(CBox2D.b2ComputeCosSin(radians))
    }

    static func b2ComputeRotationBetweenUnitVectors(_ v1: Physics2D.b2Vec2, _ v2: Physics2D.b2Vec2) -> Physics2D.b2Rot {
        reinterpret(CBox2D.b2ComputeRotationBetweenUnitVectors(reinterpret(v1), reinterpret(v2)))
    }

    static func b2IsValidAABB(_ a: Physics2D.b2AABB) -> Bool {
        CBox2D.b2IsValidAABB(reinterpret(a))
    }

    static func b2Hash(_ hash: UInt32, _ bytes: [UInt8]) -> UInt32 {
        CBox2D.b2Hash(hash, bytes, Int32(bytes.count))
    }
}
