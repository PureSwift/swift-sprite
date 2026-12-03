//
//  Constants.swift
//  Physics2D
//
//  Box2D's constants.h and the length units of core.c.
//  SPDX-FileCopyrightText: 2026 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Box2D bases all length units on meters, but you may need different units
/// for your game. Set with `b2SetLengthUnitsPerMeter`, once, at startup.
nonisolated(unsafe) public private(set) var b2_lengthUnitsPerMeter: Float = 1

/// Box2D bases all length units on meters, but you may need different units
/// for your game. You can set this value to use different units. This should
/// be done at application startup and only modified once. Default value is 1.
/// @warning This must be modified before any calls to Box2D
public func b2SetLengthUnitsPerMeter(_ lengthUnits: Float) {
    B2_ASSERT(b2IsValidFloat(lengthUnits) && lengthUnits > 0)
    b2_lengthUnitsPerMeter = lengthUnits
}

/// Get the current length units per meter.
public func b2GetLengthUnitsPerMeter() -> Float {
    b2_lengthUnitsPerMeter
}

/// Used to detect bad values. Positions greater than about 16km will have
/// precision problems, so 100km as a limit should be fine in all cases.
public var B2_HUGE: Float {
    (100.0 * 1000.0) * b2_lengthUnitsPerMeter
}

/// Maximum parallel workers. Used for some fixed size arrays.
public let B2_MAX_WORKERS: Int32 = 32

/// Maximum number of tasks queued per world step.
public let B2_MAX_TASKS: Int32 = 256

/// Maximum number of colors in the constraint graph.
public let B2_GRAPH_COLOR_COUNT: Int32 = 24

/// A small length used as a collision and constraint tolerance. Usually it
/// is chosen to be numerically significant, but visually insignificant. In
/// meters. Normally this is 0.5cm.
public var B2_LINEAR_SLOP: Float {
    0.005 * b2_lengthUnitsPerMeter
}

/// Maximum number of simultaneous worlds that can be allocated
public let B2_MAX_WORLDS: Int32 = 128

/// Maximum length of the body name. Can be 0 if you don't need names.
public let B2_NAME_LENGTH: Int32 = 10

/// The maximum rotation of a body per time step.
public let B2_MAX_ROTATION: Float = 0.25 * B2_PI

/// Box2D uses limited speculative collision. This reduces jitter. Normally
/// this is 2cm.
public var B2_SPECULATIVE_DISTANCE: Float {
    4.0 * B2_LINEAR_SLOP
}

/// The default contact recycling distance.
public var B2_CONTACT_RECYCLE_DISTANCE: Float {
    10.0 * B2_LINEAR_SLOP
}

/// The default contact recycling world angle threshold. 0.98 ~= 11.5 degrees
public let B2_CONTACT_RECYCLE_COS_ANGLE: Float = 0.98

/// This is used to fatten AABBs in the dynamic tree. In meters. Normally
/// this is 5cm.
public var B2_MAX_AABB_MARGIN: Float {
    0.05 * b2_lengthUnitsPerMeter
}

/// For small objects the margin is limited to this fraction times the
/// maximum extent
public let B2_AABB_MARGIN_FRACTION: Float = 0.125

/// The time that a body must be still before it will go to sleep. In seconds.
public let B2_TIME_TO_SLEEP: Float = 0.5

/// The maximum number of restitution iterations.
public let B2_MAX_RESTITUTION_ITERATIONS: Int32 = 63

/// The maximum number of vertices on a convex polygon.
public let B2_MAX_POLYGON_VERTICES: Int32 = 8

/// `FLT_EPSILON`
let FLT_EPSILON: Float = .ulpOfOne

/// `FLT_MAX`
let FLT_MAX: Float = .greatestFiniteMagnitude

/// `FLT_MIN`: the least positive normal `Float`.
let FLT_MIN: Float = .leastNormalMagnitude
