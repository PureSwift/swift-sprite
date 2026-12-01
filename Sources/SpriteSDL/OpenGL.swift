import CSDL3

/// The OpenGL 2.0 functions custom shaders draw with, looked up through SDL in the context of
/// SDL's OpenGL renderer, so no OpenGL headers or library are linked.
struct OpenGL {

    typealias Enum = UInt32
    typealias Int = Int32
    typealias UInt = UInt32

    // Constants from the OpenGL 2.0 specification.
    static let texture2D: Enum = 0x0DE1
    static let blend: Enum = 0x0BE2
    static let scissorTest: Enum = 0x0C11
    static let float: Enum = 0x1406
    static let unsignedInt: Enum = 0x1405
    static let triangles: Enum = 0x0004
    static let zero: Enum = 0
    static let one: Enum = 1
    static let sourceColor: Enum = 0x0300
    static let oneMinusSourceColor: Enum = 0x0301
    static let sourceAlpha: Enum = 0x0302
    static let oneMinusSourceAlpha: Enum = 0x0303
    static let destinationColor: Enum = 0x0306
    static let functionAdd: Enum = 0x8006
    static let texture0: Enum = 0x84C0
    static let textureMinFilter: Enum = 0x2801
    static let textureMagFilter: Enum = 0x2800
    static let textureWrapS: Enum = 0x2802
    static let textureWrapT: Enum = 0x2803
    static let nearest: Int = 0x2600
    static let linear: Int = 0x2601
    static let clampToEdge: Int = 0x812F
    static let fragmentShader: Enum = 0x8B30
    static let vertexShader: Enum = 0x8B31
    static let compileStatus: Enum = 0x8B81
    static let linkStatus: Enum = 0x8B82
    static let infoLogLength: Enum = 0x8B84
    static let arrayBuffer: Enum = 0x8892
    static let elementArrayBuffer: Enum = 0x8893
    static let arrayBufferBinding: Enum = 0x8894
    static let elementArrayBufferBinding: Enum = 0x8895

    let enable: @convention(c) (Enum) -> Void
    let disable: @convention(c) (Enum) -> Void
    let getIntegerv: @convention(c) (Enum, UnsafeMutablePointer<Int>?) -> Void
    let viewport: @convention(c) (Int, Int, Int, Int) -> Void
    let blendFuncSeparate: @convention(c) (Enum, Enum, Enum, Enum) -> Void
    let blendEquation: @convention(c) (Enum) -> Void
    let activeTexture: @convention(c) (Enum) -> Void
    let bindTexture: @convention(c) (Enum, UInt) -> Void
    let texParameteri: @convention(c) (Enum, Enum, Int) -> Void
    let bindBuffer: @convention(c) (Enum, UInt) -> Void
    let createShader: @convention(c) (Enum) -> UInt
    let shaderSource: @convention(c) (UInt, Int, UnsafePointer<UnsafePointer<CChar>?>?, UnsafePointer<Int>?) -> Void
    let compileShader: @convention(c) (UInt) -> Void
    let getShaderiv: @convention(c) (UInt, Enum, UnsafeMutablePointer<Int>?) -> Void
    let getShaderInfoLog: @convention(c) (UInt, Int, UnsafeMutablePointer<Int>?, UnsafeMutablePointer<CChar>?) -> Void
    let deleteShader: @convention(c) (UInt) -> Void
    let createProgram: @convention(c) () -> UInt
    let attachShader: @convention(c) (UInt, UInt) -> Void
    let bindAttribLocation: @convention(c) (UInt, UInt, UnsafePointer<CChar>?) -> Void
    let linkProgram: @convention(c) (UInt) -> Void
    let getProgramiv: @convention(c) (UInt, Enum, UnsafeMutablePointer<Int>?) -> Void
    let getProgramInfoLog: @convention(c) (UInt, Int, UnsafeMutablePointer<Int>?, UnsafeMutablePointer<CChar>?) -> Void
    let deleteProgram: @convention(c) (UInt) -> Void
    let useProgram: @convention(c) (UInt) -> Void
    let getUniformLocation: @convention(c) (UInt, UnsafePointer<CChar>?) -> Int
    let uniform1i: @convention(c) (Int, Int) -> Void
    let uniform1fv: @convention(c) (Int, Int, UnsafePointer<Float>?) -> Void
    let uniform2fv: @convention(c) (Int, Int, UnsafePointer<Float>?) -> Void
    let uniform3fv: @convention(c) (Int, Int, UnsafePointer<Float>?) -> Void
    let uniform4fv: @convention(c) (Int, Int, UnsafePointer<Float>?) -> Void
    let uniformMatrix2fv: @convention(c) (Int, Int, UInt8, UnsafePointer<Float>?) -> Void
    let uniformMatrix3fv: @convention(c) (Int, Int, UInt8, UnsafePointer<Float>?) -> Void
    let uniformMatrix4fv: @convention(c) (Int, Int, UInt8, UnsafePointer<Float>?) -> Void
    let enableVertexAttribArray: @convention(c) (UInt) -> Void
    let disableVertexAttribArray: @convention(c) (UInt) -> Void
    let vertexAttribPointer: @convention(c) (UInt, Int, Enum, UInt8, Int, UnsafeRawPointer?) -> Void
    let drawElements: @convention(c) (Enum, Int, Enum, UnsafeRawPointer?) -> Void

