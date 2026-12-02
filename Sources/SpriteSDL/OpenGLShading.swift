import CSDL3
import SpriteCore

/// Draws custom-shaded and lit sprites with OpenGL, in the context of SDL's OpenGL renderer.
///
/// SDL's renderer runs no shaders of its own choosing, so these draws go around it: SDL draws
/// what it has queued and forgets its cached OpenGL state, a batch draws with its program, and
/// SDL sets its state again before its next draw. Shaders sample copies of the textures with
/// premultiplied color, stored bottom row first, as SpriteKit's shaders expect.
final class OpenGLShading {

    private let renderer: OpaquePointer
    private let gl: OpenGL
    private var programs: [ShaderProgram: Program] = [:]
    private var failedPrograms: Set<ShaderProgram> = []
    private var litProgram: Program?
    private var checkedLitProgram = false
    private var shadowProgram: Program?
    private var checkedShadowProgram = false
    private var filterProgram: Program?
    private var checkedFilterProgram = false
    // Whether a blur pass runs along y rather than x.
    private var blursAlongY = false
    private var textures: [TextureID?: UnsafeMutablePointer<SDL_Texture>] = [:]
    // Images copied out of layers for shaders, by size, and the same images blurred across.
    private var imageCopies: [SIMD2<Int32>: UnsafeMutablePointer<SDL_Texture>] = [:]
    private var blurredCopies: [SIMD2<Int32>: UnsafeMutablePointer<SDL_Texture>] = [:]
    private var vertexData: [Float] = []
    private var indexData: [UInt32] = []

    private final class Program {
        let id: UInt32
        private var locations: [String: Int32] = [:]
        private let gl: OpenGL

        init(id: UInt32, gl: OpenGL) {
            self.id = id
            self.gl = gl
        }

        func location(_ name: String) -> Int32 {
            if let location = locations[name] { return location }
            let location = gl.getUniformLocation(id, name)
            locations[name] = location
            return location
        }
    }

    /// `nil` unless the renderer is SDL's OpenGL renderer with OpenGL 2.0.
    init?(renderer: OpaquePointer) {
        guard let name = SDL_GetRendererName(renderer), String(cString: name) == "opengl", let gl = OpenGL() else {
            return nil
        }
        self.renderer = renderer
        self.gl = gl
    }

    deinit {
        for program in programs.values { gl.deleteProgram(program.id) }
        if let litProgram { gl.deleteProgram(litProgram.id) }
        if let shadowProgram { gl.deleteProgram(shadowProgram.id) }
        if let filterProgram { gl.deleteProgram(filterProgram.id) }
        for texture in blurredCopies.values { SDL_DestroyTexture(texture) }
        for texture in textures.values { SDL_DestroyTexture(texture) }
        for texture in imageCopies.values { SDL_DestroyTexture(texture) }
    }

    /// Releases the copy of a texture that was replaced or destroyed.
    func forget(_ id: TextureID) {
        if let texture = textures.removeValue(forKey: id) { SDL_DestroyTexture(texture) }
    }

    /// Whether this draws batches with the shader.
    static func draws(_ shader: SpriteShader) -> Bool {
        switch shader {
        case .custom, .lit: true
        case .standard, .distanceField, .shadow, .filter: false
        }
    }

    /// Draws a light's shadows from the layer of casters a batch is textured with.
    func drawShadows(_ batch: DrawBatch, of frame: SpriteFrame, casters layer: UnsafeMutablePointer<SDL_Texture>,
                     size: Vector2, intoTexture: Bool) -> Bool {
        guard case .shadow = batch.shader, let name = glName(layer) else { return false }
        return draw(batch, of: frame, size: size, intoTexture: intoTexture, image: name, vertex: { $0 },
                    pixels: { _ in nil }, filtering: { _ in .nearest })
    }

    /// Draws a batch into the current render target, `size` pixels, which is a texture or the
    /// window. Returns `false`, having drawn nothing, if the shader can't run.
    func draw(_ batch: DrawBatch, of frame: SpriteFrame, size: Vector2, intoTexture: Bool,
              pixels: (TextureID) -> PixelBuffer?, filtering: (TextureID) -> TextureFiltering) -> Bool {
        guard batch.texture.layerIndex == nil else { return false }
        return draw(batch, of: frame, size: size, intoTexture: intoTexture, image: nil, vertex: { $0 },
                    pixels: pixels, filtering: filtering)
    }

