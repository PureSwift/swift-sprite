//
//  Action.swift
//  SpriteGraph
//

import SpriteCore

/// Value-type description of an animation or behavior run by a ``Node``.
///
/// Actions are immutable and reusable; each ``Node/run(_:withKey:completion:)``
/// creates independent running state.
///
/// ```swift
/// let pulse = Action.sequence([
///     .scale(to: 1.2, duration: .milliseconds(150)),
///     .scale(to: 1.0, duration: .milliseconds(150)),
/// ]).timingMode(.easeInEaseOut)
/// node.run(.repeatForever(pulse))
/// ```
nonisolated public struct Action: Sendable {

    /// Easing applied to an action's progress.
    nonisolated public enum TimingMode: Hashable, Sendable {
        case linear
        case easeIn
        case easeOut
        case easeInEaseOut

        /// Maps linear progress `t` in `0...1` to eased progress, along SpriteKit's measured curves:
        /// ease-in is `t²(2 − t)`, ease-out mirrors it, and ease-in-ease-out is `t²(3 − 2t)`.
        public func apply(_ t: Double) -> Double {
            switch self {
            case .linear: t
            case .easeIn: t * t * (2 - t)
            case .easeOut: 1 - (1 - t) * (1 - t) * (1 + t)
            case .easeInEaseOut: t * t * (3 - 2 * t)
            }
        }
    }

    #if $Embedded
    // Embedded Swift has no main actor; everything runs where the scene does, on one thread, so
    // blocks needn't be Sendable and can capture nodes.

    /// Callback invoked with the node running the action.
    public typealias Block = (Node) -> Void

    /// Callback invoked with the node and elapsed time of a custom action.
    public typealias CustomBlock = (Node, Duration) -> Void

    /// Callback invoked when an action a node runs completes.
    public typealias Completion = () -> Void
    #else
    /// Callback invoked on the main actor with the node running the action.
    public typealias Block = @MainActor @Sendable (Node) -> Void

    /// Callback invoked with the node and elapsed time of a custom action.
    public typealias CustomBlock = @MainActor @Sendable (Node, Duration) -> Void

    /// Callback invoked on the main actor when an action a node runs completes.
    public typealias Completion = @MainActor () -> Void
    #endif

    nonisolated indirect enum Kind: Sendable {
        case move(by: Vector2)
        case moveTo(x: Float?, y: Float?)
        case follow(FollowPath, asOffset: Bool, orientToPath: Bool)
        case reach(ReachTarget, root: NodeReference?)
        case rotate(by: Float)
        case rotateTo(Float, shortestUnitArc: Bool)
        case scale(by: Vector2)
        case scaleTo(x: Float?, y: Float?)
        case scaleToSize(Vector2)
        case fade(by: Float)
        case fadeTo(Float, fadesInOrOut: Bool)
        case changeSpeed(Float, relative: Bool)
        case resize(width: Float?, height: Float?)
        case resizeBy(Vector2)
        case colorize(Color?, blendFactor: Float)
        case animate([Texture], resize: Bool, restore: Bool, normal: Bool)
        case setTexture(Texture, resize: Bool, normal: Bool)
        case warp([WarpGeometryGrid], times: [Double], restore: Bool)
        case hide(Bool)
        case wait
        #if $Embedded
        case run(ActionBlock<Block>)
        case runOn(Action, path: String, every: Bool, key: String?)
        case custom(ActionBlock<CustomBlock>)
        #else
        case run(Block)
        case runOn(Action, path: String, every: Bool, key: String?)
        case custom(CustomBlock)
        #endif
        case removeFromParent
        case audio(AudioControl)
        case audioProperty(AudioProperty, Float, relative: Bool)
        case impulse(Vector2, at: Vector2?)
        case angularImpulse(Float)
        case changeMass(Float, relative: Bool)
        case changeCharge(Float, relative: Bool)
        case fieldStrength(Float, relative: Bool)
        case fieldFalloff(Float, relative: Bool)
        case sequence([Action])
        case group([Action])
        case `repeat`(Action, count: Int?)
    }

    let kind: Kind

    /// Duration in seconds; `.infinity` for ``repeatForever(_:)``.
    let seconds: Double

    public private(set) var timingMode: TimingMode = .linear

    public private(set) var speed: Double = 1

    init(_ kind: Kind, seconds: Double) {
        self.kind = kind
        self.seconds = max(seconds, 0)
    }

    init(_ kind: Kind, duration: Duration) {
        self.init(kind, seconds: duration.seconds)
    }

    /// Total duration at normal speed; `nil` if the action repeats forever.
    public var duration: Duration? {
        guard seconds.isFinite else { return nil }
        return .seconds(seconds / speed)
    }

    /// Effective duration in seconds including ``speed``.
    var scaledSeconds: Double {
        speed > 0 ? seconds / speed : .infinity
    }
}

