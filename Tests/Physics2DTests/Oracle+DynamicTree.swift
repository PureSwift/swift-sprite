//
//  Oracle+DynamicTree.swift
//  Physics2DTests
//
//  Box2D's dynamic tree, from its C library: the functions it exports,
//  over Physics2D's types. A C tree is an `OpaquePointer`, as Box2D's
//  `b2DynamicTree` is opaque. A callback is a Swift closure, called from a
//  C function through the context pointer.
//

import CBox2D
import Physics2D

extension C {

    /// The Swift closure a C callback calls, passed as the context.
    private final class Callback<F> {
        let body: F
        init(_ body: F) { self.body = body }
    }

    private static func withContext<F, R>(_ body: F, _ call: (UnsafeMutableRawPointer) -> R) -> R {
        let box = Callback(body)
        return withExtendedLifetime(box) {
            call(Unmanaged.passUnretained(box).toOpaque())
        }
    }

    static func b2CreateDynamicTree(_ proxyCapacity: Int32) -> OpaquePointer {
        CBox2D.b2CreateDynamicTree(proxyCapacity)
    }

    static func b2DestroyDynamicTree(_ tree: OpaquePointer) {
        CBox2D.b2DestroyDynamicTree(tree)
    }

    static func b2CreateTreeProxy(_ tree: OpaquePointer, _ aabb: Physics2D.b2AABB, _ categoryBits: UInt64, _ userData: UInt64) -> Int32 {
        CBox2D.b2CreateTreeProxy(tree, reinterpret(aabb, as: CBox2D.b2AABB.self), categoryBits, userData)
    }

    static func b2DestroyTreeProxy(_ tree: OpaquePointer, _ proxyId: Int32) {
        CBox2D.b2DestroyTreeProxy(tree, proxyId)
    }

    static func b2DynamicTree_MoveProxy(_ tree: OpaquePointer, _ proxyId: Int32, _ aabb: Physics2D.b2AABB) {
        CBox2D.b2DynamicTree_MoveProxy(tree, proxyId, reinterpret(aabb, as: CBox2D.b2AABB.self))
    }

    static func b2DynamicTree_SetCategoryBits(_ tree: OpaquePointer, _ proxyId: Int32, _ categoryBits: UInt64) {
        CBox2D.b2DynamicTree_SetCategoryBits(tree, proxyId, categoryBits)
    }

    static func b2DynamicTree_GetCategoryBits(_ tree: OpaquePointer, _ proxyId: Int32) -> UInt64 {
        CBox2D.b2DynamicTree_GetCategoryBits(tree, proxyId)
    }

    static func b2DynamicTree_OverlapAABB(
        _ tree: OpaquePointer, _ aabb: Physics2D.b2AABB, _ maskBits: UInt64, _ callback: @escaping (Int32, UInt64) -> Bool
    ) -> Physics2D.b2TreeStats {
        typealias F = (Int32, UInt64) -> Bool
        let thunk: @convention(c) (Int32, UInt64, UnsafeMutableRawPointer?) -> Bool = { proxyId, userData, context in
            Unmanaged<Callback<F>>.fromOpaque(context!).takeUnretainedValue().body(proxyId, userData)
        }
        return withContext(callback) { context in
            reinterpret(CBox2D.b2DynamicTree_OverlapAABB(tree, reinterpret(aabb, as: CBox2D.b2AABB.self), maskBits, thunk, context), as: Physics2D.b2TreeStats.self)
        }
    }

    static func b2DynamicTree_OverlapAABBAll(
        _ tree: OpaquePointer, _ aabb: Physics2D.b2AABB, _ callback: @escaping (Int32, UInt64) -> Bool
    ) -> Physics2D.b2TreeStats {
        typealias F = (Int32, UInt64) -> Bool
        let thunk: @convention(c) (Int32, UInt64, UnsafeMutableRawPointer?) -> Bool = { proxyId, userData, context in
            Unmanaged<Callback<F>>.fromOpaque(context!).takeUnretainedValue().body(proxyId, userData)
        }
        return withContext(callback) { context in
            reinterpret(CBox2D.b2DynamicTree_OverlapAABBAll(tree, reinterpret(aabb, as: CBox2D.b2AABB.self), thunk, context), as: Physics2D.b2TreeStats.self)
        }
    }

