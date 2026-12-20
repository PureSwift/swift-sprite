//
//  ParticleBuffer.swift
//  SpriteCore
//

/// Structure-of-arrays particle storage: each attribute is a contiguous array.
///
/// Dead particles are swap-removed, so indices are not stable across updates.
public struct ParticleBuffer: Sendable {

    public var position: [Vector2] = []
    public var velocity: [Vector2] = []
    public var age: [Float] = []
    public var lifetime: [Float] = []
    public var rotation: [Float] = []
    public var rotationSpeed: [Float] = []
    public var scale: [Float] = []
    public var scaleSpeed: [Float] = []
    public var alpha: [Float] = []
    public var alphaSpeed: [Float] = []
    public var colorBlendFactor: [Float] = []
    public var colorBlendFactorSpeed: [Float] = []
    /// Starting color and its change per second, channel by channel.
    public var color: [Color] = []
    public var colorSpeed: [Color] = []
    /// Depth offset from the emitter and its change per second.
    public var z: [Float] = []
    public var zSpeed: [Float] = []
    /// Birth order across the emitter's life, which stays with a particle as indices change.
    public var serial: [Int] = []

    public init() {}

    public var count: Int {
        position.count
    }

    mutating func reserveCapacity(_ capacity: Int) {
        position.reserveCapacity(capacity)
        velocity.reserveCapacity(capacity)
        age.reserveCapacity(capacity)
        lifetime.reserveCapacity(capacity)
        rotation.reserveCapacity(capacity)
        rotationSpeed.reserveCapacity(capacity)
        scale.reserveCapacity(capacity)
        scaleSpeed.reserveCapacity(capacity)
        alpha.reserveCapacity(capacity)
        alphaSpeed.reserveCapacity(capacity)
        colorBlendFactor.reserveCapacity(capacity)
        colorBlendFactorSpeed.reserveCapacity(capacity)
        color.reserveCapacity(capacity)
        colorSpeed.reserveCapacity(capacity)
        z.reserveCapacity(capacity)
        zSpeed.reserveCapacity(capacity)
        serial.reserveCapacity(capacity)
    }

    mutating func append(
        position: Vector2,
        velocity: Vector2,
        age: Float,
        lifetime: Float,
        rotation: Float,
        rotationSpeed: Float,
        scale: Float,
        scaleSpeed: Float,
        alpha: Float,
        alphaSpeed: Float,
        colorBlendFactor: Float,
        colorBlendFactorSpeed: Float = 0,
        color: Color = .white,
        colorSpeed: Color = Color(red: 0, green: 0, blue: 0, alpha: 0),
        z: Float = 0,
        zSpeed: Float = 0,
        serial: Int = 0
    ) {
        self.position.append(position)
        self.velocity.append(velocity)
        self.age.append(age)
        self.lifetime.append(lifetime)
        self.rotation.append(rotation)
        self.rotationSpeed.append(rotationSpeed)
        self.scale.append(scale)
        self.scaleSpeed.append(scaleSpeed)
        self.alpha.append(alpha)
        self.alphaSpeed.append(alphaSpeed)
        self.colorBlendFactor.append(colorBlendFactor)
        self.colorBlendFactorSpeed.append(colorBlendFactorSpeed)
        self.color.append(color)
        self.colorSpeed.append(colorSpeed)
        self.z.append(z)
        self.zSpeed.append(zSpeed)
        self.serial.append(serial)
    }

    /// Removes a particle by moving the last particle into its slot.
    mutating func swapRemove(at index: Int) {
        position.swapAt(index, position.count - 1); position.removeLast()
        velocity.swapAt(index, velocity.count - 1); velocity.removeLast()
        age.swapAt(index, age.count - 1); age.removeLast()
        lifetime.swapAt(index, lifetime.count - 1); lifetime.removeLast()
        rotation.swapAt(index, rotation.count - 1); rotation.removeLast()
        rotationSpeed.swapAt(index, rotationSpeed.count - 1); rotationSpeed.removeLast()
        scale.swapAt(index, scale.count - 1); scale.removeLast()
        scaleSpeed.swapAt(index, scaleSpeed.count - 1); scaleSpeed.removeLast()
        alpha.swapAt(index, alpha.count - 1); alpha.removeLast()
        alphaSpeed.swapAt(index, alphaSpeed.count - 1); alphaSpeed.removeLast()
        colorBlendFactor.swapAt(index, colorBlendFactor.count - 1); colorBlendFactor.removeLast()
        colorBlendFactorSpeed.swapAt(index, colorBlendFactorSpeed.count - 1); colorBlendFactorSpeed.removeLast()
        color.swapAt(index, color.count - 1); color.removeLast()
        colorSpeed.swapAt(index, colorSpeed.count - 1); colorSpeed.removeLast()
        z.swapAt(index, z.count - 1); z.removeLast()
        zSpeed.swapAt(index, zSpeed.count - 1); zSpeed.removeLast()
        serial.swapAt(index, serial.count - 1); serial.removeLast()
    }

    mutating func removeAll() {
        self = ParticleBuffer()
    }

    /// Ages and moves the particles, removing expired ones; `acceleration` gives each particle's
    /// from its position and velocity.
    mutating func update(dt: Float, acceleration: (Vector2, Vector2) -> Vector2) {
        var i = 0
        while i < count {
            age[i] += dt
            if age[i] >= lifetime[i] {
                swapRemove(at: i)
                continue
            }
            velocity[i] += acceleration(position[i], velocity[i]) * dt
            position[i] += velocity[i] * dt
            rotation[i] += rotationSpeed[i] * dt
            scale[i] += scaleSpeed[i] * dt
            alpha[i] += alphaSpeed[i] * dt
            colorBlendFactor[i] += colorBlendFactorSpeed[i] * dt
            z[i] += zSpeed[i] * dt
            let change = colorSpeed[i]
            color[i] = Color(red: color[i].red + change.red * dt, green: color[i].green + change.green * dt,
                             blue: color[i].blue + change.blue * dt, alpha: color[i].alpha + change.alpha * dt)
            i += 1
        }
    }
}
