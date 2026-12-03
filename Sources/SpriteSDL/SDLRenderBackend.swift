import CSDL3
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
    // Render targets for a frame's offscreen layers, reused from frame to frame.
    private var layerTargets: [SDLTexture] = []
    // The same targets, for drawing them with shaders.
    private var layerTargetPointers: [UnsafeMutablePointer<SDL_Texture>] = []
    private var layerTargetSize: Vector2 = .zero
    // Renderers without custom blend modes add into layers without accumulating alpha.
    private var supportsLayerAddBlendMode = true
    // Lit sprites draw through SDL's GPU renderer; elsewhere they draw unlit.
    private var litSpriteShader: LitSpriteShader?
    private var checkedLitSpriteShader = false
    // Shadows draw through SDL's GPU renderer, or OpenGL; elsewhere they aren't drawn.
    private var shadowShader: ShadowShader?
    private var checkedShadowShader = false
    // Effect node filters through SDL's GPU renderer, and the image a blur blurs across into.
    private var filterShader: FilterShader?
    private var checkedFilterShader = false
    private var blurTarget: SDLTexture?
    // Custom shaders, and lighting too, run in SDL's OpenGL renderer.
    private var openGLShading: OpenGLShading?
    private var checkedOpenGLShading = false
    private var nextTextureID: UInt32 = 1
    private var vertexBuffer: [SDLRenderer.Vertex] = []
    private var indexBuffer: [Int32] = []

    /// When set, each rendered frame is read back into ``capturedFrame`` before it is presented.
    /// Reading pixels back is slow; enable it only for screenshots.
    public var capturesFrames = false

    /// The most recent frame read back while ``capturesFrames`` is set, as opaque RGBA8 from the
    /// render target, as the window shows it.
    public private(set) var capturedFrame: PixelBuffer?

    public init(window: SDLWindow) {
        self.window = window
    }

    deinit {
        // Textures must be destroyed before the window releases its renderer.
        screenTextures.removeAll()
        screenChannelTextures.removeAll()
        layerTargets.removeAll()
        layerTargetPointers.removeAll()
        litSpriteShader = nil
        shadowShader = nil
        openGLShading = nil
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
        litSpriteShader?.forget(texture.id)
        openGLShading?.forget(texture.id)
    }

    public func destroyTexture(_ texture: Texture) {
        textures.removeValue(forKey: texture.id)
        texturePixels.removeValue(forKey: texture.id)
        textureFiltering.removeValue(forKey: texture.id)
        screenTextures.removeValue(forKey: texture.id)
        screenChannelTextures.removeValue(forKey: texture.id)
        litSpriteShader?.forget(texture.id)
        openGLShading?.forget(texture.id)
    }

    public func render(_ frame: SpriteFrame, clearColor: Color) throws {
        let renderer = window.renderer
        // Textures stop at their edges, as SpriteKit's do, rather than wrapping where coordinates
        // reach past them, such as a shape's textured stroke.
        if let rawRenderer = window.rawRenderer {
            SDL_SetRenderTextureAddressMode(rawRenderer, SDL_TEXTURE_ADDRESS_CLAMP, SDL_TEXTURE_ADDRESS_CLAMP)
        }
        // Offscreen layers first, each into a transparent render target the size of the window.
        try drawLayers(of: frame, size: drawableSize)
        if !frame.layers.isEmpty { try renderer.setTarget(nil) }
        try renderer.setDrawColorFloat(red: clearColor.red, green: clearColor.green,
            blue: clearColor.blue, alpha: clearColor.alpha)
        try renderer.clear()
        try draw(frame, intoLayer: false)
        if capturesFrames {
            capturedFrame = try Self.pixels(of: renderer.readPixels().converted(to: .rgba32))
        }
        renderer.present()
    }

    /// Draws each of a frame's offscreen layers into a transparent render target of `size`,
    /// leaving the last one as the renderer's target.
    private func drawLayers(of frame: SpriteFrame, size: Vector2) throws {
        let renderer = window.renderer
        if layerTargetSize != size {
            layerTargets.removeAll()
            layerTargetPointers.removeAll()
            blurTarget = nil
            layerTargetSize = size
        }
        for (index, layer) in frame.layers.enumerated() {
            if index == layerTargets.count {
                guard let pointer = window.rawRenderer.flatMap({ SDL_CreateTexture($0, SDL_PIXELFORMAT_ABGR8888,
                          SDL_TEXTUREACCESS_TARGET, Int32(max(1, size.x)), Int32(max(1, size.y))) }) else {
                    throw SDLError("render", message: "Cannot create a layer render target")
                }
                let target = SDLTexture(unsafePointer: pointer)
                try target.setScaleMode(.nearest)
                layerTargets.append(target)
                layerTargetPointers.append(pointer)
            }
            try renderer.setTarget(layerTargets[index])
            try renderer.setDrawColorFloat(red: 0, green: 0, blue: 0, alpha: 0)
            try renderer.clear()
            try draw(layer.frame, intoLayer: true)
        }
    }

    /// Draws the frame as it draws a layer, in premultiplied color over `clearColor`, into a
    /// render target of `size`, then reads it back into a new texture.
    public func makeTexture(rendering frame: SpriteFrame, size: Vector2, clearColor: Color) throws -> Texture {
        let width = Int(size.x.rounded(.up)), height = Int(size.y.rounded(.up))
        guard width > 0, height > 0 else {
            throw SDLError("makeTexture", message: "A rendered texture needs a size of at least one pixel")
        }
        let renderer = window.renderer
        if let rawRenderer = window.rawRenderer {
            SDL_SetRenderTextureAddressMode(rawRenderer, SDL_TEXTURE_ADDRESS_CLAMP, SDL_TEXTURE_ADDRESS_CLAMP)
        }
        let targetSize = Vector2(Float(width), Float(height))
        try drawLayers(of: frame, size: targetSize)
        guard let pointer = window.rawRenderer.flatMap({ SDL_CreateTexture($0, SDL_PIXELFORMAT_ABGR8888,
                  SDL_TEXTUREACCESS_TARGET, Int32(width), Int32(height)) }) else {
            throw SDLError("makeTexture", message: "Cannot create a render target")
        }
        let target = SDLTexture(unsafePointer: pointer)
        // The target stays alive until the renderer no longer draws into it.
        let premultiplied: PixelBuffer? = try withExtendedLifetime(target) {
            defer { try? renderer.setTarget(nil) }
            try renderer.setTarget(target)
            let alpha = max(0, min(1, clearColor.alpha))
            try renderer.setDrawColorFloat(red: clearColor.red * alpha, green: clearColor.green * alpha,
                blue: clearColor.blue * alpha, alpha: alpha)
            try renderer.clear()
            try draw(frame, intoLayer: true)
            return try Self.pixels(of: renderer.readPixels().converted(to: .rgba32), opaque: false)
        }
        guard let premultiplied else {
            throw SDLError("makeTexture", message: "Cannot read the rendered pixels")
        }
        return try makeTexture(Self.unpremultiplied(premultiplied), filtering: .linear)
    }

    /// Straight color from premultiplied pixels.
    static func unpremultiplied(_ pixels: PixelBuffer) -> PixelBuffer {
        var bytes = pixels.pixels
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            let alpha = Int(bytes[offset + 3])
            guard alpha > 0, alpha < 255 else { continue }
            for channel in 0 ..< 3 {
                bytes[offset + channel] = UInt8(min(255, (Int(bytes[offset + channel]) * 255 + alpha / 2) / alpha))
            }
        }
        return PixelBuffer(width: pixels.width, height: pixels.height, pixels: bytes)
    }

    /// The pixels a texture was made or last updated with, including rendered ones.
    func pixels(of texture: Texture) -> PixelBuffer? {
        texturePixels[texture.id]
    }

    /// Draws a frame's batches into the current render target. Layers hold premultiplied
    /// color: drawing into one, additive blending also adds alpha so that what it adds shows,
    /// and drawing one uses premultiplied blending.
    private func draw(_ frame: SpriteFrame, intoLayer: Bool) throws {
        let renderer = window.renderer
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
            if case let .shadow(shadow) = batch.shader {
                try drawShadows(batch, shadow, of: frame, intoLayer: intoLayer)
                continue
            }
            // An effect node's or scene's image drawn with a shader or filter.
            if let layer = batch.texture.layerIndex, Self.shadesImage(batch.shader),
               layerTargetPointers.indices.contains(layer), let shading = openGLShader(),
               shading.drawImage(batch, of: frame, image: layerTargetPointers[layer], imageSize: layerTargetSize,
                   size: intoLayer ? layerTargetSize : drawableSize, intoTexture: intoLayer,
                   pixels: { self.texturePixels[$0] }, filtering: { self.textureFiltering[$0] ?? .linear }) {
                continue
            }
            if let layer = batch.texture.layerIndex, case let .filter(filter) = batch.shader,
               layerTargets.indices.contains(layer), try drawFiltered(batch, filter, layer: layer, of: frame) {
                continue
            }
            if let layer = batch.texture.layerIndex, batch.indexRange.count != 6, layerTargets.indices.contains(layer) {
                // A warped image, drawn as triangles.
                try setLayerBlendMode(layerTargets[layer], batch.blendMode)
                try layerTargets[layer].setColorModulation(red: UInt8(255), green: 255, blue: 255)
                try layerTargets[layer].setAlphaModulation(UInt8(255))
                indexBuffer.removeAll(keepingCapacity: true)
                indexBuffer.append(contentsOf: frame.indices[batch.indexRange].map { Int32(bitPattern: $0) })
                try renderer.drawGeometry(texture: layerTargets[layer], vertices: vertexBuffer, indices: indexBuffer)
                continue
            }
            if let layer = batch.texture.layerIndex {
                // An offscreen layer, already premultiplied, as are the composite's vertex colors.
                // Its quad is a pixel-aligned rectangle, copied rather than drawn as triangles so
                // that renderers without premultiplied triangle blending (software) blend it too.
                guard layerTargets.indices.contains(layer) else { continue }
                let target = layerTargets[layer]
                try setLayerBlendMode(target, batch.blendMode)
                let corners = frame.indices[batch.indexRange].map { frame.vertices[Int($0)] }
                guard let first = corners.first else { continue }
                var low = first, high = first
                for corner in corners {
                    low.position = Vector2(min(low.position.x, corner.position.x), min(low.position.y, corner.position.y))
                    low.texCoord = Vector2(min(low.texCoord.x, corner.texCoord.x), min(low.texCoord.y, corner.texCoord.y))
                    high.position = Vector2(max(high.position.x, corner.position.x), max(high.position.y, corner.position.y))
                    high.texCoord = Vector2(max(high.texCoord.x, corner.texCoord.x), max(high.texCoord.y, corner.texCoord.y))
                }
                let size = layerTargetSize
                let tint = first.color
                func byte(_ value: Float) -> UInt8 { UInt8((max(0, min(1, value)) * 255).rounded()) }
                try target.setColorModulation(red: byte(tint.red), green: byte(tint.green), blue: byte(tint.blue))
                try target.setAlphaModulation(byte(tint.alpha))
                try renderer.copy(target,
                    source: SDL_FRect(x: low.texCoord.x * size.x, y: low.texCoord.y * size.y,
                        w: (high.texCoord.x - low.texCoord.x) * size.x, h: (high.texCoord.y - low.texCoord.y) * size.y),
                    destination: SDL_FRect(x: low.position.x, y: low.position.y,
                        w: high.position.x - low.position.x, h: high.position.y - low.position.y))
                continue
            }
            if OpenGLShading.draws(batch.shader), let shading = openGLShader(),
               shading.draw(batch, of: frame, size: intoLayer ? layerTargetSize : drawableSize, intoTexture: intoLayer,
                   pixels: { self.texturePixels[$0] }, filtering: { self.textureFiltering[$0] ?? .linear }) {
                continue
            }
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
                vertices = vertexBuffer
                if intoLayer, batch.blendMode == .add, supportsLayerAddBlendMode {
                    do {
                        if let texture { try texture.setBlendMode(Self.layerAddBlendMode) }
                        else { try renderer.setDrawBlendMode(Self.layerAddBlendMode) }
                    } catch {
                        supportsLayerAddBlendMode = false
                    }
                }
                if !intoLayer || batch.blendMode != .add || !supportsLayerAddBlendMode {
                    let blend = Self.blendMode(batch.blendMode)
                    if let texture { try texture.setBlendMode(blend) }
                    else { try renderer.setDrawBlendMode(blend) }
                }
            }
            indexBuffer.removeAll(keepingCapacity: true)
            indexBuffer.append(contentsOf: frame.indices[batch.indexRange].map { Int32(bitPattern: $0) })
            var lit = false
            if case let .lit(lighting) = batch.shader, let shader = litShader() {
                lit = shader.begin(lighting) { self.texturePixels[$0] }
            }
            try renderer.drawGeometry(texture: texture, vertices: vertices, indices: indexBuffer)
            if lit { litSpriteShader?.end() }
        }
    }

    /// Whether a shader draws an effect node's or scene's image rather than a sprite.
    static func shadesImage(_ shader: SpriteShader) -> Bool {
        switch shader {
        case .custom, .filter: true
        default: false
        }
    }

    /// Sets the blending of a layer drawn onto the current target: layers hold premultiplied color.
    private func setLayerBlendMode(_ layer: SDLTexture, _ mode: BlendMode) throws {
        switch mode {
        case .screen:
            do {
                try layer.setBlendMode(Self.screenBlendMode)
            } catch {
                // Without custom blend modes, screen is approximated by addition.
                try layer.setBlendMode([.additivePremultiplied])
            }
        case .alpha: try layer.setBlendMode([.alphaPremultiplied])
        case .add: try layer.setBlendMode([.additivePremultiplied])
        case .multiply: try layer.setBlendMode([.multiply])
        case .replace: try layer.setBlendMode([])
        }
    }

    /// Draws an effect node's image through its filter with SDL's GPU renderer: a blur blurs the
    /// image across into another target, then draws that blurred down. Returns `false`, having
    /// drawn nothing, if the renderer can't run the filter.
    private func drawFiltered(_ batch: DrawBatch, _ filter: ImageFilter, layer: Int, of frame: SpriteFrame) throws -> Bool {
        if !checkedFilterShader {
            checkedFilterShader = true
            filterShader = window.rawRenderer.flatMap(FilterShader.init(renderer:))
        }
        guard let shader = filterShader, let rawRenderer = window.rawRenderer else { return false }
        let renderer = window.renderer
        let size = layerTargetSize
        var source = layerTargets[layer]
        indexBuffer.removeAll(keepingCapacity: true)
        indexBuffer.append(contentsOf: frame.indices[batch.indexRange].map { Int32(bitPattern: $0) })
        if case .gaussianBlur = filter {
            if blurTarget == nil {
                guard let pointer = SDL_CreateTexture(rawRenderer, SDL_PIXELFORMAT_ABGR8888, SDL_TEXTUREACCESS_TARGET,
                                                      Int32(max(1, size.x)), Int32(max(1, size.y))) else { return false }
                let texture = SDLTexture(unsafePointer: pointer)
                try texture.setScaleMode(.nearest)
                blurTarget = texture
            }
            guard let blurTarget else { return false }
            let target = SDL_GetRenderTarget(rawRenderer)
            try renderer.setTarget(blurTarget)
            try renderer.setDrawColorFloat(red: 0, green: 0, blue: 0, alpha: 0)
            try renderer.clear()
            // The image's pixels in the layer, blurred across to the same pixels.
            let across = vertexBuffer.map { vertex in
                SDLRenderer.Vertex(x: vertex.textureX * size.x, y: vertex.textureY * size.y,
                    color: .init(red: 1, green: 1, blue: 1, alpha: 1), textureX: vertex.textureX, textureY: vertex.textureY)
            }
            try source.setBlendMode([])
            try source.setColorModulation(red: UInt8(255), green: 255, blue: 255)
            try source.setAlphaModulation(UInt8(255))
            if shader.begin(filter, alongY: false, textureSize: size) {
                try renderer.drawGeometry(texture: source, vertices: across, indices: indexBuffer)
                shader.end()
            }
            SDL_SetRenderTarget(rawRenderer, target)
            source = blurTarget
        }
        try setLayerBlendMode(source, batch.blendMode)
        try source.setColorModulation(red: UInt8(255), green: 255, blue: 255)
        try source.setAlphaModulation(UInt8(255))
        guard shader.begin(filter, alongY: true, textureSize: size) else { return false }
        defer { shader.end() }
        try renderer.drawGeometry(texture: source, vertices: vertexBuffer, indices: indexBuffer)
        return true
    }

    /// Draws a light's shadows from the layer of casters the batch is textured with, if the
    /// renderer runs shaders.
    private func drawShadows(_ batch: DrawBatch, _ shadow: ShadowCasting, of frame: SpriteFrame, intoLayer: Bool) throws {
        guard let layer = batch.texture.layerIndex, layerTargets.indices.contains(layer) else { return }
        let size = intoLayer ? layerTargetSize : drawableSize
        if let shading = openGLShader() {
            _ = shading.drawShadows(batch, of: frame, casters: layerTargetPointers[layer], size: size, intoTexture: intoLayer)
            return
        }
        if !checkedShadowShader {
            checkedShadowShader = true
            shadowShader = window.rawRenderer.flatMap(ShadowShader.init(renderer:))
        }
        guard let shader = shadowShader, shader.begin(shadow, size: size) else { return }
        defer { shader.end() }
        let casters = layerTargets[layer]
        // Casters' edges are found between pixels, where coverage crosses a half.
        try casters.setScaleMode(.linear)
        defer { try? casters.setScaleMode(.nearest) }
        try casters.setBlendMode([.alpha])
        try casters.setColorModulation(red: UInt8(255), green: 255, blue: 255)
        try casters.setAlphaModulation(UInt8(255))
        indexBuffer.removeAll(keepingCapacity: true)
        indexBuffer.append(contentsOf: frame.indices[batch.indexRange].map { Int32(bitPattern: $0) })
        try window.renderer.drawGeometry(texture: casters, vertices: vertexBuffer, indices: indexBuffer)
    }

    /// The lit sprite shader, made the first time a lit sprite draws, if the renderer runs it.
    private func litShader() -> LitSpriteShader? {
        if !checkedLitSpriteShader {
            checkedLitSpriteShader = true
            litSpriteShader = window.rawRenderer.flatMap(LitSpriteShader.init(renderer:))
        }
        return litSpriteShader
    }

    /// Custom shaders and lighting in SDL's OpenGL renderer, made the first time a sprite
    /// draws with either, if the renderer is that one.
    private func openGLShader() -> OpenGLShading? {
        if !checkedOpenGLShading {
            checkedOpenGLShading = true
            openGLShading = window.rawRenderer.flatMap(OpenGLShading.init(renderer:))
        }
        return openGLShading
    }

    /// Additive color, as `.additive`, that also adds alpha, for drawing into a transparent layer.
    static var layerAddBlendMode: SDLCustomBlendMode {
        SDLCustomBlendMode(sourceColorFactor: .sourceAlpha, destinationColorFactor: .one,
            sourceAlphaFactor: .one, destinationAlphaFactor: .one)
    }

    private static func pixels(of surface: SDLSurface, opaque: Bool = true) throws -> PixelBuffer? {
        let width = surface.width, height = surface.height, pitch = surface.pitch
        return try surface.withUnsafeMutableBytes { base in
            var pixels = [UInt8](repeating: 0, count: width * height * 4)
            pixels.withUnsafeMutableBytes { destination in
                for row in 0 ..< height {
                    destination.baseAddress!.advanced(by: row * width * 4)
                        .copyMemory(from: base.advanced(by: row * pitch), byteCount: width * 4)
                }
            }
            // A window shows its pixels opaque, whatever alpha blending left in them.
            if opaque {
                for offset in stride(from: 3, to: pixels.count, by: 4) { pixels[offset] = 255 }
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
