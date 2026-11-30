import SDL3Swift
import SpriteCore

/// Batched geometry rendered through PureSwift/SDL's SDL3Swift product.
/// SDL selects the GPU API for the platform.
public final class SDLRenderBackend: SpriteRenderBackend {
    public let window: SDLWindow
    private var textures: [TextureID: SDLTexture] = [:]
    // Retain source pixels to lazily build premultiplied textures for screen blending.
    private var texturePixels: [TextureID: PixelBuffer] = [:]
    private var textureFiltering: [TextureID: TextureFiltering] = [:]
    private var screenTextures: [TextureID: SDLTexture] = [:]
    private var whiteTexture: SDLTexture?
    // Renderers without custom blend modes (SDL's software renderer) draw screen in passes.
    private var supportsScreenBlendMode = true
    private var screenChannelTextures: [TextureID?: [SDLTexture]] = [:]
    private var nextTextureID: UInt32 = 1
    private var vertexBuffer: [SDLRenderer.Vertex] = []
    private var indexBuffer: [Int32] = []

    /// When set, each rendered frame is read back into ``capturedFrame`` before it is presented.
    /// Reading pixels back is slow; enable it only for screenshots.
    public var capturesFrames = false

    /// The most recent frame read back while ``capturesFrames`` is set, as RGBA8 from the render target.
    public private(set) var capturedFrame: PixelBuffer?

    public init(window: SDLWindow) {
        self.window = window
    }

    deinit {
        // Textures must be destroyed before the window releases its renderer.
        screenTextures.removeAll()
        screenChannelTextures.removeAll()
        whiteTexture = nil
        textures.removeAll()
    }

    public var drawableSize: Vector2 { window.drawableSize }

    public func makeTexture(_ pixels: PixelBuffer, filtering: TextureFiltering) throws -> Texture {
        let texture = try SDLTexture(renderer: window.renderer, format: .rgba32, access: .static,
            width: pixels.width, height: pixels.height)
        try texture.setScaleMode(filtering == .nearest ? .nearest : .linear)
        try upload(pixels, to: texture)
        let id = TextureID(rawValue: nextTextureID)
        nextTextureID += 1
        textures[id] = texture
        texturePixels[id] = pixels
        textureFiltering[id] = filtering
        return Texture(id: id, textureSize: pixels.size)
    }

    private func upload(_ pixels: PixelBuffer, to texture: SDLTexture) throws {
        try pixels.pixels.withUnsafeBytes { bytes in
            guard let address = bytes.baseAddress else { return }
            // SDL_UpdateTexture reads this memory; the wrapper currently takes a mutable pointer.
            try texture.update(pixels: UnsafeMutableRawPointer(mutating: address), pitch: pixels.pitch)
        }
    }

    public func updateTexture(_ texture: Texture, with pixels: PixelBuffer) throws {
        guard let sdlTexture = textures[texture.id] else { return }
        guard pixels.size == texture.textureSize else {
            throw SDLError("updateTexture", message: "Pixel dimensions must match the backing texture")
        }
        try upload(pixels, to: sdlTexture)
        texturePixels[texture.id] = pixels
        screenTextures.removeValue(forKey: texture.id)
        screenChannelTextures.removeValue(forKey: texture.id)
    }

    public func destroyTexture(_ texture: Texture) {
        textures.removeValue(forKey: texture.id)
        texturePixels.removeValue(forKey: texture.id)
        textureFiltering.removeValue(forKey: texture.id)
        screenTextures.removeValue(forKey: texture.id)
        screenChannelTextures.removeValue(forKey: texture.id)
    }

