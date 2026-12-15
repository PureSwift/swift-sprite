//
//  PhysicsWorld.swift
//  SpritePhysics
//

import Physics2D
import SpriteCore

/// Simulates rigid bodies and joints using Box2D v3 with a fixed timestep.
///
/// Units are scene units (points) and seconds, with ``pointsPerMeter`` points per
/// meter. The default gravity of `(0, -980)` is 9.8 m/s².
@export(interface)
public final class PhysicsWorld {

    /// Length scale passed to Box2D (`b2SetLengthUnitsPerMeter`).
    ///
    /// - Note: This is process-wide Box2D state.
    public static let pointsPerMeter: Float = 100

    let worldID: b2WorldId

    // MARK: - Configuration

    public var gravity: Vector2 {
        get { Vector2(b2World_GetGravity(worldID)) }
        set { b2World_SetGravity(worldID, b2Vec2(newValue)) }
    }

    /// Multiplier applied to elapsed time in ``simulate(elapsed:)``.
    public var speed: Float = 1

    /// Duration of each step in seconds.
    public var fixedTimeStep: Double = 1.0 / 60.0

    /// Upper bound on steps per ``simulate(elapsed:)`` call, to avoid a spiral of death.
    public var maxStepsPerUpdate = 8

    /// Box2D solver substeps per step.
    public var subStepCount = 4

    /// Closing speed below which collisions do not bounce.
    public var restitutionThreshold: Float = 100 {
        didSet { b2World_SetRestitutionThreshold(worldID, restitutionThreshold) }
    }

    /// How bodies' collision masks decide what collides.
    public enum CollisionRule: Hashable, Sendable {
        /// Two bodies collide when each one's mask contains the other's category, and both are
        /// pushed. A body with an empty mask passes through everything but reports contacts; other
        /// bodies that don't collide report none.
        case mutual
        /// SpriteKit's rule, as measured from it: a body is pushed by the bodies whose categories are
        /// in its own mask. When only one body's mask contains the other's category, that body
        /// bounces off the other as off a wall, and the other moves on as if nothing had hit it.
        /// Contacts are reported by the contact test masks alone, whether or not the bodies collide.
        case oneSided
    }

    public var collisionRule: CollisionRule = .mutual {
        didSet {
            guard collisionRule != oldValue else { return }
            setCollisionCallbacks()
            for body in bodies { body.rebuildShapes() }
        }
    }

    // MARK: - Contact handlers

    /// Called when two bodies start touching (subject to contact test masks).
    public var onContactBegin: ((PhysicsContact) -> Void)?

    /// Called when two bodies stop touching.
    public var onContactEnd: ((PhysicsContact) -> Void)?

    // MARK: - State

    /// Bodies in the world. Assigning replaces the set of simulated bodies.
    public var bodies: [PhysicsBody] = [] {
        didSet { bodiesDidChange(oldValue) }
    }

    public private(set) var joints: [PhysicsJoint] = []

    /// Force fields acting on the world's dynamic bodies, applied before each step. A body in
    /// the region of an exclusive field is moved only by the first such field.
    public var fields: [PhysicsField] = []

    /// Seconds simulated, which animates noise and turbulence fields.
    public private(set) var elapsedTime: Double = 0

    private var accumulator: Double = 0

    /// Number of touching shape pairs per body pair, from contact and sensor events.
    private var touchCounts: [BodyPair: Int] = [:]

    /// The bodies of shapes destroyed since the last step, whose contacts end in the next.
    private var destroyedShapes: [(shape: b2ShapeId, body: PhysicsBody)] = []

    public init() {
        _ = configureBox2DUnits
        var definition = b2DefaultWorldDef()
        definition.gravity = b2Vec2(x: 0, y: -980)
        definition.restitutionThreshold = restitutionThreshold
        worldID = box2DWorldLock.withLock { b2CreateWorld(definition) }
    }

    deinit {
        // Destroying the world destroys all Box2D bodies; detach to keep Swift state.
        for body in bodies {
            body.detach()
            body.world = nil
        }
        box2DWorldLock.withLock { b2DestroyWorld(worldID) }
    }

    // MARK: - Bodies & joints

    public func add(_ body: PhysicsBody) {
        guard !bodies.contains(where: { $0 === body }) else { return }
        bodies.append(body)
    }

    public func remove(_ body: PhysicsBody) {
        bodies.removeAll { $0 === body }
    }

