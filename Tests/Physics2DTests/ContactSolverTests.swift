//
//  ContactSolverTests.swift
//  Physics2DTests
//
//  contact_solver.c and contact_solver_wide.inl. Runnable now: the wide
//  float operations against a lane-by-lane reference (and NEON's min and
//  max, which the port follows), the body gather and scatter, and every
//  stage of both solvers, overflow and wide, on a hand-built step context,
//  checked for their invariants and against each other.
//
//  The bit-for-bit tests against Box2D's C library step whole worlds, so
//  they wait for the merged world step.
//

import Testing
@testable import Physics2D

// MARK: Wide float helpers

private func lanes(_ a: b2FloatW) -> [Float] {
    [a.x, a.y, a.z, a.w]
}

private func wide(_ l: [Float]) -> b2FloatW {
    b2SetW(l[0], l[1], l[2], l[3])
}

/// The same bits in every lane, NaNs included.
private func identical(_ a: b2FloatW, _ b: [Float]) -> Bool {
    zip(lanes(a), b).allSatisfy { $0.bitPattern == $1.bitPattern }
}

/// Values that tell rounding, signed zeros and NaNs apart.
private let specials: [Float] = [
    0.0, -0.0, 1.0, -1.0, 0.1, -3.75, 1e-30, -1e-30, Float.leastNonzeroMagnitude, -Float.leastNonzeroMagnitude,
    Float.greatestFiniteMagnitude, .infinity, -.infinity, .nan, 3.0e7, 1.0 / 3.0,
]

/// Quadruples of lanes: every special against every other, then random ones.
private func operands(_ count: Int, seed: UInt64) -> [([Float], [Float], [Float])] {
    var r = Random(seed: seed)
    var result: [([Float], [Float], [Float])] = []
    for a in specials {
        for b in specials {
            let c = specials[(specials.firstIndex(where: { $0.bitPattern == a.bitPattern }) ?? 0) % specials.count]
            result.append(([a, b, -a, -b], [b, a, b, -a], [c, b, a, c]))
        }
    }
    for _ in 0 ..< count {
        let a = (0 ..< 4).map { _ in r.float(-100 ... 100) }
        let b = (0 ..< 4).map { _ in r.float(-100 ... 100) }
        let c = (0 ..< 4).map { _ in r.float(-1 ... 1) }
        result.append((a, b, c))
    }
    return result
}

@Suite struct ContactSolverWideFloatTests {

    @Test func constructorsAndShuffles() {
        #expect(identical(b2ZeroW(), [0, 0, 0, 0]))
        #expect(identical(b2SplatW(-2.5), [-2.5, -2.5, -2.5, -2.5]))
        #expect(identical(b2SetW(1, 2, 3, 4), [1, 2, 3, 4]))
        let a = b2SetW(1, 2, 3, 4)
        let b = b2SetW(5, 6, 7, 8)
        // vzip1q_f32 and vzip2q_f32
        #expect(identical(b2UnpackLoW(a, b), [1, 5, 2, 6]))
        #expect(identical(b2UnpackHiW(a, b), [3, 7, 4, 8]))

        var floats: [Float] = [9, 10, 11, 12]
        let loaded = floats.withUnsafeBufferPointer { b2LoadU($0.baseAddress!) }
        #expect(identical(loaded, [9, 10, 11, 12]))
        floats.withUnsafeMutableBufferPointer { b2StoreW($0.baseAddress!, a) }
        #expect(floats == [1, 2, 3, 4])

        var lanesW = b2ZeroW()
        for i: Int32 in 0 ..< 4 {
            lanesW[i] = Float(i) + 0.5
        }
        #expect(identical(lanesW, [0.5, 1.5, 2.5, 3.5]))
        #expect(lanesW[2] == 2.5)
    }

