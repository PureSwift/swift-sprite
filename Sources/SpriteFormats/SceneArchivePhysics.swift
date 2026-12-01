import SpriteCore
import SpritePhysics

/// Native SpriteKit archives use 150 points per meter (including density's area units).
private let archivePointsPerMeter: Float = 150

struct ArchivePhysicsWorld: Sendable {
    let gravity: Vector2
    let speed: Float
    let joints: [ArchiveJoint]

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        let fields = try graph.dictionary(value)
        guard try graph.className(fields) == "PKPhysicsWorld" else {
            throw SceneArchiveError.unsupported("Physics world class")
        }
        let values = try graph.isNull(fields["_joints"]) ? [] : try graph.array(fields["_joints"])
        guard values.count <= 10_000 else { throw SceneArchiveError.invalid("Too many physics joints") }
        joints = try values.compactMap { try ArchiveJoint($0, graph: graph) }
        gravity = try graph.vector(fields["gravity"], default: [0, -9.8]) * archivePointsPerMeter
        speed = try graph.number(fields["speedMultiplier"], default: 1)
        guard gravity.x.isFinite, gravity.y.isFinite, speed >= 0 else {
            throw SceneArchiveError.invalid("Invalid physics world settings")
        }
    }
}

struct ArchivePhysicsBody: Sendable {
    let shape: PhysicsShape
    let density: Float
    let friction: Float
    let restitution: Float
    let linearDamping: Float
    let angularDamping: Float
    let velocity: Vector2
    let angularVelocity: Float
    let dynamic: Bool
    let pinned: Bool
    let affectedByGravity: Bool
    let allowsRotation: Bool
    let usesContinuousCollisionDetection: Bool
    let category: UInt32
    let collision: UInt32
    let contact: UInt32
    let charge: Float
    let fieldBitMask: UInt32

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        let fields = try graph.dictionary(value)
        guard try graph.className(fields) == "PKPhysicsBody" else {
            throw SceneArchiveError.unsupported("Physics body class")
        }
        pinned = try graph.boolean(fields["pinned"], default: false)
        charge = try graph.number(fields["charge"], default: 0)
        guard charge.isFinite else { throw SceneArchiveError.invalid("Invalid physics charge") }
        fieldBitMask = try graph.bitMask(fields["fieldBitMask"], default: .max)
        switch try graph.number(fields["_shapeType"], default: -1) {
        case 1:
            let radius = try graph.number(fields["_radius"], default: 0)
            guard radius > 0, radius <= 1_000_000 else { throw SceneArchiveError.invalid("Invalid physics radius") }
            shape = .circle(radius: radius, center: try graph.vector(fields["_p0"], default: .zero))
        case 2:
            let size = try graph.vector(fields["_size"], default: .zero)
            guard size.x > 0, size.y > 0, size.x <= 1_000_000, size.y <= 1_000_000 else {
                throw SceneArchiveError.invalid("Invalid physics rectangle")
            }
            shape = .rectangle(size: size, center: try graph.vector(fields["_p0"], default: .zero))
        case 3:
            shape = .polygon(try Self.polygon(fields["_path"], graph: graph))
        case 4:
            guard try !graph.isNull(fields["_p0"]), try !graph.isNull(fields["_p1"]) else {
                throw SceneArchiveError.invalid("Missing physics edge endpoint")
            }
            let start = try graph.vector(fields["_p0"], default: .zero)
            let end = try graph.vector(fields["_p1"], default: .zero)
            try Self.validateEdges([start, end], closed: false)
            shape = .edge(from: start, to: end)
        case 5, 6:
            let closed = try graph.number(fields["_shapeType"], default: -1) == 6
            // SpriteKit flattens curves into points that can repeat; repeats make no edge.
            var points: [Vector2] = []
            for point in try Self.path(fields["_path"], graph: graph) where point != points.last { points.append(point) }
            if closed, points.count > 1, points.first == points.last { points.removeLast() }
            try Self.validateEdges(points, closed: closed)
            shape = closed ? .edgeLoop(points) : .edgeChain(points)
        case 7:
            shape = try Self.compound(fields, graph: graph)
        default: throw SceneArchiveError.unsupported("Physics shape type")
        }
        let center = try graph.vector(fields["_p0"], default: .zero)
        guard abs(center.x) <= 1_000_000, abs(center.y) <= 1_000_000 else {
            throw SceneArchiveError.invalid("Invalid physics center")
        }
        density = try graph.number(fields["density"], default: 1) / (archivePointsPerMeter * archivePointsPerMeter)
        friction = try graph.number(fields["friction"], default: 0.2)
        restitution = try graph.number(fields["restitution"], default: 0.2)
        linearDamping = try graph.number(fields["linearDamping"], default: 0.1)
        angularDamping = try graph.number(fields["angularDamping"], default: 0.1)
        guard density > 0, density <= 1e12, friction >= 0, friction <= 1, restitution >= 0, restitution <= 1,
              linearDamping >= 0, angularDamping >= 0 else {
            throw SceneArchiveError.invalid("Invalid physics material or density")
        }
        velocity = try graph.vector(fields["linearVelocity"], default: .zero)
        angularVelocity = try graph.number(fields["angularVelocity"], default: 0)
        dynamic = try graph.boolean(fields["dynamic"], default: true)
        affectedByGravity = try graph.boolean(fields["affectedByGravity"], default: true)
        allowsRotation = try graph.boolean(fields["allowRotation"], default: true)
        // The misspelling is part of SpriteKit's native archive key.
        usesContinuousCollisionDetection = try graph.boolean(fields["needsContinuousCollsionDetection"], default: false)
        category = try Self.mask(fields["categoryBitMask"], default: .max, graph: graph)
        collision = try Self.mask(fields["collisionBitMask"], default: .max, graph: graph)
        contact = try Self.mask(fields["intersectionTestBitMask"], default: 0, graph: graph)
    }

    /// The body, its shape scaled as SpriteKit scales it by the node's ancestors.
    func makeBody(scale: Vector2 = .one) -> PhysicsBody {
        let body = PhysicsBody(shape: scale == .one ? shape : shape.scaled(by: scale))
        body.density = density
        body.friction = friction
        body.restitution = restitution
        body.linearDamping = linearDamping
        body.angularDamping = angularDamping
        body.velocity = velocity
        body.angularVelocity = angularVelocity
        // SpriteKit ignores the archived dynamic flag for bodies without volume.
        body.isDynamic = dynamic && body.area > 0
        body.isPinned = pinned
        body.affectedByGravity = affectedByGravity
        body.allowsRotation = allowsRotation
        body.usesContinuousCollisionDetection = usesContinuousCollisionDetection
        body.categoryBitMask = PhysicsCategory(rawValue: category)
        body.collisionBitMask = PhysicsCategory(rawValue: collision)
        body.contactTestBitMask = PhysicsCategory(rawValue: contact)
        body.charge = charge
        body.fieldBitMask = PhysicsCategory(rawValue: fieldBitMask)
        return body
    }

    private static func mask(_ value: PropertyValue?, default fallback: UInt32, graph: KeyedArchive) throws -> UInt32 {
        let value = try graph.resolve(value)
        if case .null = value { return fallback }
        // Native archives encode UInt32 masks as signed int32; do not round through Float.
        guard case let .number(number) = value, number.isFinite, number.rounded() == number,
              number >= Double(Int32.min), number <= Double(UInt32.max) else {
            throw SceneArchiveError.invalid("Invalid physics bit mask")
        }
        return number < 0 ? UInt32(bitPattern: Int32(number)) : UInt32(number)
    }

    private static func compound(_ fields: [String: PropertyValue], graph: KeyedArchive) throws -> PhysicsShape {
        guard case let .number(count) = try graph.resolve(fields["_compoundBodyCount"]),
              count.rounded() == count, (1...256).contains(count) else {
            throw SceneArchiveError.invalid("Invalid compound physics shape count")
        }
        var cursor = 0
        var vertexBudget = 4096
        func next() throws -> PropertyValue {
            let key = "$\(cursor)"
            cursor += 1
            guard let value = fields[key], try !graph.isNull(value) else {
                throw SceneArchiveError.invalid("Missing compound physics shape field")
            }
            return value
        }
        var shapes: [PhysicsShape] = []
        for _ in 0..<Int(count) {
            switch try graph.string(next()) {
            case "circle":
                let radius = try graph.vector(next(), default: .zero)
                let center = try graph.vector(next(), default: .zero)
                guard radius.x > 0, radius.x <= 1_000_000, radius.y == 0,
                      abs(center.x) <= 1_000_000, abs(center.y) <= 1_000_000 else {
                    throw SceneArchiveError.invalid("Invalid compound physics circle")
                }
                shapes.append(.circle(radius: radius.x, center: center))
            case "polygon":
                // Compound polygon paths use meters; compound circles retain point units.
                let points = try polygon(next(), graph: graph, scale: archivePointsPerMeter,
                    maximumElements: min(1025, vertexBudget + 1))
                guard points.count <= vertexBudget else {
                    throw SceneArchiveError.invalid("Compound physics vertex limit")
                }
                vertexBudget -= points.count
                shapes.append(.polygon(points))
            default:
                throw SceneArchiveError.unsupported("Compound physics shape kind")
            }
        }
        guard !fields.keys.contains(where: { key in
            key.first == "$" && Int(key.dropFirst()).map { $0 < 0 || $0 >= cursor } == true
        }) else {
            throw SceneArchiveError.invalid("Unexpected compound physics shape field")
        }
        return .compound(shapes)
    }

    private static func validateEdges(_ points: [Vector2], closed: Bool) throws {
        guard points.count >= (closed ? 3 : 2),
              points.allSatisfy({ abs($0.x) <= 1_000_000 && abs($0.y) <= 1_000_000 }) else {
            throw SceneArchiveError.invalid("Invalid physics edge path")
        }
        let ends = closed ? Array(points.dropFirst()) + [points[0]] : Array(points.dropFirst())
        for (start, end) in zip(points, ends) {
            let delta = end - start
            guard delta.x * delta.x + delta.y * delta.y > Float.ulpOfOne * Float.ulpOfOne else {
                throw SceneArchiveError.invalid("Degenerate physics edge")
            }
        }
    }

    private static func path(_ value: PropertyValue?, graph: KeyedArchive, scale: Float = 1,
        maximumElements: Int = 1025) throws -> [Vector2] {
        let elements = try graph.array(value)
        guard elements.count >= 2, elements.count <= maximumElements else { throw SceneArchiveError.invalid("Invalid physics path") }
        var points: [Vector2] = []
        for (index, element) in elements.enumerated() {
            let fields = try graph.dictionary(element)
            guard ["NSDictionary", "NSMutableDictionary"].contains(try graph.className(fields)) else {
                throw SceneArchiveError.unsupported("Physics path element class")
            }
            let keys = try graph.array(fields["NS.keys"])
            let values = try graph.array(fields["NS.objects"])
            guard keys.count == values.count else { throw SceneArchiveError.invalid("Invalid physics path element") }
            var entry: [String: PropertyValue] = [:]
            for (key, value) in zip(keys, values) {
                guard let name = try graph.string(key), entry[name] == nil else {
                    throw SceneArchiveError.invalid("Invalid physics path key")
                }
                entry[name] = value
            }
            let type = try graph.number(entry["type"], default: -1)
            guard type == (index == 0 ? 0 : 1) else {
                throw SceneArchiveError.unsupported("Physics polygon curves or subpaths")
            }
            let vertices = try graph.array(entry["points"])
            guard vertices.count == 1, try !graph.isNull(vertices[0]) else {
                throw SceneArchiveError.invalid("Invalid physics path point")
            }
            points.append(try graph.vector(vertices[0], default: .zero) * scale)
        }
        return points
    }

    private static func polygon(_ value: PropertyValue?, graph: KeyedArchive, scale: Float = 1,
        maximumElements: Int = 1025) throws -> [Vector2] {
        var points = try path(value, graph: graph, scale: scale, maximumElements: maximumElements)
        if points.last == points.first { points.removeLast() }
        guard points.count >= 3, points.allSatisfy({ abs($0.x) <= 1_000_000 && abs($0.y) <= 1_000_000 }) else {
            throw SceneArchiveError.invalid("Invalid physics polygon")
        }
        // Require a strictly convex counterclockwise path; never silently replace it with a hull.
        for i in points.indices {
            let a = points[i], b = points[(i + 1) % points.count]
            for j in points.indices where j != i && j != (i + 1) % points.count {
                let c = points[j]
                guard (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) > 0.000001 else {
                    throw SceneArchiveError.invalid("Physics polygon must be convex and counterclockwise")
                }
            }
        }
        return points
    }
}

