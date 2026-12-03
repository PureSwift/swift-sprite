//
//  MathFunctions.swift
//  Physics2D
//
//  Box2D's math_functions.h and math_functions.c.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Is this a valid number? Not NaN or infinity.
public func b2IsValidFloat(_ a: Float) -> Bool {
    if a.isNaN {
        return false
    }
    if a.isInfinite {
        return false
    }
    return true
}

/// Is this a valid vector? Not NaN or infinity.
public func b2IsValidVec2(_ v: b2Vec2) -> Bool {
    if v.x.isNaN || v.y.isNaN {
        return false
    }
    if v.x.isInfinite || v.y.isInfinite {
        return false
    }
    return true
}

/// Is this a valid rotation? Not NaN or infinity. Is normalized.
public func b2IsValidRot(_ q: b2Rot) -> Bool {
    if q.s.isNaN || q.c.isNaN {
        return false
    }
    if q.s.isInfinite || q.c.isInfinite {
        return false
    }
    return b2IsNormalizedRot(q)
}

/// Is this a valid transform? Not NaN or infinity. Rotation is normalized.
public func b2IsValidTransform(_ t: b2Transform) -> Bool {
    if b2IsValidVec2(t.p) == false {
        return false
    }
    return b2IsValidRot(t.q)
}

/// Is this a valid plane? Normal is a unit vector. Not NaN or infinity.
public func b2IsValidPlane(_ a: b2Plane) -> Bool {
    b2IsValidVec2(a.normal) && b2IsNormalized(a.normal) && b2IsValidFloat(a.offset)
}

/// Is this a valid world position? Not NaN or infinity.
public func b2IsValidPos(_ p: b2Pos) -> Bool {
    b2IsValidVec2(p)
}

/// Is this a valid world transform? Not NaN or infinity. Rotation is normalized.
public func b2IsValidWorldTransform(_ t: b2WorldTransform) -> Bool {
    b2IsValidTransform(t)
}

/// @return the minimum of two integers
@inline(__always)
public func b2MinInt(_ a: Int32, _ b: Int32) -> Int32 {
    a < b ? a : b
}

/// @return the maximum of two integers
@inline(__always)
public func b2MaxInt(_ a: Int32, _ b: Int32) -> Int32 {
    a > b ? a : b
}

/// @return the absolute value of an integer
@inline(__always)
public func b2AbsInt(_ a: Int32) -> Int32 {
    a < 0 ? -a : a
}

/// @return an integer clamped between a lower and upper bound
@inline(__always)
public func b2ClampInt(_ a: Int32, _ lower: Int32, _ upper: Int32) -> Int32 {
    a < lower ? lower : (a > upper ? upper : a)
}

/// https://en.wikipedia.org/wiki/Floor_and_ceiling_functions
@inline(__always)
public func b2CeilingInt(_ numerator: Int32, _ denominator: Int32) -> Int32 {
    (numerator + denominator - 1) / denominator
}

/// @return the minimum of two floats
@inline(__always)
public func b2MinFloat(_ a: Float, _ b: Float) -> Float {
    a < b ? a : b
}

/// @return the maximum of two floats
@inline(__always)
public func b2MaxFloat(_ a: Float, _ b: Float) -> Float {
    a > b ? a : b
}

/// @return the absolute value of a float
@inline(__always)
public func b2AbsFloat(_ a: Float) -> Float {
    a < 0 ? -a : a
}

/// @return a float clamped between a lower and upper bound
@inline(__always)
public func b2ClampFloat(_ a: Float, _ lower: Float, _ upper: Float) -> Float {
    a < lower ? lower : (a > upper ? upper : a)
}

