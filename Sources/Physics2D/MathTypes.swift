//
//  MathTypes.swift
//  Physics2D
//
//  Box2D's math_types.h. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// 2D vector This can be used to represent a point or free vector
public struct b2Vec2: Equatable, Sendable {
    /// coordinates
    public var x: Float
    public var y: Float

    @inline(__always)
    public init(x: Float = 0, y: Float = 0) {
        self.x = x
        self.y = y
    }
}

/// Cosine and sine pair This uses a custom implementation designed for cross-platform determinism
public struct b2CosSin: Equatable, Sendable {
    /// cosine and sine
    public var cosine: Float
    public var sine: Float

    @inline(__always)
    public init(cosine: Float = 0, sine: Float = 0) {
        self.cosine = cosine
        self.sine = sine
    }
}

/// 2D rotation This is similar to using a complex number for rotation
public struct b2Rot: Equatable, Sendable {
    /// cosine and sine
    public var c: Float
    public var s: Float

    @inline(__always)
    public init(c: Float = 0, s: Float = 0) {
        self.c = c
        self.s = s
    }
}

/// A 2D rigid transform
public struct b2Transform: Equatable, Sendable {
    public var p: b2Vec2
    public var q: b2Rot

    @inline(__always)
    public init(p: b2Vec2 = b2Vec2(), q: b2Rot = b2Rot()) {
        self.p = p
        self.q = q
    }
}

/// A world position: a `b2Vec2`, as in Box2D's single precision build.
public typealias b2Pos = b2Vec2

/// A world transform: a `b2Transform`, as in Box2D's single precision build.
public typealias b2WorldTransform = b2Transform

/// A 2-by-2 Matrix
public struct b2Mat22: Equatable, Sendable {
    /// columns
    public var cx: b2Vec2
    public var cy: b2Vec2

    @inline(__always)
    public init(cx: b2Vec2 = b2Vec2(), cy: b2Vec2 = b2Vec2()) {
        self.cx = cx
        self.cy = cy
    }
}

/// Axis-aligned bounding box
public struct b2AABB: Equatable, Sendable {
    public var lowerBound: b2Vec2
    public var upperBound: b2Vec2

    @inline(__always)
    public init(lowerBound: b2Vec2 = b2Vec2(), upperBound: b2Vec2 = b2Vec2()) {
        self.lowerBound = lowerBound
        self.upperBound = upperBound
    }
}

/// separation = dot(normal, point) - offset
public struct b2Plane: Equatable, Sendable {
    public var normal: b2Vec2
    public var offset: Float

    @inline(__always)
    public init(normal: b2Vec2 = b2Vec2(), offset: Float = 0) {
        self.normal = normal
        self.offset = offset
    }
}

/// https://en.wikipedia.org/wiki/Pi
public let B2_PI: Float = 3.14159265359

public let b2Vec2_zero = b2Vec2(x: 0, y: 0)
public let b2Rot_identity = b2Rot(c: 1, s: 0)
public let b2Transform_identity = b2Transform(p: b2Vec2(x: 0, y: 0), q: b2Rot(c: 1, s: 0))
public let b2Mat22_zero = b2Mat22(cx: b2Vec2(x: 0, y: 0), cy: b2Vec2(x: 0, y: 0))
public let b2Pos_zero = b2Pos(x: 0, y: 0)
public let b2WorldTransform_identity = b2WorldTransform(p: b2Vec2(x: 0, y: 0), q: b2Rot(c: 1, s: 0))