// MARK: - Modifiers

nonisolated public extension Action {

    /// Returns a copy with the given easing applied over its whole duration.
    func timingMode(_ mode: TimingMode) -> Action {
        var copy = self
        copy.timingMode = mode
        return copy
    }

    /// Returns a copy that runs `speed` times faster.
    func speed(_ speed: Double) -> Action {
        var copy = self
        copy.speed = max(speed, 0)
        return copy
    }

    /// The action that undoes this one, as SpriteKit's `reversed()` makes it.
    ///
    /// As measured from SpriteKit:
    /// - Moving, turning, scaling and resizing by an amount go back by it, a scale by its
    ///   reciprocal, keeping the timing mode and speed. Following a path goes back along it,
    ///   from wherever the node is when it's an offset.
    /// - Actions to a value do nothing for their duration, and a change of speed or field
    ///   strength to a value does nothing at once.
    /// - Fading in and out swap, fading to an alpha fades to it, and fading by an amount fades
    ///   back by it, at once. Changing speed, field strength or falloff by a factor changes it by
    ///   the reciprocal at once, and a factor of 0 stays 0.
    /// - Colorizing heads for the opposite of each of its color's channels and blend factor.
    /// - A texture animation plays its frames backwards. Hiding and unhiding swap.
    /// - A sequence runs its actions reversed in reverse order, and a group and a repeat run
    ///   theirs reversed; each starts again with linear timing and a speed of 1.
    /// - Running an action on other nodes runs it reversed.
    /// - Warps, reaching, physics and audio actions, textures, waits, blocks, custom actions and
    ///   removal are unchanged.
    func reversed() -> Action {
        func with(_ kind: Kind, seconds: Double? = nil) -> Action {
            var copy = Action(kind, seconds: seconds ?? self.seconds)
            copy.timingMode = timingMode
            copy.speed = speed
            return copy
        }
        func reciprocal(_ value: Float) -> Float { value == 0 ? 0 : 1 / value }
        switch kind {
        case let .move(by: delta): return with(.move(by: -delta))
        case let .follow(path, asOffset, orientToPath):
            return with(.follow(path.reversed(asOffset: asOffset), asOffset: asOffset, orientToPath: orientToPath))
        case let .rotate(by: radians): return with(.rotate(by: -radians))
        case let .scale(by: factor): return with(.scale(by: Vector2(reciprocal(factor.x), reciprocal(factor.y))))
        case let .resizeBy(delta): return with(.resizeBy(-delta))
        case .moveTo, .rotateTo, .scaleTo, .scaleToSize, .resize: return with(.wait)
        case let .fade(by: delta): return with(.fade(by: -delta), seconds: 0)
        case let .fadeTo(alpha, fadesInOrOut):
            return with(.fadeTo(fadesInOrOut ? 1 - alpha : alpha, fadesInOrOut: fadesInOrOut), seconds: 0)
        case let .changeSpeed(factor, relative: true): return with(.changeSpeed(reciprocal(factor), relative: true), seconds: 0)
        case let .fieldStrength(factor, relative: true): return with(.fieldStrength(reciprocal(factor), relative: true), seconds: 0)
        case let .fieldFalloff(factor, relative: true): return with(.fieldFalloff(reciprocal(factor), relative: true), seconds: 0)
        case .changeSpeed(_, relative: false), .fieldStrength(_, relative: false), .fieldFalloff(_, relative: false):
            return with(.wait, seconds: 0)
        case let .colorize(color, blendFactor):
            let opposite = color.map { Color(red: 1 - $0.red, green: 1 - $0.green, blue: 1 - $0.blue, alpha: 1 - $0.alpha) }
            return with(.colorize(opposite, blendFactor: 1 - blendFactor))
        case let .animate(textures, resize, restore, normal):
            return with(.animate(textures.reversed(), resize: resize, restore: restore, normal: normal))
        case let .hide(hidden): return with(.hide(!hidden))
        case let .runOn(action, path, every, key): return with(.runOn(action.reversed(), path: path, every: every, key: key))
        case let .sequence(actions): return .sequence(actions.reversed().map { $0.reversed() })
        case let .group(actions): return .group(actions.map { $0.reversed() })
        case let .repeat(action, count):
            return count.map { .repeat(action.reversed(), count: $0) } ?? .repeatForever(action.reversed())
        case .reach, .setTexture, .warp, .wait, .run, .custom, .removeFromParent, .audio, .audioProperty,
             .impulse, .angularImpulse, .changeMass, .changeCharge:
            return self
        }
    }
}

