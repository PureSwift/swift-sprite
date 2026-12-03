//
//  ShapeTypes.swift
//  Physics2D
//
//  The types of Box2D's shape.h and its inline functions, and geometry.c's
//  `b2ComputeFatShapeAABB`, which takes a shape. The functions of shape.c
//  are in Pending/Shape.swift. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

struct b2Shape {
    var id: Int32 = 0
    var bodyId: Int32 = 0
    var prevShapeId: Int32 = 0
    var nextShapeId: Int32 = 0
    var sensorIndex: Int32 = 0
    var type = b2ShapeType(rawValue: 0)
    var material = b2SurfaceMaterial()
    var density: Float = 0
    var aabbMargin: Float = 0
    var aabb = b2AABB()
    var localCentroid = b2Vec2()
    var proxyKey: Int32 = 0
    var filter = b2Filter()
    var userData: UnsafeMutableRawPointer? = nil

    /// C's anonymous union of `capsule`, `circle`, `polygon`, `segment` and
    /// `chainSegment`, laid out as C's: the largest member, the polygon, is
    /// stored, and the others are views of its first bytes. Writing one
    /// member overwrites the first bytes of the others, as in C.
    var polygon = b2Polygon()

    var generation: UInt16 = 0
    var enableSensorEvents: Bool = false
    var enableContactEvents: Bool = false
    var enableCustomFiltering: Bool = false
    var enableHitEvents: Bool = false
    var enablePreSolveEvents: Bool = false

    /// The union member `capsule`.
    var capsule: b2Capsule {
        @inline(__always) get { withUnsafeBytes(of: polygon) { $0.load(as: b2Capsule.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &polygon) { $0.storeBytes(of: newValue, as: b2Capsule.self) } }
    }

    /// The union member `circle`.
    var circle: b2Circle {
        @inline(__always) get { withUnsafeBytes(of: polygon) { $0.load(as: b2Circle.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &polygon) { $0.storeBytes(of: newValue, as: b2Circle.self) } }
    }

    /// The union member `segment`.
    var segment: b2Segment {
        @inline(__always) get { withUnsafeBytes(of: polygon) { $0.load(as: b2Segment.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &polygon) { $0.storeBytes(of: newValue, as: b2Segment.self) } }
    }

    /// The union member `chainSegment`.
    var chainSegment: b2ChainSegment {
        @inline(__always) get { withUnsafeBytes(of: polygon) { $0.load(as: b2ChainSegment.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &polygon) { $0.storeBytes(of: newValue, as: b2ChainSegment.self) } }
    }
}

extension UnsafeMutablePointer where Pointee == b2Shape {
    // C's `&shape->circle` and the like: a union member in place.

    @inline(__always)
    var capsule: UnsafeMutablePointer<b2Capsule> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.polygon)).assumingMemoryBound(to: b2Capsule.self)
    }

    @inline(__always)
    var circle: UnsafeMutablePointer<b2Circle> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.polygon)).assumingMemoryBound(to: b2Circle.self)
    }

    @inline(__always)
    var polygon: UnsafeMutablePointer<b2Polygon> {
        b2Address(of: &pointee.polygon)
    }

    @inline(__always)
    var segment: UnsafeMutablePointer<b2Segment> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.polygon)).assumingMemoryBound(to: b2Segment.self)
    }

    @inline(__always)
    var chainSegment: UnsafeMutablePointer<b2ChainSegment> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.polygon)).assumingMemoryBound(to: b2ChainSegment.self)
    }
}

struct b2ChainShape {
    var id: Int32 = 0
    var bodyId: Int32 = 0
    var nextChainId: Int32 = 0
    var segmentCount: Int32 = 0
    var generation: UInt16 = 0
    var shapeIndices: UnsafeMutablePointer<Int32>? = nil
}

struct b2ShapeExtent {
    var minExtent: Float = 0
    var maxExtent: Float = 0
}

/// Sensors are shapes that live in the broad-phase but never have contacts.
/// At the end of the time step all sensors are queried for overlap with any other shapes.
/// Sensors ignore body type and sleeping.
/// Sensors generate events when there is a new overlap or and overlap disappears.
/// The sensor overlaps don't get cleared until the next time step regardless of the overlapped
/// shapes being destroyed.
/// When a sensor is destroyed.
struct b2SensorOverlaps {
    var overlaps = b2Array<Int32>()
}

// MARK: Inline functions

@inline(__always)
func b2GetShapeRadius(_ shape: UnsafePointer<b2Shape>) -> Float {
    switch shape.pointee.type {
    case b2_capsuleShape:
        return shape.pointee.capsule.radius
    case b2_circleShape:
        return shape.pointee.circle.radius
    case b2_polygonShape:
        return shape.pointee.polygon.radius
    default:
        return 0.0
    }
}

@inline(__always)
func b2ShouldShapesCollide(_ filterA: b2Filter, _ filterB: b2Filter) -> Bool {
    if filterA.groupIndex == filterB.groupIndex && filterA.groupIndex != 0 {
        return filterA.groupIndex > 0
    }

    return (filterA.maskBits & filterB.categoryBits) != 0 && (filterA.categoryBits & filterB.maskBits) != 0
}

@inline(__always)
func b2ShouldQueryCollide(_ shapeFilter: b2Filter, _ queryFilter: b2QueryFilter) -> Bool {
    (shapeFilter.categoryBits & queryFilter.maskBits) != 0 && (shapeFilter.maskBits & queryFilter.categoryBits) != 0
}

// MARK: geometry.c

/// Conservative world AABB for a shape, inflated by extra margin. In large world mode this is
/// computed in double and rounded outward so the inflation is not lost far from the origin.
func b2ComputeFatShapeAABB(_ shape: UnsafePointer<b2Shape>, _ xf: b2WorldTransform, _ extra: Float) -> b2AABB {
    switch shape.pointee.type {
    case b2_capsuleShape:
        return b2ComputeCapsuleFatAABB(shape.pointee.capsule, xf, extra)
    case b2_circleShape:
        return b2ComputeCircleFatAABB(shape.pointee.circle, xf, extra)
    case b2_polygonShape:
        return b2ComputePolygonFatAABB(shape.pointee.polygon, xf, extra)
    case b2_segmentShape:
        return b2ComputeSegmentFatAABB(shape.pointee.segment, xf, extra)
    case b2_chainSegmentShape:
        return b2ComputeSegmentFatAABB(shape.pointee.chainSegment.segment, xf, extra)
    default:
        B2_ASSERT(false)
        let empty = b2AABB(lowerBound: b2Vec2(x: 0.0, y: 0.0), upperBound: b2Vec2(x: 0.0, y: 0.0))
        return empty
    }
}
