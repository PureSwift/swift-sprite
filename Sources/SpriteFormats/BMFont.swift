//
//  BMFont.swift
//  SpriteFormats
//

import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif
import SpriteCore
import SpriteGraph

/// What's wrong with a BMFont file.
public enum BMFontError: Swift.Error, Equatable, Sendable {

    /// The file isn't a BMFont, or says something it can't mean.
    case invalid(String)

    /// A BMFont feature this reader doesn't draw, such as glyphs packed in
    /// a page's colour channels.
    case unsupported(String)

    /// A page's image isn't beside the file.
    case missingImage(String)
}

/// An [AngelCode BMFont](https://www.angelcode.com/products/bmfont/doc/file_format.html)
/// description, from any of its three formats: text, XML or binary.
public struct BMFontDocument: Equatable, Sendable {

    /// A character's glyph in its page.
    public struct Glyph: Equatable, Sendable {

        /// The character's Unicode scalar.
        public var id: UInt32

        /// The glyph's rectangle in its page, in pixels from the top left.
        public var x: Int, y: Int, width: Int, height: Int

        /// Where the glyph's top left goes, from the pen at the top of the line.
        public var xOffset: Int, yOffset: Int

        /// How far the pen moves after it.
        public var xAdvance: Int

        public var page: Int

        /// The channels the glyph is in: 15 for all four.
        public var channel: Int

        public init(id: UInt32, x: Int, y: Int, width: Int, height: Int, xOffset: Int, yOffset: Int,
                    xAdvance: Int, page: Int = 0, channel: Int = 15) {
            self.id = id
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.xOffset = xOffset
            self.yOffset = yOffset
            self.xAdvance = xAdvance
            self.page = page
            self.channel = channel
        }
    }

    public struct Kerning: Equatable, Sendable {
        public var first: UInt32
        public var second: UInt32
        public var amount: Int

        public init(first: UInt32, second: UInt32, amount: Int) {
            self.first = first
            self.second = second
            self.amount = amount
        }
    }

    public var face: String = ""

    /// The size the font was rendered at. Negative in BMFont when it matched
    /// characters' height rather than cells'.
    public var size: Int = 0

    /// Whether it was rendered smoothed; a font that wasn't is pixel art.
    public var isSmooth: Bool = true

    public var lineHeight: Int = 0

    /// From the top of a line to its baseline.
    public var base: Int = 0

    /// The pages' size.
    public var scaleWidth: Int = 0, scaleHeight: Int = 0

    /// Glyphs packed one to a colour channel, which this reader doesn't draw.
    public var isPacked: Bool = false

    /// The pages' image files, by page.
    public var pages: [String] = []

    public var glyphs: [Glyph] = []

    public var kernings: [Kerning] = []

    public init() {}
}

public enum BMFont {

    /// Reads a description in any of BMFont's formats.
    public static func parse(_ data: Data) throws -> BMFontDocument {
        let bytes = [UInt8](data)
        if bytes.starts(with: Array("BMF".utf8)) {
            return try parseBinary(bytes)
        }
        let text = String(decoding: bytes, as: UTF8.self)
        let start = text.drop { $0 == "\u{FEFF}" || $0.isWhitespace }
        if start.hasPrefix("<") {
            return try parseXML(data)
        }
        if start.hasPrefix("info") || start.hasPrefix("common") {
            return try parseText(text)
        }
        throw BMFontError.invalid("Not a BMFont file")
    }

    /// Reads a font and its pages' images, beside it, into one image.
    public static func decode(at url: URL) throws -> DecodedBMFont {
        let document = try parse(Data(contentsOf: url))
        let directory = url.deletingLastPathComponent()
        var images: [PixelBuffer] = []
        for page in document.pages {
            guard let data = try? Data(contentsOf: directory.appending(path: page)) else {
                throw BMFontError.missingImage(page)
            }
            images.append(try PixelBuffer(png: Array(data)))
        }
        return try DecodedBMFont(document: document, pages: images)
    }

    // MARK: Text

    static func parseText(_ text: String) throws -> BMFontDocument {
        var document = BMFontDocument()
        var pages: [Int: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let tokens = try tokenize(line)
            guard let tag = tokens.first?.key, tokens.first?.value == nil else { continue }
            var values: [String: String] = [:]
            for token in tokens.dropFirst() {
                values[token.key] = token.value ?? ""
            }
            try apply(tag, Attributes(values), to: &document, pages: &pages)
        }
        try finish(&document, pages: pages)
        return document
    }

