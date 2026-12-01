import Testing
import SpriteCore
@testable import SpriteSDL

@Suite struct CustomShaderSourceTests {

    @Test func declaresSpriteKitsInputsAndTheProgramsValues() {
        let program = ShaderProgram(source: "void main() { gl_FragColor = SKDefaultShading() * u_level * a_shift; }",
            uniforms: [.init(name: "u_level", type: .float), .init(name: "u_mask", type: .texture)],
            attributes: [.init(name: "a_shift", type: .vector2)])
        let fragment = CustomShaderSource.fragment(for: program)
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
        let fragment = CustomShaderSource.fragment(source: source, declarations: [.init(name: "u_level", type: .float)])
        #expect(fragment.components("uniform float u_level;") == 1)
        #expect(fragment.components("varying vec2 v_tex_coord;") == 1)
        #expect(fragment.components("vec4 SKDefaultShading()") == 1)
        #expect(!CustomShaderSource.declares("float u_level_scaled = 1.0;", "u_level"))
    }

    @Test func findsPrecisionStatements() {
        #expect(CustomShaderSource.hasPrecisionStatement("precision mediump float;\nvoid main() {}"))
        #expect(CustomShaderSource.hasPrecisionStatement("  precision highp float ;"))
        #expect(!CustomShaderSource.hasPrecisionStatement("void main() { mediump float precision_level = 1.0; }"))
    }

    @Test func shadersSampleFlippedPremultipliedCopies() {
        let image = PixelBuffer(width: 1, height: 2, pixels: [255, 0, 0, 128, 0, 255, 0, 255])
        let copy = OpenGLShading.shaderPixels(image)
        #expect(copy.pixels == [0, 255, 0, 255, 128, 0, 0, 128])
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
