//
//  ContactTests.swift
//  Physics2DTests
//
//  contact.c, broad_phase.c and sensor.c. Most of these are reached only by
//  a world step; these tests drive what's reachable now on hand-built worlds:
//  b2UpdateContact against Box2D's manifold functions, contact creation and
//  destruction, the broad phase's proxies, the radix sort and the sensor
//  sort. The tests that call other files' functions (body, shape and world)
//  are disabled until those are merged.
//

import Testing
@testable import Physics2D

// MARK: A hand-built world

/// A world built field by field, consistent enough for Box2D's validation:
/// id pools match their arrays, the three fixed solver sets exist, and each
/// body has a sim (and a state when awake) in its set.
struct HandWorld {

    let world: UnsafeMutablePointer<b2World>

    init() {
        world = .allocate(capacity: 1)
        world.initialize(to: b2World())
        let w = world
        w.pointee.stack = b2CreateStack(1 << 16)
        b2CreateBroadPhase(&w.pointee.broadPhase, b2Capacity())
        w.pointee.bodyIdPool = b2CreateIdPool()
        w.pointee.solverSetIdPool = b2CreateIdPool()
        w.pointee.jointIdPool = b2CreateIdPool()
        w.pointee.contactIdPool = b2CreateIdPool()
        w.pointee.islandIdPool = b2CreateIdPool()
        w.pointee.shapeIdPool = b2CreateIdPool()
        w.pointee.chainIdPool = b2CreateIdPool()
        for _ in 0 ..< 3 {
            var set = b2SolverSet()
            set.setIndex = b2AllocId(&w.pointee.solverSetIdPool)
            b2Array_Push(&w.pointee.solverSets, set)
        }
        w.pointee.workerCount = 1
        b2Array_Push(&w.pointee.taskContexts, b2TaskContext())
        b2Array_Push(&w.pointee.sensorTaskContexts, b2SensorTaskContext(eventBits: b2CreateBitSet(64)))
        w.pointee.enqueueTaskFcn = { task, context, _ in
            task?(context)
            return nil
        }
    }

    func destroy() {
        b2DestroyBroadPhase(&world.pointee.broadPhase)
        b2DestroyStack(&world.pointee.stack)
        world.deinitialize(count: 1)
        world.deallocate()
    }

    /// A body in the static (0) or awake (2) set.
    @discardableResult
    func addBody(_ type: b2BodyType, _ transform: b2Transform = b2Transform_identity) -> Int32 {
        let w = world
        let setIndex = type == b2_staticBody ? b2_staticSet : b2_awakeSet
        let set = b2Array_Get(w.pointee.solverSets, setIndex)
        let id = b2AllocId(&w.pointee.bodyIdPool)
        precondition(id == w.pointee.bodies.count)

        var body = b2Body()
        body.id = id
        body.type = type
        body.setIndex = setIndex
        body.localIndex = set.pointee.bodySims.count
        body.headContactKey = B2_NULL_INDEX
        body.headShapeId = B2_NULL_INDEX
        body.headChainId = B2_NULL_INDEX
        body.headJointKey = B2_NULL_INDEX
        body.islandId = B2_NULL_INDEX
        body.islandIndex = B2_NULL_INDEX
        body.bodyMoveIndex = B2_NULL_INDEX
        body.flags = type == b2_dynamicBody ? b2_dynamicFlag : 0
        b2Array_Push(&w.pointee.bodies, body)

        var sim = b2BodySim()
        sim.transform = transform
        sim.center = transform.p
        sim.center0 = transform.p
        sim.rotation0 = transform.q
        sim.bodyId = id
        sim.flags = body.flags
        b2Array_Push(&set.pointee.bodySims, sim)
        if setIndex == b2_awakeSet {
            var state = b2_identityBodyState
            state.flags = body.flags
            b2Array_Push(&set.pointee.bodyStates, state)
        }
        return id
    }

    /// A shape on a body, with a proxy of the body's type and `aabb`.
    @discardableResult
    func addShape(_ bodyId: Int32, _ type: b2ShapeType, _ aabb: b2AABB, sensor: Bool = false, configure: (inout b2Shape) -> Void = { _ in }) -> Int32 {
        let w = world
        let body = b2Array_Get(w.pointee.bodies, bodyId)
        let id = b2AllocId(&w.pointee.shapeIdPool)
        precondition(id == w.pointee.shapes.count)

        var shape = b2Shape()
        shape.id = id
        shape.bodyId = bodyId
        shape.type = type
        shape.sensorIndex = B2_NULL_INDEX
        shape.material = b2DefaultSurfaceMaterial()
        shape.filter = b2DefaultFilter()
        shape.aabb = aabb
        shape.enableSensorEvents = true
        switch type {
        case b2_circleShape: shape.circle = b2Circle(center: b2Vec2(), radius: 0.5)
        case b2_capsuleShape: shape.capsule = b2Capsule(center1: b2Vec2(x: -0.5, y: 0), center2: b2Vec2(x: 0.5, y: 0), radius: 0.25)
        case b2_segmentShape: shape.segment = b2Segment(point1: b2Vec2(x: -0.5, y: 0), point2: b2Vec2(x: 0.5, y: 0))
        case b2_chainSegmentShape:
            shape.chainSegment = b2ChainSegment(
                ghost1: b2Vec2(x: -1.5, y: 0), segment: b2Segment(point1: b2Vec2(x: -0.5, y: 0), point2: b2Vec2(x: 0.5, y: 0)),
                ghost2: b2Vec2(x: 1.5, y: 0), chainId: 0
            )
        default: shape.polygon = b2MakeBox(0.5, 0.5)
        }
        configure(&shape)

        // Link at the head of the body's shape list.
        shape.prevShapeId = B2_NULL_INDEX
        shape.nextShapeId = body.pointee.headShapeId
        if body.pointee.headShapeId != B2_NULL_INDEX {
            b2Array_Get(w.pointee.shapes, body.pointee.headShapeId).pointee.prevShapeId = id
        }
        body.pointee.headShapeId = id
        body.pointee.shapeCount += 1

        if sensor {
            shape.sensorIndex = w.pointee.sensors.count
            var s = b2Sensor()
            s.shapeId = id
            b2Array_Push(&w.pointee.sensors, s)
        }

        shape.proxyKey = b2BroadPhase_CreateProxy(&w.pointee.broadPhase, body.pointee.type, aabb, shape.filter.categoryBits, id, false)
        b2Array_Push(&w.pointee.shapes, shape)
        return id
    }

