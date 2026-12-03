//
//  SensorTypes.swift
//  Physics2D
//
//  The types of Box2D's sensor.h. The functions of sensor.c are in
//  Pending/Sensor.swift. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Used to track shapes that hit sensors using time of impact
struct b2SensorHit {
    var sensorId: Int32 = 0
    var visitorId: Int32 = 0
}

struct b2Visitor {
    var shapeId: Int32 = 0
    var generation: UInt16 = 0
}

struct b2Sensor {
    // todo find a way to pool these
    var hits = b2Array<b2Visitor>()
    var overlaps1 = b2Array<b2Visitor>()
    var overlaps2 = b2Array<b2Visitor>()
    var shapeId: Int32 = 0
}

struct b2SensorTaskContext {
    var eventBits = b2BitSet()
}
