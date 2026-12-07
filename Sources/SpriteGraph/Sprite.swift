//
//  Sprite.swift
//  SpriteGraph
//

import SpriteCore
import SpriteMath

/// Node that draws a textured or solid-color rectangle.
@export(interface)
open class Sprite: Node {

    public var texture: Texture?

    /// Size in the node's coordinate space, before `scale`.
    public var size: Vector2

    /// Normalized point of the sprite placed at `position`.
    public var anchorPoint = Vector2(0.5, 0.5)

    public var color: Color

    /// Strength of the ``color`` tint applied to the texture (0 = untinted).
    ///
    /// Tinting is multiplicative: the texture is multiplied by
    /// `white.mix(with: color, fraction: colorBlendFactor)`.
    public var colorBlendFactor: Float = 0

    public var blendMode: BlendMode = .alpha

    /// The categories of ``LightNode``s that light this sprite. With `0`, the default, or when
    /// no enabled light in its categories is in the scene, it draws unlit.
    public var lightingBitMask: UInt32 = 0

    /// A normal map giving the surface direction at each point, for lights to shade; without
    /// one, lit sprites face straight out of the screen.
    public var normalTexture: Texture?

    /// The categories of ``LightNode``s this sprite casts shadows from: what the sprite's
    /// opaque pixels hide from the light, among everything at a z position of `0` or below, is
    /// mixed with the light's ``LightNode/shadowColor``, as in SpriteKit. Backends without
    /// programmable shading draw no shadows.
    public var shadowCastBitMask: UInt32 = 0

    /// SpriteKit's mask of lights whose shadows fall on the sprite. SpriteKit shadows what is
    /// at a z position of `0` or below regardless, and so does this.
    public var shadowedBitMask: UInt32 = 0

    /// A custom fragment shader to draw with in place of the default shading and lighting.
    public var shader: Shader?

    /// This sprite's values for its ``shader``'s attributes, by name.
    public var attributeValues: [String: ShaderValue] = [:]

    public func setValue(_ value: ShaderValue, forAttribute name: String) {
        attributeValues[name] = value
    }

    public func value(forAttribute name: String) -> ShaderValue? {
        attributeValues[name]
    }

    /// The grid distorting the sprite, across its frame; it takes the place of
    /// ``centerRect`` slicing.
    public var warpGeometry: WarpGeometryGrid?

    public var subdivisionLevels = 2

    /// Stretchable region of the texture for 9-patch scaling, in unit coordinates
    /// of the texture with the origin at the top-left. `Rect.unit` disables slicing.
    public var centerRect: Rect = .unit

    public init(texture: Texture?, color: Color = .white, size: Vector2? = nil) {
        self.texture = texture
        self.color = color
        self.size = size ?? texture?.size ?? .zero
        super.init()
    }

    public convenience init(texture: Texture) {
        self.init(texture: texture, color: .white, size: nil)
    }

    /// Creates an untextured, solid-color sprite.
    public convenience init(color: Color, size: Vector2) {
        self.init(texture: nil, color: color, size: size)
        colorBlendFactor = 1
    }

    /// Resets ``size`` to the texture's pixel size.
    public func scaleToTextureSize() {
        if let texture {
            size = texture.size
        }
    }

    open override var localBounds: Rect? {
        Rect(origin: -anchorPoint * size, size: size)
    }

    /// Vertex color combining tint for textured sprites, or the fill for untextured ones.
    var vertexColor: Color {
        texture == nil ? color : Color.white.mix(with: color, fraction: colorBlendFactor)
    }

    @export(interface)
    open override func draw(in context: inout RenderContext) {
        let custom = shader.map { SpriteShader.custom($0.shading(attributeValues: attributeValues, time: context.time)) }
        if let warpGeometry {
            let shading = custom ?? texture.flatMap { lighting(context: context, texture: $0).map(SpriteShader.lit) }
            context.submit(texture: texture ?? .none, warp: warpGeometry, subdivisionLevels: subdivisionLevels,
                rect: Rect(origin: -anchorPoint * size, size: size), color: vertexColor, blendMode: blendMode,
                shader: shading ?? .standard)
            return
        }
        guard let texture else {
            context.submit(size: size, anchorPoint: anchorPoint, color: color, blendMode: blendMode,
                shader: custom ?? .standard)
            return
        }
        if centerRect == .unit {
            context.submit(texture: texture, size: size, anchorPoint: anchorPoint, color: vertexColor, blendMode: blendMode,
                shader: custom ?? lighting(context: context, texture: texture).map(SpriteShader.lit) ?? .standard)
        } else {
            for slice in nineSliceQuads(texture: texture) {
                context.submit(
                    texture: slice.texture,
                    size: slice.rect.size,
                    offset: .translation(slice.rect.origin),
                    anchorPoint: .zero,
                    color: vertexColor,
                    blendMode: blendMode,
                    shader: custom ?? .standard
                )
            }
        }
    }

