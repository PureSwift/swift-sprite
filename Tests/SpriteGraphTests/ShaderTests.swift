//
//  ShaderTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct ShaderTests {

    func shading(_ frame: SpriteFrame) -> [CustomShading] {
        frame.batches.compactMap { if case let .custom(shading) = $0.shader { shading } else { nil } }
    }

    @Test func spritesDrawWithTheirShaderInputs() throws {
        let scene = Scene(size: [200, 100])
        let shader = Shader(source: "void main() { gl_FragColor = u_tint * a_level; }",
            uniforms: [ShaderUniform(name: "u_tint", value: .vector4([1, 0, 0, 1]))],
            attributes: [ShaderProgram.Declaration(name: "a_level", type: .float)])
        let texture = Texture(id: TextureID(rawValue: 1), textureSize: [8, 8])
        let first = Sprite(texture: texture)
        first.shader = shader
        first.setValue(.float(0.5), forAttribute: "a_level")
        let second = Sprite(texture: texture)
        second.shader = shader
        // A value of the wrong type reads as zero.
        second.setValue(.vector2([1, 1]), forAttribute: "a_level")
        scene.addChild(first)
        scene.addChild(second)
        scene.advance(by: .milliseconds(250))
        scene.advance(by: .milliseconds(250))

        let drawn = shading(scene.makeFrame(viewportSize: [200, 100]))
        #expect(drawn.count == 2)
        #expect(drawn[0].program === drawn[1].program && drawn[0].program.source == shader.source)
        #expect(drawn[0].program.uniforms == [ShaderProgram.Declaration(name: "u_tint", type: .vector4)])
        #expect(drawn[0].uniforms == [.vector4([1, 0, 0, 1])] && drawn[0].time == 0.5)
        #expect(drawn[0].attributes == [.float(0.5)] && drawn[1].attributes == [.float(0)])
        #expect(value(scene.elapsedTime, isNear: 0.5))

        // Sprites with the same values share a batch.
        second.setValue(.float(0.5), forAttribute: "a_level")
        #expect(shading(scene.makeFrame(viewportSize: [200, 100])).count == 1)
    }

    func value(_ value: Double, isNear expected: Double) -> Bool { abs(value - expected) < 1e-9 }

    @Test func programsAreRemadeOnlyWhenTheirDeclarationsChange() {
        let shader = Shader(source: "void main() { gl_FragColor = vec4(u_level); }",
            uniforms: [ShaderUniform(name: "u_level", value: .float(1))])
        let program = shader.program
        shader.uniform(named: "u_level")?.value = .float(0.25)
        #expect(shader.program === program)
        shader.uniform(named: "u_level")?.value = .vector2([1, 1])
        let retyped = shader.program
        #expect(retyped !== program && retyped.uniforms[0].type == .vector2)
        shader.source = "void main() { gl_FragColor = vec4(u_level, 0.0, 1.0); }"
        #expect(shader.program !== retyped)
        #expect(shader.uniform(named: "missing") == nil)
    }

    @Test func shadersReplaceLightingAndCoverEveryPart() throws {
        let scene = Scene(size: [200, 100])
        scene.addChild(LightNode())
        let texture = Texture(id: TextureID(rawValue: 1), textureSize: [30, 30])
        let shader = Shader(source: "void main() { gl_FragColor = SKDefaultShading(); }")
        let lit = Sprite(texture: texture)
        lit.lightingBitMask = 1
        lit.shader = shader
        let sliced = Sprite(texture: texture, size: [90, 90])
        sliced.centerRect = Rect(x: 1.0 / 3, y: 1.0 / 3, width: 1.0 / 3, height: 1.0 / 3)
        sliced.shader = shader
        let plain = Sprite(color: .red, size: [10, 10])
        plain.shader = shader
        for sprite in [lit, sliced, plain] { scene.addChild(sprite) }
        let frame = scene.makeFrame(viewportSize: [200, 100])
        #expect(frame.batches.allSatisfy { if case .custom = $0.shader { true } else { false } })
        // One quad for the lit sprite, nine slices and the untextured sprite.
        #expect(frame.indices.count == 11 * 6)
    }

    @Test func valuesHaveTheirTypesSize() {
        #expect(ShaderValue.matrix3([1, 2]).components == [1, 2, 0, 0, 0, 0, 0, 0, 0])
        #expect(ShaderValue.vector3([1, 2, 3]).components == [1, 2, 3])
        #expect(ShaderValue.texture(.none).components.isEmpty)
        #expect(ShaderValue.zero(.matrix4) == .matrix4(Array(repeating: 0, count: 16)))
        let program = ShaderProgram(source: "", uniforms: [.init(name: "u_a", type: .float), .init(name: "u_b", type: .texture)])
        #expect(CustomShading(program: program, uniforms: [.float(2)]).uniforms == [.float(2), .texture(.none)])
        #expect(ShaderValueType.matrix2.glslName == "mat2" && ShaderValueType.texture.glslName == "sampler2D")
    }

    @Test func effectNodesAndEmittersDrawWithShaders() throws {
        let scene = Scene(size: [200, 100])
        let shader = Shader(source: "void main() { gl_FragColor = SKDefaultShading() * a_level; }",
            attributes: [ShaderProgram.Declaration(name: "a_level", type: .float)])
        let effect = EffectNode()
        effect.alpha = 0.5
        effect.shader = shader
        effect.setValue(.float(0.25), forAttribute: "a_level")
        effect.addChild(Sprite(color: .red, size: [20, 20]))
        scene.addChild(effect)
        let emitter = ParticleEmitter()
        emitter.particleBirthRate = 600
        emitter.numParticlesToEmit = 2
        emitter.particleLifetime = 10
        emitter.shader = shader
        emitter.setValue(.float(0.75), forAttribute: "a_level")
        scene.addChild(emitter)
        scene.advance(by: .milliseconds(100))

        let frame = scene.makeFrame(viewportSize: [200, 100])
        // The effect node's image, with its alpha premultiplied, then both particles in one batch.
        let image = try #require(frame.batches.first { $0.texture.layerIndex == 0 })
        #expect(shading(SpriteFrame(batches: [image])).first?.attributes == [.float(0.25)])
        let first = frame.vertices[Int(frame.indices[image.indexRange.lowerBound])]
        #expect(first.color == Color(red: 0.5, green: 0.5, blue: 0.5, alpha: 0.5))
        let particles = frame.batches.filter { $0.texture.layerIndex == nil }
        #expect(particles.count == 1 && particles[0].indexRange.count == 12)
        #expect(shading(SpriteFrame(batches: particles)).first?.attributes == [.float(0.75)])
    }

    @Test func shadedScenesDrawAsOneImage() throws {
        let scene = Scene(size: [200, 100])
        scene.backgroundColor = Color(red: 0.2, green: 0.3, blue: 0.4, alpha: 0.5)
        scene.addChild(Sprite(color: .red, size: [20, 20]))
        scene.shader = Shader(source: "void main() { gl_FragColor = texture2D(u_texture, v_tex_coord); }")
        // Without effects enabled, as SpriteKit scenes start, the shader isn't used.
        #expect(shading(scene.makeFrame(viewportSize: [200, 100])).isEmpty)

        scene.shouldEnableEffects = true
        let frame = scene.makeFrame(viewportSize: [200, 100])
        #expect(frame.layers.count == 1 && frame.batches.count == 1 && frame.batches[0].texture == .layer(0))
        #expect(shading(frame).count == 1)
        #expect(frame.vertices.map(\.position) == [[0, 0], [200, 0], [200, 100], [0, 100]])
        #expect(frame.vertices.map(\.texCoord) == [[0, 0], [1, 0], [1, 1], [0, 1]])
        // The image starts with the opaque background, under the sprite.
        let image = frame.layers[0].frame
        #expect(image.indices.count == 12)
        #expect(image.vertices.first?.color == Color(red: 0.2, green: 0.3, blue: 0.4, alpha: 1))
    }
}

private extension SpriteFrame {
    init(batches: [DrawBatch]) {
        self.init()
        self.batches = batches
    }
}
