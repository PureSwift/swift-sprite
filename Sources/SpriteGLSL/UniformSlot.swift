//
//  UniformSlot.swift
//  SpriteGLSL
//

/// Where a `vec4` uniform, or array of them, lies in the floats a shading's `uniforms` returns.
public struct UniformSlot: Hashable, Sendable {

    /// The uniform's name in the shader.
    public let name: String

    /// The index of its first float.
    public let offset: Int

    /// How many `vec4`s it holds: more than one for an array.
    public let count: Int

    public init(name: String, offset: Int, count: Int = 1) {
        self.name = name
        self.offset = offset
        self.count = count
    }
}
