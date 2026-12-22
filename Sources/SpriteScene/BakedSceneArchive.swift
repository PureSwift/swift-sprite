//
//  BakedSceneArchive.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph
import SpritePhysics

/// Scene archives, tile sets and action libraries in a binary form that needs no Foundation, for
/// a baker to write on the build machine and an app to read where it runs.
nonisolated extension SpriteKitSceneArchive {

    /// The first bytes of a baked scene archive.
    public static let bakedMagic: [UInt8] = Array("SKSB".utf8)

    /// The archive, baked.
    public func encoded() -> [UInt8] {
        var writer = BakedSceneWriter(magic: Self.bakedMagic)
        writer.write(self)
        return writer.bytes
    }

    /// Reads an archive ``encoded()`` wrote.
    public init(baked bytes: [UInt8]) throws(SceneArchiveError) {
        var reader = try BakedSceneReader(bytes, magic: Self.bakedMagic)
        self = try reader.readSceneArchive()
        try reader.finish()
    }
}

nonisolated extension SpriteKitTileSetArchive {

    /// The first bytes of baked tile sets.
    public static let bakedMagic: [UInt8] = Array("SKTB".utf8)

    /// Tile sets, as a tile-set archive holds them, baked.
    public static func encoded(_ sets: [SpriteKitTileSetArchive]) -> [UInt8] {
        var writer = BakedSceneWriter(magic: bakedMagic)
        writer.write(count: sets.count)
        for set in sets { writer.write(set) }
        return writer.bytes
    }

    /// Reads tile sets ``encoded(_:)`` wrote.
    public static func decode(baked bytes: [UInt8]) throws(SceneArchiveError) -> [SpriteKitTileSetArchive] {
        var reader = try BakedSceneReader(bytes, magic: bakedMagic)
        var sets: [SpriteKitTileSetArchive] = []
        for _ in 0 ..< (try reader.readCount(elementSize: 1)) { sets.append(try reader.readTileSet()) }
        try reader.finish()
        return sets
    }
}

nonisolated extension SpriteKitActionArchive {

    /// The first bytes of a baked action library.
    public static let bakedMagic: [UInt8] = Array("SKAB".utf8)

    /// The library, baked.
    public func encoded() -> [UInt8] {
        var writer = BakedSceneWriter(magic: Self.bakedMagic)
        writer.write(count: actions.count)
        for name in actions.keys.sorted() {
            writer.write(name)
            writer.write(actions[name]!)
        }
        return writer.bytes
    }

    /// Reads a library ``encoded()`` wrote.
    public init(baked bytes: [UInt8]) throws(SceneArchiveError) {
        var reader = try BakedSceneReader(bytes, magic: Self.bakedMagic)
        var actions: [String: ArchiveAction] = [:]
        for _ in 0 ..< (try reader.readCount(elementSize: 5)) {
            let name = try reader.readString()
            actions[name] = try reader.readAction()
        }
        try reader.finish()
        self.init(actions: actions)
    }
}

// MARK: Writing

