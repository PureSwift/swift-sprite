//
//  PhysicsWorld+Draw.swift
//  Physics2D
//
//  Box2D's physics_world.c, its debug drawing: `b2World_Draw`,
//  `b2DrawShape` and `DrawQueryCallback`. Also the `snprintf` the drawing
//  formats its strings with, which Embedded Swift doesn't have.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

private func b2DrawShape(
    _ draw: UnsafeMutablePointer<b2DebugDraw>, _ shape: UnsafeMutablePointer<b2Shape>, _ transform: b2WorldTransform,
    _ color: b2HexColor, _ drawChainNormals: Bool
) {
    switch shape.pointee.type {
    case b2_capsuleShape:
        let capsule = shape.capsule
        let p1 = b2TransformWorldPoint(transform, capsule.pointee.center1)
        let p2 = b2TransformWorldPoint(transform, capsule.pointee.center2)
        draw.pointee.DrawSolidCapsuleFcn!(p1, p2, capsule.pointee.radius, color, draw.pointee.context)

    case b2_circleShape:
        let circle = shape.circle
        draw.pointee.DrawSolidCircleFcn!(transform, circle.pointee.center, circle.pointee.radius, color, draw.pointee.context)

    case b2_polygonShape:
        let poly = shape.polygon
        draw.pointee.DrawSolidPolygonFcn!(
            transform, UnsafePointer(b2Address(of: &poly.pointee.vertices).base), poly.pointee.count, poly.pointee.radius, color,
            draw.pointee.context
        )

    case b2_segmentShape:
        let segment = shape.segment
        let p1 = b2TransformWorldPoint(transform, segment.pointee.point1)
        let p2 = b2TransformWorldPoint(transform, segment.pointee.point2)
        draw.pointee.DrawLineFcn!(p1, p2, color, draw.pointee.context)

    case b2_chainSegmentShape:
        let segment = b2Address(of: &shape.chainSegment.pointee.segment)
        let p1 = b2TransformWorldPoint(transform, segment.pointee.point1)
        let p2 = b2TransformWorldPoint(transform, segment.pointee.point2)
        draw.pointee.DrawLineFcn!(p1, p2, color, draw.pointee.context)
        draw.pointee.DrawPointFcn!(p2, 4.0, color, draw.pointee.context)

        if drawChainNormals {
            let c = b2LerpPos(p1, p2, 0.5)
            let e = b2Normalize(b2SubPos(p2, p1))
            let n = b2RightPerp(e)
            let L: Float = 0.2 * b2GetLengthUnitsPerMeter()
            draw.pointee.DrawLineFcn!(c, b2OffsetPos(c, b2MulSV(L, n)), b2_colorPaleGreen, draw.pointee.context)
        }

    default:
        break
    }
}

private struct DrawContext {
    var world: UnsafeMutablePointer<b2World>
    var draw: UnsafeMutablePointer<b2DebugDraw>
}

private func DrawQueryCallback(_ proxyId: Int32, _ userData: UInt64, _ context: UnsafeMutableRawPointer?) -> Bool {
    let shapeId = Int32(truncatingIfNeeded: userData)

    let drawContext = context!.assumingMemoryBound(to: DrawContext.self)
    let world = drawContext.pointee.world
    let draw = drawContext.pointee.draw

    let shape = b2Array_Get(world.pointee.shapes, shapeId)
    B2_ASSERT(shape.pointee.id == shapeId)
    let body = b2Array_Get(world.pointee.bodies, shape.pointee.bodyId)
    let bodySim = b2GetBodySim(world, body)

    b2SetBit(&world.pointee.debugBodySet, shape.pointee.bodyId)

    if draw.pointee.drawShapes {
        let color: b2HexColor

        if shape.pointee.material.customColor != 0 {
            color = b2HexColor(rawValue: shape.pointee.material.customColor)
        } else if body.pointee.type == b2_dynamicBody && body.pointee.mass == 0.0 {
            // Bad body
            color = b2_colorRed
        } else if body.pointee.setIndex == b2_disabledSet {
            color = b2_colorSlateGray
        } else if shape.pointee.sensorIndex != B2_NULL_INDEX {
            color = b2_colorWheat
        } else if bodySim.pointee.flags & b2_hadTimeOfImpact != 0 {
            color = b2_colorLime
        } else if (bodySim.pointee.flags & b2_isBullet != 0) && body.pointee.setIndex == b2_awakeSet {
            color = b2_colorTurquoise
        } else if body.pointee.flags & b2_isSpeedCapped != 0 {
            color = b2_colorYellow
        } else if bodySim.pointee.flags & b2_isFast != 0 {
            color = b2_colorSalmon
        } else if body.pointee.type == b2_staticBody {
            color = b2_colorPaleGreen
        } else if body.pointee.type == b2_kinematicBody {
            color = b2_colorRoyalBlue
        } else if body.pointee.setIndex == b2_awakeSet {
            color = b2_colorPink
        } else {
            color = b2_colorGray
        }

        b2DrawShape(draw, shape, bodySim.pointee.transform, color, draw.pointee.drawChainNormals)
    }

    if draw.pointee.drawBounds {
        draw.pointee.DrawBoundsFcn!(world.pointee.fatAABBs.data![shapeId], b2_colorGold, draw.pointee.context)
    }

    return true
}

