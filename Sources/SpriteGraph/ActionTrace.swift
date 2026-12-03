//
//  ActionTrace.swift
//  SpriteGraph
//

#if !$Embedded
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif
#endif

nonisolated extension Action: CustomStringConvertible {

    /// Compact summary, e.g. `sequence [move 1.0s, wait 0.5s, block]`.
    public var description: String {
        let time = seconds.isFinite ? " \(seconds)s" : ""
        switch kind {
        case .move, .moveTo: return "move" + time
        case .follow: return "follow" + time
        case .reach: return "reach" + time
        case .rotate, .rotateTo: return "rotate" + time
        case .scale, .scaleTo, .scaleToSize: return "scale" + time
        case .fade, .fadeTo: return "fade" + time
        case .changeSpeed: return "changeSpeed" + time
        case .resize, .resizeBy: return "resize" + time
        case .colorize: return "colorize" + time
        case let .animate(_, _, _, normal): return (normal ? "animateNormals" : "animate") + time
        case let .setTexture(_, _, normal): return normal ? "setNormalTexture" : "setTexture"
        case .warp: return "warp" + time
        case .hide(let hidden): return hidden ? "hide" : "unhide"
        case .wait: return "wait" + time
        case .run: return "block"
        case let .runOn(action, path, _, _): return "run on \(path) (\(action))"
        case .custom: return "custom" + time
        case .removeFromParent: return "remove"
        case .audio(let control): return "\(control)"
        case .audioProperty(let property, _, _): return "\(property)" + time
        case .impulse: return "impulse" + time
        case .angularImpulse: return "angularImpulse" + time
        case .changeMass: return "changeMass" + time
        case .changeCharge: return "changeCharge" + time
        case .fieldStrength: return "strength" + time
        case .fieldFalloff: return "falloff" + time
        case .sequence(let actions): return "sequence [\(actions.map { $0.description }.joined(separator: ", "))]"
        case .group(let actions): return "group [\(actions.map { $0.description }.joined(separator: ", "))]"
        case .`repeat`(let action, let count):
            return count.map { "repeat \($0) (\(action))" } ?? "forever (\(action))"
        }
    }
}

enum ActionTrace {

    #if $Embedded
    // Embedded Swift has no environment or standard error to trace to.
    static func started(_ action: Action, on node: Node, key: String?) {}
    #else
    /// With `SPRITE_TRACE_ACTIONS` set, every action a node is given is written to standard error.
    static let isEnabled = getenv("SPRITE_TRACE_ACTIONS") != nil

    static func started(_ action: Action, on node: Node, key: String?) {
        guard isEnabled else { return }
        let target = node.name ?? "\(type(of: node))"
        let suffix = key.map { " as \($0)" } ?? ""
        // Glibc's `stderr` is a mutable global that strict concurrency rejects; write to the descriptor.
        var line = Array("sprite: \(target) runs \(action)\(suffix)\n".utf8)
        _ = line.withUnsafeMutableBytes { write(2, $0.baseAddress, $0.count) }
    }
    #endif
}
