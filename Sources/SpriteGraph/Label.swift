//
//  Label.swift
//  SpriteGraph
//

import SpriteCore

/// Node that draws text by batching glyph quads from a ``BitmapFont``, or runs of text in
/// several fonts, sizes and colors with ``attributedText``.
@export(interface)
open class Label: Node {

    /// A span of text drawn in its own font, size and color, like a run of an attributed string.
    nonisolated public struct TextRun: Sendable {

        public var text: String

        public var font: BitmapFont?

        /// Rendered size corresponding to ``BitmapFont/size``.
        public var fontSize: Float

        /// The run's color, multiplied by the label's ``Label/color``.
        public var color: Color

        /// Extra space after each character, in node units.
        public var kern: Float

        /// Where the lines of the run's paragraph sit within the text when the label lays out
        /// several lines as SpriteKit does; `nil` puts them at the left.
        public var alignment: HorizontalAlignment?

        /// Additional space below the lines of the run's paragraph, in node units.
        public var lineSpacing: Float

        public init(_ text: String, font: BitmapFont?, fontSize: Float? = nil, color: Color = .white,
                    kern: Float = 0, alignment: HorizontalAlignment? = nil, lineSpacing: Float = 0) {
            self.text = text
            self.font = font
            self.fontSize = fontSize ?? font?.size ?? 0
            self.color = color
            self.kern = kern
            self.alignment = alignment
            self.lineSpacing = lineSpacing
        }
    }

    nonisolated public enum HorizontalAlignment: Hashable, Sendable {
        case left
        case center
        case right
    }

    nonisolated public enum VerticalAlignment: Hashable, Sendable {
        /// The first line's baseline sits at the node's origin.
        case baseline
        case center
        case top
        case bottom
    }

    public var text: String {
        didSet { if text != oldValue { invalidateLayout() } }
    }

    public var font: BitmapFont? {
        didSet { invalidateLayout() }
    }

    /// Rendered size corresponding to ``BitmapFont/size``.
    public var fontSize: Float {
        didSet { if fontSize != oldValue { invalidateLayout() } }
    }

    /// The text's color, or for ``attributedText`` the color each run's is multiplied by.
    public var color: Color = .white

    /// Runs of text in their own fonts, sizes and colors, drawn in place of ``text``.
    public var attributedText: [TextRun]? {
        didSet { invalidateLayout() }
    }

    public var blendMode: BlendMode = .alpha

    public var horizontalAlignmentMode: HorizontalAlignment = .center {
        didSet { if horizontalAlignmentMode != oldValue { invalidateLayout() } }
    }

    public var verticalAlignmentMode: VerticalAlignment = .baseline {
        didSet { if verticalAlignmentMode != oldValue { invalidateLayout() } }
    }

    /// Wraps lines at word boundaries when greater than zero (in node units).
    public var preferredMaxLayoutWidth: Float = 0 {
        didSet { if preferredMaxLayoutWidth != oldValue { invalidateLayout() } }
    }

    /// Maximum number of lines; `0` means unlimited.
    public var numberOfLines: Int = 0 {
        didSet { if numberOfLines != oldValue { invalidateLayout() } }
    }

    /// Whether text is laid out as SpriteKit's `SKLabelNode` lays it out.
    ///
    /// With one line (a ``numberOfLines`` of 1), alignment uses the drawn glyphs' bounds instead of
    /// advances and line metrics: the glyphs start just right of the origin, end just left of it,
    /// or are centered on it, and center, top and bottom vertical alignment do the same.
    /// Baseline alignment puts the baseline a pixel above the origin. Newlines are dropped and
    /// lines don't wrap.
    ///
    /// With more lines, as measured from SpriteKit, the text is a block two points wider than
    /// its widest line and two points taller than its lines, each a rounded ascent, descent and
    /// line gap tall with its baseline its descent above its bottom. The alignment modes place the block,
    /// baseline alignment as bottom alignment does; lines sit at the block's left unless their
    /// run's ``TextRun/alignment`` says otherwise, and explicit lines aren't limited.
    public var alignsToGlyphBounds = false {
        didSet { if alignsToGlyphBounds != oldValue { invalidateLayout() } }
    }