    /// `nil` unless every function is available in the current context.
    init?() {
        func load<Function>(_ name: String, as type: Function.Type = Function.self) -> Function? {
            guard let address = SDL_GL_GetProcAddress(name) else { return nil }
            return unsafeBitCast(address, to: Function.self)
        }
        guard let enable = load("glEnable", as: (@convention(c) (Enum) -> Void).self),
              let disable = load("glDisable", as: (@convention(c) (Enum) -> Void).self),
              let getIntegerv = load("glGetIntegerv", as: (@convention(c) (Enum, UnsafeMutablePointer<Int>?) -> Void).self),
              let viewport = load("glViewport", as: (@convention(c) (Int, Int, Int, Int) -> Void).self),
              let blendFuncSeparate = load("glBlendFuncSeparate", as: (@convention(c) (Enum, Enum, Enum, Enum) -> Void).self),
              let blendEquation = load("glBlendEquation", as: (@convention(c) (Enum) -> Void).self),
              let activeTexture = load("glActiveTexture", as: (@convention(c) (Enum) -> Void).self),
              let bindTexture = load("glBindTexture", as: (@convention(c) (Enum, UInt) -> Void).self),
              let texParameteri = load("glTexParameteri", as: (@convention(c) (Enum, Enum, Int) -> Void).self),
              let bindBuffer = load("glBindBuffer", as: (@convention(c) (Enum, UInt) -> Void).self),
              let createShader = load("glCreateShader", as: (@convention(c) (Enum) -> UInt).self),
              let shaderSource = load("glShaderSource",
                  as: (@convention(c) (UInt, Int, UnsafePointer<UnsafePointer<CChar>?>?, UnsafePointer<Int>?) -> Void).self),
              let compileShader = load("glCompileShader", as: (@convention(c) (UInt) -> Void).self),
              let getShaderiv = load("glGetShaderiv", as: (@convention(c) (UInt, Enum, UnsafeMutablePointer<Int>?) -> Void).self),
              let getShaderInfoLog = load("glGetShaderInfoLog",
                  as: (@convention(c) (UInt, Int, UnsafeMutablePointer<Int>?, UnsafeMutablePointer<CChar>?) -> Void).self),
              let deleteShader = load("glDeleteShader", as: (@convention(c) (UInt) -> Void).self),
              let createProgram = load("glCreateProgram", as: (@convention(c) () -> UInt).self),
              let attachShader = load("glAttachShader", as: (@convention(c) (UInt, UInt) -> Void).self),
              let bindAttribLocation = load("glBindAttribLocation",
                  as: (@convention(c) (UInt, UInt, UnsafePointer<CChar>?) -> Void).self),
              let linkProgram = load("glLinkProgram", as: (@convention(c) (UInt) -> Void).self),
              let getProgramiv = load("glGetProgramiv", as: (@convention(c) (UInt, Enum, UnsafeMutablePointer<Int>?) -> Void).self),
              let getProgramInfoLog = load("glGetProgramInfoLog",
                  as: (@convention(c) (UInt, Int, UnsafeMutablePointer<Int>?, UnsafeMutablePointer<CChar>?) -> Void).self),
              let deleteProgram = load("glDeleteProgram", as: (@convention(c) (UInt) -> Void).self),
              let useProgram = load("glUseProgram", as: (@convention(c) (UInt) -> Void).self),
              let getUniformLocation = load("glGetUniformLocation", as: (@convention(c) (UInt, UnsafePointer<CChar>?) -> Int).self),
              let uniform1i = load("glUniform1i", as: (@convention(c) (Int, Int) -> Void).self),
              let uniform1fv = load("glUniform1fv", as: (@convention(c) (Int, Int, UnsafePointer<Float>?) -> Void).self),
              let uniform2fv = load("glUniform2fv", as: (@convention(c) (Int, Int, UnsafePointer<Float>?) -> Void).self),
              let uniform3fv = load("glUniform3fv", as: (@convention(c) (Int, Int, UnsafePointer<Float>?) -> Void).self),
              let uniform4fv = load("glUniform4fv", as: (@convention(c) (Int, Int, UnsafePointer<Float>?) -> Void).self),
              let uniformMatrix2fv = load("glUniformMatrix2fv",
                  as: (@convention(c) (Int, Int, UInt8, UnsafePointer<Float>?) -> Void).self),
              let uniformMatrix3fv = load("glUniformMatrix3fv",
                  as: (@convention(c) (Int, Int, UInt8, UnsafePointer<Float>?) -> Void).self),
              let uniformMatrix4fv = load("glUniformMatrix4fv",
                  as: (@convention(c) (Int, Int, UInt8, UnsafePointer<Float>?) -> Void).self),
              let enableVertexAttribArray = load("glEnableVertexAttribArray", as: (@convention(c) (UInt) -> Void).self),
              let disableVertexAttribArray = load("glDisableVertexAttribArray", as: (@convention(c) (UInt) -> Void).self),
              let vertexAttribPointer = load("glVertexAttribPointer",
                  as: (@convention(c) (UInt, Int, Enum, UInt8, Int, UnsafeRawPointer?) -> Void).self),
              let drawElements = load("glDrawElements", as: (@convention(c) (Enum, Int, Enum, UnsafeRawPointer?) -> Void).self)
        else { return nil }
        self.enable = enable
        self.disable = disable
        self.getIntegerv = getIntegerv
        self.viewport = viewport
        self.blendFuncSeparate = blendFuncSeparate
        self.blendEquation = blendEquation
        self.activeTexture = activeTexture
        self.bindTexture = bindTexture
        self.texParameteri = texParameteri
        self.bindBuffer = bindBuffer
        self.createShader = createShader
        self.shaderSource = shaderSource
        self.compileShader = compileShader
        self.getShaderiv = getShaderiv
        self.getShaderInfoLog = getShaderInfoLog
        self.deleteShader = deleteShader
        self.createProgram = createProgram
        self.attachShader = attachShader
        self.bindAttribLocation = bindAttribLocation
        self.linkProgram = linkProgram
        self.getProgramiv = getProgramiv
        self.getProgramInfoLog = getProgramInfoLog
        self.deleteProgram = deleteProgram
        self.useProgram = useProgram
        self.getUniformLocation = getUniformLocation
        self.uniform1i = uniform1i
        self.uniform1fv = uniform1fv
        self.uniform2fv = uniform2fv
        self.uniform3fv = uniform3fv
        self.uniform4fv = uniform4fv
        self.uniformMatrix2fv = uniformMatrix2fv
        self.uniformMatrix3fv = uniformMatrix3fv
        self.uniformMatrix4fv = uniformMatrix4fv
        self.enableVertexAttribArray = enableVertexAttribArray
        self.disableVertexAttribArray = disableVertexAttribArray
        self.vertexAttribPointer = vertexAttribPointer
        self.drawElements = drawElements
    }
}