nonisolated extension BakedSceneWriter {

    mutating func write(_ archive: SpriteKitSceneArchive) {
        write(count: archive.rootID)
        write(count: archive.records.count)
        for record in archive.records { write(record) }
        write(strings: archive.diagnostics)
        write(strings: archive.atlasNames)
    }

    mutating func write(_ record: SpriteKitSceneArchive.Record) {
        write(count: record.id)
        write(record.className)
        write(optional: record.name)
        write(record.position)
        write(record.scale)
        write(record.rotation)
        write(record.zPosition)
        write(record.alpha)
        write(record.hidden)
        write(record.paused)
        write(record.speed)
        write(record.reachConstraints != nil)
        if let reach = record.reachConstraints {
            write(reach.lowerAngleLimit)
            write(reach.upperAngleLimit)
        }
        write(count: record.children.count)
        for child in record.children { write(count: child) }
        write(record.size)
        write(record.anchor)
        write(record.color)
        write(record.blend)
        write(record.colorBlend)
        write(record.centerRect)
        write(optional: record.texture)
        write(record.textureRect)
        switch record.scaleMode {
        case .fill: write(UInt8(0))
        case .aspectFill: write(UInt8(1))
        case .aspectFit: write(UInt8(2))
        case .resizeFill: write(UInt8(3))
        }
        write(optionalCount: record.camera)
        write(record.text)
        write(record.fontName)
        write(record.fontSize)
        write(record.horizontal)
        switch record.vertical {
        case .baseline: write(UInt8(0))
        case .center: write(UInt8(1))
        case .top: write(UInt8(2))
        case .bottom: write(UInt8(3))
        }
        write(count: record.lineCount)
        write(record.attributedText != nil)
        if let text = record.attributedText { write(text) }
        write(record.layoutWidth)
        write(record.tileMap != nil)
        if let map = record.tileMap { write(map) }
        write(record.emitter != nil)
        if let emitter = record.emitter { write(emitter) }
        write(optionalCount: record.target)
        write(count: record.constraints.count)
        for constraint in record.constraints { write(constraint) }
        write(count: record.actions.count)
        for action in record.actions {
            write(action.action)
            write(optional: action.key)
        }
        write(record.physicsBody != nil)
        if let body = record.physicsBody { write(body) }
        write(record.physicsWorld != nil)
        if let world = record.physicsWorld { write(world) }
        write(optional: record.referenceName)
        write(optional: record.audioName)
        write(optional: record.videoName)
        write(record.field != nil)
        if let field = record.field { write(field) }
        write(record.warp != nil)
        if let warp = record.warp { write(warp) }
        write(record.filter != nil)
        if let filter = record.filter { write(filter) }
        write(record.shape != nil)
        if let shape = record.shape { write(shape) }
        write(count: record.subdivisionLevels)
        write(record.effectsEnabled)
        write(record.lightingBitMask)
        write(record.shadowCastBitMask)
        write(record.shadowedBitMask)
        write(optional: record.normalTexture)
        write(record.normalTextureRect)
        write(record.light != nil)
        if let light = record.light { write(light) }
        write(record.shader != nil)
        if let shader = record.shader { write(shader) }
        write(count: record.attributeValues.count)
        for name in record.attributeValues.keys.sorted() {
            write(name)
            write(floats: record.attributeValues[name]!)
        }
        write(record.autoplayLooped)
        write(record.userData != nil)
        if let userData = record.userData { write(userData: userData) }
        write(record.ancestorScale)
        write(optionalCount: record.physicsBodyID)
    }

    mutating func write(optional reference: SpriteKitSceneArchive.TextureReference?) {
        write(reference != nil)
        guard let reference else { return }
        write(reference.imageName)
        write(optional: reference.atlasName)
        write(optional: reference.subtextureName)
        write(reference.filtering)
        write(reference.image != nil)
        if let image = reference.image { write(image) }
    }

    mutating func write(_ texture: ArchiveTexture) {
        write(optional: texture.reference)
        write(texture.rect)
    }

    mutating func write(_ text: ArchiveAttributedText) {
        write(count: text.runs.count)
        for run in text.runs {
            write(run.text)
            write(run.fontName)
            write(run.fontSize)
            write(run.color)
            write(run.kern)
            write(run.alignment != nil)
            if let alignment = run.alignment { write(alignment) }
            write(run.lineSpacing)
        }
        write(strings: text.ignoredAttributes)
        write(strings: text.systemColors)
    }

    mutating func write(_ set: SpriteKitTileSetArchive) {
        write(optional: set.name)
        write(set.layout)
        write(count: set.definitions.count)
        for definition in set.definitions {
            write(count: definition.textures.count)
            for texture in definition.textures { write(texture) }
            write(definition.timePerFrame)
            write(definition.size)
            write(count: definition.quarterTurns)
            write(definition.flipHorizontally)
            write(definition.flipVertically)
            write(count: definition.normalTextures.count)
            for texture in definition.normalTextures { write(texture) }
            write(optional: definition.name)
            write(count: definition.placementWeight)
            write(definition.userData != nil)
            if let userData = definition.userData { write(userData: userData) }
        }
        write(count: set.tileGroups.count)
        for group in set.tileGroups {
            write(optional: group.name)
            write(count: group.rules.count)
            for rule in group.rules {
                write(optional: rule.name)
                write(rule.adjacency)
                write(count: rule.definitions.count)
                for member in rule.definitions { write(count: member) }
            }
        }
        write(set.defaultTileSize)
        write(optionalCount: set.defaultGroup)
    }

    mutating func write(_ map: ArchiveTileMap) {
        write(count: map.columns)
        write(count: map.rows)
        write(map.size)
        write(map.anchor)
        write(map.color)
        write(map.blend)
        write(map.tileSet != nil)
        if let set = map.tileSet { write(set) }
        write(optional: map.tileSetName)
        write(count: map.cells.count)
        for cell in map.cells { write(cell) }
        write(map.automapping)
    }

    mutating func write(_ emitter: ArchiveEmitter) {
        write(count: emitter.values.count)
        for key in emitter.values.keys.sorted() {
            write(key)
            write(emitter.values[key]!)
        }
        write(count: emitter.count)
        write(emitter.fieldBitMask)
        write(emitter.position)
        write(emitter.range)
        write(emitter.size)
        write(emitter.acceleration)
        write(emitter.color)
        write(emitter.blend)
        write(emitter.colorSequence) { $0.write($1) }
        write(emitter.alphaSequence) { $0.write($1) }
        write(emitter.scaleSequence) { $0.write($1) }
        write(emitter.blendSequence) { $0.write($1) }
    }

    mutating func write(_ constraint: ArchiveConstraint) {
        switch constraint.kind {
        case let .position(x, y):
            write(UInt8(0))
            write(x)
            write(y)
        case let .distance(range, node, point):
            write(UInt8(1))
            write(range)
            write(optionalCount: node)
            write(point)
        case let .orientation(node, point, offset):
            write(UInt8(2))
            write(optionalCount: node)
            write(point)
            write(offset)
        case let .rotation(range):
            write(UInt8(3))
            write(range)
        }
        write(constraint.isEnabled)
        write(optionalCount: constraint.referenceNode)
    }

    mutating func write(_ action: ArchiveAction) {
        switch action {
        case let .basic(basic):
            write(UInt8(0))
            write(basic)
        case let .animation(frames, time, resize, restore):
            write(UInt8(1))
            write(count: frames.count)
            for frame in frames { write(frame) }
            write(time)
            write(resize)
            write(restore)
        case let .setTexture(frame, resize):
            write(UInt8(2))
            write(frame)
            write(resize)
        case let .sound(name, duration):
            write(UInt8(3))
            write(name)
            write(duration)
        case let .runOnChild(child, name):
            write(UInt8(4))
            write(child)
            write(name)
        case let .sequence(children):
            write(UInt8(5))
            write(count: children.count)
            for child in children { write(child) }
        case let .group(children):
            write(UInt8(6))
            write(count: children.count)
            for child in children { write(child) }
        case let .repeated(child, count):
            write(UInt8(7))
            write(child)
            write(optionalCount: count)
        case let .timed(child, mode):
            write(UInt8(8))
            write(child)
            write(mode)
        }
    }

    mutating func write(_ action: BasicAction) {
        func vector(_ tag: UInt8, _ value: Vector2, _ duration: Duration, _ writer: inout Self) {
            writer.write(tag)
            writer.write(value)
            writer.write(duration)
        }
        func number(_ tag: UInt8, _ value: Float, _ duration: Duration, _ writer: inout Self) {
            writer.write(tag)
            writer.write(value)
            writer.write(duration)
        }
        switch action {
        case let .moveBy(value, duration): vector(0, value, duration, &self)
        case let .moveTo(value, duration): vector(1, value, duration, &self)
        case let .moveToX(value, duration): number(2, value, duration, &self)
        case let .moveToY(value, duration): number(3, value, duration, &self)
        case let .rotateBy(value, duration): number(4, value, duration, &self)
        case let .rotateTo(value, duration, shortestUnitArc):
            number(5, value, duration, &self)
            write(shortestUnitArc)
        case let .scaleToSize(value, duration): vector(6, value, duration, &self)
        case let .scaleBy(value, duration): vector(7, value, duration, &self)
        case let .scaleTo(value, duration): vector(8, value, duration, &self)
        case let .scaleToX(value, duration): number(9, value, duration, &self)
        case let .scaleToY(value, duration): number(10, value, duration, &self)
        case let .fadeAlphaBy(value, duration): number(11, value, duration, &self)
        case let .fadeAlphaTo(value, duration): number(12, value, duration, &self)
        case let .resizeBy(value, duration): vector(13, value, duration, &self)
        case let .resizeTo(value, duration): vector(14, value, duration, &self)
        case let .resizeToWidth(value, duration): number(15, value, duration, &self)
        case let .resizeToHeight(value, duration): number(16, value, duration, &self)
        case let .colorizeBlendFactor(value, duration): number(17, value, duration, &self)
        case let .colorize(color, factor, duration):
            number(18, factor, duration, &self)
            write(color)
        case let .changeSpeedBy(value, duration): number(19, value, duration, &self)
        case let .changeSpeedTo(value, duration): number(20, value, duration, &self)
        case let .strengthBy(value, duration): number(21, value, duration, &self)
        case let .strengthTo(value, duration): number(22, value, duration, &self)
        case let .wait(duration):
            write(UInt8(23))
            write(duration)
        case let .reach(duration):
            write(UInt8(24))
            write(duration)
        case let .follow(path, asOffset, orientToPath, duration):
            write(UInt8(25))
            write(path)
            write(asOffset)
            write(orientToPath)
            write(duration)
        case .hide: write(UInt8(26))
        case .unhide: write(UInt8(27))
        case .removeFromParent: write(UInt8(28))
        case let .animateWarps(grids, times, restore):
            write(UInt8(29))
            write(count: grids.count)
            for grid in grids { write(grid) }
            write(count: times.count)
            for time in times { write(time) }
            write(restore)
        }
    }

    mutating func write(_ body: ArchivePhysicsBody) {
        write(body.shape)
        write(body.density)
        write(body.friction)
        write(body.restitution)
        write(body.linearDamping)
        write(body.angularDamping)
        write(body.velocity)
        write(body.angularVelocity)
        write(body.dynamic)
        write(body.pinned)
        write(body.affectedByGravity)
        write(body.allowsRotation)
        write(body.usesContinuousCollisionDetection)
        write(body.category)
        write(body.collision)
        write(body.contact)
        write(body.charge)
        write(body.fieldBitMask)
    }

    mutating func write(_ world: ArchivePhysicsWorld) {
        write(world.gravity)
        write(world.speed)
        write(count: world.joints.count)
        for joint in world.joints {
            write(count: joint.bodyA)
            write(count: joint.bodyB)
            switch joint.kind {
            case let .pin(anchor, limits, frictionTorque):
                write(UInt8(0))
                write(anchor)
                write(limits: limits)
                write(frictionTorque)
            case let .fixed(anchor):
                write(UInt8(1))
                write(anchor)
            case let .spring(anchorA, anchorB, frequency, damping):
                write(UInt8(2))
                write(anchorA)
                write(anchorB)
                write(frequency)
                write(damping)
            case let .sliding(anchor, axis, limits):
                write(UInt8(3))
                write(anchor)
                write(axis)
                write(limits: limits)
            case let .limit(anchorA, anchorB, maxLength):
                write(UInt8(4))
                write(anchorA)
                write(anchorB)
                write(maxLength)
            }
        }
    }

    mutating func write(limits: ClosedRange<Float>?) {
        write(limits != nil)
        if let limits {
            write(limits.lowerBound)
            write(limits.upperBound)
        }
    }

    mutating func write(_ field: ArchiveField) {
        write(UInt8(ArchiveField.Kind.allCases.firstIndex(of: field.kind)!))
        write(field.isEnabled)
        write(field.strength)
        write(field.falloff)
        write(field.minimumRadius)
        write(field.isExclusive)
        write(field.categoryBitMask)
        write(field.direction)
        write(field.smoothness)
        write(field.animationSpeed)
        write(field.region)
    }

    mutating func write(_ shape: ArchiveShape) {
        write(shape.path)
        write(shape.fillColor)
        write(shape.strokeColor)
        write(shape.lineWidth)
        write(shape.glowWidth)
        switch shape.lineCap {
        case .butt: write(UInt8(0))
        case .round: write(UInt8(1))
        case .square: write(UInt8(2))
        }
        switch shape.lineJoin {
        case .miter: write(UInt8(0))
        case .round: write(UInt8(1))
        case .bevel: write(UInt8(2))
        }
        write(shape.miterLimit)
        write(shape.isAntialiased)
        write(shape.fillTexture != nil)
        if let texture = shape.fillTexture { write(texture) }
        write(shape.strokeTexture != nil)
        if let texture = shape.strokeTexture { write(texture) }
    }

    mutating func write(_ light: ArchiveLight) {
        write(light.isEnabled)
        write(light.lightColor)
        write(light.ambientColor)
        write(light.shadowColor)
        write(light.falloff)
        write(light.categoryBitMask)
    }

    mutating func write(_ shader: ArchiveShader) {
        write(count: shader.id)
        write(optional: shader.source)
        write(optional: shader.fileName)
        write(count: shader.uniforms.count)
        for uniform in shader.uniforms {
            write(uniform.name)
            switch uniform.value {
            case let .value(value):
                write(UInt8(0))
                write(value)
            case let .texture(texture):
                write(UInt8(1))
                write(texture)
            }
        }
        write(count: shader.attributes.count)
        for attribute in shader.attributes {
            write(attribute.name)
            write(attribute.type)
        }
        write(strings: shader.zeroedUniforms)
    }
}

