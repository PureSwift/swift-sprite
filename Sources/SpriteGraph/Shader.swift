//
//  Shader.swift
//  SpriteGraph
//

import SpriteCore

/// A custom fragment shader for sprites, like SpriteKit's `SKShader`, written in SpriteKit's
/// dialect of GLSL. ``ShaderProgram`` lists what the source can read.
///
/// Sprites drawn with the same shader, uniform values and attribute values batch together.
/// Backends that can't run custom shaders draw the sprites without them.
@export(interface)
public final class Shader {

    public var source: String {
        didSet { if source != oldValue { compiled = nil } }
    }

    /// Values shared by every sprite drawn with the shader. Change a value through
    /// ``uniform(named:)``.
    public var uniforms: [ShaderUniform]

    /// Inputs each sprite gives its own value with ``Sprite/setValue(_:forAttribute:)``.
    public var attributes: [ShaderProgram.Declaration]

    private var compiled: ShaderProgram?

    public init(source: String, uniforms: [ShaderUniform] = [], attributes: [ShaderProgram.Declaration] = []) {
        self.source = source
        self.uniforms = uniforms
        self.attributes = attributes
    }

    public func uniform(named name: String) -> ShaderUniform? {
        uniforms.first { $0.name == name }
    }

    /// The program for the current source and declarations, made again when they change.
    public var program: ShaderProgram {
        let declarations = uniforms.map { ShaderProgram.Declaration(name: $0.name, type: $0.value.type) }
        if let compiled, compiled.uniforms == declarations, compiled.attributes == attributes {
            return compiled
        }
        let program = ShaderProgram(source: source, uniforms: declarations, attributes: attributes)
        compiled = program
        return program
    }

    /// The shading for a node with the given attribute values; missing values are zero, and
    /// values of the wrong type are zero too.
    func shading(attributeValues: [String: ShaderValue], time: Double) -> CustomShading {
        let program = program
        let attributes = program.attributes.map { declaration in
            attributeValues[declaration.name].flatMap { $0.type == declaration.type ? $0 : nil } ?? .zero(declaration.type)
        }
        return CustomShading(program: program, uniforms: uniforms.map { $0.value }, attributes: attributes,
            time: Float(time))
    }
}

/// A named value a ``Shader`` reads, like SpriteKit's `SKUniform`.
@export(interface)
public final class ShaderUniform {

    public let name: String

    /// Changing the value's type makes the shader compile again.
    public var value: ShaderValue

    public init(name: String, value: ShaderValue) {
        self.name = name
        self.value = value
    }
}
