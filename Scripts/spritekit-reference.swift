//
//  spritekit-reference.swift
//
//  macOS only. Renders SpriteKit scene archives with Apple's SpriteKit and compares
//  screenshots. Built and driven by Scripts/compare-spritekit.py; images resolve
//  through the main bundle, so run the binary from an app bundle whose resources
//  hold the scene's compiled asset catalogs and companion archives.
//
//    spritekit-reference render scene.sks out.png [frames]
//    spritekit-reference compare ours.png reference.png composite.png
//

import Foundation
import SpriteKit
import Metal
import ImageIO
import UniformTypeIdentifiers

let width = 960, height = 640

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fail("Cannot write \(url.path)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fail("Cannot write \(url.path)") }
}

/// Opaque RGBA8 pixels of an image drawn at the comparison size.
func rgba(_ url: URL) -> [UInt8] {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fail("Cannot read \(url.path)") }
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    pixels.withUnsafeMutableBytes { buffer in
        let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    return pixels
}

func image(_ pixels: [UInt8], width: Int, height: Int) -> CGImage {
    CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
        provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
}

/// Decodes app-defined node classes as their nearest SpriteKit superclass, as sprite-viewer does,
/// instead of letting SpriteKit drop them.
final class BaseClassSubstitution: NSObject, NSKeyedUnarchiverDelegate {
    func unarchiver(_ unarchiver: NSKeyedUnarchiver, cannotDecodeObjectOfClassName name: String,
                    originalClasses classNames: [String]) -> AnyClass? {
        classNames.lazy.compactMap { NSClassFromString($0) }.first
    }
}

/// The Scene Editor stores a node's custom class name in its user data, and SpriteKit drops nodes
/// whose class this process doesn't define. Renaming the key keeps them as their SpriteKit class.
func withoutEditorCustomClasses(_ data: Data) throws -> Data {
    var format = PropertyListSerialization.PropertyListFormat.binary
    guard var archive = try PropertyListSerialization.propertyList(from: data, options: .mutableContainersAndLeaves,
              format: &format) as? [String: Any],
          var objects = archive["$objects"] as? [Any] else { return data }
    for index in objects.indices where objects[index] as? String == "_PB_previewSKNodeCustomClassName" {
        objects[index] = "_PB_ignoredCustomClassName"
    }
    archive["$objects"] = objects
    return try PropertyListSerialization.data(fromPropertyList: archive, format: format, options: 0)
}

