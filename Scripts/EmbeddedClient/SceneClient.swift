//
//  SceneClient.swift
//  EmbeddedClient
//
//  An app building a scene archive's nodes, as one does with an archive a baker stored.
//

import SpriteCore
import SpriteGraph
import SpriteScene

func archivedNodes() throws -> Node {
    // The baked form, as a baker writes it and an app reads it.
    let baked = SpriteKitSceneArchive.missingReference.encoded()
    let archive = try SpriteKitSceneArchive(baked: baked)
    // An empty library: the magic, version 1, a reserved half and no actions.
    let library = try SpriteKitActionArchive(baked: SpriteKitActionArchive.bakedMagic + [1, 0, 0, 0, 0, 0, 0, 0])
    _ = library.encoded()
    _ = try SpriteKitTileSetArchive.decode(baked: SpriteKitTileSetArchive.encoded([]))
    let node = try archive.makeNode(
        textureResolver: { _ in nil },
        fontResolver: { _ in BitmapFont.monospaced(texture: .none, characters: "0123456789", cellSize: [8, 8]) },
        soundResolver: { _ in { _ in } })
    node.name = "archived"
    return node
}