// MARK: - Physics

nonisolated public extension Action {

    /// Pushes the node's physics body with a force for the duration, as calling
    /// ``PhysicsBody/applyForce(_:at:)`` every frame would, like `SKAction.applyForce(_:duration:)`.
    ///
    /// The force is given to the body as impulses: each frame, the force times the time that frame
    /// covers. A timing mode moves the push toward the start or end, and a speed shortens it while
    /// giving the same total, as SpriteKit's does. A zero duration pushes nothing.
    static func applyForce(_ force: Vector2, duration: Duration) -> Action {
        Action(.impulse(force * Float(duration.seconds), at: nil), duration: duration)
    }

    /// Pushes the body at a point in the scene's coordinates, which may turn it.
    static func applyForce(_ force: Vector2, at point: Vector2, duration: Duration) -> Action {
        Action(.impulse(force * Float(duration.seconds), at: point), duration: duration)
    }

    /// Turns the node's physics body with a torque for the duration, like
    /// `SKAction.applyTorque(_:duration:)`.
    static func applyTorque(_ torque: Float, duration: Duration) -> Action {
        Action(.angularImpulse(torque * Float(duration.seconds)), duration: duration)
    }

    /// Spreads an impulse evenly over the duration, the same as a force of `impulse / duration`, like
    /// `SKAction.applyImpulse(_:duration:)`. As in SpriteKit, a zero duration applies nothing.
    static func applyImpulse(_ impulse: Vector2, duration: Duration) -> Action {
        Action(.impulse(duration.seconds > 0 ? impulse : .zero, at: nil), duration: duration)
    }

    /// Spreads an impulse over the duration at a point in the scene's coordinates.
    static func applyImpulse(_ impulse: Vector2, at point: Vector2, duration: Duration) -> Action {
        Action(.impulse(duration.seconds > 0 ? impulse : .zero, at: point), duration: duration)
    }

    /// Spreads an angular impulse over the duration, like `SKAction.applyAngularImpulse(_:duration:)`.
    static func applyAngularImpulse(_ impulse: Float, duration: Duration) -> Action {
        Action(.angularImpulse(duration.seconds > 0 ? impulse : 0), duration: duration)
    }

    /// Changes the physics body's mass to a value, like `SKAction.changeMass(to:duration:)`.
    ///
    /// As in SpriteKit, the change is worked out when the action starts and added a step at a time,
    /// so the body's mass set meanwhile is kept and the change added to it.
    static func changeMass(to mass: Float, duration: Duration) -> Action {
        Action(.changeMass(mass, relative: false), duration: duration)
    }

    /// Adds to the physics body's mass over the duration.
    static func changeMass(by delta: Float, duration: Duration) -> Action {
        Action(.changeMass(delta, relative: true), duration: duration)
    }

    /// Changes the physics body's charge to a value, added a step at a time as mass is.
    static func changeCharge(to charge: Float, duration: Duration) -> Action {
        Action(.changeCharge(charge, relative: false), duration: duration)
    }

    /// Adds to the physics body's charge over the duration.
    static func changeCharge(by delta: Float, duration: Duration) -> Action {
        Action(.changeCharge(delta, relative: true), duration: duration)
    }

    /// Changes a ``FieldNode``'s strength to a value, like `SKAction.strength(to:duration:)`.
    static func strength(to strength: Float, duration: Duration) -> Action {
        Action(.fieldStrength(strength, relative: false), duration: duration)
    }

    /// Multiplies a ``FieldNode``'s strength by a factor over the duration, as SpriteKit's
    /// `SKAction.strength(by:duration:)` does, the way scaling by a factor does.
    static func strength(by factor: Float, duration: Duration) -> Action {
        Action(.fieldStrength(factor, relative: true), duration: duration)
    }

    /// Changes a ``FieldNode``'s falloff to a value.
    ///
    /// - Note: SpriteKit's falloff actions leave the falloff as it is.
    static func falloff(to falloff: Float, duration: Duration) -> Action {
        Action(.fieldFalloff(falloff, relative: false), duration: duration)
    }

    /// Multiplies a ``FieldNode``'s falloff by a factor over the duration, as strength's does.
    static func falloff(by factor: Float, duration: Duration) -> Action {
        Action(.fieldFalloff(factor, relative: true), duration: duration)
    }
}