    static func b2DynamicTree_CastRay(
        _ tree: OpaquePointer, _ input: Physics2D.b2RayCastInput, _ maskBits: UInt64,
        _ callback: @escaping (Physics2D.b2RayCastInput, Int32, UInt64) -> Float
    ) -> Physics2D.b2TreeStats {
        typealias F = (Physics2D.b2RayCastInput, Int32, UInt64) -> Float
        let thunk: @convention(c) (UnsafePointer<CBox2D.b2RayCastInput>?, Int32, UInt64, UnsafeMutableRawPointer?) -> Float = {
            input, proxyId, userData, context in
            Unmanaged<Callback<F>>.fromOpaque(context!).takeUnretainedValue()
                .body(reinterpret(input!.pointee, as: Physics2D.b2RayCastInput.self), proxyId, userData)
        }
        var cInput = reinterpret(input, as: CBox2D.b2RayCastInput.self)
        return withContext(callback) { context in
            reinterpret(CBox2D.b2DynamicTree_CastRay(tree, &cInput, maskBits, thunk, context), as: Physics2D.b2TreeStats.self)
        }
    }

    static func b2DynamicTree_CastBox(
        _ tree: OpaquePointer, _ input: Physics2D.b2BoxCastInput, _ maskBits: UInt64,
        _ callback: @escaping (Physics2D.b2BoxCastInput, Int32, UInt64) -> Float
    ) -> Physics2D.b2TreeStats {
        typealias F = (Physics2D.b2BoxCastInput, Int32, UInt64) -> Float
        let thunk: @convention(c) (UnsafePointer<CBox2D.b2BoxCastInput>?, Int32, UInt64, UnsafeMutableRawPointer?) -> Float = {
            input, proxyId, userData, context in
            Unmanaged<Callback<F>>.fromOpaque(context!).takeUnretainedValue()
                .body(reinterpret(input!.pointee, as: Physics2D.b2BoxCastInput.self), proxyId, userData)
        }
        var cInput = reinterpret(input, as: CBox2D.b2BoxCastInput.self)
        return withContext(callback) { context in
            reinterpret(CBox2D.b2DynamicTree_CastBox(tree, &cInput, maskBits, thunk, context), as: Physics2D.b2TreeStats.self)
        }
    }

    static func b2DynamicTree_GetHeight(_ tree: OpaquePointer) -> Int32 {
        CBox2D.b2DynamicTree_GetHeight(tree)
    }

    static func b2DynamicTree_GetAreaRatio(_ tree: OpaquePointer) -> Float {
        CBox2D.b2DynamicTree_GetAreaRatio(tree)
    }

    static func b2DynamicTree_GetRootBounds(_ tree: OpaquePointer) -> Physics2D.b2AABB {
        reinterpret(CBox2D.b2DynamicTree_GetRootBounds(tree), as: Physics2D.b2AABB.self)
    }

    static func b2DynamicTree_GetProxyCount(_ tree: OpaquePointer) -> Int32 {
        CBox2D.b2DynamicTree_GetProxyCount(tree)
    }

    static func b2DynamicTree_GetUserData(_ tree: OpaquePointer, _ proxyId: Int32) -> UInt64 {
        CBox2D.b2DynamicTree_GetUserData(tree, proxyId)
    }

    static func b2DynamicTree_GetProxyBounds(_ tree: OpaquePointer, _ proxyId: Int32) -> Physics2D.b2AABB {
        reinterpret(CBox2D.b2DynamicTree_GetProxyBounds(tree, proxyId), as: Physics2D.b2AABB.self)
    }

    static func b2DynamicTree_Validate(_ tree: OpaquePointer) {
        CBox2D.b2DynamicTree_Validate(tree)
    }

    static func b2DynamicTree_GetByteCount(_ tree: OpaquePointer) -> Int {
        CBox2D.b2DynamicTree_GetByteCount(tree)
    }
}
