// Not Box2D's: the state a benchmark ends in, as a number both engines
// compute the same way. CBox2DBenchmarks's checksum.c is the same in C.

import Physics2D

extension Physics2DBenchmark {

    /// Every body with a shape, found through the broad-phase and hashed in
    /// body order: FNV-1a over the bits of its position and rotation. Box2D's
    /// C library gives the same value for a world that stepped the same.
    public static func checksum(_ worldId: b2WorldId) -> UInt64 {
        var bodies: [b2BodyId] = []
        let everywhere = b2AABB(lowerBound: b2Vec2(x: -1.0e6, y: -1.0e6), upperBound: b2Vec2(x: 1.0e6, y: 1.0e6))
        let filter = b2QueryFilter(categoryBits: UInt64.max, maskBits: UInt64.max)
        _ = withUnsafeMutablePointer(to: &bodies) { bodies in
            b2World_OverlapAABB(worldId, b2Pos_zero, everywhere, filter, { shapeId, context in
                context!.assumingMemoryBound(to: [b2BodyId].self).pointee.append(b2Shape_GetBody(shapeId))
                return true
            }, bodies)
        }
        bodies.sort { $0.index1 < $1.index1 }

        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        func mix(_ value: Float) {
            let bits = value.bitPattern
            for i in 0 ..< 4 {
                hash ^= UInt64((bits >> (8 * UInt32(i))) & 0xFF)
                hash &*= 0x100_0000_01b3
            }
        }
        var last: Int32 = 0
        for body in bodies where body.index1 != last {
            last = body.index1
            let transform = b2Body_GetTransform(body)
            mix(transform.p.x)
            mix(transform.p.y)
            mix(transform.q.c)
            mix(transform.q.s)
        }
        return hash
    }
}
