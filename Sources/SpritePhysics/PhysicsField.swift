//
//  PhysicsField.swift
//  SpritePhysics
//

import SpriteCore
import SwiftMath

/// The area where a ``PhysicsField`` acts, in the field's own coordinates, like SpriteKit's
/// `SKRegion`. A body is in the region when its center is.
public indirect enum PhysicsFieldRegion: Equatable, Sendable {
    /// Everywhere.
    case infinite
    /// A circle centered on the field.
    case circle(radius: Float)
    /// A rectangle centered on the field.
    case rectangle(size: Vector2)
    /// The inside of a path's subpaths, by the even-odd rule.
    case path(Path)
    /// Everywhere outside a region.
    case inverse(PhysicsFieldRegion)
    case union(PhysicsFieldRegion, PhysicsFieldRegion)
    case intersection(PhysicsFieldRegion, PhysicsFieldRegion)
    /// The first region without the second.
    case difference(PhysicsFieldRegion, PhysicsFieldRegion)

    public func contains(_ point: Vector2) -> Bool {
        switch self {
        case .infinite:
            return true
        case let .circle(radius):
            return (point * point).sum() <= radius * radius
        case let .rectangle(size):
            return abs(point.x) <= size.x / 2 && abs(point.y) <= size.y / 2
        case let .path(path):
            var inside = false
            for subpath in path.flattened() where subpath.points.count > 2 {
                var previous = subpath.points[subpath.points.count - 1]
                for current in subpath.points {
                    if (current.y > point.y) != (previous.y > point.y),
                       point.x < (previous.x - current.x) * (point.y - current.y) / (previous.y - current.y) + current.x {
                        inside.toggle()
                    }
                    previous = current
                }
            }
            return inside
        case let .inverse(region):
            return !region.contains(point)
        case let .union(a, b):
            return a.contains(point) || b.contains(point)
        case let .intersection(a, b):
            return a.contains(point) && b.contains(point)
        case let .difference(a, b):
            return a.contains(point) && !b.contains(point)
        }
    }
}

/// What a body is like where a custom field acts on it, in the field's coordinates.
public struct PhysicsFieldSample: Sendable {
    /// The body's center, in points from the field.
    public var position: Vector2
    /// Points per second.
    public var velocity: Vector2
    public var mass: Float
    public var charge: Float
    /// The step's length in seconds.
    public var deltaTime: Double
}

/// A force field acting on bodies in a ``PhysicsWorld``, like SpriteKit's `SKFieldNode`.
///
/// Strengths follow SpriteKit's units, measured from it with 150 points per meter, so a field
/// from a scene archive moves bodies as it does in SpriteKit. Distances are measured in the
/// field's own coordinates; the field's transform scales and turns the force.
public struct PhysicsField: Sendable {

    public enum Kind: Sendable {
        /// Accelerates bodies by `vector` (meters per second squared) times the strength, like
        /// gravity.
        case linearGravity(Vector2)
        /// Accelerates bodies toward the field by the strength in meters per second squared.
        case radialGravity
        /// Sets bodies' velocity to `vector` in meters per second. As in SpriteKit, strength
        /// and falloff have no effect.
        ///
        /// QUIRK: the field's transform does not turn or scale the velocity. Observed through
        /// SpriteKit's public API on macOS 27.0.1 with field nodes turned a quarter turn, scaled
        /// by 2 and flipped, and under a turned parent; pinned by `velocityFieldsIgnoreTheirTransform`.
        case velocity(Vector2)
        /// Sets bodies' velocity from a texture's red and green channels, which give x and y.
        ///
        /// QUIRK: observed through SpriteKit's public API on macOS 27.0.1, with bodies of no
        /// gravity or damping in a scene. A channel byte `c` gives `(c - 127) / 127` meters per
        /// second. The texel read is the one at (`width / 2`, `height / 2`), counted from the
        /// top left, whatever the body's position is, and the field's strength multiplies the
        /// result twice, so a strength of 2 gives four times the velocity and a negative
        /// strength gives what its absolute value does. Pinned by `velocityTextureFieldReadsTheCenterTexel`.
        ///
        /// QUIRK: the field's transform does not turn the velocity, but its scale multiplies it
        /// by the absolute product of the x and y scales in the world, so a field node scaled by
        /// 2 under a parent scaled by 1.5 gives nine times the velocity. Observed the same way on
        /// macOS 27.0.1 with scales of 0.5, 2 and 3 on the node and on its parent, a scale of -2,
        /// and quarter and eighth turns; pinned by `velocityTextureFieldGrowsWithTheArea`.
        case velocityTexture(PixelBuffer)
        /// Slows bodies with a force of the strength times the square of their speed in meters
        /// per second.
        case drag
        /// Pushes bodies counterclockwise around the field. As measured from SpriteKit, the
        /// force is the strength divided by the body's mass, in newtons.
        case vortex
        /// Pushes bodies with a smoothly changing random force of up to about the strength in
        /// newtons. Lower smoothness changes it more quickly from place to place, and the
        /// animation speed how quickly it changes over time.
        case noise(smoothness: Float, animationSpeed: Float)
        /// Like noise, but an acceleration that grows with the square of a body's speed.
        case turbulence(smoothness: Float, animationSpeed: Float)
        /// Pulls bodies toward the field with a force of the strength in newtons; with the
        /// default falloff of -1 it grows with distance, like a spring.
        case spring
        /// Pushes bodies with a force of the strength times their charge in newtons, away from
        /// the field for a positive charge.
        case electric
        /// Pushes moving charged bodies sideways with a force of the strength times their
        /// charge and speed in meters per second, in newtons.
        case magnetic
        /// A force in the field's coordinates, in newtons times 150 (kilogram-points per
        /// second squared), for a body.
        case custom(@Sendable (PhysicsFieldSample) -> Vector2)
    }