    /// `tag key=value key="quoted value"`.
    private static func tokenize(_ line: Substring) throws -> [(key: String, value: String?)] {
        var tokens: [(key: String, value: String?)] = []
        var index = line.startIndex
        func skipSpaces() {
            while index < line.endIndex, line[index] == " " || line[index] == "\t" || line[index] == "\r" {
                index = line.index(after: index)
            }
        }
        while true {
            skipSpaces()
            guard index < line.endIndex else { break }
            let keyStart = index
            while index < line.endIndex, line[index] != "=", line[index] != " ", line[index] != "\t" {
                index = line.index(after: index)
            }
            let key = String(line[keyStart ..< index])
            guard index < line.endIndex, line[index] == "=" else {
                tokens.append((key, nil))
                continue
            }
            index = line.index(after: index)
            if index < line.endIndex, line[index] == "\"" {
                index = line.index(after: index)
                let valueStart = index
                while index < line.endIndex, line[index] != "\"" {
                    index = line.index(after: index)
                }
                guard index < line.endIndex else { throw BMFontError.invalid("Unterminated string in \(key)") }
                tokens.append((key, String(line[valueStart ..< index])))
                index = line.index(after: index)
            } else {
                let valueStart = index
                while index < line.endIndex, line[index] != " ", line[index] != "\t", line[index] != "\r" {
                    index = line.index(after: index)
                }
                tokens.append((key, String(line[valueStart ..< index])))
            }
        }
        return tokens
    }

    // MARK: XML

    static func parseXML(_ data: Data) throws -> BMFontDocument {
        let elements = try XMLElements.parse(data)
        guard elements.first?.name == "font" else { throw BMFontError.invalid("Not a BMFont XML file") }
        var document = BMFontDocument()
        var pages: [Int: String] = [:]
        for element in elements.dropFirst() {
            try apply(element.name, Attributes(element.attributes), to: &document, pages: &pages)
        }
        try finish(&document, pages: pages)
        return document
    }

    /// Every element of a document, in order, with its attributes; external
    /// entities are never resolved.
    private final class XMLElements: NSObject, XMLParserDelegate {

        var elements: [(name: String, attributes: [String: String])] = []

        static func parse(_ data: Data) throws -> [(name: String, attributes: [String: String])] {
            let delegate = XMLElements()
            let parser = XMLParser(data: data)
            parser.shouldResolveExternalEntities = false
            parser.delegate = delegate
            guard parser.parse() else {
                throw BMFontError.invalid(parser.parserError?.localizedDescription ?? "Malformed XML")
            }
            return delegate.elements
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName qName: String?, attributes attributeDict: [String: String]) {
            elements.append((elementName, attributeDict))
        }
    }

    // MARK: Text and XML

    /// A tag's values, as text and XML give them.
    private struct Attributes {

        let values: [String: String]

        init(_ values: [String: String]) {
            self.values = values
        }

        func int(_ key: String, _ tag: String, default fallback: Int? = nil) throws -> Int {
            if let value = values[key] {
                guard let number = Int(value) else { throw BMFontError.invalid("\(tag) \(key)=\(value)") }
                return number
            }
            guard let fallback else { throw BMFontError.invalid("\(tag) has no \(key)") }
            return fallback
        }
    }

    private static func apply(_ tag: String, _ values: Attributes, to document: inout BMFontDocument,
                              pages: inout [Int: String]) throws {
        switch tag {
        case "info":
            document.face = values.values["face"] ?? ""
            document.size = try values.int("size", tag, default: 0)
            document.isSmooth = try values.int("smooth", tag, default: 1) != 0
        case "common":
            document.lineHeight = try values.int("lineHeight", tag)
            document.base = try values.int("base", tag)
            document.scaleWidth = try values.int("scaleW", tag, default: 0)
            document.scaleHeight = try values.int("scaleH", tag, default: 0)
            document.isPacked = try values.int("packed", tag, default: 0) != 0
        case "page":
            let id = try values.int("id", tag)
            guard let file = values.values["file"], !file.isEmpty else { throw BMFontError.invalid("page \(id) has no file") }
            pages[id] = file
        case "char":
            let id = try values.int("id", tag)
            // BMFont's glyph for characters it doesn't have is id -1; labels
            // fall back to "?" instead.
            guard id >= 0 else { return }
            guard let scalar = UInt32(exactly: id) else { throw BMFontError.invalid("char id=\(id)") }
            document.glyphs.append(BMFontDocument.Glyph(
                id: scalar,
                x: try values.int("x", tag), y: try values.int("y", tag),
                width: try values.int("width", tag), height: try values.int("height", tag),
                xOffset: try values.int("xoffset", tag, default: 0), yOffset: try values.int("yoffset", tag, default: 0),
                xAdvance: try values.int("xadvance", tag),
                page: try values.int("page", tag, default: 0), channel: try values.int("chnl", tag, default: 15)))
        case "kerning":
            let first = try values.int("first", tag), second = try values.int("second", tag)
            guard let a = UInt32(exactly: first), let b = UInt32(exactly: second) else { return }
            document.kernings.append(BMFontDocument.Kerning(first: a, second: b, amount: try values.int("amount", tag)))
        default:
            break
        }
    }

