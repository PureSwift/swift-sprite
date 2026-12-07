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
    let node = try SpriteKitSceneArchive.missingReference.makeNode(
        textureResolver: { _ in nil },
        fontResolver: { _ in BitmapFont.monospaced(texture: .none, characters: "0123456789", cellSize: [8, 8]) },
        soundResolver: { _ in { _ in } })
    node.name = "archived"
    return node
}