// todo this has varying order for moving shapes, causing flicker when overlapping shapes are moving
// solution: display order by shape id modulus 3, keep 3 buckets in GLSolid* and flush in 3 passes.
/// Call this to draw shapes and other debug draw data
public func b2World_Draw(_ worldId: b2WorldId, _ draw: UnsafeMutablePointer<b2DebugDraw>) {
    let world = b2GetWorldFromId(worldId)
    B2_ASSERT(world.pointee.locked == false)
    if world.pointee.locked {
        return
    }

    B2_ASSERT(b2IsValidAABB(draw.pointee.drawingBounds))

    let k_axisScale: Float = 0.3
    let speculativeColor = b2_colorGainsboro
    let addColor = b2_colorGreen
    let persistColor = b2_colorBlue
    let normalColor = b2_colorDimGray
    let impulseColor = b2_colorMagenta
    let frictionColor = b2_colorYellow

    let bodyCapacity = b2GetIdCapacity(world.pointee.bodyIdPool)
    b2SetBitCountAndClear(&world.pointee.debugBodySet, bodyCapacity)

    let jointCapacity = b2GetIdCapacity(world.pointee.jointIdPool)
    b2SetBitCountAndClear(&world.pointee.debugJointSet, jointCapacity)

    let contactCapacity = b2GetIdCapacity(world.pointee.contactIdPool)
    b2SetBitCountAndClear(&world.pointee.debugContactSet, contactCapacity)

    let islandCapacity = b2GetIdCapacity(world.pointee.islandIdPool)
    b2SetBitCountAndClear(&world.pointee.debugIslandSet, islandCapacity)

    var drawContext = DrawContext(world: world, draw: draw)

    withUnsafeMutablePointer(to: &drawContext) { drawContext in
        var i: Int32 = 0
        while i < Int32(b2_bodyTypeCount.rawValue) {
            _ = b2DynamicTree_OverlapAABBAll(world.pointee.broadPhase.trees[i], draw.pointee.drawingBounds) {
                DrawQueryCallback($0, $1, UnsafeMutableRawPointer(drawContext))
            }
            i += 1
        }
    }

    let wordCount = world.pointee.debugBodySet.blockCount
    let bits = world.pointee.debugBodySet.bits
    var k: UInt32 = 0
    while k < wordCount {
        var word = bits![Int(k)]
        while word != 0 {
            let ctz = b2CTZ64(word)
            let bodyId = 64 * k + ctz

            let body = b2Array_Get(world.pointee.bodies, Int32(bodyId))

            if draw.pointee.drawBodyNames && body.pointee.name[0] != 0 {
                let offset = b2Vec2(x: 0.1, y: 0.1)
                let bodySim = b2GetBodySim(world, body)

                let transform = b2WorldTransform(p: bodySim.pointee.center, q: bodySim.pointee.transform.q)
                let p = b2TransformWorldPoint(transform, offset)
                draw.pointee.DrawStringFcn!(p, UnsafePointer(b2Address(of: &body.pointee.name).base), b2_colorWhiteSmoke, draw.pointee.context)
            }

            if draw.pointee.drawMass && body.pointee.type == b2_dynamicBody {
                let offset = b2Vec2(x: 0.1, y: 0.1)
                let bodySim = b2GetBodySim(world, body)

                let transform = b2WorldTransform(p: bodySim.pointee.center, q: bodySim.pointee.transform.q)
                draw.pointee.DrawLineFcn!(bodySim.pointee.center0, bodySim.pointee.center, b2_colorWhiteSmoke, draw.pointee.context)
                draw.pointee.DrawTransformFcn!(transform, draw.pointee.context)

                let p = b2TransformWorldPoint(transform, offset)
                b2DrawFormat(32) { buffer in
                    // snprintf( buffer, 32, "  %.2f", body->mass )
                    buffer.append("  ")
                    buffer.appendFixed(body.pointee.mass, 2)
                    draw.pointee.DrawStringFcn!(p, buffer.string, b2_colorWhite, draw.pointee.context)
                }
            }

            if draw.pointee.drawJoints {
                var jointKey = body.pointee.headJointKey
                while jointKey != B2_NULL_INDEX {
                    let jointId = jointKey >> 1
                    let edgeIndex = jointKey & 1
                    let joint = b2Array_Get(world.pointee.joints, jointId)

                    // avoid double draw
                    if b2GetBit(world.pointee.debugJointSet, jointId) == false {
                        b2DrawJoint(draw, world, joint)
                        b2SetBit(&world.pointee.debugJointSet, jointId)
                    }

                    jointKey = joint.pointee.edges[edgeIndex].nextKey
                }
            }

            let linearSlop = B2_LINEAR_SLOP
            if draw.pointee.drawContacts && body.pointee.type == b2_dynamicBody {
                var contactKey = body.pointee.headContactKey
                while contactKey != B2_NULL_INDEX {
                    let contactId = contactKey >> 1
                    let edgeIndex = contactKey & 1
                    let contact = b2Array_Get(world.pointee.contacts, contactId)
                    contactKey = contact.pointee.edges[edgeIndex].nextKey

                    // avoid double draw
                    if b2GetBit(world.pointee.debugContactSet, contactId) == false {
                        let contactSim = b2GetContactSim(world, contact)
                        let bodyA = b2Array_Get(world.pointee.bodies, contact.pointee.edges[0].bodyId)
                        let bodySimA = b2GetBodySim(world, bodyA)
                        let bodyB = b2Array_Get(world.pointee.bodies, contact.pointee.edges[1].bodyId)
                        let bodySimB = b2GetBodySim(world, bodyB)
                        let pointCount = contactSim.pointee.manifold.pointCount
                        let normal = contactSim.pointee.manifold.normal

                        b2DrawFormat(32) { buffer in
                            var j: Int32 = 0
                            while j < pointCount {
                                let mp = b2Address(of: &contactSim.pointee.manifold.points).base + j

                                let p: b2Pos
                                if draw.pointee.drawAnchorA {
                                    p = b2OffsetPos(bodySimA.pointee.center, mp.pointee.anchorA)
                                } else {
                                    p = b2OffsetPos(bodySimB.pointee.center, mp.pointee.anchorB)
                                }

                                if draw.pointee.drawGraphColors && contact.pointee.colorIndex != B2_NULL_INDEX {
                                    // graph color
                                    let pointSize: Float = contact.pointee.colorIndex == B2_OVERFLOW_INDEX ? 7.5 : 5.0
                                    draw.pointee.DrawPointFcn!(p, pointSize, b2GetGraphColor(contact.pointee.colorIndex), draw.pointee.context)
                                    // m_context->draw.DrawString(point->position, "%d", point->color);
                                } else if mp.pointee.separation > linearSlop {
                                    // Speculative
                                    draw.pointee.DrawPointFcn!(p, 5.0, speculativeColor, draw.pointee.context)
                                } else if mp.pointee.persisted == false {
                                    // Add
                                    draw.pointee.DrawPointFcn!(p, 10.0, addColor, draw.pointee.context)
                                } else if mp.pointee.persisted == true {
                                    // Persist
                                    draw.pointee.DrawPointFcn!(p, 5.0, persistColor, draw.pointee.context)
                                }

                                if draw.pointee.drawContactNormals {
                                    let p1 = p
                                    let p2 = b2OffsetPos(p1, b2MulSV(k_axisScale, normal))
                                    draw.pointee.DrawLineFcn!(p1, p2, normalColor, draw.pointee.context)

                                    // snprintf( buffer, B2_ARRAY_COUNT( buffer ), " %.2f", mp->separation )
                                    buffer.reset()
                                    buffer.append(" ")
                                    buffer.appendFixed(mp.pointee.separation, 2)
                                    draw.pointee.DrawStringFcn!(p1, buffer.string, b2_colorWhite, draw.pointee.context)
                                } else if draw.pointee.drawContactForces {
                                    // todo validate
                                    // multiply by one-half due to relax iteration
                                    let force = 0.5 * mp.pointee.totalNormalImpulse * world.pointee.inv_dt
                                    let p1 = p
                                    let p2 = b2OffsetPos(p1, b2MulSV(draw.pointee.forceScale * force, normal))
                                    draw.pointee.DrawLineFcn!(p1, p2, impulseColor, draw.pointee.context)
                                    // snprintf( buffer, B2_ARRAY_COUNT( buffer ), "%.1f", force )
                                    buffer.reset()
                                    buffer.appendFixed(force, 1)
                                    draw.pointee.DrawStringFcn!(p1, buffer.string, b2_colorWhite, draw.pointee.context)
                                }

                                if draw.pointee.drawContactFeatures {
                                    // snprintf( buffer, B2_ARRAY_COUNT( buffer ), "%d", mp->id )
                                    buffer.reset()
                                    buffer.appendInt(Int32(mp.pointee.id))
                                    draw.pointee.DrawStringFcn!(p, buffer.string, b2_colorOrange, draw.pointee.context)
                                }

                                if draw.pointee.drawFrictionForces {
                                    let force = 0.5 * mp.pointee.tangentImpulse * world.pointee.inv_h
                                    let tangent = b2RightPerp(normal)
                                    let p1 = p
                                    let p2 = b2OffsetPos(p1, b2MulSV(draw.pointee.forceScale * force, tangent))
                                    draw.pointee.DrawLineFcn!(p1, p2, frictionColor, draw.pointee.context)
                                    // snprintf( buffer, B2_ARRAY_COUNT( buffer ), "%.1f", force )
                                    buffer.reset()
                                    buffer.appendFixed(force, 1)
                                    draw.pointee.DrawStringFcn!(p1, buffer.string, b2_colorWhite, draw.pointee.context)
                                }

                                j += 1
                            }
                        }

                        b2SetBit(&world.pointee.debugContactSet, contactId)
                    }

                    contactKey = contact.pointee.edges[edgeIndex].nextKey
                }
            }

            if draw.pointee.drawIslands {
                let islandId = body.pointee.islandId
                if islandId != B2_NULL_INDEX && b2GetBit(world.pointee.debugIslandSet, islandId) == false {
                    let island = world.pointee.islands.data! + islandId
                    if island.pointee.setIndex == B2_NULL_INDEX {
                        // As in C, this skips clearing the bit below.
                        continue
                    }

                    var shapeCount: Int32 = 0
                    var aabb = b2AABB(
                        lowerBound: b2Vec2(x: FLT_MAX, y: FLT_MAX),
                        upperBound: b2Vec2(x: -FLT_MAX, y: -FLT_MAX)
                    )

                    var bodyIndex: Int32 = 0
                    while bodyIndex < island.pointee.bodies.count {
                        let islandBodyId = island.pointee.bodies.data![bodyIndex]
                        let islandBody = b2Array_Get(world.pointee.bodies, islandBodyId)
                        var shapeId = islandBody.pointee.headShapeId
                        while shapeId != B2_NULL_INDEX {
                            let shape = b2Array_Get(world.pointee.shapes, shapeId)
                            aabb = b2AABB_Union(aabb, world.pointee.fatAABBs.data![shapeId])
                            shapeCount += 1
                            shapeId = shape.pointee.nextShapeId
                        }
                        bodyIndex += 1
                    }

                    if shapeCount > 0 {
                        draw.pointee.DrawBoundsFcn!(aabb, b2_colorOrangeRed, draw.pointee.context)
                    }

                    b2SetBit(&world.pointee.debugIslandSet, islandId)
                }
            }

            // Clear the smallest set bit
            word = word & (word - 1)
        }
        k += 1
    }
}