    private static func finish(_ document: inout BMFontDocument, pages: [Int: String]) throws {
        let count = (pages.keys.max() ?? -1) + 1
        guard pages.count == count else { throw BMFontError.invalid("Pages aren't numbered from 0") }
        document.pages = (0 ..< count).map { pages[$0]! }
        try check(document)
    }

    private static func check(_ document: BMFontDocument) throws {
        guard document.lineHeight > 0 else { throw BMFontError.invalid("No common line, or a line height of 0") }
        guard !document.pages.isEmpty else { throw BMFontError.invalid("No pages") }
        if document.isPacked {
            throw BMFontError.unsupported("glyphs packed in colour channels (packed=1)")
        }
        for glyph in document.glyphs {
            guard glyph.page >= 0, glyph.page < document.pages.count else {
                throw BMFontError.invalid("char \(glyph.id) is on page \(glyph.page)")
            }
            guard glyph.x >= 0, glyph.y >= 0, glyph.width >= 0, glyph.height >= 0 else {
                throw BMFontError.invalid("char \(glyph.id) has a negative rectangle")
            }
        }
    }

    // MARK: Binary

    static func parseBinary(_ bytes: [UInt8]) throws -> BMFontDocument {
        var reader = BinaryReader(bytes)
        _ = try reader.bytes(3)
        let version = try reader.u8()
        guard version == 3 else { throw BMFontError.unsupported("binary version \(version)") }

        var document = BMFontDocument()
        var sawCommon = false
        while !reader.isAtEnd {
            let type = try reader.u8()
            let size = Int(try reader.u32())
            var block = BinaryReader(try reader.bytes(size))
            switch type {
            case 1:
                document.size = Int(try block.i16())
                let bits = try block.u8()
                document.isSmooth = bits & 0x01 != 0
                _ = try block.bytes(11)
                document.face = try block.cString()
            case 2:
                sawCommon = true
                document.lineHeight = Int(try block.u16())
                document.base = Int(try block.u16())
                document.scaleWidth = Int(try block.u16())
                document.scaleHeight = Int(try block.u16())
                _ = try block.u16()
                document.isPacked = try block.u8() & 0x80 != 0
            case 3:
                while !block.isAtEnd {
                    document.pages.append(try block.cString())
                }
            case 4:
                guard size % 20 == 0 else { throw BMFontError.invalid("A chars block of \(size) bytes") }
                for _ in 0 ..< size / 20 {
                    let id = try block.u32()
                    let x = Int(try block.u16()), y = Int(try block.u16())
                    let width = Int(try block.u16()), height = Int(try block.u16())
                    let xOffset = Int(try block.i16()), yOffset = Int(try block.i16())
                    let xAdvance = Int(try block.i16())
                    let page = Int(try block.u8()), channel = Int(try block.u8())
                    guard id != UInt32.max else { continue }
                    document.glyphs.append(BMFontDocument.Glyph(
                        id: id, x: x, y: y, width: width, height: height, xOffset: xOffset, yOffset: yOffset,
                        xAdvance: xAdvance, page: page, channel: channel))
                }
            case 5:
                guard size % 10 == 0 else { throw BMFontError.invalid("A kerning block of \(size) bytes") }
                for _ in 0 ..< size / 10 {
                    document.kernings.append(BMFontDocument.Kerning(
                        first: try block.u32(), second: try block.u32(), amount: Int(try block.i16())))
                }
            default:
                break
            }
        }
        guard sawCommon else { throw BMFontError.invalid("No common block") }
        try check(document)
        return document
    }

    private struct BinaryReader {

        let data: [UInt8]
        var offset = 0

        init(_ data: [UInt8]) {
            self.data = data
        }

        var isAtEnd: Bool { offset >= data.count }

        mutating func bytes(_ count: Int) throws -> [UInt8] {
            guard count >= 0, offset + count <= data.count else { throw BMFontError.invalid("Truncated binary file") }
            defer { offset += count }
            return Array(data[offset ..< offset + count])
        }

        mutating func u8() throws -> UInt8 { try bytes(1)[0] }

        mutating func u16() throws -> UInt16 {
            let b = try bytes(2)
            return UInt16(b[0]) | UInt16(b[1]) << 8
        }

        mutating func i16() throws -> Int16 { Int16(bitPattern: try u16()) }

        mutating func u32() throws -> UInt32 {
            let b = try bytes(4)
            return UInt32(b[0]) | UInt32(b[1]) << 8 | UInt32(b[2]) << 16 | UInt32(b[3]) << 24
        }

