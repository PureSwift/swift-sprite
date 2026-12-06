import Testing
import SpriteCore
@testable import SpriteGLSL

@Suite struct SpriteShaderSourceTests {

    @Test func declaresSpriteKitsInputsAndTheProgramsValues() {
        let program = ShaderProgram(source: "void main() { gl_FragColor = SKDefaultShading() * u_level * a_shift; }",
            uniforms: [.init(name: "u_level", type: .float), .init(name: "u_mask", type: .texture)],
            attributes: [.init(name: "a_shift", type: .vector2)])
        let fragment = SpriteShaderSource.fragment(for: program, dialect: .desktop)
        let lines = fragment.split(separator: "\n").map(String.init)
        #expect(lines.first == "#version 120")
        for declaration in ["uniform sampler2D u_texture;", "uniform float u_time;", "varying vec2 v_tex_coord;",
                            "varying vec4 v_color_mix;", "uniform float u_level;", "uniform sampler2D u_mask;",
                            "uniform vec2 a_shift;"] {
            #expect(lines.contains(declaration), "\(declaration)")
        }
        #expect(lines.contains { $0.hasPrefix("vec4 SKDefaultShading()") })
        // The source follows, numbered from its first line.
        #expect(Array(lines.suffix(2)) == ["#line 1", program.source])
    }

    @Test func leavesWhatTheSourceDeclaresItself() {
        let source = """
            uniform float u_level;
            varying vec2 v_tex_coord;
            vec4 SKDefaultShading() { return vec4(1.0); }
            void main() { gl_FragColor = SKDefaultShading() * u_level; }
            """
        let fragment = SpriteShaderSource.fragment(source: source, declarations: [.init(name: "u_level", type: .float)],
                                                   dialect: .desktop)
        #expect(fragment.components("uniform float u_level;") == 1)
        #expect(fragment.components("varying vec2 v_tex_coord;") == 1)
        #expect(fragment.components("vec4 SKDefaultShading()") == 1)
        #expect(!SpriteShaderSource.declares("float u_level_scaled = 1.0;", "u_level"))
    }

    @Test func findsPrecisionStatements() {
        #expect(SpriteShaderSource.hasPrecisionStatement("precision mediump float;\nvoid main() {}"))
        #expect(SpriteShaderSource.hasPrecisionStatement("  precision highp float ;"))
        #expect(!SpriteShaderSource.hasPrecisionStatement("void main() { mediump float precision_level = 1.0; }"))
    }

    @Test func shadersSampleFlippedPremultipliedCopies() {
        let image = PixelBuffer(width: 1, height: 2, pixels: [255, 0, 0, 128, 0, 255, 0, 255])
        let copy = SpriteShaderSource.shaderPixels(image)
        #expect(copy.pixels == [0, 255, 0, 255, 128, 0, 0, 128])
    }

    @Test func esShadersGetPrecisionAndSmallerLoops() {
        let fragment = SpriteShaderSource.fragment(source: FilterShading.source, declarations: [], dialect: .es)
        let lines = fragment.split(separator: "\n").map(String.init)
        #expect(lines.first == "#version 100")
        #expect(lines.contains("precision mediump float;"))
        #expect(lines.contains("#define SPRITE_BLUR_REACH \(SpriteShaderSource.esBlurReach)"))
        #expect(lines.contains("#define SPRITE_SHADOW_STEPS \(SpriteShaderSource.esShadowSteps)"))
        #expect(!lines.contains("#define lowp"))
        #expect(SpriteShaderSource.vertex(.es).hasPrefix("#version 100\n"))
        #expect(SpriteShaderSource.vertex(.desktop).hasPrefix("#version 120\n"))
    }

    @Test func builtInShadersKeepTheirDesktopLoops() {
        // GLSL 1.20 leaves the loops' caps to the shaders' own defaults.
        #expect(ShadowShading.source.contains("#define SPRITE_SHADOW_STEPS 4096"))
        #expect(FilterShading.source.contains("#define SPRITE_BLUR_REACH 256"))
        let fragment = SpriteShaderSource.fragment(source: ShadowShading.source, declarations: [], dialect: .desktop)
        #expect(!fragment.contains("#define SPRITE_SHADOW_STEPS 512"))
    }

