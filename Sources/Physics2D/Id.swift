//
//  Id.swift
//  Physics2D
//
//  Box2D's id.h. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  These ids serve as handles to internal Box2D objects. These should be
//  considered opaque data and passed by value. All ids are considered null
//  if initialized to zero: `b2BodyId()` is null.
//

/// World id references a world instance. This should be treated as an opaque handle.
public struct b2WorldId: Sendable {
    public var index1: UInt16
    public var generation: UInt16

    public init(index1: UInt16 = 0, generation: UInt16 = 0) {
        self.index1 = index1
        self.generation = generation
    }
}

/// Body id references a body instance. This should be treated as an opaque handle.
public struct b2BodyId: Sendable {
    public var index1: Int32
    public var world0: UInt16
    public var generation: UInt16

    public init(index1: Int32 = 0, world0: UInt16 = 0, generation: UInt16 = 0) {
        self.index1 = index1
        self.world0 = world0
        self.generation = generation
    }
}

/// Shape id references a shape instance. This should be treated as an opaque handle.
public struct b2ShapeId: Sendable {
    public var index1: Int32
    public var world0: UInt16
    public var generation: UInt16

    public init(index1: Int32 = 0, world0: UInt16 = 0, generation: UInt16 = 0) {
        self.index1 = index1
        self.world0 = world0
        self.generation = generation
    }
}

/// Chain id references a chain instance. This should be treated as an opaque handle.
public struct b2ChainId: Sendable {
    public var index1: Int32
    public var world0: UInt16
    public var generation: UInt16

    public init(index1: Int32 = 0, world0: UInt16 = 0, generation: UInt16 = 0) {
        self.index1 = index1
        self.world0 = world0
        self.generation = generation
    }
}

/// Joint id references a joint instance. This should be treated as an opaque handle.
public struct b2JointId: Sendable {
    public var index1: Int32
    public var world0: UInt16
    public var generation: UInt16

    public init(index1: Int32 = 0, world0: UInt16 = 0, generation: UInt16 = 0) {
        self.index1 = index1
        self.world0 = world0
        self.generation = generation
    }
}

/// Contact id references a contact instance. This should be treated as an opaque handle.
public struct b2ContactId: Sendable {
    public var index1: Int32
    public var world0: UInt16
    public var padding: Int16
    public var generation: UInt32

    public init(index1: Int32 = 0, world0: UInt16 = 0, padding: Int16 = 0, generation: UInt32 = 0) {
        self.index1 = index1
        self.world0 = world0
        self.padding = padding
        self.generation = generation
    }
}

public let b2_nullWorldId = b2WorldId()
public let b2_nullBodyId = b2BodyId()
public let b2_nullShapeId = b2ShapeId()
public let b2_nullChainId = b2ChainId()
public let b2_nullJointId = b2JointId()
public let b2_nullContactId = b2ContactId()

// MARK: B2_IS_NULL, B2_IS_NON_NULL and B2_ID_EQUALS

/// An id with the fields of Box2D's ids, so the macros apply to any of them.
public protocol b2IdIndex {
    var index1: Int32 { get }
}

/// An id with a world and a generation, as every id but `b2WorldId`.
public protocol b2WorldObjectId: b2IdIndex {
    associatedtype Generation: Equatable
    var world0: UInt16 { get }
    var generation: Generation { get }
}

extension b2BodyId: b2WorldObjectId {}
extension b2ShapeId: b2WorldObjectId {}
extension b2ChainId: b2WorldObjectId {}
extension b2JointId: b2WorldObjectId {}
extension b2ContactId: b2WorldObjectId {}

/// `B2_IS_NULL`: Use this to test for a null id.
@inline(__always)
public func B2_IS_NULL<Id: b2IdIndex>(_ id: Id) -> Bool {
    id.index1 == 0
}

/// `B2_IS_NULL` for a world id.
@inline(__always)
public func B2_IS_NULL(_ id: b2WorldId) -> Bool {
    id.index1 == 0
}

/// `B2_IS_NON_NULL`: Use this to test for a non-null id.
@inline(__always)
public func B2_IS_NON_NULL<Id: b2IdIndex>(_ id: Id) -> Bool {
    id.index1 != 0
}

