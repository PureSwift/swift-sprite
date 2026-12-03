//
//  DeterminismTests.swift
//  Physics2DTests
//
//  Box2D's determinism test: shared/determinism.c (the falling hinges
//  scene and its hash) and the single-threaded parts of
//  test/test_determinism.c. Each scene runs in Physics2D and in Box2D's C
//  library side by side: both must reach Box2D's expected sleep step and
//  transform hash, and match each other after every step.
//
//  Physics2D runs one worker whatever the world def asks, so the
//  multithreading and built-in scheduler subtests reduce to the worker
//  counts Box2D runs on one thread, and the SIMD width subtest to the
//  width 4 path both libraries take here.
//

import Testing
import Physics2D

/// shared/determinism.h, for a build without `BOX2D_DOUBLE_PRECISION`,
/// which neither Physics2D nor Homebrew's Box2D is.
private let EXPECTED_SLEEP_STEP: Int32 = 299
private let EXPECTED_HASH: UInt32 = 0x465F_3DF4

/// shared/determinism.h's FallingHingeData. The body ids are the same in
/// both libraries, as the twin builds them in the same order.
private struct FallingHingeData {
    var bodyIds: [b2BodyId] = []
    var cBodyIds: [b2BodyId] = []
    var bodyCount: Int32 = 0
    var stepCount: Int32 = 0
    var sleepStep: Int32 = -1
    var hash: UInt32 = 0
}

/// shared/determinism.c's CreateFallingHinges, building in both worlds.
private func CreateFallingHinges(_ twin: inout StepTwin) -> FallingHingeData {
    do {
        var bodyDef = b2DefaultBodyDef()
        bodyDef.position = b2Vec2(x: 0.0, y: -1.0)
        let groundId = twin.body(bodyDef)

        let box = b2MakeBox(40.0, 1.0)
        let shapeDef = b2DefaultShapeDef()
        twin.polygon(groundId, box, shapeDef)
    }

    let columnCount: Int32 = 4
    let rowCount: Int32 = 20
    let bodyCount = rowCount * columnCount

    var bodyIds: [b2BodyId] = []
    var cBodyIds: [b2BodyId] = []

    let h: Float = 0.25
    let r: Float = 0.1 * h
    var box = b2MakeRoundedBox(h - r, h - r, r)
    box = b2MakeSquare(h)

    let shapeDef = b2DefaultShapeDef()
    // shapeDef.material.friction = 0.3f;

    var jointDef = b2DefaultRevoluteJointDef()
    jointDef.enableLimit = true
    jointDef.lowerAngle = -0.1 * B2_PI
    jointDef.upperAngle = 0.2 * B2_PI
    jointDef.enableSpring = true
    jointDef.hertz = 1.0
    jointDef.dampingRatio = 1.0
    jointDef.enableMotor = true
    jointDef.maxMotorTorque = 0.25
    jointDef.base.localFrameA.p = b2Vec2(x: -h, y: h)
    jointDef.base.localFrameB.p = b2Vec2(x: -h, y: -h)
    jointDef.base.constraintHertz = 60.0
    jointDef.base.constraintDampingRatio = 0.0
    jointDef.base.drawScale = 0.5

    var bodyIndex: Int32 = 0
    let offset: Float = 0.4 * h
    let dx: Float = 10.0 * h
    let xBase: Float = -0.5 * dx * (Float(columnCount) - 1.0)

    for j in 0 ..< columnCount {
        let x = xBase + Float(j) * dx

        var prevBodyId = b2BodyId()

        for i in 0 ..< rowCount {
            var bodyDef = b2DefaultBodyDef()
            bodyDef.type = b2_dynamicBody

            bodyDef.position.x = x + offset * Float(i)
            bodyDef.position.y = h + 2.0 * h * Float(i)

            // this tests the deterministic cosine and sine functions
            let angle: Float = (i & 1) == 0 ? -0.1 : 0.1
            bodyDef.rotation = b2MakeRot(angle)

            let index = twin.body(bodyDef)
            let bodyId = twin.bodies[index].0
            #expect(bytes(bodyId) == bytes(twin.bodies[index].1))

            if (i & 1) == 0 {
                prevBodyId = bodyId
            } else {
                jointDef.base.bodyIdA = prevBodyId
                jointDef.base.bodyIdB = bodyId
                twin.revolute(jointDef)
                prevBodyId = b2BodyId()
            }

            twin.polygon(index, box, shapeDef)

            #expect(bodyIndex < bodyCount)
            bodyIds.append(bodyId)
            cBodyIds.append(twin.bodies[index].1)

            bodyIndex += 1
        }
    }

    #expect(bodyIndex == bodyCount)

    return FallingHingeData(bodyIds: bodyIds, cBodyIds: cBodyIds, bodyCount: bodyCount, stepCount: 0, sleepStep: -1, hash: 0)
}

