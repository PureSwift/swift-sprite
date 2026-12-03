//
//  Oracle+Geometry.swift
//  Physics2DTests
//

import CBox2D
import Physics2D

extension C {

    // MARK: Polygons

    static func b2MakePolygon(_ hull: Physics2D.b2Hull, _ radius: Float) -> Physics2D.b2Polygon {
        withPointer(hull, CBox2D.b2Hull.self) { reinterpret(CBox2D.b2MakePolygon($0, radius)) }
    }

    static func b2MakeOffsetRoundedPolygon(_ hull: Physics2D.b2Hull, _ position: Physics2D.b2Vec2, _ rotation: Physics2D.b2Rot, _ radius: Float) -> Physics2D.b2Polygon {
        withPointer(hull, CBox2D.b2Hull.self) { reinterpret(CBox2D.b2MakeOffsetRoundedPolygon($0, reinterpret(position), reinterpret(rotation), radius)) }
    }

    static func b2MakeOffsetPolygon(_ hull: Physics2D.b2Hull, _ position: Physics2D.b2Vec2, _ rotation: Physics2D.b2Rot) -> Physics2D.b2Polygon {
        withPointer(hull, CBox2D.b2Hull.self) { reinterpret(CBox2D.b2MakeOffsetPolygon($0, reinterpret(position), reinterpret(rotation))) }
    }

    static func b2MakeBox(_ hx: Float, _ hy: Float) -> Physics2D.b2Polygon {
        reinterpret(CBox2D.b2MakeBox(hx, hy))
    }

    static func b2MakeRoundedBox(_ hx: Float, _ hy: Float, _ radius: Float) -> Physics2D.b2Polygon {
        reinterpret(CBox2D.b2MakeRoundedBox(hx, hy, radius))
    }

    static func b2MakeOffsetBox(_ hx: Float, _ hy: Float, _ center: Physics2D.b2Vec2, _ rotation: Physics2D.b2Rot) -> Physics2D.b2Polygon {
        reinterpret(CBox2D.b2MakeOffsetBox(hx, hy, reinterpret(center), reinterpret(rotation)))
    }

    static func b2MakeOffsetRoundedBox(_ hx: Float, _ hy: Float, _ center: Physics2D.b2Vec2, _ rotation: Physics2D.b2Rot, _ radius: Float) -> Physics2D.b2Polygon {
        reinterpret(CBox2D.b2MakeOffsetRoundedBox(hx, hy, reinterpret(center), reinterpret(rotation), radius))
    }

    static func b2TransformPolygon(_ transform: Physics2D.b2Transform, _ polygon: Physics2D.b2Polygon) -> Physics2D.b2Polygon {
        withPointer(polygon, CBox2D.b2Polygon.self) { reinterpret(CBox2D.b2TransformPolygon(reinterpret(transform), $0)) }
    }

    // MARK: Mass and bounds

    static func b2ComputeCircleMass(_ shape: Physics2D.b2Circle, _ density: Float) -> Physics2D.b2MassData {
        withPointer(shape, CBox2D.b2Circle.self) { reinterpret(CBox2D.b2ComputeCircleMass($0, density)) }
    }

    static func b2ComputeCapsuleMass(_ shape: Physics2D.b2Capsule, _ density: Float) -> Physics2D.b2MassData {
        withPointer(shape, CBox2D.b2Capsule.self) { reinterpret(CBox2D.b2ComputeCapsuleMass($0, density)) }
    }

    static func b2ComputePolygonMass(_ shape: Physics2D.b2Polygon, _ density: Float) -> Physics2D.b2MassData {
        withPointer(shape, CBox2D.b2Polygon.self) { reinterpret(CBox2D.b2ComputePolygonMass($0, density)) }
    }

    static func b2ComputeCircleBounds(_ shape: Physics2D.b2Circle, _ xf: Physics2D.b2Transform) -> Physics2D.b2AABB {
        withPointer(shape, CBox2D.b2Circle.self) { reinterpret(CBox2D.b2ComputeCircleBounds($0, reinterpret(xf))) }
    }

    static func b2ComputeCapsuleBounds(_ shape: Physics2D.b2Capsule, _ xf: Physics2D.b2Transform) -> Physics2D.b2AABB {
        withPointer(shape, CBox2D.b2Capsule.self) { reinterpret(CBox2D.b2ComputeCapsuleBounds($0, reinterpret(xf))) }
    }

    static func b2ComputePolygonBounds(_ shape: Physics2D.b2Polygon, _ xf: Physics2D.b2Transform) -> Physics2D.b2AABB {
        withPointer(shape, CBox2D.b2Polygon.self) { reinterpret(CBox2D.b2ComputePolygonBounds($0, reinterpret(xf))) }
    }

