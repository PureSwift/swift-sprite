//
//  JointTypes.swift
//  Physics2D
//
//  The types of Box2D's joint.h. The functions of joint.c are in
//  Pending/Joint.swift; the per-type joint files are phase 4's.
//  SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// A joint edge is used to connect bodies and joints together
/// in a joint graph where each body is a node and each joint
/// is an edge. A joint edge belongs to a doubly linked list
/// maintained in each attached body. Each joint has two joint
/// nodes, one for each attached body.
struct b2JointEdge {
    var bodyId: Int32 = 0
    var prevKey: Int32 = 0
    var nextKey: Int32 = 0
}

/// Map from b2JointId to b2Joint in the solver sets
struct b2Joint {
    var userData: UnsafeMutableRawPointer? = nil

    /// index of simulation set stored in b2World
    /// B2_NULL_INDEX when slot is free
    var setIndex: Int32 = 0

    /// index into the constraint graph color array, may be B2_NULL_INDEX for sleeping/disabled joints
    /// B2_NULL_INDEX when slot is free
    var colorIndex: Int32 = 0

    /// joint index within set or graph color
    /// B2_NULL_INDEX when slot is free
    var localIndex: Int32 = 0

    var edges = FixedArray2(repeating: b2JointEdge())

    var jointId: Int32 = 0
    var islandId: Int32 = 0

    /// Index into the island's joints array for O(1) swap-removal.
    /// B2_NULL_INDEX when not in an island.
    var islandIndex: Int32 = 0

    var drawScale: Float = 0

    var type = b2JointType(rawValue: 0)

    /// This is monotonically advanced when a body is allocated in this slot
    /// Used to check for invalid b2JointId
    var generation: UInt16 = 0

    var collideConnected: Bool = false
}

/// The pogo joint is a hybrid between a contact and a joint
struct b2PogoJoint {
    // Settings
    var normal = b2Vec2()
    var restLength: Float = 0
    var hertz: Float = 0
    var dampingRatio: Float = 0
    var maxTensionForce: Float = 0
    var maxCompressionForce: Float = 0

    // Runtime
    var impulse: Float = 0
    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var frameA = b2Transform()
    var frameB = b2Transform()
    var deltaCenter = b2Vec2()
    var linearMass: Float = 0
    var velocity: Float = 0
}

struct b2DistanceJoint {
    var length: Float = 0
    var hertz: Float = 0
    var dampingRatio: Float = 0
    var lowerSpringForce: Float = 0
    var upperSpringForce: Float = 0
    var minLength: Float = 0
    var maxLength: Float = 0

    var maxMotorForce: Float = 0
    var motorSpeed: Float = 0

    var impulse: Float = 0
    var lowerImpulse: Float = 0
    var upperImpulse: Float = 0
    var motorImpulse: Float = 0

    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var anchorA = b2Vec2()
    var anchorB = b2Vec2()
    var deltaCenter = b2Vec2()
    var distanceSoftness = b2Softness()
    var axialMass: Float = 0

    var enableSpring: Bool = false
    var enableLimit: Bool = false
    var enableMotor: Bool = false
}

struct b2MotorJoint {
    var linearVelocity = b2Vec2()
    var maxVelocityForce: Float = 0
    var angularVelocity: Float = 0
    var maxVelocityTorque: Float = 0
    var linearHertz: Float = 0
    var linearDampingRatio: Float = 0
    var maxSpringForce: Float = 0
    var angularHertz: Float = 0
    var angularDampingRatio: Float = 0
    var maxSpringTorque: Float = 0

    var linearVelocityImpulse = b2Vec2()
    var angularVelocityImpulse: Float = 0
    var linearSpringImpulse = b2Vec2()
    var angularSpringImpulse: Float = 0

    var linearSpring = b2Softness()
    var angularSpring = b2Softness()

    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var frameA = b2Transform()
    var frameB = b2Transform()
    var deltaCenter = b2Vec2()
    var linearMass = b2Mat22()
    var angularMass: Float = 0
}

struct b2MoverJoint {
    var linearVelocity = b2Vec2()
    var maxVelocityForce = b2Vec2()

