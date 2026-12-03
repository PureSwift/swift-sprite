//
//  ContactSolverWide.swift
//  Physics2D
//
//  Box2D's contact_solver_wide.inl, built 4 wide as contact_solver_w4.c
//  builds it: the contact solver for the graph colors, four contacts at a
//  time. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  `b2FloatW` is the portable branch's struct of four floats, every
//  operation lane by lane. Box2D's arm64 library runs the NEON branch, and
//  where the two could give different bits this follows NEON:
//
//  - `b2MinW` and `b2MaxW` are AArch64's FMIN and FMAX (`vminq_f32`,
//    `vmaxq_f32`): a NaN in either lane gives a NaN, and -0 is less than
//    +0. The portable `a <= b ? a : b` and `a >= b ? a : b` differ on both.
//  - `b2SymClampW` is NEON's `max(-b, min(a, b))`, not the portable
//    `b2ClampFloat(a, -b, b)`, which differs on signed zeros and NaNs.
//
//  Everything else gives NEON's bits as written: negation flips the sign
//  bit (`vnegq_f32`), the multiply-adds are a multiply then an add
//  (`vaddq_f32(a, vmulq_f32(b, c))`, never `vmlaq_f32` or `vfmaq_f32`),
//  division is IEEE division (`vdivq_f32`, no reciprocal estimate), and a
//  mask is consumed only by a blend, an and or an any-true test, so the
//  portable 1.0 and 0.0 lanes select what NEON's all-ones and zero lanes do.
//
//  The C names its types through `B2_WIDE` (`b2FloatW4`, ...); this keeps
//  the names the source reads by, and suffixes the functions with `W4` as
//  the 4-wide build's symbols are.
//

/// The width of the wide solver: Box2D's `B2_SIMD_WIDTH` in the 4-wide build.
let B2_SIMD_WIDTH: Int32 = 4

/// `B2_SIMD_SHIFT` of the 4-wide build.
let B2_SIMD_SHIFT: Int32 = 2

// MARK: Wide float

/// wide float holds 4 numbers
struct b2FloatW {
    var x: Float = 0, y: Float = 0, z: Float = 0, w: Float = 0

    @inline(__always)
    init(x: Float = 0, y: Float = 0, z: Float = 0, w: Float = 0) {
        self.x = x
        self.y = y
        self.z = z
        self.w = w
    }

    /// A lane, as C reads a wide float through a `float*`.
    subscript(lane: Int32) -> Float {
        @inline(__always) get {
            switch lane {
            case 0: return x
            case 1: return y
            case 2: return z
            default: return w
            }
        }
        @inline(__always) set {
            switch lane {
            case 0: x = newValue
            case 1: y = newValue
            case 2: z = newValue
            default: w = newValue
            }
        }
    }
}

/// Wide vec2
struct b2Vec2W {
    var X = b2FloatW(), Y = b2FloatW()
}

/// Wide rotation
struct b2RotW {
    var C = b2FloatW(), S = b2FloatW()
}

/// C's `int indexA[B2_SIMD_WIDTH]`.
struct b2IndexW {
    var storage: (Int32, Int32, Int32, Int32) = (0, 0, 0, 0)

    subscript(lane: Int32) -> Int32 {
        @inline(__always) get {
            switch lane {
            case 0: return storage.0
            case 1: return storage.1
            case 2: return storage.2
            default: return storage.3
            }
        }
        @inline(__always) set {
            switch lane {
            case 0: storage.0 = newValue
            case 1: storage.1 = newValue
            case 2: storage.2 = newValue
            default: storage.3 = newValue
            }
        }
    }
}

/// AArch64's FMIN, which `vminq_f32` is: a NaN operand gives a NaN, the
/// first one quieted if either is signaling, and -0 is less than +0.
@inline(__always)
func b2NeonMin(_ a: Float, _ b: Float) -> Float {
    if a.isNaN || b.isNaN {
        return b2NeonNaN(a, b)
    }
    if a == b {
        // Equal and different bits only for zeros of opposite signs.
        return a.sign == .minus ? a : b
    }
    return a < b ? a : b
}

/// AArch64's FMAX, which `vmaxq_f32` is: a NaN operand gives a NaN, and +0
/// is greater than -0.
@inline(__always)
func b2NeonMax(_ a: Float, _ b: Float) -> Float {
    if a.isNaN || b.isNaN {
        return b2NeonNaN(a, b)
    }
    if a == b {
        return a.sign == .minus ? b : a
    }
    return a > b ? a : b
}

/// AArch64's FPProcessNaNs, with default NaN off as on Apple platforms and
/// Linux: a signaling NaN first, quieted, then a quiet one, first operand
/// first.
@inline(__always)
func b2NeonNaN(_ a: Float, _ b: Float) -> Float {
    let quietBit: UInt32 = 0x0040_0000
    if a.isSignalingNaN {
        return Float(bitPattern: a.bitPattern | quietBit)
    }
    if b.isSignalingNaN {
        return Float(bitPattern: b.bitPattern | quietBit)
    }
    return a.isNaN ? a : b
}

@inline(__always)
func b2ZeroW() -> b2FloatW {
    b2FloatW(x: 0.0, y: 0.0, z: 0.0, w: 0.0)
}

@inline(__always)
func b2SplatW(_ scalar: Float) -> b2FloatW {
    b2FloatW(x: scalar, y: scalar, z: scalar, w: scalar)
}

@inline(__always)
func b2SetW(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> b2FloatW {
    b2FloatW(x: a, y: b, z: c, w: d)
}

@inline(__always)
func b2NegW(_ a: b2FloatW) -> b2FloatW {
    b2FloatW(x: -a.x, y: -a.y, z: -a.z, w: -a.w)
}

@inline(__always)
func b2AddW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    b2FloatW(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z, w: a.w + b.w)
}

@inline(__always)
func b2SubW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    b2FloatW(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z, w: a.w - b.w)
}

@inline(__always)
func b2MulW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    b2FloatW(x: a.x * b.x, y: a.y * b.y, z: a.z * b.z, w: a.w * b.w)
}

@inline(__always)
func b2DivW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    b2FloatW(x: a.x / b.x, y: a.y / b.y, z: a.z / b.z, w: a.w / b.w)
}

/// a + b * c, the multiply rounded before the add.
@inline(__always)
func b2MulAddW(_ a: b2FloatW, _ b: b2FloatW, _ c: b2FloatW) -> b2FloatW {
    b2FloatW(x: a.x + b.x * c.x, y: a.y + b.y * c.y, z: a.z + b.z * c.z, w: a.w + b.w * c.w)
}

/// a - b * c, the multiply rounded before the subtract.
@inline(__always)
func b2MulSubW(_ a: b2FloatW, _ b: b2FloatW, _ c: b2FloatW) -> b2FloatW {
    b2FloatW(x: a.x - b.x * c.x, y: a.y - b.y * c.y, z: a.z - b.z * c.z, w: a.w - b.w * c.w)
}

/// NEON's `vminq_f32`, lane by lane.
@inline(__always)
func b2MinW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    var r = b2FloatW()
    r.x = b2NeonMin(a.x, b.x)
    r.y = b2NeonMin(a.y, b.y)
    r.z = b2NeonMin(a.z, b.z)
    r.w = b2NeonMin(a.w, b.w)
    return r
}

/// NEON's `vmaxq_f32`, lane by lane.
@inline(__always)
func b2MaxW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    var r = b2FloatW()
    r.x = b2NeonMax(a.x, b.x)
    r.y = b2NeonMax(a.y, b.y)
    r.z = b2NeonMax(a.z, b.z)
    r.w = b2NeonMax(a.w, b.w)
    return r
}

/// a = clamp(a, -b, b), as NEON computes it: max(-b, min(a, b)).
@inline(__always)
func b2SymClampW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    let nb = b2NegW(b)
    return b2MaxW(nb, b2MinW(a, b))
}

@inline(__always)
func b2AndW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    var r = b2FloatW()
    r.x = a.x != 0.0 && b.x != 0.0 ? 1.0 : 0.0
    r.y = a.y != 0.0 && b.y != 0.0 ? 1.0 : 0.0
    r.z = a.z != 0.0 && b.z != 0.0 ? 1.0 : 0.0
    r.w = a.w != 0.0 && b.w != 0.0 ? 1.0 : 0.0
    return r
}

@inline(__always)
func b2GreaterThanW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    var r = b2FloatW()
    r.x = a.x > b.x ? 1.0 : 0.0
    r.y = a.y > b.y ? 1.0 : 0.0
    r.z = a.z > b.z ? 1.0 : 0.0
    r.w = a.w > b.w ? 1.0 : 0.0
    return r
}

@inline(__always)
func b2LessThanW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    var r = b2FloatW()
    r.x = a.x < b.x ? 1.0 : 0.0
    r.y = a.y < b.y ? 1.0 : 0.0
    r.z = a.z < b.z ? 1.0 : 0.0
    r.w = a.w < b.w ? 1.0 : 0.0
    return r
}

