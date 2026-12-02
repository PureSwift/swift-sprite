import SpriteCore

/// GLSL 1.20 for drawing with a shader in SpriteKit's dialect: a vertex shader that feeds it
/// SpriteKit's inputs, and the fragment shader with the declarations SpriteKit adds for it.
enum CustomShaderSource {

    /// Vertex attribute locations.
    static let positionLocation: UInt32 = 0
    static let colorLocation: UInt32 = 1
    static let textureCoordinateLocation: UInt32 = 2

    /// Maps render target pixels to clip space: `position * xy + zw`.
    static let transformUniform = "sprite_transform"

    /// The pixel row of `gl_FragCoord`, counting down from the top: `x + y * gl_FragCoord.y`.
    static let fragmentRowUniform = "sprite_fragment_row"

    /// Makes `v_path_distance` from the first texture coordinate: `x * coordinate + y`.
    static let pathDistanceUniform = "sprite_path_distance"

    static let vertex = """
        #version 120
        attribute vec2 sprite_position;
        attribute vec4 sprite_color;
        attribute vec2 sprite_texture_coordinate;
        uniform vec4 \(transformUniform);
        uniform vec2 \(pathDistanceUniform);
        varying vec2 v_tex_coord;
        varying vec4 v_color_mix;
        varying float v_path_distance;
        void main() {
            gl_Position = vec4(sprite_position * \(transformUniform).xy + \(transformUniform).zw, 0.0, 1.0);
            // Textures are stored bottom row first, so y runs up as in SpriteKit.
            v_tex_coord = vec2(sprite_texture_coordinate.x, 1.0 - sprite_texture_coordinate.y);
            v_color_mix = vec4(sprite_color.rgb * sprite_color.a, sprite_color.a);
            v_path_distance = sprite_texture_coordinate.x * \(pathDistanceUniform).x + \(pathDistanceUniform).y;
        }
        """

    /// The fragment shader for `program`: SpriteKit's inputs, then the program's uniforms and
    /// attributes as uniforms, since each draw has one value of each, then its source.
    static func fragment(for program: ShaderProgram) -> String {
        fragment(source: program.source,
                 declarations: program.uniforms + program.attributes.filter { $0.type != .texture })
    }

    static func fragment(source: String, declarations: [ShaderProgram.Declaration]) -> String {
        let body = source
        var lines = [
            "#version 120",
            // GLSL 1.20 has no precision qualifiers, which SpriteKit's dialect allows on values.
            "#define lowp",
            "#define mediump",
            "#define highp",
        ]
        let builtIns: [(String, String, String)] = [
            ("uniform", "sampler2D", "u_texture"),
            ("uniform", "float", "u_time"),
            ("uniform", "float", "u_path_length"),
            ("varying", "vec2", "v_tex_coord"),
            ("varying", "vec4", "v_color_mix"),
            ("varying", "float", "v_path_distance"),
        ]
        for (qualifier, type, name) in builtIns where !declares(body, name) {
            lines.append("\(qualifier) \(type) \(name);")
        }
        for declaration in declarations where !declares(body, declaration.name) {
            lines.append("uniform \(declaration.type.glslName) \(declaration.name);")
        }
        if !defines(body, "SKDefaultShading") {
            lines.append("vec4 SKDefaultShading() { return texture2D(u_texture, v_tex_coord) * v_color_mix; }")
        }
        lines.append("#line 1")
        lines.append(body)
        return lines.joined(separator: "\n")
    }

    /// Whether the source declares a global of this name itself, as some SpriteKit shaders do.
    static func declares(_ source: String, _ name: String) -> Bool {
        for line in source.split(whereSeparator: \.isNewline) {
            let words = line.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" })
            guard let first = words.first, ["uniform", "varying", "attribute"].contains(first) else { continue }
            if words.dropFirst().contains(Substring(name)) { return true }
        }
        return false
    }

    /// Whether the source defines a function of this name returning `vec4`.
    private static func defines(_ source: String, _ function: String) -> Bool {
        source.split(whereSeparator: \.isNewline).contains { line in
            let words = line.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "_" })
            return words.count >= 2 && words[0] == "vec4" && words[1] == Substring(function)
        }
    }

    /// Whether a line of the source is a `precision mediump float;`-style statement, which
    /// SpriteKit fails to compile, drawing the sprite with its default shading instead.
    static func hasPrecisionStatement(_ source: String) -> Bool {
        source.split(whereSeparator: \.isNewline).contains { line in
            let words = line.split(whereSeparator: { $0.isWhitespace || $0 == ";" })
            return words.count == 3 && words[0] == "precision" && ["lowp", "mediump", "highp"].contains(words[1])
        }
    }
}
