//
//  SceneArchiveFilter.swift
//  SpriteFormats
//

import SpriteCore
import SpriteGraph

extension KeyedArchive {

    /// An effect node's archived Core Image filter: its class is the filter's name, and each
    /// input set on it is stored as `CI_` and the input's name.
    func effectFilter(_ value: PropertyValue?) throws -> EffectFilter {
        let fields = try dictionary(value)
        let name = try className(fields)
        func scalar(_ key: String, _ fallback: Float) throws -> Float {
            let value = try filterNumber(fields["CI_" + key]) ?? fallback
            guard value.isFinite else { throw SceneArchiveError.invalid("Invalid \(name) \(key)") }
            return value
        }
        func vector(_ key: String, _ fallback: SIMD4<Float>) throws -> SIMD4<Float> {
            guard let value = fields["CI_" + key], try !isNull(value) else { return fallback }
            let vector = try dictionary(value)
            guard try className(vector) == "CIVector" else { throw SceneArchiveError.unsupported("\(name) \(key) class") }
            let count = Int(try number(vector["CICount"], default: 0))
            guard (0 ... 4).contains(count) else { throw SceneArchiveError.invalid("Invalid \(name) \(key)") }
            var result = SIMD4<Float>.zero
            for index in 0 ..< count {
                guard let component = try filterNumber(vector["CI_\(index)"]), component.isFinite else {
                    throw SceneArchiveError.invalid("Invalid \(name) \(key)")
                }
                result[index] = component
            }
            return result
        }
        switch name {
        case "CIGaussianBlur":
            let radius = try scalar("inputRadius", 10)
            guard radius >= 0, radius <= 1000 else { throw SceneArchiveError.invalid("Invalid blur radius") }
            return .gaussianBlur(radius: radius)
        case "CIColorControls":
            return .colorControls(saturation: try scalar("inputSaturation", 1), brightness: try scalar("inputBrightness", 0),
                contrast: try scalar("inputContrast", 1))
        case "CIColorInvert":
            return .colorInvert
        case "CIExposureAdjust":
            return .exposureAdjust(ev: try scalar("inputEV", 0))
        case "CIGammaAdjust":
            return .gammaAdjust(power: try scalar("inputPower", 1))
        case "CIColorMatrix":
            return .colorMatrix(red: try vector("inputRVector", [1, 0, 0, 0]), green: try vector("inputGVector", [0, 1, 0, 0]),
                blue: try vector("inputBVector", [0, 0, 1, 0]), alpha: try vector("inputAVector", [0, 0, 0, 1]),
                bias: try vector("inputBiasVector", .zero))
        default:
            throw SceneArchiveError.unsupported("Filter \(name)")
        }
    }

    /// A filter input's number, which Core Image archives as a number or as text.
    private func filterNumber(_ value: PropertyValue?) throws -> Float? {
        switch try resolve(value) {
        case .null: return nil
        case let .number(number): return Float(number)
        case let .string(text):
            guard let number = Float(text) else { throw SceneArchiveError.invalid("Invalid filter number") }
            return number
        default: throw SceneArchiveError.invalid("Invalid filter number")
        }
    }
}