    /// Draws an effect node's or scene's image, the part of a layer a batch covers, with the
    /// batch's custom shader or filter. The shader samples a copy of just that part, as
    /// SpriteKit's do, so `v_tex_coord` runs from 0 to 1 across it; the batch's colors are
    /// premultiplied. A blur blurs the copy across into a second one, then draws that blurred
    /// down.
    func drawImage(_ batch: DrawBatch, of frame: SpriteFrame, image layer: UnsafeMutablePointer<SDL_Texture>,
                   imageSize: Vector2, size: Vector2, intoTexture: Bool,
                   pixels: (TextureID) -> PixelBuffer?, filtering: (TextureID) -> TextureFiltering) -> Bool {
        switch batch.shader {
        case .custom, .filter: break
        default: return false
        }
        guard imageSize.x > 0, imageSize.y > 0 else { return false }
        let corners = frame.indices[batch.indexRange].map { frame.vertices[Int($0)] }
        guard let first = corners.first else { return true }
        var low = first.texCoord, high = first.texCoord
        for corner in corners {
            low = Vector2(min(low.x, corner.texCoord.x), min(low.y, corner.texCoord.y))
            high = Vector2(max(high.x, corner.texCoord.x), max(high.y, corner.texCoord.y))
        }
        let region = SDL_FRect(x: low.x * imageSize.x, y: low.y * imageSize.y,
                               w: (high.x - low.x) * imageSize.x, h: (high.y - low.y) * imageSize.y)
        let key = SIMD2(Int32(region.w.rounded()), Int32(region.h.rounded()))
        guard key.x > 0, key.y > 0 else { return true }
        if imageCopies[key] == nil {
            guard let copy = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_ABGR8888, SDL_TEXTUREACCESS_TARGET, key.x, key.y) else {
                return false
            }
            SDL_SetTextureScaleMode(copy, SDL_SCALEMODE_NEAREST)
            imageCopies[key] = copy
        }
        guard let copy = imageCopies[key], let name = glName(copy) else { return false }
        // Copied upside down, so the image is stored bottom row first like other textures here.
        let target = SDL_GetRenderTarget(renderer)
        guard SDL_SetRenderTarget(renderer, copy) else { return false }
        SDL_SetTextureBlendMode(layer, SDL_BLENDMODE_NONE)
        SDL_SetTextureColorMod(layer, 255, 255, 255)
        SDL_SetTextureAlphaMod(layer, 255)
        var source = region
        _ = SDL_RenderTextureRotated(renderer, layer, &source, nil, 0, nil, SDL_FLIP_VERTICAL)
        var image = name
        if case let .filter(filter) = batch.shader, case .gaussianBlur = filter {
            if blurredCopies[key] == nil {
                guard let blurred = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_ABGR8888, SDL_TEXTUREACCESS_TARGET,
                                                      key.x, key.y) else {
                    SDL_SetRenderTarget(renderer, target)
                    return false
                }
                SDL_SetTextureScaleMode(blurred, SDL_SCALEMODE_NEAREST)
                blurredCopies[key] = blurred
            }
            guard let blurred = blurredCopies[key], let blurredName = glName(blurred),
                  SDL_SetRenderTarget(renderer, blurred) else {
                SDL_SetRenderTarget(renderer, target)
                return false
            }
            // The whole copy, blurred across, without blending. Drawing into a texture stores rows
            // the other way up from the copy, so the pass samples it upside down to keep them.
            let copySize = Vector2(Float(key.x), Float(key.y))
            var pass = SpriteFrame()
            pass.vertices = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)].map {
                SpriteVertex(position: $0 * copySize, color: .white, texCoord: Vector2($0.x, 1 - $0.y))
            }
            pass.indices = [0, 1, 2, 0, 2, 3]
            let across = DrawBatch(texture: batch.texture, blendMode: .replace, shader: batch.shader, indexRange: 0 ..< 6)
            blursAlongY = false
            let drew = draw(across, of: pass, size: copySize, intoTexture: true, image: name, vertex: { $0 },
                            pixels: pixels, filtering: filtering)
            SDL_SetRenderTarget(renderer, target)
            guard drew else { return false }
            image = blurredName
            blursAlongY = true
        } else {
            SDL_SetRenderTarget(renderer, target)
        }
        defer { blursAlongY = false }
        let span = high - low
        return draw(batch, of: frame, size: size, intoTexture: intoTexture, image: image, vertex: { vertex in
            var local = vertex
            local.texCoord = Vector2(span.x > 0 ? (vertex.texCoord.x - low.x) / span.x : 0,
                                     span.y > 0 ? (vertex.texCoord.y - low.y) / span.y : 0)
            // The shader premultiplies colors itself.
            let alpha = vertex.color.alpha
            if alpha > 0 {
                local.color = Color(red: vertex.color.red / alpha, green: vertex.color.green / alpha,
                                    blue: vertex.color.blue / alpha, alpha: alpha)
            }
            return local
        }, pixels: pixels, filtering: filtering)
    }

    private func draw(_ batch: DrawBatch, of frame: SpriteFrame, size: Vector2, intoTexture: Bool, image: UInt32?,
                      vertex: (SpriteVertex) -> SpriteVertex,
                      pixels: (TextureID) -> PixelBuffer?, filtering: (TextureID) -> TextureFiltering) -> Bool {
        guard size.x > 0, size.y > 0 else { return false }
        let program: Program
        // Textures by unit, after the sprite's own in unit 0.
        var samplers: [(name: String, texture: TextureID?)] = []
        switch batch.shader {
        case let .custom(shading):
            guard let made = self.program(for: shading.program) else { return false }
            program = made
            for (declaration, value) in zip(shading.program.uniforms, shading.uniforms) {
                if case let .texture(texture) = value {
                    samplers.append((declaration.name, texture.id == .none || texture.id.layerIndex != nil ? nil : texture.id))
                }
            }
        case let .lit(lighting):
            guard let made = litShadingProgram() else { return false }
            program = made
            samplers.append(("lit_normal", lighting.normalTexture?.id))
        case .shadow:
            guard image != nil, let made = shadowCastingProgram() else { return false }
            program = made
        case .filter:
            guard image != nil, let made = filteringProgram() else { return false }
            program = made
        case .standard, .distanceField:
            return false
        }
        let main = batch.texture == .none || image != nil ? nil : batch.texture
        var names: [UInt32] = []
        for (unit, id) in ([main] + samplers.map(\.texture)).enumerated() {
            if unit == 0, let image {
                names.append(image)
                continue
            }
            guard let name = textureName(id, pixels: pixels, filtering: filtering) else { return false }
            names.append(name)
        }

        // SDL draws what it has queued and will set its state again before drawing more.
        guard SDL_FlushRenderer(renderer) else { return false }
        gl.viewport(0, 0, Int32(size.x), Int32(size.y))
        gl.disable(OpenGL.scissorTest)
        gl.useProgram(program.id)
        var transform: [Float] = intoTexture
            ? [2 / size.x, 2 / size.y, -1, -1]
            : [2 / size.x, -2 / size.y, -1, 1]
        gl.uniform4fv(program.location(CustomShaderSource.transformUniform), 1, &transform)
        var row: [Float] = intoTexture ? [0, 1] : [size.y, -1]
        gl.uniform2fv(program.location(CustomShaderSource.fragmentRowUniform), 1, &row)
        for (unit, name) in names.enumerated() {
            gl.activeTexture(OpenGL.texture0 + UInt32(unit))
            gl.bindTexture(OpenGL.texture2D, name)
            let id = unit == 0 ? main : samplers[unit - 1].texture
            var filter = id.map(filtering) == .nearest ? OpenGL.nearest : OpenGL.linear
            // Casters' edges are found between pixels, where coverage crosses a half.
            if case .shadow = batch.shader { filter = OpenGL.linear }
            gl.texParameteri(OpenGL.texture2D, OpenGL.textureMinFilter, filter)
            gl.texParameteri(OpenGL.texture2D, OpenGL.textureMagFilter, filter)
            gl.texParameteri(OpenGL.texture2D, OpenGL.textureWrapS, OpenGL.clampToEdge)
            gl.texParameteri(OpenGL.texture2D, OpenGL.textureWrapT, OpenGL.clampToEdge)
            gl.uniform1i(program.location(unit == 0 ? "u_texture" : samplers[unit - 1].name), Int32(unit))
        }
        switch batch.shader {
        case let .custom(shading):
            var time = shading.time
            gl.uniform1fv(program.location("u_time"), 1, &time)
            var pathLength = shading.pathLength
            gl.uniform1fv(program.location("u_path_length"), 1, &pathLength)
            var pathDistance = [shading.pathDistance.scale, shading.pathDistance.offset]
            gl.uniform2fv(program.location(CustomShaderSource.pathDistanceUniform), 1, &pathDistance)
            let attributes = zip(shading.program.attributes, shading.attributes)
            for (declaration, value) in zip(shading.program.uniforms, shading.uniforms).map({ $0 }) + attributes {
                setUniform(program.location(declaration.name), value)
            }
        case let .lit(lighting):
            let values = LitSpriteShader.uniforms(for: lighting)
            values.withUnsafeBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return }
                gl.uniform4fv(program.location("lit_ambient"), 1, base)
                gl.uniform4fv(program.location("lit_lights"), 16, base + 4)
                gl.uniform4fv(program.location("lit_normal_mapping"), 1, base + 68)
                gl.uniform4fv(program.location("lit_parameters"), 1, base + 72)
                gl.uniform4fv(program.location("lit_distance_scale"), 1, base + 76)
            }
        case let .shadow(shadow):
            let values = ShadowShader.uniforms(for: shadow, size: size)
            values.withUnsafeBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return }
                gl.uniform4fv(program.location("shadow_light"), 1, base)
                gl.uniform4fv(program.location("shadow_color"), 1, base + 4)
                gl.uniform4fv(program.location("shadow_bounds"), 1, base + 8)
            }
        case let .filter(filter):
            // The image's copy, in which one pixel is one texture coordinate step.
            let values = FilterShader.uniforms(for: filter, alongY: blursAlongY, textureSize: copySize(for: batch, of: frame, image: image))
            values.withUnsafeBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return }
                gl.uniform4fv(program.location("filter_parameters"), 1, base)
                gl.uniform4fv(program.location("filter_rows"), 4, base + 4)
                gl.uniform4fv(program.location("filter_bias"), 1, base + 20)
                gl.uniform4fv(program.location("filter_power"), 1, base + 24)
            }
        case .standard, .distanceField:
            break
        }
        setBlend(batch.blendMode, intoTexture: intoTexture)

        // The batch's vertices, interleaved: position, color, texture coordinate.
        let indices = frame.indices[batch.indexRange]
        guard let first = indices.min(), let last = indices.max() else { return true }
        vertexData.removeAll(keepingCapacity: true)
        for vertex in frame.vertices[Int(first) ... Int(last)].map(vertex) {
            vertexData += [vertex.position.x, vertex.position.y, vertex.color.red, vertex.color.green,
                           vertex.color.blue, vertex.color.alpha, vertex.texCoord.x, vertex.texCoord.y]
        }
        indexData.removeAll(keepingCapacity: true)
        indexData.append(contentsOf: indices.map { $0 - first })
        gl.bindBuffer(OpenGL.arrayBuffer, 0)
        gl.bindBuffer(OpenGL.elementArrayBuffer, 0)
        let stride = Int32(8 * MemoryLayout<Float>.size)
        let locations = [CustomShaderSource.positionLocation, CustomShaderSource.colorLocation,
                         CustomShaderSource.textureCoordinateLocation]
        vertexData.withUnsafeBytes { vertices in
            let base = vertices.baseAddress
            gl.vertexAttribPointer(locations[0], 2, OpenGL.float, 0, stride, base)
            gl.vertexAttribPointer(locations[1], 4, OpenGL.float, 0, stride, base?.advanced(by: 8))
            gl.vertexAttribPointer(locations[2], 2, OpenGL.float, 0, stride, base?.advanced(by: 24))
            for location in locations { gl.enableVertexAttribArray(location) }
            indexData.withUnsafeBytes { indices in
                gl.drawElements(OpenGL.triangles, Int32(indexData.count), OpenGL.unsignedInt, indices.baseAddress)
            }
        }

        // Leave what SDL doesn't set again as it expects.
        for location in locations { gl.disableVertexAttribArray(location) }
        for unit in names.indices.reversed() {
            gl.activeTexture(OpenGL.texture0 + UInt32(unit))
            gl.bindTexture(OpenGL.texture2D, 0)
        }
        gl.useProgram(0)
        return true
    }

    /// Premultiplied output: SpriteKit's blending of shader colors, as measured.
    private func setBlend(_ mode: BlendMode, intoTexture: Bool) {
        gl.enable(OpenGL.blend)
        gl.blendEquation(OpenGL.functionAdd)
        // Drawing into a transparent layer accumulates alpha, as other draws there do.
        let keepAlpha = (OpenGL.zero, OpenGL.one)
        let addAlpha = intoTexture ? (OpenGL.one, OpenGL.one) : keepAlpha
        switch mode {
        case .alpha:
            gl.blendFuncSeparate(OpenGL.one, OpenGL.oneMinusSourceAlpha, OpenGL.one, OpenGL.oneMinusSourceAlpha)
        case .add:
            gl.blendFuncSeparate(OpenGL.one, OpenGL.one, addAlpha.0, addAlpha.1)
        case .multiply:
            gl.blendFuncSeparate(OpenGL.destinationColor, OpenGL.zero, keepAlpha.0, keepAlpha.1)
        case .screen:
            gl.blendFuncSeparate(OpenGL.one, OpenGL.oneMinusSourceColor, OpenGL.one, OpenGL.oneMinusSourceAlpha)
        case .replace:
            gl.disable(OpenGL.blend)
        }
    }

    private func setUniform(_ location: Int32, _ value: ShaderValue) {
        guard location >= 0 else { return }
        let components = value.components
        components.withUnsafeBufferPointer { buffer in
            let base = buffer.baseAddress
            switch value.type {
            case .float: gl.uniform1fv(location, 1, base)
            case .vector2: gl.uniform2fv(location, 1, base)
            case .vector3: gl.uniform3fv(location, 1, base)
            case .vector4: gl.uniform4fv(location, 1, base)
            case .matrix2: gl.uniformMatrix2fv(location, 1, 0, base)
            case .matrix3: gl.uniformMatrix3fv(location, 1, 0, base)
            case .matrix4: gl.uniformMatrix4fv(location, 1, 0, base)
            case .texture: break
            }
        }
    }

    private func program(for shader: ShaderProgram) -> Program? {
        if let program = programs[shader] { return program }
        guard !failedPrograms.contains(shader) else { return nil }
        if CustomShaderSource.hasPrecisionStatement(shader.source) {
            print("Shader failed to compile: SpriteKit shaders can't have precision statements.")
            failedPrograms.insert(shader)
            return nil
        }
        guard let program = link(fragment: CustomShaderSource.fragment(for: shader)) else {
            failedPrograms.insert(shader)
            return nil
        }
        programs[shader] = program
        return program
    }

    private func shadowCastingProgram() -> Program? {
        if !checkedShadowProgram {
            checkedShadowProgram = true
            shadowProgram = link(fragment: CustomShaderSource.fragment(source: ShadowShader.openGL, declarations: []))
        }
        return shadowProgram
    }

    private func filteringProgram() -> Program? {
        if !checkedFilterProgram {
            checkedFilterProgram = true
            filterProgram = link(fragment: CustomShaderSource.fragment(source: FilterShader.openGL, declarations: []))
        }
        return filterProgram
    }

    /// The size of the image copy a filter samples: the copy the texture name belongs to.
    private func copySize(for batch: DrawBatch, of frame: SpriteFrame, image: UInt32?) -> Vector2 {
        for copies in [imageCopies, blurredCopies] {
            for (key, texture) in copies where glName(texture) == image {
                return Vector2(Float(key.x), Float(key.y))
            }
        }
        return .one
    }

    private func litShadingProgram() -> Program? {
        if !checkedLitProgram {
            checkedLitProgram = true
            litProgram = link(fragment: CustomShaderSource.fragment(source: LitSpriteShader.openGL, declarations: []))
        }
        return litProgram
    }

    /// Compiles and links a program with the sprite vertex shader; failures are printed once.
    private func link(fragment: String) -> Program? {
        guard let vertexShader = compile(CustomShaderSource.vertex, stage: OpenGL.vertexShader) else { return nil }
        defer { gl.deleteShader(vertexShader) }
        guard let fragmentShader = compile(fragment, stage: OpenGL.fragmentShader) else { return nil }
        defer { gl.deleteShader(fragmentShader) }
        let id = gl.createProgram()
        guard id != 0 else { return nil }
        gl.attachShader(id, vertexShader)
        gl.attachShader(id, fragmentShader)
        gl.bindAttribLocation(id, CustomShaderSource.positionLocation, "sprite_position")
        gl.bindAttribLocation(id, CustomShaderSource.colorLocation, "sprite_color")
        gl.bindAttribLocation(id, CustomShaderSource.textureCoordinateLocation, "sprite_texture_coordinate")
        gl.linkProgram(id)
        var status: Int32 = 0
        gl.getProgramiv(id, OpenGL.linkStatus, &status)
        guard status != 0 else {
            print("Shader failed to link: " + log(id, length: gl.getProgramiv, text: gl.getProgramInfoLog))
            gl.deleteProgram(id)
            return nil
        }
        return Program(id: id, gl: gl)
    }

    private func compile(_ source: String, stage: OpenGL.Enum) -> UInt32? {
        let shader = gl.createShader(stage)
        guard shader != 0 else { return nil }
        source.withCString { text in
            var pointer: UnsafePointer<CChar>? = text
            gl.shaderSource(shader, 1, &pointer, nil)
        }
        gl.compileShader(shader)
        var status: Int32 = 0
        gl.getShaderiv(shader, OpenGL.compileStatus, &status)
        guard status != 0 else {
            print("Shader failed to compile: " + log(shader, length: gl.getShaderiv, text: gl.getShaderInfoLog))
            gl.deleteShader(shader)
            return nil
        }
        return shader
    }

    private func log(_ object: UInt32, length: (UInt32, OpenGL.Enum, UnsafeMutablePointer<Int32>?) -> Void,
                     text: (UInt32, Int32, UnsafeMutablePointer<Int32>?, UnsafeMutablePointer<CChar>?) -> Void) -> String {
        var count: Int32 = 0
        length(object, OpenGL.infoLogLength, &count)
        guard count > 1 else { return "no log" }
        var buffer = [CChar](repeating: 0, count: Int(count))
        text(object, count, nil, &buffer)
        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// The OpenGL name of the copy of a texture shaders sample; `nil` is white.
    private func textureName(_ id: TextureID?, pixels: (TextureID) -> PixelBuffer?,
                             filtering: (TextureID) -> TextureFiltering) -> UInt32? {
        if textures[id] == nil {
            let image = id.flatMap(pixels) ?? PixelBuffer(width: 1, height: 1, fill: .white)
            guard let texture = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_ABGR8888, SDL_TEXTUREACCESS_STATIC,
                                                  Int32(image.width), Int32(image.height)) else { return nil }
            let copy = Self.shaderPixels(image)
            _ = copy.pixels.withUnsafeBytes { bytes in
                SDL_UpdateTexture(texture, nil, bytes.baseAddress, Int32(copy.pitch))
            }
            textures[id] = texture
        }
        guard let texture = textures[id] else { return nil }
        return glName(texture)
    }

    /// The OpenGL name of an SDL texture.
    private func glName(_ texture: UnsafeMutablePointer<SDL_Texture>) -> UInt32? {
        let properties = SDL_GetTextureProperties(texture)
        // Shaders sample 2D textures with unit coordinates, which SDL pads to powers of two only
        // without support for other sizes.
        guard SDL_GetNumberProperty(properties, SDL_PROP_TEXTURE_OPENGL_TEXTURE_TARGET_NUMBER, 0) == Int64(OpenGL.texture2D),
              SDL_GetFloatProperty(properties, SDL_PROP_TEXTURE_OPENGL_TEX_W_FLOAT, 1) == 1,
              SDL_GetFloatProperty(properties, SDL_PROP_TEXTURE_OPENGL_TEX_H_FLOAT, 1) == 1 else { return nil }
        let name = SDL_GetNumberProperty(properties, SDL_PROP_TEXTURE_OPENGL_TEXTURE_NUMBER, 0)
        return name > 0 ? UInt32(name) : nil
    }

    /// Premultiplied pixels, bottom row first.
    static func shaderPixels(_ image: PixelBuffer) -> PixelBuffer {
        var result = image
        let rowBytes = image.width * 4
        for row in 0 ..< image.height {
            let source = (image.height - 1 - row) * image.pitch
            for column in 0 ..< image.width {
                let from = source + column * 4
                let to = row * rowBytes + column * 4
                let alpha = UInt16(image.pixels[from + 3])
                for channel in 0 ..< 3 {
                    result.pixels[to + channel] = UInt8((UInt16(image.pixels[from + channel]) * alpha + 127) / 255)
                }
                result.pixels[to + 3] = image.pixels[from + 3]
            }
        }
        return result
    }
}
