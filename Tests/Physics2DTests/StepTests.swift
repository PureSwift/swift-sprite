//
//  StepTests.swift
//  Physics2DTests
//
//  The step (solver.c and physics_world.c's b2World_Step) against Box2D's:
//  each scene is built the same in Physics2D and in Box2D and stepped in
//  both, and after every step every body's transform, velocities and awake
//  state, every touching contact's manifold, the world's counters and the
//  step's body move, contact and sensor events are compared bit for bit.
//
//  The scenes have no joints. Worlds live in a global array in both
//  libraries, so each test makes and destroys the same worlds on both sides.
//

import Testing
import Physics2D

// MARK: Twin worlds

/// A world built the same in Physics2D and in Box2D: the same bodies,
/// shapes and joints, created in the same order, so ids match.
struct StepTwin {
    var world: b2WorldId
    var cWorld: b2WorldId
    var bodies: [(b2BodyId, b2BodyId)] = []
    /// Box2D splits a step into more tasks when it runs more than one worker;
    /// Physics2D always runs one. Turn this off to compare such worlds.
    var comparesTaskCount = true

    init(_ def: b2WorldDef = b2DefaultWorldDef()) {
        world = b2CreateWorld(def)
        cWorld = C.b2CreateWorld(def)
    }

    func destroy() {
        b2DestroyWorld(world)
        C.b2DestroyWorld(cWorld)
    }

    @discardableResult
    mutating func body(_ def: b2BodyDef) -> Int {
        bodies.append((b2CreateBody(world, def), C.b2CreateBody(cWorld, def)))
        return bodies.count - 1
    }

    @discardableResult
    mutating func body(_ type: b2BodyType, _ position: b2Vec2, _ angle: Float = 0.0) -> Int {
        var def = b2DefaultBodyDef()
        def.type = type
        def.position = position
        def.rotation = b2MakeRot(angle)
        return body(def)
    }

    func polygon(_ body: Int, _ polygon: b2Polygon, _ def: b2ShapeDef = b2DefaultShapeDef()) {
        _ = b2CreatePolygonShape(bodies[body].0, def, polygon)
        _ = C.b2CreatePolygonShape(bodies[body].1, def, polygon)
    }

    func circle(_ body: Int, _ circle: b2Circle, _ def: b2ShapeDef = b2DefaultShapeDef()) {
        _ = b2CreateCircleShape(bodies[body].0, def, circle)
        _ = C.b2CreateCircleShape(bodies[body].1, def, circle)
    }

    func capsule(_ body: Int, _ capsule: b2Capsule, _ def: b2ShapeDef = b2DefaultShapeDef()) {
        _ = b2CreateCapsuleShape(bodies[body].0, def, capsule)
        _ = C.b2CreateCapsuleShape(bodies[body].1, def, capsule)
    }

    func segment(_ body: Int, _ segment: b2Segment, _ def: b2ShapeDef = b2DefaultShapeDef()) {
        _ = b2CreateSegmentShape(bodies[body].0, def, segment)
        _ = C.b2CreateSegmentShape(bodies[body].1, def, segment)
    }

    func chain(_ body: Int, _ points: [b2Vec2], isLoop: Bool, ghost1: b2Vec2 = b2Vec2(), ghost2: b2Vec2 = b2Vec2()) {
        points.withUnsafeBufferPointer { buffer in
            var def = b2DefaultChainDef()
            def.points = buffer.baseAddress
            def.pointCount = Int32(buffer.count)
            def.isLoop = isLoop
            def.ghost1 = ghost1
            def.ghost2 = ghost2
            _ = b2CreateChain(bodies[body].0, def)
            _ = C.b2CreateChain(bodies[body].1, def)
        }
    }

    func revolute(_ def: b2RevoluteJointDef) {
        _ = b2CreateRevoluteJoint(world, def)
        _ = C.Step.b2CreateRevoluteJoint(cWorld, def)
    }

    func setLinearVelocity(_ body: Int, _ v: b2Vec2) {
        b2Body_SetLinearVelocity(bodies[body].0, v)
        C.Step.b2Body_SetLinearVelocity(bodies[body].1, v)
    }