// MARK: - Transform

nonisolated public extension Action {

    static func move(by delta: Vector2, duration: Duration) -> Action {
        Action(.move(by: delta), duration: duration)
    }

    static func move(to point: Vector2, duration: Duration) -> Action {
        Action(.moveTo(x: point.x, y: point.y), duration: duration)
    }

    static func moveTo(x: Float, duration: Duration) -> Action {
        Action(.moveTo(x: x, y: nil), duration: duration)
    }

    static func moveTo(y: Float, duration: Duration) -> Action {
        Action(.moveTo(x: nil, y: y), duration: duration)
    }

    /// Moves the node along `path` at an even pace over the duration, as SpriteKit's
    /// `follow(_:asOffset:orientToPath:duration:)` does.
    ///
    /// Only the path's first subpath is followed, including its closing segment when closed;
    /// curves are followed by their length. With `asOffset`, the path's points are added to the
    /// node's position when the action starts, so a path that doesn't start at the origin first
    /// moves the node to its start; otherwise they're positions in the parent. With
    /// `orientToPath`, the node turns so its positive y-axis points along the path. An empty
    /// path leaves the node where it is.
    static func follow(_ path: Path, asOffset: Bool = true, orientToPath: Bool = true, duration: Duration) -> Action {
        Action(.follow(FollowPath(path), asOffset: asOffset, orientToPath: orientToPath), duration: duration)
    }

    /// Follows `path` at `speed` points per second, taking as long as the path's length needs.
    /// A speed of zero or less never moves past the path's start, as in SpriteKit, so the action
    /// has no ``duration``.
    static func follow(_ path: Path, asOffset: Bool = true, orientToPath: Bool = true, speed: Float) -> Action {
        let follow = FollowPath(path)
        let seconds = speed > 0 ? Double(follow.length / speed) : .infinity
        return Action(.follow(follow, asOffset: asOffset, orientToPath: orientToPath), seconds: seconds)
    }

    /// Turns the node's ancestors, from its parent up to `rootNode`, so the node touches a point
    /// in the scene's coordinates, like `SKAction.reach(to:rootNode:duration:)`.
    ///
    /// The turns are worked out when the action starts, as SpriteKit does, and each joint turns
    /// evenly from where it was to where it ends. The node itself doesn't turn. Without a root,
    /// every ancestor is a joint, though a scene doesn't turn. A root that isn't an ancestor turns
    /// nothing.
    static func reach(to point: Vector2, rootNode: Node?, duration: Duration) -> Action {
        Action(.reach(.point(point), root: rootNode.map(NodeReference.init)), duration: duration)
    }

    /// Reaches for where `node` is when the action starts.
    static func reach(to node: Node, rootNode: Node?, duration: Duration) -> Action {
        Action(.reach(.node(NodeReference(node)), root: rootNode.map(NodeReference.init)), duration: duration)
    }

    static func rotate(by radians: Float, duration: Duration) -> Action {
        Action(.rotate(by: radians), duration: duration)
    }

    static func rotate(to radians: Float, duration: Duration, shortestUnitArc: Bool = false) -> Action {
        Action(.rotateTo(radians, shortestUnitArc: shortestUnitArc), duration: duration)
    }

    /// Multiplies the node's scale by `factor` over the duration.
    static func scale(by factor: Float, duration: Duration) -> Action {
        Action(.scale(by: Vector2(repeating: factor)), duration: duration)
    }

    static func scale(by factor: Vector2, duration: Duration) -> Action {
        Action(.scale(by: factor), duration: duration)
    }

    static func scale(to value: Float, duration: Duration) -> Action {
        Action(.scaleTo(x: value, y: value), duration: duration)
    }

    static func scale(to value: Vector2, duration: Duration) -> Action {
        Action(.scaleTo(x: value.x, y: value.y), duration: duration)
    }

    /// Animates only the horizontal scale, leaving vertical scale untouched.
    static func scaleTo(x: Float, duration: Duration) -> Action {
        Action(.scaleTo(x: x, y: nil), duration: duration)
    }

    /// Animates only the vertical scale, leaving horizontal scale untouched.
    static func scaleTo(y: Float, duration: Duration) -> Action {
        Action(.scaleTo(x: nil, y: y), duration: duration)
    }
}

