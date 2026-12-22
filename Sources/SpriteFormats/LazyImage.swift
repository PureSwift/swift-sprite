//
//  LazyImage.swift
//  SpriteFormats
//

import Foundation
import SpriteCore

/// Pixels that are read the first time they are asked for, then kept.
///
/// SpriteKit makes a texture from a file name without reading the file, and reads it when the
/// texture is first drawn, measured or preloaded. A lazy image holds that deferred read.
nonisolated public final class LazyImage: @unchecked Sendable {

    private let lock = NSLock()
    private var loader: (@Sendable () -> PixelBuffer?)?
    private var loaded: PixelBuffer?

    /// An image whose pixels `load` makes when they are first needed. `load` runs at most once.
    public init(_ load: @escaping @Sendable () -> PixelBuffer?) {
        loader = load
    }

    /// An image whose pixels are already known.
    public init(pixels: PixelBuffer) {
        loaded = pixels
    }

    /// Whether the pixels have been read, or the read was tried and failed.
    public var isLoaded: Bool {
        lock.lock()
        defer { lock.unlock() }
        return loader == nil
    }

    /// The pixels, read now if they have not been; `nil` when they could not be read.
    public var pixels: PixelBuffer? {
        lock.lock()
        defer { lock.unlock() }
        if let load = loader {
            loader = nil
            loaded = load()
        }
        return loaded
    }
}

/// Lazy images shared by a key, such as a file's path, so a file named twice is read once and
/// every texture made from it shows the same pixels, as SpriteKit shares the images it loads by name.
nonisolated public final class ImageCache: @unchecked Sendable {

    private let lock = NSLock()
    private var images: [String: LazyImage] = [:]

    public init() {}

    /// The image kept for the key, or a new one that `load` will read, kept from now on.
    public func image(forKey key: String, load: @escaping @Sendable () -> PixelBuffer?) -> LazyImage {
        lock.lock()
        defer { lock.unlock() }
        if let known = images[key] { return known }
        let image = LazyImage(load)
        images[key] = image
        return image
    }

    /// Forgets every image, so the next request for a key reads it again.
    public func removeAll() {
        lock.lock()
        images = [:]
        lock.unlock()
    }
}
