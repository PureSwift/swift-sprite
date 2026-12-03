//
//  Oracle+Step.swift
//  Physics2DTests
//
//  Box2D's step (`b2World_Step`) and what the step and determinism tests
//  read back after it: body state, contact data and the step's events,
//  over Physics2D's types. Kept in `C.Step` so the names stay apart from
//  the other oracle files'.
//

import CBox2D
import Physics2D

extension C {

    enum Step {

        // MARK: Building

        static func b2CreateRevoluteJoint(_ worldId: Physics2D.b2WorldId, _ def: Physics2D.b2RevoluteJointDef) -> Physics2D.b2JointId {
            withPointer(def, CBox2D.b2RevoluteJointDef.self) { reinterpret(CBox2D.b2CreateRevoluteJoint(reinterpret(worldId), $0)) }
        }

        static func b2Body_SetLinearVelocity(_ bodyId: Physics2D.b2BodyId, _ v: Physics2D.b2Vec2) {
            CBox2D.b2Body_SetLinearVelocity(reinterpret(bodyId), reinterpret(v))
        }

        static func b2Body_SetAngularVelocity(_ bodyId: Physics2D.b2BodyId, _ w: Float) {
            CBox2D.b2Body_SetAngularVelocity(reinterpret(bodyId), w)
        }

        static func b2Body_SetAwake(_ bodyId: Physics2D.b2BodyId, _ awake: Bool) {
            CBox2D.b2Body_SetAwake(reinterpret(bodyId), awake)
        }

        static func b2Body_ApplyLinearImpulseToCenter(_ bodyId: Physics2D.b2BodyId, _ impulse: Physics2D.b2Vec2, _ wake: Bool) {
            CBox2D.b2Body_ApplyLinearImpulseToCenter(reinterpret(bodyId), reinterpret(impulse), wake)
        }

        // MARK: Stepping

        static func b2World_Step(_ worldId: Physics2D.b2WorldId, _ timeStep: Float, _ subStepCount: Int32) {
            CBox2D.b2World_Step(reinterpret(worldId), timeStep, subStepCount)
        }

        // MARK: Reading

        static func b2Body_GetTransform(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2WorldTransform {
            reinterpret(CBox2D.b2Body_GetTransform(reinterpret(bodyId)))
        }

        static func b2Body_GetLinearVelocity(_ bodyId: Physics2D.b2BodyId) -> Physics2D.b2Vec2 {
            reinterpret(CBox2D.b2Body_GetLinearVelocity(reinterpret(bodyId)))
        }

        static func b2Body_GetAngularVelocity(_ bodyId: Physics2D.b2BodyId) -> Float {
            CBox2D.b2Body_GetAngularVelocity(reinterpret(bodyId))
        }

        static func b2Body_IsAwake(_ bodyId: Physics2D.b2BodyId) -> Bool {
            CBox2D.b2Body_IsAwake(reinterpret(bodyId))
        }

        /// `b2Body_GetContactData` into an array of its full capacity.
        static func b2Body_GetContactData(_ bodyId: Physics2D.b2BodyId) -> [Physics2D.b2ContactData] {
            let capacity = CBox2D.b2Body_GetContactCapacity(reinterpret(bodyId))
            if capacity == 0 {
                return []
            }
            var data = [CBox2D.b2ContactData](repeating: CBox2D.b2ContactData(), count: Int(capacity))
            let count = CBox2D.b2Body_GetContactData(reinterpret(bodyId), &data, capacity)
            return data.prefix(Int(count)).map { reinterpret($0) }
        }

        static func b2World_GetBodyEvents(_ worldId: Physics2D.b2WorldId) -> [Physics2D.b2BodyMoveEvent] {
            let events = CBox2D.b2World_GetBodyEvents(reinterpret(worldId))
            return UnsafeBufferPointer(start: events.moveEvents, count: Int(events.moveCount)).map { reinterpret($0) }
        }

        static func b2World_GetContactEvents(_ worldId: Physics2D.b2WorldId)
            -> (begin: [Physics2D.b2ContactBeginTouchEvent], end: [Physics2D.b2ContactEndTouchEvent], hit: [Physics2D.b2ContactHitEvent]) {
            let events = CBox2D.b2World_GetContactEvents(reinterpret(worldId))
            return (
                UnsafeBufferPointer(start: events.beginEvents, count: Int(events.beginCount)).map { reinterpret($0) },
                UnsafeBufferPointer(start: events.endEvents, count: Int(events.endCount)).map { reinterpret($0) },
                UnsafeBufferPointer(start: events.hitEvents, count: Int(events.hitCount)).map { reinterpret($0) }
            )
        }

        static func b2World_GetSensorEvents(_ worldId: Physics2D.b2WorldId)
            -> (begin: [Physics2D.b2SensorBeginTouchEvent], end: [Physics2D.b2SensorEndTouchEvent]) {
            let events = CBox2D.b2World_GetSensorEvents(reinterpret(worldId))
            return (
                UnsafeBufferPointer(start: events.beginEvents, count: Int(events.beginCount)).map { reinterpret($0) },
                UnsafeBufferPointer(start: events.endEvents, count: Int(events.endCount)).map { reinterpret($0) }
            )
        }

        static func b2World_GetCounters(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2Counters {
            reinterpret(CBox2D.b2World_GetCounters(reinterpret(worldId)))
        }

        static func b2World_GetMaxCapacity(_ worldId: Physics2D.b2WorldId) -> Physics2D.b2Capacity {
            reinterpret(CBox2D.b2World_GetMaxCapacity(reinterpret(worldId)))
        }

        static func b2World_GetAwakeBodyCount(_ worldId: Physics2D.b2WorldId) -> Int32 {
            CBox2D.b2World_GetAwakeBodyCount(reinterpret(worldId))
        }
    }
}
