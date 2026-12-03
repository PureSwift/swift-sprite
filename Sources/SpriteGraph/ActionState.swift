//
//  ActionState.swift
//  SpriteGraph
//

import SpriteCore
import SpriteMath
import SpritePhysics

/// Mutable running state of an ``Action`` on a specific node.
protocol ActionState: AnyObject {

    /// Advances by `dt` seconds.
    ///
    /// - Returns: Unused seconds once the action completes, or `nil` while still running.
    func advance(_ node: Node, by dt: Double) -> Double?

    func cancel(_ node: Node)
}

extension ActionState {
    func cancel(_ node: Node) { }
}

/// Tolerance for floating point accumulation when deciding completion.
private let epsilon = 1e-9

extension Action {

    func makeState() -> any ActionState {
        let base = makeBaseState()
        guard speed != 1 || timingMode != .linear else { return base }
        return ModifiedState(base, seconds: seconds, speed: speed, timingMode: timingMode)
    }

    private func makeBaseState() -> any ActionState {
        switch kind {
        case let .move(by: delta):
            return incremental { node, step in node.position += delta * step }
        case let .moveTo(x, y):
            return interpolating(from: { $0.position }) { node, start, t in
                let target = Vector2(x ?? start.x, y ?? start.y)
                node.position = start + (target - start) * t
            }
        case let .follow(path, asOffset, orientToPath):
            let length = path.length
            return interpolating(from: { $0.position }) { node, start, t in
                guard let (point, direction) = path.point(at: length * t) else { return }
                node.position = asOffset ? start + point : point
                // SpriteKit turns the node only once the action is under way.
                if orientToPath, t > 0, let direction {
                    node.zRotation = Math.atan2(direction.y, direction.x) - .pi / 2
                }
            }
        case let .reach(target, root):
            return interpolating(from: { node -> (ReachSolver, [Float])? in
                // Without its root, an action made with one reaches for nothing.
                if root != nil, root?.node == nil { return nil }
                let solver = ReachSolver(end: node, root: root?.node)
                guard !solver.joints.isEmpty, let point = target.point(in: solver.top) else { return nil }
                return (solver, solver.solve(toward: point))
            }) { _, reach, t in
                guard let (solver, rotations) = reach else { return }
                solver.apply(rotations, at: t)
            }
        case let .rotate(by: radians):
            return incremental { node, step in node.zRotation += radians * step }
        case let .rotateTo(target, shortestUnitArc):
            return interpolating(from: { $0.zRotation }) { node, start, t in
                var delta = target - start
                if shortestUnitArc {
                    let twoPi = 2 * Float.pi
                    delta = delta - twoPi * (delta / twoPi).rounded()
                }
                node.zRotation = start + delta * t
            }
        case let .scale(by: factor):
            return interpolating(from: { $0.scale }) { node, start, t in
                node.scale = start + (start * factor - start) * t
            }
        case let .scaleTo(x, y):
            return interpolating(from: { $0.scale }) { node, start, t in
                if let x { node.scale.x = start.x + (x - start.x) * t }
                if let y { node.scale.y = start.y + (y - start.y) * t }
            }
        case let .scaleToSize(size):
            return interpolating(from: { node -> (Vector2, Vector2) in
                let start = node.scale
                guard let sprite = node as? Sprite else { return (start, start) }
                var target = start
                for axis in 0..<2 where sprite.size[axis] != 0 {
                    let value = size[axis] / sprite.size[axis]
                    if value.isFinite { target[axis] = value }
                }
                return (start, target)
            }) { node, values, t in
                guard node is Sprite else { return }
                node.scale = values.0 + (values.1 - values.0) * t
            }
        case let .changeSpeed(value, relative):
            return interpolating(from: { $0.speed }) { node, start, t in
                let target = relative ? start * value : value
                node.speed = start + (target - start) * t
            }
        case let .audio(control):
            return instant { node in
                guard let audio = node as? AudioNode else { return }
                switch control {
                case .play: audio.play()
                case .pause: audio.pause()
                case .stop: audio.stop()
                }
            }
        case let .audioProperty(property, value, relative: true):
            return incremental { node, step in
                guard let audio = node as? AudioNode else { return }
                property.set(property.value(of: audio) + value * step, on: audio)
            }
        case let .audioProperty(property, value, relative: false):
            return interpolating(from: { ($0 as? AudioNode).map(property.value(of:)) ?? 0 }) { node, start, t in
                guard let audio = node as? AudioNode else { return }
                property.set(start + (value - start) * t, on: audio)
            }
        case let .impulse(impulse, point):
            return incremental { node, step in
                guard impulse != .zero, step != 0 else { return }
                // The point is in the scene, where the body is.
                node.physicsBody?.applyImpulse(impulse * step, at: point)
            }
        case let .angularImpulse(impulse):
            return incremental { node, step in
                guard impulse != 0, step != 0 else { return }
                node.physicsBody?.applyAngularImpulse(impulse * step)
            }
        case let .changeMass(value, relative):
            // SpriteKit works out the change at the start and adds it a step at a time.
            return accumulating(from: { node in
                node.physicsBody.map { relative ? value : value - $0.mass } ?? 0
            }) { node, delta in
                guard let body = node.physicsBody else { return }
                // SpriteKit keeps a body's mass at least a hundred-thousandth.
                body.mass = max(body.mass + delta, 1e-5)
            }
        case let .changeCharge(value, relative):
            return accumulating(from: { node in
                node.physicsBody.map { relative ? value : value - $0.charge } ?? 0
            }) { node, delta in node.physicsBody?.charge += delta }
        case let .fieldStrength(target, relative: false):
            return interpolating(from: { ($0 as? FieldNode)?.strength ?? 0 }) { node, start, t in
                (node as? FieldNode)?.strength = start + (target - start) * t
            }
        case let .fieldStrength(factor, relative: true):
            return scaling(by: factor) { node, ratio in (node as? FieldNode)?.strength *= ratio }
        case let .fieldFalloff(target, relative: false):
            return interpolating(from: { ($0 as? FieldNode)?.falloff ?? 0 }) { node, start, t in
                (node as? FieldNode)?.falloff = start + (target - start) * t
            }
        case let .fieldFalloff(factor, relative: true):
            return scaling(by: factor) { node, ratio in (node as? FieldNode)?.falloff *= ratio }
        case let .fade(by: delta):
            return incremental { node, step in node.alpha += delta * step }
        case let .fadeTo(target, _):
            return interpolating(from: { $0.alpha }) { node, start, t in
                node.alpha = start + (target - start) * t
            }
        case let .resize(width, height):
            return interpolating(from: { ($0 as? Sprite)?.size ?? .zero }) { node, start, t in
                guard let sprite = node as? Sprite else { return }
                if let width { sprite.size.x = start.x + (width - start.x) * t }
                if let height { sprite.size.y = start.y + (height - start.y) * t }
            }
        case let .resizeBy(delta):
            return incremental { node, step in
                guard let sprite = node as? Sprite else { return }
                sprite.size += delta * step
            }
        case let .colorize(color, blendFactor):
            return interpolating(from: { node -> (Color, Float) in
                switch node {
                case let sprite as Sprite: (sprite.color, sprite.colorBlendFactor)
                case let label as Label: (label.color, 1)
                default: (.white, 0)
                }
            }) { node, start, t in
                let targetColor = color ?? start.0
                let mixed = start.0.mix(with: targetColor, fraction: t)
                switch node {
                case let sprite as Sprite:
                    sprite.color = mixed
                    sprite.colorBlendFactor = start.1 + (blendFactor - start.1) * t
                case let label as Label:
                    label.color = mixed
                default:
                    break
                }
            }
        case let .animate(textures, resize, restore, normal):
            return TextureAnimationState(textures: textures, seconds: seconds, resize: resize, restore: restore, normal: normal)
        case let .setTexture(texture, resize, normal):
            return instant { node in
                guard let sprite = node as? Sprite else { return }
                if normal { sprite.normalTexture = texture } else { sprite.texture = texture }
                if resize { sprite.size = texture.size }
            }
        case let .warp(grids, times, restore):
            let seconds = seconds
            return interpolating(from: { Self.warpable($0)?.warpGeometry }) { node, start, t in
                guard let warpable = Self.warpable(node) else { return }
                warpable.warpGeometry = Self.warp(from: start, through: grids, times: times, restore: restore,
                    at: Double(t) * seconds, finished: t >= 1)
            }
        case let .hide(hidden):
            return instant { $0.isHidden = hidden }
        case .wait:
            return IntervalState(seconds: seconds) { _ in { _, _ in } }
        case let .run(block):
            #if $Embedded
            return instant(block.function)
            #else
            return instant(block)
            #endif
        case let .runOn(action, path, every, key):
            return instant { node in
                if every {
                    for target in node.nodes(matching: path) { target.run(action, withKey: key) }
                } else {
                    node.childNode(withName: path)?.run(action)
                }
            }
        case let .custom(block):
            let seconds = seconds
            return IntervalState(seconds: seconds) { _ in
                #if $Embedded
                { node, t in block.function(node, .seconds(seconds * t)) }
                #else
                { node, t in block(node, .seconds(seconds * t)) }
                #endif
            }
        case .removeFromParent:
            return instant { $0.removeFromParent() }
        case let .sequence(actions):
            return SequenceState(actions)
        case let .group(actions):
            return GroupState(actions)
        case let .repeat(action, count):
            return RepeatState(action, count: count)
        }
    }