@inline(__always)
func b2AnyTrueW(_ mask: b2FloatW) -> Bool {
    mask.x != 0.0 || mask.y != 0.0 || mask.z != 0.0 || mask.w != 0.0
}

@inline(__always)
func b2AllZeroW(_ a: b2FloatW) -> Bool {
    a.x == 0.0 && a.y == 0.0 && a.z == 0.0 && a.w == 0.0
}

@inline(__always)
func b2LoadU(_ data: UnsafePointer<Float>) -> b2FloatW {
    b2FloatW(x: data[0], y: data[1], z: data[2], w: data[3])
}

@inline(__always)
func b2StoreW(_ data: UnsafeMutablePointer<Float>, _ a: b2FloatW) {
    data[0] = a.x
    data[1] = a.y
    data[2] = a.z
    data[3] = a.w
}

/// component-wise returns mask ? b : a
@inline(__always)
func b2BlendW(_ a: b2FloatW, _ b: b2FloatW, _ mask: b2FloatW) -> b2FloatW {
    var r = b2FloatW()
    r.x = mask.x != 0.0 ? b.x : a.x
    r.y = mask.y != 0.0 ? b.y : a.y
    r.z = mask.z != 0.0 ? b.z : a.z
    r.w = mask.w != 0.0 ? b.w : a.w
    return r
}

@inline(__always)
func b2UnpackLoW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    b2FloatW(x: a.x, y: b.x, z: a.y, w: b.y)
}

@inline(__always)
func b2UnpackHiW(_ a: b2FloatW, _ b: b2FloatW) -> b2FloatW {
    b2FloatW(x: a.z, y: b.z, z: a.w, w: b.w)
}

@inline(__always)
func b2SoftMaskW(_ indexA: b2IndexW, _ indexB: b2IndexW) -> b2FloatW {
    var r = b2FloatW()
    r.x = indexA[0] == 0 || indexB[0] == 0 ? 1.0 : 0.0
    r.y = indexA[1] == 0 || indexB[1] == 0 ? 1.0 : 0.0
    r.z = indexA[2] == 0 || indexB[2] == 0 ? 1.0 : 0.0
    r.w = indexA[3] == 0 || indexB[3] == 0 ? 1.0 : 0.0
    return r
}

/// a - b
@inline(__always)
func b2SubVW(_ a: b2Vec2W, _ b: b2Vec2W) -> b2Vec2W {
    b2Vec2W(X: b2SubW(a.X, b.X), Y: b2SubW(a.Y, b.Y))
}

@inline(__always)
func b2RightPerpW(_ a: b2Vec2W) -> b2Vec2W {
    b2Vec2W(X: a.Y, Y: b2NegW(a.X))
}

@inline(__always)
func b2DotW(_ a: b2Vec2W, _ b: b2Vec2W) -> b2FloatW {
    b2AddW(b2MulW(a.X, b.X), b2MulW(a.Y, b.Y))
}

@inline(__always)
func b2CrossW(_ a: b2Vec2W, _ b: b2Vec2W) -> b2FloatW {
    b2SubW(b2MulW(a.X, b.Y), b2MulW(a.Y, b.X))
}

@inline(__always)
func b2RotateVectorW(_ q: b2RotW, _ v: b2Vec2W) -> b2Vec2W {
    b2Vec2W(X: b2SubW(b2MulW(q.C, v.X), b2MulW(q.S, v.Y)), Y: b2AddW(b2MulW(q.S, v.X), b2MulW(q.C, v.Y)))
}

// MARK: Wide constraint

// Soft contact constraints with sub-stepping support.
// Uses fixed anchors for Jacobians for better behavior on rolling shapes (circles & capsules).
// http://mmacklin.com/smallsteps.pdf
// https://box2d.org/files/ErinCatto_SoftConstraints_GDC2011.pdf

struct b2ContactConstraintWide {
    // Read common
    var indexA = b2IndexW()
    var indexB = b2IndexW()

    var invMassA = b2FloatW(), invMassB = b2FloatW()
    var invIA = b2FloatW(), invIB = b2FloatW()
    var normal = b2Vec2W()
    var anchorA1 = b2Vec2W(), anchorB1 = b2Vec2W()
    var anchorA2 = b2Vec2W(), anchorB2 = b2Vec2W()
    var normalMass1 = b2FloatW(), normalMass2 = b2FloatW()
    var baseSeparation1 = b2FloatW()
    var baseSeparation2 = b2FloatW()

    // Write in push and solve
    var normalImpulse1 = b2FloatW(), normalImpulse2 = b2FloatW()
    var totalNormalImpulse1 = b2FloatW(), totalNormalImpulse2 = b2FloatW()

    // Write in solve
    var tangentImpulse1 = b2FloatW(), tangentImpulse2 = b2FloatW()
    var rollingImpulse = b2FloatW()

    // Read in solve
    var friction = b2FloatW()
    var tangentSpeed = b2FloatW()
    var rollingResistance = b2FloatW()
    var tangentMass1 = b2FloatW(), tangentMass2 = b2FloatW()
    var restitution = b2FloatW()
    var relativeVelocity1 = b2FloatW(), relativeVelocity2 = b2FloatW()
    var restitutionImpulse1 = b2FloatW(), restitutionImpulse2 = b2FloatW()
}

func b2GetWideContactConstraintByteCountW4() -> Int32 {
    Int32(MemoryLayout<b2ContactConstraintWide>.size)
}

/// Wide version of b2BodyState.
struct b2BodyStateW {
    var v = b2Vec2W()
    var w = b2FloatW()
    var flags = b2FloatW()
    var dp = b2Vec2W()
    var dq = b2RotW()
}

// MARK: Gather and scatter

/// This is a load and transpose
@inline(__always)
func b2GatherBodies(_ states: UnsafePointer<b2BodyState>?, _ indices: b2IndexW) -> b2BodyStateW {
    B2_VALIDATE(indices[0] >= 0 && indices[1] >= 0 && indices[2] >= 0 && indices[3] >= 0)

    let identity = b2_identityBodyState

    // zero means null
    let i1 = indices[0] - 1
    let i2 = indices[1] - 1
    let i3 = indices[2] - 1
    let i4 = indices[3] - 1

    let s1 = i1 == B2_NULL_INDEX ? identity : states![Int(i1)]
    let s2 = i2 == B2_NULL_INDEX ? identity : states![Int(i2)]
    let s3 = i3 == B2_NULL_INDEX ? identity : states![Int(i3)]
    let s4 = i4 == B2_NULL_INDEX ? identity : states![Int(i4)]

    var simdBody = b2BodyStateW()
    simdBody.v.X = b2FloatW(x: s1.linearVelocity.x, y: s2.linearVelocity.x, z: s3.linearVelocity.x, w: s4.linearVelocity.x)
    simdBody.v.Y = b2FloatW(x: s1.linearVelocity.y, y: s2.linearVelocity.y, z: s3.linearVelocity.y, w: s4.linearVelocity.y)
    simdBody.w = b2FloatW(x: s1.angularVelocity, y: s2.angularVelocity, z: s3.angularVelocity, w: s4.angularVelocity)
    simdBody.flags = b2FloatW(x: Float(s1.flags), y: Float(s2.flags), z: Float(s3.flags), w: Float(s4.flags))
    simdBody.dp.X = b2FloatW(x: s1.deltaPosition.x, y: s2.deltaPosition.x, z: s3.deltaPosition.x, w: s4.deltaPosition.x)
    simdBody.dp.Y = b2FloatW(x: s1.deltaPosition.y, y: s2.deltaPosition.y, z: s3.deltaPosition.y, w: s4.deltaPosition.y)
    simdBody.dq.C = b2FloatW(x: s1.deltaRotation.c, y: s2.deltaRotation.c, z: s3.deltaRotation.c, w: s4.deltaRotation.c)
    simdBody.dq.S = b2FloatW(x: s1.deltaRotation.s, y: s2.deltaRotation.s, z: s3.deltaRotation.s, w: s4.deltaRotation.s)

    return simdBody
}

/// This writes only the velocities back to the solver bodies
@inline(__always)
func b2ScatterBodies(_ states: UnsafeMutablePointer<b2BodyState>?, _ indices: b2IndexW, _ simdBody: b2BodyStateW) {
    B2_VALIDATE(indices[0] >= 0 && indices[1] >= 0 && indices[2] >= 0 && indices[3] >= 0)

    // zero means null
    let i1 = indices[0] - 1
    let i2 = indices[1] - 1
    let i3 = indices[2] - 1
    let i4 = indices[3] - 1

    if i1 != B2_NULL_INDEX && (states![Int(i1)].flags & b2_dynamicFlag) != 0 {
        let state = states! + i1
        state.pointee.linearVelocity.x = simdBody.v.X.x
        state.pointee.linearVelocity.y = simdBody.v.Y.x
        state.pointee.angularVelocity = simdBody.w.x
    }

    if i2 != B2_NULL_INDEX && (states![Int(i2)].flags & b2_dynamicFlag) != 0 {
        let state = states! + i2
        state.pointee.linearVelocity.x = simdBody.v.X.y
        state.pointee.linearVelocity.y = simdBody.v.Y.y
        state.pointee.angularVelocity = simdBody.w.y
    }

    if i3 != B2_NULL_INDEX && (states![Int(i3)].flags & b2_dynamicFlag) != 0 {
        let state = states! + i3
        state.pointee.linearVelocity.x = simdBody.v.X.z
        state.pointee.linearVelocity.y = simdBody.v.Y.z
        state.pointee.angularVelocity = simdBody.w.z
    }

    if i4 != B2_NULL_INDEX && (states![Int(i4)].flags & b2_dynamicFlag) != 0 {
        let state = states! + i4
        state.pointee.linearVelocity.x = simdBody.v.X.w
        state.pointee.linearVelocity.y = simdBody.v.Y.w
        state.pointee.angularVelocity = simdBody.w.w
    }
}