    @Test func arithmeticIsLaneByLane() {
        for (a, b, c) in operands(500, seed: 11) {
            let wa = wide(a), wb = wide(b), wc = wide(c)
            #expect(identical(b2AddW(wa, wb), (0 ..< 4).map { a[$0] + b[$0] }))
            #expect(identical(b2SubW(wa, wb), (0 ..< 4).map { a[$0] - b[$0] }))
            #expect(identical(b2MulW(wa, wb), (0 ..< 4).map { a[$0] * b[$0] }))
            #expect(identical(b2DivW(wa, wb), (0 ..< 4).map { a[$0] / b[$0] }))
            #expect(identical(b2NegW(wa), (0 ..< 4).map { Float(bitPattern: a[$0].bitPattern ^ 0x8000_0000) }))

            // Unfused: the product is rounded before the add (NEON's vaddq_f32(a, vmulq_f32(b, c))).
            #expect(identical(b2MulAddW(wa, wb, wc), (0 ..< 4).map { i -> Float in
                let p = b[i] * c[i]
                return a[i] + p
            }))
            #expect(identical(b2MulSubW(wa, wb, wc), (0 ..< 4).map { i -> Float in
                let p = b[i] * c[i]
                return a[i] - p
            }))
        }
    }

    @Test func multiplyAddIsNotFused() {
        // 1 + e and 1 - e multiply to 1 - 2^-26, which rounds to 1 in float; fused, the difference survives.
        let e = Float(bitPattern: 0x3900_0000) // 2^-13
        let r = b2MulAddW(b2SplatW(-1), b2SplatW(1 + e), b2SplatW(1 - e))
        #expect(identical(r, [0, 0, 0, 0]))
        let s = b2MulSubW(b2SplatW(1), b2SplatW(1 + e), b2SplatW(1 - e))
        #expect(identical(s, [0, 0, 0, 0]))
    }

    @Test func minAndMaxAreNeons() {
        // FMIN orders -0 below +0, and FMAX +0 above -0, whichever comes first.
        #expect(identical(b2MinW(wide([0, -0.0, -0.0, 0]), wide([-0.0, 0, -0.0, 0])), [-0.0, -0.0, -0.0, 0]))
        #expect(identical(b2MaxW(wide([0, -0.0, -0.0, 0]), wide([-0.0, 0, -0.0, 0])), [0, 0, -0.0, 0]))

        // A NaN in either lane gives a NaN.
        let nan = Float.nan
        #expect(lanes(b2MinW(wide([nan, 1, nan, -1]), wide([1, nan, nan, .infinity]))).prefix(3).allSatisfy { $0.isNaN })
        #expect(lanes(b2MaxW(wide([nan, 1, nan, -1]), wide([1, nan, nan, .infinity]))).prefix(3).allSatisfy { $0.isNaN })
        #expect(b2MinW(wide([nan, 1, nan, -1]), wide([1, nan, nan, .infinity])).w == -1)
        #expect(b2MaxW(wide([nan, 1, nan, -1]), wide([1, nan, nan, .infinity])).w == .infinity)

        // The quiet NaN's payload comes through; a signaling NaN is quieted, and wins.
        let quiet = Float(bitPattern: 0x7FC0_1234)
        let signaling = Float(bitPattern: 0x7F80_0001)
        #expect(b2NeonMin(quiet, 1).bitPattern == 0x7FC0_1234)
        #expect(b2NeonMax(1, quiet).bitPattern == 0x7FC0_1234)
        #expect(b2NeonMin(quiet, signaling).bitPattern == 0x7FC0_0001)
        #expect(b2NeonMax(signaling, quiet).bitPattern == 0x7FC0_0001)

        // Box2D's portable branch keeps the first zero: the port doesn't.
        let portableMin: Float = 0.0 <= -0.0 ? 0.0 : -0.0
        #expect(portableMin.sign == .plus)
        #expect(b2NeonMin(0.0, -0.0).sign == .minus)

        // Otherwise the lesser and the greater.
        for (a, b, _) in operands(500, seed: 12) {
            for i in 0 ..< 4 where !a[i].isNaN && !b[i].isNaN && !(a[i] == 0 && b[i] == 0) {
                #expect(b2NeonMin(a[i], b[i]).bitPattern == Swift.min(a[i], b[i]).bitPattern)
                #expect(b2NeonMax(a[i], b[i]).bitPattern == Swift.max(a[i], b[i]).bitPattern)
            }
        }
    }

    @Test func symmetricClampIsNeons() {
        // max(-b, min(a, b)) with FMIN and FMAX.
        #expect(identical(b2SymClampW(wide([5, -5, 0.25, -0.0]), wide([1, 1, 1, 1])), [1, -1, 0.25, -0.0]))
        // Zero bound: -0 and +0 both come out +0 against -0; the portable clamp keeps -0.
        #expect(identical(b2SymClampW(wide([-0.0, 0, -0.0, 0]), wide([-0.0, -0.0, 0, 0])), [0, 0, -0.0, 0]))
        #expect(b2ClampFloat(-0.0, 0.0, -0.0).sign == .minus)
        #expect(b2SymClampW(b2SplatW(.nan), b2SplatW(1)).x.isNaN)

        var r = Random(seed: 13)
        for _ in 0 ..< 500 {
            let a = r.float(-10 ... 10), b = r.float(0.001 ... 10)
            #expect(b2SymClampW(b2SplatW(a), b2SplatW(b)).x == b2ClampFloat(a, -b, b))
        }
    }

    @Test func masksSelectAsNeonsDo() {
        let a = wide([1, -0.0, .nan, 2])
        let b = wide([0, 0, 1, 2])
        #expect(identical(b2GreaterThanW(a, b), [1, 0, 0, 0]))
        #expect(identical(b2LessThanW(a, b), [0, 0, 0, 0]))
        #expect(identical(b2LessThanW(b, wide([1, 1, 1, 3])), [1, 1, 0, 1]))
        #expect(identical(b2AndW(wide([1, 1, 0, 0]), wide([1, 0, 1, 0])), [1, 0, 0, 0]))
        #expect(b2AnyTrueW(wide([0, 0, 0, 1])))
        #expect(!b2AnyTrueW(b2ZeroW()))
        #expect(b2AllZeroW(wide([0, -0.0, 0, -0.0])))
        #expect(!b2AllZeroW(wide([0, 0, .nan, 0])))
        #expect(!b2AllZeroW(wide([0, 0, 0, 1e-30])))

        // mask ? b : a
        let blended = b2BlendW(wide([1, 2, 3, 4]), wide([5, 6, 7, 8]), b2GreaterThanW(wide([1, 0, 1, 0]), b2ZeroW()))
        #expect(identical(blended, [5, 2, 7, 4]))

        var indexA = b2IndexW()
        var indexB = b2IndexW()
        indexA[0] = 0; indexB[0] = 3
        indexA[1] = 2; indexB[1] = 0
        indexA[2] = 4; indexB[2] = 5
        indexA[3] = 0; indexB[3] = 0
        #expect(identical(b2SoftMaskW(indexA, indexB), [1, 1, 0, 1]))
    }

    @Test func vectorsMatchTheScalarMath() {
        var r = Random(seed: 14)
        for _ in 0 ..< 200 {
            let a = (0 ..< 4).map { _ in r.vec2(-10 ... 10) }
            let b = (0 ..< 4).map { _ in r.vec2(-10 ... 10) }
            let q = (0 ..< 4).map { _ in r.rot() }
            let wa = b2Vec2W(X: wide(a.map(\.x)), Y: wide(a.map(\.y)))
            let wb = b2Vec2W(X: wide(b.map(\.x)), Y: wide(b.map(\.y)))
            let wq = b2RotW(C: wide(q.map(\.c)), S: wide(q.map(\.s)))

            #expect(identical(b2DotW(wa, wb), (0 ..< 4).map { b2Dot(a[$0], b[$0]) }))
            #expect(identical(b2CrossW(wa, wb), (0 ..< 4).map { b2Cross(a[$0], b[$0]) }))
            let sub = b2SubVW(wa, wb)
            #expect(identical(sub.X, (0 ..< 4).map { b2Sub(a[$0], b[$0]).x }))
            #expect(identical(sub.Y, (0 ..< 4).map { b2Sub(a[$0], b[$0]).y }))
            let perp = b2RightPerpW(wa)
            #expect(identical(perp.X, (0 ..< 4).map { b2RightPerp(a[$0]).x }))
            #expect(identical(perp.Y, (0 ..< 4).map { b2RightPerp(a[$0]).y }))
            let rotated = b2RotateVectorW(wq, wa)
            #expect(identical(rotated.X, (0 ..< 4).map { b2RotateVector(q[$0], a[$0]).x }))
            #expect(identical(rotated.Y, (0 ..< 4).map { b2RotateVector(q[$0], a[$0]).y }))
        }
    }

    @Test func layoutIsCs() {
        // sizeof(b2ContactConstraintW4) with NEON: 8 ints and 35 wide floats.
        #expect(b2GetWideContactConstraintByteCount(4) == 592)
        #expect(b2GetWideContactConstraintByteCount(8) == 592)
        #expect(MemoryLayout<b2ContactConstraintWide>.size == MemoryLayout<b2ContactConstraintWide>.stride)
        #expect(MemoryLayout<b2BodyState>.size == 32)
        #expect(MemoryLayout<b2FloatW>.size == 16)
    }

    @Test func gatherAndScatter() {
        var dynamicA = b2_identityBodyState
        dynamicA.linearVelocity = b2Vec2(x: 1, y: 2)
        dynamicA.angularVelocity = 3
        dynamicA.flags = b2_dynamicFlag
        dynamicA.deltaPosition = b2Vec2(x: 0.5, y: -0.5)
        dynamicA.deltaRotation = b2MakeRot(0.25)
        var kinematic = b2_identityBodyState
        kinematic.linearVelocity = b2Vec2(x: 4, y: 5)
        kinematic.angularVelocity = 6
        var dynamicB = dynamicA
        dynamicB.linearVelocity = b2Vec2(x: 7, y: 8)
        var states = [dynamicA, kinematic, dynamicB]

        var indices = b2IndexW()
        indices[0] = 3 // dynamicB
        indices[1] = 0 // null
        indices[2] = 2 // kinematic
        indices[3] = 1 // dynamicA

        var body = states.withUnsafeBufferPointer { b2GatherBodies($0.baseAddress!, indices) }
        #expect(identical(body.v.X, [7, 0, 4, 1]))
        #expect(identical(body.v.Y, [8, 0, 5, 2]))
        #expect(identical(body.w, [3, 0, 6, 3]))
        #expect(identical(body.dp.X, [0.5, 0, 0, 0.5]))
        #expect(identical(body.dq.C, [dynamicA.deltaRotation.c, 1, 1, dynamicA.deltaRotation.c]))
        #expect(identical(body.dq.S, [dynamicA.deltaRotation.s, 0, 0, dynamicA.deltaRotation.s]))

        body.v.X = b2SplatW(-1)
        body.v.Y = b2SplatW(-2)
        body.w = b2SplatW(-3)
        body.dp.X = b2SplatW(99)
        states.withUnsafeMutableBufferPointer { b2ScatterBodies($0.baseAddress!, indices, body) }

        // Only the dynamic bodies' velocities are written.
        #expect(states[0].linearVelocity == b2Vec2(x: -1, y: -2) && states[0].angularVelocity == -3)
        #expect(states[2].linearVelocity == b2Vec2(x: -1, y: -2) && states[2].angularVelocity == -3)
        #expect(states[0].deltaPosition == dynamicA.deltaPosition)
        #expect(bytes(states[1]) == bytes(kinematic))
    }
}