    func setAngularVelocity(_ body: Int, _ w: Float) {
        b2Body_SetAngularVelocity(bodies[body].0, w)
        C.Step.b2Body_SetAngularVelocity(bodies[body].1, w)
    }

    func setAwake(_ body: Int, _ awake: Bool) {
        b2Body_SetAwake(bodies[body].0, awake)
        C.Step.b2Body_SetAwake(bodies[body].1, awake)
    }

    func applyImpulse(_ body: Int, _ impulse: b2Vec2) {
        b2Body_ApplyLinearImpulseToCenter(bodies[body].0, impulse, true)
        C.Step.b2Body_ApplyLinearImpulseToCenter(bodies[body].1, impulse, true)
    }

    func step(_ timeStep: Float, _ subStepCount: Int32) {
        b2World_Step(world, timeStep, subStepCount)
        C.Step.b2World_Step(cWorld, timeStep, subStepCount)
    }

    // MARK: Records

    /// What Physics2D's world holds after a step.
    func record() -> StepRecord {
        var r = StepRecord()
        for (bodyId, _) in bodies {
            r.body(b2Body_GetTransform(bodyId), b2Body_GetLinearVelocity(bodyId), b2Body_GetAngularVelocity(bodyId), b2Body_IsAwake(bodyId))
            let capacity = b2Body_GetContactCapacity(bodyId)
            var data = [b2ContactData](repeating: b2ContactData(), count: Int(capacity))
            let count = capacity == 0 ? 0 : data.withUnsafeMutableBufferPointer { b2Body_GetContactData(bodyId, $0.baseAddress!, capacity) }
            r.contacts(Array(data.prefix(Int(count))))
        }
        let bodyEvents = b2World_GetBodyEvents(world)
        r.moveEvents(Array(UnsafeBufferPointer(start: bodyEvents.moveEvents, count: Int(bodyEvents.moveCount))))
        let contactEvents = b2World_GetContactEvents(world)
        r.contactEvents(
            Array(UnsafeBufferPointer(start: contactEvents.beginEvents, count: Int(contactEvents.beginCount))),
            Array(UnsafeBufferPointer(start: contactEvents.endEvents, count: Int(contactEvents.endCount))),
            Array(UnsafeBufferPointer(start: contactEvents.hitEvents, count: Int(contactEvents.hitCount)))
        )
        let sensorEvents = b2World_GetSensorEvents(world)
        r.sensorEvents(
            Array(UnsafeBufferPointer(start: sensorEvents.beginEvents, count: Int(sensorEvents.beginCount))),
            Array(UnsafeBufferPointer(start: sensorEvents.endEvents, count: Int(sensorEvents.endCount)))
        )
        r.counters(b2World_GetCounters(world), taskCount: comparesTaskCount)
        r.add("awakeBodyCount", b2World_GetAwakeBodyCount(world))
        return r
    }

    /// What Box2D's world holds after a step.
    func cRecord() -> StepRecord {
        var r = StepRecord()
        for (_, bodyId) in bodies {
            r.body(
                C.Step.b2Body_GetTransform(bodyId), C.Step.b2Body_GetLinearVelocity(bodyId), C.Step.b2Body_GetAngularVelocity(bodyId),
                C.Step.b2Body_IsAwake(bodyId)
            )
            r.contacts(C.Step.b2Body_GetContactData(bodyId))
        }
        r.moveEvents(C.Step.b2World_GetBodyEvents(cWorld))
        let contactEvents = C.Step.b2World_GetContactEvents(cWorld)
        r.contactEvents(contactEvents.begin, contactEvents.end, contactEvents.hit)
        let sensorEvents = C.Step.b2World_GetSensorEvents(cWorld)
        r.sensorEvents(sensorEvents.begin, sensorEvents.end)
        r.counters(C.Step.b2World_GetCounters(cWorld), taskCount: comparesTaskCount)
        r.add("awakeBodyCount", C.Step.b2World_GetAwakeBodyCount(cWorld))
        return r
    }