    func shape(_ id: Int32) -> UnsafeMutablePointer<b2Shape> {
        b2Array_Get(world.pointee.shapes, id)
    }

    func body(_ id: Int32) -> UnsafeMutablePointer<b2Body> {
        b2Array_Get(world.pointee.bodies, id)
    }

    /// The live contacts, as pair keys.
    func contactPairs() -> Set<UInt64> {
        var pairs = Set<UInt64>()
        for i in 0 ..< world.pointee.contacts.count {
            let contact = world.pointee.contacts[i]
            if contact.setIndex != B2_NULL_INDEX {
                pairs.insert(B2_SHAPE_PAIR_KEY(contact.shapeIdA, contact.shapeIdB))
            }
        }
        return pairs
    }

    /// Checks every body's contact list, each contact's sim and the pair set.
    func checkContacts(sourceLocation: SourceLocation = #_sourceLocation) {
        let w = world
        var liveCount = 0
        for i in 0 ..< w.pointee.contacts.count {
            let contact = w.pointee.contacts[i]
            guard contact.setIndex != B2_NULL_INDEX else { continue }
            liveCount += 1
            #expect(contact.contactId == i, sourceLocation: sourceLocation)
            let sim = b2GetContactSim(w, b2Array_Get(w.pointee.contacts, i))
            #expect(sim.pointee.contactId == i, sourceLocation: sourceLocation)
            #expect(sim.pointee.shapeIdA == contact.shapeIdA && sim.pointee.shapeIdB == contact.shapeIdB, sourceLocation: sourceLocation)
            #expect(b2ContainsKey(w.pointee.broadPhase.pairSet, B2_SHAPE_PAIR_KEY(contact.shapeIdA, contact.shapeIdB)), sourceLocation: sourceLocation)
            #expect(contact.edges[0].bodyId == shape(contact.shapeIdA).pointee.bodyId, sourceLocation: sourceLocation)
            #expect(contact.edges[1].bodyId == shape(contact.shapeIdB).pointee.bodyId, sourceLocation: sourceLocation)
        }
        #expect(Int(b2GetSetCount(w.pointee.broadPhase.pairSet)) == liveCount, sourceLocation: sourceLocation)

        var edgeCount = 0
        for b in 0 ..< w.pointee.bodies.count {
            let body = w.pointee.bodies[b]
            var key = body.headContactKey
            var prevKey = B2_NULL_INDEX
            var count: Int32 = 0
            while key != B2_NULL_INDEX {
                let contact = w.pointee.contacts[key >> 1]
                let edge = contact.edges[Int(key & 1)]
                #expect(edge.bodyId == b, sourceLocation: sourceLocation)
                #expect(edge.prevKey == prevKey, sourceLocation: sourceLocation)
                prevKey = key
                key = edge.nextKey
                count += 1
            }
            #expect(count == body.contactCount, sourceLocation: sourceLocation)
            edgeCount += Int(count)
        }
        #expect(edgeCount == 2 * liveCount, sourceLocation: sourceLocation)
    }
}

/// Box2D's registry of manifold functions: which shape pairs collide, and in
/// which order (primary) the contact keeps them.
/// Keyed by raw value: circle 0, capsule 1, segment 2, polygon 3, chain segment 4.
private let registryTable: [UInt32: [UInt32: Bool]] = [
    0: [0: true, 1: false, 2: false, 3: false, 4: false],
    1: [0: true, 1: true, 2: false, 3: false, 4: false],
    2: [0: true, 1: true, 3: true],
    3: [0: true, 1: true, 2: false, 3: true, 4: false],
    4: [0: true, 1: true, 3: true],
]

/// Whether a pair collides (non-nil) and whether it's primary.
private func registry(_ a: b2ShapeType, _ b: b2ShapeType) -> Bool? {
    registryTable[a.rawValue]![b.rawValue]
}

private let shapeTypes = [b2_circleShape, b2_capsuleShape, b2_segmentShape, b2_polygonShape, b2_chainSegmentShape]

