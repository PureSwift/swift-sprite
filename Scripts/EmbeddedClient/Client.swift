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
    override func update(_ deltaTime: Duration) {
        let node = Sprite(color: .red, size: [10, 10])
        node.physicsBody = PhysicsBody(circleOfRadius: 5)
        addChild(node)
        node.run(.sequence([.move(by: [1, 0], duration: .seconds(1)), .removeFromParent()]))
        _ = node.intersects(self)
        removeAllChildren()
    }
    override var localBounds: Rect? { nil }
    override func didMove(toViewOfSize size: Vector2) {
        let font = BitmapFont.monospaced(texture: .none, characters: "0123456789", cellSize: [8, 8])
        addChild(Label(text: "Score: 0", font: font, fontSize: 16))
    }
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

/// What a game does with a scene in a frame, so the methods it calls are built here too.
public func playClientScene() -> Int {
    let scene = XScene(size: [320, 240])
    scene.scaleMode = .aspectFit
    scene.anchorPoint = [0.5, 0.5]
    scene.physicsWorld.gravity = [0, -9.8]
    var contacts = 0
    scene.physicsWorld.onContactBegin = { _ in contacts += 1 }

    let camera = Camera()
    scene.addChild(camera)
    scene.camera = camera

    let ship = Sprite(color: .blue, size: [16, 16])
    ship.name = "ship"
    ship.physicsBody = PhysicsBody(rectangleOf: [16, 16])
    ship.physicsBody?.contactTestBitMask = PhysicsCategory(rawValue: 1)
    scene.addChild(ship)
    ship.run(.repeatForever(.sequence([.rotate(by: 1, duration: .seconds(1)), .wait(for: .milliseconds(100))])),
             withKey: "spin")
    ship.run(.group([.fadeOut(duration: .seconds(1)), .scale(to: 2, duration: .seconds(1)),
                     .colorize(with: .red, duration: .seconds(1))]))
    camera.run(.customAction(duration: .seconds(1)) { node, _ in node.position = ship.position })

    let label = Label(text: "0", font: nil)
    label.position = [0, 100]
    scene.addChild(label)
    label.text = "1"

    let emitter = ParticleEmitter()
    emitter.targetNode = scene
    ship.addChild(emitter)

    let ground = Node()
    ground.physicsBody = PhysicsBody(edgeLoopFrom: Rect(x: -160, y: -120, width: 320, height: 240))
    scene.addChild(ground)

    scene.moveToView(ofSize: [640, 480])
    for _ in 0 ..< 3 {
        scene.advance(by: .milliseconds(16))
        _ = scene.makeFrame(viewportSize: [640, 480])
    }
    let point = scene.convertPoint(fromView: [320, 240])
    _ = scene.nodes(at: point)
    _ = scene.atPoint(point)
    _ = scene.childNode(withName: "ship")
    scene.enumerateNodes(matching: "//ship") { node, _ in node.removeAllActions() }
    _ = camera.contains(ship)
    _ = ship.convert(point, to: scene)
    ship.removeAction(forKey: "spin")
    ship.removeFromParent()
    scene.moveFromView()
    return contacts + scene.children.count
}
