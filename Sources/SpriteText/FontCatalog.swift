//
//  FontCatalog.swift
//  SpriteText
//

import Foundation
import FreeTypeSwift

/// Font files found in folders, looked up by the names SpriteKit scene archives use:
/// a PostScript name (`HelveticaNeue-Bold`) or a family name (`Chalkduster`, `Helvetica Neue`).
public struct FontCatalog: Sendable {

    public struct Face: Hashable, Sendable {
        public let path: String
        /// The face's index within a collection (`.ttc`), otherwise `0`.
        public let index: Int
        public let familyName: String
        public let styleName: String
        public let postScriptName: String?
    }

    public static let fileExtensions: Set<String> = ["ttf", "otf", "ttc", "otc"]

    /// Faces in the order their folders were given, then by path.
    public let faces: [Face]

    /// Indexes the font files in the folders, and in their subfolders when `recursive`.
    /// Missing folders and files FreeType can't open are skipped.
    public init(directories: [URL], recursive: Bool = true) throws {
        let library = try FreeTypeLibrary()
        var faces: [Face] = []
        for directory in directories {
            let entries: [URL]
            if recursive {
                guard let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil) else {
                    continue
                }
                entries = enumerator.compactMap { $0 as? URL }
            } else {
                entries = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            }
            let files = entries
                .filter { Self.fileExtensions.contains($0.pathExtension.lowercased()) }
                .sorted { $0.path < $1.path }
            for file in files {
                guard let descriptions = try? library.faceDescriptions(path: file.path) else { continue }
                faces += descriptions.map {
                    Face(path: file.path, index: $0.index, familyName: $0.familyName, styleName: $0.styleName,
                         postScriptName: $0.postScriptName)
                }
            }
        }
        self.faces = faces
    }

    /// Faces from several catalogs, searched in order.
    public init(_ catalogs: [FontCatalog]) {
        faces = catalogs.flatMap(\.faces)
    }

    /// Font folders of the running system, user folders first.
    public static var systemDirectories: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        #if canImport(Darwin)
        return [home.appendingPathComponent("Library/Fonts"), URL(fileURLWithPath: "/Library/Fonts"),
                URL(fileURLWithPath: "/System/Library/Fonts")]
        #else
        return [home.appendingPathComponent(".local/share/fonts"), home.appendingPathComponent(".fonts"),
                URL(fileURLWithPath: "/usr/local/share/fonts"), URL(fileURLWithPath: "/usr/share/fonts")]
        #endif
    }

    /// The face with this PostScript name, else the regular face of this family. Names
    /// compare without case, spaces or hyphens, so `Helvetica Neue` finds `HelveticaNeue`.
    public func face(named name: String) -> Face? {
        let key = Self.normalized(name)
        guard !key.isEmpty else { return nil }
        if let face = faces.first(where: { $0.postScriptName.map(Self.normalized) == key }) {
            return face
        }
        let family = faces.filter { Self.normalized($0.familyName) == key }
        return family.first { ["regular", "roman", "book", "normal"].contains($0.styleName.lowercased()) }
            ?? family.first
            ?? faces.first { Self.normalized($0.familyName + $0.styleName) == key }
    }

    private static func normalized(_ name: String) -> String {
        String(name.lowercased().filter { $0 != " " && $0 != "-" && $0 != "_" })
    }
}
