// Regenerate on macOS from the repository root: swift Tests/SpriteFormatsTests/Fixtures/make_scene_fixtures.swift
import Foundation
import SpriteKit
import AppKit
let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("SceneArchives")
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
let scene = SKScene(size: CGSize(width: 320, height: 240))
scene.name = "Fixture"
scene.scaleMode = .aspectFit
scene.anchorPoint = CGPoint(x: 0.25, y: 0.5)
scene.backgroundColor = NSColor(srgbRed: 0.1, green: 0.2, blue: 0.3, alpha: 0.8)
let node = SKNode()
node.name = "parent"
node.position = CGPoint(x: 12, y: -8)
node.xScale = 2
node.yScale = 0.5
node.zRotation = 0.25
node.alpha = 0.75
node.speed = 1.5
scene.addChild(node)
let sprite = SKSpriteNode(color: NSColor(srgbRed: 0.2, green: 0.4, blue: 0.6, alpha: 0.8), size: CGSize(width: 40, height: 24))
sprite.name = "sprite"
sprite.anchorPoint = CGPoint(x: 0.2, y: 0.8)
sprite.position = CGPoint(x: 5, y: 7)
sprite.zPosition = 3
sprite.centerRect = CGRect(x: 0.2, y: 0.3, width: 0.4, height: 0.5)
sprite.blendMode = .add
node.addChild(sprite)
let camera = SKCameraNode()
camera.name = "camera"
camera.position = CGPoint(x: 160, y: 120)
scene.addChild(camera)
scene.camera = camera
let label = SKLabelNode(fontNamed: "Menlo")
label.name = "label"
label.text = "Hello 🦊"
label.fontSize = 18
label.fontColor = NSColor(srgbRed: 0.9, green: 0.7, blue: 0.5, alpha: 0.6)
label.horizontalAlignmentMode = .left
label.verticalAlignmentMode = .top
label.numberOfLines = 2
label.preferredMaxLayoutWidth = 100
scene.addChild(label)
let imagePath = directory.appendingPathComponent("../SpriteKit/sample.atlas/wide.png").standardizedFileURL.path
let textured = SKSpriteNode(texture: SKTexture(imageNamed: imagePath))
textured.name = "textured"
textured.position = CGPoint(x: 100, y: 80)
scene.addChild(textured)
let shared = SKSpriteNode(texture: textured.texture)
shared.name = "sharedTexture"
shared.position = CGPoint(x: 200, y: 80)
scene.addChild(shared)
let data = try NSKeyedArchiver.archivedData(withRootObject: scene, requiringSecureCoding: true)
// Keep the native archive fields, replacing only the machine-specific resource path.
guard var plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
      var objects = plist["$objects"] as? [Any] else {
    fatalError("SpriteKit did not produce a keyed archive")
}
for index in objects.indices where (objects[index] as? String) == imagePath {
    objects[index] = "../SpriteKit/sample.atlas/wide.png"
}
plist["$objects"] = objects
let binary = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
try binary.write(to: directory.appendingPathComponent("scene.sks"))
let xml = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
try xml.write(to: directory.appendingPathComponent("scene.xml"))


// Physics fixture has no external resources; values exercise units, masks and body behavior.
let physicsScene = SKScene(size: CGSize(width: 640, height: 480))
physicsScene.physicsWorld.gravity = CGVector(dx: 2, dy: -4)
physicsScene.physicsWorld.speed = 0.5
let polygon = CGMutablePath()
polygon.move(to: CGPoint(x: -10, y: -10))
polygon.addLine(to: CGPoint(x: 20, y: -10))
polygon.addLine(to: CGPoint(x: 0, y: 20))
polygon.closeSubpath()
let physicsBodies: [(String, SKPhysicsBody)] = [
    ("circle", SKPhysicsBody(circleOfRadius: 12, center: CGPoint(x: 2, y: 3))),
    ("rectangle", SKPhysicsBody(rectangleOf: CGSize(width: 30, height: 20), center: CGPoint(x: 4, y: 5))),
    ("polygon", SKPhysicsBody(polygonFrom: polygon))
]
for (index, entry) in physicsBodies.enumerated() {
    let node = SKNode()
    node.name = entry.0
    node.position = CGPoint(x: index * 100, y: 200)
    let body = entry.1
    body.mass = 2
    body.friction = 0.3
    body.restitution = 0.4
    body.linearDamping = 0.2
    body.angularDamping = 0.6
    body.velocity = CGVector(dx: 7, dy: 8)
    body.angularVelocity = 0.7
    body.categoryBitMask = 0x80000001
    body.collisionBitMask = 3
    body.contactTestBitMask = 4
    body.allowsRotation = false
    body.affectedByGravity = index == 0
    body.isDynamic = index != 2
    node.physicsBody = body
    physicsScene.addChild(node)
    // Attaching an offset body can change its center-of-mass velocity. Set the archived
    // velocity after attachment so the fixture has a stable, explicit expectation.
    body.velocity = CGVector(dx: 7, dy: 8)
}
let physicsData = try NSKeyedArchiver.archivedData(withRootObject: physicsScene, requiringSecureCoding: true)
try physicsData.write(to: directory.appendingPathComponent("physics.sks"))
let physicsPlist = try PropertyListSerialization.propertyList(from: physicsData, options: [], format: nil)
try PropertyListSerialization.data(fromPropertyList: physicsPlist, format: .xml, options: 0)
    .write(to: directory.appendingPathComponent("physics.xml"))


let actionScene = SKScene(size: CGSize(width: 320, height: 240))
let actionCases: [(String, SKAction)] = [
    ("move", .moveBy(x: 12, y: 24, duration: 2)),
    ("moveTo", .move(to: CGPoint(x: 20, y: 30), duration: 2)),
    ("moveX", .moveTo(x: 16, duration: 2)),
    ("rotate", .rotate(byAngle: 1, duration: 2)),
    ("rotateTo", .rotate(toAngle: 2, duration: 2, shortestUnitArc: true)),
    ("scale", .scale(to: 2, duration: 2)),
    ("scaleBy", .scale(by: 3, duration: 2)),
    ("fade", .fadeAlpha(to: 0.2, duration: 2)),
    ("wait", .wait(forDuration: 2)),
    ("sequence", .sequence([.moveBy(x: 10, y: 0, duration: 1), .moveBy(x: 0, y: 10, duration: 1)])),
    ("group", .group([.moveBy(x: 10, y: 20, duration: 2), .fadeOut(withDuration: 2)])),
    ("repeat", .repeat(.moveBy(x: 10, y: 0, duration: 1), count: 3)),
    ("forever", .repeatForever(.moveBy(x: 10, y: 0, duration: 1))),
    ("remove", .sequence([.wait(forDuration: 1), .removeFromParent()])),
    ("hide", .hide()),
    ("unhide", .unhide())
]
for (name, action) in actionCases {
    let node = SKNode()
    node.name = name
    node.isHidden = name == "unhide"
    node.run(action, withKey: "animation")
    actionScene.addChild(node)
}
let unkeyed = SKNode()
unkeyed.name = "unkeyed"
let eased = SKAction.moveBy(x: 20, y: 0, duration: 2)
eased.timingMode = .easeIn
unkeyed.run(eased)
actionScene.addChild(unkeyed)
let actionData = try NSKeyedArchiver.archivedData(withRootObject: actionScene, requiringSecureCoding: true)
try actionData.write(to: directory.appendingPathComponent("actions.sks"))
let actionPlist = try PropertyListSerialization.propertyList(from: actionData, options: [], format: nil)
try PropertyListSerialization.data(fromPropertyList: actionPlist, format: .xml, options: 0)
    .write(to: directory.appendingPathComponent("actions.xml"))


let emitterScene = SKScene(size: CGSize(width: 320, height: 240))
let emitter = SKEmitterNode()
emitter.name = "emitter"
emitter.position = CGPoint(x: 20, y: 30)
emitter.particleTexture = SKTexture(imageNamed: imagePath)
emitter.particleBirthRate = 8
emitter.numParticlesToEmit = 12
emitter.particleLifetime = 4
emitter.particlePosition = CGPoint(x: 3, y: 4)
emitter.particlePositionRange = CGVector(dx: 10, dy: 20)
emitter.particleSpeed = 30
emitter.particleSpeedRange = 4
emitter.emissionAngle = 0.5
emitter.emissionAngleRange = 0.2
emitter.xAcceleration = 2
emitter.yAcceleration = -3
emitter.particleRotation = 0.3
emitter.particleRotationRange = 0.1
emitter.particleRotationSpeed = 0.4
emitter.particleColor = NSColor(srgbRed: 0.2, green: 0.4, blue: 0.6, alpha: 0.8)
emitter.particleColorBlendFactor = 0.5
emitter.particleAlpha = 0.7
emitter.particleAlphaRange = 0.2
emitter.particleAlphaSpeed = -0.1
emitter.particleScale = 1.5
emitter.particleScaleRange = 0.5
emitter.particleScaleSpeed = -0.2
emitter.particleSize = CGSize(width: 10, height: 12)
emitter.particleZPosition = 2
emitter.particleBlendMode = .add
emitter.particleAlphaSequence = SKKeyframeSequence(keyframeValues: [1.0, 0.0], times: [0.0, 1.0])
emitter.particleScaleSequence = SKKeyframeSequence(keyframeValues: [1.0, 2.0], times: [0.0, 1.0])
emitter.targetNode = emitterScene
emitterScene.addChild(emitter)
let secondEmitter = SKEmitterNode()
secondEmitter.name = "second"
secondEmitter.particleTexture = emitter.particleTexture
emitterScene.addChild(secondEmitter)
let emitterData = try NSKeyedArchiver.archivedData(withRootObject: emitterScene, requiringSecureCoding: true)
guard var emitterPlist = try PropertyListSerialization.propertyList(from: emitterData, format: nil) as? [String: Any],
      var emitterObjects = emitterPlist["$objects"] as? [Any] else { fatalError("Invalid emitter archive") }
for index in emitterObjects.indices where (emitterObjects[index] as? String) == imagePath {
    emitterObjects[index] = "../SpriteKit/sample.atlas/wide.png"
}
emitterPlist["$objects"] = emitterObjects
try PropertyListSerialization.data(fromPropertyList: emitterPlist, format: .binary, options: 0)
    .write(to: directory.appendingPathComponent("emitters.sks"))
try PropertyListSerialization.data(fromPropertyList: emitterPlist, format: .xml, options: 0)
    .write(to: directory.appendingPathComponent("emitters.xml"))


let tileTexture = SKTexture(imageNamed: imagePath)
let tileA = SKTileDefinition(texture: tileTexture, size: CGSize(width: 16, height: 16))
let tileB = SKTileDefinition(texture: tileTexture, size: CGSize(width: 16, height: 16))
let tileC = SKTileDefinition(texture: tileTexture, size: CGSize(width: 16, height: 16))
let rule = SKTileGroupRule(adjacency: .adjacencyAll, tileDefinitions: [tileA, tileB])
let groupA = SKTileGroup(rules: [rule])
let groupB = SKTileGroup(tileDefinition: tileC)
let sharedGroup = SKTileGroup(tileDefinition: tileA)
let tileSet = SKTileSet(tileGroups: [groupA, groupB, sharedGroup], tileSetType: .grid)
tileSet.name = "Terrain"
let tileMap = SKTileMapNode(tileSet: tileSet, columns: 3, rows: 2, tileSize: CGSize(width: 16, height: 16))
tileMap.enableAutomapping = false
tileMap.name = "grid"
tileMap.position = CGPoint(x: 20, y: 30)
tileMap.anchorPoint = CGPoint(x: 0.25, y: 0.75)
tileMap.color = NSColor(srgbRed: 0.2, green: 0.4, blue: 0.6, alpha: 1)
tileMap.colorBlendFactor = 0.5
tileMap.setTileGroup(groupA, andTileDefinition: tileA, forColumn: 0, row: 0)
tileMap.setTileGroup(groupA, andTileDefinition: tileB, forColumn: 1, row: 0)
tileMap.setTileGroup(groupB, andTileDefinition: tileC, forColumn: 0, row: 1)
tileMap.setTileGroup(sharedGroup, andTileDefinition: tileA, forColumn: 1, row: 1)
func tilePlist(_ root: Any) throws -> [String: Any] {
    let data = try NSKeyedArchiver.archivedData(withRootObject: root, requiringSecureCoding: true)
    guard var plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
          var objects = plist["$objects"] as? [Any] else { fatalError("Invalid tile archive") }
    for index in objects.indices where (objects[index] as? String) == imagePath {
        objects[index] = "../SpriteKit/sample.atlas/wide.png"
    }
    plist["$objects"] = objects
    return plist
}
let tileArchive = try tilePlist(tileMap)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: tileArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("tiles." + suffix))
}
try PropertyListSerialization.data(fromPropertyList: tilePlist([tileSet]), format: .binary, options: 0)
    .write(to: directory.appendingPathComponent("tilesets.sks"))
// Editor scenes store only a tile-set name; preserve native cells and replace the embedded reference.
var externalArchive = tileArchive
guard var tileObjects = externalArchive["$objects"] as? [Any],
      let nullReference = (tileObjects[1] as? [String: Any])?["_userData"] else { fatalError("Invalid tile objects") }
for index in tileObjects.indices {
    guard var object = tileObjects[index] as? [String: Any], object["_rawTiles"] != nil else { continue }
    object["_tileSet"] = nullReference
    object["_tileSetName"] = "Terrain"
    tileObjects[index] = object
}
externalArchive["$objects"] = tileObjects
try PropertyListSerialization.data(fromPropertyList: externalArchive, format: .binary, options: 0)
    .write(to: directory.appendingPathComponent("tiles-external.sks"))

let croppedTile = SKTexture(rect: CGRect(x: 0.5, y: 0, width: 0.5, height: 1), in: tileTexture)
let animatedTile = SKTileDefinition(textures: [tileTexture, croppedTile],
    size: CGSize(width: 16, height: 16), timePerFrame: 0.25)
let animatedGroup = SKTileGroup(tileDefinition: animatedTile)
let animatedSet = SKTileSet(tileGroups: [animatedGroup, groupB], tileSetType: .grid)
let animatedMap = SKTileMapNode(tileSet: animatedSet, columns: 3, rows: 1,
    tileSize: CGSize(width: 16, height: 16))
