import CSDL3
import SpriteCore

/// Draws lit sprites through SDL's GPU renderer with the fragment shader in `Shaders/`, which
/// SDL 3.4 runs for draws made while a custom render state is set.
///
/// Each normal map gets a render state that binds it; sprites without one use a flat map. SDL
/// flushes queued draws before a state's uniforms change, so each sprite keeps its own lights.
final class LitSpriteShader {

    private let renderer: OpaquePointer
    private let device: OpaquePointer
    private let shader: OpaquePointer
    private let sampler: OpaquePointer
    private var normalMaps: [TextureID: UnsafeMutablePointer<SDL_Texture>] = [:]
    private var flatNormalMap: UnsafeMutablePointer<SDL_Texture>?
    private var states: [TextureID?: OpaquePointer] = [:]

    // `SDL_GPU_SHADERFORMAT_*`, macros Swift doesn't import.
    private static let spirvFormat: UInt32 = 1 << 1
    private static let metalFormat: UInt32 = 1 << 4

    /// The GPU device of SDL's GPU renderer, or `nil` for other renderers.
    static func gpuDevice(of renderer: OpaquePointer) -> OpaquePointer? {
        guard let name = SDL_GetRendererName(renderer), String(cString: name) == "gpu" else { return nil }
        return OpaquePointer(SDL_GetPointerProperty(SDL_GetRendererProperties(renderer),
            SDL_PROP_RENDERER_GPU_DEVICE_POINTER, nil))
    }

    /// A fragment shader from SPIR-V or Metal source, whichever the device takes, with one
    /// uniform buffer.
    static func makeFragmentShader(device: OpaquePointer, spirv: [UInt8], metal: String, samplers: UInt32) -> OpaquePointer? {
        let formats = SDL_GetGPUShaderFormats(device)
        var info = SDL_GPUShaderCreateInfo()
        info.stage = SDL_GPU_SHADERSTAGE_FRAGMENT
        info.num_samplers = samplers
        info.num_uniform_buffers = 1
        if formats & spirvFormat != 0 {
            info.format = spirvFormat
            return spirv.withUnsafeBufferPointer { code in
                info.code = code.baseAddress
                info.code_size = code.count
                return "main".withCString { entry in
                    info.entrypoint = entry
                    return SDL_CreateGPUShader(device, &info)
                }
            }
        } else if formats & metalFormat != 0 {
            info.format = metalFormat
            return metal.withCString { source in
                info.code = UnsafeRawPointer(source).assumingMemoryBound(to: UInt8.self)
                info.code_size = SDL_strlen(source)
                return "main0".withCString { entry in
                    info.entrypoint = entry
                    return SDL_CreateGPUShader(device, &info)
                }
            }
        }
        return nil
    }

    /// `nil` unless the renderer is SDL's GPU renderer and it accepts the shader.
    init?(renderer: OpaquePointer) {
        guard let device = Self.gpuDevice(of: renderer),
              let shader = Self.makeFragmentShader(device: device, spirv: Self.spirv, metal: Self.metal, samplers: 2) else {
            return nil
        }
        var samplerInfo = SDL_GPUSamplerCreateInfo()
        samplerInfo.min_filter = SDL_GPU_FILTER_LINEAR
        samplerInfo.mag_filter = SDL_GPU_FILTER_LINEAR
        samplerInfo.address_mode_u = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE
        samplerInfo.address_mode_v = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE
        samplerInfo.address_mode_w = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE
        guard let sampler = SDL_CreateGPUSampler(device, &samplerInfo) else {
            SDL_ReleaseGPUShader(device, shader)
            return nil
        }
        self.renderer = renderer
        self.device = device
        self.shader = shader
        self.sampler = sampler
    }

    deinit {
        for state in states.values { SDL_DestroyGPURenderState(state) }
        for texture in normalMaps.values { SDL_DestroyTexture(texture) }
        if let flatNormalMap { SDL_DestroyTexture(flatNormalMap) }
        SDL_ReleaseGPUSampler(device, sampler)
        SDL_ReleaseGPUShader(device, shader)
    }

