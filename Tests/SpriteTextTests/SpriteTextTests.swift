//
//  SpriteTextTests.swift
//  SpriteTextTests
//

import Foundation
import Testing
import SpriteCore
@testable import SpriteGraph
import SpriteText
import HarfBuzzSwift

/// `Fixtures/Inter-Regular-ASCII.ttf` is Inter (SIL Open Font License, `Inter-OFL.txt`)
/// instanced at regular weight and subset to printable ASCII.
@Suite struct SpriteTextTests {

    static let fixtures = Bundle.module.url(forResource: "Fixtures", withExtension: nil)!
    static let inter = fixtures.appending(path: "Inter-Regular-ASCII.ttf").path
    /// Inter at regular weight with printable ASCII and its OpenType layout tables, made with
    /// `hb-subset --unicodes=20-7E --layout-features='*' --variations="wght=400 opsz=14"`.
    static let interShaping = fixtures.appending(path: "Inter-Regular-Shaping.ttf").path

    @Test func rasterizesGlyphsWithMetrics() throws {
        let font = try RasterizedFont(path: Self.inter, pixelSize: 32)
        #expect(font.size == 32)
        #expect(font.baseline > 24 && font.baseline < 40)
        #expect(font.lineHeight > font.baseline)
        // The ascent, descent and line gap make the line.
        #expect(font.descent > 4 && font.descent < 12)
        #expect(font.lineHeight >= font.baseline + font.descent - 0.001)
        #expect(font.makeFont(texture: Texture(id: TextureID(rawValue: 1), textureSize: [1, 1])).descent == font.descent)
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
        // Both Inter fixtures; files are searched in path order, so the ASCII one comes first.
        #expect(catalog.faces.count == 2)
        let face = try #require(catalog.face(named: "Inter-Regular"))
        #expect(face.path == Self.inter && face.index == 0)
        #expect(face.familyName == "Inter" && face.styleName == "Regular")
        #expect(catalog.face(named: "inter") == face)
        #expect(catalog.face(named: "Inter Regular") == face)
        #expect(catalog.face(named: "Helvetica") == nil)
        #expect(catalog.face(named: "") == nil)

        // Without recursion only the folders themselves are searched.
        #expect(try FontCatalog(directories: [Self.fixtures.deletingLastPathComponent()], recursive: false).faces.isEmpty)
        #expect(try FontCatalog(directories: [Self.fixtures.deletingLastPathComponent()]).faces.count == 2)
        let combined = FontCatalog([try FontCatalog(directories: []), catalog])
        #expect(combined.face(named: "Inter") == face)
    }

    @Test func shapesWithOpenTypeLayout() throws {
        let font = try RasterizedFont(path: Self.interShaping, pixelSize: 32)
        let plain = try RasterizedFont(path: Self.interShaping, pixelSize: 32, shapes: false)
        let shaper = try #require(font.shaper)
        #expect(plain.shaper == nil && plain.glyphsByIndex.count == plain.glyphs.count)
        // The atlas holds every glyph substitutions can reach, beyond one per character.
        #expect(font.glyphs.count == 95 && font.glyphsByIndex.count > 300)
        // Inter kerns only in GPOS, which the legacy kern table path doesn't see.
        let a = try #require(font.glyphs["A"]).advance
        #expect(plain.kerning.isEmpty)
        let pair = shaper.shape("AV")
        #expect(pair.count == 2 && pair[0].advance < a - 1)
        // Its contextual alternates turn "->" into one arrow glyph, drawn from the atlas.
        let arrow = shaper.shape("->")
        #expect(arrow.count == 1 && !arrow[0].glyph.region.isEmpty)

        let unkerned = try RasterizedFont(path: Self.interShaping, pixelSize: 32,
            features: [try #require(Feature("-kern")), try #require(Feature("-calt"))])
        #expect(unkerned.shaper?.shape("AV").first?.advance == a)
        #expect(unkerned.shaper?.shape("->").count == 2)
        // Characters the font doesn't map draw nothing but still advance.
        #expect(shaper.shape("é").allSatisfy { $0.glyph.region.isEmpty })
    }

    @MainActor @Test func labelsUseTheShaper() throws {
        func label(_ text: String, shapes: Bool) throws -> Label {
            let rasterized = try RasterizedFont(path: Self.interShaping, pixelSize: 32, shapes: shapes)
            let texture = Texture(id: TextureID(rawValue: 1),
                textureSize: [Float(rasterized.image.width), Float(rasterized.image.height)])
            let label = Label(text: text, font: rasterized.makeFont(texture: texture))
            label.horizontalAlignmentMode = .left
            return label
        }
        let kerned = try #require(label("AVA", shapes: true).localBounds)
        let spaced = try #require(label("AVA", shapes: false).localBounds)
        #expect(kerned.width < spaced.width - 3)
        #expect(try label("a->b", shapes: true).layout.count == 3)
        #expect(try label("a->b", shapes: false).layout.count == 4)
        // Word wrapping measures shaped lines: "AV AV" fits kerned but not plainly spaced.
        let rasterized = try RasterizedFont(path: Self.interShaping, pixelSize: 32)
        let width = try #require(rasterized.shaper).shape("AV AV").reduce(0) { $0 + $1.advance } + 1
        func lines(shapes: Bool) throws -> Int {
            let wrapped = try label("AV AV AV", shapes: shapes)
            wrapped.preferredMaxLayoutWidth = width
            return Set(wrapped.layout.map { ($0.rect.minY + $0.rect.maxY).rounded() }).count
        }
        #expect(try lines(shapes: true) == 2 && lines(shapes: false) == 3)
    }
}
