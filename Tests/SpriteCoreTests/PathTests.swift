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

    @Test func joinsFillCornersAsSpriteKitDoes() {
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
        // A miter reaching farther than the limit times the width is cut off flat there: here
        // 2 points from the corner, short of the tip at 2√2, cutting off a right triangle.
        let cut = 2 * Float(2).squareRoot() - 2
        #expect(abs(area(path.strokePolygons(lineWidth: 4, join: .miter, miterLimit: 0.5)) - (segments + 4 - cut * cut)) < 1e-3)
        // It never stops short of the bevel, and a long enough limit leaves the whole miter.
        #expect(abs(area(path.strokePolygons(lineWidth: 4, join: .miter, miterLimit: 0)) - (segments + 2)) < 1e-3)
        #expect(abs(area(path.strokePolygons(lineWidth: 4, join: .miter, miterLimit: 0.71)) - (segments + 4)) < 1e-3)
    }

    @Test func fadingMitersAreCutWhereTheirSidesFade() {
        var path = Path()
        path.move(to: [0, 0])
        path.addLine(to: [10, 0])
        path.addLine(to: [10, 10])
        // The corner's outside is down and to the right; its cut, 2 points out, fades over the
        // same 0.8 points in and 0.4 points out as the sides.
        let (positions, coverage, _) = path.fadingStrokeTriangles(lineWidth: 4, inner: 1.2, outer: 2.4, join: .miter,
                                                               miterLimit: 0.5)
        let bisector = Vector2(1, -1) / Float(2).squareRoot()
        let reach = zip(positions, coverage).map { (($0.0 - [10, 0]) * bisector).sum() }
        #expect(abs((reach.max() ?? 0) - 2.4) < 1e-4)
        let whole = zip(reach, coverage).filter { $0.1 == 1 }.map(\.0)
        #expect(abs((whole.max() ?? 0) - 1.2) < 1e-4)
    }

    @Test func strokeCoordinatesRunAlongThePath() {
        var path = Path()
        path.move(to: [0, 0])
        path.addLine(to: [30, 0])
        path.addLine(to: [30, 20])
        let (positions, _, coordinates) = path.fadingStrokeTriangles(lineWidth: 10, inner: 5, outer: 5, cap: .square)
        for (position, coordinate) in zip(positions, coordinates) {
            if position.y < -1e-3 || (position.x < 25 && position.y > -5) {
                // Along the first segment, square cap included: right side y 0, left side y 1.
                #expect(abs(coordinate.x - position.x) < 1e-4 && abs(coordinate.y - (position.y + 5) / 10) < 1e-4)
            } else if position.y > 1e-3, position.x > 25 || position.y > 5 {
                // The second carries on the distance, and the corner's join takes 30 in a bevel.
                #expect(abs(coordinate.x - (30 + position.y)) < 1e-4 || abs(coordinate.x - 30) < 1e-4)
            }
        }
        // The square cap reaches half the width before the start.
        #expect(coordinates.map(\.x).min() == -5 && abs((coordinates.map(\.x).max() ?? 0) - 55) < 1e-4)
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