animatedMap.enableAutomapping = false
animatedMap.setTileGroup(animatedGroup, forColumn: 0, row: 0)
animatedMap.setTileGroup(animatedGroup, forColumn: 1, row: 0)
animatedMap.setTileGroup(groupB, forColumn: 2, row: 0)
let animatedArchive = try tilePlist(animatedMap)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: animatedArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("tiles-animated." + suffix))
}

// Tile sets keep their groups' and rules' names, the rules' neighbours, each definition's name,
// weight, user data and normal maps, and the set's default group and tile size.
let grass = SKTileDefinition(texture: tileTexture, normalTexture: croppedTile, size: CGSize(width: 16, height: 16))
grass.name = "grass"
grass.placementWeight = 3
grass.userData = ["walkable": true, "cost": 2]
let flowers = SKTileDefinition(texture: tileTexture, size: CGSize(width: 16, height: 20))
flowers.name = "flowers"
let edge = SKTileGroupRule(adjacency: .adjacencyUp, tileDefinitions: [grass, flowers])
edge.name = "edge"
let middle = SKTileGroupRule(adjacency: .adjacencyAll, tileDefinitions: [flowers])
let meadow = SKTileGroup(rules: [edge, middle])
meadow.name = "meadow"
let detailedSet = SKTileSet(tileGroups: [meadow, SKTileGroup(tileDefinition: grass)], tileSetType: .isometric)
detailedSet.name = "Meadows"
detailedSet.defaultTileGroup = meadow
detailedSet.defaultTileSize = CGSize(width: 18, height: 12)
let detailedMap = SKTileMapNode(tileSet: detailedSet, columns: 2, rows: 1, tileSize: CGSize(width: 16, height: 16))
detailedMap.setTileGroup(meadow, andTileDefinition: flowers, forColumn: 0, row: 0)
detailedMap.setTileGroup(detailedSet.tileGroups[1], andTileDefinition: grass, forColumn: 1, row: 0)
try PropertyListSerialization.data(fromPropertyList: try tilePlist(detailedMap), format: .xml, options: 0)
    .write(to: directory.appendingPathComponent("tiles-detailed.xml"))
try PropertyListSerialization.data(fromPropertyList: try tilePlist(detailedSet), format: .xml, options: 0)
    .write(to: directory.appendingPathComponent("tileset-standalone.xml"))

let colorEmitter = SKEmitterNode()
colorEmitter.particleBirthRate = 1
colorEmitter.particleLifetime = 2
colorEmitter.numParticlesToEmit = 1
colorEmitter.particleSize = CGSize(width: 8, height: 8)
colorEmitter.particleColorBlendFactor = 1
colorEmitter.particleColorSequence = SKKeyframeSequence(keyframeValues: [
    NSColor(calibratedRed: 1, green: 0, blue: 0, alpha: 1),
    NSColor(calibratedWhite: 0.5, alpha: 0.5)
], times: [0, 1])
let colorArchive = try tilePlist(colorEmitter)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: colorArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("emitter-colors." + suffix))
}

colorEmitter.particleColorBlendFactorRange = 1
let blendArchive = try tilePlist(colorEmitter)
try PropertyListSerialization.data(fromPropertyList: blendArchive, format: .binary, options: 0)
    .write(to: directory.appendingPathComponent("emitter-blend.sks"))

let textureSizedEmitter = SKEmitterNode()
textureSizedEmitter.particleTexture = tileTexture
textureSizedEmitter.particleBirthRate = 1
textureSizedEmitter.numParticlesToEmit = 1
textureSizedEmitter.particleLifetime = 10
let textureSizedArchive = try tilePlist(textureSizedEmitter)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: textureSizedArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("emitter-texture-size." + suffix))
}

let animationScene = SKScene(size: CGSize(width: 100, height: 100))
for (name, restore) in [("once", false), ("restore", true), ("loop", false), ("fixed", false)] {
    let originalTexture = SKTexture(rect: CGRect(x: 0, y: 0, width: 0.25, height: 1), in: tileTexture)
    let sprite = SKSpriteNode(texture: originalTexture, size: CGSize(width: 12, height: 8))
    sprite.name = name
    let flipbook = SKAction.animate(with: [croppedTile, tileTexture], timePerFrame: 0.25,
        resize: name != "fixed", restore: restore)
    let action = name == "loop" ? SKAction.repeatForever(SKAction.group([flipbook]))
        : SKAction.sequence([SKAction.wait(forDuration: 0.25), flipbook])
    sprite.run(action, withKey: "flipbook")
    animationScene.addChild(sprite)
}
let animationArchive = try tilePlist(animationScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: animationArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("texture-actions." + suffix))
}

let screenScene = SKScene(size: CGSize(width: 100, height: 100))
let screenSprite = SKSpriteNode(texture: tileTexture)
screenSprite.blendMode = .screen
screenScene.addChild(screenSprite)
let screenEmitter = SKEmitterNode()
screenEmitter.particleBirthRate = 1
screenEmitter.particleLifetime = 10
screenEmitter.particleSize = CGSize(width: 8, height: 8)
screenEmitter.particleBlendMode = .screen
screenScene.addChild(screenEmitter)
let screenArchive = try tilePlist(screenScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: screenArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("screen-blend." + suffix))
}

let actionLibrary = try tilePlist(["actions": [
    "Move": SKAction.moveBy(x: 20, y: 10, duration: 1),
    "Flipbook": SKAction.animate(with: [croppedTile, tileTexture], timePerFrame: 0.25)
]])
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: actionLibrary, format: format, options: 0)
        .write(to: directory.appendingPathComponent("action-library." + suffix))
}

let referenceTarget = SKScene(size: CGSize(width: 100, height: 100))
let referencedSprite = SKSpriteNode(texture: tileTexture)
referencedSprite.name = "content"
referencedSprite.position = CGPoint(x: 5, y: 7)
referenceTarget.addChild(referencedSprite)
let referenceScene = SKScene(size: CGSize(width: 200, height: 100))
for x in [20, 80] {
    guard let reference = SKReferenceNode(fileNamed: "ReferenceTarget") else { fatalError("Missing reference node") }
    reference.name = "instance-\(x)"
    reference.position = CGPoint(x: x, y: 10)
    referenceScene.addChild(reference)
}
for (name, root) in [("references", referenceScene), ("reference-target", referenceTarget)] {
    let archive = try tilePlist(root)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: archive, format: format, options: 0)
            .write(to: directory.appendingPathComponent(name + "." + suffix))
    }
}

// Set duration explicitly so generation does not depend on a bundled audio asset.
let waitingSound = SKAction.playSoundFileNamed("beep.wav", waitForCompletion: true)
waitingSound.duration = 0.25
let immediateSound = SKAction.playSoundFileNamed("beep.wav", waitForCompletion: false)
let soundScene = SKScene(size: CGSize(width: 100, height: 100))
for (name, action) in [("waiting", waitingSound), ("immediate", immediateSound)] {
    let node = SKNode()
    node.name = name
    node.run(SKAction.sequence([action, SKAction.moveBy(x: 10, y: 0, duration: 0.25)]), withKey: "sound")
    soundScene.addChild(node)
}
for (name, root): (String, Any) in [("sound-actions", soundScene),
    ("sound-library", ["actions": ["Beep": SKAction.repeat(waitingSound, count: 2)]])] {
    let archive = try tilePlist(root)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: archive, format: format, options: 0)
            .write(to: directory.appendingPathComponent(name + "." + suffix))
    }
}

let compoundScene = SKScene(size: CGSize(width: 200, height: 200))
compoundScene.physicsWorld.gravity = .zero
let compoundNode = SKNode()
compoundNode.physicsBody = SKPhysicsBody(bodies: [
    SKPhysicsBody(circleOfRadius: 12, center: CGPoint(x: 2, y: 3)),
    SKPhysicsBody(rectangleOf: CGSize(width: 30, height: 20), center: CGPoint(x: 40, y: 5))
])
compoundNode.physicsBody?.mass = 2
compoundNode.physicsBody?.linearDamping = 0
compoundNode.physicsBody?.velocity = CGVector(dx: 10, dy: 0)
compoundScene.addChild(compoundNode)
let compoundArchive = try tilePlist(compoundScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: compoundArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("compound-physics." + suffix))
}

let edgeScene = SKScene(size: CGSize(width: 400, height: 200))
let edgePath = CGMutablePath()
edgePath.move(to: CGPoint(x: 10, y: 20))
edgePath.addLine(to: CGPoint(x: 40, y: 20))
edgePath.addLine(to: CGPoint(x: 40, y: 60))
let edgeBodies = [
    SKPhysicsBody(edgeFrom: CGPoint(x: 2, y: 3), to: CGPoint(x: 40, y: 5)),
    SKPhysicsBody(edgeChainFrom: edgePath),
    SKPhysicsBody(edgeLoopFrom: edgePath),
    SKPhysicsBody(edgeLoopFrom: CGRect(x: 10, y: 20, width: 30, height: 40))
]
for (index, body) in edgeBodies.enumerated() {
    let node = SKNode()
    node.position.x = CGFloat(index * 100)
    node.physicsBody = body
    body.velocity = CGVector(dx: 10, dy: 20)
    body.angularVelocity = 1
    edgeScene.addChild(node)
}
let edgeArchive = try tilePlist(edgeScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: edgeArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("edge-physics." + suffix))
}

let pinnedScene = SKScene(size: CGSize(width: 400, height: 400))
let pinnedNode = SKNode()
pinnedNode.position = CGPoint(x: 100, y: 200)
pinnedNode.physicsBody = SKPhysicsBody(circleOfRadius: 12, center: CGPoint(x: 30, y: 0))
pinnedNode.physicsBody?.pinned = true
pinnedNode.physicsBody?.angularDamping = 0
pinnedScene.addChild(pinnedNode)
let pinnedArchive = try tilePlist(pinnedScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: pinnedArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("pinned-physics." + suffix))
}

@objc(FixtureGameScene) final class FixtureGameScene: SKScene {
    override class var supportsSecureCoding: Bool { true }
    override func encode(with coder: NSCoder) {
        super.encode(with: coder)
        coder.encode(42, forKey: "customScore")
    }
}
@objc(FixtureGameSprite) final class FixtureGameSprite: SKSpriteNode {
    override class var supportsSecureCoding: Bool { true }
}
let customScene = FixtureGameScene(size: CGSize(width: 320, height: 240))
customScene.name = "custom-scene"
let customSprite = FixtureGameSprite(color: .red, size: CGSize(width: 20, height: 30))
customSprite.name = "custom-sprite"
customSprite.position = CGPoint(x: 40, y: 50)
customScene.addChild(customSprite)
let customArchive = try tilePlist(customScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: customArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("custom-classes." + suffix))
}

let colorScene = SKScene(size: CGSize(width: 200, height: 100))
let colorActions = [
    SKAction.colorize(with: .red, colorBlendFactor: 0.75, duration: 2),
    SKAction.colorize(withColorBlendFactor: 0.2, duration: 2),
    SKAction.repeat(SKAction.sequence([
        SKAction.colorize(with: .red, colorBlendFactor: 1, duration: 0.5),
        SKAction.colorize(with: .blue, colorBlendFactor: 0, duration: 0.5)
    ]), count: 2)
]
for (index, action) in colorActions.enumerated() {
    let sprite = SKSpriteNode(color: .blue, size: CGSize(width: 20, height: 20))
    sprite.colorBlendFactor = index == 1 ? 0.8 : 0
    sprite.position.x = CGFloat(index * 40)
    sprite.run(action, withKey: "color")
    colorScene.addChild(sprite)
}
let colorActionArchive = try tilePlist(colorScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: colorActionArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("color-actions." + suffix))
}
let axisScaleScene = SKScene(size: CGSize(width: 200, height: 100))
for action in [
    SKAction.scaleX(to: 4, duration: 2),
    SKAction.scaleY(to: -2, duration: 2),
    SKAction.group([SKAction.scaleX(to: 4, duration: 2), SKAction.scaleY(to: -2, duration: 2)])
] {
    let node = SKNode()
    node.xScale = 2
    node.yScale = 3
    node.run(action, withKey: "scale")
    axisScaleScene.addChild(node)
}
let axisScaleArchive = try tilePlist(axisScaleScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: axisScaleArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("axis-scale-actions." + suffix))
}

let resizeScene = SKScene(size: CGSize(width: 200, height: 100))
for action in [
    SKAction.resize(toWidth: 40, height: 60, duration: 2),
    SKAction.resize(toWidth: 40, duration: 2),
    SKAction.resize(toHeight: 60, duration: 2),
    SKAction.group([SKAction.resize(toWidth: 40, duration: 2), SKAction.resize(toHeight: 60, duration: 2)]),
    SKAction.resize(byWidth: 10, height: -10, duration: 2),
    SKAction.repeat(SKAction.resize(byWidth: 10, height: -5, duration: 1), count: 2)
] {
    let sprite = SKSpriteNode(color: .blue, size: CGSize(width: 20, height: 30))
    sprite.run(action, withKey: "resize")
    resizeScene.addChild(sprite)
}
let resizeArchive = try tilePlist(resizeScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: resizeArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("resize-actions." + suffix))
}

let sizeScaleScene = SKScene(size: CGSize(width: 200, height: 100))
for action in [
    SKAction.scale(to: CGSize(width: 80, height: 90), duration: 2),
    SKAction.sequence([
        SKAction.resize(toWidth: 40, height: 60, duration: 1),
        SKAction.scale(to: CGSize(width: 80, height: 120), duration: 1)
    ])
] {
    let sprite = SKSpriteNode(color: .blue, size: CGSize(width: 20, height: 30))
    sprite.xScale = 2
    sprite.yScale = 1
    sprite.run(action, withKey: "size-scale")
    sizeScaleScene.addChild(sprite)
}
let sizeScaleArchive = try tilePlist(sizeScaleScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: sizeScaleArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("size-scale-actions." + suffix))
}

let setTextureScene = SKScene(size: CGSize(width: 100, height: 100))
for resize in [false, true] {
    let sprite = SKSpriteNode(color: .white, size: CGSize(width: 12, height: 8))
    sprite.run(.sequence([
        .wait(forDuration: 0.5),
        .setTexture(croppedTile, resize: resize),
        .wait(forDuration: 0.5),
        .setTexture(tileTexture, resize: resize)
    ]), withKey: "texture")
    setTextureScene.addChild(sprite)
}
let setTextureArchive = try tilePlist(setTextureScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: setTextureArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("set-texture-actions." + suffix))
}

