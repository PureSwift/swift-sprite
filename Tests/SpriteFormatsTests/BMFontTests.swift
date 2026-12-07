//
//  BMFontTests.swift
//  SpriteFormatsTests
//

import Foundation
import Testing
import SpriteCore
@testable import SpriteGraph
@testable import SpriteFormats

/// One small font in BMFont's three formats: two 8×8 pages, "A" on the first
/// and "B" on the second, a space, and a kerning pair.
enum TinyFont {

    static let text = """
        info face="Tiny Font" size=-8 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1
        common lineHeight=10 base=8 scaleW=8 scaleH=8 pages=2 packed=0
        page id=0 file="tiny_0.png"
        page id=1 file="tiny_1.png"
        chars count=4
        char id=-1   x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=0 page=0 chnl=15
        char id=32   x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=3 page=0 chnl=15
        char id=65   x=1 y=2 width=3 height=5 xoffset=0 yoffset=3 xadvance=4 page=0 chnl=15
        char id=66   x=4 y=1 width=3 height=5 xoffset=1 yoffset=3 xadvance=5 page=1 chnl=15
        kernings count=1
        kerning first=65 second=66 amount=-1

        """

    static let xml = """
        <?xml version="1.0"?>
        <font>
          <info face="Tiny Font" size="-8" smooth="0" unicode="1"/>
          <common lineHeight="10" base="8" scaleW="8" scaleH="8" pages="2" packed="0"/>
          <pages>
            <page id="0" file="tiny_0.png"/>
            <page id="1" file="tiny_1.png"/>
          </pages>
          <chars count="3">
            <char id="32" x="0" y="0" width="0" height="0" xoffset="0" yoffset="0" xadvance="3" page="0" chnl="15"/>
            <char id="65" x="1" y="2" width="3" height="5" xoffset="0" yoffset="3" xadvance="4" page="0" chnl="15"/>
            <char id="66" x="4" y="1" width="3" height="5" xoffset="1" yoffset="3" xadvance="5" page="1" chnl="15"/>
          </chars>
          <kernings count="1">
            <kerning first="65" second="66" amount="-1"/>
          </kernings>
        </font>
        """

    /// The binary format, version 3, written out field by field.
    static var binary: [UInt8] {
        func u16(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)] }
        func u32(_ v: Int) -> [UInt8] { u16(v & 0xFFFF) + u16((v >> 16) & 0xFFFF) }
        func block(_ type: UInt8, _ body: [UInt8]) -> [UInt8] { [type] + u32(body.count) + body }
        let info: [UInt8] = u16(-8 & 0xFFFF) // fontSize, as int16
            + [0b0000_0010] // bit field: unicode, not smooth
            + [0] // charSet
            + u16(100) // stretchH
            + [1] // aa
            + [0, 0, 0, 0] // padding
            + [1, 1] // spacing
            + [0] // outline
            + Array("Tiny Font".utf8) + [0]
        let common: [UInt8] = u16(10) + u16(8) + u16(8) + u16(8) + u16(2) + [0] + [0, 0, 0, 0]
        let pages: [UInt8] = Array("tiny_0.png".utf8) + [0] + Array("tiny_1.png".utf8) + [0]
        func char(_ id: Int, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ xo: Int, _ yo: Int, _ xa: Int, _ page: UInt8)
            -> [UInt8] {
            u32(id) + u16(x) + u16(y) + u16(w) + u16(h) + u16(xo & 0xFFFF) + u16(yo & 0xFFFF) + u16(xa & 0xFFFF)
                + [page, 15]
        }
        let chars = char(32, 0, 0, 0, 0, 0, 0, 3, 0) + char(65, 1, 2, 3, 5, 0, 3, 4, 0) + char(66, 4, 1, 3, 5, 1, 3, 5, 1)
        let kerning = u32(65) + u32(66) + u16(-1 & 0xFFFF)
        return Array("BMF".utf8) + [3] + block(1, info) + block(2, common) + block(3, pages) + block(4, chars)
            + block(5, kerning)
    }

    static let red = Color(red: 1, green: 0, blue: 0)
    static let green = Color(red: 0, green: 1, blue: 0)

    /// The pages: "A" red on the first, "B" green on the second, the rest clear.
    static var pages: [PixelBuffer] {
        var first = PixelBuffer(width: 8, height: 8)
        var second = PixelBuffer(width: 8, height: 8)
        for y in 0 ..< 5 {
            for x in 0 ..< 3 {
                first[1 + x, 2 + y] = red
                second[4 + x, 1 + y] = green
            }
        }
        return [first, second]
    }

    /// A directory holding the font in `format` and its pages.
    static func directory(_ name: String, contents: [UInt8]) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appending(path: "BMFontTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(contents).write(to: directory.appending(path: name))
        for (index, page) in pages.enumerated() {
            try Data(PNGEncoder.encode(page)).write(to: directory.appending(path: "tiny_\(index).png"))
        }
        return directory
    }
}

@Suite struct BMFontTests {