// MARK: A hand-built step

/// A contact of the hand-built step.
private struct ContactSpec {
    var bodyA: Int32
    var bodyB: Int32
    var points: [(anchorA: b2Vec2, anchorB: b2Vec2, separation: Float)]
    var normal = b2Vec2(x: 0, y: 1)
    var invMassA: Float = 0, invIA: Float = 0
    var invMassB: Float = 1, invIB: Float = 6
    var friction: Float = 0.6
    var restitution: Float = 0
    var rollingResistance: Float = 0
    var tangentSpeed: Float = 0
    var hitEvents = false
    /// Last step's impulses, for warm starting.
    var normalImpulse: Float = 0
    var tangentImpulse: Float = 0
    var rollingImpulse: Float = 0
}

/// A body of the hand-built step.
private struct BodySpec {
    var type: b2BodyType
    var position: b2Vec2
    var v = b2Vec2()
    var w: Float = 0
}

/// A step context over a hand-built world: bodies in their sets, contact
/// sims in graph color 0 (wide) or the overflow color, and the stages of a
/// step run on them as `b2SolverStep` does, with gravity and position
/// integration done here.
private final class SolverRig {

    let hand = HandWorld()
    let context: UnsafeMutablePointer<b2StepContext> = .allocate(capacity: 1)
    let spans: UnsafeMutablePointer<b2ContactPrepareSpan> = .allocate(capacity: 2)
    let wide: Bool
    let contactCount: Int32
    var wideCount: Int32 = 0
    var wideConstraints: UnsafeMutableRawPointer?
    var overflowConstraints: UnsafeMutablePointer<b2ContactConstraint>?
    let bodyIds: [Int32]

    var world: UnsafeMutablePointer<b2World> { hand.world }

