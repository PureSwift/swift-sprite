//
//  ShapeNodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct ShapeNodeTests {

    private func triangleArea(_ frame: SpriteFrame) -> Float {
        var area: Float = 0
        for start in stride(from: 0, to: frame.indices.count, by: 3) {
            let p = (0 ..< 3).map { frame.vertices[Int(frame.indices[start + $0])].position }
            area += abs((p[1].x - p[0].x) * (p[2].y - p[0].y) - (p[1].y - p[0].y) * (p[2].x - p[0].x)) / 2
        }
        return area
    }

    private func frame(of shape: ShapeNode) -> SpriteFrame {
        let scene = Scene(size: [100, 100])
        shape.position = [50, 50]
        scene.addChild(shape)
        return scene.makeFrame(viewportSize: [100, 100])
    }

    @Test func rectangleFillCoversItsArea() {
        let shape = ShapeNode(rectOf: [30, 20])
        shape.fillColor = .red
        shape.lineWidth = 0
        #expect(abs(triangleArea(frame(of: shape)) - 600) < 0.01)
    }

    @Test func defaultFillIsClearSoOnlyTheStrokeDraws() {
        let shape = ShapeNode(rectOf: [30, 20])
        shape.lineWidth = 2
        shape.isAntialiased = false
        let area = triangleArea(frame(of: shape))
        // Perimeter 100 at width 2, with bevel wedges overlapping the strip corners.
        #expect(area > 190 && area < 215)
    }

    @Test func concavePolygonFillsOnlyItsInterior() {
        var path = Path()
        // An L shape of area 3 * 100.
        for (index, point) in [Vector2(0, 0), [20, 0], [20, 10], [10, 10], [10, 20], [0, 20]].enumerated() {
            index == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        let shape = ShapeNode(path: path)
        shape.fillColor = .blue
        shape.lineWidth = 0
        #expect(abs(triangleArea(frame(of: shape)) - 300) < 0.01)
    }

    @Test func circleFillApproximatesPi() {
        let shape = ShapeNode(circleOfRadius: 20)
        shape.fillColor = .green
        shape.lineWidth = 0
        let expected = Float.pi * 400
        #expect(abs(triangleArea(frame(of: shape)) - expected) / expected < 0.01)
    }

    @Test func alphaAccumulatesFromParents() {
        let shape = ShapeNode(rectOf: [10, 10])
        shape.fillColor = .white
        shape.lineWidth = 0
        shape.alpha = 0.5
        #expect(frame(of: shape).vertices.allSatisfy { $0.color.alpha == 0.5 })
    }

    @Test func boundsCoverThePath() throws {
        let shape = ShapeNode(rectOf: [30, 20])
        let bounds = try #require(shape.localBounds)
        #expect(approx(bounds.size, [30, 20]))
    }

    @Test func cropNodeClipsShapes() throws {
        let scene = Scene(size: [100, 100])
        let crop = CropNode()
        crop.position = [50, 50]
        crop.maskNode = Sprite(color: .white, size: [10, 10])
        let shape = ShapeNode(rectOf: [60, 60])
        shape.fillColor = .red
        shape.lineWidth = 0
        crop.addChild(shape)
        scene.addChild(crop)
        let area = triangleArea(scene.makeFrame(viewportSize: [100, 100]))
        #expect(abs(area - 100) < 0.01)
    }

    @Test func fillTexturesSpanThePathsBounds() {
        let texture = Texture(id: TextureID(rawValue: 4), textureSize: [16, 16])
        let shape = ShapeNode(rectOf: [40, 20])
        shape.fillColor = Color(red: 1, green: 0.5, blue: 0.5, alpha: 1)
        shape.fillTexture = texture
        shape.lineWidth = 0
        let frame = frame(of: shape)
        #expect(frame.batches.allSatisfy { $0.texture == texture.id })
        // The lower left corner of the path samples the bottom left of the texture, y down.
        let corner = frame.vertices.first { $0.position == [30, 60] }
        #expect(corner?.texCoord == [0, 1])
        #expect(corner?.color == shape.fillColor)
    }

    @Test func glowsFadeFromThePathAsSpriteKitsDo() {
        var path = Path()
        path.move(to: [0, -20])
        path.addLine(to: [0, 20])
        let shape = ShapeNode(path: path)
        shape.strokeColor = .white
        shape.lineWidth = 3
        shape.glowWidth = 8
        let frame = frame(of: shape)
        let xs = frame.vertices.map(\.position.x)
        // Full color to 0.8 points inside the line's edge, gone 0.4 points past the glow.
        #expect(abs((xs.max() ?? 0) - 59.9) < 1e-3 && abs((xs.min() ?? 0) - 40.1) < 1e-3)
        #expect(frame.vertices.filter { abs($0.position.x - 50.7) < 1e-3 }.allSatisfy { $0.color.alpha == 1 })
        #expect(frame.vertices.filter { abs($0.position.x - 59.9) < 1e-3 }.allSatisfy { $0.color.alpha == 0 })
    }

    @Test func roundCapsReachPastTheEnds() {
        var path = Path()
        path.move(to: [-10, 0])
        path.addLine(to: [10, 0])
        let shape = ShapeNode(path: path)
        shape.lineWidth = 6
        shape.lineCap = .round
        shape.isAntialiased = false
        let xs = frame(of: shape).vertices.map(\.position.x)
        // The caps' arcs reach to within a few hundredths of the line's half width.
        #expect(abs((xs.max() ?? 0) - 63) < 0.2 && abs((xs.min() ?? 0) - 37) < 0.2)
    }

    @Test func antialiasedStrokesFadeAsSpriteKitsDo() {
        // Measured from SpriteKit: whole to 0.8 points inside the edge, gone 0.4 points outside.
        #expect(ShapeNode.antialiasingRamp(lineWidth: 4) == (1.2, 2.4))
        #expect(ShapeNode.antialiasingRamp(lineWidth: 10) == (4.2, 5.4))
        // Thinner strokes are whole only near the path, and reach past their edges.
        for (width, outer) in [(Float(0.25), Float(0.75)), (0.75, 0.75), (1, 0.85), (1.5, 1.225), (1.75, 1.3), (2, 1.4)] {
            let ramp = ShapeNode.antialiasingRamp(lineWidth: width)
            #expect(abs(ramp.outer - outer) < 1e-5 && abs(ramp.inner - max(0.1, width / 2 - 0.8)) < 1e-5)
        }

        var path = Path()
        path.move(to: [0, -20])
        path.addLine(to: [0, 20])
        let shape = ShapeNode(path: path)
        shape.lineWidth = 4
        let frame = frame(of: shape)
        let xs = frame.vertices.map(\.position.x), ys = frame.vertices.map(\.position.y)
        #expect(abs((xs.max() ?? 0) - 52.4) < 1e-4 && abs((xs.min() ?? 0) - 47.6) < 1e-4)
        #expect(frame.vertices.filter { abs($0.position.x - 51.2) < 1e-4 }.allSatisfy { $0.color.alpha == 1 })
        #expect(frame.vertices.filter { abs($0.position.x - 52.4) < 1e-4 }.allSatisfy { $0.color.alpha == 0 })
        // Butt ends are cut off sharply.
        #expect(ys.min() == 30 && ys.max() == 70)
    }

    @Test func antialiasedRoundCapsAndJoinsFade() {
        var path = Path()
        path.move(to: [-10, 0])
        path.addLine(to: [10, 0])
        path.addLine(to: [10, 20])
        let shape = ShapeNode(path: path)
        shape.lineWidth = 6
        shape.lineCap = .round
        shape.lineJoin = .miter
        shape.miterLimit = 10
        let frame = frame(of: shape)
        let outermost = frame.vertices.min { $0.position.x < $1.position.x }
        // The start cap fades out to 3.4 points behind the start.
        #expect(abs((outermost?.position.x ?? 0) - 36.6) < 1e-3 && outermost?.color.alpha == 0)
        // The miter's tip fades out at the corner of the faded sides; frames run y down.
        let tip = frame.vertices.first { abs($0.position.x - 63.4) < 1e-3 && abs($0.position.y - 53.4) < 1e-3 }
        #expect(tip?.color.alpha == 0)
        let whole = frame.vertices.first { abs($0.position.x - 62.2) < 1e-3 && abs($0.position.y - 52.2) < 1e-3 }
        #expect(whole?.color.alpha == 1)
    }

    @Test func aliasedStrokesKeepHardEdges() {
        var path = Path()
        path.move(to: [0, -20])
        path.addLine(to: [0, 20])
        let shape = ShapeNode(path: path)
        shape.lineWidth = 4
        shape.isAntialiased = false
        let xs = frame(of: shape).vertices.map(\.position.x)
        #expect(xs.max() == 52 && xs.min() == 48)
    }

    @Test func strokeTexturesRepeatAlongThePathAsSpriteKitsDo() {
        // A 32 by 16 texture makes tiles twice the line width long.
        let texture = Texture(id: TextureID(rawValue: 5), textureSize: [32, 16])
        var path = Path()
        path.move(to: [-25, 0])
        path.addLine(to: [25, 0])
        let shape = ShapeNode(path: path)
        shape.lineWidth = 10
        shape.strokeTexture = texture
        shape.isAntialiased = false
        let frame = frame(of: shape)
        #expect(frame.batches.allSatisfy { $0.texture == texture.id })
        // Frames run y down: the stroke's right side, y 55 here, is the bottom of the texture.
        for vertex in frame.vertices {
            var u = (vertex.position.x - 25) / 20
            u -= u.rounded(.down)
            let v = (vertex.position.y - 45) / 10
            #expect(abs(vertex.texCoord.x - u) < 1e-4 || abs(vertex.texCoord.x - 1) < 1e-4)
            #expect(abs(vertex.texCoord.y - v) < 1e-4)
        }
        // Split where tiles meet: 50 points of 20-point tiles is three pieces.
        let edges = Set(frame.vertices.map(\.position.x))
        #expect(edges.isSuperset(of: [25, 45, 65, 75]))
    }

    @Test func antialiasedStrokeTexturesFadeWithTheTexturesCorner() {
        let texture = Texture(id: TextureID(rawValue: 5), textureSize: [16, 16])
        var path = Path()
        path.move(to: [-25, 0])
        path.addLine(to: [25, 0])
        let shape = ShapeNode(path: path)
        shape.lineWidth = 10
        shape.strokeTexture = texture
        let frame = frame(of: shape)
        // The whole part spans the texture; the fading parts sample its lower left corner.
        let fading = frame.vertices.filter { $0.color.alpha < 1 }
        #expect(!fading.isEmpty && fading.allSatisfy { $0.texCoord == [0, 1] })
        // The whole part's left edge, 0.8 points inside the line's, is the top of the texture;
        // the fading strips start there too, at the corner.
        let edge = frame.vertices.filter { abs($0.position.y - 45.8) < 1e-4 }
        #expect(edge.contains { abs($0.texCoord.y) < 1e-4 })
        #expect(edge.allSatisfy { abs($0.texCoord.y) < 1e-4 || $0.texCoord == [0, 1] })
    }

    private func shadings(_ frame: SpriteFrame) -> [CustomShading] {
        frame.batches.compactMap { if case let .custom(shading) = $0.shader { shading } else { nil } }
    }

    @Test func fillShadersReadThePathsBoundsAsSpriteKitsDo() throws {
        let shader = Shader(source: "void main() { gl_FragColor = v_color_mix * a_glow; }",
                            attributes: [ShaderProgram.Declaration(name: "a_glow", type: .float)])
        let shape = ShapeNode(rectOf: [40, 20])
        shape.fillColor = Color(red: 1, green: 0.5, blue: 0.25, alpha: 1)
        shape.lineWidth = 0
        shape.fillShader = shader
        shape.setValue(.float(0.5), forAttribute: "a_glow")
        let frame = frame(of: shape)
        let shading = try #require(shadings(frame).first)
        // A fill's path distance is one, and its path length zero, as SpriteKit gives them.
        #expect(shading.pathDistance == (0, 1) && shading.pathLength == 0)
        #expect(shading.attributes == [.float(0.5)])
        // Texture coordinates span the bounds, y down; the shader reads them y up.
        #expect(frame.vertices.first { $0.position == [30, 60] }?.texCoord == [0, 1])
        #expect(frame.vertices.first { $0.position == [70, 40] }?.texCoord == [1, 0])
    }

    @Test func strokeShadersReadTheStrokeAsSpriteKitsDo() throws {
        var path = Path()
        path.move(to: [-25, 0])
        path.addLine(to: [25, 0])
        path.addLine(to: [25, 30])
        let shape = ShapeNode(path: path)
        shape.lineWidth = 10
        shape.isAntialiased = false
        shape.strokeShader = Shader(source: "void main() { gl_FragColor = vec4(v_path_distance / u_path_length); }")
        let frame = frame(of: shape)
        let shading = try #require(shadings(frame).first)
        #expect(shading.pathLength == 80 && shading.pathDistance == (10, 0))
        // Along the stroke a line width at a time, without repeating; across it from its right
        // side, y 55 in the frame, to its left. Texture coordinates run down.
        let end = frame.vertices.filter { abs($0.position.x - 75) < 1e-4 && abs($0.position.y - 55) < 1e-4 }
        #expect(!end.isEmpty && end.allSatisfy { abs($0.texCoord.x - 5) < 1e-4 && abs($0.texCoord.y - 1) < 1e-4 })
        #expect(frame.vertices.contains { abs($0.texCoord.x - 8) < 1e-4 })
    }
}
