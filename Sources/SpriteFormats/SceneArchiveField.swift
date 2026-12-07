//
//  SceneArchiveField.swift
//  SpriteFormats
//

import Foundation
import SpriteCore
import SpriteGraph
import SpritePhysics

/// SpriteKit archives regions in meters, at 150 points per meter.
private let regionPointsPerMeter: Float = 150

extension ArchiveField {

    init(className: String, fields: [String: PropertyValue], graph: KeyedArchive) throws {
        let kind: Kind
        switch className {
        case "SKLinearGravityFieldNode": kind = .linearGravity
        case "SKRadialGravityFieldNode": kind = .radialGravity
        case "SKVelocityFieldNode": kind = .velocity
        case "SKDragFieldNode": kind = .drag
        case "SKVortexFieldNode": kind = .vortex
        case "SKNoiseFieldNode": kind = .noise
        case "SKTurbulenceFieldNode": kind = .turbulence
        case "SKSpringFieldNode": kind = .spring
        case "SKElectricFieldNode": kind = .electric
        case "SKMagneticFieldNode": kind = .magnetic
        default: throw SceneArchiveError.unsupported("Field class \(className)")
        }
        let isEnabled = try graph.boolean(fields["_active"], default: true)
        let strength = try graph.number(fields["_strength"], default: 1)
        let falloff = try graph.number(fields["_falloff"], default: 0)
        let minimumRadius = try graph.number(fields["_minimumRadius"], default: 0.004577637)
        let isExclusive = try graph.boolean(fields["_exclusive"], default: false)
        let categoryBitMask = try graph.bitMask(fields["_categoryBitMask"], default: .max)
        let smoothness = try graph.number(fields["_smoothness"], default: 0)
        let animationSpeed = try graph.number(fields["_animationSpeed"], default: 0)
        let direction = try Self.direction(fields["_direction"], graph: graph)
        guard [strength, falloff, minimumRadius, smoothness, animationSpeed, direction.x, direction.y].allSatisfy(\.isFinite),
              minimumRadius >= 0 else {
            throw SceneArchiveError.invalid("Invalid field settings")
        }
        let region = try graph.isNull(fields["_region"]) ? .infinite : try Self.region(fields["_region"], graph: graph)
        self.init(kind: kind, isEnabled: isEnabled, strength: strength, falloff: falloff, minimumRadius: minimumRadius,
                  isExclusive: isExclusive, categoryBitMask: categoryBitMask, direction: direction,
                  smoothness: smoothness, animationSpeed: animationSpeed, region: region)
    }

    /// The x and y of an archived three-component float vector, stored big-endian.
    private static func direction(_ value: PropertyValue?, graph: KeyedArchive) throws -> Vector2 {
        var resolved = try graph.resolve(value)
        if case .null = resolved { return .zero }
        if let fields = resolved.dictionary { resolved = try graph.resolve(fields["NS.data"]) }
        guard case let .data(data) = resolved, data.count == 12 else {
            throw SceneArchiveError.invalid("Invalid field direction")
        }
        let components = (0 ..< 3).map { index in
            Float(bitPattern: data.subdata(in: index * 4 ..< index * 4 + 4).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }.bigEndian)
        }
        return Vector2(components[0], components[1])
    }

    /// An archived `SKRegion`: up to two shapes joined by one operation, possibly inverted.
    private static func region(_ value: PropertyValue?, graph: KeyedArchive) throws -> PhysicsFieldRegion {
        let wrapper = try graph.dictionary(value)
        guard try graph.className(wrapper) == "SKRegion" else { throw SceneArchiveError.unsupported("Field region class") }
        let fields = try graph.dictionary(wrapper["_region"])
        guard try graph.className(fields) == "PKRegion" else { throw SceneArchiveError.unsupported("Field region class") }
        func shape(_ typeKey: String, suffix: String) throws -> PhysicsFieldRegion? {
            // Sizes in points, to a thousandth, undoing the float error of storing them in meters.
            let half = try (Vector2(graph.number(fields["_halfx" + suffix], default: 0),
                                    graph.number(fields["_halfy" + suffix], default: 0)) * regionPointsPerMeter * 1000)
                .rounded(.toNearestOrEven) / 1000
            switch try graph.string(fields[typeKey]) ?? "empty" {
            case "empty": return nil
            case "infinite": return .infinite
            case "box": return .rectangle(size: half * 2)
            case "ellipsoidal":
                guard half.x == half.y else { throw SceneArchiveError.unsupported("Elliptical field region") }
                return .circle(radius: half.x)
            case "cgpath":
                guard suffix.isEmpty else { throw SceneArchiveError.unsupported("Combined path field region") }
                return .path(try graph.archivedPath(fields["_cgpath"], scale: regionPointsPerMeter))
            case let other: throw SceneArchiveError.unsupported("Field region type \(other)")
            }
        }
        var region = try shape("_type", suffix: "") ?? .inverse(.infinite)
        if let other = try shape("_type2", suffix: "2") {
            switch try graph.string(fields["_op"]) ?? "no-op" {
            case "no-op": break
            case "union": region = .union(region, other)
            case "intersection": region = .intersection(region, other)
            case "difference": region = .difference(region, other)
            case let other: throw SceneArchiveError.unsupported("Field region operation \(other)")
            }
        }
        if try graph.boolean(fields["_isexclusive"], default: false) { region = .inverse(region) }
        return region
    }
}