// MARK: Reading

nonisolated extension BakedSceneReader {

    mutating func readSceneArchive() throws(SceneArchiveError) -> SpriteKitSceneArchive {
        let rootID = try readInt()
        var records: [SpriteKitSceneArchive.Record] = []
        for _ in 0 ..< (try readCount(elementSize: 64)) { records.append(try readRecord()) }
        guard records.contains(where: { $0.id == rootID }) else {
            throw .invalid("Baked scene archive without its root")
        }
        var archive = SpriteKitSceneArchive(rootID: rootID, records: records, diagnostics: try readStrings())
        archive.atlasNames = try readStrings()
        return archive
    }

    mutating func readRecord() throws(SceneArchiveError) -> SpriteKitSceneArchive.Record {
        var record = SpriteKitSceneArchive.Record(id: try readInt(), className: try readString())
        record.name = try readOptionalString()
        record.position = try readVector()
        record.scale = try readVector()
        record.rotation = try readFloat()
        record.zPosition = try readFloat()
        record.alpha = try readFloat()
        record.hidden = try readBool()
        record.paused = try readBool()
        record.speed = try readFloat()
        if try readBool() {
            let lower = try readFloat()
            record.reachConstraints = ReachConstraints(lowerAngleLimit: lower, upperAngleLimit: try readFloat())
        }
        for _ in 0 ..< (try readCount(elementSize: 4)) { record.children.append(try readInt()) }
        record.size = try readVector()
        record.anchor = try readVector()
        record.color = try readColor()
        record.blend = try readBlendMode()
        record.colorBlend = try readFloat()
        record.centerRect = try readRect()
        record.texture = try readTextureReference()
        record.textureRect = try readRect()
        switch try readCase(4) {
        case 0: record.scaleMode = .fill
        case 1: record.scaleMode = .aspectFill
        case 2: record.scaleMode = .aspectFit
        default: record.scaleMode = .resizeFill
        }
        record.camera = try readOptionalInt()
        record.text = try readString()
        record.fontName = try readString()
        record.fontSize = try readFloat()
        record.horizontal = try readHorizontalAlignment()
        switch try readCase(4) {
        case 0: record.vertical = .baseline
        case 1: record.vertical = .center
        case 2: record.vertical = .top
        default: record.vertical = .bottom
        }
        record.lineCount = try readInt()
        if try readBool() { record.attributedText = try readAttributedText() }
        record.layoutWidth = try readFloat()
        if try readBool() { record.tileMap = try readTileMap() }
        if try readBool() { record.emitter = try readEmitter() }
        record.target = try readOptionalInt()
        for _ in 0 ..< (try readCount(elementSize: 2)) { record.constraints.append(try readConstraint()) }
        for _ in 0 ..< (try readCount(elementSize: 2)) {
            let action = try readAction()
            record.actions.append(ArchiveNodeAction(action: action, key: try readOptionalString()))
        }
        if try readBool() { record.physicsBody = try readPhysicsBody() }
        if try readBool() { record.physicsWorld = try readPhysicsWorld() }
        record.referenceName = try readOptionalString()
        record.audioName = try readOptionalString()
        record.videoName = try readOptionalString()
        if try readBool() { record.field = try readField() }
        if try readBool() { record.warp = try readWarpGrid() }
        if try readBool() { record.filter = try readEffectFilter() }
        if try readBool() { record.shape = try readShape() }
        record.subdivisionLevels = try readInt()
        guard record.subdivisionLevels <= 64 else { throw .invalid("Invalid subdivision levels in a baked scene archive") }
        record.effectsEnabled = try readBool()
        record.lightingBitMask = try readUInt32()
        record.shadowCastBitMask = try readUInt32()
        record.shadowedBitMask = try readUInt32()
        record.normalTexture = try readTextureReference()
        record.normalTextureRect = try readRect()
        if try readBool() { record.light = try readLight() }
        if try readBool() { record.shader = try readShader() }
        for _ in 0 ..< (try readCount(elementSize: 8)) {
            let name = try readString()
            let values = try readFloats()
            // Shaders read the four floats SpriteKit stores, whatever the attribute's type.
            guard values.count == 4 else { throw .invalid("Invalid attribute value in a baked scene archive") }
            record.attributeValues[name] = values
        }
        record.autoplayLooped = try readBool()
        if try readBool() { record.userData = try readUserData() }
        record.ancestorScale = try readVector()
        record.physicsBodyID = try readOptionalInt()
        return record
    }

    mutating func readTextureReference() throws(SceneArchiveError) -> SpriteKitSceneArchive.TextureReference? {
        guard try readBool() else { return nil }
        let imageName = try readString()
        let atlasName = try readOptionalString(), subtextureName = try readOptionalString()
        let filtering = try readFiltering()
        let image = try readBool() ? try readPixelBuffer() : nil
        return SpriteKitSceneArchive.TextureReference(imageName: imageName, atlasName: atlasName,
            subtextureName: subtextureName, filtering: filtering, image: image)
    }

    mutating func readTexture() throws(SceneArchiveError) -> ArchiveTexture {
        guard let reference = try readTextureReference() else { throw .invalid("Missing texture in a baked scene archive") }
        return ArchiveTexture(reference: reference, rect: try readRect())
    }

    mutating func readAttributedText() throws(SceneArchiveError) -> ArchiveAttributedText {
        var runs: [ArchiveAttributedText.Run] = []
        for _ in 0 ..< (try readCount(elementSize: 32)) {
            let text = try readString(), fontName = try readString()
            let fontSize = try readFloat(), color = try readColor(), kern = try readFloat()
            let alignment = try readBool() ? try readHorizontalAlignment() : nil
            runs.append(ArchiveAttributedText.Run(text: text, fontName: fontName, fontSize: fontSize, color: color,
                kern: kern, alignment: alignment, lineSpacing: try readFloat()))
        }
        let ignored = try readStrings()
        return ArchiveAttributedText(runs: runs, ignoredAttributes: ignored, systemColors: try readStrings())
    }

    mutating func readTileSet() throws(SceneArchiveError) -> SpriteKitTileSetArchive {
        let name = try readOptionalString()
        let layout = try readLayout()
        var definitions: [SpriteKitTileSetArchive.Definition] = []
        for _ in 0 ..< (try readCount(elementSize: 30)) {
            var textures: [ArchiveTexture] = []
            for _ in 0 ..< (try readCount(elementSize: 1)) { textures.append(try readTexture()) }
            guard !textures.isEmpty else { throw .invalid("Tile definition without textures in a baked scene archive") }
            let timePerFrame = try readDouble(), size = try readVector()
            let quarterTurns = try readInt()
            guard quarterTurns < 4 else { throw .invalid("Invalid tile orientation in a baked scene archive") }
            let flipHorizontally = try readBool(), flipVertically = try readBool()
            var normals: [ArchiveTexture] = []
            for _ in 0 ..< (try readCount(elementSize: 1)) { normals.append(try readTexture()) }
            guard normals.count <= textures.count else { throw .invalid("Too many tile normal maps in a baked scene archive") }
            let definitionName = try readOptionalString(), weight = try readInt()
            let userData = try readBool() ? try readUserData() : nil
            definitions.append(SpriteKitTileSetArchive.Definition(textures: textures, normalTextures: normals,
                timePerFrame: timePerFrame, size: size, quarterTurns: quarterTurns, flipHorizontally: flipHorizontally,
                flipVertically: flipVertically, name: definitionName, placementWeight: weight, userData: userData))
        }
        var groups: [SpriteKitTileSetArchive.Group] = []
        for _ in 0 ..< (try readCount(elementSize: 5)) {
            let groupName = try readOptionalString()
            var rules: [SpriteKitTileSetArchive.Rule] = []
            for _ in 0 ..< (try readCount(elementSize: 9)) {
                let ruleName = try readOptionalString(), adjacency = try readUInt32()
                var members: [Int] = []
                for _ in 0 ..< (try readCount(elementSize: 4)) {
                    let member = try readInt()
                    // Maps index definitions by the members of their groups.
                    guard member < definitions.count else { throw .invalid("Unknown tile definition in a baked scene archive") }
                    members.append(member)
                }
                rules.append(SpriteKitTileSetArchive.Rule(name: ruleName, adjacency: adjacency, definitions: members))
            }
            groups.append(SpriteKitTileSetArchive.Group(name: groupName, rules: rules))
        }
        let defaultTileSize = try readVector(), defaultGroup = try readOptionalInt()
        if let defaultGroup, defaultGroup >= groups.count { throw .invalid("Unknown default tile group in a baked scene archive") }
        return SpriteKitTileSetArchive(name: name, layout: layout, definitions: definitions, tileGroups: groups,
                                       defaultTileSize: defaultTileSize, defaultGroup: defaultGroup)
    }

    mutating func readTileMap() throws(SceneArchiveError) -> ArchiveTileMap {
        let columns = try readInt(), rows = try readInt()
        let size = try readVector(), anchor = try readVector(), color = try readColor(), blend = try readBlendMode()
        let tileSet = try readBool() ? try readTileSet() : nil
        let tileSetName = try readOptionalString()
        let count = try readCount(elementSize: 4)
        guard columns > 0, rows > 0, count == columns * rows else {
            throw .invalid("Invalid tile map size in a baked scene archive")
        }
        var cells: [UInt32] = []
        for _ in 0 ..< count { cells.append(try readUInt32()) }
        let map = ArchiveTileMap(columns: columns, rows: rows, size: size, anchor: anchor, color: color, blend: blend,
                                 tileSet: tileSet, tileSetName: tileSetName, cells: cells, automapping: try readBool())
        if let tileSet { try map.validate(tileSet) }
        return map
    }

    mutating func readEmitter() throws(SceneArchiveError) -> ArchiveEmitter {
        var values: [String: Float] = [:]
        for _ in 0 ..< (try readCount(elementSize: 8)) {
            let key = try readString()
            values[key] = try readFloat()
        }
        let count = try readInt(), fieldBitMask = try readUInt32()
        let position = try readVector(), range = try readVector(), size = try readVector()
        let acceleration = try readVector(), color = try readColor(), blend = try readBlendMode()
        let colors = try readKeyframes { (reader: inout Self) throws(SceneArchiveError) in try reader.readColor() }
        let alphas = try readKeyframes { (reader: inout Self) throws(SceneArchiveError) in try reader.readFloat() }
        let scales = try readKeyframes { (reader: inout Self) throws(SceneArchiveError) in try reader.readFloat() }
        let blends = try readKeyframes { (reader: inout Self) throws(SceneArchiveError) in try reader.readFloat() }
        return ArchiveEmitter(values: values, count: count, fieldBitMask: fieldBitMask, position: position, range: range,
            size: size, acceleration: acceleration, color: color, blend: blend, colorSequence: colors,
            alphaSequence: alphas, scaleSequence: scales, blendSequence: blends)
    }

    mutating func readConstraint() throws(SceneArchiveError) -> ArchiveConstraint {
        let kind: ArchiveConstraint.Kind
        switch try readCase(4) {
        case 0:
            let x = try readConstraintRange()
            kind = .position(x: x, y: try readConstraintRange())
        case 1:
            let range = try readConstraintRange(), node = try readOptionalInt()
            kind = .distance(range, node: node, point: try readVector())
        case 2:
            let node = try readOptionalInt(), point = try readVector()
            kind = .orientation(node: node, point: point, offset: try readConstraintRange())
        default:
            kind = .rotation(try readConstraintRange())
        }
        let isEnabled = try readBool()
        return ArchiveConstraint(kind: kind, isEnabled: isEnabled, referenceNode: try readOptionalInt())
    }

    mutating func readAction() throws(SceneArchiveError) -> ArchiveAction {
        try nest()
        defer { unnest() }
        let tag = try readCase(9)
        switch tag {
        case 0: return .basic(try readBasicAction())
        case 1:
            var frames: [ArchiveTexture] = []
            for _ in 0 ..< (try readCount(elementSize: 1)) { frames.append(try readTexture()) }
            guard !frames.isEmpty else { throw .invalid("Animation without frames in a baked scene archive") }
            let time = try readDuration(), resize = try readBool()
            return .animation(frames, time, resize: resize, restore: try readBool())
        case 2:
            let frame = try readTexture()
            return .setTexture(frame, resize: try readBool())
        case 3:
            let name = try readString()
            return .sound(name, try readDuration())
        case 4:
            let child = try readAction()
            return .runOnChild(child, try readString())
        case 5, 6:
            var children: [ArchiveAction] = []
            for _ in 0 ..< (try readCount(elementSize: 1)) { children.append(try readAction()) }
            return tag == 5 ? .sequence(children) : .group(children)
        case 7:
            let child = try readAction()
            return .repeated(child, count: try readOptionalInt())
        default:
            let child = try readAction()
            return .timed(child, try readTimingMode())
        }
    }

    mutating func readBasicAction() throws(SceneArchiveError) -> BasicAction {
        let tag = try readCase(30)
        switch tag {
        case 0, 1, 6, 7, 8, 13, 14:
            let value = try readVector(), duration = try readDuration()
            switch tag {
            case 0: return .moveBy(value, duration)
            case 1: return .moveTo(value, duration)
            case 6: return .scaleToSize(value, duration)
            case 7: return .scaleBy(value, duration)
            case 8: return .scaleTo(value, duration)
            case 13: return .resizeBy(value, duration)
            default: return .resizeTo(value, duration)
            }
        case 23: return .wait(try readDuration())
        case 24: return .reach(try readDuration())
        case 25:
            let path = try readPath(), asOffset = try readBool(), orientToPath = try readBool()
            return .follow(path, asOffset: asOffset, orientToPath: orientToPath, try readDuration())
        case 26: return .hide
        case 27: return .unhide
        case 28: return .removeFromParent
        case 29:
            var grids: [WarpGeometryGrid] = []
            for _ in 0 ..< (try readCount(elementSize: 16)) { grids.append(try readWarpGrid()) }
            var times: [Double] = []
            for _ in 0 ..< (try readCount(elementSize: 8)) { times.append(try readDouble()) }
            let restore = try readBool()
            guard Action.animate(withWarps: grids, times: times, restore: restore) != nil else {
                throw .invalid("Invalid warp animation in a baked scene archive")
            }
            return .animateWarps(grids, times: times, restore: restore)
        default:
            let value = try readFloat(), duration = try readDuration()
            switch tag {
            case 2: return .moveToX(value, duration)
            case 3: return .moveToY(value, duration)
            case 4: return .rotateBy(value, duration)
            case 5: return .rotateTo(value, duration, shortestUnitArc: try readBool())
            case 9: return .scaleToX(value, duration)
            case 10: return .scaleToY(value, duration)
            case 11: return .fadeAlphaBy(value, duration)
            case 12: return .fadeAlphaTo(value, duration)
            case 15: return .resizeToWidth(value, duration)
            case 16: return .resizeToHeight(value, duration)
            case 17: return .colorizeBlendFactor(value, duration)
            case 18: return .colorize(try readColor(), blendFactor: value, duration)
            case 19: return .changeSpeedBy(value, duration)
            case 20: return .changeSpeedTo(value, duration)
            case 21: return .strengthBy(value, duration)
            default: return .strengthTo(value, duration)
            }
        }
    }

    mutating func readPhysicsBody() throws(SceneArchiveError) -> ArchivePhysicsBody {
        let shape = try readPhysicsShape()
        let density = try readFloat(), friction = try readFloat(), restitution = try readFloat()
        let linearDamping = try readFloat(), angularDamping = try readFloat()
        let velocity = try readVector(), angularVelocity = try readFloat()
        let dynamic = try readBool(), pinned = try readBool(), affectedByGravity = try readBool()
        let allowsRotation = try readBool(), continuous = try readBool()
        let category = try readUInt32(), collision = try readUInt32(), contact = try readUInt32()
        let charge = try readFloat()
        return ArchivePhysicsBody(shape: shape, density: density, friction: friction, restitution: restitution,
            linearDamping: linearDamping, angularDamping: angularDamping, velocity: velocity,
            angularVelocity: angularVelocity, dynamic: dynamic, pinned: pinned, affectedByGravity: affectedByGravity,
            allowsRotation: allowsRotation, usesContinuousCollisionDetection: continuous, category: category,
            collision: collision, contact: contact, charge: charge, fieldBitMask: try readUInt32())
    }

    mutating func readPhysicsWorld() throws(SceneArchiveError) -> ArchivePhysicsWorld {
        let gravity = try readVector(), speed = try readFloat()
        var joints: [ArchiveJoint] = []
        for _ in 0 ..< (try readCount(elementSize: 17)) {
            let bodyA = try readInt(), bodyB = try readInt()
            let kind: ArchiveJoint.Kind
            switch try readCase(5) {
            case 0:
                let anchor = try readVector(), limits = try readLimits()
                kind = .pin(anchor: anchor, limits: limits, frictionTorque: try readFloat())
            case 1: kind = .fixed(anchor: try readVector())
            case 2:
                let anchorA = try readVector(), anchorB = try readVector(), frequency = try readFloat()
                kind = .spring(anchorA: anchorA, anchorB: anchorB, frequency: frequency, damping: try readFloat())
            case 3:
                let anchor = try readVector(), axis = try readVector()
                kind = .sliding(anchor: anchor, axis: axis, limits: try readLimits())
            default:
                let anchorA = try readVector(), anchorB = try readVector()
                kind = .limit(anchorA: anchorA, anchorB: anchorB, maxLength: try readFloat())
            }
            joints.append(ArchiveJoint(bodyA: bodyA, bodyB: bodyB, kind: kind))
        }
        return ArchivePhysicsWorld(gravity: gravity, speed: speed, joints: joints)
    }

    mutating func readLimits() throws(SceneArchiveError) -> ClosedRange<Float>? {
        guard try readBool() else { return nil }
        let lower = try readFloat(), upper = try readFloat()
        guard lower <= upper else { throw .invalid("Invalid joint limits in a baked scene archive") }
        return lower ... upper
    }

    mutating func readField() throws(SceneArchiveError) -> ArchiveField {
        let kind = ArchiveField.Kind.allCases[Int(try readCase(UInt8(ArchiveField.Kind.allCases.count)))]
        let isEnabled = try readBool(), strength = try readFloat(), falloff = try readFloat()
        let minimumRadius = try readFloat(), isExclusive = try readBool(), categoryBitMask = try readUInt32()
        let direction = try readVector(), smoothness = try readFloat(), animationSpeed = try readFloat()
        return ArchiveField(kind: kind, isEnabled: isEnabled, strength: strength, falloff: falloff,
            minimumRadius: minimumRadius, isExclusive: isExclusive, categoryBitMask: categoryBitMask,
            direction: direction, smoothness: smoothness, animationSpeed: animationSpeed, region: try readFieldRegion())
    }

    mutating func readShape() throws(SceneArchiveError) -> ArchiveShape {
        let path = try readPath(), fillColor = try readColor(), strokeColor = try readColor()
        let lineWidth = try readFloat(), glowWidth = try readFloat()
        let lineCap: ShapeNode.LineCap
        switch try readCase(3) {
        case 0: lineCap = .butt
        case 1: lineCap = .round
        default: lineCap = .square
        }
        let lineJoin: ShapeNode.LineJoin
        switch try readCase(3) {
        case 0: lineJoin = .miter
        case 1: lineJoin = .round
        default: lineJoin = .bevel
        }
        let miterLimit = try readFloat(), isAntialiased = try readBool()
        let fillTexture = try readBool() ? try readTexture() : nil
        let strokeTexture = try readBool() ? try readTexture() : nil
        return ArchiveShape(path: path, fillColor: fillColor, strokeColor: strokeColor, lineWidth: lineWidth,
            glowWidth: glowWidth, lineCap: lineCap, lineJoin: lineJoin, miterLimit: miterLimit,
            isAntialiased: isAntialiased, fillTexture: fillTexture, strokeTexture: strokeTexture)
    }

    mutating func readLight() throws(SceneArchiveError) -> ArchiveLight {
        let isEnabled = try readBool(), lightColor = try readColor(), ambientColor = try readColor()
        let shadowColor = try readColor(), falloff = try readFloat()
        return ArchiveLight(isEnabled: isEnabled, lightColor: lightColor, ambientColor: ambientColor,
            shadowColor: shadowColor, falloff: falloff, categoryBitMask: try readUInt32())
    }

    mutating func readShader() throws(SceneArchiveError) -> ArchiveShader {
        let id = try readInt(), source = try readOptionalString(), fileName = try readOptionalString()
        guard source != nil || fileName != nil else { throw .invalid("Shader without source in a baked scene archive") }
        var uniforms: [ArchiveShader.NamedUniform] = []
        for _ in 0 ..< (try readCount(elementSize: 6)) {
            let name = try readString()
            let value: ArchiveShader.Uniform = try readCase(2) == 0 ? .value(try readShaderValue()) : .texture(try readTexture())
            uniforms.append(ArchiveShader.NamedUniform(name: name, value: value))
        }
        var attributes: [ShaderProgram.Declaration] = []
        for _ in 0 ..< (try readCount(elementSize: 5)) {
            let name = try readString()
            attributes.append(ShaderProgram.Declaration(name: name, type: try readShaderValueType()))
        }
        return ArchiveShader(id: id, source: source, fileName: fileName, uniforms: uniforms, attributes: attributes,
                             zeroedUniforms: try readStrings())
    }
}
