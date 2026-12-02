import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveTests {
    @MainActor @Test(arguments: ["sks", "xml"])
    func resolvesNativeReferences(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/references." + format)))
        let target = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/reference-target." + format)))
        #expect(archive.referenceNames == ["ReferenceTarget"])
        #expect(throws: SceneArchiveError.missingReference("ReferenceTarget")) { try archive.makeNode() }
        var references = 0, textures = 0
        let scene = try #require(archive.makeNode(textureResolver: { _ in
            textures += 1
            return Texture(id: TextureID(rawValue: 1), textureSize: [80, 40])
        }, referenceResolver: { name in
            references += 1
            #expect(name == "ReferenceTarget")
            return target
        }) as? Scene)
        #expect(references == 1 && textures == 1)
        #expect(scene.children.count == 2)
        let first = try #require(scene.children.first?.children.first)
        let second = try #require(scene.children.last?.children.first)
        #expect(!(first is Scene) && !(second is Scene) && first !== second)
        let a = try #require(first.children.first as? Sprite)
        let b = try #require(second.children.first as? Sprite)
        #expect(a !== b && a.name == "content" && b.name == "content")
        #expect(a.worldMatrix.transform(point: .zero) == [25, 17])
        #expect(b.worldMatrix.transform(point: .zero) == [85, 17])
        a.position.x = 99
        #expect(b.position == [5, 7])
        #expect(scene.makeFrame(viewportSize: [200, 100]).vertices.count == 8)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func importsExplicitCustomClasses(format: String) async throws {
        let url = Fixtures.url("SceneArchives/custom-classes." + format)
        let data = try Data(contentsOf: url)
        #expect(throws: SceneArchiveError.self) { try SpriteKitSceneArchive.decode(data) }
        #expect(throws: SceneArchiveError.self) {
            try SpriteKitSceneArchive.decode(data, customNodeClasses: ["FixtureGameScene": .scene])
        }
        let archive = try await SpriteKitSceneArchive.decode(at: url,
            customNodeClasses: ["FixtureGameScene": .scene, "FixtureGameSprite": .sprite])
        let scene = try #require(archive.makeNode() as? Scene)
        #expect(scene.name == "custom-scene" && scene.size == [320, 240])
        let sprite = try #require(scene.children.first as? Sprite)
        #expect(sprite.name == "custom-sprite" && sprite.size == [20, 30])
        #expect(sprite.position == [40, 50])
        #expect(archive.diagnostics.count == 2)
        #expect(archive.diagnostics.contains { $0.contains("FixtureGameScene imported as SKScene") })
        #expect(archive.diagnostics.contains { $0.contains("FixtureGameSprite imported as SKSpriteNode") })
    }

    @MainActor @Test func customMappingsRetainValidation() throws {
        let custom = try minimal(["_position": "{12, 34}"], className: "GameNode")
        let archive = try SpriteKitSceneArchive.decode(custom, customNodeClasses: ["GameNode": .node])
        #expect(try archive.makeNode().position == [12, 34])
        for mapping: [String: SpriteKitSceneArchive.NodeClass] in [["": .node], ["SKNode": .scene]] {
            #expect(throws: SceneArchiveError.self) {
                try SpriteKitSceneArchive.decode(custom, customNodeClasses: mapping)
            }
        }
        let constrained = try minimal(["_constraints": ["unsupported"]], className: "GameNode")
        #expect(throws: SceneArchiveError.self) {
            try SpriteKitSceneArchive.decode(constrained, customNodeClasses: ["GameNode": .node])
        }
        let nestedScene = try minimal(["_children": [["CF$UID": 3]]], extra: [
            ["$class": ["CF$UID": 4]], ["$classname": "GameScene"]
        ])
        #expect(throws: SceneArchiveError.invalid("A scene cannot be a child node")) {
            try SpriteKitSceneArchive.decode(nestedScene, customNodeClasses: ["GameScene": .scene])
        }
    }

    private func referenceArchive(_ name: String, scale: Float = 1) throws -> SpriteKitSceneArchive {
        let data = try PropertyListSerialization.data(fromPropertyList: [
            "$archiver": "NSKeyedArchiver", "$version": 100_000,
            "$top": ["root": ["CF$UID": 1]],
            "$objects": ["$null", ["$class": ["CF$UID": 2], "_referenceFileName": name, "_xScale": scale],
                ["$classname": "SKReferenceNode"]]
        ], format: .xml, options: 0)
        return try SpriteKitSceneArchive.decode(data)
    }

    @MainActor @Test func rejectsCyclicAndExcessivelyDeepReferences() throws {
        #expect(throws: SceneArchiveError.invalid("Missing reference node filename")) { try referenceArchive("") }
        let archive = try referenceArchive("self")
        #expect(throws: SceneArchiveError.invalid("Cyclic reference node: self")) {
            try archive.makeNode(referenceResolver: { _ in archive })
        }
        let start = try referenceArchive("0")
        #expect(throws: SceneArchiveError.invalid("Excessive reference expansion")) {
            try start.makeNode(referenceResolver: { name in try referenceArchive(String((Int(name) ?? 0) + 1)) })
        }
    }

    @MainActor @Test func resolvesNestedReferenceNames() throws {
        let start = try referenceArchive("nested.sks")
        let middle = try referenceArchive("leaf")
        let target = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/reference-target.sks")))
        var requested: [String] = []
        let root = try start.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 1), textureSize: [80, 40])
        }, referenceResolver: { name in
            requested.append(name)
            return name == "nested.sks" ? middle : target
        })
        #expect(requested == ["nested.sks", "leaf"])
        #expect(root.children.first?.children.first?.children.first is Sprite)
    }

    @MainActor @Test func scalesPhysicsUnderScaledReferences() throws {
        let target = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/physics.sks")))
        let plain = try referenceArchive("physics").makeNode(referenceResolver: { _ in target })
        let scaled = try referenceArchive("physics", scale: 2).makeNode(referenceResolver: { _ in target })
        let original = try #require(plain.childNode(withName: "//circle")?.physicsBody?.shape)
        // The reference node's scale, twice across, scales the bodies in the scene it references.
        #expect(scaled.childNode(withName: "//circle")?.physicsBody?.shape == original.scaled(by: [2, 1]))
        #expect(original != original.scaled(by: [2, 1]))
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func loadsNativeArchive(format: String) async throws {
        let archive = try await SpriteKitSceneArchive.decode(at: Fixtures.url("SceneArchives/scene." + format))
        let backend = MockBackend()
        let font = try BitmapFont.debug(backend: backend)
        var textureRequests = 0
        var fontNames: [String] = []
        let root = try archive.makeNode(textureResolver: { reference in
            textureRequests += 1
            #expect(reference.imageName == "../SpriteKit/sample.atlas/wide.png")
            #expect(reference.filtering == .linear)
            return Texture(id: TextureID(rawValue: 99), textureSize: [80, 40])
        }, fontResolver: { name in
            fontNames.append(name)
            return font
        })
        let scene = try #require(root as? Scene)
        #expect(scene.name == "Fixture")
        #expect(scene.size == [320, 240] && scene.anchorPoint == [0.25, 0.5])
        #expect(scene.scaleMode == .aspectFit)
        #expect(abs(scene.backgroundColor.red - 0.1) < 0.00001)
        #expect(scene.children.map(\.name) == ["parent", "camera", "label", "textured", "sharedTexture"])
        let parent = scene.children[0]
        #expect(parent.position == [12, -8])
        #expect(parent.scale == [2, 0.5] && parent.zRotation == 0.25 && parent.alpha == 0.75)
        let sprite = try #require(parent.children.first as? Sprite)
        #expect(sprite.position == [5, 7] && sprite.size == [40, 24])
        #expect(abs(sprite.anchorPoint.x - 0.2) < 0.00001)
        #expect(abs(sprite.centerRect.minY - 0.2) < 0.00001)
        #expect(sprite.blendMode == .add && sprite.zPosition == 3)
        #expect(scene.camera === scene.children[1])
        #expect(scene.camera?.position == [160, 120])
        let label = try #require(scene.children[2] as? Label)
        #expect(label.text == "Hello 🦊" && label.fontSize == 18)
        #expect(label.horizontalAlignmentMode == .left && label.verticalAlignmentMode == .top)
        #expect(label.numberOfLines == 2 && label.preferredMaxLayoutWidth == 100)
        #expect(fontNames == ["Menlo"])
        #expect(archive.labelFonts == ["Menlo": 18])
        #expect(textureRequests == 1)
        #expect(!scene.makeFrame(viewportSize: [320, 240]).vertices.isEmpty)
        #expect(abs(scene.physicsWorld.gravity.y + 1470) < 0.001)
        #expect(scene.physicsWorld.speed == 1)
    }

    @MainActor @Test func missingResourcesFailExplicitly() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/scene.sks")))
        #expect(throws: SceneArchiveError.missingFont("Menlo")) { try archive.makeNode() }
        let font = try BitmapFont.debug(backend: MockBackend())
        #expect(throws: SceneArchiveError.missingTexture("../SpriteKit/sample.atlas/wide.png")) {
            try archive.makeNode(fontResolver: { _ in font })
        }
    }

    private func minimal(_ fields: [String: Any], className: String = "SKNode", extra: [Any] = []) throws -> Data {
        let objects: [Any] = ["$null", fields.merging(["$class": ["CF$UID": 2]]) { old, _ in old },
            ["$classname": className, "$classes": [className, "NSObject"]]] + extra
        return try PropertyListSerialization.data(fromPropertyList: [
            "$archiver": "NSKeyedArchiver", "$version": 100_000,
            "$top": ["root": ["CF$UID": 1]], "$objects": objects
        ], format: .xml, options: 0)
    }

    @Test func rejectsUnknownClass() throws {
        let data = try minimal([:], className: "CustomScene")
        #expect(throws: SceneArchiveError.unsupported("Node class CustomScene at object 1")) {
            try SpriteKitSceneArchive.decode(data)
        }
    }

    @MainActor @Test func loadsUnmappedClassesAsTheirOriginalClass() throws {
        // The Scene Editor records the SpriteKit class an app-defined class stands in for.
        let data = try minimal(["_originalClass": ["CF$UID": 3], "_name": "custom"], className: "GameNode",
            extra: ["SKSpriteNode"])
        let archive = try SpriteKitSceneArchive.decode(data)
        #expect(try archive.makeNode() is Sprite)
        #expect(archive.diagnostics.contains { $0.contains("GameNode imported as SKSpriteNode") })
        // An explicit mapping still wins.
        let mapped = try SpriteKitSceneArchive.decode(data, customNodeClasses: ["GameNode": .node])
        #expect(try !(mapped.makeNode() is Sprite))
        let unknown = try minimal(["_originalClass": ["CF$UID": 3]], className: "GameNode", extra: ["AppNode"])
        #expect(throws: SceneArchiveError.unsupported("Node class GameNode at object 1")) {
            try SpriteKitSceneArchive.decode(unknown)
        }
    }

    @MainActor @Test func restoresReachConstraints() throws {
        func archive(lower: Double, upper: Double) throws -> SpriteKitSceneArchive {
            try SpriteKitSceneArchive.decode(minimal(["_reachConstraints": ["CF$UID": 3]], extra: [
                ["_lowerAngleLimit": lower, "_upperAngleLimit": upper, "$class": ["CF$UID": 4]],
                ["$classname": "SKReachConstraints", "$classes": ["SKReachConstraints", "NSObject"]],
            ]))
        }
        let limited = try archive(lower: -0.5, upper: 1)
        #expect(limited.diagnostics.isEmpty)
        #expect(try limited.makeNode().reachConstraints == ReachConstraints(lowerAngleLimit: -0.5, upperAngleLimit: 1))
        let defaults = try #require(try archive(lower: 0, upper: 2 * .pi).makeNode().reachConstraints)
        #expect(defaults.lowerAngleLimit == 0 && abs(defaults.upperAngleLimit - 2 * .pi) < 1e-6)
        #expect(try SpriteKitSceneArchive.decode(minimal([:])).makeNode().reachConstraints == nil)
    }

    @Test func rejectsMalformedFields() throws {
        let cases: [[String: Any]] = [
        ["_children": [["CF$UID": 1]]],
        ["_children": [["CF$UID": 99]]],
        ["_name": ["CF$UID": 99]],
        ["_name": ["CF$UID": 3]],
        ["_position": "{nan, 0}"],
        ["_xScale": Double.infinity],
        ["_opacity": "bad"],
        ["_hidden": "bad"]
        ]
        for fields in cases {
            let data = try minimal(fields, extra: [["CF$UID": 3]])
            #expect(throws: SceneArchiveError.self) { try SpriteKitSceneArchive.decode(data) }
        }
    }

    @Test func rejectsShaders() throws {
        for key in ["_shader"] {
            let data = try minimal([key: ["CF$UID": 3]], extra: [["unsupported": true]])
            #expect(throws: SceneArchiveError.unsupported("SKNode." + key)) {
                try SpriteKitSceneArchive.decode(data)
            }
        }
    }

    @MainActor @Test func mapsCommonPropertiesAndPlainNodeRoot() throws {
        let data = try minimal(["_name": "node", "_position": "{-2, 3}", "_hidden": true,
            "_paused": true, "_speed": 0.5, "_opacity": 0.25, "_zPosition": -1])
        let root = try SpriteKitSceneArchive.decode(data).makeNode()
        #expect(root.name == "node" && root.position == [-2, 3])
        #expect(root.isHidden && root.isPaused && root.speed == 0.5)
        #expect(root.alpha == 0.25 && root.zPosition == -1)
    }

    @Test func rejectsTruncatedAndNonArchivePlists() throws {
        let native = try Data(contentsOf: Fixtures.url("SceneArchives/scene.sks"))
        for bytes in [Data(), Data(native.prefix(32)), Data("not a plist".utf8)] {
            #expect(throws: SceneArchiveError.self) { try SpriteKitSceneArchive.decode(bytes) }
        }
        let plain = try PropertyListSerialization.data(fromPropertyList: ["hello": "world"], format: .binary, options: 0)
        #expect(throws: SceneArchiveError.self) { try SpriteKitSceneArchive.decode(plain) }
    }

    @MainActor @Test func textureRectConvertsFromBottomToTopOrigin() throws {
        let data = try minimal(["_texture": ["CF$UID": 3], "_bounds": "{{0, 0}, {20, 10}}"],
            className: "SKSpriteNode", extra: [
                ["$class": ["CF$UID": 4], "_imgName": "sheet.png",
                 "_textRect": "{{0.25, 0.125}, {0.5, 0.25}}"],
                ["$classname": "SKTexture"]
            ])
        let node = try SpriteKitSceneArchive.decode(data).makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 1), textureSize: [80, 80])
        })
        let sprite = try #require(node as? Sprite)
        #expect(sprite.texture?.region == Rect(x: 20, y: 50, width: 40, height: 20))
    }

    @Test func rejectsCameraOutsideHierarchy() throws {
        let data = try minimal(["Scene_bounds": "{{0, 0}, {100, 100}}", "_camera": ["CF$UID": 3]],
            className: "SKScene", extra: [["$class": ["CF$UID": 4]], ["$classname": "SKCameraNode"]])
        #expect(throws: SceneArchiveError.invalid("Scene camera must reference a camera in the node tree")) {
            try SpriteKitSceneArchive.decode(data)
        }
    }
}