    /// Adds a joint; it takes effect once both of its bodies are in this world.
    public func add(_ joint: PhysicsJoint) {
        guard !joints.contains(where: { $0 === joint }) else { return }
        joints.append(joint)
        realizeJoints()
    }

    public func remove(_ joint: PhysicsJoint) {
        joints.removeAll { $0 === joint }
        joint.destroy()
    }

    public func removeAllJoints() {
        joints.forEach { $0.destroy() }
        joints.removeAll()
    }

    private func bodiesDidChange(_ oldValue: [PhysicsBody]) {
        let current = Set(bodies.map(ObjectIdentifier.init))
        let previous = Set(oldValue.map(ObjectIdentifier.init))
        for body in oldValue where !current.contains(ObjectIdentifier(body)) {
            // Box2D destroys a body's joints along with it.
            for joint in joints where joint.bodyA === body || joint.bodyB === body {
                joint.invalidate()
            }
            body.detach()
            body.world = nil
            let id = ObjectIdentifier(body)
            touchCounts = touchCounts.filter { $0.key.a != id && $0.key.b != id }
        }
        for body in bodies where !previous.contains(ObjectIdentifier(body)) {
            if let other = body.world, other !== self {
                other.remove(body)
            }
            body.world = self
            body.attach(to: worldID)
        }
        realizeJoints()
    }

    private func realizeJoints() {
        for joint in joints where joint.bodyA.world === self && joint.bodyB.world === self {
            joint.create(in: worldID)
        }
    }

    // MARK: - Collision rule

    private func setCollisionCallbacks() {
        guard collisionRule == .oneSided else {
            b2World_SetCustomFilterCallback(worldID, nil, nil)
            b2World_SetContactResponseCallback(worldID, nil, nil)
            return
        }
        b2World_SetCustomFilterCallback(worldID, { shapeA, shapeB, _ in
            guard let a = PhysicsBody.from(shape: shapeA), let b = PhysicsBody.from(shape: shapeB) else { return true }
            let collides = a.isPushed(by: b) || b.isPushed(by: a)
            // Sensors are for the bodies that pass through each other; the rest have contacts.
            return b2Shape_IsSensor(shapeA) || b2Shape_IsSensor(shapeB) ? !collides : collides
        }, nil)
        b2World_SetContactResponseCallback(worldID, { shape, other, _ in
            guard let body = PhysicsBody.from(shape: shape), let other = PhysicsBody.from(shape: other) else { return true }
            return body.isPushed(by: other)
        }, nil)
    }

    /// Remembers whose a shape was, for the events that end its contacts.
    func willDestroy(_ shape: b2ShapeId, of body: PhysicsBody) {
        destroyedShapes.append((shape, body))
    }

    /// The body of a shape in an event, which may have been destroyed since it touched.
    private func body(of shape: b2ShapeId) -> PhysicsBody? {
        if let body = PhysicsBody.from(shape: shape) { return body }
        return destroyedShapes.first { $0.shape.index1 == shape.index1 && $0.shape.generation == shape.generation }?.body
    }

    func bodiesTouching(_ body: PhysicsBody) -> [PhysicsBody] {
        bodies.filter { $0 !== body && touchCounts[BodyPair(body, $0)] != nil }
    }

    // MARK: - Simulation

    /// Advances by `elapsed` seconds (scaled by ``speed``) in fixed steps.
    public func simulate(elapsed: Double) {
        accumulator += elapsed * Double(speed)
        var steps = 0
        while accumulator >= fixedTimeStep, steps < maxStepsPerUpdate {
            step(fixedTimeStep)
            accumulator -= fixedTimeStep
            steps += 1
        }
        if steps == maxStepsPerUpdate {
            accumulator = min(accumulator, fixedTimeStep)
        }
    }

    /// Performs a single step of `dt` seconds.
    public func step(_ dt: Double) {
        guard dt > 0 else { return }
        applyFields(dt)
        b2World_Step(worldID, Float(dt), Int32(subStepCount))
        elapsedTime += dt
        dispatchEvents()
    }

    // MARK: - Fields

    private func applyFields(_ dt: Double) {
        let active = fields.compactMap { field in field.transform.inverse.map { (field, $0) } }
        guard !active.isEmpty else { return }
        for body in bodies where body.isDynamic && !body.isPinned {
            let position = body.worldCenter
            let reaching = active.filter { $0.0.reaches(body, at: position, inverse: $0.1) }
            let acting = reaching.first(where: { $0.0.isExclusive }).map { [$0] } ?? reaching
            var force = Vector2.zero
            for (field, inverse) in acting {
                switch field.effect(on: body, position: position, velocity: body.velocity, inverse: inverse,
                                    time: elapsedTime, deltaTime: dt) {
                case .none: break
                case let .force(value): force += value
                case let .velocity(value): body.velocity = value
                }
            }
            if force != .zero, force.x.isFinite, force.y.isFinite {
                body.applyForce(force)
            }
        }
    }

