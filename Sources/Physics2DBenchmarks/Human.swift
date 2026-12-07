// Box2D 3.2.0's shared/human.c, CreateHuman and DestroyHuman, ported to Swift for Physics2D's benchmark.
// SPDX-FileCopyrightText: 2023 Erin Catto
// SPDX-License-Identifier: MIT

import Physics2D

// MARK: BoneId

let bone_hip = 0
let bone_torso = 1
let bone_head = 2
let bone_upperLeftLeg = 3
let bone_lowerLeftLeg = 4
let bone_upperRightLeg = 5
let bone_lowerRightLeg = 6
let bone_upperLeftArm = 7
let bone_lowerLeftArm = 8
let bone_upperRightArm = 9
let bone_lowerRightArm = 10
let bone_count = 11

// MARK: Bone and Human

struct Bone {
    var bodyId: b2BodyId
    var jointId: b2JointId
    var frictionScale: Float
    var maxTorque: Float
    var parentIndex: Int32

    /// C's zero initialisation.
    init() {
        bodyId = b2BodyId()
        jointId = b2JointId()
        frictionScale = 0
        maxTorque = 0
        parentIndex = 0
    }
}

struct Human {
    /// `bone_count` bones.
    var bones: [Bone]
    var frictionTorque: Float
    var originalScale: Float
    var scale: Float
    var isSpawned: Bool

    /// C's zero initialisation.
    init() {
        bones = [Bone](repeating: Bone(), count: bone_count)
        frictionTorque = 0
        originalScale = 0
        scale = 0
        isSpawned = false
    }
}

/// A C string literal for `b2BodyDef.name`, which `b2CreateBody` copies.
private func humanName(_ name: StaticString) -> UnsafePointer<CChar> {
    UnsafeRawPointer(name.utf8Start).assumingMemoryBound(to: CChar.self)
}

// MARK: CreateHuman