/// The reach factories work out a duration from nodes, so they run on the main actor.
public extension Action {

    /// Reaches for a point at a speed in points a second, like `SKAction.reach(to:rootNode:velocity:)`.
    ///
    /// As in SpriteKit, the duration is worked out now, from the chain down the root's first
    /// children to its last node and the turns that end would take: it's the distance the end
    /// moves over the first seven eighths of the turns, at the speed. A speed of zero never gets
    /// under way, so the action has no duration.
    static func reach(to point: Vector2, rootNode: Node, velocity: Float) -> Action {
        let end = rootNode.firstDescendantLeaf
        let solver = ReachSolver(end: end, root: rootNode)
        let distance = solver.distance(to: solver.solve(toward: point))
        return Action(.reach(.point(point), root: NodeReference(rootNode)),
                      seconds: velocity == 0 ? (distance > 0 ? .infinity : 0) : Double(distance / velocity))
    }

    /// Reaches for where `node` is when the action starts, at a speed in points a second. The
    /// duration is worked out from where `node` is now.
    static func reach(to node: Node, rootNode: Node, velocity: Float) -> Action {
        let end = rootNode.firstDescendantLeaf
        let solver = ReachSolver(end: end, root: rootNode)
        let target = ReachTarget.node(NodeReference(node))
        let distance = target.point(in: solver.top).map { solver.distance(to: solver.solve(toward: $0)) } ?? 0
        return Action(.reach(target, root: NodeReference(rootNode)),
                      seconds: velocity == 0 ? (distance > 0 ? .infinity : 0) : Double(distance / velocity))
    }
}

// MARK: - Appearance

nonisolated public extension Action {

    /// Fades to fully opaque. Unlike fading to an alpha of 1, it reverses into ``fadeOut(duration:)``.
    static func fadeIn(duration: Duration) -> Action {
        Action(.fadeTo(1, fadesInOrOut: true), duration: duration)
    }

    /// Fades to fully transparent. Unlike fading to an alpha of 0, it reverses into ``fadeIn(duration:)``.
    static func fadeOut(duration: Duration) -> Action {
        Action(.fadeTo(0, fadesInOrOut: true), duration: duration)
    }

    static func fadeAlpha(by delta: Float, duration: Duration) -> Action {
        Action(.fade(by: delta), duration: duration)
    }

    static func fadeAlpha(to alpha: Float, duration: Duration) -> Action {
        Action(.fadeTo(alpha, fadesInOrOut: false), duration: duration)
    }

    static var hide: Action {
        Action(.hide(true), seconds: 0)
    }

    static var unhide: Action {
        Action(.hide(false), seconds: 0)
    }

    /// Animates a sprite's scale to achieve a display size, using its base size
    /// when playback starts. Zero-sized dimensions retain their scale.
    /// Has no effect on other node types.
    static func scale(toSize size: Vector2, duration: Duration) -> Action {
        Action(.scaleToSize(size), duration: duration)
    }

    /// Changes a sprite's size by an additive amount.
    static func resize(by delta: Vector2, duration: Duration) -> Action {
        Action(.resizeBy(delta), duration: duration)
    }

    /// Animates only a sprite's width.
    static func resizeTo(width: Float, duration: Duration) -> Action {
        Action(.resize(width: width, height: nil), duration: duration)
    }

    /// Animates only a sprite's height.
    static func resizeTo(height: Float, duration: Duration) -> Action {
        Action(.resize(width: nil, height: height), duration: duration)
    }

    /// Animates a ``Sprite``'s size.
    static func resize(to size: Vector2, duration: Duration) -> Action {
        Action(.resize(width: size.x, height: size.y), duration: duration)
    }

    /// Animates a ``Sprite``'s (or ``Label``'s) color and blend factor.
    static func colorize(with color: Color, blendFactor: Float = 1, duration: Duration) -> Action {
        Action(.colorize(color, blendFactor: blendFactor), duration: duration)
    }

    /// Animates a ``Sprite``'s blend factor only.
    static func colorize(withBlendFactor blendFactor: Float, duration: Duration) -> Action {
        Action(.colorize(nil, blendFactor: blendFactor), duration: duration)
    }

    /// Flipbook animation of a ``Sprite``'s texture. With `resize`, the sprite takes each
    /// texture's size. With `restore`, as in SpriteKit, it gets back the texture and size it had when
    /// the animation ends, and only the texture when it's cancelled.
    static func animate(
        with textures: [Texture],
        timePerFrame: Duration,
        resize: Bool = false,
        restore: Bool = false
    ) -> Action {
        Action(.animate(textures, resize: resize, restore: restore, normal: false),
               seconds: timePerFrame.seconds * Double(textures.count))
    }

    static func setTexture(_ texture: Texture, resize: Bool = false) -> Action {
        Action(.setTexture(texture, resize: resize, normal: false), seconds: 0)
    }

    /// Flipbook animation of a ``Sprite``'s ``Sprite/normalTexture``, like
    /// `SKAction.animate(withNormalTextures:timePerFrame:resize:restore:)`.
    ///
    /// As measured from SpriteKit, it plays as a texture animation does, on the normal texture:
    /// `resize` sizes the sprite to each normal texture, and `restore` puts back the normal texture
    /// and size the sprite had when it ends, and only the normal texture when it's cancelled.
    static func animate(
        withNormalTextures textures: [Texture],
        timePerFrame: Duration,
        resize: Bool = false,
        restore: Bool = false
    ) -> Action {
        Action(.animate(textures, resize: resize, restore: restore, normal: true),
               seconds: timePerFrame.seconds * Double(textures.count))
    }

    /// Sets a ``Sprite``'s ``Sprite/normalTexture``, sizing the sprite to it with `resize`, like
    /// `SKAction.setNormalTexture(_:resize:)`.
    static func setNormalTexture(_ texture: Texture, resize: Bool = false) -> Action {
        Action(.setTexture(texture, resize: resize, normal: true), seconds: 0)
    }
}