let speedScene = SKScene(size: CGSize(width: 100, height: 100))
for (initialSpeed, action) in [
    (CGFloat(1), SKAction.speed(to: 2, duration: 2)),
    (CGFloat(2), SKAction.speed(by: 0.5, duration: 2)),
    (CGFloat(1), SKAction.speed(to: 0, duration: 0))
] {
    let node = SKNode()
    node.speed = initialSpeed
    node.run(action, withKey: "speed")
    speedScene.addChild(node)
}
let speedArchive = try tilePlist(speedScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: speedArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("speed-actions." + suffix))
}

let reversedScene = SKScene(size: CGSize(width: 100, height: 100))
for action in [
    SKAction.moveBy(x: 10, y: -20, duration: 2),
    SKAction.rotate(byAngle: 1, duration: 2),
    SKAction.resize(byWidth: 10, height: -10, duration: 2)
] {
    let sprite = SKSpriteNode(color: .white, size: CGSize(width: 20, height: 30))
    sprite.position = CGPoint(x: 5, y: 7)
    sprite.zRotation = 0.5
    sprite.run(.sequence([action.reversed(), action]), withKey: "round-trip")
    reversedScene.addChild(sprite)
}
let reversedArchive = try tilePlist(reversedScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: reversedArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("reversed-actions." + suffix))
}

let reversedScaleScene = SKScene(size: CGSize(width: 100, height: 100))
let relativeScale = SKAction.scaleX(by: 2, y: 4, duration: 2)
for action in [
    SKAction.sequence([relativeScale.reversed(), relativeScale]),
    SKAction.sequence([.moveBy(x: 10, y: 0, duration: 2), relativeScale]).reversed(),
    SKAction.group([.moveBy(x: 10, y: 0, duration: 2), relativeScale]).reversed()
] {
    let node = SKNode()
    node.xScale = 2
    node.yScale = 4
    node.run(action, withKey: "reversed-scale")
    reversedScaleScene.addChild(node)
}
let reversedScaleArchive = try tilePlist(reversedScaleScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: reversedScaleArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("reversed-scale-actions." + suffix))
}

let reversedSpeedScene = SKScene(size: CGSize(width: 100, height: 100))
let reversedSpeed = SKAction.speed(by: 2, duration: 2).reversed()
// This SDK resets reversed speed duration to zero. Cover both native output and
// an explicitly assigned duration, preserving each archive's actual timing.
let timedReversedSpeed = SKAction.speed(by: 2, duration: 2).reversed()
timedReversedSpeed.duration = 2
for action in [reversedSpeed, timedReversedSpeed] {
    let node = SKNode()
    node.run(action, withKey: "reversed-speed")
    reversedSpeedScene.addChild(node)
}
let reversedSpeedArchive = try tilePlist(reversedSpeedScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: reversedSpeedArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("reversed-speed-actions." + suffix))
}

let childActionScene = SKScene(size: CGSize(width: 100, height: 100))
let childActionTarget = SKSpriteNode(color: .white, size: CGSize(width: 12, height: 8))
childActionTarget.name = "target"
childActionScene.addChild(childActionTarget)
childActionScene.run(.sequence([
    .wait(forDuration: 0.5),
    .run(.group([.moveBy(x: 10, y: 0, duration: 1), .setTexture(croppedTile, resize: true)]), onChildWithName: "target"),
    .moveBy(x: 1, y: 0, duration: 0),
    .run(.moveBy(x: 100, y: 0, duration: 0), onChildWithName: "missing")
]), withKey: "dispatch")
let childActionArchive = try tilePlist(childActionScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: childActionArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("child-actions." + suffix))
}

let childPathScene = SKScene(size: CGSize(width: 100, height: 100))
for index in 0..<3 {
    let container = SKNode()
    container.name = "container"
    if index > 0 {
        let target = SKNode()
        target.name = "target"
        container.addChild(target)
    }
    childPathScene.addChild(container)
}
childPathScene.run(.run(.moveBy(x: 10, y: 0, duration: 1), onChildWithName: "container/target"))
let childPathArchive = try tilePlist(childPathScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: childPathArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("child-path-actions." + suffix))
}

let rootPathScene = SKScene(size: CGSize(width: 100, height: 100))
let rootPathCaller = SKNode()
rootPathCaller.name = "caller"
let localTarget = SKNode()
localTarget.name = "target"
rootPathCaller.addChild(localTarget)
let rootTarget = SKNode()
rootTarget.name = "target"
rootPathScene.addChild(rootPathCaller)
rootPathScene.addChild(rootTarget)
rootPathCaller.run(.run(.moveBy(x: 10, y: 0, duration: 1), onChildWithName: "/target"))
let rootPathArchive = try tilePlist(rootPathScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: rootPathArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("root-path-actions." + suffix))
}

let parentPathScene = SKScene(size: CGSize(width: 100, height: 100))
let parentPathCaller = SKNode()
parentPathCaller.name = "caller"
let siblingTarget = SKNode()
siblingTarget.name = "target"
parentPathScene.addChild(parentPathCaller)
parentPathScene.addChild(siblingTarget)
parentPathCaller.run(.group([
    .run(.moveBy(x: 10, y: 0, duration: 1), onChildWithName: "../target"),
    .run(.moveBy(x: 0, y: 5, duration: 1), onChildWithName: ".")
]))
let parentPathArchive = try tilePlist(parentPathScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: parentPathArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("parent-path-actions." + suffix))
}

let recursivePathScene = SKScene(size: CGSize(width: 100, height: 100))
let outsideTarget = SKNode()
outsideTarget.name = "target"
recursivePathScene.addChild(outsideTarget)
let recursiveCaller = SKNode()
recursiveCaller.name = "caller"
let nestedContainer = SKNode()
let nestedTarget = SKNode()
nestedTarget.name = "target"
nestedContainer.addChild(nestedTarget)
recursiveCaller.addChild(nestedContainer)
recursivePathScene.addChild(recursiveCaller)
recursiveCaller.run(.group([
    .run(.moveBy(x: 10, y: 0, duration: 1), onChildWithName: "//target"),
    .run(.moveBy(x: 0, y: 5, duration: 1), onChildWithName: ".//target")
]))
let recursivePathArchive = try tilePlist(recursivePathScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: recursivePathArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("recursive-path-actions." + suffix))
}

let embeddedSearchScene = SKScene(size: CGSize(width: 100, height: 100))
let unrelatedTarget = SKNode()
unrelatedTarget.name = "target"
embeddedSearchScene.addChild(unrelatedTarget)
let searchContainer = SKNode()
searchContainer.name = "container"
let searchWrapper = SKNode()
let searchTarget = SKNode()
searchTarget.name = "target"
searchWrapper.addChild(searchTarget)
searchContainer.addChild(searchWrapper)
embeddedSearchScene.addChild(searchContainer)
embeddedSearchScene.run(.run(.moveBy(x: 10, y: 0, duration: 1), onChildWithName: "container//target"))
let embeddedSearchArchive = try tilePlist(embeddedSearchScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: embeddedSearchArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("embedded-search-actions." + suffix))
}

let wildcardScene = SKScene(size: CGSize(width: 100, height: 100))
for name in ["friend", "enemy", "enemy2"] {
    let node = SKNode()
    node.name = name
    wildcardScene.addChild(node)
}
wildcardScene.run(.run(.moveBy(x: 10, y: 0, duration: 1), onChildWithName: "enemy*"))
let wildcardArchive = try tilePlist(wildcardScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: wildcardArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("wildcard-actions." + suffix))
}

let bracketScene = SKScene(size: CGSize(width: 100, height: 100))
for name in ["enemy0", "enemy2", "enemy3"] {
    let node = SKNode()
    node.name = name
    bracketScene.addChild(node)
}
bracketScene.run(.run(.moveBy(x: 10, y: 0, duration: 1), onChildWithName: "enemy[1-3]"))
let bracketArchive = try tilePlist(bracketScene)
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: bracketArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("bracket-actions." + suffix))
}

// A body traced from an L-shaped image: a 20-pixel column on the left of a 64x48 image and an
// 18-row bar along its bottom. SpriteKit archives the traced convex polygons, not the image.
func textureBodyArchive() throws -> [String: Any] {
    let width = 64, height = 48
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    for y in 0 ..< height {
        for x in 0 ..< width where x < 20 || y >= 30 {
            pixels.replaceSubrange((y * width + x) * 4 ..< (y * width + x) * 4 + 4, with: [255, 255, 255, 255])
        }
    }
    let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let traced = SKTexture(cgImage: context.makeImage()!)
    let textureScene = SKScene(size: CGSize(width: 200, height: 200))
    let textureNode = SKSpriteNode(color: .white, size: CGSize(width: 64, height: 48))
    textureNode.physicsBody = SKPhysicsBody(texture: traced, size: textureNode.size)
    textureScene.addChild(textureNode)
    return try tilePlist(textureScene)
}
let textureBody = try textureBodyArchive()
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: textureBody, format: format, options: 0)
        .write(to: directory.appendingPathComponent("texture-physics." + suffix))
}

// One node per constraint kind, each starting outside its limits; "target" and "reference"
// are referred to by the constraints.
func constraintScene() -> SKScene {
    let scene = SKScene(size: CGSize(width: 400, height: 400))
    scene.physicsWorld.gravity = .zero
    let target = SKNode()
    target.name = "target"
    target.position = CGPoint(x: 10, y: 10)
    scene.addChild(target)
    let reference = SKNode()
    reference.name = "reference"
    reference.position = CGPoint(x: 50, y: 0)
    reference.zRotation = .pi / 2
    scene.addChild(reference)
    func constrained(_ name: String, at position: CGPoint, rotation: CGFloat = 0, _ constraints: [SKConstraint]) {
        let node = SKNode()
        node.name = name
        node.position = position
        node.zRotation = rotation
        node.constraints = constraints
        scene.addChild(node)
    }
    constrained("position", at: CGPoint(x: 150, y: -20), [.positionX(SKRange(lowerLimit: 0, upperLimit: 100)),
        .positionY(SKRange(lowerLimit: 0))])
    let inReference = SKConstraint.positionY(SKRange(upperLimit: 0))
    inReference.referenceNode = reference
    constrained("referencePosition", at: CGPoint(x: 20, y: 60), [inReference])
    constrained("distance", at: CGPoint(x: 110, y: 10), [.distance(SKRange(upperLimit: 50), to: target)])
    constrained("distancePoint", at: CGPoint(x: 0, y: 0), [.distance(SKRange(upperLimit: 5), to: CGPoint(x: 100, y: 0))])
    constrained("distanceInNode", at: CGPoint(x: 0, y: 0),
        [.distance(SKRange(lowerLimit: 40), to: CGPoint(x: 10, y: 0), in: target)])
    constrained("orient", at: .zero, rotation: 2, [.orient(to: target, offset: SKRange(lowerLimit: -0.5, upperLimit: 0.5))])
    constrained("orientPoint", at: .zero, [.orient(to: CGPoint(x: -100, y: 0), offset: SKRange(constantValue: 0.25))])
    constrained("rotation", at: .zero, rotation: 3, [.zRotation(SKRange(lowerLimit: -0.5, upperLimit: 0.5))])
    let disabled = SKConstraint.positionX(SKRange(upperLimit: 0))
    disabled.enabled = false
    constrained("disabled", at: CGPoint(x: 30, y: 0), [disabled])
    return scene
}
let constraintArchive = try tilePlist(constraintScene())
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: constraintArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("constraints." + suffix))
}

// Audio nodes: looping background music named without an extension, and a one-shot sound.
func audioScene() -> SKScene {
    let scene = SKScene(size: CGSize(width: 400, height: 400))
    let music = SKAudioNode(fileNamed: "beep")
    music.name = "music"
    scene.addChild(music)
    let chime = SKAudioNode(fileNamed: "beep.wav")
    chime.name = "chime"
    chime.autoplayLooped = false
    chime.position = CGPoint(x: 100, y: 0)
    scene.addChild(chime)
    return scene
}
let audioArchive = try tilePlist(audioScene())
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: audioArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("audio-nodes." + suffix))
}

// Video nodes: one at the video's own size, and one given a size and an anchor point, which
// SpriteKit doesn't archive.
func videoScene() -> SKScene {
    let scene = SKScene(size: CGSize(width: 400, height: 400))
    let intro = SKVideoNode(fileNamed: "counter.mp4")
    intro.name = "intro"
    intro.position = CGPoint(x: 100, y: 200)
    scene.addChild(intro)
    let panel = SKVideoNode(fileNamed: "counter.mp4")
    panel.name = "panel"
    panel.size = CGSize(width: 20, height: 30)
    panel.anchorPoint = CGPoint(x: 0.25, y: 0.75)
    panel.position = CGPoint(x: 300, y: 100)
    scene.addChild(panel)
    return scene
}
let videoArchive = try tilePlist(videoScene())
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: videoArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("video-nodes." + suffix))
}