/// C's `static b2ContactSim b2_zeroContactSim = { 0 }`: the contact of an
/// empty lane. Only read: the prepare writes a lane's normal velocity only
/// when it has points.
nonisolated(unsafe) let b2_zeroContactSim: UnsafeMutablePointer<b2ContactSim> = {
    let sim = UnsafeMutablePointer<b2ContactSim>.allocate(capacity: 1)
    sim.initialize(to: b2ContactSim())
    return sim
}()

/// C's `b2ContactSim* contactLanes[B2_SIMD_WIDTH]`.
struct b2ContactSimLanes {
    var storage: (UnsafeMutablePointer<b2ContactSim>, UnsafeMutablePointer<b2ContactSim>,
                  UnsafeMutablePointer<b2ContactSim>, UnsafeMutablePointer<b2ContactSim>)

    @inline(__always)
    init(_ sim: UnsafeMutablePointer<b2ContactSim>) {
        storage = (sim, sim, sim, sim)
    }

    subscript(lane: Int32) -> UnsafeMutablePointer<b2ContactSim> {
        @inline(__always) get {
            switch lane {
            case 0: return storage.0
            case 1: return storage.1
            case 2: return storage.2
            default: return storage.3
            }
        }
        @inline(__always) set {
            switch lane {
            case 0: storage.0 = newValue
            case 1: storage.1 = newValue
            case 2: storage.2 = newValue
            default: storage.3 = newValue
            }
        }
    }
}

/// `B2_GATHER_LANES( wide, scalar )`: a field of each lane's contact.
@inline(__always)
private func b2GatherLanes(_ contactLanes: b2ContactSimLanes, _ scalar: (UnsafeMutablePointer<b2ContactSim>) -> Float) -> b2FloatW {
    b2SetW(scalar(contactLanes[0]), scalar(contactLanes[1]), scalar(contactLanes[2]), scalar(contactLanes[3]))
}

/// `b2LoadU( (float*)( contactLanes[lane]->manifold.points + index ) + 0 )`:
/// a manifold point's first four floats, its anchors.
@inline(__always)
private func b2LoadPointLoW(_ contactSim: UnsafeMutablePointer<b2ContactSim>, _ index: Int32) -> b2FloatW {
    let mp = contactSim.pointee.manifold.points[index]
    return b2SetW(mp.anchorA.x, mp.anchorA.y, mp.anchorB.x, mp.anchorB.y)
}

/// `b2LoadU( (float*)( contactLanes[lane]->manifold.points + index ) + 4 )`:
/// the next four floats, separation, normal impulse, tangent impulse and
/// total normal impulse.
@inline(__always)
private func b2LoadPointHiW(_ contactSim: UnsafeMutablePointer<b2ContactSim>, _ index: Int32) -> b2FloatW {
    let mp = contactSim.pointee.manifold.points[index]
    return b2SetW(mp.separation, mp.normalImpulse, mp.tangentImpulse, mp.totalNormalImpulse)
}

// MARK: Solver