private func box(_ center: b2Vec2, _ hx: Float, _ hy: Float) -> b2AABB {
    b2AABB(lowerBound: b2Vec2(x: center.x - hx, y: center.y - hy), upperBound: b2Vec2(x: center.x + hx, y: center.y + hy))
}

// MARK: Tests

@Suite struct ContactTests {

    // MARK: contact.c

    @Test func canCollideFollowsBox2DsRegistry() {
        for a in shapeTypes {
            for b in shapeTypes {
                #expect(b2CanCollide(a, b) == (registry(a, b) != nil), "\(a.rawValue) and \(b.rawValue)")
            }
        }
    }

    /// The manifold of a primary shape pair, through b2UpdateContact, against
    /// Box2D's b2Collide* for the same shapes and relative transform, and
    /// contact.c's marshalling to anchors done with Box2D's math.
    @Test func updateContactMatchesBox2DsManifolds() {
        var world = b2World()
        var random = Random(seed: 41)
        var touching = 0
        let primary = shapeTypes.flatMap { a in shapeTypes.compactMap { b in registry(a, b) == true ? (a, b) : nil } }
        #expect(primary.count == 12)

        withUnsafeMutablePointer(to: &world) { world in
            for index in 0 ..< 24_000 {
                let (typeA, typeB) = primary[index % primary.count]
                guard var shapeA = random.shape(typeA), var shapeB = random.shape(typeB) else { continue }
                shapeA.id = 3
                shapeB.id = 7
                shapeA.material.friction = random.float(0 ... 1)
                shapeB.material.friction = random.float(0 ... 1)
                shapeA.material.restitution = random.float(0 ... 1)
                shapeB.material.restitution = random.float(0 ... 1)

                let transformA = random.transform(-500 ... 500)
                let near = random.near()
                let transformB = b2Transform(p: b2Add(transformA.p, near.p), q: near.q)
                let offsetA = random.vec2(-0.5 ... 0.5)
                let offsetB = random.vec2(-0.5 ... 0.5)

                var sim = b2ContactSim()
                sim.cache = b2_emptySimplexCache
                let ours = b2UpdateContact(world, &sim, &shapeA, transformA, offsetA, &shapeB, transformB, offsetB)

                let xf = C.b2InvMulWorldTransforms(transformA, transformB)
                var cache = b2_emptySimplexCache
                let local = C.manifold(shapeA, shapeB, xf, &cache)
                let expected = C.contactManifold(local, transformA, offsetA, transformB, offsetB)

                let label = "case \(index): types \(typeA.rawValue), \(typeB.rawValue)"
                #expect(ours == (local.pointCount > 0), "\(label)")
                #expect(same(sim.manifold.normal, expected.normal), "\(label)")
                #expect(sim.manifold.pointCount == local.pointCount, "\(label)")
                #expect(same(sim.cache, cache), "\(label)")
                for (i, point) in expected.points.enumerated() {
                    let mp = sim.manifold.points[i]
                    #expect(same(mp.anchorA, point.anchorA) && same(mp.anchorB, point.anchorB), "\(label) point \(i)")
                    #expect(same(mp.separation, point.separation) && mp.id == point.id, "\(label) point \(i)")
                    #expect(mp.normalImpulse == 0 && mp.tangentImpulse == 0 && mp.persisted == false, "\(label) point \(i)")
                }
                #expect(same(sim.friction, (shapeA.material.friction * shapeB.material.friction).squareRoot()))
                #expect(sim.restitution == max(shapeA.material.restitution, shapeB.material.restitution))
                #expect(((sim.simFlags & b2_simTouchingFlag) != 0) == ours)
                touching += ours ? 1 : 0
            }
        }
        #expect(touching > 4_000)
    }

    /// Points that keep their id keep their impulses; new points start at zero.
    @Test func updateContactWarmStartsPersistedPoints() {
        var world = b2World()
        var random = Random(seed: 42)
        var persisted = 0, fresh = 0
        withUnsafeMutablePointer(to: &world) { world in
            for _ in 0 ..< 4_000 {
                guard let polygonA = random.polygon(), let polygonB = random.polygon() else { continue }
                var a = b2Shape(), b = b2Shape()
                a.type = b2_polygonShape
                a.polygon = polygonA
                b.type = b2_polygonShape
                b.polygon = polygonB
                a.enableHitEvents = true
                let transformA = random.transform(-10 ... 10)
                let near = random.near()
                var transformB = b2Transform(p: b2Add(transformA.p, near.p), q: near.q)

                var sim = b2ContactSim()
                _ = b2UpdateContact(world, &sim, &a, transformA, b2Vec2(), &b, transformB, b2Vec2())
                for i in 0 ..< Int(sim.manifold.pointCount) {
                    sim.manifold.points[i].normalImpulse = random.float(0 ... 10)
                    sim.manifold.points[i].tangentImpulse = random.float(-10 ... 10)
                }
                sim.manifold.rollingImpulse = 1.5
                let old = sim.manifold

                transformB.p = b2Add(transformB.p, random.vec2(-0.05 ... 0.05))
                let touching = b2UpdateContact(world, &sim, &a, transformA, b2Vec2(), &b, transformB, b2Vec2())
                #expect(((sim.simFlags & b2_simEnableHitEvent) != 0) == touching)
                guard touching else { continue }
                #expect(sim.manifold.rollingImpulse == 1.5)
                for i in 0 ..< Int(sim.manifold.pointCount) {
                    let mp = sim.manifold.points[i]
                    let match = (0 ..< Int(old.pointCount)).first { old.points[$0].id == mp.id }
                    if let j = match {
                        #expect(mp.persisted && mp.normalImpulse == old.points[j].normalImpulse && mp.tangentImpulse == old.points[j].tangentImpulse)
                        persisted += 1
                    } else {
                        #expect(!mp.persisted && mp.normalImpulse == 0 && mp.tangentImpulse == 0)
                        fresh += 1
                    }
                    #expect(mp.totalNormalImpulse == 0 && mp.normalVelocity == 0)
                }
            }
        }
        #expect(persisted > 1_000 && fresh > 100)
    }