// MARK: snprintf

/// C's `char buffer[size]` written by `snprintf`, for the formats Box2D's
/// drawing uses: text, `%d`, `%.Nf` and `%g`. A float is formatted from
/// its exact decimal value, rounded to nearest with ties to even, as
/// glibc and Apple's libc do. Output past `size - 1` characters is cut,
/// and the buffer stays nul terminated, as `snprintf` does.
struct b2DrawFormatBuffer {
    let buffer: UnsafeMutablePointer<CChar>
    let size: Int

    /// The length the whole output would have: `snprintf`'s result.
    var length: Int = 0

    /// The nul-terminated text.
    var string: UnsafePointer<CChar> {
        UnsafePointer(buffer)
    }

    init(_ buffer: UnsafeMutablePointer<CChar>, _ size: Int) {
        self.buffer = buffer
        self.size = size
        buffer[0] = 0
    }

    /// Start over, as a new `snprintf` into the same buffer.
    mutating func reset() {
        length = 0
        buffer[0] = 0
    }

    mutating func appendCharacter(_ c: UInt8) {
        if length < size - 1 {
            buffer[length] = CChar(bitPattern: c)
            buffer[length + 1] = 0
        }
        length += 1
    }

    mutating func append(_ text: StaticString) {
        text.withUTF8Buffer { utf8 in
            for c in utf8 {
                appendCharacter(c)
            }
        }
    }