    static func b2ComputeSegmentBounds(_ shape: Physics2D.b2Segment, _ xf: Physics2D.b2Transform) -> Physics2D.b2AABB {
        withPointer(shape, CBox2D.b2Segment.self) { reinterpret(CBox2D.b2ComputeSegmentBounds($0, reinterpret(xf))) }
    }

    // MARK: Points and rays

    static func b2PointInCircle(_ shape: Physics2D.b2Circle, _ point: Physics2D.b2Vec2) -> Bool {
        withPointer(shape, CBox2D.b2Circle.self) { CBox2D.b2PointInCircle($0, reinterpret(point)) }
    }

    static func b2PointInCapsule(_ shape: Physics2D.b2Capsule, _ point: Physics2D.b2Vec2) -> Bool {
        withPointer(shape, CBox2D.b2Capsule.self) { CBox2D.b2PointInCapsule($0, reinterpret(point)) }
    }

    static func b2PointInPolygon(_ shape: Physics2D.b2Polygon, _ point: Physics2D.b2Vec2) -> Bool {
        withPointer(shape, CBox2D.b2Polygon.self) { CBox2D.b2PointInPolygon($0, reinterpret(point)) }
    }

    static func b2IsValidRay(_ input: Physics2D.b2RayCastInput) -> Bool {
        withPointer(input, CBox2D.b2RayCastInput.self) { CBox2D.b2IsValidRay($0) }
    }

    static func b2CastRayCircle(_ shape: Physics2D.b2Circle, _ input: Physics2D.b2RayCastInput) -> Physics2D.b2CastOutput {
        withPointer(shape, CBox2D.b2Circle.self) { s in withPointer(input, CBox2D.b2RayCastInput.self) { reinterpret(CBox2D.b2CastRayCircle(s, $0)) } }
    }

    static func b2CastRayCapsule(_ shape: Physics2D.b2Capsule, _ input: Physics2D.b2RayCastInput) -> Physics2D.b2CastOutput {
        withPointer(shape, CBox2D.b2Capsule.self) { s in withPointer(input, CBox2D.b2RayCastInput.self) { reinterpret(CBox2D.b2CastRayCapsule(s, $0)) } }
    }

    static func b2CastRaySegment(_ shape: Physics2D.b2Segment, _ input: Physics2D.b2RayCastInput, _ oneSided: Bool) -> Physics2D.b2CastOutput {
        withPointer(shape, CBox2D.b2Segment.self) { s in withPointer(input, CBox2D.b2RayCastInput.self) { reinterpret(CBox2D.b2CastRaySegment(s, $0, oneSided)) } }
    }

    static func b2CastRayPolygon(_ shape: Physics2D.b2Polygon, _ input: Physics2D.b2RayCastInput) -> Physics2D.b2CastOutput {
        withPointer(shape, CBox2D.b2Polygon.self) { s in withPointer(input, CBox2D.b2RayCastInput.self) { reinterpret(CBox2D.b2CastRayPolygon(s, $0)) } }
    }

    // MARK: Shape casts

    static func b2CastShapeCircle(_ shape: Physics2D.b2Circle, _ input: Physics2D.b2ShapeCastInput) -> Physics2D.b2CastOutput {
        withPointer(shape, CBox2D.b2Circle.self) { s in withPointer(input, CBox2D.b2ShapeCastInput.self) { reinterpret(CBox2D.b2CastShapeCircle(s, $0)) } }
    }

    static func b2CastShapeCapsule(_ shape: Physics2D.b2Capsule, _ input: Physics2D.b2ShapeCastInput) -> Physics2D.b2CastOutput {
        withPointer(shape, CBox2D.b2Capsule.self) { s in withPointer(input, CBox2D.b2ShapeCastInput.self) { reinterpret(CBox2D.b2CastShapeCapsule(s, $0)) } }
    }

    static func b2CastShapeSegment(_ shape: Physics2D.b2Segment, _ input: Physics2D.b2ShapeCastInput) -> Physics2D.b2CastOutput {
        withPointer(shape, CBox2D.b2Segment.self) { s in withPointer(input, CBox2D.b2ShapeCastInput.self) { reinterpret(CBox2D.b2CastShapeSegment(s, $0)) } }
    }

    static func b2CastShapePolygon(_ shape: Physics2D.b2Polygon, _ input: Physics2D.b2ShapeCastInput) -> Physics2D.b2CastOutput {
        withPointer(shape, CBox2D.b2Polygon.self) { s in withPointer(input, CBox2D.b2ShapeCastInput.self) { reinterpret(CBox2D.b2CastShapePolygon(s, $0)) } }
    }

    // MARK: Manifolds

    /// Calls a C manifold function of two shapes, with their C types.
    static func collide<A, CA, B, CB>(
        _ a: A, _: CA.Type, _ b: B, _: CB.Type, _ xf: Physics2D.b2Transform,
        _ body: (UnsafePointer<CA>, UnsafePointer<CB>, CBox2D.b2Transform) -> CBox2D.b2LocalManifold
    ) -> Physics2D.b2LocalManifold {
        withPointer(a, CA.self) { pa in withPointer(b, CB.self) { pb in reinterpret(body(pa, pb, reinterpret(xf))) } }
    }

