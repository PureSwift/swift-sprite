import SpriteCore

/// A looping tile animation with uniformly timed frames.
nonisolated public struct TileAnimation: Sendable {
    public let textures: [Texture]
    public let timePerFrame: Duration
    let secondsPerFrame: Double

    public init?(textures: [Texture], timePerFrame: Duration) {
        let parts = timePerFrame.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        guard !textures.isEmpty, seconds > 0, seconds.isFinite,
              (seconds * Double(textures.count)).isFinite else { return nil }
        self.textures = textures
        self.timePerFrame = timePerFrame
        secondsPerFrame = seconds
    }
}

/// Immutable tile definitions shared by maps. IDs are application-defined.
nonisolated public struct TileSet: Sendable {
    /// Static textures and the first frame of each animation.
    public let textures: [UInt32: Texture]
    public let animations: [UInt32: TileAnimation]

    /// The size tiles of an ID are drawn at, when it isn't the map's tile size. A tile's
    /// bottom-left corner is its cell's, so a larger tile reaches up and to the right.
    public let sizes: [UInt32: Vector2]

    /// An animation overrides a static texture with the same ID.
    public init(textures: [UInt32: Texture], animations: [UInt32: TileAnimation] = [:], sizes: [UInt32: Vector2] = [:]) {
        var firstFrames = textures
        for (id, animation) in animations { firstFrames[id] = animation.textures[0] }
        self.textures = firstFrames
        self.animations = animations
        for size in sizes.values {
            precondition(size.x.isFinite && size.y.isFinite && size.x > 0 && size.y > 0, "Invalid tile size")
        }
        self.sizes = sizes
    }

    public subscript(id: UInt32) -> Texture? { textures[id] }
}

/// A tile reference with Tiled-compatible flip flags.
nonisolated public struct Tile: Equatable, Sendable {
    public let id: UInt32
    public var flipHorizontally: Bool
    public var flipVertically: Bool
    public var flipDiagonally: Bool

    public init(id: UInt32, flipHorizontally: Bool = false, flipVertically: Bool = false, flipDiagonally: Bool = false) {
        self.id = id
        self.flipHorizontally = flipHorizontally
        self.flipVertically = flipVertically
        self.flipDiagonally = flipDiagonally
    }

    /// A tile turned counterclockwise by quarter turns and then mirrored, as a SpriteKit tile
    /// definition's rotation and flips turn its texture within the tile's rectangle.
    public init(id: UInt32, quarterTurns: Int, flipHorizontally: Bool = false, flipVertically: Bool = false) {
        // The texture's turn and mirroring as a matrix, read back as Tiled's flags.
        let turn = ((quarterTurns % 4) + 4) % 4
        let (cosine, sine): (Float, Float) = [(1, 0), (0, 1), (-1, 0), (0, -1)][turn]
        let x: Float = flipHorizontally ? -1 : 1, y: Float = flipVertically ? -1 : 1
        let a = x * cosine, b = -x * sine, c = y * sine, d = y * cosine
        if b == 0 {
            self.init(id: id, flipHorizontally: a < 0, flipVertically: d < 0)
        } else {
            self.init(id: id, flipHorizontally: b > 0, flipVertically: c > 0, flipDiagonally: true)
        }
    }

    func transform(size: Vector2) -> Matrix3x3 {
        // Swap axes in image space (Y-down), then reflect horizontally/vertically.
        let diagonal = flipDiagonally
            ? Matrix3x3(rows: [0, -1, 0], [-1, 0, 0], [0, 0, 1]) : .identity
        return Matrix3x3.scale(size)
            * .scale([flipHorizontally ? -1 : 1, flipVertically ? -1 : 1])
            * diagonal * .scale([1 / size.x, 1 / size.y])
    }
}

