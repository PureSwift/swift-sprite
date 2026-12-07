import Foundation
import SpriteCore
import SpriteGraph

/// Reads `Actions.sks` libraries through Foundation.
extension SpriteKitActionArchive {

    public static func decode(_ data: Data) throws -> SpriteKitActionArchive {
        let graph = try KeyedArchive(ArchivePropertyList.decode(data))
        func dictionary(_ value: PropertyValue) throws -> [String: PropertyValue] {
            let fields = try graph.dictionary(value)
            guard ["NSDictionary", "NSMutableDictionary"].contains(try graph.className(fields)) else {
                throw SceneArchiveError.invalid("Expected action library dictionary")
            }
            let keys = try graph.array(fields["NS.keys"])
            let values = try graph.array(fields["NS.objects"])
            guard keys.count == values.count, keys.count <= 10_000 else {
                throw SceneArchiveError.invalid("Invalid action library entry count")
            }
            var result: [String: PropertyValue] = [:]
            for (key, value) in zip(keys, values) {
                guard let name = try graph.string(key), !name.isEmpty, result[name] == nil else {
                    throw SceneArchiveError.invalid("Duplicate or invalid action library name")
                }
                result[name] = value
            }
            return result
        }
        let root = try dictionary(.uid(graph.rootID))
        guard let entries = root["actions"] else { throw SceneArchiveError.invalid("Missing action library entries") }
        var decoder = ArchiveActionDecoder(graph: graph)
        var actions: [String: ArchiveAction] = [:]
        for (name, value) in try dictionary(entries) {
            actions[name] = try decoder.decode(value)
        }
        return SpriteKitActionArchive(actions: actions)
    }

    public static func decode(at url: URL) async throws -> SpriteKitActionArchive {
        try await Task.detached { try decode(Data(contentsOf: url)) }.value
    }
}

/// Decodes action descriptions, never archived executable blocks or runtime objects.
struct ArchiveActionDecoder {
    let graph: KeyedArchive
    private var active = Set<Int>()
    private var budget = 10_000

    init(graph: KeyedArchive) { self.graph = graph }

    mutating func actions(_ fields: [String: PropertyValue]) throws -> [ArchiveNodeAction] {
        let actions = try graph.array(fields["_actions"])
        var keys: [Int: String] = [:]
        if try !graph.isNull(fields["_keyedActions"]) {
            let dictionary = try graph.dictionary(fields["_keyedActions"])
            guard ["NSDictionary", "NSMutableDictionary"].contains(try graph.className(dictionary)) else {
                throw SceneArchiveError.invalid("Invalid keyed actions dictionary")
            }
            let names = try graph.array(dictionary["NS.keys"])
            let values = try graph.array(dictionary["NS.objects"])
            guard names.count == values.count else { throw SceneArchiveError.invalid("Invalid keyed actions") }
            var seenKeys = Set<String>()
            for (name, value) in zip(names, values) {
                let id = try graph.reference(value, field: "_keyedActions")
                guard let key = try graph.string(name), seenKeys.insert(key).inserted, keys[id] == nil else {
                    throw SceneArchiveError.invalid("Duplicate or invalid action key")
                }
                keys[id] = key
            }
        }
        var seen = Set<Int>()
        var result: [ArchiveNodeAction] = []
        for value in actions {
            let id = try graph.reference(value, field: "_actions")
            guard seen.insert(id).inserted else { throw SceneArchiveError.invalid("Duplicate running action") }
            result.append(ArchiveNodeAction(action: try decode(value), key: keys.removeValue(forKey: id)))
        }
        guard keys.isEmpty else { throw SceneArchiveError.invalid("Keyed action missing from action list") }
        return result
    }