/// Prepare wide contact constraints.
/// Potential optimization: for SSE2 load 4 manifold points and transpose, like the body gather/scatter.
/// I would need to reorder the manifold point so that constraint data comes first.
func b2PrepareContacts_WideW4(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    let world = context.pointee.world!
    let states = context.pointee.states
    let spans = context.pointee.contactPrepareSpans!
    let wideBase = context.pointee.wideContactConstraints?.assumingMemoryBound(to: b2ContactConstraintWide.self)

    #if DEBUG
    // B2_ENABLE_VALIDATION
    let bodies = world.pointee.bodies.data
    #endif

    let zeroW = b2ZeroW()
    let oneW = b2SplatW(1.0)
    let warmStartScale = world.pointee.enableWarmStarting ? oneW : zeroW
    var anyRestitution = false

    var wideIndex = block.startIndex
    let endWideIndex = block.startIndex + Int32(block.count)

    // Find color for start index. Linear search but fast.
    var colorIndex: Int32 = 0
    while spans[Int(colorIndex + 1)].start <= wideIndex {
        colorIndex += 1
    }

    // Loop over block
    while wideIndex < endWideIndex {
        let colorWideStart = spans[Int(colorIndex)].start
        let colorWideEndIndex = b2MinInt(spans[Int(colorIndex + 1)].start, endWideIndex)
        let colorContactCount = spans[Int(colorIndex)].count
        let contactSims = spans[Int(colorIndex)].contacts

        #if DEBUG
        // B2_ENABLE_VALIDATION
        let expectedWide = colorContactCount > 0 ? ((colorContactCount - 1) >> B2_SIMD_SHIFT) + 1 : 0
        B2_ASSERT(spans[Int(colorIndex + 1)].start - spans[Int(colorIndex)].start == expectedWide)
        #endif

        // Loop over color
        while wideIndex < colorWideEndIndex {
            defer { wideIndex += 1 }
            let cw = wideBase! + wideIndex
            let localWideIndex = wideIndex - colorWideStart

            var contactLanes = b2ContactSimLanes(b2_zeroContactSim)
            var hitEvents: UInt32 = 0

            var laneIndex: Int32 = 0
            while laneIndex < B2_SIMD_WIDTH {
                defer { laneIndex += 1 }
                let contactIndex = B2_SIMD_WIDTH * localWideIndex + laneIndex
                if contactIndex < colorContactCount {
                    let c = contactSims! + contactIndex
                    contactLanes[laneIndex] = c

                    // index base-1
                    cw.pointee.indexA[laneIndex] = b2DecodeAwakeIndex(c.pointee.encodedBodySimA) + 1
                    cw.pointee.indexB[laneIndex] = b2DecodeAwakeIndex(c.pointee.encodedBodySimB) + 1
                    hitEvents |= (c.pointee.simFlags & b2_simEnableHitEvent)

                    #if DEBUG
                    // B2_ENABLE_VALIDATION
                    let bodyA = bodies! + c.pointee.bodyIdA
                    let bodyB = bodies! + c.pointee.bodyIdB
                    B2_ASSERT(c.pointee.encodedBodySimA == b2EncodeBodySimIndex(bodyA))
                    B2_ASSERT(c.pointee.encodedBodySimB == b2EncodeBodySimIndex(bodyB))
                    #endif
                } else {
                    contactLanes[laneIndex] = b2_zeroContactSim
                }
            }

            cw.pointee.invMassA = b2GatherLanes(contactLanes) { $0.pointee.invMassA }
            cw.pointee.invMassB = b2GatherLanes(contactLanes) { $0.pointee.invMassB }
            cw.pointee.invIA = b2GatherLanes(contactLanes) { $0.pointee.invIA }
            cw.pointee.invIB = b2GatherLanes(contactLanes) { $0.pointee.invIB }
            cw.pointee.normal.X = b2GatherLanes(contactLanes) { $0.pointee.manifold.normal.x }
            cw.pointee.normal.Y = b2GatherLanes(contactLanes) { $0.pointee.manifold.normal.y }
            cw.pointee.friction = b2GatherLanes(contactLanes) { $0.pointee.friction }
            cw.pointee.tangentSpeed = b2GatherLanes(contactLanes) { $0.pointee.tangentSpeed }
            cw.pointee.rollingResistance = b2GatherLanes(contactLanes) { $0.pointee.rollingResistance }
            cw.pointee.rollingImpulse = b2GatherLanes(contactLanes) { $0.pointee.manifold.rollingImpulse }
            cw.pointee.rollingImpulse = b2MulW(warmStartScale, cw.pointee.rollingImpulse)

            cw.pointee.restitution = b2GatherLanes(contactLanes) { $0.pointee.restitution }

            let tangent = b2RightPerpW(cw.pointee.normal)

            let pointCounts = b2SetW(Float(contactLanes[0].pointee.manifold.pointCount), Float(contactLanes[1].pointee.manifold.pointCount),
                                     Float(contactLanes[2].pointee.manifold.pointCount), Float(contactLanes[3].pointee.manifold.pointCount))
            let twoPointMask = b2GreaterThanW(pointCounts, oneW)

            do {
                // Optimized transpose gather. Similar to b2GatherBodies.
                let m1a = b2LoadPointLoW(contactLanes[0], 0)
                let m1b = b2LoadPointHiW(contactLanes[0], 0)
                let m2a = b2LoadPointLoW(contactLanes[1], 0)
                let m2b = b2LoadPointHiW(contactLanes[1], 0)
                let m3a = b2LoadPointLoW(contactLanes[2], 0)
                let m3b = b2LoadPointHiW(contactLanes[2], 0)
                let m4a = b2LoadPointLoW(contactLanes[3], 0)
                let m4b = b2LoadPointHiW(contactLanes[3], 0)

                let t1a = b2UnpackLoW(m1a, m3a)
                let t2a = b2UnpackLoW(m2a, m4a)
                let t3a = b2UnpackHiW(m1a, m3a)
                let t4a = b2UnpackHiW(m2a, m4a)
                let t1b = b2UnpackLoW(m1b, m3b)
                let t2b = b2UnpackLoW(m2b, m4b)
                let t3b = b2UnpackHiW(m1b, m3b)
                let t4b = b2UnpackHiW(m2b, m4b)

                cw.pointee.anchorA1.X = b2UnpackLoW(t1a, t2a)
                cw.pointee.anchorA1.Y = b2UnpackHiW(t1a, t2a)
                cw.pointee.anchorB1.X = b2UnpackLoW(t3a, t4a)
                cw.pointee.anchorB1.Y = b2UnpackHiW(t3a, t4a)
                cw.pointee.baseSeparation1 = b2UnpackLoW(t1b, t2b)
                cw.pointee.normalImpulse1 = b2UnpackHiW(t1b, t2b)
                cw.pointee.tangentImpulse1 = b2UnpackLoW(t3b, t4b)

                // separation1 = cw->baseSeparation1;

                let offset = b2DotW(b2SubVW(cw.pointee.anchorB1, cw.pointee.anchorA1), cw.pointee.normal)
                cw.pointee.baseSeparation1 = b2SubW(cw.pointee.baseSeparation1, offset)
                cw.pointee.normalImpulse1 = b2MulW(warmStartScale, cw.pointee.normalImpulse1)
                cw.pointee.tangentImpulse1 = b2MulW(warmStartScale, cw.pointee.tangentImpulse1)
                cw.pointee.totalNormalImpulse1 = zeroW
                cw.pointee.relativeVelocity1 = zeroW
                cw.pointee.restitutionImpulse1 = zeroW

                // Effective mass along normal.
                do {
                    let rnA = b2CrossW(cw.pointee.anchorA1, cw.pointee.normal)
                    let rnB = b2CrossW(cw.pointee.anchorB1, cw.pointee.normal)
                    var k = b2AddW(cw.pointee.invMassA, cw.pointee.invMassB)
                    k = b2MulAddW(k, cw.pointee.invIA, b2MulW(rnA, rnA))
                    k = b2MulAddW(k, cw.pointee.invIB, b2MulW(rnB, rnB))
                    let test = b2GreaterThanW(k, b2ZeroW())
                    cw.pointee.normalMass1 = b2BlendW(b2ZeroW(), b2DivW(oneW, k), test)
                }

                // Effective mass along tangent.
                do {
                    let rtA = b2CrossW(cw.pointee.anchorA1, tangent)
                    let rtB = b2CrossW(cw.pointee.anchorB1, tangent)
                    var k = b2AddW(cw.pointee.invMassA, cw.pointee.invMassB)
                    k = b2MulAddW(k, cw.pointee.invIA, b2MulW(rtA, rtA))
                    k = b2MulAddW(k, cw.pointee.invIB, b2MulW(rtB, rtB))
                    let test = b2GreaterThanW(k, b2ZeroW())
                    cw.pointee.tangentMass1 = b2BlendW(b2ZeroW(), b2DivW(oneW, k), test)
                }
            }

            do {
                let m1a = b2LoadPointLoW(contactLanes[0], 1)
                let m1b = b2LoadPointHiW(contactLanes[0], 1)
                let m2a = b2LoadPointLoW(contactLanes[1], 1)
                let m2b = b2LoadPointHiW(contactLanes[1], 1)
                let m3a = b2LoadPointLoW(contactLanes[2], 1)
                let m3b = b2LoadPointHiW(contactLanes[2], 1)
                let m4a = b2LoadPointLoW(contactLanes[3], 1)
                let m4b = b2LoadPointHiW(contactLanes[3], 1)

                let t1a = b2UnpackLoW(m1a, m3a)
                let t2a = b2UnpackLoW(m2a, m4a)
                let t3a = b2UnpackHiW(m1a, m3a)
                let t4a = b2UnpackHiW(m2a, m4a)
                let t1b = b2UnpackLoW(m1b, m3b)
                let t2b = b2UnpackLoW(m2b, m4b)
                let t3b = b2UnpackHiW(m1b, m3b)
                let t4b = b2UnpackHiW(m2b, m4b)

                cw.pointee.anchorA2.X = b2UnpackLoW(t1a, t2a)
                cw.pointee.anchorA2.Y = b2UnpackHiW(t1a, t2a)
                cw.pointee.anchorB2.X = b2UnpackLoW(t3a, t4a)
                cw.pointee.anchorB2.Y = b2UnpackHiW(t3a, t4a)
                cw.pointee.baseSeparation2 = b2UnpackLoW(t1b, t2b)
                cw.pointee.normalImpulse2 = b2UnpackHiW(t1b, t2b)
                cw.pointee.tangentImpulse2 = b2UnpackLoW(t3b, t4b)

                // separation2 = cw->baseSeparation2;

                let offset = b2DotW(b2SubVW(cw.pointee.anchorB2, cw.pointee.anchorA2), cw.pointee.normal)
                cw.pointee.baseSeparation2 = b2SubW(cw.pointee.baseSeparation2, offset)
                cw.pointee.normalImpulse2 = b2MulW(warmStartScale, cw.pointee.normalImpulse2)
                cw.pointee.tangentImpulse2 = b2MulW(warmStartScale, cw.pointee.tangentImpulse2)
                cw.pointee.totalNormalImpulse2 = zeroW
                cw.pointee.relativeVelocity2 = zeroW
                cw.pointee.restitutionImpulse2 = zeroW

                // Effective mass along normal.
                do {
                    let rnA = b2CrossW(cw.pointee.anchorA2, cw.pointee.normal)
                    let rnB = b2CrossW(cw.pointee.anchorB2, cw.pointee.normal)
                    var k = b2AddW(cw.pointee.invMassA, cw.pointee.invMassB)
                    k = b2MulAddW(k, cw.pointee.invIA, b2MulW(rnA, rnA))
                    k = b2MulAddW(k, cw.pointee.invIB, b2MulW(rnB, rnB))
                    let test = b2GreaterThanW(k, b2ZeroW())
                    cw.pointee.normalMass2 = b2BlendW(b2ZeroW(), b2DivW(oneW, k), test)
                }

                // Effective mass along tangent.
                do {
                    let rtA = b2CrossW(cw.pointee.anchorA2, tangent)
                    let rtB = b2CrossW(cw.pointee.anchorB2, tangent)
                    var k = b2AddW(cw.pointee.invMassA, cw.pointee.invMassB)
                    k = b2MulAddW(k, cw.pointee.invIA, b2MulW(rtA, rtA))
                    k = b2MulAddW(k, cw.pointee.invIB, b2MulW(rtB, rtB))
                    let test = b2GreaterThanW(k, b2ZeroW())
                    cw.pointee.tangentMass2 = b2BlendW(b2ZeroW(), b2DivW(oneW, k), test)
                }

                // Zero effective mass on lanes that only have one point.
                cw.pointee.normalMass2 = b2BlendW(zeroW, cw.pointee.normalMass2, twoPointMask)
                cw.pointee.tangentMass2 = b2BlendW(zeroW, cw.pointee.tangentMass2, twoPointMask)
            }

            // Only sample contact point normal velocity if needed.
            let restitutionMask = b2GreaterThanW(cw.pointee.restitution, zeroW)
            let haveRestitution = b2AnyTrueW(restitutionMask)
            anyRestitution = anyRestitution || haveRestitution

            if (hitEvents & b2_simEnableHitEvent) != 0 || haveRestitution {
                let bA = b2GatherBodies(states, cw.pointee.indexA)
                let bB = b2GatherBodies(states, cw.pointee.indexB)

                do {
                    let rA = cw.pointee.anchorA1
                    let rB = cw.pointee.anchorB1

                    // Relative velocity at contact
                    let dvx = b2SubW(b2SubW(bB.v.X, b2MulW(bB.w, rB.Y)), b2SubW(bA.v.X, b2MulW(bA.w, rA.Y)))
                    let dvy = b2SubW(b2AddW(bB.v.Y, b2MulW(bB.w, rB.X)), b2AddW(bA.v.Y, b2MulW(bA.w, rA.X)))
                    let vn = b2AddW(b2MulW(dvx, cw.pointee.normal.X), b2MulW(dvy, cw.pointee.normal.Y))
                    cw.pointee.relativeVelocity1 = vn

                    let normalVelocities = vn

                    var lane: Int32 = 0
                    while lane < B2_SIMD_WIDTH {
                        defer { lane += 1 }
                        // Check the point count to avoid a race writing to b2_zeroContactSim.
                        if contactLanes[lane].pointee.manifold.pointCount > 0 {
                            contactLanes[lane].pointee.manifold.points[0].normalVelocity = normalVelocities[lane]
                        }
                    }
                }

                do {
                    let rA = cw.pointee.anchorA2
                    let rB = cw.pointee.anchorB2

                    // Relative velocity at contact
                    let dvx = b2SubW(b2SubW(bB.v.X, b2MulW(bB.w, rB.Y)), b2SubW(bA.v.X, b2MulW(bA.w, rA.Y)))
                    let dvy = b2SubW(b2AddW(bB.v.Y, b2MulW(bB.w, rB.X)), b2AddW(bA.v.Y, b2MulW(bA.w, rA.X)))
                    let vn = b2AddW(b2MulW(dvx, cw.pointee.normal.X), b2MulW(dvy, cw.pointee.normal.Y))
                    cw.pointee.relativeVelocity2 = vn

                    let normalVelocities = vn

                    var lane: Int32 = 0
                    while lane < B2_SIMD_WIDTH {
                        defer { lane += 1 }
                        if contactLanes[lane].pointee.manifold.pointCount > 1 {
                            contactLanes[lane].pointee.manifold.points[1].normalVelocity = normalVelocities[lane]
                        }
                    }
                }
            }
        }

        // Advance to next color
        colorIndex += 1
    }

    if anyRestitution {
        b2AtomicStoreInt(&context.pointee.anyRestitution, 1)
    }
}

