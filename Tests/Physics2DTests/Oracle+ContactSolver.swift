//
//  Oracle+ContactSolver.swift
//  Physics2DTests
//
//  The world step, for the contact solver tests: `BodyAPI` (Oracle+Body.swift)
//  and `b2World_Step`, through Physics2D (`Ours`) and Box2D's C library
//  (`Theirs`). Only Box2D's exported functions are called.
//

import CBox2D
import Physics2D

/// The body API and a world step.
protocol StepAPI: BodyAPI {
    static func step(_ worldId: Physics2D.b2WorldId, _ timeStep: Float, _ subStepCount: Int32)
}

extension Theirs: StepAPI {
    static func step(_ worldId: Physics2D.b2WorldId, _ timeStep: Float, _ subStepCount: Int32) {
        CBox2D.b2World_Step(reinterpret(worldId), timeStep, subStepCount)
    }
}

extension Ours: StepAPI {
    static func step(_ worldId: Physics2D.b2WorldId, _ timeStep: Float, _ subStepCount: Int32) {
        Physics2D.b2World_Step(worldId, timeStep, subStepCount)
    }
}
