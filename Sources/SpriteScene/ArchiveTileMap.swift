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

    nonisolated package struct Definition: Equatable, Sendable {
        package var textures: [ArchiveTexture]
        package var timePerFrame: Double
        package var size: Vector2
        /// Counterclockwise quarter turns of the texture, then its mirroring.
        package var quarterTurns: Int
        package var flipHorizontally: Bool
        package var flipVertically: Bool

        package init(textures: [ArchiveTexture], timePerFrame: Double, size: Vector2, quarterTurns: Int,
                     flipHorizontally: Bool, flipVertically: Bool) {
            self.textures = textures
            self.timePerFrame = timePerFrame
            self.size = size
            self.quarterTurns = quarterTurns
            self.flipHorizontally = flipHorizontally
            self.flipVertically = flipVertically
        }
    }

    package var definitions: [Definition]
    package var groups: [Set<Int>]

    package init(name: String?, layout: TileMap.Layout, definitions: [Definition], groups: [Set<Int>]) {
        self.name = name
        self.layout = layout
        self.definitions = definitions
        self.groups = groups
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

    package init(columns: Int, rows: Int, size: Vector2, anchor: Vector2, color: Color, blend: BlendMode,
                 tileSet: SpriteKitTileSetArchive?, tileSetName: String?, cells: [UInt32]) {
        self.columns = columns
        self.rows = rows
        self.size = size
        self.anchor = anchor
        self.color = color
        self.blend = blend
        self.tileSet = tileSet
        self.tileSetName = tileSetName
        self.cells = cells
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
                          texture: (ArchiveTexture) throws -> Texture) throws -> TileMap {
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
        let map = TileMap(tileSet: TileSet(textures: textures, animations: animations, sizes: sizes),
                          columns: columns, rows: rows, tileSize: size, layout: set.layout)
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
