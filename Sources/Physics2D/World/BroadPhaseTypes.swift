//
//  BroadPhaseTypes.swift
//  Physics2D
//
//  The types of Box2D's broad_phase.h, and its inline functions. The
//  functions of broad_phase.c are in Pending/BroadPhase.swift.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

// Store the proxy type in the lower 2 bits of the proxy key. This leaves 30 bits for the id.

@inline(__always)
func B2_PROXY_TYPE(_ KEY: Int32) -> b2BodyType {
    b2BodyType(rawValue: UInt32(bitPattern: KEY & 3))
}

@inline(__always)
func B2_PROXY_ID(_ KEY: Int32) -> Int32 {
    KEY >> 2
}

@inline(__always)
func B2_PROXY_KEY(_ ID: Int32, _ TYPE: b2BodyType) -> Int32 {
    (ID << 2) | Int32(bitPattern: TYPE.rawValue)
}

/// The broad-phase is used for computing pairs and performing volume queries and ray casts.
/// This broad-phase does not persist pairs. Instead, this reports potentially new pairs.
/// It is up to the client to consume the new pairs and to track subsequent overlap.
struct b2BroadPhase {
    /// One tree for each body type: `trees[Int(b2_staticBody.rawValue)]`.
    var trees = FixedArray3(repeating: b2DynamicTree())

    /// The moved siblings gathered from the dynamic body tree.
    var movedSiblings: UnsafeMutablePointer<Int32>? = nil

    /// Tracks shape pairs that have a b2Contact
    var pairSet = b2HashSet()
}

@inline(__always)
func b2BroadPhase_MarkProxyMovedSerial(_ bp: inout b2BroadPhase, _ proxyKey: Int32) {
    let proxyType = B2_PROXY_TYPE(proxyKey)
    let proxyId = B2_PROXY_ID(proxyKey)
    b2DynamicTree_MarkProxyMovedSerial(&bp.trees[Int(proxyType.rawValue)], proxyId)
}

@inline(__always)
func b2BroadPhase_MarkProxyMoved(_ bp: inout b2BroadPhase, _ proxyKey: Int32, _ aabb: b2AABB) {
    let proxyType = B2_PROXY_TYPE(proxyKey)
    let proxyId = B2_PROXY_ID(proxyKey)
    b2DynamicTree_MarkProxyMoved(&bp.trees[Int(proxyType.rawValue)], proxyId, aabb)
}