    var color: UnsafeMutablePointer<b2GraphColor> {
        b2Address(of: &world.pointee.constraintGraph.colors).base + (wide ? 0 : B2_OVERFLOW_INDEX)
    }

    var block: b2SolverBlock {
        b2SolverBlock(startIndex: 0, count: UInt16(wideCount), blockType: UInt8(b2_graphContactBlock.rawValue), colorIndex: 0)
    }

    init(wide: Bool, bodies: [BodySpec], contacts: [ContactSpec], warmStarting: Bool = true, propagate: Bool = false) {
        self.wide = wide
        contactCount = Int32(contacts.count)
        let w = hand.world

        let hand = self.hand
        bodyIds = bodies.map { spec in
            hand.addBody(spec.type, b2Transform(p: spec.position, q: b2Rot_identity))
        }
        for (spec, id) in zip(bodies, bodyIds) where spec.type != b2_staticBody {
            let state = state(id)
            state.pointee.linearVelocity = spec.v
            state.pointee.angularVelocity = spec.w
        }

        w.pointee.enableWarmStarting = warmStarting
        w.pointee.enableRestitutionPropagation = propagate
        w.pointee.contactSpeed = 3
        w.pointee.restitutionThreshold = 1
        w.pointee.hitEventThreshold = 1
        let taskContext = w.pointee.taskContexts.data!
        taskContext.pointee.hitEventBitSet = b2CreateBitSet(64)
        b2SetBitCountAndClear(&taskContext.pointee.hitEventBitSet, 64)

        let color = self.color
        for (i, spec) in contacts.enumerated() {
            var sim = b2ContactSim()
            sim.contactId = Int32(i)
            #if DEBUG
            sim.bodyIdA = spec.bodyA
            sim.bodyIdB = spec.bodyB
            #endif
            sim.encodedBodySimA = b2EncodeBodySimIndex(hand.body(spec.bodyA))
            sim.encodedBodySimB = b2EncodeBodySimIndex(hand.body(spec.bodyB))
            sim.simFlags = spec.hitEvents ? b2_simEnableHitEvent : 0
            sim.invMassA = spec.invMassA
            sim.invIA = spec.invIA
            sim.invMassB = spec.invMassB
            sim.invIB = spec.invIB
            sim.friction = spec.friction
            sim.restitution = spec.restitution
            sim.rollingResistance = spec.rollingResistance
            sim.tangentSpeed = spec.tangentSpeed
            sim.manifold.normal = spec.normal
            sim.manifold.rollingImpulse = spec.rollingImpulse
            sim.manifold.pointCount = Int32(spec.points.count)
            for (j, p) in spec.points.enumerated() {
                sim.manifold.points[j].anchorA = p.anchorA
                sim.manifold.points[j].anchorB = p.anchorB
                sim.manifold.points[j].separation = p.separation
                sim.manifold.points[j].normalImpulse = spec.normalImpulse
                sim.manifold.points[j].tangentImpulse = spec.tangentImpulse
            }
            // A one-point manifold's second point: stale, and never written.
            if spec.points.count == 1 {
                sim.manifold.points[1].normalVelocity = 42
            }
            b2Array_Push(&color.pointee.contactSims, sim)
        }

        let awakeSet = b2Array_Get(w.pointee.solverSets, b2_awakeSet)
        context.initialize(to: b2StepContext())
        let h: Float = 1.0 / 240.0
        context.pointee.dt = 1.0 / 60.0
        context.pointee.inv_dt = 60.0
        context.pointee.h = h
        context.pointee.inv_h = 240.0
        context.pointee.subStepCount = 4
        context.pointee.contactSoftness = b2MakeSoft(30.0, 10.0, h)
        context.pointee.staticSoftness = b2MakeSoft(60.0, 10.0, h)
        context.pointee.world = w
        context.pointee.graph = b2Address(of: &w.pointee.constraintGraph)
        context.pointee.states = awakeSet.pointee.bodyStates.data
        context.pointee.sims = awakeSet.pointee.bodySims.data
        context.pointee.activeColorCount = 1
        context.pointee.workerCount = 1
        context.pointee.enableWarmStarting = warmStarting

        if wide {
            // As b2SolverStep lays them out: garbage everywhere but the
            // tail slot, which is zeroed.
            wideCount = ((contactCount - 1) >> B2_SIMD_SHIFT) + 1
            let byteCount = Int(b2GetWideContactConstraintByteCount(4))
            let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(wideCount) * byteCount, alignment: 16)
            raw.initializeMemory(as: UInt8.self, repeating: 0xA5, count: Int(wideCount) * byteCount)
            if contactCount & (B2_SIMD_WIDTH - 1) != 0 {
                (raw + Int(wideCount - 1) * byteCount).initializeMemory(as: UInt8.self, repeating: 0, count: byteCount)
            }
            wideConstraints = raw
            color.pointee.wideConstraints = raw
            color.pointee.wideConstraintCount = wideCount

            spans[0] = b2ContactPrepareSpan(start: 0, count: contactCount, contacts: color.pointee.contactSims.data)
            spans[1] = b2ContactPrepareSpan(start: wideCount, count: 0, contacts: nil)
            context.pointee.wideContactConstraints = raw
            context.pointee.contactPrepareSpans = spans
            context.pointee.wideContactCount = wideCount
        } else {
            let constraints = UnsafeMutablePointer<b2ContactConstraint>.allocate(capacity: max(contacts.count, 1))
            constraints.initialize(repeating: b2ContactConstraint(), count: max(contacts.count, 1))
            overflowConstraints = constraints
            color.pointee.overflowConstraints = constraints
            spans[0] = b2ContactPrepareSpan(start: 0, count: 0, contacts: nil)
            context.pointee.contactPrepareSpans = spans
        }
    }

    deinit {
        wideConstraints?.deallocate()
        overflowConstraints?.deallocate()
        color.pointee.wideConstraints = nil
        b2Array_Destroy(&color.pointee.contactSims)
        b2DestroyBitSet(&world.pointee.taskContexts.data!.pointee.hitEventBitSet)
        context.deallocate()
        spans.deallocate()
        hand.destroy()
    }

    func state(_ bodyId: Int32) -> UnsafeMutablePointer<b2BodyState> {
        let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
        return awakeSet.pointee.bodyStates.data! + hand.body(bodyId).pointee.localIndex
    }

    func sim(_ index: Int32) -> UnsafeMutablePointer<b2ContactSim> {
        color.pointee.contactSims.data! + index
    }

    func wideConstraint(_ index: Int32) -> UnsafeMutablePointer<b2ContactConstraintWide> {
        wideConstraints!.assumingMemoryBound(to: b2ContactConstraintWide.self) + index
    }

    func prepare() { wide ? b2PrepareContacts_Wide(block, context) : b2PrepareContacts_Overflow(context) }
    func warmStart() { wide ? b2WarmStartContacts_Wide(block, context) : b2WarmStartContacts_Overflow(context) }
    func push() { wide ? b2PushContacts_Wide(block, context) : b2PushContacts_Overflow(context) }
    func solve() { wide ? b2SolveContacts_Wide(block, context) : b2SolveContacts_Overflow(context) }
    func restitution() { wide ? b2ApplyRestitution_Wide(block, context) : b2ApplyRestitution_Overflow(context) }
    func store() { wide ? b2StoreImpulses_Wide(block, context, 0) : b2StoreImpulses_Overflow(context) }

    /// The awake bodies: dynamic ones fall, every one moves.
    func integrateVelocities() {
        let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
        for i in 0 ..< Int(awakeSet.pointee.bodyStates.count) {
            let state = awakeSet.pointee.bodyStates.data! + i
            if state.pointee.flags & b2_dynamicFlag != 0 {
                state.pointee.linearVelocity.y += context.pointee.h * -10.0
            }
        }
    }

    func integratePositions() {
        let awakeSet = b2Array_Get(world.pointee.solverSets, b2_awakeSet)
        let h = context.pointee.h
        for i in 0 ..< Int(awakeSet.pointee.bodyStates.count) {
            let state = awakeSet.pointee.bodyStates.data! + i
            state.pointee.deltaRotation = b2IntegrateRotation(state.pointee.deltaRotation, h * state.pointee.angularVelocity)
            state.pointee.deltaPosition = b2MulAdd(state.pointee.deltaPosition, h, state.pointee.linearVelocity)
        }
    }

    /// The stages of a step, in b2SolverStep's order.
    func step(restitutionIterations: Int = 1, beforeRestitution: () -> Void = {}) {
        prepare()
        for _ in 0 ..< context.pointee.subStepCount {
            integrateVelocities()
            warmStart()
            push()
            integratePositions()
            solve()
        }
        beforeRestitution()
        if b2AtomicLoadInt(context.pointee.anyRestitution) != 0 {
            for _ in 0 ..< restitutionIterations {
                restitution()
            }
        }
        store()
    }
}

