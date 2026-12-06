//
//  SpriteShaderSource.swift
//  SpriteGLSL
//

import SpriteCore

/// GLSL for drawing sprites with a shader in SpriteKit's dialect: a vertex shader that feeds it
/// SpriteKit's inputs, and the fragment shader with the declarations SpriteKit adds for it.
///
/// Every shader here samples textures holding premultiplied color, stored bottom row first
/// (``shaderPixels(_:)``), and writes premultiplied color.
public enum SpriteShaderSource {

    /// The GLSL a shader is written for.
    public enum Dialect: Hashable, Sendable {
        /// GLSL 1.20, for desktop OpenGL 2.1.
        case desktop
        /// GLSL ES 1.00, for OpenGL ES 2.0 and WebGL 1. Fragment shaders get a default float
        /// precision, and the shadow and blur loops take fewer steps.
        case es
    }

    /// Vertex attribute locations.
    public static let positionLocation: UInt32 = 0
    public static let colorLocation: UInt32 = 1
    public static let textureCoordinateLocation: UInt32 = 2

    /// The vertex attributes' names, by location.
    public static let attributeNames = ["sprite_position", "sprite_color", "sprite_texture_coordinate"]

    /// Maps render target pixels to clip space: `position * xy + zw`.
    public static let transformUniform = "sprite_transform"

    /// The pixel row of `gl_FragCoord`, counting down from the top: `x + y * gl_FragCoord.y`.
    public static let fragmentRowUniform = "sprite_fragment_row"

    /// Makes `v_path_distance` from the first texture coordinate: `x * coordinate + y`.
    public static let pathDistanceUniform = "sprite_path_distance"

    /// The smoothing width of ``distanceField``'s edge, in distance units.
    public static let smoothingUniform = "sprite_smoothing"

    /// Shadow ray-march steps in the ES dialect; GLSL 1.20 takes up to 4096.
    public static let esShadowSteps = 512

    /// The farthest a blur reaches, in pixels each way, in the ES dialect; GLSL 1.20 reaches 256.
    public static let esBlurReach = 64