// Field nodes: each body is moved only by the fields in its own category, so each pair of a
// field and a body is a separate experiment.
func fieldScene() -> SKScene {
    let scene = SKScene(size: CGSize(width: 1000, height: 1000))
    scene.anchorPoint = .zero
    scene.physicsWorld.gravity = .zero
    func body(_ name: String, at point: CGPoint, mask: UInt32, charge: CGFloat = 0, velocity: CGVector = .zero, density: CGFloat = 1) {
        let node = SKNode()
        node.name = name
        node.position = point
        let body = SKPhysicsBody(circleOfRadius: 10)
        body.density = density
        body.linearDamping = 0
        body.angularDamping = 0
        body.allowsRotation = false
        body.fieldBitMask = mask
        body.categoryBitMask = 0
        body.collisionBitMask = 0
        body.charge = charge
        body.velocity = velocity
        node.physicsBody = body
        scene.addChild(node)
    }
    func add(_ field: SKFieldNode, _ name: String, at point: CGPoint, category: UInt32) {
        field.name = name
        field.position = point
        field.categoryBitMask = category
        scene.addChild(field)
    }
    let linear = SKFieldNode.linearGravityField(withVector: vector_float3(0.5, -1, 0))
    linear.strength = 2
    linear.zRotation = 0.5
    linear.region = SKRegion(size: CGSize(width: 400, height: 300))
    add(linear, "linear", at: CGPoint(x: 150, y: 800), category: 1)
    body("linear-body", at: CGPoint(x: 150, y: 820), mask: 1)
    let radial = SKFieldNode.radialGravityField()
    radial.falloff = 1
    radial.minimumRadius = 20
    add(radial, "radial", at: CGPoint(x: 500, y: 800), category: 2)
    body("radial-body", at: CGPoint(x: 650, y: 800), mask: 2)
    let spring = SKFieldNode.springField()
    spring.strength = 0.5
    add(spring, "spring", at: CGPoint(x: 850, y: 800), category: 4)
    body("spring-body", at: CGPoint(x: 900, y: 820), mask: 4)
    let electric = SKFieldNode.electricField()
    electric.strength = 0.003
    add(electric, "electric", at: CGPoint(x: 150, y: 500), category: 8)
    body("electric-body", at: CGPoint(x: 220, y: 500), mask: 8, charge: 2)
    let vortex = SKFieldNode.vortexField()
    vortex.strength = 0.002
    add(vortex, "vortex", at: CGPoint(x: 500, y: 500), category: 16)
    body("vortex-body", at: CGPoint(x: 560, y: 500), mask: 16, density: 4)
    let drag = SKFieldNode.dragField()
    drag.strength = 0.05
    add(drag, "drag", at: CGPoint(x: 850, y: 500), category: 32)
    body("drag-body", at: CGPoint(x: 800, y: 450), mask: 32, velocity: CGVector(dx: 300, dy: 100))
    let magnetic = SKFieldNode.magneticField()
    magnetic.strength = 0.05
    add(magnetic, "magnetic", at: CGPoint(x: 150, y: 200), category: 64)
    body("magnetic-body", at: CGPoint(x: 250, y: 200), mask: 64, charge: 1, velocity: CGVector(dx: 0, dy: 200))
    let velocity = SKFieldNode.velocityField(withVector: vector_float3(0.5, 0.2, 0))
    velocity.region = SKRegion(radius: 80)
    add(velocity, "velocity", at: CGPoint(x: 500, y: 200), category: 128)
    body("velocity-body", at: CGPoint(x: 480, y: 200), mask: 128)
    // The exclusive field wins inside its region; outside it the radial field pulls.
    let exclusive = SKFieldNode.linearGravityField(withVector: vector_float3(0, -1, 0))
    exclusive.isExclusive = true
    exclusive.region = SKRegion(size: CGSize(width: 200, height: 100))
    add(exclusive, "exclusive", at: CGPoint(x: 850, y: 200), category: 256)
    let pull = SKFieldNode.radialGravityField()
    pull.strength = 5
    add(pull, "pull", at: CGPoint(x: 950, y: 200), category: 256)
    body("exclusive-body", at: CGPoint(x: 850, y: 220), mask: 256)
    // Decoded but acting on nothing: noise, a disabled turbulence field, and combined regions.
    let noise = SKFieldNode.noiseField(withSmoothness: 0.4, animationSpeed: 2)
    noise.region = SKRegion(path: CGPath(ellipseIn: CGRect(x: -40, y: -20, width: 80, height: 40), transform: nil))
    add(noise, "noise", at: CGPoint(x: 500, y: 950), category: 0x8000_0000)
    let turbulence = SKFieldNode.turbulenceField(withSmoothness: 1, animationSpeed: 0.5)
    turbulence.isEnabled = false
    turbulence.region = SKRegion(radius: 30).byDifference(from: SKRegion(size: CGSize(width: 10, height: 10))).inverse()
    add(turbulence, "turbulence", at: CGPoint(x: 600, y: 950), category: 0x8000_0000)
    return scene
}
let fieldArchive = try tilePlist(fieldScene())
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: fieldArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("fields." + suffix))
}

// Effect nodes without filters: each column pairs a red and a blue square that overlap, in a
// plain node or an effect node with different opacity and blend modes, over a green background.
func effectScene() -> SKScene {
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(srgbRed: 0, green: 0.5, blue: 0, alpha: 1)
    func group(_ name: String, at position: CGPoint, effect: Bool = true, alpha: CGFloat = 1, blend: SKBlendMode = .alpha,
               childBlend: SKBlendMode = .alpha, childAlpha: CGFloat = 1, rotation: CGFloat = 0, scale: CGFloat = 1) -> SKNode {
        let node: SKNode = effect ? SKEffectNode() : SKNode()
        (node as? SKEffectNode)?.blendMode = blend
        node.name = name
        node.position = position
        node.alpha = alpha
        node.zRotation = rotation
        node.setScale(scale)
        for (color, x) in [(NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), -15.0), (NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1), 15.0)] {
            let square = SKSpriteNode(color: color, size: CGSize(width: 60, height: 40))
            square.position = CGPoint(x: x, y: 0)
            square.blendMode = childBlend
            square.alpha = childAlpha
            node.addChild(square)
        }
        scene.addChild(node)
        return node
    }
    _ = group("plainAlpha", at: CGPoint(x: 80, y: 560), effect: false, alpha: 0.5)
    _ = group("groupAlpha", at: CGPoint(x: 240, y: 560), alpha: 0.5)
    _ = group("groupAdd", at: CGPoint(x: 400, y: 560), blend: .add)
    _ = group("childrenAdd", at: CGPoint(x: 560, y: 560), childBlend: .add)
    _ = group("childAlpha", at: CGPoint(x: 720, y: 560), childAlpha: 0.5)
    _ = group("groupMultiply", at: CGPoint(x: 880, y: 560), blend: .multiply)
    _ = group("groupScreen", at: CGPoint(x: 80, y: 400), blend: .screen)
    _ = group("groupReplace", at: CGPoint(x: 240, y: 400), blend: .replace, childAlpha: 0.5)
    let disabled = group("disabled", at: CGPoint(x: 400, y: 400), alpha: 0.5) as! SKEffectNode
    disabled.shouldEnableEffects = false
    _ = group("transformed", at: CGPoint(x: 600, y: 380), alpha: 0.5, rotation: 0.5, scale: 1.5)
    let outer = group("nested", at: CGPoint(x: 160, y: 200), alpha: 0.5)
    let inner = SKEffectNode()
    inner.alpha = 0.5
    inner.position = CGPoint(x: 0, y: -50)
    let square = SKSpriteNode(color: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1), size: CGSize(width: 40, height: 40))
    inner.addChild(square)
    let overlap = SKSpriteNode(color: NSColor(srgbRed: 1, green: 1, blue: 0, alpha: 1), size: CGSize(width: 40, height: 40))
    overlap.position = CGPoint(x: 20, y: 10)
    inner.addChild(overlap)
    outer.addChild(inner)
    return scene
}
let effectArchive = try tilePlist(effectScene())
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: effectArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("effect-nodes." + suffix))
}

// Lit sprites in their own folder with their images, so the SpriteKit comparison finds them:
// a white and an orange sprite under two lights with falloff, and two sprites with a normal map
// of vertical ridges, one rotated, under a red light without falloff; one sprite stays unlit.
func writeLightingFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Lighting")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    func png(_ name: String, _ pixel: (Int, Int) -> (UInt8, UInt8, UInt8)) throws {
        var pixels = [UInt8](repeating: 255, count: 64 * 64 * 4)
        for y in 0 ..< 64 {
            for x in 0 ..< 64 {
                let (red, green, blue) = pixel(x, y)
                pixels.replaceSubrange((y * 64 + x) * 4 ..< (y * 64 + x) * 4 + 3, with: [red, green, blue])
            }
        }
        let context = CGContext(data: &pixels, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 256,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let image = NSBitmapImageRep(cgImage: context.makeImage()!)
        try image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
    }
    try png("white") { _, _ in (255, 255, 255) }
    try png("orange") { _, _ in (255, 160, 64) }
    try png("ridges") { x, _ in
        let tilt = sin(Double(x) / 64 * 2 * .pi * 3) * 0.7
        return (UInt8((sin(tilt) * 0.5 + 0.5) * 255), 128, UInt8((cos(tilt) * 0.5 + 0.5) * 255))
    }
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.1, alpha: 1)
    func sprite(_ name: String, _ image: String, at position: CGPoint, size: CGSize, mask: UInt32,
                normal: String? = nil, rotation: CGFloat = 0) {
        let sprite = SKSpriteNode(texture: SKTexture(imageNamed: image), size: size)
        sprite.name = name
        sprite.position = position
        sprite.zRotation = rotation
        sprite.lightingBitMask = mask
        sprite.normalTexture = normal.map { SKTexture(imageNamed: $0) }
        scene.addChild(sprite)
    }
    sprite("white", "white", at: CGPoint(x: 250, y: 450), size: CGSize(width: 460, height: 300), mask: 1)
    sprite("orange", "orange", at: CGPoint(x: 720, y: 450), size: CGSize(width: 400, height: 300), mask: 1)
    sprite("ridges", "white", at: CGPoint(x: 250, y: 150), size: CGSize(width: 400, height: 220), mask: 2, normal: "ridges")
    sprite("turned", "white", at: CGPoint(x: 720, y: 150), size: CGSize(width: 300, height: 200), mask: 2, normal: "ridges",
           rotation: 0.6)
    sprite("unlit", "white", at: CGPoint(x: 480, y: 320), size: CGSize(width: 60, height: 60), mask: 0)
    func light(_ name: String, at position: CGPoint, falloff: CGFloat, color: NSColor, ambient: NSColor = .black,
               category: UInt32) {
        let light = SKLightNode()
        light.name = name
        light.position = position
        light.falloff = falloff
        light.lightColor = color
        light.ambientColor = ambient
        light.categoryBitMask = category
        scene.addChild(light)
    }
    light("lamp", at: CGPoint(x: 300, y: 480), falloff: 1, color: .white, ambient: NSColor(white: 0.15, alpha: 1), category: 1)
    light("warm", at: CGPoint(x: 760, y: 420), falloff: 0.5, color: NSColor(srgbRed: 1, green: 0.8, blue: 0.6, alpha: 1),
          category: 1)
    light("red", at: CGPoint(x: 500, y: 150), falloff: 0, color: NSColor(srgbRed: 1, green: 0.3, blue: 0.3, alpha: 1),
          category: 2)
    let archive = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: archive, format: format, options: 0)
            .write(to: folder.appendingPathComponent("lighting." + suffix))
    }
}
try writeLightingFixture()

/// Lit sprites inside effect nodes, which SpriteKit lights in the image an effect node draws.
func writeLitEffectFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Lighting")
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.1, alpha: 1)
    func sprite(_ name: String, in parent: SKNode, at position: CGPoint, size: CGSize, normal: String? = nil,
                mask: UInt32 = 1) {
        let sprite = SKSpriteNode(texture: SKTexture(imageNamed: "white"), size: size)
        sprite.name = name
        sprite.position = CGPoint(x: position.x - parent.position.x, y: position.y - parent.position.y)
        sprite.lightingBitMask = mask
        sprite.normalTexture = normal.map { SKTexture(imageNamed: $0) }
        parent.addChild(sprite)
    }
    // A plain lit sprite, then effect nodes holding one sprite, a sprite with a far marker that
    // widens the image, and a normal-mapped sprite in a moved, faded effect node.
    sprite("plain", in: scene, at: CGPoint(x: 180, y: 480), size: CGSize(width: 300, height: 220))
    let single = SKEffectNode()
    single.name = "single"
    scene.addChild(single)
    sprite("inside", in: single, at: CGPoint(x: 520, y: 480), size: CGSize(width: 300, height: 220))
    let widened = SKEffectNode()
    widened.name = "widened"
    scene.addChild(widened)
    sprite("widened sprite", in: widened, at: CGPoint(x: 220, y: 170), size: CGSize(width: 340, height: 240))
    let marker = SKSpriteNode(color: NSColor(srgbRed: 0.9, green: 0.3, blue: 0.2, alpha: 1), size: CGSize(width: 12, height: 12))
    marker.name = "marker"
    marker.position = CGPoint(x: 470, y: 30)
    widened.addChild(marker)
    let moved = SKEffectNode()
    moved.name = "moved"
    moved.position = CGPoint(x: 700, y: 200)
    moved.alpha = 0.9
    scene.addChild(moved)
    sprite("ridged", in: moved, at: CGPoint(x: 760, y: 220), size: CGSize(width: 320, height: 260), normal: "ridges")
    for (name, position, falloff) in [("left", CGPoint(x: 330, y: 400), CGFloat(1)), ("right", CGPoint(x: 700, y: 260), 0.5)] {
        let light = SKLightNode()
        light.name = name
        light.position = position
        light.falloff = falloff
        light.ambientColor = NSColor(white: 0.1, alpha: 1)
        scene.addChild(light)
    }
    let archive = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: archive, format: format, options: 0)
            .write(to: folder.appendingPathComponent("lit-effects." + suffix))
    }
}
try writeLitEffectFixture()

/// Two lights' shadows from square, concave and untextured casters, over lit and unlit sprites.
func writeShadowFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Lighting")
    // An L: the left quarter and bottom quarter opaque, the rest transparent.
    let corner = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 64, pixelsHigh: 64, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bitmapFormat: .alphaNonpremultiplied, bytesPerRow: 256, bitsPerPixel: 32)!
    for y in 0 ..< 64 {
        for x in 0 ..< 64 {
            let opaque: UInt8 = x < 16 || y >= 48 ? 255 : 0
            for channel in 0 ..< 3 { corner.bitmapData![(y * 64 + x) * 4 + channel] = opaque == 0 ? 0 : 90 }
            corner.bitmapData![(y * 64 + x) * 4 + 3] = opaque
        }
    }
    try corner.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("corner.png"))
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.1, alpha: 1)
    func sprite(_ name: String, _ image: String?, color: NSColor = .white, at position: CGPoint, size: CGSize,
                z: CGFloat, lit: UInt32 = 0, casts: UInt32 = 0) {
        let sprite = image.map { SKSpriteNode(texture: SKTexture(imageNamed: $0), size: size) }
            ?? SKSpriteNode(color: color, size: size)
        if image != nil, color != .white {
            sprite.color = color
            sprite.colorBlendFactor = 1
        }
        sprite.name = name
        sprite.position = position
        sprite.zPosition = z
        sprite.lightingBitMask = lit
        sprite.shadowCastBitMask = casts
        scene.addChild(sprite)
    }
    sprite("ground", "white", at: CGPoint(x: 480, y: 320), size: CGSize(width: 940, height: 620), z: 0, lit: 3)
    sprite("panel", nil, color: NSColor(white: 0.6, alpha: 1), at: CGPoint(x: 820, y: 150), size: CGSize(width: 200, height: 120),
           z: 0.5)
    sprite("block", "white", color: NSColor(srgbRed: 1, green: 0.6, blue: 0.2, alpha: 1), at: CGPoint(x: 420, y: 330),
           size: CGSize(width: 70, height: 70), z: 1, casts: 1)
    sprite("corner", "corner", at: CGPoint(x: 200, y: 260), size: CGSize(width: 90, height: 90), z: 1, casts: 3)
    sprite("post", nil, color: NSColor(srgbRed: 0.3, green: 0.8, blue: 0.4, alpha: 1), at: CGPoint(x: 620, y: 330),
           size: CGSize(width: 30, height: 120), z: 1, casts: 2)
    sprite("above", nil, color: NSColor(srgbRed: 0.3, green: 0.4, blue: 1, alpha: 1), at: CGPoint(x: 560, y: 200),
           size: CGSize(width: 120, height: 60), z: 5)
    let lamp = SKLightNode()
    lamp.name = "lamp"
    lamp.position = CGPoint(x: 300, y: 420)
    lamp.falloff = 0.8
    lamp.ambientColor = NSColor(white: 0.2, alpha: 1)
    lamp.categoryBitMask = 1
    scene.addChild(lamp)
    let red = SKLightNode()
    red.name = "red"
    red.position = CGPoint(x: 720, y: 500)
    red.falloff = 0.5
    red.lightColor = NSColor(srgbRed: 0.6, green: 0.6, blue: 1, alpha: 1)
    red.shadowColor = NSColor(srgbRed: 0.8, green: 0, blue: 0, alpha: 0.6)
    red.categoryBitMask = 2
    scene.addChild(red)
    let archive = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: archive, format: format, options: 0)
            .write(to: folder.appendingPathComponent("shadows." + suffix))
    }
}
try writeShadowFixture()

func writeShaderFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Shaders")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    func png(_ name: String, _ pixel: (Int, Int) -> (UInt8, UInt8, UInt8, UInt8)) throws {
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 64, pixelsHigh: 64, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bitmapFormat: .alphaNonpremultiplied, bytesPerRow: 256, bitsPerPixel: 32)!
        for y in 0 ..< 64 {
            for x in 0 ..< 64 {
                let (red, green, blue, alpha) = pixel(x, y)
                let offset = (y * 64 + x) * 4
                image.bitmapData![offset] = red
                image.bitmapData![offset + 1] = green
                image.bitmapData![offset + 2] = blue
                image.bitmapData![offset + 3] = alpha
            }
        }
        try image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
    }
    // Opaque gold and half-transparent blue stripes; a mask whose top-left quarter is black.
    try png("stripes") { x, _ in x / 8 % 2 == 0 ? (255, 200, 40, 255) : (40, 120, 255, 128) }
    try png("mask") { x, y in x < 32 && y < 32 ? (0, 0, 0, 255) : (255, 255, 255, 255) }
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.2, alpha: 1)
    func sprite(_ name: String, _ image: String?, at position: CGPoint, size: CGSize, shader: SKShader) -> SKSpriteNode {
        let sprite = image.map { SKSpriteNode(texture: SKTexture(imageNamed: $0), size: size) }
            ?? SKSpriteNode(color: NSColor(white: 0.9, alpha: 1), size: size)
        sprite.name = name
        sprite.position = position
        sprite.shader = shader
        scene.addChild(sprite)
        return sprite
    }
    let inverted = SKShader(source: """
        void main() {
            vec4 color = texture2D(u_texture, v_tex_coord);
            gl_FragColor = vec4(color.a - color.rgb, color.a) * v_color_mix.a;
        }
        """)
    sprite("inverted", "stripes", at: CGPoint(x: 180, y: 480), size: CGSize(width: 280, height: 200), shader: inverted)
        .alpha = 0.8
    let added = sprite("added", "stripes", at: CGPoint(x: 300, y: 380), size: CGSize(width: 160, height: 120), shader: inverted)
    added.blendMode = .add
    added.zRotation = 0.3
    _ = sprite("bands", nil, at: CGPoint(x: 480, y: 480), size: CGSize(width: 240, height: 200), shader: SKShader(source: """
        precision mediump float;
        void main() {
            float band = mod(floor(v_tex_coord.x * 8.0) + floor(v_tex_coord.y * 4.0), 2.0);
            gl_FragColor = vec4(v_tex_coord, band, 1.0) * v_color_mix;
        }
        """))
    let tint = SKShader(source: """
        void main() {
            vec4 color = SKDefaultShading();
            vec3 tinted = mix(color.rgb, u_tint.rgb * color.a, u_strength);
            gl_FragColor = vec4(tinted * (0.5 + a_shift), color.a);
        }
        """)
    tint.uniforms = [SKUniform(name: "u_tint", vectorFloat4: [1, 0.2, 0.6, 1]), SKUniform(name: "u_strength", float: 0.6)]
    tint.attributes = [SKAttribute(name: "a_shift", type: .float)]
    let bright = sprite("bright", "stripes", at: CGPoint(x: 780, y: 480), size: CGSize(width: 240, height: 200), shader: tint)
    bright.setValue(SKAttributeValue(float: 0.5), forAttribute: "a_shift")
    let dim = sprite("dim", "stripes", at: CGPoint(x: 780, y: 180), size: CGSize(width: 240, height: 200), shader: tint)
    dim.setValue(SKAttributeValue(float: 0.1), forAttribute: "a_shift")
    dim.color = NSColor(srgbRed: 0.2, green: 1, blue: 0.3, alpha: 1)
    dim.colorBlendFactor = 0.5
    let masked = SKShader(source: """
        void main() {
            vec4 mask = texture2D(u_mask, v_tex_coord);
            gl_FragColor = SKDefaultShading() * mask.r;
        }
        """)
    masked.uniforms = [SKUniform(name: "u_mask", texture: SKTexture(imageNamed: "mask"))]
    _ = sprite("masked", "stripes", at: CGPoint(x: 180, y: 180), size: CGSize(width: 240, height: 200), shader: masked)
    let turned = SKShader(source: """
        void main() {
            vec2 uv = u_turn * (v_tex_coord - 0.5);
            gl_FragColor = vec4(step(0.0, uv.x), step(0.0, uv.y), 0.5, 1.0);
        }
        """)
    turned.uniforms = [SKUniform(name: "u_turn", matrixFloat2x2: matrix_float2x2(columns: ([0.8, 0.6], [-0.6, 0.8])))]
    _ = sprite("turned", nil, at: CGPoint(x: 480, y: 180), size: CGSize(width: 200, height: 200), shader: turned)
    let archive = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: archive, format: format, options: 0)
            .write(to: folder.appendingPathComponent("shaders." + suffix))
    }
}
try writeShaderFixture()

/// Shaders on an effect node's image, on emitter particles, and on a whole scene.
func writeNodeShaderFixtures() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Shaders")
    func content(in parent: SKNode) {
        let stripes = SKSpriteNode(texture: SKTexture(imageNamed: "stripes"), size: CGSize(width: 240, height: 160))
        stripes.name = "stripes"
        stripes.position = CGPoint(x: 200, y: 450)
        parent.addChild(stripes)
        let block = SKSpriteNode(color: NSColor(srgbRed: 0.9, green: 0.2, blue: 0.4, alpha: 1), size: CGSize(width: 120, height: 120))
        block.name = "block"
        block.position = CGPoint(x: 330, y: 380)
        block.alpha = 0.7
        parent.addChild(block)
    }
    func archive(_ scene: SKScene, _ name: String) throws {
        let plist = try tilePlist(scene)
        for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
            try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
                .write(to: folder.appendingPathComponent(name + "." + suffix))
        }
    }
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.2, alpha: 1)
    // The image flipped upside down with its colors turned, fading across.
    let effect = SKEffectNode()
    effect.name = "flipped"
    effect.alpha = 0.8
    effect.shader = SKShader(source: """
        void main() {
            vec4 color = texture2D(u_texture, vec2(v_tex_coord.x, 1.0 - v_tex_coord.y));
            gl_FragColor = vec4(color.gbr, color.a) * (0.4 + 0.6 * v_tex_coord.x) * v_color_mix.a;
        }
        """)
    scene.addChild(effect)
    content(in: effect)
    // One still particle, shaded by its texture coordinate and color.
    let emitter = SKEmitterNode()
    emitter.name = "sparks"
    emitter.position = CGPoint(x: 700, y: 400)
    emitter.particleTexture = SKTexture(imageNamed: "stripes")
    emitter.particleSize = CGSize(width: 200, height: 160)
    emitter.particleBirthRate = 600
    emitter.numParticlesToEmit = 1
    emitter.particleLifetime = 100
    emitter.particleColor = NSColor(srgbRed: 0.3, green: 0.8, blue: 1, alpha: 1)
    emitter.particleColorBlendFactor = 0.5
    emitter.particleAlpha = 0.6
    emitter.shader = SKShader(source: """
        void main() {
            vec4 color = SKDefaultShading();
            gl_FragColor = vec4(color.rgb * vec3(v_tex_coord, 1.0), color.a);
        }
        """)
    try archive(scene, "effect-shader")
    // SKRenderer doesn't emit particles, so the emitter is only decoded, not compared.
    let emitterScene = SKScene(size: CGSize(width: 960, height: 640))
    emitterScene.addChild(emitter)
    try archive(emitterScene, "emitter-shader")

    // A whole scene drawn darker toward its edges and tinted by height.
    let shaded = SKScene(size: CGSize(width: 960, height: 640))
    shaded.anchorPoint = .zero
    shaded.backgroundColor = NSColor(srgbRed: 0.2, green: 0.3, blue: 0.5, alpha: 1)
    shaded.shouldEnableEffects = true
    shaded.shader = SKShader(source: """
        void main() {
            vec4 color = texture2D(u_texture, v_tex_coord);
            float edge = 1.0 - 0.8 * length(v_tex_coord - vec2(0.5));
            gl_FragColor = vec4(color.rgb * edge * vec3(1.0, 0.7 + 0.3 * v_tex_coord.y, 1.0), color.a);
        }
        """)
    content(in: shaded)
    try archive(shaded, "scene-shader")
}
try writeNodeShaderFixtures()

// Warped sprites: a checker bent by a 2x2 grid at SpriteKit's default subdivision, a 3x3 grid
// drawn without subdivision, an untextured sprite, and a grid moving with a warp action.
func writeWarpFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Warp")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 64, pixelsHigh: 64, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bitmapFormat: .alphaNonpremultiplied, bytesPerRow: 256, bitsPerPixel: 32)!
    for y in 0 ..< 64 {
        for x in 0 ..< 64 {
            // Eight by eight squares, light and dark, tinted red to the right and green downward.
            let light = (x / 8 + y / 8) % 2 == 0
            let offset = (y * 64 + x) * 4
            image.bitmapData![offset] = UInt8(light ? 120 + x * 2 : x * 2)
            image.bitmapData![offset + 1] = UInt8(light ? 120 + y * 2 : y * 2)
            image.bitmapData![offset + 2] = light ? 220 : 60
            image.bitmapData![offset + 3] = 255
        }
    }
    try image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("checker.png"))
    func grid(_ columns: Int, _ rows: Int, _ move: (inout [vector_float2]) -> Void) -> SKWarpGeometryGrid {
        let source = (0 ... rows).flatMap { row in
            (0 ... columns).map { column in vector_float2(Float(column) / Float(columns), Float(row) / Float(rows)) }
        }
        var destination = source
        move(&destination)
        return SKWarpGeometryGrid(columns: columns, rows: rows, sourcePositions: source, destinationPositions: destination)
    }
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.2, alpha: 1)
    func sprite(_ name: String, _ texture: Bool, at position: CGPoint, size: CGSize) -> SKSpriteNode {
        let sprite = texture ? SKSpriteNode(texture: SKTexture(imageNamed: "checker"), size: size)
            : SKSpriteNode(color: NSColor(srgbRed: 0.9, green: 0.5, blue: 0.2, alpha: 1), size: size)
        sprite.name = name
        sprite.position = position
        scene.addChild(sprite)
        return sprite
    }
    let bent = sprite("bent", true, at: CGPoint(x: 200, y: 420), size: CGSize(width: 256, height: 256))
    bent.warpGeometry = grid(2, 2) { $0[4] = vector_float2(0.7, 0.6) }
    let twisted = sprite("twisted", true, at: CGPoint(x: 600, y: 440), size: CGSize(width: 300, height: 200))
    twisted.warpGeometry = grid(3, 3) { points in
        points[5] = vector_float2(0.2, 0.45)
        points[10] = vector_float2(0.8, 0.55)
        points[15] = vector_float2(1.1, 1.05)
    }
    twisted.subdivisionLevels = 0
    twisted.zRotation = 0.2
    let plain = sprite("plain", false, at: CGPoint(x: 220, y: 130), size: CGSize(width: 200, height: 120))
    plain.warpGeometry = grid(1, 1) { $0[3] = vector_float2(1.3, 1.4); $0[0] = vector_float2(-0.2, 0.1) }
    let moving = sprite("moving", true, at: CGPoint(x: 700, y: 150), size: CGSize(width: 160, height: 160))
    moving.warpGeometry = grid(2, 1) { _ in }
    moving.run(SKAction.warp(to: grid(2, 1) { $0[1] = vector_float2(0.5, 0.4); $0[4] = vector_float2(0.5, 1.3) },
        duration: 0.1)!, withKey: "bend")
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("warp." + suffix))
    }
}
try writeWarpFixture()