/// Ground (static), five boxes on it, and a box on a moving kinematic
/// platform: six contacts, so the wide solver has two slots, the second
/// with two empty lanes.
private func scene(wide: Bool, warmStarting: Bool = true, propagate: Bool = false, restitution: Float = 0.8) -> SolverRig {
    let bodies: [BodySpec] = [
        BodySpec(type: b2_staticBody, position: b2Vec2(x: 0, y: 0)),
        BodySpec(type: b2_dynamicBody, position: b2Vec2(x: -6, y: 0.5), v: b2Vec2(x: 0.3, y: -3), w: 0.1),
        BodySpec(type: b2_dynamicBody, position: b2Vec2(x: -3, y: 0.5), v: b2Vec2(x: 0.6, y: -2), w: 0.2),
        BodySpec(type: b2_dynamicBody, position: b2Vec2(x: 0, y: 0.5), v: b2Vec2(x: 0, y: -5)),
        BodySpec(type: b2_dynamicBody, position: b2Vec2(x: 3, y: 0.5), v: b2Vec2(x: -0.5, y: -1), w: 1),
        BodySpec(type: b2_dynamicBody, position: b2Vec2(x: 6, y: 0.5), v: b2Vec2(x: 0.2, y: -0.5)),
        BodySpec(type: b2_kinematicBody, position: b2Vec2(x: 20, y: 0), v: b2Vec2(x: 1, y: 0)),
        BodySpec(type: b2_dynamicBody, position: b2Vec2(x: 20, y: 1), v: b2Vec2(x: 0, y: -1)),
    ]

    func onGround(_ body: Int32, _ x: Float, separation: Float = -0.005) -> ContactSpec {
        ContactSpec(bodyA: 0, bodyB: body, points: [
            (b2Vec2(x: x - 0.5, y: 0), b2Vec2(x: -0.5, y: -0.5), separation),
            (b2Vec2(x: x + 0.5, y: 0), b2Vec2(x: 0.5, y: -0.5), separation),
        ])
    }

    var c0 = onGround(1, -6)
    c0.hitEvents = true
    c0.normalImpulse = 0.02
    c0.tangentImpulse = 0.001
    var c1 = onGround(2, -3)
    c1.points = [(b2Vec2(x: -3, y: 0), b2Vec2(x: 0, y: -0.5), -0.002)]
    var c2 = onGround(3, 0)
    c2.restitution = restitution
    var c3 = onGround(4, 3)
    c3.rollingResistance = 0.1
    c3.rollingImpulse = 0.001
    c3.normalImpulse = 0.01
    var c4 = onGround(5, 6, separation: 0.01)
    c4.tangentSpeed = 0.5
    let c5 = ContactSpec(bodyA: 6, bodyB: 7, points: [
        (b2Vec2(x: -0.5, y: 0.5), b2Vec2(x: -0.5, y: -0.5), -0.005),
        (b2Vec2(x: 0.5, y: 0.5), b2Vec2(x: 0.5, y: -0.5), -0.005),
    ])

    return SolverRig(wide: wide, bodies: bodies, contacts: [c0, c1, c2, c3, c4, c5], warmStarting: warmStarting, propagate: propagate)
}