func b2WarmStartContacts_WideW4(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    let states = context.pointee.states
    let colors = b2Address(of: &context.pointee.graph!.pointee.colors).base
    let constraints = colors[Int(block.colorIndex)].wideConstraints?.assumingMemoryBound(to: b2ContactConstraintWide.self)

    var i = block.startIndex
    while i < block.startIndex + Int32(block.count) {
        defer { i += 1 }
        let c = constraints! + i
        var bA = b2GatherBodies(states, c.pointee.indexA)
        var bB = b2GatherBodies(states, c.pointee.indexB)

        let tangentX = c.pointee.normal.Y
        let tangentY = b2SubW(b2ZeroW(), c.pointee.normal.X)

        do {
            // fixed anchors
            let rA = c.pointee.anchorA1
            let rB = c.pointee.anchorB1

            var P = b2Vec2W()
            P.X = b2AddW(b2MulW(c.pointee.normalImpulse1, c.pointee.normal.X), b2MulW(c.pointee.tangentImpulse1, tangentX))
            P.Y = b2AddW(b2MulW(c.pointee.normalImpulse1, c.pointee.normal.Y), b2MulW(c.pointee.tangentImpulse1, tangentY))
            bA.w = b2MulSubW(bA.w, c.pointee.invIA, b2CrossW(rA, P))
            bA.v.X = b2MulSubW(bA.v.X, c.pointee.invMassA, P.X)
            bA.v.Y = b2MulSubW(bA.v.Y, c.pointee.invMassA, P.Y)
            bB.w = b2MulAddW(bB.w, c.pointee.invIB, b2CrossW(rB, P))
            bB.v.X = b2MulAddW(bB.v.X, c.pointee.invMassB, P.X)
            bB.v.Y = b2MulAddW(bB.v.Y, c.pointee.invMassB, P.Y)

            c.pointee.totalNormalImpulse1 = b2AddW(c.pointee.totalNormalImpulse1, c.pointee.normalImpulse1)
        }

        do {
            // fixed anchors
            let rA = c.pointee.anchorA2
            let rB = c.pointee.anchorB2

            var P = b2Vec2W()
            P.X = b2AddW(b2MulW(c.pointee.normalImpulse2, c.pointee.normal.X), b2MulW(c.pointee.tangentImpulse2, tangentX))
            P.Y = b2AddW(b2MulW(c.pointee.normalImpulse2, c.pointee.normal.Y), b2MulW(c.pointee.tangentImpulse2, tangentY))
            bA.w = b2MulSubW(bA.w, c.pointee.invIA, b2CrossW(rA, P))
            bA.v.X = b2MulSubW(bA.v.X, c.pointee.invMassA, P.X)
            bA.v.Y = b2MulSubW(bA.v.Y, c.pointee.invMassA, P.Y)
            bB.w = b2MulAddW(bB.w, c.pointee.invIB, b2CrossW(rB, P))
            bB.v.X = b2MulAddW(bB.v.X, c.pointee.invMassB, P.X)
            bB.v.Y = b2MulAddW(bB.v.Y, c.pointee.invMassB, P.Y)

            c.pointee.totalNormalImpulse2 = b2AddW(c.pointee.totalNormalImpulse2, c.pointee.normalImpulse2)
        }

        bA.w = b2MulSubW(bA.w, c.pointee.invIA, c.pointee.rollingImpulse)
        bB.w = b2MulAddW(bB.w, c.pointee.invIB, c.pointee.rollingImpulse)

        b2ScatterBodies(states, c.pointee.indexA, bA)
        b2ScatterBodies(states, c.pointee.indexB, bB)
    }
}

func b2PushContacts_WideW4(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    let states = context.pointee.states
    let color = b2Address(of: &context.pointee.graph!.pointee.colors).base + Int32(block.colorIndex)
    let constraints = color.pointee.wideConstraints?.assumingMemoryBound(to: b2ContactConstraintWide.self)
    let inv_h = b2SplatW(context.pointee.inv_h)
    let contactSpeed = b2SplatW(-context.pointee.world!.pointee.contactSpeed)
    let oneW = b2SplatW(1.0)
    let zeroW = b2ZeroW()

    let dynamicBiasRate = b2SplatW(context.pointee.contactSoftness.massScale * context.pointee.contactSoftness.biasRate)
    let dynamicMassScale = b2SplatW(context.pointee.contactSoftness.massScale)
    let dynamicImpulseScale = b2SplatW(context.pointee.contactSoftness.impulseScale)
    let staticBiasRate = b2SplatW(context.pointee.staticSoftness.massScale * context.pointee.staticSoftness.biasRate)
    let staticMassScale = b2SplatW(context.pointee.staticSoftness.massScale)
    let staticImpulseScale = b2SplatW(context.pointee.staticSoftness.impulseScale)

    var wideIndex = block.startIndex
    while wideIndex < block.startIndex + Int32(block.count) {
        defer { wideIndex += 1 }
        let c = constraints! + wideIndex

        var bA = b2GatherBodies(states, c.pointee.indexA)
        var bB = b2GatherBodies(states, c.pointee.indexB)

        let softMask = b2SoftMaskW(c.pointee.indexA, c.pointee.indexB)
        let biasRate = b2BlendW(dynamicBiasRate, staticBiasRate, softMask)
        let massScale = b2BlendW(dynamicMassScale, staticMassScale, softMask)
        let impulseScale = b2BlendW(dynamicImpulseScale, staticImpulseScale, softMask)

        let normal = c.pointee.normal
        let dp = b2Vec2W(X: b2SubW(bB.dp.X, bA.dp.X), Y: b2SubW(bB.dp.Y, bA.dp.Y))

        let velocityBias1: b2FloatW, massScale1: b2FloatW, impulseScale1: b2FloatW
        do {
            // Moving anchors for current separation
            let rsA = b2RotateVectorW(bA.dq, c.pointee.anchorA1)
            let rsB = b2RotateVectorW(bB.dq, c.pointee.anchorB1)

            // compute current separation
            // this is subject to round-off error if the anchor is far from the body center of mass
            let ds = b2Vec2W(X: b2AddW(dp.X, b2SubW(rsB.X, rsA.X)), Y: b2AddW(dp.Y, b2SubW(rsB.Y, rsA.Y)))
            let s = b2AddW(b2DotW(normal, ds), c.pointee.baseSeparation1)

            // Apply speculative bias if separation is greater than zero, otherwise apply soft constraint bias
            // The contactSpeed is meant to limit stiffness, not increase it.
            let separated = b2GreaterThanW(s, zeroW)

            // Speculative bias - positive
            let specBias = b2MulW(s, inv_h)

            // Overlap bias - negative when overlapped
            let overlapBias = b2MaxW(b2MulW(biasRate, s), contactSpeed)

            // velocity bias = s > 0 ? spec : overlap
            velocityBias1 = b2BlendW(overlapBias, specBias, separated)

            massScale1 = b2BlendW(massScale, oneW, separated)
            impulseScale1 = b2BlendW(impulseScale, zeroW, separated)
        }

        let velocityBias2: b2FloatW, massScale2: b2FloatW, impulseScale2: b2FloatW
        do {
            let rsA = b2RotateVectorW(bA.dq, c.pointee.anchorA2)
            let rsB = b2RotateVectorW(bB.dq, c.pointee.anchorB2)

            let ds = b2Vec2W(X: b2AddW(dp.X, b2SubW(rsB.X, rsA.X)), Y: b2AddW(dp.Y, b2SubW(rsB.Y, rsA.Y)))
            let s = b2AddW(b2DotW(normal, ds), c.pointee.baseSeparation2)

            let separated = b2GreaterThanW(s, zeroW)
            let specBias = b2MulW(s, inv_h)
            let overlapBias = b2MaxW(b2MulW(biasRate, s), contactSpeed)
            velocityBias2 = b2BlendW(overlapBias, specBias, separated)

            massScale2 = b2BlendW(massScale, oneW, separated)
            impulseScale2 = b2BlendW(impulseScale, zeroW, separated)
        }

        let rnA1 = b2CrossW(c.pointee.anchorA1, normal)
        let rnB1 = b2CrossW(c.pointee.anchorB1, normal)
        let rnA2 = b2CrossW(c.pointee.anchorA2, normal)
        let rnB2 = b2CrossW(c.pointee.anchorB2, normal)

        let k21 = b2AddW(b2AddW(c.pointee.invMassA, c.pointee.invMassB),
                         b2AddW(b2MulW(b2MulW(c.pointee.invIA, rnA1), rnA2), b2MulW(b2MulW(c.pointee.invIB, rnB1), rnB2)))

        let dn = b2DotW(b2SubVW(bB.v, bA.v), normal)
        let vn1 = b2AddW(dn, b2SubW(b2MulW(bB.w, rnB1), b2MulW(bA.w, rnA1)))
        var vn2 = b2AddW(dn, b2SubW(b2MulW(bB.w, rnB2), b2MulW(bA.w, rnA2)))

        let negImpulse1 = b2AddW(b2MulW(c.pointee.normalMass1, b2AddW(b2MulW(massScale1, vn1), velocityBias1)),
                                 b2MulW(impulseScale1, c.pointee.normalImpulse1))
        let impulse1 = b2MaxW(b2NegW(negImpulse1), b2NegW(c.pointee.normalImpulse1))
        c.pointee.normalImpulse1 = b2AddW(c.pointee.normalImpulse1, impulse1)
        c.pointee.totalNormalImpulse1 = b2AddW(c.pointee.totalNormalImpulse1, impulse1)

        vn2 = b2MulAddW(vn2, k21, impulse1)

        let negImpulse2 = b2AddW(b2MulW(c.pointee.normalMass2, b2AddW(b2MulW(massScale2, vn2), velocityBias2)),
                                 b2MulW(impulseScale2, c.pointee.normalImpulse2))
        let impulse2 = b2MaxW(b2NegW(negImpulse2), b2NegW(c.pointee.normalImpulse2))
        c.pointee.normalImpulse2 = b2AddW(c.pointee.normalImpulse2, impulse2)
        c.pointee.totalNormalImpulse2 = b2AddW(c.pointee.totalNormalImpulse2, impulse2)

        let impulse = b2AddW(impulse1, impulse2)
        let Px = b2MulW(impulse, normal.X)
        let Py = b2MulW(impulse, normal.Y)
        let angularA = b2AddW(b2MulW(impulse1, rnA1), b2MulW(impulse2, rnA2))
        let angularB = b2AddW(b2MulW(impulse1, rnB1), b2MulW(impulse2, rnB2))

        bA.v.X = b2MulSubW(bA.v.X, c.pointee.invMassA, Px)
        bA.v.Y = b2MulSubW(bA.v.Y, c.pointee.invMassA, Py)
        bA.w = b2MulSubW(bA.w, c.pointee.invIA, angularA)

        bB.v.X = b2MulAddW(bB.v.X, c.pointee.invMassB, Px)
        bB.v.Y = b2MulAddW(bB.v.Y, c.pointee.invMassB, Py)
        bB.w = b2MulAddW(bB.w, c.pointee.invIB, angularB)

        b2ScatterBodies(states, c.pointee.indexA, bA)
        b2ScatterBodies(states, c.pointee.indexB, bB)
    }
}