// MARK: - Control

nonisolated public extension Action {

    /// Animates the node's playback speed to a nonnegative target.
    /// The node's current speed also controls this action's progress.
    /// Moves a ``Warpable`` node's grid to `grid` over the duration, as SpriteKit does: points
    /// move in straight lines, and a node without a grid, or with one of another size, takes
    /// `grid` at once.
    static func warp(to grid: WarpGeometryGrid, duration: Duration) -> Action {
        Action(.warp([grid], times: [duration.seconds], restore: false), duration: duration)
    }

    /// Moves a ``Warpable`` node's grid through `grids`, reaching each at its time in seconds
    /// from the start, then, with `restore`, puts back the grid it had. Returns `nil` unless
    /// there is one time for each grid, in order.
    static func animate(withWarps grids: [WarpGeometryGrid], times: [Double], restore: Bool) -> Action? {
        guard !grids.isEmpty, grids.count == times.count, times.allSatisfy({ $0 >= 0 && $0.isFinite }),
              zip(times, times.dropFirst()).allSatisfy({ $0 <= $1 }) else { return nil }
        return Action(.warp(grids, times: times, restore: restore), seconds: times[times.count - 1])
    }

    static func changeSpeed(to value: Float, duration: Duration) -> Action {
        Action(.changeSpeed(max(value, 0), relative: false), duration: duration)
    }

    /// Multiplies the node's speed at playback start by a nonnegative factor.
    static func changeSpeed(by factor: Float, duration: Duration) -> Action {
        Action(.changeSpeed(max(factor, 0), relative: true), duration: duration)
    }

    static func wait(for duration: Duration) -> Action {
        Action(.wait, duration: duration)
    }

    /// Waits a random duration in `duration ± range / 2`.
    static func wait(for duration: Duration, withRange range: Duration) -> Action {
        let jitter = Double.random(in: -0.5 ... 0.5) * range.seconds
        return Action(.wait, seconds: duration.seconds + jitter)
    }

    /// Starts an independent action on the first match for a child path.
    /// A leading slash starts at the tree root. Other paths start at the receiving node.
    /// Components are exact names, `.` (current node), or `..` (parent).
    /// A `//` prefix searches from the root; `.//` searches this node's descendants.
    /// Within a path, `//` searches descendants of the preceding matches.
    /// `*` matches zero or more characters in a name, including unnamed nodes for `*`. Bracket sets and ranges match one character.
    /// Lookup happens at playback time. A missing child is a no-op.
    /// This action completes immediately without waiting for the child's action. Reversed, it runs
    /// the child's action reversed, as SpriteKit's does.
    static func run(_ action: Action, onChildWithName name: String) -> Action {
        Action(.runOn(action, path: name, every: false, key: nil), seconds: 0)
    }

    /// Starts independent playback on every node matching the path at dispatch time.
    /// Each match is scheduled once. The dispatch completes immediately, and subsequent
    /// tree changes do not add recipients. Each recipient keeps its own pause and speed.
    static func run(_ action: Action, onNodesMatching path: String) -> Action {
        run(action, onNodesMatching: path, withKey: nil)
    }

    /// Dispatches with a per-recipient key, replacing any action under that key.
    /// Other keys are unaffected. Pass nil to append unkeyed playback.
    /// Reversed, it runs the action reversed, as running on a child does.
    static func run(_ action: Action, onNodesMatching path: String, withKey key: String?) -> Action {
        Action(.runOn(action, path: path, every: true, key: key), seconds: 0)
    }

    /// Cancels the keyed action on every path match at playback time.
    /// Cancellation performs normal cleanup; other action keys are unaffected.
    /// This action completes immediately. Missing nodes or keys are no-ops.
    static func removeAction(forKey key: String, onNodesMatching path: String) -> Action {
        .run { node in
            for target in node.nodes(matching: path) {
                target.removeAction(forKey: key)
            }
        }
    }

    /// Cancels all keyed and unkeyed actions on every path match at playback time.
    /// Uses normal cancellation cleanup, including on paused recipients.
    /// The recipient list is a snapshot; missing matches are a no-op.
    static func removeAllActions(onNodesMatching path: String) -> Action {
        .run { node in
            for target in node.nodes(matching: path) {
                target.removeAllActions()
            }
        }
    }

    static func run(_ block: @escaping Block) -> Action {
        #if $Embedded
        Action(.run(ActionBlock(function: block)), seconds: 0)
        #else
        Action(.run(block), seconds: 0)
        #endif
    }

    /// Starts or resumes an ``AudioNode``, like `SKAction.play()`.
    static func play() -> Action { Action(.audio(.play), seconds: 0) }

    /// Pauses an ``AudioNode``, like `SKAction.pause()`.
    static func pause() -> Action { Action(.audio(.pause), seconds: 0) }

    /// Stops an ``AudioNode``, like `SKAction.stop()`.
    static func stop() -> Action { Action(.audio(.stop), seconds: 0) }

    static func changeVolume(to volume: Float, duration: Duration) -> Action {
        Action(.audioProperty(.volume, volume, relative: false), duration: duration)
    }

    static func changeVolume(by delta: Float, duration: Duration) -> Action {
        Action(.audioProperty(.volume, delta, relative: true), duration: duration)
    }

    static func stereoPan(to pan: Float, duration: Duration) -> Action {
        Action(.audioProperty(.stereoPan, pan, relative: false), duration: duration)
    }

    static func stereoPan(by delta: Float, duration: Duration) -> Action {
        Action(.audioProperty(.stereoPan, delta, relative: true), duration: duration)
    }

    static func changePlaybackRate(to rate: Float, duration: Duration) -> Action {
        Action(.audioProperty(.playbackRate, rate, relative: false), duration: duration)
    }

    static func changePlaybackRate(by delta: Float, duration: Duration) -> Action {
        Action(.audioProperty(.playbackRate, delta, relative: true), duration: duration)
    }

    static func customAction(duration: Duration, _ block: @escaping CustomBlock) -> Action {
        #if $Embedded
        Action(.custom(ActionBlock(function: block)), duration: duration)
        #else
        Action(.custom(block), duration: duration)
        #endif
    }

    /// Detaches every path match from its parent at playback time.
    /// Resolves a snapshot before removal, so matching descendants are detached even
    /// when their ancestors also match. Existing actions remain attached to each node.
    /// Missing matches and nodes without parents are no-ops.
    static func removeFromParent(onNodesMatching path: String) -> Action {
        .run { node in
            for target in node.nodes(matching: path) {
                target.removeFromParent()
            }
        }
    }

    static func removeFromParent() -> Action {
        Action(.removeFromParent, seconds: 0)
    }

    static func sequence(_ actions: [Action]) -> Action {
        Action(.sequence(actions), seconds: actions.reduce(0) { $0 + $1.scaledSeconds })
    }

    static func group(_ actions: [Action]) -> Action {
        Action(.group(actions), seconds: actions.map { $0.scaledSeconds }.max() ?? 0)
    }

    static func `repeat`(_ action: Action, count: Int) -> Action {
        Action(.repeat(action, count: max(count, 0)), seconds: action.scaledSeconds * Double(max(count, 0)))
    }

    static func repeatForever(_ action: Action) -> Action {
        Action(.repeat(action, count: nil), seconds: .infinity)
    }
}