// Effect node filters: each column's effect node holds a checker and a half-transparent square,
// drawn through a different Core Image filter.
func writeFilterFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Filters")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 32, pixelsHigh: 32, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bitmapFormat: .alphaNonpremultiplied, bytesPerRow: 128, bitsPerPixel: 32)!
    for y in 0 ..< 32 {
        for x in 0 ..< 32 {
            let light = (x / 8 + y / 8) % 2 == 0
            let offset = (y * 32 + x) * 4
            image.bitmapData![offset] = light ? 240 : 40
            image.bitmapData![offset + 1] = light ? 200 : UInt8(60 + x * 4)
            image.bitmapData![offset + 2] = light ? UInt8(100 + y * 4) : 90
            image.bitmapData![offset + 3] = 255
        }
    }
    try image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("tiles.png"))
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.15, alpha: 1)
    let filters: [(String, CIFilter)] = [
        ("blur", CIFilter(name: "CIGaussianBlur", parameters: ["inputRadius": 6])!),
        ("wide-blur", CIFilter(name: "CIGaussianBlur", parameters: ["inputRadius": 20])!),
        ("controls", CIFilter(name: "CIColorControls", parameters: ["inputSaturation": 0.3, "inputBrightness": 0.1,
            "inputContrast": 1.3])!),
        ("invert", CIFilter(name: "CIColorInvert")!),
        ("exposure", CIFilter(name: "CIExposureAdjust", parameters: ["inputEV": 0.7])!),
        ("gamma", CIFilter(name: "CIGammaAdjust", parameters: ["inputPower": 1.8])!),
        ("matrix", CIFilter(name: "CIColorMatrix", parameters: ["inputRVector": CIVector(x: 0.2, y: 0.8, z: 0, w: 0),
            "inputGVector": CIVector(x: 0, y: 0.5, z: 0.5, w: 0), "inputBiasVector": CIVector(x: 0.1, y: 0, z: 0.05, w: 0)])!),
        ("faded", CIFilter(name: "CIGaussianBlur", parameters: ["inputRadius": 4])!),
    ]
    for (index, (name, filter)) in filters.enumerated() {
        let effect = SKEffectNode()
        effect.name = name
        effect.filter = filter
        effect.position = CGPoint(x: 120 + CGFloat(index % 4) * 240, y: 480 - CGFloat(index / 4) * 320)
        if name == "faded" { effect.alpha = 0.6 }
        let tiles = SKSpriteNode(texture: SKTexture(imageNamed: "tiles"), size: CGSize(width: 140, height: 140))
        effect.addChild(tiles)
        let square = SKSpriteNode(color: NSColor(srgbRed: 0.2, green: 0.5, blue: 1, alpha: 0.5), size: CGSize(width: 70, height: 70))
        square.position = CGPoint(x: 40, y: -40)
        effect.addChild(square)
        scene.addChild(effect)
    }
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("filters." + suffix))
    }
}
try writeFilterFixture()

// Physics that archives keep: joints of each kind, bodies under scaled parents, an edge chain
// SpriteKit flattened from a curve, and a concave polygon SpriteKit split into convex pieces.
func physicsArchiveScene() -> SKScene {
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.physicsWorld.gravity = CGVector(dx: 0, dy: -9.8)
    scene.physicsBody = SKPhysicsBody(edgeLoopFrom: CGRect(x: 0, y: 0, width: 960, height: 640))
    func body(_ name: String, _ body: SKPhysicsBody, at point: CGPoint, parent: SKNode? = nil, dynamic: Bool = true) -> SKPhysicsBody {
        let node = SKNode()
        node.name = name
        node.position = point
        body.isDynamic = dynamic
        node.physicsBody = body
        (parent ?? scene).addChild(node)
        return body
    }
    // A pendulum swinging from a fixed hub, held within limits.
    let hub = body("hub", SKPhysicsBody(circleOfRadius: 6), at: CGPoint(x: 100, y: 560), dynamic: false)
    let bob = body("pendulum", SKPhysicsBody(rectangleOf: CGSize(width: 80, height: 12)), at: CGPoint(x: 140, y: 560))
    let pin = SKPhysicsJointPin.joint(withBodyA: hub, bodyB: bob, anchor: CGPoint(x: 100, y: 560))
    pin.shouldEnableLimits = true
    pin.lowerAngleLimit = -1
    pin.upperAngleLimit = 0.4
    scene.physicsWorld.add(pin)
    // Two boxes welded into an L, falling.
    let left = body("weld-a", SKPhysicsBody(rectangleOf: CGSize(width: 40, height: 20)), at: CGPoint(x: 260, y: 520))
    let right = body("weld-b", SKPhysicsBody(rectangleOf: CGSize(width: 20, height: 40)), at: CGPoint(x: 290, y: 530))
    scene.physicsWorld.add(SKPhysicsJointFixed.joint(withBodyA: left, bodyB: right, anchor: CGPoint(x: 280, y: 520)))
    // A box bouncing on a spring under a fixed hook.
    let hook = body("hook", SKPhysicsBody(circleOfRadius: 6), at: CGPoint(x: 400, y: 600), dynamic: false)
    let weight = body("spring", SKPhysicsBody(rectangleOf: CGSize(width: 30, height: 30)), at: CGPoint(x: 400, y: 500))
    let spring = SKPhysicsJointSpring.joint(withBodyA: hook, bodyB: weight, anchorA: CGPoint(x: 400, y: 600),
        anchorB: CGPoint(x: 400, y: 500))
    spring.frequency = 1.5
    spring.damping = 0.2
    scene.physicsWorld.add(spring)
    // A slider on a tilted rail, stopped by its limits.
    let rail = body("rail", SKPhysicsBody(circleOfRadius: 6), at: CGPoint(x: 560, y: 560), dynamic: false)
    let slider = body("slider", SKPhysicsBody(rectangleOf: CGSize(width: 24, height: 24)), at: CGPoint(x: 560, y: 560))
    let slide = SKPhysicsJointSliding.joint(withBodyA: rail, bodyB: slider, anchor: CGPoint(x: 560, y: 560),
        axis: CGVector(dx: 1, dy: 0.5))
    slide.shouldEnableLimits = true
    slide.lowerDistanceLimit = -60
    slide.upperDistanceLimit = 30
    scene.physicsWorld.add(slide)
    // A ball on a rope, starting with slack.
    let post = body("post", SKPhysicsBody(circleOfRadius: 6), at: CGPoint(x: 720, y: 600), dynamic: false)
    let ball = body("rope", SKPhysicsBody(circleOfRadius: 10), at: CGPoint(x: 760, y: 590))
    let rope = SKPhysicsJointLimit.joint(withBodyA: post, bodyB: ball, anchorA: CGPoint(x: 720, y: 600),
        anchorB: CGPoint(x: 760, y: 590))
    rope.maxLength = 120
    scene.physicsWorld.add(rope)
    // Bodies under scaled parents, which scale them.
    let large = SKNode()
    large.position = CGPoint(x: 100, y: 300)
    large.setScale(2)
    scene.addChild(large)
    _ = body("scaled-circle", SKPhysicsBody(circleOfRadius: 10), at: .zero, parent: large)
    let squashed = SKNode()
    squashed.position = CGPoint(x: 220, y: 300)
    squashed.xScale = 2
    squashed.yScale = 0.5
    scene.addChild(squashed)
    _ = body("squashed-box", SKPhysicsBody(rectangleOf: CGSize(width: 20, height: 40)), at: .zero, parent: squashed)
    _ = body("squashed-circle", SKPhysicsBody(circleOfRadius: 10), at: CGPoint(x: -40, y: 60), parent: squashed)
    // A ball rolling in a bowl made from a curve.
    let bowl = CGMutablePath()
    bowl.move(to: CGPoint(x: -120, y: 120))
    bowl.addQuadCurve(to: CGPoint(x: 120, y: 120), control: CGPoint(x: 0, y: -120))
    _ = body("bowl", SKPhysicsBody(edgeChainFrom: bowl), at: CGPoint(x: 560, y: 120), dynamic: false)
    _ = body("roller", SKPhysicsBody(circleOfRadius: 8), at: CGPoint(x: 470, y: 220))
    // A concave block.
    let notch = CGMutablePath()
    notch.move(to: CGPoint(x: -30, y: -20))
    notch.addLine(to: CGPoint(x: 30, y: -20))
    notch.addLine(to: CGPoint(x: 30, y: 20))
    notch.addLine(to: CGPoint(x: 0, y: -5))
    notch.addLine(to: CGPoint(x: -30, y: 20))
    notch.closeSubpath()
    _ = body("notched", SKPhysicsBody(polygonFrom: notch), at: CGPoint(x: 800, y: 300))
    return scene
}
let physicsArchive = try tilePlist(physicsArchiveScene())
for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
    try PropertyListSerialization.data(fromPropertyList: physicsArchive, format: format, options: 0)
        .write(to: directory.appendingPathComponent("archived-physics." + suffix))
}

// Shape nodes: fills and strokes, each line cap and join, glow, an aliased stroke, a concave
// fill, curves, a textured fill, hairlines, a sharp miter cut off at its limit, and even-odd fills.
func writeShapeFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Shapes")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 16, pixelsHigh: 16, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bitmapFormat: .alphaNonpremultiplied, bytesPerRow: 64, bitsPerPixel: 32)!
    for y in 0 ..< 16 {
        for x in 0 ..< 16 {
            let offset = (y * 16 + x) * 4
            let light = (x / 4 + y / 4) % 2 == 0
            image.bitmapData![offset] = light ? 250 : 30
            image.bitmapData![offset + 1] = light ? 220 : 120
            image.bitmapData![offset + 2] = light ? 80 : 200
            image.bitmapData![offset + 3] = 255
        }
    }
    try image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("weave.png"))
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.12, alpha: 1)
    func add(_ shape: SKShapeNode, _ name: String, at point: CGPoint) {
        shape.name = name
        shape.position = point
        scene.addChild(shape)
    }
    let panel = SKShapeNode(rectOf: CGSize(width: 160, height: 100), cornerRadius: 18)
    panel.fillColor = NSColor(srgbRed: 0.2, green: 0.5, blue: 0.9, alpha: 1)
    panel.strokeColor = NSColor(srgbRed: 1, green: 0.85, blue: 0.3, alpha: 1)
    panel.lineWidth = 6
    add(panel, "panel", at: CGPoint(x: 130, y: 540))
    let disc = SKShapeNode(ellipseOf: CGSize(width: 140, height: 90))
    disc.fillColor = NSColor(srgbRed: 0.9, green: 0.3, blue: 0.4, alpha: 0.7)
    disc.strokeColor = .clear
    add(disc, "disc", at: CGPoint(x: 350, y: 540))
    let star = CGMutablePath()
    for index in 0 ..< 10 {
        let angle = CGFloat(index) * .pi / 5 + .pi / 2
        let radius: CGFloat = index % 2 == 0 ? 70 : 28
        let point = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
        if index == 0 { star.move(to: point) } else { star.addLine(to: point) }
    }
    star.closeSubpath()
    let starShape = SKShapeNode(path: star)
    starShape.fillColor = NSColor(srgbRed: 1, green: 0.8, blue: 0.2, alpha: 1)
    starShape.strokeColor = NSColor(srgbRed: 0.6, green: 0.2, blue: 0, alpha: 1)
    starShape.lineWidth = 2
    add(starShape, "star", at: CGPoint(x: 560, y: 540))
    let wave = CGMutablePath()
    wave.move(to: CGPoint(x: -80, y: 0))
    wave.addCurve(to: CGPoint(x: 80, y: 0), control1: CGPoint(x: -30, y: 80), control2: CGPoint(x: 30, y: -80))
    let waveShape = SKShapeNode(path: wave)
    waveShape.strokeColor = NSColor(srgbRed: 0.4, green: 1, blue: 0.6, alpha: 1)
    waveShape.lineWidth = 4
    add(waveShape, "wave", at: CGPoint(x: 800, y: 540))
    // A zigzag for each cap and join.
    let caps: [(String, CGLineCap, CGLineJoin)] = [("butt-miter", .butt, .miter), ("round-round", .round, .round),
        ("square-bevel", .square, .bevel)]
    for (index, (name, cap, join)) in caps.enumerated() {
        let zigzag = CGMutablePath()
        zigzag.move(to: CGPoint(x: -70, y: -30))
        zigzag.addLine(to: CGPoint(x: -25, y: 30))
        zigzag.addLine(to: CGPoint(x: 20, y: -30))
        zigzag.addLine(to: CGPoint(x: 70, y: 25))
        let shape = SKShapeNode(path: zigzag)
        shape.strokeColor = NSColor(srgbRed: 0.95, green: 0.95, blue: 0.95, alpha: 1)
        shape.lineWidth = 14
        shape.lineCap = cap
        shape.lineJoin = join
        add(shape, name, at: CGPoint(x: 130 + CGFloat(index) * 220, y: 330))
    }
    let glow = SKShapeNode(circleOfRadius: 40)
    glow.strokeColor = NSColor(srgbRed: 0.3, green: 0.9, blue: 1, alpha: 1)
    glow.lineWidth = 3
    glow.glowWidth = 8
    add(glow, "glow", at: CGPoint(x: 800, y: 330))
    let aliased = SKShapeNode(circleOfRadius: 45)
    aliased.fillColor = NSColor(srgbRed: 0.5, green: 0.3, blue: 0.8, alpha: 1)
    aliased.strokeColor = .white
    aliased.lineWidth = 3
    aliased.isAntialiased = false
    add(aliased, "aliased", at: CGPoint(x: 130, y: 120))
    let woven = SKShapeNode(rectOf: CGSize(width: 180, height: 120))
    woven.fillColor = .white
    woven.fillTexture = SKTexture(imageNamed: "weave")
    woven.strokeColor = .clear
    add(woven, "woven", at: CGPoint(x: 400, y: 120))
    let tinted = SKShapeNode(rectOf: CGSize(width: 120, height: 120))
    tinted.fillColor = NSColor(srgbRed: 1, green: 0.5, blue: 0.5, alpha: 1)
    tinted.fillTexture = SKTexture(imageNamed: "weave")
    tinted.strokeColor = NSColor(srgbRed: 0.2, green: 0.2, blue: 1, alpha: 1)
    tinted.strokeTexture = SKTexture(imageNamed: "weave")
    tinted.lineWidth = 10
    add(tinted, "tinted", at: CGPoint(x: 680, y: 120))
    // Strokes thinner than SpriteKit's antialiasing ramp, which it spreads past their edges.
    for (index, width) in [0.5, 1, 1.5].enumerated() {
        let line = CGMutablePath()
        line.move(to: CGPoint(x: -30, y: -50))
        line.addLine(to: CGPoint(x: 30, y: 50))
        let hairline = SKShapeNode(path: line)
        hairline.strokeColor = .white
        hairline.lineWidth = width
        add(hairline, "hairline-\(index)", at: CGPoint(x: 830 + CGFloat(index) * 40, y: 120))
    }
    // A 30° corner, whose miter reaches 1.9 widths out, cut off at 1.
    let vee = CGMutablePath()
    vee.move(to: CGPoint(x: -10.35, y: 38.64))
    vee.addLine(to: CGPoint(x: 0, y: 0))
    vee.addLine(to: CGPoint(x: 10.35, y: 38.64))
    let cut = SKShapeNode(path: vee)
    cut.strokeColor = NSColor(srgbRed: 1, green: 0.6, blue: 0.2, alpha: 1)
    cut.lineWidth = 8
    cut.lineJoin = .miter
    cut.miterLimit = 1
    add(cut, "cut-miter", at: CGPoint(x: 910, y: 300))
    // Even-odd fills: a ring, a star whose middle is outside, and squares whose overlap is.
    let ringPath = CGMutablePath()
    ringPath.addEllipse(in: CGRect(x: -35, y: -35, width: 70, height: 70))
    ringPath.addEllipse(in: CGRect(x: -18, y: -18, width: 36, height: 36))
    let ring = SKShapeNode(path: ringPath)
    ring.fillColor = NSColor(srgbRed: 0.3, green: 0.8, blue: 0.5, alpha: 1)
    ring.strokeColor = .clear
    add(ring, "ring", at: CGPoint(x: 150, y: 435))
    let starPath = CGMutablePath()
    for k in 0 ..< 5 {
        let angle = CGFloat(k) * 4 * .pi / 5 + .pi / 2
        let point = CGPoint(x: 40 * cos(angle), y: 40 * sin(angle))
        k == 0 ? starPath.move(to: point) : starPath.addLine(to: point)
    }
    starPath.closeSubpath()
    let pentagram = SKShapeNode(path: starPath)
    pentagram.fillColor = NSColor(srgbRed: 0.9, green: 0.4, blue: 0.7, alpha: 1)
    pentagram.strokeColor = .white
    pentagram.lineWidth = 1
    add(pentagram, "pentagram", at: CGPoint(x: 400, y: 435))
    let squaresPath = CGMutablePath()
    squaresPath.addRect(CGRect(x: -35, y: -30, width: 45, height: 45))
    squaresPath.addRect(CGRect(x: -10, y: -15, width: 45, height: 45))
    let squares = SKShapeNode(path: squaresPath)
    squares.fillColor = NSColor(srgbRed: 0.5, green: 0.6, blue: 1, alpha: 1)
    squares.strokeColor = .clear
    add(squares, "overlap", at: CGPoint(x: 650, y: 435))
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("shapes." + suffix))
    }
}
try writeShapeFixture()

