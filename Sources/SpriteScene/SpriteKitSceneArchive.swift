//
//  SpriteKitSceneArchive.swift
//  SpriteScene
//

import SpriteCore
import SpriteMath
import SpriteGraph
import SpritePhysics

nonisolated public enum SceneArchiveError: Error, Equatable, Sendable {
    case invalid(String)
    case unsupported(String)
    case missingTexture(String)
    case missingFont(String)
    case missingTileSet(String)
    case missingReference(String)
    case missingSound(String)
    case missingShader(String)
}

/// A SpriteKit scene archive's nodes, as SpriteFormats reads them from a keyed archive or a
/// baker stores them, which ``makeNode(textureResolver:fontResolver:tileSetResolver:referenceResolver:soundResolver:shaderResolver:)``
/// builds in SpriteGraph. Archived classes are never instantiated.
nonisolated public struct SpriteKitSceneArchive: Equatable, Sendable {
    /// Supported archive node layouts for explicitly importing custom subclasses.
    /// Mapping restores standard fields only, never custom code or custom fields.
    nonisolated public enum NodeClass: String, Sendable, CaseIterable {
        case scene = "SKScene"
        case node = "SKNode"
        case sprite = "SKSpriteNode"
        case camera = "SKCameraNode"
        case label = "SKLabelNode"
        case emitter = "SKEmitterNode"
        case tileMap = "SKTileMapNode"
        case reference = "SKReferenceNode"
        case audio = "SKAudioNode"
        case video = "SKVideoNode"
        case shape = "SKShapeNode"
        case linearGravityField = "SKLinearGravityFieldNode"
        case radialGravityField = "SKRadialGravityFieldNode"
        case velocityField = "SKVelocityFieldNode"
        case dragField = "SKDragFieldNode"
        case vortexField = "SKVortexFieldNode"
        case noiseField = "SKNoiseFieldNode"
        case turbulenceField = "SKTurbulenceFieldNode"
        case springField = "SKSpringFieldNode"
        case electricField = "SKElectricFieldNode"
        case magneticField = "SKMagneticFieldNode"
        case effect = "SKEffectNode"
        case light = "SKLightNode"
    }

    nonisolated public struct TextureReference: Hashable, Sendable {
        /// The image's name, empty for an ``image`` the archive holds.
        public let imageName: String
        /// The atlas holding the texture as ``subtextureName``, which the resolver should return
        /// whole: SpriteKit's own trimming and rotation of it in its atlas aren't applied.
        public let atlasName: String?
        public let subtextureName: String?
        public let filtering: TextureFiltering
        /// The pixels of a texture made from an image or from pixel data, which the archive holds.
        public let image: PixelBuffer?

        public init(imageName: String, atlasName: String? = nil, subtextureName: String? = nil,
                    filtering: TextureFiltering, image: PixelBuffer? = nil) {
            self.imageName = imageName
            self.atlasName = atlasName
            self.subtextureName = subtextureName
            self.filtering = filtering
            self.image = image
        }

        /// Hashes an image by its size alone, so large images are cheap to look up.
        public func hash(into hasher: inout Hasher) {
            hasher.combine(imageName)
            hasher.combine(atlasName)
            hasher.combine(subtextureName)
            hasher.combine(filtering)
            hasher.combine(image?.width)
            hasher.combine(image?.height)
        }
    }

    package struct Record: Equatable, Sendable {
        package var id: Int
        package var className: String
        package var name: String?
        package var position = Vector2.zero
        package var scale = Vector2.one
        package var rotation: Float = 0
        package var zPosition: Float = 0
        package var alpha: Float = 1
        package var hidden = false
        package var paused = false
        package var speed: Float = 1
        package var reachConstraints: ReachConstraints?
        package var children: [Int] = []
        package var size = Vector2.zero
        package var anchor = Vector2.zero
        package var color = Color.white
        package var blend: BlendMode = .alpha
        package var colorBlend: Float = 0
        package var centerRect = Rect.unit
        package var texture: TextureReference?
        package var textureRect = Rect.unit
        package var scaleMode: Scene.ScaleMode = .aspectFill
        package var camera: Int?
        package var text = ""
        package var fontName = ""
        package var fontSize: Float = 32
        package var horizontal: Label.HorizontalAlignment = .center
        package var vertical: Label.VerticalAlignment = .baseline
        package var lineCount = 1
        package var attributedText: ArchiveAttributedText?
        package var layoutWidth: Float = 0
        package var tileMap: ArchiveTileMap?
        package var emitter: ArchiveEmitter?
        package var target: Int?
        package var constraints: [ArchiveConstraint] = []
        package var actions: [ArchiveNodeAction] = []
        package var physicsBody: ArchivePhysicsBody?
        package var physicsWorld: ArchivePhysicsWorld?
        package var referenceName: String?
        package var audioName: String?
        package var videoName: String?
        package var field: ArchiveField?
        package var warp: WarpGeometryGrid?
        package var filter: EffectFilter?
        package var shape: ArchiveShape?
        package var subdivisionLevels = 2
        package var effectsEnabled = false
        package var lightingBitMask: UInt32 = 0
        package var shadowCastBitMask: UInt32 = 0
        package var shadowedBitMask: UInt32 = 0
        package var normalTexture: TextureReference?
        package var normalTextureRect = Rect.unit
        package var light: ArchiveLight?
        package var shader: ArchiveShader?
        package var attributeValues: [String: [Float]] = [:]
        package var autoplayLooped = true
        package var userData: [String: UserDataValue]?
        /// The product of the ancestors' scales, which SpriteKit scales the node's body by.
        package var ancestorScale = Vector2.one
        /// The archive reference of the node's physics body, which joints name it by.
        package var physicsBodyID: Int?

        package init(id: Int, className: String) {
            self.id = id
            self.className = className
        }
    }

    package var rootID: Int
    package var records: [Record]
    /// Describes deliberately omitted metadata.
    public let diagnostics: [String]
    /// The atlases the archive's textures name, for a texture resolver to load ahead of time.
    /// Referenced scenes and tile sets may name others.
    public var atlasNames: [String] = []

    /// A scene of one empty node, for a reference resolver to return in place of a scene it
    /// can't find: SpriteKit leaves such a reference node empty.
    public static let missingReference = SpriteKitSceneArchive(rootID: 0,
        records: [Record(id: 0, className: "SKNode")], diagnostics: [])

    package init(rootID: Int, records: [Record], diagnostics: [String]) {
        self.rootID = rootID
        self.records = records
        self.diagnostics = diagnostics
    }

    /// Whether sprites draw with custom shaders, which only some renderers run.
    public var usesShaders: Bool { records.contains { $0.shader != nil } }

    /// Names of the files holding shader sources, for a shader resolver to find.
    public var shaderFileNames: [String] {
        Set(records.compactMap { $0.shader.flatMap { $0.source == nil ? $0.fileName : nil } }).sorted()
    }

    /// Direct external references; nested archives may declare further names.
    public var referenceNames: [String] { Set(records.compactMap { $0.referenceName }).sorted() }

    /// The largest font size each label font is used at, by font name, for labels with text.
    /// Font resolvers can rasterize at this size so glyphs aren't magnified.
    public var labelFonts: [String: Float] {
        records.reduce(into: [:]) { fonts, record in
            guard record.className == "SKLabelNode" else { return }
            if let attributed = record.attributedText {
                for run in attributed.runs {
                    fonts[run.fontName] = max(fonts[run.fontName] ?? 0, run.fontSize)
                }
                return
            }
            guard !record.text.isEmpty else { return }
            fonts[record.fontName] = max(fonts[record.fontName] ?? 0, record.fontSize)
        }
    }
}