/// `B2_IS_NON_NULL` for a world id.
@inline(__always)
public func B2_IS_NON_NULL(_ id: b2WorldId) -> Bool {
    id.index1 != 0
}

/// `B2_ID_EQUALS`: Compare two ids for equality. Doesn't work for b2WorldId.
@inline(__always)
public func B2_ID_EQUALS<Id: b2WorldObjectId>(_ id1: Id, _ id2: Id) -> Bool {
    id1.index1 == id2.index1 && id1.world0 == id2.world0 && id1.generation == id2.generation
}

// MARK: Storage

/// Store a world id into a UInt32.
@inline(__always)
public func b2StoreWorldId(_ id: b2WorldId) -> UInt32 {
    (UInt32(id.index1) << 16) | UInt32(id.generation)
}

/// Load a UInt32 into a world id.
@inline(__always)
public func b2LoadWorldId(_ x: UInt32) -> b2WorldId {
    b2WorldId(index1: UInt16(truncatingIfNeeded: x >> 16), generation: UInt16(truncatingIfNeeded: x))
}

/// Store a body id into a UInt64.
@inline(__always)
public func b2StoreBodyId(_ id: b2BodyId) -> UInt64 {
    (UInt64(UInt32(bitPattern: id.index1)) << 32) | (UInt64(id.world0) << 16) | UInt64(id.generation)
}

/// Load a UInt64 into a body id.
@inline(__always)
public func b2LoadBodyId(_ x: UInt64) -> b2BodyId {
    b2BodyId(index1: Int32(truncatingIfNeeded: x >> 32), world0: UInt16(truncatingIfNeeded: x >> 16), generation: UInt16(truncatingIfNeeded: x))
}

/// Store a shape id into a UInt64.
@inline(__always)
public func b2StoreShapeId(_ id: b2ShapeId) -> UInt64 {
    (UInt64(UInt32(bitPattern: id.index1)) << 32) | (UInt64(id.world0) << 16) | UInt64(id.generation)
}

/// Load a UInt64 into a shape id.
@inline(__always)
public func b2LoadShapeId(_ x: UInt64) -> b2ShapeId {
    b2ShapeId(index1: Int32(truncatingIfNeeded: x >> 32), world0: UInt16(truncatingIfNeeded: x >> 16), generation: UInt16(truncatingIfNeeded: x))
}

/// Store a chain id into a UInt64.
@inline(__always)
public func b2StoreChainId(_ id: b2ChainId) -> UInt64 {
    (UInt64(UInt32(bitPattern: id.index1)) << 32) | (UInt64(id.world0) << 16) | UInt64(id.generation)
}

/// Load a UInt64 into a chain id.
@inline(__always)
public func b2LoadChainId(_ x: UInt64) -> b2ChainId {
    b2ChainId(index1: Int32(truncatingIfNeeded: x >> 32), world0: UInt16(truncatingIfNeeded: x >> 16), generation: UInt16(truncatingIfNeeded: x))
}

/// Store a joint id into a UInt64.
@inline(__always)
public func b2StoreJointId(_ id: b2JointId) -> UInt64 {
    (UInt64(UInt32(bitPattern: id.index1)) << 32) | (UInt64(id.world0) << 16) | UInt64(id.generation)
}

/// Load a UInt64 into a joint id.
@inline(__always)
public func b2LoadJointId(_ x: UInt64) -> b2JointId {
    b2JointId(index1: Int32(truncatingIfNeeded: x >> 32), world0: UInt16(truncatingIfNeeded: x >> 16), generation: UInt16(truncatingIfNeeded: x))
}

/// Store a contact id into three UInt32 values: C's `uint32_t values[3]`.
@inline(__always)
public func b2StoreContactId(_ id: b2ContactId, _ values: inout FixedArray3<UInt32>) {
    values[0] = UInt32(bitPattern: id.index1)
    values[1] = UInt32(id.world0)
    values[2] = id.generation
}

/// Load three UInt32 values into a contact id.
@inline(__always)
public func b2LoadContactId(_ values: FixedArray3<UInt32>) -> b2ContactId {
    b2ContactId(index1: Int32(bitPattern: values[0]), world0: UInt16(truncatingIfNeeded: values[1]), padding: 0, generation: values[2])
}