    /// The node as a ``Warpable``. Embedded Swift can't look up a conformance while running, so
    /// there it finds SpriteGraph's own: ``Sprite`` and ``EffectNode``.
    private static func warpable(_ node: Node) -> (any Warpable)? {
        #if $Embedded
        if let sprite = node as? Sprite { return sprite }
        return node as? EffectNode
        #else
        return node as? any Warpable
        #endif
    }

    /// The grid `time` seconds into a warp animation that started from `start`.
    static func warp(from start: WarpGeometryGrid?, through grids: [WarpGeometryGrid], times: [Double], restore: Bool,
                     at time: Double, finished: Bool) -> WarpGeometryGrid? {
        if finished { return restore ? start : grids.last }
        var previous = start
        var previousTime = 0.0
        for (grid, end) in zip(grids, times) {
            if time < end {
                guard let previous else { return grid }
                let fraction = Float((time - previousTime) / (end - previousTime))
                return previous.interpolated(to: grid, fraction: fraction) ?? grid
            }
            previous = grid
            previousTime = end
        }
        return grids.last
    }

    /// State applying `step` (the change in progress since the last frame) each frame.
    private func incremental(_ apply: @escaping (Node, Float) -> Void) -> any ActionState {
        IntervalState(seconds: seconds) { _ in
            var last: Float = 0
            return { node, t in
                let progress = Float(t)
                apply(node, progress - last)
                last = progress
            }
        }
    }