        mutating func cString() throws -> String {
            guard let end = data[offset...].firstIndex(of: 0) else { throw BMFontError.invalid("Truncated binary file") }
            defer { offset = end + 1 }
            return String(decoding: data[offset ..< end], as: UTF8.self)
        }
    }
}

/// A BMFont with its glyphs in one image, as ``BitmapFont`` takes them.
public struct DecodedBMFont: Sendable {

    public var document: BMFontDocument

    /// Every glyph's pixels: the font's page if it has one, or its pages'
    /// glyphs repacked.
    public var image: PixelBuffer

    /// Each glyph's rectangle in ``image``, in pixels from the top left, by
    /// Unicode scalar.
    public var regions: [UInt32: Rect]

    /// Linear for smoothed fonts; nearest for pixel fonts (`smooth=0`).
    public var filtering: TextureFiltering {
        document.isSmooth ? .linear : .nearest
    }

    /// Puts the glyphs of `pages`, the document's pages' images in order, in
    /// one image.
    public init(document: BMFontDocument, pages: [PixelBuffer], maxSize: Int = 4096) throws {
        guard pages.count == document.pages.count else {
            throw BMFontError.invalid("\(document.pages.count) pages, \(pages.count) images")
        }
        for glyph in document.glyphs {
            let page = pages[glyph.page]
            guard glyph.x + glyph.width <= page.width, glyph.y + glyph.height <= page.height else {
                throw BMFontError.invalid("char \(glyph.id) is outside page \(glyph.page)")
            }
        }
        self.document = document
        var regions: [UInt32: Rect] = [:]
        if pages.count == 1 {
            image = pages[0]
            for glyph in document.glyphs {
                regions[glyph.id] = Rect(x: Float(glyph.x), y: Float(glyph.y),
                                         width: Float(glyph.width), height: Float(glyph.height))
            }
        } else {
            let drawn = document.glyphs.filter { $0.width > 0 && $0.height > 0 }
            let packer = AtlasPacker(maxWidth: maxSize, maxHeight: maxSize)
            let layout: AtlasPacker.Layout
            do {
                layout = try packer.pack(drawn.map { ($0.width, $0.height) })
            } catch {
                throw BMFontError.unsupported("glyphs that don't fit in one \(maxSize)-pixel image")
            }
            var packed = PixelBuffer(width: layout.width, height: layout.height)
            for (glyph, placement) in zip(drawn, layout.placements) {
                packed.blit(Self.crop(pages[glyph.page], x: glyph.x, y: glyph.y, width: glyph.width, height: glyph.height),
                            x: placement.x, y: placement.y)
                regions[glyph.id] = Rect(x: Float(placement.x), y: Float(placement.y),
                                         width: Float(glyph.width), height: Float(glyph.height))
            }
            for glyph in document.glyphs where regions[glyph.id] == nil {
                regions[glyph.id] = Rect(x: 0, y: 0, width: 0, height: 0)
            }
            image = packed
        }
        self.regions = regions
    }

    private static func crop(_ source: PixelBuffer, x: Int, y: Int, width: Int, height: Int) -> PixelBuffer {
        var pixels: [UInt8] = []
        pixels.reserveCapacity(width * height * 4)
        for row in y ..< y + height {
            let start = (row * source.width + x) * 4
            pixels += source.pixels[start ..< start + width * 4]
        }
        return PixelBuffer(width: width, height: height, pixels: pixels)
    }

    /// The font's glyphs, metrics and kerning, as `Label` draws them.
    public func makeBitmapFont(texture: Texture) -> BitmapFont {
        var glyphs: [Character: BitmapFont.Glyph] = [:]
        for glyph in document.glyphs {
            guard let scalar = Unicode.Scalar(glyph.id), let region = regions[glyph.id] else { continue }
            glyphs[Character(scalar)] = BitmapFont.Glyph(
                region: region,
                offset: Vector2(Float(glyph.xOffset), Float(glyph.yOffset)),
                advance: Float(glyph.xAdvance))
        }
        var kerning: [BitmapFont.KerningPair: Float] = [:]
        for pair in document.kernings {
            guard let first = Unicode.Scalar(pair.first), let second = Unicode.Scalar(pair.second) else { continue }
            kerning[BitmapFont.KerningPair(Character(first), Character(second))] = Float(pair.amount)
        }
        let size = abs(document.size)
        return BitmapFont(
            texture: texture,
            glyphs: glyphs,
            lineHeight: Float(document.lineHeight),
            baseline: Float(document.base),
            size: size > 0 ? Float(size) : nil,
            kerning: kerning)
    }

    /// Uploads the image and returns the font.
    public func makeBitmapFont(backend: some SpriteRenderBackend) throws -> BitmapFont {
        makeBitmapFont(texture: try backend.makeTexture(image, filtering: filtering))
    }
}