/// Cells in rows and columns, with row zero at the bottom, laid out as a grid, a diamond
/// isometric map, or hexagons, as SpriteKit's tile maps are.
///
/// Animations start at frame zero, share a clock per definition within this map,
/// and follow inherited pause/speed. Other maps maintain independent clocks.
///
/// As measured from SpriteKit, an animation shows its first frame for one update and moves to
/// the next on the following one; after that each frame lasts until a whole `timePerFrame`
/// has passed since the last change, so frames last a whole number of updates.
@export(interface)
open class TileMap: Node {

    /// How cells are arranged, as `SKTileSetType` arranges them.
    nonisolated public enum Layout: Sendable, Equatable {
        /// Rows and columns of tile-sized cells.
        case grid
        /// Diamonds: each column steps half a tile right and down, each row half a tile right and up.
        case isometric
        /// Hexagons with flat tops, as wide as a tile, in columns; odd columns sit half a hexagon higher.
        case hexagonalFlat
        /// Hexagons with pointed tops, as tall as a tile, in rows; odd rows sit half a hexagon to the right.
        case hexagonalPointy
    }

    public private(set) var columns: Int
    public private(set) var rows: Int
    public private(set) var tileSize: Vector2
    public private(set) var tileSet: TileSet
    public private(set) var layout: Layout
    public var anchorPoint: Vector2 = .zero
    public var color: Color = .white
    public var blendMode: BlendMode = .alpha
    private var cells: [Tile?]
    /// Quads by line: rows, or columns of an isometric map, in the map's drawing order.
    private var lines: [Int: [(id: UInt32, quad: SpriteQuad)]] = [:]
    private var animationStates: [UInt32: AnimationState] = [:]

    nonisolated private struct AnimationState {
        var frame = 0
        /// Seconds since the frame changed.
        var elapsed: Double = 0
        var updates = 0
    }

    public init(tileSet: TileSet, columns: Int, rows: Int, tileSize: Vector2, layout: Layout = .grid) {
        precondition(columns > 0 && rows > 0 && columns <= Int.max / rows)
        precondition(tileSize.x.isFinite && tileSize.y.isFinite && tileSize.x > 0 && tileSize.y > 0)
        self.tileSet = tileSet
        self.columns = columns
        self.rows = rows
        self.tileSize = tileSize
        self.layout = layout
        cells = Array(repeating: nil, count: columns * rows)
        super.init()
    }

    /// Changes the tile set, dimensions, tile size and layout of this map and replaces its cells,
    /// keeping the node itself: its place in the tree, actions, children and settings stay.
    ///
    /// `cells` lists the cells row by row from the bottom, `columns * rows` of them; a shorter
    /// list leaves the rest empty and a longer one is cut. Tile animations start over.
    public func reconfigure(tileSet: TileSet, columns: Int, rows: Int, tileSize: Vector2,
                            layout: Layout = .grid, cells: [Tile?] = []) {
        precondition(columns > 0 && rows > 0 && columns <= Int.max / rows)
        precondition(tileSize.x.isFinite && tileSize.y.isFinite && tileSize.x > 0 && tileSize.y > 0)
        for tile in cells { if let tile { precondition(tileSet[tile.id] != nil, "Unknown tile ID") } }
        let count = columns * rows
        self.tileSet = tileSet
        self.columns = columns
        self.rows = rows
        self.tileSize = tileSize
        self.layout = layout
        self.cells = Array(cells.prefix(count)) + Array(repeating: nil, count: max(count - cells.count, 0))
        lines = [:]
        animationStates = [:]
    }

    private static let hexagonHeight = Float(0.75).squareRoot()

    /// The space each cell takes: a tile, or for hexagons the distance between neighbours
    /// across the hexagon, measured from the tile's width or height.
    private var cellSize: Vector2 {
        switch layout {
        case .grid, .isometric: tileSize
        case .hexagonalFlat: Vector2(tileSize.x, tileSize.x * Self.hexagonHeight)
        case .hexagonalPointy: Vector2(tileSize.y * Self.hexagonHeight, tileSize.y)
        }
    }