    /// Compares the two worlds, reporting the first value that differs.
    /// Returns whether they are the same.
    @discardableResult
    func compare(_ scene: String, step: Int, sourceLocation: SourceLocation = #_sourceLocation) -> Bool {
        let ours = record()
        let theirs = cRecord()
        if ours.words == theirs.words && ours.tags.count == theirs.tags.count {
            return true
        }
        let n = min(ours.words.count, theirs.words.count)
        var i = 0
        while i < n && ours.words[i] == theirs.words[i] && ours.tags[i] == theirs.tags[i] {
            i += 1
        }
        let what = i < ours.tags.count ? ours.tags[i].description : "end of record"
        let whatC = i < theirs.tags.count ? theirs.tags[i].description : "end of record"
        let ourWord = i < ours.words.count ? String(ours.words[i], radix: 16) : "-"
        let theirWord = i < theirs.words.count ? String(theirs.words[i], radix: 16) : "-"
        Issue.record(
            "\(scene): step \(step) differs at \(what) (Box2D: \(whatC)): 0x\(ourWord) vs Box2D's 0x\(theirWord)",
            sourceLocation: sourceLocation
        )
        return false
    }

    /// Steps both worlds `count` times, comparing after each step and
    /// stopping at the first difference. `before` runs before each step.
    func run(
        _ scene: String, steps count: Int, timeStep: Float = 1.0 / 60.0, subSteps: Int32 = 4,
        sourceLocation: SourceLocation = #_sourceLocation, before: (Int) -> Void = { _ in }
    ) {
        for i in 0 ..< count {
            before(i)
            step(timeStep, subSteps)
            if compare(scene, step: i, sourceLocation: sourceLocation) == false {
                return
            }
        }
    }
}

/// A flat record of a world's state: 32-bit words, each tagged with what
/// it is, so a difference names the value.
struct StepRecord {
    struct Tag: Equatable, CustomStringConvertible {
        var name: StaticString
        var index: Int

        static func == (a: Tag, b: Tag) -> Bool {
            a.index == b.index && a.name.description == b.name.description
        }

        var description: String { "\(name)[\(index)]" }
    }

    var words: [UInt32] = []
    var tags: [Tag] = []
    private var bodyIndex = 0
    private var itemIndex = 0

    mutating func add(_ name: StaticString, _ value: UInt32) {
        words.append(value)
        tags.append(Tag(name: name, index: itemIndex))
    }

    mutating func add(_ name: StaticString, _ value: Int32) { add(name, UInt32(bitPattern: value)) }
    mutating func add(_ name: StaticString, _ value: UInt16) { add(name, UInt32(value)) }
    mutating func add(_ name: StaticString, _ value: Bool) { add(name, value ? UInt32(1) : UInt32(0)) }
    mutating func add(_ name: StaticString, _ value: Float) { add(name, value.bitPattern) }

    mutating func add(_ name: StaticString, _ value: b2Vec2) {
        add(name, value.x)
        add(name, value.y)
    }

    mutating func add(_ name: StaticString, _ value: b2Transform) {
        add(name, value.p)
        add(name, value.q.c)
        add(name, value.q.s)
    }

    mutating func add(_ name: StaticString, _ id: b2BodyId) {
        add(name, id.index1)
        add(name, id.world0)
        add(name, id.generation)
    }

    mutating func add(_ name: StaticString, _ id: b2ShapeId) {
        add(name, id.index1)
        add(name, id.world0)
        add(name, id.generation)
    }

    mutating func add(_ name: StaticString, _ id: b2ContactId) {
        add(name, id.index1)
        add(name, id.world0)
        add(name, id.generation)
    }

    mutating func body(_ transform: b2WorldTransform, _ v: b2Vec2, _ w: Float, _ awake: Bool) {
        itemIndex = bodyIndex
        add("body.transform", transform)
        add("body.linearVelocity", v)
        add("body.angularVelocity", w)
        add("body.isAwake", awake)
        bodyIndex += 1
    }

    mutating func contacts(_ data: [b2ContactData]) {
        itemIndex = bodyIndex - 1
        add("body.contactCount", Int32(data.count))
        for d in data {
            add("contact.id", d.contactId)
            add("contact.shapeIdA", d.shapeIdA)
            add("contact.shapeIdB", d.shapeIdB)
            let m = d.manifold
            add("manifold.normal", m.normal)
            add("manifold.rollingImpulse", m.rollingImpulse)
            add("manifold.pointCount", m.pointCount)
            for p in 0 ..< Int(m.pointCount) {
                let mp = m.points[p]
                add("point.anchorA", mp.anchorA)
                add("point.anchorB", mp.anchorB)
                add("point.separation", mp.separation)
                add("point.normalImpulse", mp.normalImpulse)
                add("point.tangentImpulse", mp.tangentImpulse)
                add("point.totalNormalImpulse", mp.totalNormalImpulse)
                add("point.normalVelocity", mp.normalVelocity)
                add("point.baseSeparation", mp.baseSeparation)
                add("point.id", mp.id)
                add("point.persisted", mp.persisted)
            }
        }
    }