/// Solve the normal constraint, friction, and rolling resistance.
func b2SolveContacts_WideW4(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    let states = context.pointee.states
    let color = b2Address(of: &context.pointee.graph!.pointee.colors).base + Int32(block.colorIndex)
    let constraints = color.pointee.wideConstraints?.assumingMemoryBound(to: b2ContactConstraintWide.self)
    let inv_h = b2SplatW(context.pointee.inv_h)
    let zeroW = b2ZeroW()

    var wideIndex = block.startIndex
    while wideIndex < block.startIndex + Int32(block.count) {
        defer { wideIndex += 1 }
        let c = constraints! + wideIndex

        var bA = b2GatherBodies(states, c.pointee.indexA)
        var bB = b2GatherBodies(states, c.pointee.indexB)

        let normal = c.pointee.normal
        let tangent = b2RightPerpW(normal)
        let dp = b2Vec2W(X: b2SubW(bB.dp.X, bA.dp.X), Y: b2SubW(bB.dp.Y, bA.dp.Y))

        let velocityBias1: b2FloatW, velocityBias2: b2FloatW
        do {
            // Moving anchors for current separation
            let rsA = b2RotateVectorW(bA.dq, c.pointee.anchorA1)
            let rsB = b2RotateVectorW(bB.dq, c.pointee.anchorB1)

            // compute current separation
            // this is subject to round-off error if the anchor is far from the body center of mass
            let ds = b2Vec2W(X: b2AddW(dp.X, b2SubW(rsB.X, rsA.X)), Y: b2AddW(dp.Y, b2SubW(rsB.Y, rsA.Y)))
            let s = b2AddW(b2DotW(normal, ds), c.pointee.baseSeparation1)

            // Speculative bias, positive if separated and zero if overlapped
            velocityBias1 = b2MaxW(zeroW, b2MulW(s, inv_h))
        }

        do {
            let rsA = b2RotateVectorW(bA.dq, c.pointee.anchorA2)
            let rsB = b2RotateVectorW(bB.dq, c.pointee.anchorB2)

            let ds = b2Vec2W(X: b2AddW(dp.X, b2SubW(rsB.X, rsA.X)), Y: b2AddW(dp.Y, b2SubW(rsB.Y, rsA.Y)))
            let s = b2AddW(b2DotW(normal, ds), c.pointee.baseSeparation2)

            velocityBias2 = b2MaxW(zeroW, b2MulW(s, inv_h))
        }

        let rnA1 = b2CrossW(c.pointee.anchorA1, normal)
        let rnB1 = b2CrossW(c.pointee.anchorB1, normal)
        let rnA2 = b2CrossW(c.pointee.anchorA2, normal)
        let rnB2 = b2CrossW(c.pointee.anchorB2, normal)
        let rtA1 = b2CrossW(c.pointee.anchorA1, tangent)
        let rtB1 = b2CrossW(c.pointee.anchorB1, tangent)
        let rtA2 = b2CrossW(c.pointee.anchorA2, tangent)
        let rtB2 = b2CrossW(c.pointee.anchorB2, tangent)

        let wnA1 = b2MulW(c.pointee.invIA, rnA1)
        let wnB1 = b2MulW(c.pointee.invIB, rnB1)
        let wnA2 = b2MulW(c.pointee.invIA, rnA2)
        let wnB2 = b2MulW(c.pointee.invIB, rnB2)
        let wtA1 = b2MulW(c.pointee.invIA, rtA1)
        let wtB1 = b2MulW(c.pointee.invIB, rtB1)

        let invMass = b2AddW(c.pointee.invMassA, c.pointee.invMassB)
        let k21 = b2AddW(invMass, b2AddW(b2MulW(wnA1, rnA2), b2MulW(wnB1, rnB2)))
        let k31 = b2AddW(b2MulW(wnA1, rtA1), b2MulW(wnB1, rtB1))
        let k32 = b2AddW(b2MulW(wnA2, rtA1), b2MulW(wnB2, rtB1))
        let k41 = b2AddW(b2MulW(wnA1, rtA2), b2MulW(wnB1, rtB2))
        let k42 = b2AddW(b2MulW(wnA2, rtA2), b2MulW(wnB2, rtB2))
        let k43 = b2AddW(invMass, b2AddW(b2MulW(wtA1, rtA2), b2MulW(wtB1, rtB2)))

        let dv = b2SubVW(bB.v, bA.v)
        let dn = b2DotW(dv, normal)
        let dt = b2SubW(b2DotW(dv, tangent), c.pointee.tangentSpeed)

        let vn1 = b2AddW(dn, b2SubW(b2MulW(bB.w, rnB1), b2MulW(bA.w, rnA1)))
        var vn2 = b2AddW(dn, b2SubW(b2MulW(bB.w, rnB2), b2MulW(bA.w, rnA2)))
        var vt1 = b2AddW(dt, b2SubW(b2MulW(bB.w, rtB1), b2MulW(bA.w, rtA1)))
        var vt2 = b2AddW(dt, b2SubW(b2MulW(bB.w, rtB2), b2MulW(bA.w, rtA2)))

        let normalImpulse1 = b2MaxW(b2NegW(b2MulW(c.pointee.normalMass1, b2AddW(vn1, velocityBias1))),
                                    b2NegW(c.pointee.normalImpulse1))
        c.pointee.normalImpulse1 = b2AddW(c.pointee.normalImpulse1, normalImpulse1)
        c.pointee.totalNormalImpulse1 = b2AddW(c.pointee.totalNormalImpulse1, normalImpulse1)

        vn2 = b2MulAddW(vn2, k21, normalImpulse1)

        let normalImpulse2 = b2MaxW(b2NegW(b2MulW(c.pointee.normalMass2, b2AddW(vn2, velocityBias2))),
                                    b2NegW(c.pointee.normalImpulse2))
        c.pointee.normalImpulse2 = b2AddW(c.pointee.normalImpulse2, normalImpulse2)
        c.pointee.totalNormalImpulse2 = b2AddW(c.pointee.totalNormalImpulse2, normalImpulse2)

        vt1 = b2MulAddW(b2MulAddW(vt1, k31, normalImpulse1), k32, normalImpulse2)
        vt2 = b2MulAddW(b2MulAddW(vt2, k41, normalImpulse1), k42, normalImpulse2)

        var angularA = b2AddW(b2MulW(normalImpulse1, rnA1), b2MulW(normalImpulse2, rnA2))
        var angularB = b2AddW(b2MulW(normalImpulse1, rnB1), b2MulW(normalImpulse2, rnB2))

        // Rolling resistance
        if b2AllZeroW(c.pointee.rollingResistance) == false {
            let relativeW = b2SubW(b2SubW(bA.w, bB.w), b2AddW(b2MulW(b2AddW(wnA1, wnB1), normalImpulse1),
                                                            b2MulW(b2AddW(wnA2, wnB2), normalImpulse2)))
            let k = b2AddW(c.pointee.invIA, c.pointee.invIB)
            let mask = b2GreaterThanW(k, zeroW)
            var deltaLambda = b2BlendW(zeroW, b2DivW(relativeW, k), mask)
            let lambda = c.pointee.rollingImpulse
            let maxLambda = b2MulW(c.pointee.rollingResistance, b2AddW(c.pointee.normalImpulse1, c.pointee.normalImpulse2))
            c.pointee.rollingImpulse = b2SymClampW(b2AddW(lambda, deltaLambda), maxLambda)
            deltaLambda = b2SubW(c.pointee.rollingImpulse, lambda)

            let wtA2 = b2MulW(c.pointee.invIA, rtA2)
            let wtB2 = b2MulW(c.pointee.invIB, rtB2)
            vt1 = b2MulAddW(vt1, b2AddW(wtA1, wtB1), deltaLambda)
            vt2 = b2MulAddW(vt2, b2AddW(wtA2, wtB2), deltaLambda)

            angularA = b2AddW(angularA, deltaLambda)
            angularB = b2AddW(angularB, deltaLambda)
        }

        let maxFriction1 = b2MulW(c.pointee.friction, c.pointee.normalImpulse1)
        var tangentImpulse1 = b2NegW(b2MulW(c.pointee.tangentMass1, vt1))
        tangentImpulse1 = b2MaxW(b2SubW(b2NegW(maxFriction1), c.pointee.tangentImpulse1),
                                 b2MinW(tangentImpulse1, b2SubW(maxFriction1, c.pointee.tangentImpulse1)))
        c.pointee.tangentImpulse1 = b2AddW(c.pointee.tangentImpulse1, tangentImpulse1)

        vt2 = b2MulAddW(vt2, k43, tangentImpulse1)

        let maxFriction2 = b2MulW(c.pointee.friction, c.pointee.normalImpulse2)
        var tangentImpulse2 = b2NegW(b2MulW(c.pointee.tangentMass2, vt2))
        tangentImpulse2 = b2MaxW(b2SubW(b2NegW(maxFriction2), c.pointee.tangentImpulse2),
                                 b2MinW(tangentImpulse2, b2SubW(maxFriction2, c.pointee.tangentImpulse2)))
        c.pointee.tangentImpulse2 = b2AddW(c.pointee.tangentImpulse2, tangentImpulse2)

        angularA = b2AddW(angularA, b2AddW(b2MulW(tangentImpulse1, rtA1), b2MulW(tangentImpulse2, rtA2)))
        angularB = b2AddW(angularB, b2AddW(b2MulW(tangentImpulse1, rtB1), b2MulW(tangentImpulse2, rtB2)))

        let normalImpulse = b2AddW(normalImpulse1, normalImpulse2)
        let tangentImpulse = b2AddW(tangentImpulse1, tangentImpulse2)
        let Px = b2AddW(b2MulW(normalImpulse, normal.X), b2MulW(tangentImpulse, tangent.X))
        let Py = b2AddW(b2MulW(normalImpulse, normal.Y), b2MulW(tangentImpulse, tangent.Y))

        bA.v.X = b2MulSubW(bA.v.X, c.pointee.invMassA, Px)
        bA.v.Y = b2MulSubW(bA.v.Y, c.pointee.invMassA, Py)
        bA.w = b2MulSubW(bA.w, c.pointee.invIA, angularA)

        bB.v.X = b2MulAddW(bB.v.X, c.pointee.invMassB, Px)
        bB.v.Y = b2MulAddW(bB.v.Y, c.pointee.invMassB, Py)
        bB.w = b2MulAddW(bB.w, c.pointee.invIB, angularB)

        b2ScatterBodies(states, c.pointee.indexA, bA)
        b2ScatterBodies(states, c.pointee.indexB, bB)
    }
}

