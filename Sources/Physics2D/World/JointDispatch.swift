//
//  JointDispatch.swift
//  Physics2D
//
//  Box2D's joint.c, the part that dispatches into the per-type joint
//  files: the solver stages, the constraint force and torque, and joint
//  drawing. The generic part of joint.c is in Joint.swift.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

private func b2GetJointConstraintForce(_ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>) -> b2Vec2 {
    let base = b2GetJointSim(world, joint)

    switch joint.pointee.type {
    case b2_distanceJoint:
        return b2GetDistanceJointForce(world, base)

    case b2_motorJoint:
        return b2GetMotorJointForce(world, base)

    case b2_moverJoint:
        return b2GetMoverJointForce(world, base)

    case b2_filterJoint:
        return b2Vec2_zero

    case b2_pogoJoint:
        return b2GetPogoJointForce(world, base)

    case b2_prismaticJoint:
        return b2GetPrismaticJointForce(world, base)

    case b2_revoluteJoint:
        return b2GetRevoluteJointForce(world, base)

    case b2_weldJoint:
        return b2GetWeldJointForce(world, base)

    case b2_wheelJoint:
        return b2GetWheelJointForce(world, base)

    default:
        B2_ASSERT(false)
        return b2Vec2_zero
    }
}

private func b2GetJointConstraintTorque(_ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>) -> Float {
    let base = b2GetJointSim(world, joint)

    switch joint.pointee.type {
    case b2_distanceJoint:
        return 0.0

    case b2_motorJoint:
        return b2GetMotorJointTorque(world, base)

    case b2_filterJoint:
        return 0.0

    case b2_prismaticJoint:
        return b2GetPrismaticJointTorque(world, base)

    case b2_revoluteJoint:
        return b2GetRevoluteJointTorque(world, base)

    case b2_weldJoint:
        return b2GetWeldJointTorque(world, base)

    case b2_wheelJoint:
        return b2GetWheelJointTorque(world, base)

    default:
        B2_ASSERT(false)
        return 0.0
    }
}

/// Get the current constraint force for this joint. Usually in Newtons.
public func b2Joint_GetConstraintForce(_ jointId: b2JointId) -> b2Vec2 {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    return b2GetJointConstraintForce(world, joint)
}

/// Get the current constraint torque for this joint. Usually in Newton * meters.
public func b2Joint_GetConstraintTorque(_ jointId: b2JointId) -> Float {
    let world = b2GetWorld(Int32(jointId.world0))
    let joint = b2GetJointFullId(world, jointId)
    return b2GetJointConstraintTorque(world, joint)
}

func b2PrepareJoint(_ joint: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    // Clamp joint hertz based on the time step to reduce jitter.
    let hertz = b2MinFloat(joint.pointee.constraintHertz, 0.25 * context.pointee.inv_h)
    joint.pointee.constraintSoftness = b2MakeSoft(hertz, joint.pointee.constraintDampingRatio, context.pointee.h)

    switch joint.pointee.type {
    case b2_distanceJoint:
        b2PrepareDistanceJoint(joint, context)

    case b2_motorJoint:
        b2PrepareMotorJoint(joint, context)

    case b2_moverJoint:
        b2PrepareMoverJoint(joint, context)

    case b2_filterJoint:
        break

    case b2_pogoJoint:
        b2PreparePogoJoint(joint, context)

    case b2_prismaticJoint:
        b2PreparePrismaticJoint(joint, context)

    case b2_revoluteJoint:
        b2PrepareRevoluteJoint(joint, context)

    case b2_weldJoint:
        b2PrepareWeldJoint(joint, context)

    case b2_wheelJoint:
        b2PrepareWheelJoint(joint, context)

    default:
        B2_ASSERT(false)
    }
}

func b2WarmStartJoint(_ joint: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) {
    switch joint.pointee.type {
    case b2_distanceJoint:
        b2WarmStartDistanceJoint(joint, context)

    case b2_motorJoint:
        b2WarmStartMotorJoint(joint, context)

    case b2_moverJoint:
        b2WarmStartMoverJoint(joint, context)

    case b2_filterJoint:
        break

    case b2_pogoJoint:
        b2WarmStartPogoJoint(joint, context)

    case b2_prismaticJoint:
        b2WarmStartPrismaticJoint(joint, context)

    case b2_revoluteJoint:
        b2WarmStartRevoluteJoint(joint, context)

    case b2_weldJoint:
        b2WarmStartWeldJoint(joint, context)

    case b2_wheelJoint:
        b2WarmStartWheelJoint(joint, context)

    default:
        B2_ASSERT(false)
    }
}

