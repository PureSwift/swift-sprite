//
//  ArchiveShader.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph

/// An archived `SKShader`: its source, or the name of the file holding it, and its uniforms
/// and attributes.
nonisolated package struct ArchiveShader: Equatable, Sendable {

    nonisolated package enum Uniform: Equatable, Sendable {
        case value(ShaderValue)
        case texture(ArchiveTexture)
    }

    nonisolated package struct NamedUniform: Equatable, Sendable {
        package var name: String
        package var value: Uniform

        package init(name: String, value: Uniform) {
            self.name = name
            self.value = value
        }
    }

    /// The archive object, so that nodes sharing a shader share one ``Shader``.
    package var id: Int
    package var source: String?
    package var fileName: String?
    package var uniforms: [NamedUniform]
    package var attributes: [ShaderProgram.Declaration]
    /// `vec4` uniforms, whose values SpriteKit doesn't decode.
    package var zeroedUniforms: [String]

    package init(id: Int, source: String?, fileName: String?, uniforms: [NamedUniform] = [],
                 attributes: [ShaderProgram.Declaration] = [], zeroedUniforms: [String] = []) {
        self.id = id
        self.source = source
        self.fileName = fileName
        self.uniforms = uniforms
        self.attributes = attributes
        self.zeroedUniforms = zeroedUniforms
    }

    /// Typed values for the shader's attributes from those stored on a node.
    package func attributeValues(_ stored: [String: [Float]]) -> [String: ShaderValue] {
        var result: [String: ShaderValue] = [:]
        for attribute in attributes {
            guard let values = stored[attribute.name] else { continue }
            switch attribute.type {
            case .float: result[attribute.name] = .float(values[0])
            case .vector2: result[attribute.name] = .vector2(Vector2(values[0], values[1]))
            case .vector3: result[attribute.name] = .vector3(SIMD3(values[0], values[1], values[2]))
            case .vector4: result[attribute.name] = .vector4(SIMD4(values[0], values[1], values[2], values[3]))
            default: break
            }
        }
        return result
    }
}

extension ArchiveShader {

    package func makeShader(source: String, texture: (ArchiveTexture) throws -> Texture) throws -> Shader {
        let values = try uniforms.map { uniform in
            switch uniform.value {
            case let .value(value): ShaderUniform(name: uniform.name, value: value)
            case let .texture(archived): ShaderUniform(name: uniform.name, value: .texture(try texture(archived)))
            }
        }
        return Shader(source: source, uniforms: values, attributes: attributes)
    }
}
