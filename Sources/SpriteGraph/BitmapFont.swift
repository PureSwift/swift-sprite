//
//  BitmapFont.swift
//  SpriteGraph
//

import SpriteCore

/// Glyph atlas used by ``Label``, following AngelCode BMFont metrics.
///
/// Fonts may be plain bitmaps or signed distance fields (SDF), which stay sharp
/// at any scale on backends that support ``SpriteShader/distanceField(smoothing:)``.
nonisolated public struct BitmapFont: Sendable {

    nonisolated public struct Glyph: Hashable, Sendable {

        /// Region of the font texture in pixels, origin at the top-left.
        public var region: Rect

        /// Offset of the glyph's top-left from the pen position at the top of the line (Y-down).
        public var offset: Vector2

        /// Horizontal pen advance after drawing this glyph.
        public var advance: Float

        public init(region: Rect, offset: Vector2 = .zero, advance: Float) {
            self.region = region
            self.offset = offset
            self.advance = advance
        }
    }

    nonisolated public struct KerningPair: Hashable, Sendable {
        public var first: Character
        public var second: Character

        public init(_ first: Character, _ second: Character) {
            self.first = first
            self.second = second
        }
    }

    public var texture: Texture

    public var glyphs: [Character: Glyph]

    /// Distance between consecutive baselines, in font pixels.
    public var lineHeight: Float

    /// Distance from the top of a line to its baseline, in font pixels.
    public var baseline: Float

    /// Distance from the baseline to the bottom of the font's lowest glyphs, in font pixels. The
    /// rest of ``lineHeight`` is the font's line gap.
    public var descent: Float

    /// Nominal size in font pixels that corresponds to ``Label/fontSize``.
    public var size: Float

    public var kerning: [KerningPair: Float]

    /// Edge smoothing for SDF fonts, or `nil` for plain bitmap fonts.
    public var distanceFieldSmoothing: Float?

    /// Places a line's glyphs, applying ligatures, kerning and right-to-left ordering. Without
    /// one, labels place a glyph per character from ``glyphs``, adjusted by ``kerning``.
    public var shaper: (any TextShaper)?

    public init(
        texture: Texture,
        glyphs: [Character: Glyph],
        lineHeight: Float,
        baseline: Float,
        descent: Float? = nil,
        size: Float? = nil,
        kerning: [KerningPair: Float] = [:],
        distanceFieldSmoothing: Float? = nil,
        shaper: (any TextShaper)? = nil
    ) {
        self.texture = texture
        self.glyphs = glyphs
        self.lineHeight = lineHeight
        self.baseline = baseline
        self.descent = descent ?? lineHeight - baseline
        self.size = size ?? lineHeight
        self.kerning = kerning
        self.distanceFieldSmoothing = distanceFieldSmoothing
        self.shaper = shaper
    }

    /// Creates a font from a fixed grid of equally sized cells.
    ///
    /// - Parameters:
    ///   - characters: Characters in cell order, left-to-right then top-to-bottom.
    ///   - cellSize: Size of each cell in pixels.
    ///   - advance: Pen advance; defaults to the cell width.
    public static func monospaced(
        texture: Texture,
        characters: String,
        cellSize: Vector2,
        advance: Float? = nil,
        baseline: Float? = nil
    ) -> BitmapFont {
        let columns = max(Int(texture.size.x / cellSize.x), 1)
        var glyphs = [Character: Glyph]()
        for (index, character) in characters.enumerated() {
            let origin = Vector2(Float(index % columns), Float(index / columns)) * cellSize
            glyphs[character] = Glyph(region: Rect(origin: origin, size: cellSize), advance: advance ?? cellSize.x)
        }
        return BitmapFont(texture: texture, glyphs: glyphs, lineHeight: cellSize.y, baseline: baseline ?? cellSize.y)
    }

    /// Glyph for a character, falling back to its uppercase form and then `?`.
    public func glyph(for character: Character) -> Glyph? {
        if let glyph = glyphs[character] { return glyph }
        if let upper = character.uppercased().first, let glyph = glyphs[upper] { return glyph }
        return glyphs["?"]
    }

    public func kerning(_ first: Character, _ second: Character) -> Float {
        kerning[KerningPair(first, second)] ?? 0
    }

    var shader: SpriteShader {
        distanceFieldSmoothing.map { .distanceField(smoothing: $0) } ?? .standard
    }
}

/// Turns a line of text into placed glyphs, as SpriteText's fonts do with HarfBuzz.
nonisolated public protocol TextShaper: Sendable {

    /// The glyphs of a line in visual order, left to right, in font pixels.
    func shape(_ line: String) -> [PositionedGlyph]
}

/// A glyph placed by a ``TextShaper``.
nonisolated public struct PositionedGlyph: Hashable, Sendable {

    /// The glyph's atlas region and its offset from the pen at the top of the line; an empty
    /// region draws nothing.
    public var glyph: BitmapFont.Glyph

    /// How far the pen moves after this glyph, kerning included.
    public var advance: Float

    /// Where the glyph sits relative to the pen, with y down, as marks sit over their bases.
    public var offset: Vector2

    public init(glyph: BitmapFont.Glyph, advance: Float, offset: Vector2 = .zero) {
        self.glyph = glyph
        self.advance = advance
        self.offset = offset
    }
}
