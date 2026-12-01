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

/// An archived `SKFieldNode`'s settings.
struct ArchiveField: Sendable {

    /// The archived classes of field nodes, one for each kind.
    static let classNames: Set<String> = [
        "SKLinearGravityFieldNode", "SKRadialGravityFieldNode", "SKVelocityFieldNode", "SKDragFieldNode",
        "SKVortexFieldNode", "SKNoiseFieldNode", "SKTurbulenceFieldNode", "SKSpringFieldNode",
        "SKElectricFieldNode", "SKMagneticFieldNode",
    ]

    enum Kind: Sendable {
        case linearGravity, radialGravity, velocity, drag, vortex, noise, turbulence, spring, electric, magnetic
    }

    var kind: Kind
    var isEnabled: Bool
    var strength: Float
    var falloff: Float
    var minimumRadius: Float
    var isExclusive: Bool
    var categoryBitMask: UInt32
    var direction: Vector2
    var smoothness: Float
    var animationSpeed: Float
    var region: PhysicsFieldRegion

    init(className: String, fields: [String: PropertyValue], graph: KeyedArchive) throws {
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
        isEnabled = try graph.boolean(fields["_active"], default: true)
        strength = try graph.number(fields["_strength"], default: 1)
        falloff = try graph.number(fields["_falloff"], default: 0)
        minimumRadius = try graph.number(fields["_minimumRadius"], default: 0.004577637)
        isExclusive = try graph.boolean(fields["_exclusive"], default: false)
        categoryBitMask = try graph.bitMask(fields["_categoryBitMask"], default: .max)
        smoothness = try graph.number(fields["_smoothness"], default: 0)
        animationSpeed = try graph.number(fields["_animationSpeed"], default: 0)
        direction = try Self.direction(fields["_direction"], graph: graph)
        guard [strength, falloff, minimumRadius, smoothness, animationSpeed, direction.x, direction.y].allSatisfy(\.isFinite),
              minimumRadius >= 0 else {
            throw SceneArchiveError.invalid("Invalid field settings")
        }
        region = try graph.isNull(fields["_region"]) ? .infinite : try Self.region(fields["_region"], graph: graph)
    }

    @MainActor func makeNode() -> FieldNode {
        let node: FieldNode
        switch kind {
        case .linearGravity: node = .linearGravity(vector: direction)
        case .radialGravity: node = .radialGravity()
        case .velocity: node = .velocity(vector: direction)
        case .drag: node = .drag()
        case .vortex: node = .vortex()
        case .noise: node = .noise(smoothness: smoothness, animationSpeed: animationSpeed)
        case .turbulence: node = .turbulence(smoothness: smoothness, animationSpeed: animationSpeed)
        case .spring: node = .spring()
        case .electric: node = .electric()
        case .magnetic: node = .magnetic()
        }
        node.isEnabled = isEnabled
        node.strength = strength
        node.falloff = falloff
        node.minimumRadius = minimumRadius
        node.isExclusive = isExclusive
        node.categoryBitMask = PhysicsCategory(rawValue: categoryBitMask)
        node.region = region
        return node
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
                return .path(try path(fields["_cgpath"], graph: graph))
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

    /// An archived path of move, line, curve and close elements, with points in meters.
    private static func path(_ value: PropertyValue?, graph: KeyedArchive) throws -> Path {
        let elements = try graph.array(value)
        guard elements.count <= 4096 else { throw SceneArchiveError.invalid("Invalid field region path") }
        var path = Path()
        for element in elements {
            let fields = try graph.dictionary(element)
            let keys = try graph.array(fields["NS.keys"])
            let values = try graph.array(fields["NS.objects"])
            guard keys.count == values.count else { throw SceneArchiveError.invalid("Invalid field region path") }
            var entry: [String: PropertyValue] = [:]
            for (key, value) in zip(keys, values) {
                guard let name = try graph.string(key) else { throw SceneArchiveError.invalid("Invalid field region path") }
                entry[name] = value
            }
            let points = try graph.array(entry["points"]).map { try graph.vector($0, default: .zero) * regionPointsPerMeter }
            switch (try graph.number(entry["type"], default: -1), points.count) {
            case (0, 1): path.move(to: points[0])
            case (1, 1): path.addLine(to: points[0])
            case (2, 2): path.addQuadCurve(to: points[1], control: points[0])
            case (3, 3): path.addCurve(to: points[2], control1: points[0], control2: points[1])
            case (4, _): path.closeSubpath()
            default: throw SceneArchiveError.invalid("Invalid field region path element")
            }
        }
        return path
    }
}
