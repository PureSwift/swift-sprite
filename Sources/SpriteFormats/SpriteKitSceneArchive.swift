import Foundation
import SpriteCore
import SpriteGraph
import SpritePhysics

public enum SceneArchiveError: Error, Equatable, Sendable {
    case invalid(String)
    case unsupported(String)
    case missingTexture(String)
    case missingFont(String)
    case missingTileSet(String)
    case missingReference(String)
    case missingSound(String)
    case missingShader(String)
}

/// Reads binary or XML SpriteKit keyed archives through Foundation.
/// Archived classes are never instantiated; supported nodes are built in SpriteGraph.
public struct SpriteKitSceneArchive: Sendable {
    /// Supported archive node layouts for explicitly importing custom subclasses.
    /// Mapping restores standard fields only, never custom code or custom fields.
    public enum NodeClass: String, Sendable, CaseIterable {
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

    public struct TextureReference: Hashable, Sendable {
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

    private struct Record: Sendable {
        let id: Int
        let className: String
        var name: String?
        var position = Vector2.zero
        var scale = Vector2.one
        var rotation: Float = 0
        var zPosition: Float = 0
        var alpha: Float = 1
        var hidden = false
        var paused = false
        var speed: Float = 1
        var reachConstraints: ReachConstraints?
        var children: [Int] = []
        var size = Vector2.zero
        var anchor = Vector2.zero
        var color = Color.white
        var blend: BlendMode = .alpha
        var colorBlend: Float = 0
        var centerRect = Rect.unit
        var texture: TextureReference?
        var textureRect = Rect.unit
        var scaleMode: Scene.ScaleMode = .aspectFill
        var camera: Int?
        var text = ""
        var fontName = ""
        var fontSize: Float = 32
        var horizontal: Label.HorizontalAlignment = .center
        var vertical: Label.VerticalAlignment = .baseline
        var lineCount = 1
        var attributedText: ArchiveAttributedText?
        var layoutWidth: Float = 0
        var tileMap: ArchiveTileMap?
        var emitter: ArchiveEmitter?
        var target: Int?
        var constraints: [ArchiveConstraint] = []
        var actions: [ArchiveNodeAction] = []
        var physicsBody: ArchivePhysicsBody?
        var physicsWorld: ArchivePhysicsWorld?
        var referenceName: String?
        var audioName: String?
        var videoName: String?
        var field: ArchiveField?
        var warp: WarpGeometryGrid?
        var filter: EffectFilter?
        var shape: ArchiveShape?
        var subdivisionLevels = 2
        var effectsEnabled = false
        var lightingBitMask: UInt32 = 0
        var shadowCastBitMask: UInt32 = 0
        var shadowedBitMask: UInt32 = 0
        var normalTexture: TextureReference?
        var normalTextureRect = Rect.unit
        var light: ArchiveLight?
        var shader: ArchiveShader?
        var attributeValues: [String: [Float]] = [:]
        var autoplayLooped = true
        var userData: [String: UserDataValue]?
        /// The product of the ancestors' scales, which SpriteKit scales the node's body by.
        var ancestorScale = Vector2.one
        /// The archive reference of the node's physics body, which joints name it by.
        var physicsBodyID: Int?
    }

    private let rootID: Int
    private let records: [Record]
    /// Describes deliberately omitted metadata.
    public let diagnostics: [String]
    /// The atlases the archive's textures name, for a texture resolver to load ahead of time.
    /// Referenced scenes and tile sets may name others.
    public var atlasNames: [String] = []

    /// A scene of one empty node, for a reference resolver to return in place of a scene it
    /// can't find: SpriteKit leaves such a reference node empty.
    public static let missingReference = SpriteKitSceneArchive(rootID: 0,
        records: [Record(id: 0, className: "SKNode")], diagnostics: [])

    /// Whether sprites draw with custom shaders, which only some renderers run.
    public var usesShaders: Bool { records.contains { $0.shader != nil } }

    /// Names of the files holding shader sources, for a shader resolver to find.
    public var shaderFileNames: [String] {
        Set(records.compactMap { $0.shader.flatMap { $0.source == nil ? $0.fileName : nil } }).sorted()
    }

