//
//  MathTests.swift
//  Physics2DTests
//

import Testing
import Physics2D

/// Box2D's math functions, and its types' layouts, against its C library.
@Suite struct MathTests {

    @Test func layoutsAreBox2DsLayouts() {
        for (name, _, stride, cStride, alignment, cAlignment) in C.layouts {
            #expect(stride == cStride, "\(name): stride \(stride), C's \(cStride)")
            #expect(alignment == cAlignment, "\(name): alignment \(alignment), C's \(cAlignment)")
        }
    }

    @Test func layoutsKeepFieldOffsets() {
        for (name, offset, cOffset) in C.offsets {
            #expect(offset != nil && offset == cOffset, "\(name): offset \(String(describing: offset)), C's \(String(describing: cOffset))")
        }
    }

    @Test func arctangentIsBox2Ds() {
        var random = Random(seed: 2)
        var wrong = 0
        for _ in 0 ..< 200_000 {
            let y = random.float(-100 ... 100)
            let x = random.float(-100 ... 100)
            if !same(b2Atan2(y, x), C.b2Atan2(y, x)) {
                wrong += 1
            }
        }
        for (y, x) in [(Float(0), Float(0)), (0, -1), (-0.0, -1), (1, 0), (-1, 0), (.infinity, 1), (1, .infinity), (.nan, 1)] {
            #expect(same(b2Atan2(y, x), C.b2Atan2(y, x)), "b2Atan2(\(y), \(x))")
        }
        #expect(wrong == 0)
    }

    @Test func cosineAndSineAreBox2Ds() {
        var random = Random(seed: 3)
        var wrong = 0
        for _ in 0 ..< 200_000 {
            let angle = random.float(-100 ... 100)
            let ours = b2ComputeCosSin(angle)
            let theirs = C.b2ComputeCosSin(angle)
            if !same(ours.cosine, theirs.cosine) || !same(ours.sine, theirs.sine) {
                wrong += 1
            }
        }
        for angle in [Float(0), B2_PI, -B2_PI, 0.5 * B2_PI, 1.0e6, -1.0e7, .infinity, .nan] {
            let ours = b2ComputeCosSin(angle)
            let theirs = C.b2ComputeCosSin(angle)
            #expect(same(ours.cosine, theirs.cosine) && same(ours.sine, theirs.sine), "b2ComputeCosSin(\(angle))")
        }
        #expect(wrong == 0)
    }

    @Test func rotationBetweenUnitVectorsIsBox2Ds() {
        var random = Random(seed: 4)
        for _ in 0 ..< 10_000 {
            let v1 = b2Normalize(random.vec2(-1 ... 1))
            let v2 = b2Normalize(random.vec2(-1 ... 1))
            guard b2IsNormalized(v1), b2IsNormalized(v2) else { continue }
            let ours = b2ComputeRotationBetweenUnitVectors(v1, v2)
            let theirs = C.b2ComputeRotationBetweenUnitVectors(v1, v2)
            #expect(same(ours.c, theirs.c) && same(ours.s, theirs.s))
        }
    }

    @Test func boundingBoxValidityIsBox2Ds() {
        let boxes = [
            b2AABB(lowerBound: b2Vec2(x: 0, y: 0), upperBound: b2Vec2(x: 1, y: 1)),
            b2AABB(lowerBound: b2Vec2(x: 1, y: 0), upperBound: b2Vec2(x: 0, y: 1)),
            b2AABB(lowerBound: b2Vec2(x: .nan, y: 0), upperBound: b2Vec2(x: 0, y: 1)),
            b2AABB(lowerBound: b2Vec2(x: 0, y: 0), upperBound: b2Vec2(x: .infinity, y: 1)),
        ]
        for box in boxes {
            #expect(b2IsValidAABB(box) == C.b2IsValidAABB(box))
        }
    }

    @Test func hashIsBox2Ds() {
        let data: [UInt8] = Array(0 ... 255) + [7, 7, 7]
        let ours = data.withUnsafeBytes { b2Hash(B2_HASH_INIT, $0) }
        #expect(ours == C.b2Hash(B2_HASH_INIT, data))
    }

    @Test func unwindAngle() {
        #expect(b2UnwindAngle(3 * B2_PI) < B2_PI + 0.0001)
        #expect(b2UnwindAngle(-3 * B2_PI) > -B2_PI - 0.0001)
        #expect(b2UnwindAngle(1) == 1)
    }
}