func b2SolveJoint(_ joint: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool) {
    switch joint.pointee.type {
    case b2_distanceJoint:
        b2SolveDistanceJoint(joint, context, useBias)

    case b2_motorJoint:
        b2SolveMotorJoint(joint, context)

    case b2_moverJoint:
        b2SolveMoverJoint(joint, context)

    case b2_filterJoint:
        break

    case b2_pogoJoint:
        b2SolvePogoJoint(joint, context, useBias)

    case b2_prismaticJoint:
        b2SolvePrismaticJoint(joint, context, useBias)

    case b2_revoluteJoint:
        b2SolveRevoluteJoint(joint, context, useBias)

    case b2_weldJoint:
        b2SolveWeldJoint(joint, context, useBias)

    case b2_wheelJoint:
        b2SolveWheelJoint(joint, context, useBias)

    default:
        B2_ASSERT(false)
    }
}

func b2PrepareJoints_Overflow(_ context: UnsafeMutablePointer<b2StepContext>) {
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let joints = color.pointee.jointSims.data
    let jointCount = color.pointee.jointSims.count

    var i: Int32 = 0
    while i < jointCount {
        let joint = joints! + i
        b2PrepareJoint(joint, context)
        i += 1
    }
}

func b2WarmStartJoints_Overflow(_ context: UnsafeMutablePointer<b2StepContext>) {
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let joints = color.pointee.jointSims.data
    let jointCount = color.pointee.jointSims.count

    var i: Int32 = 0
    while i < jointCount {
        let joint = joints! + i
        b2WarmStartJoint(joint, context)
        i += 1
    }
}

func b2SolveJoints_Overflow(_ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool) {
    let graph = context.pointee.graph!
    let color = b2Address(of: &graph.pointee.colors).base + B2_OVERFLOW_INDEX
    let joints = color.pointee.jointSims.data
    let jointCount = color.pointee.jointSims.count

    var i: Int32 = 0
    while i < jointCount {
        let joint = joints! + i
        b2SolveJoint(joint, context, useBias)
        i += 1
    }
}

func b2PrepareJointsTask(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    let spans = context.pointee.jointPrepareSpans!

    var index = block.startIndex
    let endIndex = block.startIndex + Int32(block.count)

    // Find color for start index. Linear search but fast.
    var colorIndex: Int32 = 0
    while spans[colorIndex + 1].start <= index {
        colorIndex += 1
    }

    // Loop over block
    while index < endIndex {
        let colorStart = spans[colorIndex].start
        let colorEndIndex = b2MinInt(spans[colorIndex + 1].start, endIndex)
        let joints = spans[colorIndex].joints

        // Loop over color
        while index < colorEndIndex {
            B2_ASSERT(0 <= index - colorStart && index - colorStart < spans[colorIndex].count)
            let joint = joints! + (index - colorStart)
            b2PrepareJoint(joint, context)
            index += 1
        }

        // Advance to next color
        colorIndex += 1
    }
}

func b2WarmStartJointsTask(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) {
    let color = b2Address(of: &context.pointee.graph!.pointee.colors).base + Int32(block.colorIndex)
    let joints = color.pointee.jointSims.data

    var i = block.startIndex
    while i < block.startIndex + Int32(block.count) {
        let joint = joints! + i
        b2WarmStartJoint(joint, context)
        i += 1
    }
}

func b2SolveJointsTask(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool, _ workerIndex: Int32) {
    let color = b2Address(of: &context.pointee.graph!.pointee.colors).base + Int32(block.colorIndex)
    let joints = color.pointee.jointSims.data

    B2_ASSERT(0 <= block.startIndex && block.startIndex + Int32(block.count) <= color.pointee.jointSims.count)

    let jointStateBitSet = b2Address(of: &context.pointee.world!.pointee.taskContexts.data![workerIndex].jointStateBitSet)

    var i = block.startIndex
    while i < block.startIndex + Int32(block.count) {
        let joint = joints! + i
        b2SolveJoint(joint, context, useBias)

        if useBias && (joint.pointee.forceThreshold < FLT_MAX || joint.pointee.torqueThreshold < FLT_MAX) &&
            b2GetBit(jointStateBitSet.pointee, joint.pointee.jointId) == false
        {
            var force: Float = 0
            var torque: Float = 0
            b2GetJointReaction(joint, context.pointee.inv_h, &force, &torque)

            // Check thresholds. A zero threshold means all awake joints get reported.
            if force >= joint.pointee.forceThreshold || torque >= joint.pointee.torqueThreshold {
                // Flag this joint for processing.
                b2SetBit(&jointStateBitSet.pointee, joint.pointee.jointId)
            }
        }

        i += 1
    }
}