func b2ApplyRestitution_WideW4(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    let states = context.pointee.states
    let color = b2Address(of: &context.pointee.graph!.pointee.colors).base + Int32(block.colorIndex)
    let constraints = color.pointee.wideConstraints?.assumingMemoryBound(to: b2ContactConstraintWide.self)
    let inv_h = b2SplatW(context.pointee.inv_h)
    let negRestitutionThreshold = b2SplatW(-context.pointee.world!.pointee.restitutionThreshold)
    let zeroW = b2ZeroW()
    let propagate = context.pointee.world!.pointee.enableRestitutionPropagation

    var wideIndex = block.startIndex
    while wideIndex < block.startIndex + Int32(block.count) {
        defer { wideIndex += 1 }
        let c = constraints! + wideIndex
        if propagate == false && b2AllZeroW(c.pointee.restitution) {
            continue
        }

        var bA = b2GatherBodies(states, c.pointee.indexA)
        var bB = b2GatherBodies(states, c.pointee.indexB)

        let restitutionMask = b2GreaterThanW(c.pointee.restitution, zeroW)
        let normalMass1 = propagate ? c.pointee.normalMass1 : b2BlendW(zeroW, c.pointee.normalMass1, restitutionMask)
        let normalMass2 = propagate ? c.pointee.normalMass2 : b2BlendW(zeroW, c.pointee.normalMass2, restitutionMask)
        let dp = b2Vec2W(X: b2SubW(bB.dp.X, bA.dp.X), Y: b2SubW(bB.dp.Y, bA.dp.Y))

        do {
            let rA = c.pointee.anchorA1
            let rB = c.pointee.anchorB1

            let compressionImpulse = b2SubW(c.pointee.totalNormalImpulse1, c.pointee.restitutionImpulse1)
            let armed = b2AndW(b2AndW(restitutionMask, b2LessThanW(c.pointee.relativeVelocity1, negRestitutionThreshold)),
                               b2GreaterThanW(compressionImpulse, zeroW))

            let rsA = b2RotateVectorW(bA.dq, rA)
            let rsB = b2RotateVectorW(bB.dq, rB)
            let ds = b2Vec2W(X: b2AddW(dp.X, b2SubW(rsB.X, rsA.X)), Y: b2AddW(dp.Y, b2SubW(rsB.Y, rsA.Y)))
            let s = b2AddW(b2DotW(c.pointee.normal, ds), c.pointee.baseSeparation1)

            let specBias = b2MaxW(zeroW, b2MulW(s, inv_h))
            let velocityBias = b2BlendW(specBias, b2MulW(c.pointee.restitution, c.pointee.relativeVelocity1), armed)

            let dvx = b2SubW(b2SubW(bB.v.X, b2MulW(bB.w, rB.Y)), b2SubW(bA.v.X, b2MulW(bA.w, rA.Y)))
            let dvy = b2SubW(b2AddW(bB.v.Y, b2MulW(bB.w, rB.X)), b2AddW(bA.v.Y, b2MulW(bA.w, rA.X)))
            let vn = b2AddW(b2MulW(dvx, c.pointee.normal.X), b2MulW(dvy, c.pointee.normal.Y))

            let negImpulse = b2MulW(normalMass1, b2AddW(vn, velocityBias))

            let newImpulse = b2MaxW(b2SubW(c.pointee.normalImpulse1, negImpulse), zeroW)
            var impulse = b2SubW(newImpulse, c.pointee.normalImpulse1)

            let approachImpulse = b2MinW(b2MaxW(b2NegW(b2MulW(normalMass1, vn)), zeroW), b2MaxW(impulse, zeroW))
            let allowance =
                b2SubW(b2MulW(c.pointee.restitution, b2AddW(compressionImpulse, approachImpulse)), c.pointee.restitutionImpulse1)
            let maxImpulse = b2AddW(approachImpulse, b2MaxW(allowance, zeroW))
            impulse = b2BlendW(impulse, b2MinW(impulse, maxImpulse), armed)

            c.pointee.normalImpulse1 = b2AddW(c.pointee.normalImpulse1, impulse)
            c.pointee.restitutionImpulse1 = b2AddW(c.pointee.restitutionImpulse1, b2SubW(impulse, approachImpulse))
            c.pointee.totalNormalImpulse1 = b2AddW(c.pointee.totalNormalImpulse1, impulse)

            let Px = b2MulW(impulse, c.pointee.normal.X)
            let Py = b2MulW(impulse, c.pointee.normal.Y)

            bA.v.X = b2MulSubW(bA.v.X, c.pointee.invMassA, Px)
            bA.v.Y = b2MulSubW(bA.v.Y, c.pointee.invMassA, Py)
            bA.w = b2MulSubW(bA.w, c.pointee.invIA, b2SubW(b2MulW(rA.X, Py), b2MulW(rA.Y, Px)))

            bB.v.X = b2MulAddW(bB.v.X, c.pointee.invMassB, Px)
            bB.v.Y = b2MulAddW(bB.v.Y, c.pointee.invMassB, Py)
            bB.w = b2MulAddW(bB.w, c.pointee.invIB, b2SubW(b2MulW(rB.X, Py), b2MulW(rB.Y, Px)))
        }

        do {
            let rA = c.pointee.anchorA2
            let rB = c.pointee.anchorB2

            let compressionImpulse = b2SubW(c.pointee.totalNormalImpulse2, c.pointee.restitutionImpulse2)
            let armed = b2AndW(b2AndW(restitutionMask, b2LessThanW(c.pointee.relativeVelocity2, negRestitutionThreshold)),
                               b2GreaterThanW(compressionImpulse, zeroW))

            let rsA = b2RotateVectorW(bA.dq, rA)
            let rsB = b2RotateVectorW(bB.dq, rB)
            let ds = b2Vec2W(X: b2AddW(dp.X, b2SubW(rsB.X, rsA.X)), Y: b2AddW(dp.Y, b2SubW(rsB.Y, rsA.Y)))
            let s = b2AddW(b2DotW(c.pointee.normal, ds), c.pointee.baseSeparation2)

            let specBias = b2MaxW(zeroW, b2MulW(s, inv_h))
            let velocityBias = b2BlendW(specBias, b2MulW(c.pointee.restitution, c.pointee.relativeVelocity2), armed)

            let dvx = b2SubW(b2SubW(bB.v.X, b2MulW(bB.w, rB.Y)), b2SubW(bA.v.X, b2MulW(bA.w, rA.Y)))
            let dvy = b2SubW(b2AddW(bB.v.Y, b2MulW(bB.w, rB.X)), b2AddW(bA.v.Y, b2MulW(bA.w, rA.X)))
            let vn = b2AddW(b2MulW(dvx, c.pointee.normal.X), b2MulW(dvy, c.pointee.normal.Y))

            let negImpulse = b2MulW(normalMass2, b2AddW(vn, velocityBias))

            let newImpulse = b2MaxW(b2SubW(c.pointee.normalImpulse2, negImpulse), zeroW)
            var impulse = b2SubW(newImpulse, c.pointee.normalImpulse2)

            let approachImpulse = b2MinW(b2MaxW(b2NegW(b2MulW(normalMass2, vn)), zeroW), b2MaxW(impulse, zeroW))
            let allowance =
                b2SubW(b2MulW(c.pointee.restitution, b2AddW(compressionImpulse, approachImpulse)), c.pointee.restitutionImpulse2)
            let maxImpulse = b2AddW(approachImpulse, b2MaxW(allowance, zeroW))
            impulse = b2BlendW(impulse, b2MinW(impulse, maxImpulse), armed)

            c.pointee.normalImpulse2 = b2AddW(c.pointee.normalImpulse2, impulse)
            c.pointee.restitutionImpulse2 = b2AddW(c.pointee.restitutionImpulse2, b2SubW(impulse, approachImpulse))
            c.pointee.totalNormalImpulse2 = b2AddW(c.pointee.totalNormalImpulse2, impulse)

            let Px = b2MulW(impulse, c.pointee.normal.X)
            let Py = b2MulW(impulse, c.pointee.normal.Y)

            bA.v.X = b2MulSubW(bA.v.X, c.pointee.invMassA, Px)
            bA.v.Y = b2MulSubW(bA.v.Y, c.pointee.invMassA, Py)
            bA.w = b2MulSubW(bA.w, c.pointee.invIA, b2SubW(b2MulW(rA.X, Py), b2MulW(rA.Y, Px)))

            bB.v.X = b2MulAddW(bB.v.X, c.pointee.invMassB, Px)
            bB.v.Y = b2MulAddW(bB.v.Y, c.pointee.invMassB, Py)
            bB.w = b2MulAddW(bB.w, c.pointee.invIB, b2SubW(b2MulW(rB.X, Py), b2MulW(rB.Y, Px)))
        }

        b2ScatterBodies(states, c.pointee.indexA, bA)
        b2ScatterBodies(states, c.pointee.indexB, bB)
    }
}