    /// The lights this sprite is lit by this frame, or `nil` if it is unlit.
    func lighting(context: RenderContext, texture: Texture) -> Lighting? {
        guard lightingBitMask != 0 else { return nil }
        // As in SpriteKit, a sprite no enabled light reaches draws unlit rather than dark.
        let matching = context.lights.filter { $0.categoryBitMask & lightingBitMask != 0 }
        guard !matching.isEmpty else { return nil }
        var ambient = Color(red: 0, green: 0, blue: 0, alpha: 1)
        for light in matching {
            ambient = Color(red: ambient.red + light.ambient.red, green: ambient.green + light.ambient.green,
                            blue: ambient.blue + light.ambient.blue, alpha: 1)
        }
        // The sprite's rotation on screen, counterclockwise; pixel rows run down, so the
        // render target's angle is the opposite.
        let screen = context.viewTransform * context.transform
        let rotation = -Math.atan2(screen.columns.0.y, screen.columns.0.x)
        let height = Lighting.heightFraction * min(context.viewportSize.x, context.viewportSize.y)
        return Lighting(ambient: ambient, lights: matching.map { $0.light }, height: height, normalTexture: normalTexture,
                        textureRect: texture.uvRect, rotation: rotation)
    }

    /// Splits the sprite into up to nine quads in local coordinates (Y-up).
    ///
    /// Corners keep their texture pixel size, shrinking proportionally when the
    /// sprite is smaller than the fixed borders; edges and center stretch.
    func nineSliceQuads(texture: Texture) -> [(texture: Texture, rect: Rect)] {
        let pixelSize = texture.size
        // Unit-space boundaries of the three columns and rows (rows are top-down in texture space).
        let uCuts: [Float] = [0, centerRect.minX, centerRect.maxX, 1]
        let vCuts: [Float] = [0, centerRect.minY, centerRect.maxY, 1]

        func spans(_ cuts: [Float], texturePixels: Float, length: Float) -> [Float] {
            let start = cuts[1] * texturePixels
            let end = (1 - cuts[2]) * texturePixels
            let fixed = start + end
            let shrink = fixed > length && fixed > 0 ? length / fixed : 1
            return [start * shrink, max(length - fixed, 0), end * shrink]
        }

        let widths = spans(uCuts, texturePixels: pixelSize.x, length: abs(size.x))
        // Texture rows run top-down; local Y runs bottom-up, so reverse the heights.
        let heightsTopDown = spans(vCuts, texturePixels: pixelSize.y, length: abs(size.y))
        let origin = -anchorPoint * size
        let sign = Vector2(size.x < 0 ? -1 : 1, size.y < 0 ? -1 : 1)

        var quads = [(texture: Texture, rect: Rect)]()
        var top = abs(size.y)
        for row in 0 ..< 3 {
            let height = heightsTopDown[row]
            top -= height
            var x: Float = 0
            for column in 0 ..< 3 {
                let width = widths[column]
                defer { x += width }
                guard width > 0, height > 0 else { continue }
                let region = Rect(
                    x: uCuts[column],
                    y: vCuts[row],
                    width: uCuts[column + 1] - uCuts[column],
                    height: vCuts[row + 1] - vCuts[row]
                )
                guard region.width > 0, region.height > 0 else { continue }
                let rect = Rect(origin: origin + Vector2(x, top) * sign, size: Vector2(width, height) * sign)
                quads.append((texture.subtexture(inUnitRect: region), rect))
            }
        }
        return quads
    }
}

// In its own extension, so its witness table isn't `@export(interface)` as the class is: an
// Embedded app that makes a warpable emits a copy of it, which SpriteGraph's would clash with.
extension Sprite: Warpable { }