/// A path's first subpath as straight segments, measured along its length, for following.
#if $Embedded
/// A block an action keeps. Embedded builds run a scene on one thread, so the block needn't be
/// Sendable for the action to be.
nonisolated struct ActionBlock<Function>: @unchecked Sendable {
    let function: Function
}
#endif

nonisolated struct FollowPath: Sendable {

    /// The points to pass through, in order; one alone for a path that only moves.
    let points: [Vector2]

    /// The distance along the path to each point.
    let distances: [Float]

    var length: Float { distances.last ?? 0 }

    /// The path backwards. As an offset, it's moved to start at the origin, as SpriteKit's reversed
    /// path is, so a node retraces its steps from wherever it is.
    func reversed(asOffset: Bool) -> FollowPath {
        let end = asOffset ? points.last ?? .zero : .zero
        return FollowPath(points: points.reversed().map { $0 - end }, distances: distances.reversed().map { length - $0 })
    }

    private init(points: [Vector2], distances: [Float]) {
        self.points = points
        self.distances = distances
    }

    init(_ path: Path) {
        var points: [Vector2] = []
        var current = Vector2.zero, start = Vector2.zero
        var moved: Vector2?
        func begin() { if points.isEmpty { points = [current] } }
        // Curves are cut finely enough that the direction along them matches SpriteKit's.
        func steps(_ controls: [Vector2]) -> Int {
            var length: Float = 0
            for (from, to) in zip(controls, controls.dropFirst()) { length += ((to - from) * (to - from)).sum().squareRoot() }
            return length.isFinite ? min(max(Int((length * 2).rounded(.up)), 16), 4096) : 16
        }
        elements: for element in path.elements {
            switch element {
            case let .move(point):
                if points.count > 1 { break elements }
                points = []
                current = point
                start = point
                moved = point
            case let .line(point):
                begin()
                points.append(point)
                current = point
            case let .quadCurve(point, control):
                begin()
                let count = steps([current, control, point])
                for step in 1 ... count {
                    let t = Float(step) / Float(count), u = 1 - t
                    points.append(current * (u * u) + control * (2 * u * t) + point * (t * t))
                }
                current = point
            case let .curve(point, control1, control2):
                begin()
                let count = steps([current, control1, control2, point])
                for step in 1 ... count {
                    let t = Float(step) / Float(count), u = 1 - t
                    points.append(current * (u * u * u) + control1 * (3 * u * u * t) + control2 * (3 * u * t * t)
                        + point * (t * t * t))
                }
                current = point
            case .close:
                if points.count > 1 {
                    if points.last != start { points.append(start) }
                    break elements
                }
                points = []
                current = start
            }
        }
        if points.count < 2 { points = moved.map { [$0] } ?? [] }
        var distances: [Float] = points.isEmpty ? [] : [0]
        for (from, to) in zip(points, points.dropFirst()) {
            distances.append(distances[distances.count - 1] + ((to - from) * (to - from)).sum().squareRoot())
        }
        self.points = points
        self.distances = distances
    }

    /// The point `distance` along the path, and the direction of the segment it's on: the
    /// earlier one at a corner, and none on a path without length.
    func point(at distance: Float) -> (point: Vector2, direction: Vector2?)? {
        guard let first = points.first else { return nil }
        guard length > 0 else { return (first, nil) }
        let target = min(max(distance, 0), length)
        // The first point at or past the distance, after the start.
        var low = 1, high = points.count - 1
        while low < high {
            let middle = (low + high) / 2
            if distances[middle] < target { low = middle + 1 } else { high = middle }
        }
        // Segments without length have no direction: use the one with length that reaches the point.
        var index = low
        while distances[index] == distances[index - 1] {
            index += distances[index] == 0 ? 1 : -1
        }
        let span = distances[index] - distances[index - 1]
        let fraction = min(max((target - distances[index - 1]) / span, 0), 1)
        let from = points[index - 1], to = points[index]
        return (from + (to - from) * fraction, to - from)
    }
}

nonisolated enum AudioControl: Sendable {
    case play
    case pause
    case stop
}

nonisolated enum AudioProperty: Sendable {
    case volume
    case stereoPan
    case playbackRate
}

extension AudioProperty {

    func value(of node: AudioNode) -> Float {
        switch self {
        case .volume: node.volume
        case .stereoPan: node.stereoPan
        case .playbackRate: node.playbackRate
        }
    }

    func set(_ value: Float, on node: AudioNode) {
        switch self {
        case .volume: node.volume = max(0, value)
        case .stereoPan: node.stereoPan = max(-1, min(1, value))
        case .playbackRate: node.playbackRate = max(0, value)
        }
    }
}