    /// Direct external references; nested archives may declare further names.
    public var referenceNames: [String] { Set(records.compactMap(\.referenceName)).sorted() }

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

    public static func decode(at url: URL, customNodeClasses: [String: NodeClass] = [:]) async throws -> SpriteKitSceneArchive {
        try await Task.detached { try decode(Data(contentsOf: url), customNodeClasses: customNodeClasses) }.value
    }

    /// Custom class names require explicit mappings. Built-in classes cannot be overridden.
    public static func decode(_ data: Data, customNodeClasses: [String: NodeClass] = [:]) throws -> SpriteKitSceneArchive {
        guard customNodeClasses.keys.allSatisfy({ !$0.isEmpty && NodeClass(rawValue: $0) == nil }) else {
            throw SceneArchiveError.invalid("Custom node mappings must use nonempty, non-built-in class names")
        }
        let graph = try KeyedArchive(ArchivePropertyList.decode(data))
        var records: [Record] = []
        var seen = Set<Int>()
        var seenBodies = Set<Int>()
        var actionDecoder = ArchiveActionDecoder(graph: graph)
        var diagnostics: [String] = []

        func visit(_ id: Int, depth: Int, ancestorScale: Vector2 = .one) throws {
            guard depth < 128, seen.count < 100_000, seen.insert(id).inserted else {
                throw SceneArchiveError.invalid("Cyclic, shared, or excessively deep node hierarchy")
            }
            let fields = try graph.dictionary(.uid(id))
            let archivedClass = try graph.className(fields)
            // Without a mapping, an app-defined class loads as the SpriteKit class the Scene Editor
            // recorded in `_originalClass`, as SpriteKit itself would with the custom class missing.
            let originalClass = try graph.string(fields["_originalClass"]).flatMap(NodeClass.init(rawValue:))
            guard let nodeClass = NodeClass(rawValue: archivedClass) ?? customNodeClasses[archivedClass] ?? originalClass else {
                throw SceneArchiveError.unsupported("Node class \(archivedClass) at object \(id)")
            }
            let className = nodeClass.rawValue
            if archivedClass != className {
                diagnostics.append("Object \(id): \(archivedClass) imported as \(className); custom fields and behavior are not restored.")
            }
            if className == "SKScene", id != graph.rootID {
                throw SceneArchiveError.invalid("A scene cannot be a child node")
            }
            // Joint limits for reach actions.
            var reachConstraints: ReachConstraints?
            if try !graph.isNull(fields["_reachConstraints"]) {
                let reach = try graph.dictionary(fields["_reachConstraints"])
                reachConstraints = ReachConstraints(
                    lowerAngleLimit: try graph.number(reach["_lowerAngleLimit"], default: 0),
                    upperAngleLimit: try graph.number(reach["_upperAngleLimit"], default: 2 * .pi))
            }
            let constraints = try graph.array(fields["_constraints"]).map { try ArchiveConstraint($0, graph: graph) }
            // Sprites, emitters, effect nodes and scenes can draw with shaders.
            var shader: ArchiveShader?
            var attributeValues: [String: [Float]] = [:]
            if try !graph.isEmpty(fields["_shader"]) {
                guard ["SKSpriteNode", "SKEmitterNode", "SKEffectNode", "SKScene"].contains(className) else {
                    throw SceneArchiveError.unsupported("\(className)._shader")
                }
                shader = try ArchiveShader(fields["_shader"]!, graph: graph)
                for name in shader?.zeroedUniforms ?? [] {
                    diagnostics.append("Object \(id): shader uniform \(name) is zero, as SpriteKit decodes vec4 uniforms.")
                }
                attributeValues = try ArchiveShader.attributeValues(fields["_attributeValues"], graph: graph)
            }
            if className != "SKLabelNode", try !graph.isEmpty(fields["_attributedText"]) {
                throw SceneArchiveError.unsupported("\(className)._attributedText")
            }
            // Only effect nodes draw through a filter.
            if className != "SKEffectNode", try !graph.isEmpty(fields["_filter"]) {
                throw SceneArchiveError.unsupported("\(className)._filter")
            }
            // Only sprites archive a warp grid.
            if className != "SKSpriteNode", try !graph.isEmpty(fields["_warpGeometry"]) {
                throw SceneArchiveError.unsupported("\(className)._warpGeometry")
            }
            if className != "SKSpriteNode", try !graph.isEmpty(fields["_normalTexture"]) {
                throw SceneArchiveError.unsupported("\(className)._normalTexture")
            }
            // Sprites can be lit and cast shadows.
            for key in ["_lightingBitMask", "_shadowCastBitMask", "_shadowedBitMask"] where className != "SKSpriteNode" {
                guard try graph.number(fields[key], default: 0) == 0 else {
                    throw SceneArchiveError.unsupported("\(className).\(key)")
                }
            }
            for key in ["_xRotation", "_yRotation"] {
                guard try graph.number(fields[key], default: 0) == 0 else {
                    throw SceneArchiveError.unsupported("\(className).\(key)")
                }
            }
            // Effect nodes and scenes flatten their children without a filter or shader, which
            // the checks above reject; rasterizing only caches that image.
            let effectsEnabled = try graph.boolean(fields["_shouldEnableEffects"], default: className == "SKEffectNode")
            if !["SKEffectNode", "SKScene"].contains(className) {
                for key in ["_shouldEnableEffects", "_shouldRasterize"] {
                    guard try !graph.boolean(fields[key], default: false) else {
                        throw SceneArchiveError.unsupported("\(className).\(key)")
                    }
                }
            }
            var record = Record(id: id, className: className)
            record.reachConstraints = reachConstraints
            if let value = fields["_userData"], try !graph.isNull(value) {
                let userData = try ArchiveUserData(value, graph: graph)
                record.userData = userData.values
                for entry in userData.skipped {
                    diagnostics.append("Object \(id): userData entry \(entry) is not imported.")
                }
            }
            record.constraints = constraints
            record.effectsEnabled = effectsEnabled
            record.shader = shader
            record.attributeValues = attributeValues
            record.actions = try actionDecoder.actions(fields)
            if let body = fields["_PKPhysicsBody"], try !graph.isNull(body) {
                let bodyID = try graph.reference(body, field: "_PKPhysicsBody")
                guard seenBodies.insert(bodyID).inserted else {
                    throw SceneArchiveError.invalid("Physics body shared by multiple nodes")
                }
                record.physicsBodyID = bodyID
                record.physicsBody = try ArchivePhysicsBody(body, graph: graph)
            }
            record.name = try graph.string(fields["_name"])
            record.position = try graph.vector(fields["_position"], default: .zero)
            record.scale = try Vector2(graph.number(fields["_xScale"], default: 1), graph.number(fields["_yScale"], default: 1))
            // SpriteKit scales a body by its node's ancestors, not by the node's own scale.
            record.ancestorScale = ancestorScale
            record.rotation = try graph.number(fields["_zRotation"], default: 0)
            record.zPosition = try graph.number(fields["_zPosition"], default: 0)
            record.alpha = try graph.number(fields["_opacity"], default: 1)
            record.hidden = try graph.boolean(fields["_hidden"], default: false)
            record.paused = try graph.boolean(fields["_paused"], default: false)
            record.speed = try graph.number(fields["_speed"], default: 1)
            record.children = try graph.array(fields["_children"]).map { try graph.reference($0, field: "_children") }
            switch className {
            case "SKEffectNode":
                record.blend = try graph.blend(fields["_blendMode"])
                if try !graph.isEmpty(fields["_filter"]) { record.filter = try graph.effectFilter(fields["_filter"]) }
            case "SKAudioNode":
                guard try graph.isNull(fields["_audioURL"]) else {
                    throw SceneArchiveError.unsupported("URL-based audio node")
                }
                guard let name = try graph.string(fields["_audioName"]), !name.isEmpty else {
                    throw SceneArchiveError.invalid("Missing audio node filename")
                }
                record.audioName = name
                record.autoplayLooped = try graph.boolean(fields["_autoplayLooped"], default: true)
            case let name where ArchiveField.classNames.contains(name):
                record.field = try ArchiveField(className: name, fields: fields, graph: graph)
            case "SKShapeNode":
                record.shape = try ArchiveShape(fields, graph: graph)
            case "SKVideoNode":
                guard try graph.isNull(fields["_videoFileURL"]) else {
                    throw SceneArchiveError.unsupported("URL-based video node")
                }
                guard let name = try graph.string(fields["_videoFileName"]), !name.isEmpty else {
                    throw SceneArchiveError.invalid("Missing video node filename")
                }
                record.videoName = name
                record.size = try graph.rect(fields["_bounds"], default: .zero).size
                guard record.size.x >= 0, record.size.y >= 0 else { throw SceneArchiveError.invalid("Invalid video node size") }
            case "SKReferenceNode":
                guard try graph.isNull(fields["_referenceURL"]) else {
                    throw SceneArchiveError.unsupported("URL-based reference node")
                }
                guard let name = try graph.string(fields["_referenceFileName"]), !name.isEmpty else {
                    throw SceneArchiveError.invalid("Missing reference node filename")
                }
                record.referenceName = name
            case "SKScene":
                record.size = try graph.rect(fields["Scene_bounds"], default: .zero).size
                guard record.size.x > 0, record.size.y > 0 else { throw SceneArchiveError.invalid("Invalid scene size") }
                record.anchor = try graph.vector(fields["_anchorPoint"], default: .zero)
                record.color = try graph.color(fields, prefix: "_backgroundColor")
                switch try graph.number(fields["_scaleMode"], default: 1) {
                case 0: record.scaleMode = .fill
                case 1: record.scaleMode = .aspectFill
                case 2: record.scaleMode = .aspectFit
                case 3: record.scaleMode = .resizeFill
                default: throw SceneArchiveError.unsupported("Scene scale mode")
                }
                if try !graph.isNull(fields["_camera"]) {
                    record.camera = try graph.reference(fields["_camera"], field: "_camera")
                }
                if let world = fields["_physicsWorld"], try !graph.isNull(world) {
                    record.physicsWorld = try ArchivePhysicsWorld(world, graph: graph)
                }
            case "SKLightNode":
                record.light = try ArchiveLight(fields, graph: graph)
            case "SKSpriteNode":
                if try !graph.isNull(fields["_warpGeometry"]) { record.warp = try graph.warpGrid(fields["_warpGeometry"]) }
                let levels = try graph.number(fields["_subdivisionLevels"], default: 2)
                guard levels >= 0, levels <= 64, levels.rounded() == levels else {
                    throw SceneArchiveError.invalid("Invalid subdivision levels")
                }
                record.subdivisionLevels = Int(levels)
                record.lightingBitMask = try graph.bitMask(fields["_lightingBitMask"], default: 0)
                record.shadowCastBitMask = try graph.bitMask(fields["_shadowCastBitMask"], default: 0)
                record.shadowedBitMask = try graph.bitMask(fields["_shadowedBitMask"], default: 0)
                if try !graph.isNull(fields["_normalTexture"]) {
                    let normal = try ArchiveTexture(fields["_normalTexture"]!, graph: graph)
                    record.normalTexture = normal.reference
                    record.normalTextureRect = normal.rect
                }
                record.size = try graph.rect(fields["_bounds"], default: .zero).size
                guard record.size.x >= 0, record.size.y >= 0 else { throw SceneArchiveError.invalid("Invalid sprite size") }
                record.anchor = try graph.vector(fields["_anchorPoint"], default: [0.5, 0.5])
                record.color = try graph.color(fields, prefix: "_baseColor")
                record.colorBlend = try graph.number(fields["_colorMix"], default: 0)
                record.blend = try graph.blend(fields["_blendMode"])
                let center = try graph.rect(fields["_centerRect"], default: .unit)
                try graph.validateUnitRect(center)
                // SpriteKit unit rectangles are Y-up; engine texture rectangles are Y-down.
                record.centerRect = Rect(x: center.minX, y: 1 - center.maxY, width: center.width, height: center.height)
            case "SKLabelNode":
                record.text = try graph.string(fields["_text"]) ?? ""
                record.fontName = try graph.string(fields["_fontName"]) ?? ""
                record.fontSize = try graph.number(fields["_fontSize"], default: 32)
                guard record.fontSize > 0 else { throw SceneArchiveError.invalid("Invalid label font size") }
                record.color = try graph.color(fields, prefix: "_fontColor")
                record.blend = try graph.blend(fields["_labelBlendMode"])
                let colorBlend = try graph.number(fields["_labelColorBlend"], default: 0)
                if try !graph.isEmpty(fields["_attributedText"]) {
                    let attributed = try ArchiveAttributedText(fields["_attributedText"]!, graph: graph)
                    record.attributedText = attributed
                    for name in attributed.ignoredAttributes {
                        diagnostics.append("Object \(id): attributed text \(name) is not drawn.")
                    }
                    for name in attributed.systemColors {
                        diagnostics.append("Object \(id): system color \(name) is drawn with its archived components.")
                    }
                    // As measured from SpriteKit, the runs keep their colors, whatever the font
                    // color, multiplied by the label's color as far as its blend factor.
                    let tint = try graph.color(fields, prefix: "_color")
                    let factor = min(max(colorBlend, 0), 1)
                    record.color = Color(red: 1 + (tint.red - 1) * factor, green: 1 + (tint.green - 1) * factor,
                                         blue: 1 + (tint.blue - 1) * factor, alpha: 1)
                } else if colorBlend != 0 {
                    throw SceneArchiveError.unsupported("Label color blending")
                }
                switch try graph.number(fields["_horizontalAlignmentMode"], default: 0) {
                case 0: record.horizontal = .center
                case 1: record.horizontal = .left
                case 2: record.horizontal = .right
                default: throw SceneArchiveError.invalid("Label horizontal alignment")
                }
                switch try graph.number(fields["_verticalAlignmentMode"], default: 0) {
                case 0: record.vertical = .baseline
                case 1: record.vertical = .center
                case 2: record.vertical = .top
                case 3: record.vertical = .bottom
                default: throw SceneArchiveError.invalid("Label vertical alignment")
                }
                let lines = try graph.number(fields["_numberOfLines"], default: 1)
                guard lines >= 0, lines <= 100_000, lines.rounded() == lines else {
                    throw SceneArchiveError.invalid("Label line count")
                }
                record.lineCount = Int(lines)
                record.layoutWidth = try graph.number(fields["_preferredMaxLayoutWidth"], default: 0)
            default: break
            }
            if className == "SKTileMapNode" {
                record.tileMap = try ArchiveTileMap(fields, graph: graph)
            }
            if className == "SKEmitterNode" {
                record.emitter = try ArchiveEmitter(fields, graph: graph)
                if let action = fields["_particleAction"], try !graph.isNull(action) {
                    diagnostics.append("Object \(id): particle action is not run, as SpriteKit doesn't run particle actions.")
                }
                if try !graph.isNull(fields["_target"]) {
                    record.target = try graph.reference(fields["_target"], field: "_target")
                }
            }
            let textureValue = className == "SKEmitterNode" ? fields["_particleTexture"] : (className == "SKSpriteNode" ? fields["_texture"] : nil)
            if let value = textureValue, try !graph.isNull(value) {
                let texture = try ArchiveTexture(value, graph: graph)
                record.texture = texture.reference
                record.textureRect = texture.rect
            }
            records.append(record)
            for child in record.children {
                try visit(child, depth: depth + 1, ancestorScale: ancestorScale * record.scale)
            }
        }
        try visit(graph.rootID, depth: 0)
        for record in records {
            if let target = record.target, !seen.contains(target) {
                throw SceneArchiveError.invalid("Emitter target must reference a node in the archive tree")
            }
            guard record.constraints.allSatisfy({ $0.nodeIDs.allSatisfy(seen.contains) }) else {
                throw SceneArchiveError.invalid("Constraints must reference nodes in the archive tree")
            }
            if let camera = record.camera, !records.contains(where: { $0.id == camera && $0.className == "SKCameraNode" }) {
                throw SceneArchiveError.invalid("Scene camera must reference a camera in the node tree")
            }
        }
        var archive = SpriteKitSceneArchive(rootID: graph.rootID, records: records, diagnostics: diagnostics)
        archive.atlasNames = try graph.atlasNames()
        return archive
    }

    /// Resolvers supply backend-owned textures, fonts, referenced archives, and sound callbacks.
    /// Sound callbacks run when their actions start; waiting uses archived action duration.
    /// Return the named image or atlas entry before the archive's texture-rect crop.
    @MainActor public func makeNode(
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
                    body.rotation = atan2f(tip.y - origin.y, tip.x - origin.x)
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
