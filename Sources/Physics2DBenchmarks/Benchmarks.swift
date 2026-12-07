// Box2D 3.2.0's benchmark scenes (shared/benchmarks.c), ported to Swift for
// Physics2D: the seven Box2D publishes results for, at their release sizes.
// Each is the C scene's code, call for call, so a world steps the same in
// Physics2D as in Box2D's C library; the C is beside this, in
// CBox2DBenchmarks, and physics2d-benchmark runs both.
//
// SPDX-FileCopyrightText: 2026 Erin Catto
// SPDX-License-Identifier: MIT

import Physics2D

/// One of Box2D's benchmark scenes. A benchmark keeps what the scene needs
/// between steps, so make a new one for each run: `Physics2DBenchmark.all()`.
///
/// A run, as Box2D's benchmark app makes it: a world with
/// `b2DefaultWorldDef()`, `capacity`, one worker and continuous collision;
/// `create`; then `stepCount` steps of 1/60 s with 4 substeps, each after
/// `step`. The first step isn't timed.
public final class Physics2DBenchmark {

    public enum Scene: Int32, CaseIterable, Sendable {
        case jointGrid, largePyramid, manyPyramids, rain, smash, spinner, tumbler
    }

    public let scene: Scene

    // Rain's and the spinner's state, which Box2D keeps in globals.
    private var rain = RainData()
    private var spinnerId = b2_nullJointId

    public init(_ scene: Scene) {
        self.scene = scene
    }

    /// One of each scene, in Box2D's order.
    public static func all() -> [Physics2DBenchmark] {
        Scene.allCases.map { Physics2DBenchmark($0) }
    }

    /// Box2D's name for it.
    public var name: String {
        switch scene {
        case .jointGrid: "joint_grid"
        case .largePyramid: "large_pyramid"
        case .manyPyramids: "many_pyramids"
        case .rain: "rain"
        case .smash: "smash"
        case .spinner: "spinner"
        case .tumbler: "tumbler"
        }
    }

    /// The steps a run takes, the first included.
    public var stepCount: Int32 {
        switch scene {
        case .jointGrid: 500
        case .largePyramid: 500
        case .manyPyramids: 200
        case .rain: 1000
        case .smash: 300
        case .spinner: 500
        case .tumbler: 750
        }
    }

    /// The world's capacity, so it doesn't grow while the scene is built.
    public var capacity: b2Capacity {
        switch scene {
        case .jointGrid:
            b2Capacity(staticShapeCount: 7, dynamicShapeCount: 11000, staticBodyCount: 7, dynamicBodyCount: 11000,
                       arenaByteCount: 120 * 1024)
        case .largePyramid:
            b2Capacity(staticShapeCount: 1, dynamicShapeCount: 5600, staticBodyCount: 1, dynamicBodyCount: 5600,
                       contactCount: 19000, arenaByteCount: 2800 * 1024)
        case .manyPyramids:
            b2Capacity(staticShapeCount: 22, dynamicShapeCount: 25000, staticBodyCount: 1, dynamicBodyCount: 25000,
                       contactCount: 73000, arenaByteCount: 11000 * 1024)
        case .rain:
            b2Capacity(staticShapeCount: 2800, dynamicShapeCount: 15000, staticBodyCount: 1, dynamicBodyCount: 13000,
                       contactCount: 29000, arenaByteCount: 1900 * 1024)
        case .smash:
            b2Capacity(dynamicShapeCount: 11000, dynamicBodyCount: 11000, contactCount: 55000,
                       arenaByteCount: 4900 * 1024)
        case .spinner:
            b2Capacity(staticShapeCount: 400, dynamicShapeCount: 6700, staticBodyCount: 1, dynamicBodyCount: 6700,
                       contactCount: 41000, arenaByteCount: 4600 * 1024)
        case .tumbler:
            b2Capacity(dynamicShapeCount: 2300, staticBodyCount: 1, dynamicBodyCount: 2300, contactCount: 13000,
                       arenaByteCount: 1100 * 1024)
        }
    }

    /// The world a run uses, as Box2D's benchmark app makes it.
    public func makeWorldDef() -> b2WorldDef {
        var worldDef = b2DefaultWorldDef()
        worldDef.enableContinuous = true
        worldDef.workerCount = 1
        worldDef.capacity = capacity
        return worldDef
    }