    public func render(_ frame: SpriteFrame, clearColor: Color) throws {
        let renderer = window.renderer
        try renderer.setDrawColorFloat(red: clearColor.red, green: clearColor.green,
            blue: clearColor.blue, alpha: clearColor.alpha)
        try renderer.clear()
        vertexBuffer.removeAll(keepingCapacity: true)
        for vertex in frame.vertices {
            vertexBuffer.append(SDLRenderer.Vertex(x: vertex.position.x, y: vertex.position.y,
                color: .init(red: vertex.color.red, green: vertex.color.green,
                    blue: vertex.color.blue, alpha: vertex.color.alpha),
                textureX: vertex.texCoord.x, textureY: vertex.texCoord.y))
        }
        var screenVertices: [SDLRenderer.Vertex]?
        for batch in frame.batches where !batch.indexRange.isEmpty {
            let texture: SDLTexture?
            let vertices: [SDLRenderer.Vertex]
            if batch.blendMode == .screen {
                guard supportsScreenBlendMode else {
                    try drawScreenInPasses(batch, of: frame)
                    continue
                }
                texture = try screenTexture(for: batch.texture)
                do {
                    try texture?.setBlendMode(Self.screenBlendMode)
                } catch {
                    supportsScreenBlendMode = false
                    try drawScreenInPasses(batch, of: frame)
                    continue
                }
                if screenVertices == nil {
                    screenVertices = frame.vertices.map { vertex in
                        let color = vertex.color
                        return SDLRenderer.Vertex(x: vertex.position.x, y: vertex.position.y,
                            color: .init(red: color.red * color.alpha, green: color.green * color.alpha,
                                blue: color.blue * color.alpha, alpha: color.alpha),
                            textureX: vertex.texCoord.x, textureY: vertex.texCoord.y)
                    }
                }
                vertices = screenVertices ?? []
            } else {
                texture = textures[batch.texture]
                let blend = Self.blendMode(batch.blendMode)
                if let texture { try texture.setBlendMode(blend) }
                else { try renderer.setDrawBlendMode(blend) }
                vertices = vertexBuffer
            }
            indexBuffer.removeAll(keepingCapacity: true)
            indexBuffer.append(contentsOf: frame.indices[batch.indexRange].map { Int32(bitPattern: $0) })
            try renderer.drawGeometry(texture: texture, vertices: vertices, indices: indexBuffer)
        }
        if capturesFrames {
            capturedFrame = try Self.pixels(of: renderer.readPixels().converted(to: .rgba32))
        }
        renderer.present()
    }

    private static func pixels(of surface: SDLSurface) throws -> PixelBuffer? {
        let width = surface.width, height = surface.height, pitch = surface.pitch
        return try surface.withUnsafeMutableBytes { base in
            var pixels = [UInt8](repeating: 0, count: width * height * 4)
            pixels.withUnsafeMutableBytes { destination in
                for row in 0 ..< height {
                    destination.baseAddress!.advanced(by: row * width * 4)
                        .copyMemory(from: base.advanced(by: row * pitch), byteCount: width * 4)
                }
            }
            return PixelBuffer(width: width, height: height, pixels: pixels)
        }
    }

    static var screenBlendMode: SDLCustomBlendMode {
        // Premultiplied S + D * (1 - S), with source-over alpha.
        SDLCustomBlendMode(sourceColorFactor: .oneMinusDestinationColor, destinationColorFactor: .one,
            sourceAlphaFactor: .one, destinationAlphaFactor: .oneMinusSourceAlpha)
    }

