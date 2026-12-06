import CSDL3
import SpriteCore
import SpriteGLSL

/// Filters effect nodes' images through SDL's GPU renderer with the fragment shader in
/// `Shaders/filter.frag`: a Gaussian blur along one axis at a time, or a color transform.
final class FilterShader {

    private let renderer: OpaquePointer
    private let device: OpaquePointer
    private let shader: OpaquePointer
    private let state: OpaquePointer

    /// `nil` unless the renderer is SDL's GPU renderer and it accepts the shader.
    init?(renderer: OpaquePointer) {
        guard let device = LitSpriteShader.gpuDevice(of: renderer),
              let shader = LitSpriteShader.makeFragmentShader(device: device, spirv: Self.spirv, metal: Self.metal,
                                                              samplers: 1) else { return nil }
        var info = SDL_GPURenderStateCreateInfo()
        info.fragment_shader = shader
        guard let state = SDL_CreateGPURenderState(renderer, &info) else {
            SDL_ReleaseGPUShader(device, shader)
            return nil
        }
        self.renderer = renderer
        self.device = device
        self.shader = shader
        self.state = state
    }

    deinit {
        SDL_DestroyGPURenderState(state)
        SDL_ReleaseGPUShader(device, shader)
    }

    /// Sets the render state for a pass of the filter over a texture `textureSize` pixels:
    /// for a blur, along x or y.
    func begin(_ filter: ImageFilter, alongY: Bool, textureSize: Vector2) -> Bool {
        var uniforms = FilterShading.uniforms(for: filter, alongY: alongY, textureSize: textureSize)
        guard SDL_SetGPURenderStateFragmentUniforms(state, 0, &uniforms, UInt32(uniforms.count * MemoryLayout<Float>.size)) else {
            return false
        }
        return SDL_SetGPURenderState(renderer, state)
    }

    func end() {
        SDL_SetGPURenderState(renderer, nil)
    }
}
