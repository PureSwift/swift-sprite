//
//  VelocityTextureFieldTests.swift
//  SpritePhysicsTests
//

import Testing
import Foundation
import SpriteCore
@testable import SpritePhysics

/// A field whose velocities come from a texture, as observed in SpriteKit.
@Suite struct VelocityTextureFieldTests {

    /// A texture of `width` by `height` texels, each given by `texel(column, row)`.
    func texture(_ width: Int, _ height: Int, _ texel: (Int, Int) -> (UInt8, UInt8)) -> PixelBuffer {
        var pixels = [UInt8]()
        for row in 0 ..< height {
            for column in 0 ..< width {
                let (r, g) = texel(column, row)
                pixels += [r, g, 128, 255]
            }
        }
        return PixelBuffer(width: width, height: height, pixels: pixels)
    }

    /// The velocity a body at `position` has after one step in the field.
    func velocity(_ field: PhysicsField, at position: Vector2 = .zero) -> Vector2 {
        let world = PhysicsWorld()
        world.gravity = .zero
        let body = PhysicsBody(circleOfRadius: 2)
        body.position = position
        body.linearDamping = 0
        body.collisionBitMask = .none
        world.add(body)
        world.fields = [field]
        world.step(1.0 / 60.0)
        return body.velocity
    }

    @Test func velocityTextureFieldReadsTheCenterTexel() {
        // Bytes 0, 64 and 255 give -1, -0.496 and 1.0079 meters per second, at 150 points each.
        let grid = texture(4, 4) { column, row in (UInt8(column * 64), UInt8(row * 64)) }
        let v = velocity(PhysicsField(kind: .velocityTexture(grid)))
        // The center texel of four by four is column 2, row 2, which is 128 in both channels.
        #expect(abs(v.x - 150 * (1.0 / 127)) < 0.01)
        #expect(abs(v.y - 150 * (1.0 / 127)) < 0.01)
    }

    @Test func velocityTextureFieldMapsBytesLinearly() {
        for (byte, expected) in [(0, -150.0), (64, -74.4), (192, 76.8), (255, 151.2)] as [(Int, Float)] {
            let grid = texture(2, 2) { _, _ in (UInt8(byte), 128) }
            let v = velocity(PhysicsField(kind: .velocityTexture(grid)))
            #expect(abs(v.x - expected) < 0.2)
        }
    }

    @Test func velocityTextureFieldIgnoresPositionAndSquaresStrength() {
        let grid = texture(2, 2) { _, _ in (192, 64) }
        var field = PhysicsField(kind: .velocityTexture(grid))
        let near = velocity(field)
        let far = velocity(field, at: [900, -700])
        #expect(near == far)
        #expect(abs(near.x - 76.8) < 0.2 && abs(near.y + 74.4) < 0.2)
        field.strength = 2
        #expect(abs(velocity(field).x - 307.1) < 0.5)
        field.strength = -2
        #expect(abs(velocity(field).x - 307.1) < 0.5)
        field.strength = 0.5
        #expect(abs(velocity(field).x - 19.2) < 0.2)
    }

    @Test func velocityTextureFieldGrowsWithTheArea() {
        // As SpriteKit gave it: a turn changes nothing, and the scales multiply the velocity by
        // their absolute product.
        let grid = texture(2, 2) { _, _ in (254, 127) }
        var field = PhysicsField(kind: .velocityTexture(grid))
        let plain = velocity(field)
        #expect(abs(plain.x - 150) < 0.2 && abs(plain.y) < 0.01)
        /// A turn by `angle` after scaling by `x` and `y`.
        func turned(_ angle: Float, x: Float, y: Float) -> Matrix3x3 {
            let (c, s) = (Float(cos(Double(angle))), Float(sin(Double(angle))))
            return Matrix3x3([c * x, s * x, 0], [-s * y, c * y, 0], [0, 0, 1])
        }
        field.transform = turned(.pi / 2, x: 1, y: 1)
        let quarter = velocity(field)
        #expect(abs(quarter.x - 150) < 0.2 && abs(quarter.y) < 0.01)
        for (x, y, factor) in [(2, 2, 4), (2, 1, 2), (-2, 1, 2), (0.5, 0.5, 0.25), (3, 3, 9)] as [(Float, Float, Float)] {
            field.transform = turned(.pi / 4, x: x, y: y)
            let v = velocity(field)
            #expect(abs(v.x - 150 * factor) < 0.2 * factor && abs(v.y) < 0.01 * factor, "scale \(x), \(y): \(v)")
        }
    }

    @Test func velocityTextureFieldSkipsParticlesAndSamples() {
        let grid = texture(2, 2) { _, _ in (255, 255) }
        let world = PhysicsWorld()
        world.fields = [PhysicsField(kind: .velocityTexture(grid))]
        #expect(world.sampleFields(at: .zero) == .zero)
        #expect(ParticleFields(world.fields, time: 0).isEmpty)
    }

    @Test func emptyVelocityTextureLeavesBodiesAlone() {
        let v = velocity(PhysicsField(kind: .velocityTexture(PixelBuffer(width: 0, height: 0, pixels: []))))
        #expect(v == .zero)
    }
}