    /// Additional space between lines, in node units.
    public var lineSpacing: Float = 0 {
        didSet { if lineSpacing != oldValue { invalidateLayout() } }
    }

    /// Positioned glyph quad in the label's coordinate space.
    nonisolated struct PlacedGlyph: Equatable {
        var region: Rect
        var rect: Rect
        /// The index of the run the glyph belongs to.
        var run: Int = 0
    }

    private var cachedLayout: [PlacedGlyph]?

    public init(text: String = "", font: BitmapFont?, fontSize: Float? = nil) {
        self.text = text
        self.font = font
        self.fontSize = fontSize ?? font?.size ?? 0
        super.init()
    }

    // An Embedded app that makes or subclasses labels copies what it reaches into itself, the
    // class's overridable members included, and the copies can't call this module's private
    // layout code. So the bounds stay here, as `draw` does; the layout's internal members are
    // final, out of the class's table; and invalidating the layout is inlined, not emitted in
    // both the app and this module.
    @export(interface)
    open override var localBounds: Rect? {
        let glyphs = layout
        guard var bounds = glyphs.first?.rect else { return nil }
        for glyph in glyphs.dropFirst() {
            bounds = bounds.union(glyph.rect)
        }
        return bounds
    }

    @export(interface)
    open override func draw(in context: inout RenderContext) {
        let runs = self.runs
        for glyph in layout {
            let run = runs[glyph.run]
            guard let font = run.font else { continue }
            context.submit(
                texture: font.texture.subtexture(in: glyph.region),
                size: glyph.rect.size,
                offset: .translation(glyph.rect.origin),
                anchorPoint: .zero,
                color: Color(red: run.color.red * color.red, green: run.color.green * color.green,
                             blue: run.color.blue * color.blue, alpha: run.color.alpha * color.alpha),
                blendMode: blendMode,
                shader: font.shader
            )
        }
    }

    // Final, so it isn't in the vtable an app emits when it makes a label: there, as a dead
    // entry, it would be defined by the app and by this module alike.
    @inline(__always)
    private final func invalidateLayout() {
        cachedLayout = nil
    }

    final var layout: [PlacedGlyph] {
        if let cachedLayout { return cachedLayout }
        let result = makeLayout()
        cachedLayout = result
        return result
    }

    /// The text as runs: ``attributedText``, or ``text`` in the label's font.
    final var runs: [TextRun] {
        attributedText ?? [TextRun(text, font: font, fontSize: fontSize)]
    }

    /// A character and the index of its run.
    nonisolated struct Styled: Equatable {
        var character: Character
        var run: Int
    }

    /// A line's characters, and the run that ends it (its newline's, or its last character's).
    nonisolated struct Line {
        var characters: [Styled]
        var end: Int
    }

    /// Whether the label lays out one line as SpriteKit does.
    private var isSingleSpriteKitLine: Bool { alignsToGlyphBounds && numberOfLines == 1 }

    /// The lines' text, for tests.
    var lineTexts: [String] {
        lines(runs).map { String($0.characters.map { $0.character }) }
    }

    /// Splits text into lines, honoring explicit newlines, word wrap and the line limit.
    final func lines(_ runs: [TextRun]) -> [Line] {
        let styled = runs.enumerated().flatMap { index, run in run.text.map { Styled(character: $0, run: index) } }
        guard let last = styled.last else { return [] }
        if isSingleSpriteKitLine {
            return [Line(characters: styled.filter { $0.character != "\n" }, end: last.run)]
        }
        let maxWidth = preferredMaxLayoutWidth > 0 ? preferredMaxLayoutWidth : .infinity
        var lines = [Line]()
        var paragraph = [Styled]()
        func endParagraph(_ end: Int) {
            // Words keep the space before them, so a wrapped line can drop it.
            var words = [[Styled]]()
            for character in paragraph {
                if character.character == " " || words.isEmpty { words.append([character]) } else { words[words.count - 1].append(character) }
            }
            var line = [Styled]()
            for word in words {
                let candidate = line + word
                if !line.isEmpty, width(of: candidate, runs: runs) > maxWidth {
                    lines.append(Line(characters: line, end: line.last!.run))
                    line = word.first?.character == " " ? Array(word.dropFirst()) : word
                } else {
                    line = candidate
                }
            }
            lines.append(Line(characters: line, end: end))
            paragraph = []
        }
        for character in styled {
            if character.character == "\n" { endParagraph(character.run) } else { paragraph.append(character) }
        }
        endParagraph(styled.last(where: { $0.character != "\n" })?.run ?? last.run)
        if !alignsToGlyphBounds, numberOfLines > 0, lines.count > numberOfLines {
            lines.removeLast(lines.count - numberOfLines)
        }
        return lines
    }

