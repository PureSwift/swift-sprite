//
//  ArchiveAction.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph

/// Named action descriptions from SpriteKit editor `Actions.sks` libraries.
nonisolated public struct SpriteKitActionArchive: Equatable, Sendable {
    package var actions: [String: ArchiveAction]

    public var actionNames: [String] { actions.keys.sorted() }

    package init(actions: [String: ArchiveAction]) {
        self.actions = actions
    }
}

extension SpriteKitActionArchive {

    /// Materializes an action with backend-owned textures and host sound callbacks.
    /// Returns nil for an unknown name. Sound callbacks run at playback time, not resolution.
    /// Resolution is cached within this call. Playback state is created when a node runs it.
    public func makeAction(named name: String,
        textureResolver: (SpriteKitSceneArchive.TextureReference) throws -> Texture? = { _ in nil },
        soundResolver: (String) throws -> Action.Block? = { _ in nil }
    ) throws -> Action? {
        guard let action = actions[name] else { return nil }
        var textures: [SpriteKitSceneArchive.TextureReference: Texture] = [:]
        var sounds: [String: Action.Block] = [:]
        return try action.makeAction(texture: { frame in
            if textures[frame.reference] == nil {
                guard let texture = try textureResolver(frame.reference) else {
                    throw SceneArchiveError.missingTexture(frame.reference.imageName)
                }
                textures[frame.reference] = texture
            }
            guard let texture = textures[frame.reference] else {
                throw SceneArchiveError.missingTexture(frame.reference.imageName)
            }
            return texture.subtexture(inUnitRect: frame.rect)
        }, sound: { name in
            if let playback = sounds[name] { return playback }
            guard let playback = try soundResolver(name) else { throw SceneArchiveError.missingSound(name) }
            sounds[name] = playback
            return playback
        })
    }
}

nonisolated package struct ArchiveNodeAction: Equatable, Sendable {
    package var action: ArchiveAction
    package var key: String?

    package init(action: ArchiveAction, key: String?) {
        self.action = action
        self.key = key
    }
}

/// Keeps texture references unresolved until a scene's backend resources are available.
nonisolated package indirect enum ArchiveAction: Equatable, Sendable {
    case basic(BasicAction)
    case animation([ArchiveTexture], Duration, resize: Bool, restore: Bool)
    case setTexture(ArchiveTexture, resize: Bool)
    case sound(String, Duration)
    case runOnChild(ArchiveAction, String)
    case sequence([ArchiveAction])
    case group([ArchiveAction])
    case repeated(ArchiveAction, count: Int?)
    case timed(ArchiveAction, Action.TimingMode)

    /// Texture-free actions used only to validate composite durations during decoding.
    package var timingAction: Action {
        switch self {
        case let .basic(action): return action.action
        case let .sound(_, duration): return .wait(for: duration)
        case .setTexture, .runOnChild: return .wait(for: .zero)
        case let .animation(frames, time, _, _): return .wait(for: time * frames.count)
        case let .sequence(children): return .sequence(children.map { $0.timingAction })
        case let .group(children): return .group(children.map { $0.timingAction })
        case let .repeated(child, count):
            return count.map { .repeat(child.timingAction, count: $0) } ?? .repeatForever(child.timingAction)
        case let .timed(child, mode): return child.timingAction.timingMode(mode)
        }
    }
}

extension ArchiveAction {

    func makeAction(texture: (ArchiveTexture) throws -> Texture,
        sound: (String) throws -> Action.Block) throws -> Action {
        switch self {
        case let .basic(action): return action.action
        case let .runOnChild(child, name):
            return .run(try child.makeAction(texture: texture, sound: sound), onChildWithName: name)
        case let .sound(name, duration):
            return .sequence([.run(try sound(name)), .wait(for: duration)])
        case let .setTexture(frame, resize): return .setTexture(try texture(frame), resize: resize)
        case let .animation(frames, time, resize, restore):
            return .animate(with: try frames.map(texture), timePerFrame: time, resize: resize, restore: restore)
        case let .sequence(children): return .sequence(try children.map { try $0.makeAction(texture: texture, sound: sound) })
        case let .group(children): return .group(try children.map { try $0.makeAction(texture: texture, sound: sound) })
        case let .repeated(child, count):
            let action = try child.makeAction(texture: texture, sound: sound)
            return count.map { .repeat(action, count: $0) } ?? .repeatForever(action)
        case let .timed(child, mode): return try child.makeAction(texture: texture, sound: sound).timingMode(mode)
        }
    }
}

