//
//  Container.swift
//  Physics2D
//
//  Box2D's container.h: the dynamic array. SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//
//  C's `b2Array( T )` is `b2Array<T>`, a struct of a pointer, a count and
//  a capacity, as C's. Each macro is a function of the same name; a macro
//  that changes the array takes it `inout`:
//
//      b2Array_Push( world->bodies, body );     b2Array_Push(&world.pointee.bodies, body)
//      b2Body* b = b2Array_Get( world->bodies, i ); let b = b2Array_Get(world.pointee.bodies, i)
//      world->bodies.data[i].setIndex           world.pointee.bodies[i].setIndex
//      world->bodies.data + i                   world.pointee.bodies.data! + i
//
//  The memory comes from `b2Alloc`, grows by C's rule and is freed with
//  `b2Array_Destroy`. Copying the struct shares the memory, as in C.
//

/// C's `b2Array( T )`. It may be zero initialized: `b2Array<Int32>()`.
struct b2Array<T> {
    var data: UnsafeMutablePointer<T>?
    var count: Int32
    var capacity: Int32

    @inline(__always)
    init() {
        data = nil
        count = 0
        capacity = 0
    }

    /// C's `a.data[i]`: unchecked, as C's, beyond an assertion in debug
    /// builds that `i` is inside the allocation.
    subscript(i: Int32) -> T {
        @inline(__always) unsafeAddress {
            assert(0 <= i && i < capacity, "b2Array index out of range")
            return UnsafePointer(data! + Int(i))
        }
        @inline(__always) nonmutating unsafeMutableAddress {
            assert(0 <= i && i < capacity, "b2Array index out of range")
            return data! + Int(i)
        }
    }
}

/// The element size, as C's `sizeof( *( a ).data )`.
@inline(__always)
private func b2ElementSize<T>(_ a: b2Array<T>) -> Int {
    MemoryLayout<T>.stride
}

/// Alternative to zero initialization
@inline(__always)
func b2Array_Create<T>(_ a: inout b2Array<T>) {
    a.data = nil
    a.count = 0
    a.capacity = 0
}

@inline(__always)
func b2Array_CreateN<T>(_ a: inout b2Array<T>, _ n: Int32) {
    a.data = n > 0 ? b2GrowAlloc(nil, 0, Int(n) * b2ElementSize(a))!.bindMemory(to: T.self, capacity: Int(n)) : nil
    a.count = 0
    a.capacity = n
}

@inline(__always)
func b2Array_Destroy<T>(_ a: inout b2Array<T>) {
    b2Free(UnsafeMutableRawPointer(a.data), Int(a.capacity) * b2ElementSize(a))
    a.data = nil
    a.count = 0
    a.capacity = 0
}

@inline(__always)
func b2Array_Reserve<T>(_ a: inout b2Array<T>, _ n: Int32) {
    if a.capacity < n {
        let oldSize = Int(a.capacity) * b2ElementSize(a)
        let newSize = Int(n) * b2ElementSize(a)
        a.data = b2GrowAlloc(UnsafeMutableRawPointer(a.data), oldSize, newSize)!.bindMemory(to: T.self, capacity: Int(n))
        a.capacity = n
    }
}

@inline(__always)
func b2Array_Grow<T>(_ a: inout b2Array<T>, _ n: Int32) {
    if a.capacity < n {
        let newCapacity = 2 * a.capacity > n ? 2 * a.capacity : n
        b2Array_Reserve(&a, newCapacity)
    }
}

@inline(__always)
func b2Array_Resize<T>(_ a: inout b2Array<T>, _ n: Int32) {
    b2Array_Reserve(&a, n)
    a.count = n
}

@inline(__always)
func b2Array_ResizeAndSetZero<T>(_ a: inout b2Array<T>, _ n: Int32) {
    b2Array_Reserve(&a, n)
    if n > 0 {
        UnsafeMutableRawPointer(a.data!).initializeMemory(as: UInt8.self, repeating: 0, count: Int(n) * b2ElementSize(a))
    }
    a.count = n
}

/// Push a new element by value
@inline(__always)
func b2Array_Push<T>(_ a: inout b2Array<T>, _ value: T) {
    let elementSize = b2ElementSize(a)
    if a.count >= a.capacity {
        let oldSize = Int(a.capacity) * elementSize
        let newCapacity: Int32 = a.capacity == 0 ? 8 : 2 * a.capacity
        let newSize = Int(newCapacity) * elementSize
        a.data = b2GrowAlloc(UnsafeMutableRawPointer(a.data), oldSize, newSize)!.bindMemory(to: T.self, capacity: Int(newCapacity))
        a.capacity = newCapacity
    }
    (a.data! + Int(a.count)).initialize(to: value)
    a.count += 1
}

