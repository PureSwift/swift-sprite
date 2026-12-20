//
//  TransitionTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// The frames of each transition effect, in viewport pixels with Y down.
@MainActor @Suite struct TransitionTests {

    private let viewport: Vector2 = [200, 100]
    private let outgoing = Texture(id: TextureID(rawValue: 1), textureSize: [200, 100])
    private let incoming = Texture(id: TextureID(rawValue: 2), textureSize: [200, 100])

    /// One drawn quad: its texture and pixel rectangle.
    private struct Quad {
        var texture: UInt32
        var rect: Rect
        var alpha: Float
        var uv: Rect
    }

    private func quads(_ transition: Transition, _ progress: Double, hasOutgoing: Bool = true) -> [Quad] {
        let frame = transition.frame(progress: progress, outgoing: hasOutgoing ? outgoing : nil, incoming: incoming,
                                     viewport: viewport).frame
        return frame.batches.map { batch in
            let vertices = batch.indexRange.map { frame.vertices[Int(frame.indices[$0])] }
            var low = vertices[0].position, high = low
            var uvLow = vertices[0].texCoord, uvHigh = uvLow
            for vertex in vertices {
                low = pointwiseMin(low, vertex.position)
                high = pointwiseMax(high, vertex.position)
                uvLow = pointwiseMin(uvLow, vertex.texCoord)
                uvHigh = pointwiseMax(uvHigh, vertex.texCoord)
            }
            return Quad(texture: batch.texture.rawValue, rect: Rect(origin: low, size: high - low),
                        alpha: vertices[0].color.alpha, uv: Rect(origin: uvLow, size: uvHigh - uvLow))
        }
    }

    private func equal(_ a: Rect, _ b: Rect) -> Bool {
        abs(a.minX - b.minX) < 1e-3 && abs(a.minY - b.minY) < 1e-3 && abs(a.width - b.width) < 1e-3
            && abs(a.height - b.height) < 1e-3
    }

    private var full: Rect { Rect(x: 0, y: 0, width: 200, height: 100) }

    @Test func defaultsPauseBothScenes() {
        // Measured with SKTransition's factories on macOS.
        let transition = Transition.push(.up, duration: 2)
        #expect(transition.pausesIncomingScene && transition.pausesOutgoingScene)
        #expect(transition.duration == 2)
    }

    @Test func crossFadeBlendsTheScenes() {
        let start = quads(.crossFade(duration: 1), 0)
        #expect(start.map(\.texture) == [1, 2] && start[1].alpha == 0)
        let middle = quads(.crossFade(duration: 1), 0.5)
        #expect(middle[0].alpha == 1 && abs(middle[1].alpha - 0.5) < 1e-6)
        #expect(quads(.crossFade(duration: 1), 1)[1].alpha == 1)
    }

    @Test func progressIsClamped() {
        #expect(quads(.crossFade(duration: 1), -3)[1].alpha == 0)
        #expect(quads(.crossFade(duration: 1), 7)[1].alpha == 1)
    }

    @Test func fadeGoesThroughTheColor() {
        let red = Color(red: 1, green: 0, blue: 0)
        let early = quads(.fade(to: red, duration: 1), 0.25)
        #expect(early.map(\.texture) == [1, 0] && abs(early[1].alpha - 0.5) < 1e-6)
        let middle = quads(.fade(to: red, duration: 1), 0.5)
        #expect(middle.map(\.texture) == [2, 0] && abs(middle[1].alpha - 1) < 1e-6)
        let late = quads(.fade(to: red, duration: 1), 0.75)
        #expect(abs(late[1].alpha - 0.5) < 1e-6)
        #expect(quads(.fade(to: red, duration: 1), 1).last?.alpha == 0)
    }

    @Test func flipNarrowsThenWidens() {
        let quarter = quads(.flipHorizontal(duration: 1), 0.25)
        #expect(quarter.count == 1 && quarter[0].texture == 1)
        #expect(abs(quarter[0].rect.width - 200 * 0.70710678) < 1e-2 && abs(quarter[0].rect.midX - 100) < 1e-3)
        let late = quads(.flipHorizontal(duration: 1), 0.75)
        #expect(late[0].texture == 2 && abs(late[0].rect.width - 200 * 0.70710678) < 1e-2)
        #expect(equal(quads(.flipHorizontal(duration: 1), 1)[0].rect, full))
        let vertical = quads(.flipVertical(duration: 1), 0.25)[0]
        #expect(abs(vertical.rect.height - 100 * 0.70710678) < 1e-2 && vertical.rect.width == 200)
    }