    mutating func moveEvents(_ events: [b2BodyMoveEvent]) {
        itemIndex = 0
        add("moveEvents.count", Int32(events.count))
        for (i, e) in events.enumerated() {
            itemIndex = i
            add("moveEvent.bodyId", e.bodyId)
            add("moveEvent.transform", e.transform)
            add("moveEvent.fellAsleep", e.fellAsleep)
            add("moveEvent.userData", UInt32(truncatingIfNeeded: UInt(bitPattern: e.userData)))
        }
    }

    mutating func contactEvents(_ begin: [b2ContactBeginTouchEvent], _ end: [b2ContactEndTouchEvent], _ hit: [b2ContactHitEvent]) {
        itemIndex = 0
        add("contactBeginEvents.count", Int32(begin.count))
        for (i, e) in begin.enumerated() {
            itemIndex = i
            add("beginEvent.shapeIdA", e.shapeIdA)
            add("beginEvent.shapeIdB", e.shapeIdB)
            add("beginEvent.contactId", e.contactId)
        }
        itemIndex = 0
        add("contactEndEvents.count", Int32(end.count))
        for (i, e) in end.enumerated() {
            itemIndex = i
            add("endEvent.shapeIdA", e.shapeIdA)
            add("endEvent.shapeIdB", e.shapeIdB)
            add("endEvent.contactId", e.contactId)
        }
        itemIndex = 0
        add("contactHitEvents.count", Int32(hit.count))
        for (i, e) in hit.enumerated() {
            itemIndex = i
            add("hitEvent.shapeIdA", e.shapeIdA)
            add("hitEvent.shapeIdB", e.shapeIdB)
            add("hitEvent.contactId", e.contactId)
            add("hitEvent.point", e.point)
            add("hitEvent.normal", e.normal)
            add("hitEvent.approachSpeed", e.approachSpeed)
        }
    }

    mutating func sensorEvents(_ begin: [b2SensorBeginTouchEvent], _ end: [b2SensorEndTouchEvent]) {
        itemIndex = 0
        add("sensorBeginEvents.count", Int32(begin.count))
        for (i, e) in begin.enumerated() {
            itemIndex = i
            add("sensorBegin.sensorShapeId", e.sensorShapeId)
            add("sensorBegin.visitorShapeId", e.visitorShapeId)
        }
        itemIndex = 0
        add("sensorEndEvents.count", Int32(end.count))
        for (i, e) in end.enumerated() {
            itemIndex = i
            add("sensorEnd.sensorShapeId", e.sensorShapeId)
            add("sensorEnd.visitorShapeId", e.visitorShapeId)
        }
    }

    /// The counters that don't depend on allocation sizes: not the arena
    /// (stackUsed) or the heap (byteCount).
    mutating func counters(_ c: b2Counters, taskCount: Bool = true) {
        itemIndex = 0
        add("counters.bodyCount", c.bodyCount)
        add("counters.shapeCount", c.shapeCount)
        add("counters.contactCount", c.contactCount)
        add("counters.jointCount", c.jointCount)
        add("counters.islandCount", c.islandCount)
        add("counters.staticTreeHeight", c.staticTreeHeight)
        add("counters.treeHeight", c.treeHeight)
        if taskCount {
            add("counters.taskCount", c.taskCount)
        }
        add("counters.recycledContactCount", c.recycledContactCount)
        add("counters.awakeContactCount", c.awakeContactCount)
        for i in 0 ..< Int(c.colorCounts.count) {
            itemIndex = i
            add("counters.colorCounts", c.colorCounts[i])
        }
    }
}

// MARK: Scenes

