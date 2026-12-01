import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveShaderTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresSpriteShaders(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Shaders/shaders." + format)))
        #expect(archive.usesShaders && archive.shaderFileNames.isEmpty)
        // SpriteKit decodes vec4 uniforms as zero.
        #expect(archive.diagnostics.filter { $0.contains("shader uniform u_tint is zero") }.count == 2)
        var requested: [String: Texture] = [:]
        let scene = try #require(archive.makeNode(textureResolver: { reference in
            let texture = Texture(id: TextureID(rawValue: UInt32(requested.count + 1)), textureSize: [64, 64])
            requested[reference.imageName] = texture
            return texture
        }) as? Scene)
        #expect(Set(requested.keys) == ["stripes", "mask"])
        func sprite(_ name: String) throws -> Sprite { try #require(scene.childNode(withName: name) as? Sprite) }

        let bright = try sprite("bright"), dim = try sprite("dim")
        let tint = try #require(bright.shader)
        #expect(dim.shader === tint && tint.source.contains("u_strength"))
        #expect(tint.uniforms.map(\.name) == ["u_tint", "u_strength"])
        #expect(tint.uniform(named: "u_tint")?.value == .vector4(.zero))
        #expect(tint.uniform(named: "u_strength")?.value == .float(0.6))
        #expect(tint.attributes == [ShaderProgram.Declaration(name: "a_shift", type: .float)])
        #expect(bright.value(forAttribute: "a_shift") == .float(0.5) && dim.value(forAttribute: "a_shift") == .float(0.1))

        let masked = try #require(try sprite("masked").shader)
        #expect(masked.uniform(named: "u_mask")?.value == .texture(try #require(requested["mask"])))
        let turned = try #require(try sprite("turned").shader)
        #expect(turned.uniform(named: "u_turn")?.value == .matrix2([0.8, 0.6, -0.6, 0.8]))
        #expect(try sprite("inverted").shader === sprite("added").shader)
        #expect(try sprite("bands").shader?.source.hasPrefix("precision mediump float;") == true)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresEffectNodeSceneAndEmitterShaders(format: String) throws {
        func load(_ name: String) throws -> Node {
            let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Shaders/\(name).\(format)")))
            #expect(archive.usesShaders)
            return try archive.makeNode(textureResolver: { _ in Texture(id: TextureID(rawValue: 1), textureSize: [64, 64]) })
        }
        let effectScene = try #require(try load("effect-shader") as? Scene)
        let effect = try #require(effectScene.childNode(withName: "flipped") as? EffectNode)
        #expect(effect.shader?.source.contains("1.0 - v_tex_coord.y") == true && effect.alpha == 0.8)
        #expect(effectScene.shader == nil && !effectScene.shouldEnableEffects)

        let emitter = try #require(try load("emitter-shader").childNode(withName: "sparks") as? ParticleEmitter)
        #expect(emitter.shader?.source.contains("SKDefaultShading") == true)

        let shaded = try #require(try load("scene-shader") as? Scene)
        #expect(shaded.shouldEnableEffects && shaded.shader?.source.contains("length(v_tex_coord") == true)
        #expect(shading(shaded.makeFrame(viewportSize: [960, 640])))
    }

    func shading(_ frame: SpriteFrame) -> Bool {
        frame.batches.count == 1 && { if case .custom = frame.batches[0].shader { true } else { false } }()
    }

    /// The fixture with each shader's source replaced by a file name, as `SKShader(fileNamed:)`
    /// archives a shader without the file in its bundle.
    func archiveNamingShaderFiles() throws -> Data {
        let fixture = try Data(contentsOf: Fixtures.url("Shaders/shaders.sks"))
        var plist = try #require(try PropertyListSerialization.propertyList(from: fixture, format: nil) as? [String: Any])
        var objects = try #require(plist["$objects"] as? [Any])
        for index in objects.indices {
            // The source becomes the file name and the empty file name the source.
            if var shader = objects[index] as? [String: Any], let source = shader["_source"] {
                shader["_source"] = shader["_fileName"]
                shader["_fileName"] = source
                objects[index] = shader
            }
            if let text = objects[index] as? String, text.contains("gl_FragColor") {
                objects[index] = text.contains("u_strength") ? "tint.fsh" : "other.fsh"
            }
        }
        plist["$objects"] = objects
        return try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
    }

    @MainActor @Test func readsShaderFilesThroughTheResolver() throws {
        let archive = try SpriteKitSceneArchive.decode(archiveNamingShaderFiles())
        #expect(archive.shaderFileNames == ["other.fsh", "tint.fsh"])
        var lookups = 0
        let scene = try #require(archive.makeNode(textureResolver: { _ in Texture(id: TextureID(rawValue: 1), textureSize: [8, 8]) },
            shaderResolver: { name in
                lookups += 1
                return "void main() { gl_FragColor = SKDefaultShading() * \(lookups).0; }"
            }) as? Scene)
        // Each file is read once, however many shaders name it.
        #expect(lookups == 2)
        let bright = scene.childNode(withName: "bright") as? Sprite
        #expect(bright?.shader?.source.contains("SKDefaultShading") == true)
        #expect(throws: SceneArchiveError.missingShader("other.fsh")) {
            try archive.makeNode(textureResolver: { _ in Texture(id: TextureID(rawValue: 1), textureSize: [8, 8]) })
        }
    }
}
