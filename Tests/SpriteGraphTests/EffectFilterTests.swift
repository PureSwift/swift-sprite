//
//  EffectFilterTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// Expected colors are what SpriteKit drew for opaque squares of the input colors, in 0-255.
@MainActor @Suite struct EffectFilterTests {

    func filtered(_ filter: EffectFilter, _ input: (Float, Float, Float)) -> [Int] {
        guard case let .color(transform) = filter.imageFilter else { return [] }
        let color = transform.apply(to: Color(red: input.0 / 255, green: input.1 / 255, blue: input.2 / 255, alpha: 1))
        return [color.red, color.green, color.blue].map { Int(($0 * 255).rounded()) }
    }

    func near(_ a: [Int], _ b: [Int]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= 1 }
    }

    @Test func colorFiltersMatchSpriteKit() {
        #expect(near(filtered(.colorInvert, (51, 102, 204)), [204, 153, 51]))
        #expect(near(filtered(.colorControls(saturation: 0), (51, 102, 204)), [99, 99, 99]))
        #expect(near(filtered(.colorControls(saturation: 0), (255, 0, 0)), [54, 54, 54]))
        #expect(near(filtered(.colorControls(saturation: 2), (51, 102, 204)), [3, 105, 255]))
        #expect(near(filtered(.colorControls(brightness: 0.2), (229, 153, 25)), [255, 204, 76]))
        #expect(near(filtered(.colorControls(contrast: 1.5), (51, 102, 204)), [13, 89, 242]))
        // Saturation, then contrast, then brightness.
        #expect(near(filtered(.colorControls(saturation: 0.3, brightness: 0.1, contrast: 1.3), (240, 200, 117)),
            [255, 249, 218]))
        #expect(near(filtered(.exposureAdjust(ev: 1), (51, 102, 204)), [102, 204, 255]))
        #expect(near(filtered(.gammaAdjust(power: 2), (51, 102, 204)), [10, 41, 163]))
        let matrix = EffectFilter.colorMatrix(red: [0, 1, 0, 0], green: [0.5, 0, 0.5, 0], blue: [0, 0, 1, 0],
            bias: [0.1, 0, 0, 0])
        #expect(near(filtered(matrix, (191, 76, 140)), [102, 165, 140]))
    }

    @Test func blursUseHalfTheRadiusAsTheirDeviation() {
        #expect(EffectFilter.gaussianBlur(radius: 10).imageFilter == .gaussianBlur(sigma: 5))
        #expect(EffectFilter.gaussianBlur(radius: 10).reach == 15)
        #expect(EffectFilter.colorInvert.reach == 0)
    }

    @Test func filteredImagesDrawWithTheFilter() {
        let scene = Scene(size: [200, 200])
        scene.anchorPoint = .zero
        let effect = EffectNode()
        effect.addChild({ let sprite = Sprite(color: .red, size: [20, 20]); sprite.position = [100, 100]; return sprite }())
        effect.filter = .gaussianBlur(radius: 4)
        scene.addChild(effect)
        let frame = scene.makeFrame(viewportSize: [200, 200])
        #expect(frame.batches.last?.shader == .filter(.gaussianBlur(sigma: 2)))
        // The image grows by three deviations each way for the blur to spread into.
        let xs = frame.vertices.map(\.position.x)
        #expect(xs.min() == 84 && xs.max() == 116)
        effect.filter = .colorInvert
        let inverted = scene.makeFrame(viewportSize: [200, 200])
        #expect(inverted.vertices.map(\.position.x).min() == 90)
        // A shader takes the place of the filter.
        effect.shader = Shader(source: "void main() { gl_FragColor = SKDefaultShading(); }")
        if case .custom = scene.makeFrame(viewportSize: [200, 200]).batches.last?.shader {} else {
            Issue.record("Expected the custom shader")
        }
    }
}
