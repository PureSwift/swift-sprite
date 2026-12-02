//
//  LabelTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct LabelTests {

    /// Debug font with a placeholder texture; metrics are what matter here.
    var font: BitmapFont {
        let (image, glyphs) = DebugFont.makeImage()
        return DebugFont.font(texture: Texture(id: TextureID(rawValue: 1), textureSize: image.size), glyphs: glyphs)
    }

    @Test func debugFontRasterizesGlyphs() throws {
        let (image, glyphs) = DebugFont.makeImage()
        #expect(glyphs.count == DebugFont.patterns.count)
        for (character, pattern) in DebugFont.patterns {
            #expect(pattern.count == 15, "Glyph \(character) must be 3×5")
        }
        // "I" top row is fully lit; its second row only in the middle.
        let glyph = try #require(glyphs["I"])
        let x = Int(glyph.region.minX), y = Int(glyph.region.minY)
        #expect(image[x, y] == .white && image[x + 2, y] == .white)
        #expect(image[x, y + 1] == .clear && image[x + 1, y + 1] == .white)
    }

    @Test func leftAlignedBaselineLayout() {
        let label = Label(text: "AB", font: font)
        label.horizontalAlignmentMode = .left
        let layout = label.layout
        #expect(layout.count == 2)
        // Glyph bottoms sit on the baseline at y = 0; advance is 4 px.
        #expect(layout[0].rect == Rect(x: 0, y: 0, width: 3, height: 5))
        #expect(layout[1].rect == Rect(x: 4, y: 0, width: 3, height: 5))
    }

    @Test func alignmentModes() throws {
        let label = Label(text: "ABC", font: font, fontSize: 10)
        // Width = 3 glyphs × 4 advance × scale 2 = 24.
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        let bounds = try #require(label.localBounds)
        #expect(approx(bounds.minX, -12))
        #expect(approx(bounds.maxX, 10))
        // Line spans baseline - 2 (descender space) to baseline + 5, scaled by 2, centered.
        #expect(approx(bounds.midY, 2))

        label.horizontalAlignmentMode = .right
        label.verticalAlignmentMode = .top
        let topRight = try #require(label.localBounds)
        #expect(approx(topRight.maxY, 0))
        #expect(approx(topRight.minX, -24))
    }

    @Test func alignsOneLineToGlyphBoundsLikeSpriteKit() throws {
        // Glyphs are 3×5 with a 4 px advance; at size 10 they draw 6×10 with 8 px advances.
        let label = Label(text: "AB", font: font, fontSize: 10)
        label.alignsToGlyphBounds = true
        label.numberOfLines = 1
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .baseline
        // The glyphs start a pixel right of the origin, and the baseline is a pixel up.
        #expect(label.layout.map(\.rect.minX) == [1, 9])
        #expect(approx(label.layout[0].rect.minY, 1))

        label.horizontalAlignmentMode = .right
        #expect(label.layout.map(\.rect.maxX) == [-1 - 8, -1])

        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        let centered = try #require(label.localBounds)
        #expect(approx(centered.midX, 0) && approx(centered.midY, 0))

        label.verticalAlignmentMode = .top
        #expect(approx(try #require(label.localBounds).maxY, -1))
        label.verticalAlignmentMode = .bottom
        #expect(approx(try #require(label.localBounds).minY, 1))

        // Newlines are dropped and nothing wraps.
        label.text = "A\nB C"
        label.preferredMaxLayoutWidth = 5
        #expect(label.lineTexts == ["AB C"])

        label.alignsToGlyphBounds = false
        #expect(label.lineTexts == ["A"])
    }

    @Test func laysOutSeveralLinesAsABlockLikeSpriteKit() throws {
        // At size 10 each line is a rounded ascent of 10 and descent of 4: 14 tall. The block is
        // two points wider than the widest line (16) and taller than its lines: 18 by 30.
        let label = Label(text: "AB\nC", font: font, fontSize: 10)
        label.alignsToGlyphBounds = true
        label.numberOfLines = 0
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .baseline
        // The block's bottom is at the origin; each baseline is its descent above its line's bottom.
        #expect(label.layout.map(\.rect.minX) == [1, 9, 1])
        #expect(label.layout.map(\.rect.minY) == [19, 19, 5])
        label.verticalAlignmentMode = .bottom
        #expect(label.layout.map(\.rect.minY) == [19, 19, 5])
        label.verticalAlignmentMode = .top
        #expect(label.layout.map(\.rect.minY) == [-11, -11, -25])
        label.verticalAlignmentMode = .center
        #expect(label.layout.map(\.rect.minY) == [4, 4, -10])
        // Lines sit at the block's left wherever the block goes.
        label.horizontalAlignmentMode = .right
        #expect(label.layout.map(\.rect.minX) == [-17, -9, -17])
        label.horizontalAlignmentMode = .center
        #expect(label.layout.map(\.rect.minX) == [-8, 0, -8])
        // A paragraph's alignment moves its lines within the block.
        label.horizontalAlignmentMode = .left
        label.attributedText = [Label.TextRun("AB\nC", font: font, fontSize: 10, alignment: .right)]
        #expect(label.layout.map(\.rect.minX) == [1, 9, 9])
        label.attributedText = [Label.TextRun("AB\nC", font: font, fontSize: 10, alignment: .center)]
        #expect(label.layout.map(\.rect.minX) == [1, 9, 5])
        // Paragraph and label spacing go below each line but the last.
        label.verticalAlignmentMode = .baseline
        label.attributedText = [Label.TextRun("AB\nC", font: font, fontSize: 10, lineSpacing: 3)]
        label.lineSpacing = 2
        #expect(label.layout.map(\.rect.minY) == [24, 24, 5])
        // Explicit lines aren't limited.
        label.attributedText = nil
        label.lineSpacing = 0
        label.text = "A\nB\nC"
        label.numberOfLines = 2
        #expect(label.layout.count == 3)
    }

    @Test func runsHaveTheirOwnSizesColorsAndKerning() throws {
        let label = Label(font: nil)
        label.alignsToGlyphBounds = true
        label.numberOfLines = 1
        label.horizontalAlignmentMode = .left
        label.attributedText = [
            Label.TextRun("AB", font: font, fontSize: 10, color: .red, kern: 3),
            Label.TextRun("C", font: font, fontSize: 5, color: .blue),
        ]
        // The kern follows each of the first run's characters; the small run shares the baseline.
        #expect(label.layout.map(\.rect.minX) == [1, 12, 23])
        #expect(label.layout.map(\.rect.minY) == [1, 1, 1])
        #expect(label.layout.map(\.rect.height) == [10, 10, 5])
        // Each run's color is multiplied by the label's.
        let scene = Scene(size: [100, 100])
        label.color = Color(red: 0.5, green: 1, blue: 1, alpha: 1)
        scene.addChild(label)
        let colors = scene.makeFrame(viewportSize: [100, 100]).vertices.map(\.color)
        #expect(colors.first == Color(red: 0.5, green: 0, blue: 0, alpha: 1))
        #expect(colors.last == .blue)
        // A line is as tall as its tallest run, counting the newline that ends it: both lines
        // here are 14 tall, with baselines their descent of 4 above their bottoms.
        label.numberOfLines = 0
        label.attributedText = [Label.TextRun("A", font: font, fontSize: 5), Label.TextRun("\nB", font: font, fontSize: 10)]
        #expect(label.layout.map(\.rect.minY) == [19, 5])
        label.attributedText = [Label.TextRun("A\n", font: font, fontSize: 5), Label.TextRun("B", font: font, fontSize: 10)]
        // A first line of 7 (5 and 2) over the second's 14.
        #expect(label.layout.map(\.rect.minY) == [17, 5])
    }

    @Test func wrapsAndLimitsLines() {
        let label = Label(text: "AAA BBB CCC\nDDD", font: font)
        label.horizontalAlignmentMode = .left
        #expect(label.lineTexts.count == 2)

        // 7 glyphs (28 px) fit "AAA BBB"; "CCC" wraps.
        label.preferredMaxLayoutWidth = 28
        #expect(label.lineTexts == ["AAA BBB", "CCC", "DDD"])
        label.numberOfLines = 2
        #expect(label.lineTexts == ["AAA BBB", "CCC"])

        // Second line baseline is one line height (7) below the first.
        let rects = label.layout.map(\.rect)
        #expect(rects.contains { $0.minY == -7 })
    }

    @Test func lowercaseFallsBackToUppercase() {
        let label = Label(text: "ab", font: font)
        #expect(label.layout.count == 2)
        #expect(label.layout[0].region == font.glyphs["A"]!.region)
    }

    @Test func kerningAdjustsAdvance() {
        var kerned = font
        kerned.kerning[BitmapFont.KerningPair("A", "V")] = -1
        let label = Label(text: "AV", font: kerned)
        label.horizontalAlignmentMode = .left
        #expect(label.layout[1].rect.minX == 3)
    }

    @Test func distanceFieldFontsUseSDFShader() {
        var sdf = font
        sdf.distanceFieldSmoothing = 0.1
        let scene = Scene(size: [100, 100])
        scene.addChild(Label(text: "HI", font: sdf))
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.batches.map(\.shader) == [.distanceField(smoothing: 0.1)])
    }

    @Test func layoutInvalidatesOnChange() {
        let label = Label(text: "A", font: font)
        #expect(label.layout.count == 1)
        label.text = "AAA"
        #expect(label.layout.count == 3)
        label.text = ""
        #expect(label.localBounds == nil)
    }

    /// Places a base glyph and a mark over it, as a shaper places an accent.
    struct MarkShaper: TextShaper {
        func shape(_ line: String) -> [PositionedGlyph] {
            let base = BitmapFont.Glyph(region: Rect(x: 0, y: 0, width: 10, height: 20), offset: [0, 0], advance: 99)
            let mark = BitmapFont.Glyph(region: Rect(x: 10, y: 0, width: 4, height: 4), offset: [0, 0], advance: 99)
            let space = BitmapFont.Glyph(region: Rect(x: 0, y: 0, width: 0, height: 0), advance: 99)
            return [PositionedGlyph(glyph: base, advance: 12), PositionedGlyph(glyph: mark, advance: 0, offset: [-9, -6]),
                    PositionedGlyph(glyph: space, advance: 5)]
        }
    }

    @MainActor @Test func shapersPlaceGlyphsWithTheirAdvancesAndOffsets() throws {
        let font = BitmapFont(texture: Texture(id: TextureID(rawValue: 1), textureSize: [64, 64]), glyphs: [:],
            lineHeight: 30, baseline: 20, size: 20, shaper: MarkShaper())
        let label = Label(text: "x", font: font, fontSize: 40)
        label.horizontalAlignmentMode = .left
        // Shaped advances, not the glyphs' own, set the width; empty glyphs draw nothing.
        #expect(label.width(of: ["x"], font: font) == 17)
        let layout = label.layout
        #expect(layout.count == 2)
        // At twice the font size: the base fills the line from the baseline to its top, and the
        // mark starts 6 font pixels above the top and 9 to the left of the pen after the base.
        #expect(layout[0].rect == Rect(x: 0, y: 0, width: 20, height: 40))
        #expect(layout[1].rect == Rect(x: 6, y: 44, width: 8, height: 8))
    }
}