    @Test func standardAndDistanceFieldShadersUseTheirUniforms() {
        #expect(SpriteShaderSource.standard.contains("SKDefaultShading()"))
        #expect(SpriteShaderSource.distanceField.contains("uniform float \(SpriteShaderSource.smoothingUniform);"))
        let fragment = SpriteShaderSource.fragment(source: SpriteShaderSource.distanceField, declarations: [], dialect: .es)
        #expect(fragment.contains("uniform sampler2D u_texture;"))
    }

    @Test func slotsCoverEachShadingsUniforms() {
        let lighting = Lighting(ambient: .white, lights: [], height: 0, normalTexture: nil,
            textureRect: .unit, rotation: 0)
        let shadow = ShadowCasting(lightPosition: [0, 0], color: .black, casterBounds: .unit)
        let cases: [([UniformSlot], Int)] = [
            (LitSpriteShading.slots, LitSpriteShading.uniforms(for: lighting).count),
            (ShadowShading.slots, ShadowShading.uniforms(for: shadow, size: [1, 1]).count),
            (FilterShading.slots, FilterShading.uniforms(for: .gaussianBlur(sigma: 2), alongY: false, textureSize: [4, 4]).count),
        ]
        for (slots, count) in cases {
            var end = 0
            for slot in slots {
                #expect(slot.offset == end)
                end += slot.count * 4
            }
            #expect(end == count)
        }
        for slot in LitSpriteShading.slots { #expect(LitSpriteShading.source.contains("uniform vec4 \(slot.name)")) }
        for slot in ShadowShading.slots { #expect(ShadowShading.source.contains("uniform vec4 \(slot.name)")) }
        for slot in FilterShading.slots { #expect(FilterShading.source.contains("uniform vec4 \(slot.name)")) }
    }

    @Test func shadowUniformsMatchTheShadersLayout() {
        let shadow = ShadowCasting(lightPosition: [10, 20], color: Color(red: 0.5, green: 0, blue: 0, alpha: 0.25),
            casterBounds: Rect(x: 1, y: 2, width: 3, height: 4))
        // Light and target size, color, caster bounds as minimum and maximum.
        #expect(ShadowShading.uniforms(for: shadow, size: [960, 640]) == [10, 20, 960, 640, 0.5, 0, 0, 0.25, 1, 2, 4, 6])
    }

    @Test func litSpriteUniformsMatchTheShadersLayout() {
        let normal = Texture(id: TextureID(rawValue: 2), textureSize: [64, 64], region: Rect(x: 32, y: 0, width: 32, height: 64))
        let lighting = Lighting(ambient: Color(red: 0.1, green: 0.2, blue: 0.3, alpha: 1),
            lights: [Lighting.Light(position: [10, 20], color: .red, falloffRadius: 50),
                     Lighting.Light(position: [30, 40], color: .white)],
            height: 163, normalTexture: normal, textureRect: Rect(x: 0, y: 0, width: 0.5, height: 1), rotation: .pi / 2)
        let values = LitSpriteShading.uniforms(for: lighting)
        // ambient and height, 8 lights of two vectors, normal mapping, parameters, distance scale.
        #expect(values.count == 4 + 64 + 4 + 4 + 4)
        #expect(Array(values[0 ..< 4]) == [0.1, 0.2, 0.3, 163])
        #expect(Array(values[4 ..< 12]) == [10, 20, 50, 0, 1, 0, 0, 0])
        #expect(Array(values[12 ..< 20]) == [30, 40, 0, 0, 1, 1, 1, 0])
        #expect(values[20 ..< 68].allSatisfy { $0 == 0 })
        // The sprite's half of its texture maps onto the normal map's right half.
        #expect(Array(values[68 ..< 72]) == [1, 1, 0.5, 0])
        #expect(abs(values[72]) < 1e-6 && values[73] == 1 && values[74] == 2 && values[75] == 1)
        #expect(Array(values[76 ..< 80]) == [1, 1, 0, 0])
    }
}

private extension String {
    func components(_ part: String) -> Int {
        var count = 0
        var rest = Substring(self)
        while let index = rest.firstRange(of: part) {
            count += 1
            rest = rest[index.upperBound...]
        }
        return count
    }
}
