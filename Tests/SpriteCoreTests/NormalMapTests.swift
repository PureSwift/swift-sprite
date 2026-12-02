//
//  NormalMapTests.swift
//  SpriteCoreTests
//

import Testing
@testable import SpriteCore

/// Generated normal maps, against `SKTexture.generatingNormalMap` read back through `cgImage()`.
@Suite struct NormalMapTests {

    private static func bytes(_ hex: String) -> [UInt8] {
        var result: [UInt8] = []
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            result.append(UInt8(hex[index ..< next], radix: 16)!)
            index = next
        }
        return result
    }

    /// A 7×5 image of varied colors, with a transparent pixel and a half-transparent white one.
    private static let image = PixelBuffer(width: 7, height: 5, pixels: bytes(
        "000000ff250d47ff4a1a8eff6f27d5ff94341cffb94163ffde4eaaff"
        + "0b351dff304264ff554fabff7a5cf2ff9f6939ff00000000e983c7ff"
        + "166a3aff3b7781ff6084c8ff85910fffaa9e56ffcfab9dfff4b8e4ff"
        + "219f57ffffffff806bb9e5ff90c62cffb5d373ffdae0baffffed01ff"
        + "2cd474ff51e1bbff76ee02ff9bfb49ffc00890ffe515d7ff0a221eff"))

    @Test func normalMapsMatchSpriteKit() {
        let cases: [((smoothness: Float, contrast: Float)?, String)] = [
        (nil,
         "49ccd5ff28bdc5ff28bdc5ff4ccdd6ff9e85fbff2647c6ff1683c7ff"
          + "5ae9bbff3cdeb4ff40ddb9ff57e2c4ffb7e0bbff0000000020c9a8ff"
          + "47e9aaff52f1a3ff7bf4b2ff57e2c4ff73f5afff59f3a2ff41e4afff"
          + "26cfacff5f808080b2dfc1ff8dc9e6ff5e2ddbff700ab0ff8a05a1ff"
          + "1b8fccff3a46daff8a70fdffea74c3ffc824b2ff9c09a5ffa80a9cff"),
        ((0, 1),
         "7888feff7288fdff7288fdff7988feff7988feff7265fbff7888feff"
          + "7892fdff7292fcff7292fcff798bfeff9b91faff000000005791f7ff"
          + "7892fdff73abf6ff7992fdff798bfeff7292fcff73b1f4ff788bfeff"
          + "5d91f9ff78808080958bfcff7992fdff726cfcff796cfdff7f54f7ff"
          + "7888feff796cfdff7981feff9788fcff9664f9ff8c63fbff9153f5ff"),
        ((0.25, 2),
         "43d5c7ff22c1b7ff22c1b7ff45d6c8ffa787f8ff1f42b9ff0e83b9ff"
          + "58efaeff3ae2a9ff3de2adff54e9b6ffbae6afff000000001dca9fff"
          + "45eca0ff51f39bff7bf8a7ff54e9b6ff73f8a4ff58f59aff3fe7a4ff"
          + "24d1a2ff5e808080b5e5b4ff8fd7daff5922ceff7006a5ff8a0399ff"
          + "1291beff313eccff8e6bfcfff273b5ffca20a7ff9d069cffa80895ff"),
        ((0.5, 0.25),
         "3ae2a9ff1fcca0ff1fcca1ff38ddb0ff3bd0c6ff0c9eadff10b1a7ff"
          + "4ff398ff40eb96ff42ec99ff5ef69fff6cf99fff000000002ede98ff"
          + "4bf293ff4df393ff61f997ff6cf99eff63f79fff3fe99fff22cbaaff"
          + "37e598ff5f80808080f8a6ffafe3bfff9438e7ff7b05a4ff810195ff"
          + "19bdacff14a6b8ffb4b5e5fff56dabffd8299dffb10c94ffa0058fff"),
        ((0.7, 4),
         "55bae8ff4bb9e4ff4eb4e8ff50b1ebff53afedff4dabecff53aceeff"
          + "5acedcff53ccdbff5bcae0ff61c5e5ff64beebff000000005aabf1ff"
          + "5cd4d8ff5ad1d9ff65cfdfff71c6e8ff78b4f3ff6c9cfaff6a82fdff"
          + "5acbdfff6e80808070bbefff8ba1f9ff9978fcff8a52f6ff8436e7ff"
          + "58afeeff63a3f6ff8094fdffa977f7ffb657ebffa73ee5ff9929daff"),
        ((1, 8),
         "44d9c3ff3ad2c3ff37cec5ff38cacaff3bc6d0ff39bed5ff3fb9dcff"
          + "50e6b9ff4ae3baff4ae0bfff4fdcc8ff53d5d2ff000000004db5e7ff"
          + "55e9b7ff53e7b9ff58e4c2ff65ded0ff70cde3ff6badf4ff6878fcff"
          + "54e4bfff6a80808065d7d8ff8abaf0ffa57af9ff9e41eaff8f20d3ff"
          + "51d3d3ff58cadeff82b1f4ffbe7deeffca4ed9ffbc2eccffa71ac1ff"),
        ]
        for (parameters, hex) in cases {
            let map = parameters.map { Self.image.generatingNormalMap(smoothness: $0.smoothness, contrast: $0.contrast) }
                ?? Self.image.generatingNormalMap()
            let expected = Self.bytes(hex)
            #expect(map.width == 7 && map.height == 5)
            for pixel in 0 ..< 35 {
                let alpha = map.pixels[pixel * 4 + 3]
                #expect(alpha == expected[pixel * 4 + 3])
                for channel in 0 ..< 3 {
                    // Reading back through Core Graphics clamps color to alpha.
                    let value = min(map.pixels[pixel * 4 + channel], alpha)
                    #expect(abs(Int(value) - Int(expected[pixel * 4 + channel])) <= 1,
                            "\(String(describing: parameters)) pixel \(pixel) channel \(channel)")
                }
            }
        }
    }

    @Test func flatImagesFaceTheViewer() {
        let flat = PixelBuffer(width: 3, height: 2, fill: Color(red: 0.2, green: 0.6, blue: 0.9))
        for map in [flat.generatingNormalMap(), flat.generatingNormalMap(smoothness: 1, contrast: 10)] {
            #expect(map.pixels == Array(repeating: [127, 127, 255, 255], count: 6).flatMap { $0 })
        }
    }

    @Test func slopesTiltTowardTheLowSide() {
        // Brighter to the right and down the rows: x leans left and y up the rows.
        let ramp = PixelBuffer(width: 3, height: 3, pixels: (0 ..< 9).flatMap { index -> [UInt8] in
            let value = UInt8((index % 3) * 60 + (index / 3) * 30)
            return [value, value, value, 255]
        })
        let center = ramp.generatingNormalMap(smoothness: 0, contrast: 1)[1, 1]
        #expect(center.red < 0.5 && center.green > 0.5 && center.blue > 0.9)
    }

    @Test func transparentPixelsKeepTheirAlpha() {
        var image = PixelBuffer(width: 2, height: 1, fill: .white)
        image[1, 0] = .clear
        let map = image.generatingNormalMap()
        #expect(map.pixels[3] == 255 && map.pixels[7] == 0)
        #expect(Array(map.pixels[4 ..< 7]) == [127, 127, 127])
    }
}
