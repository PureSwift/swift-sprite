import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveEmitterTests {
    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresScreenBlending(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/screen-blend." + format)))
        let scene = try #require(archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 1), textureSize: [80, 40])
        }) as? Scene)
        let sprite = try #require(scene.children.first as? Sprite)
        let emitter = try #require(scene.children.last as? ParticleEmitter)
        #expect(sprite.blendMode == .screen && emitter.particleBlendMode == .screen)
        scene.advance(by: .seconds(1))
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.count == 8)
        #expect(frame.batches.allSatisfy { $0.blendMode == .screen })
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func zeroSizeUsesResolvedTextureDimensions(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/emitter-texture-size." + format)))
        let texture = Texture(id: TextureID(rawValue: 7), textureSize: [80, 40])
            .subtexture(inUnitRect: Rect(x: 0.25, y: 0, width: 0.5, height: 1))
        let emitter = try #require(archive.makeNode(textureResolver: { _ in texture }) as? ParticleEmitter)
        #expect(emitter.particleSize == nil)
        let scene = Scene(size: [100, 100])
        scene.addChild(emitter)
        scene.advance(by: .seconds(1))
        let frame = scene.makeFrame(viewportSize: [100, 100])
        #expect(frame.vertices.count == 4)
        let xs = frame.vertices.map(\.position.x)
        let ys = frame.vertices.map(\.position.y)
        #expect(try #require(xs.max()) - #require(xs.min()) == 40)
        #expect(try #require(ys.max()) - #require(ys.min()) == 40)
        #expect(frame.batches.first?.texture == texture.id)
        // A later texture assignment still controls an implicit particle size.
        emitter.particleTexture = Texture(id: TextureID(rawValue: 8), textureSize: [20, 10])
        let changed = scene.makeFrame(viewportSize: [100, 100])
        let changedX = changed.vertices.map(\.position.x)
        #expect(try #require(changedX.max()) - #require(changedX.min()) == 20)
    }

    @MainActor @Test func preservesExplicitAndUntexturedSizes() throws {
        let graph = try graph()
        let texture = Texture(id: TextureID(rawValue: 1), textureSize: [80, 40])
        for size in ["{0, 0}", "{0, 10}", "{10, 0}", "{12, 8}"] {
            let archive = try ArchiveEmitter(["_startSize": .string(size)], graph: graph)
            #expect(archive.makeEmitter(texture: nil).particleSize == archive.size)
            let emitter = archive.makeEmitter(texture: texture)
            #expect(emitter.particleSize == (archive.size == .zero ? nil : archive.size))
        }
    }

    @MainActor @Test func restoresBlendVariance() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/emitter-blend.sks")))
        let emitter = try #require(archive.makeNode() as? ParticleEmitter)
        #expect(emitter.particleColorBlendFactor == 1)
        #expect(emitter.particleColorBlendFactorRange == 1)
        let scene = Scene(size: [100, 100])
        scene.addChild(emitter)
        scene.advance(by: .seconds(1))
        let frame = scene.makeFrame(viewportSize: [100, 100])
        let color = try #require(frame.vertices.first?.color)
        #expect(color.red == 1 && color.alpha == 1)
        #expect((0 ... 0.5).contains(color.green) && color.green == color.blue)
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices == frame.vertices)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresColorKeyframes(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/emitter-colors." + format)))
        let emitter = try #require(archive.makeNode() as? ParticleEmitter)
        let sequence = try #require(emitter.particleColorSequence)
        #expect(sequence.value(at: -1) == .red)
        #expect(sequence.value(at: 2) == Color(white: 0.5, alpha: 0.5))
        let middle = Color(red: 0.75, green: 0.25, blue: 0.25, alpha: 0.75)
        #expect(sequence.value(at: 0.5) == middle)
        let scene = Scene(size: [100, 100])
        scene.addChild(emitter)
        scene.advance(by: .seconds(1))
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices.first?.color == .red)
        scene.advance(by: .seconds(1))
        // Vertex colors are stored premultiplied in bytes, truncated, as SpriteKit draws them.
        let drawn = Color(red: 143 / 255 / 0.75, green: 47 / 255 / 0.75, blue: 47 / 255 / 0.75, alpha: 0.75)
        #expect(scene.makeFrame(viewportSize: [100, 100]).vertices.first?.color == drawn)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresColorRangesSpeedsAndBlendKeyframes(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Emitters/colors." + format)))
        let scene = try #require(archive.makeNode() as? Scene)
        #expect(archive.diagnostics.isEmpty)
        let ranged = try #require(scene.childNode(withName: "ranged") as? ParticleEmitter)
        #expect(ranged.particleColorRedRange == 0.5 && ranged.particleColorGreenRange == 0.25)
        #expect(ranged.particleColorBlueRange == 0.125 && ranged.particleColorAlphaRange == 0.5)
        #expect(ranged.particleColorRedSpeed == 0.25 && ranged.particleColorGreenSpeed == -0.5)
        #expect(ranged.particleColorBlueSpeed == 1 && ranged.particleColorAlphaSpeed == -0.25)
        #expect(ranged.particleColorBlendFactor == 0.5 && ranged.particleColorBlendFactorRange == 0.25)
        #expect(ranged.particleColorBlendFactorSpeed == 0.75 && ranged.particleColorBlendFactorSequence == nil)
        // Z ranges and speeds don't change SpriteKit's drawing, so they're read and ignored.
        #expect(ranged.particleZPosition == 0)

        let keyed = try #require(scene.childNode(withName: "keyed") as? ParticleEmitter)
        let blend = try #require(keyed.particleColorBlendFactorSequence)
        #expect(blend.value(at: 0) == 0 && blend.value(at: 0.5) == 1 && blend.value(at: 1) == 0.25)
        #expect(blend.value(at: 0.75) == 0.625)
        #expect(keyed.particleColorRedRange == 0 && keyed.particleColorBlendFactorSpeed == 0)
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresFieldCategories(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("Emitters/fields." + format)))
        let scene = try #require(archive.makeNode() as? Scene)
        #expect(archive.diagnostics.isEmpty)
        let falling = try #require(scene.childNode(withName: "falling") as? ParticleEmitter)
        let pulled = try #require(scene.childNode(withName: "pulled") as? ParticleEmitter)
        let unmasked = try #require(scene.childNode(withName: "unmasked") as? ParticleEmitter)
        #expect(falling.fieldBitMask.rawValue == 1 && pulled.fieldBitMask.rawValue == 2)
        #expect(unmasked.fieldBitMask == .none)
        for _ in 0 ..< 60 { scene.advance(by: .seconds(1.0 / 60)) }
        // Each particle's center in the scene, emitter by emitter in drawing order (the frame is
        // y-down, so it's turned back over).
        let vertices = scene.makeFrame(viewportSize: [960, 640]).vertices
        var centers: [[Vector2]] = []
        var offset = 0
        for emitter in [falling, pulled, unmasked] {
            centers.append((0 ..< emitter.particleCount).map { index in
                let quad = vertices[(offset + index * 4) ..< (offset + index * 4 + 4)]
                let sum = quad.reduce(Vector2.zero) { $0 + $1.position } / 4
                return [sum.x, 640 - sum.y]
            })
            offset += emitter.particleCount * 4
        }
        #expect(offset == vertices.count && centers.allSatisfy { !$0.isEmpty })
        // Gravity of strength 2 (300 points a second squared) pulls the oldest particle, born
        // 0.05 seconds in, about 135 points down, and the emitter's own acceleration is ignored.
        let lowest = centers[0].map(\.y).min() ?? 0
        #expect(centers[0].allSatisfy { $0.x == 200 && $0.y <= 500 } && abs(lowest - (500 - 150 * 0.95 * 0.95)) < 4)
        // The radial field, of the other category, pulls toward itself on the right.
        #expect(centers[1].allSatisfy { $0.x >= 400 && abs($0.y - 320) < 0.01 } && (centers[1].map(\.x).max() ?? 0) > 410)
        // Without categories, only the emitter's acceleration moves particles: about 23 points up.
        let highest = centers[2].map(\.y).max() ?? 0
        #expect(centers[2].allSatisfy { $0.x == 600 && $0.y >= 100 } && abs(highest - (100 + 25 * 0.95 * 0.95)) < 1)
    }

    @Test func rejectsMalformedColors() throws {
        let graph = try KeyedArchive(ArchivePropertyList.decode(Data(contentsOf: Fixtures.url("SceneArchives/emitter-colors.sks"))))
        let index = try #require(graph.objects.firstIndex { $0.dictionary?["NSRGB"] != nil })
        for changes: [String: PropertyValue] in [
            ["NSRGB": .data(Data("nan 0 0".utf8))],
            ["NSRGB": .data(Data("1 0".utf8))],
            ["NSRGB": .data(Data("1 0 0 2".utf8))],
            ["NSRGB": .data(Data("1 bad 0".utf8))],
            ["NSRGB": .data(Data([0xff]))],
            ["NSRGB": .string("1 0 0")],
            ["NSColorSpace": .number(6)]
        ] {
            var objects = graph.objects
            let fields = try graph.dictionary(.uid(index))
            objects[index] = .dictionary(fields.merging(changes) { _, new in new })
            let modified = try KeyedArchive(.dictionary(["$archiver": .string("NSKeyedArchiver"),
                "$version": .number(100_000), "$top": .dictionary(["root": .uid(graph.rootID)]), "$objects": .array(objects)]))
            #expect(throws: SceneArchiveError.self) {
                try ArchiveEmitter(modified.dictionary(.uid(modified.rootID)), graph: modified)
            }
        }
    }

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresAndSimulatesNativeEmitters(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/emitters." + format)))
        var requests = 0
        let scene = try #require(archive.makeNode(textureResolver: { reference in
            requests += 1
            #expect(reference.imageName == "../SpriteKit/sample.atlas/wide.png")
            return Texture(id: TextureID(rawValue: 8), textureSize: [80, 40])
        }) as? Scene)
        let emitter = try #require(scene.children.first as? ParticleEmitter)
        #expect(requests == 1)
        #expect(emitter.targetNode === scene)
        #expect(emitter.position == [20, 30] && emitter.particlePosition == [3, 4])
        #expect(emitter.particlePositionRange == [10, 20] && emitter.particleSize == [10, 12])
        #expect(emitter.particleBirthRate == 8 && emitter.numParticlesToEmit == 12)
        #expect(emitter.particleLifetime == 4)
        #expect(emitter.particleSpeed == 30 && emitter.particleSpeedRange == 4)
        #expect(emitter.emissionAngle == 0.5 && emitter.emissionAngleRange == 0.2)
        #expect(emitter.acceleration == [2, -3])
        #expect(emitter.particleRotation == 0.3 && emitter.particleRotationRange == 0.1)
        #expect(emitter.particleRotationSpeed == 0.4)
        #expect(emitter.particleScale == 1.5 && emitter.particleScaleRange == 0.5 && emitter.particleScaleSpeed == -0.2)
        #expect(emitter.particleAlpha == 0.7 && emitter.particleAlphaRange == 0.2 && emitter.particleAlphaSpeed == -0.1)
        #expect(emitter.particleColorBlendFactor == 0.5 && emitter.particleBlendMode == .add)
        #expect(emitter.particleZPosition == 2)
        #expect(emitter.particleAlphaSequence?.value(at: 0.5) == 0.5)
        #expect(emitter.particleScaleSequence?.value(at: 0.5) == 1.5)
        #expect(emitter.particleCount == 0)
        scene.advance(by: .seconds(0.5))
        #expect(emitter.particleCount == 4)
        #expect(!scene.makeFrame(viewportSize: [320, 240]).vertices.isEmpty)
        scene.advance(by: .seconds(1))
        #expect(emitter.emittedCount == 12 && emitter.isEmissionFinished)
        scene.advance(by: .seconds(5))
        #expect(emitter.particleCount == 0)
        let other = try #require(archive.makeNode(textureResolver: { _ in
            Texture(id: TextureID(rawValue: 9), textureSize: [80, 40])
        }) as? Scene)
        let fresh = try #require(other.children.first as? ParticleEmitter)
        #expect(fresh.emittedCount == 0 && fresh.targetNode === other)
    }

    @MainActor @Test func missingTextureFails() throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("SceneArchives/emitters.sks")))
        #expect(throws: SceneArchiveError.missingTexture("../SpriteKit/sample.atlas/wide.png")) {
            try archive.makeNode()
        }
    }

    private func graph() throws -> KeyedArchive {
        try KeyedArchive(ArchivePropertyList.decode(Data(contentsOf: Fixtures.url("SceneArchives/emitters.xml"))))
    }

    @Test func rejectsUnsupportedEmitterFeatures() throws {
        let graph = try graph()
        for key in ["_particleColorSequence", "_particleSpeedSequence"] {
            #expect(throws: SceneArchiveError.self) { try ArchiveEmitter([key: .string("unsupported")], graph: graph) }
        }
        // SpriteKit doesn't run particle actions, so an emitter with one loads; the scene notes it.
        #expect(throws: Never.self) { try ArchiveEmitter(["_particleAction": .string("unrun")], graph: graph) }
        for key in ["_emissionDistance", "_emissionDistanceRange"] {
            #expect(throws: SceneArchiveError.self) { try ArchiveEmitter([key: .number(1)], graph: graph) }
        }
    }

    @Test func rejectsMalformedEmitterValues() throws {
        let graph = try graph()
        for fields: [String: PropertyValue] in [["_birthrate": .number(-1)], ["_birthrate": .number(.infinity)],
            ["_startColorBlendVariance": .number(-1)], ["_startColorBlendVariance": .number(.nan)],
            ["_numParticlesToEmit": .number(1.5)], ["_numParticlesToEmit": .number(-1)],
            ["_startSpeedVariance": .number(-1)], ["_startSize": .string("{-1, 3}")],
            ["_startPositionVariance": .string("{nan, 0}")]] {
            #expect(throws: SceneArchiveError.self) { try ArchiveEmitter(fields, graph: graph) }
        }
    }

    @Test func rejectsMalformedAndUnsupportedKeyframes() throws {
        let graph = try graph()
        let id = try #require(graph.objects.firstIndex { $0.dictionary?["$classname"]?.string == "SKKeyframeSequence" })
        let base: [String: PropertyValue] = ["$class": .uid(id), "_times": .array([.number(0), .number(1)]),
            "_values": .array([.number(1), .number(0)])]
        for changes: [String: PropertyValue] in [["_times": .array([])], ["_values": .array([])],
            ["_times": .array([.number(0.5), .number(0.5)])], ["_interpolationMode": .number(4)],
            ["_interpolationMode": .number(0)], ["_repeatMode": .number(3)],
            ["_values": .array([.number(.nan), .number(0)])]] {
            let sequence = base.merging(changes) { _, new in new }
            #expect(throws: SceneArchiveError.self) {
                try ArchiveEmitter(["_particleAlphaSequence": .dictionary(sequence)], graph: graph)
            }
        }
    }

    @Test func keyframeModesAreRestored() throws {
        let graph = try graph()
        let id = try #require(graph.objects.firstIndex { $0.dictionary?["$classname"]?.string == "SKKeyframeSequence" })
        // The archived raw values of SKInterpolationMode and SKRepeatMode.
        // Spline, step and linear sequences from 0 to 1, sampled halfway and at the end.
        for (interpolation, repeating, half, end) in [(2, 2, Float(0.5), Float(0)), (3, 1, 0, 1), (1, 2, 0.5, 0), (2, 1, 0.5, 1)] {
            let sequence: [String: PropertyValue] = ["$class": .uid(id), "_times": .array([.number(0), .number(1)]),
                "_values": .array([.number(0), .number(1)]), "_interpolationMode": .number(Double(interpolation)),
                "_repeatMode": .number(Double(repeating))]
            let emitter = try ArchiveEmitter(["_particleAlphaSequence": .dictionary(sequence)], graph: graph)
            let alpha = try #require(emitter.alphaSequence)
            #expect(alpha.value(at: 0.5) == half && alpha.value(at: 1) == end)
        }
    }

    @MainActor @Test func standaloneEmitterAndInvalidTarget() throws {
        func data(target: Int?) throws -> Data {
            var root: [String: Any] = ["$class": ["CF$UID": 2], "_birthrate": 2, "_lifetime": 5,
                "_startSize": "{4, 4}"]
            if let target { root["_target"] = ["CF$UID": target] }
            return try PropertyListSerialization.data(fromPropertyList: [
                "$archiver": "NSKeyedArchiver", "$version": 100_000,
                "$top": ["root": ["CF$UID": 1]],
                "$objects": ["$null", root, ["$classname": "SKEmitterNode"], ["$class": ["CF$UID": 2]]]
            ], format: .xml, options: 0)
        }
        let emitter = try #require(SpriteKitSceneArchive.decode(data(target: nil)).makeNode() as? ParticleEmitter)
        emitter.advanceSimulationTime(.seconds(0.5))
        #expect(emitter.emittedCount == 1)
        #expect(emitter.targetNode == nil)
        for target in [3, 999] {
            let archive = try data(target: target)
            #expect(throws: SceneArchiveError.self) { try SpriteKitSceneArchive.decode(archive) }
        }
    }
}
