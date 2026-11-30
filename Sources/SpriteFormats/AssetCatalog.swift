//
//  AssetCatalog.swift
//  SpriteFormats
//

import Foundation
import SpriteCore

public enum AssetCatalogError: Error, Equatable, Sendable {
    case invalid(String)
    case duplicateImage(String)
}

/// Image sets in an Xcode asset catalog (`.xcassets`) folder, indexed by the names
/// SpriteKit resolves with `imageNamed:`.
///
/// Folders and `.spriteatlas` groups are searched recursively; a folder whose
/// `Contents.json` sets `provides-namespace` prefixes its images with `Folder/`.
/// Other asset types (app icons, colors, data sets) are ignored.
public struct AssetCatalog: Sendable {

    /// The file chosen for an image set.
    public struct Image: Sendable, Equatable {
        public let url: URL
        /// Scale factor of the chosen file (`1` for `1x`); textures are not resampled.
        public let scale: Int
    }

    /// Images by name, including any namespace prefix.
    public let images: [String: Image]

    /// Indexes the image sets inside an `.xcassets` folder.
    ///
    /// Each set uses its lowest-scale universal file, falling back to any idiom.
    /// Sets without a file are skipped.
    public init(contentsOf url: URL) throws {
        var images: [String: Image] = [:]
        try Self.index(url, namespace: "", into: &images)
        self.images = images
    }

    /// The image set for a name as SpriteKit archives store it; a `.png` extension
    /// and `@2x` suffix are ignored.
    public func image(named name: String) -> Image? {
        images[name] ?? images[SpriteKitAtlas.textureName(name)]
    }

    /// Decodes the named image, or returns nil when the catalog has no such set.
    public func pixels(named name: String) throws -> PixelBuffer? {
        guard let image = image(named: name) else { return nil }
        return try PixelBuffer(png: Array(Data(contentsOf: image.url)))
    }

    private static func index(_ folder: URL, namespace: String, into images: inout [String: Image]) throws {
        let children = try FileManager.default.contentsOfDirectory(at: folder,
            includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)
        for child in children.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard try child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else { continue }
            let name = child.deletingPathExtension().lastPathComponent
            switch child.pathExtension {
            case "imageset":
                guard let image = try chooseImage(in: child) else { continue }
                let key = namespace + name
                guard images[key] == nil else { throw AssetCatalogError.duplicateImage(key) }
                images[key] = image
            case "", "spriteatlas":
                let prefix = try providesNamespace(child) ? namespace + name + "/" : namespace
                try index(child, namespace: prefix, into: &images)
            default:
                continue
            }
        }
    }

    private static func contents(_ folder: URL) throws -> [String: Any]? {
        let url = folder.appending(path: "Contents.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any] else {
            throw AssetCatalogError.invalid("Contents.json in " + folder.lastPathComponent)
        }
        return object
    }

    private static func providesNamespace(_ folder: URL) throws -> Bool {
        let properties = try contents(folder)?["properties"] as? [String: Any]
        return properties?["provides-namespace"] as? Bool ?? false
    }

    private static func chooseImage(in imageSet: URL) throws -> Image? {
        guard let entries = try contents(imageSet)?["images"] as? [[String: Any]] else {
            throw AssetCatalogError.invalid("Missing images in " + imageSet.lastPathComponent)
        }
        let candidates = try entries.compactMap { entry -> (universal: Bool, image: Image)? in
            guard let filename = entry["filename"] as? String else { return nil }
            let scaleText = entry["scale"] as? String ?? "1x"
            guard scaleText.hasSuffix("x"), let scale = Int(scaleText.dropLast()), scale > 0 else {
                throw AssetCatalogError.invalid("Scale \(scaleText) in " + imageSet.lastPathComponent)
            }
            let idiom = entry["idiom"] as? String ?? "universal"
            return (idiom == "universal", Image(url: imageSet.appending(path: filename), scale: scale))
        }
        return candidates.min { lhs, rhs in
            lhs.universal != rhs.universal ? lhs.universal : lhs.image.scale < rhs.image.scale
        }?.image
    }
}
