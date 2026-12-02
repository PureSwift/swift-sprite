//
//  RasterizedFont.swift
//  SpriteText
//

import Foundation
import FreeTypeSwift
import HarfBuzzSwift
import SpriteCore
import SpriteGraph

/// Glyphs of a TrueType or OpenType face rasterized with FreeType into one atlas image,
/// with the metrics a ``BitmapFont`` needs, and a HarfBuzz shaper to place them. Upload the
/// image to make a font.
///
/// Glyphs are drawn without hinting and placed with unrounded advances, as Core Text lays out
/// text. Shaping applies the font's OpenType kerning, ligatures and contextual forms, and
/// orders right-to-left scripts; the atlas holds every glyph shaping can produce from its
/// characters.
public struct RasterizedFont: Sendable {

    /// Printable ASCII and Latin-1.
    public static let defaultCharacters: [Character] =
        (0x20 ... 0x7E).map { Character(Unicode.Scalar($0)!) } + (0xA0 ... 0xFF).map { Character(Unicode.Scalar($0)!) }

    /// White glyph coverage in the alpha channel.
    public var image: PixelBuffer

    /// The glyph each character maps to, for drawing without shaping.
    public var glyphs: [Character: BitmapFont.Glyph]

    /// Every rasterized glyph by its index in the face: the characters' glyphs and those shaping
    /// can substitute for them.
    public var glyphsByIndex: [UInt32: BitmapFont.Glyph]

    /// Distance between consecutive baselines, in pixels.
    public var lineHeight: Float

    /// Distance from the top of a line (the ascender) to its baseline, in pixels.
    public var baseline: Float

    /// Distance from the baseline down to the descender, in pixels; the rest of ``lineHeight``
    /// is the face's line gap.
    public var descent: Float

    /// The pixel size the face was rasterized at, which ``Label/fontSize`` scales.
    public var size: Float

    /// Pair adjustments from the legacy `kern` table, for drawing without shaping.
    public var kerning: [BitmapFont.KerningPair: Float]

    /// Places lines of text with HarfBuzz, or `nil` when made without shaping.
    public var shaper: Shaper?

