//
//  ActionTimingMode.swift
//  SpriteCore
//

/// Easing applied to an action's progress, like `SKActionTimingMode`.
public enum ActionTimingMode: Hashable, Sendable {
    case linear
    case easeIn
    case easeOut
    case easeInEaseOut

    /// Maps linear progress `t` in `0...1` to eased progress, along SpriteKit's measured curves:
    /// ease-in is `t²(2 − t)`, ease-out mirrors it, and ease-in-ease-out is `t²(3 − 2t)`.
    public func apply(_ t: Double) -> Double {
        switch self {
        case .linear: t
        case .easeIn: t * t * (2 - t)
        case .easeOut: 1 - (1 - t) * (1 - t) * (1 + t)
        case .easeInEaseOut: t * t * (3 - 2 * t)
        }
    }
}
