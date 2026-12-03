//
//  UserDataValue.swift
//  SpriteGraph
//

import SpriteCore

/// A value in a node's ``Node/userData``: the property list values, and colors, that the Scene
/// Editor and `SKNode.userData` keep.
nonisolated public enum UserDataValue: Hashable, Sendable {
    case bool(Bool)
    /// Integers and floating-point numbers alike, as `NSNumber` holds them.
    case number(Double)
    case string(String)
    case color(Color)
    case data([UInt8])
    case array([UserDataValue])
    case dictionary([String: UserDataValue])

    public var boolValue: Bool? {
        switch self {
        case let .bool(value): value
        case let .number(value): value != 0
        default: nil
        }
    }

    public var doubleValue: Double? {
        switch self {
        case let .number(value): value
        case let .bool(value): value ? 1 : 0
        default: nil
        }
    }

    public var floatValue: Float? { doubleValue.map(Float.init) }

    /// The number when it's a whole number that fits an `Int`.
    public var intValue: Int? {
        guard let value = doubleValue, value.rounded() == value,
              value >= -0x1p63, value < 0x1p63 else { return nil }
        return Int(value)
    }

    public var stringValue: String? {
        if case let .string(value) = self { return value }
        return nil
    }

    public var colorValue: Color? {
        if case let .color(value) = self { return value }
        return nil
    }

    public var dataValue: [UInt8]? {
        if case let .data(value) = self { return value }
        return nil
    }

    public var arrayValue: [UserDataValue]? {
        if case let .array(value) = self { return value }
        return nil
    }

    public var dictionaryValue: [String: UserDataValue]? {
        if case let .dictionary(value) = self { return value }
        return nil
    }
}

nonisolated extension UserDataValue: ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral,
    ExpressibleByStringLiteral, ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral {

    public init(booleanLiteral value: Bool) { self = .bool(value) }
    public init(integerLiteral value: Int) { self = .number(Double(value)) }
    public init(floatLiteral value: Double) { self = .number(value) }
    public init(stringLiteral value: String) { self = .string(value) }
    public init(arrayLiteral elements: UserDataValue...) { self = .array(elements) }
    public init(dictionaryLiteral elements: (String, UserDataValue)...) {
        self = .dictionary(Dictionary(elements, uniquingKeysWith: { _, last in last }))
    }
}