    /// Consecutive characters of one run.
    private func segments(_ characters: [Styled]) -> [(run: Int, characters: [Character])] {
        var segments: [(run: Int, characters: [Character])] = []
        for character in characters {
            if segments.last?.run == character.run {
                segments[segments.count - 1].characters.append(character.character)
            } else {
                segments.append((character.run, [character.character]))
            }
        }
        return segments
    }

    /// Width of a line in node units.
    final func width(of line: [Styled], runs: [TextRun]) -> Float {
        segments(line).reduce(0) { total, segment in
            let run = runs[segment.run]
            guard let font = run.font, font.size > 0 else { return total }
            return total + width(of: segment.characters, font: font) * run.fontSize / font.size
                + run.kern * Float(segment.characters.count)
        }
    }

    /// Width of characters in font pixels.
    final func width(of line: [Character], font: BitmapFont) -> Float {
        if let shaper = font.shaper {
            return shaper.shape(String(line)).reduce(0) { $0 + $1.advance }
        }
        var width: Float = 0
        var previous: Character?
        for character in line {
            if let previous {
                width += font.kerning(previous, character)
            }
            width += font.glyph(for: character)?.advance ?? 0
            previous = character
        }
        return width
    }

    /// A line's glyphs with its baseline at zero and its pen starting at zero, and its metrics.
    nonisolated private struct PlacedLine {
        var glyphs: [PlacedGlyph] = []
        var width: Float = 0
        var ascent: Float = 0
        var descent: Float = 0
        /// The line gap, above the line's ascent.
        var gap: Float = 0
        var height: Float = 0
    }

    private func place(_ line: Line, runs: [TextRun]) -> PlacedLine {
        var placed = PlacedLine()
        // Line metrics come from every run in the line, and the run that ends it.
        for index in Set(line.characters.map { $0.run } + [line.end]) {
            let run = runs[index]
            guard let font = run.font, font.size > 0 else { continue }
            let scale = run.fontSize / font.size
            placed.ascent = max(placed.ascent, font.baseline * scale)
            placed.descent = max(placed.descent, font.descent * scale)
            placed.gap = max(placed.gap, (font.lineHeight - font.baseline - font.descent) * scale)
            placed.height = max(placed.height, font.lineHeight * scale)
        }
        var penX: Float = 0
        for segment in segments(line.characters) {
            let run = runs[segment.run]
            guard let font = run.font, font.size > 0 else { continue }
            let scale = run.fontSize / font.size
            func place(_ glyph: BitmapFont.Glyph, at x: Float, offset: Vector2 = .zero) {
                let glyphTop = font.baseline - glyph.offset.y - offset.y
                placed.glyphs.append(PlacedGlyph(
                    region: glyph.region,
                    rect: Rect(x: x + (glyph.offset.x + offset.x) * scale, y: (glyphTop - glyph.region.height) * scale,
                               width: glyph.region.width * scale, height: glyph.region.height * scale),
                    run: segment.run
                ))
            }
            if let shaper = font.shaper {
                for shaped in shaper.shape(String(segment.characters)) {
                    if !shaped.glyph.region.isEmpty { place(shaped.glyph, at: penX, offset: shaped.offset) }
                    penX += shaped.advance * scale + run.kern
                }
                continue
            }
            var previous: Character?
            for character in segment.characters {
                if let previous {
                    penX += font.kerning(previous, character) * scale
                }
                previous = character
                guard let glyph = font.glyph(for: character) else {
                    penX += run.kern
                    continue
                }
                if !glyph.region.isEmpty, character != " " { place(glyph, at: penX) }
                penX += glyph.advance * scale + run.kern
            }
        }
        placed.width = penX
        return placed
    }

