//
//  FixedArray.swift
//  Physics2D
//

// Box2D's fixed C arrays, such as `b2Vec2 vertices[B2_MAX_POLYGON_VERTICES]`,
// as structs over a homogeneous tuple: laid out as the C array, stored
// inline, with no heap and no reference counting. Swift's `InlineArray`
// would do, but needs macOS 26.
//
// Indexes are checked in debug builds only, as C's aren't at all.

/// A fixed array of 2 elements.
public struct FixedArray2<Element> {

    public var storage: (Element, Element)

    public init(repeating value: Element) {
        storage = (value, value)
    }

    public init(_ e0: Element, _ e1: Element) {
        storage = (e0, e1)
    }

    public var count: Int { 2 }

    public subscript(index: Int) -> Element {
        @inline(__always) get {
            assert(index >= 0 && index < 2, "index out of range")
            return withUnsafePointer(to: storage) {
                UnsafeRawPointer($0).assumingMemoryBound(to: Element.self)[index]
            }
        }
        @inline(__always) set {
            assert(index >= 0 && index < 2, "index out of range")
            withUnsafeMutablePointer(to: &storage) {
                UnsafeMutableRawPointer($0).assumingMemoryBound(to: Element.self)[index] = newValue
            }
        }
    }
}

/// A fixed array of 3 elements.
public struct FixedArray3<Element> {

    public var storage: (Element, Element, Element)

    public init(repeating value: Element) {
        storage = (value, value, value)
    }

    public var count: Int { 3 }

    public subscript(index: Int) -> Element {
        @inline(__always) get {
            assert(index >= 0 && index < 3, "index out of range")
            return withUnsafePointer(to: storage) {
                UnsafeRawPointer($0).assumingMemoryBound(to: Element.self)[index]
            }
        }
        @inline(__always) set {
            assert(index >= 0 && index < 3, "index out of range")
            withUnsafeMutablePointer(to: &storage) {
                UnsafeMutableRawPointer($0).assumingMemoryBound(to: Element.self)[index] = newValue
            }
        }
    }
}

/// A fixed array of 8 elements: `B2_MAX_POLYGON_VERTICES`.
public struct FixedArray8<Element> {

    public var storage: (Element, Element, Element, Element, Element, Element, Element, Element)

    public init(repeating value: Element) {
        storage = (value, value, value, value, value, value, value, value)
    }

    public var count: Int { 8 }

    public subscript(index: Int) -> Element {
        @inline(__always) get {
            assert(index >= 0 && index < 8, "index out of range")
            return withUnsafePointer(to: storage) {
                UnsafeRawPointer($0).assumingMemoryBound(to: Element.self)[index]
            }
        }
        @inline(__always) set {
            assert(index >= 0 && index < 8, "index out of range")
            withUnsafeMutablePointer(to: &storage) {
                UnsafeMutableRawPointer($0).assumingMemoryBound(to: Element.self)[index] = newValue
            }
        }
    }

    /// The elements as a buffer, for a function that takes a pointer and a
    /// count, as Box2D passes a C array.
    @inline(__always)
    public func withUnsafeBufferPointer<R>(_ body: (UnsafeBufferPointer<Element>) throws(Never) -> R) -> R {
        withUnsafePointer(to: storage) {
            body(UnsafeBufferPointer(start: UnsafeRawPointer($0).assumingMemoryBound(to: Element.self), count: 8))
        }
    }

    /// The elements as a mutable buffer.
    @inline(__always)
    public mutating func withUnsafeMutableBufferPointer<R>(_ body: (UnsafeMutableBufferPointer<Element>) throws(Never) -> R) -> R {
        withUnsafeMutablePointer(to: &storage) {
            body(UnsafeMutableBufferPointer(start: UnsafeMutableRawPointer($0).assumingMemoryBound(to: Element.self), count: 8))
        }
    }
}

extension FixedArray2: Sendable where Element: Sendable {}
extension FixedArray3: Sendable where Element: Sendable {}
extension FixedArray8: Sendable where Element: Sendable {}
