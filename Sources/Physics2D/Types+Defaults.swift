//
//  Types+Defaults.swift
//  Physics2D
//
//  Box2D's types.c, and the default joint definitions of joint.c.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Use this to initialize your world definition
/// @ingroup world
public func b2DefaultWorldDef() -> b2WorldDef {
    let lengthUnits = b2GetLengthUnitsPerMeter()

    var def = b2WorldDef()
    def.gravity.x = 0.0
    def.gravity.y = -10.0
    def.hitEventThreshold = 1.0 * lengthUnits
    def.restitutionThreshold = 1.0 * lengthUnits
    def.restitutionIterations = 2
    def.enableRestitutionPropagation = false
    def.contactSpeed = 3.0 * lengthUnits
    def.contactHertz = 30.0
    def.contactDampingRatio = 10.0
    // 400 meters per second, faster than the speed of sound
    def.maximumLinearSpeed = 400.0 * lengthUnits
    def.enableSleep = true
    def.enableContinuous = true
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your body definition
/// @ingroup body
public func b2DefaultBodyDef() -> b2BodyDef {
    var def = b2BodyDef()
    def.type = b2_staticBody
    def.rotation = b2Rot_identity
    def.safetyFactor = 0.5
    def.sleepThreshold = 0.05 * b2GetLengthUnitsPerMeter()
    def.gravityScale = 1.0
    def.enableSleep = true
    def.enableContactRecycling = true
    def.isAwake = true
    def.isEnabled = true
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your filter
/// @ingroup shape
public func b2DefaultFilter() -> b2Filter {
    b2Filter(categoryBits: B2_DEFAULT_CATEGORY_BITS, maskBits: B2_DEFAULT_MASK_BITS, groupIndex: 0)
}

/// Use this to initialize your query filter
/// @ingroup shape
public func b2DefaultQueryFilter() -> b2QueryFilter {
    b2QueryFilter(categoryBits: B2_DEFAULT_CATEGORY_BITS, maskBits: B2_DEFAULT_MASK_BITS)
}

/// Use this to initialize your shape definition
/// @ingroup shape
public func b2DefaultShapeDef() -> b2ShapeDef {
    var def = b2ShapeDef()
    def.material.friction = 0.6
    def.density = 1.0
    def.filter = b2DefaultFilter()
    def.updateBodyMass = true
    def.invokeContactCreation = true
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your surface material
/// @ingroup shape
public func b2DefaultSurfaceMaterial() -> b2SurfaceMaterial {
    b2SurfaceMaterial(friction: 0.6)
}

/// C's `static b2SurfaceMaterial defaultMaterial` in `b2DefaultChainDef`: one
/// material that every default chain definition points to.
nonisolated(unsafe) private let b2_defaultChainMaterial: UnsafeMutablePointer<b2SurfaceMaterial> = {
    let material = UnsafeMutablePointer<b2SurfaceMaterial>.allocate(capacity: 1)
    material.initialize(to: b2SurfaceMaterial(friction: 0.6))
    return material
}()

/// Use this to initialize your chain definition
/// @ingroup chain
public func b2DefaultChainDef() -> b2ChainDef {
    var def = b2ChainDef()
    def.materials = UnsafePointer(b2_defaultChainMaterial)
    def.materialCount = 1

    // using infinity as a sentinel
    def.ghost1.x = .infinity
    def.ghost1.y = .infinity
    def.ghost2.x = .infinity
    def.ghost2.y = .infinity

    def.filter = b2DefaultFilter()
    def.internalValue = B2_SECRET_COOKIE
    return def
}

private func b2EmptyDrawPolygon(
    _ transform: b2WorldTransform, _ vertices: UnsafePointer<b2Vec2>?, _ vertexCount: Int32, _ color: b2HexColor,
    _ context: UnsafeMutableRawPointer?
) {}

private func b2EmptyDrawSolidPolygon(
    _ transform: b2WorldTransform, _ vertices: UnsafePointer<b2Vec2>?, _ vertexCount: Int32, _ radius: Float,
    _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
) {}

private func b2EmptyDrawCircle(_ center: b2Pos, _ radius: Float, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?) {}

private func b2EmptyDrawSolidCircle(
    _ transform: b2WorldTransform, _ center: b2Vec2, _ radius: Float, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?
) {}

private func b2EmptyDrawSolidCapsule(_ p1: b2Pos, _ p2: b2Pos, _ radius: Float, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?) {}

private func b2EmptyDrawSegment(_ p1: b2Pos, _ p2: b2Pos, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?) {}

private func b2EmptyDrawTransform(_ transform: b2WorldTransform, _ context: UnsafeMutableRawPointer?) {}

private func b2EmptyDrawPoint(_ p: b2Pos, _ size: Float, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?) {}

private func b2EmptyDrawString(_ p: b2Pos, _ s: UnsafePointer<CChar>?, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?) {}

private func b2EmptyDrawBounds(_ aabb: b2AABB, _ color: b2HexColor, _ context: UnsafeMutableRawPointer?) {}

/// Use this to initialize your drawing interface. This allows you to implement a subset of the
/// drawing functions.
/// @ingroup debug
public func b2DefaultDebugDraw() -> b2DebugDraw {
    var draw = b2DebugDraw()

    // These allow the user to skip some implementations and not hit null exceptions.
    // (Closures, as Swift 6 can't yet convert a function name to `@convention(thin)`.)
    draw.DrawPolygonFcn = { a, b, c, d, e in b2EmptyDrawPolygon(a, b, c, d, e) }
    draw.DrawSolidPolygonFcn = { a, b, c, d, e, f in b2EmptyDrawSolidPolygon(a, b, c, d, e, f) }
    draw.DrawCircleFcn = { a, b, c, d in b2EmptyDrawCircle(a, b, c, d) }
    draw.DrawSolidCircleFcn = { a, b, c, d, e in b2EmptyDrawSolidCircle(a, b, c, d, e) }
    draw.DrawSolidCapsuleFcn = { a, b, c, d, e in b2EmptyDrawSolidCapsule(a, b, c, d, e) }
    draw.DrawLineFcn = { a, b, c, d in b2EmptyDrawSegment(a, b, c, d) }
    draw.DrawTransformFcn = { a, b in b2EmptyDrawTransform(a, b) }
    draw.DrawPointFcn = { a, b, c, d in b2EmptyDrawPoint(a, b, c, d) }
    draw.DrawStringFcn = { a, b, c, d in b2EmptyDrawString(a, b, c, d) }
    draw.DrawBoundsFcn = { a, b, c in b2EmptyDrawBounds(a, b, c) }

    draw.drawingBounds.lowerBound = b2Vec2(x: -FLT_MAX, y: -FLT_MAX)
    draw.drawingBounds.upperBound = b2Vec2(x: FLT_MAX, y: FLT_MAX)
    draw.forceScale = 1.0
    draw.jointScale = 1.0
    draw.drawShapes = true
    return draw
}

// MARK: joint.c

private func b2DefaultJointDef() -> b2JointDef {
    var def = b2JointDef()
    def.localFrameA.q = b2Rot_identity
    def.localFrameB.q = b2Rot_identity
    def.forceThreshold = FLT_MAX
    def.torqueThreshold = FLT_MAX
    def.constraintHertz = 60.0
    def.constraintDampingRatio = 2.0
    def.drawScale = b2GetLengthUnitsPerMeter()
    return def
}

/// Use this to initialize your joint definition
/// @ingroup distance_joint
public func b2DefaultDistanceJointDef() -> b2DistanceJointDef {
    var def = b2DistanceJointDef()
    def.base = b2DefaultJointDef()
    def.lowerSpringForce = -FLT_MAX
    def.upperSpringForce = FLT_MAX
    def.length = 1.0
    def.maxLength = B2_HUGE
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your joint definition
/// @ingroup filter_joint
public func b2DefaultFilterJointDef() -> b2FilterJointDef {
    var def = b2FilterJointDef()
    def.base = b2DefaultJointDef()
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your joint definition
/// @ingroup motor_joint
public func b2DefaultMotorJointDef() -> b2MotorJointDef {
    var def = b2MotorJointDef()
    def.base = b2DefaultJointDef()
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your joint definition
/// @ingroup mover_joint
public func b2DefaultMoverJointDef() -> b2MoverJointDef {
    var def = b2MoverJointDef()
    def.base = b2DefaultJointDef()
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your joint definition
/// @ingroup pogo_joint
public func b2DefaultPogoJointDef() -> b2PogoJointDef {
    var def = b2PogoJointDef()
    def.base = b2DefaultJointDef()
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your joint definition
/// @ingroup prismatic_joint
public func b2DefaultPrismaticJointDef() -> b2PrismaticJointDef {
    var def = b2PrismaticJointDef()
    def.base = b2DefaultJointDef()
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your joint definition.
/// @ingroup revolute_joint
public func b2DefaultRevoluteJointDef() -> b2RevoluteJointDef {
    var def = b2RevoluteJointDef()
    def.base = b2DefaultJointDef()
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your joint definition
/// @ingroup weld_joint
public func b2DefaultWeldJointDef() -> b2WeldJointDef {
    var def = b2WeldJointDef()
    def.base = b2DefaultJointDef()
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your joint definition
/// @ingroup wheel_joint
public func b2DefaultWheelJointDef() -> b2WheelJointDef {
    var def = b2WheelJointDef()
    def.base = b2DefaultJointDef()
    def.enableSpring = true
    def.hertz = 1.0
    def.dampingRatio = 0.7
    def.internalValue = B2_SECRET_COOKIE
    return def
}

/// Use this to initialize your explosion definition
/// @ingroup world
public func b2DefaultExplosionDef() -> b2ExplosionDef {
    var def = b2ExplosionDef()
    def.maskBits = B2_DEFAULT_MASK_BITS
    return def
}