func b2DrawJoint(_ draw: UnsafeMutablePointer<b2DebugDraw>, _ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>) {
    let bodyA = b2Array_Get(world.pointee.bodies, joint.pointee.edges[0].bodyId)
    let bodyB = b2Array_Get(world.pointee.bodies, joint.pointee.edges[1].bodyId)
    if bodyA.pointee.setIndex == b2_disabledSet || bodyB.pointee.setIndex == b2_disabledSet {
        return
    }

    let jointSim = b2GetJointSim(world, joint)

    let xfA = b2GetBodyTransformQuick(world, bodyA)
    let xfB = b2GetBodyTransformQuick(world, bodyB)

    let pA = b2TransformWorldPoint(xfA, jointSim.pointee.localFrameA.p)
    let pB = b2TransformWorldPoint(xfB, jointSim.pointee.localFrameB.p)

    let scale = b2MaxFloat(0.0001, draw.pointee.jointScale * joint.pointee.drawScale)

    switch joint.pointee.type {
    case b2_distanceJoint:
        b2DrawDistanceJoint(draw, jointSim, xfA, xfB)

    case b2_filterJoint:
        draw.pointee.DrawPointFcn!(pA, 8.0, b2_colorLightSkyBlue, draw.pointee.context)
        draw.pointee.DrawPointFcn!(pB, 8.0, b2_colorLightSkyBlue, draw.pointee.context)
        if draw.pointee.drawJointExtras {
            draw.pointee.DrawLineFcn!(pA, pB, b2_colorGold, draw.pointee.context)
        }

    case b2_motorJoint:
        draw.pointee.DrawPointFcn!(pA, 8.0, b2_colorYellowGreen, draw.pointee.context)
        draw.pointee.DrawPointFcn!(pB, 8.0, b2_colorPlum, draw.pointee.context)
        if draw.pointee.drawJointExtras {
            draw.pointee.DrawLineFcn!(pA, pB, b2_colorLightGray, draw.pointee.context)
        }

    case b2_moverJoint:
        draw.pointee.DrawPointFcn!(pB, 8.0, b2_colorPlum, draw.pointee.context)

    case b2_pogoJoint:
        draw.pointee.DrawLineFcn!(pA, pB, b2_colorLightGray, draw.pointee.context)

    case b2_prismaticJoint:
        b2DrawPrismaticJoint(draw, jointSim, xfA, xfB, scale)

    case b2_revoluteJoint:
        b2DrawRevoluteJoint(draw, jointSim, xfA, xfB, scale)

    case b2_weldJoint:
        b2DrawWeldJoint(draw, jointSim, xfA, xfB, scale)

    case b2_wheelJoint:
        b2DrawWheelJoint(draw, jointSim, xfA, xfB, scale)

    default:
        break
    }

    if draw.pointee.drawGraphColors {
        let colorIndex = joint.pointee.colorIndex
        if colorIndex != B2_NULL_INDEX {
            let p = b2LerpPos(pA, pB, 0.5)
            draw.pointee.DrawPointFcn!(p, 5.0, b2GetGraphColor(colorIndex), draw.pointee.context)
        }
    }

    if draw.pointee.drawJointExtras {
        let force = b2GetJointConstraintForce(world, joint)
        let torque = b2GetJointConstraintTorque(world, joint)
        let p = b2LerpPos(pA, pB, 0.5)

        draw.pointee.DrawLineFcn!(p, b2OffsetPos(p, b2MulSV(0.001, force)), b2_colorAzure, draw.pointee.context)

        b2DrawFormat(64) { buffer in
            // snprintf( buffer, 64, "f = [%g, %g], t = %g", force.x, force.y, torque )
            buffer.append("f = [")
            buffer.appendGeneral(force.x)
            buffer.append(", ")
            buffer.appendGeneral(force.y)
            buffer.append("], t = ")
            buffer.appendGeneral(torque)
            draw.pointee.DrawStringFcn!(p, buffer.string, b2_colorAzure, draw.pointee.context)
        }
    }
}