    public var kind: Kind

    public var strength: Float = 1

    /// The power of the distance in meters that divides the field's force. The default
    /// depends on the kind, as in SpriteKit.
    public var falloff: Float

    /// Distances closer than this, in points, count as this distance.
    public var minimumRadius: Float = 0.004577637

    public var region: PhysicsFieldRegion = .infinite

    /// Whether a body in this field's region is moved by no other field.
    public var isExclusive = false

    /// The field acts on bodies whose field bit mask shares a category with this.
    public var categoryBitMask: PhysicsCategory = .all

    /// The field's coordinates in the world's.
    public var transform: Matrix3x3 = .identity

    public init(kind: Kind) {
        self.kind = kind
        falloff = Self.defaultFalloff(for: kind)
    }

    /// SpriteKit's falloff for each kind of field.
    public static func defaultFalloff(for kind: Kind) -> Float {
        switch kind {
        case .radialGravity: 2
        case .spring: -1
        case .electric, .magnetic: 1
        default: 0
        }
    }
}

extension PhysicsField.Kind {
    /// Whether the field sets a body's velocity rather than pushing it.
    var setsVelocity: Bool {
        switch self {
        case .velocity, .velocityTexture: true
        default: false
        }
    }
}

// MARK: - Evaluation

/// SpriteKit's fields measure in meters, at 150 points per meter.
let fieldPointsPerMeter: Float = 150

extension PhysicsField {

    /// What a field does to a body this step.
    enum Effect {
        case none
        /// A force in world units (kilogram-points per second squared).
        case force(Vector2)
        /// A velocity to set, in points per second.
        case velocity(Vector2)
    }

    /// Whether the field acts on a body at a world point.
    func reaches(_ body: PhysicsBody, at position: Vector2, inverse: Matrix3x3) -> Bool {
        body.fieldBitMask.intersects(categoryBitMask) && region.contains(inverse.transform(point: position))
    }

    func effect(on body: PhysicsBody, position: Vector2, velocity: Vector2, inverse: Matrix3x3, time: Double,
                deltaTime: Double) -> Effect {
        effect(mass: body.mass, charge: body.charge, position: position, velocity: velocity, inverse: inverse,
               time: time, deltaTime: deltaTime)
    }

    func effect(mass: Float, charge: Float, position: Vector2, velocity: Vector2, inverse: Matrix3x3, time: Double,
                deltaTime: Double) -> Effect {
        let local = inverse.transform(point: position)
        let localVelocity = inverse.transform(vector: velocity) / fieldPointsPerMeter
        let distance = max((local * local).sum().squareRoot(), minimumRadius) / fieldPointsPerMeter
        let attenuation = falloff == 0 ? 1 : 1 / Math.pow(distance, falloff)
        let length = (local * local).sum().squareRoot()
        let outward = length > 0 ? local / length : .zero
        // A force in newtons, or an acceleration in meters per second squared, in the field's
        // coordinates.
        let newtons: Vector2
        switch kind {
        case let .linearGravity(vector):
            newtons = vector * strength * attenuation * mass
        case .radialGravity:
            newtons = -outward * strength * attenuation * mass
        case let .velocity(vector):
            return .velocity(vector * fieldPointsPerMeter)
        case let .velocityTexture(texture):
            guard texture.width > 0, texture.height > 0 else { return .none }
            let i = ((texture.height / 2) * texture.width + texture.width / 2) * 4
            let sample = Vector2((Float(texture.pixels[i]) - 127) / 127, (Float(texture.pixels[i + 1]) - 127) / 127)
            return .velocity(sample * (strength * strength) * areaScale * fieldPointsPerMeter)
        case .drag:
            let speed = (localVelocity * localVelocity).sum().squareRoot()
            newtons = -localVelocity * speed * strength * attenuation
        case .vortex:
            guard mass > 0 else { return .none }
            newtons = Vector2(-outward.y, outward.x) * strength * attenuation / mass
        case let .noise(smoothness, animationSpeed):
            newtons = Self.noise(at: local / fieldPointsPerMeter, time: time * Double(animationSpeed),
                smoothness: smoothness) * strength * attenuation
        case let .turbulence(smoothness, animationSpeed):
            let squaredSpeed = (localVelocity * localVelocity).sum()
            newtons = Self.noise(at: local / fieldPointsPerMeter, time: time * Double(animationSpeed),
                smoothness: smoothness) * strength * attenuation * squaredSpeed * mass
        case .spring:
            newtons = -outward * strength * attenuation
        case .electric:
            newtons = outward * strength * charge * attenuation
        case .magnetic:
            // The velocity crossed with a field pointing out of the screen.
            newtons = Vector2(localVelocity.y, -localVelocity.x) * strength * charge * attenuation
        case let .custom(evaluate):
            let force = evaluate(PhysicsFieldSample(position: local, velocity: localVelocity * fieldPointsPerMeter,
                mass: mass, charge: charge, deltaTime: deltaTime))
            return .force(transform.transform(vector: force))
        }
        return .force(transform.transform(vector: newtons) * fieldPointsPerMeter)
    }