    /// The map's size, as SpriteKit measures it. As measured, a hexagonal map with an odd number
    /// of columns (flat) or rows (pointy) is a hexagon and a half narrower or shorter than its
    /// cells, which moves the cells by the anchor point.
    public var size: Vector2 {
        let columns = Float(columns), rows = Float(rows), cell = cellSize
        switch layout {
        case .grid:
            return Vector2(columns, rows) * tileSize
        case .isometric:
            return tileSize * ((columns + rows) / 2)
        case .hexagonalFlat:
            let odd: Float = self.columns % 2 == 1 ? 1.5 : 0
            return Vector2(tileSize.x * (0.75 * columns + 0.25 - odd), cell.y * (rows + 0.5))
        case .hexagonalPointy:
            let odd: Float = self.rows % 2 == 1 ? 1.5 : 0
            return Vector2(cell.x * (columns + 0.5), tileSize.y * (0.75 * rows + 0.25 - odd))
        }
    }

    public subscript(column: Int, row: Int) -> Tile? {
        get {
            guard contains(column: column, row: row) else { return nil }
            return cells[row * columns + column]
        }
        set {
            precondition(contains(column: column, row: row), "Tile coordinate outside map")
            if let tile = newValue { precondition(tileSet[tile.id] != nil, "Unknown tile ID") }
            cells[row * columns + column] = newValue
            lines.removeValue(forKey: layout == .isometric ? column : row)
        }
    }

    private func contains(column: Int, row: Int) -> Bool {
        column >= 0 && column < columns && row >= 0 && row < rows
    }

    /// A cell's center from the map's bottom-left corner, `-anchorPoint * size`.
    private func center(column: Int, row: Int) -> Vector2 {
        let column = Float(column), row = Float(row), odd: (Int) -> Float = { $0 % 2 == 0 ? 0 : 0.5 }
        switch layout {
        case .grid:
            return (Vector2(column, row) + 0.5) * tileSize
        case .isometric:
            return Vector2((column + row + 1) / 2 * tileSize.x, (row - column + Float(columns)) / 2 * tileSize.y)
        case .hexagonalFlat:
            let cell = cellSize
            return Vector2(cell.x * (0.5 + 0.75 * column), cell.y * (0.5 + row + odd(Int(column))))
        case .hexagonalPointy:
            let cell = cellSize
            return Vector2(cell.x * (0.5 + column + odd(Int(row))), cell.y * (0.5 + 0.75 * row))
        }
    }

    public func centerOfTile(column: Int, row: Int) -> Vector2 {
        center(column: column, row: row) - anchorPoint * size
    }

    /// The cell at a point: the grid cell or isometric diamond it's in, or the hexagon whose
    /// center is nearest. `nil` outside the map, where SpriteKit gives the nearest edge cell
    /// of a grid or isometric map.
    public func tileCoordinates(at point: Vector2) -> (column: Int, row: Int)? {
        let local = point + anchorPoint * size
        guard local.x.isFinite, local.y.isFinite, abs(local.x) < 1e9, abs(local.y) < 1e9 else { return nil }
        let column: Int, row: Int
        switch layout {
        case .grid:
            let grid = local / tileSize
            guard grid.x >= 0, grid.y >= 0, grid.x < Float(columns), grid.y < Float(rows) else { return nil }
            return (Int(grid.x), Int(grid.y))
        case .isometric:
            let across = local.x / (tileSize.x / 2) - 1, up = (local.y - Float(columns) * tileSize.y / 2) / (tileSize.y / 2)
            column = Int(((across - up) / 2 + 0.5).rounded(.down))
            row = Int(((across + up) / 2 + 0.5).rounded(.down))
        case .hexagonalFlat, .hexagonalPointy:
            let cell = cellSize
            // A nearby cell, kept near the map so a far point can't overflow.
            func near(_ value: Float, _ count: Int) -> Int { Int(min(max(value, -3), Float(count) + 2)) }
            let guess = layout == .hexagonalFlat
                ? (near((local.x / cell.x - 0.5) / 0.75, columns), near(local.y / cell.y - 0.5, rows))
                : (near(local.x / cell.x - 0.5, columns), near((local.y / cell.y - 0.5) / 0.75, rows))
            var nearest: (distance: Float, column: Int, row: Int)?
            for candidateColumn in guess.0 - 2 ... guess.0 + 2 {
                for candidateRow in guess.1 - 2 ... guess.1 + 2 {
                    let offset = center(column: candidateColumn, row: candidateRow) - local
                    let distance = offset.x * offset.x + offset.y * offset.y
                    if distance < nearest?.distance ?? .infinity { nearest = (distance, candidateColumn, candidateRow) }
                }
            }
            guard let nearest else { return nil }
            (column, row) = (nearest.column, nearest.row)
        }
        return contains(column: column, row: row) ? (column, row) : nil
    }