/// An archived action that needs no texture or sound, as the archive describes it, so it can be
/// stored again and built where the scene runs.
nonisolated package enum BasicAction: Equatable, Sendable {
    case moveBy(Vector2, Duration)
    case moveTo(Vector2, Duration)
    case moveToX(Float, Duration)
    case moveToY(Float, Duration)
    case rotateBy(Float, Duration)
    case rotateTo(Float, Duration, shortestUnitArc: Bool)
    case scaleToSize(Vector2, Duration)
    case scaleBy(Vector2, Duration)
    case scaleTo(Vector2, Duration)
    case scaleToX(Float, Duration)
    case scaleToY(Float, Duration)
    case fadeAlphaBy(Float, Duration)
    case fadeAlphaTo(Float, Duration)
    case resizeBy(Vector2, Duration)
    case resizeTo(Vector2, Duration)
    case resizeToWidth(Float, Duration)
    case resizeToHeight(Float, Duration)
    case colorizeBlendFactor(Float, Duration)
    case colorize(Color, blendFactor: Float, Duration)
    case changeSpeedBy(Float, Duration)
    case changeSpeedTo(Float, Duration)
    case strengthBy(Float, Duration)
    case strengthTo(Float, Duration)
    case wait(Duration)
    /// Toward the scene's origin: SpriteKit archives neither the target nor the root.
    case reach(Duration)
    case follow(Path, asOffset: Bool, orientToPath: Bool, Duration)
    case hide
    case unhide
    case removeFromParent
    case animateWarps([WarpGeometryGrid], times: [Double], restore: Bool)

    package var action: Action {
        switch self {
        case let .moveBy(delta, duration): .move(by: delta, duration: duration)
        case let .moveTo(point, duration): .move(to: point, duration: duration)
        case let .moveToX(x, duration): .moveTo(x: x, duration: duration)
        case let .moveToY(y, duration): .moveTo(y: y, duration: duration)
        case let .rotateBy(angle, duration): .rotate(by: angle, duration: duration)
        case let .rotateTo(angle, duration, shortestUnitArc):
            .rotate(to: angle, duration: duration, shortestUnitArc: shortestUnitArc)
        case let .scaleToSize(size, duration): .scale(toSize: size, duration: duration)
        case let .scaleBy(factor, duration): .scale(by: factor, duration: duration)
        case let .scaleTo(scale, duration): .scale(to: scale, duration: duration)
        case let .scaleToX(x, duration): .scaleTo(x: x, duration: duration)
        case let .scaleToY(y, duration): .scaleTo(y: y, duration: duration)
        case let .fadeAlphaBy(alpha, duration): .fadeAlpha(by: alpha, duration: duration)
        case let .fadeAlphaTo(alpha, duration): .fadeAlpha(to: alpha, duration: duration)
        case let .resizeBy(delta, duration): .resize(by: delta, duration: duration)
        case let .resizeTo(size, duration): .resize(to: size, duration: duration)
        case let .resizeToWidth(width, duration): .resizeTo(width: width, duration: duration)
        case let .resizeToHeight(height, duration): .resizeTo(height: height, duration: duration)
        case let .colorizeBlendFactor(factor, duration): .colorize(withBlendFactor: factor, duration: duration)
        case let .colorize(color, factor, duration): .colorize(with: color, blendFactor: factor, duration: duration)
        case let .changeSpeedBy(speed, duration): .changeSpeed(by: speed, duration: duration)
        case let .changeSpeedTo(speed, duration): .changeSpeed(to: speed, duration: duration)
        case let .strengthBy(strength, duration): .strength(by: strength, duration: duration)
        case let .strengthTo(strength, duration): .strength(to: strength, duration: duration)
        case let .wait(duration): .wait(for: duration)
        case let .reach(duration): .reach(to: .zero, rootNode: nil, duration: duration)
        case let .follow(path, asOffset, orientToPath, duration):
            .follow(path, asOffset: asOffset, orientToPath: orientToPath, duration: duration)
        case .hide: .hide
        case .unhide: .unhide
        case .removeFromParent: .removeFromParent()
        case let .animateWarps(grids, times, restore):
            // Readers check the grids and times make an animation.
            Action.animate(withWarps: grids, times: times, restore: restore) ?? .wait(for: .zero)
        }
    }
}