    private mutating func appendDigit(_ d: UInt8) {
        appendCharacter(UInt8(ascii: "0") + d)
    }

    /// `%d`
    mutating func appendInt(_ value: Int32) {
        var magnitude = value.magnitude
        if value < 0 {
            appendCharacter(UInt8(ascii: "-"))
        }

        var digits: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8) = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        var count = 0
        withUnsafeMutableBytes(of: &digits) { digits in
            repeat {
                digits[count] = UInt8(magnitude % 10)
                magnitude /= 10
                count += 1
            } while magnitude != 0
        }

        withUnsafeBytes(of: &digits) { digits in
            var i = count - 1
            while i >= 0 {
                appendDigit(digits[i])
                i -= 1
            }
        }
    }

    /// The sign, and `inf` or `nan`; true if that is the whole number. A nan
    /// has no sign, as Apple's libc prints it (glibc prints `-nan`).
    private mutating func appendSpecial(_ value: Float) -> Bool {
        if value.isNaN {
            append("nan")
            return true
        }

        if value.sign == .minus {
            appendCharacter(UInt8(ascii: "-"))
        }

        if value.isInfinite {
            append("inf")
            return true
        }

        return false
    }

    /// `%.Nf`, with `precision` N.
    mutating func appendFixed(_ value: Float, _ precision: Int) {
        if appendSpecial(value) {
            return
        }

        b2WithExactDecimal(value) { digits, count, point in
            b2RoundDecimal(digits, &count, &point, point + precision)
            appendFixedDigits(digits, count, point, precision, false)
        }
    }

    /// `%g`: six significant digits, in `%e` style when the exponent is
    /// below -4 or at least six, else in `%f` style, without trailing zeros.
    mutating func appendGeneral(_ value: Float) {
        if appendSpecial(value) {
            return
        }

        let P = 6

        b2WithExactDecimal(value) { digits, count, point in
            var X = 0
            if count > 0 {
                b2RoundDecimal(digits, &count, &point, P)
                X = point - 1
            }

            if P > X && X >= -4 {
                // Rounding to P - 1 - X decimals is rounding to P digits, done above.
                appendFixedDigits(digits, count, point, P - 1 - X, true)
                return
            }

            // %e style: one digit, the point and P - 1 digits, trailing zeros removed
            appendDigit(count > 0 ? digits[0] : 0)

            var last = P - 1
            while last > 0 && (last >= count || digits[last] == 0) {
                last -= 1
            }

            if last > 0 {
                appendCharacter(UInt8(ascii: "."))
                var j = 1
                while j <= last {
                    appendDigit(j < count ? digits[j] : 0)
                    j += 1
                }
            }

            appendCharacter(UInt8(ascii: "e"))
            appendCharacter(X < 0 ? UInt8(ascii: "-") : UInt8(ascii: "+"))
            let exponent = X < 0 ? -X : X
            if exponent < 10 {
                appendDigit(0)
            }
            appendInt(Int32(exponent))
        }
    }

    /// The digits of 0.d0d1d2... × 10^point in `%f` style with `precision`
    /// decimals, the digits past `count` being zeros.
    private mutating func appendFixedDigits(
        _ digits: UnsafeMutablePointer<UInt8>, _ count: Int, _ point: Int, _ precision: Int, _ removeTrailingZeros: Bool
    ) {
        if point <= 0 {
            appendDigit(0)
        } else {
            var i = 0
            while i < point {
                appendDigit(i < count ? digits[i] : 0)
                i += 1
            }
        }

        var decimals = precision
        if removeTrailingZeros {
            while decimals > 0 {
                let index = point + decimals - 1
                if index >= 0 && index < count && digits[index] != 0 {
                    break
                }
                decimals -= 1
            }
        }

        if decimals > 0 {
            appendCharacter(UInt8(ascii: "."))
            var j = 0
            while j < decimals {
                let index = point + j
                appendDigit(index >= 0 && index < count ? digits[index] : 0)
                j += 1
            }
        }
    }
}

