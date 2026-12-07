import Foundation
import SpriteCore
import SpriteGraph
import SpritePhysics
@_exported import SpriteScene

/// Reads binary or XML SpriteKit keyed archives through Foundation.
/// Archived classes are never instantiated; supported nodes are built in SpriteGraph.
extension SpriteKitSceneArchive {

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
}