    /// Rasterizes a face of a font file or collection.
    ///
    /// - Parameters:
    ///   - pixelSize: The em size in pixels; a label at this ``Label/fontSize`` draws glyphs 1:1.
    ///   - characters: Characters to include. Those the face doesn't map are left out, and
    ///     shaping draws nothing for them.
    ///   - shapes: Whether to shape text with HarfBuzz; otherwise labels place a glyph per
    ///     character with legacy `kern` table kerning.
    ///   - features: OpenType features to turn on or off while shaping, such as `-liga`.
    public init(
        path: String,
        faceIndex: Int = 0,
        pixelSize: Float,
        characters: some Sequence<Character> = RasterizedFont.defaultCharacters,
        shapes: Bool = true,
        features: [Feature] = []
    ) throws {
        guard pixelSize > 0, pixelSize.isFinite else { throw FreeTypeError(.invalidPixelSize) }
        let library = try FreeTypeLibrary()
        var face = try library.face(path: path, index: faceIndex)
        try face.setCharSize(pointSize: Double(pixelSize))

        // The characters' glyphs; multi-scalar characters (combining sequences, emoji) are
        // only reachable by shaping their scalars.
        var characterGlyphs: [(Character, UInt32)] = []
        var seen = Set<Character>()
        var startGlyphs = Set<UInt32>()
        for character in characters where seen.insert(character).inserted {
            for scalar in character.unicodeScalars {
                let index = face.glyphIndex(for: scalar)
                if index != 0 { startGlyphs.insert(index) }
            }
            guard character.unicodeScalars.count == 1, let scalar = character.unicodeScalars.first else { continue }
            let index = face.glyphIndex(for: scalar)
            if index != 0 { characterGlyphs.append((character, index)) }
        }
        let shapingFont = shapes ? try HarfBuzzFont(face: HarfBuzzFace(path: path, index: faceIndex), size: pixelSize) : nil
        let indices = (shapingFont?.face.substitutionClosure(of: startGlyphs) ?? startGlyphs).sorted()

        var rendered: [Rendered] = []
        for index in indices {
            let glyph = try face.glyph(at: index, flags: [.noHinting, .render])
            let bitmap = glyph.bitmap.flatMap { $0.pixelMode == .gray && $0.width > 0 && $0.rows > 0 ? $0 : nil }
            rendered.append(Rendered(index: index, bitmap: bitmap,
                left: Float(glyph.bitmap?.left ?? 0), top: Float(glyph.bitmap?.top ?? 0),
                advance: Float(glyph.linearHorizontalAdvance)))
        }

        // Shelf packing in a fixed-width atlas, tallest glyphs first, with a pixel of padding.
        let padding = 1
        let widest = rendered.compactMap { $0.bitmap?.width }.max() ?? 0
        let atlasWidth = max(64, min(2048, Int(Float(pixelSize) * 16)), widest + 2 * padding)
        var origins: [Int: (x: Int, y: Int)] = [:]
        var x = padding, y = padding, shelfHeight = 0
        let order = rendered.indices.sorted { (rendered[$0].bitmap?.rows ?? 0) > (rendered[$1].bitmap?.rows ?? 0) }
        for item in order {
            guard let bitmap = rendered[item].bitmap else { continue }
            if x + bitmap.width + padding > atlasWidth {
                x = padding
                y += shelfHeight + padding
                shelfHeight = 0
            }
            origins[item] = (x, y)
            x += bitmap.width + padding
            shelfHeight = max(shelfHeight, bitmap.rows)
        }
        let atlasHeight = max(1, y + shelfHeight + padding)

        // White everywhere so linear filtering at glyph edges doesn't darken them.
        var image = PixelBuffer(width: atlasWidth, height: atlasHeight, fill: Color(white: 1, alpha: 0))
        // The face's metrics at this size, unrounded as Core Text has them; FreeType rounds its
        // scaled ones outward to whole pixels. Faces of bitmaps alone have only those.
        let unitScale = face.unitsPerEM > 0 ? pixelSize / Float(face.unitsPerEM) : 0
        let ascender = unitScale > 0 ? Float(face.designAscender) * unitScale : Float(face.ascender)
        let descender = unitScale > 0 ? Float(face.designDescender) * unitScale : Float(face.descender)
        let lineHeight = unitScale > 0 ? Float(face.designLineHeight) * unitScale : Float(face.lineHeight)
        var glyphsByIndex: [UInt32: BitmapFont.Glyph] = [:]
        for (item, entry) in rendered.enumerated() {
            var region = Rect(x: 0, y: 0, width: 0, height: 0)
            if let bitmap = entry.bitmap, let origin = origins[item] {
                for row in 0 ..< bitmap.rows {
                    for column in 0 ..< bitmap.width {
                        image.pixels[((origin.y + row) * atlasWidth + origin.x + column) * 4 + 3] =
                            bitmap.pixels[row * bitmap.bytesPerRow + column]
                    }
                }
                region = Rect(x: Float(origin.x), y: Float(origin.y), width: Float(bitmap.width), height: Float(bitmap.rows))
            }
            glyphsByIndex[entry.index] = BitmapFont.Glyph(region: region,
                offset: Vector2(entry.left, ascender - entry.top), advance: entry.advance)
        }
        var glyphs: [Character: BitmapFont.Glyph] = [:]
        for (character, index) in characterGlyphs { glyphs[character] = glyphsByIndex[index] }

        var kerning: [BitmapFont.KerningPair: Float] = [:]
        if face.hasKerning {
            for first in characterGlyphs {
                for second in characterGlyphs {
                    let delta = try face.kerning(leftGlyph: first.1, rightGlyph: second.1, mode: .unfitted)
                    if delta != 0 { kerning[BitmapFont.KerningPair(first.0, second.0)] = Float(delta) }
                }
            }
        }

        self.image = image
        self.glyphs = glyphs
        self.glyphsByIndex = glyphsByIndex
        self.lineHeight = lineHeight
        self.baseline = ascender
        self.descent = -descender
        self.size = pixelSize
        self.kerning = kerning
        self.shaper = shapingFont.map { Shaper(font: $0, glyphs: glyphsByIndex, features: features) }
    }

    private struct Rendered {
        var index: UInt32
        var bitmap: GlyphBitmap?
        var left: Float
        var top: Float
        var advance: Float
    }

    /// A font drawing from the uploaded ``image``.
    public func makeFont(texture: Texture) -> BitmapFont {
        BitmapFont(texture: texture, glyphs: glyphs, lineHeight: lineHeight, baseline: baseline, descent: descent, size: size,
            kerning: kerning, shaper: shaper)
    }

    /// Shapes lines of text with HarfBuzz and places the font's rasterized glyphs.
    public struct Shaper: TextShaper {

        public let font: HarfBuzzFont

        /// Rasterized glyphs by index; shaped glyphs missing from it draw nothing.
        let glyphs: [UInt32: BitmapFont.Glyph]

        public let features: [Feature]

        public func shape(_ line: String) -> [PositionedGlyph] {
            let empty = BitmapFont.Glyph(region: Rect(x: 0, y: 0, width: 0, height: 0), advance: 0)
            return font.shape(line, features: features).glyphs.map { shaped in
                // HarfBuzz offsets run up; label glyph offsets run down.
                PositionedGlyph(glyph: glyphs[shaped.glyph] ?? empty, advance: shaped.xAdvance,
                            offset: Vector2(shaped.xOffset, -shaped.yOffset))
            }
        }
    }
}

public extension BitmapFont {

    /// Rasterizes a face and uploads its atlas with linear filtering.
    static func rasterized(
        path: String,
        faceIndex: Int = 0,
        pixelSize: Float,
        backend: some SpriteRenderBackend
    ) throws -> BitmapFont {
        let font = try RasterizedFont(path: path, faceIndex: faceIndex, pixelSize: pixelSize)
        return font.makeFont(texture: try backend.makeTexture(font.image, filtering: .linear))
    }
}