private func close(_ a: Float, _ b: Float, _ tolerance: Float = 1e-4) -> Bool {
    abs(a - b) <= tolerance * max(1, abs(a), abs(b))
}

extension WorldSuites {

@Suite struct ContactSolverStageTests {

    @Test(arguments: [true, false]) func impulsesStayInTheirCones(wide: Bool) {
        let rig = scene(wide: wide)
        rig.step()
        for i in 0 ..< rig.contactCount {
            let sim = rig.sim(i)
            let m = sim.pointee.manifold
            var total: Float = 0
            for j in 0 ..< Int(m.pointCount) {
                let p = m.points[j]
                #expect(p.normalImpulse >= 0, "contact \(i) point \(j)")
                #expect(abs(p.tangentImpulse) <= sim.pointee.friction * p.normalImpulse * 1.0001 + 1e-7, "contact \(i) point \(j)")
                #expect(p.totalNormalImpulse >= 0, "contact \(i) point \(j)")
                total += p.normalImpulse
            }
            #expect(abs(m.rollingImpulse) <= sim.pointee.rollingResistance * total + 1e-6, "contact \(i)")
        }
    }

    @Test(arguments: [true, false]) func bodiesStopApproaching(wide: Bool) {
        let rig = scene(wide: wide)
        let before = (1 ... 5).map { rig.state(rig.bodyIds[$0]).pointee.linearVelocity.y }
        rig.step()
        for (k, body) in (1 ... 5).enumerated() {
            let vy = rig.state(rig.bodyIds[body]).pointee.linearVelocity.y
            #expect(vy > before[k], "body \(body): \(vy) from \(before[k])")
            #expect(vy > -0.5, "body \(body): \(vy)")
        }
        // Restitution bounces the third box.
        #expect(rig.state(rig.bodyIds[3]).pointee.linearVelocity.y > 2)
    }

    @Test(arguments: [true, false]) func kinematicAndEmptyLanesAreUntouched(wide: Bool) {
        let rig = scene(wide: wide)
        let kinematic = rig.state(rig.bodyIds[6])
        let v = kinematic.pointee.linearVelocity
        let w = kinematic.pointee.angularVelocity
        rig.step()
        #expect(kinematic.pointee.linearVelocity == v && kinematic.pointee.angularVelocity == w)
        #expect(bytes(b2_zeroContactSim.pointee) == bytes(b2ContactSim()))
        // The second point of the one-point manifold isn't written.
        #expect(rig.sim(1).pointee.manifold.points[1].normalVelocity == 42)

        if wide {
            let tail = rig.wideConstraint(1)
            #expect(tail.pointee.indexA[2] == 0 && tail.pointee.indexA[3] == 0)
            #expect(tail.pointee.indexB[2] == 0 && tail.pointee.indexB[3] == 0)
            // Static ground is null (0), the awake bodies base-1.
            let first = rig.wideConstraint(0)
            #expect(first.pointee.indexA[0] == 0)
            #expect(first.pointee.indexB[0] == rig.hand.body(rig.bodyIds[1]).pointee.localIndex + 1)
            // One point: no effective mass on the second.
            #expect(first.pointee.normalMass2[1] == 0 && first.pointee.tangentMass2[1] == 0)
            #expect(first.pointee.normalMass2[0] > 0)
        }
    }

    @Test(arguments: [true, false]) func hitEventsAreFlagged(wide: Bool) {
        let rig = scene(wide: wide)
        rig.step()
        let taskContext = rig.world.pointee.taskContexts.data!
        #expect(taskContext.pointee.hasHitEvents)
        #expect(b2GetBit(taskContext.pointee.hitEventBitSet, 0))
        for i: Int32 in 1 ..< rig.contactCount {
            #expect(!b2GetBit(taskContext.pointee.hitEventBitSet, i))
        }
        // The prepare sampled the approach speed.
        #expect(rig.sim(0).pointee.manifold.points[0].normalVelocity < -1)
    }

    @Test func wideAgreesWithOverflow() {
        for warmStarting in [true, false] {
            for propagate in [true, false] {
                let a = scene(wide: true, warmStarting: warmStarting, propagate: propagate)
                let b = scene(wide: false, warmStarting: warmStarting, propagate: propagate)
                a.step()
                b.step()
                for body in 1 ..< a.bodyIds.count {
                    let sa = a.state(a.bodyIds[body]).pointee
                    let sb = b.state(b.bodyIds[body]).pointee
                    #expect(close(sa.linearVelocity.x, sb.linearVelocity.x), "body \(body) \(warmStarting) \(propagate)")
                    #expect(close(sa.linearVelocity.y, sb.linearVelocity.y), "body \(body) \(warmStarting) \(propagate)")
                    #expect(close(sa.angularVelocity, sb.angularVelocity), "body \(body) \(warmStarting) \(propagate)")
                }
                for i in 0 ..< a.contactCount {
                    let ma = a.sim(i).pointee.manifold
                    let mb = b.sim(i).pointee.manifold
                    #expect(close(ma.rollingImpulse, mb.rollingImpulse), "contact \(i)")
                    for j in 0 ..< Int(ma.pointCount) {
                        #expect(close(ma.points[j].normalImpulse, mb.points[j].normalImpulse), "contact \(i) point \(j)")
                        #expect(close(ma.points[j].tangentImpulse, mb.points[j].tangentImpulse), "contact \(i) point \(j)")
                        #expect(close(ma.points[j].totalNormalImpulse, mb.points[j].totalNormalImpulse), "contact \(i) point \(j)")
                        // The wide prepare samples a whole slot when any lane needs it; the
                        // overflow only the contacts with restitution or hit events.
                        let sampled = b.sim(i).pointee.restitution > 0 || b.sim(i).pointee.simFlags & b2_simEnableHitEvent != 0
                        if sampled {
                            #expect(close(ma.points[j].normalVelocity, mb.points[j].normalVelocity), "contact \(i) point \(j)")
                        }
                    }
                }
            }
        }
    }