// Textures SpriteKit archives without a file: one made from an image, whose pixels the archive
// keeps, and entries of a compiled atlas that the atlas trims and rotates.
func writeTextureFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Textures")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    // SKTextureAtlas(named:) looks in the main bundle, which for a script is the toolchain.
    let atlases = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("SpriteKit")
    class FixtureBundle: NSObject {
        nonisolated(unsafe) static var url: URL?
        @objc class func fixtureBundle() -> Bundle { Bundle(url: url!)! }
    }
    FixtureBundle.url = atlases
    method_exchangeImplementations(class_getClassMethod(Bundle.self, #selector(getter: Bundle.main))!,
        class_getClassMethod(FixtureBundle.self, #selector(FixtureBundle.fixtureBundle))!)
    defer {
        method_exchangeImplementations(class_getClassMethod(Bundle.self, #selector(getter: Bundle.main))!,
            class_getClassMethod(FixtureBundle.self, #selector(FixtureBundle.fixtureBundle))!)
    }
    let atlas = SKTextureAtlas(named: "sample")
    var loaded = false
    atlas.preload { loaded = true }
    while !loaded { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    // A 12 by 8 image: a gradient across, a half transparent band along the top, and a red
    // corner at the bottom left.
    let context = CGContext(data: nil, width: 12, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for x in 0 ..< 12 {
        context.setFillColor(CGColor(srgbRed: CGFloat(x) / 11, green: 0.6, blue: 1 - CGFloat(x) / 11, alpha: 1))
        context.fill(CGRect(x: x, y: 0, width: 1, height: 6))
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.5))
        context.fill(CGRect(x: x, y: 6, width: 1, height: 2))
    }
    context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
    let pixelated = SKTexture(cgImage: context.makeImage()!)
    pixelated.filteringMode = .nearest
    // Pixel data runs from the bottom row: a 4 by 2 image, opaque green below, clear blue above.
    let data = Data([0, 255, 0, 255, 0, 200, 0, 255, 0, 150, 0, 255, 0, 100, 0, 255,
                     0, 0, 128, 128, 0, 0, 96, 128, 0, 0, 64, 128, 0, 0, 32, 128])
    let raw = SKTexture(data: data, size: CGSize(width: 4, height: 2))
    raw.filteringMode = .nearest
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(white: 0.15, alpha: 1)
    let sprites: [(String, SKTexture, CGSize, CGPoint)] = [
        ("pixelated", pixelated, CGSize(width: 240, height: 160), CGPoint(x: 180, y: 460)),
        ("raw", raw, CGSize(width: 160, height: 80), CGPoint(x: 480, y: 460)),
        ("smooth", SKTexture(cgImage: context.makeImage()!), CGSize(width: 180, height: 120), CGPoint(x: 760, y: 460)),
        ("corner", atlas.textureNamed("corner"), CGSize(width: 128, height: 128), CGPoint(x: 160, y: 180)),
        ("tall", atlas.textureNamed("tall"), CGSize(width: 48, height: 192), CGPoint(x: 400, y: 180)),
        ("wide", atlas.textureNamed("wide"), CGSize(width: 240, height: 120), CGPoint(x: 680, y: 180)),
    ]
    for (name, texture, size, position) in sprites {
        let sprite = SKSpriteNode(texture: texture, size: size)
        sprite.name = name
        sprite.position = position
        scene.addChild(sprite)
    }
    // The atlas page's path is this machine's; keep only its name.
    var plist = try tilePlist(scene)
    plist["$objects"] = (plist["$objects"] as! [Any]).map { object in
        guard let path = object as? String, path.hasSuffix("sample.atlasc/sample.1.png") else { return object }
        return "sample.1.png"
    }
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("textures." + suffix))
    }
}
try writeTextureFixture()

// Labels with attributed text: runs in their own fonts, sizes, colors and kerning, paragraph
// styles over several lines, a tinted label, and a long hidden run.
func writeAttributedLabelFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Labels")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    func runs(_ parts: [(String, String, CGFloat, NSColor)], _ extra: [NSAttributedString.Key: Any] = [:]) -> NSMutableAttributedString {
        let text = NSMutableAttributedString()
        for (string, font, size, color) in parts {
            var attributes: [NSAttributedString.Key: Any] = [.font: NSFont(name: font, size: size)!, .foregroundColor: color]
            attributes.merge(extra) { $1 }
            text.append(NSAttributedString(string: string, attributes: attributes))
        }
        return text
    }
    let white = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    let orange = NSColor(srgbRed: 1, green: 0.5, blue: 0, alpha: 1)
    let cyan = NSColor(srgbRed: 0, green: 1, blue: 1, alpha: 1)
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(srgbRed: 0.1, green: 0.1, blue: 0.2, alpha: 1)
    func add(_ name: String, _ text: NSAttributedString, at point: CGPoint, lines: Int = 1,
             _ horizontal: SKLabelHorizontalAlignmentMode = .left, _ vertical: SKLabelVerticalAlignmentMode = .baseline) -> SKLabelNode {
        let label = SKLabelNode(attributedText: text)
        label.name = name
        label.position = point
        label.numberOfLines = lines
        label.horizontalAlignmentMode = horizontal
        label.verticalAlignmentMode = vertical
        scene.addChild(label)
        return label
    }
    _ = add("mixed", runs([("Big", "Menlo-Regular", 48, orange), ("small", "Menlo-Regular", 20, cyan),
        ("Mid", "Helvetica", 32, white)]), at: CGPoint(x: 40, y: 540))
    _ = add("centered", runs([("Top", "Menlo-Regular", 40, white), ("mid", "Helvetica", 24, cyan)]),
        at: CGPoint(x: 720, y: 560), .center, .center)
    let kerned = runs([("Kern", "Menlo-Regular", 32, white)], [.kern: 8])
    kerned.addAttribute(.underlineStyle, value: 1, range: NSRange(location: 0, length: 2))
    _ = add("kerned", kerned, at: CGPoint(x: 40, y: 420))
    _ = add("green", runs([("Green", "Helvetica", 30, NSColor(srgbRed: 0.2, green: 0.9, blue: 0.3, alpha: 1))]),
        at: CGPoint(x: 920, y: 420), .right, .top)
    let right = NSMutableParagraphStyle()
    right.alignment = .right
    right.lineSpacing = 6
    _ = add("paragraph", runs([("Café au lait\nand ", "Menlo-Regular", 26, white), ("more", "Helvetica", 34, orange)],
        [.paragraphStyle: right]), at: CGPoint(x: 40, y: 200), lines: 0)
    let center = NSMutableParagraphStyle()
    center.alignment = .center
    _ = add("stacked", runs([("One line\n", "Menlo-Regular", 22, cyan), ("two", "Menlo-Regular", 40, white)],
        [.paragraphStyle: center]), at: CGPoint(x: 480, y: 200), lines: 0, .center, .top)
    let tinted = add("tinted", runs([("Tinted", "Menlo-Regular", 36, NSColor(srgbRed: 0.5, green: 1, blue: 1, alpha: 1))]),
        at: CGPoint(x: 700, y: 120))
    tinted.color = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    tinted.colorBlendFactor = 0.5
    let hidden = add("long", runs([(String(repeating: "a", count: 200), "Menlo-Regular", 10, white),
        ("b", "Helvetica", 10, white)]), at: CGPoint(x: 0, y: 0))
    hidden.isHidden = true
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("attributed." + suffix))
    }
}
try writeAttributedLabelFixture()

// Nodes with user data of every kind the Scene Editor saves (booleans, integers, floats,
// strings and colors) and others an app can keep: data, arrays, dictionaries and values user
// data doesn't hold.
func writeUserDataFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("UserData")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.userData = ["timeLimit": 45]
    let fish = SKSpriteNode(color: .orange, size: CGSize(width: 64, height: 32))
    fish.name = "fish"
    fish.position = CGPoint(x: 320, y: 320)
    fish.userData = [
        "active": false,
        "caught": true,
        "life": 10,
        "speed": 4.5,
        "kind": "piranha",
        "tint": NSColor(srgbRed: 1, green: 0.5, blue: 0.25, alpha: 0.75),
        "shade": NSColor(white: 0.5, alpha: 1),
        "bytes": Data([1, 2, 255]),
        "path": [1, "two", ["three": 3.0]] as NSArray,
        "limits": ["low": -2, "high": 2.5, "named": NSMutableString(string: "mutable")] as NSDictionary,
        "when": Date(timeIntervalSinceReferenceDate: 0),
        "gaps": [NSNull(), 1] as NSArray,
    ]
    fish.userData![7] = "number key"
    scene.addChild(fish)
    let empty = SKNode()
    empty.name = "empty"
    empty.userData = [:]
    scene.addChild(empty)
    let plain = SKNode()
    plain.name = "plain"
    scene.addChild(plain)
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("userdata." + suffix))
    }
}
try writeUserDataFixture()

// Tile maps of every layout: an isometric map of blocks taller than their cells, flat and pointy
// hexagonal maps with odd column and row counts, a grid of every definition orientation, and a
// grid of tiles larger than their cells. Tiles that overlap share a texture: SpriteKit only
// keeps its drawing order among tiles of one texture.
func writeTileLayoutFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Tiles")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    func texture(width: Int, height: Int, draw: (CGContext) -> Void) -> SKTexture {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        draw(context)
        let texture = SKTexture(cgImage: context.makeImage()!)
        texture.filteringMode = .nearest
        return texture
    }
    // A block: a light top face over a darker front, with a dark outline.
    let block = texture(width: 16, height: 12) { context in
        context.setFillColor(CGColor(srgbRed: 0.15, green: 0.1, blue: 0.3, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 16, height: 12))
        context.setFillColor(CGColor(srgbRed: 0.4, green: 0.6, blue: 0.9, alpha: 1))
        context.fill(CGRect(x: 1, y: 1, width: 14, height: 6))
        context.setFillColor(CGColor(srgbRed: 0.7, green: 0.9, blue: 1, alpha: 1))
        context.fill(CGRect(x: 1, y: 7, width: 14, height: 4))
    }
    func hexagon(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, pointy: Bool) -> SKTexture {
        texture(width: 32, height: 32) { context in
            context.setFillColor(CGColor(srgbRed: red, green: green, blue: blue, alpha: 1))
            let path = CGMutablePath()
            for corner in 0 ..< 6 {
                let angle = CGFloat(corner) * .pi / 3 + (pointy ? .pi / 6 : 0)
                let point = CGPoint(x: 16 + 16 * cos(angle), y: 16 + 16 * sin(angle))
                corner == 0 ? path.move(to: point) : path.addLine(to: point)
            }
            context.addPath(path)
            context.fillPath()
        }
    }
    // Top left red, top right green, bottom left blue, bottom right yellow.
    let quadrants = texture(width: 8, height: 8) { context in
        for (red, green, blue, x, y) in [(1.0, 0.0, 0.0, 0, 4), (0, 1, 0, 4, 4), (0, 0, 1, 0, 0), (1, 1, 0, 4, 0)] as [(CGFloat, CGFloat, CGFloat, Int, Int)] {
            context.setFillColor(CGColor(srgbRed: red, green: green, blue: blue, alpha: 1))
            context.fill(CGRect(x: x, y: y, width: 4, height: 4))
        }
    }
    func map(_ type: SKTileSetType, _ name: String, columns: Int, rows: Int, tileSize: CGSize,
             definitions: [SKTileDefinition], at position: CGPoint, cell: (Int, Int) -> Int) -> SKTileMapNode {
        let groups = definitions.map { SKTileGroup(tileDefinition: $0) }
        let set = SKTileSet(tileGroups: groups, tileSetType: type)
        set.name = name
        let map = SKTileMapNode(tileSet: set, columns: columns, rows: rows, tileSize: tileSize)
        map.name = name
        map.position = position
        for row in 0 ..< rows {
            for column in 0 ..< columns { map.setTileGroup(groups[cell(column, row) % groups.count], forColumn: column, row: row) }
        }
        return map
    }
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.anchorPoint = .zero
    scene.backgroundColor = NSColor(srgbRed: 0.1, green: 0.1, blue: 0.12, alpha: 1)
    let blocks = map(.isometric, "isometric", columns: 5, rows: 4, tileSize: CGSize(width: 64, height: 32),
        definitions: [SKTileDefinition(texture: block, size: CGSize(width: 64, height: 48))],
        at: CGPoint(x: 230, y: 430)) { _, _ in 0 }
    blocks.setTileGroup(nil, forColumn: 2, row: 1)
    let flatSize = CGSize(width: 48, height: 48 * sqrt(3) / 2)
    let flat = map(.hexagonalFlat, "flat", columns: 5, rows: 3, tileSize: CGSize(width: 48, height: 40),
        definitions: [SKTileDefinition(texture: hexagon(0.9, 0.5, 0.2, pointy: false), size: flatSize),
                      SKTileDefinition(texture: hexagon(0.3, 0.8, 0.4, pointy: false), size: flatSize)],
        at: CGPoint(x: 560, y: 470)) { column, row in column + row }
    flat.anchorPoint = CGPoint(x: 0.2, y: 0.7)
    let pointySize = CGSize(width: 46 * sqrt(3) / 2, height: 46)
    let pointy = map(.hexagonalPointy, "pointy", columns: 4, rows: 3, tileSize: CGSize(width: 40, height: 46),
        definitions: [SKTileDefinition(texture: hexagon(0.8, 0.3, 0.7, pointy: true), size: pointySize),
                      SKTileDefinition(texture: hexagon(0.9, 0.9, 0.3, pointy: true), size: pointySize)],
        at: CGPoint(x: 820, y: 450)) { column, row in column * 2 + row }
    var oriented: [SKTileDefinition] = []
    for (rotation, horizontal, vertical) in [(SKTileDefinitionRotation.rotation0, false, false), (.rotation90, false, false),
            (.rotation180, false, false), (.rotation270, false, false), (.rotation0, true, false), (.rotation0, false, true),
            (.rotation90, true, false), (.rotation270, false, true)] {
        // Wider than tall, so a turn shows the texture turning within the definition's size.
        let definition = SKTileDefinition(texture: quadrants, size: CGSize(width: 48, height: 32))
        definition.rotation = rotation
        definition.flipHorizontally = horizontal
        definition.flipVertically = vertical
        oriented.append(definition)
    }
    let orientations = map(.grid, "orientations", columns: 4, rows: 2, tileSize: CGSize(width: 56, height: 40),
        definitions: oriented, at: CGPoint(x: 260, y: 130)) { column, row in row * 4 + column }
    let large = map(.grid, "large", columns: 3, rows: 2, tileSize: CGSize(width: 40, height: 40),
        definitions: [SKTileDefinition(texture: block, size: CGSize(width: 60, height: 56))],
        at: CGPoint(x: 700, y: 140)) { _, _ in 0 }
    large.anchorPoint = .zero
    for node in [blocks, flat, pointy, orientations, large] { scene.addChild(node) }
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("layouts." + suffix))
    }
}
try writeTileLayoutFixture()