/// Compute an approximate arctangent in the range [-pi, pi] This is hand coded for cross-platform
/// determinism. The atan2f function in the standard library is not cross-platform deterministic.
/// Accurate to around 0.0023 degrees
///
/// https://stackoverflow.com/questions/46210708/atan2-approximation-with-11bits-in-mantissa-on-x86with-sse2-and-armwith-vfpv4
public func b2Atan2(_ y: Float, _ x: Float) -> Float {
    // Added check for (0,0) to match atan2f and avoid NaN
    if x == 0 && y == 0 {
        return 0
    }

    let ax = b2AbsFloat(x)
    let ay = b2AbsFloat(y)
    let mx = b2MaxFloat(ay, ax)
    let mn = b2MinFloat(ay, ax)
    let a = mn / mx

    // Minimax polynomial approximation to atan(a) on [0,1]
    let s = a * a
    let c = s * a
    let q = s * s
    var r: Float = 0.024840285 * q + 0.18681418
    let t: Float = -0.094097948 * q - 0.33213072
    r = r * s + t
    r = r * c + a

    // Map to full circle
    if ay > ax {
        r = 1.57079637 - r
    }

    if x < 0 {
        r = 3.14159274 - r
    }

    if y < 0 {
        r = -r
    }

    return r
}

/// Compute the cosine and sine of an angle in radians. Implemented for cross-platform determinism.
///
/// Approximate cosine and sine for determinism. In my testing cosf and sinf produced
/// the same results on x64 and ARM using MSVC, GCC, and Clang. However, I don't trust
/// this result.
/// https://en.wikipedia.org/wiki/Bh%C4%81skara_I%27s_sine_approximation_formula
public func b2ComputeCosSin(_ radians: Float) -> b2CosSin {
    let x = b2UnwindAngle(radians)
    let pi2 = B2_PI * B2_PI

    // cosine needs angle in [-pi/2, pi/2]
    let c: Float
    if x < -0.5 * B2_PI {
        let y = x + B2_PI
        let y2 = y * y
        c = -(pi2 - 4.0 * y2) / (pi2 + y2)
    } else if x > 0.5 * B2_PI {
        let y = x - B2_PI
        let y2 = y * y
        c = -(pi2 - 4.0 * y2) / (pi2 + y2)
    } else {
        let y2 = x * x
        c = (pi2 - 4.0 * y2) / (pi2 + y2)
    }

    // sine needs angle in [0, pi]
    let s: Float
    if x < 0 {
        let y = x + B2_PI
        s = -16.0 * y * (B2_PI - y) / (5.0 * pi2 - 4.0 * y * (B2_PI - y))
    } else {
        s = 16.0 * x * (B2_PI - x) / (5.0 * pi2 - 4.0 * x * (B2_PI - x))
    }

    let mag = (s * s + c * c).squareRoot()
    let invMag: Float = mag > 0 ? 1.0 / mag : 0
    return b2CosSin(cosine: c * invMag, sine: s * invMag)
}

/// Vector dot product
@inline(__always)
public func b2Dot(_ a: b2Vec2, _ b: b2Vec2) -> Float {
    a.x * b.x + a.y * b.y
}

/// Vector cross product. In 2D this yields a scalar.
@inline(__always)
public func b2Cross(_ a: b2Vec2, _ b: b2Vec2) -> Float {
    a.x * b.y - a.y * b.x
}

/// Perform the cross product on a vector and a scalar. In 2D this produces a vector.
@inline(__always)
public func b2CrossVS(_ v: b2Vec2, _ s: Float) -> b2Vec2 {
    b2Vec2(x: s * v.y, y: -s * v.x)
}

/// Perform the cross product on a scalar and a vector. In 2D this produces a vector.
@inline(__always)
public func b2CrossSV(_ s: Float, _ v: b2Vec2) -> b2Vec2 {
    b2Vec2(x: -s * v.y, y: s * v.x)
}

/// Get a left pointing perpendicular vector. Equivalent to b2CrossSV(1.0f, v)
@inline(__always)
public func b2LeftPerp(_ v: b2Vec2) -> b2Vec2 {
    b2Vec2(x: -v.y, y: v.x)
}

/// Get a right pointing perpendicular vector. Equivalent to b2CrossVS(v, 1.0f)
@inline(__always)
public func b2RightPerp(_ v: b2Vec2) -> b2Vec2 {
    b2Vec2(x: v.y, y: -v.x)
}

