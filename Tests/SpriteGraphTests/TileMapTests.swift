import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct TileMapTests {
    let texture = Texture(id: TextureID(rawValue: 1), textureSize: [20, 10])

    @Test func validatesAnimation() {
        #expect(TileAnimation(textures: [], timePerFrame: .seconds(1)) == nil)
        #expect(TileAnimation(textures: [texture], timePerFrame: .zero) == nil)
        #expect(TileAnimation(textures: [texture], timePerFrame: .seconds(-1)) == nil)
    }

    @Test func animationLoopsWithoutRebuildingGeometry() throws {
        let second = Texture(id: TextureID(rawValue: 2), textureSize: [20, 10])
            .subtexture(inUnitRect: Rect(x: 0.5, y: 0, width: 0.5, height: 1))
        let animation = try #require(TileAnimation(textures: [texture, second], timePerFrame: .milliseconds(250)))
        let set = TileSet(textures: [2: texture], animations: [1: animation])
        let map = TileMap(tileSet: set, columns: 3, rows: 1, tileSize: [20, 10])
        map[0, 0] = Tile(id: 1)
        map[1, 0] = Tile(id: 1)
        map[2, 0] = Tile(id: 2)
        func frame(_ node: TileMap) -> SpriteFrame {
            var context = RenderContext()
            node.draw(in: &context)
            return context.batcher.makeFrame()
        }
        let initial = frame(map)
        map.evaluateActions(seconds: 0.125)
        #expect(frame(map).vertices == initial.vertices)
        map.evaluateActions(seconds: 0.125)
        let changed = frame(map)
        #expect(changed.batches.map(\.texture) == [texture.id, second.id])
        #expect(changed.vertices.map(\.position) == initial.vertices.map(\.position))
        // Rows draw from the right, as in SpriteKit: the static tile first.
        #expect(changed.vertices[0].texCoord.x == 0)
        #expect(changed.vertices[4].texCoord.x == 0.5)
        #expect(changed.vertices[8].texCoord.x == 0.5)
        map[1, 0] = nil
        #expect(frame(map).vertices.count == 8)
        map[1, 0] = Tile(id: 1)
        #expect(frame(map).vertices == changed.vertices)
        let fresh = TileMap(tileSet: set, columns: 1, rows: 1, tileSize: [20, 10])
        fresh[0, 0] = Tile(id: 1)
        #expect(frame(fresh).batches.first?.texture == texture.id)
        map.evaluateActions(seconds: 1000.25)
        #expect(frame(map).vertices == initial.vertices)
    }

    @Test func animationInheritsPauseAndSpeed() throws {
        let second = Texture(id: TextureID(rawValue: 2), textureSize: [20, 10])
        let animation = try #require(TileAnimation(textures: [texture, second], timePerFrame: .seconds(1)))
        let map = TileMap(tileSet: TileSet(textures: [:], animations: [1: animation]),
            columns: 1, rows: 1, tileSize: [20, 10])
        map[0, 0] = Tile(id: 1)
        let parent = Node()
        let scene = Scene(size: [100, 100])
        scene.addChild(parent)
        parent.addChild(map)
        func displayed() -> TextureID? { scene.makeFrame(viewportSize: [100, 100]).batches.first?.texture }
        scene.speed = 2
        parent.speed = 2
        map.speed = 0.5
        // As in SpriteKit, the first update shows the first frame and the next changes it.
        scene.advance(by: .milliseconds(500))
        #expect(displayed() == texture.id)
        for node in [scene as Node, parent, map] {
            node.isPaused = true
            scene.advance(by: .milliseconds(500))
            #expect(displayed() == texture.id)
            node.isPaused = false
        }
        map.speed = 0
        scene.advance(by: .seconds(1))
        #expect(displayed() == texture.id)
        map.speed = 0.5
        scene.advance(by: .milliseconds(100))
        #expect(displayed() == second.id)
        // Then a frame lasts a second of the map's time: half a second of the scene's, at twice
        // the speed, counted from the change.
        scene.advance(by: .milliseconds(250))
        #expect(displayed() == second.id)
        scene.advance(by: .milliseconds(250))
        #expect(displayed() == texture.id)
    }

    @Test func coordinatesAndBounds() {
        let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: 2, rows: 3, tileSize: [20, 10])
        map.anchorPoint = [0.5, 0.5]
        #expect(map.localBounds == Rect(x: -20, y: -15, width: 40, height: 30))
        #expect(map.centerOfTile(column: 0, row: 0) == [-10, -10])
        #expect(map.tileCoordinates(at: [-20, -15])?.column == 0)
        #expect(map.tileCoordinates(at: [19, 14])?.row == 2)
        #expect(map.tileCoordinates(at: [20, 0]) == nil)
        #expect(map.tileCoordinates(at: [.nan, 0]) == nil)
        #expect(map[-1, 0] == nil)
    }

    @Test func editsInvalidateChunksAndInheritState() {
        let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: 17, rows: 17, tileSize: [20, 10])
        map[0, 0] = Tile(id: 1)
        map[16, 16] = Tile(id: 1)
        func frame() -> SpriteFrame {
            var context = RenderContext()
            context.transform = .translation([5, 7])
            context.alpha = 0.5
            map.draw(in: &context)
            return context.batcher.makeFrame()
        }
        #expect(frame().vertices.count == 8)
        map[0, 0] = nil
        map.anchorPoint = [0.5, 0.5]
        let changed = frame()
        #expect(changed.vertices.count == 4)
        #expect(changed.vertices[0].position == [155, 82])
        #expect(changed.vertices[0].color.alpha == 0.5)
        #expect(changed.batches.count == 1)
        map[16, 16] = nil
        #expect(frame().vertices.isEmpty)
    }

    @Test(arguments: 0..<8) func allFlipCombinations(flags: Int) {
        let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: 1, rows: 1, tileSize: [20, 10])
        map[0, 0] = Tile(id: 1, flipHorizontally: flags & 1 != 0,
            flipVertically: flags & 2 != 0, flipDiagonally: flags & 4 != 0)
        var context = RenderContext()
        map.draw(in: &context)
        let frame = context.batcher.makeFrame()
        for vertex in frame.vertices {
            // Independently map each source UV corner through Tiled's image-space operations.
            var point = vertex.texCoord
            if flags & 4 != 0 { point = [point.y, point.x] }
            if flags & 1 != 0 { point.x = 1 - point.x }
            if flags & 2 != 0 { point.y = 1 - point.y }
            #expect(vertex.position == Vector2(point.x * 20, (1 - point.y) * 10))
        }
    }

    private func near(_ a: Vector2, _ b: Vector2) -> Bool { abs(a.x - b.x) < 0.01 && abs(a.y - b.y) < 0.01 }

    // Sizes and centers as SpriteKit's SKTileMapNode reports them.
    @Test func laysOutCellsLikeSpriteKit() {
        func map(_ layout: TileMap.Layout, _ columns: Int, _ rows: Int, _ size: Vector2, anchor: Vector2) -> TileMap {
            let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: columns, rows: rows, tileSize: size, layout: layout)
            map.anchorPoint = anchor
            return map
        }
        let isometric = map(.isometric, 4, 2, [64, 32], anchor: [0.5, 0.5])
        #expect(isometric.size == [192, 96])
        #expect(isometric.centerOfTile(column: 0, row: 0) == [-64, 16] && isometric.centerOfTile(column: 1, row: 0) == [-32, 0])
        #expect(isometric.centerOfTile(column: 0, row: 1) == [-32, 32] && isometric.centerOfTile(column: 1, row: 1) == [0, 16])
        let shifted = map(.isometric, 5, 3, [40, 50], anchor: [1, 0.25])
        #expect(shifted.size == [160, 200] && shifted.centerOfTile(column: 0, row: 0) == [-140, 75])

        let flat = map(.hexagonalFlat, 4, 2, [64, 32], anchor: [0.5, 0.5])
        #expect(near(flat.size, [208, 138.564]))
        #expect(near(flat.centerOfTile(column: 0, row: 0), [-72, -41.569]) && near(flat.centerOfTile(column: 1, row: 0), [-24, -13.856]))
        #expect(near(flat.centerOfTile(column: 0, row: 1), [-72, 13.856]))
        // An odd number of columns makes the map a hexagon and a half narrower.
        let odd = map(.hexagonalFlat, 5, 3, [40, 50], anchor: [0.5, 0.5])
        #expect(near(odd.size, [100, 121.244]) && near(odd.centerOfTile(column: 0, row: 0), [-30, -43.301]))
        #expect(near(map(.hexagonalFlat, 1, 1, [64, 32], anchor: [0.5, 0.5]).size, [-32, 83.138]))

        let pointy = map(.hexagonalPointy, 5, 3, [40, 50], anchor: .zero)
        #expect(near(pointy.size, [238.157, 50]))
        #expect(near(pointy.centerOfTile(column: 0, row: 0), [21.651, 25]) && near(pointy.centerOfTile(column: 1, row: 0), [64.952, 25]))
        #expect(near(pointy.centerOfTile(column: 0, row: 1), [43.301, 62.5]))
        #expect(near(map(.hexagonalPointy, 4, 2, [64, 32], anchor: [0.5, 0.5]).size, [124.708, 56]))
        // Bounds are the size about the anchor point, however SpriteKit measures it.
        #expect(map(.hexagonalFlat, 1, 1, [64, 32], anchor: [0.5, 0.5]).localBounds?.width == 32)
    }

    @Test func findsCellsLikeSpriteKit() {
        func map(_ layout: TileMap.Layout) -> TileMap {
            let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: 3, rows: 3, tileSize: [64, 32], layout: layout)
            map.anchorPoint = [0.5, 0.5]
            return map
        }
        let isometric = map(.isometric)
        #expect(isometric.tileCoordinates(at: [0, 0])! == (1, 1) && isometric.tileCoordinates(at: [-30, 20])! == (0, 1))
        #expect(isometric.tileCoordinates(at: [0, 60]) == nil)
        #expect(map(.hexagonalFlat).tileCoordinates(at: [0, 0])! == (0, 1))
        let pointy = map(.hexagonalPointy)
        #expect(pointy.tileCoordinates(at: [0, 0])! == (1, 0) && pointy.tileCoordinates(at: [10, 3])! == (2, 0))
        #expect(pointy.tileCoordinates(at: [-30, 20])! == (0, 1))
        // SpriteKit gives a column outside the map here.
        #expect(map(.hexagonalFlat).tileCoordinates(at: [-30, 20]) == nil)
        #expect(map(.hexagonalFlat).tileCoordinates(at: [.infinity, 0]) == nil)
        #expect(map(.hexagonalPointy).tileCoordinates(at: [1e30, 0]) == nil)
    }

    /// The cell each quad belongs to, in the order the map draws them.
    private func drawOrder(_ layout: TileMap.Layout, columns: Int = 2, rows: Int = 2) -> [Vector2] {
        let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: columns, rows: rows, tileSize: [20, 20], layout: layout)
        for column in 0 ..< columns { for row in 0 ..< rows { map[column, row] = Tile(id: 1) } }
        var context = RenderContext()
        map.draw(in: &context)
        let vertices = context.batcher.makeFrame().vertices
        return stride(from: 0, to: vertices.count, by: 4).map { index in
            vertices[index ..< index + 4].reduce(Vector2.zero) { $0 + $1.position } / 4
        }
    }

    // As measured: grid rows from the top, each from the right; hexagonal rows from the top, each
    // from the left; isometric columns from the left, each from the top.
    @Test func drawsInSpriteKitsOrder() {
        func cells(_ layout: TileMap.Layout) -> [(Int, Int)] {
            let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: 2, rows: 2, tileSize: [20, 20], layout: layout)
            return drawOrder(layout).map { center in
                // Hexagonal cells are shorter or narrower than their tiles, so take the nearest.
                [(0, 0), (1, 0), (0, 1), (1, 1)].min { first, second in
                    let a = map.centerOfTile(column: first.0, row: first.1) - center
                    let b = map.centerOfTile(column: second.0, row: second.1) - center
                    return (a * a).sum() < (b * b).sum()
                }!
            }
        }
        #expect(cells(.grid).elementsEqual([(1, 1), (0, 1), (1, 0), (0, 0)], by: ==))
        #expect(cells(.hexagonalFlat).elementsEqual([(0, 1), (1, 1), (0, 0), (1, 0)], by: ==))
        #expect(cells(.hexagonalPointy).elementsEqual([(0, 1), (1, 1), (0, 0), (1, 0)], by: ==))
        #expect(cells(.isometric).elementsEqual([(0, 1), (0, 0), (1, 1), (1, 0)], by: ==))
    }

    @Test func largerTilesReachUpAndRight() {
        let map = TileMap(tileSet: TileSet(textures: [1: texture], sizes: [1: [30, 50]]), columns: 1, rows: 1, tileSize: [20, 20])
        map[0, 0] = Tile(id: 1)
        var context = RenderContext()
        map.draw(in: &context)
        let positions = context.batcher.makeFrame().vertices.map(\.position)
        #expect(positions.map(\.x).min() == 0 && positions.map(\.x).max() == 30)
        #expect(positions.map(\.y).min() == 0 && positions.map(\.y).max() == 50)
    }

    // A turn and flips move the texture within the tile's rectangle: each corner shows the
    // texture point that turning counterclockwise and then mirroring brings there.
    @Test(arguments: 0 ..< 16) func quarterTurnsAndFlips(combination: Int) {
        let turns = combination & 3, horizontal = combination & 4 != 0, vertical = combination & 8 != 0
        let map = TileMap(tileSet: TileSet(textures: [1: texture], sizes: [1: [40, 20]]), columns: 1, rows: 1, tileSize: [40, 20])
        map[0, 0] = Tile(id: 1, quarterTurns: turns, flipHorizontally: horizontal, flipVertically: vertical)
        var context = RenderContext()
        map.draw(in: &context)
        for vertex in context.batcher.makeFrame().vertices {
            // Centered unit coordinates, y up, of the corner and of the texture point it shows.
            let corner = Vector2(vertex.position.x / 40 - 0.5, vertex.position.y / 20 - 0.5)
            var point = Vector2(vertex.texCoord.x - 0.5, 0.5 - vertex.texCoord.y)
            for _ in 0 ..< turns { point = [-point.y, point.x] }
            if horizontal { point.x = -point.x }
            if vertical { point.y = -point.y }
            #expect(corner == point)
        }
    }
}

