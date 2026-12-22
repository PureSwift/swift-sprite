import Foundation
import SpriteCore
import SpriteGraph

/// Reads tile sets through Foundation.
extension SpriteKitTileSetArchive {

    /// Reads a standalone tile-set archive or the array stored in an editor TileSets.sks file.
    public static func decode(_ data: Data) throws -> [SpriteKitTileSetArchive] {
        let graph = try KeyedArchive(ArchivePropertyList.decode(data))
        let root = try graph.dictionary(.uid(graph.rootID))
        if try graph.className(root) == "SKTileSet" { return [try Self(.uid(graph.rootID), graph: graph)] }
        return try graph.array(.uid(graph.rootID)).map { try Self($0, graph: graph) }
    }

    /// Reads a tile-set archive whose root is one tile set, as `SKTileSet(named:)` and
    /// `SKTileSet(from:)` read them; `nil` when the root is anything else, such as an array of sets.
    public static func decodeStandalone(_ data: Data) throws -> SpriteKitTileSetArchive? {
        let graph = try KeyedArchive(ArchivePropertyList.decode(data))
        guard try graph.className(graph.dictionary(.uid(graph.rootID))) == "SKTileSet" else { return nil }
        return try Self(.uid(graph.rootID), graph: graph)
    }

    public static func decode(at url: URL) async throws -> [SpriteKitTileSetArchive] {
        try await Task.detached { try decode(Data(contentsOf: url)) }.value
    }

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        let fields = try graph.dictionary(value)
        guard try graph.className(fields) == "SKTileSet" else { throw SceneArchiveError.unsupported("Tile set class") }
        let layout: TileMap.Layout
        switch try graph.number(fields["_type"], default: 0) {
        case 0: layout = .grid
        case 1: layout = .isometric
        case 2: layout = .hexagonalFlat
        case 3: layout = .hexagonalPointy
        default: throw SceneArchiveError.unsupported("Tile set type")
        }
        let name = try graph.string(fields["_name"])
        let groupValues = try graph.array(fields["_groups"])
        guard groupValues.count <= 32767 else { throw SceneArchiveError.invalid("Too many tile groups") }
        var definitions: [Definition] = []
        var indices: [Int: Int] = [:]
        var groups: [Group] = []
        var groupIDs: [Int: Int] = [:]
        var budget = 100_000
        for groupValue in groupValues {
            let group = try graph.dictionary(groupValue)
            guard try graph.className(group) == "SKTileGroup" else { throw SceneArchiveError.unsupported("Tile group class") }
            if case let .uid(id) = groupValue, groupIDs[id] == nil { groupIDs[id] = groups.count }
            var rules: [Rule] = []
            for ruleValue in try graph.array(group["_rules"]) {
                budget -= 1
                guard budget >= 0 else { throw SceneArchiveError.invalid("Excessive tile rules") }
                let rule = try graph.dictionary(ruleValue)
                guard try graph.className(rule) == "SKTileGroupRule" else { throw SceneArchiveError.unsupported("Tile rule class") }
                let adjacency = try graph.number(rule["_adjacency"], default: 255)
                guard adjacency >= 0, adjacency <= 0xFFFF, adjacency.rounded() == adjacency else {
                    throw SceneArchiveError.invalid("Invalid tile rule adjacency")
                }
                var members: [Int] = []
                for definitionValue in try graph.array(rule["_tileDefinitions"]) {
                    budget -= 1
                    guard budget >= 0 else { throw SceneArchiveError.invalid("Excessive tile definitions") }
                    let id = try graph.reference(definitionValue, field: "_tileDefinitions")
                    if let index = indices[id] { members.append(index); continue }
                    guard definitions.count < 65535 else { throw SceneArchiveError.invalid("Too many tile definitions") }
                    let definition = try graph.dictionary(definitionValue)
                    guard try graph.className(definition) == "SKTileDefinition" else {
                        throw SceneArchiveError.unsupported("Tile definition class")
                    }
                    let textures = try graph.array(definition["_textures"])
                    guard !textures.isEmpty, textures.count <= 4096 else {
                        throw SceneArchiveError.invalid("Invalid tile animation frame count")
                    }
                    let normals = try graph.array(definition["_normals"])
                    guard normals.count <= textures.count else {
                        throw SceneArchiveError.invalid("More tile normal maps than frames")
                    }
                    budget -= textures.count + normals.count
                    guard budget >= 0 else { throw SceneArchiveError.invalid("Excessive tile animation frames") }
                    // Quarter turns in the low bits, then vertical (4) and horizontal (8) flips.
                    let orientation = try graph.number(definition["_orientation"], default: 0)
                    guard orientation >= 0, orientation < 16, orientation.rounded() == orientation else {
                        throw SceneArchiveError.invalid("Invalid tile definition orientation")
                    }
                    let flags = Int(orientation)
                    let timePerFrame = Double(try graph.number(definition["_timePerFrame"], default: 0))
                    guard timePerFrame >= 0, timePerFrame <= 31_536_000,
                          textures.count == 1 || timePerFrame >= 1e-9 else {
                        throw SceneArchiveError.invalid("Invalid tile animation frame duration")
                    }
                    let size = try Vector2(graph.number(definition["_width"], default: 0), graph.number(definition["_height"], default: 0))
                    guard size.x > 0, size.y > 0 else { throw SceneArchiveError.invalid("Invalid tile definition size") }
                    let weight = try graph.number(definition["_placementWeight"], default: 1)
                    guard weight >= 0, weight <= Float(Int32.max), weight.rounded() == weight else {
                        throw SceneArchiveError.invalid("Invalid tile placement weight")
                    }
                    var userData: [String: UserDataValue]?
                    if let value = definition["_userData"], try !graph.isNull(value) {
                        userData = try ArchiveUserData(value, graph: graph).values
                    }
                    let index = definitions.count
                    indices[id] = index
                    members.append(index)
                    definitions.append(Definition(textures: try textures.map { try ArchiveTexture($0, graph: graph) },
                        normalTextures: try normals.map { try ArchiveTexture($0, graph: graph) },
                        timePerFrame: timePerFrame, size: size, quarterTurns: flags & 3,
                        flipHorizontally: flags & 8 != 0, flipVertically: flags & 4 != 0,
                        name: try graph.string(definition["_name"]), placementWeight: Int(weight), userData: userData))
                }
                rules.append(Rule(name: try graph.string(rule["_name"]), adjacency: UInt32(adjacency), definitions: members))
            }
            groups.append(Group(name: try graph.string(group["_name"]), rules: rules))
        }
        let defaultTileSize = try Vector2(graph.number(fields["_defaultTileSize.width"], default: 0),
                                          graph.number(fields["_defaultTileSize.height"], default: 0))
        guard defaultTileSize.x >= 0, defaultTileSize.y >= 0, defaultTileSize.x.isFinite, defaultTileSize.y.isFinite else {
            throw SceneArchiveError.invalid("Invalid default tile size")
        }
        // The default group is one of the set's own, by identity; any other is left out.
        var defaultGroup: Int?
        if let value = fields["_defaultTileGroup"], try !graph.isNull(value), case let .uid(id) = value {
            defaultGroup = groupIDs[id]
        }
        self.init(name: name, layout: layout, definitions: definitions, tileGroups: groups,
                  defaultTileSize: defaultTileSize, defaultGroup: defaultGroup)
    }
}