/// Vector addition
@inline(__always)
public func b2Add(_ a: b2Vec2, _ b: b2Vec2) -> b2Vec2 {
    b2Vec2(x: a.x + b.x, y: a.y + b.y)
}

/// Vector subtraction
@inline(__always)
public func b2Sub(_ a: b2Vec2, _ b: b2Vec2) -> b2Vec2 {
    b2Vec2(x: a.x - b.x, y: a.y - b.y)
}

/// Vector negation
@inline(__always)
public func b2Neg(_ a: b2Vec2) -> b2Vec2 {
    b2Vec2(x: -a.x, y: -a.y)
}

/// Vector linear interpolation
/// https://fgiesen.wordpress.com/2012/08/15/linear-interpolation-past-present-and-future/
@inline(__always)
public func b2Lerp(_ a: b2Vec2, _ b: b2Vec2, _ t: Float) -> b2Vec2 {
    b2Vec2(x: (1.0 - t) * a.x + t * b.x, y: (1.0 - t) * a.y + t * b.y)
}

/// Component-wise multiplication
@inline(__always)
public func b2Mul(_ a: b2Vec2, _ b: b2Vec2) -> b2Vec2 {
    b2Vec2(x: a.x * b.x, y: a.y * b.y)
}

/// Multiply a scalar and vector
@inline(__always)
public func b2MulSV(_ s: Float, _ v: b2Vec2) -> b2Vec2 {
    b2Vec2(x: s * v.x, y: s * v.y)
}

/// a + s * b
@inline(__always)
public func b2MulAdd(_ a: b2Vec2, _ s: Float, _ b: b2Vec2) -> b2Vec2 {
    b2Vec2(x: a.x + s * b.x, y: a.y + s * b.y)
}

/// a - s * b
@inline(__always)
public func b2MulSub(_ a: b2Vec2, _ s: Float, _ b: b2Vec2) -> b2Vec2 {
    b2Vec2(x: a.x - s * b.x, y: a.y - s * b.y)
}

/// Component-wise absolute vector
@inline(__always)
public func b2Abs(_ a: b2Vec2) -> b2Vec2 {
    b2Vec2(x: b2AbsFloat(a.x), y: b2AbsFloat(a.y))
}

/// Component-wise minimum vector
@inline(__always)
public func b2Min(_ a: b2Vec2, _ b: b2Vec2) -> b2Vec2 {
    b2Vec2(x: b2MinFloat(a.x, b.x), y: b2MinFloat(a.y, b.y))
}

/// Component-wise maximum vector
@inline(__always)
public func b2Max(_ a: b2Vec2, _ b: b2Vec2) -> b2Vec2 {
    b2Vec2(x: b2MaxFloat(a.x, b.x), y: b2MaxFloat(a.y, b.y))
}

/// Component-wise clamp vector v into the range [a, b]
@inline(__always)
public func b2Clamp(_ v: b2Vec2, _ a: b2Vec2, _ b: b2Vec2) -> b2Vec2 {
    b2Vec2(x: b2ClampFloat(v.x, a.x, b.x), y: b2ClampFloat(v.y, a.y, b.y))
}

/// Get the length of this vector (the norm)
@inline(__always)
public func b2Length(_ v: b2Vec2) -> Float {
    (v.x * v.x + v.y * v.y).squareRoot()
}

/// Get the distance between two points
@inline(__always)
public func b2Distance(_ a: b2Vec2, _ b: b2Vec2) -> Float {
    let dx = b.x - a.x
    let dy = b.y - a.y
    return (dx * dx + dy * dy).squareRoot()
}

/// Convert a vector into a unit vector if possible, otherwise returns the zero vector.
@inline(__always)
public func b2Normalize(_ a: b2Vec2) -> b2Vec2 {
    let lengthSquared = a.x * a.x + a.y * a.y
    if lengthSquared > 1000.0 * FLT_MIN {
        let s = 1.0 / lengthSquared.squareRoot()
        return b2Vec2(x: s * a.x, y: s * a.y)
    }

    return b2Vec2(x: 0, y: 0)
}

