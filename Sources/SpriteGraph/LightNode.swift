//
//  LightNode.swift
//  SpriteGraph
//

import SpriteCore

/// A point light that lights sprites whose ``Sprite/lightingBitMask`` shares a bit with its
/// ``categoryBitMask``, like SpriteKit's `SKLightNode`.
///
/// As in SpriteKit, lighting distances follow the render target, not the scene: the light
/// shines from a quarter of the target's shorter side above the sprites, and ``falloff`` fades
/// it past a distance proportional to that side, whatever the scene's scale. Backends without
/// programmable shading draw lit sprites unlit.
@export(interface)
open class LightNode: Node {

    /// Turns the light off without removing it.
    public var isEnabled = true

    /// The color the light adds where it faces a sprite squarely.
    public var lightColor: Color = .white

    /// Light added evenly to the sprites it lights, wherever they are.
    public var ambientColor: Color = .black

    /// How quickly the light fades with distance: `0` doesn't fade; larger values fade nearer,
    /// past `falloffFraction / falloff` of the render target's shorter side, with the square
    /// of the distance.
    public var falloff: Float = 1

    /// Which sprites the light reaches, matched against their ``Sprite/lightingBitMask``, and
    /// which cast its shadows, matched against their ``Sprite/shadowCastBitMask``.
    public var categoryBitMask: UInt32 = 1

    /// The color mixed into what the light's shadows cover, by its alpha; SpriteKit's default
    /// is half-transparent black.
    public var shadowColor = Color(red: 0, green: 0, blue: 0, alpha: 0.5)

    /// The distance, as a fraction of the render target's shorter side, that a falloff of `1`
    /// keeps the light at full strength, as measured from SpriteKit.
    public static let falloffFraction: Float = 0.495

    public override init() {
        super.init()
    }
}

/// A light as the scene found it this frame, in render target pixels.
nonisolated struct SceneLight {
    var categoryBitMask: UInt32
    var light: Lighting.Light
    var ambient: Color
}

extension Scene {

    /// The scene's enabled lights in render target pixels, for lit sprites to draw with.
    func gatherLights(view: Matrix3x3, viewport: Vector2) -> [SceneLight] {
        var lights: [SceneLight] = []
        let side = min(viewport.x, viewport.y)
        func visit(_ node: Node, transform: Matrix3x3) {
            let world = transform * node.localMatrix
            if let light = node as? LightNode, light.isEnabled {
                let radius = light.falloff > 0 ? LightNode.falloffFraction * side / light.falloff : nil
                lights.append(SceneLight(categoryBitMask: light.categoryBitMask,
                    light: Lighting.Light(position: (view * world).transform(point: .zero), color: light.lightColor,
                                          falloffRadius: radius),
                    ambient: light.ambientColor))
            }
            for child in node.children { visit(child, transform: world) }
        }
        for child in children { visit(child, transform: .identity) }
        return lights
    }
}