extension ArchiveTileMap {

    init(_ fields: [String: PropertyValue], graph: KeyedArchive) throws {
        func dimension(_ key: String) throws -> Int {
            let value = try graph.number(fields[key], default: 0)
            guard value > 0, value <= 1_000_000, value.rounded() == value else {
                throw SceneArchiveError.invalid("Invalid tile map dimension")
            }
            return Int(value)
        }
        let columns = try dimension("_currentColumns")
        let rows = try dimension("_currentRows")
        guard columns * rows <= 1_000_000 else { throw SceneArchiveError.invalid("Tile map exceeds cell limit") }
        let size = try Vector2(graph.number(fields["_tileWidth"], default: 0), graph.number(fields["_tileHeight"], default: 0))
        guard size.x > 0, size.y > 0, (size * Vector2(Float(columns), Float(rows))).x.isFinite,
              (size * Vector2(Float(columns), Float(rows))).y.isFinite else {
            throw SceneArchiveError.invalid("Invalid tile map size")
        }
        let anchor = try graph.vector(fields["_anchorPoint"], default: [0.5, 0.5])
        let mix = try graph.number(fields["_colorMix"], default: 0)
        guard mix >= 0, mix <= 1 else { throw SceneArchiveError.invalid("Invalid tile map color blend") }
        let color = try Color.white.mix(with: graph.color(fields, prefix: "_baseColor"), fraction: mix)
        let blend = try graph.blend(fields["_blendMode"])
        var tileSet: SpriteKitTileSetArchive?
        if let value = fields["_tileSet"], try !graph.isNull(value) {
            tileSet = try SpriteKitTileSetArchive(value, graph: graph)
        }
        let tileSetName = try graph.string(fields["_tileSetName"])
        guard tileSet != nil || !(tileSetName ?? "").isEmpty else {
            throw SceneArchiveError.invalid("Missing tile set or tile set name")
        }
        guard case let .data(data) = try graph.resolve(fields["_rawTiles"]), data.count == columns * rows * 4 else {
            throw SceneArchiveError.invalid("Invalid tile cell data length")
        }
        // Native archives store little-endian words: group index in the high half,
        // unique definition index in the low half. Row zero is the bottom row.
        let bytes = Array(data)
        let cells = stride(from: 0, to: bytes.count, by: 4).map { offset in
            UInt32(bytes[offset]) | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2]) << 16 | UInt32(bytes[offset + 3]) << 24
        }
        self.init(columns: columns, rows: rows, size: size, anchor: anchor, color: color, blend: blend,
                  tileSet: tileSet, tileSetName: tileSetName, cells: cells,
                  automapping: try graph.boolean(fields["_enableAutomapping"], default: true))
        if let tileSet { try validate(tileSet) }
    }
}