/// Determines if the provided vector is normalized (norm(a) == 1).
@inline(__always)
public func b2IsNormalized(_ a: b2Vec2) -> Bool {
    let aa = b2Dot(a, a)
    return b2AbsFloat(1.0 - aa) < 100.0 * FLT_EPSILON
}

/// Convert a vector into a unit vector if possible, otherwise returns the zero vector. Also outputs
/// the length.
@inline(__always)
public func b2GetLengthAndNormalize(_ length: inout Float, _ a: b2Vec2) -> b2Vec2 {
    let lengthSquared = a.x * a.x + a.y * a.y
    if lengthSquared > 1000.0 * FLT_MIN {
        length = lengthSquared.squareRoot()
        let s = 1.0 / length
        return b2Vec2(x: s * a.x, y: s * a.y)
    }

    length = 0
    return b2Vec2(x: 0, y: 0)
}

/// Normalize rotation
@inline(__always)
public func b2NormalizeRot(_ q: b2Rot) -> b2Rot {
    let mag = (q.s * q.s + q.c * q.c).squareRoot()
    let invMag: Float = mag > 0 ? 1.0 / mag : 0
    return b2Rot(c: q.c * invMag, s: q.s * invMag)
}

/// Integrate rotation from angular velocity
/// @param q1 initial rotation
/// @param deltaAngle the angular displacement in radians
@inline(__always)
public func b2IntegrateRotation(_ q1: b2Rot, _ deltaAngle: Float) -> b2Rot {
    // dc/dt = -omega * sin(t)
    // ds/dt = omega * cos(t)
    // c2 = c1 - omega * h * s1
    // s2 = s1 + omega * h * c1
    let q2 = b2Rot(c: q1.c - deltaAngle * q1.s, s: q1.s + deltaAngle * q1.c)
    let mag = (q2.s * q2.s + q2.c * q2.c).squareRoot()
    let invMag: Float = mag > 0 ? 1.0 / mag : 0
    return b2Rot(c: q2.c * invMag, s: q2.s * invMag)
}

/// Get the length squared of this vector
@inline(__always)
public func b2LengthSquared(_ v: b2Vec2) -> Float {
    v.x * v.x + v.y * v.y
}

/// Get the distance squared between points
@inline(__always)
public func b2DistanceSquared(_ a: b2Vec2, _ b: b2Vec2) -> Float {
    let c = b2Vec2(x: b.x - a.x, y: b.y - a.y)
    return c.x * c.x + c.y * c.y
}

/// Make a rotation using an angle in radians
@inline(__always)
public func b2MakeRot(_ radians: Float) -> b2Rot {
    let cs = b2ComputeCosSin(radians)
    return b2Rot(c: cs.cosine, s: cs.sine)
}

/// Make a rotation using a unit vector
@inline(__always)
public func b2MakeRotFromUnitVector(_ unitVector: b2Vec2) -> b2Rot {
    B2_ASSERT(b2IsNormalized(unitVector))
    return b2Rot(c: unitVector.x, s: unitVector.y)
}

/// Compute the rotation between two unit vectors
public func b2ComputeRotationBetweenUnitVectors(_ v1: b2Vec2, _ v2: b2Vec2) -> b2Rot {
    B2_ASSERT(b2AbsFloat(1.0 - b2Length(v1)) < 100.0 * FLT_EPSILON)
    B2_ASSERT(b2AbsFloat(1.0 - b2Length(v2)) < 100.0 * FLT_EPSILON)

    var rot = b2Rot()
    rot.c = b2Dot(v1, v2)
    rot.s = b2Cross(v1, v2)
    return b2NormalizeRot(rot)
}

/// Is this rotation normalized?
@inline(__always)
public func b2IsNormalizedRot(_ q: b2Rot) -> Bool {
    // larger tolerance due to failure on mingw 32-bit
    let qq = q.s * q.s + q.c * q.c
    return 1.0 - 0.0006 < qq && qq < 1.0 + 0.0006
}

/// Get the inverse of a rotation
@inline(__always)
public func b2InvertRot(_ a: b2Rot) -> b2Rot {
    b2Rot(c: a.c, s: -a.s)
}

