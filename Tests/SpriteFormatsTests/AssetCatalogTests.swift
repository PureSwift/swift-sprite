//
//  AssetCatalogTests.swift
//  SpriteFormatsTests
//

import Foundation
import Testing
import SpriteCore
@testable import SpriteFormats

@Suite struct AssetCatalogTests {

    let catalog: AssetCatalog

    init() throws {
        catalog = try AssetCatalog(contentsOf: Fixtures.url("AssetCatalogs/Sample.xcassets"))
    }

    @Test func indexesImageSetsWithFilesAndNamespaces() {
        #expect(catalog.images.keys.sorted() == ["Characters/enemy", "hero", "retina"])
        #expect(catalog.image(named: "enemy") == nil)
        #expect(catalog.image(named: "placeholder") == nil)
        #expect(catalog.image(named: "AppIcon") == nil)
    }

    @Test func prefersLowestScaleUniversalFile() throws {
        let hero = try #require(catalog.image(named: "hero"))
        #expect(hero.url.lastPathComponent == "hero.png")
        #expect(hero.scale == 1)
        let retina = try #require(catalog.image(named: "retina"))
        #expect(retina.url.lastPathComponent == "retina@2x.png")
        #expect(retina.scale == 2)
        #expect(catalog.image(named: "Characters/enemy")?.url.lastPathComponent == "enemy.png")
    }

    @Test func archivedNamesIgnoreExtensionAndScaleSuffix() {
        #expect(catalog.image(named: "hero.png") == catalog.image(named: "hero"))
        #expect(catalog.image(named: "hero@2x") == catalog.image(named: "hero"))
    }

    @Test func decodesChosenImage() throws {
        let pixels = try #require(try catalog.pixels(named: "Characters/enemy"))
        let expected = try PixelBuffer(png: Fixtures.bytes("PNG/graya8-interlaced.png"))
        #expect(pixels == expected)
        #expect(try catalog.pixels(named: "missing") == nil)
    }

    @Test func rejectsDuplicateNamesOutsideNamespaces() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "AssetCatalogTests-\(UUID().uuidString).xcassets")
        defer { try? FileManager.default.removeItem(at: root) }
        let contents = Data(#"{"images":[{"idiom":"universal","filename":"a.png","scale":"1x"}]}"#.utf8)
        for folder in ["A/hero.imageset", "B/hero.imageset"] {
            let set = root.appending(path: folder)
            try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
            try contents.write(to: set.appending(path: "Contents.json"))
        }
        #expect(throws: AssetCatalogError.duplicateImage("hero")) {
            try AssetCatalog(contentsOf: root)
        }
    }
}
