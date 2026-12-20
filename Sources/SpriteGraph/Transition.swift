//
//  Transition.swift
//  SpriteGraph
//

import SpriteCore
import SwiftMath

/// How a presenter changes from one scene to another over time, like SpriteKit's `SKTransition`.
///
/// A transition is a description plus a function of progress: ``frame(progress:outgoing:incoming:viewport:)``
/// composes images of the two scenes, such as those made by
/// ``SpriteRenderBackend/texture(from:)``, into one frame. The effects are drawn from the
/// documented descriptions of SpriteKit's, and the shapes are approximations: the flips turn
/// flat, without perspective, and the doorway scales the new scene up behind the opening doors.
public struct Transition: Sendable {

    /// A side of the screen.
    public enum Direction: Hashable, Sendable {
        case up, down, left, right

        /// Unit step of the direction on the screen, Y down.
        var vector: Vector2 {
            switch self {
            case .up: [0, -1]
            case .down: [0, 1]
            case .left: [-1, 0]
            case .right: [1, 0]
            }
        }
    }

    /// The way one scene gives way to the other.
    public enum Effect: Hashable, Sendable {
        /// The outgoing scene fades out as the new one fades in.
        case crossFade
        /// The outgoing scene fades to a color, then the new scene fades in from it.
        case fade(Color)
        /// The scene turns around its vertical axis, showing the new one on the back.
        case flipHorizontal
        /// The scene turns around its horizontal axis, showing the new one on the back.
        case flipVertical
        /// The new scene pushes the outgoing one off the screen, moving in the direction.
        case push(Direction)
        /// The outgoing scene slides away in the direction, uncovering the new one.
        case reveal(Direction)
        /// The new scene slides over the outgoing one, moving in the direction.
        case moveIn(Direction)
        /// The outgoing scene splits down the middle and its halves part to the sides.
        case doorsOpenHorizontal
        /// The outgoing scene splits across the middle and its halves part up and down.
        case doorsOpenVertical
        /// Two halves of the new scene close from the sides over the outgoing one.
        case doorsCloseHorizontal
        /// Two halves of the new scene close from above and below over the outgoing one.
        case doorsCloseVertical
        /// The outgoing scene's doors open on the new scene, which grows to fill the screen.
        case doorway
    }

    public var effect: Effect

    /// Seconds the transition takes.
    public var duration: Double

    /// Whether the outgoing scene stops advancing while the transition runs; `true` by default,
    /// as in SpriteKit.
    public var pausesOutgoingScene = true

    /// Whether the incoming scene stops advancing while the transition runs; `true` by
    /// default, as in SpriteKit.
    public var pausesIncomingScene = true

    public init(_ effect: Effect, duration: Double) {
        self.effect = effect
        self.duration = duration
    }

    public static func crossFade(duration: Double) -> Transition { Transition(.crossFade, duration: duration) }

    /// A fade through black, unless a color is given.
    public static func fade(to color: Color = .black, duration: Double) -> Transition {
        Transition(.fade(color), duration: duration)
    }

    public static func flipHorizontal(duration: Double) -> Transition { Transition(.flipHorizontal, duration: duration) }
    public static func flipVertical(duration: Double) -> Transition { Transition(.flipVertical, duration: duration) }
    public static func push(_ direction: Direction, duration: Double) -> Transition {
        Transition(.push(direction), duration: duration)
    }
    public static func reveal(_ direction: Direction, duration: Double) -> Transition {
        Transition(.reveal(direction), duration: duration)
    }
    public static func moveIn(_ direction: Direction, duration: Double) -> Transition {
        Transition(.moveIn(direction), duration: duration)
    }
    public static func doorsOpenHorizontal(duration: Double) -> Transition {
        Transition(.doorsOpenHorizontal, duration: duration)
    }
    public static func doorsOpenVertical(duration: Double) -> Transition {
        Transition(.doorsOpenVertical, duration: duration)
    }
    public static func doorsCloseHorizontal(duration: Double) -> Transition {
        Transition(.doorsCloseHorizontal, duration: duration)
    }
    public static func doorsCloseVertical(duration: Double) -> Transition {
        Transition(.doorsCloseVertical, duration: duration)
    }
    public static func doorway(duration: Double) -> Transition { Transition(.doorway, duration: duration) }