/// Normalized linear interpolation
/// https://fgiesen.wordpress.com/2012/08/15/linear-interpolation-past-present-and-future/
/// https://web.archive.org/web/20170825184056/http://number-none.com/product/Understanding%20Slerp,%20Then%20Not%20Using%20It/
@inline(__always)
public func b2NLerp(_ q1: b2Rot, _ q2: b2Rot, _ t: Float) -> b2Rot {
    let omt = 1.0 - t
    let q = b2Rot(c: omt * q1.c + t * q2.c, s: omt * q1.s + t * q2.s)

    let mag = (q.s * q.s + q.c * q.c).squareRoot()
    let invMag: Float = mag > 0 ? 1.0 / mag : 0
    return b2Rot(c: q.c * invMag, s: q.s * invMag)
}

/// Compute the angular velocity necessary to rotate between two rotations over a given time
/// @param q1 initial rotation
/// @param q2 final rotation
/// @param inv_h inverse time step
@inline(__always)
public func b2ComputeAngularVelocity(_ q1: b2Rot, _ q2: b2Rot, _ inv_h: Float) -> Float {
    // ds/dt = omega * cos(t)
    // dc/dt = -omega * sin(t)
    // s2 = s1 + omega * h * c1
    // c2 = c1 - omega * h * s1

    // omega * h * s1 = c1 - c2
    // omega * h * c1 = s2 - s1
    // omega * h = (c1 - c2) * s1 + (s2 - s1) * c1;
    // omega * h = s1 * c1 - c2 * s1 + s2 * c1 - s1 * c1
    // omega * h = s2 * c1 - c2 * s1 = sin(a2 - a1) ~= a2 - a1 for small delta
    inv_h * (q2.s * q1.c - q2.c * q1.s)
}

/// Get the angle in radians in the range [-pi, pi]
@inline(__always)
public func b2Rot_GetAngle(_ q: b2Rot) -> Float {
    b2Atan2(q.s, q.c)
}

/// Get the x-axis
@inline(__always)
public func b2Rot_GetXAxis(_ q: b2Rot) -> b2Vec2 {
    b2Vec2(x: q.c, y: q.s)
}

/// Get the y-axis
@inline(__always)
public func b2Rot_GetYAxis(_ q: b2Rot) -> b2Vec2 {
    b2Vec2(x: -q.s, y: q.c)
}

/// Multiply two rotations: q * r
@inline(__always)
public func b2MulRot(_ q: b2Rot, _ r: b2Rot) -> b2Rot {
    // [qc -qs] * [rc -rs] = [qc*rc-qs*rs -qc*rs-qs*rc]
    // [qs  qc]   [rs  rc]   [qs*rc+qc*rs -qs*rs+qc*rc]
    // s(q + r) = qs * rc + qc * rs
    // c(q + r) = qc * rc - qs * rs
    var qr = b2Rot()
    qr.s = q.s * r.c + q.c * r.s
    qr.c = q.c * r.c - q.s * r.s
    return qr
}

/// Transpose multiply two rotations: inv(a) * b This rotates a vector local in frame b into a
/// vector local in frame a
@inline(__always)
public func b2InvMulRot(_ a: b2Rot, _ b: b2Rot) -> b2Rot {
    // [ ac as] * [bc -bs] = [ac*bc+as*bs -ac*bs+as*bc]
    // [-as ac]   [bs  bc]   [-as*bc+ac*bs as*bs+ac*bc]
    // s(b - a) = ac * bs - as * bc
    // c(b - a) = ac * bc + as * bs
    var r = b2Rot()
    r.s = a.c * b.s - a.s * b.c
    r.c = a.c * b.c + a.s * b.s
    return r
}

/// The angle of rotation b relative to rotation a. Radians.
@inline(__always)
public func b2RelativeAngle(_ a: b2Rot, _ b: b2Rot) -> Float {
    // sin(b - a) = bs * ac - bc * as
    // cos(b - a) = bc * ac + bs * as
    let s = a.c * b.s - a.s * b.c
    let c = a.c * b.c + a.s * b.s
    return b2Atan2(s, c)
}