    /// Sets the render state for a lit draw; `false` if it can't, so the draw goes unlit.
    func begin(_ lighting: Lighting, normalMapPixels: (TextureID) -> PixelBuffer?) -> Bool {
        let normalID = lighting.normalTexture?.id
        guard let state = state(for: normalID, pixels: normalMapPixels) else { return false }
        var uniforms = Self.uniforms(for: lighting)
        let size = UInt32(uniforms.count * MemoryLayout<Float>.size)
        guard SDL_SetGPURenderStateFragmentUniforms(state, 0, &uniforms, size) else { return false }
        return SDL_SetGPURenderState(renderer, state)
    }

    func end() {
        SDL_SetGPURenderState(renderer, nil)
    }

    /// Releases the copy of a normal map whose texture was replaced or destroyed.
    func forget(_ id: TextureID) {
        if let state = states.removeValue(forKey: id) { SDL_DestroyGPURenderState(state) }
        if let texture = normalMaps.removeValue(forKey: id) { SDL_DestroyTexture(texture) }
    }

    /// The uniform block of `Shaders/lit-sprite.frag`, as floats.
    static func uniforms(for lighting: Lighting) -> [Float] {
        var values = [lighting.ambient.red, lighting.ambient.green, lighting.ambient.blue, lighting.height]
        for index in 0 ..< Lighting.maximumLights {
            if index < lighting.lights.count {
                let light = lighting.lights[index]
                values += [light.position.x, light.position.y, light.falloffRadius ?? 0, 0,
                           light.color.red, light.color.green, light.color.blue, 0]
            } else {
                values += Array(repeating: 0, count: 8)
            }
        }
        // The whole normal map covers the sprite's texture region.
        let sprite = lighting.textureRect
        let normal = lighting.normalTexture?.uvRect ?? .unit
        let scale = Vector2(sprite.width > 0 ? normal.width / sprite.width : 1,
                            sprite.height > 0 ? normal.height / sprite.height : 1)
        values += [scale.x, scale.y, normal.minX - sprite.minX * scale.x, normal.minY - sprite.minY * scale.y]
        values += [SDL_cosf(lighting.rotation), SDL_sinf(lighting.rotation), Float(lighting.lights.count),
                   lighting.normalTexture == nil ? 0 : 1]
        values += [lighting.distanceScale.x, lighting.distanceScale.y, 0, 0]
        return values
    }

    private func state(for normalID: TextureID?, pixels: (TextureID) -> PixelBuffer?) -> OpaquePointer? {
        if let state = states[normalID] { return state }
        let texture: UnsafeMutablePointer<SDL_Texture>?
        if let normalID {
            if normalMaps[normalID] == nil, let image = pixels(normalID) { normalMaps[normalID] = makeTexture(image) }
            texture = normalMaps[normalID]
        } else {
            if flatNormalMap == nil {
                flatNormalMap = makeTexture(PixelBuffer(width: 1, height: 1, pixels: [128, 128, 255, 255]))
            }
            texture = flatNormalMap
        }
        guard let texture, let gpuTexture = OpaquePointer(SDL_GetPointerProperty(SDL_GetTextureProperties(texture),
                  SDL_PROP_TEXTURE_GPU_TEXTURE_POINTER, nil)) else { return nil }
        var binding = SDL_GPUTextureSamplerBinding(texture: gpuTexture, sampler: sampler)
        var info = SDL_GPURenderStateCreateInfo()
        info.fragment_shader = shader
        info.num_sampler_bindings = 1
        let state = withUnsafePointer(to: &binding) { bindingPointer in
            info.sampler_bindings = bindingPointer
            return SDL_CreateGPURenderState(renderer, &info)
        }
        states[normalID] = state
        return state
    }

    private func makeTexture(_ pixels: PixelBuffer) -> UnsafeMutablePointer<SDL_Texture>? {
        guard let texture = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_ABGR8888, SDL_TEXTUREACCESS_STATIC,
                                              Int32(pixels.width), Int32(pixels.height)) else { return nil }
        SDL_SetTextureScaleMode(texture, SDL_SCALEMODE_LINEAR)
        pixels.pixels.withUnsafeBytes { bytes in
            _ = SDL_UpdateTexture(texture, nil, bytes.baseAddress, Int32(pixels.pitch))
        }
        return texture
    }
}
