import Foundation
import SpriteCore

struct ArchiveTexture: Sendable {
    let reference: SpriteKitSceneArchive.TextureReference
    let rect: Rect

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        let texture = try graph.dictionary(value)
        guard try graph.className(texture) == "SKTexture" else {
            throw SceneArchiveError.unsupported("Texture class")
        }
        for key in ["_isCapture", "_isFlipped"] {
            guard try !graph.boolean(texture[key], default: false) else {
                throw SceneArchiveError.unsupported("Texture \(key)")
            }
        }
        let filtering = try graph.number(texture["_filteringMode"], default: 1)
        guard filtering == 0 || filtering == 1 else { throw SceneArchiveError.invalid("Texture filtering mode") }
        let atlasName = try graph.string(texture["_originalAtlasName"])
        let subtextureName = try graph.string(texture["_subTextureName"])
        let imageName = try graph.string(texture["_imgName"])
        var image: PixelBuffer?
        if try graph.boolean(texture["_isData"], default: false) {
            // A texture made from an image or pixels keeps them, as TIFF.
            guard case let .data(data) = try graph.resolve(texture["_imageData"]) else {
                throw SceneArchiveError.invalid("Texture image data")
            }
            let bytes = [UInt8](data)
            do {
                image = PNGDecoder.isPNG(bytes) ? try PNGDecoder.decode(bytes, convertsToSRGB: false) : try TIFFDecoder.decode(bytes)
            } catch {
                throw SceneArchiveError.invalid("Texture image data: \(error)")
            }
        }
        let unitRect = try graph.rect(texture["_textRect"], default: .unit)
        try graph.validateUnitRect(unitRect)
        if let atlasName, let subtextureName {
            // SpriteKit records where the entry sits in its own atlas page, trimmed and rotated;
            // the atlas entry the resolver supplies is already whole and upright.
            reference = SpriteKitSceneArchive.TextureReference(imageName: imageName ?? subtextureName,
                atlasName: atlasName, subtextureName: subtextureName, filtering: filtering == 0 ? .nearest : .linear)
            rect = .unit
            return
        }
        guard try !graph.boolean(texture["_isRotated"], default: false) else {
            throw SceneArchiveError.unsupported("Rotated texture outside an atlas")
        }
        guard try graph.vector(texture["_cropScale"], default: .one) == .one,
              try graph.vector(texture["_cropOffset"], default: .zero) == .zero else {
            throw SceneArchiveError.unsupported("Trimmed texture outside an atlas")
        }
        guard image != nil || !(imageName ?? "").isEmpty else {
            // SpriteKit keeps neither a name nor pixels for part of a texture made from an image.
            throw SceneArchiveError.unsupported("Texture without an image name or data")
        }
        reference = SpriteKitSceneArchive.TextureReference(imageName: image == nil ? imageName ?? "" : "",
            atlasName: atlasName, subtextureName: subtextureName, filtering: filtering == 0 ? .nearest : .linear, image: image)
        rect = Rect(x: unitRect.minX, y: 1 - unitRect.maxY, width: unitRect.width, height: unitRect.height)
    }
}

extension KeyedArchive {
    /// The atlas names of every texture in the archive.
    func atlasNames() throws -> [String] {
        var names = Set<String>()
        for object in objects {
            guard let fields = object.dictionary, fields["_textRect"] != nil, fields["$class"] != nil,
                  try className(fields) == "SKTexture",
                  let name = try? string(fields["_originalAtlasName"]), !name.isEmpty else { continue }
            names.insert(name)
        }
        return names.sorted()
    }
}