/// A static ground: a box 40 wide whose top is at y = 0.
private func groundBox(_ twin: inout StepTwin, _ def: b2ShapeDef = b2DefaultShapeDef()) {
    let g = twin.body(b2_staticBody, b2Vec2(x: 0.0, y: -1.0))
    twin.polygon(g, b2MakeBox(20.0, 1.0), def)
}

/// A pyramid of boxes on a ground box, Box2D's benchmark scene.
private func pyramid(_ twin: inout StepTwin, baseCount: Int, halfSize: Float = 0.5) {
    groundBox(&twin)
    let box = b2MakeSquare(halfSize)
    for row in 0 ..< baseCount {
        let y = (2.0 * Float(row) + 1.0) * halfSize
        for column in row ..< baseCount {
            let x = (Float(column) + 0.5 * Float(row) - 0.5 * Float(baseCount)) * 2.0 * halfSize * 1.05
            let b = twin.body(b2_dynamicBody, b2Vec2(x: x, y: y))
            twin.polygon(b, box)
        }
    }
}

/// Box2D's bounce pile from test_determinism.c: a ground segment with
/// tangent speed and 300 boxes and circles with mixed restitution,
/// friction, rolling resistance and hit events.
func bouncePileScene(_ twin: inout StepTwin) {
    let groundId = twin.body(b2DefaultBodyDef())
    var groundShapeDef = b2DefaultShapeDef()
    groundShapeDef.material.tangentSpeed = 0.5
    twin.segment(groundId, b2Segment(point1: b2Vec2(x: -40.0, y: 0.0), point2: b2Vec2(x: 40.0, y: 0.0)), groundShapeDef)

    let box = b2MakeRoundedBox(0.4, 0.3, 0.05)
    let circle = b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.35)

    for i in 0 ..< 300 {
        let column = i % 30
        let row = i / 30

        var bodyDef = b2DefaultBodyDef()
        bodyDef.type = b2_dynamicBody
        bodyDef.position = b2Vec2(x: -15.0 + 1.0 * Float(column) + 0.1 * Float(row % 2), y: 1.0 + 0.9 * Float(row))
        bodyDef.rotation = b2MakeRot(0.3 * Float(i))
        let bodyId = twin.body(bodyDef)

        var shapeDef = b2DefaultShapeDef()
        shapeDef.material.restitution = (i % 3) == 0 ? 0.0 : 0.25 * Float(i % 5)
        shapeDef.material.friction = 0.2 + 0.1 * Float(i % 7)
        shapeDef.material.rollingResistance = (i % 4) == 0 ? 0.1 : 0.0
        shapeDef.enableHitEvents = (i % 2) == 0

        if i % 3 == 1 {
            twin.circle(bodyId, circle, shapeDef)
        } else {
            twin.polygon(bodyId, box, shapeDef)
        }
    }
}

extension WorldSuites {

    @Suite struct StepTests {

        @Test()
        func pyramidOfBoxes() {
            var twin = StepTwin()
            pyramid(&twin, baseCount: 10)
            twin.run("pyramid", steps: 240)
            twin.destroy()
        }

