//
//  ConstraintGraphTypes.swift
//  Physics2D
//
//  The types of Box2D's constraint_graph.h. The functions of
//  constraint_graph.c are in Pending/ConstraintGraph.swift.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// This holds constraints that cannot fit the graph color limit. This happens when a single dynamic body
/// is touching many other bodies.
let B2_OVERFLOW_INDEX: Int32 = B2_GRAPH_COLOR_COUNT - 1

/// This keeps constraints involving two dynamic bodies at a lower solver priority than constraints
/// involving a dynamic and static bodies. This reduces tunneling due to push through.
let B2_DYNAMIC_COLOR_COUNT: Int32 = B2_GRAPH_COLOR_COUNT - 4

struct b2GraphColor {
    /// This bitset is indexed by bodyId so this is over-sized to encompass static bodies
    /// however I never traverse these bits or use the bit count for anything
    /// This bitset is unused on the overflow color.
    var bodySet = b2BitSet()

    /// cache friendly arrays
    var contactSims = b2Array<b2ContactSim>()
    var jointSims = b2Array<b2JointSim>()

    /// transient: C's union of `void* wideConstraints` and
    /// `b2ContactConstraint* overflowConstraints`.
    var wideConstraints: UnsafeMutableRawPointer? = nil

    var wideConstraintCount: Int32 = 0

    /// The union member `overflowConstraints`.
    var overflowConstraints: UnsafeMutablePointer<b2ContactConstraint>? {
        @inline(__always) get { wideConstraints?.assumingMemoryBound(to: b2ContactConstraint.self) }
        @inline(__always) set { wideConstraints = UnsafeMutableRawPointer(newValue) }
    }
}

struct b2ConstraintGraph {
    /// including overflow at the end
    var colors = FixedArray24(repeating: b2GraphColor())
}
