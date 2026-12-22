//
//  ArchiveTileMap.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph

/// A SpriteKit tile set's baked definitions, usable with named tile-map references.
nonisolated public struct SpriteKitTileSetArchive: Equatable, Sendable {
    public let name: String?
    /// How maps using the set arrange their cells.
    public let layout: TileMap.Layout

    /// One tile: its animation frames, size and orientation.
    nonisolated public struct Definition: Equatable, Sendable {
        public var textures: [ArchiveTexture]
        /// Normal maps for lighting, one for each of ``textures`` when there are any.
        public var normalTextures: [ArchiveTexture]
        public var timePerFrame: Double
        public var size: Vector2
        /// Counterclockwise quarter turns of the texture, then its mirroring.
        public var quarterTurns: Int
        public var flipHorizontally: Bool
        public var flipVertically: Bool
        public var name: String?
        /// How often the definition is chosen among a rule's others, relative to their weights.
        public var placementWeight: Int
        public var userData: [String: UserDataValue]?

        public init(textures: [ArchiveTexture], normalTextures: [ArchiveTexture] = [], timePerFrame: Double,
                    size: Vector2, quarterTurns: Int, flipHorizontally: Bool, flipVertically: Bool,
                    name: String? = nil, placementWeight: Int = 1, userData: [String: UserDataValue]? = nil) {
            self.textures = textures
            self.normalTextures = normalTextures
            self.timePerFrame = timePerFrame
            self.size = size
            self.quarterTurns = quarterTurns
            self.flipHorizontally = flipHorizontally
            self.flipVertically = flipVertically
            self.name = name
            self.placementWeight = placementWeight
            self.userData = userData
        }
    }

    /// One way a group places its tiles: the neighbours it needs and the definitions it picks from.
    nonisolated public struct Rule: Equatable, Sendable {
        public var name: String?
        /// The neighbours that must hold the same group, one bit each, as `SKTileAdjacencyMask`.
        public var adjacency: UInt32
        /// Indices into ``SpriteKitTileSetArchive/definitions``, in the rule's order.
        public var definitions: [Int]

        public init(name: String? = nil, adjacency: UInt32 = 0xFF, definitions: [Int]) {
            self.name = name
            self.adjacency = adjacency
            self.definitions = definitions
        }
    }

    /// A tile group and its rules, in their archived order.
    nonisolated public struct Group: Equatable, Sendable {
        public var name: String?
        public var rules: [Rule]

        public init(name: String? = nil, rules: [Rule]) {
            self.name = name
            self.rules = rules
        }

        /// The definitions the group's rules name.
        public var members: Set<Int> { Set(rules.flatMap(\.definitions)) }
    }

    /// Every tile of the set, each once, numbered by group, rule and place as archived maps number them.
    public var definitions: [Definition]
    /// The set's groups.
    public var tileGroups: [Group]
    /// The tile size the set suggests for new maps.
    public var defaultTileSize: Vector2
    /// The index in ``tileGroups`` of the group new maps are filled with, if there is one.
    public var defaultGroup: Int?

    /// The tile groups, each as indices into ``definitions``.
    public var groups: [Set<Int>] { tileGroups.map(\.members) }

    /// A set whose groups each have one rule, for any neighbours, listing their definitions in order.
    public init(name: String?, layout: TileMap.Layout, definitions: [Definition], groups: [Set<Int>]) {
        self.init(name: name, layout: layout, definitions: definitions,
                  tileGroups: groups.map { Group(rules: [Rule(definitions: $0.sorted())]) })
    }

    public init(name: String?, layout: TileMap.Layout, definitions: [Definition], tileGroups: [Group],
                defaultTileSize: Vector2 = .zero, defaultGroup: Int? = nil) {
        self.name = name
        self.layout = layout
        self.definitions = definitions
        self.tileGroups = tileGroups
        self.defaultTileSize = defaultTileSize
        self.defaultGroup = defaultGroup
    }
}