/// I tried adding this to the last relax iterations but it was slower.
///
/// Runs as a flat parallel-for over the whole wide constraint range. Per-color
/// contact sims are looked up through the prepareSpans cursor rather than the
/// block's colorIndex, matching the layout of b2PrepareContacts_Wide.
///
/// I could store the manifold pointer in the b2ContactConstraintWide to simplify
/// this. But it is important to keep the constraint small.
func b2StoreImpulses_WideW4(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>, _ workerIndex: Int32) {
    let world = context.pointee.world!
    let spans = context.pointee.contactPrepareSpans!
    let wideBase = context.pointee.wideContactConstraints?.assumingMemoryBound(to: b2ContactConstraintWide.self)
    let taskContext = world.pointee.taskContexts.data! + workerIndex
    var hasHitEvents = taskContext.pointee.hasHitEvents
    let negHitThreshold = -world.pointee.hitEventThreshold

    var wideIndex = block.startIndex
    let endWideIndex = block.startIndex + Int32(block.count)

    // Find color for start index
    var colorIndex: Int32 = 0
    while spans[Int(colorIndex + 1)].start <= wideIndex {
        colorIndex += 1
    }

    while wideIndex < endWideIndex {
        let colorWideEndIndex = b2MinInt(spans[Int(colorIndex + 1)].start, endWideIndex)
        let colorWideStart = spans[Int(colorIndex)].start
        let colorContactCount = spans[Int(colorIndex)].count
        let contactSims = spans[Int(colorIndex)].contacts

        while wideIndex < colorWideEndIndex {
            defer { wideIndex += 1 }
            let c = wideBase! + wideIndex
            let rollingImpulse = c.pointee.rollingImpulse
            let normalImpulse1 = c.pointee.normalImpulse1
            let normalImpulse2 = c.pointee.normalImpulse2
            let tangentImpulse1 = c.pointee.tangentImpulse1
            let tangentImpulse2 = c.pointee.tangentImpulse2
            let totalNormalImpulse1 = c.pointee.totalNormalImpulse1
            let totalNormalImpulse2 = c.pointee.totalNormalImpulse2

            let localWideIndex = wideIndex - colorWideStart
            let baseIndex = B2_SIMD_WIDTH * localWideIndex

            var laneIndex: Int32 = 0
            while laneIndex < B2_SIMD_WIDTH {
                defer { laneIndex += 1 }
                let contactIndex = baseIndex + laneIndex
                if contactIndex >= colorContactCount {
                    break
                }

                let contactSim = contactSims! + contactIndex
                let m = b2Address(of: &contactSim.pointee.manifold)
                let points = b2Address(of: &m.pointee.points).base
                m.pointee.rollingImpulse = rollingImpulse[laneIndex]

                points[0].normalImpulse = normalImpulse1[laneIndex]
                points[0].tangentImpulse = tangentImpulse1[laneIndex]
                points[0].totalNormalImpulse = totalNormalImpulse1[laneIndex]

                points[1].normalImpulse = normalImpulse2[laneIndex]
                points[1].tangentImpulse = tangentImpulse2[laneIndex]
                points[1].totalNormalImpulse = totalNormalImpulse2[laneIndex]

                // Check for hit events to speed up serial processing later in the step
                if (contactSim.pointee.simFlags & b2_simEnableHitEvent) != 0 {
                    var k: Int32 = 0
                    while k < contactSim.pointee.manifold.pointCount {
                        defer { k += 1 }
                        let mp = points + k

                        // Need to check total impulse because the point may be speculative and not colliding
                        if mp.pointee.normalVelocity < negHitThreshold && mp.pointee.totalNormalImpulse > 0.0 {
                            b2SetBit(&taskContext.pointee.hitEventBitSet, contactSim.pointee.contactId)
                            hasHitEvents = true
                            break
                        }
                    }
                }
            }
        }

        // Advance to next color
        colorIndex += 1
    }

    taskContext.pointee.hasHitEvents = hasHitEvents
}
