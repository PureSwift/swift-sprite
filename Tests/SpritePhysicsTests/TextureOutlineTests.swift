//
//  TextureOutlineTests.swift
//  SpritePhysicsTests
//

import Testing
import SpriteCore
@testable import SpritePhysics

/// Expected values were measured with `SKPhysicsBody(texture:size:)` on the same images.
@Suite struct TextureOutlineTests {

    /// An image whose pixels are solid where `solid(x, y)` holds, with row zero at the top.
    func image(width: Int, height: Int, alpha: UInt8 = 255, _ solid: (Int, Int) -> Bool) -> PixelBuffer {
        var image = PixelBuffer(width: width, height: height)
        for y in 0 ..< height {
            for x in 0 ..< width where solid(x, y) {
                image.pixels.replaceSubrange((y * width + x) * 4 ..< (y * width + x) * 4 + 4, with: [255, 255, 255, alpha])
            }
        }
        return image
    }

    func polygons(_ shape: PhysicsShape?) -> [[Vector2]] {
        guard case let .compound(shapes) = shape else { return [] }
        return shapes.compactMap { if case let .polygon(points) = $0 { points } else { nil } }
    }

    func bounds(_ pieces: [[Vector2]]) -> Rect {
        let points = pieces.flatMap { $0 }
        let minX = points.map(\.x).min()!, maxX = points.map(\.x).max()!
        let minY = points.map(\.y).min()!, maxY = points.map(\.y).max()!
        return Rect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    func contains(_ polygon: [Vector2], _ point: Vector2) -> Bool {
        polygon.indices.allSatisfy { index in
            let a = polygon[index], b = polygon[(index + 1) % polygon.count]
            return cross(b - a, point - a) >= 0
        }
    }

    func isConvex(_ piece: [Vector2]) -> Bool {
        piece.indices.allSatisfy { index in
            let p = piece[(index + piece.count - 1) % piece.count], q = piece[index], r = piece[(index + 1) % piece.count]
            return cross(q - p, r - q) >= -1e-4
        }
    }

    @Test func tracesAnLShapeLikeSpriteKit() throws {
        // 64x48: a 20-pixel column on the left and an 18-row bar along the bottom. SpriteKit's
        // polygons span (-32, -24)–(31, 23) and cover 1655 square points.
        let lShape = image(width: 64, height: 48) { x, y in x < 20 || y >= 30 }
        let pieces = polygons(PhysicsShape(outlineOf: lShape))
        #expect(!pieces.isEmpty)
        for piece in pieces {
            #expect(piece.count >= 3 && piece.count <= 8)
            #expect(TextureOutline.signedArea(piece) > 0 && isConvex(piece))
        }
        #expect(bounds(pieces) == Rect(x: -32, y: -24, width: 63, height: 47))
        let body = try #require(PhysicsBody(outlineOf: lShape))
        #expect(abs(body.area - 1655) < 40)
        #expect(pieces.contains { contains($0, Vector2(-14, 21)) })
        #expect(!pieces.contains { contains($0, Vector2(20, 10)) })
    }

    @Test func scalesToTheRequestedSize() throws {
        // A 20x20 square is 361 square points in SpriteKit: its outline runs through pixel centers.
        let square = image(width: 20, height: 20) { _, _ in true }
        #expect(try #require(PhysicsBody(outlineOf: square)).area == 361)
        let pieces = polygons(PhysicsShape(outlineOf: square, size: [40, 10]))
        #expect(bounds(pieces) == Rect(x: -20, y: -5, width: 38, height: 9.5))
    }

    @Test func keepsTheLargestRegionAndFillsHoles() throws {
        // SpriteKit: two equal squares give one square's body, a ring the body of a full square,
        // and a 30x20 block beside a 10x10 one only the block's.
        let ring = image(width: 20, height: 20) { x, y in !(x >= 5 && x < 15 && y >= 5 && y < 15) }
        #expect(try #require(PhysicsBody(outlineOf: ring)).area == 361)
        let twoSquares = image(width: 60, height: 20) { x, _ in x < 20 || x >= 40 }
        #expect(try #require(PhysicsBody(outlineOf: twoSquares)).area == 361)
        let blockAndSquare = image(width: 60, height: 20) { x, y in x < 30 || (x >= 45 && y < 10) }
        #expect(try #require(PhysicsBody(outlineOf: blockAndSquare)).area == 29 * 19)
        // Regions touching only at a corner are separate.
        let diagonal = image(width: 6, height: 6) { x, y in (x < 3 && y < 3) || (x >= 3 && y >= 3) }
        #expect(try #require(PhysicsBody(outlineOf: diagonal)).area == 4)
    }

    @Test func honorsTheAlphaThreshold() {
        let faint = image(width: 8, height: 8, alpha: 100) { _, _ in true }
        #expect(PhysicsShape(outlineOf: faint) != nil)
        #expect(PhysicsShape(outlineOf: faint, alphaThreshold: 0.5) == nil)
        #expect(PhysicsShape(outlineOf: PixelBuffer(width: 8, height: 8)) == nil)
        #expect(PhysicsShape(outlineOf: PixelBuffer(width: 0, height: 0)) == nil)
        // A single pixel or a one-pixel line has no area between pixel centers.
        #expect(PhysicsShape(outlineOf: image(width: 8, height: 8) { x, _ in x == 3 }) == nil)
    }

    @Test func splitsCurvedOutlinesIntoConvexPieces() throws {
        let disc = image(width: 64, height: 64) { x, y in
            let dx = Float(x) - 31.5, dy = Float(y) - 31.5
            return dx * dx + dy * dy <= 30 * 30
        }
        let pieces = polygons(PhysicsShape(outlineOf: disc))
        #expect(pieces.count > 1)
        for piece in pieces {
            #expect(piece.count <= 8 && isConvex(piece))
        }
        let body = try #require(PhysicsBody(outlineOf: disc))
        #expect(abs(body.area - Float.pi * 29.5 * 29.5) < 60)
    }

    @Test func outlinedBodiesRestOnTheGround() throws {
        let world = PhysicsWorld()
        world.add(PhysicsBody(edgeLoopFrom: Rect(x: -500, y: 0, width: 1000, height: 1000)))
        let lShape = image(width: 64, height: 48) { x, y in x < 20 || y >= 30 }
        let body = try #require(PhysicsBody(outlineOf: lShape))
        body.position = [0, 100]
        world.add(body)
        for _ in 0 ..< 240 { world.step(1.0 / 60) }
        // The bar's bottom edge, 24 points below the center, rests on the ground.
        #expect(abs(body.position.y - 24) < 1.5)
        #expect(abs(body.rotation) < 0.01)
    }
}