    @Test(arguments: [true, false]) func warmStartingOffDropsLastStepsImpulses(wide: Bool) {
        let rig = scene(wide: wide, warmStarting: false)
        rig.prepare()
        if wide {
            let c = rig.wideConstraint(0)
            #expect(identical(c.pointee.normalImpulse1, [0, 0, 0, 0]))
            #expect(identical(c.pointee.rollingImpulse, [0, 0, 0, 0]))
        } else {
            #expect(rig.overflowConstraints![0].points[0].normalImpulse == 0)
            #expect(rig.overflowConstraints![3].rollingImpulse == 0)
        }

        let warm = scene(wide: wide, warmStarting: true)
        warm.prepare()
        if wide {
            let c = warm.wideConstraint(0)
            #expect(c.pointee.normalImpulse1[0] == 0.02 && c.pointee.tangentImpulse1[0] == 0.001)
            #expect(c.pointee.rollingImpulse[3] == 0.001)
        } else {
            #expect(warm.overflowConstraints![0].points[0].normalImpulse == 0.02)
            #expect(warm.overflowConstraints![3].rollingImpulse == 0.001)
        }
    }

    @Test(arguments: [true, false]) func noRestitutionLeavesVelocitiesAlone(wide: Bool) {
        let rig = scene(wide: wide, restitution: 0)
        // Nothing to bounce: the stage runs anyway, and changes nothing.
        rig.prepare()
        #expect(b2AtomicLoadInt(rig.context.pointee.anyRestitution) == 0)
        for _ in 0 ..< 4 {
            rig.integrateVelocities()
            rig.warmStart()
            rig.push()
            rig.integratePositions()
            rig.solve()
        }
        let awakeSet = b2Array_Get(rig.world.pointee.solverSets, b2_awakeSet)
        let states = UnsafeBufferPointer(start: awakeSet.pointee.bodyStates.data, count: Int(awakeSet.pointee.bodyStates.count))
        let before = states.map(bytes)
        rig.restitution()
        #expect(states.map(bytes) == before)
    }

    @Test(arguments: [true, false]) func storeCopiesTheConstraints(wide: Bool) {
        let rig = scene(wide: wide)
        rig.step()
        for i in 0 ..< rig.contactCount {
            let m = rig.sim(i).pointee.manifold
            if wide {
                let c = rig.wideConstraint(i / 4)
                let lane = i % 4
                #expect(m.rollingImpulse.bitPattern == c.pointee.rollingImpulse[lane].bitPattern)
                #expect(m.points[0].normalImpulse.bitPattern == c.pointee.normalImpulse1[lane].bitPattern)
                #expect(m.points[0].tangentImpulse.bitPattern == c.pointee.tangentImpulse1[lane].bitPattern)
                #expect(m.points[0].totalNormalImpulse.bitPattern == c.pointee.totalNormalImpulse1[lane].bitPattern)
                #expect(m.points[1].normalImpulse.bitPattern == c.pointee.normalImpulse2[lane].bitPattern)
            } else {
                let c = rig.overflowConstraints![Int(i)]
                #expect(m.rollingImpulse.bitPattern == c.rollingImpulse.bitPattern)
                for j in 0 ..< Int(m.pointCount) {
                    #expect(m.points[j].normalImpulse.bitPattern == c.points[j].normalImpulse.bitPattern)
                    #expect(m.points[j].tangentImpulse.bitPattern == c.points[j].tangentImpulse.bitPattern)
                    #expect(m.points[j].totalNormalImpulse.bitPattern == c.points[j].totalNormalImpulse.bitPattern)
                }
            }
        }
    }
}
}

// MARK: Against Box2D

/// Every body's transform and velocity, and every contact's manifold, as
/// the public API reports them.
private func recordStep<API: StepAPI>(_ api: API.Type, _ r: Record, _ step: Int, _ bodies: [b2BodyId]) {
    for (i, body) in bodies.enumerated() {
        let label = "step \(step) body \(i)"
        r.add(label + " transform", api.getTransform(body))
        r.add(label + " v", api.getLinearVelocity(body))
        r.add(label + " w", api.getAngularVelocity(body))
        let contacts = api.getContactData(body, api.getContactCapacity(body))
        r.add(label + " contacts", Int32(contacts.count))
        for (k, contact) in contacts.enumerated() {
            let c = "\(label) contact \(k)"
            r.add(c + " id", bytes(contact.contactId.index1) + bytes(contact.contactId.generation))
            r.add(c + " shapes", bytes(contact.shapeIdA.index1) + bytes(contact.shapeIdB.index1))
            let m = contact.manifold
            r.add(c + " normal", m.normal)
            r.add(c + " rollingImpulse", m.rollingImpulse)
            r.add(c + " pointCount", m.pointCount)
            for j in 0 ..< Int(m.pointCount) {
                let p = m.points[j]
                let pl = "\(c) point \(j)"
                r.add(pl + " anchors", bytes(p.anchorA) + bytes(p.anchorB))
                r.add(pl + " separation", p.separation)
                r.add(pl + " normalImpulse", p.normalImpulse)
                r.add(pl + " tangentImpulse", p.tangentImpulse)
                r.add(pl + " totalNormalImpulse", p.totalNormalImpulse)
                r.add(pl + " normalVelocity", p.normalVelocity)
                r.add(pl + " id", p.id)
                r.add(pl + " persisted", p.persisted)
            }
        }
    }
}