// Nodes belong to the main actor, as SpriteGraph's do; Embedded Swift has no actors.
extension SpriteKitSceneArchive {

    /// Resolvers supply backend-owned textures, fonts, referenced archives, and sound callbacks.
    /// Sound callbacks run when their actions start; waiting uses archived action duration.
    /// Return the named image or atlas entry before the archive's texture-rect crop.
    public func makeNode(
        textureResolver: (TextureReference) throws -> Texture? = { _ in nil },
        fontResolver: (String) throws -> BitmapFont? = { _ in nil },
        tileSetResolver: (String) throws -> SpriteKitTileSetArchive? = { _ in nil },
        referenceResolver: (String) throws -> SpriteKitSceneArchive? = { _ in nil },
        soundResolver: (String) throws -> Action.Block? = { _ in nil },
        shaderResolver: (String) throws -> String? = { _ in nil }
    ) throws -> Node {
        var textures: [TextureReference: Texture] = [:]
        var fonts: [String: BitmapFont] = [:]
        var tileSets: [String: SpriteKitTileSetArchive] = [:]
        var sounds: [String: Action.Block] = [:]
        var shaderSources: [String: String] = [:]
        func resolveTexture(_ reference: TextureReference, rect: Rect) throws -> Texture {
            if textures[reference] == nil {
                guard let texture = try textureResolver(reference) else {
                    throw SceneArchiveError.missingTexture(reference.imageName)
                }
                textures[reference] = texture
            }
            guard let texture = textures[reference] else { throw SceneArchiveError.missingTexture(reference.imageName) }
            return texture.subtexture(inUnitRect: rect)
        }
        var references: [String: SpriteKitSceneArchive] = [:]
        var activeReferences = Set<String>()
        var remainingNodes = 100_000
        func build(_ archive: SpriteKitSceneArchive, depth: Int, inheritedScale: Vector2) throws -> Node {
            guard depth < 32, archive.records.count <= remainingNodes else {
                throw SceneArchiveError.invalid("Excessive reference expansion")
            }
            remainingNodes -= archive.records.count
            let records = archive.records
            let rootID = archive.rootID
            var nodes: [Int: Node] = [:]
            // Nodes that share a shader in the archive share one here.
            var shaders: [Int: Shader] = [:]
            for record in records {
                var texture: Texture?
                if let reference = record.texture { texture = try resolveTexture(reference, rect: record.textureRect) }
                let node: Node
                switch record.className {
                case "SKScene" where depth == 0:
                    let scene = Scene(size: record.size)
                    scene.scaleMode = record.scaleMode
                    scene.anchorPoint = record.anchor
                    scene.backgroundColor = record.color
                    if let world = record.physicsWorld {
                        scene.physicsWorld.gravity = world.gravity
                        scene.physicsWorld.speed = world.speed
                    }
                    node = scene
                case "SKSpriteNode":
                    let sprite = Sprite(texture: texture, color: record.color, size: record.size)
                    sprite.anchorPoint = record.anchor
                    sprite.colorBlendFactor = record.colorBlend
                    sprite.centerRect = record.centerRect
                    sprite.blendMode = record.blend
                    sprite.lightingBitMask = record.lightingBitMask
                    sprite.shadowCastBitMask = record.shadowCastBitMask
                    sprite.shadowedBitMask = record.shadowedBitMask
                    sprite.warpGeometry = record.warp
                    sprite.subdivisionLevels = record.subdivisionLevels
                    if let reference = record.normalTexture {
                        sprite.normalTexture = try resolveTexture(reference, rect: record.normalTextureRect)
                    }
                    node = sprite
                case "SKLabelNode":
                    func font(named name: String) throws -> BitmapFont {
                        if let font = fonts[name] { return font }
                        guard let font = try fontResolver(name) else { throw SceneArchiveError.missingFont(name) }
                        fonts[name] = font
                        return font
                    }
                    if record.attributedText == nil, !record.text.isEmpty { _ = try font(named: record.fontName) }
                    let label = Label(text: record.text, font: fonts[record.fontName], fontSize: record.fontSize)
                    label.attributedText = try record.attributedText?.runs.map { run in
                        Label.TextRun(run.text, font: try font(named: run.fontName), fontSize: run.fontSize, color: run.color,
                            kern: run.kern, alignment: run.alignment, lineSpacing: run.lineSpacing)
                    }
                    label.color = record.color
                    label.blendMode = record.blend
                    label.horizontalAlignmentMode = record.horizontal
                    label.verticalAlignmentMode = record.vertical
                    label.alignsToGlyphBounds = true
                    label.numberOfLines = record.lineCount
                    label.preferredMaxLayoutWidth = record.layoutWidth
                    node = label
                case "SKTileMapNode":
                    guard let map = record.tileMap else { throw SceneArchiveError.invalid("Missing tile map") }
                    let set: SpriteKitTileSetArchive
                    if let embedded = map.tileSet { set = embedded }
                    else {
                        guard let name = map.tileSetName else { throw SceneArchiveError.invalid("Missing tile set name") }
                        if tileSets[name] == nil {
                            guard let resolved = try tileSetResolver(name) else { throw SceneArchiveError.missingTileSet(name) }
                            tileSets[name] = resolved
                        }
                        guard let resolved = tileSets[name] else { throw SceneArchiveError.missingTileSet(name) }
                        set = resolved
                    }
                    node = try map.makeNode(set: set) { try resolveTexture($0.reference, rect: $0.rect) }
                case "SKEmitterNode":
                    guard let emitter = record.emitter else { throw SceneArchiveError.invalid("Missing emitter settings") }
                    node = emitter.makeEmitter(texture: texture)
                case "SKCameraNode": node = Camera()
                case "SKLightNode":
                    let light = LightNode()
                    record.light?.apply(to: light)
                    node = light
                case "SKEffectNode":
                    let effect = EffectNode()
                    effect.shouldEnableEffects = record.effectsEnabled
                    effect.blendMode = record.blend
                    effect.filter = record.filter
                    node = effect
                case "SKAudioNode":
                    guard let name = record.audioName else { throw SceneArchiveError.invalid("Missing audio node filename") }
                    let audio = AudioNode(fileNamed: name)
                    audio.autoplayLooped = record.autoplayLooped
                    node = audio
                case let name where ArchiveField.classNames.contains(name):
                    guard let field = record.field else { throw SceneArchiveError.invalid("Missing field settings") }
                    node = field.makeNode()
                case "SKShapeNode":
                    guard let shape = record.shape else { throw SceneArchiveError.invalid("Missing shape settings") }
                    node = shape.makeNode(
                        fillTexture: try shape.fillTexture.map { try resolveTexture($0.reference, rect: $0.rect) },
                        strokeTexture: try shape.strokeTexture.map { try resolveTexture($0.reference, rect: $0.rect) })
                case "SKVideoNode":
                    guard let name = record.videoName else { throw SceneArchiveError.invalid("Missing video node filename") }
                    let video = VideoNode(fileNamed: name)
                    // Without an archived size, the node takes the video's.
                    if record.size != .zero { video.size = record.size }
                    // SpriteKit doesn't archive a video node's anchor point and reads it back as zero.
                    video.anchorPoint = .zero
                    node = video
                default: node = Node()
                }
                if let archived = record.shader {
                    if shaders[archived.id] == nil {
                        var source = archived.source
                        if source == nil, let name = archived.fileName {
                            if shaderSources[name] == nil {
                                guard let resolved = try shaderResolver(name) else {
                                    throw SceneArchiveError.missingShader(name)
                                }
                                shaderSources[name] = resolved
                            }
                            source = shaderSources[name]
                        }
                        shaders[archived.id] = try archived.makeShader(source: source ?? "") {
                            try resolveTexture($0.reference, rect: $0.rect)
                        }
                    }
                    let shader = shaders[archived.id]
                    let values = archived.attributeValues(record.attributeValues)
                    switch node {
                    case let sprite as Sprite:
                        sprite.shader = shader
                        sprite.attributeValues = values
                    case let emitter as ParticleEmitter:
                        emitter.shader = shader
                        emitter.attributeValues = values
                    case let effect as EffectNode:
                        effect.shader = shader
                        effect.attributeValues = values
                    case let scene as Scene:
                        scene.shader = shader
                        scene.shouldEnableEffects = record.effectsEnabled
                        scene.attributeValues = values
                    default: break
                    }
                }
                node.name = record.name
                node.position = record.position
                node.scale = record.scale
                node.zRotation = record.rotation
                node.zPosition = record.zPosition
                node.alpha = record.alpha
                node.isHidden = record.hidden
                node.isPaused = record.paused
                node.speed = record.speed
                node.reachConstraints = record.reachConstraints
                node.userData = record.userData
                node.physicsBody = record.physicsBody?.makeBody(scale: inheritedScale * record.ancestorScale)
                for action in record.actions {
                    let resolved = try action.action.makeAction(texture: { try resolveTexture($0.reference, rect: $0.rect) },
                        sound: { name in
                            if let playback = sounds[name] { return playback }
                            guard let playback = try soundResolver(name) else { throw SceneArchiveError.missingSound(name) }
                            sounds[name] = playback
                            return playback
                        })
                    node.run(resolved, withKey: action.key)
                }
                nodes[record.id] = node
            }
            for record in records {
                guard let parent = nodes[record.id] else { throw SceneArchiveError.invalid("Missing node") }
                for child in record.children {
                    guard let node = nodes[child] else { throw SceneArchiveError.invalid("Missing child") }
                    parent.addChild(node)
                }
                parent.constraints = record.constraints.compactMap { $0.makeConstraint(nodes: nodes) }
                if let emitter = parent as? ParticleEmitter, let target = record.target {
                    emitter.targetNode = nodes[target]
                }
                if let scene = parent as? Scene, let camera = record.camera {
                    scene.camera = nodes[camera] as? Camera
                }
            }
            for record in records {
                guard let name = record.referenceName, let parent = nodes[record.id] else { continue }
                guard activeReferences.insert(name).inserted else {
                    throw SceneArchiveError.invalid("Cyclic reference node: \(name)")
                }
                defer { activeReferences.remove(name) }
                if references[name] == nil {
                    guard let resolved = try referenceResolver(name) else {
                        throw SceneArchiveError.missingReference(name)
                    }
                    references[name] = resolved
                }
                guard let resolved = references[name] else { throw SceneArchiveError.missingReference(name) }
                let child = try build(resolved, depth: depth + 1,
                    inheritedScale: inheritedScale * record.ancestorScale * record.scale)
                parent.addChild(child)
            }
            // Joints connect bodies where the archive placed them, in the scene's coordinates.
            if depth == 0, let scene = nodes[rootID] as? Scene,
               let joints = records.first(where: { $0.id == rootID })?.physicsWorld?.joints, !joints.isEmpty {
                var bodies: [Int: PhysicsBody] = [:]
                for record in records {
                    guard let id = record.physicsBodyID, let node = nodes[record.id], let body = node.physicsBody else { continue }
                    let origin = scene.convert(.zero, from: node)
                    let tip = scene.convert(Vector2(1, 0), from: node)
                    body.position = origin
                    body.rotation = Math.atan2(tip.y - origin.y, tip.x - origin.x)
                    bodies[id] = body
                }
                for joint in joints {
                    guard let a = bodies[joint.bodyA], let b = bodies[joint.bodyB] else {
                        throw SceneArchiveError.invalid("Joint body missing from the scene")
                    }
                    scene.physicsWorld.add(joint.makeJoint(bodyA: a, bodyB: b))
                }
            }
            guard let root = nodes[rootID] else { throw SceneArchiveError.invalid("Missing root") }
            return root
        }
        return try build(self, depth: 0, inheritedScale: .one)
    }
}