    /// The force in newtons that the fields would put on a still body at `point`, like
    /// SpriteKit's `sampleFields(at:)`.
    ///
    /// The body has a mass and a charge of 1 and is in every field category, so the force is
    /// also its acceleration in meters per second squared, at 150 points per meter. Fields are
    /// where the world last stepped them. Velocity fields add nothing and, even when
    /// exclusive, keep no other field out. Where `point` is in an exclusive field's region,
    /// only the first such field acts. Fields that depend on speed, like drag, add nothing
    /// to a still body.
    public func sampleFields(at point: Vector2) -> Vector2 {
        var reaching = [(PhysicsField, Matrix3x3)]()
        for field in fields {
            if case .velocity = field.kind { continue }
            guard field.categoryBitMask.intersects(.all), let inverse = field.transform.inverse,
                  field.region.contains(inverse.transform(point: point)) else { continue }
            reaching.append((field, inverse))
        }
        let acting = reaching.first(where: { $0.0.isExclusive }).map { [$0] } ?? reaching
        var force = Vector2.zero
        for (field, inverse) in acting {
            if case let .force(value) = field.effect(mass: 1, charge: 1, position: point, velocity: .zero,
                                                     inverse: inverse, time: elapsedTime, deltaTime: 0) {
                force += value
            }
        }
        return force / fieldPointsPerMeter
    }

    // MARK: - Contact events

    struct BodyPair: Hashable {
        let a: ObjectIdentifier
        let b: ObjectIdentifier

        init(_ x: PhysicsBody, _ y: PhysicsBody) {
            let (i, j) = (ObjectIdentifier(x), ObjectIdentifier(y))
            (a, b) = i < j ? (i, j) : (j, i)
        }
    }

    private enum TouchEvent {
        case begin(PhysicsContact)
        case end(PhysicsContact)
    }

    static func testsContact(_ a: PhysicsBody, _ b: PhysicsBody) -> Bool {
        a.contactTestBitMask.intersects(b.categoryBitMask) || b.contactTestBitMask.intersects(a.categoryBitMask)
    }

    /// Converts Box2D contact and sensor events into body-level begin/end notifications.
    private func dispatchEvents() {
        var events = [TouchEvent]()

        func touch(_ a: PhysicsBody, _ b: PhysicsBody, began: Bool, contact: () -> PhysicsContact) {
            let pair = BodyPair(a, b)
            let count = touchCounts[pair, default: 0]
            if began {
                touchCounts[pair] = count + 1
                if count == 0, Self.testsContact(a, b) { events.append(.begin(contact())) }
            } else if count > 0 {
                touchCounts[pair] = count > 1 ? count - 1 : nil
                if count == 1, Self.testsContact(a, b) { events.append(.end(contact())) }
            }
        }

        let contactEvents = b2World_GetContactEvents(worldID)
        for i in 0 ..< Int(contactEvents.beginCount) {
            let event = contactEvents.beginEvents![i]
            guard let a = PhysicsBody.from(shape: event.shapeIdA), let b = PhysicsBody.from(shape: event.shapeIdB) else { continue }
            touch(a, b, began: true) { Self.makeContact(a, b, contact: event.contactId) }
        }
        for i in 0 ..< Int(contactEvents.endCount) {
            let event = contactEvents.endEvents![i]
            guard let a = body(of: event.shapeIdA), let b = body(of: event.shapeIdB) else { continue }
            touch(a, b, began: false) { Self.makeContact(a, b) }
        }

        let sensorEvents = b2World_GetSensorEvents(worldID)
        for i in 0 ..< Int(sensorEvents.beginCount) {
            let event = sensorEvents.beginEvents![i]
            guard let a = PhysicsBody.from(shape: event.sensorShapeId), let b = PhysicsBody.from(shape: event.visitorShapeId) else { continue }
            touch(a, b, began: true) { Self.makeContact(a, b) }
        }
        for i in 0 ..< Int(sensorEvents.endCount) {
            let event = sensorEvents.endEvents![i]
            guard let a = body(of: event.sensorShapeId), let b = body(of: event.visitorShapeId) else { continue }
            touch(a, b, began: false) { Self.makeContact(a, b) }
        }

        destroyedShapes.removeAll()

        // Handlers run after Box2D's event buffers are consumed, so they may modify the world.
        for event in events {
            switch event {
            case let .begin(contact): onContactBegin?(contact)
            case let .end(contact): onContactEnd?(contact)
            }
        }
    }

