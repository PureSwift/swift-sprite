//
//  PathTests.swift
//  SpriteCoreTests
//

import Testing
@testable import SpriteCore

@Suite struct PathTests {

    @Test func flatteningKeepsSubpathsAndClosure() {
        var path = Path()
        path.addRect(Rect(x: 0, y: 0, width: 10, height: 5))
        path.move(to: [20, 0])
        path.addLine(to: [30, 0])
        let subpaths = path.flattened()
        #expect(subpaths.count == 2)
        #expect(subpaths[0].isClosed && subpaths[0].points.count == 4)
        #expect(!subpaths[1].isClosed)
    }

    @Test func curvesAreSubdividedToTheirEndpoints() throws {
        var path = Path()
        path.move(to: [0, 0])
        path.addQuadCurve(to: [10, 0], control: [5, 10])
        let points = try #require(path.flattened().first?.points)
        #expect(points.count > 4)
        #expect(points.last == Vector2(10, 0))
        // A quadratic's midpoint is halfway to the control point.
        #expect(abs(points.map(\.y).max()! - 5) < 0.1)
    }

    @Test func boundingBoxOfEllipse() {
        var path = Path()
        path.addEllipse(in: Rect(x: -10, y: -5, width: 20, height: 10))
        let box = path.boundingBox
        #expect(abs(box.width - 20) < 0.01 && abs(box.height - 10) < 0.01)
    }

    @Test func triangulationIsWindingIndependent() {
        let clockwise: [Vector2] = [[0, 0], [0, 10], [10, 10], [10, 0]]
        let triangles = Path.triangulate(clockwise)
        #expect(triangles.count == 2)
        #expect(triangles.reduce(0) { $0 + abs(ClipRegion.signedArea($1)) } == 100)
    }

    @Test func openStrokeHasButtCapsAndNoJoins() {
        var path = Path()
        path.move(to: [0, 0])
        path.addLine(to: [10, 0])
        let polygons = path.strokePolygons(lineWidth: 4)
        #expect(polygons.count == 1)
        #expect(abs(ClipRegion.signedArea(polygons[0])) == 40)
    }

    func area(_ polygons: [[Vector2]]) -> Float {
        polygons.reduce(0) { $0 + abs(ClipRegion.signedArea($1)) }
    }

    @Test func capsExtendOpenStrokes() {
        var path = Path()
        path.move(to: [0, 0])
        path.addLine(to: [10, 0])
        // Square caps reach half the width past each end; round caps add half a circle there.
        #expect(abs(area(path.strokePolygons(lineWidth: 4, cap: .square)) - 56) < 1e-3)
        let round = area(path.strokePolygons(lineWidth: 4, cap: .round))
        #expect(abs(round - (40 + 4 * .pi)) < 0.5)
        #expect(round < 40 + 4 * .pi)
    }

    @Test func joinsFillCornersAsCoreGraphicsDoes() {
        // A right angle: a bevel adds a triangle, a miter a square, a round join a quarter circle.
        var path = Path()
        path.move(to: [0, 0])
        path.addLine(to: [10, 0])
        path.addLine(to: [10, 10])
        let segments: Float = 2 * 4 * 10
        #expect(abs(area(path.strokePolygons(lineWidth: 4, join: .bevel)) - (segments + 2)) < 1e-3)
        #expect(abs(area(path.strokePolygons(lineWidth: 4, join: .miter)) - (segments + 4)) < 1e-3)
        let round = area(path.strokePolygons(lineWidth: 4, join: .round))
        #expect(round > segments + 2 && round < segments + .pi + 1e-3)
        // A miter longer than the limit allows is bevelled.
        #expect(abs(area(path.strokePolygons(lineWidth: 4, join: .miter, miterLimit: 1.2)) - (segments + 2)) < 1e-3)
    }

    @Test func clippingConvexPolygonsKeepsTheOverlap() {
        let square = ClipRegion(polygons: [[[0, 0], [10, 0], [10, 10], [0, 10]]])
        let other = ClipRegion(polygons: [[[5, 5], [15, 5], [15, 15], [5, 15]]])
        let overlap = square.intersection(with: other)
        #expect(overlap.polygons.count == 1)
        #expect(abs(ClipRegion.signedArea(overlap.polygons[0])) == 25)
        #expect(square.intersection(with: ClipRegion(polygons: [[[20, 20], [30, 20], [30, 30]]])).isEmpty)
    }
}