    /// The mixing callbacks, rolling resistance and tangent speed.
    @Test func updateContactMixesMaterials() {
        var world = b2World()
        world.frictionCallback = { a, _, b, _ in a + b }
        world.restitutionCallback = { a, _, b, _ in a * b }
        var a = b2Shape(), b = b2Shape()
        a.type = b2_circleShape
        a.circle = b2Circle(center: b2Vec2(), radius: 0.5)
        b.type = b2_polygonShape
        b.polygon = b2MakeBox(1, 1)
        a.material.friction = 0.25
        b.material.friction = 0.5
        a.material.restitution = 0.5
        b.material.restitution = 0.5
        a.material.rollingResistance = 0.2
        a.material.tangentSpeed = 1
        b.material.tangentSpeed = 2
        var sim = b2ContactSim()
        // Polygon first: polygon and circle is the primary order.
        let touching = withUnsafeMutablePointer(to: &world) { world in
            b2UpdateContact(
                world, &sim, &b, b2Transform_identity, b2Vec2(), &a, b2Transform(p: b2Vec2(x: 0, y: 1.4), q: b2Rot(c: 1, s: 0)), b2Vec2()
            )
        }
        #expect(touching)
        #expect(sim.friction == 0.75)
        #expect(sim.restitution == 0.25)
        #expect(sim.rollingResistance.bitPattern == (Float(0.2) * Float(0.5)).bitPattern, "\(sim.rollingResistance.bitPattern)")
        #expect(sim.tangentSpeed == 3)
    }

    /// Contacts are created in the registry's order, live in the awake set and
    /// on both bodies' lists, and are destroyed without a trace, in any order.
    @Test func createAndDestroyContactsKeepTheirLists() {
        let hand = HandWorld()
        defer { hand.destroy() }
        var random = Random(seed: 43)

        var shapes: [Int32] = []
        for i in 0 ..< 24 {
            let type: b2BodyType = i % 5 == 0 ? b2_staticBody : b2_dynamicBody
            let body = hand.addBody(type)
            for _ in 0 ..< random.int(1 ... 2) {
                let shapeType = shapeTypes[random.int(0 ... 4)]
                shapes.append(hand.addShape(body, shapeType, box(random.vec2(-5 ... 5), 1, 1)) { shape in
                    shape.enableContactEvents = random.int(0 ... 1) == 0
                    shape.enablePreSolveEvents = random.int(0 ... 3) == 0
                })
            }
        }

        let w = hand.world
        var expected = Set<UInt64>()
        for (n, i) in shapes.enumerated() {
            for j in shapes[(n + 1)...] {
                let a = hand.shape(i), b = hand.shape(j)
                let bodyA = hand.body(a.pointee.bodyId), bodyB = hand.body(b.pointee.bodyId)
                guard a.pointee.bodyId != b.pointee.bodyId, bodyA.pointee.type == b2_dynamicBody || bodyB.pointee.type == b2_dynamicBody else { continue }
                let before = Int(b2GetIdCount(w.pointee.contactIdPool))
                b2CreateContact(w, a, b)
                let created = Int(b2GetIdCount(w.pointee.contactIdPool)) - before
                let collides = b2CanCollide(a.pointee.type, b.pointee.type)
                #expect(created == (collides ? 1 : 0))
                guard collides else { continue }
                expected.insert(B2_SHAPE_PAIR_KEY(i, j))

                // The newest contact keeps the shapes in primary order.
                let contact = w.pointee.contacts[b2GetIdCount(w.pointee.contactIdPool) - 1]
                let first = hand.shape(contact.shapeIdA).pointee.type, second = hand.shape(contact.shapeIdB).pointee.type
                #expect(registry(first, second) == true)
                #expect(contact.setIndex == b2_awakeSet && contact.colorIndex == B2_NULL_INDEX && contact.islandId == B2_NULL_INDEX)
                let sim = b2GetContactSim(w, b2Array_Get(w.pointee.contacts, contact.contactId))
                let sa = hand.shape(contact.shapeIdA).pointee, sb = hand.shape(contact.shapeIdB).pointee
                #expect(((contact.flags & b2_contactEnableContactEvents) != 0) == (sa.enableContactEvents || sb.enableContactEvents))
                #expect(((sim.pointee.simFlags & b2_simEnablePreSolveEvents) != 0) == (sa.enablePreSolveEvents || sb.enablePreSolveEvents))
                #expect(sim.pointee.encodedBodySimA == b2EncodeBodySimIndex(hand.body(sa.bodyId)))
                #expect(sim.pointee.encodedBodySimB == b2EncodeBodySimIndex(hand.body(sb.bodyId)))
                #expect(sim.pointee.friction == b2MixFriction(sa.material.friction, sb.material.friction))
                #expect(sim.pointee.manifold.pointCount == 0)
            }
        }
        #expect(hand.contactPairs() == expected)
        #expect(expected.count > 100)
        hand.checkContacts()

        // Destroy half in a random order, then make them again: ids are reused
        // with a new generation.
        var live = (0 ..< w.pointee.contacts.count).map { $0 }
        var generations: [Int32: UInt32] = [:]
        for _ in 0 ..< live.count / 2 {
            let id = live.remove(at: random.int(0 ... live.count - 1))
            let contact = b2Array_Get(w.pointee.contacts, id)
            let key = B2_SHAPE_PAIR_KEY(contact.pointee.shapeIdA, contact.pointee.shapeIdB)
            generations[id] = contact.pointee.generation
            b2DestroyContact(w, contact)
            expected.remove(key)
            #expect(contact.pointee.setIndex == B2_NULL_INDEX && contact.pointee.contactId == B2_NULL_INDEX)
            #expect(!b2ContainsKey(w.pointee.broadPhase.pairSet, key))
        }
        #expect(hand.contactPairs() == expected)
        hand.checkContacts()

        let freeIds = Set(generations.keys)
        let reused = freeIds.count
        var made = 0
        for (n, i) in shapes.enumerated() where made < reused {
            for j in shapes[(n + 1)...] where made < reused {
                let a = hand.shape(i), b = hand.shape(j)
                let key = B2_SHAPE_PAIR_KEY(i, j)
                guard !expected.contains(key), a.pointee.bodyId != b.pointee.bodyId, b2CanCollide(a.pointee.type, b.pointee.type),
                      hand.body(a.pointee.bodyId).pointee.type == b2_dynamicBody || hand.body(b.pointee.bodyId).pointee.type == b2_dynamicBody
                else { continue }
                b2CreateContact(w, a, b)
                expected.insert(key)
                made += 1
            }
        }
        #expect(w.pointee.contacts.count == Int32(live.count + reused))
        for id in freeIds {
            #expect(w.pointee.contacts[id].generation == generations[id]! + 1)
        }
        #expect(hand.contactPairs() == expected)
        hand.checkContacts()

        // And destroy everything.
        for id in 0 ..< w.pointee.contacts.count where w.pointee.contacts[id].setIndex != B2_NULL_INDEX {
            b2DestroyContact(w, b2Array_Get(w.pointee.contacts, id))
        }
        #expect(b2GetSetCount(w.pointee.broadPhase.pairSet) == 0)
        #expect(b2Array_Get(w.pointee.solverSets, b2_awakeSet).pointee.contactSims.count == 0)
        for b in 0 ..< w.pointee.bodies.count {
            #expect(w.pointee.bodies[b].headContactKey == B2_NULL_INDEX && w.pointee.bodies[b].contactCount == 0)
        }
    }