/// Convert any angle into the range [-pi, pi].
@inline(__always)
public func b2UnwindAngle(_ radians: Float) -> Float {
    // This function can be implemented using remainderf.
    // However that is a libc dependency not present in WASM.
    // This function doesn't work well with huge angles. So unwind your angles regularly.
    let x = b2ClampFloat(radians, -1.0e6, 1.0e6)

    // Work in doubles. Adding and removing this constant rounds to the nearest integer.
    // https://stackoverflow.com/questions/17035464/a-fast-method-to-round-a-double-to-a-32-bit-int-explained
    let twoPi = Double(2.0 * B2_PI)
    let roundToNearest = 6755399441055744.0
    let a = Double(x)
    let k = (a / twoPi + roundToNearest) - roundToNearest
    return Float(a - k * twoPi)
}

/// Rotate a vector.
@inline(__always)
public func b2RotateVector(_ q: b2Rot, _ v: b2Vec2) -> b2Vec2 {
    b2Vec2(x: q.c * v.x - q.s * v.y, y: q.s * v.x + q.c * v.y)
}

/// Inverse rotate a vector.
@inline(__always)
public func b2InvRotateVector(_ q: b2Rot, _ v: b2Vec2) -> b2Vec2 {
    b2Vec2(x: q.c * v.x + q.s * v.y, y: -q.s * v.x + q.c * v.y)
}

/// Transform a point (e.g. local space to world space).
@inline(__always)
public func b2TransformPoint(_ t: b2Transform, _ p: b2Vec2) -> b2Vec2 {
    let x = (t.q.c * p.x - t.q.s * p.y) + t.p.x
    let y = (t.q.s * p.x + t.q.c * p.y) + t.p.y
    return b2Vec2(x: x, y: y)
}

/// Inverse transform a point (e.g. world space to local space).
@inline(__always)
public func b2InvTransformPoint(_ t: b2Transform, _ p: b2Vec2) -> b2Vec2 {
    let vx = p.x - t.p.x
    let vy = p.y - t.p.y
    return b2Vec2(x: t.q.c * vx + t.q.s * vy, y: -t.q.s * vx + t.q.c * vy)
}

/// Multiply two transforms. If the result is applied to a point p local to frame B, the transform
/// would first convert p to a point local to frame A, then into a point in the world frame.
/// v2 = A.q.Rot(B.q.Rot(v1) + B.p) + A.p
///    = (A.q * B.q).Rot(v1) + A.q.Rot(B.p) + A.p
@inline(__always)
public func b2MulTransforms(_ A: b2Transform, _ B: b2Transform) -> b2Transform {
    var C = b2Transform()
    C.q = b2MulRot(A.q, B.q)
    C.p = b2Add(b2RotateVector(A.q, B.p), A.p)
    return C
}

/// Creates a transform that converts a local point in frame B to a local point in frame A.
/// v2 = A.q' * (B.q * v1 + B.p - A.p)
///    = A.q' * B.q * v1 + A.q' * (B.p - A.p)
@inline(__always)
public func b2InvMulTransforms(_ A: b2Transform, _ B: b2Transform) -> b2Transform {
    var C = b2Transform()
    C.q = b2InvMulRot(A.q, B.q)
    C.p = b2InvRotateVector(A.q, b2Sub(B.p, A.p))
    return C
}

/// Convert a vector to a world position. No-op in single precision.
@inline(__always)
public func b2ToPos(_ v: b2Vec2) -> b2Pos {
    v
}

/// Lossy conversion of a world position to a float vector. No-op in single precision.
@inline(__always)
public func b2ToVec2(_ p: b2Pos) -> b2Vec2 {
    p
}

/// Narrow a world coordinate to float, rounding toward negative infinity. With large world mode
/// off this is a plain conversion, but callers still build their coordinates in double, as Box2D's
/// do, and round once here.
@inline(__always)
public func b2RoundDownFloat(_ x: Double) -> Float {
    Float(x)
}

/// Narrow a world coordinate to float, rounding toward positive infinity. A plain conversion with
/// large world mode off.
@inline(__always)
public func b2RoundUpFloat(_ x: Double) -> Float {
    Float(x)
}