/// shared/determinism.c's UpdateFallingHinges, over one library's reads.
private func UpdateFallingHinges(
    _ data: inout FallingHingeData, moveCount: Int32, awakeBodyCount: () -> Int32, transform: (Int) -> b2WorldTransform
) -> Bool {
    if data.hash == 0 {
        if moveCount == 0 {
            #expect(awakeBodyCount() == 0)

            data.hash = B2_HASH_INIT
            for i in 0 ..< Int(data.bodyCount) {
                let transform = transform(i)
                data.hash = withUnsafeBytes(of: transform) { b2Hash(data.hash, $0) }
            }

            data.sleepStep = data.stepCount
        }
    }

    data.stepCount += 1

    return data.hash != 0
}

/// Physics2D's side of UpdateFallingHinges.
private func UpdateFallingHinges(_ twin: StepTwin, _ data: inout FallingHingeData) -> Bool {
    let ids = data.bodyIds
    return UpdateFallingHinges(
        &data, moveCount: b2World_GetBodyEvents(twin.world).moveCount, awakeBodyCount: { b2World_GetAwakeBodyCount(twin.world) },
        transform: { b2Body_GetTransform(ids[$0]) }
    )
}

/// Box2D's side of UpdateFallingHinges.
private func UpdateFallingHingesC(_ twin: StepTwin, _ data: inout FallingHingeData) -> Bool {
    let ids = data.cBodyIds
    return UpdateFallingHinges(
        &data, moveCount: Int32(C.Step.b2World_GetBodyEvents(twin.cWorld).count),
        awakeBodyCount: { C.Step.b2World_GetAwakeBodyCount(twin.cWorld) }, transform: { C.Step.b2Body_GetTransform(ids[$0]) }
    )
}

/// Runs the falling hinges in both libraries until both are asleep or
/// `stepLimit` steps pass, comparing the worlds after every step, then
/// checks both against Box2D's expected sleep step and hash.
private func runFallingHinges(
    _ name: String, workerCount: Int32, sse2Fallback: Bool? = nil, stepLimit: Int, sourceLocation: SourceLocation = #_sourceLocation
) {
    var worldDef = b2DefaultWorldDef()
    worldDef.workerCount = workerCount
    var twin = StepTwin(worldDef)
    twin.comparesTaskCount = workerCount <= 1
    if let sse2Fallback {
        b2World_EnableSSE2Fallback(twin.world, sse2Fallback)
        C.b2World_EnableSSE2Fallback(twin.cWorld, sse2Fallback)
    }

    var data = CreateFallingHinges(&twin)
    var cData = data

    var compared = true
    let timeStep: Float = 1.0 / 60.0
    for i in 0 ..< stepLimit {
        let subStepCount: Int32 = 4
        twin.step(timeStep, subStepCount)
        if compared {
            compared = twin.compare(name, step: i, sourceLocation: sourceLocation)
        }

        let done = UpdateFallingHinges(twin, &data)
        let cDone = UpdateFallingHingesC(twin, &cData)
        if done && cDone {
            break
        }
    }

    twin.destroy()

    #expect(cData.sleepStep == EXPECTED_SLEEP_STEP, "Box2D's sleep step", sourceLocation: sourceLocation)
    #expect(cData.hash == EXPECTED_HASH, "Box2D's hash", sourceLocation: sourceLocation)
    #expect(data.sleepStep == EXPECTED_SLEEP_STEP, sourceLocation: sourceLocation)
    #expect(data.hash == EXPECTED_HASH, sourceLocation: sourceLocation)
    #expect(data.sleepStep == cData.sleepStep, sourceLocation: sourceLocation)
    #expect(data.hash == cData.hash, sourceLocation: sourceLocation)
}

extension WorldSuites {

    @Suite struct DeterminismTests {

        /// test_determinism.c's CrossPlatformTest: the default world, stepped
        /// until it sleeps.
        @Test()
        func crossPlatform() {
            runFallingHinges("cross platform", workerCount: b2DefaultWorldDef().workerCount, stepLimit: 1000)
        }

        /// test_determinism.c's SingleMultithreadingTest and the
        /// BuiltInSchedulerTest's worlds, at the worker counts both libraries
        /// run on one thread here: Physics2D always runs one worker.
        @Test(arguments: [Int32(0), 1, 2, 4])
        func workerCounts(_ workerCount: Int32) {
            runFallingHinges("\(workerCount) workers", workerCount: workerCount, stepLimit: 500)
        }

        /// test_determinism.c's SingleFallingHingeTest, with and without the
        /// SSE2 fallback: both take the width 4 path here.
        @Test(arguments: [false, true])
        func sse2Fallback(_ flag: Bool) {
            runFallingHinges("sse2Fallback \(flag)", workerCount: 0, sse2Fallback: flag, stepLimit: 1000)
        }

        /// test_determinism.c's SIMDWidthTest bounce pile, narrow (the SSE2
        /// fallback) against the native width, compared with Box2D after every
        /// step in place of `b2World_GetStateHash`, which isn't ported.
        @Test(arguments: [false, true])
        func bouncePileWidths(_ sse2Fallback: Bool) {
            var twin = StepTwin()
            b2World_EnableSSE2Fallback(twin.world, sse2Fallback)
            C.b2World_EnableSSE2Fallback(twin.cWorld, sse2Fallback)
            bouncePileScene(&twin)
            twin.run("bounce pile, sse2Fallback \(sse2Fallback)", steps: 300)
            twin.destroy()
        }
    }
}
