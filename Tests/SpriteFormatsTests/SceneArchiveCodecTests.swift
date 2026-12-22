//
//  SceneArchiveCodecTests.swift
//  SpriteFormatsTests
//

import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats
@testable import SpriteScene

@Suite struct SceneArchiveCodecTests {

    /// Every scene, tile set and action archive among the fixtures, by path.
    static let fixtures: [String] = {
        let root = Fixtures.root
        let paths = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }
            .filter { ["sks", "xml"].contains($0.pathExtension) }
            .map { String($0.standardizedFileURL.path.dropFirst(root.standardizedFileURL.path.count + 1)) }
        return paths.sorted()
    }()

    enum Decoded {
        case scene(SpriteKitSceneArchive)
        case tileSets([SpriteKitTileSetArchive])
        case actions(SpriteKitActionArchive)
    }

    static func decode(_ path: String) -> Decoded? {
        guard let data = try? Data(contentsOf: Fixtures.url(path)) else { return nil }
        if let archive = try? SpriteKitSceneArchive.decode(data) { return .scene(archive) }
        if let sets = try? SpriteKitTileSetArchive.decode(data), !sets.isEmpty { return .tileSets(sets) }
        if let library = try? SpriteKitActionArchive.decode(data) { return .actions(library) }
        return nil
    }

    @Test(arguments: fixtures)
    func roundTrips(path: String) throws {
        switch Self.decode(path) {
        case let .scene(archive)?:
            let bytes = archive.encoded()
            let decoded = try SpriteKitSceneArchive(baked: bytes)
            #expect(decoded == archive)
            #expect(decoded.encoded() == bytes)
        case let .tileSets(sets)?:
            let bytes = SpriteKitTileSetArchive.encoded(sets)
            #expect(try SpriteKitTileSetArchive.decode(baked: bytes) == sets)
        case let .actions(library)?:
            let bytes = library.encoded()
            let decoded = try SpriteKitActionArchive(baked: bytes)
            #expect(decoded.actions == library.actions)
            #expect(decoded.encoded() == bytes)
        case nil:
            // Fixtures of malformed archives, or of custom classes that need registering.
            break
        }
    }

    @Test func coversEveryKind() {
        var scenes = 0, tileSets = 0, actions = 0
        for path in Self.fixtures {
            switch Self.decode(path) {
            case .scene?: scenes += 1
            case .tileSets?: tileSets += 1
            case .actions?: actions += 1
            case nil: break
            }
        }
        #expect(scenes >= 60 && tileSets >= 1 && actions >= 1)
    }

    @Test func rejectsEveryTruncation() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/scene.sks")))
        let bytes = archive.encoded()
        for count in 0 ..< bytes.count {
            #expect(throws: SceneArchiveError.self) { try SpriteKitSceneArchive(baked: Array(bytes[..<count])) }
        }
        #expect(throws: SceneArchiveError.self) { try SpriteKitSceneArchive(baked: bytes + [0]) }
    }

    @Test func rejectsTruncatedLibraries() throws {
        let library = try SpriteKitActionArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/action-library.sks")))
        let bytes = library.encoded()
        for count in 0 ..< bytes.count {
            #expect(throws: SceneArchiveError.self) { try SpriteKitActionArchive(baked: Array(bytes[..<count])) }
        }
    }

    @Test func rejectsOtherMagicAndVersions() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/scene.sks")))
        var bytes = archive.encoded()
        #expect(throws: SceneArchiveError.self) { try SpriteKitActionArchive(baked: bytes) }
        #expect(throws: SceneArchiveError.self) { try SpriteKitTileSetArchive.decode(baked: bytes) }
        bytes[4] = 1
        #expect(throws: SceneArchiveError.unsupported("Baked scene archive version 1")) {
            try SpriteKitSceneArchive(baked: bytes)
        }
        bytes[4] = 3
        #expect(throws: SceneArchiveError.unsupported("Baked scene archive version 3")) {
            try SpriteKitSceneArchive(baked: bytes)
        }
    }

    @Test func rejectsHugeCounts() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/scene.sks")))
        var bytes = archive.encoded()
        // The record count follows the header and the root ID.
        bytes.replaceSubrange(12 ..< 16, with: [0xff, 0xff, 0xff, 0x7f])
        #expect(throws: SceneArchiveError.invalid("Truncated baked scene archive")) {
            try SpriteKitSceneArchive(baked: bytes)
        }
    }

    @Test func rejectsDeepNesting() throws {
        var writer = BakedSceneWriter(magic: SpriteKitActionArchive.bakedMagic)
        writer.write(count: 1)
        writer.write("deep")
        for _ in 0 ..< 100 {
            writer.write(UInt8(5))
            writer.write(count: 1)
        }
        writer.write(UInt8(0))
        writer.write(BasicAction.hide)
        #expect(throws: SceneArchiveError.invalid("Baked scene archive nested too deeply")) {
            try SpriteKitActionArchive(baked: writer.bytes)
        }
    }

    @MainActor @Test(arguments: ["SceneArchives/references.sks", "SceneArchives/physics.sks",
                                 "SceneArchives/constraints.sks", "Shapes/shapes.sks", "Labels/attributed.sks",
                                 "SceneArchives/tiles.sks", "Shaders/shaders.sks", "Warp/warp.sks"])
    func buildsTheSameNodes(path: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url(path)))
        let baked = try SpriteKitSceneArchive(baked: archive.encoded())
        let target = try? SpriteKitSceneArchive.decode(
            Data(contentsOf: Fixtures.url("SceneArchives/reference-target.sks")))
        let font = try BitmapFont.debug(backend: MockBackend())
        func build(_ archive: SpriteKitSceneArchive) throws -> Node {
            try archive.makeNode(
                textureResolver: { _ in Texture(id: TextureID(rawValue: 1), textureSize: [64, 64]) },
                fontResolver: { _ in font },
                referenceResolver: { _ in target ?? .missingReference },
                soundResolver: { _ in { _ in } },
                shaderResolver: { _ in "void main() { gl_FragColor = vec4(1.0); }" })
        }
        #expect(Self.describe(try build(baked)) == Self.describe(try build(archive)))
    }

    @Test func mapsEveryTextureReference() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Textures/textures.sks")))
        #expect(!archive.textureReferences.isEmpty)
        let mapped = archive.mapTextureReferences { reference in
            SpriteKitSceneArchive.TextureReference(imageName: "baked-" + reference.imageName,
                                                   filtering: reference.filtering)
        }
        #expect(mapped.textureReferences.allSatisfy { $0.imageName.hasPrefix("baked-") && $0.image == nil })
        #expect(mapped.textureReferences.count <= archive.textureReferences.count)
    }

    @Test func inlinesShaderSources() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Shaders/shaders.sks")))
        let names = archive.shaderFileNames
        let inlined = archive.inliningShaderSources { name in "// " + name }
        #expect(inlined.shaderFileNames.isEmpty || names.isEmpty)
        let baked = try SpriteKitSceneArchive(baked: inlined.encoded())
        #expect(baked == inlined)
    }

    /// A node tree as text: each node's kind, name, transform and children.
    @MainActor static func describe(_ node: Node, depth: Int = 0) -> String {
        var line = String(repeating: "  ", count: depth) + String(describing: type(of: node))
        line += " \(node.name ?? "-") \(node.position) \(node.zRotation) \(node.xScale),\(node.yScale)"
        line += " \(node.alpha) \(node.isHidden) \(node.zPosition) actions:\(node.hasActions)"
        if let sprite = node as? Sprite { line += " \(sprite.size) \(sprite.color) \(sprite.anchorPoint)" }
        if let label = node as? Label { line += " \(label.text ?? "")" }
        if let body = node.physicsBody { line += " body:\(body.isDynamic),\(body.mass)" }
        return ([line] + node.children.map { describe($0, depth: depth + 1) }).joined(separator: "\n")
    }
}
