import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveTextureTests {

    /// The scene, and each texture reference by the name of the sprite it was resolved for.
    @MainActor func load(_ format: String) throws -> (Scene, [SpriteKitSceneArchive.TextureReference]) {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Textures/textures." + format)))
        #expect(archive.atlasNames == ["sample"])
        var references: [SpriteKitSceneArchive.TextureReference] = []
        let scene = try #require(archive.makeNode(textureResolver: { reference in
            references.append(reference)
            return Texture(id: TextureID(rawValue: UInt32(references.count)), textureSize: [64, 64])
        }) as? Scene)
        return (scene, references)
    }

    func pixel(_ image: PixelBuffer, _ x: Int, _ y: Int) -> [UInt8] {
        Array(image.pixels[(y * image.width + x) * 4 ..< (y * image.width + x) * 4 + 4])
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresImagesTheArchiveHolds(format: String) throws {
        let (scene, references) = try load(format)
        let images = references.compactMap(\.image)
        // The pixelated and smooth sprites share one image; the raw sprite has its own.
        #expect(images.count == 3)
        let picture = try #require(references.first { $0.image?.width == 12 && $0.filtering == .nearest }?.image)
        #expect(picture.height == 8)
        // A half transparent white band along the top, unpremultiplied, and red at the bottom left.
        #expect(pixel(picture, 5, 0) == [255, 255, 255, 128])
        #expect(pixel(picture, 0, 7) == [255, 0, 0, 255])
        #expect(pixel(picture, 11, 3)[2] == 0 && pixel(picture, 11, 3)[0] == 255)
        #expect(references.contains { $0.image == picture && $0.filtering == .linear })
        // Pixel data is given bottom row first; the image runs top first.
        let raw = try #require(references.first { $0.image?.width == 4 }?.image)
        #expect(pixel(raw, 0, 0) == [0, 0, 255, 128] && pixel(raw, 3, 0) == [0, 0, 64, 128])
        #expect(pixel(raw, 0, 1) == [0, 255, 0, 255] && pixel(raw, 3, 1) == [0, 100, 0, 255])
        #expect(references.filter { $0.image != nil }.allSatisfy { $0.imageName.isEmpty && $0.atlasName == nil })
        let sprite = try #require(scene.childNode(withName: "pixelated") as? Sprite)
        #expect(sprite.size == [240, 160] && sprite.texture?.region == Rect(x: 0, y: 0, width: 64, height: 64))
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func takesAtlasEntriesWhole(format: String) throws {
        let (scene, references) = try load(format)
        let entries = references.filter { $0.atlasName != nil }
        #expect(Set(entries.compactMap(\.subtextureName)) == ["corner.png", "tall.png", "wide.png"])
        #expect(entries.allSatisfy { $0.atlasName == "sample" && $0.image == nil })
        // SpriteKit's rect of the trimmed and rotated entries in its page isn't applied again.
        for name in ["corner", "tall", "wide"] {
            let sprite = try #require(scene.childNode(withName: name) as? Sprite)
            #expect(sprite.texture?.region == Rect(x: 0, y: 0, width: 64, height: 64))
        }
        #expect(try #require(scene.childNode(withName: "tall") as? Sprite).size == [48, 192])
    }

    /// A TIFF of the given layout, little-endian, with one strip of pixels.
    func tiff(width: Int, height: Int, samples: Int, photometric: Int, compression: Int = 1,
              extra: Int? = nil, pixels: [UInt8]) -> [UInt8] {
        var tags: [(Int, Int, [Int])] = [(256, 3, [width]), (257, 3, [height]), (258, 3, Array(repeating: 8, count: samples)),
            (259, 3, [compression]), (262, 3, [photometric]), (273, 4, [0]), (277, 3, [samples]),
            (279, 4, [pixels.count])]
        if let extra { tags.append((338, 3, [extra])) }
        func bytes(_ value: Int, _ size: Int) -> [UInt8] { (0 ..< size).map { UInt8((value >> (8 * $0)) & 0xFF) } }
        // Header, directory, then the out-of-line values and the pixels.
        let directorySize = 2 + tags.count * 12 + 4
        var tail: [UInt8] = []
        var directory = bytes(tags.count, 2)
        var stripOffsetEntry = 0
        for (tag, type, values) in tags {
            let size = type == 3 ? 2 : 4
            directory += bytes(tag, 2) + bytes(type, 2) + bytes(values.count, 4)
            if tag == 273 { stripOffsetEntry = directory.count }
            let encoded = values.flatMap { bytes($0, size) }
            if encoded.count <= 4 {
                directory += encoded + Array(repeating: 0, count: 4 - encoded.count)
            } else {
                directory += bytes(8 + directorySize + tail.count, 4)
                tail += encoded
            }
        }
        directory += bytes(0, 4)
        let pixelOffset = 8 + directorySize + tail.count
        directory.replaceSubrange(stripOffsetEntry ..< stripOffsetEntry + 4, with: bytes(pixelOffset, 4))
        return [0x49, 0x49, 0x2A, 0x00] + bytes(8, 4) + directory + tail + pixels
    }

    @Test func decodesOtherTIFFLayouts() throws {
        let gray = try TIFFDecoder.decode(tiff(width: 2, height: 1, samples: 1, photometric: 1, pixels: [0, 200]))
        #expect(gray.pixels == [0, 0, 0, 255, 200, 200, 200, 255])
        let inverted = try TIFFDecoder.decode(tiff(width: 1, height: 1, samples: 1, photometric: 0, pixels: [55]))
        #expect(inverted.pixels == [200, 200, 200, 255])
        let straight = try TIFFDecoder.decode(tiff(width: 1, height: 1, samples: 4, photometric: 2, extra: 2,
            pixels: [200, 100, 50, 128]))
        #expect(straight.pixels == [200, 100, 50, 128])
        let premultiplied = try TIFFDecoder.decode(tiff(width: 1, height: 1, samples: 4, photometric: 2, extra: 1,
            pixels: [100, 50, 25, 128]))
        #expect(premultiplied.pixels == [199, 100, 50, 128])
        let rgb = try TIFFDecoder.decode(tiff(width: 1, height: 1, samples: 3, photometric: 2, pixels: [1, 2, 3]))
        #expect(rgb.pixels == [1, 2, 3, 255])
        #expect(throws: TIFFDecoder.Error.unsupported("Compression")) {
            try TIFFDecoder.decode(tiff(width: 1, height: 1, samples: 3, photometric: 2, compression: 5, pixels: [1, 2, 3]))
        }
        #expect(throws: TIFFDecoder.Error.truncated) {
            try TIFFDecoder.decode(Array(tiff(width: 2, height: 2, samples: 3, photometric: 2, pixels: Array(repeating: 9, count: 12)).dropLast(3)))
        }
        #expect(throws: TIFFDecoder.Error.invalidSignature) { try TIFFDecoder.decode([0x89, 0x50, 0x4E, 0x47]) }
    }
}