        @Test()
        func mixedShapesOnSegmentsAndChains() {
            var twin = StepTwin()

            // A segment ground, an open chain of hills with ghost points and a
            // closed chain bin.
            let groundId = twin.body(b2_staticBody, b2Vec2(x: 0.0, y: 0.0))
            twin.segment(groundId, b2Segment(point1: b2Vec2(x: -20.0, y: 0.0), point2: b2Vec2(x: 0.0, y: 0.0)))

            var hills: [b2Vec2] = []
            for i in 0 ... 20 {
                let x = Float(i)
                hills.append(b2Vec2(x: x, y: 0.4 * Float(i % 3) - 0.2 * Float(i % 2)))
            }
            twin.chain(groundId, hills, isLoop: false, ghost1: b2Vec2(x: -1.0, y: 0.0), ghost2: b2Vec2(x: 21.0, y: 0.0))

            let binId = twin.body(b2_staticBody, b2Vec2(x: -12.0, y: 0.5))
            twin.chain(
                binId,
                [b2Vec2(x: -4.0, y: 0.0), b2Vec2(x: 4.0, y: 0.0), b2Vec2(x: 4.0, y: 6.0), b2Vec2(x: 3.5, y: 6.0),
                 b2Vec2(x: 3.5, y: 0.5), b2Vec2(x: -3.5, y: 0.5), b2Vec2(x: -3.5, y: 6.0), b2Vec2(x: -4.0, y: 6.0)].reversed() as [b2Vec2],
                isLoop: true
            )

            var hullPoints = [b2Vec2(x: -0.4, y: -0.3), b2Vec2(x: 0.5, y: -0.2), b2Vec2(x: 0.3, y: 0.4), b2Vec2(x: -0.2, y: 0.5), b2Vec2(x: -0.5, y: 0.1)]
            let hull = hullPoints.withUnsafeMutableBufferPointer { b2ComputeHull($0.baseAddress!, Int32($0.count)) }
            let hullPolygon = b2MakePolygon(hull, 0.05)

            for i in 0 ..< 60 {
                let x = -18.0 + 0.6 * Float(i)
                let y = 3.0 + 0.7 * Float(i % 5)
                let b = twin.body(b2_dynamicBody, b2Vec2(x: x, y: y), 0.37 * Float(i))
                var def = b2DefaultShapeDef()
                def.material.friction = 0.3 + 0.1 * Float(i % 6)
                def.material.rollingResistance = i % 4 == 0 ? 0.05 : 0.0
                def.density = 1.0 + 0.5 * Float(i % 3)
                switch i % 4 {
                case 0:
                    twin.circle(b, b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.3 + 0.05 * Float(i % 3)), def)
                case 1:
                    twin.capsule(b, b2Capsule(center1: b2Vec2(x: -0.3, y: 0.0), center2: b2Vec2(x: 0.3, y: 0.0), radius: 0.2), def)
                case 2:
                    twin.polygon(b, b2MakeRoundedBox(0.3, 0.2, 0.05), def)
                default:
                    twin.polygon(b, hullPolygon, def)
                }
            }

            twin.run("mixed shapes", steps: 300)
            twin.destroy()
        }

        @Test()
        func bulletsAndFastBodies() {
            var twin = StepTwin()

            // A thin ground and a thin wall
            let groundId = twin.body(b2_staticBody, b2Vec2(x: 0.0, y: 0.0))
            twin.polygon(groundId, b2MakeOffsetBox(20.0, 0.05, b2Vec2(x: 0.0, y: 0.0), b2Rot_identity))
            twin.segment(groundId, b2Segment(point1: b2Vec2(x: 15.0, y: 0.0), point2: b2Vec2(x: 15.0, y: 10.0)))

            // A stack of boxes for the bullets to hit
            for i in 0 ..< 6 {
                let b = twin.body(b2_dynamicBody, b2Vec2(x: 5.0, y: 0.55 + 1.0 * Float(i)))
                twin.polygon(b, b2MakeBox(0.5, 0.5))
            }

            // Fast non-bullet bodies falling on the thin ground: continuous against static
            for i in 0 ..< 4 {
                let b = twin.body(b2_dynamicBody, b2Vec2(x: -10.0 + 2.0 * Float(i), y: 8.0))
                if i % 2 == 0 {
                    twin.polygon(b, b2MakeBox(0.1, 0.4))
                } else {
                    twin.circle(b, b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.1))
                }
                twin.setLinearVelocity(b, b2Vec2(x: 0.0, y: -150.0 - 20.0 * Float(i)))
            }