    /// A contact in a graph color is found there.
    @Test func getContactSimFindsGraphColors() {
        let hand = HandWorld()
        defer { hand.destroy() }
        let w = hand.world
        let color = b2Address(of: &w.pointee.constraintGraph.colors).base + 5
        var sim = b2ContactSim()
        sim.contactId = 0
        b2Array_Push(&color.pointee.contactSims, b2ContactSim())
        b2Array_Push(&color.pointee.contactSims, sim)
        var contact = b2Contact()
        contact.setIndex = b2_awakeSet
        contact.colorIndex = 5
        contact.localIndex = 1
        #expect(b2GetContactSim(w, &contact) == color.pointee.contactSims.data! + 1)
        b2Array_Destroy(&color.pointee.contactSims)
    }

    // MARK: broad_phase.c

    /// Proxies created, moved and destroyed in the three trees: keys decode,
    /// moved marks follow the body type, and each tree's queries find
    /// exactly the live proxies that overlap.
    @Test func broadPhaseProxiesFollowBruteForce() {
        var bp = b2BroadPhase()
        b2CreateBroadPhase(&bp, b2Capacity(staticShapeCount: 4, dynamicShapeCount: 4, contactCount: 10))
        defer { b2DestroyBroadPhase(&bp) }
        #expect(b2GetSetCapacity(bp.pairSet) == 32)

        var random = Random(seed: 44)
        var live: [Int32: (aabb: b2AABB, shape: Int32)] = [:]
        let types = [b2_staticBody, b2_kinematicBody, b2_dynamicBody]

        func leaf(_ key: Int32) -> b2TreeNode {
            let tree = bp.trees[Int(B2_PROXY_TYPE(key).rawValue)]
            return tree.nodes[tree.proxies[B2_PROXY_ID(key)].node]
        }

        for round in 0 ..< 6 {
            for shape in Int32(round * 200) ..< Int32(round * 200 + 200) {
                let type = types[random.int(0 ... 2)]
                let force = random.int(0 ... 3) == 0
                let aabb = random.box(center: -50 ... 50)
                let key = b2BroadPhase_CreateProxy(&bp, type, aabb, 1, shape, force)
                #expect(B2_PROXY_TYPE(key) == type)
                let node = leaf(key)
                #expect(b2IsLeaf(node) && node.shapeIndex == shape)
                #expect(b2IsNodeMoved(node) == (type != b2_staticBody || force))
                #expect(b2DynamicTree_GetUserData(bp.trees[Int(type.rawValue)], B2_PROXY_ID(key)) == UInt64(shape))
                live[key] = (aabb, shape)
            }

            for i in 0 ..< 3 {
                b2DynamicTree_ClearMoved(&bp.trees[i])
            }
            b2ValidateNoEnlarged(bp)

            for key in live.keys.shuffled(using: &random).prefix(150) {
                let aabb = random.box(center: -50 ... 50)
                b2BroadPhase_MoveProxy(&bp, key, aabb)
                #expect(b2IsNodeMoved(leaf(key)))
                #expect(same(b2DynamicTree_GetProxyBounds(bp.trees[Int(B2_PROXY_TYPE(key).rawValue)], B2_PROXY_ID(key)), aabb))
                live[key]!.aabb = aabb
            }

            for key in live.keys.shuffled(using: &random).prefix(100) {
                b2BroadPhase_DestroyProxy(&bp, key)
                live[key] = nil
            }

            b2ValidateBroadphase(bp)
            for type in types {
                #expect(bp.trees[Int(type.rawValue)].proxyCount == Int32(live.keys.filter { B2_PROXY_TYPE($0) == type }.count))
            }

            for _ in 0 ..< 100 {
                let query = random.box(center: -50 ... 50)
                var found = Set<Int32>()
                for type in types {
                    _ = b2DynamicTree_OverlapAABB(bp.trees[Int(type.rawValue)], query, UInt64.max) { proxyId, userData in
                        let key = B2_PROXY_KEY(proxyId, type)
                        #expect(live[key]?.shape == Int32(truncatingIfNeeded: userData))
                        found.insert(key)
                        return true
                    }
                }
                let brute = Set(live.filter { b2AABB_Overlaps($0.value.aabb, query) }.keys)
                #expect(found == brute)
            }
        }
    }

