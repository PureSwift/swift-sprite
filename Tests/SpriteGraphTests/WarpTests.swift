//
//  WarpTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct WarpTests {

    /// A 2x2 grid with its center point moved, as in the measurements of SpriteKit.
    static let bent: WarpGeometryGrid = {
        let identity = WarpGeometryGrid(columns: 2, rows: 2)
        var destinations = identity.destinationPositions
        destinations[4] = [0.7, 0.6]
        return identity.replacingDestinationPositions(destinations)!
    }()

    /// A 1x1 grid with its top right corner moved, as in the measurements of SpriteKit's actions.
    static func corner(_ point: Vector2) -> WarpGeometryGrid {
        var destinations = WarpGeometryGrid().destinationPositions
        destinations[3] = point
        return WarpGeometryGrid().replacingDestinationPositions(destinations)!
    }

    func near(_ a: Vector2?, _ b: Vector2) -> Bool {
        guard let a else { return false }
        return abs(a.x - b.x) < 1e-4 && abs(a.y - b.y) < 1e-4
    }

    @Test func gridsCheckTheirPointCounts() {
        let identity = WarpGeometryGrid(columns: 3, rows: 2)
        #expect(identity.vertexCount == 12)
        #expect(identity.sourcePositions[6] == [2.0 / 3, 0.5])
        #expect(identity.sourcePositions == identity.destinationPositions)
        #expect(WarpGeometryGrid(columns: 1, rows: 1, sourcePositions: [.zero], destinationPositions: [.zero]) == nil)
        #expect(identity.replacingDestinationPositions([.zero]) == nil)
        #expect(identity.interpolated(to: WarpGeometryGrid(), fraction: 0.5) == nil)
        let halfway = WarpGeometryGrid().interpolated(to: Self.corner([1.5, 1.2]), fraction: 0.5)
        #expect(near(halfway?.destinationPositions[3], [1.25, 1.1]))
    }

    @Test func cellsAreCutByTheSubdivisionLevel() {
        // Each cell is cut 2^level ways each way, at most 8, into two triangles per piece.
        #expect(Self.bent.triangles(subdivisionLevels: 0).count == 4 * 6)
        #expect(Self.bent.triangles(subdivisionLevels: 2).count == 4 * 16 * 6)
        #expect(Self.bent.triangles(subdivisionLevels: 3).count == 4 * 64 * 6)
        #expect(Self.bent.triangles(subdivisionLevels: 9).count == 4 * 64 * 6)
        // The lower left cell, split from its lower left corner to its upper right.
        let cell = Self.bent.triangles(subdivisionLevels: 0).prefix(6).map(\.destination)
        #expect(cell == [[0, 0], [0.5, 0], [0.7, 0.6], [0, 0], [0.7, 0.6], [0, 0.5]])
        // Pieces between grid points are bilinear: halfway along the cell's top edge.
        let fine = Self.bent.triangles(subdivisionLevels: 1)
        #expect(fine.contains { near($0.destination, [0.35, 0.55]) && near($0.source, [0.25, 0.5]) })
    }

    @Test func warpedSpritesDrawAcrossTheirFrame() {
        let scene = Scene(size: [100, 100])
        scene.anchorPoint = .zero
        let texture = Texture(id: TextureID(rawValue: 3), textureSize: [64, 64], region: Rect(x: 0, y: 32, width: 32, height: 32))
        let sprite = Sprite(texture: texture, size: [40, 20])
        sprite.anchorPoint = .zero
        sprite.position = [10, 30]
        sprite.warpGeometry = WarpGeometryGrid()
        sprite.subdivisionLevels = 0
        scene.addChild(sprite)
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.count == 6)
        // The grid's corners are the frame's, and its sources the texture region's, y down.
        let lowerRight = frame.vertices[1]
        #expect(near(lowerRight.position, [50, 70]))
        #expect(near(lowerRight.texCoord, [0.5, 1]))
        let upperRight = frame.vertices[2]
        #expect(near(upperRight.position, [50, 50]))
        #expect(near(upperRight.texCoord, [0.5, 0.5]))
        sprite.warpGeometry = Self.bent
        sprite.subdivisionLevels = 2
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices.count == 4 * 16 * 6)
    }

    @Test func untexturedSpritesWarpToo() {
        let scene = Scene(size: [100, 100])
        let sprite = Sprite(color: .red, size: [20, 20])
        sprite.warpGeometry = Self.bent
        sprite.subdivisionLevels = 0
        scene.addChild(sprite)
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.count == 24)
        #expect(frame.vertices.allSatisfy { $0.color == .red })
    }

    @Test func effectNodesWarpTheirChildrensImage() {
        let scene = Scene(size: [100, 100])
        scene.anchorPoint = .zero
        let effect = EffectNode()
        effect.position = [70, 70]
        let child = Sprite(color: .red, size: [20, 10])
        child.position = [-50, -40]
        effect.addChild(child)
        effect.warpGeometry = WarpGeometryGrid()
        effect.subdivisionLevels = 0
        scene.addChild(effect)
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.layers.count == 1)
        #expect(frame.vertices.count == 6)
        // The grid spans the child's pixels, not the effect node's position.
        let xs = frame.vertices.map(\.position.x), ys = frame.vertices.map(\.position.y)
        #expect(xs.min() == 10 && xs.max() == 30 && ys.min() == 65 && ys.max() == 75)
    }

    func run(_ action: Action, on sprite: Sprite, samples: Int) -> [Vector2?] {
        let scene = Scene(size: [100, 100])
        scene.addChild(sprite)
        sprite.run(action)
        var points: [Vector2?] = []
        scene.advance(by: .zero)
        points.append(sprite.warpGeometry?.destinationPositions[3])
        for _ in 0 ..< samples {
            scene.advance(by: .seconds(0.1))
            points.append(sprite.warpGeometry?.destinationPositions[3])
        }
        return points
    }

    @Test func warpActionsMoveGridsAsSpriteKitDoes() throws {
        let sprite = Sprite(color: .red, size: [10, 10])
        sprite.warpGeometry = WarpGeometryGrid()
        let points = run(.warp(to: Self.corner([1.5, 1.2]), duration: .seconds(0.5)), on: sprite, samples: 6)
        let expected: [Vector2] = [[1, 1], [1.1, 1.04], [1.2, 1.08], [1.3, 1.12], [1.4, 1.16], [1.5, 1.2], [1.5, 1.2]]
        for (point, value) in zip(points, expected) { #expect(near(point, value)) }
        // Without a grid, a sprite takes the target at once.
        let bare = Sprite(color: .red, size: [10, 10])
        #expect(near(run(.warp(to: Self.corner([1.5, 1.2]), duration: .seconds(0.5)), on: bare, samples: 1)[1], [1.5, 1.2]))
        // Timing modes ease the motion.
        let eased = Sprite(color: .red, size: [10, 10])
        eased.warpGeometry = WarpGeometryGrid()
        let easedPoints = run(.warp(to: Self.corner([1.5, 1.2]), duration: .seconds(0.5)).timingMode(.easeInEaseOut),
            on: eased, samples: 2)
        #expect(near(easedPoints[1], [1.052, 1.0208]))
    }

    @Test func warpAnimationsPassThroughEachGrid() throws {
        let grids = [Self.corner([1.5, 1.2]), Self.corner([0.5, 0.5])]
        let restoring = Sprite(color: .red, size: [10, 10])
        restoring.warpGeometry = WarpGeometryGrid()
        let animation = try #require(Action.animate(withWarps: grids, times: [0.2, 0.4], restore: true))
        let points = run(animation, on: restoring, samples: 5)
        let expected: [Vector2] = [[1, 1], [1.25, 1.1], [1.5, 1.2], [1, 0.85], [1, 1], [1, 1]]
        for (point, value) in zip(points, expected) { #expect(near(point, value)) }
        let keeping = Sprite(color: .red, size: [10, 10])
        keeping.warpGeometry = WarpGeometryGrid()
        let kept = run(try #require(Action.animate(withWarps: grids, times: [0.2, 0.4], restore: false)), on: keeping, samples: 5)
        #expect(near(kept[4], [0.5, 0.5]))
        #expect(Action.animate(withWarps: grids, times: [0.4, 0.2], restore: false) == nil)
        #expect(Action.animate(withWarps: grids, times: [0.2], restore: false) == nil)
    }
}