/// An archived joint between two bodies, which it names by their archive references. Anchors
/// are in scene coordinates.
struct ArchiveJoint: Sendable {

    enum Kind: Sendable {
        case pin(anchor: Vector2, limits: ClosedRange<Float>?, frictionTorque: Float)
        case fixed(anchor: Vector2)
        case spring(anchorA: Vector2, anchorB: Vector2, frequency: Float, damping: Float)
        case sliding(anchor: Vector2, axis: Vector2, limits: ClosedRange<Float>?)
        case limit(anchorA: Vector2, anchorB: Vector2, maxLength: Float)
    }

    let bodyA: Int
    let bodyB: Int
    let kind: Kind

    /// `nil` for a joint SpriteKit made itself, such as a pinned body's, which the body restores.
    init?(_ value: PropertyValue, graph: KeyedArchive) throws {
        let fields = try graph.dictionary(value)
        if try graph.boolean(fields["_implicit"], default: false) { return nil }
        bodyA = try graph.reference(fields["_bodyA"], field: "_bodyA")
        bodyB = try graph.reference(fields["_bodyB"], field: "_bodyB")
        guard bodyA != bodyB else { throw SceneArchiveError.invalid("Joint connects a body to itself") }
        func point(_ key: String) throws -> Vector2 {
            guard let value = fields[key], try !graph.isNull(value) else { throw SceneArchiveError.invalid("Missing joint \(key)") }
            let point = try graph.vector(value, default: .zero)
            guard point.x.isFinite, point.y.isFinite, abs(point.x) <= 1_000_000, abs(point.y) <= 1_000_000 else {
                throw SceneArchiveError.invalid("Invalid joint \(key)")
            }
            return point
        }
        func number(_ key: String, _ fallback: Float) throws -> Float {
            let value = try graph.number(fields[key], default: fallback)
            guard value.isFinite else { throw SceneArchiveError.invalid("Invalid joint \(key)") }
            return value
        }
        func limits(_ lower: String, _ upper: String) throws -> ClosedRange<Float>? {
            guard try graph.boolean(fields["enableLimits"], default: false) else { return nil }
            let low = try number(lower, 0), high = try number(upper, 0)
            return min(low, high) ... max(low, high)
        }
        switch try graph.className(fields) {
        case "PKPhysicsJointRevolute":
            let friction = try number("frictionTorque", 0)
            guard friction >= 0 else { throw SceneArchiveError.invalid("Invalid joint friction") }
            kind = .pin(anchor: try point("_anchor"), limits: try limits("lowerAngleLimit", "upperAngleLimit"),
                frictionTorque: friction)
        case "PKPhysicsJointWeld":
            kind = .fixed(anchor: try point("_anchor"))
        case "PKPhysicsJointDistance":
            let frequency = try number("frequency", 0), damping = try number("damping", 0)
            guard frequency >= 0, damping >= 0 else { throw SceneArchiveError.invalid("Invalid spring joint") }
            kind = .spring(anchorA: try point("_anchorA"), anchorB: try point("_anchorB"), frequency: frequency, damping: damping)
        case "PKPhysicsJointPrismatic":
            let axis = try point("_axis")
            guard axis != .zero else { throw SceneArchiveError.invalid("Sliding joint without an axis") }
            kind = .sliding(anchor: try point("_anchor"), axis: axis, limits: try limits("lowerDistanceLimit", "upperDistanceLimit"))
        case "PKPhysicsJointRope":
            let length = try number("maxLength", 0)
            guard length >= 0 else { throw SceneArchiveError.invalid("Invalid limit joint length") }
            kind = .limit(anchorA: try point("_anchorA"), anchorB: try point("_anchorB"), maxLength: length)
        case let name:
            throw SceneArchiveError.unsupported("Physics joint class \(name)")
        }
    }