    /// The frame the transition shows `progress` of the way through, from 0 (the outgoing
    /// scene) to 1 (the incoming one); values outside are clamped.
    ///
    /// `outgoing` and `incoming` are images of the two scenes the size of the viewport, with
    /// their top row first, such as a backend makes from ``Scene/makeFrame(viewportSize:)``.
    /// `outgoing` is `nil` when there is no scene to leave, and shows as black. Vertices are in
    /// viewport pixels, Y down, to draw over the returned clear color.
    public func frame(progress: Double, outgoing: Texture?, incoming: Texture, viewport: Vector2)
        -> (frame: SpriteFrame, clearColor: Color)
    {
        let t = Float(min(max(progress, 0), 1))
        var canvas = TransitionCanvas(viewport: viewport)
        let full = Rect(origin: .zero, size: viewport)
        let half = viewport * 0.5
        switch effect {
        case .crossFade:
            if let outgoing { canvas.draw(outgoing, at: full) }
            canvas.draw(incoming, at: full, alpha: t)
        case .fade(let color):
            if t < 0.5 {
                if let outgoing { canvas.draw(outgoing, at: full) }
                canvas.fill(full, color: color, alpha: t * 2)
            } else {
                canvas.draw(incoming, at: full)
                canvas.fill(full, color: color, alpha: (1 - t) * 2)
            }
        case .flipHorizontal, .flipVertical:
            // Turned half a turn: the first half shows the front narrowing to an edge, the second
            // the back widening from it.
            let turn = Math.cos(t * Float.pi)
            let showsFront = t < 0.5
            let image: Texture? = showsFront ? outgoing : incoming
            var area = full
            if effect == .flipHorizontal {
                area.size.x = viewport.x * abs(turn)
                area.origin.x = half.x - area.size.x * 0.5
            } else {
                area.size.y = viewport.y * abs(turn)
                area.origin.y = half.y - area.size.y * 0.5
            }
            if let image { canvas.draw(image, at: area) }
        case .push(let direction):
            let step = direction.vector * viewport
            // The incoming scene starts one screen behind the motion.
            if let outgoing { canvas.draw(outgoing, at: full.moved(by: step * t)) }
            canvas.draw(incoming, at: full.moved(by: step * (t - 1)))
        case .reveal(let direction):
            canvas.draw(incoming, at: full)
            if let outgoing { canvas.draw(outgoing, at: full.moved(by: direction.vector * viewport * t)) }
        case .moveIn(let direction):
            if let outgoing { canvas.draw(outgoing, at: full) }
            canvas.draw(incoming, at: full.moved(by: direction.vector * viewport * (t - 1)))
        case .doorsOpenHorizontal:
            canvas.draw(incoming, at: full)
            if let outgoing { canvas.drawDoors(outgoing, viewport: viewport, horizontal: true, offset: t * half.x) }
        case .doorsOpenVertical:
            canvas.draw(incoming, at: full)
            if let outgoing { canvas.drawDoors(outgoing, viewport: viewport, horizontal: false, offset: t * half.y) }
        case .doorsCloseHorizontal:
            if let outgoing { canvas.draw(outgoing, at: full) }
            canvas.drawDoors(incoming, viewport: viewport, horizontal: true, offset: (1 - t) * half.x)
        case .doorsCloseVertical:
            if let outgoing { canvas.draw(outgoing, at: full) }
            canvas.drawDoors(incoming, viewport: viewport, horizontal: false, offset: (1 - t) * half.y)
        case .doorway:
            let scale = 0.5 + 0.5 * t
            let size = viewport * scale
            canvas.draw(incoming, at: Rect(origin: half - size * 0.5, size: size))
            if let outgoing { canvas.drawDoors(outgoing, viewport: viewport, horizontal: true, offset: t * half.x) }
        }
        return (canvas.makeFrame(), .black)
    }
}

private extension Rect {

    func moved(by offset: Vector2) -> Rect {
        Rect(origin: origin + offset, size: size)
    }
}

/// Collects the textured and plain quads of one transition frame, in drawing order.
private struct TransitionCanvas {

    let viewport: Vector2
    private var frame = SpriteFrame()

    init(viewport: Vector2) {
        self.viewport = viewport
    }

    func makeFrame() -> SpriteFrame { frame }

    /// Draws a scene image stretched over `area`, or the part of it `uv` names, in unit
    /// coordinates of the image.
    mutating func draw(_ texture: Texture, at area: Rect, uv: Rect = .unit, alpha: Float = 1) {
        let source = texture.uvRect
        let rect = Rect(origin: source.origin + uv.origin * source.size, size: uv.size * source.size)
        add(area, id: texture.id, color: Color(white: 1, alpha: alpha),
            uvs: [rect.min, Vector2(rect.maxX, rect.minY), rect.max, Vector2(rect.minX, rect.maxY)])
    }

    mutating func fill(_ area: Rect, color: Color, alpha: Float) {
        var color = color
        color.alpha *= alpha
        add(area, id: .none, color: color, uvs: Array(repeating: .zero, count: 4))
    }

    /// Draws the image as two halves, each moved away from the middle by `offset` pixels.
    mutating func drawDoors(_ texture: Texture, viewport: Vector2, horizontal: Bool, offset: Float) {
        if horizontal {
            let width = viewport.x * 0.5
            draw(texture, at: Rect(x: -offset, y: 0, width: width, height: viewport.y),
                 uv: Rect(x: 0, y: 0, width: 0.5, height: 1))
            draw(texture, at: Rect(x: width + offset, y: 0, width: width, height: viewport.y),
                 uv: Rect(x: 0.5, y: 0, width: 0.5, height: 1))
        } else {
            let height = viewport.y * 0.5
            draw(texture, at: Rect(x: 0, y: -offset, width: viewport.x, height: height),
                 uv: Rect(x: 0, y: 0, width: 1, height: 0.5))
            draw(texture, at: Rect(x: 0, y: height + offset, width: viewport.x, height: height),
                 uv: Rect(x: 0, y: 0.5, width: 1, height: 0.5))
        }
    }

    private mutating func add(_ area: Rect, id: TextureID, color: Color, uvs: [Vector2]) {
        let base = UInt32(frame.vertices.count)
        let corners = [area.min, Vector2(area.maxX, area.minY), area.max, Vector2(area.minX, area.maxY)]
        for index in 0 ..< 4 {
            frame.vertices.append(SpriteVertex(position: corners[index], color: color, texCoord: uvs[index]))
        }
        let start = frame.indices.count
        frame.indices += [base, base + 1, base + 2, base, base + 2, base + 3]
        frame.batches.append(DrawBatch(texture: id, blendMode: .alpha, indexRange: start ..< start + 6))
    }
}