            // Bullets fired at the stack and at the wall: continuous against dynamic bodies
            for i in 0 ..< 4 {
                var def = b2DefaultBodyDef()
                def.type = b2_dynamicBody
                def.isBullet = true
                def.position = b2Vec2(x: -5.0, y: 0.5 + 1.3 * Float(i))
                def.linearVelocity = b2Vec2(x: 120.0 + 30.0 * Float(i), y: 0.0)
                let b = twin.body(def)
                twin.circle(b, b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.08 + 0.02 * Float(i)))
            }

            // A body spinning faster than the angular speed cap
            let spinner = twin.body(b2_dynamicBody, b2Vec2(x: -15.0, y: 2.0))
            twin.polygon(spinner, b2MakeBox(1.0, 0.1))
            twin.setAngularVelocity(spinner, 100.0)

            twin.run("bullets", steps: 120) { i in
                if i == 60 {
                    // Fire again
                    twin.setLinearVelocity(twin.bodies.count - 2, b2Vec2(x: 200.0, y: -10.0))
                }
            }
            twin.destroy()
        }

        @Test()
        func sensors() {
            var twin = StepTwin()
            groundBox(&twin)

            // A static sensor zone
            let zone = twin.body(b2_staticBody, b2Vec2(x: 0.0, y: 3.0))
            var sensorDef = b2DefaultShapeDef()
            sensorDef.isSensor = true
            sensorDef.enableSensorEvents = true
            twin.polygon(zone, b2MakeBox(4.0, 1.0), sensorDef)

            // A thin static sensor that only a bullet crosses in one step
            let gate = twin.body(b2_staticBody, b2Vec2(x: 10.0, y: 2.0))
            twin.polygon(gate, b2MakeBox(0.02, 2.0), sensorDef)

            // Visitors that fall through the zone
            var visitorDef = b2DefaultShapeDef()
            visitorDef.enableSensorEvents = true
            for i in 0 ..< 8 {
                let b = twin.body(b2_dynamicBody, b2Vec2(x: -3.5 + 1.0 * Float(i), y: 6.0 + 0.5 * Float(i)))
                if i % 2 == 0 {
                    twin.polygon(b, b2MakeSquare(0.25), visitorDef)
                } else {
                    twin.circle(b, b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.25), i == 3 ? b2DefaultShapeDef() : visitorDef)
                }
            }

            // A moving sensor on a dynamic body
            let carrier = twin.body(b2_dynamicBody, b2Vec2(x: -8.0, y: 0.6))
            twin.polygon(carrier, b2MakeBox(0.5, 0.5))
            twin.circle(carrier, b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 1.5), sensorDef)
            twin.setLinearVelocity(carrier, b2Vec2(x: 4.0, y: 0.0))

            // A bullet that crosses the gate
            var bulletDef = b2DefaultBodyDef()
            bulletDef.type = b2_dynamicBody
            bulletDef.isBullet = true
            bulletDef.gravityScale = 0.0
            bulletDef.position = b2Vec2(x: 5.0, y: 2.0)
            bulletDef.linearVelocity = b2Vec2(x: 150.0, y: 0.0)
            let bullet = twin.body(bulletDef)
            twin.circle(bullet, b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.05), visitorDef)

            twin.run("sensors", steps: 180)
            twin.destroy()
        }

        @Test()
        func sleepAndWake() {
            var twin = StepTwin()
            groundBox(&twin)

            // A row of boxes and a stack of two, whose top box slides off later,
            // which removes a contact and splits the island.
            var boxes: [Int] = []
            for i in 0 ..< 5 {
                let b = twin.body(b2_dynamicBody, b2Vec2(x: -8.0 + 2.0 * Float(i), y: 0.5))
                twin.polygon(b, b2MakeSquare(0.5))
                boxes.append(b)
            }
            let bottom = twin.body(b2_dynamicBody, b2Vec2(x: 5.0, y: 0.5))
            twin.polygon(bottom, b2MakeSquare(0.5))
            let top = twin.body(b2_dynamicBody, b2Vec2(x: 5.0, y: 1.5))
            twin.polygon(top, b2MakeSquare(0.5))
            let neighbor = twin.body(b2_dynamicBody, b2Vec2(x: 6.05, y: 0.5))
            twin.polygon(neighbor, b2MakeSquare(0.5))

            twin.run("sleep", steps: 360) { i in
                switch i {
                case 40:
                    // Knock the top box off the stack
                    twin.applyImpulse(top, b2Vec2(x: 6.0, y: 2.0))
                case 150:
                    // Wake a sleeping box by setting its velocity
                    twin.setLinearVelocity(boxes[2], b2Vec2(x: 0.0, y: 3.0))
                case 200:
                    twin.setAwake(boxes[0], true)
                case 220:
                    twin.setAwake(boxes[4], false)
                default:
                    break
                }
            }
            twin.destroy()
        }

        @Test()
        func restitution() {
            var def = b2DefaultWorldDef()
            def.restitutionThreshold = 0.5
            var twin = StepTwin(def)
            groundBox(&twin)

            for i in 0 ..< 10 {
                let b = twin.body(b2_dynamicBody, b2Vec2(x: -9.0 + 2.0 * Float(i), y: 4.0 + 0.3 * Float(i)))
                var shapeDef = b2DefaultShapeDef()
                shapeDef.material.restitution = 0.1 * Float(i + 1)
                shapeDef.enableHitEvents = true
                if i % 2 == 0 {
                    twin.circle(b, b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.5), shapeDef)
                } else {
                    twin.polygon(b, b2MakeRoundedBox(0.4, 0.4, 0.1), shapeDef)
                }
            }

            twin.run("restitution", steps: 300)
            twin.destroy()
        }

        @Test()
        func kinematicBody() {
            var twin = StepTwin()
            groundBox(&twin)

            // A kinematic platform carrying boxes
            let platform = twin.body(b2_kinematicBody, b2Vec2(x: -5.0, y: 2.0))
            twin.polygon(platform, b2MakeBox(3.0, 0.25))
            twin.setLinearVelocity(platform, b2Vec2(x: 1.0, y: 0.0))
            for i in 0 ..< 3 {
                let b = twin.body(b2_dynamicBody, b2Vec2(x: -6.0 + 1.0 * Float(i), y: 2.75))
                twin.polygon(b, b2MakeSquare(0.45))
            }

            // A spinning kinematic paddle hitting circles
            let paddle = twin.body(b2_kinematicBody, b2Vec2(x: 6.0, y: 3.0))
            twin.polygon(paddle, b2MakeBox(2.5, 0.1))
            twin.setAngularVelocity(paddle, 2.0)
            for i in 0 ..< 6 {
                let b = twin.body(b2_dynamicBody, b2Vec2(x: 4.0 + 0.8 * Float(i), y: 6.0 + 0.4 * Float(i)))
                twin.circle(b, b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.3))
            }

            twin.run("kinematic", steps: 240) { i in
                if i == 120 {
                    twin.setLinearVelocity(platform, b2Vec2(x: -1.0, y: 0.5))
                }
            }
            twin.destroy()
        }

        @Test(arguments: [Int32(1), 2, 3, 4, 6, 8])
        func subStepCounts(_ subSteps: Int32) {
            var twin = StepTwin()
            pyramid(&twin, baseCount: 6)
            twin.run("pyramid with \(subSteps) sub-steps", steps: 150, subSteps: subSteps)
            twin.destroy()
        }

        @Test()
        func timeSteps() {
            var twin = StepTwin()
            pyramid(&twin, baseCount: 4)

            // A zero step collides but doesn't solve, then large and small steps
            twin.run("zero time step", steps: 2, timeStep: 0.0)
            twin.run("time step 1/30", steps: 60, timeStep: 1.0 / 30.0, subSteps: 4)
            twin.run("time step 1/240", steps: 60, timeStep: 1.0 / 240.0, subSteps: 2)
            twin.destroy()
        }

        @Test()
        func bouncePileMatchesBox2D() {
            var twin = StepTwin()
            bouncePileScene(&twin)
            twin.run("bounce pile", steps: 300)
            twin.destroy()
        }

        @Test()
        func noSleepNoWarmStartNoContinuous() {
            var def = b2DefaultWorldDef()
            def.enableSleep = false
            def.enableContinuous = false
            var twin = StepTwin(def)
            pyramid(&twin, baseCount: 5)
            b2World_EnableWarmStarting(twin.world, false)
            C.b2World_EnableWarmStarting(twin.cWorld, false)
            twin.run("no sleep, no warm start, no continuous", steps: 120)
            twin.destroy()
        }

        /// The arena: the solver's allocations keep Box2D's sizes, so the
        /// world's peak arena use and capacity are Box2D's.
        @Test()
        func arenaMatchesBox2D() {
            var twin = StepTwin()
            pyramid(&twin, baseCount: 10)
            for _ in 0 ..< 60 {
                twin.step(1.0 / 60.0, 4)
            }
            let ours = b2World_GetMaxCapacity(twin.world)
            let theirs = C.Step.b2World_GetMaxCapacity(twin.cWorld)
            #expect(bytes(ours) == bytes(theirs))
            #expect(b2World_GetCounters(twin.world).stackUsed == C.Step.b2World_GetCounters(twin.cWorld).stackUsed)
            twin.destroy()
        }
    }
}
