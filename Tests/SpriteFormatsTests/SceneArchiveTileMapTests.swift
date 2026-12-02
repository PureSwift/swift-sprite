import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveTileMapTests {
    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresAnimatedDefinitions(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/tiles-animated." + format)))
        var requests = 0
        let map = try #require(archive.makeNode(textureResolver: { _ in
            requests += 1
            return Texture(id: TextureID(rawValue: 7), textureSize: [80, 40])
        }) as? TileMap)
        #expect(requests == 1)
        #expect(map.tileSet.animations.count == 1)
        #expect(map.tileSet.animations[0]?.textures.count == 2)
        #expect(map.tileSet.animations[0]?.timePerFrame == .milliseconds(250))
        let scene = Scene(size: [100, 100])
        scene.addChild(map)
        let first = scene.makeFrame(viewportSize: [100, 100])
        // The first update shows the first frame, as in SpriteKit; the next changes it.
        scene.advance(by: .milliseconds(250))
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices == first.vertices)
        scene.advance(by: .milliseconds(16))
        let next = scene.makeFrame(viewportSize: [100, 100])
        #expect(next.vertices.count == 12)
        #expect(next.vertices.map(\.position) == first.vertices.map(\.position))
        // Rows draw from the right, as in SpriteKit: the static tile first.
        #expect(next.vertices[0].texCoord.x == 0)
        #expect(next.vertices[4].texCoord.x == 0.5)
        #expect(next.vertices[8].texCoord.x == 0.5)
        scene.advance(by: .milliseconds(250))
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices == first.vertices)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresNativeGrid(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/tiles." + format)))
        var requests = 0
        let map = try #require(archive.makeNode(textureResolver: { reference in
            requests += 1
            #expect(reference.imageName == "../SpriteKit/sample.atlas/wide.png")
            return Texture(id: TextureID(rawValue: 5), textureSize: [80, 40])
        }) as? TileMap)
        #expect(requests == 1)
        #expect(map.columns == 3 && map.rows == 2 && map.tileSize == [16, 16])
        #expect(map.position == [20, 30] && map.anchorPoint == [0.25, 0.75])
        #expect(map[0, 0]?.id == 0 && map[1, 0]?.id == 1 && map[2, 0] == nil)
        #expect(map[0, 1]?.id == 2 && map[1, 1]?.id == 0 && map[2, 1] == nil)
        #expect(abs(map.color.red - 0.6) < 0.00001)
        let scene = Scene(size: [100, 100])
        scene.addChild(map)
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.count == 16)
        // The bottom row draws last, from the right, so the first cell draws last.
        let center = frame.vertices.suffix(4).reduce(Vector2.zero) { $0 + $1.position } / 4
        #expect(center == [16, 86])
        map[2, 0] = map[0, 0]
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices.count == 20)
        let fresh = try #require(archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 6), textureSize: [80, 40])
        }) as? TileMap)
        #expect(fresh[2, 0] == nil)
    }

    @MainActor @Test func resolvesExternalTileSet() async throws {
        let sets = try await SpriteKitTileSetArchive.decode(at: Fixtures.url("SceneArchives/tilesets.sks"))
        #expect(sets.count == 1 && sets[0].name == "Terrain")
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/tiles-external.sks")))
        #expect(throws: SceneArchiveError.missingTileSet("Terrain")) { try archive.makeNode() }
        #expect(throws: SceneArchiveError.missingTexture("../SpriteKit/sample.atlas/wide.png")) {
            try archive.makeNode(tileSetResolver: { _ in sets.first })
        }
        var names: [String] = []
        let map = try #require(archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 3), textureSize: [80, 40])
        }, tileSetResolver: { name in names.append(name); return sets.first }) as? TileMap)
        #expect(names == ["Terrain"] && map[0, 1]?.id == 2)
    }

    private func graph() throws -> KeyedArchive {
        try KeyedArchive(ArchivePropertyList.decode(Data(contentsOf: Fixtures.url("SceneArchives/tiles.sks"))))
    }

    @Test func rejectsInvalidDimensionsAndCells() throws {
        let graph = try graph()
        let original = try graph.dictionary(.uid(graph.rootID))
        for changes: [String: PropertyValue] in [
            ["_currentColumns": .number(0)], ["_currentRows": .number(1.5)],
            ["_currentColumns": .number(1_000_000)], ["_tileWidth": .number(-1)],
            ["_tileHeight": .number(.infinity)], ["_rawTiles": .data(Data([0]))],
            ["_rawTiles": .data(Data(repeating: 0xff, count: 24))],
            ["_rawTiles": .data(Data([2, 0, 0, 0] + Array(repeating: UInt8(0), count: 20)))]
        ] {
            let fields = original.merging(changes) { _, new in new }
            #expect(throws: SceneArchiveError.self) { try ArchiveTileMap(fields, graph: graph) }
        }
    }

    @Test func rejectsUnsupportedTileDefinitions() throws {
        let graph = try graph()
        let setIndex = try #require(graph.objects.firstIndex { value in
            guard let fields = value.dictionary else { return false }
            return (try? graph.className(fields)) == "SKTileSet"
        })
        let definitionIndex = try #require(graph.objects.firstIndex { value in
            guard let fields = value.dictionary else { return false }
            return (try? graph.className(fields)) == "SKTileDefinition"
        })
        for (index, changes): (Int, [String: PropertyValue]) in [
            (setIndex, ["_type": .number(4)]),
            (definitionIndex, ["_orientation": .number(16)]),
            (definitionIndex, ["_orientation": .number(1.5)]),
            (definitionIndex, ["_timePerFrame": .number(-0.2)]),
            (definitionIndex, ["_timePerFrame": .number(.infinity)]),
            (definitionIndex, ["_textures": .array([])])
        ] {
            var objects = graph.objects
            var fields = try graph.dictionary(.uid(index))
            fields.merge(changes) { _, new in new }
            objects[index] = .dictionary(fields)
            let modified = try KeyedArchive(.dictionary(["$archiver": .string("NSKeyedArchiver"),
                "$version": .number(100_000), "$top": .dictionary(["root": .uid(graph.rootID)]), "$objects": .array(objects)]))
            #expect(throws: SceneArchiveError.self) { try SpriteKitTileSetArchive(.uid(setIndex), graph: modified) }
        }
    }

    @Test(arguments: [0.0, -1.0, 1e-12, 31_536_002.0, Double.nan, Double.infinity])
    func rejectsInvalidAnimationTiming(seconds: Double) throws {
        let graph = try KeyedArchive(ArchivePropertyList.decode(Data(contentsOf: Fixtures.url("SceneArchives/tiles-animated.sks"))))
        let setIndex = try #require(graph.objects.firstIndex { value in
            guard let fields = value.dictionary else { return false }
            return (try? graph.className(fields)) == "SKTileSet"
        })
        var objects = graph.objects
        for index in objects.indices {
            guard var fields = objects[index].dictionary,
                  (try? graph.className(fields)) == "SKTileDefinition",
                  try graph.array(fields["_textures"]).count > 1 else { continue }
            fields["_timePerFrame"] = .number(seconds)
            objects[index] = .dictionary(fields)
        }
        let modified = try KeyedArchive(.dictionary(["$archiver": .string("NSKeyedArchiver"),
            "$version": .number(100_000), "$top": .dictionary(["root": .uid(graph.rootID)]), "$objects": .array(objects)]))
        #expect(throws: SceneArchiveError.self) { try SpriteKitTileSetArchive(.uid(setIndex), graph: modified) }
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresLayoutsOrientationsAndSizes(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Tiles/layouts." + format)))
        let root = try archive.makeNode(textureResolver: { reference in
            guard let image = reference.image else { return nil }
            return Texture(id: TextureID(rawValue: UInt32(image.width * 100 + image.height)),
                           textureSize: [Float(image.width), Float(image.height)])
        })
        let scene = try #require(root as? Scene)
        func map(_ name: String) throws -> TileMap { try #require(scene.childNode(withName: name) as? TileMap) }
        #expect(try map("isometric").layout == .isometric && map("flat").layout == .hexagonalFlat)
        #expect(try map("pointy").layout == .hexagonalPointy && map("orientations").layout == .grid)
        // Definitions keep their own sizes when they differ from the map's tiles.
        #expect(try map("isometric").tileSet.sizes.values.map { $0 } == [[64, 48]])
        #expect(try map("large").tileSet.sizes.values.map { $0 } == [[60, 56]])
        #expect(try map("isometric")[2, 1] == nil && map("isometric")[0, 0] != nil)
        let orientations = try map("orientations")
        let expected = [Tile(id: 0, quarterTurns: 0), Tile(id: 1, quarterTurns: 1), Tile(id: 2, quarterTurns: 2),
            Tile(id: 3, quarterTurns: 3), Tile(id: 4, quarterTurns: 0, flipHorizontally: true),
            Tile(id: 5, quarterTurns: 0, flipVertically: true), Tile(id: 6, quarterTurns: 1, flipHorizontally: true),
            Tile(id: 7, quarterTurns: 3, flipVertically: true)]
        #expect((0 ..< 8).map { orientations[$0 % 4, $0 / 4] } == expected)
        // The odd column count shrinks the flat map, as SpriteKit measures it.
        let flat = try map("flat")
        #expect(abs(flat.size.x - 48 * (0.75 * 5 + 0.25 - 1.5)) < 0.001 && flat.anchorPoint == [0.2, 0.7])
        #expect(scene.makeFrame(viewportSize: [960, 640]).vertices.count == 4 * (19 + 15 + 12 + 8 + 6))
    }
}