func CreateHuman(
    _ human: inout Human, _ worldId: b2WorldId, _ position: b2Pos, _ scale: Float, _ frictionTorque: Float,
    _ hertz: Float, _ dampingRatio: Float, _ groupIndex: Int32, _ userData: UnsafeMutableRawPointer?,
    _ colorize: Bool
) {
    assert(human.isSpawned == false)

    for i in 0..<bone_count {
        human.bones[i].bodyId = b2_nullBodyId
        human.bones[i].jointId = b2_nullJointId
        human.bones[i].frictionScale = 1.0
        human.bones[i].parentIndex = -1
    }

    human.originalScale = scale
    human.scale = scale
    human.frictionTorque = frictionTorque

    var bodyDef = b2DefaultBodyDef()
    bodyDef.type = b2_dynamicBody
    bodyDef.sleepThreshold = 0.1
    bodyDef.userData = userData

    var shapeDef = b2DefaultShapeDef()
    shapeDef.material.friction = 0.2
    shapeDef.filter.groupIndex = -groupIndex
    shapeDef.filter.categoryBits = 2
    shapeDef.filter.maskBits = (1 | 2)

    var footShapeDef = shapeDef
    footShapeDef.material.friction = 0.05

    // feet don't collide with ragdolls
    footShapeDef.filter.categoryBits = 2
    footShapeDef.filter.maskBits = 1

    if colorize {
        footShapeDef.material.customColor = b2_colorSaddleBrown.rawValue
    }

    let s: Float = scale
    let maxTorque: Float = frictionTorque * s
    let enableMotor = true
    let enableLimit = true
    let drawSize: Float = 0.05

    let shirtColor = b2_colorMediumTurquoise
    let pantColor = b2_colorDodgerBlue

    let skinColors: [b2HexColor] = [b2_colorNavajoWhite, b2_colorLightYellow, b2_colorPeru, b2_colorTan]
    let skinColor = skinColors[Int(groupIndex % 4)]

    // hip
    do {
        let b = bone_hip
        human.bones[b].parentIndex = -1

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.95 * s))
        bodyDef.linearDamping = 0.0
        bodyDef.name = humanName("hip")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)

        if colorize {
            shapeDef.material.customColor = pantColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.02 * s), center2: b2Vec2(x: 0.0, y: 0.02 * s), radius: 0.095 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)
    }

    // torso
    do {
        let b = bone_torso
        human.bones[b].parentIndex = Int32(bone_hip)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.2 * s))
        bodyDef.linearDamping = 0.0
        bodyDef.name = humanName("torso")

        // bodyDef.type = b2_staticBody;
        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 0.5
        bodyDef.type = b2_dynamicBody

        if colorize {
            shapeDef.material.customColor = shirtColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.135 * s), center2: b2Vec2(x: 0.0, y: 0.135 * s), radius: 0.09 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.0 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.25 * B2_PI
        jointDef.upperAngle = 0.0
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    // head
    do {
        let b = bone_head
        human.bones[b].parentIndex = Int32(bone_torso)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0 * s, y: 1.475 * s))
        bodyDef.linearDamping = 0.1
        bodyDef.name = humanName("head")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 0.25

        if colorize {
            shapeDef.material.customColor = skinColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.038 * s), center2: b2Vec2(x: 0.0, y: 0.039 * s), radius: 0.075 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        //// neck
        // capsule = { { 0.0f, -0.12f * s }, { 0.0f, -0.08f * s }, 0.05f * s };
        // b2CreateCapsuleShape( bone->bodyId, &shapeDef, &capsule );

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.4 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.3 * B2_PI
        jointDef.upperAngle = 0.1 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    // upper left leg
    do {
        let b = bone_upperLeftLeg
        human.bones[b].parentIndex = Int32(bone_hip)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.775 * s))
        bodyDef.linearDamping = 0.0
        bodyDef.name = humanName("upper_left_leg")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 1.0

        if colorize {
            shapeDef.material.customColor = pantColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.125 * s), center2: b2Vec2(x: 0.0, y: 0.125 * s), radius: 0.06 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.9 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.05 * B2_PI
        jointDef.upperAngle = 0.4 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    let points: [b2Vec2] = [
        b2Vec2(x: -0.03 * s, y: -0.185 * s),
        b2Vec2(x: 0.11 * s, y: -0.185 * s),
        b2Vec2(x: 0.11 * s, y: -0.16 * s),
        b2Vec2(x: -0.03 * s, y: -0.14 * s),
    ]

    let footHull = b2ComputeHull(points, 4)
    let footPolygon = b2MakePolygon(footHull, 0.015 * s)

    // lower left leg
    do {
        let b = bone_lowerLeftLeg
        human.bones[b].parentIndex = Int32(bone_upperLeftLeg)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.475 * s))
        bodyDef.linearDamping = 0.0
        bodyDef.name = humanName("lower_left_leg")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 0.5

        if colorize {
            shapeDef.material.customColor = pantColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.155 * s), center2: b2Vec2(x: 0.0, y: 0.125 * s), radius: 0.045 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        _ = b2CreatePolygonShape(human.bones[b].bodyId, footShapeDef, footPolygon)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.625 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.5 * B2_PI
        jointDef.upperAngle = -0.02 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    // upper right leg
    do {
        let b = bone_upperRightLeg
        human.bones[b].parentIndex = Int32(bone_hip)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.775 * s))
        bodyDef.linearDamping = 0.0
        bodyDef.name = humanName("upper_right_leg")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 1.0

        if colorize {
            shapeDef.material.customColor = pantColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.125 * s), center2: b2Vec2(x: 0.0, y: 0.125 * s), radius: 0.06 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.9 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.05 * B2_PI
        jointDef.upperAngle = 0.4 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    // lower right leg
    do {
        let b = bone_lowerRightLeg
        human.bones[b].parentIndex = Int32(bone_upperRightLeg)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.475 * s))
        bodyDef.linearDamping = 0.0
        bodyDef.name = humanName("lower_right_leg")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 0.5

        if colorize {
            shapeDef.material.customColor = pantColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.155 * s), center2: b2Vec2(x: 0.0, y: 0.125 * s), radius: 0.045 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        _ = b2CreatePolygonShape(human.bones[b].bodyId, footShapeDef, footPolygon)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.625 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.5 * B2_PI
        jointDef.upperAngle = -0.02 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    // upper left arm
    do {
        let b = bone_upperLeftArm
        human.bones[b].parentIndex = Int32(bone_torso)
        human.bones[b].frictionScale = 0.5

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.225 * s))
        bodyDef.linearDamping = 0.0
        bodyDef.name = humanName("upper_left_arm")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)

        if colorize {
            shapeDef.material.customColor = shirtColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.125 * s), center2: b2Vec2(x: 0.0, y: 0.125 * s), radius: 0.035 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.35 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.1 * B2_PI
        jointDef.upperAngle = 0.8 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    // lower left arm
    do {
        let b = bone_lowerLeftArm
        human.bones[b].parentIndex = Int32(bone_upperLeftArm)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.975 * s))
        bodyDef.linearDamping = 0.1
        bodyDef.name = humanName("lower_left_arm")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 0.1

        if colorize {
            shapeDef.material.customColor = skinColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.125 * s), center2: b2Vec2(x: 0.0, y: 0.125 * s), radius: 0.03 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.1 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameA.q = b2MakeRot(0.25 * B2_PI)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.2 * B2_PI
        jointDef.upperAngle = 0.3 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    // upper right arm
    do {
        let b = bone_upperRightArm
        human.bones[b].parentIndex = Int32(bone_torso)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.225 * s))
        bodyDef.linearDamping = 0.0
        bodyDef.name = humanName("upper_right_arm")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 0.5

        if colorize {
            shapeDef.material.customColor = shirtColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.125 * s), center2: b2Vec2(x: 0.0, y: 0.125 * s), radius: 0.035 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.35 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.1 * B2_PI
        jointDef.upperAngle = 0.8 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    // lower right arm
    do {
        let b = bone_lowerRightArm
        human.bones[b].parentIndex = Int32(bone_upperRightArm)

        bodyDef.position = b2OffsetPos(position, b2Vec2(x: 0.0, y: 0.975 * s))
        bodyDef.linearDamping = 0.1
        bodyDef.name = humanName("lower_right_arm")

        human.bones[b].bodyId = b2CreateBody(worldId, bodyDef)
        human.bones[b].frictionScale = 0.1

        if colorize {
            shapeDef.material.customColor = skinColor.rawValue
        }

        let capsule = b2Capsule(center1: b2Vec2(x: 0.0, y: -0.125 * s), center2: b2Vec2(x: 0.0, y: 0.125 * s), radius: 0.03 * s)
        _ = b2CreateCapsuleShape(human.bones[b].bodyId, shapeDef, capsule)

        let pivot = b2OffsetPos(position, b2Vec2(x: 0.0, y: 1.1 * s))
        var jointDef = b2DefaultRevoluteJointDef()
        jointDef.base.bodyIdA = human.bones[Int(human.bones[b].parentIndex)].bodyId
        jointDef.base.bodyIdB = human.bones[b].bodyId
        jointDef.base.localFrameA.p = b2Body_GetLocalPoint(jointDef.base.bodyIdA, pivot)
        jointDef.base.localFrameA.q = b2MakeRot(0.25 * B2_PI)
        jointDef.base.localFrameB.p = b2Body_GetLocalPoint(jointDef.base.bodyIdB, pivot)
        jointDef.enableLimit = enableLimit
        jointDef.lowerAngle = -0.2 * B2_PI
        jointDef.upperAngle = 0.3 * B2_PI
        jointDef.enableMotor = enableMotor
        jointDef.maxMotorTorque = human.bones[b].frictionScale * maxTorque
        jointDef.enableSpring = hertz > 0.0
        jointDef.hertz = hertz
        jointDef.dampingRatio = dampingRatio
        jointDef.base.drawScale = drawSize

        human.bones[b].jointId = b2CreateRevoluteJoint(worldId, jointDef)
    }

    human.isSpawned = true
}

// MARK: DestroyHuman

func DestroyHuman(_ human: inout Human) {
    assert(human.isSpawned == true)

    for i in 0..<bone_count {
        if B2_IS_NULL(human.bones[i].jointId) {
            continue
        }

        b2DestroyJoint(human.bones[i].jointId)
        human.bones[i].jointId = b2_nullJointId
    }

    for i in 0..<bone_count {
        if B2_IS_NULL(human.bones[i].bodyId) {
            continue
        }

        b2DestroyBody(human.bones[i].bodyId)
        human.bones[i].bodyId = b2_nullBodyId
    }

    human.isSpawned = false
}
