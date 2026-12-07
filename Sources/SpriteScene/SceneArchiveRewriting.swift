//
//  SceneArchiveRewriting.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph

/// Rewrites for a baker: it replaces images an archive holds with the names of files it writes
/// beside it, and puts the sources of shader files into the archive, before it bakes it.
nonisolated extension SpriteKitSceneArchive {

    /// The archive with each texture reference passed through `transform`: those of sprites,
    /// normal maps, tile sets, actions, shader uniforms and shapes.
    public func mapTextureReferences<E: Error>(
        _ transform: (TextureReference) throws(E) -> TextureReference
    ) throws(E) -> SpriteKitSceneArchive {
        var archive = self
        for index in archive.records.indices {
            try archive.records[index].mapTextureReferences(transform)
        }
        return archive
    }

    /// Every texture reference in the archive, in the order ``mapTextureReferences(_:)`` visits them,
    /// without repeats.
    public var textureReferences: [TextureReference] {
        var references: [TextureReference] = []
        var seen = Set<TextureReference>()
        _ = mapTextureReferences { (reference: TextureReference) -> TextureReference in
            if seen.insert(reference).inserted { references.append(reference) }
            return reference
        }
        return references
    }

    /// The archive with the sources of the shaders that name a file, from `source`, which returns
    /// `nil` to leave a shader as it is.
    public func inliningShaderSources<E: Error>(
        _ source: (String) throws(E) -> String?
    ) throws(E) -> SpriteKitSceneArchive {
        var archive = self
        for index in archive.records.indices {
            guard let shader = archive.records[index].shader, shader.source == nil, let name = shader.fileName else {
                continue
            }
            archive.records[index].shader?.source = try source(name)
        }
        return archive
    }

    /// Names of the tile sets the archive's tile maps name instead of holding.
    public var tileSetNames: [String] {
        Set(records.compactMap { record in
            record.tileMap.flatMap { $0.tileSet == nil ? $0.tileSetName : nil }
        }).sorted()
    }
}

nonisolated extension SpriteKitTileSetArchive {

    /// The set with each texture reference passed through `transform`.
    public func mapTextureReferences<E: Error>(
        _ transform: (SpriteKitSceneArchive.TextureReference) throws(E) -> SpriteKitSceneArchive.TextureReference
    ) throws(E) -> SpriteKitTileSetArchive {
        var set = self
        for index in set.definitions.indices {
            for frame in set.definitions[index].textures.indices {
                try set.definitions[index].textures[frame].mapReference(transform)
            }
        }
        return set
    }
}

nonisolated extension SpriteKitActionArchive {

    /// The library with each texture reference passed through `transform`.
    public func mapTextureReferences<E: Error>(
        _ transform: (SpriteKitSceneArchive.TextureReference) throws(E) -> SpriteKitSceneArchive.TextureReference
    ) throws(E) -> SpriteKitActionArchive {
        var library = self
        for name in library.actions.keys.sorted() {
            library.actions[name] = try library.actions[name]!.mapTextureReferences(transform)
        }
        return library
    }

    /// Names of the sounds the library's actions play.
    public var soundNames: [String] {
        var names = Set<String>()
        for action in actions.values { action.collectSounds(into: &names) }
        return names.sorted()
    }
}

nonisolated extension SpriteKitSceneArchive {

    /// Names of the sounds the archive's actions play.
    public var soundNames: [String] {
        var names = Set<String>()
        for record in records {
            for action in record.actions { action.action.collectSounds(into: &names) }
        }
        return names.sorted()
    }
}

nonisolated extension SpriteKitSceneArchive.Record {

    mutating func mapTextureReferences<E: Error>(
        _ transform: (SpriteKitSceneArchive.TextureReference) throws(E) -> SpriteKitSceneArchive.TextureReference
    ) throws(E) {
        if let reference = texture { texture = try transform(reference) }
        if let reference = normalTexture { normalTexture = try transform(reference) }
        if let set = tileMap?.tileSet { tileMap?.tileSet = try set.mapTextureReferences(transform) }
        for index in actions.indices {
            actions[index].action = try actions[index].action.mapTextureReferences(transform)
        }
        if var shader {
            for index in shader.uniforms.indices {
                if case var .texture(texture) = shader.uniforms[index].value {
                    try texture.mapReference(transform)
                    shader.uniforms[index].value = .texture(texture)
                }
            }
            self.shader = shader
        }
        if var shape {
            if var texture = shape.fillTexture {
                try texture.mapReference(transform)
                shape.fillTexture = texture
            }
            if var texture = shape.strokeTexture {
                try texture.mapReference(transform)
                shape.strokeTexture = texture
            }
            self.shape = shape
        }
    }
}

nonisolated extension ArchiveTexture {

    mutating func mapReference<E: Error>(
        _ transform: (SpriteKitSceneArchive.TextureReference) throws(E) -> SpriteKitSceneArchive.TextureReference
    ) throws(E) {
        reference = try transform(reference)
    }
}

nonisolated extension ArchiveAction {

    func mapTextureReferences<E: Error>(
        _ transform: (SpriteKitSceneArchive.TextureReference) throws(E) -> SpriteKitSceneArchive.TextureReference
    ) throws(E) -> ArchiveAction {
        switch self {
        case .basic, .sound: return self
        case let .animation(frames, time, resize, restore):
            var mapped: [ArchiveTexture] = []
            for var frame in frames {
                try frame.mapReference(transform)
                mapped.append(frame)
            }
            return .animation(mapped, time, resize: resize, restore: restore)
        case .setTexture(var frame, let resize):
            try frame.mapReference(transform)
            return .setTexture(frame, resize: resize)
        case let .runOnChild(child, name):
            return .runOnChild(try child.mapTextureReferences(transform), name)
        case let .sequence(children):
            var mapped: [ArchiveAction] = []
            for child in children { mapped.append(try child.mapTextureReferences(transform)) }
            return .sequence(mapped)
        case let .group(children):
            var mapped: [ArchiveAction] = []
            for child in children { mapped.append(try child.mapTextureReferences(transform)) }
            return .group(mapped)
        case let .repeated(child, count):
            return .repeated(try child.mapTextureReferences(transform), count: count)
        case let .timed(child, mode):
            return .timed(try child.mapTextureReferences(transform), mode)
        }
    }

    func collectSounds(into names: inout Set<String>) {
        switch self {
        case .basic, .animation, .setTexture: break
        case let .sound(name, _): names.insert(name)
        case let .runOnChild(child, _), let .repeated(child, _), let .timed(child, _):
            child.collectSounds(into: &names)
        case let .sequence(children), let .group(children):
            for child in children { child.collectSounds(into: &names) }
        }
    }
}
