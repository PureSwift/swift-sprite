import Foundation
import Testing
import SpriteCore
@testable import SpriteFormats

/// Lookups as SpriteKit makes them, observed on macOS 27 with `SKTexture(imageNamed:)` on a display of scale 2.
@Suite struct ResourceLocatorTests {
    /// A folder of empty files with the names given.
    private func folder(_ files: [String]) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ResourceLocatorTests-" + UUID().uuidString)
        for file in files {
            let url = root.appendingPathComponent(file)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: url)
        }
        return root
    }

    private func found(_ locator: ResourceLocator, _ name: String) -> String? {
        locator.image(named: name).map { image in
            let base = locator.directories[0].standardizedFileURL.path
            return String(image.url.standardizedFileURL.path.dropFirst(base.count + 1)) + " \(image.scale)"
        }
    }

    @Test func findsImagesWithOrWithoutExtensions() throws {
        let root = try folder(["plain.png", "photo.jpg", "scan.tiff", "dotted.name.png", "Levels/inner.png"])
        defer { try? FileManager.default.removeItem(at: root) }
        let locator = ResourceLocator(directories: [root], scale: 2)
        #expect(found(locator, "plain") == "plain.png 1" && found(locator, "plain.png") == "plain.png 1")
        #expect(found(locator, "photo") == "photo.jpg 1" && found(locator, "photo.jpg") == "photo.jpg 1")
        #expect(found(locator, "scan") == "scan.tiff 1")
        #expect(found(locator, "dotted.name") == "dotted.name.png 1")
        // A path below the folder is followed, but folders are not searched for a bare name.
        #expect(found(locator, "Levels/inner") == "Levels/inner.png 1" && found(locator, "inner") == nil)
        // Letter case must match, whatever the file system does.
        #expect(found(locator, "PLAIN") == nil && found(locator, "plain.PNG") == nil)
        #expect(found(locator, "missing") == nil && found(locator, "") == nil)
    }

    @Test func prefersTheDisplayScale() throws {
        let root = try folder(["both.png", "both@2x.png", "only2x@2x.png", "only3x@3x.png", "trio.png", "trio@2x.png", "trio@3x.png"])
        defer { try? FileManager.default.removeItem(at: root) }
        let retina = ResourceLocator(directories: [root], scale: 2)
        #expect(found(retina, "both") == "both@2x.png 2" && found(retina, "both.png") == "both@2x.png 2")
        #expect(found(retina, "both@2x") == "both@2x.png 2" && found(retina, "only2x") == "only2x@2x.png 2")
        #expect(found(retina, "only3x") == "only3x@3x.png 3" && found(retina, "trio") == "trio@2x.png 2")
        let plain = ResourceLocator(directories: [root], scale: 1)
        #expect(found(plain, "both") == "both.png 1" && found(plain, "only2x") == "only2x@2x.png 2")
        #expect(found(plain, "only3x") == "only3x@3x.png 3")
        #expect(found(ResourceLocator(directories: [root], scale: 3), "trio") == "trio@3x.png 3")
    }

    @Test func findsOtherResources() throws {
        let root = try folder(["Level.sks", "Other.sks", "notes.txt", "comp.atlasc/comp.plist", "Sounds/hit.wav"])
        let second = try folder(["Extra.sks"])
        defer { try? FileManager.default.removeItem(at: root); try? FileManager.default.removeItem(at: second) }
        let locator = ResourceLocator(directories: [root, second])
        #expect(locator.resource(named: "Level", extension: "sks")?.lastPathComponent == "Level.sks")
        #expect(locator.resource(named: "Level.sks", extension: "sks")?.lastPathComponent == "Level.sks")
        #expect(locator.resource(named: "comp", extension: "atlasc")?.lastPathComponent == "comp.atlasc")
        #expect(locator.resource(named: "Sounds/hit.wav", extension: "")?.lastPathComponent == "hit.wav")
        #expect(locator.resource(named: "Extra", extension: "sks")?.deletingLastPathComponent().lastPathComponent
            == second.lastPathComponent)
        #expect(locator.resource(named: "level", extension: "sks") == nil)
        #expect(locator.resources(withExtension: "sks").map(\.lastPathComponent) == ["Level.sks", "Other.sks", "Extra.sks"])
    }

    @Test func readsScaleSuffixes() {
        #expect(ResourceLocator.scaleSuffix(of: "hero@2x") == ("hero", 2))
        #expect(ResourceLocator.scaleSuffix(of: "hero@3x") == ("hero", 3))
        #expect(ResourceLocator.scaleSuffix(of: "hero") == ("hero", nil))
        #expect(ResourceLocator.scaleSuffix(of: "@2x") == ("@2x", nil))
        #expect(ResourceLocator.scaleSuffix(of: "hero@0x") == ("hero@0x", nil))
    }
}

@Suite struct LazyImageTests {
    final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        func increment() { lock.lock(); count += 1; lock.unlock() }
        var value: Int { lock.lock(); defer { lock.unlock() }; return count }
    }

    @Test func loadsOnceWhenFirstAsked() {
        let counter = Counter()
        let image = LazyImage { counter.increment(); return PixelBuffer(width: 2, height: 3) }
        #expect(!image.isLoaded && counter.value == 0)
        #expect(image.pixels?.width == 2)
        #expect(image.pixels?.height == 3)
        #expect(image.isLoaded && counter.value == 1)
        let known = LazyImage(pixels: PixelBuffer(width: 1, height: 1))
        #expect(known.isLoaded && known.pixels?.width == 1)
    }

    @Test func keepsAFailedLoad() {
        let counter = Counter()
        let image = LazyImage { counter.increment(); return nil }
        #expect(image.pixels == nil && image.pixels == nil)
        #expect(image.isLoaded && counter.value == 1)
    }

    @Test func sharesImagesByKey() {
        let cache = ImageCache()
        let counter = Counter()
        let first = cache.image(forKey: "a.png") { counter.increment(); return PixelBuffer(width: 4, height: 4) }
        let second = cache.image(forKey: "a.png") { counter.increment(); return PixelBuffer(width: 9, height: 9) }
        #expect(first === second && second.pixels?.width == 4 && counter.value == 1)
        #expect(cache.image(forKey: "b.png") { nil } !== first)
        cache.removeAll()
        #expect(cache.image(forKey: "a.png") { PixelBuffer(width: 9, height: 9) }.pixels?.width == 9)
    }
}