    @Test func radixSortKeysSorts() {
        var random = Random(seed: 45)
        for count in [2, 3, 17, 256, 1000, 5000] {
            for kind in 0 ..< 3 {
                var keys: [UInt64] = (0 ..< count).map { _ in
                    switch kind {
                    case 0: return random.next()
                    case 1: return B2_SHAPE_PAIR_KEY(Int32(random.int(0 ... 300)), Int32(random.int(0 ... 300)))
                    default: return UInt64(random.int(0 ... 3)) << 40 | 7
                    }
                }
                let sorted = keys.sorted()
                var temp = [UInt64](repeating: 0, count: count)
                keys.withUnsafeMutableBufferPointer { k in
                    temp.withUnsafeMutableBufferPointer { t in b2RadixSortKeys(k.baseAddress!, t.baseAddress!, Int32(count)) }
                }
                #expect(keys == sorted, "count \(count), kind \(kind)")
            }
        }
    }

    /// The whole of b2UpdateBroadPhasePairs: after the first update the
    /// contacts are exactly the overlapping pairs that may collide; after
    /// moving and destroying, the new contacts are exactly the overlapping
    /// pairs with a moved proxy.
    @Test() func updateBroadPhasePairsFindsEveryOverlap() {
        let hand = HandWorld()
        defer { hand.destroy() }
        let w = hand.world
        var random = Random(seed: 46)

        var shapes: [Int32] = []
        var aabbs: [Int32: b2AABB] = [:]
        for i in 0 ..< 150 {
            let type: b2BodyType = i % 4 == 0 ? b2_staticBody : (i % 9 == 0 ? b2_kinematicBody : b2_dynamicBody)
            let body = hand.addBody(type)
            for _ in 0 ..< random.int(1 ... 2) {
                let aabb = random.box(center: -40 ... 40)
                let id = hand.addShape(body, b2_polygonShape, aabb) { shape in
                    if random.int(0 ... 9) == 0 {
                        shape.filter.groupIndex = -1
                    }
                }
                shapes.append(id)
                aabbs[id] = aabb
            }
        }

        // The pairs that may collide, and overlap.
        func eligible(_ i: Int32, _ j: Int32) -> Bool {
            let a = hand.shape(i).pointee, b = hand.shape(j).pointee
            guard a.bodyId != b.bodyId, b2ShouldShapesCollide(a.filter, b.filter) else { return false }
            guard hand.body(a.bodyId).pointee.type == b2_dynamicBody || hand.body(b.bodyId).pointee.type == b2_dynamicBody else { return false }
            return b2AABB_Overlaps(aabbs[i]!, aabbs[j]!)
        }

        func overlapping(_ moved: Set<Int32>?) -> Set<UInt64> {
            var pairs = Set<UInt64>()
            for (n, i) in shapes.enumerated() {
                for j in shapes[(n + 1)...] where eligible(i, j) {
                    if let moved, !moved.contains(i) && !moved.contains(j) { continue }
                    pairs.insert(B2_SHAPE_PAIR_KEY(i, j))
                }
            }
            return pairs
        }

        b2UpdateBroadPhasePairs(w)
        var expected = overlapping(nil)
        #expect(expected.count > 50)
        #expect(hand.contactPairs() == expected)
        hand.checkContacts()

        // Pairs are created in sorted key order.
        var lastKey: UInt64 = 0
        for i in 0 ..< w.pointee.contacts.count {
            let contact = w.pointee.contacts[i]
            let key = B2_SHAPE_PAIR_KEY(contact.shapeIdA, contact.shapeIdB)
            #expect(key > lastKey)
            lastKey = key
        }

        // Nothing moved: nothing to do.
        b2UpdateBroadPhasePairs(w)
        #expect(hand.contactPairs() == expected)

        // Move some non-static shapes, destroy some with their contacts.
        var moved = Set<Int32>()
        for id in shapes.shuffled(using: &random).prefix(60) {
            let shape = hand.shape(id)
            guard B2_PROXY_TYPE(shape.pointee.proxyKey) != b2_staticBody else { continue }
            let aabb = random.box(center: -40 ... 40)
            b2BroadPhase_MoveProxy(&w.pointee.broadPhase, shape.pointee.proxyKey, aabb)
            aabbs[id] = aabb
            moved.insert(id)
        }
        for id in shapes.shuffled(using: &random).prefix(10) where !moved.contains(id) {
            let shape = hand.shape(id)
            b2BroadPhase_DestroyProxy(&w.pointee.broadPhase, shape.pointee.proxyKey)
            for c in 0 ..< w.pointee.contacts.count {
                let contact = b2Array_Get(w.pointee.contacts, c)
                if contact.pointee.setIndex != B2_NULL_INDEX && (contact.pointee.shapeIdA == id || contact.pointee.shapeIdB == id) {
                    expected.remove(B2_SHAPE_PAIR_KEY(contact.pointee.shapeIdA, contact.pointee.shapeIdB))
                    b2DestroyContact(w, contact)
                }
            }
            shapes.removeAll { $0 == id }
        }

        b2UpdateBroadPhasePairs(w)
        expected.formUnion(overlapping(moved))
        #expect(hand.contactPairs() == expected)
        hand.checkContacts()
        b2ValidateNoEnlarged(w.pointee.broadPhase)
    }

