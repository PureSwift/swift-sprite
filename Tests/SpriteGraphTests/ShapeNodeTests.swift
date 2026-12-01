//
//  ShapeNodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct ShapeNodeTests {

    private func triangleArea(_ frame: SpriteFrame) -> Float {
        var area: Float = 0
        for start in stride(from: 0, to: frame.indices.count, by: 3) {
            let p = (0 ..< 3).map { frame.vertices[Int(frame.indices[start + $0])].position }
            area += abs((p[1].x - p[0].x) * (p[2].y - p[0].y) - (p[1].y - p[0].y) * (p[2].x - p[0].x)) / 2
        }
        return area
    }

    private func frame(of shape: ShapeNode) -> SpriteFrame {
        let scene = Scene(size: [100, 100])
        shape.position = [50, 50]
        scene.addChild(shape)
        return scene.makeFrame(viewportSize: [100, 100])
    }

    @Test func rectangleFillCoversItsArea() {
        let shape = ShapeNode(rectOf: [30, 20])
        shape.fillColor = .red
        shape.lineWidth = 0
        #expect(abs(triangleArea(frame(of: shape)) - 600) < 0.01)
    }

    @Test func defaultFillIsClearSoOnlyTheStrokeDraws() {
        let shape = ShapeNode(rectOf: [30, 20])
        shape.lineWidth = 2
        let area = triangleArea(frame(of: shape))
        // Perimeter 100 at width 2, with bevel wedges overlapping the strip corners.
        #expect(area > 190 && area < 215)
    }

    @Test func concavePolygonFillsOnlyItsInterior() {
        var path = Path()
        // An L shape of area 3 * 100.
        for (index, point) in [Vector2(0, 0), [20, 0], [20, 10], [10, 10], [10, 20], [0, 20]].enumerated() {
            index == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        let shape = ShapeNode(path: path)
        shape.fillColor = .blue
        shape.lineWidth = 0
        #expect(abs(triangleArea(frame(of: shape)) - 300) < 0.01)
    }

    @Test func circleFillApproximatesPi() {
        let shape = ShapeNode(circleOfRadius: 20)
        shape.fillColor = .green
        shape.lineWidth = 0
        let expected = Float.pi * 400
        #expect(abs(triangleArea(frame(of: shape)) - expected) / expected < 0.01)
    }

    @Test func alphaAccumulatesFromParents() {
        let shape = ShapeNode(rectOf: [10, 10])
        shape.fillColor = .white
        shape.lineWidth = 0
        shape.alpha = 0.5
        #expect(frame(of: shape).vertices.allSatisfy { $0.color.alpha == 0.5 })
    }

    @Test func boundsCoverThePath() throws {
        let shape = ShapeNode(rectOf: [30, 20])
        let bounds = try #require(shape.localBounds)
        #expect(approx(bounds.size, [30, 20]))
    }

    @Test func cropNodeClipsShapes() throws {
        let scene = Scene(size: [100, 100])
        let crop = CropNode()
        crop.position = [50, 50]
        crop.maskNode = Sprite(color: .white, size: [10, 10])
        let shape = ShapeNode(rectOf: [60, 60])
        shape.fillColor = .red
        shape.lineWidth = 0
        crop.addChild(shape)
        scene.addChild(crop)
        let area = triangleArea(scene.makeFrame(viewportSize: [100, 100]))
        #expect(abs(area - 100) < 0.01)
    }

    @Test func fillTexturesSpanThePathsBounds() {
        let texture = Texture(id: TextureID(rawValue: 4), textureSize: [16, 16])
        let shape = ShapeNode(rectOf: [40, 20])
        shape.fillColor = Color(red: 1, green: 0.5, blue: 0.5, alpha: 1)
        shape.fillTexture = texture
        shape.lineWidth = 0
        let frame = frame(of: shape)
        #expect(frame.batches.allSatisfy { $0.texture == texture.id })
        // The lower left corner of the path samples the bottom left of the texture, y down.
        let corner = frame.vertices.first { $0.position == [30, 60] }
        #expect(corner?.texCoord == [0, 1])
        #expect(corner?.color == shape.fillColor)
    }

    @Test func glowsFadeFromThePathAsSpriteKitsDo() {
        var path = Path()
        path.move(to: [0, -20])
        path.addLine(to: [0, 20])
        let shape = ShapeNode(path: path)
        shape.strokeColor = .white
        shape.lineWidth = 3
        shape.glowWidth = 8
        let frame = frame(of: shape)
        let xs = frame.vertices.map(\.position.x)
        // Full color to 0.8 points inside the line's edge, gone 0.4 points past the glow.
        #expect(abs((xs.max() ?? 0) - 59.9) < 1e-3 && abs((xs.min() ?? 0) - 40.1) < 1e-3)
        #expect(frame.vertices.filter { abs($0.position.x - 50.7) < 1e-3 }.allSatisfy { $0.color.alpha == 1 })
        #expect(frame.vertices.filter { abs($0.position.x - 59.9) < 1e-3 }.allSatisfy { $0.color.alpha == 0 })
    }

    @Test func roundCapsReachPastTheEnds() {
        var path = Path()
        path.move(to: [-10, 0])
        path.addLine(to: [10, 0])
        let shape = ShapeNode(path: path)
        shape.lineWidth = 6
        shape.lineCap = .round
        let xs = frame(of: shape).vertices.map(\.position.x)
        // The caps' arcs reach to within a few hundredths of the line's half width.
        #expect(abs((xs.max() ?? 0) - 63) < 0.2 && abs((xs.min() ?? 0) - 37) < 0.2)
    }
}
