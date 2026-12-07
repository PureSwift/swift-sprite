//
//  AudioNode.swift
//  SpriteGraph
//

import SpriteCore

/// A sound that plays from a place in the scene, like SpriteKit's `SKAudioNode`: background
/// music, or a looping effect that follows a node.
///
/// The scene describes its audio nodes to its ``Scene/audioOutput`` at the end of each frame;
/// SpriteAudio's `SceneAudioPlayer` plays them through SDL_mixer.
@export(interface)
open class AudioNode: Node {

    nonisolated public enum State: Hashable, Sendable {
        case stopped
        case playing
        case paused
    }

    /// The sound file, resolved by the audio output.
    public let fileName: String

    /// Whether the sound starts looping on its own once the node is in a presented scene.
    /// Otherwise it plays once each time it is started.
    public var autoplayLooped = true

    /// Whether the node's place relative to the scene's ``Scene/listener`` sets its stereo
    /// pan and lowers its volume with distance.
    public var isPositional = true

    /// Gain from 0 (silent) upward.
    public var volume: Float = 1

    /// From -1 (left) to 1 (right), added to the positional pan.
    public var stereoPan: Float = 0

    /// Playback speed; 2 plays an octave higher in half the time.
    public var playbackRate: Float = 1

    /// The distance from the listener within which a positional sound plays at full volume;
    /// beyond it the volume falls off as `referenceDistance / distance`.
    public var referenceDistance: Float = 200

    public private(set) var state: State = .stopped

    /// Counts starts from stopped, so an output can tell a restart from continued playback.
    public private(set) var startCount = 0

    private var hasAutoplayed = false

    public init(fileNamed fileName: String) {
        self.fileName = fileName
        super.init()
    }

    /// Starts the sound, or resumes it if paused.
    public func play() {
        if state == .stopped { startCount += 1 }
        state = .playing
    }

    public func pause() {
        if state == .playing { state = .paused }
    }

    public func stop() {
        state = .stopped
    }

    /// Plays a sound once that finished on its own.
    func finished(startCount: Int) {
        if state == .playing, self.startCount == startCount { state = .stopped }
    }

    func autoplayIfNeeded() {
        guard autoplayLooped, !hasAutoplayed else { return }
        hasAutoplayed = true
        play()
    }
}

/// How an audio node should sound this frame.
nonisolated public struct AudioVoice: Hashable, Sendable {
    /// Identifies the node across frames.
    public var id: ObjectIdentifier
    public var fileName: String
    public var state: AudioNode.State
    /// Increases each time the sound starts from stopped.
    public var startCount: Int
    public var loops: Bool
    /// Volume after distance attenuation.
    public var gain: Float
    /// From -1 (left) to 1 (right).
    public var pan: Float
    public var playbackRate: Float

    public init(id: ObjectIdentifier, fileName: String, state: AudioNode.State, startCount: Int, loops: Bool,
                gain: Float, pan: Float, playbackRate: Float) {
        self.id = id
        self.fileName = fileName
        self.state = state
        self.startCount = startCount
        self.loops = loops
        self.gain = gain
        self.pan = pan
        self.playbackRate = playbackRate
    }
}

/// Plays a scene's audio nodes. The scene calls it at the end of each frame with every audio
/// node in its tree; a node missing from the list has left the scene and should stop.
public protocol SceneAudioOutput: AnyObject {

    func update(_ voices: [AudioVoice])

    /// Whether a voice that doesn't loop has finished since it last started.
    func hasFinished(_ voice: AudioVoice) -> Bool
}

extension Scene {

    /// Describes the scene's audio nodes to ``audioOutput``, starting looping sounds the first
    /// time they are in the scene.
    @export(interface)
    func updateAudio() {
        guard let audioOutput else { return }
        var voices: [AudioVoice] = []
        let listenerPosition = listener.flatMap { listener in
            listener.parent.map { $0.convert(listener.position, to: self) } ?? (listener === self ? .zero : nil)
        }
        func collect(_ node: Node) {
            if let audio = node as? AudioNode {
                audio.autoplayIfNeeded()
                var gain = audio.volume, pan = audio.stereoPan
                if audio.isPositional, let listenerPosition, let parent = audio.parent {
                    let offset = parent.convert(audio.position, to: self) - listenerPosition
                    let distance = (offset.x * offset.x + offset.y * offset.y).squareRoot()
                    if distance > audio.referenceDistance, audio.referenceDistance > 0 {
                        gain *= audio.referenceDistance / distance
                    }
                    // Fully to one side at half the scene's width.
                    let halfWidth = max(size.x / 2, 1)
                    pan += max(-1, min(1, offset.x / halfWidth))
                }
                var voice = AudioVoice(id: ObjectIdentifier(audio), fileName: audio.fileName, state: audio.state,
                    startCount: audio.startCount, loops: audio.autoplayLooped, gain: max(0, gain),
                    pan: max(-1, min(1, pan)), playbackRate: max(0, audio.playbackRate))
                if voice.state == .playing, !voice.loops, audioOutput.hasFinished(voice) {
                    audio.finished(startCount: voice.startCount)
                    voice.state = audio.state
                }
                voices.append(voice)
            }
            for child in node.children { collect(child) }
        }
        collect(self)
        audioOutput.update(voices)
    }
}