    /// Screen blending, S + D(1 - S) for premultiplied source S, from the multiply and additive
    /// modes every renderer supports: one multiply pass per color channel scales that channel of
    /// the destination by 1 - S, then an additive pass adds S. Triangles are drawn one at a time,
    /// so overlapping ones compose in order as they would in one pass.
    private func drawScreenInPasses(_ batch: DrawBatch, of frame: SpriteFrame) throws {
        let renderer = window.renderer
        // Multiply gives D(R + 1 - A) for source color R and alpha A. A channel texture holds
        // a(1 - t) in its channel and a elsewhere, with alpha a, for texel color t and alpha a.
        // Drawn with vertex color and alpha both g = c * alpha for that channel of the vertex
        // color c, its channel becomes D(1 - t a g) and the others are left unchanged.
        let channels = try screenChannelTextures(for: textures[batch.texture] == nil ? nil : batch.texture)
        for texture in channels { try texture.setBlendMode([.multiply]) }
        let source = textures[batch.texture]
        if let source { try source.setBlendMode([.additive]) } else { try renderer.setDrawBlendMode([.additive]) }
        let indices = frame.indices[batch.indexRange]
        var triangle = indices.startIndex
        while triangle + 2 < indices.endIndex {
            let corners = (0 ..< 3).map { frame.vertices[Int(indices[triangle + $0])] }
            for (channel, texture) in channels.enumerated() {
                let vertices = corners.map { vertex in
                    let color = vertex.color
                    let gray = [color.red, color.green, color.blue][channel] * color.alpha
                    return SDLRenderer.Vertex(x: vertex.position.x, y: vertex.position.y,
                        color: .init(red: gray, green: gray, blue: gray, alpha: gray),
                        textureX: vertex.texCoord.x, textureY: vertex.texCoord.y)
                }
                try renderer.drawGeometry(texture: texture, vertices: vertices, indices: [0, 1, 2])
            }
            let vertices = corners.map { vertex in
                SDLRenderer.Vertex(x: vertex.position.x, y: vertex.position.y,
                    color: .init(red: vertex.color.red, green: vertex.color.green,
                        blue: vertex.color.blue, alpha: vertex.color.alpha),
                    textureX: vertex.texCoord.x, textureY: vertex.texCoord.y)
            }
            try renderer.drawGeometry(texture: source, vertices: vertices, indices: [0, 1, 2])
            triangle += 3
        }
    }

    /// Red, green and blue channel textures for ``drawScreenInPasses(_:of:)``; `nil` is white.
    private func screenChannelTextures(for id: TextureID?) throws -> [SDLTexture] {
        if let textures = screenChannelTextures[id] { return textures }
        let pixels = id.flatMap { texturePixels[$0] } ?? PixelBuffer(width: 1, height: 1, fill: .white)
        let result = try (0 ..< 3).map { channel in
            let texture = try SDLTexture(renderer: window.renderer, format: .rgba32, access: .static,
                width: pixels.width, height: pixels.height)
            try texture.setScaleMode(id.flatMap { textureFiltering[$0] } == .nearest ? .nearest : .linear)
            try upload(Self.screenChannel(channel, of: pixels), to: texture)
            return texture
        }
        screenChannelTextures[id] = result
        return result
    }

    static func screenChannel(_ channel: Int, of pixels: PixelBuffer) -> PixelBuffer {
        var result = pixels
        for offset in stride(from: 0, to: result.pixels.count, by: 4) {
            let alpha = UInt16(pixels.pixels[offset + 3])
            for index in 0 ..< 3 {
                let value = index == channel ? 255 - UInt16(pixels.pixels[offset + index]) : 255
                result.pixels[offset + index] = UInt8((value * alpha + 127) / 255)
            }
        }
        return result
    }

    static func premultiplied(_ pixels: PixelBuffer) -> PixelBuffer {
        var result = pixels
        for offset in stride(from: 0, to: result.pixels.count, by: 4) {
            let alpha = UInt16(result.pixels[offset + 3])
            for channel in 0..<3 {
                result.pixels[offset + channel] = UInt8((UInt16(result.pixels[offset + channel]) * alpha + 127) / 255)
            }
        }
        return result
    }

    private func screenTexture(for id: TextureID) throws -> SDLTexture {
        if let texture = screenTextures[id] { return texture }
        guard let pixels = texturePixels[id] else {
            if let whiteTexture { return whiteTexture }
            let texture = try SDLTexture(renderer: window.renderer, format: .rgba32, access: .static, width: 1, height: 1)
            try upload(PixelBuffer(width: 1, height: 1, fill: .white), to: texture)
            whiteTexture = texture
            return texture
        }
        let texture = try SDLTexture(renderer: window.renderer, format: .rgba32, access: .static,
            width: pixels.width, height: pixels.height)
        try texture.setScaleMode(textureFiltering[id] == .nearest ? .nearest : .linear)
        try upload(Self.premultiplied(pixels), to: texture)
        screenTextures[id] = texture
        return texture
    }

    private static func blendMode(_ mode: BlendMode) -> BitMaskOptionSet<SDLBlendMode> {
        switch mode {
        case .alpha: [.alpha]
        case .add: [.additive]
        case .multiply: [.multiply]
        case .replace: []
        case .screen: preconditionFailure("Screen uses a custom blend mode")
        }
    }
}
