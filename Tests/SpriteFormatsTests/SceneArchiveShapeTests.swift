import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveShapeTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresShapeNodes(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Shapes/shapes." + format)))
        var requested: [String] = []
        let scene = try #require(archive.makeNode(textureResolver: { reference in
            requested.append(reference.imageName)
            return Texture(id: TextureID(rawValue: 1), textureSize: [16, 16])
        }) as? Scene)
        func shape(_ name: String) throws -> ShapeNode { try #require(scene.childNode(withName: name) as? ShapeNode) }
        let panel = try shape("panel")
        // SpriteKit's defaults: bevelled joins, and a miter limit that bevels every miter.
        #expect(panel.lineWidth == 6 && panel.lineJoin == .bevel && panel.lineCap == .butt && panel.miterLimit == 0.5)
        #expect(abs(panel.fillColor.blue - 0.9) < 1e-6 && panel.strokeColor.green > 0.84)
        #expect(panel.path.boundingBox == Rect(x: -80, y: -50, width: 160, height: 100))
        #expect(try shape("disc").strokeColor.alpha == 0)
        // Curves keep their control points.
        #expect(try shape("wave").path.elements.contains { if case .curve = $0 { true } else { false } })
        #expect(try shape("round-round").lineCap == .round && shape("round-round").lineJoin == .round)
        #expect(try shape("square-bevel").lineCap == .square && shape("square-bevel").lineJoin == .bevel)
        #expect(try shape("glow").glowWidth == 8)
        #expect(try !shape("aliased").isAntialiased && shape("panel").isAntialiased)
        #expect(try shape("woven").fillTexture != nil && shape("tinted").strokeTexture != nil)
        #expect(requested.allSatisfy { $0 == "weave" } && !requested.isEmpty)
    }
}
