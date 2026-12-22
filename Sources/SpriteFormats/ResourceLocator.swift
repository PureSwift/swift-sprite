//
//  ResourceLocator.swift
//  SpriteFormats
//

import Foundation

/// Finds a program's resources by name in its resource folders, the way SpriteKit looks up the
/// names given to `SKTexture(imageNamed:)`, `SKTextureAtlas(named:)` and scene files.
///
/// - A name may carry its extension or leave it out; without one, each of ``imageExtensions`` is
///   tried in turn for images.
/// - A name may be a path below a resource folder (`"Levels/grass"`); folders are not searched
///   for a bare name.
/// - Names match file names exactly, letter case included, even on a file system that ignores it.
/// - Among `name.png`, `name@2x.png` and `name@3x.png`, the variant of ``scale`` is chosen, then the
///   plain file, then the other variants from the largest; a name that ends in `@2x` asks for that file.
nonisolated public struct ResourceLocator: Sendable {

    /// The folders searched, in order.
    public var directories: [URL]

    /// The display scale whose image variants are preferred.
    public var scale: Int

    public init(directories: [URL], scale: Int = 1) {
        self.directories = directories
        self.scale = max(scale, 1)
    }

    /// Extensions of the image files found for a name given without one, in the order tried.
    public static let imageExtensions = ["png", "jpg", "jpeg", "tiff", "tif", "gif", "bmp", "heic"]

    /// An image file and the scale its name declares.
    nonisolated public struct Image: Hashable, Sendable {
        public var url: URL
        /// 2 for `name@2x.png`, 1 for a file without a scale suffix.
        public var scale: Int

        public init(url: URL, scale: Int) {
            self.url = url
            self.scale = scale
        }
    }

    /// The image file for a name, or `nil` when no folder holds one.
    public func image(named name: String) -> Image? {
        guard !name.isEmpty else { return nil }
        let (folder, leaf) = Self.split(name)
        var base = leaf
        var extensions = Self.imageExtensions
        let dot = Self.pathExtension(of: leaf)
        if let dot, Self.imageExtensions.contains(dot.lowercased()) {
            base = String(leaf.dropLast(dot.count + 1))
            extensions = [dot]
        }
        let (plain, declared) = Self.scaleSuffix(of: base)
        for directory in directories {
            let location = folder.isEmpty ? directory : directory.appendingPathComponent(folder, isDirectory: true)
            guard let files = Self.files(in: location) else { continue }
            for ext in extensions {
                if declared != nil {
                    if files.contains(base + "." + ext) {
                        return Image(url: location.appendingPathComponent(base + "." + ext), scale: declared ?? 1)
                    }
                    continue
                }
                for candidate in scaleOrder {
                    let file = candidate == 1 ? "\(plain).\(ext)" : "\(plain)@\(candidate)x.\(ext)"
                    if files.contains(file) { return Image(url: location.appendingPathComponent(file), scale: candidate) }
                }
            }
        }
        return nil
    }

    /// The file or folder `name` with the extension, which `name` may already end in, or `nil`.
    /// An empty extension finds the name as it is.
    public func resource(named name: String, extension ext: String) -> URL? {
        guard !name.isEmpty else { return nil }
        let (folder, leaf) = Self.split(name)
        let file = ext.isEmpty || Self.pathExtension(of: leaf) == ext ? leaf : leaf + "." + ext
        for directory in directories {
            let location = folder.isEmpty ? directory : directory.appendingPathComponent(folder, isDirectory: true)
            if let files = Self.files(in: location), files.contains(file) { return location.appendingPathComponent(file) }
        }
        return nil
    }

    /// Every resource directly in the folders with the extension, each folder's sorted by name.
    public func resources(withExtension ext: String) -> [URL] {
        directories.flatMap { directory in
            (Self.files(in: directory) ?? []).filter { Self.pathExtension(of: $0) == ext }.sorted()
                .map { directory.appendingPathComponent($0) }
        }
    }

    /// Scales in the order their variants are chosen.
    private var scaleOrder: [Int] {
        var order = [scale]
        if scale != 1 { order.append(1) }
        for other in [3, 2] where other != scale { order.append(other) }
        return order
    }

    /// A name with its `@2x`-style suffix taken off, and the scale the suffix gives.
    public static func scaleSuffix(of name: String) -> (name: String, scale: Int?) {
        let characters = Array(name)
        guard characters.count > 3, characters[characters.count - 1] == "x", characters[characters.count - 3] == "@",
              let digit = characters[characters.count - 2].wholeNumberValue, digit > 0 else { return (name, nil) }
        return (String(characters.dropLast(3)), digit)
    }

    /// The text after a name's last dot, or `nil` when it has none.
    static func pathExtension(of name: String) -> String? {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex, name.index(after: dot) != name.endIndex else { return nil }
        return String(name[name.index(after: dot)...])
    }

    /// The folder part of a name, and its last component.
    private static func split(_ name: String) -> (folder: String, leaf: String) {
        guard let slash = name.lastIndex(of: "/") else { return ("", name) }
        return (String(name[..<slash]), String(name[name.index(after: slash)...]))
    }

    private static func files(in directory: URL) -> Set<String>? {
        (try? FileManager.default.contentsOfDirectory(atPath: directory.path)).map(Set.init)
    }
}