    /// Builds a contact from Box2D manifold data, or an approximation for sensors and ended contacts.
    private static func makeContact(_ a: PhysicsBody, _ b: PhysicsBody, contact: b2ContactId? = nil) -> PhysicsContact {
        if let contact, b2Contact_IsValid(contact) {
            let data = b2Contact_GetData(contact)
            let manifold = data.manifold
            let points = withUnsafeBytes(of: manifold.points) { buffer in
                Array(buffer.bindMemory(to: b2ManifoldPoint.self).prefix(Int(manifold.pointCount)))
            }
            // Box2D may order the shapes differently than the event.
            let bodyA = PhysicsBody.from(shape: data.shapeIdA) ?? a
            let bodyB = PhysicsBody.from(shape: data.shapeIdB) ?? b
            let center = bodyA.worldCenter
            let point = points.isEmpty
                ? (bodyA.position + bodyB.position) * 0.5
                : points.reduce(Vector2.zero) { $0 + center + Vector2($1.anchorA) } / Float(points.count)
            return PhysicsContact(
                bodyA: bodyA,
                bodyB: bodyB,
                contactPoint: point,
                contactNormal: Vector2(manifold.normal),
                collisionImpulse: points.reduce(0) { $0 + $1.totalNormalImpulse }
            )
        }
        return PhysicsContact(
            bodyA: a,
            bodyB: b,
            contactPoint: b.position,
            contactNormal: normalize(b.position - a.position),
            collisionImpulse: 0
        )
    }

    // MARK: - Queries

    /// Closest body hit by the segment `start → end` whose category intersects `mask`.
    public func rayCast(from start: Vector2, to end: Vector2, mask: PhysicsCategory = .all) -> RayHit? {
        rayCastAll(from: start, to: end, mask: mask).first
    }

    /// All bodies hit by the segment `start → end`, nearest first (one hit per body).
    public func rayCastAll(from start: Vector2, to end: Vector2, mask: PhysicsCategory = .all) -> [RayHit] {
        final class Collector {
            var hits: [(shape: b2ShapeId, point: Vector2, normal: Vector2, fraction: Float)] = []
        }
        let collector = Collector()
        let filter = b2QueryFilter(categoryBits: .max, maskBits: mask.box2DBits)
        withExtendedLifetime(collector) {
            _ = b2World_CastRay(
                worldID,
                b2Vec2(start),
                b2Vec2(end - start),
                filter,
                { shape, point, normal, fraction, context in
                    let collector = Unmanaged<Collector>.fromOpaque(context!).takeUnretainedValue()
                    collector.hits.append((shape, Vector2(point), Vector2(normal), fraction))
                    // Keep searching the full ray.
                    return 1
                },
                Unmanaged.passUnretained(collector).toOpaque()
            )
        }
        var closest = [ObjectIdentifier: RayHit]()
        for hit in collector.hits {
            guard let body = PhysicsBody.from(shape: hit.shape) else { continue }
            let id = ObjectIdentifier(body)
            if hit.fraction < closest[id]?.fraction ?? .infinity {
                closest[id] = RayHit(body: body, point: hit.point, normal: hit.normal, fraction: hit.fraction)
            }
        }
        return closest.values.sorted { $0.fraction < $1.fraction }
    }

    /// First body containing a world point.
    public func body(at point: Vector2) -> PhysicsBody? {
        bodies.first { $0.contains(point) }
    }

    /// All bodies containing a world point.
    public func bodies(at point: Vector2) -> [PhysicsBody] {
        bodies.filter { $0.contains(point) }
    }

    /// Bodies with a part whose bounds intersect a world rectangle. As in SpriteKit, a rectangle
    /// inside an edge loop, or between a compound's shapes, doesn't find the body.
    public func bodies(in rect: Rect) -> [PhysicsBody] {
        bodies.filter { body in
            body.primitiveBounds.contains { lo, hi in
                lo.x <= rect.maxX && rect.minX <= hi.x && lo.y <= rect.maxY && rect.minY <= hi.y
            }
        }
    }
}