    /// State working out a change when first run, then adding it a step at a time.
    private func accumulating(
        from change: @escaping (Node) -> Float,
        _ apply: @escaping (Node, Float) -> Void
    ) -> any ActionState {
        IntervalState(seconds: seconds) { node in
            let total = change(node)
            var last: Float = 0
            return { node, t in
                let progress = Float(t)
                let step = progress - last
                last = progress
                if step != 0 { apply(node, total * step) }
            }
        }
    }

    /// State growing a value toward `factor` times itself, by the ratio each step adds, so changes
    /// made meanwhile are scaled too.
    private func scaling(by factor: Float, _ apply: @escaping (Node, Float) -> Void) -> any ActionState {
        IntervalState(seconds: seconds) { _ in
            var last: Float = 1
            return { node, t in
                let current = 1 + (factor - 1) * Float(t)
                // Once the value reaches zero no ratio brings it back.
                if last != 0, current != last { apply(node, current / last) }
                last = current
            }
        }
    }

    /// State capturing a starting value when first run, then interpolating from it.
    private func interpolating<Value>(
        from start: @escaping (Node) -> Value,
        _ apply: @escaping (Node, Value, Float) -> Void
    ) -> any ActionState {
        IntervalState(seconds: seconds) { node in
            let initial = start(node)
            return { node, t in apply(node, initial, Float(t)) }
        }
    }

    private func instant(_ apply: @escaping (Node) -> Void) -> any ActionState {
        IntervalState(seconds: 0) { _ in { node, _ in apply(node) } }
    }
}

// MARK: - States

/// Captures the original texture only when playback actually starts.
final class TextureAnimationState: ActionState {
    private let textures: [Texture]
    private let seconds: Double
    private let resize: Bool
    private let restore: Bool
    private let normal: Bool
    private var original: (texture: Texture?, size: Vector2)?
    private var started = false
    private var finished = false
    private var elapsed: Double = 0

    /// Plays `textures` on a sprite's texture, or with `normal` on its normal texture.
    init(textures: [Texture], seconds: Double, resize: Bool, restore: Bool, normal: Bool) {
        self.textures = textures
        self.seconds = seconds
        self.resize = resize
        self.restore = restore
        self.normal = normal
    }

    private func apply(_ texture: Texture, to sprite: Sprite) {
        if normal { sprite.normalTexture = texture } else { sprite.texture = texture }
        if resize { sprite.size = texture.size }
    }

    /// As in SpriteKit, finishing puts back the size the sprite had, not its texture's size, and
    /// cancelling puts back only the texture.
    private func restoreOriginal(to sprite: Sprite, size: Bool) {
        guard let original else { return }
        if normal { sprite.normalTexture = original.texture } else { sprite.texture = original.texture }
        if resize, size { sprite.size = original.size }
    }

    func advance(_ node: Node, by dt: Double) -> Double? {
        guard !finished else { return dt }
        elapsed += dt
        let complete = elapsed >= seconds - epsilon
        if let sprite = node as? Sprite, !textures.isEmpty {
            if !started { original = (normal ? sprite.normalTexture : sprite.texture, sprite.size); started = true }
            let progress = seconds > 0 ? min(elapsed / seconds, 1) : 1
            let frame = min(Int(progress * Double(textures.count)), textures.count - 1)
            if complete && restore { restoreOriginal(to: sprite, size: true) } else { apply(textures[frame], to: sprite) }
        }
        finished = complete
        return complete ? max(elapsed - seconds, 0) : nil
    }