@MainActor @Suite struct TileMapReconfigureTests {
    let texture = Texture(id: TextureID(rawValue: 1), textureSize: [20, 10])

    @Test func keepsIdentityParentAndActions() {
        let parent = Node()
        let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: 1, rows: 1, tileSize: [20, 10])
        parent.addChild(map)
        let child = Node()
        map.addChild(child)
        map.run(.move(by: [10, 0], duration: .seconds(1)))
        let bigger = TileSet(textures: [1: texture, 2: texture])
        map.reconfigure(tileSet: bigger, columns: 2, rows: 2, tileSize: [30, 15], layout: .isometric,
                        cells: [Tile(id: 2), nil, nil, Tile(id: 1)])
        #expect(map.parent === parent && child.parent === map)
        #expect(map.columns == 2 && map.rows == 2 && map.tileSize == [30, 15] && map.layout == .isometric)
        #expect(map[0, 0]?.id == 2 && map[1, 1]?.id == 1 && map[1, 0] == nil)
        map.evaluateActions(seconds: 0.5)
        #expect(map.position.x == 5)
    }

    @Test func shortCellListLeavesRestEmptyAndRedraws() {
        let map = TileMap(tileSet: TileSet(textures: [1: texture]), columns: 1, rows: 1, tileSize: [20, 10])
        map[0, 0] = Tile(id: 1)
        var first = RenderContext()
        map.draw(in: &first)
        map.reconfigure(tileSet: TileSet(textures: [1: texture]), columns: 2, rows: 1, tileSize: [20, 10], cells: [nil, Tile(id: 1)])
        #expect(map[0, 0] == nil && map[1, 0]?.id == 1)
        var second = RenderContext()
        map.draw(in: &second)
        #expect(second.batcher.makeFrame().vertices.count == 4)
    }
}