    /// Calls a C manifold function of two shapes and a simplex cache.
    static func collide<A, CA, B, CB>(
        _ a: A, _: CA.Type, _ b: B, _: CB.Type, _ xf: Physics2D.b2Transform, _ cache: inout Physics2D.b2SimplexCache,
        _ body: (UnsafePointer<CA>, UnsafePointer<CB>, CBox2D.b2Transform, UnsafeMutablePointer<CBox2D.b2SimplexCache>) -> CBox2D.b2LocalManifold
    ) -> Physics2D.b2LocalManifold {
        var cCache: CBox2D.b2SimplexCache = reinterpret(cache)
        let manifold: Physics2D.b2LocalManifold = withPointer(a, CA.self) { pa in withPointer(b, CB.self) { pb in reinterpret(body(pa, pb, reinterpret(xf), &cCache)) } }
        cache = reinterpret(cCache)
        return manifold
    }

    static func b2CollideCircles(_ a: Physics2D.b2Circle, _ b: Physics2D.b2Circle, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Circle.self, b, CBox2D.b2Circle.self, xf) { CBox2D.b2CollideCircles($0, $1, $2) }
    }

    static func b2CollideCapsuleAndCircle(_ a: Physics2D.b2Capsule, _ b: Physics2D.b2Circle, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Capsule.self, b, CBox2D.b2Circle.self, xf) { CBox2D.b2CollideCapsuleAndCircle($0, $1, $2) }
    }

    static func b2CollideSegmentAndCircle(_ a: Physics2D.b2Segment, _ b: Physics2D.b2Circle, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Segment.self, b, CBox2D.b2Circle.self, xf) { CBox2D.b2CollideSegmentAndCircle($0, $1, $2) }
    }

    static func b2CollidePolygonAndCircle(_ a: Physics2D.b2Polygon, _ b: Physics2D.b2Circle, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Polygon.self, b, CBox2D.b2Circle.self, xf) { CBox2D.b2CollidePolygonAndCircle($0, $1, $2) }
    }

    static func b2CollideCapsules(_ a: Physics2D.b2Capsule, _ b: Physics2D.b2Capsule, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Capsule.self, b, CBox2D.b2Capsule.self, xf) { CBox2D.b2CollideCapsules($0, $1, $2) }
    }

    static func b2CollideSegmentAndCapsule(_ a: Physics2D.b2Segment, _ b: Physics2D.b2Capsule, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Segment.self, b, CBox2D.b2Capsule.self, xf) { CBox2D.b2CollideSegmentAndCapsule($0, $1, $2) }
    }

    static func b2CollidePolygonAndCapsule(_ a: Physics2D.b2Polygon, _ b: Physics2D.b2Capsule, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Polygon.self, b, CBox2D.b2Capsule.self, xf) { CBox2D.b2CollidePolygonAndCapsule($0, $1, $2) }
    }

    static func b2CollidePolygons(_ a: Physics2D.b2Polygon, _ b: Physics2D.b2Polygon, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Polygon.self, b, CBox2D.b2Polygon.self, xf) { CBox2D.b2CollidePolygons($0, $1, $2) }
    }

    static func b2CollideSegmentAndPolygon(_ a: Physics2D.b2Segment, _ b: Physics2D.b2Polygon, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2Segment.self, b, CBox2D.b2Polygon.self, xf) { CBox2D.b2CollideSegmentAndPolygon($0, $1, $2) }
    }

    static func b2CollideChainSegmentAndCircle(_ a: Physics2D.b2ChainSegment, _ b: Physics2D.b2Circle, _ xf: Physics2D.b2Transform) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2ChainSegment.self, b, CBox2D.b2Circle.self, xf) { CBox2D.b2CollideChainSegmentAndCircle($0, $1, $2) }
    }

    static func b2CollideChainSegmentAndCapsule(_ a: Physics2D.b2ChainSegment, _ b: Physics2D.b2Capsule, _ xf: Physics2D.b2Transform, _ cache: inout Physics2D.b2SimplexCache) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2ChainSegment.self, b, CBox2D.b2Capsule.self, xf, &cache) { CBox2D.b2CollideChainSegmentAndCapsule($0, $1, $2, $3) }
    }

    static func b2CollideChainSegmentAndPolygon(_ a: Physics2D.b2ChainSegment, _ b: Physics2D.b2Polygon, _ xf: Physics2D.b2Transform, _ cache: inout Physics2D.b2SimplexCache) -> Physics2D.b2LocalManifold {
        collide(a, CBox2D.b2ChainSegment.self, b, CBox2D.b2Polygon.self, xf, &cache) { CBox2D.b2CollideChainSegmentAndPolygon($0, $1, $2, $3) }
    }
}
