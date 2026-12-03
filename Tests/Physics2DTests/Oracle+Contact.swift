//
//  Oracle+Contact.swift
//  Physics2DTests
//
//  contact.c's marshalling of a local manifold to world anchors, for
//  checking b2UpdateContact. The manifold itself comes from Box2D's
//  library (`C.b2Collide*`). The marshalling is math_functions.h's inline
//  arithmetic written out here operation by operation: calling the header's
//  inlines through the Clang importer would compile them with Clang's
//  default floating-point contraction, fusing multiplies and adds that
//  Box2D's own build (`-ffp-contract=off`) keeps apart.
//

import Physics2D

extension C {

    /// math_functions.h's `b2InvMulWorldTransforms`, with `b2InvMulRot` and
    /// `b2InvRotateVector` inlined.
    static func b2InvMulWorldTransforms(_ A: b2Transform, _ B: b2Transform) -> b2Transform {
        var C = b2Transform()
        C.q.s = A.q.c * B.q.s - A.q.s * B.q.c
        C.q.c = A.q.c * B.q.c + A.q.s * B.q.s
        let d = b2Vec2(x: B.p.x - A.p.x, y: B.p.y - A.p.y)
        C.p = b2Vec2(x: A.q.c * d.x + A.q.s * d.y, y: -A.q.s * d.x + A.q.c * d.y)
        return C
    }

    /// math_functions.h's `b2RotateVector`.
    static func rotate(_ q: b2Rot, _ v: b2Vec2) -> b2Vec2 {
        b2Vec2(x: q.c * v.x - q.s * v.y, y: q.s * v.x + q.c * v.y)
    }

    /// What contact.c's b2UpdateContact stores for a fresh contact (no old
    /// points): the normal, and each point's anchors, separation and id.
    static func contactManifold(
        _ local: b2LocalManifold, _ transformA: b2Transform, _ centerOffsetA: b2Vec2,
        _ transformB: b2Transform, _ centerOffsetB: b2Vec2
    ) -> (normal: b2Vec2, points: [(anchorA: b2Vec2, anchorB: b2Vec2, separation: Float, id: UInt16)]) {
        let normal = rotate(transformA.q, local.normal)
        // b2SubPos
        let originDelta = b2Vec2(x: transformA.p.x - transformB.p.x, y: transformA.p.y - transformB.p.y)
        var points: [(b2Vec2, b2Vec2, Float, UInt16)] = []
        for i in 0 ..< Int(local.pointCount) {
            let anchorA = rotate(transformA.q, local.points[i].point)
            let anchorB = b2Vec2(x: anchorA.x + originDelta.x, y: anchorA.y + originDelta.y)
            points.append((
                b2Vec2(x: anchorA.x - centerOffsetA.x, y: anchorA.y - centerOffsetA.y),
                b2Vec2(x: anchorB.x - centerOffsetB.x, y: anchorB.y - centerOffsetB.y),
                local.points[i].separation,
                local.points[i].id
            ))
        }
        return (normal, points)
    }
}