    var linearVelocityImpulse = b2Vec2()

    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var frameA = b2Transform()
    var frameB = b2Transform()
    var linearMass: Float = 0
}

struct b2PrismaticJoint {
    var impulse = b2Vec2()
    var springImpulse: Float = 0
    var motorImpulse: Float = 0
    var lowerImpulse: Float = 0
    var upperImpulse: Float = 0
    var hertz: Float = 0
    var dampingRatio: Float = 0
    var targetTranslation: Float = 0
    var maxMotorForce: Float = 0
    var motorSpeed: Float = 0
    var lowerTranslation: Float = 0
    var upperTranslation: Float = 0

    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var frameA = b2Transform()
    var frameB = b2Transform()
    var deltaCenter = b2Vec2()
    var springSoftness = b2Softness()

    var enableSpring: Bool = false
    var enableLimit: Bool = false
    var enableMotor: Bool = false
}

struct b2RevoluteJoint {
    var linearImpulse = b2Vec2()
    var springImpulse: Float = 0
    var motorImpulse: Float = 0
    var lowerImpulse: Float = 0
    var upperImpulse: Float = 0
    var hertz: Float = 0
    var dampingRatio: Float = 0
    var targetAngle: Float = 0
    var maxMotorTorque: Float = 0
    var motorSpeed: Float = 0
    var lowerAngle: Float = 0
    var upperAngle: Float = 0

    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var frameA = b2Transform()
    var frameB = b2Transform()
    var deltaCenter = b2Vec2()
    var axialMass: Float = 0
    var springSoftness = b2Softness()

    var enableSpring: Bool = false
    var enableMotor: Bool = false
    var enableLimit: Bool = false
}

struct b2WeldJoint {
    var linearHertz: Float = 0
    var linearDampingRatio: Float = 0
    var angularHertz: Float = 0
    var angularDampingRatio: Float = 0

    var linearSpring = b2Softness()
    var angularSpring = b2Softness()
    var linearImpulse = b2Vec2()
    var angularImpulse: Float = 0

    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var frameA = b2Transform()
    var frameB = b2Transform()
    var deltaCenter = b2Vec2()
    var axialMass: Float = 0
}

struct b2WheelJoint {
    var perpImpulse: Float = 0
    var motorImpulse: Float = 0
    var springImpulse: Float = 0
    var lowerImpulse: Float = 0
    var upperImpulse: Float = 0
    var maxMotorTorque: Float = 0
    var motorSpeed: Float = 0
    var lowerTranslation: Float = 0
    var upperTranslation: Float = 0
    var hertz: Float = 0
    var dampingRatio: Float = 0

    var indexA: Int32 = 0
    var indexB: Int32 = 0
    var frameA = b2Transform()
    var frameB = b2Transform()
    var deltaCenter = b2Vec2()
    var perpMass: Float = 0
    var motorMass: Float = 0
    var axialMass: Float = 0
    var springSoftness = b2Softness()

    var enableSpring: Bool = false
    var enableMotor: Bool = false
    var enableLimit: Bool = false
}

/// The base joint class. Joints are used to constraint two bodies together in
/// various fashions. Some joints also feature limits and motors.
struct b2JointSim {
    var jointId: Int32 = 0

    var bodyIdA: Int32 = 0
    var bodyIdB: Int32 = 0

    var type = b2JointType(rawValue: 0)

    var localFrameA = b2Transform()
    var localFrameB = b2Transform()

    var invMassA: Float = 0, invMassB: Float = 0
    var invIA: Float = 0, invIB: Float = 0

    var constraintHertz: Float = 0
    var constraintDampingRatio: Float = 0

    var constraintSoftness = b2Softness()

    var forceThreshold: Float = 0
    var torqueThreshold: Float = 0

    /// C's anonymous union of the per-type joints, laid out as C's: the
    /// largest member, the motor joint, is stored, and the others are views
    /// of its first bytes. Writing one member overwrites the first bytes of
    /// the others, as in C. Reach a member in place, as C's
    /// `b2DistanceJoint* joint = &base->distanceJoint`, with the pointer
    /// accessors: `let joint = base.distanceJoint`.
    var motorJoint = b2MotorJoint()

