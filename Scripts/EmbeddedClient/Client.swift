//
//  Client.swift
//  EmbeddedClient
//
//  An app's module as Embedded Swift sees it: Scripts/build-embedded.sh compiles it against the
//  modules it built. An Embedded client that subclasses a node copies the inherited methods'
//  bodies into itself, so one that calls something internal to SpriteGraph fails to compile here
//  unless it's marked `@export(interface)`.
//

import SpriteCore
import SpriteGraph
import SpritePhysics

final class XScene: Scene {
    override func update(_ deltaTime: Duration) { removeAllChildren() }
    override var localBounds: Rect? { nil }
}
final class XNode: Node { override var localBounds: Rect? { nil } }
final class XSprite: Sprite { override var localBounds: Rect? { nil } }
final class XLabel: Label { override var localBounds: Rect? { nil } }
final class XTileMap: TileMap { override var localBounds: Rect? { nil } }
final class XField: FieldNode { override var localBounds: Rect? { nil } }
final class XCrop: CropNode { override var localBounds: Rect? { nil } }
final class XVideo: VideoNode { override var localBounds: Rect? { nil } }
final class XShape: ShapeNode { override var localBounds: Rect? { nil } }
final class XEffect: EffectNode { override var localBounds: Rect? { nil } }
final class XLight: LightNode { override var localBounds: Rect? { nil } }
final class XCamera: Camera { override var localBounds: Rect? { nil } }
final class XEmitter: ParticleEmitter { override var localBounds: Rect? { nil } }
final class XAudio: AudioNode { override var localBounds: Rect? { nil } }

public func makeAll() -> [AnyObject] {
    [XScene(size: [1, 1]), XNode(), XSprite(color: .red, size: [1, 1]), XLabel(text: "a", font: nil),
     XTileMap(tileSet: TileSet(textures: [:]), columns: 1, rows: 1, tileSize: [1, 1]),
     XField(kind: .linearGravity([0, -1])), XCrop(), XVideo(fileNamed: "a"), XShape(), XEffect(), XLight(),
     XCamera(), XEmitter(), XAudio(fileNamed: "a")]
}