    // MARK: sensor.c

    /// C's qsort by b2CompareVisitors, then its duplicate removal: the result is
    /// the ascending unique shape ids, whatever the input order.
    @Test func sensorVisitorsSortByShapeId() {
        var random = Random(seed: 47)
        for count in [0, 1, 2, 3, 5, 16, 17, 100, 1000] {
            for _ in 0 ..< 20 {
                var visitors: [b2Visitor] = (0 ..< count).map { _ in
                    let id = Int32(random.int(0 ... max(1, count / 2)))
                    return b2Visitor(shapeId: id, generation: UInt16(truncatingIfNeeded: id &* 7))
                }
                let ids = visitors.map(\.shapeId)
                visitors.withUnsafeMutableBufferPointer { b2SortVisitors($0.baseAddress, Int32(count)) }
                #expect(visitors.map(\.shapeId) == ids.sorted())
                #expect(visitors.allSatisfy { $0.generation == UInt16(truncatingIfNeeded: $0.shapeId &* 7) })
            }
        }
    }

    /// Destroying a sensor ends every overlap it holds, and the last sensor
    /// moves into its slot.
    @Test func destroySensorEndsItsOverlaps() {
        let hand = HandWorld()
        defer { hand.destroy() }
        let w = hand.world
        let body = hand.addBody(b2_staticBody)
        let sensors = (0 ..< 3).map { _ in hand.addShape(body, b2_circleShape, box(b2Vec2(), 1, 1), sensor: true) }
        hand.shape(sensors[0]).pointee.generation = 4
        let sensor = b2Array_Get(w.pointee.sensors, 0)
        b2Array_Push(&sensor.pointee.overlaps2, b2Visitor(shapeId: 9, generation: 2))
        b2Array_Push(&sensor.pointee.overlaps2, b2Visitor(shapeId: 11, generation: 3))
        b2Array_Push(&sensor.pointee.overlaps1, b2Visitor(shapeId: 12, generation: 1))
        w.pointee.worldId = 3
        w.pointee.endEventArrayIndex = 1

        b2DestroySensor(w, hand.shape(sensors[0]))

        let events = w.pointee.sensorEndEvents[1]
        #expect(events.count == 2)
        #expect(w.pointee.sensorEndEvents[0].count == 0)
        for (i, (id, generation)) in [(9, 2), (11, 3)].enumerated() {
            let event = events[Int32(i)]
            #expect(event.sensorShapeId.index1 == sensors[0] + 1 && event.sensorShapeId.generation == 4 && event.sensorShapeId.world0 == 3)
            #expect(event.visitorShapeId.index1 == Int32(id + 1) && event.visitorShapeId.generation == UInt16(generation))
        }
        #expect(w.pointee.sensors.count == 2)
        #expect(w.pointee.sensors[0].shapeId == sensors[2])
        #expect(hand.shape(sensors[2]).pointee.sensorIndex == 0)
        #expect(hand.shape(sensors[1]).pointee.sensorIndex == 1)
    }