    /// The map's area as SpriteKit gives its frame: its ``size`` about the anchor point.
    open override var localBounds: Rect? {
        let size = size, origin = -anchorPoint * size
        let corner = origin + size
        return Rect(x: min(origin.x, corner.x), y: min(origin.y, corner.y),
                    width: abs(size.x), height: abs(size.y))
    }

    // Node action evaluation supplies elapsed time after applying inherited speed/pause.
    @export(interface)
    override func simulate(seconds: Double) {
        guard seconds > 0, seconds.isFinite else { return }
        for (id, animation) in tileSet.animations {
            var state = animationStates[id] ?? AnimationState()
            state.updates += 1
            state.elapsed += seconds
            // SpriteKit's clock for the animation starts long before its first change.
            if state.updates == 2 || (state.updates > 2 && state.elapsed >= animation.secondsPerFrame - 1e-6) {
                state.frame = (state.frame + 1) % animation.textures.count
                state.elapsed = 0
            }
            animationStates[id] = state
        }
    }

    private func texture(for id: UInt32, fallback: Texture) -> Texture {
        guard let animation = tileSet.animations[id] else { return fallback }
        return animation.textures[min(animationStates[id]?.frame ?? 0, animation.textures.count - 1)]
    }

    /// The cells of a line in drawing order. As measured, SpriteKit draws a grid's rows from
    /// the top, each from the right; a hexagonal map's rows from the top, each from the left;
    /// and an isometric map's columns from the left, each from the top, so overlapping tiles
    /// nearer the bottom of an isometric map draw over those behind them.
    private func cells(inLine line: Int) -> [(column: Int, row: Int)] {
        switch layout {
        case .grid: (0 ..< columns).reversed().map { ($0, line) }
        case .hexagonalFlat, .hexagonalPointy: (0 ..< columns).map { ($0, line) }
        case .isometric: (0 ..< rows).reversed().map { (line, $0) }
        }
    }

    @export(interface)
    open override func draw(in context: inout RenderContext) {
        let lineOrder = layout == .isometric ? Array(0 ..< columns) : Array((0 ..< rows).reversed())
        let origin = Matrix3x3.translation(-anchorPoint * size), cell = cellSize
        for line in lineOrder {
            if lines[line] == nil {
                var quads: [(id: UInt32, quad: SpriteQuad)] = []
                for (column, row) in cells(inLine: line) {
                    guard let tile = self[column, row], let texture = tileSet[tile.id] else { continue }
                    let size = tileSet.sizes[tile.id] ?? tileSize
                    // A tile's bottom-left corner is its cell's.
                    let center = center(column: column, row: row) - cell / 2 + size / 2
                    quads.append((tile.id, SpriteQuad(texture: texture,
                        transform: .translation(center) * tile.transform(size: size), size: size)))
                }
                lines[line] = quads
            }
            for (id, quad) in lines[line] ?? [] {
                context.submit(texture: texture(for: id, fallback: quad.texture), size: quad.size,
                    offset: origin * quad.transform, color: color, blendMode: blendMode)
            }
        }
    }
}
