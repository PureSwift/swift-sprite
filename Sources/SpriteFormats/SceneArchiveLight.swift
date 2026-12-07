//
//  SceneArchiveLight.swift
//  SpriteFormats
//

import SpriteCore
import SpriteGraph

extension ArchiveLight {

    init(_ fields: [String: PropertyValue], graph: KeyedArchive) throws {
        func color(_ name: String, default value: Float, alpha: Float = 1) throws -> Color {
            try Color(red: graph.number(fields[name + ".redComponent"], default: value),
                      green: graph.number(fields[name + ".greenComponent"], default: value),
                      blue: graph.number(fields[name + ".blueComponent"], default: value),
                      alpha: graph.number(fields[name + ".alphaComponent"], default: alpha))
        }
        let falloff = try graph.number(fields["lightDecay"], default: 1)
        guard falloff >= 0 else { throw SceneArchiveError.invalid("Negative light falloff") }
        try self.init(isEnabled: graph.boolean(fields["enabled"], default: true),
                      lightColor: color("lightColor", default: 1), ambientColor: color("ambientColor", default: 0),
                      shadowColor: color("shadowColor", default: 0, alpha: 0.5), falloff: falloff,
                      categoryBitMask: graph.bitMask(fields["lightCategoryBitMask"], default: 1))
    }
}

extension KeyedArchive {

    /// A 32-bit category mask, read without rounding through `Float`; SpriteKit archives
    /// all-bits masks either as `-1` or as `4294967295`.
    func bitMask(_ value: PropertyValue?, default fallback: UInt32) throws -> UInt32 {
        switch try resolve(value) {
        case .null: return fallback
        case let .number(number) where number.rounded() == number && number >= -0x8000_0000 && number <= 0xFFFF_FFFF:
            return UInt32(truncatingIfNeeded: Int64(number))
        default: throw SceneArchiveError.invalid("Invalid bit mask")
        }
    }
}