func render(scene sceneURL: URL, to outputURL: URL, frames: Int) {
    let unarchiver: NSKeyedUnarchiver
    do {
        unarchiver = try NSKeyedUnarchiver(forReadingFrom: withoutEditorCustomClasses(Data(contentsOf: sceneURL)))
    } catch {
        fail("Cannot open \(sceneURL.path): \(error)")
    }
    unarchiver.requiresSecureCoding = false
    let substitution = BaseClassSubstitution()
    unarchiver.delegate = substitution
    let scene: SKScene
    switch unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey) {
    case let archived as SKScene:
        scene = archived
    case let node as SKNode:
        // Like sprite-viewer, show other archived nodes (emitters, sprites) in a viewport-sized scene.
        scene = SKScene(size: CGSize(width: width, height: height))
        scene.addChild(node)
    default:
        fail("Not a node archive: \(sceneURL.path)")
    }
    // Without a view, SKRenderer draws resize-fill scenes at the display's backing scale.
    // A scene resized to the viewport and filled is the same layout at one pixel per point.
    if scene.scaleMode == .resizeFill {
        scene.size = CGSize(width: width, height: height)
        scene.scaleMode = .fill
    }
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
        fail("Metal is unavailable")
    }
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height,
        mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .managed
    guard let target = device.makeTexture(descriptor: descriptor) else { fail("Cannot create render target") }
    let renderer = SKRenderer(device: device)
    renderer.scene = scene
    let background = scene.backgroundColor.usingColorSpace(.sRGB) ?? scene.backgroundColor
    // SpriteKit's first update has no previous time and advances the scene by up to a second.
    // Start the clock with the scene and physics stopped, then match the viewer's 1/60 second steps.
    // (A zero scene speed instead corrupts emitters' particle bounds.) Physics stops after its
    // first step if the clock starts at zero, so it starts later.
    let startTime: TimeInterval = 1000
    let physicsSpeed = scene.physicsWorld.speed
    // Setting isPaused also changes descendants that had the old value, so the warm-up's changes
    // are undone node by node, parents first, before presenting the scene the way SKView does.
    var editorPauses: [(SKNode, Bool)] = []
    func record(_ node: SKNode) {
        editorPauses.append((node, node.isPaused))
        node.children.forEach(record)
    }
    record(scene)
    scene.isPaused = true
    scene.physicsWorld.speed = 0
    renderer.update(atTime: startTime)
    // Physics keeps its own clock, which the paused update doesn't start: a second update at the
    // same time, with the scene running and physics stopped, starts it without a step.
    scene.isPaused = false
    renderer.update(atTime: startTime)
    scene.physicsWorld.speed = physicsSpeed
    for (node, paused) in editorPauses { node.isPaused = paused }
    // SKView unpauses a scene saved paused when presenting it, along with its paused nodes.
    scene.isPaused = false
    for frame in 1 ... frames {
        renderer.update(atTime: startTime + Double(frame) / 60)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: Double(background.redComponent),
            green: Double(background.greenComponent), blue: Double(background.blueComponent), alpha: 1)
        guard let buffer = queue.makeCommandBuffer() else { fail("Cannot create command buffer") }
        renderer.render(withViewport: CGRect(x: 0, y: 0, width: width, height: height), commandBuffer: buffer,
            renderPassDescriptor: pass)
        if frame == frames, let blit = buffer.makeBlitCommandEncoder() {
            blit.synchronize(resource: target)
            blit.endEncoding()
        }
        buffer.commit()
        buffer.waitUntilCompleted()
    }
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    target.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
    writePNG(image(pixels, width: width, height: height), to: outputURL)
}

/// Prints the mean absolute channel difference (0-255) and the percentage of pixels
/// whose largest channel difference exceeds 32, and writes ours | SpriteKit | difference.
func compare(ours oursURL: URL, reference referenceURL: URL, composite compositeURL: URL) {
    let ours = rgba(oursURL), reference = rgba(referenceURL)
    var composite = [UInt8](repeating: 255, count: width * 3 * height * 4)
    var total = 0, differing = 0
    for y in 0 ..< height {
        for x in 0 ..< width {
            let index = (y * width + x) * 4
            var largest = 0
            for channel in 0 ..< 3 {
                let difference = abs(Int(ours[index + channel]) - Int(reference[index + channel]))
                total += difference
                largest = max(largest, difference)
            }
            if largest > 32 { differing += 1 }
            let row = y * width * 3
            for channel in 0 ..< 3 {
                composite[(row + x) * 4 + channel] = ours[index + channel]
                composite[(row + width + x) * 4 + channel] = reference[index + channel]
                composite[(row + 2 * width + x) * 4 + channel] = UInt8(min(255, largest * 2))
            }
        }
    }
    writePNG(image(composite, width: width * 3, height: height), to: compositeURL)
    let mean = Double(total) / Double(width * height * 3)
    print(String(format: "%.2f\t%.2f", mean, Double(differing) * 100 / Double(width * height)))
}

let arguments = CommandLine.arguments
switch arguments.dropFirst().first {
case "render" where arguments.count == 4 || arguments.count == 5:
    render(scene: URL(fileURLWithPath: arguments[2]), to: URL(fileURLWithPath: arguments[3]),
        frames: arguments.count == 5 ? max(1, Int(arguments[4]) ?? 3) : 3)
case "compare" where arguments.count == 5:
    compare(ours: URL(fileURLWithPath: arguments[2]), reference: URL(fileURLWithPath: arguments[3]),
        composite: URL(fileURLWithPath: arguments[4]))
default:
    fail("usage: spritekit-reference render scene.sks out.png [frames] | compare ours.png reference.png composite.png")
}