    /// The whole of b2OverlapSensors: begin events for new overlaps, end events
    /// for overlaps that stop, none for overlaps that persist.
    @Test() func overlapSensorsReportBeginAndEnd() {
        let hand = HandWorld()
        defer { hand.destroy() }
        let w = hand.world

        // A sensor circle of radius 2 at the origin, on a static body.
        let sensorBody = hand.addBody(b2_staticBody)
        let sensor = hand.addShape(sensorBody, b2_circleShape, box(b2Vec2(), 2, 2), sensor: true) { shape in
            shape.circle = b2Circle(center: b2Vec2(), radius: 2)
        }

        // Unit circles on dynamic bodies at x = 0, 1.5, 3, 4 (overlapping the first two).
        var visitors: [Int32] = []
        for x: Float in [0, 1.5, 3, 4] {
            let p = b2Vec2(x: x, y: 0)
            let body = hand.addBody(b2_dynamicBody, b2Transform(p: p, q: b2Rot(c: 1, s: 0)))
            visitors.append(hand.addShape(body, b2_circleShape, box(p, 1, 1)) { shape in
                shape.circle = b2Circle(center: b2Vec2(), radius: 0.5)
            })
        }

        b2OverlapSensors(w)
        let begins = (0 ..< w.pointee.sensorBeginEvents.count).map { w.pointee.sensorBeginEvents[$0] }
        #expect(begins.map(\.visitorShapeId.index1) == [visitors[0] + 1, visitors[1] + 1])
        #expect(begins.allSatisfy { $0.sensorShapeId.index1 == sensor + 1 })
        #expect(w.pointee.sensorEndEvents[0].count == 0)

        // Move the second away and the fourth in.
        func move(_ shapeId: Int32, _ x: Float) {
            let shape = hand.shape(shapeId)
            let body = hand.body(shape.pointee.bodyId)
            let p = b2Vec2(x: x, y: 0)
            let set = b2Array_Get(w.pointee.solverSets, body.pointee.setIndex)
            set.pointee.bodySims[body.pointee.localIndex].transform.p = p
            shape.pointee.aabb = box(p, 1, 1)
            b2BroadPhase_MoveProxy(&w.pointee.broadPhase, shape.pointee.proxyKey, box(p, 1, 1))
        }
        move(visitors[1], 6)
        move(visitors[3], -1.5)

        b2Array_Clear(&w.pointee.sensorBeginEvents)
        b2OverlapSensors(w)
        #expect(w.pointee.sensorBeginEvents.count == 1 && w.pointee.sensorBeginEvents[0].visitorShapeId.index1 == visitors[3] + 1)
        #expect(w.pointee.sensorEndEvents[0].count == 1 && w.pointee.sensorEndEvents[0][0].visitorShapeId.index1 == visitors[1] + 1)
        let overlaps = b2Array_Get(w.pointee.sensors, 0).pointee.overlaps2
        #expect((0 ..< overlaps.count).map { overlaps[$0].shapeId } == [visitors[0], visitors[3]])
    }
}

// MARK: Shapes for contacts

extension Random {

    /// A shape of a type with random geometry, or nil if a hull failed.
    mutating func shape(_ type: b2ShapeType) -> b2Shape? {
        var shape = b2Shape()
        shape.type = type
        shape.sensorIndex = B2_NULL_INDEX
        switch type {
        case b2_circleShape: shape.circle = circle()
        case b2_capsuleShape: shape.capsule = capsule()
        case b2_segmentShape: shape.segment = segment()
        case b2_chainSegmentShape: shape.chainSegment = chainSegment()
        default:
            guard let polygon = polygon() else { return nil }
            shape.polygon = polygon
        }
        return shape
    }
}

extension Random: RandomNumberGenerator {}

extension C {

    /// Box2D's manifold function for a primary pair of shapes.
    static func manifold(_ a: b2Shape, _ b: b2Shape, _ xf: b2Transform, _ cache: inout b2SimplexCache) -> b2LocalManifold {
        switch (a.type, b.type) {
        case (b2_circleShape, b2_circleShape): return b2CollideCircles(a.circle, b.circle, xf)
        case (b2_capsuleShape, b2_circleShape): return b2CollideCapsuleAndCircle(a.capsule, b.circle, xf)
        case (b2_capsuleShape, b2_capsuleShape): return b2CollideCapsules(a.capsule, b.capsule, xf)
        case (b2_polygonShape, b2_circleShape): return b2CollidePolygonAndCircle(a.polygon, b.circle, xf)
        case (b2_polygonShape, b2_capsuleShape): return b2CollidePolygonAndCapsule(a.polygon, b.capsule, xf)
        case (b2_polygonShape, b2_polygonShape): return b2CollidePolygons(a.polygon, b.polygon, xf)
        case (b2_segmentShape, b2_circleShape): return b2CollideSegmentAndCircle(a.segment, b.circle, xf)
        case (b2_segmentShape, b2_capsuleShape): return b2CollideSegmentAndCapsule(a.segment, b.capsule, xf)
        case (b2_segmentShape, b2_polygonShape): return b2CollideSegmentAndPolygon(a.segment, b.polygon, xf)
        case (b2_chainSegmentShape, b2_circleShape): return b2CollideChainSegmentAndCircle(a.chainSegment, b.circle, xf)
        case (b2_chainSegmentShape, b2_capsuleShape): return b2CollideChainSegmentAndCapsule(a.chainSegment, b.capsule, xf, &cache)
        case (b2_chainSegmentShape, b2_polygonShape): return b2CollideChainSegmentAndPolygon(a.chainSegment, b.polygon, xf, &cache)
        default: fatalError("not a primary pair")
        }
    }
}
