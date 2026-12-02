import Foundation
import SpriteGraph

/// A node's archived `userData` dictionary.
struct ArchiveUserData: Sendable {

    var values: [String: UserDataValue]

    /// Entries left out, by key path, with the class of the value each held.
    var skipped: [String]

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        var skipped: [String] = []
        guard case let .dictionary(values)? = try Self.value(value, path: "", graph: graph, depth: 0, skipped: &skipped) else {
            throw SceneArchiveError.invalid("User data is not a dictionary")
        }
        self.values = values
        self.skipped = skipped
    }

    /// Nesting deeper than this is left out rather than decoded.
    static let maximumDepth = 32

    /// The value, or `nil` when it's of a class user data doesn't hold, noted in `skipped`.
    private static func value(_ value: PropertyValue, path: String, graph: KeyedArchive, depth: Int,
                              skipped: inout [String]) throws -> UserDataValue? {
        let resolved = try graph.resolve(value)
        switch resolved {
        case let .bool(value): return .bool(value)
        case let .number(value): return .number(value)
        case let .string(value): return .string(value)
        case let .data(value): return .data([UInt8](value))
        case .null:
            skipped.append("\(path) (nil)")
            return nil
        case .uid, .array:
            throw SceneArchiveError.invalid("User data value")
        case let .dictionary(fields):
            let className = try graph.className(fields)
            guard depth < maximumDepth else {
                skipped.append("\(path) (nested too deeply)")
                return nil
            }
            func child(_ key: String) -> String { path.isEmpty ? key : "\(path).\(key)" }
            switch className {
            case "NSString", "NSMutableString":
                guard let string = try graph.string(fields["NS.string"]) else { throw SceneArchiveError.invalid("User data string") }
                return .string(string)
            case "NSData", "NSMutableData":
                guard case let .data(data) = try graph.resolve(fields["NS.bytes"]) else {
                    throw SceneArchiveError.invalid("User data bytes")
                }
                return .data([UInt8](data))
            case "NSColor":
                return .color(try ArchiveAttributedText.color(resolved, graph: graph))
            case "NSArray", "NSMutableArray":
                var items: [UserDataValue] = []
                for (index, item) in try graph.array(resolved).enumerated() {
                    if let item = try self.value(item, path: child("\(index)"), graph: graph, depth: depth + 1, skipped: &skipped) {
                        items.append(item)
                    }
                }
                return .array(items)
            case "NSDictionary", "NSMutableDictionary":
                let keys = try graph.array(fields["NS.keys"]), objects = try graph.array(fields["NS.objects"])
                guard keys.count == objects.count else { throw SceneArchiveError.invalid("User data dictionary") }
                var entries: [String: UserDataValue] = [:]
                for (key, object) in zip(keys, objects) {
                    let name: String
                    switch try graph.resolve(key) {
                    case let .string(string): name = string
                    case let .dictionary(keyFields) where ["NSString", "NSMutableString"].contains(try graph.className(keyFields)):
                        name = try graph.string(keyFields["NS.string"]) ?? ""
                    default:
                        skipped.append("\(child("?")) (key that isn't a string)")
                        continue
                    }
                    if let item = try self.value(object, path: child(name), graph: graph, depth: depth + 1, skipped: &skipped) {
                        entries[name] = item
                    }
                }
                return .dictionary(entries)
            default:
                skipped.append("\(path) (\(className))")
                return nil
            }
        }
    }
}