    @Test func theThreeFormatsDescribeTheSameFont() throws {
        let text = try BMFont.parse(Data(TinyFont.text.utf8))
        #expect(text.face == "Tiny Font")
        #expect(text.size == -8 && !text.isSmooth)
        #expect(text.lineHeight == 10 && text.base == 8)
        #expect(text.pages == ["tiny_0.png", "tiny_1.png"])
        // The glyph for missing characters (id -1) is left out.
        #expect(text.glyphs.map(\.id) == [32, 65, 66])
        #expect(text.glyphs[2] == BMFontDocument.Glyph(id: 66, x: 4, y: 1, width: 3, height: 5, xOffset: 1, yOffset: 3,
                                                        xAdvance: 5, page: 1, channel: 15))
        #expect(text.kernings == [BMFontDocument.Kerning(first: 65, second: 66, amount: -1)])

        #expect(try BMFont.parse(Data(TinyFont.xml.utf8)) == text)
        #expect(try BMFont.parse(Data(TinyFont.binary)) == text)
    }

    @Test func twoPagesBecomeOneImage() throws {
        let font = try DecodedBMFont(document: BMFont.parse(Data(TinyFont.text.utf8)), pages: TinyFont.pages)
        #expect(font.filtering == .nearest)
        let a = try #require(font.regions[65]), b = try #require(font.regions[66])
        #expect(a.size == Vector2(3, 5) && b.size == Vector2(3, 5))
        #expect(font.regions[32]?.size == .zero)
        // Each glyph's pixels come along, and nothing else's.
        for y in 0 ..< 5 {
            for x in 0 ..< 3 {
                #expect(font.image[Int(a.minX) + x, Int(a.minY) + y] == TinyFont.red)
                #expect(font.image[Int(b.minX) + x, Int(b.minY) + y] == TinyFont.green)
            }
        }
        #expect(!a.intersects(b))
    }

    @Test func onePageIsKeptAsItIs() throws {
        var document = try BMFont.parse(Data(TinyFont.text.utf8))
        document.pages = ["tiny_0.png"]
        document.glyphs.removeAll { $0.page == 1 }
        let font = try DecodedBMFont(document: document, pages: [TinyFont.pages[0]])
        #expect(font.image == TinyFont.pages[0])
        #expect(font.regions[65] == Rect(x: 1, y: 2, width: 3, height: 5))
    }

    @MainActor @Test func labelsPlaceGlyphsWhereTheFontSays() throws {
        let directory = try TinyFont.directory("tiny.fnt", contents: Array(TinyFont.text.utf8))
        let backend = MockBackend()
        let font = try BMFont.decode(at: directory.appending(path: "tiny.fnt")).makeBitmapFont(backend: backend)
        #expect(backend.filters[font.texture.id] == .nearest)
        #expect(font.size == 8 && font.lineHeight == 10 && font.baseline == 8)
        #expect(font.kerning("A", "B") == -1)

        let label = Label(text: "AB", font: font, fontSize: 8)
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .baseline
        let layout = label.layout
        #expect(layout.count == 2)
        // "A" is 3 above its top, so its bottom is on the baseline.
        #expect(layout[0].rect == Rect(x: 0, y: 0, width: 3, height: 5))
        // "B": "A"'s advance of 4, a kerning of -1, and its own offset of 1.
        #expect(layout[1].rect == Rect(x: 4, y: 0, width: 3, height: 5))
    }

    @Test func xmlAndBinaryFilesDecodeBesideTheirPages() throws {
        for (name, contents) in [("tiny.xml", Array(TinyFont.xml.utf8)), ("tiny.bin.fnt", TinyFont.binary)] {
            let directory = try TinyFont.directory(name, contents: contents)
            let font = try BMFont.decode(at: directory.appending(path: name))
            #expect(font.regions.count == 3)
        }
    }

    @Test func aMissingPageFails() throws {
        let directory = try TinyFont.directory("tiny.fnt", contents: Array(TinyFont.text.utf8))
        try FileManager.default.removeItem(at: directory.appending(path: "tiny_1.png"))
        #expect(throws: BMFontError.missingImage("tiny_1.png")) {
            try BMFont.decode(at: directory.appending(path: "tiny.fnt"))
        }
    }

    @Test func packedChannelsAreRefused() {
        let packed = TinyFont.text.replacingOccurrences(of: "packed=0", with: "packed=1")
        #expect(throws: BMFontError.unsupported("glyphs packed in colour channels (packed=1)")) {
            try BMFont.parse(Data(packed.utf8))
        }
    }

    @Test func badFilesFail() {
        #expect(throws: BMFontError.invalid("Truncated binary file")) {
            try BMFont.parse(Data(TinyFont.binary.dropLast(3)))
        }
        #expect(throws: BMFontError.unsupported("binary version 2")) {
            try BMFont.parse(Data(Array("BMF".utf8) + [2]))
        }
        #expect(throws: BMFontError.invalid("Not a BMFont file")) {
            try BMFont.parse(Data("hello".utf8))
        }
        let outside = TinyFont.text.replacingOccurrences(of: "char id=66   x=4", with: "char id=66   x=6")
        #expect(throws: BMFontError.invalid("char 66 is outside page 1")) {
            try DecodedBMFont(document: BMFont.parse(Data(outside.utf8)), pages: TinyFont.pages)
        }
    }
}
