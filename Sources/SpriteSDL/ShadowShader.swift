import CSDL3
import SpriteCore

/// Draws lights' shadows through SDL's GPU renderer with the fragment shader in
/// `Shaders/shadow.frag`, which reads the layer of casters the draw is textured with.
final class ShadowShader {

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

    /// Sets the render state for a shadow draw into a target `size` pixels.
    func begin(_ shadow: ShadowCasting, size: Vector2) -> Bool {
        var uniforms = Self.uniforms(for: shadow, size: size)
        guard SDL_SetGPURenderStateFragmentUniforms(state, 0, &uniforms, UInt32(uniforms.count * MemoryLayout<Float>.size)) else {
            return false
        }
        return SDL_SetGPURenderState(renderer, state)
    }

    func end() {
        SDL_SetGPURenderState(renderer, nil)
    }

    /// The uniform block of `Shaders/shadow.frag`, as floats.
    static func uniforms(for shadow: ShadowCasting, size: Vector2) -> [Float] {
        let bounds = shadow.casterBounds
        return [shadow.lightPosition.x, shadow.lightPosition.y, size.x, size.y,
                shadow.color.red, shadow.color.green, shadow.color.blue, shadow.color.alpha,
                bounds.minX, bounds.minY, bounds.maxX, bounds.maxY]
    }
}