    /// The union member `distanceJoint`.
    var distanceJoint: b2DistanceJoint {
        @inline(__always) get { withUnsafeBytes(of: motorJoint) { $0.load(as: b2DistanceJoint.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &motorJoint) { $0.storeBytes(of: newValue, as: b2DistanceJoint.self) } }
    }

    /// The union member `moverJoint`.
    var moverJoint: b2MoverJoint {
        @inline(__always) get { withUnsafeBytes(of: motorJoint) { $0.load(as: b2MoverJoint.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &motorJoint) { $0.storeBytes(of: newValue, as: b2MoverJoint.self) } }
    }

    /// The union member `pogoJoint`.
    var pogoJoint: b2PogoJoint {
        @inline(__always) get { withUnsafeBytes(of: motorJoint) { $0.load(as: b2PogoJoint.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &motorJoint) { $0.storeBytes(of: newValue, as: b2PogoJoint.self) } }
    }

    /// The union member `revoluteJoint`.
    var revoluteJoint: b2RevoluteJoint {
        @inline(__always) get { withUnsafeBytes(of: motorJoint) { $0.load(as: b2RevoluteJoint.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &motorJoint) { $0.storeBytes(of: newValue, as: b2RevoluteJoint.self) } }
    }

    /// The union member `prismaticJoint`.
    var prismaticJoint: b2PrismaticJoint {
        @inline(__always) get { withUnsafeBytes(of: motorJoint) { $0.load(as: b2PrismaticJoint.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &motorJoint) { $0.storeBytes(of: newValue, as: b2PrismaticJoint.self) } }
    }

    /// The union member `weldJoint`.
    var weldJoint: b2WeldJoint {
        @inline(__always) get { withUnsafeBytes(of: motorJoint) { $0.load(as: b2WeldJoint.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &motorJoint) { $0.storeBytes(of: newValue, as: b2WeldJoint.self) } }
    }

    /// The union member `wheelJoint`.
    var wheelJoint: b2WheelJoint {
        @inline(__always) get { withUnsafeBytes(of: motorJoint) { $0.load(as: b2WheelJoint.self) } }
        @inline(__always) set { withUnsafeMutableBytes(of: &motorJoint) { $0.storeBytes(of: newValue, as: b2WheelJoint.self) } }
    }
}

extension UnsafeMutablePointer where Pointee == b2JointSim {
    // C's `&base->distanceJoint` and the like: a union member in place.

    @inline(__always)
    var distanceJoint: UnsafeMutablePointer<b2DistanceJoint> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.motorJoint)).assumingMemoryBound(to: b2DistanceJoint.self)
    }

    @inline(__always)
    var motorJoint: UnsafeMutablePointer<b2MotorJoint> {
        b2Address(of: &pointee.motorJoint)
    }

    @inline(__always)
    var moverJoint: UnsafeMutablePointer<b2MoverJoint> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.motorJoint)).assumingMemoryBound(to: b2MoverJoint.self)
    }

    @inline(__always)
    var pogoJoint: UnsafeMutablePointer<b2PogoJoint> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.motorJoint)).assumingMemoryBound(to: b2PogoJoint.self)
    }

    @inline(__always)
    var revoluteJoint: UnsafeMutablePointer<b2RevoluteJoint> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.motorJoint)).assumingMemoryBound(to: b2RevoluteJoint.self)
    }

    @inline(__always)
    var prismaticJoint: UnsafeMutablePointer<b2PrismaticJoint> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.motorJoint)).assumingMemoryBound(to: b2PrismaticJoint.self)
    }

    @inline(__always)
    var weldJoint: UnsafeMutablePointer<b2WeldJoint> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.motorJoint)).assumingMemoryBound(to: b2WeldJoint.self)
    }

    @inline(__always)
    var wheelJoint: UnsafeMutablePointer<b2WheelJoint> {
        UnsafeMutableRawPointer(b2Address(of: &pointee.motorJoint)).assumingMemoryBound(to: b2WheelJoint.self)
    }
}