    /// The vertex shader every program here shares.
    public static func vertex(_ dialect: Dialect) -> String {
        let version = dialect == .es ? "#version 100" : "#version 120"
        return version + "\n" + """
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
    }

    /// Texture color multiplied by vertex color, as ``SpriteShader/standard`` draws.
    public static let standard = """
        void main() {
            gl_FragColor = SKDefaultShading();
        }
        """

    /// Vertex color covering where the texture's alpha, a signed distance field, crosses a
    /// half, as ``SpriteShader/distanceField(smoothing:)`` draws.
    public static let distanceField = """
        uniform float \(smoothingUniform);
        void main() {
            float distance = texture2D(u_texture, v_tex_coord).a;
            float coverage = smoothstep(0.5 - \(smoothingUniform), 0.5 + \(smoothingUniform), distance);
            gl_FragColor = v_color_mix * coverage;
        }
        """

    /// The fragment shader for `program`: SpriteKit's inputs, then the program's uniforms and
    /// attributes as uniforms, since each draw has one value of each, then its source.
    public static func fragment(for program: ShaderProgram, dialect: Dialect) -> String {
        fragment(source: program.source,
                 declarations: program.uniforms + program.attributes.filter { $0.type != .texture },
                 dialect: dialect)
    }

    public static func fragment(source: String, declarations: [ShaderProgram.Declaration],
                                dialect: Dialect) -> String {
        let body = source
        var lines: [String]
        switch dialect {
        case .desktop:
            lines = [
                "#version 120",
                // GLSL 1.20 has no precision qualifiers, which SpriteKit's dialect allows on values.
                "#define lowp",
                "#define mediump",
                "#define highp",
            ]
        case .es:
            lines = [
                "#version 100",
                "#ifdef GL_FRAGMENT_PRECISION_HIGH",
                "precision highp float;",
                "#else",
                "precision mediump float;",
                "#endif",
                "#define SPRITE_SHADOW_STEPS \(esShadowSteps)",
                "#define SPRITE_BLUR_REACH \(esBlurReach)",
            ]
        }
        let builtIns: [(String, String, String)] = [
            ("uniform", "sampler2D", "u_texture"),
            ("uniform", "float", "u_time"),
            ("uniform", "float", "u_path_length"),
            ("varying", "vec2", "v_tex_coord"),
            ("varying", "vec4", "v_color_mix"),
            ("varying", "float", "v_path_distance"),
        ]
        for (qualifier, type, name) in builtIns where !declares(body, name) {
            lines.append(qualifier + " " + type + " " + name + ";")
        }
        for declaration in declarations where !declares(body, declaration.name) {
            lines.append("uniform " + declaration.type.glslName + " " + declaration.name + ";")
        }
        if !defines(body, "SKDefaultShading") {
            lines.append("vec4 SKDefaultShading() { return texture2D(u_texture, v_tex_coord) * v_color_mix; }")
        }
        lines.append("#line 1")
        lines.append(body)
        var result = ""
        for (index, line) in lines.enumerated() {
            if index > 0 { result += "\n" }
            result += line
        }
        return result
    }

    /// Whether the source declares a global of this name itself, as some SpriteKit shaders do.
    public static func declares(_ source: String, _ name: String) -> Bool {
        for words in GLSLText.lines(source, separatedBy: GLSLText.isNotIdentifier) {
            guard let first = words.first, first == "uniform" || first == "varying" || first == "attribute" else {
                continue
            }
            if words.dropFirst().contains(name) { return true }
        }
        return false
    }

    /// Whether the source defines a function of this name returning `vec4`.
    static func defines(_ source: String, _ function: String) -> Bool {
        GLSLText.lines(source, separatedBy: GLSLText.isNotIdentifier).contains { words in
            words.count >= 2 && words[0] == "vec4" && words[1] == function
        }
    }

    /// Whether a line of the source is a `precision mediump float;`-style statement, which
    /// SpriteKit fails to compile, drawing the sprite with its default shading instead.
    public static func hasPrecisionStatement(_ source: String) -> Bool {
        GLSLText.lines(source, separatedBy: { $0 == 0x20 || $0 == 0x09 || $0 == 0x3B }).contains { words in
            words.count == 3 && words[0] == "precision"
                && (words[1] == "lowp" || words[1] == "mediump" || words[1] == "highp")
        }
    }

    /// Premultiplied pixels, bottom row first, as every shader here samples them.
    public static func shaderPixels(_ image: PixelBuffer) -> PixelBuffer {
        var result = image
        let rowBytes = image.width * 4
        for row in 0 ..< image.height {
            let source = (image.height - 1 - row) * image.pitch
            for column in 0 ..< image.width {
                let from = source + column * 4
                let to = row * rowBytes + column * 4
                let alpha = UInt16(image.pixels[from + 3])
                for channel in 0 ..< 3 {
                    result.pixels[to + channel] = UInt8((UInt16(image.pixels[from + channel]) * alpha + 127) / 255)
                }
                result.pixels[to + 3] = image.pixels[from + 3]
            }
        }
        return result
    }
}

/// Splits GLSL into lines of words, by its UTF-8 bytes: GLSL is ASCII, and this needs no
/// Unicode tables in Embedded Swift.
enum GLSLText {

    static func isNotIdentifier(_ byte: UInt8) -> Bool {
        !((0x30 ... 0x39).contains(byte) || (0x41 ... 0x5A).contains(byte) || (0x61 ... 0x7A).contains(byte) || byte == 0x5F)
    }

    static func lines(_ source: String, separatedBy isSeparator: (UInt8) -> Bool) -> [[String]] {
        var lines: [[String]] = []
        var words: [String] = []
        var word: [UInt8] = []
        func endWord() {
            if !word.isEmpty {
                words.append(String(decoding: word, as: UTF8.self))
                word.removeAll(keepingCapacity: true)
            }
        }
        for byte in source.utf8 {
            if byte == 0x0A || byte == 0x0D {
                endWord()
                if !words.isEmpty { lines.append(words) }
                words.removeAll(keepingCapacity: true)
            } else if isSeparator(byte) {
                endWord()
            } else {
                word.append(byte)
            }
        }
        endWord()
        if !words.isEmpty { lines.append(words) }
        return lines
    }
}