/// a - b, demoted to float. The primary precision boundary operation.
@inline(__always)
public func b2SubPos(_ a: b2Pos, _ b: b2Pos) -> b2Vec2 {
    b2Vec2(x: a.x - b.x, y: a.y - b.y)
}

/// p + d
@inline(__always)
public func b2OffsetPos(_ p: b2Pos, _ d: b2Vec2) -> b2Pos {
    b2Pos(x: p.x + d.x, y: p.y + d.y)
}

/// World position interpolation for sweeps and sampling.
@inline(__always)
public func b2LerpPos(_ a: b2Pos, _ b: b2Pos, _ t: Float) -> b2Pos {
    b2Pos(x: (1.0 - t) * a.x + t * b.x, y: (1.0 - t) * a.y + t * b.y)
}

/// Transform a local point to a world position. Rotation in float, translation in double.
@inline(__always)
public func b2TransformWorldPoint(_ t: b2WorldTransform, _ p: b2Vec2) -> b2Pos {
    let rx = t.q.c * p.x - t.q.s * p.y
    let ry = t.q.s * p.x + t.q.c * p.y
    return b2Pos(x: t.p.x + rx, y: t.p.y + ry)
}

/// Transform a world position to a local point. One double subtraction, then float.
@inline(__always)
public func b2InvTransformWorldPoint(_ t: b2WorldTransform, _ p: b2Pos) -> b2Vec2 {
    let vx = p.x - t.p.x
    let vy = p.y - t.p.y
    return b2Vec2(x: t.q.c * vx + t.q.s * vy, y: -t.q.s * vx + t.q.c * vy)
}

/// Relative transform of frame B in frame A.
@inline(__always)
public func b2InvMulWorldTransforms(_ A: b2WorldTransform, _ B: b2WorldTransform) -> b2Transform {
    var C = b2Transform()
    C.q = b2InvMulRot(A.q, B.q)
    let d = b2Vec2(x: B.p.x - A.p.x, y: B.p.y - A.p.y)
    C.p = b2InvRotateVector(A.q, d)
    return C
}

/// Convert a local transform B into world space using world transform A.
@inline(__always)
public func b2MulWorldTransforms(_ A: b2WorldTransform, _ B: b2Transform) -> b2WorldTransform {
    var C = b2WorldTransform()
    C.q = b2MulRot(A.q, B.q)
    C.p = b2OffsetPos(A.p, b2RotateVector(A.q, B.p))
    return C
}

/// Shift a world transform into the frame of a base position.
@inline(__always)
public func b2ToRelativeTransform(_ t: b2WorldTransform, _ base: b2Pos) -> b2Transform {
    var r = b2Transform()
    r.q = t.q
    r.p = b2Vec2(x: t.p.x - base.x, y: t.p.y - base.y)
    return r
}

/// Promote a float transform to a world transform. Lossless.
@inline(__always)
public func b2MakeWorldTransform(_ t: b2Transform) -> b2WorldTransform {
    t
}

/// Multiply a 2-by-2 matrix times a 2D vector
@inline(__always)
public func b2MulMV(_ A: b2Mat22, _ v: b2Vec2) -> b2Vec2 {
    b2Vec2(
        x: A.cx.x * v.x + A.cy.x * v.y,
        y: A.cx.y * v.x + A.cy.y * v.y
    )
}

/// Get the inverse of a 2-by-2 matrix
@inline(__always)
public func b2GetInverse22(_ A: b2Mat22) -> b2Mat22 {
    let a = A.cx.x, b = A.cy.x, c = A.cx.y, d = A.cy.y
    var det = a * d - b * c
    if det != 0 {
        det = 1.0 / det
    }

    return b2Mat22(
        cx: b2Vec2(x: det * d, y: -det * c),
        cy: b2Vec2(x: -det * b, y: det * a)
    )
}