/// An archived `SKTileMapNode`: its cells, and its tile set or the name of one.
nonisolated package struct ArchiveTileMap: Equatable, Sendable {
    package var columns: Int
    package var rows: Int
    package var size: Vector2
    package var anchor: Vector2
    package var color: Color
    package var blend: BlendMode
    package var tileSet: SpriteKitTileSetArchive?
    package var tileSetName: String?
    /// Group index in the high half, unique definition index in the low half, or `0x7fffffff`
    /// for an empty cell. Row zero is the bottom row.
    package var cells: [UInt32]
    /// Whether the map chooses a cell's definition from its neighbours when a group is set.
    package var automapping: Bool

    package init(columns: Int, rows: Int, size: Vector2, anchor: Vector2, color: Color, blend: BlendMode,
                 tileSet: SpriteKitTileSetArchive?, tileSetName: String?, cells: [UInt32], automapping: Bool = true) {
        self.columns = columns
        self.rows = rows
        self.size = size
        self.anchor = anchor
        self.color = color
        self.blend = blend
        self.tileSet = tileSet
        self.tileSetName = tileSetName
        self.cells = cells
        self.automapping = automapping
    }

    package func validate(_ set: SpriteKitTileSetArchive) throws(SceneArchiveError) {
        for cell in cells where cell != 0x7fffffff {
            let group = Int(cell >> 16), definition = Int(cell & 0xffff)
            guard set.groups.indices.contains(group), set.groups[group].contains(definition) else {
                throw .invalid("Tile cell references an unknown group or definition")
            }
        }
    }
}

extension ArchiveTileMap {

    package func makeNode(set: SpriteKitTileSetArchive,
                          texture: (ArchiveTexture) throws -> Texture) throws -> SpriteKitTileMap {
        try validate(set)
        var textures: [UInt32: Texture] = [:]
        var animations: [UInt32: TileAnimation] = [:]
        var sizes: [UInt32: Vector2] = [:]
        for cell in cells where cell != 0x7fffffff {
            let id = cell & 0xffff
            if textures[id] == nil {
                let definition = set.definitions[Int(id)]
                if definition.size != size { sizes[id] = definition.size }
                let frames = try definition.textures.map(texture)
                textures[id] = frames[0]
                if frames.count > 1 {
                    guard let animation = TileAnimation(textures: frames, timePerFrame: .seconds(definition.timePerFrame)) else {
                        throw SceneArchiveError.invalid("Invalid tile animation")
                    }
                    animations[id] = animation
                }
            }
        }
        let map = SpriteKitTileMap(tileSet: TileSet(textures: textures, animations: animations, sizes: sizes),
                                   columns: columns, rows: rows, tileSize: size, layout: set.layout)
        map.archivedTileSet = set
        map.archivedCells = cells
        map.enablesAutomapping = automapping
        map.anchorPoint = anchor
        map.color = color
        map.blendMode = blend
        for (index, cell) in cells.enumerated() where cell != 0x7fffffff {
            let definition = set.definitions[Int(cell & 0xffff)]
            map[index % columns, index / columns] = Tile(id: cell & 0xffff, quarterTurns: definition.quarterTurns,
                flipHorizontally: definition.flipHorizontally, flipVertically: definition.flipVertically)
        }
        return map
    }
}

/// A tile map read from a SpriteKit archive, which keeps the tile set it was made from and the
/// group and definition of each cell, so a SpriteKit adapter can rebuild its own objects.
open class SpriteKitTileMap: TileMap {

    /// The tile set the cells refer to.
    public internal(set) var archivedTileSet = SpriteKitTileSetArchive(name: nil, layout: .grid, definitions: [], tileGroups: [])

    /// Each cell as archived, row zero at the bottom: the group's index in the high half and the
    /// definition's in the low half, or `0x7fffffff` for an empty cell.
    public internal(set) var archivedCells: [UInt32] = []

    /// Whether the archived map chose definitions by their neighbours.
    public internal(set) var enablesAutomapping = true

    /// The group index and definition index of a cell, or `nil` when it's empty or outside the map.
    public func archivedCell(column: Int, row: Int) -> (group: Int, definition: Int)? {
        guard column >= 0, row >= 0, column < columns, row < rows, archivedCells.count == columns * rows else { return nil }
        let cell = archivedCells[row * columns + column]
        guard cell != 0x7fffffff else { return nil }
        return (Int(cell >> 16), Int(cell & 0xffff))
    }
}