    private func makeLayout() -> [PlacedGlyph] {
        let runs = self.runs
        let lines = lines(runs).map { place($0, runs: runs) }
        guard !lines.isEmpty, lines.contains(where: { !$0.glyphs.isEmpty }) else { return [] }
        if alignsToGlyphBounds, !isSingleSpriteKitLine {
            return layoutBlock(lines, runs: runs)
        }
        var placed = [PlacedGlyph]()
        // Baselines step down by the next line's height.
        var baselines: [Float] = [0]
        for index in lines.indices.dropFirst() {
            baselines.append(baselines[index - 1] - lines[index].height - lineSpacing)
        }
        let top = lines[0].ascent
        let bottom = baselines.last! - lines.last!.descent
        let dy: Float = switch verticalAlignmentMode {
        case .baseline: 0
        case .top: -top
        case .bottom: -bottom
        case .center: -(top + bottom) / 2
        }
        for (line, baseline) in zip(lines, baselines) {
            let dx: Float = switch horizontalAlignmentMode {
            case .left: 0
            case .center: -line.width / 2
            case .right: -line.width
            }
            var glyphs = line.glyphs
            for index in glyphs.indices {
                glyphs[index].rect.origin += Vector2(dx, baseline + dy)
            }
            if alignsToGlyphBounds, let first = glyphs.first {
                // The line's glyphs, not its advances, are aligned to the origin, inset a pixel.
                let bounds = glyphs.dropFirst().reduce(first.rect) { $0.union($1.rect) }
                let shift: Float = switch horizontalAlignmentMode {
                case .left: 1 - bounds.minX
                case .center: -(bounds.minX + bounds.maxX) / 2
                case .right: -1 - bounds.maxX
                }
                for index in glyphs.indices {
                    glyphs[index].rect.origin.x += shift
                }
            }
            placed += glyphs
        }
        if alignsToGlyphBounds, let first = placed.first?.rect {
            let bounds = placed.dropFirst().reduce(first) { $0.union($1.rect) }
            // Offsets measured against SpriteKit, which pads its text image around the glyphs.
            let shift: Float = switch verticalAlignmentMode {
            case .baseline: 1
            case .center: -(bounds.minY + bounds.maxY) / 2
            case .top: -1 - bounds.maxY
            case .bottom: 1 - bounds.minY
            }
            for index in placed.indices {
                placed[index].rect.origin.y += shift
            }
        }
        return placed
    }

    /// SpriteKit's layout of several lines, as one block placed by the alignment modes.
    private func layoutBlock(_ lines: [PlacedLine], runs: [TextRun]) -> [PlacedGlyph] {
        let steps = lines.map { $0.ascent.rounded() + $0.descent.rounded() + $0.gap.rounded() }
        // Space below each line but the last, from its paragraph's style and the label's.
        let sourceLines = self.lines(runs)
        let spacing = sourceLines.map { line in
            (line.characters.first.map { runs[$0.run].lineSpacing } ?? runs[line.end].lineSpacing) + lineSpacing
        }
        let alignments = sourceLines.map { line in runs[line.characters.first?.run ?? line.end].alignment }
        let contentWidth = lines.map { $0.width }.max() ?? 0
        let width = contentWidth.rounded(.up) + 2
        let height = steps.reduce(0, +) + spacing.dropLast().reduce(0, +) + 2
        let left: Float = switch horizontalAlignmentMode {
        case .left: 0
        case .center: -width / 2
        case .right: -width
        }
        let bottom: Float = switch verticalAlignmentMode {
        case .baseline, .bottom: 0
        case .center: -height / 2
        case .top: -height
        }
        var placed = [PlacedGlyph]()
        var lineTop = bottom + height - 1
        for (index, line) in lines.enumerated() {
            let lineBottom = lineTop - steps[index]
            let offset: Float = switch alignments[index] {
            case .right?: contentWidth - line.width
            case .center?: (contentWidth - line.width) / 2
            default: 0
            }
            for var glyph in line.glyphs {
                glyph.rect.origin += Vector2(left + 1 + offset, lineBottom + line.descent)
                placed.append(glyph)
            }
            lineTop = lineBottom - spacing[index]
        }
        return placed
    }
}