/// Solve A * x = b, where b is a column vector. This is more efficient than computing the inverse
/// in one-shot cases.
@inline(__always)
public func b2Solve22(_ A: b2Mat22, _ b: b2Vec2) -> b2Vec2 {
    let a11 = A.cx.x, a12 = A.cy.x, a21 = A.cx.y, a22 = A.cy.y
    var det = a11 * a22 - a12 * a21
    if det != 0 {
        det = 1.0 / det
    }
    return b2Vec2(x: det * (a22 * b.x - a12 * b.y), y: det * (a11 * b.y - a21 * b.x))
}

/// Does a fully contain b
@inline(__always)
public func b2AABB_Contains(_ a: b2AABB, _ b: b2AABB) -> Bool {
    var s = true
    s = s && a.lowerBound.x <= b.lowerBound.x
    s = s && a.lowerBound.y <= b.lowerBound.y
    s = s && b.upperBound.x <= a.upperBound.x
    s = s && b.upperBound.y <= a.upperBound.y
    return s
}

/// Get the center of the AABB.
@inline(__always)
public func b2AABB_Center(_ a: b2AABB) -> b2Vec2 {
    b2Vec2(
        x: 0.5 * (a.lowerBound.x + a.upperBound.x),
        y: 0.5 * (a.lowerBound.y + a.upperBound.y)
    )
}

/// Get the extents of the AABB (half-widths).
@inline(__always)
public func b2AABB_Extents(_ a: b2AABB) -> b2Vec2 {
    b2Vec2(
        x: 0.5 * (a.upperBound.x - a.lowerBound.x),
        y: 0.5 * (a.upperBound.y - a.lowerBound.y)
    )
}

/// Union of two AABBs
@inline(__always)
public func b2AABB_Union(_ a: b2AABB, _ b: b2AABB) -> b2AABB {
    var c = b2AABB()
    c.lowerBound.x = b2MinFloat(a.lowerBound.x, b.lowerBound.x)
    c.lowerBound.y = b2MinFloat(a.lowerBound.y, b.lowerBound.y)
    c.upperBound.x = b2MaxFloat(a.upperBound.x, b.upperBound.x)
    c.upperBound.y = b2MaxFloat(a.upperBound.y, b.upperBound.y)
    return c
}

/// Do a and b overlap
@inline(__always)
public func b2AABB_Overlaps(_ a: b2AABB, _ b: b2AABB) -> Bool {
    !(b.lowerBound.x > a.upperBound.x || b.lowerBound.y > a.upperBound.y ||
        a.lowerBound.x > b.upperBound.x || a.lowerBound.y > b.upperBound.y)
}

/// Compute the bounding box of an array of circles
public func b2MakeAABB(_ points: UnsafePointer<b2Vec2>, _ count: Int32, _ radius: Float) -> b2AABB {
    B2_ASSERT(count > 0)
    var a = b2AABB(lowerBound: points[0], upperBound: points[0])
    var i = 1
    while i < Int(count) {
        a.lowerBound = b2Min(a.lowerBound, points[i])
        a.upperBound = b2Max(a.upperBound, points[i])
        i += 1
    }

    let r = b2Vec2(x: radius, y: radius)
    a.lowerBound = b2Sub(a.lowerBound, r)
    a.upperBound = b2Add(a.upperBound, r)

    return a
}

/// Signed separation of a point from a plane
@inline(__always)
public func b2PlaneSeparation(_ plane: b2Plane, _ point: b2Vec2) -> Float {
    b2Dot(plane.normal, point) - plane.offset
}

/// One-dimensional mass-spring-damper simulation. Returns the new velocity given the position and
/// time step. You can then compute the new position using:
/// position += timeStep * newVelocity
/// This drives towards a zero position. By using implicit integration we get a stable solution that
/// doesn't require transcendental functions.
@inline(__always)
public func b2SpringDamper(_ hertz: Float, _ dampingRatio: Float, _ position: Float, _ velocity: Float, _ timeStep: Float) -> Float {
    let omega = 2.0 * B2_PI * hertz
    let omegaH = omega * timeStep
    return (velocity - omega * omegaH * position) / (1.0 + 2.0 * dampingRatio * omegaH + omegaH * omegaH)
}
