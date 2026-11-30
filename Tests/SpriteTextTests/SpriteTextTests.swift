//
//  SpriteTextTests.swift
//  SpriteTextTests
//

import Foundation
import Testing
import SpriteCore
import SpriteGraph
import SpriteText

/// `Fixtures/Inter-Regular-ASCII.ttf` is Inter (SIL Open Font License, `Inter-OFL.txt`)
/// instanced at regular weight and subset to printable ASCII.
@Suite struct SpriteTextTests {

    static let fixtures = Bundle.module.url(forResource: "Fixtures", withExtension: nil)!
    static let inter = fixtures.appending(path: "Inter-Regular-ASCII.ttf").path

    @Test func rasterizesGlyphsWithMetrics() throws {
        let font = try RasterizedFont(path: Self.inter, pixelSize: 32)
        #expect(font.size == 32)
        #expect(font.baseline > 24 && font.baseline < 40)
        #expect(font.lineHeight > font.baseline)
        // The subset maps printable ASCII only.
        #expect(font.glyphs.count == 95)
        #expect(font.glyphs["é"] == nil)

        let space = try #require(font.glyphs[" "])
        #expect(space.region.size == .zero && space.advance > 0)

        // An x sits on the baseline, and its pixels hold coverage in the alpha channel.
        let x = try #require(font.glyphs["x"])
        #expect(x.region.size.x > 8 && x.region.size.y > 8)
        #expect(abs(x.offset.y + x.region.size.y - font.baseline) <= 1)
        var coverage = 0
        for row in Int(x.region.minY) ..< Int(x.region.maxY) {
            for column in Int(x.region.minX) ..< Int(x.region.maxX) {
                let pixel = (row * font.image.width + column) * 4
                #expect(font.image.pixels[pixel] == 255)
                coverage += Int(font.image.pixels[pixel + 3])
            }
        }
        #expect(coverage > 0)
        // A descender reaches below the baseline.
        let p = try #require(font.glyphs["p"])
        #expect(p.offset.y + p.region.size.y > font.baseline + 4)
    }

    @Test func scalesWithPixelSize() throws {
        let small = try RasterizedFont(path: Self.inter, pixelSize: 20, characters: "AW")
        let large = try RasterizedFont(path: Self.inter, pixelSize: 40, characters: "AW")
        #expect(Set(small.glyphs.keys) == ["A", "W"])
        for character: Character in ["A", "W"] {
            let ratio = try #require(large.glyphs[character]).advance / #require(small.glyphs[character]).advance
            #expect(abs(ratio - 2) < 0.001)
        }
        #expect(throws: (any Error).self) { try RasterizedFont(path: Self.inter, pixelSize: 0) }
        #expect(throws: (any Error).self) { try RasterizedFont(path: Self.fixtures.appending(path: "Inter-OFL.txt").path, pixelSize: 12) }
    }

    @MainActor @Test func labelsLayOutWithTheFont() throws {
        let rasterized = try RasterizedFont(path: Self.inter, pixelSize: 32)
        let texture = Texture(id: TextureID(rawValue: 1),
            textureSize: [Float(rasterized.image.width), Float(rasterized.image.height)])
        let font = rasterized.makeFont(texture: texture)
        let label = Label(text: "Hello", font: font, fontSize: 64)
        label.horizontalAlignmentMode = .left
        let bounds = try #require(label.localBounds)
        let advances = "Hello".map { rasterized.glyphs[$0]!.advance }.reduce(0, +) * 2
        #expect(bounds.minX >= 0 && bounds.maxX <= advances + 4)
        #expect(bounds.maxX > advances - 16)
        // Baseline alignment: capitals rise above the origin by about the cap height.
        #expect(bounds.maxY > 40 && bounds.maxY < 56)
    }

    @Test func findsFacesByName() throws {
        let catalog = try FontCatalog(directories: [Self.fixtures, URL(fileURLWithPath: "/nonexistent")])
        #expect(catalog.faces.count == 1)
        let face = try #require(catalog.face(named: "Inter-Regular"))
        #expect(face.path == Self.inter && face.index == 0)
        #expect(face.familyName == "Inter" && face.styleName == "Regular")
        #expect(catalog.face(named: "inter") == face)
        #expect(catalog.face(named: "Inter Regular") == face)
        #expect(catalog.face(named: "Helvetica") == nil)
        #expect(catalog.face(named: "") == nil)

        // Without recursion only the folders themselves are searched.
        #expect(try FontCatalog(directories: [Self.fixtures.deletingLastPathComponent()], recursive: false).faces.isEmpty)
        #expect(try FontCatalog(directories: [Self.fixtures.deletingLastPathComponent()]).faces.count == 1)
        let combined = FontCatalog([try FontCatalog(directories: []), catalog])
        #expect(combined.face(named: "Inter") == face)
    }
}