    func cancel(_ node: Node) {
        guard !finished else { return }
        finished = true
        if started, restore, let sprite = node as? Sprite { restoreOriginal(to: sprite, size: false) }
    }
}

/// Leaf action interpolating progress `0...1` over a fixed duration.
final class IntervalState: ActionState {

    typealias Update = (Node, Double) -> Void

    let seconds: Double
    private let start: (Node) -> Update
    private var update: Update?
    private var elapsed: Double = 0

    init(seconds: Double, start: @escaping (Node) -> Update) {
        self.seconds = seconds
        self.start = start
    }

    func advance(_ node: Node, by dt: Double) -> Double? {
        let update = self.update ?? start(node)
        self.update = update
        elapsed += dt
        let t = seconds > 0 ? min(elapsed / seconds, 1) : 1
        update(node, t)
        return elapsed >= seconds - epsilon ? max(elapsed - seconds, 0) : nil
    }
}

/// Runs actions one after another, carrying leftover time into the next.
final class SequenceState: ActionState {

    private let actions: [Action]
    private var index = 0
    private var current: (any ActionState)?

    init(_ actions: [Action]) {
        self.actions = actions
    }

    private var cancelled = false

    func cancel(_ node: Node) {
        cancelled = true
        current?.cancel(node)
    }

    func advance(_ node: Node, by dt: Double) -> Double? {
        guard !cancelled else { return nil }
        var remaining = dt
        while !cancelled, index < actions.count {
            let state = current ?? actions[index].makeState()
            current = state
            guard let leftover = state.advance(node, by: remaining) else { return nil }
            remaining = leftover
            index += 1
            current = nil
        }
        return remaining
    }
}

/// Runs actions simultaneously; completes when all have completed.
final class GroupState: ActionState {

    private var states: [any ActionState]
    private var finished: [Bool]

    init(_ actions: [Action]) {
        self.states = actions.map { $0.makeState() }
        self.finished = Array(repeating: false, count: actions.count)
    }

    private var cancelled = false

    func cancel(_ node: Node) {
        cancelled = true
        for index in states.indices where !finished[index] { states[index].cancel(node) }
    }

    func advance(_ node: Node, by dt: Double) -> Double? {
        guard !cancelled else { return nil }
        var leftover = dt
        for index in states.indices where !finished[index] {
            guard !cancelled else { return nil }
            if let remaining = states[index].advance(node, by: dt) {
                finished[index] = true
                leftover = min(leftover, remaining)
            }
        }
        return finished.allSatisfy { $0 } ? leftover : nil
    }
}

/// Repeats an action a fixed number of times, or forever when `count` is `nil`.
final class RepeatState: ActionState {

    private let action: Action
    private let count: Int?
    private var iteration = 0
    private var current: (any ActionState)?

    init(_ action: Action, count: Int?) {
        self.action = action
        self.count = count
    }

    private var cancelled = false

    func cancel(_ node: Node) {
        cancelled = true
        current?.cancel(node)
    }

    func advance(_ node: Node, by dt: Double) -> Double? {
        guard !cancelled else { return nil }
        var remaining = dt
        while !cancelled, count.map({ iteration < $0 }) ?? true {
            let state = current ?? action.makeState()
            current = state
            guard let leftover = state.advance(node, by: remaining) else { return nil }
            iteration += 1
            current = nil
            remaining = leftover
            // An instantaneous action repeated forever runs once per frame.
            if count == nil, action.scaledSeconds <= epsilon { return nil }
        }
        return remaining
    }
}

/// Applies an action's speed and timing mode by remapping time passed to its base state.
final class ModifiedState: ActionState {

    private let base: any ActionState
    private let seconds: Double
    private let speed: Double
    private let timingMode: Action.TimingMode
    private var elapsed: Double = 0
    private var warped: Double = 0

    init(_ base: any ActionState, seconds: Double, speed: Double, timingMode: Action.TimingMode) {
        self.base = base
        self.seconds = seconds
        self.speed = speed
        self.timingMode = timingMode
    }

    func cancel(_ node: Node) { base.cancel(node) }

    func advance(_ node: Node, by dt: Double) -> Double? {
        guard speed > 0 else { return nil }
        // Timing curves only apply to finite, non-zero durations.
        guard seconds.isFinite, seconds > 0, timingMode != .linear else {
            return base.advance(node, by: dt * speed).map { $0 / speed }
        }
        let wallDuration = seconds / speed
        elapsed += dt
        let t = min(elapsed / wallDuration, 1)
        let target = timingMode.apply(t) * seconds
        let step = target - warped
        warped = target
        let result = base.advance(node, by: t >= 1 ? step + epsilon : step)
        if t >= 1 {
            return elapsed - wallDuration
        }
        return result.map { _ in 0 }
    }
}