    mutating func decode(_ value: PropertyValue) throws -> ArchiveAction {
        let id = try graph.reference(value, field: "action")
        guard active.count < 64, budget > 0, active.insert(id).inserted else {
            throw SceneArchiveError.invalid("Cyclic or excessive action graph")
        }
        defer { active.remove(id) }
        budget -= 1
        let fields = try graph.dictionary(value)
        let name = try graph.className(fields)
        func number(_ key: String, _ fallback: Float = 0) throws -> Float {
            try graph.number(fields[key], default: fallback)
        }
        func flag(_ key: String, _ fallback: Bool = false) throws -> Bool {
            try graph.boolean(fields[key], default: fallback)
        }
        for key in ["_lastRatio", "_timesRepeated", "_mycaction->_animIndex"] {
            guard try number(key) == 0 else { throw SceneArchiveError.unsupported("Partially executed action") }
        }
        guard try !flag("_hasFired"), try !flag("_finished") else {
            throw SceneArchiveError.unsupported("Already fired action")
        }
        if try flag("_isReversed") {
            // Native archives store reversed deltas or reciprocal scale/speed factors in the target fields.
            guard ["SKMove", "SKRotate", "SKResize", "SKScale", "SKSpeed", "SKStrength", "SKFalloff"].contains(name),
                  try flag("_isRelative") else {
                throw SceneArchiveError.unsupported("Reversed action")
            }
        }
        let seconds = try number("_duration")
        guard seconds >= 0, seconds <= 31_536_000 else { throw SceneArchiveError.invalid("Invalid action duration") }
        let duration = Duration.seconds(Double(seconds))
        let mode: Action.TimingMode
        switch try number("_timingMode") {
        case 0: mode = .linear
        case 1: mode = .easeIn
        case 2: mode = .easeOut
        case 3: mode = .easeInEaseOut
        default: throw SceneArchiveError.unsupported("Action timing mode")
        }
        // What needs no texture or sound is described as it is, and what does is deferred.
        var basic: BasicAction?
        var deferred: ArchiveAction?
        switch name {
        case "SKMove":
            let x = try number("_posTarget.x"), y = try number("_posTarget.y")
            let useX = try flag("_useX"), useY = try flag("_useY")
            if try flag("_isRelative") {
                basic = .moveBy([useX ? x : 0, useY ? y : 0], duration)
            } else if useX && useY {
                basic = .moveTo([x, y], duration)
            } else if useX {
                basic = .moveToX(x, duration)
            } else if useY {
                basic = .moveToY(y, duration)
            } else { throw SceneArchiveError.invalid("Move action without axes") }
        case "SKRotate":
            guard try !flag("_useX"), try !flag("_useY"), try flag("_useZ") else {
                throw SceneArchiveError.unsupported("Non-planar rotation action")
            }
            let angle = try number("_rotZ")
            basic = try flag("_isRelative") ? .rotateBy(angle, duration)
                : .rotateTo(angle, duration, shortestUnitArc: flag("_isUnitArc"))
        case "SKScale":
            guard try number("_deltaScaleX") == 0, try number("_deltaScaleY") == 0 else {
                throw SceneArchiveError.unsupported("Partially executed scale action")
            }
            let useX = try flag("_useX"), useY = try flag("_useY")
            guard useX || useY else { throw SceneArchiveError.invalid("Scale action without axes") }
            let target = try Vector2(number("_scaleTargetX"), number("_scaleTargetY"))
            if try flag("_isTargetSizeBased") {
                guard useX && useY, try !flag("_isRelative") else {
                    throw SceneArchiveError.unsupported("Relative or single-axis size-based scale action")
                }
                guard try !graph.isNull(fields["_targetSize"]) else {
                    throw SceneArchiveError.invalid("Missing scale target size")
                }
                let size = try graph.vector(fields["_targetSize"], default: .zero)
                guard size.x.isFinite && size.y.isFinite else {
                    throw SceneArchiveError.invalid("Invalid scale target size")
                }
                basic = .scaleToSize(size, duration)
            } else if try flag("_isRelative") {
                guard useX && useY else {
                    throw SceneArchiveError.unsupported("Single-axis relative scale action")
                }
                basic = .scaleBy(target, duration)
            } else if useX && useY {
                basic = .scaleTo(target, duration)
            } else {
                basic = useX ? .scaleToX(target.x, duration) : .scaleToY(target.y, duration)
            }
        case "SKFade":
            let alpha = try number("_alphaTarget")
            basic = try flag("_isRelative") ? .fadeAlphaBy(alpha, duration) : .fadeAlphaTo(alpha, duration)
        case "SKResize":
            let useWidth = try flag("_useW"), useHeight = try flag("_useH")
            guard useWidth || useHeight else {
                throw SceneArchiveError.invalid("Resize action without dimensions")
            }
            guard try number("_sizeResidual.width") == 0, try number("_sizeResidual.height") == 0 else {
                throw SceneArchiveError.unsupported("Partially executed resize action")
            }
            for key in [useWidth ? "_sizeTarget.width" : nil, useHeight ? "_sizeTarget.height" : nil].compactMap({ $0 }) {
                guard try !graph.isNull(fields[key]) else {
                    throw SceneArchiveError.invalid("Missing resize target")
                }
            }
            let width = try number("_sizeTarget.width"), height = try number("_sizeTarget.height")
            if try flag("_isRelative") {
                basic = .resizeBy([useWidth ? width : 0, useHeight ? height : 0], duration)
            } else if useWidth && useHeight {
                basic = .resizeTo([width, height], duration)
            } else {
                basic = useWidth ? .resizeToWidth(width, duration) : .resizeToHeight(height, duration)
            }
        case "SKColorize":
            guard try !graph.isNull(fields["_colorMix"]), try !graph.isNull(fields["_isMixOnly"]) else {
                throw SceneArchiveError.invalid("Missing color action settings")
            }
            let blend = try number("_colorMix")
            guard (0...1).contains(blend) else { throw SceneArchiveError.invalid("Invalid color blend factor") }
            if try flag("_isMixOnly") {
                basic = .colorizeBlendFactor(blend, duration)
            } else {
                for key in ["_colorBlendR", "_colorBlendG", "_colorBlendB", "_colorBlendA"] {
                    guard try !graph.isNull(fields[key]), try (0...1).contains(number(key)) else {
                        throw SceneArchiveError.invalid("Invalid action color component")
                    }
                }
                basic = .colorize(try graph.color(fields, prefix: "_colorBlend"), blendFactor: blend, duration)
            }
        case "SKSpeed":
            guard try !graph.isNull(fields["_speedTarget"]) else {
                throw SceneArchiveError.invalid("Missing speed target")
            }
            let target = try number("_speedTarget")
            guard target >= 0 else { throw SceneArchiveError.invalid("Negative speed target") }
            guard try number("_deltaSpeed") == 0 else {
                throw SceneArchiveError.unsupported("Partially executed speed action")
            }
            basic = try flag("_isRelative") ? .changeSpeedBy(target, duration) : .changeSpeedTo(target, duration)
        case "SKStrength":
            guard try number("_deltastrength") == 0 else {
                throw SceneArchiveError.unsupported("Partially executed strength action")
            }
            let target = try number("_strengthTarget")
            basic = try flag("_isRelative") ? .strengthBy(target, duration) : .strengthTo(target, duration)
        case "SKFalloff":
            guard try number("_deltafalloff") == 0 else {
                throw SceneArchiveError.unsupported("Partially executed falloff action")
            }
            // SpriteKit's falloff actions leave the falloff as it is, so an archived one only takes time.
            basic = .wait(duration)
        case "SKRunAction":
            guard seconds == 0, try flag("_runOnSubSprite"), try !flag("_waitForKeyedAction"),
                  try graph.isNull(fields["_actionKey"]) else {
                throw SceneArchiveError.unsupported("Retimed, keyed, or non-child run action")
            }
            guard let childName = try graph.string(fields["_subSpriteKey"]), !childName.isEmpty else {
                throw SceneArchiveError.unsupported("Child action requires a literal path")
            }
            let path = childName.hasPrefix("/") ? String(childName.dropFirst()) : childName
            let components = path.split(separator: "/", omittingEmptySubsequences: false)
            guard components.indices.allSatisfy({ index in
                (!components[index].isEmpty && NodeNamePattern(String(components[index])) != nil) || (components[index].isEmpty && index + 1 < components.count
                    && !components[index + 1].isEmpty
                    && components[index + 1] != "." && components[index + 1] != "..")
            }) else {
                throw SceneArchiveError.unsupported("Empty or unsupported recursive child path")
            }
            guard let child = fields["_action"] else {
                throw SceneArchiveError.invalid("Missing child action")
            }
            deferred = .runOnChild(try decode(child), childName)
        case "SKReach":
            // SpriteKit archives neither the target nor the root, so an unarchived reach stretches
            // every ancestor toward the scene's origin.
            basic = .reach(duration)
        case "SKFollowPath":
            // A reversed follow is archived with its path forwards, and SpriteKit plays it forwards.
            let path = try graph.isNull(fields["_cgPath"]) ? Path() : try graph.archivedPath(fields["_cgPath"])
            basic = .follow(path, asOffset: try flag("_isOffset", true), orientToPath: try flag("_orient", true), duration)
        case "SKWait": basic = .wait(duration)
        case "SKHide", "SKRemove":
            guard seconds == 0 else { throw SceneArchiveError.unsupported("Retimed instantaneous action") }
            basic = name == "SKRemove" ? .removeFromParent : (try flag("_hiddenValue") ? .hide : .unhide)
        case "SKPlaySound":
            guard let filename = try graph.string(fields["_fileName"]), !filename.isEmpty else {
                throw SceneArchiveError.invalid("Missing sound filename")
            }
            guard try graph.vector(fields["_position"], default: .zero) == .zero else {
                throw SceneArchiveError.unsupported("Positioned sound action")
            }
            let waits = try flag("_wait")
            guard waits || seconds == 0 else { throw SceneArchiveError.unsupported("Retimed nonwaiting sound action") }
            deferred = .sound(filename, waits ? duration : .zero)
        case "SKAnimate":
            let values = try graph.array(fields["_textures"])
            guard !values.isEmpty, values.count <= 4096, values.count <= budget else {
                throw SceneArchiveError.invalid("Invalid animation frame count")
            }
            budget -= values.count
            guard case let .number(time) = try graph.resolve(fields["_timePerFrame"]),
                  time.isFinite, time >= 0, time <= 31_536_000,
                  abs(time * Double(values.count) - Double(seconds)) < max(0.00001, Double(seconds) * 0.00001) else {
                throw SceneArchiveError.unsupported("Invalid or retimed texture animation")
            }
            let frames = try values.map { try ArchiveTexture($0, graph: graph) }
            let animation: ArchiveAction
            if time == 0 {
                guard seconds == 0, frames.count == 1, try !flag("_restore") else {
                    throw SceneArchiveError.unsupported("Invalid instantaneous texture action")
                }
                animation = .setTexture(frames[0], resize: try flag("_resize"))
            } else {
                guard time >= 1e-9 else {
                    throw SceneArchiveError.unsupported("Invalid texture frame duration")
                }
                animation = .animation(frames, .seconds(time),
                    resize: try flag("_resize"), restore: try flag("_restore"))
            }
            deferred = animation
        case "SKAnimateWarp":
            let values = try graph.array(fields["_grids"])
            guard !values.isEmpty, values.count <= 4096, values.count <= budget else {
                throw SceneArchiveError.invalid("Invalid warp animation grid count")
            }
            budget -= values.count
            let grids = try values.map { try graph.warpGrid($0) }
            let times = try graph.array(fields["_times"]).map { value -> Double in
                guard case let .number(time) = try graph.resolve(value) else { throw SceneArchiveError.invalid("Invalid warp time") }
                return time
            }
            let restore = try flag("_restore")
            guard Action.animate(withWarps: grids, times: times, restore: restore) != nil,
                  abs((times.last ?? 0) - Double(seconds)) < max(0.00001, Double(seconds) * 0.00001) else {
                throw SceneArchiveError.invalid("Invalid warp animation times")
            }
            basic = .animateWarps(grids, times: times, restore: restore)
        case "SKSequence", "SKGroup":
            let values = try graph.array(fields["_actions"])
            var children: [ArchiveAction] = []
            for value in values { children.append(try decode(value)) }
            let composite: ArchiveAction = name == "SKSequence" ? .sequence(children) : .group(children)
            deferred = composite
        case "SKRepeat":
            guard let value = fields["_repeatedAction"] else { throw SceneArchiveError.invalid("Missing repeated action") }
            let child = try decode(value)
            if try flag("_forever") { deferred = .repeated(child, count: nil) }
            else {
                let count = try number("_timesToRepeat")
                guard count >= 0, count <= 100_000, count.rounded() == count else {
                    throw SceneArchiveError.invalid("Invalid action repeat count")
                }
                deferred = .repeated(child, count: Int(count))
            }
        default: throw SceneArchiveError.unsupported("Action class \(name)")
        }
        guard let archived = deferred ?? basic.map(ArchiveAction.basic) else {
            throw SceneArchiveError.invalid("Action class \(name)")
        }
        if ["SKSequence", "SKGroup", "SKRepeat"].contains(name),
           let computed = archived.timingAction.duration {
            let parts = computed.components
            let total = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
            guard abs(total - Double(seconds)) < max(0.00001, Double(seconds) * 0.00001) else {
                throw SceneArchiveError.unsupported("Retimed composite action")
            }
        }
        return .timed(archived, mode)
    }
}