/// C's `char buffer[size]` for `snprintf`, on the stack.
@inline(__always)
func b2DrawFormat(_ size: Int, _ body: (inout b2DrawFormatBuffer) -> Void) {
    withUnsafeTemporaryAllocation(of: CChar.self, capacity: size) { storage in
        var buffer = b2DrawFormatBuffer(storage.baseAddress!, size)
        body(&buffer)
    }
}

/// The exact decimal value of a finite float's magnitude, which `printf`
/// receives promoted to double without change: `count` digits, most
/// significant first and nonzero, with the value 0.d0d1d2... × 10^point.
/// Zero has no digits.
private func b2WithExactDecimal(
    _ value: Float, _ body: (UnsafeMutablePointer<UInt8>, inout Int, inout Int) -> Void
) {
    // 2^104 × 2^24 has 39 digits; 2^24 × 5^149 has 112.
    withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 128) { storage in
        let digits = storage.baseAddress!

        let bits = value.bitPattern & 0x7FFF_FFFF
        let biasedExponent = Int(bits >> 23)
        let fraction = bits & 0x007F_FFFF

        var count = 0
        var point = 0

        if bits != 0 {
            // value = m × 2^e
            var m: UInt32
            let e: Int
            if biasedExponent == 0 {
                m = fraction
                e = -149
            } else {
                m = fraction | 0x0080_0000
                e = biasedExponent - 150
            }

            // The integer m × 2^e, or m × 5^-e = value × 10^-e, least significant digit first
            while m != 0 {
                digits[count] = UInt8(m % 10)
                m /= 10
                count += 1
            }

            let factor: UInt32 = e >= 0 ? 2 : 5
            var n = e >= 0 ? e : -e
            while n > 0 {
                var carry: UInt32 = 0
                var i = 0
                while i < count {
                    let v = UInt32(digits[i]) * factor + carry
                    digits[i] = UInt8(v % 10)
                    carry = v / 10
                    i += 1
                }
                while carry != 0 {
                    digits[count] = UInt8(carry % 10)
                    carry /= 10
                    count += 1
                }
                n -= 1
            }

            // Most significant first
            var lo = 0
            var hi = count - 1
            while lo < hi {
                let t = digits[lo]
                digits[lo] = digits[hi]
                digits[hi] = t
                lo += 1
                hi -= 1
            }

            point = e >= 0 ? count : count + e
        }

        body(digits, &count, &point)
    }
}