/// Get a pointer to an element
@inline(__always)
func b2Array_Get<T>(_ a: b2Array<T>, _ index: Int32) -> UnsafeMutablePointer<T> {
    B2_ASSERT(0 <= index && index < a.count)
    return a.data! + Int(index)
}

/// Create a new uninitialized element and return a pointer to it. The
/// element's memory is bound but holds whatever was there: set every field,
/// as C does.
@inline(__always)
func b2Array_Emplace<T>(_ a: inout b2Array<T>) -> UnsafeMutablePointer<T> {
    if a.count >= a.capacity {
        let elementSize = b2ElementSize(a)
        let oldCapacity = a.capacity
        let oldSize = Int(oldCapacity) * elementSize
        let newCapacity: Int32 = oldCapacity == 0 ? 8 : 2 * oldCapacity
        let newSize = Int(newCapacity) * elementSize
        a.data = b2GrowAlloc(UnsafeMutableRawPointer(a.data), oldSize, newSize)!.bindMemory(to: T.self, capacity: Int(newCapacity))
        a.capacity = newCapacity
    }
    let element = a.data! + Int(a.count)
    a.count += 1
    return element
}

/// Remove the last element and return it by value.
@inline(__always)
func b2Array_Pop<T>(_ a: inout b2Array<T>) -> T {
    B2_ASSERT(0 < a.count)
    a.count -= 1
    return a.data![Int(a.count)]
}

/// Remove an element by swapping with the last element. If the index is the last element it returns
/// B2_NULL_INDEX, otherwise it returns the index of the last element (which is now out of bounds).
@inline(__always)
@discardableResult
func b2Array_RemoveSwap<T>(_ a: inout b2Array<T>, _ index: Int32) -> Int32 {
    B2_ASSERT(0 <= index && index < a.count)
    a.count -= 1
    if index != a.count {
        a.data![Int(index)] = a.data![Int(a.count)]
        return a.count
    }

    return B2_NULL_INDEX
}

@inline(__always)
func b2Array_Clear<T>(_ a: inout b2Array<T>) {
    a.count = 0
}

@inline(__always)
func b2Array_ByteCount<T>(_ a: b2Array<T>) -> Int32 {
    a.capacity * Int32(b2ElementSize(a))
}

// MARK: Pointers

// C reaches the world's data through pointers. These keep the port's
// pointer code reading as C's.

extension UnsafeMutablePointer {
    /// Indexing by C's `int`: `p[i]`.
    @inline(__always)
    subscript(i: Int32) -> Pointee {
        unsafeAddress { UnsafePointer(self + Int(i)) }
        nonmutating unsafeMutableAddress { self + Int(i) }
    }

    /// C's `p + i` with an `int`.
    @inline(__always)
    static func + (lhs: UnsafeMutablePointer, rhs: Int32) -> UnsafeMutablePointer {
        lhs + Int(rhs)
    }

    /// C's `p - i` with an `int`.
    @inline(__always)
    static func - (lhs: UnsafeMutablePointer, rhs: Int32) -> UnsafeMutablePointer {
        lhs - Int(rhs)
    }
}

extension UnsafePointer {
    /// Indexing by C's `int`: `p[i]`.
    @inline(__always)
    subscript(i: Int32) -> Pointee {
        unsafeAddress { self + Int(i) }
    }

    /// C's `p + i` with an `int`.
    @inline(__always)
    static func + (lhs: UnsafePointer, rhs: Int32) -> UnsafePointer {
        lhs + Int(rhs)
    }
}

/// C's `&world->field`: the address of a field of a value that lives in
/// memory, such as `b2Address(of: &world.pointee.constraintGraph)`.
///
/// Only for storage reached through `pointee`, a `b2Array` subscript or a
/// pointer subscript and then stored properties, whose address is the
/// storage itself. A computed property, such as a fixed array's subscript
/// or a union member, has no address: reach those through `.base` or the
/// union's pointer accessors.
@inline(__always)
func b2Address<T>(of value: inout T) -> UnsafeMutablePointer<T> {
    withUnsafeMutablePointer(to: &value) { $0 }
}