// An emitter whose particles start with ranged colors that change over their lives, with a
// changing blend factor, and a second whose blend factor follows a keyframe sequence. Their Z
// ranges and speeds change nothing in SpriteKit and are imported as ignored.
func writeEmitterColorFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Emitters")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    let ranged = SKEmitterNode()
    ranged.name = "ranged"
    ranged.position = CGPoint(x: 320, y: 320)
    ranged.particleBirthRate = 20
    ranged.particleLifetime = 2
    ranged.particleSize = CGSize(width: 16, height: 16)
    ranged.particleColor = NSColor(srgbRed: 0.5, green: 0.25, blue: 0.75, alpha: 1)
    ranged.particleColorRedRange = 0.5
    ranged.particleColorGreenRange = 0.25
    ranged.particleColorBlueRange = 0.125
    ranged.particleColorAlphaRange = 0.5
    ranged.particleColorRedSpeed = 0.25
    ranged.particleColorGreenSpeed = -0.5
    ranged.particleColorBlueSpeed = 1
    ranged.particleColorAlphaSpeed = -0.25
    ranged.particleColorBlendFactor = 0.5
    ranged.particleColorBlendFactorRange = 0.25
    ranged.particleColorBlendFactorSpeed = 0.75
    ranged.particleZPositionRange = 4
    ranged.particleZPositionSpeed = 2
    scene.addChild(ranged)
    let keyed = SKEmitterNode()
    keyed.name = "keyed"
    keyed.position = CGPoint(x: 640, y: 320)
    keyed.particleBirthRate = 20
    keyed.particleLifetime = 2
    keyed.particleSize = CGSize(width: 16, height: 16)
    keyed.particleColor = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
    keyed.particleColorBlendFactorSequence = SKKeyframeSequence(keyframeValues: [0.0, 1.0, 0.25],
                                                                times: [0.0, 0.5, 1.0])
    scene.addChild(keyed)
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("colors." + suffix))
    }
}
try writeEmitterColorFixture()

// Sprites following paths: an offset path that turns them, an absolute curve, a closed
// rectangle, a cubic at a set speed, an eased path, a reversed path (archived forwards), and an
// ellipse forever. The emitter's particle action is one SpriteKit never runs.
func writeFollowPathFixture() throws {
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.backgroundColor = NSColor(white: 0.15, alpha: 1)
    func arrow(_ name: String, _ color: NSColor, at point: CGPoint, running action: SKAction) {
        let sprite = SKSpriteNode(color: color, size: CGSize(width: 24, height: 48))
        sprite.name = name
        sprite.position = point
        let tip = SKSpriteNode(color: .white, size: CGSize(width: 24, height: 12))
        tip.position = CGPoint(x: 0, y: 18)
        sprite.addChild(tip)
        sprite.run(action)
        scene.addChild(sprite)
    }
    let ell = CGMutablePath()
    ell.move(to: .zero)
    ell.addLine(to: CGPoint(x: 200, y: 0))
    ell.addLine(to: CGPoint(x: 200, y: 200))
    arrow("ell", .red, at: CGPoint(x: 80, y: 80), running: .follow(ell, asOffset: true, orientToPath: true, duration: 2))
    let curve = CGMutablePath()
    curve.move(to: CGPoint(x: 380, y: 80))
    curve.addQuadCurve(to: CGPoint(x: 580, y: 80), control: CGPoint(x: 380, y: 380))
    arrow("curve", .green, at: .zero, running: .follow(curve, asOffset: false, orientToPath: true, duration: 1.5))
    let box = CGPath(rect: CGRect(x: 0, y: 0, width: 160, height: 100), transform: nil)
    arrow("box", .blue, at: CGPoint(x: 680, y: 80), running: .follow(box, asOffset: true, orientToPath: false, duration: 3))
    let cubic = CGMutablePath()
    cubic.move(to: .zero)
    cubic.addCurve(to: CGPoint(x: 240, y: 0), control1: CGPoint(x: 0, y: 200), control2: CGPoint(x: 240, y: 200))
    arrow("cubic", .yellow, at: CGPoint(x: 80, y: 380), running: .follow(cubic, speed: 120))
    let eased = SKAction.follow(ell, asOffset: true, orientToPath: true, duration: 2)
    eased.timingMode = .easeInEaseOut
    arrow("eased", .orange, at: CGPoint(x: 400, y: 380), running: eased)
    let line = CGMutablePath()
    line.move(to: CGPoint(x: 20, y: 0))
    line.addLine(to: CGPoint(x: 20, y: -150))
    arrow("reversed", .purple, at: CGPoint(x: 660, y: 560),
          running: SKAction.follow(line, asOffset: true, orientToPath: true, duration: 1).reversed())
    let ellipse = CGPath(ellipseIn: CGRect(x: -60, y: -40, width: 120, height: 80), transform: nil)
    arrow("orbit", .cyan, at: CGPoint(x: 860, y: 420),
          running: .repeatForever(.follow(ellipse, asOffset: true, orientToPath: true, duration: 2)))
    let emitter = SKEmitterNode()
    emitter.name = "sparks"
    emitter.position = CGPoint(x: 480, y: 600)
    emitter.particleBirthRate = 10
    emitter.particleLifetime = 1
    emitter.particleAction = .moveBy(x: 0, y: -100, duration: 1)
    scene.addChild(emitter)
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: directory.appendingPathComponent("follow-actions." + suffix))
    }
}
try writeFollowPathFixture()

// Emitters among fields: one falling in a linear gravity field of its category, one pulled by a
// radial field of another, and one with no categories, moved by its own acceleration.
func writeEmitterFieldFixture() throws {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Emitters")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    let gravity = SKFieldNode.linearGravityField(withVector: vector_float3(0, -1, 0))
    gravity.name = "gravity"
    gravity.categoryBitMask = 1
    gravity.strength = 2
    scene.addChild(gravity)
    let pull = SKFieldNode.radialGravityField()
    pull.name = "pull"
    pull.categoryBitMask = 2
    pull.position = CGPoint(x: 700, y: 320)
    pull.region = SKRegion(radius: 400)
    scene.addChild(pull)
    func emitter(_ name: String, at point: CGPoint, mask: UInt32) -> SKEmitterNode {
        let emitter = SKEmitterNode()
        emitter.name = name
        emitter.position = point
        emitter.particleBirthRate = 20
        emitter.particleLifetime = 3
        emitter.particleSize = CGSize(width: 8, height: 8)
        emitter.fieldBitMask = mask
        emitter.yAcceleration = 50
        scene.addChild(emitter)
        return emitter
    }
    _ = emitter("falling", at: CGPoint(x: 200, y: 500), mask: 1)
    _ = emitter("pulled", at: CGPoint(x: 400, y: 320), mask: 2)
    _ = emitter("unmasked", at: CGPoint(x: 600, y: 100), mask: 0)
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: folder.appendingPathComponent("fields." + suffix))
    }
}
try writeEmitterFieldFixture()

// Fields whose strength changes: a gravity field growing from nothing, a pull swelling and easing
// forever, and a push halved at once by a reversed change. SpriteKit leaves the push's falloff
// as it is.
func writeFieldActionFixture() throws {
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.backgroundColor = NSColor(white: 0.1, alpha: 1)
    let gravity = SKFieldNode.linearGravityField(withVector: vector_float3(0, -1, 0))
    gravity.name = "gravity"
    gravity.categoryBitMask = 1
    gravity.strength = 0
    gravity.run(.strength(to: 3, duration: 2))
    scene.addChild(gravity)
    let pull = SKFieldNode.radialGravityField()
    pull.name = "pull"
    pull.categoryBitMask = 2
    pull.position = CGPoint(x: 480, y: 320)
    pull.region = SKRegion(radius: 200)
    let swell = SKAction.strength(by: 4, duration: 1)
    swell.timingMode = .easeInEaseOut
    pull.run(.repeatForever(.sequence([swell, .strength(by: 0.25, duration: 1)])))
    scene.addChild(pull)
    let push = SKFieldNode.linearGravityField(withVector: vector_float3(1, 0, 0))
    push.name = "push"
    push.categoryBitMask = 4
    push.strength = 2
    push.run(.group([SKAction.strength(by: 2, duration: 1).reversed(), .falloff(to: 5, duration: 1)]))
    scene.addChild(push)
    func emitter(_ name: String, at point: CGPoint, mask: UInt32, angle: CGFloat) {
        let emitter = SKEmitterNode()
        emitter.name = name
        emitter.position = point
        emitter.particleBirthRate = 30
        emitter.particleLifetime = 3
        emitter.particleSize = CGSize(width: 8, height: 8)
        emitter.particleSpeed = 40
        emitter.emissionAngle = angle
        emitter.fieldBitMask = mask
        scene.addChild(emitter)
    }
    emitter("falling", at: CGPoint(x: 160, y: 560), mask: 1, angle: 0)
    emitter("pulled", at: CGPoint(x: 330, y: 320), mask: 2, angle: .pi / 2)
    emitter("pushed", at: CGPoint(x: 120, y: 100), mask: 4, angle: .pi / 2)
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: directory.appendingPathComponent("field-actions." + suffix))
    }
}
try writeFieldActionFixture()

// Arms of sprites reaching. SpriteKit archives a reach without its target or root, so each
// reaches for the scene's origin, turning every ancestor: a free arm, one whose joints are
// limited, an eased one, and one made at a speed.
func writeReachFixture() throws {
    let scene = SKScene(size: CGSize(width: 960, height: 640))
    scene.backgroundColor = NSColor(white: 0.12, alpha: 1)
    func arm(_ name: String, at point: CGPoint, color: NSColor, limits: [SKReachConstraints?] = [],
             reach: (SKNode, SKNode) -> SKAction) {
        let base = SKSpriteNode(color: color, size: CGSize(width: 120, height: 16))
        base.name = name
        base.anchorPoint = CGPoint(x: 0, y: 0.5)
        base.position = point
        scene.addChild(base)
        var joint: SKNode = base
        for (index, length) in [100.0, 80.0].enumerated() {
            let segment = SKSpriteNode(color: color.blended(withFraction: 0.3 * Double(index + 1), of: .white)!,
                                       size: CGSize(width: length, height: 12))
            segment.name = "\(name)-\(index + 1)"
            segment.anchorPoint = CGPoint(x: 0, y: 0.5)
            segment.position = CGPoint(x: joint === base ? 120 : 100, y: 0)
            joint.addChild(segment)
            joint = segment
        }
        let hand = SKSpriteNode(color: .white, size: CGSize(width: 14, height: 14))
        hand.name = "\(name)-hand"
        hand.position = CGPoint(x: 80, y: 0)
        joint.addChild(hand)
        var node: SKNode? = hand.parent
        for limit in limits {
            node?.reachConstraints = limit
            node = node?.parent
        }
        hand.run(reach(hand, base))
    }
    let target = CGPoint(x: 480, y: 600)
    arm("free", at: CGPoint(x: 200, y: 420), color: .systemRed) { _, base in
        .reach(to: target, rootNode: base, duration: 1.5)
    }
    arm("limited", at: CGPoint(x: 560, y: 420), color: .systemBlue,
        limits: [SKReachConstraints(lowerAngleLimit: -0.6, upperAngleLimit: 0.6), nil,
                 SKReachConstraints(lowerAngleLimit: -1, upperAngleLimit: 1)]) { _, base in
        .reach(to: target, rootNode: base, duration: 1.5)
    }
    arm("eased", at: CGPoint(x: 200, y: 140), color: .systemGreen) { _, base in
        let reach = SKAction.reach(to: target, rootNode: base, duration: 2)
        reach.timingMode = .easeInEaseOut
        return reach
    }
    arm("speed", at: CGPoint(x: 560, y: 140), color: .systemOrange) { _, base in
        .reach(to: target, rootNode: base, velocity: 200)
    }
    let plist = try tilePlist(scene)
    for (suffix, format) in [("sks", PropertyListSerialization.PropertyListFormat.binary), ("xml", .xml)] {
        try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            .write(to: directory.appendingPathComponent("reach-actions." + suffix))
    }
}
try writeReachFixture()