    /// Builds the scene.
    public func create(_ worldId: b2WorldId) {
        switch scene {
        case .jointGrid: createJointGrid(worldId)
        case .largePyramid: createLargePyramid(worldId)
        case .manyPyramids: createManyPyramids(worldId)
        case .rain: createRain(worldId)
        case .smash: createSmash(worldId)
        case .spinner: createSpinner(worldId)
        case .tumbler: createTumbler(worldId)
        }
    }

    /// What the scene does before step `stepIndex`.
    public func step(_ worldId: b2WorldId, _ stepIndex: Int32) {
        switch scene {
        case .rain: stepRain(worldId, stepIndex)
        case .spinner: _ = b2RevoluteJoint_GetCurrentAngle(spinnerId)
        default: break
        }
    }

    // MARK: Joint grid

    private func createJointGrid(_ worldId: b2WorldId) {
        b2World_EnableSleeping(worldId, false)

        let N: Int32 = 100

        var bodies = [b2BodyId](repeating: b2_nullBodyId, count: Int(N * N))
        var index = 0

        var shapeDef = b2DefaultShapeDef()
        shapeDef.density = 1.0
        shapeDef.filter.categoryBits = 2
        // C's `~2u` is 32 bits wide.
        shapeDef.filter.maskBits = UInt64(~UInt32(2))

        let circle = b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.4)

        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.drawScale = 0.4

        var bodyDef = b2DefaultBodyDef()

