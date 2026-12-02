import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveAttributedTextTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresAttributedLabels(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Labels/attributed." + format)))
        // Fonts are rasterized at the largest size any run uses them at.
        #expect(archive.labelFonts == ["Menlo-Regular": 48, "Helvetica": 34])
        #expect(archive.diagnostics.contains { $0.hasSuffix("attributed text NSUnderline is not drawn.") })
        var requested: [String] = []
        let font = try BitmapFont.debug(backend: MockBackend())
        let scene = try #require(archive.makeNode(fontResolver: { name in
            requested.append(name)
            return font
        }) as? Scene)
        #expect(Set(requested) == ["Menlo-Regular", "Helvetica"])
        func label(_ name: String) throws -> Label { try #require(scene.childNode(withName: name) as? Label) }
        func runs(_ name: String) throws -> [Label.TextRun] { try #require(label(name).attributedText) }

        let mixed = try runs("mixed")
        #expect(mixed.map(\.text) == ["Big", "small", "Mid"])
        #expect(mixed.map(\.fontSize) == [48, 20, 32])
        #expect(mixed[0].color == Color(red: 1, green: 0.5, blue: 0, alpha: 1) && mixed[1].color == Color(red: 0, green: 1, blue: 1, alpha: 1))
        #expect(try label("mixed").numberOfLines == 1 && label("mixed").alignsToGlyphBounds)
        // The underline splits the kerned text into two runs.
        #expect(try runs("kerned").map(\.text) == ["Ke", "rn"] && runs("kerned").allSatisfy { $0.kern == 8 })
        let paragraph = try runs("paragraph")
        #expect(paragraph.map(\.text) == ["Café au lait\nand ", "more"])
        #expect(paragraph.allSatisfy { $0.alignment == .right && $0.lineSpacing == 6 })
        #expect(try label("paragraph").numberOfLines == 0)
        #expect(try runs("stacked").allSatisfy { $0.alignment == .center })
        #expect(try runs("green").first?.alignment == nil)
        // Half blended toward red: the runs keep their color, multiplied by a pale red.
        #expect(try label("tinted").color == Color(red: 1, green: 0.5, blue: 0.5, alpha: 1))
        #expect(try label("mixed").color == .white)
        // A run longer than 127 characters takes two bytes in the archive's run lengths.
        #expect(try runs("long").map(\.text.count) == [200, 1])
    }

    @MainActor @Test func labelsLayOutTheirRuns() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Labels/attributed.sks")))
        let font = try BitmapFont.debug(backend: MockBackend())
        let scene = try #require(archive.makeNode(fontResolver: { _ in font }) as? Scene)
        let frame = scene.makeFrame(viewportSize: [960, 640])
        // The mixed label draws its orange run in orange and its cyan run in cyan.
        #expect(frame.vertices.contains { $0.color == Color(red: 1, green: 0.5, blue: 0, alpha: 1) })
        #expect(frame.vertices.contains { $0.color == Color(red: 0, green: 1, blue: 1, alpha: 1) })
    }
}
