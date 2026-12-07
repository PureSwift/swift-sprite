//
//  CustomShading.swift
//  SpriteCore
//

/// The type of a custom shader's uniform or attribute, as GLSL declares it.
public enum ShaderValueType: Hashable, Sendable {
    case float
    case vector2
    case vector3
    case vector4
    case matrix2
    case matrix3
    case matrix4
    /// A `sampler2D`. Attributes can't be textures.
    case texture

    /// The GLSL type name.
    public var glslName: String {
        switch self {
        case .float: "float"
        case .vector2: "vec2"
        case .vector3: "vec3"
        case .vector4: "vec4"
        case .matrix2: "mat2"
        case .matrix3: "mat3"
        case .matrix4: "mat4"
        case .texture: "sampler2D"
        }
    }

    /// How many floats a value of the type holds; `0` for textures.
    public var componentCount: Int {
        switch self {
        case .float: 1
        case .vector2: 2
        case .vector3: 3
        case .vector4: 4
        case .matrix2: 4
        case .matrix3: 9
        case .matrix4: 16
        case .texture: 0
        }
    }
}

/// A value of a custom shader's uniform or attribute. Matrices list their columns in order.
public enum ShaderValue: Hashable, Sendable {
    case float(Float)
    case vector2(Vector2)
    case vector3(SIMD3<Float>)
    case vector4(SIMD4<Float>)
    case matrix2([Float])
    case matrix3([Float])
    case matrix4([Float])
    /// A texture, which the shader samples premultiplied, as it does `u_texture`.
    case texture(Texture)

    public var type: ShaderValueType {
        switch self {
        case .float: .float
        case .vector2: .vector2
        case .vector3: .vector3
        case .vector4: .vector4
        case .matrix2: .matrix2
        case .matrix3: .matrix3
        case .matrix4: .matrix4
        case .texture: .texture
        }
    }

    /// The value's floats, padded or cut to the type's size; empty for textures.
    public var components: [Float] {
        let values: [Float]
        switch self {
        case let .float(value): values = [value]
        case let .vector2(value): values = [value.x, value.y]
        case let .vector3(value): values = [value.x, value.y, value.z]
        case let .vector4(value): values = [value.x, value.y, value.z, value.w]
        case let .matrix2(value), let .matrix3(value), let .matrix4(value): values = value
        case .texture: return []
        }
        let count = type.componentCount
        return Array(values.prefix(count)) + Array(repeating: 0, count: max(0, count - values.count))
    }

    /// A value of the type whose floats are all zero, or ``Texture/none``.
    public static func zero(_ type: ShaderValueType) -> ShaderValue {
        switch type {
        case .float: .float(0)
        case .vector2: .vector2(.zero)
        case .vector3: .vector3(.zero)
        case .vector4: .vector4(.zero)
        case .matrix2: .matrix2(Array(repeating: 0, count: 4))
        case .matrix3: .matrix3(Array(repeating: 0, count: 9))
        case .matrix4: .matrix4(Array(repeating: 0, count: 16))
        case .texture: .texture(.none)
        }
    }
}

/// A fragment shader in SpriteKit's dialect of GLSL, with the uniforms and attributes it
/// declares implicitly.
///
/// The source writes `gl_FragColor`, premultiplied, and can read SpriteKit's inputs:
/// `u_texture`, the sprite's texture with premultiplied color; `v_tex_coord`, its texture
/// coordinate with y running up; `v_color_mix`, the sprite's tint mixed by its color blend
/// factor, times its alpha, premultiplied; `u_time`, the scene's time in seconds; and
/// `SKDefaultShading()`, the sprite's color as SpriteKit would draw it. Each uniform and
/// attribute is a value of the same name, which the source uses without declaring.
///
/// Programs compare by identity, so a backend can compile each one once.
@export(interface)
public final class ShaderProgram: Hashable, Sendable {

    public struct Declaration: Hashable, Sendable {
        public var name: String
        public var type: ShaderValueType

        public init(name: String, type: ShaderValueType) {
            self.name = name
            self.type = type
        }
    }

    public let source: String

    public let uniforms: [Declaration]

    /// Values set for each node; attributes can't be textures.
    public let attributes: [Declaration]

    public init(source: String, uniforms: [Declaration] = [], attributes: [Declaration] = []) {
        self.source = source
        self.uniforms = uniforms
        self.attributes = attributes
    }

    public static func == (lhs: ShaderProgram, rhs: ShaderProgram) -> Bool {
        lhs === rhs
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

/// A custom shader drawing a quad, with the values of its inputs, as
/// ``SpriteShader/custom(_:)`` draws it.
public struct CustomShading: Hashable, Sendable {

    public var program: ShaderProgram

    /// Values of ``ShaderProgram/uniforms``, in order.
    public var uniforms: [ShaderValue]

    /// Values of ``ShaderProgram/attributes``, in order.
    public var attributes: [ShaderValue]

    /// The scene's time in seconds, which the shader reads as `u_time`.
    public var time: Float

    /// The length of the stroked path, which the shader reads as `u_path_length`; zero for
    /// anything but a stroke.
    public var pathLength: Float = 0

    /// How far along the path each corner is, as `v_path_distance`: its first texture coordinate
    /// times the scale, plus the offset. A stroke's texture coordinates run along it, so its scale
    /// is the distance one texture coordinate spans; a fill's is zero, with an offset of one.
    public var pathDistance: (scale: Float, offset: Float) {
        get { (pathDistanceScale, pathDistanceOffset) }
        set { (pathDistanceScale, pathDistanceOffset) = newValue }
    }

    private var pathDistanceScale: Float = 0
    private var pathDistanceOffset: Float = 0

    /// Values missing at the end of `uniforms` or `attributes` are zero.
    public init(program: ShaderProgram, uniforms: [ShaderValue] = [], attributes: [ShaderValue] = [], time: Float = 0) {
        self.program = program
        self.uniforms = program.uniforms.indices.map { index in
            index < uniforms.count ? uniforms[index] : .zero(program.uniforms[index].type)
        }
        self.attributes = program.attributes.indices.map { index in
            index < attributes.count ? attributes[index] : .zero(program.attributes[index].type)
        }
        self.time = time
    }
}