    /// The joint between the bodies, which must already be where the archive placed them.
    func makeJoint(bodyA a: PhysicsBody, bodyB b: PhysicsBody) -> PhysicsJoint {
        switch kind {
        case let .pin(anchor, limits, frictionTorque):
            let joint = PinJoint(bodyA: a, bodyB: b, anchor: anchor)
            joint.frictionTorque = frictionTorque
            if let limits {
                joint.shouldEnableLimits = true
                joint.lowerAngleLimit = limits.lowerBound
                joint.upperAngleLimit = limits.upperBound
            }
            return joint
        case let .fixed(anchor):
            return FixedJoint(bodyA: a, bodyB: b, anchor: anchor)
        case let .spring(anchorA, anchorB, frequency, damping):
            let joint = SpringJoint(bodyA: a, bodyB: b, anchorA: anchorA, anchorB: anchorB)
            joint.frequency = frequency
            joint.damping = damping
            return joint
        case let .sliding(anchor, axis, limits):
            let joint = SlidingJoint(bodyA: a, bodyB: b, anchor: anchor, axis: axis)
            if let limits {
                joint.shouldEnableLimits = true
                joint.lowerDistanceLimit = limits.lowerBound
                joint.upperDistanceLimit = limits.upperBound
            }
            return joint
        case let .limit(anchorA, anchorB, maxLength):
            return DistanceJoint.rope(bodyA: a, bodyB: b, anchorA: anchorA, anchorB: anchorB, maxLength: maxLength)
        }
    }
}
