//
//  SceneArchiveShader.swift
//  SpriteFormats
//

import SpriteCore
import SpriteGraph

extension ArchiveShader {

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        let id = try graph.reference(value, field: "_shader")
        let fields = try graph.dictionary(value)
        let source = try graph.string(fields["_source"]).flatMap { $0.isEmpty ? nil : $0 }
        let fileName = try graph.string(fields["_fileName"]).flatMap { $0.isEmpty ? nil : $0 }
        var uniforms: [NamedUniform] = []
        var attributes: [ShaderProgram.Declaration] = []
        var zeroedUniforms: [String] = []
        guard source != nil || fileName != nil else { throw SceneArchiveError.invalid("Shader without source") }
        for entry in try graph.array(fields["_uniforms"]) {
            let uniform = try graph.dictionary(entry)
            guard let name = try graph.string(uniform["_name"]), !name.isEmpty else {
                throw SceneArchiveError.invalid("Shader uniform without a name")
            }
            func floats(_ key: String, count: Int) throws -> [Float] {
                let values = try graph.array(uniform[key]).map { try graph.number($0, default: 0) }
                guard values.count == count else { throw SceneArchiveError.invalid("Shader uniform \(name) has \(values.count) values") }
                return values
            }
            let value: Uniform
            switch try graph.number(uniform["_type"], default: 0) {
            case 1: value = .value(.float(try graph.number(uniform["_floatValue"], default: 0)))
            case 2:
                let values = try floats("_floatVector2Value", count: 2)
                value = .value(.vector2(Vector2(values[0], values[1])))
            case 3:
                let values = try floats("_floatVector3Value", count: 3)
                value = .value(.vector3(SIMD3(values[0], values[1], values[2])))
            case 4:
                // SpriteKit decodes four-component vectors as zero, whatever was archived.
                _ = try floats("_floatVector4Value", count: 4)
                value = .value(.vector4(.zero))
                zeroedUniforms.append(name)
            case 5: value = .value(.matrix2(try floats("_floatMatrix2Value", count: 4)))
            case 6: value = .value(.matrix3(try floats("_floatMatrix3Value", count: 9)))
            case 7: value = .value(.matrix4(try floats("_floatMatrix4Value", count: 16)))
            case 8:
                guard let texture = uniform["_textureValue"], try !graph.isNull(texture) else {
                    throw SceneArchiveError.invalid("Shader uniform \(name) has no texture")
                }
                value = .texture(try ArchiveTexture(texture, graph: graph))
            default: throw SceneArchiveError.unsupported("Shader uniform type of \(name)")
            }
            uniforms.append(NamedUniform(name: name, value: value))
        }
        for entry in try graph.array(fields["_attributes"]) {
            let attribute = try graph.dictionary(entry)
            guard let name = try graph.string(attribute["_name"]), !name.isEmpty else {
                throw SceneArchiveError.invalid("Shader attribute without a name")
            }
            // Half-float attributes, 5 to 8, are read as floats.
            let types: [Float: ShaderValueType] = [1: .float, 2: .vector2, 3: .vector3, 4: .vector4,
                                                   5: .float, 6: .vector2, 7: .vector3, 8: .vector4]
            guard let type = types[try graph.number(attribute["_type"], default: 0)] else {
                throw SceneArchiveError.unsupported("Shader attribute type of \(name)")
            }
            attributes.append(ShaderProgram.Declaration(name: name, type: type))
        }
        self.init(id: id, source: source, fileName: fileName, uniforms: uniforms, attributes: attributes,
                  zeroedUniforms: zeroedUniforms)
    }

    /// A node's attribute values, which SpriteKit stores as four floats whatever their type.
    static func attributeValues(_ value: PropertyValue?, graph: KeyedArchive) throws -> [String: [Float]] {
        guard try !graph.isEmpty(value) else { return [:] }
        let fields = try graph.dictionary(value)
        guard let keys = fields["NS.keys"]?.array, let objects = fields["NS.objects"]?.array, keys.count == objects.count else {
            throw SceneArchiveError.invalid("Invalid attribute values")
        }
        var result: [String: [Float]] = [:]
        for (key, object) in zip(keys, objects) {
            guard let name = try graph.string(key) else { throw SceneArchiveError.invalid("Attribute value without a name") }
            let attribute = try graph.dictionary(object)
            result[name] = try (0 ..< 4).map { try graph.number(attribute["_floatValues\($0)"], default: 0) }
        }
        return result
    }
}
