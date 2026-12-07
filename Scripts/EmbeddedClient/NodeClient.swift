import SpriteCore
import SpriteGraph
import SpritePhysics

// An app that makes nodes without subclassing them, as a score label is made, emits their
// classes' vtables itself. A private method in one that isn't final is an entry there, defined
// by the app and by SpriteGraph alike, even when every call to it is inlined.
public func makeNodes(_ font: BitmapFont) -> [Node] {
    [Scene(size: [1, 1]), Node(), Sprite(color: .red, size: [1, 1]), Label(text: "Score: 0", font: font, fontSize: 14),
     TileMap(tileSet: TileSet(textures: [:]), columns: 1, rows: 1, tileSize: [1, 1]),
     FieldNode(kind: .linearGravity([0, -1])), CropNode(), VideoNode(fileNamed: "a"), ShapeNode(), EffectNode(),
     LightNode(), Camera(), ParticleEmitter(), AudioNode(fileNamed: "a")]
}