    @Test func pushMovesBothScenes() {
        let middle = quads(.push(.left, duration: 1), 0.5)
        #expect(middle.map(\.texture) == [1, 2])
        #expect(equal(middle[0].rect, Rect(x: -100, y: 0, width: 200, height: 100)))
        #expect(equal(middle[1].rect, Rect(x: 100, y: 0, width: 200, height: 100)))
        let up = quads(.push(.up, duration: 1), 0.5)
        #expect(equal(up[1].rect, Rect(x: 0, y: 50, width: 200, height: 100)), "up comes in from below, Y down")
    }

    @Test func revealSlidesTheOutgoingSceneAway() {
        let middle = quads(.reveal(.right, duration: 1), 0.5)
        #expect(middle.map(\.texture) == [2, 1])
        #expect(equal(middle[0].rect, full))
        #expect(equal(middle[1].rect, Rect(x: 100, y: 0, width: 200, height: 100)))
    }

    @Test func moveInSlidesTheIncomingSceneOver() {
        let start = quads(.moveIn(.down, duration: 1), 0)
        #expect(start.map(\.texture) == [1, 2])
        #expect(equal(start[1].rect, Rect(x: 0, y: -100, width: 200, height: 100)))
        #expect(equal(quads(.moveIn(.down, duration: 1), 1)[1].rect, full))
    }

    @Test func doorsOpenSplitTheOutgoingScene() {
        let middle = quads(.doorsOpenHorizontal(duration: 1), 0.5)
        #expect(middle.map(\.texture) == [2, 1, 1])
        #expect(equal(middle[1].rect, Rect(x: -50, y: 0, width: 100, height: 100)))
        #expect(equal(middle[2].rect, Rect(x: 150, y: 0, width: 100, height: 100)))
        #expect(abs(middle[1].uv.maxX - 0.5) < 1e-6 && abs(middle[2].uv.minX - 0.5) < 1e-6)
        let vertical = quads(.doorsOpenVertical(duration: 1), 0.5)
        #expect(equal(vertical[1].rect, Rect(x: 0, y: -25, width: 200, height: 50)))
        #expect(equal(vertical[2].rect, Rect(x: 0, y: 75, width: 200, height: 50)))
    }

    @Test func doorsCloseJoinTheIncomingScene() {
        let start = quads(.doorsCloseHorizontal(duration: 1), 0)
        #expect(start.map(\.texture) == [1, 2, 2])
        #expect(equal(start[1].rect, Rect(x: -100, y: 0, width: 100, height: 100)))
        let end = quads(.doorsCloseVertical(duration: 1), 1)
        #expect(equal(end[1].rect, Rect(x: 0, y: 0, width: 200, height: 50)))
        #expect(equal(end[2].rect, Rect(x: 0, y: 50, width: 200, height: 50)))
    }

    @Test func doorwayGrowsTheIncomingSceneBehindTheDoors() {
        let start = quads(.doorway(duration: 1), 0)
        #expect(start.map(\.texture) == [2, 1, 1])
        #expect(equal(start[0].rect, Rect(x: 50, y: 25, width: 100, height: 50)))
        #expect(equal(quads(.doorway(duration: 1), 1)[0].rect, full))
    }

    @Test func missingOutgoingSceneIsBlack() {
        let result = Transition.crossFade(duration: 1).frame(progress: 0.5, outgoing: nil, incoming: incoming,
                                                             viewport: viewport)
        #expect(result.clearColor == .black)
        #expect(result.frame.batches.count == 1)
        #expect(quads(.push(.left, duration: 1), 0.5, hasOutgoing: false).map(\.texture) == [2])
    }

    @Test func textureRegionsAreRespected() {
        let sheet = Texture(id: TextureID(rawValue: 3), textureSize: [400, 200], region: Rect(x: 0, y: 0, width: 200, height: 100))
        let frame = Transition.crossFade(duration: 1).frame(progress: 1, outgoing: nil, incoming: sheet,
                                                            viewport: viewport).frame
        #expect(frame.vertices.map(\.texCoord.x).max() == 0.5)
    }
}