/// Round 0.d0d1d2... × 10^point to its first `keep` digits, to nearest with
/// ties to even. A carry out of the first digit moves the point.
private func b2RoundDecimal(_ digits: UnsafeMutablePointer<UInt8>, _ count: inout Int, _ point: inout Int, _ keep: Int) {
    if keep >= count {
        return
    }

    if keep < 0 {
        // Below half of the last place kept: zero
        count = 0
        return
    }

    let first = digits[keep]
    var roundUp: Bool
    if first > 5 {
        roundUp = true
    } else if first < 5 {
        roundUp = false
    } else {
        roundUp = false
        var i = keep + 1
        while i < count {
            if digits[i] != 0 {
                roundUp = true
                break
            }
            i += 1
        }

        if roundUp == false {
            // A tie: to even
            roundUp = keep > 0 && digits[keep - 1] & 1 == 1
        }
    }

    count = keep

    if roundUp {
        var i = keep - 1
        while i >= 0 {
            if digits[i] == 9 {
                digits[i] = 0
                i -= 1
            } else {
                digits[i] += 1
                break
            }
        }

        if i < 0 {
            // Carry out of the first digit: 0.999 becomes 1.000
            digits[0] = 1
            if count == 0 {
                count = 1
            }
            point += 1
        }
    }
}