private func shapeDef(friction: Float = 0.6, restitution: Float = 0, rollingResistance: Float = 0, hitEvents: Bool = false) -> b2ShapeDef {
    var def = b2DefaultShapeDef()
    def.material.friction = friction
    def.material.restitution = restitution
    def.material.rollingResistance = rollingResistance
    def.enableHitEvents = hitEvents
    return def
}

/// Three columns of ten boxes on the ground.
private func boxStackScenario<API: StepAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    let ground = api.createBody(r.worldId, b2DefaultBodyDef())
    _ = api.createPolygon(ground, shapeDef(), b2MakeBox(20, 1))
    var bodies = [ground]
    for column in 0 ..< 3 {
        for row in 0 ..< 10 {
            var def = b2DefaultBodyDef()
            def.type = b2_dynamicBody
            def.position = b2Vec2(x: Float(column) * 3 - 3 + 0.01 * Float(row), y: 1.5 + Float(row))
            let body = api.createBody(r.worldId, def)
            _ = api.createPolygon(body, shapeDef(), b2MakeBox(0.5, 0.5))
            bodies.append(body)
        }
    }
    for step in 0 ..< 120 {
        api.step(r.worldId, 1.0 / 60.0, 4)
        recordStep(api, r, step, bodies)
    }
    api.destroyWorld(r.worldId)
    return r
}

/// Boxes, rounded boxes, offset boxes and circles dropped in a pile, some
/// bouncy, some rolling, some with hit events.
private func mixedPileScenario<API: StepAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    let ground = api.createBody(r.worldId, b2DefaultBodyDef())
    _ = api.createPolygon(ground, shapeDef(), b2MakeBox(20, 1))
    _ = api.createPolygon(ground, shapeDef(), b2MakeOffsetBox(1, 10, b2Vec2(x: -10, y: 10), b2Rot_identity))
    _ = api.createPolygon(ground, shapeDef(), b2MakeOffsetBox(1, 10, b2Vec2(x: 10, y: 10), b2Rot_identity))
    var bodies = [ground]
    var random = Random(seed: 7)
    for i in 0 ..< 60 {
        var def = b2DefaultBodyDef()
        def.type = b2_dynamicBody
        def.position = b2Vec2(x: Float(i % 10) * 1.6 - 7.2 + random.float(-0.2 ... 0.2), y: 2 + Float(i / 10) * 1.6)
        def.rotation = b2MakeRot(random.float(-1 ... 1))
        let body = api.createBody(r.worldId, def)
        let material = shapeDef(
            friction: random.float(0.1 ... 0.9),
            restitution: i % 7 == 0 ? 0.6 : 0,
            rollingResistance: i % 5 == 0 ? 0.05 : 0,
            hitEvents: i % 3 == 0
        )
        switch i % 4 {
        case 0: _ = api.createPolygon(body, material, b2MakeBox(0.5, 0.35))
        case 1: _ = api.createCircle(body, material, b2Circle(center: b2Vec2(), radius: 0.45))
        case 2: _ = api.createPolygon(body, material, b2MakeRoundedBox(0.4, 0.25, 0.1))
        default: _ = api.createPolygon(body, material, b2MakeOffsetBox(0.3, 0.6, b2Vec2(x: 0.1, y: 0), b2MakeRot(0.3)))
        }
        bodies.append(body)
    }
    for step in 0 ..< 180 {
        api.step(r.worldId, 1.0 / 60.0, 4)
        recordStep(api, r, step, bodies)
    }
    api.destroyWorld(r.worldId)
    return r
}

/// Thirty circles on one dynamic plank: more contacts on one body than the
/// graph has colors, so some solve in the overflow.
private func overflowScenario<API: StepAPI>(_ api: API.Type) -> Record {
    let r = Record()
    r.worldId = api.createWorld(gravity: b2Vec2(x: 0, y: -10))
    let ground = api.createBody(r.worldId, b2DefaultBodyDef())
    _ = api.createPolygon(ground, shapeDef(), b2MakeBox(40, 1))
    var plankDef = b2DefaultBodyDef()
    plankDef.type = b2_dynamicBody
    plankDef.position = b2Vec2(x: 0, y: 1.5)
    let plank = api.createBody(r.worldId, plankDef)
    _ = api.createPolygon(plank, shapeDef(), b2MakeBox(16, 0.5))
    var bodies = [ground, plank]
    for i in 0 ..< 30 {
        var def = b2DefaultBodyDef()
        def.type = b2_dynamicBody
        def.position = b2Vec2(x: Float(i) - 14.5, y: 2.5)
        let body = api.createBody(r.worldId, def)
        _ = api.createCircle(body, shapeDef(restitution: i % 4 == 0 ? 0.5 : 0, hitEvents: true), b2Circle(center: b2Vec2(), radius: 0.5))
        bodies.append(body)
    }
    for step in 0 ..< 90 {
        api.step(r.worldId, 1.0 / 60.0, 4)
        recordStep(api, r, step, bodies)
    }
    api.destroyWorld(r.worldId)
    return r
}

extension WorldSuites {

@Suite struct ContactSolverOracleTests {

    @Test() func boxStackIsBox2Ds() {
        expectSameAsBox2D(boxStackScenario(Ours.self), boxStackScenario(Theirs.self))
    }

    @Test() func mixedPileIsBox2Ds() {
        expectSameAsBox2D(mixedPileScenario(Ours.self), mixedPileScenario(Theirs.self))
    }

    @Test() func overflowIsBox2Ds() {
        expectSameAsBox2D(overflowScenario(Ours.self), overflowScenario(Theirs.self))
    }
}
}