        for k in 0 ..< N {
            for i in 0 ..< N {
                let fk = Float(k)
                let fi = Float(i)

                if k >= N / 2 - 3, k <= N / 2 + 3, i == 0 {
                    bodyDef.type = b2_staticBody
                } else {
                    bodyDef.type = b2_dynamicBody
                }

                bodyDef.position = b2Pos(x: fk, y: -fi)

                let body = b2CreateBody(worldId, bodyDef)

                _ = b2CreateCircleShape(body, shapeDef, circle)

                if i > 0 {
                    jointDef.base.bodyIdA = bodies[index - 1]
                    jointDef.base.bodyIdB = body
                    jointDef.base.localFrameA.p = b2Vec2(x: 0.0, y: -0.5)
                    jointDef.base.localFrameB.p = b2Vec2(x: 0.0, y: 0.5)
                    _ = b2CreateRevoluteJoint(worldId, jointDef)
                }

                if k > 0 {
                    jointDef.base.bodyIdA = bodies[index - Int(N)]
                    jointDef.base.bodyIdB = body
                    jointDef.base.localFrameA.p = b2Vec2(x: 0.5, y: 0.0)
                    jointDef.base.localFrameB.p = b2Vec2(x: -0.5, y: 0.0)
                    _ = b2CreateRevoluteJoint(worldId, jointDef)
                }

                bodies[index] = body
                index += 1
            }
        }
    }

    // MARK: Large pyramid

    private func createLargePyramid(_ worldId: b2WorldId) {
        b2World_EnableSleeping(worldId, false)

        let baseCount: Int32 = 100

        do {
            var bodyDef = b2DefaultBodyDef()
            bodyDef.position = b2Pos(x: 0.0, y: -1.0)
            let groundId = b2CreateBody(worldId, bodyDef)

            let box = b2MakeBox(100.0, 1.0)
            let shapeDef = b2DefaultShapeDef()
            _ = b2CreatePolygonShape(groundId, shapeDef, box)
        }

        var bodyDef = b2DefaultBodyDef()
        bodyDef.type = b2_dynamicBody

        var shapeDef = b2DefaultShapeDef()
        shapeDef.density = 1.0

        let a: Float = 0.5
        let box = b2MakeSquare(a)

        let shift: Float = 1.0 * a

        for i in 0 ..< baseCount {
            let y = (2.0 * Float(i) + 1.0) * shift

            for j in i ..< baseCount {
                let x = (Float(i) + 1.0) * shift + 2.0 * Float(j - i) * shift - a * Float(baseCount)

                bodyDef.position = b2Pos(x: x, y: y)

                let bodyId = b2CreateBody(worldId, bodyDef)
                _ = b2CreatePolygonShape(bodyId, shapeDef, box)
            }
        }
    }

    // MARK: Many pyramids

    private func createSmallPyramid(_ worldId: b2WorldId, _ baseCount: Int32, _ extent: Float, _ centerX: Float,
                                    _ baseY: Float) {
        var bodyDef = b2DefaultBodyDef()
        bodyDef.type = b2_dynamicBody

        let shapeDef = b2DefaultShapeDef()

        let box = b2MakeSquare(extent)

        for i in 0 ..< baseCount {
            let y = (2.0 * Float(i) + 1.0) * extent + baseY

            for j in i ..< baseCount {
                let x = (Float(i) + 1.0) * extent + 2.0 * Float(j - i) * extent + centerX - 0.5
                bodyDef.position = b2Pos(x: x, y: y)

                let bodyId = b2CreateBody(worldId, bodyDef)
                _ = b2CreatePolygonShape(bodyId, shapeDef, box)
            }
        }
    }

    private func createManyPyramids(_ worldId: b2WorldId) {
        b2World_EnableSleeping(worldId, false)

        let baseCount: Int32 = 10
        let extent: Float = 0.5
        let rowCount: Int32 = 20
        let columnCount: Int32 = 20

        let bodyDef = b2DefaultBodyDef()
        let groundId = b2CreateBody(worldId, bodyDef)

        let groundDeltaY = 2.0 * extent * (Float(baseCount) + 1.0)
        let groundWidth = 2.0 * extent * Float(columnCount) * (Float(baseCount) + 1.0)
        let shapeDef = b2DefaultShapeDef()

        var groundY: Float = 0.0

        for _ in 0 ..< rowCount {
            let segment = b2Segment(point1: b2Vec2(x: -0.5 * groundWidth, y: groundY),
                                    point2: b2Vec2(x: 0.5 * groundWidth, y: groundY))
            _ = b2CreateSegmentShape(groundId, shapeDef, segment)
            groundY += groundDeltaY
        }

        let baseWidth = 2.0 * extent * Float(baseCount)
        var baseY: Float = 0.0

        for _ in 0 ..< rowCount {
            for j in 0 ..< columnCount {
                let centerX = -0.5 * groundWidth + Float(j) * (baseWidth + 2.0 * extent) + 2.0 * extent
                createSmallPyramid(worldId, baseCount, extent, centerX, baseY)
            }

            baseY += groundDeltaY
        }
    }

    // MARK: Rain

    static let rainRowCount = 5
    static let rainColumnCount = 40
    static let rainGroupSize = 5

    struct RainData {
        var groups = [[Human]](repeating: [Human](repeating: Human(), count: Physics2DBenchmark.rainGroupSize),
                               count: Physics2DBenchmark.rainRowCount * Physics2DBenchmark.rainColumnCount)
        var gridSize: Float = 0
        var gridCount: Int32 = 0
        var columnCount = 0
        var columnIndex = 0
    }

    private func createRain(_ worldId: b2WorldId) {
        rain = RainData()

        rain.gridSize = 0.5
        rain.gridCount = 500

        do {
            let bodyDef = b2DefaultBodyDef()
            let groundId = b2CreateBody(worldId, bodyDef)

            let shapeDef = b2DefaultShapeDef()
            var y: Float = 0.0
            let width = rain.gridSize
            let height = rain.gridSize

            for _ in 0 ..< Self.rainRowCount {
                var x = -0.5 * Float(rain.gridCount) * rain.gridSize
                for _ in 0 ... rain.gridCount {
                    let box = b2MakeOffsetBox(0.5 * width, 0.5 * height, b2Vec2(x: x, y: y), b2Rot_identity)
                    _ = b2CreatePolygonShape(groundId, shapeDef, box)

                    x += rain.gridSize
                }

                y += 45.0
            }
        }

        rain.columnCount = 0
        rain.columnIndex = 0
    }

    private func createGroup(_ worldId: b2WorldId, _ rowIndex: Int, _ columnIndex: Int) {
        let groupIndex = rowIndex * Self.rainColumnCount + columnIndex

        let span = Float(rain.gridCount) * rain.gridSize
        let groupDistance = 1.0 * span / Float(Self.rainColumnCount)

        var position = b2Pos()
        position.x = -0.5 * span + groupDistance * (Float(columnIndex) + 0.5)
        position.y = 40.0 + 45.0 * Float(rowIndex)

        let scale: Float = 1.0
        let jointFriction: Float = 0.05
        let jointHertz: Float = 5.0
        let jointDamping: Float = 0.5

        for i in 0 ..< Self.rainGroupSize {
            CreateHuman(&rain.groups[groupIndex][i], worldId, position, scale, jointFriction, jointHertz, jointDamping,
                        Int32(i + 1), nil, false)
            position.x += 0.5
        }
    }

    private func destroyGroup(_ rowIndex: Int, _ columnIndex: Int) {
        let groupIndex = rowIndex * Self.rainColumnCount + columnIndex

        for i in 0 ..< Self.rainGroupSize {
            DestroyHuman(&rain.groups[groupIndex][i])
        }
    }

    private func stepRain(_ worldId: b2WorldId, _ stepCount: Int32) {
        let delay: Int32 = 0x7

        if stepCount & delay == 0 {
            if rain.columnCount < Self.rainColumnCount {
                for i in 0 ..< Self.rainRowCount {
                    createGroup(worldId, i, rain.columnCount)
                }

                rain.columnCount += 1
            } else {
                for i in 0 ..< Self.rainRowCount {
                    destroyGroup(i, rain.columnIndex)
                    createGroup(worldId, i, rain.columnIndex)
                }

                rain.columnIndex = (rain.columnIndex + 1) % Self.rainColumnCount
            }
        }
    }

    // MARK: Spinner

    private func createSpinner(_ worldId: b2WorldId) {
        let spinnerPointCount = 360

        var groundId: b2BodyId
        do {
            let bodyDef = b2DefaultBodyDef()
            groundId = b2CreateBody(worldId, bodyDef)

            var points = [b2Vec2](repeating: b2Vec2(), count: spinnerPointCount)

            let q = b2MakeRot(-2.0 * B2_PI / Float(spinnerPointCount))
            var p = b2Vec2(x: 40.0, y: 0.0)
            for i in 0 ..< spinnerPointCount {
                points[i] = b2Vec2(x: p.x, y: p.y + 32.0)
                p = b2RotateVector(q, p)
            }

            var material = b2SurfaceMaterial()
            material.friction = 0.1

            points.withUnsafeBufferPointer { points in
                withUnsafePointer(to: material) { material in
                    var chainDef = b2DefaultChainDef()
                    chainDef.points = points.baseAddress
                    chainDef.pointCount = Int32(spinnerPointCount)
                    chainDef.isLoop = true
                    chainDef.materials = material
                    chainDef.materialCount = 1

                    _ = b2CreateChain(groundId, chainDef)
                }
            }
        }

        do {
            var bodyDef = b2DefaultBodyDef()
            bodyDef.type = b2_dynamicBody
            bodyDef.position = b2Pos(x: 0.0, y: 12.0)
            bodyDef.enableSleep = false

            let spinnerId = b2CreateBody(worldId, bodyDef)

            let box = b2MakeRoundedBox(0.4, 20.0, 0.2)
            var shapeDef = b2DefaultShapeDef()
            shapeDef.material.friction = 0.0
            _ = b2CreatePolygonShape(spinnerId, shapeDef, box)

            let motorSpeed: Float = 5.0
            let maxMotorTorque = Float.greatestFiniteMagnitude
            var jointDef = b2DefaultRevoluteJointDef()
            jointDef.base.bodyIdA = groundId
            jointDef.base.bodyIdB = spinnerId
            jointDef.base.localFrameA.p = b2Body_GetLocalPoint(groundId, bodyDef.position)
            jointDef.enableMotor = true
            jointDef.motorSpeed = motorSpeed
            jointDef.maxMotorTorque = maxMotorTorque

            self.spinnerId = b2CreateRevoluteJoint(worldId, jointDef)
        }

        let capsule = b2Capsule(center1: b2Vec2(x: -0.25, y: 0.0), center2: b2Vec2(x: 0.25, y: 0.0), radius: 0.25)
        let circle = b2Circle(center: b2Vec2(x: 0.0, y: 0.0), radius: 0.35)
        let square = b2MakeSquare(0.35)

        var bodyDef = b2DefaultBodyDef()
        bodyDef.type = b2_dynamicBody
        var shapeDef = b2DefaultShapeDef()
        shapeDef.material.friction = 0.1
        shapeDef.material.restitution = 0.1
        shapeDef.density = 0.25

        let bodyCount = 2 * 3038

        var x: Float = -23.0, y: Float = 2.0
        for i in 0 ..< bodyCount {
            bodyDef.position = b2Pos(x: x, y: y)
            let bodyId = b2CreateBody(worldId, bodyDef)

            let remainder = i % 3
            if remainder == 0 {
                _ = b2CreateCapsuleShape(bodyId, shapeDef, capsule)
            } else if remainder == 1 {
                _ = b2CreateCircleShape(bodyId, shapeDef, circle)
            } else if remainder == 2 {
                _ = b2CreatePolygonShape(bodyId, shapeDef, square)
            }

            x += 0.5

            if x >= 23.0 {
                x = -23.0
                y += 0.5
            }
        }
    }

    // MARK: Smash

    private func createSmash(_ worldId: b2WorldId) {
        b2World_SetGravity(worldId, b2Vec2_zero)

        do {
            let box = b2MakeBox(4.0, 4.0)

            var bodyDef = b2DefaultBodyDef()
            bodyDef.type = b2_dynamicBody
            bodyDef.position = b2Pos(x: -20.0, y: 0.0)
            bodyDef.linearVelocity = b2Vec2(x: 40.0, y: 0.0)
            let bodyId = b2CreateBody(worldId, bodyDef)

            var shapeDef = b2DefaultShapeDef()
            shapeDef.density = 8.0
            _ = b2CreatePolygonShape(bodyId, shapeDef, box)
        }

        let d: Float = 0.4
        let box = b2MakeSquare(0.5 * d)

        var bodyDef = b2DefaultBodyDef()
        bodyDef.type = b2_dynamicBody
        bodyDef.isAwake = false

        let shapeDef = b2DefaultShapeDef()

        let columns: Int32 = 120
        let rows: Int32 = 80

        for i in 0 ..< columns {
            for j in 0 ..< rows {
                bodyDef.position.x = Float(i) * d + 30.0
                bodyDef.position.y = (Float(j) - Float(rows) / 2.0) * d
                let bodyId = b2CreateBody(worldId, bodyDef)
                _ = b2CreatePolygonShape(bodyId, shapeDef, box)
            }
        }
    }

    // MARK: Tumbler

    private func createTumbler(_ worldId: b2WorldId) {
        var groundId: b2BodyId
        do {
            let bodyDef = b2DefaultBodyDef()
            groundId = b2CreateBody(worldId, bodyDef)
        }

        do {
            var bodyDef = b2DefaultBodyDef()
            bodyDef.type = b2_dynamicBody
            bodyDef.position = b2Pos(x: 0.0, y: 10.0)
            let bodyId = b2CreateBody(worldId, bodyDef)

            var shapeDef = b2DefaultShapeDef()
            shapeDef.density = 50.0

            var polygon: b2Polygon
            polygon = b2MakeOffsetBox(0.5, 10.0, b2Vec2(x: 10.0, y: 0.0), b2Rot_identity)
            _ = b2CreatePolygonShape(bodyId, shapeDef, polygon)
            polygon = b2MakeOffsetBox(0.5, 10.0, b2Vec2(x: -10.0, y: 0.0), b2Rot_identity)
            _ = b2CreatePolygonShape(bodyId, shapeDef, polygon)
            polygon = b2MakeOffsetBox(10.0, 0.5, b2Vec2(x: 0.0, y: 10.0), b2Rot_identity)
            _ = b2CreatePolygonShape(bodyId, shapeDef, polygon)
            polygon = b2MakeOffsetBox(10.0, 0.5, b2Vec2(x: 0.0, y: -10.0), b2Rot_identity)
            _ = b2CreatePolygonShape(bodyId, shapeDef, polygon)

            let motorSpeed: Float = 25.0
            var jointDef = b2DefaultRevoluteJointDef()
            jointDef.base.bodyIdA = groundId
            jointDef.base.bodyIdB = bodyId
            jointDef.base.localFrameA.p = b2Vec2(x: 0.0, y: 10.0)
            jointDef.base.localFrameB.p = b2Vec2(x: 0.0, y: 0.0)
            jointDef.motorSpeed = (B2_PI / 180.0) * motorSpeed
            jointDef.maxMotorTorque = 1e8
            jointDef.enableMotor = true
            _ = b2CreateRevoluteJoint(worldId, jointDef)
        }

        let gridCount: Int32 = 45
        let polygon = b2MakeBox(0.125, 0.125)
        var bodyDef = b2DefaultBodyDef()
        bodyDef.type = b2_dynamicBody
        let shapeDef = b2DefaultShapeDef()

        var y = -0.2 * Float(gridCount) + 10.0
        for _ in 0 ..< gridCount {
            var x = -0.2 * Float(gridCount)

            for _ in 0 ..< gridCount {
                bodyDef.position = b2Pos(x: x, y: y)
                let bodyId = b2CreateBody(worldId, bodyDef)
                _ = b2CreatePolygonShape(bodyId, shapeDef, polygon)
                x += 0.4
            }

            y += 0.4
        }
    }
}