    /// How many times larger the field's transform makes an area: the absolute product of its
    /// scales, whatever it turns by.
    var areaScale: Float {
        let (x, y, _) = transform.columns
        return abs(x.x * y.y - y.x * x.y)
    }

    /// A smoothly changing vector with components between -1 and 1, at a point in meters.
    ///
    /// Noise and turbulence use this engine's own noise, so they can't match SpriteKit's pushes.
    static func noise(at point: Vector2, time: Double, smoothness: Float) -> Vector2 {
        // Smoother noise changes over longer distances.
        let frequency = 1 + (1 - max(0, min(1, smoothness))) * 4
        let p = point * frequency
        let t = Float(time.truncatingRemainder(dividingBy: 4096))
        return Vector2(valueNoise(p.x, p.y, t, seed: 0x9E37_79B9), valueNoise(p.x, p.y, t, seed: 0x85EB_CA6B))
    }

    /// Value noise between -1 and 1, smoothly interpolated between lattice points.
    private static func valueNoise(_ x: Float, _ y: Float, _ z: Float, seed: UInt32) -> Float {
        let (x0, y0, z0) = (x.rounded(.down), y.rounded(.down), z.rounded(.down))
        let (fx, fy, fz) = (x - x0, y - y0, z - z0)
        func fade(_ t: Float) -> Float { t * t * (3 - 2 * t) }
        func lattice(_ i: Float, _ j: Float, _ k: Float) -> Float {
            var h = seed ^ UInt32(bitPattern: Int32(truncatingIfNeeded: Int(i))) &* 0x27D4_EB2D
            h ^= UInt32(bitPattern: Int32(truncatingIfNeeded: Int(j))) &* 0x1656_67B1
            h ^= UInt32(bitPattern: Int32(truncatingIfNeeded: Int(k))) &* 0xD3A2_646C
            h ^= h >> 15
            h = h &* 0x2C1B_3C6D
            h ^= h >> 12
            return Float(h & 0xFFFF) / 32767.5 - 1
        }
        func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
        let (u, v, w) = (fade(fx), fade(fy), fade(fz))
        let front = mix(mix(lattice(x0, y0, z0), lattice(x0 + 1, y0, z0), u),
                        mix(lattice(x0, y0 + 1, z0), lattice(x0 + 1, y0 + 1, z0), u), v)
        let back = mix(mix(lattice(x0, y0, z0 + 1), lattice(x0 + 1, y0, z0 + 1), u),
                       mix(lattice(x0, y0 + 1, z0 + 1), lattice(x0 + 1, y0 + 1, z0 + 1), u), v)
        return mix(front, back, w)
    }
}

// MARK: - Particles

/// Fields as they act on particles, the way SpriteKit's fields move an emitter's particles.
///
/// As measured from SpriteKit, a field pushes a particle as it would a body with a mass and a
/// charge of 1. Velocity fields and exclusive fields don't act on particles, and an exclusive
/// field keeps no other field from acting.
public struct ParticleFields: Sendable {

    private let fields: [(field: PhysicsField, inverse: Matrix3x3)]

    /// Seconds simulated, which animates noise and turbulence.
    public let time: Double

    /// Fields in one coordinate space, the one particle positions are given in.
    public init(_ fields: [PhysicsField], time: Double) {
        self.fields = fields.compactMap { field in
            if field.isExclusive { return nil }
            if field.kind.setsVelocity { return nil }
            return field.transform.inverse.map { (field, $0) }
        }
        self.time = time
    }

    public var isEmpty: Bool { fields.isEmpty }

    /// The acceleration in points per second squared that the fields in `fieldBitMask`'s
    /// categories give a particle at `position` moving at `velocity`.
    public func acceleration(at position: Vector2, velocity: Vector2, fieldBitMask: PhysicsCategory,
                             deltaTime: Double) -> Vector2 {
        var total = Vector2.zero
        for (field, inverse) in fields
        where fieldBitMask.intersects(field.categoryBitMask) && field.region.contains(inverse.transform(point: position)) {
            // With a mass of 1, the force in kilogram-points per second squared is the acceleration.
            if case let .force(force) = field.effect(mass: 1, charge: 1, position: position, velocity: velocity,
                                                     inverse: inverse, time: time, deltaTime: deltaTime),
               force.x.isFinite, force.y.isFinite {
                total += force
            }
        }
        return total
    }
}
